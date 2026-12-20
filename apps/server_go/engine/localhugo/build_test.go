package localhugo

import (
	"archive/zip"
	"bytes"
	"encoding/json"
	"os"
	"path/filepath"
	"sort"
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
	if os.Getenv("ASAN_PUBLIC_CI") == "true" {
		t.Skip("private Artist assets are not staged in public CI")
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

func TestDiscoverThemesAndBuildStarter(t *testing.T) {
	themes, err := DiscoverThemes()
	if err != nil {
		t.Fatalf("discover themes: %v", err)
	}
	if len(themes) < 1 {
		t.Fatalf("expected at least 1 theme (asan-starter), got %d", len(themes))
	}
	if themes[0].ID != "asan-starter" {
		t.Fatalf("expected asan-starter first, got %q", themes[0].ID)
	}
	legacyMeta, _, err := ResolveTheme("atelier")
	if err != nil || legacyMeta.ID != "asan-starter" {
		t.Fatalf("expected legacy atelier to resolve to asan-starter, got %q (%v)", legacyMeta.ID, err)
	}
	for _, th := range themes {
		if th.ID == "corporate" {
			t.Fatalf("deleted corporate theme should not be embedded or discovered")
		}
	}
	starter := themes[0]
	if starter.PreviewBase64 == "" || starter.PreviewMime != "image/png" {
		t.Fatalf("expected asan-starter preview png, got mime=%q len=%d", starter.PreviewMime, len(starter.PreviewBase64))
	}

	raw := []byte(`{"site":{"name":"AsanStarter smoke test","language":"en","direction":"ltr"},"pages":[{"id":"about","slug":"about","title":"About","published":true,"blocks":[]}]}`)
	work := t.TempDir()
	if err := os.WriteFile(filepath.Join(work, "content.json"), raw, 0600); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(work, "theme.txt"), []byte("asan-starter"), 0600); err != nil {
		t.Fatal(err)
	}
	if err := os.MkdirAll(filepath.Join(work, "public"), 0755); err != nil {
		t.Fatal(err)
	}
	if err := Build(work); err != nil {
		t.Fatalf("build with asan-starter theme: %v", err)
	}
	indexHTML, err := os.ReadFile(filepath.Join(work, "output", "index.html"))
	if err != nil {
		t.Fatal(err)
	}
	if len(indexHTML) == 0 {
		t.Fatalf("expected non-empty rendered index.html")
	}

	badWork := t.TempDir()
	_ = os.WriteFile(filepath.Join(badWork, "content.json"), raw, 0600)
	_ = os.WriteFile(filepath.Join(badWork, "theme.txt"), []byte("nonexistent"), 0600)
	if err := Build(badWork); err == nil {
		t.Fatalf("expected error for unknown theme")
	}
}

// The AsanStarter demo imported into Studio (parser output with a renamed
// site) must build through embedded Hugo with the demo's theme-static
// images present in the output.
func TestLocalHugoBuildStarterDemo(t *testing.T) {
	const content = `{
		"site":{"name":"My Renamed Site","tagline":"Official bilingual starter theme for Asan Studio with offline assets and dark mode","email":"hello@asanstarter.example","phone":"+98 21 0000 0000","language":"en","direction":"ltr","logo":"/images/logo.svg","favicon":"/favicon.svg"},
		"pages":[
			{"id":"page-home","slug":"home","title":"Official Starter Theme for Fast, Offline-Ready Sites","published":true,"description":{"source":"manual","value":"Official bilingual starter theme for Asan Studio with offline assets and dark mode"},"navTitle":"Home","blocks":[{"type":"collectionView","placementId":"blk-home-collection","collectionId":"col-projects","view":"grid","sort":"manual","limit":6,"heading":"Sample Projects"}]},
			{"id":"page-about","slug":"about","title":"About This Starter Site","published":true,"description":{"source":"manual","value":"Introduction"},"navTitle":"About","blocks":[{"type":"image","placementId":"blk-about-image","media":{"src":"/images/sample-hero.jpg","alt":"AsanStarter clean editorial layout overview","title":"Offline sample illustration — ready to be replaced with your site media"},"align":"center","size":"medium"}]},
			{"id":"page-contact","slug":"contact","title":"Contact","published":true,"description":{"source":"manual","value":"x"},"blocks":[]}
		],
		"collections":[
			{"id":"col-projects","slug":"projects","name":"Projects","kind":"content","listLayout":"grid","loading":"show-more","pageSize":6,"routeBase":"projects","heading":"Sample Projects","fields":[
				{"id":"fld-categories","type":"category","label":"Categories","categories":[{"id":"layout","slug":"layout","name":"Layout"},{"id":"tokens","slug":"tokens","name":"Tokens & Typography"}]},
				{"id":"fld-date","type":"text","label":"Date","format":"plain"},
				{"id":"fld-body","type":"text","label":"Description","format":"plain"},
				{"id":"fld-link","type":"link","label":"Link"}
			]}
		],
		"items":[
			{"id":"item-page-structure","collectionId":"col-projects","slug":"page-structure","published":true,"title":"Page Structure & Blocks","eyebrow":"Sample Projects","coverImage":{"src":"/images/sample-1.jpg","alt":"Sample 1 — Page Structure & Blocks"},"description":{"source":"manual","value":"Sample layout with editorial typography, featured imagery, and clean spacing."},"values":{"fld-categories":["layout"],"fld-date":"2026","fld-body":"Sample layout with editorial typography, featured imagery, and clean spacing.","fld-link":{"href":"/projects/","label":"Back to Sample Projects"}}}
		]
	}`

	// Projection-level contract: branding, hero, heading and eyebrow flow
	// from ContentV2 into the studio data the templates consume.
	var parsed ContentV2
	if err := json.Unmarshal([]byte(content), &parsed); err != nil {
		t.Fatalf("parse demo content: %v", err)
	}
	projection, err := ProjectStudioData(parsed, nil, 2026)
	if err != nil {
		t.Fatalf("project demo content: %v", err)
	}
	siteData := projection.Data["site"].(map[string]any)
	if siteData["logo"] != "/images/logo.svg" || siteData["favicon"] != "/favicon.svg" {
		t.Fatalf("site branding missing from projection: %v", siteData)
	}
	routesData := projection.Data["routes"].(map[string]any)
	homeRoute := routesData["/"].(map[string]any)
	if homeRoute["heroTitle"] != "Official Starter Theme for Fast, Offline-Ready Sites" {
		t.Fatalf("renamed site lost demo hero: %v", homeRoute["heroTitle"])
	}
	if homeRoute["hasHomePage"] != true {
		t.Fatalf("expected preserved home page, got hasHomePage=%v", homeRoute["hasHomePage"])
	}
	itemRoute := routesData["/projects/page-structure/"].(map[string]any)
	if itemRoute["eyebrow"] != "Sample Projects" {
		t.Fatalf("item eyebrow not preserved: %v", itemRoute["eyebrow"])
	}
	navData := projection.Data["nav"].(map[string]any)
	if navData["homeTitle"] != "Home" {
		t.Fatalf("nav home title = %v, want Home", navData["homeTitle"])
	}

	work := t.TempDir()
	if err := os.WriteFile(filepath.Join(work, "content.json"), []byte(content), 0600); err != nil {
		t.Fatal(err)
	}
	if err := os.MkdirAll(filepath.Join(work, "public"), 0755); err != nil {
		t.Fatal(err)
	}
	if err := Build(work); err != nil {
		t.Fatalf("build starter demo content: %v", err)
	}
	output := filepath.Join(work, "output")

	for _, rel := range []string{
		filepath.Join("images", "sample-1.jpg"),
		filepath.Join("images", "sample-hero.jpg"),
		filepath.Join("images", "logo.svg"),
		"favicon.svg",
		"index.html",
		filepath.Join("about", "index.html"),
		filepath.Join("projects", "index.html"),
		filepath.Join("projects", "page-structure", "index.html"),
	} {
		if _, err := os.Stat(filepath.Join(output, rel)); err != nil {
			t.Fatalf("expected demo output file %s: %v", rel, err)
		}
	}

	read := func(rel string) string {
		data, err := os.ReadFile(filepath.Join(output, rel))
		if err != nil {
			t.Fatalf("read %s: %v", rel, err)
		}
		return string(data)
	}

	home := read("index.html")
	for _, want := range []string{
		"Official Starter Theme for Fast, Offline-Ready Sites",
		"Sample Projects",
		"Page Structure &amp; Blocks",
		"/projects/page-structure/",
		"/images/logo.svg",
		"/favicon.svg",
		">Home</a>",
		">Projects</a>",
	} {
		if !strings.Contains(home, want) {
			t.Errorf("home missing %q", want)
		}
	}

	about := read(filepath.Join("about", "index.html"))
	if !strings.Contains(about, "/images/sample-hero.jpg") {
		t.Errorf("about page missing hero image")
	}
	if !strings.Contains(about, "Offline sample illustration") {
		t.Errorf("about page missing image block title/caption")
	}

	listing := read(filepath.Join("projects", "index.html"))
	for _, want := range []string{"Sample Projects", "Layout", "Tokens &amp; Typography", "/images/sample-1.jpg"} {
		if !strings.Contains(listing, want) {
			t.Errorf("projects listing missing %q", want)
		}
	}

	item := read(filepath.Join("projects", "page-structure", "index.html"))
	for _, want := range []string{"Sample Projects", "/images/sample-1.jpg", "Back to Sample Projects", "2026"} {
		if !strings.Contains(item, want) {
			t.Errorf("item page missing %q", want)
		}
	}
}

// Bilingual fixture (issue #26 P4): EN default at root, FA paired variants
// under /fa/. EN contact is deliberately unpaired; the collection uses
// pagination so /page/2/ routes exist in both languages.
const bilingualContent = `{
	"site":{"name":"Bilingual Site","tagline":"Tag","language":"en","defaultLanguage":"en","enabledLanguages":["en","fa"],"direction":"ltr"},
	"pages":[
		{"id":"page-home","slug":"home","title":"English Home Hero","published":true,"description":{"source":"manual","value":""},"navTitle":"Home","language":"en","translationGroupId":"page-home","blocks":[{"type":"collectionView","placementId":"b1","collectionId":"col-projects","view":"grid","sort":"manual","limit":6}]},
		{"id":"page-about","slug":"about","title":"About EN","published":true,"description":{"source":"manual","value":""},"navTitle":"About","language":"en","translationGroupId":"page-about","blocks":[]},
		{"id":"page-contact","slug":"contact","title":"Contact EN only","published":true,"description":{"source":"manual","value":""},"language":"en","translationGroupId":"page-contact","blocks":[]},
		{"id":"page-home-fa","slug":"home","title":"خانهٔ فارسی","published":true,"description":{"source":"manual","value":""},"navTitle":"خانه","language":"fa","translationGroupId":"page-home","blocks":[{"type":"collectionView","placementId":"b1","collectionId":"col-projects-fa","view":"grid","sort":"manual","limit":6}]},
		{"id":"page-about-fa","slug":"about","title":"دربارهٔ فارسی","published":true,"description":{"source":"manual","value":""},"navTitle":"درباره","language":"fa","translationGroupId":"page-about","blocks":[]}
	],
	"collections":[
		{"id":"col-projects","slug":"projects","name":"Projects","kind":"content","listLayout":"grid","loading":"pagination","pageSize":1,"routeBase":"projects","language":"en","translationGroupId":"col-projects","fields":[{"id":"fld-date","type":"text","label":"Date","format":"plain"}]},
		{"id":"col-projects-fa","slug":"projects","name":"نمونه‌ها","kind":"content","listLayout":"grid","loading":"pagination","pageSize":1,"routeBase":"projects","language":"fa","translationGroupId":"col-projects","fields":[{"id":"fld-date","type":"text","label":"Date","format":"plain"}]}
	],
	"items":[
		{"id":"item-one","collectionId":"col-projects","slug":"item-one","published":true,"title":"Item One EN","description":{"source":"manual","value":""},"language":"en","translationGroupId":"item-one","values":{"fld-date":"2026"}},
		{"id":"item-two","collectionId":"col-projects","slug":"item-two","published":true,"title":"Item Two EN","description":{"source":"manual","value":""},"language":"en","translationGroupId":"item-two","values":{"fld-date":"2026"}},
		{"id":"item-one-fa","collectionId":"col-projects-fa","slug":"item-one","published":true,"title":"مورد یکم","description":{"source":"manual","value":""},"language":"fa","translationGroupId":"item-one","values":{"fld-date":"۲۰۲۶"}},
		{"id":"item-two-fa","collectionId":"col-projects-fa","slug":"item-two","published":true,"title":"مورد دوم","description":{"source":"manual","value":""},"language":"fa","translationGroupId":"item-two","values":{"fld-date":"۲۰۲۶"}}
	]
}`

func sortedRouteKeys(data map[string]any) []string {
	routes := data["routes"].(map[string]any)
	keys := make([]string, 0, len(routes))
	for k := range routes {
		keys = append(keys, k)
	}
	sort.Strings(keys)
	return keys
}

func TestMultilingualProjection(t *testing.T) {
	var parsed ContentV2
	if err := json.Unmarshal([]byte(bilingualContent), &parsed); err != nil {
		t.Fatalf("parse bilingual content: %v", err)
	}
	if err := ValidateContentV2(parsed); err != nil {
		t.Fatalf("bilingual fixture must validate: %v", err)
	}
	projection, err := ProjectStudioData(parsed, nil, 2026)
	if err != nil {
		t.Fatalf("project bilingual content: %v", err)
	}
	if !projection.Multilingual {
		t.Fatalf("expected multilingual projection")
	}
	if strings.Join(projection.Languages, ",") != "en,fa" {
		t.Fatalf("languages = %v, want [en fa]", projection.Languages)
	}

	enData := projection.Data
	faData := projection.LanguageData["fa"]
	if faData == nil {
		t.Fatalf("missing fa language data")
	}
	// Default language at root; FA under /fa/, including pagination.
	wantEN := []string{"/", "/about/", "/contact/", "/home/", "/projects/", "/projects/item-one/", "/projects/item-two/", "/projects/page/2/"}
	wantFA := []string{"/fa/", "/fa/about/", "/fa/home/", "/fa/projects/", "/fa/projects/item-one/", "/fa/projects/item-two/", "/fa/projects/page/2/"}
	if got := strings.Join(sortedRouteKeys(enData), ","); got != strings.Join(wantEN, ",") {
		t.Fatalf("en routes = %s, want %s", got, strings.Join(wantEN, ","))
	}
	if got := strings.Join(sortedRouteKeys(faData), ","); got != strings.Join(wantFA, ",") {
		t.Fatalf("fa routes = %s, want %s (missing fa variant must be omitted, e.g. contact)", got, strings.Join(wantFA, ","))
	}

	// Per-language site/nav/lang/dir.
	enSite := enData["site"].(map[string]any)
	if enSite["language"] != "en" || enSite["direction"] != "ltr" {
		t.Fatalf("en site = %v", enSite)
	}
	faSite := faData["site"].(map[string]any)
	if faSite["language"] != "fa" || faSite["direction"] != "rtl" {
		t.Fatalf("fa site = %v", faSite)
	}
	navSlugs := func(data map[string]any) string {
		pages := data["nav"].(map[string]any)["pages"].([]map[string]string)
		out := make([]string, 0, len(pages))
		for _, p := range pages {
			out = append(out, p["slug"])
		}
		return strings.Join(out, ",")
	}
	if got := navSlugs(enData); got != "about,projects,contact" {
		t.Fatalf("en nav slugs = %s", got)
	}
	if got := navSlugs(faData); got != "fa/about,fa/projects" {
		t.Fatalf("fa nav slugs = %s (contact has no fa variant)", got)
	}
	if got := faData["nav"].(map[string]any)["homeTitle"]; got != "خانه" {
		t.Fatalf("fa home nav title = %v", got)
	}

	// Alternate links only for paired published variants.
	enRoutes := enData["routes"].(map[string]any)
	aboutEN := enRoutes["/about/"].(map[string]any)
	trs, _ := aboutEN["translations"].([]any)
	if len(trs) != 1 {
		t.Fatalf("en about translations = %v, want one fa alternate", aboutEN["translations"])
	}
	if first := trs[0].(map[string]any); first["language"] != "fa" || first["url"] != "/fa/about/" {
		t.Fatalf("en about alternate = %v", first)
	}
	if _, ok := enRoutes["/contact/"].(map[string]any)["translations"]; ok {
		t.Fatalf("unpaired contact must not advertise alternates")
	}
	faRoutes := faData["routes"].(map[string]any)
	faAbout := faRoutes["/fa/about/"].(map[string]any)
	if faAbout["pageTitle"] != "دربارهٔ فارسی" {
		t.Fatalf("fa about pageTitle = %v", faAbout["pageTitle"])
	}

	// Item + pagination hrefs stay inside their language prefix.
	faItem := faRoutes["/fa/projects/item-one/"].(map[string]any)
	if faItem["backHref"] != "/fa/projects/" || faItem["nextItemHref"] != "/fa/projects/item-two/" {
		t.Fatalf("fa item hrefs = back %v next %v", faItem["backHref"], faItem["nextItemHref"])
	}
	faListing := faRoutes["/fa/projects/"].(map[string]any)["listing"].(map[string]any)
	cards := faListing["cards"].([]any)
	if href := cards[0].(map[string]any)["href"]; href != "/fa/projects/item-one/" {
		t.Fatalf("fa listing card href = %v", href)
	}
	pagination := faListing["pagination"].(map[string]any)
	if pagination["nextHref"] != "/fa/projects/page/2/" {
		t.Fatalf("fa pagination nextHref = %v", pagination["nextHref"])
	}

	// Staged filenames are language-suffixed only in multilingual mode.
	foundFA := false
	for _, p := range projection.Pages {
		if p.RouteKey == "/fa/about/" {
			foundFA = true
			if p.Filename != filepath.Join("pages", "about.fa.md") {
				t.Fatalf("fa about filename = %s", p.Filename)
			}
			if p.TranslationKey != "page-about" {
				t.Fatalf("fa about translationKey = %q, want page-about", p.TranslationKey)
			}
		}
		if p.Filename == filepath.Join("pages", "about.md") && p.Lang != "en" {
			t.Fatalf("en about filename = %s lang %s", p.Filename, p.Lang)
		}
	}
	if !foundFA {
		t.Fatalf("missing fa about route meta")
	}
}

func TestMultilingualBuild(t *testing.T) {
	work := t.TempDir()
	if err := os.WriteFile(filepath.Join(work, "content.json"), []byte(bilingualContent), 0600); err != nil {
		t.Fatal(err)
	}
	if err := os.MkdirAll(filepath.Join(work, "public"), 0755); err != nil {
		t.Fatal(err)
	}
	if err := Build(work); err != nil {
		t.Fatalf("build bilingual content: %v", err)
	}
	output := filepath.Join(work, "output")
	read := func(rel string) string {
		t.Helper()
		data, err := os.ReadFile(filepath.Join(output, rel))
		if err != nil {
			t.Fatalf("expected output %s: %v", rel, err)
		}
		return string(data)
	}
	for _, rel := range []string{
		"index.html",
		filepath.Join("about", "index.html"),
		filepath.Join("contact", "index.html"),
		filepath.Join("projects", "index.html"),
		filepath.Join("projects", "page", "2", "index.html"),
		filepath.Join("projects", "item-one", "index.html"),
		filepath.Join("fa", "index.html"),
		filepath.Join("fa", "about", "index.html"),
		filepath.Join("fa", "projects", "index.html"),
		filepath.Join("fa", "projects", "page", "2", "index.html"),
		filepath.Join("fa", "projects", "item-one", "index.html"),
	} {
		read(rel)
	}
	if _, err := os.Stat(filepath.Join(output, "fa", "contact", "index.html")); !os.IsNotExist(err) {
		t.Fatalf("unpaired fa contact must be omitted, stat err = %v", err)
	}

	enHome := read("index.html")
	if !strings.Contains(enHome, `<html lang="en" dir="ltr">`) {
		t.Fatalf("en home html attrs missing")
	}
	faHome := read(filepath.Join("fa", "index.html"))
	if !strings.Contains(faHome, `<html lang="fa" dir="rtl">`) {
		t.Fatalf("fa home must render lang=fa dir=rtl:\n%.400s", faHome)
	}
	for _, want := range []string{"خانهٔ فارسی", `href="/fa/about/"`} {
		if !strings.Contains(faHome, want) {
			t.Errorf("fa home missing %q", want)
		}
	}
	enAbout := read(filepath.Join("about", "index.html"))
	for _, want := range []string{">About</a>", `href="/fa/about/"`, "فارسی"} {
		if !strings.Contains(enAbout, want) {
			t.Errorf("en about missing %q (nav/switcher/alternate)", want)
		}
	}
	faAbout := read(filepath.Join("fa", "about", "index.html"))
	for _, want := range []string{"دربارهٔ فارسی", `href="/fa/projects/"`, `href="/about/"`} {
		if !strings.Contains(faAbout, want) {
			t.Errorf("fa about missing %q", want)
		}
	}
	faListing := read(filepath.Join("fa", "projects", "index.html"))
	if !strings.Contains(faListing, "/fa/projects/item-one/") {
		t.Errorf("fa listing missing prefixed item href")
	}
	if !strings.Contains(faListing, "/fa/projects/page/2/") {
		t.Errorf("fa listing missing prefixed pagination href")
	}
}

func TestSingleLanguageProjectionUnchanged(t *testing.T) {
	const legacy = `{
		"site":{"name":"Legacy","language":"en","direction":"ltr"},
		"pages":[{"id":"p1","slug":"about","title":"About","published":true,"description":{"source":"manual","value":""},"blocks":[]}]
	}`
	var parsed ContentV2
	if err := json.Unmarshal([]byte(legacy), &parsed); err != nil {
		t.Fatal(err)
	}
	projection, err := ProjectStudioData(parsed, nil, 2026)
	if err != nil {
		t.Fatal(err)
	}
	if projection.Multilingual {
		t.Fatalf("legacy untagged content must stay single-language")
	}
	for _, p := range projection.Pages {
		if strings.Contains(p.Filename, ".en.") || p.Lang != "en" && p.Lang != "" {
			t.Fatalf("single-language filename/lang changed: %+v", p)
		}
		if p.TranslationKey != "" {
			t.Fatalf("single-language staging must not set translationKey: %+v", p)
		}
	}
	if got := strings.Join(sortedRouteKeys(projection.Data), ","); !strings.Contains(got, "/about/") || strings.Contains(got, "/en/") {
		t.Fatalf("legacy routes changed: %s", got)
	}
}

func TestItemLanguageMatchesCollection(t *testing.T) {
	raw := `{"site":{"name":"S","language":"en","enabledLanguages":["en","fa"]},"collections":[{"id":"projects","slug":"projects","name":"Projects"}],"items":[{"id":"project","collectionId":"projects","slug":"project","title":"Project","published":true,"language":"fa"}]}`
	var content ContentV2
	if err := json.Unmarshal([]byte(raw), &content); err != nil {
		t.Fatal(err)
	}
	if err := ValidateContentV2(content); err == nil || !strings.Contains(err.Error(), "items.0.language") {
		t.Fatalf("expected item language validation error, got %v", err)
	}

	content.Items[0].Language = ""
	if err := ValidateContentV2(content); err != nil {
		t.Fatalf("expected inherited default language to match, got %v", err)
	}
}

func TestMultilingualValidation(t *testing.T) {
	cases := map[string]string{
		"duplicate variant":           `{"site":{"name":"S","language":"en","enabledLanguages":["en","fa"]},"pages":[{"id":"p1","slug":"about","title":"A","published":true,"language":"en","translationGroupId":"g1"},{"id":"p2","slug":"about-2","title":"B","published":true,"language":"en","translationGroupId":"g1"}]}`,
		"default not enabled":         `{"site":{"name":"S","language":"en","enabledLanguages":["fa"]},"pages":[]}`,
		"malformed site tag":          `{"site":{"name":"S","language":"en","enabledLanguages":["en","x"]},"pages":[]}`,
		"malformed record tag":        `{"site":{"name":"S","language":"en","enabledLanguages":["en","fa"]},"pages":[{"id":"p1","slug":"about","title":"A","published":true,"language":"not a tag"}]}`,
		"record language not enabled": `{"site":{"name":"S","language":"en","enabledLanguages":["en","fa"]},"pages":[{"id":"p1","slug":"about","title":"A","published":true,"language":"ar"}]}`,
	}
	for name, raw := range cases {
		var parsed ContentV2
		if err := json.Unmarshal([]byte(raw), &parsed); err != nil {
			t.Fatalf("%s: parse: %v", name, err)
		}
		if err := ValidateContentV2(parsed); err == nil {
			t.Errorf("%s: expected validation error", name)
		}
	}
	// Paired variants (same group + slug, different languages) validate.
	var okParsed ContentV2
	if err := json.Unmarshal([]byte(bilingualContent), &okParsed); err != nil {
		t.Fatal(err)
	}
	if err := ValidateContentV2(okParsed); err != nil {
		t.Errorf("paired variants must validate: %v", err)
	}
}
