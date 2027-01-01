#!/usr/bin/env bash
# Package one shared Flutter Web bundle and the existing five local host targets.
set -euo pipefail
[[ $# == 2 ]] || { echo "Usage: package-web.sh WEB_BUNDLE.tar.gz OUTPUT_DIR" >&2; exit 2; }
bundle="$(realpath "$1")"
mkdir -p "$2"
out="$(realpath "$2")/Asan-Studio-Web.zip"
repo="$(cd "$(dirname "$0")/../.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
stage="$work/Asan-Studio-Web"
mkdir -p "$stage/apps/admin_flutter/build/web" "$stage/apps/admin_flutter/assets/branding" "$stage/host"
tar -xzf "$bundle" -C "$stage/apps/admin_flutter/build/web"
test -s "$stage/apps/admin_flutter/build/web/index.html"
test -s "$stage/apps/admin_flutter/build/web/hugo/engine.wasm"
cp "$repo/apps/admin_flutter/pubspec.yaml" "$stage/apps/admin_flutter/"
cp -R "$repo/apps/admin_flutter/assets/branding/." "$stage/apps/admin_flutter/assets/branding/"
for target in linux-amd64 linux-arm64 darwin-amd64 darwin-arm64 windows-amd64; do
  os="${target%-*}"; arch="${target##*-}"; ext=""
  [[ $os != windows ]] || ext=.exe
  (cd "$repo/apps/server_go" && CGO_ENABLED=0 GOOS="$os" GOARCH="$arch" \
    go build -trimpath -ldflags '-s -w -X main.listenHost=127.0.0.1' \
    -o "$stage/host/asan-studio-$target$ext" ./cmd/studio)
  test -s "$stage/host/asan-studio-$target$ext"
done
cat > "$stage/start-linux.sh" <<'LAUNCH'
#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
case "$(uname -m)" in x86_64) arch=amd64 ;; aarch64|arm64) arch=arm64 ;; *) echo "Unsupported Linux CPU"; exit 1;; esac
echo "Open http://127.0.0.1:46219 in your browser; keep this window open."
exec "./host/asan-studio-linux-$arch"
LAUNCH
cat > "$stage/start-macos.command" <<'LAUNCH'
#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
case "$(uname -m)" in x86_64) arch=amd64 ;; arm64) arch=arm64 ;; *) echo "Unsupported macOS CPU"; exit 1;; esac
echo "Open http://127.0.0.1:46219 in your browser; keep this window open."
exec "./host/asan-studio-darwin-$arch"
LAUNCH
printf '%s\r\n' '@echo off' 'cd /d "%~dp0"' 'echo Open http://127.0.0.1:46219 in your browser; keep this window open.' 'host\asan-studio-windows-amd64.exe' 'pause' > "$stage/start-windows.cmd"
chmod +x "$stage/start-linux.sh" "$stage/start-macos.command" "$stage"/host/*
cat > "$stage/README.txt" <<'README'
Asan Studio Web — preview
Extract the whole ZIP. Start the launcher for your system, then visit
http://127.0.0.1:46219 in a browser. Keep the launcher running; Ctrl+C stops it.
Use that same origin each time to retain local browser content.
No Flutter, Go, Node, external CMS backend, or Hugo CLI installation is needed.
Supported host CPUs: Windows x64; Linux x64/ARM64; macOS Intel/Apple Silicon.
The local host listens on loopback only; it is not an Internet-hosting package.
Windows and macOS preview binaries are not production-signed/notarized.
Do not bypass system warnings unless you have verified the publisher/file hash.
README
test ! -e "$out" || { echo "Refusing to overwrite $out" >&2; exit 1; }
(cd "$work" && zip -q -r "$out" Asan-Studio-Web)
unzip -tq "$out"
mkdir "$work/extracted"
unzip -q "$out" -d "$work/extracted"
python3 "$repo/.github/packaging/smoke-web.py" "$work/extracted/Asan-Studio-Web"
