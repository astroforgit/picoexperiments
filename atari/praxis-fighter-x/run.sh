#!/usr/bin/env bash
# Build praxis.xex and start it in Altirra (from WSL) with the persistent VBXE
# profile of atari-vbxe-toolkit.   ./run.sh [--intro] [--no-build]
set -euo pipefail
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
xex=praxis.xex
if [[ "${1:-}" == "--intro" ]]; then
    xex=infected-saturn-intro.xex
    shift
fi
if [[ "${1:-}" != "--no-build" ]]; then
    "$here/build.sh" >/dev/null
fi
exec "$here/../../atari-vbxe-toolkit/scripts/run-xex.sh" "$here/$xex"
