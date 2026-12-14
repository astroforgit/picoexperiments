#!/usr/bin/env bash
# Launch the stock XL build from WSL without modifying the user's VBXE profile.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")" && pwd)
game="$root/atari/stock/prince-stock.xex"
finder="$root/../../atari-vbxe-toolkit/scripts/find-altirra.ps1"
case "${1:-}" in
    --check|'') ;;
    *) echo "Usage: $0 [--check]" >&2; exit 2 ;;
esac
[[ -s "$game" ]] || { echo "Missing game: $game" >&2; exit 1; }
emulator=${ALTIRRA_PATH:-}
if [[ -z "$emulator" ]]; then
    result=$(/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe \
        -NoProfile -ExecutionPolicy Bypass -File "$(wslpath -w "$(realpath "$finder")")")
    emulator=${result%%$'\n'*}
    emulator=${emulator%$'\r'}
fi
if [[ "$emulator" != /* ]]; then
    emulator=$(wslpath -u "$emulator")
fi
[[ -x "$emulator" ]] || { echo "Cannot run Altirra: $emulator" >&2; exit 1; }
args=(/nosi /tempprofile /baseline /noautoprofile /hardware:800xl /memsize:64K /nobasic /run "$(wslpath -w "$game")")
if [[ ${1:-} == --check ]]; then
    printf '%q ' "$emulator" "${args[@]}"
    printf '\n'
    exit 0
fi
exec "$emulator" "${args[@]}"
