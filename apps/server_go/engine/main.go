// The native engine is loaded directly by Flutter through its C ABI.
package main

import "C"

import (
	"os"
	"path/filepath"

	"asan-studio/engine/localhugo"
)

//export AsanBuildSite
func AsanBuildSite(directory *C.char) C.int {
	workDir := C.GoString(directory)
	if err := localhugo.Build(workDir); err != nil {
		_ = os.WriteFile(filepath.Join(workDir, "error.txt"), []byte(err.Error()), 0600)
		return 1
	}
	return 0
}

//export AsanListThemes
func AsanListThemes(directory *C.char) C.int {
	workDir := C.GoString(directory)
	payload, err := localhugo.ThemesCatalogJSON()
	if err != nil {
		_ = os.WriteFile(filepath.Join(workDir, "error.txt"), []byte(err.Error()), 0600)
		return 1
	}
	if err := os.WriteFile(filepath.Join(workDir, "themes.json"), payload, 0600); err != nil {
		_ = os.WriteFile(filepath.Join(workDir, "error.txt"), []byte(err.Error()), 0600)
		return 1
	}
	return 0
}

func main() {}
