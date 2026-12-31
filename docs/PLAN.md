# Plan i otwarte sprawy

Stan na 31 grudnia 2026, wersja 1.2.0. Usuń punkt, gdy jest załatwiony, a zmianę opisz w `CHANGELOG.md`.

## Do sprawdzenia na Macu i z radiem

Kod jest gotowy, brakuje potwierdzenia.

- **Program zamykał się po włączeniu radia** (1.2.0): kompilacja nowego modułu `AudioGuard` (Objective-C); u Pawła
  SP5DNA (FTX-1) włączenie radia przy działającym programie i start programu przy włączonym radiu; u Toma AirPods
  jako wejście systemu i wybrane w programie, także start programu z podłączonymi AirPods; uśpienie i wyłączenie
  monitora z głośnikami przy włączonym odsłuchu. Jeśli odsłuch nie ruszy,
  w `qsostudio.log` są wpisy „uruchamianie dźwięku, próba …” z treścią błędu macOS i formatami.
- **JS8, odbiór** (1.2.0): wygląd panelu w obu motywach, dekodowanie z prawdziwego radia obok JS8Call, zużycie
  procesora przy czterech prędkościach, klikanie stacji i widma, wpis do dziennika, zgłoszenia „JS8” w PSKReporter.
- **SNB, BIN, blokada szumów i NR4** (1.2.0): wygląd zakładki Audio w obu motywach i wąskim oknie; SNB na prawdziwych
  trzaskach; BIN w słuchawkach przy radiu z dźwiękiem mono i stereo (przy mono włączenie BIN uruchamia odsłuch od nowa);
  blokada na słabych stacjach SSB i po nadawaniu; NR4 obok *Głosu DX*; zużycie procesora.
- **WIDTH i SHIFT w FT-710** (1.2.0): wygląd paska w obu motywach i w wąskim oknie, suwaki i gałki radia w USB, LSB,
  CW i DATA, w którą stronę SHIFT odcina zakłócenie w USB i LSB, *Normalny*, wejście w FT8 po zwężeniu w SSB. Komendy
  `SH` i `IS` są z instrukcji CAT FT-710; w Dzienniku CAT nie powinno być `?`.
- **Uruchamianie dźwięku w tle** (1.1.0): odsłuch, zmiana głośników i radia w trakcie odsłuchu, mikrofon do radia, PTT;
  odłączenie i podłączenie kabla USB radia przy włączonym odsłuchu, uśpienie monitora z głośnikami. Okno ma cały czas działać.
- **Wskazówka S-metra** (1.1.0): kierunek i zakres ruchu, szczyt, moc przy nadawaniu, oba motywy, zużycie procesora.
- **Nadawanie bez odblokowania** (1.1.0): PTT i emisje działają od razu po połączeniu; po włączeniu *Wymagaj odblokowania
  nadawania* przełącznik „Odblokuj TX” wraca i blokuje jak dawniej.
- **Hound po *Zatrzymaj*** (1.1.0): gdy Fox odpowie, program nie nadaje, tylko pisze o tym; *Włącz TX* wysyła R+raport.
- **CW w FTX-1** (1.1.0): *Sprawdź radio* i *Popraw ustawienia* (BK-IN, PC KEYING), nadawanie linią DTR/RTS.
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
- **Sprawdzanie aktualizacji** przy każdym starcie i co 12 godzin.
- **IC-9700, IC-705, IC-905:** jedno pytanie o tuner zamiast stałych odmów w Dzienniku CAT.
- **FTX-1:** rozpoznanie wzmacniacza SPA-1, moc, tuner, *Strój*, S-metr i MAIN/SUB. Potrzebny Dziennik CAT.
- **QO-100 NB:** WebSDR grający w tle, dźwięk do dekoderów, praca z prawdziwym konwerterem.
- **QO-100 WB:** odbiór widma na żywo i strojenie MiniTioune / WinterHill.
- **Kalendarz zawodów i 14 nowych zawodów:** widok na Macu, plik .ics w Kalendarzu, log PGA-TEST w ROBOCIE i nazwa
  `SPDX-RTTY` w Cabrillo (organizator jej nie podaje).
- **Filtr krajów FT8/FT4:** okienko na Macu i praca na paśmie (wołający z filtra po CQ i po zakończonym QSO).
- **Ustawienia audio i DSP dla każdego radia** (1.1.1): dwa radia na Macu – przełączanie, redukcja szumu, korektory i filtr, zmiana SSB / FM w programie i na radiu, wyłączenie i włączenie radia, uśpienie Maca, restart programu.
- **Strzałki przy cyfrach częstotliwości** (1.1.0): wygląd na Macu, szybkie klikanie i strojenie prawdziwego radia.
- **Poziomy układ bandmapy:** wygląd w dolnym panelu i w osobnym oknie, przewijanie kółkiem i gładzikiem.
- **Druk QSL, klucznik głosowy i rotor** na prawdziwym sprzęcie.
- **Test czatu ON4KST na Linuksie:** w Actions → Build przechodzi (29.12). Lokalnie w Swift 6.0.3 (Ubuntu 25.10) 13 z 19
  sprawdzeń nie przechodziło, przyczyna nieustalona. Nie wyłączać testu, żeby uzyskać zielony wynik.
- **Awaria przy ruchu myszy** na macOS 27.3: jeden przypadek, cały stos w kodzie systemu. Obserwować.

## Funkcje niezaczęte

- **JS8, nadawanie:** CQ, heartbeat, wiadomości do stacji, automatyczne odpowiedzi (SNR?, GRID?), kolejkowanie ramek. Koder
  tonów jest już w `Sources/JS8`; brakuje pakowania tekstu w ramki i sterowania cyklem. PTT przez `txArmed` jak w FT8.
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
