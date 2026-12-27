#!/usr/bin/env python3
"""Twelve floors, the stairs up and six more characters: puts their rules, verses and sprites into
data/game.json and both language packs.  May run again (for new artwork); it overwrites these texts.

    python3 tools/make_people.py
"""
import json
from PIL import Image
import lichdata as LD
from make_quests import PAL

ART = LD.HERE / 'art-exchange'
# (floor, wants, count, gift, answers of the three riddles), characters 9 to 12; the wizard stays number 8
NPCS = [(8, 'race', 20, 'xp', []), (9, 'heads', 1, 'maxhp', [2, 3, 1]),
        (10, 'thief', 1, 'xp', []), (11, 'names', 1, 'maxhp', [1, 2, 3])]
VISITORS = [(5, 'weapon', 0), (7, 'lead', 0)]       # visitors 4 and 5
PICTURES = ['Licznik', 'Dwugłowiec', 'Złodziejaszek', 'Zapominajło', 'Szczerbiec', 'Ćmokliwa', 'nagrobek']
SETTINGS = dict(
    last_floor=12,
    floor_level=[1, 2, 2, 3, 3, 4, 5, 5, 6, 7, 7, 8, 8, 8, 8],
    budget=[5, 11, 16, 22, 28, 38, 50, 62, 71, 80, 92, 108, 120, 132, 144],     # measured with tools/balance.cjs
    # the experience table of the original: every level heals, so a longer table kills
    xp_req=[0, 0, 5, 17, 38, 70, 115, 175, 252, 348, 465, 605, 770, 962, 1183, 1435, 1720, 2040, 2397, 2793,
            3230, 3710, 4235, 4807, 5428, 6100, 6825, 7605, 8442, 9338, 10295, 11315, 12400, 13552, 14773,
            16065, 17430, 18870, 20387, 21983, 23660, 25420, 27265, 29197, 31218, 33330, 35535, 37835, 40232,
            42728, 45325, 48025, 50830, 53742, 56763, 59895, 63140, 65535, 65535, 65535, 65535, 65535, 65535,
            65535],
    treasure_rooms=[0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 4, 4, 4, 4],
    mimic_offset=[-2, -1, -1, 0, 1, 1, 2, 2, 3, 4, 4, 5, 5, 5, 5],
    # easy, medium (the numbers of the game itself) and hard: more or fewer monsters in percent, a rest on
    # every new floor (health / rest) and the wizard.  Measure with LEVEL=0, 1, 2 tools/balance.cjs.
    difficulties=[dict(crowd=-15, rest=2, boss_hp=30, boss_near_atk=3, boss_heal=0), {},
                  dict(crowd=8, boss_hp=45, boss_near_atk=5, boss_heal=2)])
W = {
 'pl': {
  'npc9_ask': ['^licznik ^kroków:', '^liczę kroki, lecz mi z nogi', 'zbiegły dwa i nie znam drogi.', '^dotknij kraty, wróć w podskoku,', 'zanim zgubię się w pół kroku.'],
  'npc9_thx': ['^licznik ^kroków:', '^zdążył! ^suma się zgodziła,', 'aż mi stopa się przyśniła.', '^klucz policzon, jeden, cały.', '^idź, by kroki się nie bały.'],
  'npc10_thx': ['^dwugłowiec:', '^zgadł nas! ^jedna z głów pobladła,', 'druga z wrażenia usiadła.', '^klucz trzymała trzecia głowa,', 'której nie ma, więc się chowa.'],
  'heads1': ['^dwugłowiec:', '^dwie mam głowy, jedną szyję.', '^zgadnij, która prawdą żyje!', '^lewa: "^obie łżemy z nudy."', '^prawa: "^lewa łże, mój rudy!"'],
  'heads2': ['^dwugłowiec:', '^dwie mam głowy, jedną szyję.', '^zgadnij, która prawdą żyje!', '^lewa: "^prawa nie łże, biedna."', '^prawa: "^łże dokładnie jedna."'],
  'heads3': ['^dwugłowiec:', '^dwie mam głowy, jedną szyję.', '^zgadnij, która prawdą żyje!', '^lewa: "^któraś z nas tu kłamie."', '^prawa: "^ona! ^serce łamie."'],
  'heads_opt': ['wierzę lewej', 'wierzę prawej', 'żadnej nie wierzę'],
  's_heads_no': '^zła głowa! ^coś z niej wylazło.',
  'npc11_ask': ['^złodziejaszek:', '^klucz do kraty? ^mam go w bucie,', 'bo go wziąłem na wyczucie.', '^gonić trzeba mnie z mozołem:', 'kto mnie złapie, ten sokołem!'],
  'npc11_thx': ['^złodziejaszek:', '^złapan! ^wstyd mi aż po pięty.', '^klucz był zresztą też ściągnięty.', '^weź go, nim go znów ukradnę:', 'ręce mam na wszystko ładne.'],
  'names1': ['^zapominajło:', '^mam ja imię na kamieniu,', 'lecz kto ja? ^ni śladu w cieniu.', '^wiem, że w nosie mnie świerzbiło,', 'potem huk, i mnie nie było.'],
  'names2': ['^zapominajło:', '^mam ja imię na kamieniu,', 'lecz kto ja? ^ni śladu w cieniu.', '^wiem, że było tam włochato,', 'szedłem zimę, szedłem lato.'],
  'names3': ['^zapominajło:', '^mam ja imię na kamieniu,', 'lecz kto ja? ^ni śladu w cieniu.', '^wiem, że w brzuchu mi tykało', 'i dwunastą wydzwaniało.'],
  'names_opt': ['^bzdurzysław', '^mgliwoj', '^pstrokacy'],
  's_names_no': '^nie moje! ^to obcy nieboszczyk.',
  'npc12_thx': ['^zapominajło:', '^to ja! ^witaj, mój imienniku,', 'com cię zgubił na śmietniku.', '^klucz jest z góry. ^wróć schodami,', 'tam z drugimi czeka drzwiami.'],
  'grave1': ['^tu śpi ^bzdurzysław:', '^kichnął raz, lecz tak od serca,', 'że go szuka pół kobierca.'],
  'grave2': ['^tu śpi ^mgliwoj:', '^zgubił się we własnej brodzie', 'i do dzisiaj po niej chodzi.'],
  'grave3': ['^tu śpi ^pstrokacy:', '^połknął zegar po kolacji.', '^bił do rana. ^nie miał racji.'],
  'vis4_ask': ['^szczerbiec:', '^rycerz jestem, lecz bez zęba,', 'miecz mi zjadła własna gęba.', '^daj mi broń, co nie w robocie,', 'a klucz oddam ci w kłopocie.'],
  'vis4_thx': ['^szczerbiec:', '^och, jak leży! ^och, jak błyska!', '^ugryzę nią wroga z bliska.', '^oto klucz do drugiej kraty:', 'skarb tam siedzi, choć bez szaty.'],
  'vis5_ask': ['^ćmokliwa:', '^ćma ja jestem, ćma bez świecy,', 'mrok mi usiadł wprost na plecy.', '^zaprowadź mnie w schodów stronę,', 'a dam ci, co nieskończone.'],
  'vis5_thx': ['^ćmokliwa:', '^cmok! ^już świeci mi na dole', 'jak latarnia w czarnej szkole.', '^masz ode mnie ciut żywota:', 'niech ci w piersi się kołota.'],
  's_diff0': 'łatwo', 's_diff1': 'średnio', 's_diff2': 'trudno',
  's_moth_no': '^ćmokliwa zgasła jak świeczka.',
  's_race_go': '^zostało kroków: ',
  's_race_no': '^za późno! ^licznik zgubił rachunek.',
  'stairs': ['^schody w górę:', '^kto tu wchodzi, ten się zmniejsza.', '^góra była, lecz nie dzisiejsza.'],
  'stairs_opt': ['zostaję', 'idę w górę', 'siadam na stopniu'],
 },
 'en': {
  's_diff0': 'easy', 's_diff1': 'medium', 's_diff2': 'hard',
  'npc9_ask': ['^step ^counter:', '^i count steps, but two have fled', 'from my foot into my head.', '^touch the grate and hurry back', 'ere the sum slips through a crack.'],
  'npc9_thx': ['^step ^counter:', '^just in time! ^the sum is sound,', 'every foot has touched the ground.', '^here: one key, and counted twice.', '^walk it gently, walk it nice.'],
  'npc10_thx': ['^twohead:', '^guessed! ^one head has lost its hue,', 'and the other sat down too.', '^our third head had kept the key:', 'there is none, so none could see.'],
  'heads1': ['^twohead:', '^two my heads and one my throat.', '^whose the word that stays afloat?', '^left: "^we both of us are lying."', '^right: "^the left one lies, no denying."'],
  'heads2': ['^twohead:', '^two my heads and one my throat.', '^whose the word that stays afloat?', '^left: "^the right one tells no lie."', '^right: "^one of us lies: she or i."'],
  'heads3': ['^twohead:', '^two my heads and one my throat.', '^whose the word that stays afloat?', '^left: "^someone here will lie."', '^right: "^she does, and never i."'],
  'heads_opt': ['i trust the left', 'i trust the right', 'i trust neither'],
  's_heads_no': '^wrong head! ^something crept out.',
  'npc11_ask': ['^little ^thief:', '^key? ^it wandered in my boot,', 'as it was so sweet and cute.', '^chase me, chase me, out of breath:', 'he who grabs me, wins to death!'],
  'npc11_thx': ['^little ^thief:', '^caught! ^my ears are red with shame.', '^stolen thing from where it came.', '^take it, ere i steal it back:', 'pretty things go in my sack.'],
  'names1': ['^forgetfulson:', '^on some stone my name is laid,', 'whose am i? ^i am a shade.', '^something tickled in my nose,', 'then a bang, and off i goes.'],
  'names2': ['^forgetfulson:', '^on some stone my name is laid,', 'whose am i? ^i am a shade.', '^it was hairy, dark and deep,', 'there i walked and fell asleep.'],
  'names3': ['^forgetfulson:', '^on some stone my name is laid,', 'whose am i? ^i am a shade.', '^something ticked beneath my vest,', 'striking twelve, i had no rest.'],
  'names_opt': ['^nonsenslaw', '^fogbert', '^speckleton'],
  's_names_no': '^not mine! ^some other late fellow.',
  'npc12_thx': ['^forgetfulson:', '^that is me! ^good day, my name,', 'lost and never quite the same.', '^this key is from upstairs. ^go back:', 'there a second grate stands black.'],
  'grave1': ['^here lies ^nonsenslaw:', '^sneezed but once, with all his heart,', 'and is still not found in part.'],
  'grave2': ['^here lies ^fogbert:', '^in his own beard lost his way,', 'and he walks there to this day.'],
  'grave3': ['^here lies ^speckleton:', '^ate a clock when supper ended.', '^struck till dawn. ^was not mended.'],
  'vis4_ask': ['^sir ^gapsword:', '^i am a knight without a tooth,', 'ate my sword in hungry youth.', '^give me arms you do not wield,', 'and my key shall be your shield.'],
  'vis4_thx': ['^sir ^gapsword:', '^how it fits, and how it gleams!', '^i shall bite the foe in dreams.', '^take the second grating key:', 'treasure sits there, bare and free.'],
  'vis5_ask': ['^mothilda:', '^i am a moth without a light,', 'on my back there sits the night.', '^lead me to the stairway, pray,', 'and i give what will not stay.'],
  'vis5_thx': ['^mothilda:', '^smack! ^a light is burning here,', 'like a lamp in schools of fear.', '^take a little life from me:', 'may it flutter, warm and free.'],
  's_moth_no': '^mothilda went out like a candle.',
  's_race_go': '^steps left: ',
  's_race_no': '^too late! ^the counter lost count.',
  'stairs': ['^the stairs up:', '^who goes up grows somewhat small.', '^up was there, but not at all.'],
  'stairs_opt': ['i stay', 'i go up', 'i sit on a step'],
 }}
NAMES = {'pl': ['złodziejaszek', 'nagrobek'], 'en': ['little thief', 'gravestone']}


def cells(im, n):
    """Cell n of an 8x8 sprite row as eight rows of colour digits."""
    out = []
    for y in range(8):
        row = ''
        for x in range(8):
            p = im.getpixel((n * 8 + x, y))
            row += '%x' % PAL.index(p[:3]) if p[3] else '0'
        out.append(row)
    return out


def put(game, n, rows):
    sheet, n = game['sheet2'] if n > 255 else game['sheet'], n & 255
    for y, row in enumerate(rows):
        at = n // 16 * 8 + y
        sheet[at] = sheet[at][:n % 16 * 8] + row + sheet[at][n % 16 * 8 + 8:]


def stand_in(name):
    """Simple shapes until the artist's sprites arrive."""
    im = Image.new('RGBA', (64 if name == 'people' else 32, 8))
    for n in range(im.width // 8):
        c = [7, 9, 4, 13, 6, 14, 5, 0][n] if name == 'people' else 4
        if c:
            im.paste((*PAL[c], 255), (n * 8 + 2, 1, n * 8 + 6, 8))
            im.putpixel((n * 8 + 3, 3), (*PAL[1], 255))
            im.putpixel((n * 8 + 4 + n % 2, 3), (*PAL[1], 255))
    return im


def sprites(name):
    path = ART / f'sprites/{name}.png'
    return Image.open(path).convert('RGBA') if path.exists() else stand_in(name)


def main():
    game = json.loads((LD.HERE / 'data/game.json').read_text())
    people, thief = sprites('people'), sprites('thief')
    game['params']['last_floor'] = SETTINGS['last_floor']
    for k, v in SETTINGS.items():
        if k != 'last_floor':
            game[k] = v
    # the wizard of the medium game: no healing from his blows any more, there is no tactic against that
    game['params'].update(boss_heal=0, boss_near_atk=4)
    game['monsters'][game['params']['boss_id'] - 1]['hp'] = 36
    game['npcs'] = game['npcs'][:8]
    game['npcs'][7]['floor'] = SETTINGS['last_floor']
    for i, (floor, wants, count, gift, riddles) in enumerate(NPCS):
        game['npcs'].append(dict(floor=floor, wants=wants, count=count, gift=gift, answer=0, riddles=riddles, sprite=cells(people, i)))
    game['visitors'] = game['visitors'][:3] + [
        dict(floor=f, takes=t, gives=g, sprite=cells(people, 4 + i)) for i, (f, t, g) in enumerate(VISITORS)]
    game['second_vaults'] = [5, 10]
    base = dict(col=7, depth=99, itemchance=0)
    more = [dict(name='', anim=176, code=103, prop=False, hp=8, atk=1, range=1, sight=5, abilities=['flee', 'slow'], role='thief', sprites=[cells(thief, n) for n in range(4)], **base),
            dict(name='', anim=154, code=104, prop=True, hp=1, atk=0, range=0, sight=0, abilities=[], role='grave', **base)]
    game['monsters'] = [m for m in game['monsters'] if m.get('role') not in ('thief', 'grave')] + more
    put(game, 154, cells(people, 6))
    game['dusiolek_revision'] = 17
    for lang in W:
        path = LD.HERE / f'data/locales/{lang}.json'
        pack = json.loads(path.read_text())
        pack['monsters'][62:] = NAMES[lang]
        for t in [pack] + ([game] if lang == game['language'] else []):
            t['windows'].update({'ml_' + k: v for k, v in W[lang].items() if k[:2] != 's_'})
            t['texts'].update({k: v for k, v in W[lang].items() if k[:2] == 's_'})
        if lang == game['language']:
            for m, name in zip(game['monsters'][62:], NAMES[lang]):
                m['name'] = name
        path.write_text(json.dumps(pack, indent=2, ensure_ascii='\\u' in path.read_text()) + '\n')
    path = LD.HERE / 'data/game.json'
    path.write_text(json.dumps(game, indent=2, ensure_ascii='\\u' in path.read_text()) + '\n')
    print(len(game['npcs']), 'characters,', len(game['visitors']), 'visitors,', len(game['monsters']), 'entities')


if __name__ == '__main__':
    main()
