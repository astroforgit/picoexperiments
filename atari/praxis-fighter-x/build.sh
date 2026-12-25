#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
python3 tools/convert_cart.py
python3 tools/make_data.py
assembler=${MADS:-$(command -v mads || echo "$HOME/.local/bin/mads")}
"$assembler" praxis.asm -d:GUN_STYLE="${GUN:-1}" -o:praxis.xex -t:praxis.lab
"$assembler" intro.asm -o:infected-saturn-intro.xex -t:intro.lab
