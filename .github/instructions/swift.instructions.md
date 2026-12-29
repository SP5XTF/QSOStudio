---
description: "Współbieżność, pliki i sieć w kodzie Swift"
applyTo: "Sources/QSOStudio/**/*.swift"
---

# Swift

- Stan widoczny w interfejsie jest na `@MainActor`. Zwykłe stałe i czyste funkcje używane poza głównym wątkiem
  oznaczaj `nonisolated`. W zadaniach przechwytuj `[weak self]`.
- Na głównym wątku nie czytaj pęku kluczy, dużych plików ani sieci. `HangWatchdog` zapisuje zawieszenia dłuższe niż 5 s.
- Dane przychodzące szybciej, niż da się je pokazać (skop, widmo), zastępuj najnowszą ramką. Osobne zadanie na
  każdą ramkę spowodowało kiedyś kolejkę zajmującą kilkadziesiąt GB pamięci.
- Znak końca linii: w Swifcie „\r\n” to jeden `Character`. Protokoły tekstowe rozbijaj na bajtach albo obsłuż to jawnie.
- Czas łączności jest zawsze w UTC.
- Dane programu są w `~/Library/Application Support/QSO Studio`, a dzienniki w `~/Library/Logs/QSO Studio`.
- Komentarze po polsku, wyjaśniają powód, zwłaszcza przy obejściach dla konkretnego radia.
- Nowa biblioteka wymaga zgody autora, licencji zgodnej z GPL-3.0 i wpisu w `THIRD_PARTY_NOTICES.md`.
