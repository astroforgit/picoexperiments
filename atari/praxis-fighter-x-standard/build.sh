#!/bin/sh
set -eu
cd "$(dirname "$0")"
if [ "${1:-}" = "--regenerate" ]; then
    python3 ../praxis-fighter-x/tools/make_data.py
    python3 tools/title_art.py
    python3 tools/flight_art.py
    python3 tools/assets.py
    python3 tools/countdown.py
fi
assembler=${MADS:-$(command -v mads || echo "$HOME/.local/bin/mads")}
"$assembler" standard.asm -o:praxis-standard.xex -t:praxis-standard.lab
