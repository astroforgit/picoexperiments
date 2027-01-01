#!/usr/bin/env python3
"""Składa Dusiolek-instrukcja.pdf (A5, 28 stron).   python3 build.py
Potrzebuje Pillow, node z playwright i Chromium: zmienne PLAYWRIGHT i CHROMIUM wskazują je, gdy nie są zainstalowane; LD_LIBRARY_PATH według potrzeb."""
import re, subprocess, sys
from pathlib import Path
from PIL import Image
from verses import V
from check import check
from ornament import LIGHT, DARK, frame, rule, initial, flower, toadstool
H = Path(__file__).resolve().parent
R = H.parent; A = R / 'art-exchange'; I = H / 'img'; I.mkdir(exist_ok=True)
if check(): sys.exit(1)

# ---- obrazy
def save(im, name, w=1200):
    im = im.convert('RGB')
    if im.width > w: im = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)
    im.save(I / (name + '.jpg'), quality=86)
def pic(path, name, w=1200, box=None):
    im = Image.open(path)
    save(im.crop(box) if box else im, name, w)
def grid(path, cols, rows, names, inset=0, ext='.jpg'):
    im = Image.open(path); w, h = im.width / cols, im.height / rows
    for i, n in enumerate(names):
        if not n: continue
        x, y = i % cols * w, i // cols * h
        c = im.crop((round(x + inset), round(y + inset), round(x + w - inset), round(y + h - inset)))
        if ext == '.png': c = c.crop(c.getbbox()); c.thumbnail((420, 420), Image.LANCZOS); c.save(I / (n + '.png'))
        else: save(c, n)
pic(A / 'cover/cover.png', 'cover'); pic(A / 'title/background.png', 'face', box=(0, 0, 1024, 560))
S = R / 'intro-slideshow/assets'
pic(S / 'frog-goblin/scene-1.png', 'row'); pic(S / 'wild-mage/scene-4.png', 'piorun'); pic(S / 'wild-mage/scene-5.png', 'krata')
pic(S / 'wild-mage/scene-5.png', 'schody', box=(1040, 0, 1595, 640)); pic(A / 'endings/escape.png', 'wolnosc'); pic(A / 'endings/defeat.png', 'smierc')
FL = 'rdzokrata grzybno topielnia kosciary zuzlowisko korzeniec mgliszcze zegarnia zwierciadlisko podszewka zapomnisko czarnodwor'.split()
for i, f in enumerate(FL, 1): pic(A / f'entries/{i}-{f}.png', f'f{i}')
grid(A / 'portraits/source/atlas.png', 4, 2, ['n1', 'n2', 'n3', 'n4', 'n5', 'n6', 'n7', None], 3)
pic(A / 'portraits/source/wizard-wild.png', 'n12', 500)
grid(A / 'portraits/source/people6.png', 3, 2, ['n8', 'n9', 'n10', 'n11', 'g5', 'g7'], 6)
grid(A / 'portraits/source/visitors.png', 3, 1, ['g2', 'g4', 'g6'], 4)
grid(A / 'events/source/raw.png', 4, 2, ['kaluza', 'stol', 'kowadlo', 'brama', None, None, 'dym', 'lapa'], 3)
grid(A / 'items/source/raw.png', 8, 4, ['brukiew', 'it1', 'placek', 'it3', 'udko', 'list', 'zwoj', 'rozga', 'noz', 'it9', 'tasak', 'it11', 'mlot', 'it13', 'rondel', 'it15', 'it16', 'it17', 'latka', 'it19', 'bezklucz', 'muszla', 'it22', 'sloik', 'guzik', 'gar', 'grzechotka', 'ogon', 'klepsydra'], 3)
grid(A / 'monsters/source/raw1.png', 4, 2, [f'm{i}' for i in range(8)], 0, '.png')
grid(A / 'monsters/source/raw4.png', 4, 2, [f'k{i}' for i in range(8)], 0, '.png')
grid(A / 'monsters/source/raw6.png', 1, 1, ['kurzolak'], 0, '.png')
k = Image.open(I / 'm4.png').convert('RGBA'); t = Image.new('RGBA', (500, 500), '#0a0a2c'); k.thumbnail((400, 400)); t.alpha_composite(k, (250 - k.width // 2, 250 - k.height // 2)); save(t, 'skrzynia')
hud = Image.open(R / 'shots/cart_floor9.png').convert('RGB'); print('hud', hud.size)

# ---- klocki
def txt(s): return re.sub(r'\*\*(.+?)\*\*', r'<b>\1</b>', s)
def verse(k, cls='', ini=False, c=LIGHT, half=False):
    out = ''
    for n, st in enumerate(V[k].strip().split('\n\n')):
        L = [txt(l.replace(' | ', '<br><span class="half"></span>' if half else ' ')) for l in st.split('\n')]
        pre = ''
        if ini and n == 0:
            pre = initial(L[0][0], c, len(k)); L[0] = L[0][1:]
        out += f'<p>{pre}{"<br>".join(L)}</p>'
    return f'<div class="v {cls}{" ini1" if ini else ""}">{out}</div>'
def img(n, cls='', ext='.jpg', style=''): return f'<img class="{cls}" src="img/{n}{ext}" style="{style}">'
def prose(t): return f'<div class="prose"><span class="pl">Prozą</span>{txt(t)}</div>'
def item(n, t): return f'<figure class="item">{img(n)}<figcaption>{t}</figcaption></figure>'
P = []
def page(html, dark=False, bare=False, cls=''):
    n = len(P) + 1; c = DARK if dark else LIGHT
    P.append(f'<section class="page {"dark" if dark else ""} {cls}">' + ('' if bare else frame(c, n * 7, n)) + (html if bare else f'<div class="in">{html}</div>') + '</section>')
def head(t, c=LIGHT): return f'<div class="hd"><h1>{t}</h1>{rule(c)}</div>'

page(img('cover', 'cov') + '<div class="covtxt"><b>Instrukcja wierszem</b><span>dla uwięzionych, zwłaszcza po raz pierwszy</span></div>', True, True, 'cover')
page('<div class="mid"><div class="ex">Książeczka niniejsza<br>należy do bezwstydnika</div><div class="dots"></div><div class="ex2">osadzonego w lochu na pięterku nr</div><div class="dots sh"></div>'
     + rule(LIGHT, 80, True) + img('n1', 'round') + '<div class="ex2">Znalazca zechce oddać ją Kluczydle.<br>Kluczydło zechce ją zgubić.</div></div>')
TOC = [('Za co się tu siedzi', 4), ('Zanim zapadnie ciemność', 6), ('Czym się rusza Dusiołkiem', 7), ('Pierwsze trzy ruchy', 8), ('Krok, który został ciosem', 10), ('Wór ma osiem miejsc', 11), ('Broń i rupiecie', 12), ('Trzy miejsca, gdzie warto przystanąć', 13), ('Dwanaście pięterek w dół', 14), ('Komu co przyobiecałeś', 20), ('Schodami z powrotem', 21), ('Goście', 22), ('Pięć rad na dożycie jutra', 24), ('Jak się kończy niewola', 25), ('Kto to uczynił', 26), ('Zapiski z ciemności', 27)]
page(head('Zanim zejdziesz') + verse('motto', ini=True) + rule(LIGHT, 40) + '<div class="toc">' + ''.join(f'<div><span>{a}</span><i></i><b>{b}</b></div>' for a, b in TOC) + '</div>')
page(head('Za co się tu siedzi') + img('row', 'wide') + verse('wina1', ini=True))
page(img('piorun', 'wide') + verse('wina2') + img('krata', 'wide'), cls='spread')
page(head('Zanim zapadnie ciemność') + verse('start1', ini=True) + verse('start2')
     + prose('Atari XL lub XE z 64 KB pamięci, VBXE z 512 KB (rdzeń FX, adres $D600 lub $D700), jeden joystick w pierwszym porcie. Kartridż wkładaj przy wyłączonym komputerze. W emulatorze: obraz <b>Dusiolek.car</b>, typ AtariMax MaxFlash 8 Mbit, z włączonym VBXE. Trudność zmieniasz, gdy na ekranie świeci <b>Wyrusz</b>.'))
page(head('Czym się rusza Dusiołkiem') + verse('ster', ini=True)
     + '<table><tr><th>Zamiar</th><th>Joystick</th><th>Klawiatura</th></tr>' + ''.join('<tr>' + ''.join(f'<td>{x}</td>' for x in r) + '</tr>' for r in (
        ('Krok, kursor w spisie', 'drążek', 'W A S D lub strzałki'), ('Wór, wybór, dalej', 'FIRE', 'X, V, M, RETURN'), ('Wyjście z menu', 'w lewo', 'C, Z, N, ESC'), ('Potwory w zasięgu wzroku', '—', 'SPACJA'))) + '</table>'
     + prose('Kolejna SPACJA pokazuje następnego potwora, każdy inny przycisk zamyka okienko. Przyglądanie się nie kosztuje tury. Gdy ledwie dyszysz, puszczaj drążek po każdym kroku.')
     + f'<div class="row mons">{img("m2","", ".png")}{img("k1","",".png")}{img("m0","",".png")}</div>')
page(head('Pierwsze trzy ruchy') + verse('ruchy', ini=True) + '<div class="row steps">' + item('rozga', 'rózgę załóż') + item('brukiew', 'brukiew zachowaj') + item('lapa', 'łapą stąpaj') + '</div>'
     + prose('FIRE otwiera wór. Wskaż <b>rózgę</b>, naciśnij FIRE i wybierz <b>załóż</b>. Lewo zamyka wór. Po każdym twoim kroku lub ciosie ruszają się potwory.'))
page(head('Trzy wyrazy w belce') + verse('belka', ini=True) + img('hud', 'hud')
     + '<table class="hudt"><tr><td><b>HP</b></td><td>zdrowie: ile masz / ile możesz mieć</td></tr><tr><td><b>ATK</b></td><td>siła ciosu razem z bronią w łapie</td></tr><tr><td><b>NEXTLVL</b></td><td>doświadczenie brakujące do awansu</td></tr></table>'
     + prose('Doświadczenie dają zabite potwory. Awans: ATK +1, zapas zdrowia +3 i pełne wyleczenie. Jasną okolicę widzisz teraz, przygaszoną pamiętasz, czarna czeka na odkrycie.'))
page(head('Krok, który został ciosem') + verse('cios', ini=True) + f'<div class="row mons">{img("m4","",".png")}{img("m5","",".png")}{img("m6","",".png")}{img("m3","",".png")}</div>'
     + prose('Za darmo: rozmowa o zadaniu, oglądanie wora, zmiana broni. Jedną turę kosztuje: krok, cios, jedzenie, użycie rupiecia.'))
page(head('Wór ma osiem miejsc') + verse('wor', ini=True) + '<h2>Strawa</h2>' + verse('strawa')
     + '<div class="row steps">' + item('brukiew', 'brukiew: 1 punkt') + item('placek', 'placek: 5 punktów') + item('udko', 'to patrzy na ciebie') + '</div>'
     + prose('Klątwa w jedzeniu może zatruć, sparaliżować albo zakręcić w głowie. Niektóre przysmaki podnoszą zapas zdrowia na stałe. Na początku masz rózgę, brukiew i byleco.'))
page('<h2 class="top">Broń</h2>' + verse('bron', ini=True) + '<div class="row steps small">' + ''.join(item(n, t) for n, t in (('noz', ''), ('tasak', ''), ('mlot', ''), ('rondel', ''))) + '</div><h2>Rupiecie</h2>' + verse('rupiecie')
     + '<div class="row steps small">' + ''.join(item(n, '') for n in ('guzik', 'bezklucz', 'ogon', 'sloik', 'klepsydra')) + '</div>'
     + prose('<b>niezn.</b> przy nazwie: właściwości ukryte. Porównaj ATK przed założeniem i po nim. Przeklętej broni nie zdejmiesz. Użyty rupieć znika, a los wybiera jedną z czterech możliwości.'))
page(head('Trzy miejsca, gdzie warto przystanąć') + ''.join(f'<div class="place">{img(n)}<div><h3>{t}</h3>{verse(n, half=True)}<small>{s}</small></div></div>' for n, t, s in (
        ('stol', 'Stół mędrca Niewiedka', 'Jedna nieznana rzecz, jedna tura.'), ('kowadlo', 'Kowadło Bajdały', 'Potrzebuje zwyczajnej, założonej broni i przeklętego jedzenia. Jedna tura, jedzenie przepada.'), ('kaluza', 'Kałuża Bezdennica', 'Zmywa klątwę z założonej broni. Jedna tura, każda kałuża działa raz.')))
     + prose('Za pierwszym razem przeczytasz wskazówkę. Podejdź jeszcze raz, a miejsce zadziała.'))
NAMES = 'Rdzokrata Grzybno Topielnia Kościary Żużlowisko Korzeniec Mgliszcze Zegarnia Zwierciadlisko Podszewka Zapomnisko Czarnodwór'.split()
WHO = ['Kluczydło', 'Grzybiela', 'Topiołka', 'Gnatosław', 'Żużelek', 'Korzeniucha', 'Mgławiec', 'Licznik Kroków', 'Dwugłowiec', 'Złodziejaszek', 'Zapominajło', 'Czarnoksiężnik']
ASK = ['odbij paproch kurzołakowi', 'przynieś dowolny rupieć', 'przynieś jedzenie', 'dokończ wiersz', 'ubij trzy potwory', 'ubij cztery potwory', 'dokończ wiersz', 'dotknij kraty i wróć na czas', 'która głowa mówi prawdę?', 'złap go', 'znajdź jego imię; klucz pasuje do drugiej kraty na dziesiątym', 'pokonaj go']
def floor(i):
    return (f'<div class="fl {"rev" if i % 2 == 0 else ""}"><div class="fp">{img(f"f{i}")}</div><div class="med">{img(f"n{i}")}<span>{WHO[i-1]}</span></div>'
            f'<h2><em>{i}</em>{NAMES[i-1]}</h2>{verse(f"p{i}")}<small>{ASK[i-1]}</small></div>')
for i in range(1, 13, 2): page(('<h1 class="fh">Dwanaście pięterek w dół</h1>' if i == 1 else '') + floor(i) + rule(DARK, 50) + floor(i + 1), True, cls='floors' + (' first' if i == 1 else ''))
page(head('Komu co przyobiecałeś') + img('brama', 'mid1') + verse('komu', ini=True)
     + prose('Przy zagadce wybierasz odpowiedź górą lub dołem i potwierdzasz. Kto chciał jedzenia albo rupiecia, sam weźmie je z wora przy następnym spotkaniu. Klucz otwiera kratę na tym samym pięterku. Wyjątek: Zapominajło.'))
page(head('Schodami z powrotem') + verse('schody', ini=True) + img('schody', 'mid1 tall')
     + prose('Loch zachowuje tylko pięterko opuszczone ostatnio, dokładnie takie, jakie zostawiłeś.'))
def guest(k, name, fl, s): return f'<div class="place">{img(k)}<div><h3>{name} <i>pięterko {fl}</i></h3>{verse(k, half=True)}<small>{s}</small></div></div>'
page(head('Goście') + verse('goscie', ini=True) + guest('g2', 'Łatacz Dziur', 2, 'Bierze jedzenie, daje niedoguzik.') + guest('g4', 'Półszept', 4, 'Bierze jedzenie i turę, rozpoznaje jedną nieznaną rzecz.')
     + prose('Pierwsza rozmowa niczego nie zabiera.'))
page(guest('g5', 'Szczerbiec', 5, 'Bierze broń, której nie używasz, daje klucz do drugiej kraty.') + rule(LIGHT, 50) + guest('g6', 'Bezczaszek', 6, 'Bierze wolny rondel, daje brukiew. Rondla z łapy nie zdejmie.') + rule(LIGHT, 50)
     + guest('g7', 'Ćmokliwa', 7, 'Idzie za tobą. Doprowadź ją żywą do schodów w dół, a wzrośnie ci zapas zdrowia.') + rule(LIGHT, 80, True), cls='spread')
page(head('Pięć rad na dożycie jutra') + ''.join(f'<div class="rada">{img(n)}<b>{i}</b>{verse(f"r{i}", half=True)}</div>' for i, n in enumerate(('rozga', 'dym', 'skrzynia', 'placek', 'n2'), 1)), cls='rady')
page(head('Jak się kończy niewola', DARK) + img('smierc', 'wide low') + verse('smierc', ini=True, c=DARK) + rule(DARK, 50) + img('wolnosc', 'wide low') + verse('wolnosc'), True)
page(head('Kto to uczynił') + f'<img class="face" src="img/face.jpg">' + verse('autorzy')
     + '<div class="cred"><p><b>Dusiołek</b> na Atari XL/XE z VBXE<br>Autor: <b>Astrofor</b></p><p>Pierwowzór na PICO-8: <i>Curse of the Lich King</i> 1.2<br><b>Johan Peitz</b>, dźwięk: <b>Gruber</b></p><p>Wiersze w duchu Bolesława Leśmiana,<br>który swojego Dusiołka wypuścił z <i>Łąki</i> w roku 1920.</p></div>' + rule(LIGHT, 80, True))
page(head('Zapiski z ciemności') + '<div class="notes"><p>Trudność, pięterko, przyczyna zgonu, ostatnie słowo do rymu:</p>' + '<div class="ln"></div>' * 13 + '</div>' + f'<div class="row mons">{img("kurzolak","",".png")}</div>')
page(f'<img class="backface" src="img/face.jpg"><div class="back">{rule(DARK, 90, True)}<p>Wlazł do rowu, wpadł w loch,<br>wylezie na rosę.</p><small>Dusiołek • Atari XL/XE • VBXE 512 KB • kartridż 1 MB • joystick</small></div>', True, True, 'cover')

CSS = open(H / 'style.css').read()
# belka z ekranu gry
if __name__ == '__main__':
    s = hud.size[0] / 350; b = hud.crop((0, 0) + hud.size)
    px = b.load(); rows = [y for y in range(b.height) if px[b.width // 2, y] != (0, 0, 0)]
    y1 = max(rows); y0 = y1
    while px[b.width // 2, y0 - 1] != (0, 0, 0): y0 -= 1
    b.crop((0, y0, b.width, y1 + 1)).save(I / 'hud.jpg', quality=95, subsampling=0)
    (H / 'book.html').write_text(f'<!doctype html><html lang="pl"><head><meta charset="utf-8"><title>Dusiołek. Instrukcja wierszem</title><style>{CSS}</style></head><body>{"".join(P)}</body></html>')
    print(len(P), 'pages'); sys.exit(subprocess.run(['node', str(H / 'print.js'), str(H / 'book.html'), str(H / 'Dusiolek-instrukcja.pdf')]).returncode)
