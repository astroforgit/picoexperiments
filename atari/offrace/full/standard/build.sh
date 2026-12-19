#!/bin/bash
set -eu
cd "$(dirname "$0")"
export PATH="$HOME/.local/bin:$PATH"
mkdir -p build
python3 ../art.py
python3 opening.py
python3 convert.py
python3 scenery.py
# Resolve embedded assets from this build even when the other edition is present.
cp ../campaign.asm build/campaign.asm
mads xl.asm -o:offrace-xl.xex -t:build/game.lab -l:build/game.lst
