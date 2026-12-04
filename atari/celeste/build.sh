#!/usr/bin/env bash
# Build the VBXE target by default, or pass --standard for a 64 KB XL/XE.
set -euo pipefail
cd "$(dirname "$0")"
target=celeste
flags=()
regenerate=0
for arg in "$@"; do
    case "$arg" in
        --standard) target=celeste-standard; flags=(-d:STANDARD=1) ;;
        --regenerate-data) regenerate=1 ;;
        *) echo "Usage: ./build.sh [--standard] [--regenerate-data]" >&2; exit 2 ;;
    esac
done
if [[ $regenerate == 1 || ! -f gen/tables.asm ]]; then python3 tools/make_data.py; fi
if [[ $target == celeste-standard ]]; then python3 tools/make_standard.py; fi
assembler=$(command -v mads || echo "$HOME/.local/bin/mads")
"$assembler" celeste.asm "${flags[@]}" -o:"$target.xex" -t:"$target.lab" -l:"$target.lst"
