#!/usr/bin/env bash
# Time of the main loop in all six stages, side by side.
cd "$(dirname "$0")/.."
for s in 0 1 2 3 4 5; do timeout 60 python3 tools/profile.py $s ${1:-60} > shots/prof$s.txt 2>&1 & done; wait
for s in 0 1 2 3 4 5; do echo "== stage $((s+1))"; grep -v "start 0\|THEME\|SHIP" shots/prof$s.txt; done
