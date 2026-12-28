## QSO Studio 1.0.4

macOS 13+, Maki z Apple Silicon.

### Najważniejsze

**Koniec zawieszania się w FT8** – program potrafił stanąć na stałe, gdy *Karta stacji* z mapą dostawała nową stację,
np. gdy ktoś odpowiedział na Twoje CQ. Działo się to także wtedy, gdy nikt nie dotykał komputera. Poprawiony jest sposób
ustawiania widoku mapy.

**Szeroki filtr odbioru w Yaesu FT-710** – przy otwarciu panelu FT8 i zmianie pasma w tym panelu program ustawia 3000 Hz.
Dotąd po innym programie (np. Maclink) mogło zostać 500–600 Hz i większości stacji FT8 nie było słychać.

**Ścieżka na mapie do stacji bez lokatora** – konto QRZ bez subskrypcji XML nie podaje lokatora, więc mapa nie rysowała
ścieżki, a odległość i azymut liczyły się do środka kraju.
- Teraz program szuka na mapie miejscowości stacji i rysuje do niej ścieżkę z dopiskiem *przybliżone*.
- Gdy zna tylko kraj, ścieżka jest przerywana, a przy odległości jest napisane, że prowadzi do środka kraju.
- Położenia przybliżonego nie zapisuje w dzienniku.

### Pozostałe zmiany
- **Lista FT8:** przy własnych komunikatach (żółte wiersze) jest odległość do wołanej stacji. Dotąd była do środka
  Twojego kraju, dla każdej stacji taka sama.
- **Mapa łączności FT8:** gdy z innej łączności znany jest dokładny lokator stacji w tym samym kwadracie, mapa używa jego
  zamiast środka kwadratu.
- **Podpowiedzi pod mapą**, czego brakuje i gdzie to ustawić. Dokładne lokatory może uzupełnić bezpłatne konto HamQTH.
- **Profil stacji:** przycisk *Usuń konto* przy QRZ.com.
- **Raport dla testerów** zawiera błędy QRZ i HamQTH, bez loginów i haseł.

### Instalacja / aktualizacja
Program sam zaproponuje tę wersję (sprawdza GitHuba przy starcie i co 24 h; ręcznie: *QSO Studio → Sprawdź aktualizacje…*).
Można też pobrać `QSO-Studio-1.0.4.dmg` z sekcji *Assets* i przeciągnąć **QSO Studio** do *Aplikacji*,
zastępując starą wersję – dziennik i ustawienia zostają. Aplikacja nie jest notaryzowana przez Apple: przy pierwszym
uruchomieniu kliknij ją prawym przyciskiem → **Otwórz** albo wpisz w Terminalu:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Pełna lista zmian: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Dokumentacja: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Zgłoszenia: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
