# Kwantowe Atari: art brief for the new theme

Marcin's decision: the game is called **KWANTOWE ATARI**. The heroine is a **sexy spy girl in black latex clothes**. The duplicator pads
become **quantum Atari computers that look like the RM 800XL project** (Revive Machines' modern remake of the Atari 800XL).
The rules are the same: whatever stands on one quantum Atari is copied onto the other one.

This file replaces the parts of `ART-BRIEF.md` about hero, pads, title and panel. Everything else there still holds: sizes, frames, exact
RGB values, the 4x8 rule, light from the top left, the Alien style. Your first version is kept in `art/first-version/`.

## The spy

A grown woman, elegant, cool and sure of herself: the secret agent of a sixties spy film. Glossy black latex catsuit, closed up to the
collar, belt, gloves, boots, long red hair or a high ponytail. Her appeal comes from silhouette, attitude and shine. Keep it to that: fully
dressed, action poses, no nudity, no pin-up poses or close-ups of the body. An invented person, no likeness of an actress.

`hero_down`, `hero_up`, `hero_side`, `hero_idle`: 4 frames each, 8x16 pixels as before.

- **The problem to solve: black on a dark blue floor with black shadows.** She must be found at once, also beside a wall. Give the suit
  `steel` highlights along the lit edge (that is the shine of latex) and a clear light outline on at least one side.
- `orange` now is hair and face, still only hers and free everywhere. It is a hardware sprite and will be shown as a warm red-orange.
  Much of it: hair is her mark at this size. `amber` = belt buckle or light on the face.
- Readable as a woman by hair, waist and walk, not by exaggeration. In `hero_idle` she looks round, flicks her hair, checks her watch.

## The quantum Atari

`hole` (4 frames) and `hole_off` (1). An 800XL seen from above, filling the field: wide low case, light lower part, **dark upper part
with ventilation slots**, a dark keyboard block of small keys, a column of light function keys at the right. Light = `steel`, dark = `black`
or `floor`, and a **green quantum glow** that moves round or across it: orbiting particle, flickering keys, a second shifted outline.

- Two of them in a level, they must be the first thing one sees after the spy.
- `hole_off` = the same computer without green, dark, while something stands on it.
- `black` and `green` never in the same 4x8 block, as before: for example black keyboard below, green glow above.
- Shape and mood only. No Atari logo or other trademark drawings.

## `art/title.png`, 160x120

The name **KWANTOWE ATARI** in two lines if that reads better, with all letters clear (W and N wide enough, no H for N). The spy at the left, her quantum
copy at the right, half made of green particles, between them the quantum Atari as a real, recognisable 800XL in perspective, glowing.
Something green with teeth may wait in the dark. At most 4 colours in a row; the last 6 rows dark.

## `art/panel.png`, 160x24

As your first one, with her portrait (hair!) instead of the soldier, a small 800XL instead of the pads in the middle, and Polish words:
**POZIOM** before the first box, **RUCHY** before the second. The boxes stay exactly where they are.

## Three small corrections of tiles

- `exit`: chevrons in `green` instead of steel, larger, so that the way out is not taken for a part of the wall. The checker allows it.
- `plate_b`: its mark reads as one letter I. Two separate bars, like on `gate_b`.
- `gate_a` closed: quieter pattern, it should read as a barrier with one mark, like `gate_b`.

Order: hero, hole and hole_off, note, corrections, title, panel.
