#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
assets="$root/apps/admin_flutter/assets"
themes="$root/apps/site/themes"
scratch="$(mktemp -d)"
trap 'find "$scratch" -depth -delete' EXIT
owner=https://github.com/arashashrafii

mkdir -p "$assets/themes" "$themes/atelier" "$themes/corporate"
mkdir -p "$assets/sample" "$assets/sample_media" "$root/apps/site/public/media"
bundle="$assets/themes/atelier-1.0.0.zip"
if [[ ! -f "$bundle" ]]; then
  curl -fsSL "$owner/asan-theme-atelier/releases/download/v1.0.0/asan-theme-atelier-1.0.0.zip" -o "$scratch/atelier.zip"
  bundle="$scratch/atelier.zip"
fi
printf '%s  %s\n' 691d70e5635b0b667068193c122ddec69a6d54794148d37c9894e9dae4f98c94 "$bundle" | shasum -a 256 -c -
if [[ "$bundle" == "$scratch/atelier.zip" ]]; then
  cp "$bundle" "$assets/themes/atelier-1.0.0.zip"
fi
unzip -oq "$bundle" -d "$themes/atelier"

git clone -q "$owner/asan-theme-corporate.git" "$scratch/corporate"
git -C "$scratch/corporate" archive 7903d2a745ffbdba26272256213ff7a2a175bdd6 | tar -xf - -C "$themes/corporate"

if [[ "${ASAN_INCLUDE_PRIVATE_SAMPLE:-0}" == "1" ]]; then
  artist="${ASAN_ARTIST_CHECKOUT:-$scratch/artist}"
  if [[ -z "${ASAN_ARTIST_CHECKOUT:-}" ]]; then
    git clone -q "$owner/artist.git" "$artist"
  fi
  git -C "$artist" archive "${ASAN_ARTIST_REF:-HEAD}" data/sara_rahanjam.json media | tar -xf - -C "$scratch"
  cp "$scratch/data/sara_rahanjam.json" "$assets/sample/"
  cp "$scratch/media/"*.webp "$assets/sample_media/"
  cp "$scratch/media/"*.webp "$root/apps/site/public/media/"
else
  find "$assets/sample" -type f ! -name '.keep' -delete
  find "$assets/sample_media" -type f ! -name '.keep' -delete
  find "$root/apps/site/public/media" -type f -name '*.webp' -delete
fi
