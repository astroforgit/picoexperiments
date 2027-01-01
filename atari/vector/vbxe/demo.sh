#!/usr/bin/env bash
# Build everything and start kosmotronik-demo.xex, the game that plays itself, in the repository's Altirra VBXE profile.
set -euo pipefail
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
"$here/build.sh"
exec "$here/../../../atari-vbxe-toolkit/scripts/run-xex.sh" "$here/kosmotronik-demo.xex"
