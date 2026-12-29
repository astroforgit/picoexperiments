# Romek on the standard Atari: title picture and letters

Marcin about the title screen: *"It looks bad. Please make a new one and ignore the design of the old one. The title of
the game and everything else could be different."* The picture that is in `art/title.png` now is only a stand-in of mine,
reduced by a program. Do not look at it, nor at `assets/romek-title-source.png`.

`python3 atari/art/check_screens.py` checks the files and writes `art/preview-screens.png` in the real proportions. Judge
only there. One pixel in a file is one Atari pixel, **2 times as wide as high**.

## `art/title.png`, 160x148: a free hand

The game in one sentence: Romek pushes crates and keys through two rooms, and whenever he leaves one, everything yellow in
it jumps back, so he has to trick the rooms. He exists as a brown, mortal man, as a green, immune one, and as statues in
which he wakes up. That is a good subject: **two rooms, two Romeks, one passage.** A poster, not a screenshot.

- One strong idea, few large shapes, a clear silhouette, dark ground, light from one side. Draw for these pixels, by hand.
- The name may change too. Propose one that fits the picture (short, up to about 10 letters, must work in Polish) and
  say in your note why. "Romek" may stay as a part of it or alone if you find nothing better.
- Colours are free, but **no row may have more than 4 different colours**. The next row may have four other ones.
- `(255, 0, 255)` is filled by the program with a moving rainbow, in rows 0-63 only. Use it for the letters if you like it.
- Below the picture the program writes the menu on black. Let the last rows get dark.
- Please send **two or three quick sketches first** as `art/title-idea-1.png` ... (same size and rules), I show them to Marcin.

## `art/font_big.png`, 336x16

42 letters of 8x16, in this order: `ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789?!.:->`. For the names of the levels; each letter
swings on a wave. Fat, playful, matching the new title, easy to read. Four colours: black `(0,0,0)` = nothing,
`(255,0,255)` = face (rainbow), `(240,240,240)` = light edge at the top, `(40,60,140)` = shadow at the right and below.
Leave the last column free or only shadow.

`font_small.png` is not needed any more: menus and story use the clear letters of the Atari system.

## What the program adds to the title

The lines appear one after another from black, the rainbow moves, now and then a band of light runs down the picture, and
below it the small dancing Romek (`hero_win`) points at the chosen menu line. So leave the lower edge calm.
