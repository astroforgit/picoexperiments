#!/usr/bin/env bash
# All tests, side by side (about 20 seconds).
cd "$(dirname "$0")/.."
set -u
mkdir -p shots
jobs=()
t() { ( out=$(timeout 90 python3 "$@" 2>&1); s=$?; echo "$out" | tail -4; [ $s = 0 ] || { echo "FAILED: $*"; exit 1; } ) & jobs+=($!); }
for s in 1 2 3; do t tests/test_drawing.py $s 300; done
for s in 4 5; do t tests/test_drawing.py $s 300 easy; done
for o in 0 75 125 175; do t tests/test_flight.py $o 3000 easy; done
for o in 0 50 100 150 200; do t tests/test_flight.py $o 3000; done
t tests/test_screens.py shots/screens.png
t tests/test_energy.py shots/energy.png
t tests/test_screens.py shots/screens-ntsc.png ntsc
bad=0; for j in "${jobs[@]}"; do wait $j || bad=1; done
[ $bad = 0 ] && echo "all good"; exit $bad
