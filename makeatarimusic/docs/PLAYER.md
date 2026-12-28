# Putting the music into a game

## Atari (MADS)

```asm
MUS_ZP = $8a                            ; two free bytes of the zero page

        jsr mus_init                    ; once; POKEY ready, silence
        lda #MUS_TITLE                  ; MUS_ + name of the section, from the data file
        jsr mus_start
        lda #7                          ; deferred vertical blank
        ldx #>vbi
        ldy #<vbi
        jsr $e45c                       ; SETVBV
        ...
vbi     cld
        jsr mus_frame
        jmp $e462                       ; XITVBV

        icl '../../makeatarimusic/player/player.asm'
        icl 'music/mysong.asm'
```

| Name | Meaning |
|---|---|
| `mus_start` | A = section; begins at once, may be called while the interrupt runs |
| `mus_stop` | silence; `mus_on` is 0 after it, also when a section without loop has ended |
| `mus_mute` | not 0: silent, but the song goes on |
| `mus_sfx` | not 0: voice 4 belongs to a sound effect |

**Without the OS's vertical blank** call `mus_frame` once a frame from your own interrupt or main loop. It changes A, X, Y.

**Sound effects** use voice 4 (`$d206`, `$d207`), which otherwise has the drums. Set `mus_sfx` to a value that is not 0
together with the first `AUDC4`, and to 0 when the effect ends. Leave AUDCTL at 0.

**Memory:** about 500 bytes for the player, 2 to 4 KB for a song. If there is no large hole, give the free pieces:

    amusic.py build mysong.py --regions 4a00-4fff,8a60-8fff,9b00-9fff

Then `mysong.asm` sets its own `org`, so include it at the end of the program. Take only memory that the game really never
writes: run the game, compare the pieces with the file (see Romek), and do not trust a memory map alone. Player and data
must stay visible in the interrupt: not under a cartridge bank, the VBXE window or the OS ROM.

**Time:** about 1100 of the 35568 cycles of a PAL frame at most (`check` prints it for your song).
**NTSC:** found by the PAL flag of GTIA; rows get 6 frames for 5, so that the tempo stays.

## Browser

```html
<script src="music/mysong.js"></script>
<script src="music/pokey.js"></script>
```
```js
const music = AtariMusic(ATARI_SONGS.mysong);
music.play(audioContext, 'title', { gain: .35 });   // the same section again: nothing happens
music.play(audioContext, 'game');                   // another one: short fade
music.gain(.1); music.stop(); music.playing;        // name or null
```

- Works from `file://`. The sound is computed at the first `play` (0.1 to 0.3 seconds for two minutes) and then kept,
  about 10 MB a minute at 44.1 kHz. It loops without a gap.
- Browsers allow sound only after a key or click: call `play` from such an event. Suspend the context when the page is hidden.
- `pokey.js` imitates POKEY closely, but not exactly (spectrum 95 to 97 % like ASAP in our songs).

Examples: `steamlinejs/transition/main.js` and `atari/main.asm` there.

## Data format

| Table | Content |
|---|---|
| `mus_first`, `mus_end`, `mus_loop`, `mus_speed` | per section: lines and frames of a row; loop 255 = stop |
| `mus_l0` to `mus_l3` | per line: pattern number of every voice |
| `mus_p0` ... | `MUS_ROWS` bytes: 0 go on, 255 off, else note + 64 * instrument of the voice |
| `mus_band` | four instruments for every voice |
| `mus_i0` ... | AUDC of all frames, then half tones (96 = fixed AUDF), then fine tune or AUDF |
| `mus_ilen`, `mus_iloop` | frames of an instrument, and where it goes on after the last one |
| `mus_pitch` | AUDF of the notes: pure from 0, bass from 64, deep bass from 128 |

## Traps we met

- RMT's bass (distortion C) has pitch tables of its own. Pure values there sound wrong, not just low.
- In the frame after a strike the volume is highest: compare from the first audible frame, not the second.
- An effect that writes `AUDC4` without `mus_sfx` is overwritten in the next frame.
- An RMT module can begin with `RMT4` or with `$ff $ff` and addresses; ASAP and the tool take both.
