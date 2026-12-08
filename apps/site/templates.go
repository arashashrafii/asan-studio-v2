// Package site exposes embedded Hugo themes and shared templates.
package site

import (
	"embed"
	"io/fs"
)

//go:embed all:themes
var Themes embed.FS

// Templates exposes the default AsanStarter theme root for backwards compatibility.
var Templates fs.FS

func init() {
	sub, err := fs.Sub(Themes, "themes/asan-starter")
	if err == nil {
		Templates = sub
	}
}

// ThemeFS returns the embedded filesystem rooted at themes/<id>.
func ThemeFS(id string) (fs.FS, error) {
	return fs.Sub(Themes, "themes/"+id)
}
