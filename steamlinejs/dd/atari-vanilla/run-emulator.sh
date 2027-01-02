#!/usr/bin/env bash
# Play the cartridge in Altirra (Windows, from WSL) as a stock 800XL with 64 KB and no VBXE.
# The settings are a copy in the Windows temp folder; your own Altirra settings stay as they are.
# run-emulator.sh [--ntsc] [--mute]      ALTIRRA=/mnt/c/.../Altirra64.exe if it is somewhere else
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
video=/pal mute=0
for a in "$@"; do
    case $a in --ntsc) video=/ntsc ;; --mute) mute=1 ;; *) echo "unknown option $a" >&2; exit 1 ;; esac
done
win() { (cd /mnt/c && powershell.exe -NoProfile -Command "$1") | tr -d '\r'; }
exe=${ALTIRRA:-$(wslpath "$(win '$env:USERPROFILE')")/OneDrive/Desktop/atari/emulator/Altirra64.exe}
temp=$(win '$env:TEMP')\\dd-standard
dir=$(wslpath "$temp")
mkdir -p "$dir"
cp "$here/Double-Dragon-standard.car" "$dir/game.car"
sed "s/\"Audio: Mute\" = 0/\"Audio: Mute\" = $mute/" "$here/../../../atari/babajaga/altirra-standard.ini" > "$dir/altirra.ini"
cd "$dir"
nohup "$exe" /nosi /portablealt "$temp\\altirra.ini" /noautoprofile /hardware 800xl /memsize 64K "$video" \
    /nobasic /nostereo /cart "$temp\\game.car" > /dev/null 2>&1 &
