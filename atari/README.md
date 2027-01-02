# Atari 8-bit version

The native Atari XL/XE adaptation is in [`sokoban-3d`](sokoban-3d). It is a
6502 assembly project built with MADS, matching the layout of the reference
projects in `lkavalon-atari-main`.

Build it with:

```sh
make -C atari/sokoban-3d
```

The resulting emulator-ready executable is `sokoban-3d/bin/sokoban-3d.xex`.

## Curse of the Lich King (VBXE)

A VBXE port of the PICO-8 roguelike *Curse of the Lich King* is in [`lich`](lich). It
needs a VBXE FX core. Build it with `./build.sh` in that folder, or build and start it in
Altirra with `./run.sh`. The output is `lich/lich.xex`.

## The Lair (VBXE)

A VBXE port of the PICO-8 beat 'em up *The Lair* is in [`lair`](lair). It needs a VBXE FX
core. Build it with `./build.sh` in that folder, or build and start it in Altirra with
`./run.sh`. The output is `lair/lair.xex`.

## Phoenix (VBXE)

A VBXE conversion of the Amiga version of the arcade game *Phoenix* is in
[`phoenix`](phoenix). It runs the arcade's own program, recompiled from 8080
to 6502 code, with the Amiga version's graphics, sounds and music. It needs a
VBXE FX core. Build it with `./build.sh` in that folder, or build and start it
in Altirra with `./run.sh`. The output is `phoenix/phoenix.xex`.

## Cauldron (VBXE)

A VBXE conversion of the C64 game *Cauldron* (Palace Software, 1985) is in
[`cauldron`](cauldron). It runs the C64 program itself; the VBXE blitter
redraws the VIC-II picture (with the sprite collisions the game uses) and
POKEY plays the SID. It needs a VBXE FX core. Build it with `./build.sh` in
that folder, or build and start it in Altirra with `./run.sh`. The output
is `cauldron/cauldron.xex`.

## Dig-Pit Runner (VBXE)

A VBXE port of CrankWork Games' Playdate demo *Dig-Pit Runner* is in
[`DigPit`](DigPit). It uses the demo's own levels (Tiled maps), graphics, fonts
and cutscene scripts, read from the `.pdx` bundle; the game rules were read
from the demo's compiled Lua and rewritten in 6502 code. It needs a VBXE FX
core. Build it with `./build.sh` in that folder, or build and start it in
Altirra with `./run.sh`. The output is `DigPit/digpit.xex`.

## Repeat (VBXE)

A VBXE port of Coal Studio's puzzle game *Repeat* (Unity, 2021) is in
[`repeat`](repeat). It has all 23 levels, the original graphics and rules, and
the music arranged for POKEY. It needs a VBXE FX core and the files of the
Windows version (see its README). Build it with `./build.sh` in that folder, or
build and start it in Altirra with `./run.sh`. The output is
`repeat/repeat.xex`.

## Nawalony to do domu! (VBXE, cartridge)

A puzzle game with the rules of *Repeat*, but its own story, levels, pictures and
music, is in [`do-domu`](do-domu): a drunk man remembers only a few steps and
wants to go home. It needs a VBXE FX core and an AtariMax 8 Mbit cartridge (or an
emulator). Build it with `./build.sh` in that folder, or build and start it in
Altirra with `./run.sh`. The output is `do-domu/do-domu.car`.

## KOSMOTRONIK (VBXE)

A tunnel race through space in neon colours, after the browser prototype Orbita in the same
folder, is in [`vector/vbxe`](vector/vbxe). It has a vector engine in which the VBXE
blitter computes and draws all lines, circles and stars itself. It needs a VBXE FX core.
Build it with `./build.sh` in that folder, or build and start it in Altirra with
`./run.sh`. The output is the 1 MB AtariMax cartridge
`vector/vbxe/kosmotronik.car` and the program `kosmotronik.xex`. `./demo.sh` starts
`kosmotronik-demo.xex`, which plays itself.

[`vector/vanilla`](vector/vanilla) is the same race for a stock 64 KB Atari XL/XE without
VBXE, on a 1 MB AtariMax cartridge: `vector/vanilla/kosmotronik-vanilla.car`.
