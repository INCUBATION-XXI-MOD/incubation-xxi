# Incubation XXI: raport dla kontynuatora

Stan na 30.12.2026. Prace nad projektem są zakończone, bo wynik nie spełnił oczekiwań autora.
Ten raport mówi, co działa, co nie działa i od czego zacząć, jeśli chcesz to zrobić lepiej.

## W skrócie
- Cel: wygląd i dźwięk gry *Incubation* (1997) na dzisiejszym poziomie. Zasady, liczby, AI przeciwnika i misje bez zmian.
- Podstawa: remake w Godot autorstwa n0madic (MIT), https://github.com/n0madic/IncubationRemake.
- Działa: wszystkie 84 misje się uruchamiają (sprawdzone na wcześniejszych wersjach testowych, nie na ostatniej).
- Główny powód zakończenia: obraz. Ostatnia łączna ocena wyglądu to 4,5 na 10, a próg wynosił 6.
- Nie wiadomo, czy kampanię da się przejść do końca. Automat testowy wygrał misje C100 i C101, dotarł do C102 i C103, ale C103 nigdy nie wygrał. Misje od C104 i oba zakończenia nie były sprawdzone zwykłą grą.

## Co jest w repozytorium
| Folder | Zawartość |
|---|---|
| `IncubationRemake-master/` | remake z naszymi zmianami: gra, narzędzia, dokumentacja formatów, testy |
| `XXI_Century_Mod_Build/` | skrypty do budowy grafiki, dźwięku i paczek, przepisy na mapy (`xxi_worlds/`) |
| `XXI_Century_Mod_Build/xxi_runtime/live/xxi_video/` | 12 filmów zrobionych przez AI (wersje z 17.12, bez dźwięku) |

## Czego w nim nie ma i dlaczego
- **Danych gry z 1997 roku.** Potrzebujesz własnej legalnej kopii (testowaliśmy wersję z GOG).
- **Gotowych paczek grafiki i dźwięku XXI** (około 2,5 GB). Są tylko w paczce dla testerów, która nie jest publiczna. Część tekstur powstała z pikseli oryginału, a licencje części materiałów nie zostały zamknięte. Bez tych paczek gra wygląda zasadniczo jak remake bazowy.
- **Nowszych filmów z lektorem i dźwiękiem.** Dźwięk pochodzi z ElevenLabs, a warunki dla publicznego wydania nie zostały sprawdzone do końca.
- **Automatu, który gra w misje, i zapisów z testów.** Są powiązane z komputerem autora.

Grupy z paczki testowej, które trzeba zrobić od nowa przed publikacją:

| Grupa | Liczba plików |
|---|---|
| materiały światów `xxi_mat_i00/maps` | 14 |
| `godot_hd_mat_proto` | 6 |
| pasek broni na teksturach marines (albedo, normal, orm) | 3 na model |
| obrazki `briefing_r2/hero_C_*` | 75 (przerysowane 26.12, pochodzenie nowych nieprześledzone do końca) |

Spis pochodzenia obejmował 3805 plików, a pełny wpis miało 1883. Wpis nie oznacza, że licencja została sprawdzona.

## Ocena wyglądu (skala 1-10, próg 6)
Oceniał niezależny krytyk AI na zrzutach z gry, 26-27.12. To nie jest ocena graczy.

| Osiągnęły próg | Poniżej progu |
|---|---|
| portrety 7 | strzałki 5,5 |
| obrazek „Location” 7 | marines 4,5-5 |
| karty kampanii 6 | liczniki 4,5, ekran oddziału 4,5 |
| obrazki na mapie 6 | rekrutacja 4, smugi światła 4, mapa 161: 4 |
| odprawa 6 | lista misji 3,5 |
| | duzi obcy 3, mapa 156: 2,5 |

Później poprawiano jeszcze ekrany wyboru misji, rekrutacji, kampanii, listy sprzętu i ulepszeń. Nie ma dla nich nowej łącznej oceny.

## Co sprawdzono
| Sprawdzenie | Wynik |
|---|---|
| Bezpośredni start 84 misji | 84/84 na wcześniejszych wersjach (QA01/QA02) |
| Czysta instalacja ostatniej paczki (QA06) | działa, sumy plików zgodne, pliki gry i zapisy nietknięte |
| Zapis, wczytanie i efekty po restarcie | 28/28 |
| Czas klatki przy starcie 84 misji (QA02) | 67 z 20 160 próbek powyżej 13 ms |
| Czas klatki w walce | p95 12,86 ms, ale pojedyncze zacięcia do około 0,58 s |
| Testy automatyczne | 16 błędów na 10 629 sprawdzeń, tyle samo na starej i nowej wersji; brakuje 8 z 18 plików wzorcowych |
| Dźwięk | tylko technicznie, nikt nie odsłuchał całości |

## Od czego zacząć
1. **Uruchom remake z tego repozytorium** (kroki w `README.md`).
2. **Rozstrzygnij, czy C103 da się wygrać.** Lee i Bakee muszą przeżyć 12 tur. Najlepsze próby automatu padały po turze 9. Człowiek może po prostu zagrać tę misję. Niesprawdzone pomysły: późniejszy odwrót, obrona od północy parami, przesunięcie posiłków do przodu.
3. **Przejdź kampanię dalej:** C104, rozgałęzienia, oba zakończenia.
4. **Zrób od nowa postacie:** marines i obcych. To największa luka w wyglądzie. Miękkie, zabawkowe bryły i sztywne pozy lepiej powierzyć grafikowi 3D niż kolejnym próbom z generatorem.
5. **Zrób nowe materiały światów.** Mapy 156 i 161 wyglądają słabo, bo ich zestaw opiera się na stronach tekstur 256 px z 1997 roku. Cztery próby poprawienia mapy 156 odpadły.
6. **Usuń zacięcia w walce**, najczęściej zaraz po odtworzeniu ruchu.
7. **Prowadź licencje od pierwszego pliku.** Dorabianie ich na końcu się nie udało.

Lista znanych usterek jest w `KNOWN_ISSUES.md`.

## Czego się nauczyliśmy
- Powiększanie tekstur z 1997 roku nie daje nowoczesnego obrazu i zostawia problem praw. Rysuj od nowa.
- Generator obrazów lepiej radził sobie z płaskimi obrazkami (portrety, karty, odprawa) niż z postaciami 3D.
- Po dwóch nieudanych próbach lepiej zacząć od zera niż poprawiać.
- Rób jedną misję do końca, zanim ruszysz resztę. Rozłożenie pracy na wszystkie mapy rozproszyło wysiłek.
- Trzymaj tryb oryginalny i nakładki osobno, żeby części XXI dało się wyłączać.

## Prawa
To niekomercyjny projekt fanowski. Nazwy, świat, postacie i misje należą do właścicieli praw do gry i ta licencja ich nie obejmuje. Nie publikuj danych przekonwertowanych ze swojej kopii. Szczegóły: `LICENSE.md`, `CREDITS_AND_LICENSES.md`.
