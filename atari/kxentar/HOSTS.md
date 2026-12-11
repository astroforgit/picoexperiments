# Host functions (kx.exe natives the scripts call)

Scripts call `host_N(args)` (ICP `c5 19 N ...`). The original passes the low
16 bits of each argument; the result is AX zero-extended. On the Atari a
host is the label `h_<hex>` in `src/*.asm` (args in `ha`, `ha+2`, ...;
count in `hargc`; result in `hret`). Hosts without a routine return 0.

Addresses are kx.exe image offsets (segment 0). The x86 code uses a Pascal
convention (first argument deepest on the stack) and also gets the first
three argument words in AX, DX, BX.

## Graphics driver (segment 0CA5 entry 1584, CX = routine)

The driver keeps its own state in its code segment.

| host | routine | meaning |
|---|---|---|
| 29 (x, y) | 060C | text/draw cursor := x, y (pixels, 640x400) |
| 2a (fg, bg) | 05FC | colours |
| 3b (fg, bg, c) | 05F0 | colours + third colour |
| 37 (bits) | 04B4 | attribute bits on |
| 38 (bits) | 04BE | attribute bits off |
| 3e () | 0636 | push cursor (8 deep) |
| 3f () | 065B | pop cursor |
| 42 (x, y, w, h, c) | driver 0E99:06C8 cx=1AE | filled box |
| 44 (x1, y1, x2, y2, c) | cx=0088 | box outline |
| 46 (x, y, w, h, c) | cx=0048 | ? |
| 74 () | | 42(0, 0, 640, 400, 0): clear the screen |

## Pictures

`51(n)` / `52(n)` show picture n (52 sets G+1485 = 1 while loading).
Numbers map to VOL files (tables DS:0792 / DS:079C):

| n | file | entry |
|---|---|---|
| 0-15 | KXCEL | n |
| 16-162 | KXCHP | n-16 |
| 163-207 | KXENM | n-163 |
| 208-303 | KXPIC1..4 (20, 17, 29, 30 entries) | |
| 304-325 | KXOPEN | n-304 |
| 326-333 | KXEND | n-326 |
| 334-370 | KXFACE | n-334 (face f = picture 0x14D+f) |
| 371-392 | KXETC | n-371 |
| 393-411 | KXOPENF | |
| 412-426 | KXDEMOF | |

VOL file ids (DS:06EC names, prefix KX, or KR when G+9 is set): 0 CEL,
1 MAP, 2 SEQ, 3 CHP, 4 DAT, 5 FACE, 6 OPEN, 7 END, 8 ENM, 9 ETC, 10 EMI,
11 ICP, 12 TXE, 13 ASQ, 14 PICA, 15-18 PIC1-4, 19 OPENF, 20 DEMOF.
`106(file, entry)` opens one; `107(h)` closes; `63(name, seg, buf, pos32,
len)` reads a plain file.

KXETC: 8 in-game frame (32,40 464x240), 9 dialogue box with face, 10
dialogue box, 11 menu box, 12 DK3 title, 13 effects strip (288,352), 14/16
map view frames, 15 in-game screen frame, 17 KoX title, 18 Megatech, 19
demo title, 20 DK3 frame, 21 icon column (576,0 64x208).
Scripts load only ETC 8, 12-15, 17, 19, 21 and one PIC1-4 picture
themselves; faces, characters, enemies and tiles come from native code.

## Text

`58(n)` loads message bank n (KXTXE entry n; the same number as the
script), returns 1 if it exists; G+14A7 = result. Bank: 'CX', 0x0100,
count, 16, id table offset, string offset table offset, size; strings are
`[face:Name] text` ending in 1F 1F, chars = (0x1F - byte) & 0xFF, "DM" =
the player's name.

Dialogue `f_43CA(face, first, last)`: messages first..last step G+13A2
(10), each by `f_41A1(face, id)`; stops early on a skip key when G+1481.
- `c8(n)` = (0, n, n), `c9(a, b)` = (0, a, b), `ca(n)` = (G+1356, n, n),
  `cb(a, b)` = (G+1356, a, b), `cc(n)` = (-1, n, n).
`88(n)` copies message n of bank 0x3368 into DS:18F0 and returns the
pointer; `89(n)` the same for the current bank (0x3384, DS:16F0).

## Misc

| host | meaning |
|---|---|
| 58 (n) | load message bank n -> 1/0 |
| 6d () | wait until no key is down |
| 6e () | wait for a key (6d first) |
| 6f () | key state (66 / 47 / 48) |
| 70 () | palette := DS:06C6 (16 x 2 bytes GRB) |
| 71 () | palette := DS:3A22 unless G+1491 / G+1482 |
| 72 () / 73 () | fade (c7) between palettes DS:22CA and DS:3A22 |
| 88 (n) | message n of bank 0x3368 -> pointer (DS:18F0) |
| a5 (p) | free a buffer |
| ad / ae / af / b0 / b1 | f_4FF5(0 / 2 / 3 / G+1396 / G+1396^1) |
| ba (v) | b6(v >> 4, v & 15) |
| c0 (s) | strlen + 1 |
| f3 () | 0x1234 (copy check) |
| 1007 (dst, fmt, ...) | sprintf |
| 1005 (fmt, ...) | printf to the text screen |

## Pages and copies

G+139C selects the drawing page: 0 / 1 VGA pages, 2 / 3 two 640x400 memory
buffers (4 planes of 32000 bytes) that share one segment (G+14CC) and are
swapped through XMS when the page changes (f_4FF5). `aa(n)` pushes the page
and selects n, `ab()` pops it. `50(n)` loads picture n into the memory page
(G+1485 = 2: without its palette); `5f()` loads picture 0x71 there when
G+23A is set. Host 51 records the picture's x, y, w, h at G+13E6..13EC and
x / 8, w / 8 at G+13EE / 13F0.

`1000(src, page, w/8, h, dst, page)` copies a block (offsets y * 80 + x / 8,
page >= 2 = the memory page); `1001` is the same with colour 0 transparent.
`7a()` saves the last picture's rectangle of the memory page and returns a
handle, `7b(h)` puts it back and frees it.

On the Atari: page n at VRAM n * $10000 (640x200 HR), fonts $40000 /
$50000, saved rectangles from $60000.

## Dialogue

`89(n)` / `88(n)` = f_4313: copy message n (script bank / system bank) and
parse it (f_71A1) into DS:16F0 / DS:18F0. Result: lines, each NUL-ended,
then an empty line. A header `[c:Name]` at the start: c = colour digit
(G+134A; palette entry 8 := DS:06A6[c & 7] via host c6), `#n` / `!n` picks
G+1464 from DS:2340, `+` makes the face -1, a two-letter code (`DM` Desmond
face 0x24 name G+46A, `RF` 0x11 G+4A2, `LN` 0x0A G+4DA, `SS` DS:1C50)
sets the face G+1466. The header becomes "Name . . . ." (" ...." when
G+148A). `@XX` codes in the text expand the same way.

f_41A1(face, id): window (x, y, w, h) DS:0848 (216,72,336,100) with the
face box (ETC 9 = picture 0x17C, face 0x14D + f, f = G+1466 if > 0 else
the argument, 1..0x25), DS:0850 (152,72,336,100) with the plain box (ETC 10
= 0x17D), or DS:0858 (40,312,560,80) when G+1495 = 0 (no game frame).
G+1497 bits 1 / 2 remember which box is up (cleared by host 7e). Lines are
20 pixels, word-wrapped and justified (f_A970); a space is about 11
pixels. `dc(s)` capitalises a name.

## Map engine (in progress)

`8c()` is the town / field loop; it returns on events (G+132C). The play
area is 576x240 at (32, 40), built in an off-screen buffer (segment
G+14D4, 4 planes x 71 bytes a row) and copied to VGA in dirty 8x8 cells
(bitmap DS:23E0, 9 bytes x 30 rows). `7e()` redraws according to the
G+1330 bits (0x20 whole screen, 0x60 status panel, ...). `4f(n)` loads
KXSEQ entry n to DS:7544: 8 header words = section offsets (+ DS:751C),
pointers kept at DS:238E (G+14BC..); the people list (16-byte entries, $FF
ends) becomes 18-byte records at DS:144C.
