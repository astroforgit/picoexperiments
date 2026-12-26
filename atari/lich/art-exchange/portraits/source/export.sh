#!/bin/bash
set -eu
cd "$(dirname "$0")"
for i in {0..7};do
  opts=()
  if [ "$i" = 7 ]; then opts=(-flop); fi
  convert atlas.png -crop "438x438+$((3+i%4*887/2))+$((3+i/4*443))" +repage "${opts[@]}" -filter Lanczos -resize 32x32 -unsharp 0x0.72+0.65+0.02 "head-$i.png"
done
convert wizard-wild.png -flop -filter Lanczos -resize 32x32 -unsharp 0x0.72+0.65+0.02 head-7.png
convert -size 1x1 $(for color in 090c1a 211923 412430 683738 95523b c5784d eca364 ffd495 fff3ca 811c31 dc4037 ff7514 ffcb16 492650 874586 ce88bc 29304a 435773 7392b3 aac8e9 e7f5ff 1e393b 45645a 83a68a 353914 70720d cbcb29 264bc0 50baff 65515b 96838a c4bab4;do echo "xc:#$color";done) +append palette.png
convert head-?.png +append +dither -remap palette.png -depth 8 PNG24:../portraits.png
convert ../portraits.png -sample 400% ../preview.png
