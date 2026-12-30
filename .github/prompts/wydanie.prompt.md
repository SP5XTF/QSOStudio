---
name: wydanie
description: Przygotuj nowe wydanie QSO Studio (numer wersji, CHANGELOG, opisy PL i EN)
agent: agent
argument-hint: numer wersji, np. 1.0.3
---

Przygotuj wydanie QSO Studio ${input:wersja:numer wersji, np. 1.0.3}.

1. Znajdź poprzedni numer w repozytorium. Zmień go w `Sources/QSOStudio/ADIF.swift` (`programVersion`, z niego korzysta
   `build_app.sh`), w plakietce w `README.md` (sam numer, bez „beta”) oraz w przykładach w `.github/workflows/release.yml`
   i `scripts/make_dmg.sh`. Nie zmieniaj starych sekcji CHANGELOG ani starych opisów wydań.
2. W `CHANGELOG.md` zamień nagłówek „Następna wersja” na „numer – data”. Gdy go nie ma, zbierz zmiany od ostatniego
   znacznika.
3. Utwórz `docs/release-<wersja>-pl.md`, `docs/release-<wersja>-en.md` i `docs/release-<wersja>.md` (polski, kreska,
   angielski). Wzoruj się na poprzednim wydaniu. Trzeci plik workflow DMG wstawia jako opis wydania.
4. Uzupełnij funkcje w `README.md` po polsku i angielsku, jeśli doszły nowe.
5. Uruchom `Tests/Linux/run_tests.sh`, a na Macu także `swift build`.
6. Podaj zmiany do wiki: numer na stronach *Home*, *English*, *Instalacja* i *Installation* oraz opisy zmienionych funkcji.

Nie twórz znacznika i nie publikuj wydania. Na końcu wypisz kroki dla autora: commit i push, zielony workflow Build,
`git tag v<wersja>` i push znacznika, a w szkicu wydania odznaczone „Set as a pre-release” i **Publish release**.
Wersja oznaczona jako pre-release nie jest widoczna dla sprawdzania aktualizacji w programie.
