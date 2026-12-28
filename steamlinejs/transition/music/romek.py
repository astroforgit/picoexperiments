"""Romek: a wandering tune in D minor, two rooms (minor and major) like the game.
Build: python3 makeatarimusic/tools/amusic.py build steamlinejs/transition/music/romek.py"""
from amusic import Section, arp, bass, chords, drums, tune

ROWS = 64                                   # four bars of sixteen
# lead, pluck, soft lead | major, minor chord | bass | kick, snare, hat, soft hat
BAND = [['51@13', '37', '49@10'], ['16@11', '21@11'], ['43', '20@13'], ['27@11', '2@10', '8@12', '9']]
LEAD, PLUCK, SOFT = 0, 1, 2

A1 = 'Dm Gm C F', 'd5:4 a4:2 d5:2 f5:4 e5:2 d5:2     d5:2 bb4:2 g4:4 r:2 a4:2 bb4:4 ' \
                  'c5:4 g4:2 c5:2 e5:4 d5:2 c5:2     a4:8 r:4 c5:2 d5:2'
A2 = 'Bb Gm A Dm', 'f5:4 d5:2 f5:2 bb5:4 a5:2 g5:2   g5:4 d5:4 bb4:4 d5:4 ' \
                   'c#5:4 e5:4 a5:4 g5:2 e5:2        d5:8 r:8'
B1 = 'F C Dm Bb', 'a5:6 g5:2 f5:4 c5:4               e5:6 f5:2 g5:8 ' \
                  'f5:4 e5:2 d5:2 a4:4 d5:4          d5:6 c5:2 bb4:8'
B2 = 'Gm Dm A A', 'bb4:4 d5:4 g5:6 a5:2              f5:4 d5:4 a4:8 ' \
                  'a4:4 c#5:4 e5:4 g5:4              a5:6 g5:2 e5:4 c#5:4'
C = 'Dm Bb Gm A'

NONE = '-' * 16
STEPS = 'k-----.---h-----'                  # somebody walks through empty rooms
CALM = 'k---.---h---.-t-'
BEAT = 'k-t-h-t-k-k-h-t-'


def walk(part, inst, beat):                 # in the game: quiet, room to think
    names, melody = part
    return [tune(melody, inst), chords(names, 'x-------x-------'), bass(names, 'r-----r-5---o-5-'), drums(beat * 4)]


def open_door(order, beat, low='r-------5-------'):
    return [arp(C, order, PLUCK), chords(C, 'x-------x-------'), bass(C, low), drums(beat * 4)]


def march(part, inst, last=BEAT):           # on the title: the same tune on its way
    names, melody = part
    return [tune(melody, inst), chords(names, '..x-..x-..x-..xx'), bass(names, 'r-o-r-o-r-o-5-n-'), drums(BEAT * 3 + last)]


STEPS, CALM = STEPS.replace('.', '-'), CALM.replace('.', '-')
FILL = 'k-t-h-t-k-s-s-ss'

SECTIONS = [
    Section('title', [march(A1, LEAD), march(A2, LEAD, FILL), march(B1, LEAD), march(B2, LEAD, FILL),
                      march(A1, PLUCK), march(A2, LEAD, FILL)], speed=6),
    Section('game', [open_door('1---5---8---5---', STEPS),
                     walk(A1, PLUCK, STEPS), walk(A2, PLUCK, CALM), walk(B1, SOFT, CALM), walk(B2, SOFT, CALM),
                     open_door('1-5-8-3-8-5-3-5-', CALM),
                     walk(A1, SOFT, CALM), walk(A2, SOFT, CALM), open_door('8---5---3---5-1-', STEPS),
                     walk(B1, PLUCK, CALM), walk(B2, PLUCK, CALM), walk(A2, SOFT, STEPS)], speed=8),
]
