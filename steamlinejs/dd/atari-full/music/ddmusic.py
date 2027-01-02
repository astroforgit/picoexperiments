"""Original music for Double Dragon (Atari XL/XE + VBXE).

Twelve new pieces, one for every place where the game asks for music. They are
not arrangements of the NES or arcade tunes. Section order is the order of the
game's own commands $20-$2B (see MUSIC_MAP in tools/build.py).

Voices follow the channels of the sound effects: effects almost never use
POKEY 1 (lead), often 2 (chords) and 4 (drums), sometimes 3 (bass).
"""
import amusic
from amusic import Section, arp, chords, drums, tune

NAME = 'ddmusic'
ROWS = 64
BAND = [['51@13', '23@12', '37@12'],
        ['16@10', '21@10', '37@10'],
        ['20@13', '43@13'],
        ['27', '2', '8', '9']]
LEAD, FULL, PLUCK = 0, 1, 2
ECHO = 2


def lead(text, inst=LEAD, up=0):
    """A tune with | between bars; every bar must have sixteen rows."""
    for bar in text.split('|'):
        n = sum(int(w.split(':')[1]) for w in bar.split())
        assert n == 16, 'bar with %d rows: %s' % (n, bar)
    return tune(text.replace('|', ' '), inst, up)


def bass(names, shape, inst=0):
    """amusic.bass without the three notes POKEY plays out of tune."""
    def fix(row):
        if isinstance(row, tuple):
            k, note = row
            if k == 0 and note >= 31:       # the G and G sharp at the top of bass 20
                return k, note - 12
            if k == 1 and note == 15:       # the low E flat of deep bass 43: bass 20 instead
                return 0, note
        return row
    return [fix(row) for row in amusic.bass(names, shape, inst)]


OFF = ['off'] + [None] * 63
ROCK = drums('k-h-s-h-k-k-s-h-' * 3 + 'k-h-s-h-k-s-s-ss')
DRIVE = drums('k-h-s-hhk-h-s-h-' * 3 + 'k-h-s-hhk-s-ssss')
FUNK = drums('k--hs-hk--k-s-ht' * 4)
HALF = drums('k-----h-s-----h-' * 3 + 'k-----h-s---s-ss')
SPARE = drums('k---h---t---h---' * 4)
HEAVY = drums('k-k-s---k-k-s-h-' * 3 + 'k-k-s---s-s-s-ss')
STAB = '..x-..x-..x-..xx'
PUSH = 'x--x--x-x--x--x-'
LONG = 'x-------x-------'
GALLOP = 'r-rrr-rrr-rro-5-'
OCTAVE = 'r-o-r-o-r-o-5-n-'
RIFF = 'r--r--o-r--r5-n-'

# $20 title, and the gate of the last mission: A minor, proud
t_open = [OFF, chords('Am Am F G', 'x-----x-----x---'), bass('Am Am F G', 'r-----r-----r-n-'),
          drums('k-----k-----k---' * 3 + 'k-----k-s-s-ssss')]
t_a = [lead('a5:4 r:2 e5:2 a5:2 b5:2 c6:4 | c6:2 a5:2 f5:6 r:2 a5:4 | b5:4 d6:4 b5:4 g5:4 | a5:10 r:2 e5:4'),
       chords('Am F G Am', STAB), bass('Am F G Am', OCTAVE), ROCK]
t_a2 = [lead('a5:4 r:2 e5:2 a5:2 b5:2 c6:4 | c6:4 a5:4 f5:4 a5:4 | g#5:4 b5:4 e6:4 d6:2 b5:2 | a5:10 r:6'),
        chords('Am F E Am', STAB), bass('Am F E Am', OCTAVE), ROCK]
t_b = [lead('f5:6 a5:2 d6:4 c6:4 | c6:2 b5:2 a5:8 r:4 | f5:6 a5:2 d6:4 a5:4 | b5:6 g#5:2 e5:4 r:4'),
       chords('Dm Am Dm E', PUSH), bass('Dm Am Dm E', GALLOP), DRIVE]

# $28 the street of mission 1: E minor, a walking rock groove
NS = 'Em Em G A'
s_riff = [lead('e5:2 r:1 e5:1 g5:2 e5:2 a5:2 g5:2 e5:4 | r:4 b5:2 a5:2 g5:2 e5:4 r:2 | '
               'd5:2 r:1 d5:1 g5:2 b5:2 a5:2 g5:2 d5:4 | e5:2 a5:2 c#6:4 b5:2 a5:2 e5:4'),
          chords(NS, STAB), bass(NS, RIFF), FUNK]
s_riff2 = [lead('e5:2 r:1 e5:1 g5:2 e5:2 a5:2 g5:2 e5:4 | r:4 b5:2 d6:2 b5:2 g5:4 r:2 | '
                'c6:4 g5:4 e5:4 g5:4 | b5:4 a5:2 f#5:2 d#5:4 b5:4'),
           chords('Em Em C B', STAB), bass('Em Em C B', RIFF), FUNK]
s_song = [lead('e6:6 d6:2 c6:4 g5:4 | d6:6 b5:2 g5:4 b5:4 | c6:6 b5:2 a5:4 e5:4 | b5:12 r:4', FULL),
          chords('C G Am Em', PUSH), bass('C G Am Em', GALLOP), ROCK]
s_song2 = [lead('e6:6 d6:2 c6:4 g5:4 | d6:6 b5:2 g5:4 b5:4 | c6:4 e6:4 c6:4 a5:4 | b5:4 f#5:4 d#5:4 r:4', FULL),
           chords('C G Am B', PUSH), bass('C G Am B', GALLOP), ROCK]
s_break = [OFF, arp(NS, '1-3-5-8-5-3-5-3-', ECHO), bass(NS, 'r-------r---5-n-'), SPARE]

# $24 mission 2, the factory: D minor, fast and mechanical
ND = 'Dm Dm Bb C'
f_open = [OFF, arp(ND, '1-1-8-1-1-5-1-3-', ECHO), bass(ND, 'r-r-r-r-r-r-r-n-'), HEAVY]
f_a = [lead('d5:3 d5:3 f5:2 d5:2 a5:2 g5:4 | d5:3 d5:3 f5:2 a5:2 g5:2 f5:4 | '
            'd5:3 d5:3 f5:2 bb5:4 a5:4 | g5:3 e5:3 g5:2 c6:4 e5:4'),
       chords(ND, 'x-.x-.x-x-.x-.x-'), bass(ND, 'r-r-r-o-r-r-5-n-'), HEAVY]
f_b = [lead('a5:8 f5:4 a5:4 | bb5:8 g5:4 bb5:4 | c#6:8 a5:4 e5:4 | d5:4 f5:4 a5:4 d6:4', FULL),
       chords('Dm Gm A Dm', PUSH), bass('Dm Gm A Dm', GALLOP), DRIVE]
f_b2 = [lead('a5:8 f5:4 a5:4 | bb5:8 d6:4 bb5:4 | e6:6 c#6:2 a5:4 c#6:4 | d6:12 r:4', FULL),
        chords('Dm Gm A Dm', PUSH), bass('Dm Gm A Dm', GALLOP), DRIVE]

# $25 mission 3, the forest path: G minor, low and watchful
NF = 'Gm Eb F Gm'
w_a = [lead('r:4 d5:2 g5:2 bb5:6 a5:2 | g5:10 r:6 | r:4 c5:2 f5:2 a5:6 g5:2 | d5:10 r:6'),
       chords(NF, LONG), bass(NF, 'r-----r---5---n-', 1), HALF]
w_b = [lead('bb5:4 a5:2 g5:2 d5:8 | c6:4 bb5:2 g5:2 eb5:8 | a5:4 c6:4 f5:4 a5:4 | bb5:4 a5:4 g5:8', PLUCK),
       chords(NF, 'x---..x-x---..x-'), bass(NF, 'r--r--r-5--5--n-'), HALF]
w_c = [lead('eb6:6 d6:2 c6:4 g5:4 | d6:6 c6:2 bb5:4 g5:4 | c6:6 bb5:2 a5:4 f#5:4 | d5:8 f#5:4 a5:4', FULL),
       chords('Cm Gm D D', PUSH), bass('Cm Gm D D', GALLOP), ROCK]
w_d = [OFF, arp('Gm Eb Cm D', '1-5-8-5-3-5-8-5-', ECHO), bass('Gm Eb Cm D', 'r-------r-------', 1), SPARE]

# $22 mission 3, the cliffs: C minor, broad and restless
NC = 'Cm Ab Bb Cm'
c_a = [lead('c5:2 eb5:2 g5:4 c6:4 bb5:2 g5:2 | ab5:6 g5:2 eb5:4 c5:4 | bb5:2 f5:2 d5:4 f5:4 bb5:4 | g5:12 r:4'),
       chords(NC, STAB), bass(NC, OCTAVE), DRIVE]
c_a2 = [lead('c5:2 eb5:2 g5:4 c6:4 bb5:2 g5:2 | ab5:4 c6:4 eb6:4 c6:4 | b5:4 d6:4 b5:4 g5:4 | c6:12 r:4'),
        chords('Cm Ab G Cm', STAB), bass('Cm Ab G Cm', OCTAVE), DRIVE]
c_b = [lead('f5:3 ab5:3 c6:2 ab5:4 f5:4 | eb5:3 g5:3 c6:2 g5:4 eb5:4 | '
            'f5:3 ab5:3 c6:2 eb6:4 c6:4 | b5:4 g5:4 d5:4 r:4', FULL),
       chords('Fm Cm Fm G', PUSH), bass('Fm Cm Fm G', RIFF), ROCK]

# $21 the cave and the hideout: F sharp minor, a chase
NH = 'F#m F#m D E'
h_a = [lead('f#5:2 f#5:2 a5:2 f#5:2 c#6:4 b5:2 a5:2 | f#5:2 f#5:2 a5:2 c#6:2 a5:4 f#5:4 | '
            'd5:2 d5:2 f#5:2 a5:2 d6:4 a5:4 | e5:2 e5:2 g#5:2 b5:2 e6:4 b5:4'),
       chords(NH, 'x...x...x...x.x.'), bass(NH, 'r-rrr-rrr-rr5-n-'), DRIVE]
h_b = [lead('b5:6 d6:2 b5:4 f#5:4 | a5:6 c#6:2 a5:4 f#5:4 | g#5:4 b5:4 d6:4 b5:4 | c#6:8 g#5:4 r:4', FULL),
       chords('Bm F#m E C#', PUSH), bass('Bm F#m E C#', GALLOP), ROCK]
h_c = [OFF, arp('F#m D Bm C#', '1-3-5-3-8-5-3-5-', ECHO), bass('F#m D Bm C#', 'r-------r-----n-'), HALF]

# $27 mission 4, the fortress: E minor with a heavy step down from F
NX = 'Em F Em D'
x_a = [lead('e5:6 b5:2 g5:4 e5:4 | f5:6 c6:2 a5:4 f5:4 | e5:6 b5:2 e6:4 b5:4 | a5:4 f#5:4 d5:4 r:4'),
       chords(NX, 'x---x---x---x-x-'), bass(NX, 'r-r---r-r---5-n-', 0), HEAVY]
x_b = [lead('c6:4 b5:2 c6:2 e6:4 c6:4 | b5:4 g5:2 b5:2 e6:4 b5:4 | a5:4 c6:4 f5:4 a5:4 | b5:8 f#5:4 d#5:4', FULL),
       chords('Am Em F B', PUSH), bass('Am Em F B', GALLOP), DRIVE]
x_c = [OFF, arp('Em F Em B', '1-1-3-1-5-1-3-1-', ECHO), bass('Em F Em B', 'r---r---r---r-n-'), HEAVY]

# $2B the last fight: D minor, no rest
NB = 'Dm Eb Dm C#'
b_a = [lead('d5:2 f5:2 a5:2 d6:2 a5:2 f5:2 a5:2 f5:2 | eb5:2 g5:2 bb5:2 eb6:2 bb5:2 g5:2 bb5:2 g5:2 | '
            'd5:2 f5:2 a5:2 d6:2 f5:2 a5:2 d6:4 | c#6:4 g#5:4 f5:4 c#5:4'),
       chords(NB, 'x...x...x...x...'), bass(NB, 'r-rrr-rrr-rr5-n-'), DRIVE]
b_b = [lead('d6:6 c#6:2 d6:4 a5:4 | bb5:6 a5:2 bb5:4 g5:4 | e5:4 g5:4 bb5:4 g5:4 | a5:8 c#6:8', FULL),
       chords('Dm Gm C A', PUSH), bass('Dm Gm C A', GALLOP), DRIVE]
b_c = [lead('a5:3 a5:3 a5:2 f5:4 d5:4 | bb5:3 bb5:3 bb5:2 g5:4 d5:4 | a5:3 a5:3 a5:2 d6:4 a5:4 | '
            'c#6:3 c#6:3 c#6:2 e6:8'),
       chords('Dm Gm Dm A', 'x--x--x-x---x---'), bass('Dm Gm Dm A', 'r--r--r-r---r-n-'), HEAVY]

# $23 the ending: C major, daylight
e_a = [lead('g5:4 c6:4 e6:6 d6:2 | b5:4 d6:4 g5:8 | a5:4 c6:4 e6:4 c6:4 | c6:4 a5:4 f5:8'),
       chords('C G Am F', LONG), bass('C G Am F', 'r-----r-5-----n-'), HALF]
e_b = [lead('a5:4 c6:4 f5:4 a5:4 | b5:4 d6:4 g5:4 b5:4 | c6:6 d6:2 e6:4 d6:4 | c6:12 r:4', FULL),
       chords('F G C C', PUSH), bass('F G C C', OCTAVE), ROCK]

# $26 mission start, $2A mission complete, $29 game over
REST = '................ ' * 2
start = [lead('e5:2 e5:2 g5:2 b5:2 a5:2 g5:2 b5:4 | e6:12 r:4 | r:16 | r:16'),
         chords('Em Em Em Em', 'x...x...x...x-x- x-----------.... ' + REST),
         bass('Em Em Em Em', 'r-r-r-r-r-r-r-n- r-----------.... ' + REST),
         drums('k-k-s-k-k-k-s-ss k--------------- ' + '-' * 32)]
clear = [lead('g5:2 g5:2 g5:2 c6:6 b5:2 c6:2 | d6:4 b5:4 d6:4 g5:4 | e6:14 r:2 | r:16'),
         chords('C G C C', 'x-x-x-x-----x-x- x---x---x---x--- x-------------.. ................'),
         bass('C G C C', 'r-r-r-r-----r-r- r---5---r---n--- r-------------.. ................'),
         drums('k-k-k-s-----k-k- s---k---s---s-ss k--------------- ' + '-' * 16)]
over = [lead('a5:6 g5:2 e5:4 c5:4 | f5:6 e5:2 d5:4 f5:4 | e5:6 d5:2 b4:4 g#4:4 | a4:14 r:2'),
        chords('Am Dm E Am', 'x-------x-------'), bass('Am Dm E Am', 'r-------r-------', 1),
        drums('k-------------- -'.replace(' ', '') * 4)]

SECTIONS = [
    Section('title', [t_open, t_a, t_a2, t_b, t_a2], speed=6, loop=1),
    Section('hideout', [h_a, h_a, h_b, h_a, h_c, h_b], speed=5, loop=0),
    Section('cliffs', [c_a, c_a2, c_b, c_b, c_a2], speed=6, loop=0),
    Section('ending', [e_a, e_b, e_a, e_b], speed=7, loop=0),
    Section('factory', [f_open, f_a, f_a, f_b, f_b2], speed=5, loop=1),
    Section('forest', [w_a, w_a, w_b, w_c, w_b, w_d], speed=7, loop=0),
    Section('mission', [start], speed=5, loop=None),
    Section('fortress', [x_c, x_a, x_a, x_b, x_a, x_b], speed=6, loop=0),
    Section('street', [s_riff, s_riff2, s_song, s_song2, s_riff, s_riff2, s_break], speed=6, loop=0),
    Section('over', [over], speed=6, loop=None),
    Section('clear', [clear], speed=5, loop=None),
    Section('boss', [b_a, b_a, b_b, b_c, b_a, b_b], speed=5, loop=0),
]
