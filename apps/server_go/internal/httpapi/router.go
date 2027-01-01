package httpapi

import (
	"encoding/json"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"strconv"
	"strings"
)

type Server struct {
	rootDir string
}

// NewWebRelayServer serves the compiled Flutter Web bundle alongside same-origin
// stateless browser relays.
// All CMS storage, Hugo site generation, previewing, and ZIP exports run client-side in Flutter.
func NewWebRelayServer(rootDir string) http.Handler {
	return newWebRelayServer(rootDir, http.DefaultTransport)
}

func newWebRelayServer(rootDir string, githubTransport http.RoundTripper) http.Handler {
	s := &Server{rootDir: rootDir}

	mux := http.NewServeMux()
	mux.Handle("/api/cloudflare-pages/", cloudflarePagesProxy(http.DefaultTransport))
	mux.Handle("/api/github-device/", githubDeviceRelay(githubTransport))
	mux.Handle("/api/arvan-s3/", arvanS3Proxy(http.DefaultTransport))
	mux.Handle("/api/publish/ftp", handleFtpPublish())
	mux.HandleFunc("/api/", s.handleAPINotFound)

	brandingDir := filepath.Join(rootDir, "apps", "admin_flutter", "assets", "branding")
	mux.Handle("/branding/", http.StripPrefix("/branding/", http.FileServer(http.Dir(brandingDir))))
	mux.HandleFunc("GET /favicon.png", func(w http.ResponseWriter, r *http.Request) {
		http.Redirect(w, r, "/favicon.svg", http.StatusFound)
	})
	mux.HandleFunc("GET /favicon.svg", func(w http.ResponseWriter, r *http.Request) {
		http.ServeFile(w, r, filepath.Join(brandingDir, "asan_studio_icon.svg"))
	})
	mux.HandleFunc("/sw.js", s.handleLegacyServiceWorkerCleanup)
	mux.HandleFunc("/service-worker.js", s.handleLegacyServiceWorkerCleanup)
	mux.HandleFunc("/registerSW.js", s.handleLegacyRegisterSWCleanup)
	mux.HandleFunc("GET /.well-known/assetlinks.json", s.handleAndroidAssetLinks)
	mux.HandleFunc("GET /.well-known/apple-app-site-association", s.handleAppleAppSiteAssociation)
	mux.HandleFunc("/", s.handleFlutterWeb)

	return s.withOriginGuard(mux)
}

func (s *Server) withOriginGuard(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodGet && r.Method != http.MethodHead {
			origin := r.Header.Get("Origin")
			if origin == "" {
				writeJSONError(w, http.StatusForbidden, "مبدأ درخواست مجاز نیست")
				return
			}
			parsed, err := url.Parse(origin)
			fwdHost := strings.TrimSpace(strings.Split(r.Header.Get("X-Forwarded-Host"), ",")[0])
			hostMatched := err == nil && parsed.Host != "" && (parsed.Host == r.Host || (fwdHost != "" && parsed.Host == fwdHost))
			if !hostMatched {
				if origin != "http://localhost:3000" && origin != "http://127.0.0.1:3000" &&
					origin != "http://localhost:8080" && origin != "http://127.0.0.1:8080" {
					writeJSONError(w, http.StatusForbidden, "مبدأ درخواست مجاز نیست")
					return
				}
			}
		}
		next.ServeHTTP(w, r)
	})
}

func (s *Server) handleAPINotFound(w http.ResponseWriter, _ *http.Request) {
	writeJSONError(w, http.StatusNotFound, "مسیر API درخواستی یافت نشد")
}

const legacySWCleanupJS = `self.addEventListener('install', function (event) {
  event.waitUntil(self.skipWaiting());
});
self.addEventListener('fetch', function (event) {
  if (event.request.method === 'GET') {
    event.respondWith(fetch(event.request, { cache: 'no-store' }));
  }
});
self.addEventListener('activate', function (event) {
  event.waitUntil(
    self.clients.claim()
      .then(function () {
        return caches.keys();
      })
      .then(function (keys) {
        return Promise.all(
          keys
            .filter(function (k) { return k.indexOf('flutter-') !== 0; })
            .map(function (k) { return caches.delete(k); })
        );
      })
      .then(function () {
        return self.clients.matchAll({ type: 'window', includeUncontrolled: true });
      })
      .then(function (clients) {
        return Promise.all(
          clients.map(function (client) {
            if (client && typeof client.navigate === 'function') {
              return client.navigate(client.url).catch(function () { return null; });
            }
            return Promise.resolve(null);
          })
        );
      })
      .then(function () {
        return self.registration.unregister();
      })
  );
});`

func (s *Server) handleLegacyServiceWorkerCleanup(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/javascript; charset=utf-8")
	w.Header().Set("Cache-Control", "no-cache, no-store, must-revalidate")
	w.Header().Set("Service-Worker-Allowed", "/")
	w.WriteHeader(http.StatusOK)
	if r.Method != http.MethodHead {
		_, _ = w.Write([]byte(legacySWCleanupJS))
	}
}

func (s *Server) handleLegacyRegisterSWCleanup(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/javascript; charset=utf-8")
	w.Header().Set("Cache-Control", "no-cache, no-store, must-revalidate")
	w.WriteHeader(http.StatusOK)
	if r.Method != http.MethodHead {
		_, _ = w.Write([]byte(`if ('serviceWorker' in navigator) { navigator.serviceWorker.getRegistrations().then(function (regs) { regs.forEach(function (r) { if (r.active && r.active.scriptURL && r.active.scriptURL.indexOf('/sw.js') !== -1) { r.unregister(); } }); }); }`))
	}
}

func (s *Server) handleFlutterWeb(w http.ResponseWriter, r *http.Request) {
	flutterDist := filepath.Clean(filepath.Join(s.rootDir, "apps", "admin_flutter", "build", "web"))
	rel := strings.TrimPrefix(r.URL.Path, "/")
	cleaned := filepath.Clean(rel)
	if cleaned == ".." || strings.HasPrefix(cleaned, ".."+string(filepath.Separator)) || strings.Contains(rel, `\`) {
		http.Error(w, "Forbidden", http.StatusForbidden)
		return
	}

	candidate := flutterDist
	if cleaned != "." && cleaned != "" {
		candidate = filepath.Join(flutterDist, cleaned)
	}
	if candidate != flutterDist && !strings.HasPrefix(candidate, flutterDist+string(filepath.Separator)) {
		http.Error(w, "Forbidden", http.StatusForbidden)
		return
	}

	indexPath := filepath.Join(flutterDist, "index.html")
	if _, err := os.Stat(indexPath); err != nil {
		w.Header().Set("Content-Type", "text/html; charset=utf-8")
		w.Header().Set("Cache-Control", "no-cache, no-store, must-revalidate")
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write([]byte(`<!doctype html><html lang="fa" dir="rtl"><head><meta charset="utf-8"><meta http-equiv="refresh" content="4"><link rel="icon" type="image/svg+xml" href="/favicon.svg"><title>Asan Studio · Flutter Web</title></head><body style="font-family:system-ui;padding:2rem;max-width:660px;margin:auto;background:#f7f5f1;color:#232724;line-height:1.8"><img src="/branding/asan_studio_logo.svg" alt="Asan Studio" style="height:60px;width:auto;border-radius:12px;display:block;margin-bottom:1rem"><h1>پنل مدیریت Asan Studio در حال آماده‌سازی است…</h1><p>خروجی وب و موتور Hugo درون‌مرورگر در حال کامپایل است و این صفحه به‌صورت خودکار تازه‌سازی می‌شود.</p></body></html>`))
		return
	}

	if info, err := os.Stat(candidate); err == nil {
		if info.IsDir() {
			subIndex := filepath.Join(candidate, "index.html")
			if subInfo, subErr := os.Stat(subIndex); subErr == nil && !subInfo.IsDir() {
				w.Header().Set("Cache-Control", "no-cache, no-store, must-revalidate")
				http.ServeFile(w, r, subIndex)
				return
			}
		} else {
			serveStaticAsset(w, r, candidate, cleaned)
			return
		}
	}
	if isStaticAssetRequest(cleaned) {
		http.NotFound(w, r)
		return
	}
	w.Header().Set("Cache-Control", "no-cache, no-store, must-revalidate")
	http.ServeFile(w, r, indexPath)
}

func isStaticAssetRequest(relPath string) bool {
	if relPath == "" || relPath == "." {
		return false
	}
	normalized := filepath.ToSlash(relPath)
	for _, prefix := range []string{"assets/", "canvaskit/", "hugo/", "icons/", "branding/", ".well-known/"} {
		if strings.HasPrefix(normalized, prefix) {
			return true
		}
	}
	switch strings.ToLower(filepath.Ext(normalized)) {
	case ".js", ".mjs", ".wasm", ".gz", ".css", ".map", ".json",
		".png", ".svg", ".webp", ".jpg", ".jpeg", ".gif", ".ico",
		".woff", ".woff2", ".ttf", ".otf", ".txt", ".xml":
		return true
	default:
		return false
	}
}

func serveStaticAsset(w http.ResponseWriter, r *http.Request, candidate, relPath string) {
	if strings.HasSuffix(relPath, ".wasm") || relPath == "main.dart.js" {
		w.Header().Add("Vary", "Accept-Encoding")
		w.Header().Set("Cache-Control", "no-cache")
		gzipQ, identityQ, identityExplicit := encodingQualities(r)
		if gzipQ > 0 && (!identityExplicit || gzipQ >= identityQ) {
			if gzFile, err := os.Open(candidate + ".gz"); err == nil {
				defer gzFile.Close()
				if gzInfo, statErr := gzFile.Stat(); statErr == nil && !gzInfo.IsDir() && sidecarCurrent(candidate, relPath, gzInfo) {
					if relPath == "main.dart.js" {
						w.Header().Set("Content-Type", "application/javascript")
					} else {
						w.Header().Set("Content-Type", "application/wasm")
					}
					w.Header().Set("Content-Encoding", "gzip")
					// ServeContent handles single byte ranges on the selected encoded
					// representation. A multipart response is not itself gzip encoded,
					// so ignore multi-range requests for gzip rather than mislabeling it.
					if strings.Contains(r.Header.Get("Range"), ",") {
						r = r.Clone(r.Context())
						r.Header.Del("Range")
					}
					// Declare the full compressed length only after ServeContent has
					// evaluated preconditions and selected the final status.
					http.ServeContent(gzipStaticResponseWriter{ResponseWriter: w, size: gzInfo.Size()}, r, filepath.Base(candidate), gzInfo.ModTime(), gzFile)
					return
				}
			}
		}
		if identityQ == 0 {
			w.WriteHeader(http.StatusNotAcceptable)
			return
		}
		if relPath == "main.dart.js" {
			w.Header().Set("Content-Type", "application/javascript")
		} else {
			w.Header().Set("Content-Type", "application/wasm")
		}
	}
	if relPath == "flutter_bootstrap.js" {
		w.Header().Set("Cache-Control", "no-cache")
	}
	http.ServeFile(w, r, candidate)
}

// ServeContent omits Content-Length for an encoded full response but supplies
// the correct range length for 206. Its 412 response has no body; announcing
// the full asset length or gzip encoding on that response breaks HTTP framing.
// Other ServeContent errors are plain text, not the encoded static asset.
type gzipStaticResponseWriter struct {
	http.ResponseWriter
	size int64
}

func (w gzipStaticResponseWriter) WriteHeader(status int) {
	switch {
	case status == http.StatusOK:
		w.Header().Set("Content-Length", strconv.FormatInt(w.size, 10))
	case status == http.StatusPreconditionFailed:
		w.Header().Del("Content-Encoding")
		w.Header().Set("Content-Length", "0")
	case status >= 400:
		w.Header().Del("Content-Encoding")
	}
	w.ResponseWriter.WriteHeader(status)
}

// Generated main/CanvasKit sidecars may survive a manual Flutter rebuild.
// Do not use an older sidecar for a newer source. Existing Hugo engine
// packaging is independent and unchanged.
func sidecarCurrent(candidate, relPath string, gzInfo os.FileInfo) bool {
	if relPath != "main.dart.js" && !strings.HasPrefix(filepath.ToSlash(relPath), "canvaskit/") {
		return true
	}
	rawInfo, err := os.Stat(candidate)
	return err == nil && !gzInfo.ModTime().Before(rawInfo.ModTime())
}

// RFC 9110 §12.5.3: explicit codings override wildcard. An omitted or empty
// field conservatively selects identity; implicit identity is a fallback, not
// an explicit preference above a supported compression coding. Duplicate
// entries use the lower quality so an explicit rejection cannot be lost.
func encodingQualities(r *http.Request) (gzipQ, identityQ float64, identityExplicit bool) {
	qualities := make(map[string]float64, 3)
	for _, field := range r.Header.Values("Accept-Encoding") {
		for _, part := range strings.Split(field, ",") {
			segments := strings.Split(part, ";")
			coding := strings.ToLower(strings.TrimSpace(segments[0]))
			if coding == "x-gzip" {
				coding = "gzip"
			}
			if coding != "gzip" && coding != "identity" && coding != "*" {
				continue
			}
			quality := 1.0
			if len(segments) > 1 {
				key, value, ok := strings.Cut(segments[1], "=")
				if len(segments) != 2 || !ok || !strings.EqualFold(strings.TrimSpace(key), "q") {
					quality = 0
				} else {
					quality = parseEncodingQuality(strings.TrimSpace(value))
				}
			}
			if previous, exists := qualities[coding]; !exists || quality < previous {
				qualities[coding] = quality
			}
		}
	}
	wildcard, hasWildcard := qualities["*"]
	gzipQ, hasGzip := qualities["gzip"]
	if !hasGzip && hasWildcard {
		gzipQ = wildcard
	}
	identityQ, identityExplicit = qualities["identity"]
	if !identityExplicit {
		identityQ = 1
		if hasWildcard && wildcard == 0 {
			identityQ = 0
		}
	}
	return
}

// qvalue is a decimal 0..1 with at most three fractional digits.
func parseEncodingQuality(value string) float64 {
	if value == "" || (value[0] != '0' && value[0] != '1') || len(value) > 5 {
		return 0
	}
	if len(value) > 1 {
		if value[1] != '.' {
			return 0
		}
		for _, digit := range value[2:] {
			if digit < '0' || digit > '9' || (value[0] == '1' && digit != '0') {
				return 0
			}
		}
	}
	quality, err := strconv.ParseFloat(value, 64)
	if err != nil {
		return 0
	}
	return quality
}

func writeJSON(w http.ResponseWriter, status int, value any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(value)
}

func writeJSONError(w http.ResponseWriter, status int, msg string) {
	writeJSON(w, status, map[string]string{"error": msg})
}

func (s *Server) handleAndroidAssetLinks(w http.ResponseWriter, r *http.Request) {
	staticPath := filepath.Join(s.rootDir, "apps", "admin_flutter", "build", "web", ".well-known", "assetlinks.json")
	if info, err := os.Stat(staticPath); err == nil && !info.IsDir() {
		w.Header().Set("Content-Type", "application/json; charset=utf-8")
		http.ServeFile(w, r, staticPath)
		return
	}
	raw := strings.TrimSpace(os.Getenv("ANDROID_SHA256_FINGERPRINTS"))
	if raw == "" {
		writeJSONError(w, http.StatusNotFound, "ANDROID_SHA256_FINGERPRINTS تنظیم نشده است")
		return
	}
	var fingerprints []string
	for _, part := range strings.Split(raw, ",") {
		fp := strings.ToUpper(strings.TrimSpace(part))
		if fp != "" {
			fingerprints = append(fingerprints, fp)
		}
	}
	if len(fingerprints) == 0 {
		writeJSONError(w, http.StatusNotFound, "اثرانگشت SHA-256 معتبری یافت نشد")
		return
	}
	pkg := strings.TrimSpace(os.Getenv("ANDROID_PACKAGE_NAME"))
	if pkg == "" {
		pkg = "com.asanstudio.asan_studio"
	}
	payload := []map[string]any{
		{
			"relation": []string{"delegate_permission/common.handle_all_urls"},
			"target": map[string]any{
				"namespace":                "android_app",
				"package_name":             pkg,
				"sha256_cert_fingerprints": fingerprints,
			},
		},
	}
	w.Header().Set("Cache-Control", "public, max-age=300")
	writeJSON(w, http.StatusOK, payload)
}

func (s *Server) handleAppleAppSiteAssociation(w http.ResponseWriter, r *http.Request) {
	staticPath := filepath.Join(s.rootDir, "apps", "admin_flutter", "build", "web", ".well-known", "apple-app-site-association")
	if info, err := os.Stat(staticPath); err == nil && !info.IsDir() {
		w.Header().Set("Content-Type", "application/json; charset=utf-8")
		http.ServeFile(w, r, staticPath)
		return
	}
	raw := strings.TrimSpace(os.Getenv("APPLE_APP_IDS"))
	if raw == "" {
		writeJSONError(w, http.StatusNotFound, "APPLE_APP_IDS تنظیم نشده است")
		return
	}
	var details []map[string]any
	var appIDs []string
	for _, part := range strings.Split(raw, ",") {
		appID := strings.TrimSpace(part)
		if appID != "" {
			appIDs = append(appIDs, appID)
			details = append(details, map[string]any{
				"appID": appID,
				"paths": []string{"/oauth/callback", "/oauth/callback/"},
			})
		}
	}
	if len(appIDs) == 0 {
		writeJSONError(w, http.StatusNotFound, "شناسه اپلیکیشن iOS معتبری یافت نشد")
		return
	}
	payload := map[string]any{
		"applinks": map[string]any{
			"apps":    []string{},
			"details": details,
		},
		"webcredentials": map[string]any{
			"apps": appIDs,
		},
	}
	w.Header().Set("Cache-Control", "public, max-age=300")
	writeJSON(w, http.StatusOK, payload)
}
