#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if ! command -v cl65 >/dev/null && [[ -x ../alpine-ascent/build/toolchain/bin/cl65 ]]; then
    export CC65_HOME="$(cd ../alpine-ascent/build/toolchain && pwd)"
    export PATH="$CC65_HOME/bin:$PATH"
fi
mkdir -p build
python3 ../alpine-ascent/tools/assets.py build
python3 tools/graphics.py
cc65 -g -t none -Oirs -D STOCK_ATARI -I src ../alpine-ascent/src/game.c -o build/game.s
ca65 -g build/game.s -o build/game.o
ca65 -g src/machine.s -o build/machine.o
cl65 -t none -C src/layout.cfg -Ln build/labels -m build/program.map -o build/program.bin build/machine.o build/game.o
python3 tools/package.py
