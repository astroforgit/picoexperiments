# Dusiołek na XL/XE — cztery próby

Wybrałbym **01-B**. Na rozciągniętym obrazie najpierw widzę zielonego Dusiołka, potem błękitne naczynia i drzwi. Wzdłuż górnej krawędzi mogę policzyć wnęki. Mur zostaje rozpoznawalny nawet w zapamiętanej części mapy. A ma inną zaletę — szare płyty z nitami i żelazne słupki są spokojniejsze, więc warto go wybrać, jeśli najważniejszy jest chłodny charakter lochu.

W porównaniu z VBXE podczas konwersji znikają różnice między powierzchniami. Mały refleks dostaje taką samą wagę jak krawędź muru. Powtórzenie go dziesięć razy daje ząbki. W podwojonych liniach brakuje miejsca na cienką metalową obręcz i cień pod nią. Z kolei jasny grunt obrysowuje każde czarne pole pod przedmiotem.

## Jak budować salę

- Od góry dałbym krótki błysk, ciągły pas półtonu, ciemne lico i czarną szczelinę u dołu. Na ścianach pionowych lewy brzeg łapie światło. Ostatnie rzędy pola wolno wykorzystać na cień. W pamięci zostaje szeroki grzbiet muru, nawet po utracie detalu.
- Wariant B, żużel i lustra mają wspólną zasadę. Materiał rozpoznajemy po rytmie kreski. W B cegły mijają się o pół długości, a pręty znikają w cieniu łuku. Na 05 ukośna szczelina żaru biegnie pod skorupą, na 09 jasne odbicie urywa się na ramie tafli. Na pozostałych piętrach spróbowałbym blaszek pod kapeluszem grzyba, zgrubień na końcach kości i rozwidleń korzeni zamiast tej samej siatki fug.
- Na posadzce wystarczają dwie krótkie rysy. Pod murem cień zaczyna się pełną czernią. Przy masce przedmiotu zostawiam piksel czerni z boku i pod stopą, a w narożnikach wraca grunt. Beczka ma dwie obręcze, dzban ucho, skrzynia zamek, potwory wystające rogi. W próbkach są wybrane obiekty na współrzędnych z JSON. Skrzynia na 05 jest w zapamiętanej części, jej kolory widać w 05.png.
- Zostałbym przy wyborze koloru na całe pole. Ćwiartki przydałyby się dopiero przy nakładaniu postaci na jaskrawe podłoże. Przy pełnym zestawie trzeba jeszcze policzyć warianty na najbardziej zatłoczonych ekranach.

| Widok | Ciemny | Jasny | Średni | Akcent | Pola z pamięcią |
|---|---|---|---|---|---|
| 01-a | 90 | 0C | 06 | 28 | 28 |
| 01-b | 04 | FC | F6 | 9A | 24 |
| 05 | 02 | FC | 26 | 28 | 27 |
| 09 | 90 | 8E | 78 | 3A | 28 |

Na 01-b i 05 większość gruntu jest czarna, więc przy sprawdzaniu trzeba jawnie podać kolory. W katalogu vanilla uruchom `python3 examples/studies.py`, aby odtworzyć wszystkie cztery próbki i widoki z check.py. Pliki z końcówką -view pokazują proporcje telewizora, pamięć i bohatera. To makiety z prawdziwych map, bez zmian w grze.