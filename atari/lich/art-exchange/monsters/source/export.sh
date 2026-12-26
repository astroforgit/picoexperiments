#!/bin/bash
set -eu
cd "$(dirname "$0")"
for n in "$@"; do
  cols=4;rows=2
  if [ "$n" = 6 ];then cols=1;rows=1;fi
  read -r w h <<< "$(identify -format '%w %h' raw$n.png)"
  cells=()
  for ((j=0;j<cols*rows;j++));do
    x=$((j%cols*w/cols));y=$((j/cols*h/rows))
    x2=$(((j%cols+1)*w/cols));y2=$(((j/cols+1)*h/rows))
    if [ "$n" = 4 ];then case $j in 5) x2=871;; 6) x=871;x2=1339;; 7) x=1339;; esac;fi
    f=cell$n-$j.png
    convert raw$n.png -crop "$((x2-x))x$((y2-y))+$x+$y" +repage -channel A -threshold 58% +channel -background black -alpha background -trim +repage -filter Lanczos -resize 31x31 -unsharp 0x0.72+0.93+0.01 -modulate 111,122,100 -gravity center -background none -extent 32x32 -channel A -threshold 42% +channel -background black -alpha background PNG32:$f
    cells+=("$f")
  done
  convert "${cells[@]}" +append -gravity West -background none -extent 256x32 +dither -colors 31 -depth 8 PNG32:row$n.png
  convert row$n.png -background '#1a1426' -alpha remove -sample 400% check$n.png
done
convert row[1-6].png -append -background none -gravity North -extent 256x192 PNG32:../monsters.png
convert ../monsters.png -background '#1a1426' -alpha remove -sample 400% ../preview.png
