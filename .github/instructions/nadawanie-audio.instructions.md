---
description: "Emisje cyfrowe, CW, nadawanie i dźwięk"
applyTo: "Sources/QSOStudio/FT8*.swift,Sources/QSOStudio/CW*.swift,Sources/QSOStudio/RTTY*.swift,Sources/QSOStudio/PSK*.swift,Sources/QSOStudio/SSTV*.swift,Sources/QSOStudio/Voice*.swift,Sources/QSOStudio/Audio*.swift,Sources/QSOStudio/SWRSweep.swift,Sources/FTX/src/ftxw.c"
---

# Nadawanie i dźwięk

## Przed włączeniem PTT i w trakcie
- Sprawdź połączenie z radiem, zgodę `txArmed` („Odblokuj TX”, gdy włączone jest zabezpieczenie `TXLock`) oraz to, czy nadawanie zmieści się w `txTimeout`.
- Przerwij dźwięk i nadawanie, gdy radio przestało nadawać, cofnięto zgodę albo minął limit czasu.
- CW kluczuje linia DTR/RTS (`CWKeyer`) albo klucz radia przez CAT (`sendMorse`), a nie PTT i dźwięk z Maca.
- Każda ścieżka błędu kończy się zwolnieniem PTT. Pomiar SWR ma dodatkowe zabezpieczenia, zostaw je.

## Dźwięk
- SSTV, RTTY i PSK nadają przez `TXAudioPlayer`: poziom to głośność odtwarzacza (działa na żywo), a zatrzymany
  silnik audio jest wznawiany albo nadawanie się kończy. Nie twórz w modułach własnego `AVAudioEngine` do nadawania.
- Dekodery biorą próbki z `AudioManager.sampleTap.set("nazwa") { … }`, zawsze sprzed filtrów odsłuchu.
  Przy wyłączeniu modułu ustaw `nil`.
- Wywołanie przychodzi z wątku audio. Nie blokuj go; dekodowanie licz na własnej kolejce.
- Poziom TX w FT8/FT4 jest pamiętany osobno dla radia i pasma. RTTY, PSK i SSTV mają po jednym
  poziomie, wspólnym dla wszystkich pasm.
- Radio przez USB zwykle nie oddaje dźwięku przy nadawaniu, dlatego podsłuch CW tworzy sam program.

## FT8/FT4
- Kolory, kolejność i komunikaty mają działać jak w WSJT-X.
- Sygnał może zaczynać się przed początkiem nagrania (ujemne przesunięcie czasu). Sprawdzaj zakresy w `ftxw.c`,
  bo był tu już błąd pamięci.
- Szary dekod oznacza łączność na tym samym paśmie i w tej samej emisji; FT8 i FT4 liczą się osobno.
