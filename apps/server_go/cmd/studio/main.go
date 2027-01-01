package main

import (
	"log"
	"net"
	"net/http"
	"os"
	"path/filepath"

	"asan-studio/internal/httpapi"
)

// Portable Web packages override this at link time to bind only to loopback.
var listenHost = "0.0.0.0"

func resolveRepoRoot(cwd string) string {
	for _, dir := range []string{cwd, filepath.Clean(filepath.Join(cwd, "..", ".."))} {
		if _, err := os.Stat(filepath.Join(dir, "apps", "admin_flutter", "pubspec.yaml")); err == nil {
			return dir
		}
	}
	return cwd
}

func main() {
	cwd, err := os.Getwd()
	if err != nil {
		log.Fatal(err)
	}
	rootDir := resolveRepoRoot(cwd)
	handler := httpapi.NewWebRelayServer(rootDir)

	port := os.Getenv("PORT")
	if port == "" {
		port = "46219"
	}
	addr := net.JoinHostPort(listenHost, port)
	log.Printf("Asan Studio (Web Static Host + Stateless Relay) listening on http://%s", addr)
	if err := http.ListenAndServe(addr, handler); err != nil {
		log.Fatal(err)
	}
}
