#!/bin/bash
# every section at the same time: soak_all.sh [FRAMES [SEED [OPTIONS]]]
cd "$(dirname "$0")/.."
n=${1:-2700} seed=${2:-1}; shift 2
for a in "0 0" "0 1" "1 0" "2 0" "2 1" "2 2" "2 3" "3 0" "3 1" "3 2" "3 3"; do
    timeout 100 python3 tools/soak.py $a $n $seed "$@" 2>&1 | cut -c1-260 | tail -3 &
done
wait
