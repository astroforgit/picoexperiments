# Dusiołek for the stock Atari XL/XE

The whole game of [`..`](../README.md) without VBXE: a 64 KB XL or XE, a joystick and the 1 MB
cartridge `Dusiolek-standard.car` (AtariMax MaxFlash 8 Mbit, CART type 42, 87 of 128 banks used).
PAL and NTSC; the colours and the speed follow the machine.

```sh
./run.sh                            # play it in Altirra
python3 tools/build.py              # builds Dusiolek-standard.car (needs MADS, numpy, Pillow)
python3 tools/test.py               # the tests of the VBXE version on this one, side by side
python3 tools/test.py --play 1 2 3  # whole games from the title to the victory
python3 tools/altirra.py OUT        # muted Altirra run with screenshots (--ntsc)
```

The tests need atari800 7.x built as a library (`configure --target=libatari800`);
`A8LIB` names the shared library (else `~/.cache/a8/libatari800.so`).

## What is the same, what is not

The rules are the same source code: 12 floors, monsters, missions, visitors, junk, difficulties,
the stairs back up, texts and sound effects. `tools/port.py` takes them from `../src` at every build, so a
change of a rule or a text in the VBXE version arrives here by itself.

Different are the pictures and how they get on the screen:

- The dungeon is ANTIC 4: fields of 8 x 16 points, 20 x 11 in sight, scrolling smoothly. Each floor
  has five colours of its own, and a field in the accent colour shares it with its neighbours.
- The hero and the weapon are players, so they have their own colours.
- Title, floor pictures, death and epilogue are 160 x 192 with three new colours on every line.
- Windows are strips across the screen with the picture (64 x 64) above the text; messages appear in
  two lines under the dungeon, damage numbers over the heads.
- The story before floor 1 has a page for every four verses, each broken after its seventh syllable
  (`story` in `tools/build.py`).
- With many monsters in sight the game draws fewer pictures per second. A step takes 15 frames (PAL)
  at best.

## Map and backpack

**SELECT or TAB shows the floor as far as the hero has seen it**: walls, floor, the stairs in yellow and
the hero, who blinks. Left and right move the map, any other button closes it; the game stands still
meanwhile (`src/map.asm`). A line under the backpack tells what the chosen thing does
(`src/iteminfo.asm`, texts in `tools/build.py`); of a thing the hero does not know yet it only says so.
A message names the keys once, after the story. The VBXE version has neither.

The stairs down stand in the locked chamber of the mission (`LOCKED_EXIT` in `src/equ.asm`), so floors 1 to 11
ask for the key of their character. A floor without room for a mission keeps an open exit. In the VBXE version
the switch is off and the stairs are in an open room.

## Music

"Wyprawa" (the expedition), written for this version: a march for the title, a curious tune for floors 1
to 6, a dark one from floor 7 on, and endings for victory and death. **OPTION turns it off and on.**

The song is [`music/wyprawa.py`](music/wyprawa.py), made with [`makeatarimusic`](../../../makeatarimusic/README.md):

```sh
python3 makeatarimusic/tools/amusic.py build atari/lich/vanilla/music/wyprawa.py    # in the root of the
python3 makeatarimusic/tools/amusic.py mp3 atari/lich/vanilla/music/wyprawa.py      # repository; then build.py
```

The instruments come from the RMT module `steamlinejs/atari/vbxe/examples/gacek/ingame1.rmt`. Player
and song have a cartridge bank of their own, which the vertical blank switches in (`src/music.asm`);
sound effects borrow voice 4 or 3 while they can be heard.

## How it works

| File | Contents |
|---|---|
| `tools/port.py` | puts each module of `../src` in RAM or in a bank; calls between banks get stubs |
| `tools/art.py` | converts all pictures (results are kept in `gen/cache`) |
| `../art-exchange/vanilla/lairs/` | floors drawn for this version by ART (format: `LAIRS.md` there); `tools/art.py` uses them as they are and converts the rest |
| `tools/build.py` | bank plan, tables, the image |
| `src/render.asm` | fields composed in 64 character slots, two screens swapped in the blank |
| `src/video.asm` | display lists, display interrupts, colours, players |
| `src/vgame.asm`, `src/vturn.asm` | entities on the screen; the quicker loops over all entities |
| `src/map.asm`, `src/iteminfo.asm` | the map; what a thing in the backpack does |
| `src/vwin.asm`, `src/title.asm` | windows and messages; title, floor pictures, epilogue |
| `../src/sound.asm`, `src/music.asm` | sound effects; the music and which section plays when |
| `src/floor.asm` | the remembered floor in the RAM under the cartridge, copies out of the cartridge |
| `tools/compat.py` | runs a test of `../tools` on this version |

The RAM map is at the top of `src/mem.asm`. About 250 bytes are free for code in RAM; the
banks have room.

`tools/test_steady.py` freezes the game at many moments and compares pictures: a late display
interrupt shows as flicker there, and in no single screenshot.

`test_hero.py`, `test_slots.py` and `test_sight.py` check in every frame that the hero and each field
show the right picture, and that the quicker sight routine finds what the original finds.

`test_view.py` checks the status line (red when a third of the health or less is left), damage numbers
in front of walls and the size of the backpack.

`test_map.py` compares the map with what the hero has seen, field by field, and checks that the game
waits behind it, and the line about each kind of thing.

`test_music.py` compares what POKEY gets in the running game with the song.

Not run on this version: `test_abilities.py` and `test_containers.py`, which build changed copies of
the VBXE game. The code they test is the same here.
