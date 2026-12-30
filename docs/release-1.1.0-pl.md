## QSO Studio 1.1.0

macOS 13+, Maki z Apple Silicon.

### Najważniejsze

**Zawieszanie programu** – gdy dźwięk z radia przestał płynąć, okno mogło stanąć na kilkanaście sekund albo na stałe. Teraz
dźwięk uruchamia się w tle, a program działa dalej. Mniejsze jest też zużycie procesora przy włączonym radiu.

**Ustawienia audio dla każdego radia** – program sam nadpisywał urządzenia audio, gdy radio było wyłączone. Teraz pamięta je
osobno dla każdego radia, razem z głośnościami, redukcją szumu i korektorami, a po włączeniu radia same wracają. **Po
aktualizacji sprawdź raz w *Audio* urządzenia każdego radia**, bo poprzednia wersja mogła zapisać niewłaściwe.

**Nadawanie działa od razu** – nie trzeba już zaznaczać „Odblokuj TX” po każdym uruchomieniu. Kto chce zostawić to
zabezpieczenie, włącza je w *Konfiguracja → Program → Nadawanie → Wymagaj odblokowania nadawania*. Opcja jest wyłączona także po
aktualizacji. **Uwaga:** w FT8 dwuklik na stacji od razu włącza nadawanie. Limit czasu nadawania i STOP działają jak dotąd.

**FT8, tryb Hound** – po *Zatrzymaj* program sam już nie nada raportu, gdy Fox odpowie. Napisze o tym, a raport wyśle
*Włącz TX*.

**Strojenie kliknięciem** – po najechaniu na cyfrę częstotliwości pojawiają się strzałki: kliknięcie w górną połowę cyfry
zwiększa ją o 1, w dolną zmniejsza. Kółko myszy działa jak dotąd.

**POTA / SOTA / WWFF** – kliknięcie w znak otwiera stronę stacji na QRZ.com, jak w DX Clusterze i dzienniku.

**CW w Yaesu** – *Sprawdź radio* odczytuje BK-IN także w innych Yaesu niż FT-710, a w FTX-1 również PC KEYING.
*Popraw ustawienia* je ustawia.

**Mikrofon Maca do radia** – przy włączonym *Nadawaj audio z Maca przez USB* jest gotowy (wyciszony) od połączenia z radiem,
więc macOS pokazuje przez ten czas wskaźnik mikrofonu.

### Instalacja / aktualizacja
Program sam zaproponuje tę wersję (sprawdza GitHuba przy starcie i co 24 h; ręcznie: *QSO Studio → Sprawdź aktualizacje…*).
Można też pobrać `QSO-Studio-1.1.0.dmg` z sekcji *Assets* i przeciągnąć **QSO Studio** do *Aplikacji*,
zastępując starą wersję – dziennik i ustawienia zostają. Aplikacja nie jest notaryzowana przez Apple: przy pierwszym
uruchomieniu kliknij ją prawym przyciskiem → **Otwórz** albo wpisz w Terminalu:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Pełna lista zmian: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Dokumentacja: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Zgłoszenia: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
