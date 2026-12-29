# Romek on the standard Atari: all tiles again, twice as fine

Marcin about the present board: *"The movable piece looks like a wall, it should be easy to distinguish. The doors look
horrible. Please redesign all elements. The hero is ok."* Look at `../art/in-emulator-1.png`.

Part of it was my fault: the old mode has pixels 4 times as wide as high. I now use another one: a tile has **12x16
pixels, a pixel is 2 times as wide as high** (like Romek's). Forget the old 6x14 tiles completely. This replaces jobs 012
and 007 (tiles only; the `hero_*` sheets stay).

## What the player has to understand

Romek pushes things in a world of two rooms; the screen shows one. **When he walks through the gap in the wall, the room
he left jumps back to its first state, but only the yellow things in it.** Green things stay as they are and can be
taken along. So for each thing the player asks in this order: *can I move it? does it reset? is it a goal or a danger?*

| Thing | Behaviour | Must say |
| --- | --- | --- |
| wall | never moves | "background, ignore me". Dark. **No yellow, no brick pattern that is louder than the things** |
| door (lock) | closed until a key is pushed into it; stands in a gap of the wall | "I am a door and need a key" |
| key | is **pushed** over the floor, into a door of any colour | "key", large, lies free on the floor |
| crate | is pushed, onto a target | "push me": a compact solid box with a face, clearly a separate object, light, with free floor around |
| target | a crate must stand on it; all targets full = flag opens | "something belongs here", flat on the floor |
| crate on target | done | the same crate, and clearly "right" |
| flag closed / open | exit; closed until all targets are full | rolled up and dark / large, waving, yellow |
| hazard | Romek dies on it | "danger", at once |
| body | a stone Romek; can be pushed; when the living Romek dies he wakes up in it | "a sleeping statue", with a heart |
| gate | the gap between the rooms, passing it resets the yellow things | a threshold |

Colours: **yellow = goes back when Romek leaves the room. Green = stays. Blue = goal. Orange = deadly. Dark and brown =
no meaning.** Yellow and green versions of a thing also differ by a mark (hard square or X on yellow, round leaf on green),
for colour-blind players.

## Files: `atari/tiles/NAME.png`

One row of frames, no gaps, opaque, exactly the RGB values of `spec.py`. `python3 atari/tiles/check_tiles.py` checks them and
draws `preview.png` and **`board.png`: three real levels in the real proportions. Judge there**, from a distance: each
thing must be named within one second.

| File | Frames | Colours besides `floor` |
| --- | --- | --- |
| `wall1`, `wall2` | 16 each | `dark`. Number = +1 wall above, +2 left, +4 right, +8 below. A dark solid mass with very few joints in floor colour; free sides may have a thin edge or a low front. Doors count as walls. Room 1 and room 2 differ a little. 15 is almost plain |
| `floor` | 4 | `dark`, only two or three dots; 0 = completely empty |
| `gate` | 4 | `dark`, `yellow`: threshold, moves a little |
| `target` | 2 | `blue` only |
| `hazard` | 4 | `orange` and `dark` (see the rule below) |
| `flag_closed` | 2 | `dark`, a little `yellow` |
| `flag_open` | 4 | `yellow`, `dark` |
| `crate_yellow`, `crate_green` | 1 | `yellow` or `green`, and `dark` |
| `crate_yellow_on`, `crate_green_on` | 2 | `yellow` or `green`, and `blue` instead of dark; the blue pulses a little |
| `key_yellow`, `key_green` | 4 | `yellow` or `green`, and `dark`; a small glint, always a recognisable key, never seen from the edge |
| `lock_yellow`, `lock_green` | 1 | `yellow` or `green`, and `dark`: a whole door with frame and a clear keyhole |
| `body`, `body_green` | 2 | `dark`, heart `yellow` or `green`, beats. Figure like `../art/hero_idle.png` |

**One technical rule:** inside each block of 4x8 pixels, `dark` cannot stand together with `blue` or `orange`. All other
mixtures are free. (6 blocks per tile: 3 across, 2 down.)

Order: crates, doors, keys and walls first, then a note, so that I can show them on the machine.
