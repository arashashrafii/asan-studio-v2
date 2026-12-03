package httpapi

import (
	"bufio"
	"bytes"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"testing"
)

type roundTripFunc func(*http.Request) (*http.Response, error)

func (f roundTripFunc) RoundTrip(r *http.Request) (*http.Response, error) {
	return f(r)
}

func TestArvanS3ProxyForwardsSignedRequestsAndBlocksBadHosts(t *testing.T) {
	var seenHost string
	var seenMethod string
	var seenPath string
	var seenAuth string

	handler := arvanS3Proxy(roundTripFunc(func(r *http.Request) (*http.Response, error) {
		seenHost = r.URL.Host
		seenMethod = r.Method
		seenPath = r.URL.RequestURI()
		seenAuth = r.Header.Get("Authorization")
		return &http.Response{
			StatusCode: http.StatusOK,
			Header:     http.Header{"ETag": []string{`"abc123"`}},
			Body:       io.NopCloser(strings.NewReader("<ListBucketResult/>")),
		}, nil
	}))

	// Rejects non-arvan endpoints (SSRF guard)
	badReq := httptest.NewRequest(http.MethodGet, "/api/arvan-s3/bucket", nil)
	badReq.Header.Set("X-Asan-S3-Endpoint", "169.254.169.254")
	badRec := httptest.NewRecorder()
	handler.ServeHTTP(badRec, badReq)
	if badRec.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for non-arvan endpoint, got %d", badRec.Code)
	}

	// Forwards valid Arvan S3 request with signature headers intact
	goodReq := httptest.NewRequest(http.MethodGet, "/api/arvan-s3/my-site?list-type=2", nil)
	goodReq.Header.Set("X-Asan-S3-Endpoint", "s3.ir-thr-at1.arvanstorage.ir")
	goodReq.Header.Set("Authorization", "AWS4-HMAC-SHA256 Credential=key/20261202/ir-thr-at1/s3/aws4_request")
	goodReq.Header.Set("x-amz-date", "20261202T120000Z")
	goodRec := httptest.NewRecorder()
	handler.ServeHTTP(goodRec, goodReq)
	if goodRec.Code != http.StatusOK {
		t.Fatalf("expected 200 for valid arvan request, got %d: %s", goodRec.Code, goodRec.Body.String())
	}
	if seenHost != "s3.ir-thr-at1.arvanstorage.ir" || seenMethod != http.MethodGet || seenPath != "/my-site?list-type=2" {
		t.Fatalf("unexpected upstream request: host=%s method=%s path=%s", seenHost, seenMethod, seenPath)
	}
	if !strings.HasPrefix(seenAuth, "AWS4-HMAC-SHA256") {
		t.Fatalf("expected AWS4 signature header forwarded, got %q", seenAuth)
	}
}

type mockFtpServer struct {
	ln    net.Listener
	mu    sync.Mutex
	files map[string][]byte
	dirs  map[string]bool
}

func startMockFtpServer(t *testing.T) *mockFtpServer {
	t.Helper()
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	s := &mockFtpServer{
		ln:    ln,
		files: map[string][]byte{},
		dirs:  map[string]bool{"/": true},
	}
	go s.serve()
	t.Cleanup(func() { _ = ln.Close() })
	return s
}

func (s *mockFtpServer) port() int {
	return s.ln.Addr().(*net.TCPAddr).Port
}

func (s *mockFtpServer) serve() {
	for {
		conn, err := s.ln.Accept()
		if err != nil {
			return
		}
		go s.handleConn(conn)
	}
}

func (s *mockFtpServer) handleConn(conn net.Conn) {
	defer conn.Close()
	r := bufio.NewReader(conn)
	write := func(msg string) {
		_, _ = io.WriteString(conn, msg+"\r\n")
	}
	write("220 Mock FTP ready")
	var dataLn net.Listener
	defer func() {
		if dataLn != nil {
			_ = dataLn.Close()
		}
	}()

	for {
		line, err := r.ReadString('\n')
		if err != nil {
			return
		}
		line = strings.TrimRight(line, "\r\n")
		parts := strings.SplitN(line, " ", 2)
		cmd := strings.ToUpper(parts[0])
		arg := ""
		if len(parts) > 1 {
			arg = parts[1]
		}
		switch cmd {
		case "USER":
			write("331 Password required")
		case "PASS":
			write("230 Logged in")
		case "TYPE":
			write("200 Type set")
		case "EPSV":
			if dataLn != nil {
				_ = dataLn.Close()
			}
			dl, err := net.Listen("tcp", "127.0.0.1:0")
			if err != nil {
				write("425 Cannot open passive socket")
				continue
			}
			dataLn = dl
			p := dl.Addr().(*net.TCPAddr).Port
			write(fmt.Sprintf("229 Entering Extended Passive Mode (|||%d|)", p))
		case "MKD":
			s.mu.Lock()
			s.dirs[arg] = true
			s.mu.Unlock()
			write("257 Created")
		case "RETR":
			s.mu.Lock()
			data, ok := s.files[arg]
			s.mu.Unlock()
			if !ok {
				write("550 Not found")
				continue
			}
			dc, err := dataLn.Accept()
			if err != nil {
				write("425 Data error")
				continue
			}
			write("150 Opening binary data connection")
			_, _ = dc.Write(data)
			_ = dc.Close()
			write("226 Transfer complete")
		case "STOR":
			dc, err := dataLn.Accept()
			if err != nil {
				write("425 Data error")
				continue
			}
			write("150 Ready to receive")
			raw, _ := io.ReadAll(dc)
			_ = dc.Close()
			s.mu.Lock()
			s.files[arg] = raw
			s.mu.Unlock()
			write("226 Transfer complete")
		case "DELE":
			s.mu.Lock()
			delete(s.files, arg)
			s.mu.Unlock()
			write("250 Deleted")
		case "QUIT":
			write("221 Bye")
			return
		default:
			write("502 Command not implemented")
		}
	}
}

func TestFtpPublishBlocksPrivateHostsAndSyncsIncrementally(t *testing.T) {
	// SSRF guard must block private/loopback hosts on public handler
	publicHandler := handleFtpPublish()
	blockedPayload, _ := json.Marshal(ftpSyncRequest{
		Action:     "manifest",
		Host:       "127.0.0.1",
		Port:       21,
		Username:   "u",
		Password:   "p",
		RemotePath: "/public_html",
	})
	blockedReq := httptest.NewRequest(http.MethodPost, "/api/publish/ftp", bytes.NewReader(blockedPayload))
	blockedRec := httptest.NewRecorder()
	publicHandler.ServeHTTP(blockedRec, blockedReq)
	if blockedRec.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 blocking 127.0.0.1 FTP target, got %d", blockedRec.Code)
	}

	// End-to-end incremental manifest & sync against mock FTP server
	ftpSrv := startMockFtpServer(t)
	testHandler := handleFtpPublishWithHostCheck(true)

	// 1. Initial manifest check returns found:false
	manifestReqBody, _ := json.Marshal(ftpSyncRequest{
		Action:     "manifest",
		Host:       "127.0.0.1",
		Port:       ftpSrv.port(),
		Username:   "demo",
		Password:   "secret",
		RemotePath: "/public_html",
	})
	req1 := httptest.NewRequest(http.MethodPost, "/api/publish/ftp", bytes.NewReader(manifestReqBody))
	rec1 := httptest.NewRecorder()
	testHandler.ServeHTTP(rec1, req1)
	if rec1.Code != http.StatusOK || !strings.Contains(rec1.Body.String(), `"found":false`) {
		t.Fatalf("expected initial manifest found:false, got %d: %s", rec1.Code, rec1.Body.String())
	}

	// 2. Sync two files + manifest
	sync1Body, _ := json.Marshal(ftpSyncRequest{
		Action:     "sync",
		Host:       "127.0.0.1",
		Port:       ftpSrv.port(),
		Username:   "demo",
		Password:   "secret",
		RemotePath: "/public_html",
		UploadFiles: map[string]string{
			"index.html":   base64.StdEncoding.EncodeToString([]byte("<h1>Hi</h1>")),
			"old/page.txt": base64.StdEncoding.EncodeToString([]byte("old")),
		},
		ManifestJSON: `{"version":1,"files":{"index.html":"h1","old/page.txt":"h2"}}`,
	})
	req2 := httptest.NewRequest(http.MethodPost, "/api/publish/ftp", bytes.NewReader(sync1Body))
	rec2 := httptest.NewRecorder()
	testHandler.ServeHTTP(rec2, req2)
	if rec2.Code != http.StatusOK {
		t.Fatalf("expected sync1 200, got %d: %s", rec2.Code, rec2.Body.String())
	}

	// 3. Re-read manifest -> found:true with both hashes
	req3 := httptest.NewRequest(http.MethodPost, "/api/publish/ftp", bytes.NewReader(manifestReqBody))
	rec3 := httptest.NewRecorder()
	testHandler.ServeHTTP(rec3, req3)
	if rec3.Code != http.StatusOK || !strings.Contains(rec3.Body.String(), `"found":true`) || !strings.Contains(rec3.Body.String(), `"old/page.txt":"h2"`) {
		t.Fatalf("expected stored manifest returned, got %d: %s", rec3.Code, rec3.Body.String())
	}

	// 4. Sync delta: delete old/page.txt, keep index.html untouched
	sync2Body, _ := json.Marshal(ftpSyncRequest{
		Action:       "sync",
		Host:         "127.0.0.1",
		Port:         ftpSrv.port(),
		Username:     "demo",
		Password:     "secret",
		RemotePath:   "/public_html",
		DeletePaths:  []string{"old/page.txt"},
		ManifestJSON: `{"version":1,"files":{"index.html":"h1"}}`,
	})
	req4 := httptest.NewRequest(http.MethodPost, "/api/publish/ftp", bytes.NewReader(sync2Body))
	rec4 := httptest.NewRecorder()
	testHandler.ServeHTTP(rec4, req4)
	if rec4.Code != http.StatusOK {
		t.Fatalf("expected sync2 200, got %d: %s", rec4.Code, rec4.Body.String())
	}

	ftpSrv.mu.Lock()
	_, oldExists := ftpSrv.files["/public_html/old/page.txt"]
	indexBytes := ftpSrv.files["/public_html/index.html"]
	ftpSrv.mu.Unlock()
	if oldExists || string(indexBytes) != "<h1>Hi</h1>" {
		t.Fatalf("unexpected remote FTP state: oldExists=%v index=%q", oldExists, string(indexBytes))
	}
}
