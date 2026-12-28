"""Every picture of the game: name -> (frame width, frame height, frames, kind).
kind: loop, once (plays one time), tiles (no animation), full (opaque picture), logo.
FAMILY: the colour family a picture must belong to (see ART-BRIEF.md, "Colour is the rule")."""
FIG, CELL = (32, 48), (32, 32)
SPEC, FAMILY = {}, {}


def add(name, size, n, kind='loop', family=None):
    SPEC[name] = (*size, n, kind)
    FAMILY[name] = family


for who, fam in (('romek', None), ('green', 'green')):
    for act, n, kind in (('idle', 8, 'loop'), ('wait', 12, 'loop'), ('down', 6, 'loop'), ('up', 6, 'loop'),
                         ('side', 6, 'loop'), ('push_down', 4, 'loop'), ('push_up', 4, 'loop'),
                         ('push_side', 4, 'loop'), ('bump', 4, 'once'), ('win', 8, 'loop'),
                         ('die', 8, 'once'), ('wake', 8, 'once')):
        add(who + '_' + act, FIG, n, kind, fam)
add('romek_warp', FIG, 8, 'once')
add('body', FIG, 6, 'loop', 'grey')
add('body_green', FIG, 6, 'loop')

add('floor1', CELL, 8, 'tiles', 'brown')
add('floor2', CELL, 8, 'tiles', 'brown')
add('wall1', CELL, 16, 'tiles', 'yellow')
add('wall2', CELL, 16, 'tiles', 'yellow')
add('decor', CELL, 6, 'tiles')
add('torch', CELL, 6)
add('gate', CELL, 8)

for c in ('yellow', 'green'):
    add('crate_' + c, FIG, 6, 'loop', c)
    add('key_' + c, CELL, 8, 'loop', c)
    add('lock_' + c, CELL, 6, 'loop', c)
    add('unlock_' + c, CELL, 8, 'once', c)
add('target', CELL, 6, 'loop', 'blue')
add('target_on', CELL, 6, 'loop', 'blue')
add('flag_closed', FIG, 8, 'loop', 'red')
add('flag_open', FIG, 8, 'loop', 'yellow')
add('hazard', CELL, 8, 'loop', 'orange')

add('fx_reset', CELL, 8, 'once', 'yellow')
add('fx_dust', CELL, 6, 'once')
add('fx_spark', CELL, 6, 'once')
add('title', (832, 468), 1, 'full')
add('logo', (480, 160), 1, 'logo')
