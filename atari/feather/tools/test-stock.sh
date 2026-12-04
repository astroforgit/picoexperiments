#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
src=$(realpath "${1:?pass the Atari800 src directory with libatari800.a}")
rom=$(realpath "${2:?pass an XL/XE ROM}")
awk '$3~/^\._(scene|stage|age|won|deaths|input_head|frame|hud|x|y)$/ {print "#define "toupper(substr($3,3))" 0x"$2}' build/standard.lab |sort -u >build/feather_labels.h
cc -O2 -no-pie -Ibuild -I"$src/libatari800" tools/stock_test.c "$src/libatari800.a" -lm -lz -lpthread -o build/test-stock
touch build/test.cfg
for tv in pal ntsc;do
    build/test-stock -config build/test.cfg -xl "-$tv" -xlxe_rom "$rom" -nobasic -run feather-standard.xex
done
