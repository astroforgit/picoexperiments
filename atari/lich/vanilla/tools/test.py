#!/usr/bin/env python3
"""All tests of the VBXE version that the stock version can run, side by side (about two minutes),
and with --play SEED... whole games from the title to the victory (three minutes each).

    python3 tools/test.py [--play 1 2 3]
"""
import os
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parents[1]
JOBS = ([['test_quests.py', '--part', str(k)] for k in range(13)] + [['test_junk.py', '--part', str(k)] for k in range(6)]
        + [['test_difficulty.py'], ['test_intro.py']]
        + [['slots', str(s), str(f)] for s, f in ((1, 1), (2, 3), (3, 5), (5, 11), (7, 12))] + [['sight', str(f)] for f in (1, 6, 12)]
        + [['hero', str(s), str(f)] for s, f in ((1, 1), (2, 1), (3, 5), (4, 9), (5, 12))]
        + [['steady', str(f)] for f in range(1, 13)] + [['steady', str(f), '--ntsc'] for f in (1, 4, 9, 11)]
        + [['music'], ['music', '--ntsc'], ['view'], ['map'], ['map', '--ntsc']])
if '--play' in sys.argv:
    JOBS = [['playthrough.py', n] for n in sys.argv[sys.argv.index('--play') + 1:] or ['1', '2', '3']]


def run(job):
    with tempfile.TemporaryFile('w+') as log:
        code = subprocess.run([sys.executable, *([f'tools/test_{job[0]}.py', *job[1:]] if job[0] in ('steady', 'hero', 'slots', 'sight', 'music', 'view', 'map') else ['tools/compat.py', *job])], cwd=HERE, stdout=log, stderr=log).returncode
        log.seek(0)
        lines = log.read().strip().splitlines() or ['']
    print('FAIL' if code else 'ok  ', *job, '|', lines[-1][:150], *(['\n    ' + '\n    '.join(lines[-14:])] if code else []), flush=True)
    return code


rom = (HERE / 'Dusiolek-standard.car').read_bytes()[16:]
assert len(rom) == 1 << 20 and rom[:8192] == rom[-8192:], 'the loader belongs in the first and the last bank'
with ThreadPoolExecutor(min(len(JOBS), max(2, (os.cpu_count() or 4) - 2))) as pool:
    bad = sum(map(bool, pool.map(run, JOBS)))
print('FAIL' if bad else 'PASS', len(JOBS) - bad, 'of', len(JOBS))
sys.exit(bool(bad))
