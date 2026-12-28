# Romek: Transition

A puzzle by NinaBirb (`transition.txt`, the PuzzleScript original), in two versions:

- **Browser:** open `transition.html`. No server or build is needed.
- **Atari XL/XE:** see `atari/README.md`.

## Browser version

| File | Content |
| --- | --- |
| `levels.js` | the 21 maps |
| `rules.js` | the rules, without any drawing |
| `view.js` | drawing and animation; `SHEETS` lists the pictures with their speed |
| `main.js` | page, keys, sound, undo, saved progress |
| `music/` | the music: `romek.py` holds the notes, all other files there are built from it |
| `art/` | the pictures, one row of frames per file; `art/spec.py` lists them |

Keys: arrows or WASD move (hold to walk on), Z undo, R restart (can be undone), 1 and 2 previous and
next level, H explains the colours, M music on or off.

**Colour is the rule** in this game: yellow things return to their place, green ones do not. New
pictures must keep the colour families in `ART-BRIEF.md`; `python3 art/check_art.py` checks them.

## Music

A tune of our own in D minor: a march on the title, a quiet version of two minutes in the game. Both versions of the
game play the same notes with the instruments of the RMT module `../atari/vbxe/examples/gacek/ingame1.rmt`.
`music/romek-title.rmt` and `romek-game.rmt` open in Raster Music Tracker. After a change in `music/romek.py` run `make`
in `atari/`: it builds the files for both versions. See `../../makeatarimusic/README.md`.

## Tests

    node tests/rules.js                       189 recorded games on all levels
    PLAYWRIGHT=... CHROME=... node tests/page.js [folder]     the page in a real browser
    PLAYWRIGHT=... CHROME=... node tests/music.js             the music in a real browser
    cd atari && python3 tools/test_rules.py [level ...]       the same games in the 6502 code (needs py65)

The boards in `tests/traces.json` were compared with the official PuzzleScript engine.
`node tests/solve.js LEVEL [seconds]` searches for the shortest solution. It needs a lot of memory for
levels 4, 7, 10, 17, 18 and 20.
