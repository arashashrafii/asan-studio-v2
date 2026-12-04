package httpapi

import (
	"context"
	"errors"
	"io"
	"net/http"
	"net/url"
	"regexp"
	"strings"
	"time"
)

const cloudflarePagesPrefix = "/api/cloudflare-pages/"

var (
	cloudflareProjectsPath     = regexp.MustCompile(`^accounts/[a-zA-Z0-9_-]+/pages/projects$`)
	cloudflareProjectItemPath  = regexp.MustCompile(`^accounts/[a-zA-Z0-9_-]+/pages/projects/[a-zA-Z0-9_-]+$`)
	cloudflareUploadTokenPath  = regexp.MustCompile(`^accounts/[a-zA-Z0-9_-]+/pages/projects/[a-zA-Z0-9_-]+/upload-token$`)
	cloudflareDeploymentsPath  = regexp.MustCompile(`^accounts/[a-zA-Z0-9_-]+/pages/projects/[a-zA-Z0-9_-]+/deployments$`)
	cloudflareDeploymentIdPath = regexp.MustCompile(`^accounts/[a-zA-Z0-9_-]+/pages/projects/[a-zA-Z0-9_-]+/deployments/[a-zA-Z0-9_-]+$`)
)

func cloudflarePagesProxy(transport http.RoundTripper) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Cache-Control", "no-store")
		w.Header().Set("X-Content-Type-Options", "nosniff")
		path := strings.TrimPrefix(r.URL.Path, cloudflarePagesPrefix)
		if !cloudflarePagesRoute(r.Method, path) {
			writeJSONError(w, http.StatusNotFound, "مسیر Cloudflare Pages پشتیبانی نمی‌شود")
			return
		}
		auth := strings.Fields(r.Header.Get("Authorization"))
		if len(auth) != 2 || !strings.EqualFold(auth[0], "Bearer") {
			writeJSONError(w, http.StatusUnauthorized, "ابتدا حساب Cloudflare را متصل کنید")
			return
		}
		target := url.URL{Scheme: "https", Host: "api.cloudflare.com", Path: "/client/v4/" + path}
		if path == "accounts" {
			target.RawQuery = "per_page=50"
		}
		// A 25 MiB asset expands when encoded as base64 in an upload request.
		const maxBody = 48 << 20
		if r.ContentLength > maxBody {
			writeJSONError(w, http.StatusRequestEntityTooLarge, "حجم درخواست Cloudflare بیش از حد مجاز است")
			return
		}
		// Return a gateway timeout before the corresponding browser deadline.
		timeout := 45 * time.Second
		if path == "pages/assets/upload" {
			timeout = 90 * time.Second
			if r.ContentLength > 4<<20 {
				timeout = 4*time.Minute + 30*time.Second
			}
		} else if cloudflareDeploymentsPath.MatchString(path) {
			timeout = 4*time.Minute + 30*time.Second
		}
		ctx, cancel := context.WithTimeout(r.Context(), timeout)
		defer cancel()
		var body io.Reader
		if r.Method == http.MethodPost {
			body = http.MaxBytesReader(w, r.Body, maxBody)
		}
		upstream, err := http.NewRequestWithContext(ctx, r.Method, target.String(), body)
		if err != nil {
			writeJSONError(w, http.StatusBadGateway, "ساخت درخواست Cloudflare ناموفق بود")
			return
		}
		if body != nil {
			upstream.ContentLength = r.ContentLength
			upstream.Header.Set("Content-Type", r.Header.Get("Content-Type"))
		}
		upstream.Header.Set("Authorization", "Bearer "+auth[1])
		upstream.Header.Set("Accept", "application/json")

		// RoundTrip sends a single request and cannot follow redirects with credentials.
		response, err := transport.RoundTrip(upstream)
		if err != nil {
			if errors.Is(err, context.DeadlineExceeded) {
				writeJSONError(w, http.StatusGatewayTimeout, "Cloudflare در مهلت تعیین‌شده پاسخ نداد")
				return
			}
			writeJSONError(w, http.StatusBadGateway, "ارتباط سرور با Cloudflare برقرار نشد")
			return
		}
		defer response.Body.Close()
		if response.StatusCode >= 300 && response.StatusCode < 400 {
			writeJSONError(w, http.StatusBadGateway, "پاسخ تغییر مسیر Cloudflare پذیرفته نشد")
			return
		}

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(response.StatusCode)
		_, _ = io.Copy(w, response.Body)
	})
}

func cloudflarePagesRoute(method, path string) bool {
	switch method {
	case http.MethodGet:
		return path == "accounts" ||
			cloudflareProjectsPath.MatchString(path) ||
			cloudflareProjectItemPath.MatchString(path) ||
			cloudflareUploadTokenPath.MatchString(path) ||
			cloudflareDeploymentIdPath.MatchString(path)
	case http.MethodPost:
		switch path {
		case "pages/assets/check-missing", "pages/assets/upload", "pages/assets/upsert-hashes":
			return true
		default:
			return cloudflareProjectsPath.MatchString(path) || cloudflareDeploymentsPath.MatchString(path)
		}
	default:
		return false
	}
}
