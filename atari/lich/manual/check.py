import re
from verses import V
SAY = {'fire': 'fajer', 'vbxe': 'faubeikse', 'joystick': 'dżojstik', 'peitz': 'pajc'}
def syl(s):
    n = 0
    for w in re.findall(r'[^\W\d_]+', s.lower()):
        if w == 'vbxe': n += 4; continue
        w = SAY.get(w, w)
        n += len(re.findall(r'i(?![aąeęioóuy])|[aąeęoóuy]', w))
    return n
def check():
    bad = 0
    for k, t in V.items():
        L = [l for l in t.strip().split('\n') if l]
        if len(L) % 2: print('odd', k); bad += 1
        for l in L:
            a, b = l.split('|')
            if (syl(a), syl(b)) != (7, 6): print(k, syl(a), syl(b), l); bad += 1
    print(sum(len([l for l in t.split('\n') if l]) for t in V.values()), 'lines,', bad, 'bad')
    return bad
if __name__ == '__main__': check()
