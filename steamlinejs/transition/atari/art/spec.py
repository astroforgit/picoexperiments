"""Pictures of the standard Atari version: name -> (width, height, frames).  One pixel in the file is one
Atari pixel; tools/check in check_art.py shows them in the real proportions."""
COLOURS = {'dark': (52, 20, 0), 'orange': (232, 100, 24), 'white': (240, 240, 240), 'blue': (40, 96, 220),
           'gray': (136, 136, 136), 'green': (88, 224, 144), 'yellow': (244, 212, 60), 'brown': (92, 52, 20)}
HERO = {'outline': (52, 20, 0), 'skin': (240, 160, 88), 'jacket': (160, 80, 24), 'jeans': (40, 96, 220)}
W, H = 10, 20
SPRITES = {'idle': 4, 'wait': 6, 'down': 4, 'up': 4, 'side': 4, 'push_down': 2, 'push_up': 2, 'push_side': 2,
           'bump': 2, 'win': 4}
TILES = {'wall1': 16, 'wall2': 16, 'floor': 4, 'target': 2, 'crate_yellow': 1, 'crate_green': 1,
         'crate_yellow_on': 1, 'crate_green_on': 1, 'lock_yellow': 1, 'lock_green': 1, 'key_yellow': 4,
         'key_green': 4, 'flag_closed': 2, 'flag_open': 4, 'hazard': 4, 'body': 2, 'body_green': 2, 'gate': 4,
         'torch': 3}
SPEC = {'hero_' + n: (W, H, k) for n, k in SPRITES.items()}
SPEC.update({n: (6, 14, k) for n, k in TILES.items()})
