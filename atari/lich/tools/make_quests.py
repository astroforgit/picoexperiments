#!/usr/bin/env python3
"""Put the speaking characters, their missions, verses and stand-in sprites
into data/game.json and both language packs.  Run once; edit the texts later in
the editor (Texts tab).  Digits are PICO-8 colours, dots are transparent.

    python3 tools/make_quests.py
"""
import json
from pathlib import Path

DATA = Path(__file__).resolve().parent.parent / 'data'
# name, floor, wants, count, gift (a junk effect), rhyme answer, sprite
NPCS = [
    ('kluczydło', 1, 'smash', 3, 'heal', 0, '..555...|.56665..|.5f1f5..|4fff....|.5f5...a|.555faaa|.555...a|.5.5....'),
    ('grzybiela', 2, 'junk', 1, 'maxhp', 0, '..888...|.88788..|8878888.|.f1f1f..|.ffff...|.4774...|.44447..|.4444...'),
    ('topiołka', 3, 'food', 1, 'xp', 0, '..333...|.33b33..|.3c1c13.|33ccc3..|3.ddd.b.|.3dddcbb|.dddd...|cdddddc.'),
    ('gnatosław', 4, 'rhyme', 1, 'maxhp', 2, '..777..7|.77777.7|.71717.6|.77677.6|..7.7..5|.67776..|...7....|..7.7...'),
    ('żużelek', 5, 'slay', 3, 'xp', 0, '...9....|..898...|.55555..|.5a5a5..|.51115..|55858559|..555...|..5.5...'),
    ('korzeniucha', 6, 'slay', 4, 'maxhp', 0, '4..3..4.|.4434.4.|.44444..|.4a4a4..|.44244..|4444444.|.44444.4|4.4.4.4.'),
    ('mgławiec', 7, 'rhyme', 1, 'heal', 2, '..555...|..555...|.55555..|..6a6...|..616...|.66676..|..6d6.d.|.d.d.d..'),
    ('czarnoksiężnik', 8, '', 0, '', 0, '........|........|........|........|........|........|........|........'),
]
VERSES = {
 'pl': {
  1: ([ '^kluczydło:', '^stoją gary, stoją dzbany,', 'nocą brzęczą mi przez ściany.', '^potłucz trzy, a w cichej celi', 'klucz się z tobą rozweseli.'],
      [ '^kluczydło:', '^cisza taka się zrobiła,', 'że aż sama się zdziwiła.', '^masz tu klucz. ^on zna zawiasy,', 'co pamięta lepsze czasy.']),
  2: ([ '^grzybiela:', '^mam ja w kącie zbiór nicości:', 'trzy niebyty, pół zazdrości.', '^przynieś mi coś bez pożytku,', 'bo go brak w moim dobytku.'],
      [ '^grzybiela:', '^ach, jak pięknie nic nie znaczy!', '^postawię to na rozpaczy.', '^masz tu klucz, choć grzybem trąci:', 'zamek skrzypnie i się zmąci.']),
  3: ([ '^topiołka:', '^utopiłam się w niedzielę,', 'od tej pory jem niewiele.', '^daj mi strawy, choć nadgniłej,', 'niech zapomnę o mogile.'],
      [ '^topiołka:', '^mniam! ^aż żaba mi zazdrości:', 'tyle smaku, mało kości.', '^klucz wyłowię ci spod mułu,', 'noś go czule i bez bólu.']),
  4: ([ '^gnatosław:', '^brak mi zęba, brak mi rymu:', '"^nim ci w tańcu wyschnie dusza,', 'niech cię w trumnie śmiech..."'],
      [ '^gnatosław:', '^porusza! ^aż mi zadrżało', 'miejsce, gdzie bywało ciało.', '^klucz masz za rym, a w podzięce', 'mogę podać ci dwie ręce.'],
      [ 'pociesza', 'porusza', 'podnosi']),
  5: ([ '^żużelek:', '^żar mi stygnie od hałasu:', 'łażą stwory bez nawiasu.', '^ucisz trzy, a w popielniku', 'znajdę klucz ci, mój płomyku.'],
      [ '^żużelek:', '^śpi już popiół, śpi i sadza,', 'nikt mi żaru nie rozsadza.', '^bierz klucz, póki jeszcze parzy:', 'zimny kłamie, ciepły marzy.']),
  6: ([ '^korzeniucha:', '^stoją stwory mi na palcach,', 'depczą, jakby grały walca.', '^strąć mi cztery, mój ty drobny,', 'klucz wyrośnie ci nadobny.'],
      [ '^korzeniucha:', '^lekko w palcach, lekko w korze,', 'zakwitnę, uchowaj ^boże!', '^zerwij klucz, póki zielony:', 'sam otworzy się, szalony.']),
  7: ([ '^mgławiec:', '^jestem, lecz się nie upieram.', '"^mgła do mgły się uśmiecha,', 'a z uśmiechu tylko..."'],
      [ '^mgławiec:', '^echa! ^echa... ^echa... ^właśnie.', '^to, co znikło, już nie zgaśnie.', '^klucz jest z mgły, a zamek z wiary:', 'wejdą w siebie jak dwie mary.'],
      [ 'mgiełka', 'echa', 'cisza']),
  8: ([ '^czarnoksiężnik:', '^przylazł bezwstydnik do pana!', '^morda brudna, rzyć zszargana.', '^miałeś uczyć się kultury?', '^więc ci złoję resztę skóry!'], []),
 },
 'en': {
  1: ([ '^gaoler ^keybert:', '^pots and jugs in every hall,', 'all night humming through the wall.', '^break me three, and in the hush', 'you will hear a key go blush.'],
      [ '^gaoler ^keybert:', '^now the silence is so deep', 'it has sung itself to sleep.', '^take the key. ^it knows its door', 'from the better days before.']),
  2: ([ '^granny ^toadstool:', '^nothings are my only treasure:', 'one non-being, half a pleasure.', '^bring me something of no use,', 'something idle, odd or loose.'],
      [ '^granny ^toadstool:', '^oh, how sweetly it means nought!', '^it shall stand beside my thought.', '^here, a key. ^it smells of mould:', 'locks will do as they are told.']),
  3: ([ '^drownella:', '^i was drowned on ^sunday night,', 'since that day i had no bite.', '^bring me food, however foul,', 'hear my empty stomach growl.'],
      [ '^drownella:', '^yum! ^my frog is green with greed:', 'all that taste, and not a weed.', '^from the mud i fish a key,', 'wear it well and think of me.']),
  4: ([ '^bonislav:', '^lost a tooth and lost a rhyme:', '"^ere your soul is dry as dust,', 'dance in coffins, if you..."'],
      [ '^bonislav:', '^must! ^i felt a tremble, there', 'where a body was, now air.', '^take the key, and if you please', 'both my hands and both my knees.'],
      [ 'can', 'must', 'like']),
  5: ([ '^cinderkin:', '^all this noise will cool my coal:', 'creatures stomp from hole to hole.', '^hush me three, and in the ash', 'i shall find a key to flash.'],
      [ '^cinderkin:', '^now the soot and embers slumber,', 'lost to every name and number.', '^take the key while it is hot:', 'warm ones dream and cold do not.']),
  6: ([ '^mother ^rootle:', '^creatures stand upon my toes,', 'waltzing there in heavy rows.', '^knock off four, my tiny one,', 'and a key will sprout for fun.'],
      [ '^mother ^rootle:', '^light my toes and light my bark,', 'i may blossom in the dark.', '^pick the key while it is green:', 'maddest key you have ever seen.']),
  7: ([ '^mistopher:', '^i exist, but not too much.', '"^mist to mist in mist will go,', 'of the smile remains an..."'],
      [ '^mistopher:', '^echo! ^echo... ^echo... ^so.', '^what is gone has nowhere to go.', '^key of mist and lock of faith:', 'each to other but a wraith.'],
      [ 'inkling', 'echo', 'eel']),
  8: ([ '^the ^wizard:', '^look what crawled up to my chair!', '^filthy snout and backside bare.', '^did you learn no manners, toad?', '^then i tan you for the road!'], []),
 }}
TEXTS = {
 'pl': dict(s_q_ready='^zrobione! ^wracaj po klucz.', s_q_locked='^krata ani drgnie bez klucza.', s_q_wrong='^to nie rym, to złamanie!'),
 'en': dict(s_q_ready='^done! ^go back for the key.', s_q_locked='^the grate wants its key.', s_q_wrong='^no rhyme! ^a fracture!'),
}
PAL = [(0, 0, 0), (29, 43, 83), (126, 37, 83), (0, 135, 81), (171, 82, 54), (95, 87, 79), (194, 195, 199),
       (255, 241, 232), (255, 0, 77), (255, 163, 0), (255, 255, 39), (0, 231, 88), (41, 173, 255),
       (131, 118, 156), (255, 119, 168), (255, 204, 170)]
GATES = {7: '55555555|5a55a55a|66666666|5.5aa5.5|5.5aa5.5|66666666|5.5..5.5|5.5..5.5',
         9: '...55...|..6556..|...55...|..5aa5..|..5aa5..|...55...|..6556..|...55...'}

if __name__ == '__main__':
    game = json.loads((DATA / 'game.json').read_text())
    who = dict(name='ktoś', anim=150, code=101, col=7, prop=True, hp=1, atk=0, range=0, sight=0, depth=0,
               itemchance=0, abilities=[], role='npc')
    if not any(m.get('role') == 'npc' for m in game['monsters']):
        game['monsters'].append(who)
    art = DATA.parent / 'art-exchange/sprites/npc.png'
    sprites = [s.replace('.', '0').split('|') for *_, s in NPCS]
    if art.exists():                    # the artist's version replaces the stand-ins
        from PIL import Image
        im = Image.open(art).convert('RGBA')
        assert im.size == (56, 8), im.size
        for n in range(7):
            sprites[n] = [''.join('0' if im.getpixel((n * 8 + x, y))[3] == 0 else
                                  '%x' % PAL.index(im.getpixel((n * 8 + x, y))[:3]) for x in range(8)) for y in range(8)]
    game['npcs'] = [dict(floor=f, wants=w, count=c, gift=g, answer=a, sprite=s)
                    for (_, f, w, c, g, a, _), s in zip(NPCS, sprites)]
    game['dusiolek_revision'] = max(7, game.get('dusiolek_revision', 0))
    packs = {k: json.loads((DATA / f'locales/{k}.json').read_text()) for k in VERSES}
    for lang, verses in VERSES.items():
        targets = [packs[lang]] + ([game] if lang == game['language'] else [])
        for t in targets:
            t['texts'].update(TEXTS[lang])
            for n, parts in verses.items():
                for key, lines in zip(('ask', 'thx', 'opt'), parts):
                    if lines:
                        t['windows'][f'ml_npc{n}_{key}'] = lines
        del packs[lang]['monsters'][60:]
        packs[lang]['monsters'].append({'pl': 'ktoś', 'en': 'someone'}[lang])
    for n, art in GATES.items():
        for y, row in enumerate(art.replace('.', '0').split('|')):
            line = game['sheet'][y + n // 16 * 8]
            game['sheet'][y + n // 16 * 8] = line[:n % 16 * 8] + row + line[n % 16 * 8 + 8:]
    for lang, pack in packs.items():
        (DATA / f'locales/{lang}.json').write_text(json.dumps(pack, indent=2, ensure_ascii=False) + '\n')
    (DATA / 'game.json').write_text(json.dumps(game, indent=2, ensure_ascii=False) + '\n')
    print(len(NPCS), 'characters written')
