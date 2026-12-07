#!/usr/bin/env python3
"""Compact view of a luadis.py listing: drops temporary register loads, keeps
assignments, calls, conditions and jumps, prefixed by pc and source line.

    python3 tools/luacompact.py pdx-out/lua-dis/gameRes/Hero.txt
"""
import re
import sys

LINE = re.compile(r'^( *) +(\d+) \[ *(\d+)\] ([A-Z0-9]+) +(.*)$')
for path in sys.argv[1:]:
    for ln in open(path):
        ln = ln.rstrip('\n')
        m = LINE.match(ln)
        if not m:
            print(ln)
            continue
        ind, pc, src, op, txt = m.groups()
        if re.match(r'r\d+(\.\.r\d+)? = ', txt) and op not in ('CALL',):
            continue
        if op == 'CALL' and re.match(r'r\d+ = ', txt):
            continue
        if op in ('SELF', 'MMBIN', 'FORLOOP', 'TFORCALL') or txt in ('', '-'):
            continue
        print('%s%4s|%-4s %s' % (ind, pc, src, txt))
