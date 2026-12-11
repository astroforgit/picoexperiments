"""Knights of Xentar .VOL archives.

A VOL file starts with a table of little-endian dword offsets; the first
offset is also the size of the table.  Unused slots hold 0.  An entry ends
where the next higher offset (or the file) begins.
"""
import struct
from pathlib import Path

GAME = Path(__file__).resolve().parents[1]


def entries(name):
    """List of bytes (or None for an empty slot) for KXxxx.VOL."""
    path = GAME / (name if name.upper().endswith('.VOL') else name + '.VOL')
    d = path.read_bytes()
    n = struct.unpack_from('<I', d, 0)[0]
    offs = [struct.unpack_from('<I', d, i)[0] for i in range(0, n, 4)]
    ends = sorted(set(o for o in offs if o)) + [len(d)]
    res = []
    for o in offs:
        if not o:
            res.append(None)
            continue
        res.append(d[o:min((e for e in ends if e > o), default=o)])
    return res


def text(b):
    """KXTXE strings are stored as 0x1F - char."""
    return bytes((0x1F - c) & 0xFF for c in b)
