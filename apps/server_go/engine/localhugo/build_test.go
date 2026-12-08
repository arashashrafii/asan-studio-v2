package localhugo

import (
	"archive/zip"
	"bytes"
	"encoding/json"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestThemeBundleValidation(t *testing.T) {
	var buffer bytes.Buffer
	zw := zip.NewWriter(&buffer)
	for name, data := range map[string]string{
		"theme.json":                   `{"id":"demo","name":"Demo","version":"1.0.0","studioContractVersion":"1"}`,
		"hugo.json":                    `{"baseURL":"/"}`,
		"layouts/_default/baseof.html": `{{ block "main" . }}{{ end }}`,
	} {
		w, err := zw.Create(name)
		if err != nil {
			t.Fatal(err)
		}
		_, _ = w.Write([]byte(data))
	}
	if err := zw.Close(); err != nil {
		t.Fatal(err)
	}
	dir := t.TempDir()
	if err := extractThemeZip(buffer.Bytes(), dir); err != nil {
		t.Fatalf("valid bundle rejected: %v", err)
	}

	bad := new(bytes.Buffer)
	malicious := zip.NewWriter(bad)
	w, _ := malicious.Create("../escape")
	_, _ = w.Write([]byte("x"))
	_ = malicious.Close()
	if err := extractThemeZip(bad.Bytes(), t.TempDir()); err == nil {
		t.Fatal("path traversal archive accepted")
	}

	// Standard Hugo directory structure variant (hugo.toml + layouts/baseof.html + i18n + data + wrapped root).
	var standardBuf bytes.Buffer
	standardZip := zip.NewWriter(&standardBuf)
	for name, data := range map[string]string{
		"demo-theme-1.0.0/theme.json":          `{"id":"demo","name":"Demo","version":"1.0.0","studioContractVersion":"1","categories":["editorial","portfolio"]}`,
		"demo-theme-1.0.0/hugo.toml":           "baseURL = '/'\ntitle = 'Demo'\n",
		"demo-theme-1.0.0/layouts/baseof.html": `<html><body>{{ block "main" . }}{{ end }}</body></html>`,
		"demo-theme-1.0.0/layouts/home.html":   `{{ define "main" }}<h1>{{ .Site.Title }}</h1>{{ end }}`,
		"demo-theme-1.0.0/data/meta.json":      `{"ok":true}`,
		"demo-theme-1.0.0/i18n/en.toml":        "[hello]\nother = 'Hello'\n",
		"demo-theme-1.0.0/static/robots.txt":   "User-agent: *\n",
	} {
		zwEntry, err := standardZip.Create(name)
		if err != nil {
			t.Fatal(err)
		}
		_, _ = zwEntry.Write([]byte(data))
	}
	if err := standardZip.Close(); err != nil {
		t.Fatal(err)
	}
	standardDir := t.TempDir()
	if err := extractThemeZip(standardBuf.Bytes(), standardDir); err != nil {
		t.Fatalf("standard Hugo directory structure theme rejected: %v", err)
	}
	if _, err := os.Stat(filepath.Join(standardDir, "i18n", "en.toml")); err != nil {
		t.Fatalf("expected unwrapped i18n/en.toml in extracted Hugo theme: %v", err)
	}
}

func TestLocalHugoBuild(t *testing.T) {
	const content = `{
		"site":{"name":"Hugo smoke test","language":"en","direction":"ltr"},
		"pages":[
			{"id":"p1","slug":"about","title":"Published page","published":true,"description":{"source":"manual","value":""},"blocks":[]},
			{"id":"p2","slug":"draft","title":"Draft page","published":false,"description":{"source":"manual","value":""},"blocks":[]}
		]
	}`
	// Two independent exports must work in one app process.
	for range 2 {
		work := t.TempDir()
		if err := os.WriteFile(filepath.Join(work, "content.json"), []byte(content), 0600); err != nil {
			t.Fatal(err)
		}
		media := filepath.Join(work, "public", "media")
		if err := os.MkdirAll(media, 0755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(media, "photo.webp"), []byte("media bytes"), 0600); err != nil {
			t.Fatal(err)
		}
		if err := Build(work); err != nil {
			t.Fatal(err)
		}
		output := filepath.Join(work, "output")
		html, err := os.ReadFile(filepath.Join(output, "about", "index.html"))
		if err != nil || !strings.Contains(string(html), "Published page") {
			t.Fatalf("missing rendered page: %v\n%s", err, html)
		}
		if _, err := os.Stat(filepath.Join(output, "draft", "index.html")); !os.IsNotExist(err) {
			t.Fatalf("draft unexpectedly exported: %v", err)
		}
		if _, err := os.Stat(filepath.Join(output, "studio.json")); !os.IsNotExist(err) {
			t.Fatalf("internal data unexpectedly exported: %v", err)
		}
		if media, err := os.ReadFile(filepath.Join(output, "media", "photo.webp")); err != nil || string(media) != "media bytes" {
			t.Fatalf("missing exported media: %q, %v", media, err)
		}
	}
}

func TestLocalHugoBuildSaraSample(t *testing.T) {
	samplePath := filepath.Join("..", "..", "..", "admin_flutter", "assets", "sample", "sara_rahanjam.json")
	raw, err := os.ReadFile(samplePath)
	if err != nil {
		t.Fatalf("read canonical sample: %v", err)
	}
	work := t.TempDir()
	if err := os.WriteFile(filepath.Join(work, "content.json"), raw, 0600); err != nil {
		t.Fatal(err)
	}
	if err := os.MkdirAll(filepath.Join(work, "public"), 0755); err != nil {
		t.Fatal(err)
	}
	if err := Build(work); err != nil {
		t.Fatalf("build canonical sample with embedded Hugo: %v", err)
	}
	var parsed ContentV2
	if err := json.Unmarshal(raw, &parsed); err != nil {
		t.Fatalf("parse canonical sample: %v", err)
	}
	expectedRoutes := []string{"index.html"}
	for _, p := range parsed.Pages {
		if p.Published && p.Slug != "" && p.Slug != "home" {
			expectedRoutes = append(expectedRoutes, filepath.Join(p.Slug, "index.html"))
		}
	}
	for _, c := range parsed.Collections {
		if c.Slug != "" {
			expectedRoutes = append(expectedRoutes, filepath.Join(c.Slug, "index.html"))
		}
	}
	output := filepath.Join(work, "output")
	for _, rel := range expectedRoutes {
		data, err := os.ReadFile(filepath.Join(output, rel))
		if err != nil {
			t.Fatalf("expected rendered route %s: %v", rel, err)
		}
		if !strings.Contains(string(data), "Sara Rahanjam") {
			t.Fatalf("route %s missing site title", rel)
		}
	}
}

func TestDiscoverThemesAndBuildCorporate(t *testing.T) {
	themes, err := DiscoverThemes()
	if err != nil {
		t.Fatalf("discover themes: %v", err)
	}
	if len(themes) < 2 {
		t.Fatalf("expected at least 2 themes (asan-starter + corporate), got %d", len(themes))
	}
	if themes[0].ID != "asan-starter" {
		t.Fatalf("expected asan-starter first, got %q", themes[0].ID)
	}
	legacyMeta, _, err := ResolveTheme("atelier")
	if err != nil || legacyMeta.ID != "asan-starter" {
		t.Fatalf("expected legacy atelier to resolve to asan-starter, got %q (%v)", legacyMeta.ID, err)
	}
	var corp *ThemeManifest
	for i := range themes {
		if themes[i].ID == "corporate" {
			corp = &themes[i]
			break
		}
	}
	if corp == nil {
		t.Fatalf("corporate theme not discovered")
	}
	if corp.PreviewBase64 == "" || corp.PreviewMime != "image/png" {
		t.Fatalf("expected corporate preview png, got mime=%q len=%d", corp.PreviewMime, len(corp.PreviewBase64))
	}

	samplePath := filepath.Join("..", "..", "..", "admin_flutter", "assets", "sample", "sara_rahanjam.json")
	raw, err := os.ReadFile(samplePath)
	if err != nil {
		t.Fatalf("read canonical sample: %v", err)
	}
	work := t.TempDir()
	if err := os.WriteFile(filepath.Join(work, "content.json"), raw, 0600); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(work, "theme.txt"), []byte("corporate"), 0600); err != nil {
		t.Fatal(err)
	}
	if err := os.MkdirAll(filepath.Join(work, "public"), 0755); err != nil {
		t.Fatal(err)
	}
	if err := Build(work); err != nil {
		t.Fatalf("build with corporate theme: %v", err)
	}
	indexHTML, err := os.ReadFile(filepath.Join(work, "output", "index.html"))
	if err != nil {
		t.Fatal(err)
	}
	rendered := string(indexHTML)
	if !strings.Contains(rendered, "corp-hero") || !strings.Contains(rendered, "#1e40af") {
		t.Fatalf("expected corporate template markup and accent token in rendered index.html")
	}

	badWork := t.TempDir()
	_ = os.WriteFile(filepath.Join(badWork, "content.json"), raw, 0600)
	_ = os.WriteFile(filepath.Join(badWork, "theme.txt"), []byte("nonexistent"), 0600)
	if err := Build(badWork); err == nil {
		t.Fatalf("expected error for unknown theme")
	}
}
