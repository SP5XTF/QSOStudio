<p align="center">
  <img src="docs/icon.png" width="128" alt="QSO Studio">
</p>

<h1 align="center">QSO Studio</h1>

<p align="center">
  Dziennik łączności i stanowisko pracy krótkofalowca dla macOS<br>
  <sub>Ham radio logbook and operating station for macOS · <a href="#english">English below</a></sub>
</p>

<p align="center">
  <img alt="Wersja" src="https://img.shields.io/badge/wersja-1.2.0-brightgreen">
  <img alt="macOS" src="https://img.shields.io/badge/macOS-13%2B-blue">
  <img alt="Swift" src="https://img.shields.io/badge/Swift-5.9-F05138">
  <img alt="Licencja" src="https://img.shields.io/badge/licencja-GPL--3.0-green">
</p>

---

QSO Studio łączy w jednym oknie dziennik łączności, sterowanie radiem przez CAT, DX Cluster, POTA, emisje
cyfrowe i narzędzia stacji. Działa z wieloma radiostacjami (Yaesu, Kenwood, Elecraft, Icom i każde radio
obsługiwane przez Hamlib) na pasmach od 160 m do 23 cm. Można też logować bez radia, wpisując częstotliwość ręcznie.

> Program jest używany na co dzień, ale nie każdy model radia był sprawdzony przy
> sprzęcie. Zgłaszaj problemy w [Issues](../../issues) – najlepiej z zawartością okna **Radio → Dziennik CAT**.

<img width="1928" height="1460" alt="Zrzut ekranu 2026-12-20 o 22 31 17" src="https://github.com/user-attachments/assets/57722553-77cd-447e-92e8-154103cb67da" />
<img width="1212" height="672" alt="Zrzut ekranu 2026-12-20 o 22 33 33" src="https://github.com/user-attachments/assets/5c219013-419b-4854-9565-6b968f04c7e1" />
<img width="1702" height="1086" alt="Zrzut ekranu 2026-12-20 o 22 33 37" src="https://github.com/user-attachments/assets/1f3dfcfc-5b94-4469-903a-13d371e6c7b8" />
<img width="1705" height="1303" alt="Zrzut ekranu 2026-12-20 o 22 43 27" src="https://github.com/user-attachments/assets/fc329d79-5630-44b5-bcee-5c18c2de5ac3" />
<img width="1768" height="1314" alt="Zrzut ekranu 2026-12-20 o 22 45 29" src="https://github.com/user-attachments/assets/ec05d876-9cba-4c1b-9d5c-191b6b698af1" />
<img width="1651" height="975" alt="Zrzut ekranu 2026-12-20 o 22 45 54" src="https://github.com/user-attachments/assets/c19b3ca1-af4e-41b9-8343-eb93a231298d" />
<img width="1724" height="1053" alt="Zrzut ekranu 2026-12-20 o 22 46 10" src="https://github.com/user-attachments/assets/e2b5ae60-117d-4bf6-8cfa-744525b9eba0" />
<img width="1745" height="1123" alt="Zrzut ekranu 2026-12-20 o 22 46 43" src="https://github.com/user-attachments/assets/69275a69-0ab7-4e6d-b2f8-fe0765c240d6" />
<img width="1701" height="1085" alt="Zrzut ekranu 2026-12-20 o 22 47 02" src="https://github.com/user-attachments/assets/2bcecc94-09fd-45d3-84cc-00aac3d90396" />
<img width="1737" height="1121" alt="Zrzut ekranu 2026-12-20 o 22 47 20" src="https://github.com/user-attachments/assets/20254b50-6f94-416d-8e2e-082f5583b1e5" />
<img width="902" height="601" alt="Zrzut ekranu 2026-12-20 o 22 48 07" src="https://github.com/user-attachments/assets/c58736a0-5679-450f-b3ec-f27b4b8c38ae" />
<img width="977" height="696" alt="Zrzut ekranu 2026-12-20 o 22 48 36" src="https://github.com/user-attachments/assets/3ed2f1a0-c436-4823-8f94-e3cc1a145a0f" />
<img width="1144" height="1000" alt="Zrzut ekranu 2026-12-20 o 22 48 48" src="https://github.com/user-attachments/assets/57b8c0d1-961a-46c5-a181-c5b2d06632b4" />
<img width="1639" height="1237" alt="Zrzut ekranu 2026-12-20 o 22 48 56" src="https://github.com/user-attachments/assets/6e685b0d-20dd-4109-96af-91f0121a564a" />
<img width="1776" height="1243" alt="Zrzut ekranu 2026-12-20 o 22 50 00" src="https://github.com/user-attachments/assets/339c6be7-fd20-4312-8049-4c3948ee06dd" />
<img width="826" height="730" alt="Zrzut ekranu 2026-12-20 o 22 50 24" src="https://github.com/user-attachments/assets/49db6cb4-aaf8-4800-a9c0-5ab9ab1ebe0e" />
<img width="1643" height="1069" alt="Zrzut ekranu 2026-12-20 o 22 50 46" src="https://github.com/user-attachments/assets/992ddd88-8f67-4ff5-9552-770e2ce9a39b" />
<img width="1725" height="1227" alt="Zrzut ekranu 2026-12-20 o 22 51 13" src="https://github.com/user-attachments/assets/55e84e02-0c39-4838-81a9-92c8854627fc" />
<img width="1112" height="712" alt="Zrzut ekranu 2026-12-20 o 22 51 29" src="https://github.com/user-attachments/assets/f2729421-3e74-43b7-b65b-b6e368a02159" />
<img width="932" height="820" alt="Zrzut ekranu 2026-12-20 o 22 52 00" src="https://github.com/user-attachments/assets/188ceb2a-ffc8-48d4-80ac-11d989e7248b" />
<img width="1012" height="712" alt="Zrzut ekranu 2026-12-20 o 22 52 18" src="https://github.com/user-attachments/assets/28f01d51-a23d-4924-b867-b2847adada44" />
<img width="1055" height="756" alt="Zrzut ekranu 2026-12-20 o 22 55 51" src="https://github.com/user-attachments/assets/50165b74-9f99-477a-8625-95c1a3bf6de5" />
<img width="1047" height="754" alt="Zrzut ekranu 2026-12-20 o 22 56 12" src="https://github.com/user-attachments/assets/d4c8d01c-deda-4e4d-bd1f-4a25c32880d9" />
<img width="1566" height="1090" alt="Zrzut ekranu 2026-12-20 o 22 56 23" src="https://github.com/user-attachments/assets/f37da275-df09-4b57-bd16-f619b19a0f2b" />

## Najważniejsze funkcje

**Dziennik**
- Formularz nowej łączności w stylu QLog: duży znak, raporty, czas UTC z odliczaniem, kraj z flagą, odległość,
  azymut (krótka i długa droga), czas lokalny stacji, poprzednie łączności z tą stacją.
- Karta stacji z QRZ.com / HamQTH (ze zdjęciem) i mapą trasy.
- Wysyłka i potwierdzenia: **LoTW, eQSL, QRZ Logbook, Club Log, HRDLog, Cloudlog/Wavelog, WRL**.
- Dyplomy: DXCC, WAZ, WPX, VUCC, IOTA, POTA, SOTA, WWFF, PGA. Statystyki i mapa łączności.
- Siatka DX Stats (pasmo × emisja dla kraju i stacji), zapisane filtry dziennika.
- Profile stacji (dom, /P, park POTA…) i aktywności przełączające profil, radio i panel jednym kliknięciem.
- Import i eksport ADIF, automatyczna kopia w iCloud Drive, odbiór łączności z WSJT-X / JTDX (UDP).
- **Druk QSL**: kolejka papierowych QSL, etykiety Avery / Brother i karty 14 × 9 cm do PDF, oznaczanie wysłanych.
- **Raport dla testerów** (Pomoc): jedna paczka ZIP z opisem problemu, dziennikami programu i CAT, raportami awarii oraz zrzutami zawieszeń – hasła maskowane.
- Zawody: CQ WW i CQ WPX (CW, SSB, RTTY), CQ 160 m, IARU HF, SP DX, SP DX RTTY, ARRL DX, ARRL RTTY Roundup, OK/OM DX, LZ DX,
  SAC, PACC, HA DX, RDXC, CQ-M, RAEM, PGA-TEST, zawody ogólne i cotygodniowe mini-zawody CW (CWT, SST, MST, TTC z etapami), eksport Cabrillo.
- Kalendarz zawodów z odliczaniem, rozpoczęciem logu i eksportem do Kalendarza macOS.

**Radio**
- Ponad 45 modeli radiostacji z gotowymi ustawieniami: Yaesu (FT-710, FT-991A, FTDX10/101, FT-891…, także binarny CAT
  FT-817/857/897), Kenwood (TS-590/890/990, TS-480, TS-2000), Elecraft (K2/K3/K4/KX3), Icom CI-V (IC-7300/MK2, IC-705,
  IC-9700, IC-7610, IC-905…), Xiegu (G90, X6100…), QRP Labs, (tr)uSDX.
- **Wbudowany Hamlib** – ponad 300 dalszych radiostacji bez osobnego `rigctld`: biblioteka jest dołączana do aplikacji.
  Przez sieć: Hamlib `rigctld` albo [CAT2RIG](https://github.com/SP5XTF/CAT2RIG) – jedno radio dla QSO Studio i WSJT-X.
- Częstotliwość, tryb, pasma 160 m – 23 cm z pamięcią pasma, VFO A/B, odbiorniki MAIN/SUB z zamianą (IC-9700).
- Analogowy S-metr ze wskazówką szczytu (przytrzymanie 1–5 s albo do PTT), przy nadawaniu moc i SWR.
- PTT przez CAT albo linią DTR / RTS (port CAT lub osobny interfejs), z przycisku albo klawisza (spacja, F1–F12),
  limit czasu nadawania, tuner (włącz/wyłącz, strojenie).
- FT-710: szerokość i przesunięcie filtra w radiu (WIDTH, SHIFT) z ekranu.
- Kilka radiostacji naraz – spot, przemiennik czy satelita trafia do radia, które obsługuje dane pasmo.
- **Rotor anteny**: Hamlib `rotctld` albo rotor podłączony do Maca (GS-232, SPID, EasyComm, DCU-1, RT-21…),
  obrót na stację krótką / długą drogą jednym kliknięciem.
- **Klucznik głosowy**: 6 komunikatów nagranych mikrofonem Maca, nadawanie z PTT, powtarzanie CQ.

**Spoty i emisje**
- DX Cluster (do 4 węzłów naraz), POTA, **SOTA i WWFF** – kliknięcie spotu wypełnia formularz, dwuklik albo
  strzałki stroją radio. Alerty o stacjach i krajach.
- **Czat ON4KST** (UKF, mikrofale, EME) z listą stacji, odległością i azymutem.
- Bandmapa z planem pasma: spoty z klastra i POTA na skali częstotliwości obok częstotliwości radia; układ poziomy albo pionowy.
- FT8/FT4 (poziom TX zapamiętywany dla każdego radia i pasma, filtr krajów i znaków, jak w WSJT-X), CW (linia DTR/RTS albo klucz radia przez CAT, podsłuch nadawanych znaków w Macu), JS8 (odbiór, funkcja testowa), RTTY, PSK31/63, SSTV –
  dźwięk przez kodek USB radia.
- **Filtry odsłuchu** osobno dla każdego radia oraz dla SSB i FM: redukcja szumu (także NR4 i AI), SNB i NB na trzaski, ANF, blokada
  szumów SSB, BIN i APF dla CW, korektor.
- SSTV: galeria miniaturek odebranych obrazów, napisy przesuwane myszą na podglądzie, odpowiedź z miniaturką odebranego obrazu.
- **Przemienniki**: baza przemienniki.net i HearHam, mapa, import CHIRP / KML / GPX, ustawienie w radiu dwuklikiem.
- **Satelity**: przeloty nad lokatorem, mapa ze śladem i zasięgiem, wykres biegunowy, efekt Dopplera,
  łączności satelitarne w dzienniku (PROP_MODE=SAT, SAT_NAME) – orbity CelesTrak, nadajniki SatNOGS DB.
- **QO-100**: transponder NB (plan pasma, konwertery, kalibracja LNB, WebSDR BATC, spoty z klastra) i WB DATV
  (widmo z Goonhilly na żywo, wykryte sygnały, strojenie MiniTioune / WinterHill).
- **CAT Share** – serwer rigctld (127.0.0.1:4532): WSJT-X, JTDX i inne programy sterują radiem przez QSO Studio.

**Narzędzia**
- **Skop RF radia z wodospadem**: Icom IC-7300 / IC-7300MK2 (i IC-705, IC-9700, IC-7610, IC-905) przez CI-V,
  Yaesu FT-710 przez wbudowany układ USB FT4222 (biblioteka FTDI LibFT4222 instalowana osobno). Strojenie kliknięciem,
  spoty i plan pasma na skopie.
- Pomiar SWR anteny (krzywa pasma, zapis i porównanie), propagacja (indeksy, Kp, mapy NOAA,
  **prognoza do stacji** – godziny × pasma z niezawodnością łączności),
  „Jak mnie słychać” (PSKReporter i Reverse Beacon Network na mapie).
- Motyw jasny, ciemny albo jak w systemie.
- Panele w osobnych oknach, grupowanie okien w karty i zapisane układy okien (*Okno → Układy okien*, ⌥⌘1…⌥⌘9).

Pełny opis jest w [Wiki](../../wiki) (także [po angielsku](../../wiki/English)).

## Wymagania

- macOS 13 Ventura lub nowszy, Mac z **Apple Silicon** (M1 i nowsze). Maki z procesorem Intel nie są obsługiwane.
- Do budowania: Xcode 15 lub nowszy albo Command Line Tools (`xcode-select --install`).
  Systemowy wygląd „szkła” na macOS 26 wymaga kompilacji w Xcode 26.
- Radio z CAT przez USB / port szeregowy. Program działa też bez radia.
- Pierwsze `./build_app.sh` pobiera i kompiluje bibliotekę Hamlib (kilka minut, potrzebny internet);
  `SKIP_HAMLIB=1 ./build_app.sh` buduje bez niej. Przy `swift run` Hamlib jest szukany w `vendor/hamlib`
  (po `bash scripts/build_hamlib.sh`) albo w Homebrew (`brew install hamlib`).

## Instalacja ze źródeł

```sh
git clone https://github.com/SP5XTF/QSOStudio.git
cd QSOStudio
./build_app.sh --install      # buduje „QSO Studio.app” i kopiuje do /Applications
```

Inne warianty:

```sh
./build_app.sh                # tylko build/QSO Studio.app
./build_app.sh --dmg          # dodatkowo build/QSO-Studio-<wersja>.dmg do rozesłania
                              # sterowniki FTDI (skop FT-710) z /usr/local/lib trafiają do aplikacji (SKIP_FTDI=1 - bez)
./build_dmg.sh                # to samo krócej
swift run                     # uruchomienie bez budowania .app
open Package.swift            # praca w Xcode
```

Obraz **DMG** zawiera aplikację, skrót do *Aplikacje*, licencję i instrukcję. Z podpisem Developer ID
i notaryzacją Apple: `SIGN_ID="Developer ID Application: … (TEAMID)" NOTARY_PROFILE=<profil notarytool> ./build_app.sh --dmg`.
Na GitHubie DMG buduje się sam po wypchnięciu znacznika `v*` (`.github/workflows/release.yml`) i trafia do szkicu wydania.

Aplikacja jest podpisana tylko lokalnie (ad-hoc). Przy pierwszym uruchomieniu kopii pobranej z internetu
otwórz ją prawym przyciskiem → **Otwórz** albo użyj `xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"`.

## Pierwsze kroki

1. **Profil stacji** (otwiera się sam przy pierwszym uruchomieniu, ⇧⌘,): znak, lokator, strefy, konto QRZ/HamQTH.
2. **Radiostacje** (⌥⌘R): *Dodaj radio* → wybierz model → wskaż port → *Zapisz i połącz*.
3. Wpisz znak w formularzu, **Enter** zapisuje łączność.

Szczegóły: [Wiki → Pierwsze uruchomienie](../../wiki/Pierwsze-uruchomienie).

## Dane i prywatność

- Dziennik i ustawienia są lokalnie w `~/Library/Application Support/QSO Studio/`.
- Hasła do serwisów są w pęku kluczy macOS, w jednym wspólnym wpisie.
- Program łączy się tylko z serwisami, które sam skonfigurujesz (QRZ, LoTW, klaster itd.), oraz pobiera publiczne
  dane: bazę krajów `cty.dat`, spoty POTA, indeksy propagacji i dane PSKReporter/RBN.

## Pochodzenie

QSO Studio powstał z programu **FT710Control** (sterowanie Yaesu FT-710). Przy pierwszym uruchomieniu program
kopiuje dziennik i ustawienia z FT710Control albo z wersji roboczej **MacLogger** – oryginały zostają nietknięte.

## Autor i podziękowania

Autor: **Tomasz SP5XTF**.

Podziękowania dla **Tomasza SP5BOM** za wsparcie, testy i pomysły w rozwoju aplikacji.

## Licencja

GNU General Public License v3.0 – plik [LICENSE](LICENSE). Komponenty zewnętrzne (RNNoise – BSD, libspecbleach – LGPL 2.1, ft8_lib – MIT,
sterowniki i katalog radiostacji z CAT2RIG – MIT, Hamlib – LGPL 2.1, protokół skopu FT-710 z RigControl Web – Apache 2.0) opisuje [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). Protokoły FT8/FT4 opracowali K1JT, K9AN i G4WJS
(WSJT-X); QSO Studio nie zawiera kodu WSJT-X.

---

<a id="english"></a>

## English

QSO Studio is a ham radio logbook and operating station for macOS 13+ on Apple Silicon (arm64 only). One window combines the log, CAT rig
control, DX Cluster, POTA, digital modes and station tools.

- **Multiple radios:** 45+ models – Yaesu (text and binary CAT), Kenwood, Elecraft, Icom CI-V, Xiegu, QRP Labs,
  300+ more through built-in Hamlib (no separate `rigctld`), or Hamlib `rigctld` /
  [CAT2RIG](https://github.com/SP5XTF/CAT2RIG) over the network; 160 m – 23 cm,
  VFO A/B, MAIN/SUB swap, S-meter with peak hold, power and SWR while transmitting, PTT key, tuner control.
- **Log:** QLog-style entry form with country, distance, bearing and local time; QRZ/HamQTH lookup with photo;
  LoTW, eQSL, QRZ Logbook, Club Log, HRDLog, Cloudlog/Wavelog, WRL; awards; DX Stats grid; saved filters;
  station profiles and activities; ADIF; iCloud backup; WSJT-X UDP.
- **Spots and modes:** DX Cluster (up to 4 nodes), POTA, SOTA, WWFF, ON4KST chat, bandmap with band plan, alerts; FT8/FT4 (TX level remembered per radio and band, country and call filter, as in WSJT-X), CW, JS8 (receive only, experimental), RTTY, PSK31/63, SSTV (thumbnail gallery, movable text, reply with a thumbnail of the received picture) over the radio's USB audio; satellites with Doppler; QO-100 NB and WB DATV; repeaters; contests incl. CWT/SST/MST/TTC.
- **Listening filters**, separate for each radio and for SSB and FM: noise reduction (incl. NR4 and AI), SNB and NB, ANF, SSB squelch, BIN and APF for CW, equalizer.
- **Radio extras:** several radios at once (routing by band), FT-710 WIDTH and SHIFT from the screen, PTT via CAT or DTR/RTS lines, CAT Share (rigctld server for WSJT-X/JTDX), antenna rotator (rotctld or built-in Hamlib), voice keyer.
- **QSL printing:** paper QSL queue, Avery / Brother labels and 14 × 9 cm cards as PDF.
- **Tester report** (Help): one ZIP with the problem description, program and CAT logs, crash reports and freeze snapshots – passwords masked.
- **Windows:** detachable panels, window tabs and saved window layouts; light, dark or system appearance.
- **Tools:** radio RF scope with waterfall (IC-7300 / IC-7300MK2 and other Icoms via CI-V, FT-710 via its FT4222 USB chip), antenna SWR sweep, propagation with a per-station path prediction, "who hears me" (PSKReporter, RBN).

Documentation: [Wiki in English](../../wiki/English).

Build: `./build_app.sh --install` (or `--dmg` for a disk image; pushing a `v*` tag builds the DMG on GitHub Actions). The interface is available in Polish and English (Settings → Program).
Licence: GPL-3.0. Please report issues with the contents of **Radio → CAT log**.

Author: **Tomasz SP5XTF**. Thanks to **Tomasz SP5BOM** for his support, testing and ideas in developing the application.
