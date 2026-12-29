"""Tiles of the board, 12x16 pixels, one row of frames per file: name -> frames."""
W, H = 12, 16
COLOURS = {'floor': (108, 60, 20), 'dark': (40, 14, 4), 'yellow': (250, 216, 60), 'green': (120, 214, 40),
           'blue': (56, 120, 232), 'orange': (240, 120, 40)}
TILES = {'wall1': 16, 'wall2': 16, 'floor': 4, 'gate': 4, 'target': 2, 'hazard': 4, 'flag_closed': 2, 'flag_open': 4,
         'crate_yellow': 1, 'crate_green': 1, 'crate_yellow_on': 2, 'crate_green_on': 2, 'key_yellow': 4, 'key_green': 4,
         'lock_yellow': 1, 'lock_green': 1, 'body': 2, 'body_green': 2}
# colours besides floor
ALLOWED = {'wall': 'dark', 'floor': 'dark', 'gate': 'dark yellow', 'target': 'blue', 'hazard': 'dark orange',
           'flag_closed': 'dark yellow', 'flag_open': 'dark yellow', 'crate_yellow': 'dark yellow', 'crate_green': 'dark green',
           'crate_yellow_on': 'yellow blue', 'crate_green_on': 'green blue', 'key_yellow': 'dark yellow',
           'key_green': 'dark green', 'lock_yellow': 'dark yellow', 'lock_green': 'dark green', 'body': 'dark yellow',
           'body_green': 'dark green'}


def allowed(name):
    return ['floor'] + ALLOWED['wall' if name.startswith('wall') else name].split()
