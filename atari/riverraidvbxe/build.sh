#!/usr/bin/env bash
# Build bikini-ace.xex (Python 3 with numpy and Pillow, and MADS).
set -euo pipefail
cd "$(dirname "$0")"
python3 tools/build.py
