"""Music of KOSMOTRONIK: title (calm orbit) and flight (chase through the tunnel).  Build: makeatarimusic/tools/amusic.py"""
from amusic import Section, arp, bass, chords, drums, tune

ROWS = 64
BAND = [['51@12', '37@12'], ['16@9', '21@9'], ['20@13'], ['27', '2', '8', '9']]
LEAD, PLUCK = 0, 1

T = 'Am F C G'
title1 = [arp(T, '1-3-5-8-0-8-5-3-', PLUCK), chords(T, 'x---------------'), bass(T, 'r-------5-------'),
          drums('k-------h-------' * 4)]
title2 = [tune('e5:6 a5:2 b5:4 c6:4   a5:10 g5:2 f5:4   g5:6 e5:2 c5:4 e5:4   d5:12 r:4', LEAD),
          chords(T, 'x-------x-------'), bass(T, 'r-----r-5---o-5-'), drums('k---h---s---h-t-' * 4)]
title3 = [tune('e5:6 a5:2 b5:4 c6:4   d6:6 c6:2 a5:8   g5:6 c6:2 e6:4 d6:4   b5:12 r:4', LEAD),
          chords(T, 'x-------x-------'), bass(T, 'r-----r-5---o-5-'), drums('k---h---s---h-t-' * 4)]

G = 'Dm Dm Bb C'
H = 'F C Gm A'
BEAT = 'k-hhs-hhk-hks-ht'
RUN = 'r-r-o-r-r-o-5-o-'
game1 = [arp(G, '1-5-8-5-3-5-8-5-', PLUCK), chords(G, 'x---....x-x-....'), bass(G, RUN), drums(BEAT * 4)]
game2 = [tune('d5:3 f5:3 a5:2 d6:6 c6:2   a5:3 g5:3 f5:2 a5:8   bb5:3 a5:3 g5:2 f5:4 g5:4   e5:3 g5:3 c6:2 g5:6 r:2', LEAD),
         chords(G, 'x---....x-x-....'), bass(G, RUN), drums(BEAT * 4)]
game3 = [tune('a5:3 c6:3 f5:2 a5:4 c6:4   g5:3 e5:3 c5:2 e5:4 g5:4   bb5:3 g5:3 d5:2 g5:4 bb5:4   a5:3 c#6:3 e6:2 a5:6 r:2', LEAD),
         chords(H, 'x-x-....x-x-....'), bass(H, RUN), drums(BEAT * 4)]
game4 = [arp(H, '8-5-3-5-8-5-3-1-', PLUCK), chords(H, 'x-------x-------'), bass(H, 'r-------r---5-o-'),
         drums('k---h---s---h-hh' * 4)]

SECTIONS = [Section('title', [title1, title2, title3, title2], speed=7),
            Section('game', [game1, game2, game3, game1, game2, game4, game3, game2], speed=5)]
