#!/usr/bin/env bash
# Build the 1 MB cartridge: game data, game, then the image.
set -euo pipefail
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
root="$here/.."
mkdir -p "$here/gen"
python3 "$root/tools/make_data.py"
"$root/build.sh" >/dev/null
python3 "$here/make_cart.py"
