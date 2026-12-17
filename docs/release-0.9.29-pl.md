## QSO Studio 0.9.29

macOS 13+, Maki z Apple Silicon.

### Najważniejsze

**Spoty SOTA i WWFF.** Zakładka *POTA / SOTA / WWFF* pokazuje obok parków POTA spoty szczytów SOTA i obszarów WWFF
z ostatniej godziny. Program jest oznaczony kolorem przy numerze. Kliknięcie stroi radio, a numer zapisuje się
w łączności (`SOTA_REF`, `SIG=WWFF` + `WWFF_REF`). „Nowe” numery są liczone z dziennika, a spoty trafiają też
na bandmapę i do alertów.

**Rotor anteny.** *Konfiguracja → Rotor*: Hamlib `rotctld` przez sieć albo rotor podłączony wprost do Maca przez
wbudowany Hamlib (Yaesu GS-232A/B, SPID Rot2Prog/MD-01, EasyComm, Hy-Gain DCU-1, Green Heron RT-21, ERC, M2 RC2800…).
Przyciski **SP / LP** przy azymucie w formularzu i karcie stacji, panel *Rotor* z różą kierunków (kliknięcie obraca),
stop i parkowanie.

**Druk QSL i etykiet.** Panel *Druk QSL*: kolejka papierowych QSL (w dzienniku prawy przycisk → *Do kolejki QSL
(papier)*), etykiety Avery A4 i Letter, rolka Brother DK-11208, karty 14 × 9 cm z obrazem w tle. Kilka łączności
z jedną stacją trafia na jedną kartę, druk zaczyna się od wybranej etykiety, a po druku *Oznacz jako wysłane*
zapisuje `QSL_SENT`, `QSLSDATE` i `QSL_SENT_VIA`.

**Klucznik głosowy.** Sześć komunikatów nagranych mikrofonem Maca, nadawanie z PTT przez CAT (⌥1…⌥6),
powtarzanie CQ z przerwą, Stop / Esc, poziom TX w dB z ALC.

**Czat ON4KST** dla UKF i mikrofal: pokoje 50/70 MHz, 144/432 MHz, mikrofale, EME… Wiadomości z Twoim znakiem
są wyróżnione dźwiękiem i powiadomieniem. Lista stacji pokazuje odległość i azymut. Są wiadomości prywatne,
przeniesienie znaku do dziennika i obrót anteny na stację.

**Prognoza propagacji do stacji** (Propagacja): siatka 24 godzin × pasma 80–6 m z szansą na łączność, MUF trasy
i „teraz najlepiej” z siłą sygnału w S. Krótka i długa droga, emisja, moc, antena i poziom szumu. Model jest
uproszczony i orientacyjny; dokładną prognozę daje VOACAP Online (link w panelu).

**QO-100 WB (DATV).** Nowa zakładka w panelu QO-100: widmo transpondera szerokopasmowego na żywo z Goonhilly,
plan kanałów, wykryte sygnały z prędkością symbolową, strojenie MiniTioune / WinterHill przez UDP i zapis
łączności DATV. W części NB pojawiły się spoty QO-100 z DX Cluster na planie pasma.

### Pozostałe zmiany
- **RTTY, PSK, SSTV**: suwak *Poziom TX* w dB i wskaźnik ALC, jak w FT8.
- **CW**: suwak mocy nadajnika (przez CAT) i wskaźnik ALC.
- **Jak mnie słychać**: czytelniejsze tabliczki ze znakami, które nie nachodzą na siebie; kolejne pojawiają się
  po przybliżeniu mapy.
- **Testy**: zestaw 123 testów logiki uruchamiany bez Maca oraz build na GitHubie przy każdej zmianie.
  Wyłapały m.in. błąd, przez który czat ON4KST nie mógł się zalogować.

### Instalacja / aktualizacja
Program sam zaproponuje tę wersję (sprawdza GitHuba raz na dobę; ręcznie: *QSO Studio → Sprawdź aktualizacje…*).
Można też pobrać `QSO-Studio-0.9.29.dmg` z sekcji *Assets* i przeciągnąć **QSO Studio** do *Aplikacji*,
zastępując starą wersję – dziennik i ustawienia zostają. Aplikacja nie jest notaryzowana przez Apple: przy pierwszym
uruchomieniu kliknij ją prawym przyciskiem → **Otwórz** albo wpisz w Terminalu:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Pełna lista zmian: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Dokumentacja: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Zgłoszenia: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
