#!/bin/sh
# Builds bin/kwantowe-atari.xex.  Needs mads and Python 3 with Pillow.
set -e
cd "$(dirname "$0")"
mkdir -p bin gen
python3 tools/draft.py
python3 tools/make_data.py
python3 ../../makeatarimusic/tools/amusic.py build music/kwantowe.py --regions "$(cat music/regions.txt)"
mads kwantowe.asm -o:bin/kwantowe-atari.xex -t:bin/kwantowe.lab -l:bin/kwantowe.lst
ls -l bin/kwantowe-atari.xex
