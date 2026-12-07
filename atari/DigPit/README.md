# Dig-Pit Runner for Atari XL/XE + VBXE

An Atari port of CrankWork Games' Playdate demo *Dig-Pit Runner* (v0.923,
`DigPitRunnerDemo.pdx`). It needs a VBXE FX core at `$D600` or `$D700` and
64 KB of RAM.

## Build and run

```sh
./build.sh      # -> digpit.xex   (Python 3 with numpy and Pillow, and MADS)
./run.sh        # build, then start it in the repository's Altirra VBXE profile
```

The XEX is about 230 KB; most of it is uploaded into VBXE memory while it
loads. BASIC must be off.

## Playing

* **Title:** press fire.
* **Joystick:** left/right run, up/down climb ladders, down drops from a
  rope, down + left/right slides (under low walls, or into a spider).
* **Up** while touching a lever switches it.
* **Fire** uses the weapon in hand, once you have found one (the pistol, then
  the shotgun). **SELECT** switches between them.
* The HUD shows energy (3), the weapon (and shotgun shells), the torch when
  carried, and the gold boxes found in the level.
* Losing all energy shows MISSION FAILED and restarts the level from the
  last fireplace (or the level's entrance).

The demo has four levels: the run from the wolves (Level1), the caves with
the lift, the torches and the big spider (Level1b), the spider caves (Level2)
and the deep caves with the beasts (Level3). Its last map (Level10) is the
end card.

## What comes from the original

Everything is read from the `.pdx` bundle by `tools/pdx.py`:

| From | Used for |
|---|---|
| `Assets/levels/*.tmj` | Levels: tile layers, decor objects, collision tags, game objects and their properties |
| `leveltiles.pdt`, `skytiles.pdt` | Tiles |
| `Assets/levels/*.pdt/.pdi`, `Assets/hud` | Sprites (hero, spiders, snakes, wolves, yeti, big spider, the beast, the old man), objects, HUD icons |
| `Assets/fonts/Legend-bold.pft` | Text (drawn with a 1-px outline, as the HUD does) |
| `Assets/levels/cutscenes/*.json` | Cutscenes: dialog, the hero's scripted moves, the chases, doors |
| `Assets/menu-bg1`, `game-title` | Title screen |

The rules come from the compiled Lua (`main.pdz` etc.). The Playdate runs a
Lua 5.4 variant; `tools/luadis.py` disassembles it (the 5.4.0-beta opcode
table with LOADFALSE/LFALSESKIP/LOADTRUE appended as 81-83) and prints each
instruction with a reconstructed expression; `tools/luacompact.py` keeps the
statements only. Listings go to `pdx-out/lua-dis/`.

Kept from the original:

* the hero's speeds per tick (run 3.3, climb 2.1, gravity 0.9, slide 3,
  sloping rope 5), the slide phases (start, loop to 20, end at 22), walls
  stopping the hero at the centre of his cell, the rope hanging heights, the
  slope shapes of tags 4/5/25-28, ladders, ropes, sloping ropes, low walls
  (tag 15) and spikes (tag 17);
* 15 fps animations, the game tick at ~25 Hz (the demo runs at 24 fps);
* gold boxes, exits and entry points, fireplaces, levers, lifts (with their
  pause at each end), triggered walls, rising stairs, the torch and torch
  stands, TNT breaking the wooden wall;
* spiders (zones, bites, knocked over by a slide), snakes, the scripted
  wolf/yeti and big-spider chases (sprint when far, pace when close), the
  pistol and shotgun.

## What is different

* **Picture:** 320 x 216 instead of 400 x 240, so you see less of the level.
  The parallax of the background layers is not kept (they scroll with the
  level), and the Level1 foreground clouds are left out.
* **Colours:** the art stays 1-bit, but the far background layers are drawn
  in a dimmer tint and the outdoor level has a pale blue sky.
* **Darkness:** the dark caves dim the whole palette (portals fade it as in
  the original, the torch and burning stands brighten it) instead of
  dithered darkness with light circles.
* **The beasts (Chaser):** a simpler AI than the original's - they hear the
  hero moving within 170 x 150 px (not while he hangs on a rope), go where
  they heard him or home, use ladders when the target is above or below,
  turn back when stuck, and bite. Pistol bullets ricochet; the shotgun
  knocks them out.
* **Chasers in cutscenes** wait 36 px behind the hero and do not attack
  while a cutscene holds him.
* **Sound:** short POKEY effects replace the sampled sounds; there is no
  music yet.
* Not ported: the level map/summary screens, saving between sessions,
  artefact pickups (not in these maps), the off-screen enemy pointer.

## How it works

The levels and sprites are stored in VBXE memory **bit-sliced**: four 1-bit
atlases share one byte region, atlas *s* using bit *s* for black pixels and
bit 4+*s* for white ones. An image is drawn with two blitter passes in mode 1
(write if not zero): AND = 1<<*s* writes palette index 1<<*s* on its black
pixels, AND = 16<<*s* writes 16<<*s* on its white ones. All the art (about
680 K pixels) takes 210 KB this way, and the slot picks the colours.

Each level cell has a *recipe*: the list of images (tile pieces of every
layer, decor objects cut to the cell) to draw into it. The cell recipes,
cell map, collision tags and front layer are built by `tools/assets.py`.

The screen is rebuilt every tick: a 352 x 256 ring of level cells (the
cache) holds the area around the camera and only gets the column or row
that scrolls in; each picture copies the camera's view from it into the back
framebuffer (up to four blits), then draws the objects, the hero, the front
layer and the HUD/dialog strip, and the framebuffers swap.

The OS ROM is switched off after loading: its RAM holds the image tables
(copied from VRAM) and the object state, and the game's own NMI counts frames
and plays the sound.

## Layout

| Path | Contents |
|---|---|
| `dig.asm` | Start, input, main loop, levels, camera, death and the end |
| `src/hero.asm` | The hero's movement (also run for the beasts) |
| `src/objects.asm` | Objects: gold, exits, enemies, levers, lifts, walls, stairs, TNT, light, bullets |
| `src/chaser.asm` | The beasts' AI |
| `src/script.asm` | Cutscene scripts, checkpoints, scripted chasers, NPCs |
| `src/render.asm` | Images, the cell cache, compose, front layer |
| `src/text.asm` | Text strip, HUD, dialog |
| `src/title.asm` | Title screen |
| `src/sound.asm` | POKEY effects |
| `src/vbxe.asm` | VBXE detection, MEMAC, upload, blitter list, XDLs, palette |
| `tools/assets.py` | Converts the `.pdx` data; writes `gen/` (and level previews in `gen/preview`) |
| `tools/build.py` | assets, MADS, XEX with the VRAM upload segments |
| `tools/pdx.py` | Readers for Playdate images, tables, fonts, `.pdz` |
| `tools/luadis.py`, `tools/luacompact.py` | Lua bytecode listings |

## Testing

```sh
python3 tools/test_scroll.py                  # every picture vs the reference render while scrolling
python3 tools/play.py --level 2 "W10 R36 D40 U40"   # drive the hero headless, log + screenshots
python3 tools/speed.py --level 2 --at 600,700 # ticks per second while running
python3 tools/altirra.py OUTDIR script.txt    # the same in Altirra (VBXE, muted)
```

`tools/atari_emu.py` (from `atari/slick`) is the headless Atari + VBXE
model. `play.py` takes `--level`, `--at X,Y` and `--poke LABEL=VALUE`.
`altirra.py` writes a portable Altirra profile (standard settings plus VBXE,
audio muted) in `%TEMP%\digpit`, so the user's profile is not changed; its
`stick` command feeds the game's test input (`dbg_on`).

Checked so far: scrolling matches the reference render; ladders, ropes,
sloping ropes, slopes, slides, lifts, levers, gold, exits, darkness, spider,
snake, beast and chase behaviour headless; the title and Level1/Level2 in
Altirra (about 23 ticks per second there as well).
