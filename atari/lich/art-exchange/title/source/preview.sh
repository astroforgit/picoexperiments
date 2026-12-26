cd "$(dirname "$0")/.."
python3 source/logo.py
convert background.png -resize 128x128 logo.png -geometry +0+60 -composite +dither -colors 96 -sample 400% preview.png
