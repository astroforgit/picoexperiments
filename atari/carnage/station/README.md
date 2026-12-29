# Maszynka do mięsa: Stacja • Atari XL/XE

A second look for [Maszynka do mięsa](../standard/README.md): the same rooms, waves, weapons and controls, now on a dark
steel space station. The look is inspired by the Atari game *Alien*, all pictures are our own. The first edition is
unchanged and still available as `../standard/maszynka-xl.car`.

Open **maszynka-stacja.car** as an AtariMax 8 Mbit cartridge (CAR type 42) on a 64 KB XL or XE. PAL is the tested system.

![Rooms, bosses, title](../art/in-game/07-station.png)

What is different:

- Floors of steel plates, one pattern for each sector, and thick walls that throw a shadow.
- An orange hero made of hardware sprites. In boss rooms, where the boss needs those sprites, he has one shade only.
- 34 new monsters and bosses and a new title picture.
- A drawn status panel. Upper strip: lives, health, weapon, ammunition, score. Lower strip: bombs, rest of the wave or boss,
  message, room, enemies left. The message shows boss orders, pickups, the shield or the running boost with its time.

The panel makes the picture 12 lines taller than in the first edition. On NTSC televisions its lower edge can be cut off.

## Changing a floor or the walls

Every sector uses `../art/station/floors/sN.png`. Six more patterns lie beside them as `option-a.png` to `option-f.png`.
Copy one over `sN.png` and run `./build.sh`. `python3 ../art/check_station.py` checks all pictures and shows every floor in
a sample room in `../art/station/preview.png`. `WALLS=source/original-walls ./build.sh` builds the second set of walls,
with outlined blocks instead of solid ones. The colours of the sectors are three tables in `hero.inc`.

## Source

The engine is shared: `build.sh` assembles `../standard/standard.asm` with `STATION=1`.

| File | Content |
| --- | --- |
| look.py | Draws the rooms: floor, walls, light and shadow. Also the hero's pixels |
| panel.py, panel.inc | Letters, bars and weapons of the panel, and the code that updates it |
| hero.inc, herobank.inc | Colours, display interrupts, the hero |
| station_test.py | Tests for the hero and the panel |

The background register is the floor and black is a playfield colour, so floor plates cost no time. Run `../test.sh station`
after a build. The format of the pictures is in `../ART-BRIEF-STATION.md`.
