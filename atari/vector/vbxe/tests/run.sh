#!/usr/bin/env bash
# All tests, side by side (about a minute).
cd "$(dirname "$0")/.."
out=$(mktemp -d); trap 'rm -rf "$out"' EXIT
pids=()
t() { local n=$1; shift; (timeout 110 python3 "$@" > "$out/$n" 2>&1 || { echo "FAILED: $*" >> "$out/$n"; exit 1; }) & pids+=($!); }
for s in 1 2; do t "hits$s" tests/test_hits.py $s 2500; done
for s in 0 1 2 3 4 5; do t "stage$s" tests/test_flight.py $s 1500; done
t hitseasy tests/test_hits.py 3 2500 easy
for s in 0 2 4; do t "easy$s" tests/test_flight.py $s 1500 easy; done
t energy tests/test_energy.py shots/energy.png
t ntsc tests/test_flight.py 0 1500 ntsc
for i in 36 54 72 90 108 126 144 162 180 198 216 234; do t "from$i" tests/test_flight.py 0 1400 idx=$i; done
t screens tests/test_screens.py shots/screens.png
for i in 1 30 75 110 150 195; do t "draw$i" tests/test_drawing.py $i 40; done
t rails tests/test_rails.py
t cart tests/test_cart.py
t order tests/test_order.py 8
t waves tests/test_waves.py 75 shots/endless.png
t bricks tests/test_bricks.py 1 2000
t demo tests/test_demo.py 60
t controls tests/test_controls.py shots/controls.png
(node tests/simulate.cjs 300 > "$out/pilots" 2>&1 || { echo 'FAILED: tests/simulate.cjs' >> "$out/pilots"; exit 1; }) & pids+=($!)
(LEVEL=easy node tests/simulate.cjs 300 > "$out/pilotseasy" 2>&1 || { echo 'FAILED: tests/simulate.cjs easy' >> "$out/pilotseasy"; exit 1; }) & pids+=($!)
bad=0; for p in "${pids[@]}"; do wait "$p" || bad=1; done
cat "$out"/*; exit $bad
