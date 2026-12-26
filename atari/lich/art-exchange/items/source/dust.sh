#!/bin/bash
set -eu
cd "$(dirname "$0")"
python3 ../../sprites/dust.py
convert atlas29.png paproch.png -geometry +120+72 -compose Over -composite -depth 8 PNG32:../items.png
convert ../items.png -background '#22182d' -alpha remove -sample 500% ../preview.png
