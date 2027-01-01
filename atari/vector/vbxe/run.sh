#!/usr/bin/env bash
# Build kosmotronik.xex and start it in the repository's Altirra VBXE profile.
set -euo pipefail
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
"$here/build.sh"
exec "$here/../../../atari-vbxe-toolkit/scripts/run-xex.sh" "$here/kosmotronik.xex"
