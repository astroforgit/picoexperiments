"""Build a local web page of the story picture scenes and their dialogue.

    python3 tools/cutscenes.py            -> gen/cutscenes/index.html
    python3 tools/cutscenes.py serve [port]   the same, as an editor at
                                          http://localhost:8765/ that saves
                                          the choices to scenes.json

scenes.json holds the choices for each story picture (censor, replace with
another picture number, replace by text; textonly marks the pictures that
are only text: the editor does not show them, the game draws their text).
tools/build.py reads it.

Needs art/ (tools/export_art.py) for the pictures; the page links to the
PNGs there, so open it from this folder (file://). Local only: the pictures
are the game's original story art.

The scripts (KXICP) are read in code order: a story picture shown by
90(n) / 51(n) / 52(n) starts a scene, and the dialogue calls after it
(c8 / c9 / ca / cb / cc, messages first..last step 10, from the script's own
message bank) belong to it until the next picture. Branches are not
followed, so a scene can hold lines from more than one path.
"""
import json
import re
import struct
import sys
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import icp  # noqa: E402
import media  # noqa: E402
import vol  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
STORY = [(208, 303), (304, 333), (393, 411)]     # PIC1-4, OPEN, END, OPENF
CODES = {'DM': 'Desmond', 'RF': 'Rolf', 'LN': 'Luna'}

PIC = re.compile(r'host_(90|51|52)\((0x[0-9a-f]+|\d+)\)')
DLG = re.compile(r'host_(c8|ca|cc)\((0x[0-9a-f]+|\d+)\)|host_(c9|cb)\((0x[0-9a-f]+|\d+), (0x[0-9a-f]+|\d+)\)')


def story(n):
    return any(a <= n <= b for a, b in STORY)


def bank(i):
    """{id: [lines]} of message bank i."""
    try:
        d = vol.entries('KXTXE.VOL')[i]
    except IndexError:
        return {}
    if not d:
        return {}
    n = struct.unpack_from('<H', d, 4)[0]
    ids = struct.unpack_from('<%dH' % n, d, struct.unpack_from('<H', d, 6)[0])
    offs = struct.unpack_from('<%dH' % (n + 1), d, struct.unpack_from('<H', d, 8)[0])
    out = {}
    for k in range(n):
        raw = d[offs[k]:offs[k + 1]]
        s = bytes((0x1F - c) & 0xFF if c >= 0x20 else c for c in raw)
        out[ids[k]] = [x.decode('cp437') for x in s.split(b'\0') if x]
    return out


def message(lines):
    """(speaker, text) of one message."""
    t = ' '.join(lines)
    who = ''
    m = re.match(r'\[([^\]]*)\]\s*', t)
    if m:
        h = m.group(1)
        who = h.split(':', 1)[1] if ':' in h else h
        who = who.lstrip('#!+0123456789').strip()
        who = CODES.get(who, who)
        t = t[m.end():]
    t = re.sub(r'@(DM|RF|LN)', lambda m: CODES[m.group(1)], t)
    return who, t.replace('\t', ' ')


def scenes():
    out = []
    used = set()
    for i, s in icp.load_all():
        msgs = bank(i)
        cur = None
        for line in icp.listing(s).splitlines():
            m = PIC.search(line)
            if m:
                n = int(m.group(2), 0)
                if story(n):
                    cur = {'script': i, 'name': s.names[0], 'pic': n, 'host': m.group(1),
                           'lines': []}
                    out.append(cur)
                    used.add(n)
                else:
                    cur = None
                continue
            if cur is None:
                continue
            m = DLG.search(line)
            if not m:
                continue
            if m.group(1):
                ids = [int(m.group(2), 0)]
            else:
                a, b = int(m.group(4), 0), int(m.group(5), 0)
                ids = list(range(a, b + 1, 10))
            for k in ids:
                if k in msgs:
                    cur['lines'].append(message(msgs[k]))
                else:
                    cur['lines'].append(('', '(message %d missing)' % k))
    return out, used


def sizes():
    """{number: (raw blob bytes, zlib bytes)} of the story pictures."""
    out = {}
    for name, first in [('KXPIC1', 208), ('KXPIC2', 228), ('KXPIC3', 245), ('KXPIC4', 274),
                        ('KXOPEN', 304), ('KXEND', 326), ('KXOPENF', 393)]:
        for k, d in enumerate(vol.entries(name)):
            if d:
                b = media.picture_blob(d)
                out[first + k] = (len(b), len(zlib.compress(b, 9)))
    return out


def load_choices():
    f = ROOT / 'scenes.json'
    return json.loads(f.read_text()) if f.exists() else {'pictures': {}}


def build_page():
    man = json.loads((ROOT / 'art' / 'manifest.json').read_text())
    names = {m['number']: m['name'] for m in man if m['number'] is not None}
    rect = {m['number']: m['pc'] for m in man if m['number'] is not None}
    ch = load_choices()['pictures']
    sc, used = scenes()
    sz = sizes()
    for n in sorted(sz):
        if n not in used:
            sc.append({'script': None, 'name': 'not shown by a script line', 'pic': n,
                       'host': '', 'lines': []})
    data = []
    for x in sc:
        n = x['pic']
        text_only = ch.get(str(n), {}).get('textonly', False)
        data.append({'script': x['script'], 'name': x['name'], 'pic': n, 'host': x['host'],
                     'png': '' if text_only else names.get(n, ''),
                     'x': rect.get(n, {}).get('x', 0), 'y': rect.get(n, {}).get('y', 0),
                     'ty': media.text_y(n, rect.get(n)),
                     'raw': sz.get(n, (0, 0))[0], 'zip': sz.get(n, (0, 0))[1],
                     'lines': x['lines']})
    # pictures a replacement can name: story ones, plus their PNGs
    pics = {n: [names[n], rect[n]['x'], rect[n]['y']] for n in sorted(names)
            if not ch.get(str(n), {}).get('textonly', False)}
    tot_raw = sum(r for r, z in sz.values())
    tot_zip = sum(z for r, z in sz.values())
    out = ROOT / 'gen' / 'cutscenes'
    out.mkdir(parents=True, exist_ok=True)
    page = (Path(__file__).with_name('cutscenes.html').read_text()
            .replace('/*DATA*/null', json.dumps(data))
            .replace('/*PICS*/null', json.dumps(pics))
            .replace('/*CHOICES*/null', json.dumps(ch))
            .replace('/*TOTAL*/null', json.dumps({'pics': len(sz), 'raw': tot_raw,
                                                  'zip': tot_zip})))
    (out / 'index.html').write_text(page)
    print(f'{len(data)} scenes, {len(sz)} story pictures, raw {tot_raw} zlib {tot_zip}')
    return out / 'index.html'


def serve(port):
    """The page at /, the pictures from art/, GET / POST /scenes.json."""
    import http.server

    class H(http.server.SimpleHTTPRequestHandler):
        def __init__(self, *a, **k):
            super().__init__(*a, directory=str(ROOT), **k)

        def do_GET(self):
            if self.path in ('/', '/index.html'):
                self.path = '/gen/cutscenes/index.html'
            elif self.path.split('?')[0] == '/scenes.json':
                self.path = '/scenes.json'
            elif not self.path.startswith(('/art/', '/gen/cutscenes/')):
                self.send_error(404)
                return
            super().do_GET()

        def do_POST(self):
            if self.path != '/scenes.json':
                self.send_error(404)
                return
            body = self.rfile.read(int(self.headers['Content-Length']))
            d = json.loads(body)
            assert isinstance(d.get('pictures'), dict)
            (ROOT / 'scenes.json').write_text(json.dumps(d, indent=1) + '\n')
            self.send_response(200)
            self.send_header('Content-Type', 'text/plain')
            self.end_headers()
            self.wfile.write(b'saved')

        def log_message(self, *a):
            pass

    build_page()
    srv = http.server.ThreadingHTTPServer(('127.0.0.1', port), H)
    print(f'http://localhost:{port}/')
    srv.serve_forever()


def main():
    if len(sys.argv) > 1 and sys.argv[1] == 'serve':
        serve(int(sys.argv[2]) if len(sys.argv) > 2 else 8765)
    else:
        print(build_page())


if __name__ == '__main__':
    main()
