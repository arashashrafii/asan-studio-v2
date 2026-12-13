package httpapi

import (
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"net/url"
	"regexp"
	"strings"
	"testing"
	"time"
)

type githubOAuthRoundTripFunc func(*http.Request) (*http.Response, error)

func (fn githubOAuthRoundTripFunc) RoundTrip(r *http.Request) (*http.Response, error) {
	return fn(r)
}

func githubOAuthJSONResponse(status int, body string) *http.Response {
	return &http.Response{
		StatusCode: status,
		Header:     http.Header{"Content-Type": []string{"application/json"}},
		Body:       io.NopCloser(strings.NewReader(body)),
	}
}

func TestGitHubOAuthWebFlowKeepsTokenInShortLivedOneTimeSession(t *testing.T) {
	t.Setenv("GITHUB_OAUTH_CLIENT_ID", "public-client-id")
	t.Setenv("GITHUB_OAUTH_CLIENT_SECRET", "mock-client-secret")
	t.Setenv("GITHUB_OAUTH_REDIRECT_URI", "https://studio.example/api/github-oauth/callback")
	var tokenRequest, userRequest *http.Request
	upstreamRequests := 0
	transport := githubOAuthRoundTripFunc(func(r *http.Request) (*http.Response, error) {
		upstreamRequests++
		switch r.URL.Host + r.URL.Path {
		case "github.com/login/oauth/access_token":
			tokenRequest = r.Clone(r.Context())
			return githubOAuthJSONResponse(http.StatusOK, `{"access_token":"mock-access-token"}`), nil
		case "api.github.com/user":
			userRequest = r.Clone(r.Context())
			return githubOAuthJSONResponse(http.StatusOK, `{"login":"mock-user"}`), nil
		default:
			t.Fatalf("unexpected upstream request: %s", r.URL)
			return nil, nil
		}
	})
	handler := newWebRelayServer(t.TempDir(), transport)
	statusReq := httptest.NewRequest(http.MethodGet, "/api/github-oauth/status", nil)
	statusReq.Host = "studio.example"
	statusRec := httptest.NewRecorder()
	handler.ServeHTTP(statusRec, statusReq)
	if statusRec.Code != http.StatusOK || !strings.Contains(statusRec.Body.String(), `"configured":true`) {
		t.Fatalf("configured status response = %d: %s", statusRec.Code, statusRec.Body.String())
	}

	urlReq := httptest.NewRequest(http.MethodGet, "/api/github-oauth/url?platform=web", nil)
	urlReq.Host = "studio.example"
	urlRec := httptest.NewRecorder()
	handler.ServeHTTP(urlRec, urlReq)
	if urlRec.Code != http.StatusOK {
		t.Fatalf("url status = %d: %s", urlRec.Code, urlRec.Body.String())
	}
	var auth struct {
		URL   string `json:"url"`
		State string `json:"state"`
	}
	if err := json.Unmarshal(urlRec.Body.Bytes(), &auth); err != nil {
		t.Fatal(err)
	}
	parsedAuth, err := url.Parse(auth.URL)
	if err != nil {
		t.Fatal(err)
	}
	if parsedAuth.Host != "github.com" || parsedAuth.Path != "/login/oauth/authorize" ||
		parsedAuth.Query().Get("client_id") != "public-client-id" ||
		parsedAuth.Query().Get("scope") != "repo read:user" ||
		parsedAuth.Query().Get("state") != auth.State ||
		parsedAuth.Query().Get("redirect_uri") != "https://studio.example/api/github-oauth/callback" {
		t.Fatalf("unexpected authorization URL: %s", auth.URL)
	}

	callbackReq := httptest.NewRequest(http.MethodGet, "/api/github-oauth/callback?code=mock-code&state="+url.QueryEscape(auth.State), nil)
	callbackReq.Host = "studio.example"
	callbackRec := httptest.NewRecorder()
	handler.ServeHTTP(callbackRec, callbackReq)
	if callbackRec.Code != http.StatusOK {
		t.Fatalf("callback status = %d", callbackRec.Code)
	}
	if tokenRequest == nil || userRequest == nil {
		t.Fatal("expected token exchange and /user verification")
	}
	if tokenRequest.URL.Host != "github.com" || tokenRequest.URL.Path != "/login/oauth/access_token" {
		t.Fatalf("unexpected token endpoint: %s", tokenRequest.URL)
	}
	if userRequest.Header.Get("Authorization") != "Bearer mock-access-token" {
		t.Fatalf("user request did not use exchanged token")
	}
	if strings.Contains(callbackRec.Body.String(), "mock-access-token") || strings.Contains(callbackRec.Body.String(), "mock-client-secret") {
		t.Fatal("callback page leaked OAuth credentials")
	}
	match := regexp.MustCompile(`const payload = (\{[^;]+\});`).FindStringSubmatch(callbackRec.Body.String())
	if len(match) != 2 {
		t.Fatalf("callback page did not include relay payload: %s", callbackRec.Body.String())
	}
	var payload struct {
		SessionCode string `json:"sessionCode"`
		State       string `json:"state"`
	}
	if err := json.Unmarshal([]byte(match[1]), &payload); err != nil {
		t.Fatal(err)
	}
	if payload.SessionCode == "" || payload.State != auth.State {
		t.Fatalf("invalid callback payload: %+v", payload)
	}
	duplicateCallback := httptest.NewRequest(http.MethodGet, "/api/github-oauth/callback?code=mock-code&state="+url.QueryEscape(auth.State), nil)
	duplicateCallback.Host = "studio.example"
	duplicateRec := httptest.NewRecorder()
	handler.ServeHTTP(duplicateRec, duplicateCallback)
	if upstreamRequests != 2 || !strings.Contains(duplicateRec.Body.String(), "did not match") {
		t.Fatal("duplicate callback must be rejected before another upstream token exchange")
	}
	exchangeBody := `{"sessionCode":"` + payload.SessionCode + `","state":"` + payload.State + `"}`
	exchange := func(body string) *httptest.ResponseRecorder {
		req := httptest.NewRequest(http.MethodPost, "/api/github-oauth/exchange", strings.NewReader(body))
		req.Host = "studio.example"
		req.Header.Set("Origin", "https://studio.example")
		rec := httptest.NewRecorder()
		handler.ServeHTTP(rec, req)
		return rec
	}
	exchangeRec := exchange(exchangeBody)
	if exchangeRec.Code != http.StatusOK || !strings.Contains(exchangeRec.Body.String(), `"accessToken":"mock-access-token"`) || !strings.Contains(exchangeRec.Body.String(), `"username":"mock-user"`) {
		t.Fatalf("unexpected token exchange response %d: %s", exchangeRec.Code, exchangeRec.Body.String())
	}
	if again := exchange(exchangeBody); again.Code != http.StatusUnauthorized {
		t.Fatalf("session code must be one-time, got %d", again.Code)
	}
}

func TestGitHubOAuthEntryPointReportsMissingConfigurationWithoutExposingValues(t *testing.T) {
	t.Setenv("GITHUB_OAUTH_CLIENT_ID", "")
	t.Setenv("GITHUB_OAUTH_CLIENT_SECRET", "")
	t.Setenv("GITHUB_OAUTH_REDIRECT_URI", "")
	t.Setenv("APP_URL", "")
	handler := NewWebRelayServer(t.TempDir())
	statusReq := httptest.NewRequest(http.MethodGet, "/api/github-oauth/status", nil)
	statusReq.Host = "localhost:46219"
	statusRec := httptest.NewRecorder()
	handler.ServeHTTP(statusRec, statusReq)
	if statusRec.Code != http.StatusOK || !strings.Contains(statusRec.Body.String(), `"configured":false`) || !strings.Contains(statusRec.Body.String(), "http://localhost:46219/api/github-oauth/callback") {
		t.Fatalf("unexpected status response %d: %s", statusRec.Code, statusRec.Body.String())
	}
	urlReq := httptest.NewRequest(http.MethodGet, "/api/github-oauth/url?platform=web", nil)
	urlReq.Host = "localhost:46219"
	urlRec := httptest.NewRecorder()
	handler.ServeHTTP(urlRec, urlReq)
	if urlRec.Code != http.StatusNotImplemented || !strings.Contains(urlRec.Body.String(), "GITHUB_OAUTH_CLIENT_SECRET") {
		t.Fatalf("expected actionable unconfigured response, got %d: %s", urlRec.Code, urlRec.Body.String())
	}
}

func TestGitHubOAuthCallbackRejectsStateMismatchAndDenial(t *testing.T) {
	handler := newGitHubOAuthHandler(githubOAuthConfig{
		clientID: "id", clientSecret: "secret", redirectURI: "https://studio.example/api/github-oauth/callback",
	}, githubOAuthRoundTripFunc(func(*http.Request) (*http.Response, error) {
		t.Fatal("denied or state-mismatched OAuth callback must not contact GitHub")
		return nil, nil
	}))
	state, err := randomGitHubOAuthValue(32)
	if err != nil {
		t.Fatal(err)
	}
	h := handler
	h.pending[state] = githubOAuthPending{state: state, redirect: h.config.redirectURI, expiresAt: time.Now().Add(time.Minute)}
	for _, callback := range []string{
		"/api/github-oauth/callback?code=ignored&state=wrong",
		"/api/github-oauth/callback?error=access_denied&state=" + url.QueryEscape(state),
	} {
		req := httptest.NewRequest(http.MethodGet, callback, nil)
		rec := httptest.NewRecorder()
		handler.ServeHTTP(rec, req)
		if rec.Code != http.StatusOK || !strings.Contains(rec.Body.String(), "asan-github-oauth-callback") || strings.Contains(rec.Body.String(), "sessionCode") {
			t.Fatalf("unexpected rejected callback response for %s: %d %s", callback, rec.Code, rec.Body.String())
		}
	}
}

func TestGitHubOAuthSessionExpires(t *testing.T) {
	now := time.Date(2026, 12, 13, 0, 0, 0, 0, time.UTC)
	handler := newGitHubOAuthHandler(githubOAuthConfig{}, nil)
	handler.now = func() time.Time { return now }
	handler.sessions["session"] = githubOAuthSession{state: "state", accessToken: "token", username: "user", expiresAt: now.Add(-time.Second)}
	req := httptest.NewRequest(http.MethodPost, "/api/github-oauth/exchange", strings.NewReader(`{"sessionCode":"session","state":"state"}`))
	rec := httptest.NewRecorder()
	handler.ServeHTTP(rec, req)
	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("expired session returned %d", rec.Code)
	}
}
