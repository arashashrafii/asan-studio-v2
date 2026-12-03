package httpapi

import (
	"context"
	"io"
	"net/http"
	"strings"
	"time"
)

const cloudflareOAuthPrefix = "/api/cloudflare-oauth/"

func cloudflareOAuthProxy(transport http.RoundTripper) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Cache-Control", "no-store")
		w.Header().Set("X-Content-Type-Options", "nosniff")
		if r.Method != http.MethodPost {
			writeJSONError(w, http.StatusMethodNotAllowed, "فقط درخواست POST برای تبادل OAuth مجاز است")
			return
		}
		endpoint := strings.TrimPrefix(r.URL.Path, cloudflareOAuthPrefix)
		var upstreamPath string
		switch endpoint {
		case "token":
			upstreamPath = "/oauth2/token"
		case "revoke":
			upstreamPath = "/oauth2/revoke"
		default:
			writeJSONError(w, http.StatusNotFound, "مسیر OAuth Cloudflare پشتیبانی نمی‌شود")
			return
		}

		const maxBody = 64 << 10
		if r.ContentLength > maxBody {
			writeJSONError(w, http.StatusRequestEntityTooLarge, "حجم درخواست OAuth بیش از حد مجاز است")
			return
		}

		ctx, cancel := context.WithTimeout(r.Context(), 30*time.Second)
		defer cancel()

		body := http.MaxBytesReader(w, r.Body, maxBody)
		upstream, err := http.NewRequestWithContext(ctx, http.MethodPost, "https://dash.cloudflare.com"+upstreamPath, body)
		if err != nil {
			writeJSONError(w, http.StatusBadGateway, "ساخت درخواست OAuth ناموفق بود")
			return
		}
		contentType := r.Header.Get("Content-Type")
		if contentType == "" {
			contentType = "application/x-www-form-urlencoded; charset=utf-8"
		}
		upstream.ContentLength = r.ContentLength
		upstream.Header.Set("Content-Type", contentType)
		upstream.Header.Set("Accept", "application/json")

		// RoundTrip does not follow redirects or persist credentials.
		response, err := transport.RoundTrip(upstream)
		if err != nil {
			writeJSONError(w, http.StatusBadGateway, "ارتباط سرور با سرویس OAuth Cloudflare برقرار نشد")
			return
		}
		defer response.Body.Close()
		if response.StatusCode >= 300 && response.StatusCode < 400 {
			writeJSONError(w, http.StatusBadGateway, "پاسخ تغییر مسیر OAuth Cloudflare پذیرفته نشد")
			return
		}

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(response.StatusCode)
		_, _ = io.Copy(w, io.LimitReader(response.Body, 1<<20))
	})
}
