---
name: raport-testera
description: Przeanalizuj raport dla testerów (ZIP z dziennikami) i wskaż przyczynę problemu
agent: agent
argument-hint: ścieżka do rozpakowanego raportu
---

Przeanalizuj rozpakowany raport z folderu ${input:folder:ścieżka do rozpakowanego raportu}. Raport trzymaj poza
repozytorium i nie kopiuj z niego znaków, lokatorów ani innych danych do kodu, commitów i zgłoszeń.

1. Zacznij od opisu problemu i `srodowisko.txt`: wersja programu, macOS, radio, sposób połączenia, audio.
   Sprawdź, czy ta wersja ma już poprawki z `CHANGELOG.md`.
2. W `qsostudio.log` szukaj wpisów `UWAGA`, `BŁĄD` i `[Zawieszenie]`. Porównaj czas z opisem i `cat.log`. Czas jest w UTC.
3. W plikach `zawieszenie-*.txt` sprawdź stos głównego wątku, a w raportach awarii wątek, który padł.
4. W `cat.log` szukaj odmów radia (NG, `RPRT -`), powtarzanych komend i przerw w odpowiedziach.
5. Oddziel to, co wynika z dzienników, od przypuszczeń. Wskaż miejsce w kodzie i zaproponuj najmniejszą poprawkę.
   Jeśli danych brakuje, napisz dokładnie, o co poprosić testera.
