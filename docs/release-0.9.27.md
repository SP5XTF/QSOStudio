## QSO Studio 0.9.27

Pierwsza aktualizacja po wydaniu 0.9.26 – poprawki i propozycje z pierwszych zgłoszeń użytkowników.
macOS 13+, Maki z Apple Silicon.

### Co nowego

**Radio**
- **Yaesu FTX-1** w katalogu radiostacji: *FTX-1 Field (10 W)* i *FTX-1 Optima (SPA-1, 100 W)*. CAT jak w FTDX101
  (port CAT-1 / Enhanced COM, 38400 bps, firmware MAIN 1.08 lub nowszy), MAIN/SUB, S-metr, moc, SWR i ALC,
  ustawianie mocy głowicy albo wzmacniacza SPA-1.

**DX Cluster i bandmapa**
- **Jedno kliknięcie spotu stroi radio** – tak jak w POTA (przełącznik *Kliknięcie stroi radio*; po wyłączeniu
  kliknięcie tylko wpisuje znak, a stroi dwuklik albo strzałki ↑↓).
- Bandmapa: wybór części pasma – *Całe pasmo / CW / Cyfrowe / Fonia*. Wybrany odcinek zajmuje całą wysokość,
  więc spoty CW nie są już ściśnięte.

**Dziennik**
- Statystyki z filtrem **emisji**: fonia, CW, wszystkie cyfrowe albo osobno FT8, FT4, RTTY i inne cyfrowe.

**Audio**
- Odświeżone **korektory** odsłuchu i nadawania: napisy w jednej linii, kolory czytelne w jasnym i ciemnym
  wyglądzie macOS, wykres z siatką; w wąskim oknie korektory układają się jeden pod drugim.
- Gdy z radia płynie sama cisza, panel Audio podpowiada przyczyny – najczęściej brak zgody na mikrofon:
  *Ustawienia systemowe → Prywatność i ochrona → Mikrofon → QSO Studio* (potem uruchom program ponownie).

### Instalacja / aktualizacja

Pobierz `QSO-Studio-0.9.27.dmg` z sekcji *Assets* i przeciągnij **QSO Studio** do *Aplikacji* (zastąp starą
wersję – dziennik i ustawienia zostają). Aplikacja nie jest notaryzowana przez Apple: przy pierwszym uruchomieniu
kliknij ją prawym przyciskiem → **Otwórz** albo wpisz w Terminalu:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Po aktualizacji macOS może ponownie zapytać o dostęp do mikrofonu – zgoda jest potrzebna do odbioru dźwięku
z radia.

Pełna lista zmian: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Dokumentacja: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki)

Dziękujemy za zgłoszenia – kolejne prosimy w [Issues](https://github.com/SP5XTF/QSOStudio/issues), najlepiej
z zawartością okna **Radio → Dziennik CAT**.

---

### English

First update after 0.9.26, based on early user reports: **Yaesu FTX-1** support (Field 10 W and Optima SPA-1
100 W), **single click on a DX Cluster spot tunes the radio** (as in POTA, can be turned off), bandmap **band
segment** selection (whole band / CW / digital / phone), **mode filter in statistics**, redesigned **RX and TX
equalizers** (readable in light and dark appearance), and a hint when only silence comes from the radio
(usually missing microphone permission for QSO Studio). Download `QSO-Studio-0.9.27.dmg` below and replace the
old app – your log and settings are kept.
