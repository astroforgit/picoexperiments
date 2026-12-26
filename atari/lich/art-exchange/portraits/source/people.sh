set -eu
cd "$(dirname "$0")"
for i in {0..5};do
 convert people6.png -crop 512x512+$((512*(i%3)))+$((512*(i/3))) +repage -resize 32x32 -unsharp 0x0.72+1.1+0.01 -modulate 110,117,100 +dither -colors 32 PNG24:p$i.png
done
convert p[0-5].png +append PNG24:../portraits3.png
convert ../portraits3.png -sample 500% preview6.png
