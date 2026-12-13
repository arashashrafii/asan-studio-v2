package httpapi

import (
	"context"
	"crypto/rand"
	"crypto/subtle"
	"encoding/base64"
	"encoding/json"
	"io"
	"net/http"
	"net/url"
	"os"
	"strings"
	"sync"
	"time"
)

const (
	githubOAuthPrefix = "/api/github-oauth/"
	githubOAuthTTL    = 5 * time.Minute
)

type githubOAuthConfig struct {
	clientID     string
	clientSecret string
	redirectURI  string
	appURL       string
}

func gitHubOAuthConfigFromEnv() githubOAuthConfig {
	return githubOAuthConfig{
		clientID:     strings.TrimSpace(os.Getenv("GITHUB_OAUTH_CLIENT_ID")),
		clientSecret: strings.TrimSpace(os.Getenv("GITHUB_OAUTH_CLIENT_SECRET")),
		redirectURI:  strings.TrimSpace(os.Getenv("GITHUB_OAUTH_REDIRECT_URI")),
		appURL:       strings.TrimSpace(os.Getenv("APP_URL")),
	}
}

type githubOAuthPending struct {
	state     string
	redirect  string
	expiresAt time.Time
}

type githubOAuthSession struct {
	state       string
	accessToken string
	username    string
	expiresAt   time.Time
}

type githubOAuthHandler struct {
	config    githubOAuthConfig
	transport http.RoundTripper
	now       func() time.Time
	mu        sync.Mutex
	pending   map[string]githubOAuthPending
	sessions  map[string]githubOAuthSession
}

func newGitHubOAuthHandler(config githubOAuthConfig, transport http.RoundTripper) *githubOAuthHandler {
	if transport == nil {
		transport = http.DefaultTransport
	}
	h := &githubOAuthHandler{
		config: config, transport: transport, now: time.Now,
		pending: make(map[string]githubOAuthPending), sessions: make(map[string]githubOAuthSession),
	}
	return h
}

func (h *githubOAuthHandler) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	h.serveHTTP(w, r)
}

func (h *githubOAuthHandler) serveHTTP(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Cache-Control", "no-store")
	w.Header().Set("X-Content-Type-Options", "nosniff")
	endpoint := strings.TrimPrefix(r.URL.Path, githubOAuthPrefix)
	switch endpoint {
	case "status":
		if r.Method != http.MethodGet {
			writeJSONError(w, http.StatusMethodNotAllowed, "فقط درخواست GET مجاز است")
			return
		}
		redirectURI := h.callbackURI(r)
		writeJSON(w, http.StatusOK, map[string]any{
			"configured":  h.config.clientID != "" && h.config.clientSecret != "" && redirectURI != "",
			"callbackUrl": redirectURI,
		})
	case "url":
		h.handleURL(w, r)
	case "callback":
		h.handleCallback(w, r)
	case "exchange":
		h.handleExchange(w, r)
	default:
		writeJSONError(w, http.StatusNotFound, "مسیر OAuth گیت‌هاب پشتیبانی نمی‌شود")
	}
}

func (h *githubOAuthHandler) callbackURI(r *http.Request) string {
	callback := h.config.redirectURI
	if callback == "" {
		base := h.config.appURL
		if base == "" {
			scheme := "http"
			if r.TLS != nil || strings.EqualFold(strings.TrimSpace(r.Header.Get("X-Forwarded-Proto")), "https") {
				scheme = "https"
			}
			base = scheme + "://" + r.Host
		}
		u, err := url.Parse(base)
		if err != nil || (u.Scheme != "http" && u.Scheme != "https") || u.Host == "" || u.User != nil {
			return ""
		}
		u.Path = "/api/github-oauth/callback"
		u.RawQuery = ""
		u.Fragment = ""
		callback = u.String()
	}
	u, err := url.Parse(callback)
	if err != nil || (u.Scheme != "http" && u.Scheme != "https") || u.Host == "" || u.User != nil ||
		u.Path != "/api/github-oauth/callback" || u.RawQuery != "" || u.Fragment != "" {
		return ""
	}
	if u.Scheme == "http" && u.Hostname() != "localhost" && u.Hostname() != "127.0.0.1" && u.Hostname() != "::1" {
		return ""
	}
	return u.String()
}

func (h *githubOAuthHandler) handleURL(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		writeJSONError(w, http.StatusMethodNotAllowed, "فقط درخواست GET مجاز است")
		return
	}
	callback := h.callbackURI(r)
	if h.config.clientID == "" || h.config.clientSecret == "" || callback == "" {
		writeJSON(w, http.StatusNotImplemented, map[string]any{
			"error":       "GitHub OAuth is not configured on this server. Set GITHUB_OAUTH_CLIENT_ID, GITHUB_OAUTH_CLIENT_SECRET, and a valid callback URL.",
			"callbackUrl": callback,
		})
		return
	}
	state, err := randomGitHubOAuthValue(32)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "ساخت نشست ورود گیت‌هاب ناموفق بود")
		return
	}
	clientOrigin, err := url.ParseRequestURI("https://github.com/login/oauth/authorize")
	if err != nil { // constant URL; kept defensive for future changes.
		writeJSONError(w, http.StatusInternalServerError, "ساخت نشانی ورود گیت‌هاب ناموفق بود")
		return
	}
	query := clientOrigin.Query()
	query.Set("client_id", h.config.clientID)
	query.Set("redirect_uri", callback)
	query.Set("scope", "repo read:user")
	query.Set("state", state)
	clientOrigin.RawQuery = query.Encode()
	now := h.now()
	h.mu.Lock()
	h.pruneLocked(now)
	if len(h.pending) >= 100 {
		h.mu.Unlock()
		writeJSONError(w, http.StatusTooManyRequests, "درخواست‌های ورود گیت‌هاب زیادی در انتظار هستند؛ کمی بعد دوباره تلاش کنید")
		return
	}
	h.pending[state] = githubOAuthPending{state: state, redirect: callback, expiresAt: now.Add(githubOAuthTTL)}
	h.mu.Unlock()
	writeJSON(w, http.StatusOK, map[string]string{"url": clientOrigin.String(), "state": state})
}

func (h *githubOAuthHandler) handleCallback(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		writeJSONError(w, http.StatusMethodNotAllowed, "فقط درخواست GET مجاز است")
		return
	}
	state := r.URL.Query().Get("state")
	h.mu.Lock()
	pending, ok := h.pending[state]
	if ok && !h.now().Before(pending.expiresAt) {
		delete(h.pending, state)
		ok = false
	} else if ok && subtle.ConstantTimeCompare([]byte(pending.state), []byte(state)) == 1 {
		// Consume state before the upstream exchange so duplicate callback requests
		// cannot create multiple token sessions for the same authorization.
		delete(h.pending, state)
	}
	h.mu.Unlock()
	if !ok || subtle.ConstantTimeCompare([]byte(pending.state), []byte(state)) != 1 {
		h.writeCallbackPage(w, map[string]string{"error": "GitHub sign-in state expired or did not match."})
		return
	}
	if r.URL.Query().Get("error") != "" {
		h.mu.Lock()
		delete(h.pending, state)
		h.mu.Unlock()
		h.writeCallbackPage(w, map[string]string{"error": "GitHub access was denied or cancelled."})
		return
	}
	code := strings.TrimSpace(r.URL.Query().Get("code"))
	if code == "" {
		h.mu.Lock()
		delete(h.pending, state)
		h.mu.Unlock()
		h.writeCallbackPage(w, map[string]string{"error": "GitHub did not return an authorization code."})
		return
	}
	ctx, cancel := context.WithTimeout(r.Context(), 15*time.Second)
	defer cancel()
	form := url.Values{
		"client_id":     {h.config.clientID},
		"client_secret": {h.config.clientSecret},
		"code":          {code},
		"redirect_uri":  {pending.redirect},
	}
	request, err := http.NewRequestWithContext(ctx, http.MethodPost, "https://github.com/login/oauth/access_token", strings.NewReader(form.Encode()))
	if err != nil {
		h.failCallback(w, state, "Could not prepare the GitHub token exchange.")
		return
	}
	request.Header.Set("Accept", "application/json")
	request.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	request.Header.Set("User-Agent", "Asan-Studio")
	response, err := h.transport.RoundTrip(request)
	if err != nil {
		h.failCallback(w, state, "Could not contact GitHub to finish sign-in.")
		return
	}
	defer response.Body.Close()
	var tokenReply struct {
		AccessToken string `json:"access_token"`
	}
	if response.StatusCode < 200 || response.StatusCode >= 300 || json.NewDecoder(io.LimitReader(response.Body, 1<<20)).Decode(&tokenReply) != nil || strings.TrimSpace(tokenReply.AccessToken) == "" {
		h.failCallback(w, state, "GitHub did not authorize this sign-in. Check app configuration and try again.")
		return
	}
	userRequest, err := http.NewRequestWithContext(ctx, http.MethodGet, "https://api.github.com/user", nil)
	if err != nil {
		h.failCallback(w, state, "Could not verify the GitHub account.")
		return
	}
	userRequest.Header.Set("Accept", "application/vnd.github+json")
	userRequest.Header.Set("Authorization", "Bearer "+tokenReply.AccessToken)
	userRequest.Header.Set("X-GitHub-Api-Version", "2022-11-28")
	userRequest.Header.Set("User-Agent", "Asan-Studio")
	userResponse, err := h.transport.RoundTrip(userRequest)
	if err != nil {
		h.failCallback(w, state, "Could not verify the GitHub account.")
		return
	}
	defer userResponse.Body.Close()
	var userReply struct {
		Login string `json:"login"`
	}
	if userResponse.StatusCode < 200 || userResponse.StatusCode >= 300 || json.NewDecoder(io.LimitReader(userResponse.Body, 1<<20)).Decode(&userReply) != nil || strings.TrimSpace(userReply.Login) == "" {
		h.failCallback(w, state, "Could not verify the GitHub account.")
		return
	}
	sessionCode, err := randomGitHubOAuthValue(32)
	if err != nil {
		h.failCallback(w, state, "Could not create a short-lived sign-in session.")
		return
	}
	now := h.now()
	h.mu.Lock()
	h.pruneLocked(now)
	if len(h.sessions) >= 1000 {
		h.mu.Unlock()
		h.writeCallbackPage(w, map[string]string{"error": "Too many sign-in sessions are active. Please try again shortly."})
		return
	}
	h.sessions[sessionCode] = githubOAuthSession{state: state, accessToken: tokenReply.AccessToken, username: userReply.Login, expiresAt: now.Add(2 * time.Minute)}
	h.mu.Unlock()
	h.writeCallbackPage(w, map[string]string{"sessionCode": sessionCode, "state": state})
}

func (h *githubOAuthHandler) handleExchange(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "فقط درخواست POST مجاز است")
		return
	}
	r.Body = http.MaxBytesReader(w, r.Body, 8<<10)
	var input struct {
		SessionCode string `json:"sessionCode"`
		State       string `json:"state"`
	}
	if json.NewDecoder(r.Body).Decode(&input) != nil || strings.TrimSpace(input.SessionCode) == "" || strings.TrimSpace(input.State) == "" {
		writeJSONError(w, http.StatusBadRequest, "نشست ورود گیت‌هاب معتبر نیست")
		return
	}
	h.mu.Lock()
	h.pruneLocked(h.now())
	session, ok := h.sessions[input.SessionCode]
	if ok {
		delete(h.sessions, input.SessionCode)
	}
	h.mu.Unlock()
	if !ok || subtle.ConstantTimeCompare([]byte(session.state), []byte(input.State)) != 1 {
		writeJSONError(w, http.StatusUnauthorized, "نشست ورود گیت‌هاب منقضی شده یا معتبر نیست؛ دوباره تلاش کنید")
		return
	}
	writeJSON(w, http.StatusOK, map[string]string{"accessToken": session.accessToken, "username": session.username})
}

func (h *githubOAuthHandler) failCallback(w http.ResponseWriter, state, message string) {
	h.mu.Lock()
	delete(h.pending, state)
	h.mu.Unlock()
	h.writeCallbackPage(w, map[string]string{"error": message})
}

func (h *githubOAuthHandler) writeCallbackPage(w http.ResponseWriter, payload map[string]string) {
	encoded, _ := json.Marshal(payload)
	w.Header().Set("Content-Type", "text/html; charset=utf-8")
	w.Header().Set("Content-Security-Policy", "default-src 'none'; script-src 'unsafe-inline'; base-uri 'none'; frame-ancestors 'none'")
	w.Header().Set("Referrer-Policy", "no-referrer")
	w.WriteHeader(http.StatusOK)
	_, _ = io.WriteString(w, `<!doctype html><html><head><meta charset="utf-8"><title>GitHub sign-in</title></head><body><p>You can close this window and return to Asan Studio.</p><script>
const payload = `+string(encoded)+`;
const message = JSON.stringify({type:'asan-github-oauth-callback', ...payload});
if (window.opener) window.opener.postMessage(message, window.location.origin);
try { const channel = new BroadcastChannel('asan-github-oauth'); channel.postMessage(message); setTimeout(() => channel.close(), 1000); } catch (_) {}
setTimeout(() => window.close(), 250);
</script></body></html>`)
}

func (h *githubOAuthHandler) pruneLocked(now time.Time) {
	for key, session := range h.sessions {
		if !now.Before(session.expiresAt) {
			delete(h.sessions, key)
		}
	}
	for key, pending := range h.pending {
		if !now.Before(pending.expiresAt) {
			delete(h.pending, key)
		}
	}
}

func randomGitHubOAuthValue(size int) (string, error) {
	value := make([]byte, size)
	if _, err := rand.Read(value); err != nil {
		return "", err
	}
	return base64.RawURLEncoding.EncodeToString(value), nil
}
