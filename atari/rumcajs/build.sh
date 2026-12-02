#!/bin/sh
set -eu
cd "$(dirname "$0")"
python3 assets.py
"${MADS:-$HOME/.local/bin/mads}" game.asm -o:rumcajs.xex -t:gen/game.lab
