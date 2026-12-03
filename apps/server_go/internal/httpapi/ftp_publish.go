package httpapi

import (
	"bufio"
	"bytes"
	"context"
	"crypto/tls"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"path"
	"regexp"
	"strconv"
	"strings"
	"time"
)

type ftpSyncRequest struct {
	Action       string            `json:"action"` // "manifest" | "sync"
	Host         string            `json:"host"`
	Port         int               `json:"port"`
	Username     string            `json:"username"`
	Password     string            `json:"password"`
	RemotePath   string            `json:"remotePath"`
	UseFTPS      bool              `json:"useFtps"`
	UploadFiles  map[string]string `json:"uploadFiles,omitempty"` // relPath -> base64
	DeletePaths  []string          `json:"deletePaths,omitempty"`
	ManifestJSON string            `json:"manifestJson,omitempty"`
}

const ftpManifestFilename = ".asan-studio-manifest.json"

type ftpConn struct {
	raw        net.Conn
	reader     *bufio.Reader
	host       string
	useFTPS    bool
	protActive bool
	createdDir map[string]bool
}

func isSafeFtpHost(host string) bool {
	trimmed := strings.TrimSpace(host)
	if trimmed == "" || strings.ContainsAny(trimmed, " \t\r\n/@:\\") {
		return false
	}
	lower := strings.ToLower(trimmed)
	if lower == "localhost" || strings.HasSuffix(lower, ".localhost") || strings.HasSuffix(lower, ".internal") {
		return false
	}
	if ip := net.ParseIP(trimmed); ip != nil {
		return !ip.IsLoopback() && !ip.IsPrivate() && !ip.IsLinkLocalUnicast() && !ip.IsLinkLocalMulticast() && !ip.IsUnspecified()
	}
	ips, err := net.LookupIP(trimmed)
	if err == nil {
		for _, ip := range ips {
			if ip.IsLoopback() || ip.IsPrivate() || ip.IsLinkLocalUnicast() || ip.IsLinkLocalMulticast() || ip.IsUnspecified() {
				return false
			}
		}
	}
	return true
}

func normalizeFtpRemoteRoot(raw string) (string, error) {
	trimmed := strings.TrimSpace(strings.ReplaceAll(raw, `\`, "/"))
	if trimmed == "" || trimmed == "." {
		return "/", nil
	}
	if strings.ContainsAny(trimmed, "\r\n\x00") {
		return "", errors.New("مسیر FTP کاراکتر غیرمجاز دارد")
	}
	cleaned := path.Clean("/" + trimmed)
	if strings.HasPrefix(cleaned, "/..") {
		return "", errors.New("مسیر FTP معتبر نیست")
	}
	return cleaned, nil
}

func normalizeFtpRelPath(rel string) (string, error) {
	cleaned := strings.TrimSpace(strings.ReplaceAll(rel, `\`, "/"))
	if cleaned == "" || strings.HasPrefix(cleaned, "/") || strings.ContainsAny(cleaned, "\r\n\x00") {
		return "", fmt.Errorf("مسیر فایل FTP نامعتبر است: %s", rel)
	}
	norm := path.Clean(cleaned)
	if norm == "." || norm == ".." || strings.HasPrefix(norm, "../") {
		return "", fmt.Errorf("مسیر فایل FTP خارج از محدوده مجاز است: %s", rel)
	}
	return norm, nil
}

func dialFtpSession(ctx context.Context, host string, port int, username, password string, useFTPS bool) (*ftpConn, error) {
	addr := net.JoinHostPort(host, strconv.Itoa(port))
	dialer := &net.Dialer{Timeout: 15 * time.Second}
	conn, err := dialer.DialContext(ctx, "tcp", addr)
	if err != nil {
		return nil, fmt.Errorf("اتصال به سرور FTP (%s) برقرار نشد: %w", addr, err)
	}
	_ = conn.SetDeadline(time.Now().Add(45 * time.Second))
	c := &ftpConn{
		raw:        conn,
		reader:     bufio.NewReader(conn),
		host:       host,
		useFTPS:    useFTPS,
		createdDir: make(map[string]bool),
	}
	code, msg, err := c.readReply()
	if err != nil || code < 200 || code >= 300 {
		_ = c.close()
		return nil, fmt.Errorf("سرور FTP آماده پاسخ‌گویی نیست (%s)", msg)
	}

	if useFTPS {
		code, msg, err = c.command("AUTH TLS")
		if err != nil || (code != 234 && code != 334) {
			_ = c.close()
			return nil, fmt.Errorf("سرور از اتصال امن FTPS (AUTH TLS) پشتیبانی نکرد (%s)", msg)
		}
		tlsConn := tls.Client(c.raw, &tls.Config{
			ServerName: host,
			MinVersion: tls.VersionTLS12,
		})
		if err := tlsConn.HandshakeContext(ctx); err != nil {
			_ = tlsConn.Close()
			return nil, fmt.Errorf("تبادل رمزنگاری TLS در FTPS ناموفق بود: %w", err)
		}
		c.raw = tlsConn
		c.reader = bufio.NewReader(tlsConn)
	}

	code, msg, err = c.command("USER " + username)
	if err != nil {
		_ = c.close()
		return nil, err
	}
	if code == 331 || code == 332 {
		code, msg, err = c.command("PASS " + password)
		if err != nil {
			_ = c.close()
			return nil, err
		}
	}
	if code < 200 || code >= 300 {
		_ = c.close()
		return nil, fmt.Errorf("ورود به سرور FTP ناموفق بود: %s", msg)
	}

	if useFTPS {
		code, msg, err = c.command("PBSZ 0")
		if err != nil || code < 200 || code >= 300 {
			_ = c.close()
			return nil, fmt.Errorf("تنظیم بافر امن FTPS ناموفق بود: %s", msg)
		}
		code, msg, err = c.command("PROT P")
		if err != nil || code < 200 || code >= 300 {
			_ = c.close()
			return nil, fmt.Errorf("فعال‌سازی کانال داده امن FTPS ناموفق بود: %s", msg)
		}
		c.protActive = true
	}

	code, msg, err = c.command("TYPE I")
	if err != nil || code < 200 || code >= 300 {
		_ = c.close()
		return nil, fmt.Errorf("تنظیم حالت باینری FTP ناموفق بود: %s", msg)
	}
	return c, nil
}

func (c *ftpConn) close() error {
	_, _, _ = c.command("QUIT")
	return c.raw.Close()
}

func (c *ftpConn) writeLine(line string) error {
	_ = c.raw.SetDeadline(time.Now().Add(45 * time.Second))
	_, err := io.WriteString(c.raw, line+"\r\n")
	return err
}

func (c *ftpConn) readReply() (int, string, error) {
	_ = c.raw.SetDeadline(time.Now().Add(45 * time.Second))
	firstLine, err := c.reader.ReadString('\n')
	if err != nil {
		return 0, "", err
	}
	firstLine = strings.TrimRight(firstLine, "\r\n")
	if len(firstLine) < 3 {
		return 0, firstLine, fmt.Errorf("پاسخ FTP نامعتبر است: %s", firstLine)
	}
	code, convErr := strconv.Atoi(firstLine[:3])
	if convErr != nil {
		return 0, firstLine, fmt.Errorf("کد پاسخ FTP نامعتبر است: %s", firstLine)
	}
	var lines []string
	lines = append(lines, firstLine)
	if len(firstLine) >= 4 && firstLine[3] == '-' {
		prefix := firstLine[:3] + " "
		for {
			nextLine, err := c.reader.ReadString('\n')
			if err != nil {
				return 0, strings.Join(lines, "\n"), err
			}
			nextLine = strings.TrimRight(nextLine, "\r\n")
			lines = append(lines, nextLine)
			if strings.HasPrefix(nextLine, prefix) {
				break
			}
		}
	}
	return code, strings.Join(lines, "\n"), nil
}

func (c *ftpConn) command(cmd string) (int, string, error) {
	if strings.ContainsAny(cmd, "\r\n\x00") {
		return 0, "", errors.New("دستور FTP غیرمجاز")
	}
	if err := c.writeLine(cmd); err != nil {
		return 0, "", err
	}
	return c.readReply()
}

var pasvRe = regexp.MustCompile(`\((\d+),(\d+),(\d+),(\d+),(\d+),(\d+)\)`)
var epsvRe = regexp.MustCompile(`\(\|\|\|(\d+)\|\)`)

func (c *ftpConn) openPassiveDataConn() (net.Conn, error) {
	var dataPort int
	dataHost := c.host
	if code, msg, err := c.command("EPSV"); err == nil && code == 229 {
		if m := epsvRe.FindStringSubmatch(msg); len(m) == 2 {
			dataPort, _ = strconv.Atoi(m[1])
		}
	}
	if dataPort == 0 {
		code, msg, err := c.command("PASV")
		if err != nil || code != 227 {
			return nil, fmt.Errorf("ورود به حالت Passive FTP ناموفق بود: %s", msg)
		}
		m := pasvRe.FindStringSubmatch(msg)
		if len(m) != 7 {
			return nil, fmt.Errorf("نشانی داده Passive در پاسخ FTP یافت نشد: %s", msg)
		}
		p1, _ := strconv.Atoi(m[5])
		p2, _ := strconv.Atoi(m[6])
		dataPort = p1*256 + p2
		ipCandidate := fmt.Sprintf("%s.%s.%s.%s", m[1], m[2], m[3], m[4])
		if parsed := net.ParseIP(ipCandidate); parsed != nil && !parsed.IsPrivate() && !parsed.IsLoopback() && !parsed.IsUnspecified() {
			dataHost = ipCandidate
		}
	}
	if dataPort <= 0 || dataPort > 65535 {
		return nil, fmt.Errorf("پورت داده FTP نامعتبر است: %d", dataPort)
	}
	conn, err := net.DialTimeout("tcp", net.JoinHostPort(dataHost, strconv.Itoa(dataPort)), 15*time.Second)
	if err != nil {
		return nil, err
	}
	if c.protActive {
		tlsConn := tls.Client(conn, &tls.Config{
			ServerName: c.host,
			MinVersion: tls.VersionTLS12,
		})
		if err := tlsConn.Handshake(); err != nil {
			_ = tlsConn.Close()
			return nil, err
		}
		return tlsConn, nil
	}
	return conn, nil
}

func (c *ftpConn) ensureDir(dir string) error {
	if dir == "" || dir == "/" || dir == "." || c.createdDir[dir] {
		return nil
	}
	parts := strings.Split(strings.TrimPrefix(dir, "/"), "/")
	cur := ""
	if strings.HasPrefix(dir, "/") {
		cur = "/"
	}
	for _, seg := range parts {
		if seg == "" {
			continue
		}
		if cur == "/" || cur == "" {
			cur += seg
		} else {
			cur += "/" + seg
		}
		if c.createdDir[cur] {
			continue
		}
		code, _, err := c.command("MKD " + cur)
		if err != nil {
			return err
		}
		if code >= 200 && code < 300 || code == 550 || code == 521 {
			c.createdDir[cur] = true
			continue
		}
		// Verify via CWD in case server returns non-550 for existing directory.
		cwdCode, cwdMsg, cwdErr := c.command("CWD " + cur)
		if cwdErr != nil || cwdCode < 200 || cwdCode >= 300 {
			return fmt.Errorf("ساخت پوشهٔ %s روی FTP ناموفق بود: %s", cur, cwdMsg)
		}
		c.createdDir[cur] = true
	}
	return nil
}

func (c *ftpConn) retrieve(remotePath string) ([]byte, bool, error) {
	dataConn, err := c.openPassiveDataConn()
	if err != nil {
		return nil, false, err
	}
	code, _, err := c.command("RETR " + remotePath)
	if err != nil {
		_ = dataConn.Close()
		return nil, false, err
	}
	if code == 550 {
		_ = dataConn.Close()
		return nil, false, nil
	}
	if code != 150 && code != 125 {
		_ = dataConn.Close()
		return nil, false, fmt.Errorf("دریافت فایل %s از FTP ناموفق بود (کد %d)", remotePath, code)
	}
	data, readErr := io.ReadAll(io.LimitReader(dataConn, 10<<20))
	_ = dataConn.Close()
	finCode, finMsg, finErr := c.readReply()
	if readErr != nil {
		return nil, false, readErr
	}
	if finErr != nil || finCode < 200 || finCode >= 300 {
		return nil, false, fmt.Errorf("تکمیل دریافت %s ناموفق بود: %s", remotePath, finMsg)
	}
	return data, true, nil
}

func (c *ftpConn) store(remotePath string, data []byte) error {
	dir := path.Dir(remotePath)
	if err := c.ensureDir(dir); err != nil {
		return err
	}
	dataConn, err := c.openPassiveDataConn()
	if err != nil {
		return err
	}
	code, msg, err := c.command("STOR " + remotePath)
	if err != nil {
		_ = dataConn.Close()
		return err
	}
	if code != 150 && code != 125 {
		_ = dataConn.Close()
		return fmt.Errorf("آپلود فایل %s روی FTP ناموفق بود: %s", remotePath, msg)
	}
	_, writeErr := io.Copy(dataConn, bytes.NewReader(data))
	_ = dataConn.Close()
	finCode, finMsg, finErr := c.readReply()
	if writeErr != nil {
		return writeErr
	}
	if finErr != nil || finCode < 200 || finCode >= 300 {
		return fmt.Errorf("ذخیرهٔ فایل %s روی FTP تأیید نشد: %s", remotePath, finMsg)
	}
	return nil
}

func (c *ftpConn) delete(remotePath string) error {
	code, msg, err := c.command("DELE " + remotePath)
	if err != nil {
		return err
	}
	if code >= 200 && code < 300 || code == 550 {
		return nil
	}
	return fmt.Errorf("حذف فایل %s از FTP ناموفق بود: %s", remotePath, msg)
}

func joinFtpPath(root, rel string) string {
	if root == "/" {
		return "/" + rel
	}
	return strings.TrimSuffix(root, "/") + "/" + rel
}

func handleFtpPublishWithHostCheck(allowPrivateHost bool) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Cache-Control", "no-store")
		w.Header().Set("X-Content-Type-Options", "nosniff")
		if r.Method != http.MethodPost {
			writeJSONError(w, http.StatusMethodNotAllowed, "فقط درخواست POST برای انتشار FTP مجاز است")
			return
		}

		var req ftpSyncRequest
		const maxReqBody = 48 << 20
		if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, maxReqBody)).Decode(&req); err != nil {
			writeJSONError(w, http.StatusBadRequest, "ساختار درخواست FTP نامعتبر است")
			return
		}
		req.Host = strings.TrimSpace(req.Host)
		req.Username = strings.TrimSpace(req.Username)
		if req.Port <= 0 || req.Port > 65535 {
			req.Port = 21
		}
		if req.Host == "" || req.Username == "" || req.Password == "" {
			writeJSONError(w, http.StatusBadRequest, "آدرس سرور، نام کاربری و رمز عبور FTP الزامی است")
			return
		}
		if !allowPrivateHost && !isSafeFtpHost(req.Host) {
			writeJSONError(w, http.StatusBadRequest, "آدرس سرور FTP مجاز نیست")
			return
		}
		if strings.ContainsAny(req.Username+req.Password, "\r\n\x00") {
			writeJSONError(w, http.StatusBadRequest, "اطلاعات ورود FTP کاراکتر غیرمجاز دارد")
			return
		}
		remoteRoot, err := normalizeFtpRemoteRoot(req.RemotePath)
		if err != nil {
			writeJSONError(w, http.StatusBadRequest, err.Error())
			return
		}

		ctx, cancel := context.WithTimeout(r.Context(), 3*time.Minute)
		defer cancel()

		session, err := dialFtpSession(ctx, req.Host, req.Port, req.Username, req.Password, req.UseFTPS)
		if err != nil {
			writeJSONError(w, http.StatusBadGateway, err.Error())
			return
		}
		defer func() { _ = session.close() }()

		switch req.Action {
		case "manifest":
			raw, found, err := session.retrieve(joinFtpPath(remoteRoot, ftpManifestFilename))
			if err != nil {
				writeJSONError(w, http.StatusBadGateway, err.Error())
				return
			}
			files := map[string]string{}
			if found && len(raw) > 0 {
				var parsed struct {
					Files map[string]string `json:"files"`
				}
				if json.Unmarshal(raw, &parsed) == nil && parsed.Files != nil {
					files = parsed.Files
				}
			}
			writeJSON(w, http.StatusOK, map[string]any{
				"found": found,
				"files": files,
			})

		case "sync":
			uploaded := 0
			deleted := 0
			for rel, b64 := range req.UploadFiles {
				norm, normErr := normalizeFtpRelPath(rel)
				if normErr != nil {
					writeJSONError(w, http.StatusBadRequest, normErr.Error())
					return
				}
				rawBytes, decErr := base64.StdEncoding.DecodeString(b64)
				if decErr != nil {
					writeJSONError(w, http.StatusBadRequest, "داده‌های فایل نامعتبر است")
					return
				}
				if err := session.store(joinFtpPath(remoteRoot, norm), rawBytes); err != nil {
					writeJSONError(w, http.StatusBadGateway, err.Error())
					return
				}
				uploaded++
			}
			for _, rel := range req.DeletePaths {
				norm, normErr := normalizeFtpRelPath(rel)
				if normErr != nil {
					writeJSONError(w, http.StatusBadRequest, normErr.Error())
					return
				}
				if err := session.delete(joinFtpPath(remoteRoot, norm)); err != nil {
					writeJSONError(w, http.StatusBadGateway, err.Error())
					return
				}
				deleted++
			}
			if strings.TrimSpace(req.ManifestJSON) != "" {
				if err := session.store(joinFtpPath(remoteRoot, ftpManifestFilename), []byte(req.ManifestJSON)); err != nil {
					writeJSONError(w, http.StatusBadGateway, err.Error())
					return
				}
			}
			writeJSON(w, http.StatusOK, map[string]any{
				"uploaded": uploaded,
				"deleted":  deleted,
			})

		default:
			writeJSONError(w, http.StatusBadRequest, "عملیات FTP نامعتبر است")
		}
	})
}

func handleFtpPublish() http.Handler {
	return handleFtpPublishWithHostCheck(false)
}
