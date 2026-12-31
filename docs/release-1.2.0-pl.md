## QSO Studio 1.2.0

macOS 13+, Maki z Apple Silicon.

### Najważniejsze

To wydanie zawiera też zmiany przygotowane jako 1.1.1, która nie wyszła osobno.

**Program zamykał się przy uruchamianiu dźwięku** – w 1.1.0 działo się tak po włączeniu radia, po wybraniu AirPods jako wejścia
albo gdy zniknęły głośniki w monitorze, czasem potem przy każdym starcie. Teraz program ponawia próbę, a gdy macOS nadal
odmawia, pokazuje komunikat i działa dalej. To samo zabezpieczenie jest w nadawaniu FT8/FT4, SSTV, RTTY i PSK, przy *Tune* i w
kluczniku głosowym: program wznawia dźwięk albo zwalnia PTT.

**DSP osobno dla każdego radia oraz dla SSB i FM** – redukcja szumu, NB, ANF, APF, korektor i filtr odsłuchu przełączają się
razem z radiem i emisją, także gdy emisję zmienisz na radiu. CW, AM i emisje cyfrowe używają zestawu SSB.

**Nowe filtry odsłuchu** (*Audio*):
- **SNB** odtwarza dźwięk w miejscu trzasku, zamiast go wyciszać.
- **Blokada szumów dla SSB i AM** wycisza odsłuch, dopóki nikt nie mówi.
- **BIN dla CW** rozkłada stacje w słuchawkach od lewej do prawej według tonu.
- **NR4** to nowy poziom redukcji szumu z suwakiem siły.

**FT-710: WIDTH i SHIFT z ekranu** – dwa suwaki pod przyciskami pasm sterują filtrem w radiu i pokazują zmiany zrobione gałkami.
Pomagają, gdy obok nadaje inna stacja.

**JS8 (JS8Call): odbiór testowy** – *Emisje → JS8*. Program dekoduje kilka prędkości naraz, składa wiadomości i pokazuje słyszane
stacje. Nadawania jeszcze nie ma. Napisz w Issues, jak działa u Ciebie na paśmie.

**Nowa wersja sprawdzana 2 razy na dobę** – co 12 godzin przy otwartym programie i jak dotąd przy każdym starcie.

**Poprawka NB** – po chwili zupełnej ciszy z radia NB mógł wyciszyć odsłuch na stałe.

### Po aktualizacji
Dotychczasowe ustawienia audio każdego radia stają się zestawem SSB, a zestaw FM zaczyna wyłączony. Jeśli drugie radio przejęło w
1.1.0 redukcję szumu i korektor pierwszego, popraw je raz w *Audio* – program je zapamięta.

### Instalacja / aktualizacja
Program sam zaproponuje tę wersję (sprawdza GitHuba przy starcie i regularnie później; ręcznie: *QSO Studio → Sprawdź aktualizacje…*).
Można też pobrać `QSO-Studio-1.2.0.dmg` z sekcji *Assets* i przeciągnąć **QSO Studio** do *Aplikacji*,
zastępując starą wersję – dziennik i ustawienia zostają. Aplikacja nie jest notaryzowana przez Apple: przy pierwszym
uruchomieniu kliknij ją prawym przyciskiem → **Otwórz** albo wpisz w Terminalu:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Pełna lista zmian: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Dokumentacja: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Zgłoszenia: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
