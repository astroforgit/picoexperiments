#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
export PATH="$HOME/.local/bin:$PATH"
mkdir -p gen
(
 cd ../standard
 python3 convert.py --xe
 for name in game disk; do
  opts=(-d:XE_MODE=1)
  if [[ $name == disk ]]; then opts+=(-d:XE_DISK=1); fi
  mads standard.asm "${opts[@]}" -o:../xe/gen/$name.xex -t:../xe/gen/$name.lab -l:../xe/gen/$name.lst
 done
)
mads init.asm -o:gen/init.xex
mads boot.asm -o:gen/boot.xex
python3 package.py
