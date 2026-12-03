// Package site exposes the shared Hugo configuration and layouts.
package site

import "embed"

//go:embed hugo.json all:layouts
var Templates embed.FS
