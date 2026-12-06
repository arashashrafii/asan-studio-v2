package httpapi

import (
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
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
