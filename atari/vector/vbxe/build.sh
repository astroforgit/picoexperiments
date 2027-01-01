#!/usr/bin/env bash
# Build kosmotronik.xex.  Needs python3 (numpy, Pillow), node and mads.
set -euo pipefail
cd "$(dirname "$0")"
python3 tools/build.py
