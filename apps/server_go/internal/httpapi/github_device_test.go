package httpapi

import (
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

func TestGitHubDeviceRelay(t *testing.T) {
	calls := 0
	router := newWebRelayServer(t.TempDir(), cloudflareTestTransport(func(r *http.Request) (*http.Response, error) {
		calls++
		if r.Method != "POST" || r.URL.String() != "https://github.com/login/device/code" &&
			r.URL.String() != "https://github.com/login/oauth/access_token" ||
			r.Header.Get("Cookie") != "" || r.Header.Get("Authorization") != "" {
			t.Fatal("unexpected upstream request")
		}
		return &http.Response{
			StatusCode: 200,
			Header:     http.Header{"Content-Type": {"application/json"}},
			Body:       io.NopCloser(strings.NewReader(`{"device_code":"dummy"}`)),
		}, nil
	}))
	const valid = "client_id=dummy&scope=repo+read%3Auser"
	const deviceFlow = "client_id=dummy&scope=offline_access"
	for _, tc := range []struct {
		name, host, origin, method, path, body string
		status                                 int
	}{
		{"same origin", "127.0.0.1:3000", "http://127.0.0.1:3000", "POST", "/login/device/code", valid, 200},
		{"device flow offline access", "localhost", "http://localhost", "POST", "/login/device/code", deviceFlow, 200},
		{"refresh", "localhost", "http://localhost", "POST", "/login/oauth/access_token", "client_id=dummy&grant_type=refresh_token&refresh_token=fixture", 200},
		{"refresh rejects secret", "localhost", "http://localhost", "POST", "/login/oauth/access_token", "client_id=dummy&grant_type=refresh_token&refresh_token=fixture&client_secret=fixture", 400},
		{"foreign origin", "127.0.0.1:3000", "http://localhost:3000", "POST", "/login/device/code", valid, 403},
		{"hosted origin", "example.com", "http://example.com", "POST", "/login/device/code", valid, 403},
		{"method", "localhost", "http://localhost", "GET", "/login/device/code", valid, 405},
		{"unknown path", "localhost", "http://localhost", "POST", "/login/other", valid, 404},
		{"unexpected parameter", "localhost", "http://localhost", "POST", "/login/device/code", valid + "&redirect_uri=example.com", 400},
		{"oversized body", "localhost", "http://localhost", "POST", "/login/device/code", strings.Repeat("a", 8193), 400},
	} {
		t.Run(tc.name, func(t *testing.T) {
			r := httptest.NewRequest(tc.method, "http://"+tc.host+"/api/github-device"+tc.path, strings.NewReader(tc.body))
			r.Header.Set("Origin", tc.origin)
			r.Header.Set("Content-Type", "application/x-www-form-urlencoded")
			r.Header.Set("Cookie", "test=fixture")
			r.Header.Set("Authorization", "Bearer dummy")
			w := httptest.NewRecorder()
			router.ServeHTTP(w, r)
			if w.Code != tc.status || w.Header().Get("Cache-Control") != "no-store" {
				t.Fatalf("got status %d and cache control %q", w.Code, w.Header().Get("Cache-Control"))
			}
		})
	}
	if calls != 3 {
		t.Fatalf("got %d upstream requests, want 3", calls)
	}
}
