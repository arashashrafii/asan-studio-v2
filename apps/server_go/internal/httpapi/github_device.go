package httpapi

import (
	"context"
	"io"
	"mime"
	"net"
	"net/http"
	"net/url"
	"strings"
	"time"
)

func githubDeviceRelay(transport http.RoundTripper) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Cache-Control", "no-store")
		w.Header().Set("X-Content-Type-Options", "nosniff")
		host := r.Host
		if name, _, err := net.SplitHostPort(host); err == nil {
			host = name
		}
		ip := net.ParseIP(strings.Trim(host, "[]"))
		scheme := "http"
		if r.TLS != nil {
			scheme = "https"
		}
		if (host != "localhost" && (ip == nil || !ip.IsLoopback())) ||
			r.Header.Get("Origin") != scheme+"://"+r.Host {
			http.Error(w, "GitHub sign-in requires the local Web origin", http.StatusForbidden)
			return
		}
		if r.Method != http.MethodPost {
			w.Header().Set("Allow", http.MethodPost)
			http.Error(w, "POST required", http.StatusMethodNotAllowed)
			return
		}
		path := strings.TrimPrefix(r.URL.Path, "/api/github-device")
		var keys []string
		switch path {
		case "/login/device/code":
			keys = []string{"client_id", "scope"}
		case "/login/oauth/access_token":
			keys = []string{"client_id", "device_code", "grant_type"}
		default:
			http.NotFound(w, r)
			return
		}

		mediaType, _, _ := mime.ParseMediaType(r.Header.Get("Content-Type"))
		r.Body = http.MaxBytesReader(w, r.Body, 8<<10)
		body, err := io.ReadAll(r.Body)
		form, parseErr := url.ParseQuery(string(body))
		if path == "/login/oauth/access_token" && form.Get("grant_type") == "refresh_token" {
			keys = []string{"client_id", "refresh_token", "grant_type"}
		}
		if err != nil || parseErr != nil || mediaType != "application/x-www-form-urlencoded" ||
			r.URL.RawQuery != "" || !validGitHubDeviceForm(form, keys) {
			http.Error(w, "Invalid GitHub sign-in request", http.StatusBadRequest)
			return
		}

		ctx, cancel := context.WithTimeout(r.Context(), 12*time.Second)
		defer cancel()
		request, err := http.NewRequestWithContext(ctx, http.MethodPost,
			"https://github.com"+path, strings.NewReader(form.Encode()))
		if err != nil {
			http.Error(w, "Could not prepare GitHub sign-in", http.StatusBadGateway)
			return
		}
		request.Header.Set("Accept", "application/json")
		request.Header.Set("Content-Type", "application/x-www-form-urlencoded")
		response, err := transport.RoundTrip(request)
		if err != nil {
			http.Error(w, "Could not contact GitHub", http.StatusBadGateway)
			return
		}
		defer response.Body.Close()
		const limit = 32 << 10
		reply, err := io.ReadAll(io.LimitReader(response.Body, limit+1))
		responseType, _, _ := mime.ParseMediaType(response.Header.Get("Content-Type"))
		if err != nil || len(reply) > limit || responseType != "application/json" ||
			response.StatusCode < 200 || (response.StatusCode >= 300 && response.StatusCode < 400) {
			http.Error(w, "Invalid response from GitHub", http.StatusBadGateway)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(response.StatusCode)
		_, _ = w.Write(reply)
	})
}

func validGitHubDeviceForm(form url.Values, keys []string) bool {
	if len(form) != len(keys) {
		return false
	}
	for _, key := range keys {
		values := form[key]
		if len(values) != 1 || strings.TrimSpace(values[0]) == "" {
			return false
		}
	}
	return (form.Get("scope") == "" || form.Get("scope") == "repo read:user" || form.Get("scope") == "offline_access") &&
		(form.Get("grant_type") == "" || form.Get("grant_type") == "refresh_token" || form.Get("grant_type") == "urn:ietf:params:oauth:grant-type:device_code")
}
