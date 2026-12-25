"""Convert the original Renoise songs and WAV effects to POKEY tables.

Songs: channels 1+2 joined (1.79 MHz) play the bass, channel 3 the lead and
channel 4 the drums. Effects borrow channel 4. Each effect is measured from
its WAV every 1/50 s: loudness, and either the strongest pitch or, for noisy
frames, the brightness, which sets the noise clock.
"""
import re
import subprocess
import xml.etree.ElementTree as ET
import zipfile
import numpy as np
from world import ART

RATE = 22050
BASE = 63921               # PAL 64 kHz clock
FAST = 1773447
EFFECTS = [                # name, file, loudest volume, longest length in ticks
    ('shoot', 'grappleshoot', 9, 10), ('hit', 'grapplehit', 10, 9),
    ('break', 'break', 10, 22), ('thwomp', 'thwomphit', 14, 20),
    ('bat', 'bathit', 13, 10), ('water', 'enterwater2', 8, 26),
    ('flag', 'checkpoint', 9, 45), ('cannon', 'cannonshoot', 13, 9),
    ('glitch', 'glitch4', 14, 40), ('speak', 'dialogspeak', 7, 3),
    ('click', 'click', 9, 3)]
SEMI = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}


def wav(name):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', str(ART / f'{name}.wav'), '-ac', '1', '-ar',
                          str(RATE), '-f', 's16le', '-'], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.int16) / 32768


def effect(name, loud, limit):
    x, n = wav(name), RATE // 50
    x = np.pad(x, (0, n * 2))
    frames = []
    for k in range(min(limit, len(x) // n - 1)):
        s = x[k*n:(k+1)*n]
        rms = float(np.sqrt((s**2).mean()))
        w = np.abs(np.fft.rfft(x[k*n:(k+2)*n] * np.hanning(2*n)))
        f = np.arange(len(w)) * RATE / (2*n)
        w[f < 60] = 0
        flat = np.exp(np.log(w + 1e-9).mean()) / (w.mean() + 1e-9)
        frames.append((rms, flat, f[w.argmax()], (w * f).sum() / (w.sum() + 1e-9)))
    top = max(f[0] for f in frames)
    out = []
    for rms, flat, peak, bright in frames:
        v = round(loud * (rms / top) ** 0.7)
        if flat < 0.3 and peak > 125:
            out += [min(255, max(0, round(BASE / 2 / peak) - 1)), 0xA0 | v]
        else:
            out += [min(255, max(1, round(BASE / (2.2 * max(bright, 150))) - 1)), 0x80 | v]
    while len(out) > 2 and not out[-1] & 15:
        out = out[:-2]
    return out


def song(name, tracks, transpose):
    """tracks: role -> track index. Returns pattern rows and the order."""
    root = ET.fromstring(zipfile.ZipFile(ART / f'{name}.xrns').read('Song.xml'))
    order = [int(e.findtext('Pattern')) for e in root.iter('SequenceEntry')]
    patterns = {}
    for i, p in enumerate(root.find('PatternPool/Patterns')):
        lines = int(p.findtext('NumberOfLines'))
        rows = [[0, 0, 0] for _ in range(lines)]       # lead, bass, drum
        for t, track in enumerate(p.find('Tracks')):
            role = tracks.get(t)
            for line in track.iter('Line'):
                at = int(line.get('index'))
                note = line.findtext('.//NoteColumn/Note')
                if role is None or not note or at >= lines:
                    continue
                if role in ('kick', 'clap'):
                    rows[at][2] |= 1 if role == 'kick' else 2
                    continue
                column = 0 if role == 'lead' else 1
                if note == 'OFF':
                    rows[at][column] = 'off'
                else:
                    semi = SEMI[note[0]] + ('#' in note) + 12 * int(note[-1])
                    rows[at][column] = 440 * 2 ** ((semi - 57 + transpose[role]) / 12)
        patterns[i] = rows
    return patterns, order


def build():
    inc = []
    def table(k, v):
        inc.append(f'{k}\n' + '\n'.join('        dta ' + ','.join(map(str, v[i:i+16]))
                                        for i in range(0, len(v), 16)))
    names = []
    for name, file, loud, limit in EFFECTS:
        data = effect(file, loud, limit)
        inc.append(f'SFX_{name} = {len(names)}')
        names.append((name, len(data) // 2))
        table(f'sfxd_{name}', data)
    table('sfx_lo', [f'<sfxd_{n}' for n, _ in names])
    table('sfx_hi', [f'>sfxd_{n}' for n, _ in names])
    table('sfx_len', [c for _, c in names])

    # A-3/A-4 in the songs sound at 110/220 Hz (measured from the WAVs).
    songs = [('caves', {0: 'kick', 1: 'clap', 2: 'bass', 3: 'lead'}, {'bass': -12, 'lead': -12}),
             ('boss', {0: 'bass', 1: 'kick', 2: 'clap', 3: 'lead'}, {'bass': -12, 'lead': 0})]
    leads, basses = [], []
    for name, tracks, transpose in songs:
        patterns, order = song(name, tracks, transpose)
        for i in sorted(set(order)):
            out = []
            for lead, bass, drum in patterns[i]:
                codes = []
                for value, pool in ((lead, leads), (bass, basses)):
                    if value == 0:
                        codes.append(0)
                    elif value == 'off':
                        codes.append(1)
                    else:
                        key = round(value, 2)
                        if key not in pool:
                            pool.append(key)
                        codes.append(pool.index(key) + 2)
                assert max(codes) < 32
                out += [codes[0] | (drum & 1) << 7 | (drum & 2) << 5, codes[1]]
            table(f'pat_{name}{i}', out)
        table(f'song_{name}', sum(([f'<pat_{name}{i}', f'>pat_{name}{i}', len(patterns[i])] for i in order), []) + [0, 0, 0])
    table('lead_note', [0, 0] + [min(255, round(BASE / 2 / f) - 1) for f in leads])
    pitch = [round(FAST / 2 / f) - 7 for f in basses]
    table('bass_note_lo', [0, 0] + [p & 255 for p in pitch])
    table('bass_note_hi', [0, 0] + [p >> 8 for p in pitch])
    return inc
