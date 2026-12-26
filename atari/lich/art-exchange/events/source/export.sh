set -eu
cd "$(dirname "$0")"
for i in {0..7};do
 convert raw.png -crop "438x438+$((3+i%4*887/2))+$((3+i/4*443))" +repage -resize 32x32 -unsharp 0x0.72+0.7+0.02 "pic-$i.png"
done
convert pic-?.png +append +dither -colors 32 -depth 8 PNG24:../events.png
convert ../events.png -sample 400% ../preview.png
