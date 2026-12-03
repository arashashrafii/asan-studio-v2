//go:build js && wasm

package main

import (
	"os"
	"path/filepath"

	"asan-studio/engine/localhugo"
)

func main() {
	workDir := os.Args[1]
	if err := localhugo.Build(workDir); err != nil {
		_ = os.WriteFile(filepath.Join(workDir, "error.txt"), []byte(err.Error()), 0600)
		os.Exit(1)
	}
}
