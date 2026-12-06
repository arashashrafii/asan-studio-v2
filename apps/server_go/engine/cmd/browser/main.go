//go:build js && wasm

package main

import (
	"os"
	"path/filepath"

	"asan-studio/engine/localhugo"
)

func main() {
	if len(os.Args) >= 3 && os.Args[1] == "--list-themes" {
		payload, err := localhugo.ThemesCatalogJSON()
		if err != nil {
			_ = os.WriteFile(filepath.Join(filepath.Dir(os.Args[2]), "error.txt"), []byte(err.Error()), 0600)
			os.Exit(1)
		}
		if err := os.WriteFile(os.Args[2], payload, 0600); err != nil {
			_ = os.WriteFile(filepath.Join(filepath.Dir(os.Args[2]), "error.txt"), []byte(err.Error()), 0600)
			os.Exit(1)
		}
		return
	}

	workDir := os.Args[1]
	if err := localhugo.Build(workDir); err != nil {
		_ = os.WriteFile(filepath.Join(workDir, "error.txt"), []byte(err.Error()), 0600)
		os.Exit(1)
	}
}
