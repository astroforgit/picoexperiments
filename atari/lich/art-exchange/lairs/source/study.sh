set -eu
cd "$(dirname "$0")/.."
for f in "$@"; do
 i=$(($f-1))
 dir=$(echo "$f"-*/source)
 convert source/raw.png -crop "438x438+$((3+i%4*887/2))+$((3+i/4*443))" +repage "$dir/material.png"
 cp source/prompts.json "$dir/prompts.json"
done
