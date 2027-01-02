#!/usr/bin/env bash
# Time of the main loop in six places of the course, side by side.
cd "$(dirname "$0")/.."
for s in 0 25 50 72 90 105; do timeout 60 python3 tools/profile.py $s ${1:-60} > shots/prof$s.txt 2>&1 & done; wait
for s in 0 25 50 72 90 105; do echo "== from obstacle $s"; grep -v "start 0\|THEME\|SHIP" shots/prof$s.txt; done
