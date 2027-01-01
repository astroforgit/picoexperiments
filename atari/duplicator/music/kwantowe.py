"""Kwantowe Atari: a spy on tiptoe, E minor.  The bass sneaks in half steps, the tune answers in short whispers.
Build: ./build.sh, or python3 makeatarimusic/tools/amusic.py build atari/duplicator/music/kwantowe.py"""
from amusic import Section, arp, bass, chords, drums, tune

ROWS = 64
BAND = [['51@12', '37@12'], ['16@9', '21@9'], ['20@12'], ['27@10', '2@9', '8@9', '9@8']]
LEAD, PLUCK = 0, 1

A = 'Em Em Am B', 'r:2 e5:1 g5:1 b5:3 a#5:1 b5:4 r:4      r:2 e5:1 g5:1 b5:2 g5:2 f#5:4 r:4 ' \
                  'r:2 a4:1 c5:1 e5:3 d#5:1 e5:4 r:4       d#5:3 f#5:3 a5:2 g5:2 f#5:2 d#5:4'
B = 'C D Em Em', 'e5:3 g5:3 c6:2 b5:4 g5:4                 a5:3 f#5:3 d5:2 a5:6 r:2 ' \
                 'g5:3 f#5:1 e5:4 b4:4 e5:4                 e5:6 r:10'
C = 'Em C Am B'
SNEAK = 'k---9---h---9---'.replace('9', 't')
WALK = 'k-t-h-t-k-k-h-tt'


def go(part, inst, beat, shape='....x-......x-..'):
    names, melody = part
    return [tune(melody, inst), chords(names, shape), bass(names, 'r---5---o---5-n-'), drums(beat * 4)]


def wait(order, beat):
    return [arp(C, order, PLUCK), chords(C, 'x---------------'), bass(C, 'r-------r---5-n-'), drums(beat * 4)]


win = [tune('e5:2 g5:2 b5:2 e6:6 d#6:2 e6:10 r:40', LEAD), chords('Em Em Em Em', 'x-----x-x------- ................ ' + '.' * 32),
       bass('Em Em Em Em', 'r-----5-r------- ................ ' + '.' * 32), drums('k-k-k-s---k-s--- ' + '-' * 48)]

SECTIONS = [Section('title', [go(A, LEAD, WALK), go(B, LEAD, WALK), wait('1-3-5-8-5-3-5-3-', WALK)], speed=7),
            Section('game', [wait('1-------5-------', SNEAK), go(A, PLUCK, SNEAK), go(B, PLUCK, SNEAK), wait('1---5---8---5---', SNEAK)], speed=8),
            Section('win', [win], speed=5, loop=None)]
