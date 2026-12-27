#!/bin/bash
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -f "$tmp"/*.png; rmdir "$tmp"' EXIT
montage ../hero/{pig,butcher,sausage}-portrait.png -background black -tile 3x1 -geometry +6+2 "$tmp/head.png"
for d in {0..7}; do
 for step in 0 1; do
  montage ../hero/{pig,butcher,sausage}.png -crop "8x8+$((8*d))+$((8*step))" -background black -tile 3x1 -geometry +26+2 "$tmp/little.png"
  for a in pig butcher sausage; do
   convert ../hero/$a.png -crop "8x8+$((8*d))+$((8*step))" +repage -background black -alpha remove -sample 32x32 "$tmp/$a.png"
  done
  montage "$tmp"/{pig,butcher,sausage}.png -tile 3x1 -geometry +14+2 -background black "$tmp/large.png"
  convert "$tmp"/{head,little,large}.png -background black -append -sample 400% +repage "$tmp/f$d$step.png"
 done
done
convert -delay 22 -loop 0 $tmp/f*.png -layers Optimize heroes.gif
