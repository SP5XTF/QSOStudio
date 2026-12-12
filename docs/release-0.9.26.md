## QSO Studio 0.9.26

Pierwsze publiczne wydanie. Dziennik łączności i stanowisko pracy krótkofalowca dla **macOS 13+** na Macach
z **Apple Silicon** (M1 i nowsze). Interfejs po polsku i angielsku.

### Pobieranie i instalacja

**Gotowa aplikacja:** pobierz `QSO-Studio-0.9.26.dmg` z sekcji *Assets* poniżej, otwórz i przeciągnij
**QSO Studio** do *Aplikacji*. Aplikacja jest podpisana lokalnie (bez notaryzacji Apple), więc przy pierwszym
uruchomieniu kliknij ją prawym przyciskiem → **Otwórz** albo wpisz w Terminalu:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Sumę kontrolną DMG zawiera plik `.sha256` (`shasum -a 256 -c QSO-Studio-0.9.26.dmg.sha256`).

**Ze źródeł** (Xcode 15+ albo Command Line Tools):

```sh
git clone https://github.com/SP5XTF/QSOStudio.git && cd QSOStudio && ./build_app.sh --install
```

Pierwsze budowanie pobiera i kompiluje Hamlib (kilka minut). Dziennik i ustawienia z FT710Control / MacLoggera
przenoszą się same przy pierwszym uruchomieniu.

### Najważniejsze funkcje

**Dziennik**
- Formularz w stylu QLog: kraj z flagą, odległość, azymut, czas lokalny stacji, poprzednie łączności.
- Karta stacji z QRZ.com / HamQTH (zdjęcie, mapa trasy) – także w osobnym oknie.
- LoTW, eQSL, QRZ Logbook, Club Log, HRDLog, Cloudlog/Wavelog, WRL; dyplomy DXCC, WAZ, WPX, VUCC, IOTA, POTA,
  SOTA, WWFF, PGA; statystyki, mapa łączności, siatka DX Stats, zapisane filtry.
- Profile stacji i aktywności, ADIF, kopia w iCloud Drive, odbiór QSO z WSJT-X / JTDX (UDP).
- Zawody: CQ WW, CQ WPX, IARU HF, SP DX Contest, ARRL DX, zawody ogólne oraz cotygodniowe mini-zawody CW
  **CWT, SST, MST i TTC** (z etapami TTC) – eksport Cabrillo.

**Radio**
- Ponad 45 modeli z gotowymi ustawieniami (Yaesu – także binarny CAT FT-817/857/897, Kenwood, Elecraft,
  Icom CI-V, Xiegu, QRP Labs, (tr)uSDX) i **wbudowany Hamlib** – ponad 300 kolejnych radiostacji bez `rigctld`.
- Kilka radiostacji naraz z automatycznym wyborem radia wg pasma (np. KF + 2 m / 70 cm).
- Pasma 160 m – 23 cm, VFO A/B, MAIN/SUB (IC-9700), S-metr ze szczytem, moc i SWR, tuner.
- PTT przez CAT albo **linią DTR / RTS** (port CAT lub osobny interfejs, np. Digirig), limit czasu nadawania.
- **CAT Share** – serwer rigctld 127.0.0.1:4532 dla WSJT-X, JTDX i innych programów.

**Spoty i emisje**
- DX Cluster z **maksymalnie 4 węzłami naraz**, POTA, bandmapa z planem pasma, alerty.
- FT8/FT4, CW (klucz linią albo przez CAT, podsłuch nadawanych znaków w Macu), RTTY, PSK31/63, SSTV.
- **Satelity**: przeloty, mapa, wykres biegunowy, Doppler przez CAT, łączności satelitarne w dzienniku.
- **Przemienniki**: baza przemienniki.net i HearHam, mapa, import CHIRP/KML/GPX, ustawienie w radiu dwuklikiem.

**Narzędzia i okna**
- **Skop RF z wodospadem** (2D i 3D): Icom IC-7300 / IC-7300MK2 / IC-705 / IC-9700 / IC-7610 / IC-905 przez CI-V,
  Yaesu FT-710 przez USB (FT4222); strojenie kliknięciem, spoty na skopie, paleta w stylu Yaesu.
- Pomiar SWR anteny, propagacja, „Jak mnie słychać” (PSKReporter i Reverse Beacon Network na mapie).
- Panele w osobnych oknach, **grupowanie okien w karty** i **zapisane układy okien** (⌥⌘1…⌥⌘9).

### Znane ograniczenia
- Tylko Maki z Apple Silicon; Maki z procesorem Intel nie są obsługiwane.
- Przeliczenia S-metra i mocy dla Kenwood, Elecraft i Icom to przybliżenia – porównaj z radiem.
- Nie każdy model radia był sprawdzony przy sprzęcie. Problemy zgłaszaj w [Issues](../../issues), najlepiej
  z zawartością okna **Radio → Dziennik CAT**.
- Skop FT-710 wymaga biblioteki FTDI LibFT4222 (instalacja opisana w Wiki).

### Autor i podziękowania
Autor: **Tomasz SP5XTF**. Podziękowania dla **Tomasza SP5BOM** za wsparcie, testy i pomysły w rozwoju aplikacji.

Pełna lista zmian: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Dokumentacja: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Licencja: GPL-3.0

---

### English

First public release of QSO Studio – a ham radio logbook and operating station for macOS 13+ on Apple Silicon.
Download `QSO-Studio-0.9.26.dmg` below and drag **QSO Studio** to *Applications*. The app is ad-hoc signed
(not notarized): on first launch right-click → **Open**, or run
`xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"`.

Highlights: 45+ radio presets plus 300+ via built-in Hamlib, several radios at once, PTT via CAT or DTR/RTS,
CAT Share (rigctld server for WSJT-X/JTDX), DX Cluster with up to 4 nodes, POTA, bandmap, FT8/FT4, CW, RTTY,
PSK, SSTV, satellites with Doppler, repeaters, RF scope with 2D/3D waterfall, SWR sweep, "who hears me"
(PSKReporter + RBN), online logbook services, awards, contests (incl. CWT/SST/MST/TTC), window tabs and saved
window layouts. Interface in Polish and English.

Author: **Tomasz SP5XTF**. Thanks to **Tomasz SP5BOM** for support, testing and ideas.
