## QSO Studio 1.0.2

macOS 13+, Maki z Apple Silicon.

### Najważniejsze

**FT8 / FT4: poziom TX osobno dla każdego radia i pasma** – jak w WSJT-X. Każda antena ma na innym paśmie inny
SWR, więc wymaga innego wysterowania. Suwak *Poziom TX* zapamiętuje wartość dla bieżącego radia i pasma (nazwa
pasma jest obok suwaka). Po zmianie pasma albo radia suwak wraca do wartości ustawionej ostatnio dla tego radia
na tym paśmie – dwa radia KF na różnych antenach mają osobne ustawienia. Połączenie bez zapisanej wartości
przejmuje bieżącą.

**Mniej zawieszeń i mniejsze obciążenie procesora.** Zrzuty zawieszeń z wersji 1.0.1 pokazały dwie przyczyny:
- **Odczyt haseł z pęku kluczy macOS** potrafił zatrzymać program na 10–20 sekund – zaraz po starcie (pobieranie
  potwierdzeń) i przy wysyłce QSO po zapisie łączności. Hasła są teraz czytane w tle przy starcie i pamiętane
  w programie. Jeśli macOS zapyta o dostęp do pęku kluczy, kliknij **Zawsze pozwalaj**.
- **Tabela dziennika w oknie głównym** była przeliczana przy każdym odczycie z radia (kilka razy na sekundę) –
  przy kilku tysiącach łączności program zajmował prawie cały rdzeń procesora. Teraz odświeża się tylko po
  zmianie dziennika, filtrów albo sortowania.

**Icom bez tunera (IC-9700, IC-705, IC-905).** Program co kilka sekund pytał radio o tuner, a radio odpowiadało
odmową – setki wpisów „NG (radio odrzuciło komendę 1C)” w Dzienniku CAT. Po pierwszej odmowie program przestaje
pytać o tuner.

### Pozostałe zmiany
- **Strażnik zawieszeń** poprawnie mierzy czas zawieszenia także podczas robienia zrzutu.
- **Radio w tle**, które od razu zamyka połączenie (np. przez `rigctld` przy wyłączonym radiu), jest ponawiane
  coraz rzadziej, do raz na 2 minuty, bez zapełniania Dziennika CAT.
- **Sprawdzanie aktualizacji** przy każdym uruchomieniu programu i co 24 godziny, gdy program jest otwarty
  (dotąd najwyżej raz na dobę i tylko przy starcie).
- **Wiki po angielsku** – cała dokumentacja także po angielsku ([Wiki → English](https://github.com/SP5XTF/QSOStudio/wiki/English)).
- **Raport dla testerów** dołącza zrzuty zawieszeń i raporty macOS o wymuszonym zamknięciu programu.

### Instalacja / aktualizacja
Program sam zaproponuje tę wersję (sprawdza GitHuba przy starcie i co 24 h; ręcznie: *QSO Studio → Sprawdź aktualizacje…*).
Można też pobrać `QSO-Studio-1.0.2.dmg` z sekcji *Assets* i przeciągnąć **QSO Studio** do *Aplikacji*,
zastępując starą wersję – dziennik i ustawienia zostają. Aplikacja nie jest notaryzowana przez Apple: przy pierwszym
uruchomieniu kliknij ją prawym przyciskiem → **Otwórz** albo wpisz w Terminalu:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Pełna lista zmian: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Dokumentacja: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Zgłoszenia: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
