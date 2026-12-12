#!/bin/sh
set -eu
cd "$(dirname "$0")"
python3 nexus/extract.py
python3 nexus/assets.py
if ! command -v cl65 >/dev/null && [ -x "$HOME/.local/share/cc65-toolchain/usr/bin/cl65" ]; then
 export CC65_HOME="$HOME/.local/share/cc65-toolchain/usr/share/cc65"
 export PATH="$HOME/.local/share/cc65-toolchain/usr/bin:$PATH"
fi
cc65 -D "RUM_PLAY_ZONE=${RUM_PLAY_ZONE:-2}" -D "RUM_PLAY_X=${RUM_PLAY_X:-380}" -D "RUM_PLAY_Y=${RUM_PLAY_Y:-1000}" -g -t none --static-locals -Oirs nexus/game.c -o gen/nexus.s
ca65 -g -t none gen/nexus.s -o gen/nexus.o
ca65 -t none nexus/render.s -o gen/render.o
cl65 -t none -C nexus/native.cfg gen/render.o gen/nexus.o -o gen/nexus.bin -Ln gen/nexus.lbl -m gen/nexus.map -Wl --dbgfile,gen/nexus.dbg
"${MADS:-$HOME/.local/bin/mads}" nexus/main.asm -i:. -o:gen/rumcajs.xex -t:gen/game.lab
mv gen/rumcajs.xex rumcajs.xex
