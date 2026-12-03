package httpapi

import (
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

func TestCloudflareOAuthProxy(t *testing.T) {
	for _, tc := range []struct {
		name, method, path, body, upstream string
		upstreamStatus, wantStatus         int
	}{
		{"token exchange", "POST", "token", "grant_type=authorization_code&code=abc", "/oauth2/token", 200, 200},
		{"revoke token", "POST", "revoke", "client_id=pub&token=ref", "/oauth2/revoke", 200, 200},
		{"upstream 400", "POST", "token", "grant_type=refresh_token", "/oauth2/token", 400, 400},
		{"redirect refused", "POST", "token", "grant_type=authorization_code", "/oauth2/token", 302, 502},
		{"get disallowed", "GET", "token", "", "", 0, 405},
		{"unknown endpoint", "POST", "authorize", "x=1", "", 0, 404},
	} {
		t.Run(tc.name, func(t *testing.T) {
			called := false
			transport := cloudflareTestTransport(func(req *http.Request) (*http.Response, error) {
				called = true
				if req.URL.String() != "https://dash.cloudflare.com"+tc.upstream || req.Method != tc.method {
					t.Fatalf("unexpected upstream request: %s %s", req.Method, req.URL)
				}
				if req.Header.Get("Cookie") != "" || req.Header.Get("Origin") != "" {
					t.Fatal("unexpected forwarded headers")
				}
				body, err := io.ReadAll(req.Body)
				if err != nil || string(body) != tc.body {
					t.Fatal("request payload was changed")
				}
				return &http.Response{
					StatusCode: tc.upstreamStatus,
					Header:     http.Header{"Location": {"https://example.com"}, "Set-Cookie": {"ignored"}},
					Body:       io.NopCloser(strings.NewReader(`{"access_token":"tok"}`)),
				}, nil
			})
			req := httptest.NewRequest(tc.method, cloudflareOAuthPrefix+tc.path, strings.NewReader(tc.body))
			req.Header.Set("Cookie", "test=ignored")
			req.Header.Set("Origin", "http://localhost:3000")
			req.Header.Set("Content-Type", "application/x-www-form-urlencoded")
			rec := httptest.NewRecorder()
			cloudflareOAuthProxy(transport).ServeHTTP(rec, req)
			if called != (tc.upstream != "") || rec.Code != tc.wantStatus {
				t.Fatalf("upstream called = %v, status = %d, want %d", called, rec.Code, tc.wantStatus)
			}
			if rec.Header().Get("Cache-Control") != "no-store" || rec.Header().Get("Set-Cookie") != "" || rec.Header().Get("Location") != "" {
				t.Fatal("unexpected response headers")
			}
		})
	}
}
