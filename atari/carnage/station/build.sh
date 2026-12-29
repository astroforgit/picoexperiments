#!/usr/bin/env bash
# The second look of the same game. Engine: ../standard, features: ../xe, art: ../art/station.
set -eu
cd "$(dirname "$0")"
export PATH="$HOME/.local/bin:$PATH"
mkdir -p gen
(cd ../standard && python3 convert.py --station)
python3 panel.py gen/panel.inc
mads ../standard/standard.asm -d:STATION=1 -o:gen/game.xex -t:gen/game.lab -l:gen/game.lst
python3 ../standard/pack.py maszynka-stacja.car
