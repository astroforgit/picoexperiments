#!/usr/bin/env bash
# Automated test (not for playing): build kxentar.car, run it in Altirra for 100 frames (muted,
# debugger on), save gen/alt/boot.png and close Altirra.  To play: ./run.sh
set -euo pipefail
cd "$(dirname "$0")"
./build.sh
printf 'wait 100\nshot boot\n' | python3 tools/altirra.py gen/alt
echo 'Test run done (gen/alt/boot.png). To play the game: ./run.sh'
