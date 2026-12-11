# Art brief: Knights of Xentar pictures for the Atari VBXE version

You are redrawing the pictures of the DOS game *Knights of Xentar* (1995,
a 640x400, 16-colour anime RPG) for its Atari XL/XE + VBXE port. Two jobs:

1. **Remove all nudity and sexual content.** The release these files come
   from is the adult edition. Nothing in your output may show it.
2. **Fit the pictures to the Atari screen,** which is 640x200 with 16 colours,
   so that they look good there.

Everything you need is in the `art/` folder, next to this file.

## The folder

| Path | What it is |
|---|---|
| `art/original/` | Every picture as the PC shows it (640x400 geometry), as a 16-colour indexed PNG. Use it as your reference. |
| `art/atari/` | The same pictures with every second row dropped, which is all the Atari can show today. **Your output has exactly these sizes.** |
| `art/vbxe/` | Empty. Put your finished pictures here. |
| `art/manifest.json` | One record per picture: `name`, `group`, `note`, the position (`pc`, `atari`), `palette` (16 colours), `indices_used`. |
| `tools/check_art.py` | Checks your output and writes side-by-side previews. |

File names are `<number>_<file>_<entry>.png`, for example `208_KXPIC1_00.png`.
Keep the names unchanged.

## What to redraw, in priority order

**Group A, 145 pictures: required.** These are the story and event pictures
(`KXOPEN`, `KXPIC1`–`KXPIC4`, `KXEND`, `KXOPENF`), shown during the story
with dialogue text under them. The Atari currently shows a black screen in
their place. Most are 560x300 at (40, 0); on the Atari they become 560x150.
Work in this order: `KXOPEN` and `KXOPENF` (the opening), then `KXPIC1` to
`KXPIC4` (in number order, which is story order), then `KXEND`.

**Group B, 96 pictures: optional, last.** `KXPICA` is a second picture set that
the story never loads. Do it only after group A, and apply the same rules.

**Group C, 267 pictures: check only.** These are already in the Atari game:
- `KXFACE`: dialogue portraits.
- `KXENM`: enemies.
- `KXCHP`: map tiles and characters.
- `KXCEL`: cell sheets.
- `KXETC`: frames and titles.

Look at every group C picture. If one shows nudity, for example an enemy or a
portrait, fix it under the strict group C rules below. Deliver **only** the
group C files you changed.

## Content rules (all groups)

- **No nudity at all.** No bare breasts or nipples, buttocks, or genitals. No
  see-through or wet clothing that shows them, and no "censor bars" or steam.
- **No sexual content.** No sexual acts, poses, touching or suggestive framing,
  no underwear or lingerie shots, and no undressing.
- **Clothe every character properly**, in the outfit they wear elsewhere in the
  game. The `KXFACE` portraits and the group A pictures that are already clean
  show how the main characters (Desmond, Rolf and Luna) look and dress.
- **If a picture is a sexual scene,** redraw it as a non-sexual moment of the
  same scene: the same place, the same characters clothed and talking, standing,
  fighting or reacting. The dialogue text still has to make sense next to it.
  If you cannot make a clean version that fits, draw only the location
  (background without characters) and mark it `background-only` in the report.
- **Keep the style:** 1990s anime pixel art, with the same characters, places,
  colour moods and composition wherever the content allows.
- **Change only what you must** in pictures that are already clean. For those,
  the job is only to fit them to the Atari screen.

## Format rules (all groups)

The validator enforces every rule here.

- **Indexed PNG** (palette mode, `P`) using only indices 0–15.
- **Exact size:** the size of the file with the same name in `art/atari/`. The
  width is unchanged from the PC and the height is half. Do not crop, pad or
  move content.
- **Palette colours:** every R, G and B value must be a multiple of 17 (`00 11
  22 33 … ee ff`). The original hardware has 4 bits per channel.
- **Pixel shape:** each Atari pixel is twice as tall as it is wide. A picture
  that is 560x150 in the file is shown as 560x300 on screen. Always judge your
  work stretched 2x vertically; the previews do that for you.
- **Keep it compressible.** All the pictures have to share a 4 MB cartridge,
  stored LZ-compressed. Flat colour areas and regular (ordered) dither patterns
  compress well, while random noise and error-diffusion dither do not. Use
  noise-like texture only where it matters.
- **Height is halved,** so details only one PC row thick (thin horizontal lines,
  eyes, mouths, outlines) disappear or break when rows are dropped. Redraw such
  details at Atari resolution instead of only scaling: keep faces readable, and
  use solid outlines and simple dithering. A smooth downscale makes mush.

### Groups A and B: own palette

Each picture brings its own 16 colours. You may change the palette, but:

- **Entry 0 stays `#000000`** (the screen around the picture is black).
- **Entry 7 stays `#ffffff`** (dialogue text and frames use it).
- **Do not use index 8.** While dialogue is shown, the game overwrites palette
  entry 8 with the speaker's text colour. Pixels of index 8 would change colour.
  The originals almost never use it.
- **Picture position:** the picture sits at its `atari` position, normally
  x 40, line 0. The dialogue box is drawn below and over the lower part of the
  screen, so keep the important things (faces, the action) out of the bottom
  quarter of tall pictures.

### Group C: everything fixed

These pictures are drawn with the game's shared palette and on top of the map.

- **Keep the palette exactly as it is** (same 16 colours, same order).
- **Keep every index-8 pixel exactly where it is, and add none.** Index 8 is
  the transparent colour, so the silhouette must not change. Repaint only
  inside it, for example by painting clothes over skin using the existing
  colours.
- Same size and names as `art/atari/`.

## Workflow

1. Read `art/manifest.json`. For each picture, look at `art/original/<name>.png`
   and decide whether it is clean, needs censoring or needs a redraw.
2. Draw at the `art/atari/` size, previewing at 2x height, or draw at the
   original size and then hand-fix the result after halving the height.
3. Save as an indexed PNG to `art/vbxe/<name>.png`.
4. Run `python3 tools/check_art.py art` from `atari/kxentar/`. Fix everything
   it reports. Then look at `art/preview/<name>.png`, which shows the old Atari
   version on the left and yours on the right, both stretched to the screen's
   shape.
5. Record each picture in `art/vbxe/report.json`, a list of entries like this:

   ```json
   {"name": "208_KXPIC1_00", "status": "clean | censored | redrawn | background-only",
    "change": "one line: what you changed and why"}
   ```

## Do not

- Use or look for the `KR*.VOL` files or `KX.ADV` (the explicit variants); they
  are not part of this job.
- Copy the original pictures anywhere outside this folder, or upload them to a
  public service.
- Add text, logos or signatures to the pictures.

When you finish, `tools/check_art.py` must report `0 with problems`. The port's
build will then put the pictures in `art/vbxe/` onto the cartridge in place of
the black screens.
