set -eu
cd "$(dirname "$0")"
convert raw.png -fuzz 4% -transparent '#02042d' -resize 192x96! -unsharp 0x0.72+0.75+0.02 -channel A -threshold 42% +channel -background '#000000' -alpha background -fill none -draw 'rectangle 120,72 191,95' +dither -colors 32 -depth 8 PNG32:../items.png
convert ../items.png -background '#22182d' -alpha remove -sample 500% ../preview.png
