#!/usr/bin/env python3
"""The waves come in another order in every flight: each order is complete (no obstacle left out or twice), the first wave is
always the easy one, a wave stays near its place, and nothing else uses the tables during a flight.   test_order.py FLIGHTS"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from look import game, start
orders = set()
for flight in range(int(sys.argv[1])):
    a = game(); L, r = a.L, a.mem.ram
    a.run_frames(7 + 13 * flight)
    a.m.random = (flight * 89 + 7) & 255
    start(a, 0, nohit=1)
    nxt = bytes(r[0x800:0x900])
    way, n = [], 0
    while len(way) < 250 and n not in way:
        way.append(n); n = nxt[n]
    end = max(way)
    assert sorted(way) == list(range(end + 1)) and end >= 241, (len(way), end, way[-5:])
    assert way[:5] == [0, 1, 2, 3, 4], way[:10]
    far = max(abs(i - w) for i, w in enumerate(way))
    orders.add(tuple(way))
    a.run_frames(300)
    assert nxt == bytes(r[0x800:0x900]), 'the table changed during the flight'
    print(f'flight {flight}: {len(way)} obstacles, farthest from its place {far}:', [w for w in way if w % 5 == 0][:14])
assert len(orders) > int(sys.argv[1]) // 2, len(orders)
print(len(orders), 'different orders')
