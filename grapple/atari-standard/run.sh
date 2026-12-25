#!/bin/bash
# Build and play in Altirra from WSL, with sound: ./run.sh
cd "$(dirname "$0")" && python3 tools/build.py && powershell.exe -NoProfile -Command \
  "${DRY:+Write-Output} Start-Process (Join-Path \$env:USERPROFILE 'OneDrive\\Desktop\\atari\\emulator\\Altirra64.exe') -ArgumentList '/hardware','800xl','/memsize','64K','/nobasic','/run','$(wslpath -w grapple.xex)'"
