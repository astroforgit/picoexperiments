#!/usr/bin/env bash
# Run every check for all editions side by side. Build them first. ./test.sh station tests one.
set -u
cd "$(dirname "$0")"
logs=$(mktemp -d)
trap 'rm -rf "$logs"' EXIT
names=() pids=()
start(){ # edition label command...
 local dir=$1 name="$1-$2"; shift 2
 (cd "$dir" && exec python3 "$@") >"$logs/$name" 2>&1 &
 names+=("$name") pids+=($!)
}
for d in ${1:-standard xe station}; do
 start $d verify verify.py
 start $d features ../xe/features_test.py
 start $d renderer ../xe/renderer_test.py
 start $d boss ../xe/boss_test.py
 for r in "0 1" "2 3" "4 7" "5" "6"; do start $d "rooms${r// /-}" ../standard/playroom.py $r; done
 [ "$d" = station ] && start $d hero-panel station_test.py
 for s in 2 4 6 8; do start $d guardians$s ../xe/guardians_test.py $((s-1)) $s; done
done
bad=0
for i in "${!pids[@]}"; do
 if wait "${pids[$i]}"; then echo "ok   ${names[$i]}: $(tail -1 "$logs/${names[$i]}")"
 else bad=1; echo "FAIL ${names[$i]}"; tail -8 "$logs/${names[$i]}"; fi
done
exit $bad
