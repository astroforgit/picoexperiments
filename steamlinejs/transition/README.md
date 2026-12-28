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
| `art/` | the pictures, one row of frames per file; `art/spec.py` lists them |

Keys: arrows or WASD move (hold to walk on), Z undo, R restart (can be undone), 1 and 2 previous and
next level, H explains the colours.

**Colour is the rule** in this game: yellow things return to their place, green ones do not. New
pictures must keep the colour families in `ART-BRIEF.md`; `python3 art/check_art.py` checks them.

## Tests

    node tests/rules.js                       189 recorded games on all levels
    PLAYWRIGHT=... CHROME=... node tests/page.js [folder]     the page in a real browser
    cd atari && python3 tools/test_rules.py [level ...]       the same games in the 6502 code (needs py65)

The boards in `tests/traces.json` were compared with the official PuzzleScript engine.
`node tests/solve.js LEVEL [seconds]` searches for the shortest solution. It needs a lot of memory for
levels 4, 7, 10, 17, 18 and 20.
