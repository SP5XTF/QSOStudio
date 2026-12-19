## QSO Studio 0.9.30

macOS 13+, Maki z Apple Silicon.

### Najważniejsze

**Raport dla testerów.** *Pomoc → Raport dla testerów…* tworzy jedną paczkę ZIP do wysłania autorowi. Wpisujesz,
co się stało, a program dołącza resztę:
- dane środowiska: wersja programu, macOS, model Maca, radiostacje i porty, urządzenia audio, stan modułów;
- dziennik programu, dziennik CAT i komunikaty Hamlib;
- raporty awarii macOS dotyczące QSO Studio z ostatnich 7 dni;
- zrzut okna programu.

Przed zapisem widać listę plików w paczce. Dziennik łączności nie jest dołączany.

**Dziennik programu na dysku.** Program zapisuje swoje zdarzenia w `~/Library/Logs/QSO Studio/qsostudio.log`:
połączenie i stan radia, PTT, komunikaty audio, nadawanie FT8/RTTY/PSK/SSTV, DX Cluster, błędy pobierania spotów,
rotor, czat ON4KST, klucznik, QO-100, wysyłkę do serwisów i sprawdzanie aktualizacji. **Dziennik CAT** trafia
teraz do `cat.log` (dotąd tylko ostatnie 200 linii w pamięci). Starsze wpisy znikają same – łącznie kilka MB.

**Hasła nigdy w dziennikach.** Hasła, tokeny i klucze są maskowane (`password=••••`), a każde hasło odczytane
z pęku kluczy program dodatkowo wycina z każdego wpisu.

*Pomoc → Pokaż dzienniki programu* otwiera folder dzienników w Finderze.

### Instalacja / aktualizacja
Program sam zaproponuje tę wersję (sprawdza GitHuba raz na dobę; ręcznie: *QSO Studio → Sprawdź aktualizacje…*).
Można też pobrać `QSO-Studio-0.9.30.dmg` z sekcji *Assets* i przeciągnąć **QSO Studio** do *Aplikacji*,
zastępując starą wersję – dziennik i ustawienia zostają. Aplikacja nie jest notaryzowana przez Apple: przy pierwszym
uruchomieniu kliknij ją prawym przyciskiem → **Otwórz** albo wpisz w Terminalu:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Pełna lista zmian: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Dokumentacja: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Zgłoszenia: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
