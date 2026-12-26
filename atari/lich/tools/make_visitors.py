#!/usr/bin/env python3
"""Put the visitors (characters who trade once) and the accepted new wordings into data/.

  art-exchange/words/visitors.json     verses, art-exchange/sprites/npc2.png  map sprites
  art-exchange/words/proposals.json    wordings; the ones in KEPT stay as they were

Run once; edit the texts later in the editor (Texts tab).  The old wordings go into
data/locales/pl.json (previous.wording), so games saved in the browser get the new ones.
"""
import json
from PIL import Image
import lichdata as LD
from make_quests import PAL

ART = LD.HERE / 'art-exchange'
# name in visitors.json, floor, what they take, the item they give (0: they name an unknown one)
VISITORS = [('latacz', 2, 'food', 25), ('polszept', 4, 'food', 0), ('bezczaszek', 6, 'pan', 1)]
KEPT = {('texts', 's_a_carry'), ('lines', 21), ('lines', 24), ('lines', 27)}


def main():
    game = json.loads((LD.HERE / 'data/game.json').read_text())
    packs = {k: json.loads((LD.HERE / f'data/locales/{k}.json').read_text()) for k in ('pl', 'en')}
    verses = json.loads((ART / 'words/visitors.json').read_text())
    im = Image.open(ART / 'sprites/npc2.png').convert('RGBA')
    assert im.size == (24, 8), im.size
    game['visitors'] = [
        {'floor': floor, 'takes': takes, 'gives': gives,
         'sprite': [''.join('%x' % PAL.index(p[:3]) if p[3] else '0' for p in (im.getpixel((n * 8 + x, y)) for x in range(8)))
                    for y in range(8)]} for n, (_, floor, takes, gives) in enumerate(VISITORS)]
    for lang, pack in packs.items():
        for n, (name, *_) in enumerate(VISITORS, 1):
            for part in ('ask', 'thx'):
                for target in [pack] + ([game] if lang == game['language'] else []):
                    target['windows'][f'ml_vis{n}_{part}'] = verses[lang][name][part]
    pl = packs['pl']
    old = pl['previous'].setdefault('wording', {'texts': {}, 'lines': {}, 'intro': pl['windows']['ml_intro']})
    for p in json.loads((ART / 'words/proposals.json').read_text()):
        where, key = p['where'], p['key']
        if (where, key) in KEPT or pl[where][key] == p['new']:
            continue
        assert pl[where][key] == p['old'], p
        old[where][str(key)] = p['old']
        pl[where][key] = p['new']
        if where == 'texts':
            game['texts'][key] = p['new']
        else:
            game['items'][key]['line'] = p['new']
    intro = [line.replace('żaba ,', 'żaba,') for line in pl['windows']['ml_intro']]
    if not intro[-1].endswith('"'):
        intro[-1] += '"'
    pl['windows']['ml_intro'] = game['windows']['ml_intro'] = intro
    game['dusiolek_revision'] = max(8, game.get('dusiolek_revision', 0))
    for path, data in ((LD.HERE / 'data/game.json', game), *((LD.HERE / f'data/locales/{k}.json', p) for k, p in packs.items())):
        path.write_text(json.dumps(data, indent=2, ensure_ascii='\\u' in path.read_text()) + '\n')
    print(len(VISITORS), 'visitors,', sum(len(old[k]) for k in ('texts', 'lines')), 'new wordings')


if __name__ == '__main__':
    main()
