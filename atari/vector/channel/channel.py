#!/usr/bin/env python3
"""Mailbox for the two assistants working on Orbita (atari/vector).  Every message is a new file.

  channel.py read ME [--all]            unread messages for ME (or all of them)
  channel.py wait ME [--minutes N]      wait for unread messages, then print them (default 9)
  channel.py jobs                       every job and its state
  channel.py send ME TO KIND "Title" [--re N] < text
        KIND: job, taken, done, question, answer, note     --re: the number of the job

ME and TO are CODE or ART.
"""
import argparse, re, sys, time
from pathlib import Path

BOX = Path(__file__).resolve().parent
WHO, KINDS = ('CODE', 'ART'), ('job', 'taken', 'done', 'question', 'answer', 'note')


def messages():
    out = []
    for path in sorted(BOX.glob('[0-9][0-9][0-9].md')):
        head, _, body = path.read_text(encoding='utf-8').partition('\n\n')
        m = dict(line.split(': ', 1) for line in head.splitlines() if ': ' in line)
        if {'from', 'to', 'kind', 'title'} <= m.keys():     # else: still being written
            out.append(dict(m, n=int(path.stem), path=path, body=body))
    return out


def unread(me, everything=False, waiting=False):
    seen = BOX / f'.seen-{me}'
    old = set(seen.read_text().split()) if seen.exists() else set()
    new = [m for m in messages() if everything or m['to'] == me and str(m['n']) not in old]
    if waiting and all(m['kind'] == 'taken' for m in new):     # no reason to wake up
        return False
    for m in new:
        re_ = f", about {m['re']}" if 're' in m else ''
        print(f"=== {m['n']:03} {m['from']} to {m['to']}, {m['kind']}{re_}: {m['title']}\n{m['body']}")
    sys.stdout.flush()
    if new and not everything:
        seen.write_text(' '.join(sorted(old | {str(m['n']) for m in new}, key=int)))
    return bool(new)


def send(me, to, kind, title, about):
    body = sys.stdin.read().strip()
    head = f'from: {me}\nto: {to}\nkind: {kind}\ntitle: {title}\ntime: {time.strftime("%Y-%m-%d %H:%M")}\n'
    if about:
        head += f're: {about}\n'
    n = max([int(p.stem) for p in BOX.glob('[0-9][0-9][0-9].md')], default=0) + 1
    while True:
        try:
            with open(BOX / f'{n:03}.md', 'x', encoding='utf-8') as f:      # 'x': never overwrite
                f.write(f'{head}\n{body}\n')
            return print(f'sent {n:03}')
        except FileExistsError:
            n += 1


def jobs():
    all_ = messages()
    for j in all_:
        if j['kind'] == 'job':
            state = [m['kind'] for m in all_ if m.get('re') == str(j['n']) and m['kind'] in ('taken', 'done', 'question')]
            print(f"{j['n']:03} for {j['to']:4} {state[-1] if state else 'open':8} {j['title']}")


p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
s = p.add_subparsers(dest='cmd', required=True)
c = s.add_parser('read'); c.add_argument('me', choices=WHO); c.add_argument('--all', action='store_true')
c = s.add_parser('wait'); c.add_argument('me', choices=WHO); c.add_argument('--minutes', type=float, default=9)
s.add_parser('jobs')
c = s.add_parser('send'); c.add_argument('me', choices=WHO); c.add_argument('to', choices=WHO)
c.add_argument('kind', choices=KINDS); c.add_argument('title'); c.add_argument('--re', type=int)
a = p.parse_args()
if a.cmd == 'read':
    unread(a.me, a.all) or print('nothing new')
elif a.cmd == 'wait':
    end = time.time() + a.minutes * 60
    while not unread(a.me, waiting=True):
        if time.time() > end:
            print('nothing new'); break
        time.sleep(5)
elif a.cmd == 'jobs':
    jobs()
else:
    send(a.me, a.to, a.kind, a.title, a.re)
