#!/usr/bin/env bash
# Build the 1 MB cartridge: game data, game, slideshow, then the image.
set -euo pipefail
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
root="$here/.."
mkdir -p "$here/gen"
python3 "$root/tools/make_data.py"
"$root/build.sh" >/dev/null
cd "$root/intro-slideshow"
[[ -f data/vram.bin && -f gen/tables.asm ]] || python3 build_assets.py
mads intro.asm -d:CART=1 -o:"$here/gen/intro.xex" >/dev/null
python3 "$here/make_cart.py"
