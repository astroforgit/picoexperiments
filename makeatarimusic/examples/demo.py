"""Copy this file for a new song: a short loop and a jingle that ends."""
from amusic import Section, arp, bass, chords, drums, tune

ROWS = 64                                   # four bars of sixteen rows
BAND = [['51@13', '37'], ['16@11', '21@11'], ['20@13'], ['27', '2', '8', '9']]
LEAD, PLUCK = 0, 1
NAMES = 'C Am F G'

verse = [tune('e5:3 g5:3 c6:2 b5:4 g5:4   a5:3 e5:3 c5:2 e5:6 r:2 '
              'f5:3 a5:3 c6:2 a5:4 f5:4   g5:6 a5:2 b5:4 r:4', LEAD),
         chords(NAMES, '..x-..x-..x-..x-'), bass(NAMES, 'r-5-r-5-r-5-5-n-'), drums('k-h-s-h-k-h-s-ht' * 4)]
rest = [arp(NAMES, '1-3-5-8-5-3-5-3-', PLUCK), chords(NAMES, 'x---------------'), bass(NAMES, 'r-------5-------'),
        drums('k-------h-------' * 4)]

fanfare = [tune('c5:2 e5:2 g5:2 c6:6 b5:2 c6:10 r:40', LEAD),
           chords('C C C C', 'x-----x-x------- ................ ' + '.' * 32),
           bass('C C C C', 'r-----5-r------- ................ ' + '.' * 32),
           drums('k-k-k-s---k-s--- ' + '-' * 48)]

SECTIONS = [Section('demo', [verse, rest], speed=6), Section('win', [fanfare], speed=5, loop=None)]
