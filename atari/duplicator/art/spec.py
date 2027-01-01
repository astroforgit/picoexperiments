"""Pictures of Duplicators.  One row of frames per file, art/tiles/NAME.png, every frame 8x16 pixels."""
W, H = 8, 16                       # an Atari pixel is twice as wide as high: a field is square on the screen
COLOURS = {'floor': (16, 40, 104), 'black': (0, 0, 0), 'steel': (112, 168, 224), 'amber': (240, 176, 48),
           'green': (96, 208, 64), 'orange': (232, 104, 24)}
# name: (frames, colours, may be transparent)
GROUND = 'floor black steel amber green'
TILES = {
    'wall': (16, 'floor black steel', False),
    'wall_cable': (3, 'steel amber', True),
    'floor': (4, 'floor black', False),
    'cable': (8, 'black steel', True),
    'hole': (4, GROUND, False), 'hole_off': (1, GROUND, False),
    'plate_a': (2, GROUND, False), 'plate_b': (2, GROUND, False),
    'gate_a': (2, GROUND, False), 'gate_b': (2, GROUND, False),
    'door': (1, 'floor black steel amber', False), 'exit': (4, GROUND, False),
    'crate': (1, 'floor black steel amber', True), 'key': (4, 'floor black steel amber', True),
    'enemy': (4, 'floor steel amber green', True), 'enemy_run': (2, 'floor steel amber green', True),
    'hero_down': (4, 'black steel amber orange', True), 'hero_up': (4, 'black steel amber orange', True),
    'hero_side': (4, 'black steel amber orange', True), 'hero_idle': (4, 'black steel amber orange', True),
    'vanish': (4, 'floor steel amber green', True),
}

# ---- animations (ART-BRIEF-ANIMATIONS.md): things that lie over the floor, all transparent ----
SPY, THING, ALIEN = 'black steel amber orange', 'floor black steel amber', 'floor steel amber green'
ANIMATIONS = {
    'hero_push_down': 2, 'hero_push_up': 2, 'hero_push_side': 2, 'hero_wait': 8, 'hero_caught': 4, 'hero_win': 4,
    'enemy_idle': 6, 'enemy_run_down': 4, 'enemy_run_up': 4, 'enemy_run_side': 4, 'enemy_bite': 4,
    'key_shine': 6, 'crate_shine': 4, 'door_open': 4, 'gate_a_move': 2, 'gate_b_move': 2, 'beam': 4,
    'cable_on': 16, 'wall_cable_on': 6}
for _n, _f in ANIMATIONS.items():
    TILES[_n] = (_f, SPY if _n.startswith('hero') else ALIEN if _n.startswith(('enemy', 'beam')) else THING, True)
