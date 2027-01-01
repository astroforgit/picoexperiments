"""Wyprawa ("the expedition"): the adventure theme of Dusiolek on the stock Atari.
D minor that leans to the old church modes: a raised sixth (G major) on the upper floors, a lowered
second (E flat) in the deep.
Build: python3 makeatarimusic/tools/amusic.py build atari/lich/vanilla/music/wyprawa.py"""
from amusic import Section, arp, bass, chords, drums, tune

ROWS = 64                                   # four bars of sixteen
# lead, pluck, soft lead | major, minor chord | deep bass, bass | kick, snare, hat, soft hat
BAND = [['51@13', '37', '49@10'], ['16@11', '21@11'], ['43', '20@13'], ['27@11', '2@10', '8@12', '9']]
LEAD, PLUCK, SOFT = 0, 1, 2
DEEP, DANCE = 0, 1

# the title: the road
A1 = 'Dm C Bb C', 'd5:6 a4:2 d5:4 f5:4      e5:6 d5:2 c5:4 g4:4 ' \
                  'bb4:4 d5:4 f5:6 e5:2     g5:6 f5:2 e5:8'
A2 = 'Dm F C Dm', 'd5:6 a4:2 d5:4 f5:4      a5:6 g5:2 f5:4 c5:4 ' \
                  'e5:4 g5:4 f5:2 e5:2 c5:4 d5:12 r:4'
B1 = 'F C Gm Dm', 'a5:8 c6:4 a5:4           g5:6 a5:2 g5:4 e5:4 ' \
                  'bb5:8 a5:2 g5:2 d5:4     f5:4 e5:2 f5:2 d5:4 a4:4'
B2 = 'Bb F Gm A', 'd5:4 f5:4 bb5:6 a5:2     a5:4 f5:4 c5:8 ' \
                  'd5:4 g5:4 bb5:4 g5:4     a5:6 g5:2 e5:4 c#5:4'
# the upper floors: curious
G1 = 'Dm G Dm C', 'd5:6 e5:2 f5:4 a4:4      b4:6 d5:2 g5:8 ' \
                  'f5:4 e5:2 d5:2 a4:8      c5:4 e5:4 g4:6 r:2'
G2 = 'Bb F Gm A', 'd5:6 c5:2 bb4:4 f4:4     a4:4 c5:4 f5:8 ' \
                  'g5:4 f5:2 d5:2 bb4:4 g4:4 a4:8 c#5:4 r:4'
G3 = 'Am F G Dm', 'e5:6 c5:2 a4:8           c5:4 a4:4 f4:4 a4:4 ' \
                  'b4:4 d5:4 g5:4 b4:4      a4:4 f5:4 d5:6 r:2'
# the deep floors
D1 = 'Dm Eb Dm A', 'd5:8 a4:4 f4:4          g4:6 bb4:2 eb5:8 ' \
                   'd5:4 f5:4 a4:8          c#5:4 e5:4 a4:4 r:4'
D2 = 'Bb Gm Eb A', 'bb4:8 d5:4 f5:4         g5:6 f5:2 d5:8 ' \
                   'eb5:6 g5:2 bb4:8        a4:8 c#5:4 e5:4'

MARCH = 'k-t-h-t-k-k-h-t-'
FILL = 'k-t-h-t-k-s-s-ss'
WALK = 'k---t---h-----t-'
CALM = 'k---t---h---t-t-'
CAVE = 'k-----------t---'


def low(names, shape, inst):                # POKEY's bass has no good high G and no good deep E flat
    rows = []
    for name in names.split():
        own = shape.replace('o', '5') if name[0] == 'G' else shape
        rows += bass(name, own, DANCE if name == 'Eb' else inst)
    return rows


def road(part, inst=LEAD, last=MARCH):
    names, melody = part
    return [tune(melody, inst), chords(names, '..x-..x-..x-..xx'), low(names, 'r--or-5-r--or-5-', DANCE),
            drums(MARCH * 3 + last)]


def walk(part, inst, beat=CALM):
    names, melody = part
    return [tune(melody, inst), chords(names, 'x-------x-------'), low(names, 'r-----r-5---o-5-', DEEP), drums(beat * 4)]


def pause(names, order, beat=WALK, line='r-------5-------'):
    return [arp(names, order, PLUCK), chords(names, 'x-------x-------'), low(names, line, DEEP), drums(beat * 4)]


def cave(part, inst):
    names, melody = part
    return [tune(melody, inst), chords(names, 'x---------------'), low(names, 'r---------5-----', DEEP), drums(CAVE * 4)]


SHORT = ' ' + '.' * 16
won = [tune('d5:2 f5:2 a5:4 f5:2 a5:2 d6:4   c6:6 a5:2 f5:4 c5:4   bb5:4 a5:4 g5:4 e5:4   f#5:4 a5:4 d6:8', LEAD),
       chords('Dm F Gm D', 'x---x---x---x---'), low('Dm F Gm D', 'r---r---o---5---', DANCE), drums((FILL + MARCH) * 2)]
lost = [tune('d5:4 c5:4 bb4:4 a4:4   g4:6 f4:2 e4:8   d4:16   r:16', SOFT),
        chords('Dm Gm Dm Dm', 'x-------x------- x-------x------- x--------------- ................'),
        bass('Dm Gm Dm Dm', 'r-------5------- r--------------- r--------------- ................', DEEP),
        drums('k-------k------- k-------k------- k--------------- ----------------')]

SECTIONS = [
    Section('title', [road(A1), road(A2, LEAD, FILL), road(B1), road(B2, LEAD, FILL), road(A1, PLUCK),
                      road(A2, LEAD, FILL), pause('Dm C Bb A', '1-3-5-8-5-3-5-3-', MARCH)], speed=6),
    Section('game', [pause('Dm G Dm C', '1---5---8---5---'), walk(G1, PLUCK, WALK), walk(G2, PLUCK), walk(G1, SOFT), walk(G3, SOFT),
                     pause('Bb F Gm A', '1-5-8-3-8-5-3-5-', CALM), walk(A1, SOFT), walk(A2, SOFT),
                     pause('Dm G Dm C', '8---5---3---5-1-'), walk(G3, PLUCK), walk(G2, SOFT), walk(A2, PLUCK, WALK)], speed=8),
    Section('deep', [pause('Dm Eb Dm A', '1-----5---3-----', CAVE, 'r---------r-----'), cave(D1, SOFT), cave(D2, SOFT),
                     pause('Dm Bb Eb A', '8---5---3---1---', CAVE), cave(D1, PLUCK), cave(D2, PLUCK), cave(G2, SOFT)], speed=9),
    Section('won', [won, walk(B1, SOFT), walk(B2, SOFT), walk(G1, PLUCK), walk(A2, SOFT)], speed=7, loop=1),
    Section('lost', [lost], speed=8, loop=None),
]
