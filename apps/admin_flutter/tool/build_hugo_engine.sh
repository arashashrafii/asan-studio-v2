#!/usr/bin/env bash
set -euo pipefail

app_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$app_dir/../server_go/engine"

build_library() {
  local output="$1"
  shift
  mkdir -p "$(dirname "$output")"
  env CGO_ENABLED=1 "$@" go build -trimpath -ldflags '-s -w' -buildmode=c-shared -o "$output" .
  rm -f "${output%.*}.h"
}

case "${1:-}" in
  web)
    output="$app_dir/web/hugo"
    browserfs="$app_dir/../../node_modules/browserfs"
    if [[ ! -f "$browserfs/dist/browserfs.min.js" ]]; then
      echo 'Run npm ci from the repository root before building the web engine.' >&2
      exit 1
    fi
    GOOS=js GOARCH=wasm CGO_ENABLED=0 go build -trimpath -ldflags '-s -w' -o "$output/engine.wasm" ./cmd/browser
    gzip -9 -k -f "$output/engine.wasm"
    go_root="$(go env GOROOT)"
    cp "$go_root/lib/wasm/wasm_exec.js" "$output/wasm_exec.js"
    cp "$go_root/LICENSE" "$output/wasm-exec.LICENSE.txt"
    cp "$browserfs/dist/browserfs.min.js" "$output/browserfs.min.js"
    cp "$browserfs/LICENSE" "$output/browserfs.LICENSE.txt"
    ;;
  desktop)
    case "$(go env GOOS)" in
      linux) library=libasan_hugo.so ;;
      darwin) library=libasan_hugo.dylib ;;
      windows) library=asan_hugo.dll ;;
      *) echo 'Unsupported desktop target' >&2; exit 64 ;;
    esac
    build_library "$app_dir/build/hugo/$library"
    printf '%s\n' "$app_dir/build/hugo/$library"
    ;;
  android)
    : "${ANDROID_NDK_HOME:?Set ANDROID_NDK_HOME to an installed Android NDK}"
    if [[ ! -d "$app_dir/android/app/src/main" ]]; then
      echo 'Configure the Flutter Android runner first.' >&2
      exit 64
    fi
    case "$(uname -s)" in
      Linux) host=linux-x86_64 ;;
      Darwin) host=darwin-x86_64 ;;
      MINGW*|MSYS*) host=windows-x86_64 ;;
      *) echo 'Unsupported NDK host' >&2; exit 64 ;;
    esac
    compiler_dir="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/$host/bin"
    export CGO_LDFLAGS="${CGO_LDFLAGS:--g -O2} -Wl,-z,max-page-size=16384"
    # Android 21 is Flutter 3.29's minimum supported API.
    jni="$app_dir/android/app/src/main/jniLibs"
    build_library "$jni/arm64-v8a/libasan_hugo.so" GOOS=android GOARCH=arm64 CC="$compiler_dir/aarch64-linux-android21-clang"
    build_library "$jni/x86_64/libasan_hugo.so" GOOS=android GOARCH=amd64 CC="$compiler_dir/x86_64-linux-android21-clang"
    build_library "$jni/armeabi-v7a/libasan_hugo.so" GOOS=android GOARCH=arm GOARM=7 CC="$compiler_dir/armv7a-linux-androideabi21-clang"
    ;;
  ios)
    if [[ "$(uname -s)" != "Darwin" ]]; then
      echo 'Building the native iOS Hugo library requires macOS + Xcode.' >&2
      exit 64
    fi
    sdk_path="$(xcrun --sdk iphoneos --show-sdk-path)"
    cc_bin="$(xcrun --sdk iphoneos --find clang)"
    output="$app_dir/build/ios/iphoneos/Runner.app/Frameworks/libasan_hugo.dylib"
    build_library "$output" GOOS=ios GOARCH=arm64 CC="$cc_bin" CGO_CFLAGS="-isysroot $sdk_path -miphoneos-version-min=13.0" CGO_LDFLAGS="-isysroot $sdk_path -miphoneos-version-min=13.0 -Wl,-install_name,@rpath/libasan_hugo.dylib"
    printf '%s\n' "$output"
    ;;
  *) echo 'Usage: build_hugo_engine.sh <web|android|desktop|ios>' >&2; exit 64 ;;
esac
