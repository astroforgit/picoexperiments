"""Tune the cartridge's encounter list for the Atari port.

Spawns are addressed by their index in the cartridge list. Every flyer keeps its
script: a formation changes where each ship heads, while all of them still come in
through the same side of the screen.
"""

# Repeated two-column streams become formations that sweep across the playfield.
FORMATIONS = {
    31: (64, 50, 78),                                # Opening chevron,
    35: (36, 92, 22, 106, 64),                       # widening to the edges.
    43: (22, 34, 46, 58, 70, 82, 94, 106),           # Left to right sweep.
    88: (40, 52, 64, 76),                            # Two crossing diagonals.
    94: (88, 76, 64, 52),
    156: (22, 106, 34, 94, 46, 82, 58, 70),          # Pincer closing on the centre.
    188: (34, 46, 58, 70, 82),
    307: (87, 74, 61, 48, 61, 74, 87),               # Snake.
}
# The second fan ship leaves room between the two spirals.
MOVES = {214: 2815}
# (cartridge spawn to copy, scroll position, target column): these fill the long
# stretches where the cartridge has only scenery.
EXTRA = (
    [(11, 4504 - 4 * i, x) for i, x in enumerate((100, 88, 76, 64, 52))]
    + [(288, 3396 - 13 * i, 120) for i in range(4)]
    + [(195 + i, 3310 - 7 * i, x) for i, x in enumerate((26, 64, 102))]
    + [(164, 3232 - 4 * i, x) for i, x in enumerate((64, 50, 78, 36, 92))]
    + [(22, 1660 - 8 * i, x) for i, x in enumerate((44, 84, 56, 72))]
    # Tougher craft hold the quiet stretches: missile boats and a spiral skimmer.
    + [(115, 4444, 88), (115, 3380, 36), (75, 3352, 88), (115, 1612, 64)]
)


def tune(entries):
    """Take and return (scroll, entry) pairs, with each entry's delta recomputed."""
    def aim(entry, column):
        entry = dict(entry)
        door = int(entry[2]) + int(entry[3])
        entry[2], entry[3] = str(column), str(door - column)
        return entry

    tuned = [[world, entry] for world, entry in entries]
    for first, columns in FORMATIONS.items():
        for i, column in enumerate(columns, first):
            assert (entries[i][1][5], entries[i][1][6]) == ('1', '2'), i
            tuned[i][1] = aim(entries[i][1], column)
    for i, world in MOVES.items():
        tuned[i][0] = world
    tuned += [[world, aim(entries[i][1], column)] for i, world, column in EXTRA]
    tuned.sort(key=lambda pair: -pair[0])        # Stable: ties keep cartridge order.
    result, above = [], int(entries[0][1][1]) + entries[0][0]
    for world, entry in tuned:
        entry = dict(entry)
        entry[1] = str(above - world)
        above = world
        result.append((world, entry))
    return result
