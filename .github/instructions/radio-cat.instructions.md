---
description: "Sterowniki radiostacji, CAT, CI-V, Hamlib, satelity i przemienniki"
applyTo: "Sources/QSOStudio/Rig*.swift,Sources/QSOStudio/Hamlib.swift,Sources/QSOStudio/SerialPort.swift,Sources/QSOStudio/PTTLine.swift,Sources/QSOStudio/CATShare.swift,Sources/QSOStudio/Satellite*.swift,Sources/QSOStudio/Repeaters*.swift,Sources/QSOStudio/Rotator*.swift,Sources/QSOStudio/QO100*.swift"
---

# Radio i CAT

- Sterowniki realizują protokół `RigDriver` (`Rig.swift`): `YaesuDriver`, `YaesuBinaryDriver`, `KenwoodDriver`
  (także Elecraft), `IcomDriver`, `RigctldDriver`, a wbudowany Hamlib jest w `Hamlib.swift`. Wywołania sterownika
  i jego odpowiedzi są na głównym wątku.
- Widoki i moduły emisji używają `RigController`, a nie sterownika wprost.
- Model radia dodaje się w katalogu gotowych ustawień (`RigPreset`). Komendy bierz z instrukcji CAT producenta albo
  z kodu Hamlib i podaj źródło. Nie wymyślaj komend.

## Tryb DATA
- Przy zmianie pasma najpierw częstotliwość, potem tryb i po chwili tryb jeszcze raz. Radio po zmianie pasma
  bierze tryb z pamięci pasma.
- Icom: komenda CI-V `26`, a gdy radio jej nie zna lub nie wykona, powrót do `06` + `1A 06`.
- Nie zapamiętuj na stałe „radio bez DATA” po jednej nieudanej próbie. Takie radia rozpoznaje profil i lista modeli.
  Radio bez DATA (np. IC-706) pracuje w FT8 w USB.

## Różnice między radiami
- Po odmowie (NG, `RPRT -11`) przestań pytać o tę funkcję i zapisz jedną informację, zamiast powtarzać co sekundę.
- IC-9700: split tylko w obrębie pasma, do satelitów służy tryb MAIN/SUB. Dźwięk USB jest stereo: MAIN i SUB.
- IC-706MKIIG nie ustawi VFO B bez przełączenia, więc nadawanie poprawiaj rzadko.
- FTX-1: moc `PC1…` to sama głowica, `PC2…` wzmacniacz SPA-1. Bez SPA-1 nie ma tunera.
- Przemienniki: duplex DUP−/DUP+ i ton TSQL, a nie split na dwóch VFO.
- Przy kilku radiostacjach wybierz radio, które obsługuje pasmo (`RigController.radio(for:)`), a nie zawsze aktywne.

## Łącze
- Port szeregowy jest na wyłączność. Otwieranie portu w macOS podnosi DTR i RTS, co może włączyć nadawanie.
- Radio w tle, które nie odpowiada, ponawiaj coraz rzadziej.
