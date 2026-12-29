"""Pictures of Romek (the board: ../tiles/spec.py): name -> (width, height, frames).  One pixel in the file is one
Atari pixel; check_art.py shows them in the real proportions."""
HERO = {'outline': (52, 20, 0), 'skin': (240, 160, 88), 'jacket': (160, 80, 24), 'jeans': (40, 96, 220)}
W, H = 10, 20
SPRITES = {'idle': 4, 'wait': 6, 'down': 4, 'up': 4, 'side': 4, 'push_down': 2, 'push_up': 2, 'push_side': 2,
           'bump': 2, 'win': 4}
SPEC = {'hero_' + n: (W, H, k) for n, k in SPRITES.items()}
