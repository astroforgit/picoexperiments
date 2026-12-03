#!/bin/sh
set -eu
cd -- "$(dirname -- "$0")"
exec sh ../../atari-vbxe-toolkit/scripts/run-xex.sh "$PWD/rumcajs.xex"
