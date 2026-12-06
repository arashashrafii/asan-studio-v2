package localhugo

import (
	"encoding/base64"
	"encoding/json"
	"fmt"
	"io/fs"
	"path"
	"sort"
	"strings"

	"asan-studio/site"
)

const DefaultThemeID = "atelier"

// ThemeManifest describes a Hugo theme packaged under apps/site/themes/<id>.
type ThemeManifest struct {
	ID            string            `json:"id"`
	Name          string            `json:"name"`
	Version       string            `json:"version"`
	Description   string            `json:"description,omitempty"`
	Preview       string            `json:"preview,omitempty"`
	PreviewMime   string            `json:"previewMime,omitempty"`
	PreviewBase64 string            `json:"previewBase64,omitempty"`
	Tokens        map[string]string `json:"tokens,omitempty"`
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
	if _, err := fs.Stat(themeFS, "hugo.json"); err != nil {
		return false
	}
	if _, err := fs.Stat(themeFS, "layouts/_default/baseof.html"); err != nil {
		return false
	}
	return true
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
			ID:      dirName,
			Name:    strings.ToUpper(dirName[:1]) + dirName[1:],
			Version: "1.0.0",
			Tokens:  defaultThemeTokens(),
		}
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
				manifest.Preview = strings.TrimSpace(parsed.Preview)
				for k, v := range parsed.Tokens {
					if strings.TrimSpace(v) != "" {
						manifest.Tokens[k] = strings.TrimSpace(v)
					}
				}
			}
		}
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

// ResolveTheme looks up a discovered Hugo theme by id (defaulting to atelier).
func ResolveTheme(themeID string) (ThemeManifest, fs.FS, error) {
	id := strings.TrimSpace(themeID)
	if id == "" {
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
