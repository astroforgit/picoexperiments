"""Every picture of the game: name: (frame width, frame height, frames, kind).
kind: loop = animation that repeats, once = plays once, tiles, full = opaque picture, cut = with holes"""
SPEC = {
    'hero_idle': (32, 48, 8, 'loop'), 'hero_hic': (32, 48, 6, 'once'), 'hero_down': (32, 48, 8, 'loop'),
    'hero_up': (32, 48, 8, 'loop'), 'hero_side': (32, 48, 8, 'loop'), 'hero_bump': (32, 48, 4, 'once'),
    'hero_keys': (32, 48, 6, 'once'), 'hero_fall': (48, 48, 10, 'once'),
    'manhole': (24, 24, 6, 'loop'), 'thug_idle': (32, 48, 6, 'loop'), 'thug_swing': (32, 48, 6, 'once'),
    'fight': (48, 48, 8, 'loop'), 'beaten': (48, 48, 6, 'loop'),
    'keys_home': (16, 16, 8, 'loop'), 'keys_car': (16, 16, 8, 'loop'), 'mark': (16, 16, 8, 'loop'),
    'door': (48, 48, 4, 'loop'), 'door_enter': (48, 48, 10, 'once'),
    'car': (48, 48, 4, 'loop'), 'car_enter': (48, 48, 8, 'once'),
    'cop_walk': (32, 48, 8, 'loop'), 'cop_knock': (32, 48, 6, 'once'), 'cop_arrest': (48, 48, 8, 'loop'),
    'am_pigeon': (16, 16, 8, 'loop'), 'am_cat': (24, 16, 8, 'loop'), 'am_rat': (16, 16, 6, 'loop'),
    'am_paper': (16, 16, 8, 'loop'), 'am_drone': (16, 16, 8, 'loop'),
    'title': (320, 232, 1, 'full'), 'logo': (240, 56, 1, 'cut'), 'hud': (320, 24, 1, 'full'),
    'steps': (20, 20, 8, 'tiles'), 'scene_home': (160, 96, 6, 'scene'), 'scene_jail': (160, 96, 6, 'scene'),
}
# Where they stand: planter, lamp and the people on the pavement; trzepak, stall, hedge, crates in the
# yard behind it; roadworks (one cell) and parked (a car, two cells wide) on the road
OBSTACLES = ('planter', 'lamp', 'hedge', 'stall', 'crates', 'roadworks', 'parked', 'granny', 'accordion', 'guard', 'trzepak')
# the 10 tiles of a street: pavement A, B; upper lane A, B (kerb above, dashes below);
# lower lane A, B (dashes above, kerb below); zebra crossing on the upper, lower lane; yard A, B
for _n in OBSTACLES:
    SPEC['ob_' + _n] = (32, 48, 8, 'loop')          # 1-5 idle, 6-8 reaction
SPEC['ob_parked'] = (56, 48, 8, 'still')             # cells: x 4-51
for _n in range(1, 5):
    SPEC['ground%d' % _n] = (24, 24, 10, 'ground')
    SPEC['edge%d' % _n] = (320, 208, 1, 'edge')
