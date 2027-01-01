# ORBITA — prototyp przeglądarkowy

Otwórz Orbita.html w przeglądarce. Gra działa offline. Kod JavaScript, CSS i grafika Canvas 2D są w tym samym pliku.

## Sterowanie

- Spacja lub Enter rozpoczyna grę i ponawia próbę.
- ← / → lub A / D obraca tunel. ↑ / ↓ lub W / S przesuwa statek do środka lub do ściany.
- P lub Esc wstrzymuje i wznawia lot. V przełącza uproszczony obraz o szerokości 320 pikseli.
- 0 rozpoczyna pełny przejazd. 1–6 uruchamiają grę od wybranego etapu. 2 prowadzi do karuzeli, 3 do komety, 4 do bram z otworami.
- Na ekranie dotykowym przytrzymaj lewą lub prawą stronę i przesuń palec w górę lub w dół.

Omijaj czerwone pola. Biały obrys na bramie pokazuje położenie statku. Zieleń oznacza, że w tej chwili cały kadłub ze skrzydłami mieści się w otworze. Rekord czasu jest zapisywany lokalnie, jeśli przeglądarka na to pozwala.

## Pliki

- Orbita.html — aktualna wersja ze statkiem, bramami, zjazdami, karuzelą i kometą.
- VectorRush.html — pierwszy prototyp z próbą czasową.
- INSTRUCTIONS.md — oryginalne uwagi użytkownika w kolejności powstawania gry.
- versions/ — trzy wcześniejsze wersje Orbity.
- tests/ — opcjonalna symulacja przejazdu i próby kolizji. Wymaga Node.js i Chrome. W katalogu tests wykonaj npm ci, a następnie node verify.cjs.

## Dalsze prace nad wersją Atari VBXE

Gra aktualizuje fizykę co 20 ms. Funkcje append i distanceAt definiują trasę oraz prędkość, shapes i obstacle opisują przeszkody, a blocked sprawdza kolizje. Funkcja draw rysuje tunel z pierścieni. Tryb V upraszcza obraz. Projekt nie zawiera jeszcze portu na Atari ani pomiarów wydajności na VBXE.
