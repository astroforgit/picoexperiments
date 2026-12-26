#!/usr/bin/env bash
# Start the cartridge in the persistent Altirra VBXE profile.
set -euo pipefail
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
exec "$here/../../../atari-vbxe-toolkit/scripts/run-xex.sh" "$here/../Dusiolek.car"
