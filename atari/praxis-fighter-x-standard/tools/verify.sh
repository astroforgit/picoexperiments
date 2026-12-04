#!/usr/bin/env bash
# Pass an Atari800 source/build directory containing libatari800.a and an XL/XE OS ROM.
set -euo pipefail
src=$(realpath "${1:?Atari800 src directory required}")
rom=$(realpath "${2:?XL/XE OS ROM required}")
project=$(cd "$(dirname "$0")/.." && pwd)
"$project/build.sh"
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
cd "$scratch"
awk 'NF==3 && $1=="00" {print "#define "$3" 0x"$2}' "$project/praxis-standard.lab" > stocklabels.h
cc -O2 -no-pie -I. -I"$src/libatari800" "$project/tools/verify.c" "$src/libatari800.a" -lm -lz -lpthread -o verify
cc -O2 -no-pie -I. -I"$src/libatari800" "$project/tools/dodge.c" "$src/libatari800.a" -lm -lz -lpthread -o dodge
touch settings.cfg
for tv in pal ntsc; do
    ./verify -config "$scratch/settings.cfg" -xl "-$tv" -xlxe_rom "$rom" -nobasic -run "$project/praxis-standard.xex"
    for height in 84 100 112; do
        DODGE_Y=$height ./dodge -config "$scratch/settings.cfg" -xl "-$tv" -xlxe_rom "$rom" -nobasic -run "$project/praxis-standard.xex"
    done
done
