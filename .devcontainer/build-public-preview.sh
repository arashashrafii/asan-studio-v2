#!/usr/bin/env bash
set -euo pipefail
umask 077
# Never run with repository or provider secrets in the build process.
# GitHub's ordinary Codespaces environment is used only for approved setup.
if [[ "${1:-}" != '--clean-env' ]]; then
  CACHE="$HOME/.cache/asan-preview"
  test ! -e "$CACHE"
  mkdir -p "$CACHE/clean-home"
  exec timeout --signal=TERM 720s env -i HOME="$CACHE/clean-home" ASAN_PREVIEW_CACHE="$CACHE" USER="$USER" PATH="$PATH" LANG=C.UTF-8 GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0 bash "$0" --clean-env
fi
ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"
test -z "$(git status --porcelain)"
test ! -e .env
test "$(node -p 'process.versions.node.split(".")[0]')" = 24
go version | grep -Eq ' go1\.25\.5 '
export ASAN_PUBLIC_CI=true CI=true
/usr/bin/python3 -I -c 'import json,pathlib,hashlib,io,os,re,stat,zipfile,zlib,socket,collections,sys'
SDK="$ASAN_PREVIEW_CACHE/flutter"
mkdir -p "$(dirname "$SDK")"
test ! -e "$SDK"
git -c credential.helper= clone --depth 1 --branch 3.50.1 https://github.com/flutter/flutter.git "$SDK"
export PATH="$SDK/bin:$PATH"
flutter config --no-analytics
flutter --version --machine | /usr/bin/python3 -I -c 'import json,sys; assert json.load(sys.stdin)["frameworkVersion"]=="3.50.1"'
bash scripts/prepare-theme-assets.sh --public-ci
npm ci
bash apps/admin_flutter/tool/build_hugo_engine.sh web
(
  cd apps/admin_flutter
  dart run tool/configure_runners.dart web
  flutter pub get
  flutter build web --release --no-web-resources-cdn --no-source-maps --dart-define=ASAN_PUBLIC_CI=true
)
/usr/bin/python3 -I .devcontainer/strip-generated-maps.py
export EXPECTED_SHA="$(git rev-parse HEAD)"
/usr/bin/python3 -I .devcontainer/scan-public-preview.py
(
  cd apps/server_go
  go build -o "$ASAN_PREVIEW_CACHE/studio" ./cmd/studio
)
test -f apps/admin_flutter/build/web/index.html
test -x "$ASAN_PREVIEW_CACHE/studio"
printf '%s\n' "$EXPECTED_SHA" > "$ASAN_PREVIEW_CACHE/ready"
echo 'Verified public-only Asan Web build ready; no files uploaded.'
