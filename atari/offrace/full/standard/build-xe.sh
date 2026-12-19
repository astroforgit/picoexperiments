#!/bin/bash
set -eu
cd "$(dirname "$0")"
export PATH="$HOME/.local/bin:$PATH"
mkdir -p build
python3 ../art.py
python3 opening.py
python3 convert.py
python3 scenery.py
python3 terrain.py
python3 enhanced.py
cp ../campaign.asm build/campaign.asm
mads xe.asm -o:offrace-xe.xex -t:build/xe.lab -l:build/xe.lst
