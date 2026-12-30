# Plan i otwarte sprawy

Stan na 30 grudnia 2026, wersja 1.0.9. Usuń punkt, gdy jest załatwiony, a zmianę opisz w `CHANGELOG.md`.

## Do sprawdzenia na Macu i z radiem

Kod jest gotowy, brakuje potwierdzenia.

- **Motyw jasny / ciemny / jak w systemie** (1.0.9): czytelność jasnego motywu w głównym oknie, FT8, bandmapie, S-metrze
  i dzienniku; przełączanie bez ponownego uruchomienia, także razem z macOS.
- **Galeria miniaturek SSTV** (1.0.9): liczba miniaturek przy małym i dużym oknie, przewijanie, menu pod prawym przyciskiem.
- **Napisy i odpowiedź w SSTV** (1.0.9): przeciąganie napisów i miniaturki na podglądzie, kolor, wielkość, wygląd
  obrazu w trybach 320×256 i 640×496, *Odpowiedz* z odebranego obrazu i z galerii, znak z dziennika obok.
- **Zwalnianie PTT** (1.0.8): gdy radio po RX nadal zgłasza nadawanie, program powtarza RX; po 10 próbach ostrzeżenie
  (zgłoszenie z IC-9700).
- **Nadawanie SSTV** (1.0.7): suwak *Poziom TX* działa w trakcie obrazu; po przerwaniu dźwięku program wznawia nadawanie albo
  kończy je z komunikatem; przyciski 2 m i 70 cm ustawiają DATA-FM. IC-9700: *DATA MOD* w radiu na USB.
- **Skala skopu FT-710** (1.0.7): w FIX, CURSOR i CENTER span i granice okna jak na ekranie radia, kliknięcie stroi na sygnał.
- **Wyłączone radio** (1.0.7): odstępy prób 5–120 s, „Połączono” dopiero po odpowiedzi radia, powrót po włączeniu radia.
- **Łączone odpowiedzi FT8** (1.0.7): bez trybu *Hound* po „MÓJ_ZNAK RR73; INNA <DX> -10” ma iść Tx5 i zapis QSO
  z raportem, który dostaliśmy wcześniej.
- **Wspólny wpis z hasłami** (1.0.6): po pierwszym uruchomieniu w Dostępie do pęku kluczy ma być jeden wpis *QSO Studio - hasła*
  i żadnych „QSOStudio.…”; logowanie do QRZ, wysyłka, klaster i ON4KST działają; po następnym budowaniu pytanie tylko o ten wpis.
- **Miganie mapy „Jak mnie słychać”** (1.0.5): przy ponad 300 odbiorcach mapa ma stać spokojnie; przełączyć mapę, kolor, znaki
  i źródła, poczekać na nowe raporty.
- **Tabela dużego dziennika** (1.0.5): przy kilku tysiącach QSO wpisać i wyczyścić znak, zmienić pasmo w filtrze, zapisać
  QSO z FT8; okno nie powinno stawać. W zrzutach nie powinno być `_doAutomaticRowHeightsForInsertedAndVisibleRows`.
- **Zawieszenie mapy na karcie stacji** (1.0.4): CQ w FT8 z włączoną *Kartą stacji*, kilka odpowiedzi z rzędu; w zrzutach
  nie powinno już być `StationMap.updateNSView`.
- **Filtr 3000 Hz w FT-710** (1.0.4): komenda `SH0018;` wzięta z Hamlib i instrukcji CAT FTDX10; sprawdzić na radiu, że
  WIDTH pokazuje 3000 Hz po wejściu w FT8.
- **Położenie stacji bez lokatora** (1.0.4): konto QRZ bez subskrypcji XML, znak z miejscowością (ścieżka *przybliżone*)
  i bez niej (linia przerywana do środka kraju), podpowiedzi pod mapą, wpisy QRZ/HamQTH w `qsostudio.log`.
- **Zawieszenia** po poprawkach z 1.0.2 (pęk kluczy, tabela dziennika): czy w `qsostudio.log` nadal są wpisy
  „[Zawieszenie]”.
- **Poziom TX w FT8** pamiętany osobno dla radia i pasma, także po przełączeniu radia.
- **Sprawdzanie aktualizacji** przy każdym starcie i co 24 godziny.
- **IC-9700, IC-705, IC-905:** jedno pytanie o tuner zamiast stałych odmów w Dzienniku CAT.
- **FTX-1:** rozpoznanie wzmacniacza SPA-1, moc, tuner, *Strój*, S-metr i MAIN/SUB. Potrzebny Dziennik CAT.
- **QO-100 NB:** WebSDR grający w tle, dźwięk do dekoderów, praca z prawdziwym konwerterem.
- **QO-100 WB:** odbiór widma na żywo i strojenie MiniTioune / WinterHill.
- **Kalendarz zawodów i 14 nowych zawodów:** widok na Macu, plik .ics w Kalendarzu, log PGA-TEST w ROBOCIE i nazwa
  `SPDX-RTTY` w Cabrillo (organizator jej nie podaje).
- **Filtr krajów FT8/FT4:** okienko na Macu i praca na paśmie (wołający z filtra po CQ i po zakończonym QSO).
- **Poziomy układ bandmapy:** wygląd w dolnym panelu i w osobnym oknie, przewijanie kółkiem i gładzikiem.
- **Druk QSL, klucznik głosowy i rotor** na prawdziwym sprzęcie.
- **Test czatu ON4KST na Linuksie:** w Actions → Build przechodzi (29.12). Lokalnie w Swift 6.0.3 (Ubuntu 25.10) 13 z 19
  sprawdzeń nie przechodziło, przyczyna nieustalona. Nie wyłączać testu, żeby uzyskać zielony wynik.
- **Awaria przy ruchu myszy** na macOS 27.3: jeden przypadek, cały stos w kodzie systemu. Obserwować.

## Funkcje niezaczęte

- **DMR:** dane stacji i grup z RadioID / Brandmeister przy przemiennikach i w karcie stacji.
- **RepeaterBook:** trzecia baza przemienników, wymaga tokena API.
- **Poziom TX osobno dla pasma** także w RTTY, PSK i SSTV, jeśli będzie potrzebny.

- **Krajowe zawody jednorazowe** w `ContestCalendar.swift` sięgają marca 2027; dopisać kolejne, gdy będą ogłoszone.

## Odłożone

- **HamDRM / EasyPal:** duży port części odbiorczej QSSTV (GPL-3.0). Potrzebne nagranie do testów.

## Świadomie pominięte

- **KG-STV:** nie znaleziono otwartej specyfikacji ani dekodera.
- **Podsłuch w Macu klucza podpiętego do radia:** zależy od tego, czy radio oddaje dźwięk nadawania przez USB.
- **Ton CTCSS w IC-706MKIIG przez CAT:** według kodu Hamlib radio pozwala go włączyć, ale nie ustawić wartości.
- **Maki z procesorem Intel.**
