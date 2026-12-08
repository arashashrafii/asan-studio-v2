// Package localhugo builds a site with the embedded Hugo engine.
package localhugo

import (
	"encoding/json"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"time"

	"github.com/gohugoio/hugo/config"
	"github.com/gohugoio/hugo/config/allconfig"
	"github.com/gohugoio/hugo/deps"
	"github.com/gohugoio/hugo/hugofs"
	"github.com/gohugoio/hugo/hugolib"
)

var buildMutex sync.Mutex

// Build renders the content and media staged in workDir into its output directory.
// Optional workDir/theme.txt selects an installed Hugo theme (defaults to asan-starter).
func Build(workDir string) error {
	buildMutex.Lock()
	defer buildMutex.Unlock()

	raw, err := os.ReadFile(filepath.Join(workDir, "content.json"))
	if err != nil {
		return err
	}
	var content ContentV2
	if err := json.Unmarshal(raw, &content); err != nil {
		return err
	}
	if err := ValidateContentV2(content); err != nil {
		return err
	}

	selectedThemeID := DefaultThemeID
	if themeBytes, err := os.ReadFile(filepath.Join(workDir, "theme.txt")); err == nil {
		if trimmed := strings.TrimSpace(string(themeBytes)); trimmed != "" {
			selectedThemeID = trimmed
		}
	}
	themeMeta, themeFS, err := ResolveTheme(selectedThemeID)
	if rawTheme, readErr := os.ReadFile(filepath.Join(workDir, "theme.zip")); readErr == nil {
		unpacked := filepath.Join(workDir, "installed-theme")
		if err := os.MkdirAll(unpacked, 0755); err != nil {
			return err
		}
		if err := extractThemeZip(rawTheme, unpacked); err != nil {
			return fmt.Errorf("validate installed theme: %w", err)
		}
		themeFS = os.DirFS(unpacked)
		manifest, err := readThemeManifest(themeFS)
		if err != nil {
			return err
		}
		if manifest.ID != selectedThemeID {
			return fmt.Errorf("theme archive id %q does not match selected theme %q", manifest.ID, selectedThemeID)
		}
		themeMeta = manifest
	} else if err != nil {
		return err
	}

	projection, err := ProjectStudioData(content, themeMeta.Tokens, time.Now().UTC().Year())
	if err != nil {
		return err
	}
	projection.Data["theme"] = map[string]any{
		"id":      themeMeta.ID,
		"name":    themeMeta.Name,
		"version": themeMeta.Version,
	}

	themeWorkDir := filepath.Join(workDir, "theme")
	if err := os.RemoveAll(themeWorkDir); err != nil {
		return err
	}
	if err := os.CopyFS(themeWorkDir, themeFS); err != nil {
		return err
	}
	if err := os.MkdirAll(filepath.Join(workDir, "public"), 0755); err != nil {
		return err
	}
	source := filepath.Join(workDir, "source")
	if err := StageHugoWorkspace(themeWorkDir, source, projection); err != nil {
		return err
	}
	output := filepath.Join(workDir, "output")
	if err := os.CopyFS(output, os.DirFS(filepath.Join(workDir, "public"))); err != nil {
		return fmt.Errorf("copy static site files: %w", err)
	}
	flags := config.New()
	flags.Set("workingDir", source)
	flags.Set("noBuildLock", true)
	flags.Set("publishDir", output)
	flags.Set("publishDirStatic", output)
	flags.Set("publishDirDynamic", output)
	flags.Set("cacheDir", filepath.Join(workDir, "cache"))
	configs, err := allconfig.LoadConfig(allconfig.ConfigSourceDescriptor{
		Fs:          hugofs.Os,
		Flags:       flags,
		Environment: "production",
	})
	if err != nil {
		return fmt.Errorf("load Hugo build configuration: %w", err)
	}
	sites, err := hugolib.NewHugoSites(deps.DepsCfg{
		Fs:      hugofs.NewFromSourceAndDestination(hugofs.Os, hugofs.Os, flags),
		Configs: configs,
		StdOut:  io.Discard,
		StdErr:  io.Discard,
	})
	if err != nil {
		return fmt.Errorf("initialize Hugo: %w", err)
	}
	defer sites.Close()
	if err := sites.Build(hugolib.BuildCfg{}); err != nil {
		return fmt.Errorf("Hugo build: %w", err)
	}
	if _, err := os.Stat(filepath.Join(output, "index.html")); err != nil {
		return fmt.Errorf("Hugo did not produce a home page: %w", err)
	}
	return nil
}
