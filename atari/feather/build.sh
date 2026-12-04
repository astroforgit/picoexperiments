#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if ! command -v cl65 >/dev/null; then
    export CC65_HOME="$(cd ../alpine-ascent/build/toolchain && pwd)"
    export PATH="$CC65_HOME/bin:$PATH"
fi
mkdir -p build
python3 tools/assets.py
for target in standard vbxe; do
    opts=()
    if [[ $target == vbxe ]]; then opts=(-D VBXE=1); fi
    cc65 -g -t none -Oirs "${opts[@]}" src/game.c -o build/game.s
    ca65 -g build/game.s -o build/game.o
    ca65 -g "${opts[@]}" src/video.s -o build/video.o
    ca65 -g "${opts[@]}" src/audio.s -o build/audio.o
    cl65 -t none -C src/layout.cfg -Ln "build/$target.lab" -m "build/$target.map" -o "build/$target.bin" build/video.o build/audio.o build/game.o
    python3 tools/package.py "$target"
done
