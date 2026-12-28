# Romek on the standard Atari: title picture and letters

The title screen (`assets/romek-title-altirra.png`) is not good enough, and the texts between the levels use the plain
letters of the Atari system. `python3 atari/art/check_screens.py` checks the files and writes `art/preview-screens.png`
in the real proportions. Judge only there. One pixel in a file is one Atari pixel, **2 times as wide as high**.

## `art/title.png`, 160x148

Colours are free, but **no row may have more than 4 different colours** (background and outline count too). The next row
may have four completely different ones. So plan in horizontal bands and use this: it makes the picture rich.

- **Rows 0-51: the logo ROMEK**, one word over almost the full width, fat, a little crooked and funny, as in
  `assets/romek-title-source.png`. The faces of the letters are exactly `(255, 0, 255)`: the program fills them with a
  moving rainbow. Give them a dark outline, a thick shadow down to the right, and a light edge at the top left.
- **Rows 52-147: the scene.** Romek large, from the head to the hips, at the left or in the middle: thick dark hair, two eyes
  with white, big grin, brown jacket open over a blue shirt, hands on the hips. In front of him or beside him his beloved
  beige Atari 65XE with the rainbow stripes and dark keys. Behind them a calm brown wall with a few joints and a
  meander, as in the game. The face decides: draw it by hand for these pixels, do not reduce a picture.
- Romek may reach over the logo border by a few rows if the rows keep to 4 colours.
- Below the picture the program writes the menu on a dark ground. Let the last rows get dark.
- No magenta in the scene. No text in the scene.

## `art/font_big.png`, 336x16

42 letters of 8x16, in this order: `ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789?!.:->` (the space is made by the program).
For the names of the levels; each letter swings up and down on a wave. Fat, playful, in the style of the logo, but
easy to read. Four colours: black `(0,0,0)` = nothing, `(255,0,255)` = face (rainbow), `(240,240,240)` = small light edge
at the top, `(40,60,140)` = shadow at the right and below. Leave the last column free or only shadow, so that letters
do not touch.

## `art/font_small.png`, 512x8

64 characters of 8x8, ASCII 32 to 95 in order, white on black. For menus and the story. Same family: strong strokes
(2 pixels wide where possible), round, friendly, very easy to read. `>` is the menu pointer: draw a small key or hand there.
