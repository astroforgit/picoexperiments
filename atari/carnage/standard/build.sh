#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
export PATH="$HOME/.local/bin:$PATH"
mkdir -p gen
python3 convert.py
mads standard.asm -o:gen/game.xex -t:gen/game.lab -l:gen/game.lst
python3 pack.py
