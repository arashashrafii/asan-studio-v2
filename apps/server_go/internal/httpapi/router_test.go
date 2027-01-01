package httpapi

import (
	"bytes"
	"compress/gzip"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"testing"
	"time"
)

func TestHandleLegacyServiceWorkerCleanup(t *testing.T) {
	root := t.TempDir()
	srv := NewWebRelayServer(root)

	req := httptest.NewRequest(http.MethodGet, "/sw.js", nil)
	rec := httptest.NewRecorder()
	srv.ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 for /sw.js, got %d", rec.Code)
	}
	if !strings.Contains(rec.Header().Get("Content-Type"), "javascript") {
		t.Fatalf("expected javascript content-type for /sw.js, got %q", rec.Header().Get("Content-Type"))
	}
	if !strings.Contains(rec.Body.String(), "unregister()") {
		t.Fatalf("expected unregister() cleanup script in /sw.js body")
	}
}

func TestHandleFlutterWebBlocksPathTraversalAndServesOAuthCallback(t *testing.T) {
	root := t.TempDir()
	flutterWeb := filepath.Join(root, "apps", "admin_flutter", "build", "web")
	if err := os.MkdirAll(flutterWeb, 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(flutterWeb, "index.html"), []byte("<html>flutter</html>"), 0o644); err != nil {
		t.Fatal(err)
	}

	s := &Server{rootDir: root}

	req := httptest.NewRequest(http.MethodGet, "/../../etc/passwd", nil)
	rec := httptest.NewRecorder()
	s.handleFlutterWeb(rec, req)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("expected 403 Forbidden for traversal path, got %d", rec.Code)
	}

	callbackDir := filepath.Join(flutterWeb, "oauth", "callback")
	if err := os.MkdirAll(callbackDir, 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(callbackDir, "index.html"), []byte("<html>oauth-callback</html>"), 0o644); err != nil {
		t.Fatal(err)
	}
	for _, path := range []string{"/oauth/callback?code=abc&state=xyz", "/oauth/callback/?code=abc&state=xyz"} {
		cbReq := httptest.NewRequest(http.MethodGet, path, nil)
		cbRec := httptest.NewRecorder()
		s.handleFlutterWeb(cbRec, cbReq)
		if cbRec.Code != http.StatusOK || !strings.Contains(cbRec.Body.String(), "oauth-callback") {
			t.Fatalf("expected oauth-callback index.html for %s, got %d: %s", path, cbRec.Code, cbRec.Body.String())
		}
	}

	for _, missingAsset := range []string{"/main.dart.js", "/hugo/engine.wasm.gz", "/assets/missing.png"} {
		assetReq := httptest.NewRequest(http.MethodGet, missingAsset, nil)
		assetRec := httptest.NewRecorder()
		s.handleFlutterWeb(assetRec, assetReq)
		if assetRec.Code != http.StatusNotFound {
			t.Fatalf("expected 404 for missing asset %s, got %d", missingAsset, assetRec.Code)
		}
	}
}

func TestRemovedCmsApiEndpointsReturn404(t *testing.T) {
	root := t.TempDir()
	srv := NewWebRelayServer(root)

	for _, path := range []string{
		"/api/status",
		"/api/content",
		"/api/site/setup",
		"/api/build",
		"/api/export/zip",
		"/api/publish/providers",
		"/api/cloudflare/status",
	} {
		req := httptest.NewRequest(http.MethodGet, path, nil)
		rec := httptest.NewRecorder()
		srv.ServeHTTP(rec, req)
		if rec.Code != http.StatusNotFound {
			t.Fatalf("expected 404 for removed backend endpoint %s, got %d", path, rec.Code)
		}
	}
}

func TestWithOriginGuardForwardedHostOnRelayRoutes(t *testing.T) {
	root := t.TempDir()
	srv := NewWebRelayServer(root)

	req := httptest.NewRequest(http.MethodPost, "/api/publish/ftp", strings.NewReader(`{"action":"manifest"}`))
	req.Host = "localhost:3000"
	req.Header.Set("Origin", "https://preview.example.run.app")
	req.Header.Set("X-Forwarded-Host", "preview.example.run.app")
	rec := httptest.NewRecorder()
	srv.ServeHTTP(rec, req)
	// Passes origin guard and hits payload validation inside FTP relay (400, not 403).
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 after passing Origin guard matching X-Forwarded-Host, got %d: %s", rec.Code, rec.Body.String())
	}

	reqMismatch := httptest.NewRequest(http.MethodPost, "/api/publish/ftp", strings.NewReader(`{}`))
	reqMismatch.Host = "localhost:3000"
	reqMismatch.Header.Set("Origin", "https://evil.example.com")
	reqMismatch.Header.Set("X-Forwarded-Host", "preview.example.run.app")
	recMismatch := httptest.NewRecorder()
	srv.ServeHTTP(recMismatch, reqMismatch)
	if recMismatch.Code != http.StatusForbidden {
		t.Fatalf("expected 403 when Origin mismatches X-Forwarded-Host, got %d", recMismatch.Code)
	}
}

func TestHandleFlutterWebServesPrecompressedWasm(t *testing.T) {
	root := t.TempDir()
	hugoDir := filepath.Join(root, "apps", "admin_flutter", "build", "web", "hugo")
	if err := os.MkdirAll(hugoDir, 0o755); err != nil {
		t.Fatal(err)
	}
	indexPath := filepath.Join(root, "apps", "admin_flutter", "build", "web", "index.html")
	if err := os.WriteFile(indexPath, []byte("<html>ok</html>"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(hugoDir, "engine.wasm"), []byte("raw-wasm"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(hugoDir, "engine.wasm.gz"), []byte("gz-wasm"), 0o644); err != nil {
		t.Fatal(err)
	}

	srv := NewWebRelayServer(root)

	gzipReq := httptest.NewRequest(http.MethodGet, "/hugo/engine.wasm", nil)
	gzipReq.Header.Set("Accept-Encoding", "gzip, deflate, br")
	gzipRec := httptest.NewRecorder()
	srv.ServeHTTP(gzipRec, gzipReq)
	if gzipRec.Code != http.StatusOK {
		t.Fatalf("expected 200 for gzipped wasm, got %d", gzipRec.Code)
	}
	if gzipRec.Header().Get("Content-Encoding") != "gzip" {
		t.Fatalf("expected Content-Encoding: gzip, got %q", gzipRec.Header().Get("Content-Encoding"))
	}
	if gzipRec.Header().Get("Content-Type") != "application/wasm" {
		t.Fatalf("expected Content-Type: application/wasm, got %q", gzipRec.Header().Get("Content-Type"))
	}
	if gzipRec.Body.String() != "gz-wasm" {
		t.Fatalf("expected gz-wasm body, got %q", gzipRec.Body.String())
	}

	plainReq := httptest.NewRequest(http.MethodGet, "/hugo/engine.wasm", nil)
	plainRec := httptest.NewRecorder()
	srv.ServeHTTP(plainRec, plainReq)
	if plainRec.Body.String() != "raw-wasm" {
		t.Fatalf("expected raw-wasm body without gzip header, got %q", plainRec.Body.String())
	}
}

func TestWellKnownAppLinksAndAppleAppSiteAssociation(t *testing.T) {
	root := t.TempDir()
	srv := NewWebRelayServer(root)

	// Unconfigured returns 404.
	for _, path := range []string{
		"/.well-known/assetlinks.json",
		"/.well-known/apple-app-site-association",
	} {
		req := httptest.NewRequest(http.MethodGet, path, nil)
		rec := httptest.NewRecorder()
		srv.ServeHTTP(rec, req)
		if rec.Code != http.StatusNotFound {
			t.Fatalf("expected 404 for unconfigured %s, got %d", path, rec.Code)
		}
	}

	t.Setenv("ANDROID_SHA256_FINGERPRINTS", "aa:bb:cc")
	t.Setenv("APPLE_APP_IDS", "TEAM123.com.asanstudio.asanStudio")

	androidReq := httptest.NewRequest(http.MethodGet, "/.well-known/assetlinks.json", nil)
	androidRec := httptest.NewRecorder()
	srv.ServeHTTP(androidRec, androidReq)
	if androidRec.Code != http.StatusOK {
		t.Fatalf("expected 200 for assetlinks.json, got %d", androidRec.Code)
	}
	body := androidRec.Body.String()
	if !strings.Contains(body, "com.asanstudio.asan_studio") || !strings.Contains(body, "AA:BB:CC") {
		t.Fatalf("unexpected assetlinks payload: %s", body)
	}

	iosReq := httptest.NewRequest(http.MethodGet, "/.well-known/apple-app-site-association", nil)
	iosRec := httptest.NewRecorder()
	srv.ServeHTTP(iosRec, iosReq)
	if iosRec.Code != http.StatusOK {
		t.Fatalf("expected 200 for apple-app-site-association, got %d", iosRec.Code)
	}
	iosBody := iosRec.Body.String()
	if !strings.Contains(iosBody, "TEAM123.com.asanstudio.asanStudio") || !strings.Contains(iosBody, "/oauth/callback") {
		t.Fatalf("unexpected AASA payload: %s", iosBody)
	}
}

func TestMainDartPrecompressedAndQuality(t *testing.T) {
	root := t.TempDir()
	dist := filepath.Join(root, "apps", "admin_flutter", "build", "web")
	if err := os.MkdirAll(filepath.Join(dist, "canvaskit"), 0755); err != nil {
		t.Fatal(err)
	}
	raw := []byte(strings.Repeat("synthetic asset;", 100))
	var compressed bytes.Buffer
	writer := gzip.NewWriter(&compressed)
	if _, err := writer.Write(raw); err != nil {
		t.Fatal(err)
	}
	if err := writer.Close(); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(dist, "index.html"), []byte("ok"), 0644); err != nil {
		t.Fatal(err)
	}
	for _, name := range []string{"main.dart.js", "canvaskit/probe.wasm"} {
		if err := os.WriteFile(filepath.Join(dist, name), raw, 0644); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(dist, name+".gz"), compressed.Bytes(), 0644); err != nil {
			t.Fatal(err)
		}
	}
	srv := NewWebRelayServer(root)
	for _, tc := range []struct {
		name     string
		encoding []string
		status   int
		coding   string
	}{
		{"absent", nil, 200, ""},
		{"empty", []string{""}, 200, ""},
		{"gzip", []string{"gzip"}, 200, "gzip"},
		{"mixed", []string{"br, GZIP; Q=0.5"}, 200, "gzip"},
		{"zero", []string{"gzip;q=0, br"}, 200, ""},
		{"malformed", []string{"gzip;q=bad"}, 200, ""},
		{"invalid precision", []string{"gzip;q=0.1234"}, 200, ""},
		{"invalid exponential", []string{"gzip;q=1e0"}, 200, ""},
		{"wildcard", []string{"*;q=1, identity;q=0"}, 200, "gzip"},
		{"wildcard overridden", []string{"*;q=1,gzip;q=0"}, 200, ""},
		{"wildcard zero", []string{"*;q=0"}, 406, ""},
		{"identity explicit", []string{"*;q=0,identity;q=1"}, 200, ""},
		{"all forbidden", []string{"gzip;q=0,identity;q=0"}, 406, ""},
		{"unsupported", []string{"br,identity;q=0"}, 406, ""},
		{"multiple fields", []string{"br", "gzip"}, 200, "gzip"},
		{"multiple fields conflict", []string{"gzip", "gzip;q=0"}, 200, ""},
		{"identity preferred", []string{"gzip;q=0.1,identity;q=1"}, 200, ""},
		{"gzip preferred", []string{"gzip;q=1,identity;q=0.1"}, 200, "gzip"},
		{"alias", []string{"x-gzip"}, 200, "gzip"},
	} {
		for _, name := range []string{"main.dart.js", "canvaskit/probe.wasm"} {
			t.Run(tc.name+"/"+name, func(t *testing.T) {
				req := httptest.NewRequest(http.MethodGet, "/"+name, nil)
				for _, value := range tc.encoding {
					req.Header.Add("Accept-Encoding", value)
				}
				rec := httptest.NewRecorder()
				srv.ServeHTTP(rec, req)
				expected := raw
				if tc.coding == "gzip" {
					expected = compressed.Bytes()
				}
				if tc.status == 406 {
					expected = nil
				}
				if rec.Code != tc.status || !bytes.Equal(rec.Body.Bytes(), expected) || rec.Header().Get("Content-Encoding") != tc.coding || rec.Header().Get("Vary") != "Accept-Encoding" || rec.Header().Get("Cache-Control") != "no-cache" {
					t.Fatalf("code=%d headers=%v body bytes=%d", rec.Code, rec.Header(), rec.Body.Len())
				}
			})
		}
	}
	for _, tc := range []struct {
		method, coding, byteRange string
		status                    int
		body                      []byte
	}{
		{http.MethodHead, "gzip", "", 200, nil},
		{http.MethodHead, "identity", "", 200, nil},
		{http.MethodGet, "gzip", "bytes=0-7", 206, compressed.Bytes()[:8]},
		{http.MethodGet, "identity", "bytes=0-7", 206, raw[:8]},
		{http.MethodGet, "gzip", "bytes=0-2,4-6", 200, compressed.Bytes()},
	} {
		req := httptest.NewRequest(tc.method, "/main.dart.js", nil)
		req.Header.Set("Accept-Encoding", tc.coding)
		req.Header.Set("Range", tc.byteRange)
		rec := httptest.NewRecorder()
		srv.ServeHTTP(rec, req)
		if rec.Code != tc.status || !bytes.Equal(rec.Body.Bytes(), tc.body) {
			t.Fatalf("method=%s coding=%s range=%s code=%d", tc.method, tc.coding, tc.byteRange, rec.Code)
		}
		if tc.coding == "gzip" && rec.Header().Get("Content-Encoding") != "gzip" {
			t.Fatal("missing gzip encoding")
		}
	}
	// Exercise the response framing after ServeContent preconditions. The
	// gzip length must describe the selected body, not a failed precondition.
	for _, coding := range []string{"gzip", "identity"} {
		for _, method := range []string{http.MethodGet, http.MethodHead} {
			for _, precondition := range []struct{ key, value string }{
				{"If-Match", `"unmatched"`},
				{"If-Unmodified-Since", "Sat, 01 Jan 2000 00:00:00 GMT"},
			} {
				req := httptest.NewRequest(method, "/main.dart.js", nil)
				req.Header.Set("Accept-Encoding", coding)
				req.Header.Set(precondition.key, precondition.value)
				rec := httptest.NewRecorder()
				srv.ServeHTTP(rec, req)
				if rec.Code != 412 || rec.Body.Len() != 0 || rec.Header().Get("Content-Encoding") != "" || (rec.Header().Get("Content-Length") != "" && rec.Header().Get("Content-Length") != "0") {
					t.Fatalf("failed precondition %s %s %s: code=%d headers=%v body bytes=%d", coding, method, precondition.key, rec.Code, rec.Header(), rec.Body.Len())
				}
			}
		}
	}
	for _, tc := range []struct {
		method, rangeHeader, condition, value string
		status                                int
		length                                int64
		encoding                              string
	}{
		{http.MethodGet, "", "", "", 200, int64(compressed.Len()), "gzip"},
		{http.MethodHead, "", "", "", 200, int64(compressed.Len()), "gzip"},
		{http.MethodGet, "bytes=0-7", "", "", 206, 8, "gzip"},
		{http.MethodGet, "bytes=999999-", "", "", 416, -1, ""},
		{http.MethodGet, "invalid", "", "", 416, -1, ""},
		{http.MethodGet, "", "If-None-Match", "*", 304, -1, ""},
	} {
		req := httptest.NewRequest(tc.method, "/main.dart.js", nil)
		req.Header.Set("Accept-Encoding", "gzip")
		if tc.rangeHeader != "" {
			req.Header.Set("Range", tc.rangeHeader)
		}
		if tc.condition != "" {
			req.Header.Set(tc.condition, tc.value)
		}
		rec := httptest.NewRecorder()
		srv.ServeHTTP(rec, req)
		if rec.Code != tc.status || rec.Header().Get("Content-Encoding") != tc.encoding || (tc.length >= 0 && rec.Header().Get("Content-Length") != strconv.FormatInt(tc.length, 10)) || rec.Header().Get("Vary") != "Accept-Encoding" {
			t.Fatalf("gzip framing %s %s %s: code=%d headers=%v", tc.method, tc.rangeHeader, tc.condition, rec.Code, rec.Header())
		}
		if tc.status == 304 && (rec.Body.Len() != 0 || rec.Header().Get("Content-Length") != "") {
			t.Fatal("304 body or length present")
		}
		if tc.method == http.MethodHead && rec.Body.Len() != 0 {
			t.Fatal("HEAD body present")
		}
	}

	// An existing build without a sidecar can only serve identity; a stale
	// generated sidecar is likewise unavailable, never preferred over new JS.
	if err := os.Remove(filepath.Join(dist, "canvaskit/probe.wasm.gz")); err != nil {
		t.Fatal(err)
	}
	old := time.Now().Add(-time.Hour)
	if err := os.Chtimes(filepath.Join(dist, "main.dart.js.gz"), old, old); err != nil {
		t.Fatal(err)
	}
	for _, name := range []string{"main.dart.js", "canvaskit/probe.wasm"} {
		for _, tc := range []struct {
			encoding string
			status   int
		}{{"gzip", 200}, {"gzip,identity;q=0", 406}} {
			req := httptest.NewRequest(http.MethodGet, "/"+name, nil)
			req.Header.Set("Accept-Encoding", tc.encoding)
			rec := httptest.NewRecorder()
			srv.ServeHTTP(rec, req)
			if rec.Code != tc.status || rec.Header().Get("Content-Encoding") != "" || (tc.status == 200 && !bytes.Equal(rec.Body.Bytes(), raw)) || (tc.status == 406 && rec.Body.Len() != 0) {
				t.Fatal("stale or absent sidecar negotiation failed")
			}
		}
	}
}
