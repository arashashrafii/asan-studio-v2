#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
assets="$root/apps/admin_flutter/assets"
themes="$root/apps/site/themes"
scratch="$(mktemp -d)"
trap 'find "$scratch" -depth -delete' EXIT
owner=https://github.com/arashashrafii

mkdir -p "$assets/themes" "$themes/asan-starter" "$themes/corporate"
bundle="$assets/themes/asan-starter-1.0.0.zip"
if [[ ! -f "$bundle" ]]; then
  if curl -fsSL "$owner/asan-starter-theme/releases/download/v1.0.0/asan-starter-1.0.0.zip" -o "$scratch/asan-starter.zip"; then
    bundle="$scratch/asan-starter.zip"
    cp "$bundle" "$assets/themes/asan-starter-1.0.0.zip"
    unzip -oq "$bundle" -d "$themes/asan-starter"
  else
    git clone -q --depth 1 "$owner/asan-starter-theme.git" "$scratch/asan-starter-repo"
    cp -R \
      "$scratch/asan-starter-repo/LICENSE" \
      "$scratch/asan-starter-repo/README.md" \
      "$scratch/asan-starter-repo/hugo.json" \
      "$scratch/asan-starter-repo/preview.png" \
      "$scratch/asan-starter-repo/theme.json" \
      "$scratch/asan-starter-repo/theme.toml" \
      "$scratch/asan-starter-repo/assets" \
      "$scratch/asan-starter-repo/layouts" \
      "$scratch/asan-starter-repo/static" \
      "$themes/asan-starter/"
    (cd "$themes/asan-starter" && python3 -c "import os,zipfile; z=zipfile.ZipFile('$bundle','w',zipfile.ZIP_DEFLATED); [z.write(os.path.join(r,f), os.path.relpath(os.path.join(r,f),'.').replace(os.sep,'/')) for r,_,fs in os.walk('.') for f in sorted(fs)]; z.close()")
  fi
else
  unzip -oq "$bundle" -d "$themes/asan-starter"
fi

git clone -q "$owner/asan-theme-corporate.git" "$scratch/corporate"
git -C "$scratch/corporate" archive 7903d2a745ffbdba26272256213ff7a2a175bdd6 | tar -xf - -C "$themes/corporate"

artist="${ASAN_ARTIST_CHECKOUT:-$scratch/artist}"
if [[ -z "${ASAN_ARTIST_CHECKOUT:-}" ]]; then
  git clone -q "$owner/artist.git" "$artist"
fi
git -C "$artist" archive "${ASAN_ARTIST_REF:-HEAD}" data/sara_rahanjam.json media | tar -xf - -C "$scratch"
mkdir -p "$assets/sample" "$assets/sample_media"
cp "$scratch/data/sara_rahanjam.json" "$assets/sample/"
cp "$scratch/media/"*.webp "$assets/sample_media/"
mkdir -p "$root/apps/site/public/media"
cp "$scratch/media/"*.webp "$root/apps/site/public/media/"
