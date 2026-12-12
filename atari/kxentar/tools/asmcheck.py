#!/usr/bin/env python3
"""Check 'bxx *+N' skips in src/*.asm against the size of the instructions
they jump over (zero page operands from src/equ.asm are 2 bytes, others 3).
Also: code in an overlay (a file main.asm includes after 'org $8000') may
jsr / jmp only to overlay labels or to RAM routines that never switch the
cartridge bank (NOBANK); anything else goes through 'jsr rcall'.
Run by tools/build.py; exits non-zero on a mismatch."""
import re
import sys
from pathlib import Path

SRC = Path(__file__).resolve().parents[1] / 'src'


def zp_names():
    zp = set()
    for line in (SRC / 'equ.asm').read_text().splitlines():
        m = re.match(r'(\w+)\s*=\s*\$([0-9a-f]+)', line, re.I)
        if m and int(m.group(2), 16) < 0x100:
            zp.add(m.group(1).lower())
        m = re.match(r'(\w+)\s*=\s*KZZ\b', line)     # (the KZ block)
        if m:
            zp.add(m.group(1).lower())
    return zp


def size(code, zp):
    code = code.split(';')[0].strip()
    if not code or code.startswith('.') or code.startswith(':'):
        return None
    p = code.split(None, 1)
    op = p[0].lower()
    arg = p[1].strip() if len(p) > 1 else ''
    if not arg:
        return 1
    if arg.startswith('#') or arg.startswith('('):
        return 2
    if op in ('jmp', 'jsr'):
        return 3
    if op.startswith('b') and op != 'bit':
        return 2
    base = re.split(r'[+,\-]', arg)[0].strip().lower()
    return 2 if base in zp else 3


# RAM routines that only use RAM and the blitter (safe from an overlay)
NOBANK = {
    'h_42', 'h_44', 'h_29', 'h_2a', 'h_37', 'h_38', 'h_3e', 'h_3f', 'h_b0',
    'h_b1', 'h_ad', 'h_ae', 'h_af', 'h_b6', 'h_b7', 'set_page', 'pf_run',
    'h_1000', 'h_1001', 'bcopy', 'rect_fill', 'dputc', 'glyph', 'rcall', 'vaddr', 'va_vs',
    'wait_frame', 'mul8', 'vseek', 'vnext', 'vsel', 'far_va', 'rnd16', 'spr_cell', 'cell_src', 'bl_add', 'bl_run', 'blit_wait', 'h_pncmd',
}


def overlay_files():
    files, on = [], False
    for line in (SRC / 'main.asm').read_text().splitlines():
        code = line.split(';')[0]
        if re.match(r'\s+org\s+\$8000', code, re.I):
            on = True
        m = re.match(r"\s+icl\s+'([\w.]+)'", code, re.I)
        if on and m:
            files.append(SRC / m.group(1))
    return files


def check_overlays():
    bad = []
    files = overlay_files()
    local = set()
    for f in files:
        for line in f.read_text().splitlines():
            m = re.match(r'^(\w+)', line)
            if m:
                local.add(m.group(1).lower())
    for f in files:
        for i, line in enumerate(f.read_text().splitlines()):
            m = re.search(r'\b(jsr|jmp)\s+(\w+)', line.split(';')[0], re.I)
            if m and m.group(2).lower() not in local | NOBANK:
                bad.append(f'{f.name}:{i + 1}: {m.group(1)} {m.group(2)} from an '
                           'overlay (use jsr rcall / dta a(...))')
    return bad


def check():
    zp = zp_names()
    bad = check_overlays()
    for f in sorted(SRC.glob('*.asm')):
        lines = f.read_text().splitlines()
        for i, line in enumerate(lines):
            m = re.search(r'\b(b[a-z]{2})\s+\*\+(\d+)', line, re.I)
            if not m:
                continue
            want = int(m.group(2)) - 2
            tot, j = 0, i + 1
            while tot < want and j < len(lines):
                code = lines[j]
                if re.match(r'^\w', code):          # label first
                    code = re.sub(r'^\w+\s*', '', code)
                s = size(code, zp)
                tot += s or 0
                j += 1
            if tot != want:
                bad.append(f'{f.name}:{i + 1}: {line.strip()} skips {tot} bytes, not {want}')
    return bad


if __name__ == '__main__':
    b = check()
    print('\n'.join(b) or 'branch skips ok')
    sys.exit(1 if b else 0)
