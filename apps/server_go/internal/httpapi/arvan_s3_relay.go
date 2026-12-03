package httpapi

import (
	"context"
	"io"
	"net/http"
	"net/url"
	"regexp"
	"strings"
	"time"
)

const arvanS3ProxyPrefix = "/api/arvan-s3/"

var validArvanEndpointRe = regexp.MustCompile(`^[a-z0-9](?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]*[a-z0-9])?)*\.arvanstorage\.(?:ir|com)$`)

func isAllowedArvanEndpoint(host string) bool {
	cleaned := strings.ToLower(strings.TrimSpace(host))
	return validArvanEndpointRe.MatchString(cleaned)
}

func arvanS3Proxy(transport http.RoundTripper) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Cache-Control", "no-store")
		w.Header().Set("X-Content-Type-Options", "nosniff")

		switch r.Method {
		case http.MethodGet, http.MethodHead, http.MethodPut, http.MethodDelete:
		default:
			writeJSONError(w, http.StatusMethodNotAllowed, "متد HTTP برای ارتباط با فضای ابری آروان مجاز نیست")
			return
		}

		endpoint := strings.ToLower(strings.TrimSpace(r.Header.Get("X-Asan-S3-Endpoint")))
		if !isAllowedArvanEndpoint(endpoint) {
			writeJSONError(w, http.StatusBadRequest, "نشانی سرویس ابر آروان معتبر نیست")
			return
		}

		relPath := strings.TrimPrefix(r.URL.Path, arvanS3ProxyPrefix)
		if strings.Contains(relPath, "..") || strings.Contains(relPath, `\`) {
			writeJSONError(w, http.StatusBadRequest, "مسیر باکت یا فایل آروان نامعتبر است")
			return
		}

		const maxBody = 32 << 20
		if r.ContentLength > maxBody {
			writeJSONError(w, http.StatusRequestEntityTooLarge, "حجم فایل ارسالی بیش از حد مجاز است")
			return
		}

		target := url.URL{
			Scheme:   "https",
			Host:     endpoint,
			Path:     "/" + relPath,
			RawQuery: r.URL.RawQuery,
		}

		ctx, cancel := context.WithTimeout(r.Context(), 3*time.Minute)
		defer cancel()

		var body io.Reader
		if r.Method == http.MethodPut && r.ContentLength != 0 {
			body = http.MaxBytesReader(w, r.Body, maxBody)
		}

		upstream, err := http.NewRequestWithContext(ctx, r.Method, target.String(), body)
		if err != nil {
			writeJSONError(w, http.StatusBadGateway, "ساخت درخواست ابر آروان ناموفق بود")
			return
		}
		if body != nil && r.ContentLength > 0 {
			upstream.ContentLength = r.ContentLength
		}

		for name, values := range r.Header {
			lower := strings.ToLower(name)
			if lower == "authorization" ||
				lower == "content-type" ||
				lower == "content-md5" ||
				strings.HasPrefix(lower, "x-amz-") {
				for _, value := range values {
					upstream.Header.Add(name, value)
				}
			}
		}

		response, err := transport.RoundTrip(upstream)
		if err != nil {
			writeJSONError(w, http.StatusBadGateway, "ارتباط سرور با فضای ابری آروان برقرار نشد")
			return
		}
		defer response.Body.Close()

		if response.StatusCode >= 300 && response.StatusCode < 400 {
			writeJSONError(w, http.StatusBadGateway, "پاسخ تغییر مسیر ابر آروان پذیرفته نشد")
			return
		}

		if ct := response.Header.Get("Content-Type"); ct != "" {
			w.Header().Set("Content-Type", ct)
		}
		if etag := response.Header.Get("ETag"); etag != "" {
			w.Header().Set("ETag", etag)
		}
		w.WriteHeader(response.StatusCode)
		if r.Method != http.MethodHead {
			_, _ = io.Copy(w, io.LimitReader(response.Body, 16<<20))
		}
	})
}
