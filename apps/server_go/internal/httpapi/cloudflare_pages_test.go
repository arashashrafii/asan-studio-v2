package httpapi

import (
	"context"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

type cloudflareTestTransport func(*http.Request) (*http.Response, error)

func (f cloudflareTestTransport) RoundTrip(r *http.Request) (*http.Response, error) {
	return f(r)
}

func TestCloudflarePagesProjectTimeout(t *testing.T) {
	transport := cloudflareTestTransport(func(req *http.Request) (*http.Response, error) {
		return nil, context.DeadlineExceeded
	})
	req := httptest.NewRequest(http.MethodPost, cloudflarePagesPrefix+"accounts/owner/pages/projects", strings.NewReader("{}"))
	req.Header.Set("Authorization", "Bearer test-oauth")
	rec := httptest.NewRecorder()
	cloudflarePagesProxy(transport).ServeHTTP(rec, req)
	if rec.Code != http.StatusGatewayTimeout || !strings.Contains(rec.Body.String(), "Cloudflare") {
		t.Fatalf("status = %d, body = %s", rec.Code, rec.Body.String())
	}
}

func TestCloudflarePagesProxy(t *testing.T) {
	for _, tc := range []struct {
		name, method, path, auth, body, upstream string
		upstreamStatus, wantStatus               int
	}{
		{"accounts", "GET", "accounts?per_page=50", "Bearer test-oauth", "", "/client/v4/accounts?per_page=50", 200, 200},
		{"single project", "GET", "accounts/owner/pages/projects/demo", "Bearer test-oauth", "", "/client/v4/accounts/owner/pages/projects/demo", 200, 200},
		{"deployment status", "GET", "accounts/owner/pages/projects/demo/deployments/dep-1", "Bearer test-oauth", "", "/client/v4/accounts/owner/pages/projects/demo/deployments/dep-1", 200, 200},
		{"asset upload", "POST", "pages/assets/upload", "Bearer test-upload", "[]", "/client/v4/pages/assets/upload", 200, 200},
		{"deployment", "POST", "accounts/owner/pages/projects/demo/deployments", "Bearer test-oauth", "multipart payload", "/client/v4/accounts/owner/pages/projects/demo/deployments", 200, 200},
		{"expired token", "GET", "accounts", "Bearer expired", "", "/client/v4/accounts?per_page=50", 401, 401},
		{"redirect refused", "GET", "accounts", "Bearer test-oauth", "", "/client/v4/accounts?per_page=50", 302, 502},
		{"missing token", "GET", "accounts", "", "", "", 0, 401},
		{"unrelated endpoint", "GET", "user/tokens", "Bearer test-oauth", "", "", 0, 404},
	} {
		t.Run(tc.name, func(t *testing.T) {
			called := false
			transport := cloudflareTestTransport(func(req *http.Request) (*http.Response, error) {
				called = true
				if req.URL.String() != "https://api.cloudflare.com"+tc.upstream || req.Method != tc.method {
					t.Fatalf("unexpected upstream request: %s %s", req.Method, req.URL)
				}
				if req.Header.Get("Authorization") != tc.auth || req.Header.Get("Cookie") != "" || req.Header.Get("Origin") != "" {
					t.Fatal("unexpected forwarded headers")
				}
				if tc.body != "" {
					body, err := io.ReadAll(req.Body)
					if err != nil || string(body) != tc.body || req.Header.Get("Content-Type") != "multipart/form-data; boundary=example" {
						t.Fatal("request payload was changed")
					}
				}
				return &http.Response{
					StatusCode: tc.upstreamStatus,
					Header:     http.Header{"Location": {"https://example.com"}, "Set-Cookie": {"ignored"}},
					Body:       io.NopCloser(strings.NewReader(`{"success":true,"result":[{"id":"owner","name":"Demo"}]}`)),
				}, nil
			})
			req := httptest.NewRequest(tc.method, cloudflarePagesPrefix+tc.path, strings.NewReader(tc.body))
			req.Header.Set("Authorization", tc.auth)
			req.Header.Set("Cookie", "test=ignored")
			req.Header.Set("Origin", "http://localhost:46219")
			req.Header.Set("Content-Type", "multipart/form-data; boundary=example")
			rec := httptest.NewRecorder()
			cloudflarePagesProxy(transport).ServeHTTP(rec, req)
			if called != (tc.upstream != "") || rec.Code != tc.wantStatus {
				t.Fatalf("upstream called = %v, status = %d, want %d", called, rec.Code, tc.wantStatus)
			}
			if rec.Header().Get("Cache-Control") != "no-store" || rec.Header().Get("Set-Cookie") != "" || rec.Header().Get("Location") != "" {
				t.Fatal("unexpected response headers")
			}
			if tc.name == "accounts" && !strings.Contains(rec.Body.String(), `"name":"Demo"`) {
				t.Fatal("account list was lost")
			}
		})
	}
}
