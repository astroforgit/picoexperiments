#!/usr/bin/env bash
# Build kxentar.car and start it in Altirra (muted test profile, VBXE on).
set -euo pipefail
cd "$(dirname "$0")"
./build.sh
printf 'wait 100\nshot boot\n' | python3 tools/altirra.py gen/alt
