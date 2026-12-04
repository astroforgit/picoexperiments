KURCZE BLADE - standalone comic intro for a 64 KB Atari XL/XE
Open kurcze-blade-intro.xex in a stock XL/XE profile. In the original project run ./run.sh intro.
Fire or joystick right advances. Left goes back. Advance from the final page to replay.
Rebuild with Python 3, Pillow and cc65 using python3 intro/build.py.
The nine pages use 128 x 80 four-color pictures and a custom Polish character set.
Each page record occupies 2560 picture bytes and 224 text bytes. Directly displayed records occupy $3000-$BFFF with BASIC disabled, giving floor(36864/2784) = 13 complete pages. Each page also uses a 128-byte display-list slot in a separate region beginning at $2800. The current nine-page file ends below $A000.
comic-plate.png and ending.png are the original ImageGen plates. The first seven frames come from the first plate, the final two from the second. art-prompt.txt contains the generation prompts. poem.txt holds the supplied text, grouped by page.
