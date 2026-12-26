#!/usr/bin/env bash
set -euo pipefail
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
if [[ ${1:-} != --no-build ]]; then "$here/build.sh"; fi
exec "$here/../../../atari-vbxe-toolkit/scripts/run-xex.sh" "$here/dusiolek-intro.xex"
