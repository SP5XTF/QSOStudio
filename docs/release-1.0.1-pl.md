## QSO Studio 1.0.1

macOS 13+, Maki z Apple Silicon.

### Najważniejsze

**Strażnik zawieszeń.** Gdy okno programu przestaje odpowiadać na dłużej niż 5 sekund, QSO Studio zapisuje to
w dzienniku programu i robi zrzut tego, co w tej chwili wykonuje (plik `zawieszenie-<czas>.txt` w folderze
dzienników). Po odwieszeniu zapisuje, ile to trwało. Zrzuty trafiają do *Raportu dla testerów* razem z raportami
macOS o wymuszonym zamknięciu programu. Jeśli program Ci się zawiesi: odczekaj ok. 10 sekund, zanim go zamkniesz,
a potem wyślij raport (*Pomoc → Raport dla testerów…*).

**Radio w tle, które od razu się rozłącza** (np. przez `rigctld` / CAT2RIG, gdy radio jest wyłączone): program
ponawia połączenie coraz rzadziej, do raz na 2 minuty, zamiast co 5 sekund, i nie zaśmieca już dziennika CAT
setkami wpisów. Po pierwszej odpowiedzi radia albo po *Połącz* wraca do zwykłych prób.

Dziennik programu zapisuje też kliknięcie stacji w FT8 i zapis łączności – łatwiej ustalić, co poprzedziło problem.

### Jeśli aktualizujesz z 0.9.28 lub starszej
Od 0.9.28 doszły też:
- **spoty SOTA i WWFF** obok POTA, z zapisem numerów w łączności;
- **rotor anteny** (`rotctld` lub rotor podłączony do Maca przez Hamlib), przyciski SP / LP;
- **druk QSL i etykiet** (Avery, Brother DK-11208, karty 14 × 9 cm) z kolejką papierowych QSL;
- **klucznik głosowy** (6 komunikatów, PTT, powtarzanie CQ);
- **czat ON4KST** dla UKF i mikrofal;
- **prognoza propagacji do stacji** (godziny × pasma);
- **QO-100 WB (DATV)** – widmo z Goonhilly i strojenie MiniTioune / WinterHill;
- poziom TX i wskaźnik ALC w CW, RTTY, PSK i SSTV;
- **raport dla testerów**, dziennik programu i dziennik CAT na dysku, z maskowaniem haseł.

### Instalacja / aktualizacja
Program sam zaproponuje tę wersję (sprawdza GitHuba raz na dobę; ręcznie: *QSO Studio → Sprawdź aktualizacje…*).
Można też pobrać `QSO-Studio-1.0.1.dmg` z sekcji *Assets* i przeciągnąć **QSO Studio** do *Aplikacji*,
zastępując starą wersję – dziennik i ustawienia zostają. Aplikacja nie jest notaryzowana przez Apple: przy pierwszym
uruchomieniu kliknij ją prawym przyciskiem → **Otwórz** albo wpisz w Terminalu:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Pełna lista zmian: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Dokumentacja: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Zgłoszenia: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
