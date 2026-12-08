package localhugo

import (
	"archive/zip"
	"bytes"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"io"
	"io/fs"
	"os"
	"path"
	"path/filepath"
	"sort"
	"strings"

	"asan-studio/site"
)

const ThemeContractVersion = "1"

func hasHugoConfigFile(themeFS fs.FS) bool {
	for _, cfg := range []string{
		"hugo.json",
		"hugo.toml",
		"hugo.yaml",
		"hugo.yml",
		"config.json",
		"config.toml",
		"config.yaml",
		"config.yml",
		"theme.toml",
	} {
		if info, err := fs.Stat(themeFS, cfg); err == nil && !info.IsDir() {
			return true
		}
	}
	if info, err := fs.Stat(themeFS, "config"); err == nil && info.IsDir() {
		found := false
		_ = fs.WalkDir(themeFS, "config", func(p string, d fs.DirEntry, err error) error {
			if err != nil || d.IsDir() {
				return nil
			}
			ext := strings.ToLower(path.Ext(p))
			if ext == ".toml" || ext == ".yaml" || ext == ".yml" || ext == ".json" {
				found = true
				return fs.SkipAll
			}
			return nil
		})
		if found {
			return true
		}
	}
	return false
}

func readThemeManifest(themeFS fs.FS) (ThemeManifest, error) {
	var m ThemeManifest
	raw, err := fs.ReadFile(themeFS, "theme.json")
	if err != nil {
		return m, fmt.Errorf("theme.json is required: %w", err)
	}
	if err := json.Unmarshal(raw, &m); err != nil {
		return m, fmt.Errorf("invalid theme.json: %w", err)
	}
	if !slugRegExp.MatchString(m.ID) || strings.TrimSpace(m.Name) == "" || strings.TrimSpace(m.Version) == "" || m.ContractVersion != ThemeContractVersion {
		return m, fmt.Errorf("theme manifest is missing required fields or uses an incompatible Studio contract")
	}
	if !hasHugoLayoutFiles(themeFS) {
		return m, fmt.Errorf("theme archive lacks standard Hugo configuration or layouts/ templates")
	}
	m.Compatible, m.Status = true, "installed"
	return m, nil
}

func singleZipRootPrefix(files []*zip.File) string {
	common := ""
	hasRootFile := false
	for _, f := range files {
		clean := strings.TrimSuffix(f.Name, "/")
		if clean == "" || path.Clean(clean) != clean || strings.HasPrefix(clean, "../") || clean == ".." || path.IsAbs(clean) || strings.Contains(clean, "\\") {
			return ""
		}
		if !strings.Contains(clean, "/") {
			if !f.FileInfo().IsDir() {
				hasRootFile = true
				break
			}
			if common == "" {
				common = clean
			} else if common != clean {
				return ""
			}
			continue
		}
		top, _, _ := strings.Cut(clean, "/")
		if common == "" {
			common = top
		} else if common != top {
			return ""
		}
	}
	if hasRootFile || common == "" {
		return ""
	}
	// Do not strip standard Hugo directories if archive is already rooted at theme root.
	switch common {
	case "archetypes", "assets", "config", "content", "data", "i18n", "layouts", "static":
		return ""
	}
	return common + "/"
}

// extractThemeZip safely extracts a bundle whose contents are rooted at the theme directory
// (or inside a single top-level wrapper folder following Hugo theme repository conventions).
func extractThemeZip(raw []byte, destination string) error {
	zr, err := zip.NewReader(bytes.NewReader(raw), int64(len(raw)))
	if err != nil {
		return fmt.Errorf("invalid ZIP: %w", err)
	}
	rootPrefix := singleZipRootPrefix(zr.File)
	var total int64
	for _, f := range zr.File {
		rawName := strings.TrimSuffix(f.Name, "/")
		if rawName == "" || path.Clean(rawName) != rawName || strings.HasPrefix(rawName, "../") || rawName == ".." || path.IsAbs(rawName) || strings.Contains(rawName, "\\") {
			return fmt.Errorf("unsafe archive path %q", f.Name)
		}
		name := rawName
		if rootPrefix != "" {
			if rawName+"/" == rootPrefix {
				continue
			}
			name = strings.TrimPrefix(rawName, rootPrefix)
			if name == "" {
				continue
			}
		}
		out := filepath.Join(destination, filepath.FromSlash(name))
		if !strings.HasPrefix(out, destination+string(os.PathSeparator)) {
			return fmt.Errorf("unsafe archive path %q", f.Name)
		}
		if f.FileInfo().IsDir() {
			if err := os.MkdirAll(out, 0755); err != nil {
				return err
			}
			continue
		}
		total += int64(f.UncompressedSize64)
		if total > 128<<20 || f.UncompressedSize64 > 64<<20 {
			return fmt.Errorf("theme archive exceeds 128 MiB extracted size")
		}
		r, err := f.Open()
		if err != nil {
			return err
		}
		if err := os.MkdirAll(filepath.Dir(out), 0755); err != nil {
			r.Close()
			return err
		}
		w, err := os.OpenFile(out, os.O_CREATE|os.O_TRUNC|os.O_WRONLY, 0644)
		if err != nil {
			r.Close()
			return err
		}
		written, copyErr := io.Copy(w, io.LimitReader(r, (64<<20)+1))
		closeErr := w.Close()
		r.Close()
		if copyErr != nil {
			return copyErr
		}
		if closeErr != nil {
			return closeErr
		}
		if written > 64<<20 {
			return fmt.Errorf("theme archive file exceeds 64 MiB: %s", f.Name)
		}
	}
	_, err = readThemeManifest(os.DirFS(destination))
	return err
}

const DefaultThemeID = "asan-starter"

// ThemeManifest describes a Hugo theme packaged under apps/site/themes/<id>.
type ThemeManifest struct {
	ID              string            `json:"id"`
	Name            string            `json:"name"`
	Version         string            `json:"version"`
	Description     string            `json:"description,omitempty"`
	Category        string            `json:"category,omitempty"`
	Categories      []string          `json:"categories,omitempty"`
	ContractVersion string            `json:"studioContractVersion,omitempty"`
	Bundle          string            `json:"bundle,omitempty"`
	Sample          string            `json:"sample,omitempty"`
	Compatible      bool              `json:"compatible"`
	Status          string            `json:"status,omitempty"`
	Error           string            `json:"error,omitempty"`
	Preview         string            `json:"preview,omitempty"`
	PreviewMime     string            `json:"previewMime,omitempty"`
	PreviewBase64   string            `json:"previewBase64,omitempty"`
	Tokens          map[string]string `json:"tokens,omitempty"`
}

func defaultThemeTokens() map[string]string {
	return map[string]string{
		"background": "#f5f2eb",
		"foreground": "#272b27",
		"accent":     "#9b4937",
	}
}

func mimeForPreviewName(name string) string {
	switch strings.ToLower(path.Ext(name)) {
	case ".png":
		return "image/png"
	case ".jpg", ".jpeg":
		return "image/jpeg"
	case ".webp":
		return "image/webp"
	case ".svg":
		return "image/svg+xml"
	default:
		return ""
	}
}

func readThemePreview(themeFS fs.FS, declared string) (string, string) {
	candidates := make([]string, 0, 5)
	if trimmed := strings.TrimPrefix(strings.TrimSpace(declared), "/"); trimmed != "" && !strings.Contains(trimmed, "..") {
		candidates = append(candidates, trimmed)
	}
	candidates = append(candidates, "preview.png", "preview.jpg", "preview.webp", "static/preview.png")
	for _, candidate := range candidates {
		mime := mimeForPreviewName(candidate)
		if mime == "" {
			continue
		}
		bytes, err := fs.ReadFile(themeFS, candidate)
		if err != nil || len(bytes) == 0 {
			continue
		}
		return mime, base64.StdEncoding.EncodeToString(bytes)
	}
	return "", ""
}

func hasHugoLayoutFiles(themeFS fs.FS) bool {
	if !hasHugoConfigFile(themeFS) {
		return false
	}
	if info, err := fs.Stat(themeFS, "layouts"); err != nil || !info.IsDir() {
		return false
	}
	for _, entry := range []string{
		"layouts/_default/baseof.html",
		"layouts/baseof.html",
		"layouts/home.html",
		"layouts/index.html",
		"layouts/_default/home.html",
		"layouts/_default/list.html",
		"layouts/_default/single.html",
	} {
		if info, err := fs.Stat(themeFS, entry); err == nil && !info.IsDir() {
			return true
		}
	}
	hasHTML := false
	_ = fs.WalkDir(themeFS, "layouts", func(p string, d fs.DirEntry, err error) error {
		if err != nil || d.IsDir() {
			return nil
		}
		if strings.EqualFold(path.Ext(p), ".html") {
			hasHTML = true
			return fs.SkipAll
		}
		return nil
	})
	return hasHTML
}

// DiscoverThemes scans embedded Hugo theme directories under themes/.
func DiscoverThemes() ([]ThemeManifest, error) {
	entries, err := fs.ReadDir(site.Themes, "themes")
	if err != nil {
		return nil, fmt.Errorf("read embedded themes: %w", err)
	}

	themes := make([]ThemeManifest, 0, len(entries))
	for _, entry := range entries {
		if !entry.IsDir() {
			continue
		}
		dirName := entry.Name()
		if !slugRegExp.MatchString(dirName) {
			continue
		}
		themeFS, err := site.ThemeFS(dirName)
		if err != nil || !hasHugoLayoutFiles(themeFS) {
			continue
		}

		manifest := ThemeManifest{
			ID:              dirName,
			Name:            strings.ToUpper(dirName[:1]) + dirName[1:],
			Version:         "1.0.0",
			Tokens:          defaultThemeTokens(),
			Category:        "عمومی",
			ContractVersion: ThemeContractVersion,
		}
		manifest.Compatible = true
		manifest.Status = "installed"
		if raw, err := fs.ReadFile(themeFS, "theme.json"); err == nil {
			var parsed ThemeManifest
			if err := json.Unmarshal(raw, &parsed); err == nil {
				if strings.TrimSpace(parsed.ID) != "" {
					manifest.ID = strings.TrimSpace(parsed.ID)
				}
				if strings.TrimSpace(parsed.Name) != "" {
					manifest.Name = strings.TrimSpace(parsed.Name)
				}
				if strings.TrimSpace(parsed.Version) != "" {
					manifest.Version = strings.TrimSpace(parsed.Version)
				}
				manifest.Description = strings.TrimSpace(parsed.Description)
				manifest.Category = strings.TrimSpace(parsed.Category)
				if len(parsed.Categories) > 0 {
					manifest.Categories = parsed.Categories
					if manifest.Category == "" {
						manifest.Category = strings.TrimSpace(parsed.Categories[0])
					}
				}
				manifest.ContractVersion = strings.TrimSpace(parsed.ContractVersion)
				manifest.Bundle = strings.TrimSpace(parsed.Bundle)
				manifest.Sample = strings.TrimSpace(parsed.Sample)
				manifest.Preview = strings.TrimSpace(parsed.Preview)
				for k, v := range parsed.Tokens {
					if strings.TrimSpace(v) != "" {
						manifest.Tokens[k] = strings.TrimSpace(v)
					}
				}
			}
		}
		manifest.Compatible = true
		manifest.Status = "installed"
		manifest.PreviewMime, manifest.PreviewBase64 = readThemePreview(themeFS, manifest.Preview)
		themes = append(themes, manifest)
	}

	sort.Slice(themes, func(i, j int) bool {
		if themes[i].ID == DefaultThemeID {
			return true
		}
		if themes[j].ID == DefaultThemeID {
			return false
		}
		return themes[i].ID < themes[j].ID
	})
	return themes, nil
}

// ResolveTheme looks up a discovered Hugo theme by id (defaulting to asan-starter).
// Legacy "atelier" theme IDs map cleanly to DefaultThemeID so older sites continue building.
func ResolveTheme(themeID string) (ThemeManifest, fs.FS, error) {
	id := strings.TrimSpace(themeID)
	if id == "" || id == "atelier" {
		id = DefaultThemeID
	}
	if !slugRegExp.MatchString(id) {
		return ThemeManifest{}, nil, fmt.Errorf("invalid theme id %q", themeID)
	}
	themes, err := DiscoverThemes()
	if err != nil {
		return ThemeManifest{}, nil, err
	}
	for _, t := range themes {
		if t.ID == id {
			themeFS, err := site.ThemeFS(t.ID)
			if err != nil {
				return ThemeManifest{}, nil, err
			}
			return t, themeFS, nil
		}
	}
	return ThemeManifest{}, nil, fmt.Errorf("unknown Hugo theme %q", id)
}

// ThemesCatalogJSON serializes all discovered Hugo themes.
func ThemesCatalogJSON() ([]byte, error) {
	themes, err := DiscoverThemes()
	if err != nil {
		return nil, err
	}
	return json.Marshal(themes)
}
