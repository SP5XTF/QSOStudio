## QSO Studio 1.0.7

macOS 13+, Maki z Apple Silicon.

### Najważniejsze

**SSTV: poziom TX na żywo i koniec z nośną bez obrazu** – suwak *Poziom TX* działa teraz w trakcie nadawania, także w RTTY
i PSK. Gdy macOS przerwie dźwięk do radia, program wznawia go albo kończy nadawanie z komunikatem, zamiast trzymać PTT.

**SSTV na 2 m i 70 cm** – przyciski tych pasm ustawiają DATA-FM (DATA-U można wybrać pod nimi). Gdy radio nie jest w trybie
DATA, panel ostrzega i ma przycisk zmiany trybu. Jeśli w IC-9700 wychodzi sama nośna, sprawdź w radiu, czy *DATA MOD* jest
ustawione na USB.

**Skop FT-710 ze skalą taką jak w radiu** – w trybach FIX i CURSOR skala miała zawsze 50 kHz, a we wszystkich trybach
sygnały rozjeżdżały się im dalej od środka. Kliknięcie w sygnał stroi teraz na właściwą częstotliwość.

**FT8: łączone odpowiedzi „RR73; …”** – RR73 dla nas kończy łączność i zapisuje ją także bez trybu *Hound*, a raport dla
drugiej stacji nie trafia już do naszego dziennika.

**Program uruchomiony przy wyłączonym radiu** – kolejne próby połączenia są coraz rzadsze (od 5 do 120 s), a „Połączono”
pojawia się dopiero po odpowiedzi radia.

### Instalacja / aktualizacja
Program sam zaproponuje tę wersję (sprawdza GitHuba przy starcie i co 24 h; ręcznie: *QSO Studio → Sprawdź aktualizacje…*).
Można też pobrać `QSO-Studio-1.0.7.dmg` z sekcji *Assets* i przeciągnąć **QSO Studio** do *Aplikacji*,
zastępując starą wersję – dziennik i ustawienia zostają. Aplikacja nie jest notaryzowana przez Apple: przy pierwszym
uruchomieniu kliknij ją prawym przyciskiem → **Otwórz** albo wpisz w Terminalu:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Pełna lista zmian: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Dokumentacja: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Zgłoszenia: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
