#!/usr/bin/env bash
set -euo pipefail

mode="${1:---authorized}"
if [[ "$#" -gt 1 || ( "$mode" != --authorized && "$mode" != --public-ci ) ]]; then
  echo 'Usage: prepare-theme-assets.sh [--authorized|--public-ci]' >&2
  exit 64
fi

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
assets="$root/apps/admin_flutter/assets"
themes="$root/apps/site/themes"
scratch="$(mktemp -d)"
trap 'find "$scratch" -depth -delete' EXIT
owner=https://github.com/arashashrafii

mkdir -p "$assets/themes" "$themes/asan-starter"
bundle="$assets/themes/asan-starter-1.0.0.zip"
mkdir -p "$assets/sample" "$assets/sample_media"
if [[ "$mode" == --public-ci ]]; then
  for directory in "$assets/sample" "$assets/sample_media" "$root/apps/site/public/media"; do
    if [[ -d "$directory" && -n "$(find "$directory" \( -type f -o -type l \) -print -quit)" ]]; then
      echo 'Public verification requires a clean checkout without staged Artist assets.' >&2
      exit 1
    fi
  done
fi
if [[ ! -f "$bundle" ]]; then
  if curl -fsL "$owner/asan-starter-theme/releases/download/v1.0.0/asan-starter-1.0.0.zip" -o "$scratch/asan-starter.zip" 2>/dev/null; then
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
    # Write via a path relative to $themes/asan-starter: MinGW/MSYS2 Python
    # cannot open MSYS-style absolute paths such as /d/.../bundle.zip.
    bundle_zip_rel="../../../admin_flutter/assets/themes/asan-starter-1.0.0.zip"
    (cd "$themes/asan-starter" && python3 -c "import os,zipfile; z=zipfile.ZipFile('$bundle_zip_rel','w',zipfile.ZIP_DEFLATED); [z.write(os.path.join(r,f), os.path.relpath(os.path.join(r,f),'.').replace(os.sep,'/')) for r,_,fs in os.walk('.') for f in sorted(fs)]; z.close()")
  fi
else
  unzip -oq "$bundle" -d "$themes/asan-starter"
fi

for sample in studio.json studio.fa.json; do
  test -s "$themes/asan-starter/assets/$sample" || {
    echo "Missing AsanStarter asset: $sample" >&2
    exit 1
  }
done
if [[ "$mode" == --public-ci ]]; then
  exit 0
fi

artist="${ASAN_ARTIST_CHECKOUT:-$scratch/artist}"
if [[ -z "${ASAN_ARTIST_CHECKOUT:-}" ]] &&
   ! GIT_TERMINAL_PROMPT=0 git clone -q "$owner/artist.git" "$artist"; then
  echo 'Artist checkout unavailable; set ASAN_ARTIST_CHECKOUT or use --public-ci for an unpublished verification build.' >&2
  exit 1
fi
git -C "$artist" archive "${ASAN_ARTIST_REF:-HEAD}" data/sara_rahanjam.json media | tar -xf - -C "$scratch"

# The app resolves sample images by their original /media/ filenames.
python3 - "$scratch" "$assets" "$root/apps/site/public/media" <<'PYTHON'
import json
import re
import shutil
import sys
from pathlib import Path

scratch, assets, public_media = map(Path, sys.argv[1:])
sample = scratch / "data/sara_rahanjam.json"
content = json.loads(sample.read_text(encoding="utf-8"))
names = set(re.findall(r"/media/([A-Za-z0-9_.-]+)", json.dumps(content)))
if not names or any(name in {".", ".."} or not (scratch / "media" / name).is_file()
                    for name in names):
    raise SystemExit("Artist sample references missing media; check the authorized source ref.")
public_media.mkdir(parents=True, exist_ok=True)
for name in sorted(names):
    for directory in (assets / "sample_media", public_media):
        shutil.copyfile(scratch / "media" / name, directory / name)
shutil.copyfile(sample, assets / "sample" / sample.name)
PYTHON
