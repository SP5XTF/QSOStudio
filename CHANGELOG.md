# Historia zmian

## 1.2.0 – 2026-12-31

- **Program zamykał się po włączeniu radia albo wybraniu AirPods, a potem przy każdym starcie** (raporty z 31.12, wersja 1.1.0: Paweł SP5DNA z FTX-1 i Tom po wybraniu AirPods) – przy uruchamianiu odsłuchu macOS odrzucał podłączenie do dźwięku z radia, a ten błąd zamykał cały program. Teraz program próbuje do czterech razy w ciągu kilku sekund, za każdym razem od nowa i z formatem dźwięku z innego źródła, bo macOS potrafi podać format poprzedniego urządzenia. Gdy to nie pomoże, pokazuje komunikat, a radio, CAT i dziennik działają dalej. To samo zabezpieczenie ma mikrofon do radia i nagrywanie w kluczniku głosowym.
- **Program zamykał się, gdy w trakcie wznawiania odsłuchu zniknęły głośniki** (raport z 31.12, Mac mini z głośnikami w monitorze) – ten sam rodzaj błędu macOS przy starcie odtwarzania. Teraz odsłuch czeka i wraca przy następnej próbie.
- **Nadawanie: znikające urządzenie audio nie zamyka programu** – FT8/FT4, *Tune*, SSTV, RTTY, PSK i klucznik głosowy wznawiają dźwięk albo zwalniają PTT i pokazują komunikat. Podsłuch CW jest wtedy pomijany.
- **Zmiana formatu dźwięku z radia w trakcie odsłuchu** – odtwarzanie dopasowuje się samo.
- Dziennik programu zapisuje treść błędu macOS i format dźwięku przy każdej nieudanej próbie.
- Testy: 13 nowych (uruchamianie dźwięku i dźwięk do radia).
- **SNB: naprawa trzasków** (prośba z 31.12, wzór: Thetis) – odtwarza dźwięk w miejscu trzasku zamiast go wyciszać, jak robi NB. Na nagranej mowie trzaski głośniejsze od głosu słabły zwykle o 10–25 dB. Zakłócenia dłuższe niż ok. 8 ms zostają.
- **BIN dla CW** – rozkłada stacje w słuchawkach według tonu: niższe z lewej, wyższe z prawej, ton CW w środku. Działa tylko w CW. Gdy radio podaje dźwięk mono, pierwsze włączenie BIN na chwilę przerywa odsłuch.
- **Blokada szumów dla SSB i AM** – wycisza odsłuch, dopóki nikt nie mówi. Rozpoznaje głos, a nie poziom, więc AGC radia jej nie myli; nośna też jej nie otwiera. Ma suwak czułości, a napis *SQL: cisza* na pasku stanu przypomina, że to ona wycisza. W CW, FM i emisjach cyfrowych nie działa.
- **NR4** – nowy poziom redukcji szumu z suwakiem siły (biblioteka libspecbleach, znana z Thetis). Na bardzo słabych stacjach lepszy w pomiarach jest nadal *Głos DX*.
- Nowe filtry zapisują się osobno dla każdego radia oraz dla SSB i FM. Działają tylko na odsłuch, dekodery dostają dźwięk bez zmian.
- **NB nie wycisza odsłuchu na stałe** – po chwili zupełnej ciszy z radia NB brał każdy dźwięk za trzask i odsłuch milczał do wyłączenia NB. Błąd znaleziony przy testach nowych filtrów.
- Testy: 54 nowe (filtry odsłuchu).
- Kompilacja: uproszczone wyrażenie w redukcji szumu, na którym kompilator potrafił przerwać budowanie. Działanie bez zmian.
- **JS8 (JS8Call): odbiór testowy** (prośba z 31.12) – nowa pozycja *JS8* w dziale *Emisje*. Dekoduje naraz prędkości Slow, Normal, Fast i Turbo (Ultra do włączenia), składa wiadomości z kolejnych cykli i pokazuje CQ, heartbeat, polecenia, raporty i zwykły tekst.
- **JS8: słyszane stacje** – znak, siła, częstotliwość, lokator i odległość. Kliknięcie wpisuje stację do dziennika w tym samym panelu (ADIF: MFSK / JS8). Odebrane stacje trafiają też do PSKReporter, jeśli jest włączony.
- **JS8: przyciski pasm** ustawiają częstotliwości JS8Call i tryb DATA-U. Kliknięcie w widmo zostawia na liście tylko wiadomości z jednej częstotliwości.
- Nadawania w JS8 jeszcze nie ma.
- Testy: 806 nowych (JS8).
- **FT-710: WIDTH i SHIFT z ekranu** (prośba z 31.12) – pod przyciskami pasm są dwa suwaki filtra w radiu. Odcinają stację nadającą obok, zanim radio ściszy przez nią całą resztę (filtr odsłuchu w Macu dostaje już gotowy dźwięk). Suwaki pokazują też zmiany zrobione gałkami na radiu, z opóźnieniem do ok. 1 s. *Normalny* przywraca zwykłą szerokość (SSB i DATA 3000 Hz, CW i RTTY 500 Hz) i SHIFT 0. W AM i FM szerokość jest stała, a w trakcie nadawania suwaki są nieczynne.
- **FT8, FT4, JS8 a WIDTH** – program nadal ustawia w DATA-U filtr 3000 Hz, ale nie zmienia szerokości wybranej suwakiem, dopóki nie zmienisz trybu, nie klikniesz *Normalny* albo nie rozłączysz radia. Szerokość w SSB i CW pozostaje bez zmian.
- Testy: 31 nowych (WIDTH i SHIFT).

## 1.1.1 – 2026-12-31

Nie wydana osobno – te zmiany są pierwszy raz w wydaniu 1.2.0.

- **DSP odsłuchu osobno dla każdego radia** (zgłoszenie z 31.12, FT-710 i IC-706) – w 1.1.0 radio, na które przełączono się pierwszy raz, przejmowało redukcję szumu i korektor po poprzednim i zapisywało je jako swoje. Teraz radio bez zapisu zaczyna z wyłączonym DSP.
- **DSP osobno dla SSB i FM** (prośba z 31.12) – każde radio ma dwa zestawy: FM (też FM-N i DATA-FM) i SSB (także CW, AM i emisje cyfrowe). Przełączają się same przy zmianie emisji w programie i na radiu. Zestaw obejmuje redukcję szumu, pasmo głosu, wyrównanie głośności, ANF, NB, APF, korektor odsłuchu i filtr odsłuchu z wycięciami. Zakładka Audio pokazuje, który jest czynny.
- **Po aktualizacji** dotychczasowe ustawienia radia są zestawem SSB, a zestaw FM zaczyna wyłączony. Jeśli drugie radio przejęło w 1.1.0 ustawienia pierwszego, trzeba raz poprawić jego zestaw SSB.
- Wspólne dla emisji są urządzenia, głośności i korektor nadawania (osobno dla radia). Głośniki / słuchawki i mikrofon są wspólne dla wszystkich radiostacji.
- **Nowa wersja sprawdzana 2 razy na dobę** – co 12 godzin zamiast co 24, gdy program jest otwarty, i jak dotąd przy każdym starcie.
- Dziennik programu zapisuje przy zmianie radia i emisji zestaw DSP, redukcję szumu, korektor i filtr, które weszły.
- Testy: 25 nowych.

## 1.1.0 – 2026-12-30

- **Częstotliwość: strojenie kliknięciem** (prośba Pawła SP5DNA) – po najechaniu myszą na cyfrę na pasku radia nad nią i pod nią pojawiają się strzałki. Kliknięcie w górną połowę cyfry zwiększa ją o 1, w dolną zmniejsza. Kółko myszy działa jak dotąd.
- **POTA / SOTA / WWFF: kliknięcie w znak otwiera QRZ.com** – tak samo jak w DX Clusterze i dzienniku; dotąd trzeba było użyć prawego przycisku. Kliknięcie w inne miejsce wiersza nadal stroi radio i wpisuje znak oraz numer do dziennika. Znaki stacji zakończonych i już zrobionych zostają szare.
- **Nadawanie działa od razu** (po rozmowach z testerami) – przełącznik „Odblokuj TX” zniknął z panelu TX i nie trzeba go zaznaczać po każdym uruchomieniu. Kto chce mieć to zabezpieczenie, włącza je w Konfiguracja → *Program* → *Nadawanie* → *Wymagaj odblokowania nadawania*; wtedy działa jak dotąd. Opcja jest domyślnie wyłączona, także po aktualizacji. Limit czasu nadawania, STOP i „Pozwól na PTT” w CAT Share zostają bez zmian.
- **Mikrofon Maca do radia** – przy włączonym *Nadawaj audio z Maca przez USB* mikrofon jest gotowy (wyciszony) od połączenia z radiem. Zmiana tej opcji i wybór mikrofonu działają od razu.
- **Klucznik głosowy** – bez połączonego radia pisze, że trzeba je połączyć, zamiast odtwarzać komunikat.
- **CW: widać, dlaczego nie można nadawać** (zgłoszenie Pawła SP5DNA, FTX-1) – przy włączonym zabezpieczeniu panel CW pisze, co zaznaczyć i gdzie. Dotąd makra i *Nadaj* były szare bez wyjaśnienia.
- **CW: *Sprawdź radio* w Yaesu** – program odczytuje BK-IN także w innych Yaesu niż FT-710 (dotąd pisał, że się nie da), a w FTX-1 również PC KEYING. *Popraw ustawienia* włącza BK-IN, a w FTX-1 ustawia też PC KEYING na wybraną linię.
- **FT8, tryb Hound: *Zatrzymaj* zatrzymuje na dobre** – dotąd, gdy Fox odpowiedział na wcześniejsze wołanie, program sam włączał nadawanie i wysyłał R+raport, także po *Zatrzymaj*. Teraz przy wyłączonym nadawaniu (także przez watchdoga, limit czasu albo po 5 × R+raport bez odpowiedzi) tylko przygotowuje raport i pisze, że Fox odpowiada; wysyła go *Włącz TX*. Gdy nadawanie jest włączone, sekwencja działa jak dotąd.
- **Okno stawało na kilkanaście sekund, raz za razem** (raport z 30.12, Mac mini, wersja 1.0.9) – gdy dźwięk z radia przestawał płynąć, program co kilka sekund próbował uruchomić go od nowa, a przy niedostępnych urządzeniach audio każda próba mogła blokować okno. Teraz po powolnej próbie przerwa jest dziesięć razy dłuższa od niej (najwyżej 5 minut), przy uśpionym Macu prób nie ma, a po wybudzeniu dźwięk jest uruchamiany od razu. Czas powolnych prób trafia do dziennika programu.
- **Program zawieszał się na stałe przy ponownym uruchamianiu odsłuchu** (raport Pawła SP5DNA z 30.12, wersja 1.0.9) – gdy dźwięk z radia przestał płynąć, macOS potrafił nie wrócić z uruchamiania dźwięku, a program czekał na niego razem z całym oknem. Teraz dźwięk (odsłuch i mikrofon do radia) uruchamia się w tle, a okno, CAT i dziennik działają dalej. Gdy macOS nie odpowie przez 30 s, program pisze o tym i próbuje później od nowa; po dwóch takich próbach prosi o ponowne uruchomienie. Urządzenie, które się właśnie odłącza, nie jest już uruchamiane.
- **Mniejsze zużycie procesora przy włączonym radiu** (ten sam raport: ponad 50% przez kilka minut) – ruch wskazówki S-metra przeliczał całe okno główne w każdej klatce. Teraz wskazówkę porusza system graficzny macOS.
- **Ustawienia audio osobno dla każdego radia** (raport z 30.12, dwa radia) – gdy radio było wyłączone albo Mac się budził, program zapisywał przy nim urządzenie zastępcze i wybór przepadał. Teraz wybór zmienia tylko użytkownik, a po włączeniu radia jego urządzenie wraca samo, także gdy dwa urządzenia mają tę samą nazwę. Dopóki jest odłączone, program pisze o tym i nie używa urządzenia drugiego radia.
- **Więcej ustawień przy radiu** – oprócz urządzeń także głośności, kanał z radia, *Nadawaj audio z Maca przez USB*, redukcja szumu, APF i oba korektory. Zapisują się same. Głośniki / słuchawki, mikrofon i filtr odsłuchu są wspólne.
- **Odsłuch wraca na wybrane głośniki** – np. na monitor, który zniknął na czas uśpienia Maca.
- **Dziennik programu: uśpienie Maca to nie zawieszenie** – czas uśpienia był dotąd zapisywany jako wielominutowe zawieszenie programu.
- Testy: 97 nowych.

## 1.0.9 – 2026-12-30

- **SSTV: galeria miniaturek** – wolne miejsce pod odebranym obrazem wypełniają miniaturki zapisanych obrazów, od najnowszego, z datą i godziną UTC. Im większe okno, tym więcej ich widać, a starsze są po przewinięciu. Kliknięcie otwiera obraz, a prawy przycisk myszy ma też *Pokaż w Finderze*. Licznik *Galeria* pokazuje teraz wszystkie zapisane obrazy, a nie najwyżej 30; w samym menu jest 30 najnowszych.
- **SSTV: edycja napisów** – znak i tekst na nadawanym obrazie można przeciągać myszą na podglądzie, a pod podglądem ustawić ich kolor i wielkość. Napis nie wychodzi poza obraz, a za długi jest zmniejszany. Program pamięta układ; *Przywróć układ* wraca do domyślnego.
- **SSTV: odpowiedź z miniaturką** – *Odpowiedz* pod odebranym obrazem (albo *Odpowiedz z tą miniaturką* pod prawym przyciskiem w galerii) dodaje do nadawanego obrazu miniaturkę odebranego, znak korespondenta i raport. Znak i raport przechodzą z dziennika obok. Miniaturkę też można przesuwać i zmieniać jej wielkość. Odpowiedź ma osobny, pamiętany układ, a *Zakończ* przywraca zwykły.
- Angielska nazwa przycisku *Odeślij* to teraz *Send back*, bo *Reply* oznacza odpowiedź z miniaturką.
- **Motyw jasny, ciemny albo jak w systemie** (prośba użytkownika) – Konfiguracja → *Program* → *Motyw*. Zmienia się od razu we wszystkich oknach. Domyślnie zostaje ciemny, więc po aktualizacji główne okno wygląda jak dotąd. Skopy, wodospady i mapy są ciemne w każdym motywie, bo na ciemnym tle lepiej widać słabe sygnały.
- **Jednakowy wygląd okien** – część okien (m.in. Konfiguracja, Radiostacje, osobne okno dziennika, Pomiar SWR) brała motyw z macOS, a reszta była zawsze ciemna. Teraz wszystkie mają motyw wybrany w programie.
- Raport dla testerów podaje wybrany motyw.
- Testy: 139 nowych (57 SSTV, 82 motyw).

## 1.0.8 – 2026-12-29

- **Radio zostawało na nadawaniu** (raport z 29.12, IC-9700, wersja 1.0.7) – po wysłaniu obrazu SSTV program wysłał RX tylko raz, a radio dalej zgłaszało nadawanie. Teraz, dopóki radio po zwolnieniu PTT nadal nadaje, program powtarza RX, a gdy 10 prób nie pomoże, pokazuje ostrzeżenie. Dotyczy każdego nadawania z programu i wszystkich radiostacji, które podają stan nadawania. W Icomach RX wysłane w trakcie odpowiedzi radia jest od razu powtarzane po niej.
- **SSTV, RTTY i PSK w FM** – wskaźnik ALC przy suwaku *Poziom TX* jest ukryty, bo w FM stoi w miejscu niezależnie od poziomu i wyglądał na zepsuty (nagranie z 29.12, IC-9700). Opis pod panelem SSTV nie każe już w FM ustawiać poziomu według ALC, tylko według odbiorcy.

## 1.0.7 – 2026-12-29

### SSTV: nadawanie (zgłoszenie z 29.12, IC-9700, wersja 1.0.6)
- **Poziom TX działa w trakcie nadawania** – dotąd był zapisywany w dźwięku w chwili kliknięcia *NADAJ*, więc przesuwanie suwaka nic nie zmieniało do następnego obrazu. To samo dotyczyło RTTY i PSK.
- **Nośna bez obrazu** – gdy macOS zatrzymał dźwięk do radia w trakcie nadawania, program tego nie zauważał: PTT zostawało włączone, a pasek postępu szedł dalej. Teraz dźwięk jest wznawiany od właściwego miejsca, a gdy się nie da, nadawanie się kończy z komunikatem. Dotyczy też RTTY i PSK.
- **2 m i 70 cm w DATA-FM** – przyciski tych pasm w panelu SSTV ustawiają DATA-FM zamiast DATA-U. Pod przyciskami można wybrać DATA-U. Każdy z tych trybów ma osobną pamięć częstotliwości.
- **Radio poza trybem DATA** (np. zwykłe FM) – panel ostrzega, że dźwięk z programu może nie trafić do nadajnika, i ma przycisk ustawiający właściwy tryb.
- **ALC w FM** – bez czerwonego koloru i z dopiskiem, że w FM ALC nie zależy od poziomu TX.
- Dziennik programu zapisuje przy nadawaniu SSTV tryb, częstotliwość, tryb radia, poziom i wyjście audio, a także każdą przerwę w dźwięku.
- Testy: 31 nowych.

### Skop FT-710: skala inna niż w radiu (zgłoszenie z 29.12)
- **FIX i CURSOR** – skala pod wodospadem miała zawsze 50 kHz, niezależnie od spanu w radiu, więc kliknięcie w sygnał stroiło na inną częstotliwość. Radio dopisuje w tych trybach do numeru spanu znacznik trybu, a program go nie rozpoznawał. Teraz span i początek okna są takie jak na ekranie radia.
- **CURSOR** – okno stoi w miejscu, tak jak w radiu, a czerwona linia VFO przesuwa się po nim. Na pasku skopu widać *CURSOR* zamiast *CENTER*.
- **Sygnały dalej od środka** (wszystkie tryby, także CENTER) – radio wysyła trochę szerszy wycinek, niż pokazuje, i im bliżej brzegu, tym bardziej skala się rozjeżdżała: do ok. 7 kHz przy spanie 200 kHz. Program odcina teraz ten zapas.
- **Nadawanie** w FIX i CURSOR nie przestawia skali na CENTER.
- Po utracie synchronizacji skop wraca także w FIX i CURSOR.
- Testy: 45 nowych.

### FT8: łączone odpowiedzi „HF5KJP RR73; JH1XYB <7Q5MP> -10” (raport z 29.12, wersja 1.0.4)
- **RR73 z pierwszej części kończy QSO** – także bez trybu *Hound*: program wysyła Tx5 (73) i zapisuje łączność. Dotąd sekwencer czytał tylko drugą część i powtarzał Tx3.
- **Właściwy raport w dzienniku** – raport dla drugiej stacji nie zastępuje już raportu, który dostaliśmy (było -20 zamiast -18).
- **Po CQ** taki komunikat z RR73 dla nas nie jest już liczony jako nowe wołanie.
- Testy: 8 nowych.

### Program uruchomiony przy wyłączonym radiu (raport z 29.12, IC-706MKIIG przez sieć)
- **Coraz rzadsze próby** – gdy połączenie od razu się zamykało, program łączył się z aktywnym radiem ponownie bez żadnej przerwy (281 prób w 45 s). Teraz kolejne próby są po 5, 10, 20, 40, 80 i 120 s, tak jak od 1.0.1 dla radia w tle. *Połącz* próbuje od razu i zaczyna odstępy od początku. Port szeregowy, którego nie ma w systemie, jest nadal sprawdzany co 5 s.
- **„Połączono” dopiero po odpowiedzi radia** – dotąd wystarczyło otwarcie portu albo połączenia z rigctld / CAT2RIG. Do pierwszego odczytu częstotliwości albo trybu program działa ręcznie, a na pasku widać „Radio nie odpowiada - następna próba za … s” albo „Brak odpowiedzi radia”. Dotyczy wszystkich sterowników.
- **Dziennik bez powtórzeń** – jeden wpis o braku radia i jeden po jego powrocie.
- Kilka radiostacji: strojenie na pasmo wyłączonego radia ustawia tę częstotliwość ręcznie, a radio dostroi się po włączeniu.
- Testy: 35 nowych.

### Porządki w kodzie (bez zmian w działaniu programu)
- **Pozostałości po FT710Control** – usunięte nieużywane fragmenty: wyświetlacz VFO, suwaki i wykres filtra FT-710, stara mapa propagacji, licznik odświeżeń ekranu (zbierał dane, których nic nie pokazywało) i kod pod panel zdalny, którego w QSO Studio nie ma.
- **Słownik angielski** – usunięte 383 tłumaczenia tekstów, których program już nie wyświetla, i 11 powtórzonych.
- **Opis korektora nadawania** nie wspomina już o mikrofonie panelu zdalnego.

### Budowanie na GitHubie
- **Róża rotora** – najnowszy Xcode odrzucał obliczenie kierunku po kliknięciu w różę („ambiguous use of operator '*'”). Typy są teraz podane wprost, a działanie jest bez zmian.
- **Podsumowanie buildu** liczy każdy błąd raz. Dotąd powtórzenia tego samego błędu zawyżały liczbę (24 zamiast 1).

## 1.0.6 – 2026-12-29

### Hasła w pęku kluczy
- **Jeden wpis zamiast kilkunastu** – program nie ma certyfikatu Apple, więc po każdej aktualizacji macOS pytał o zgodę osobno dla każdego hasła. Teraz wszystkie hasła są w jednym wpisie *QSO Studio - hasła* i pytanie dotyczy tylko jego. Pierwsze uruchomienie tej wersji zapyta jeszcze raz o wszystkie stare wpisy, żeby je przenieść; wybierz *Zawsze pozwalaj*.
- **Hasła nie giną** – stary wpis znika dopiero po sprawdzeniu, że jego hasło jest w nowym. Po odmowie, błędzie odczytu albo przerwaniu wszystko zostaje na miejscu, a program dokończy przenoszenie przy następnym uruchomieniu.
- **Pytanie nie zatrzymuje programu** – także wysyłka QSO, klaster, ON4KST, QRZ i HamQTH czekają na hasło w tle. Dotąd odczyt w tle był tylko przy starcie.
- **Usunięte hasło nie wraca** ze starego wpisu MacLoggera albo FT710Control.
- Starsza wersja programu nie zna wspólnego wpisu: po powrocie do niej hasła trzeba wpisać ponownie.
- Testy: 80 nowych (przenoszenie, odmowy, przerwanie po każdym kroku, błędy zapisu, wiele wątków).

## 1.0.5 – 2026-12-28

### Zawieszanie się programu przy dużym dzienniku (zrzuty testera z 28.12, wersja 1.0.4)
- **Tabela dziennika** – znak wpisany w formularzu, także przez FT8, zawęża dziennik do łączności z tą stacją. Po wyczyszczeniu znaku (np. po automatycznym zapisie QSO) wraca cały dziennik, a tabela dodawała wtedy tysiące wierszy naraz i dla każdego tworzyła widoki, żeby zmierzyć wysokość. Okno stało, a pamięć rosła do 1,5 GB. Teraz przy ponad 50 nowych wierszach tabela jest budowana od nowa i tworzy tylko widoczne wiersze. Dotyczy to też zmiany filtrów i importu. Skutek uboczny: lista wraca wtedy na początek, a szerokości kolumn zmienione myszą – do domyślnych.
- **Dziennik domyślnie z ostatnich 30 dni** zamiast *Cały okres*, po każdym starcie programu. Szukanie znaku, także wpisanego w formularzu, nadal obejmuje cały dziennik, chyba że okres wybrano ręcznie. Gdy z ostatnich 30 dni nic nie ma, widać wszystko; po imporcie okres zmienia się na *Cały okres*.
- To inna przyczyna niż zawieszanie mapy naprawione w 1.0.4.
- Testy: 15 nowych (kiedy budować tabelę od nowa, domyślny okres).

### Mapa „Jak mnie słychać”
- **Stacje migały** – przy wielu odbiorcach z tego samego cyklu FT8 (ten sam czas raportu) ich kolejność na liście zmieniała się losowo przy każdym odświeżeniu okna. Program uznawał to za nowe dane, usuwał wszystkie stacje z mapy i rysował je od nowa, nawet kilka razy na sekundę. Kolejność jest teraz stała.
- **Podmiana tylko zmian** – gdy przybywa stacja, znika z wybranego okresu albo ma nowy raport, zmienia się tylko ona. Dotąd przy każdej takiej zmianie znikała na chwilę cała zawartość mapy.
- Testy: 20 nowych.

## 1.0.4 – 2026-12-28

### Zawieszanie się programu w FT8 (raporty testera z 28.12)
- **Mapa na karcie stacji** – program zawieszał się na stałe w chwili, gdy karta dostawała nową stację, np. gdy ktoś odpowiedział na CQ, także bez nikogo przy komputerze. Zrzuty stosów z obu zawieszeń wskazały ustawianie widoku mapy w trakcie odświeżania okna: MapKit wymuszał ponowne ułożenie tego samego okna i odświeżanie nie miało końca. Widok mapy jest teraz ustawiany dopiero po odświeżeniu; gdy w tym czasie zmieni się stacja, liczy się najnowsza.

### FT8 / FT4
- **Szeroki filtr odbioru w FT-710** – przy otwarciu panelu FT8 (gdy program ustawia wtedy radio), zmianie pasma w panelu i *Ustaw radio: DATA-U* program ustawia szerokość 3000 Hz. Dotąd jej nie ruszał, więc po innym programie (np. Maclink) zostawało ok. 500–600 Hz i większość pasma FT8 była niesłyszalna. Pozostałe radia bez zmian.
- **Odległość przy własnych komunikatach** – żółte wiersze (nasze nadawanie) pokazywały odległość od nas do środka naszego kraju, dla każdej stacji taką samą. Teraz jest to odległość do wołanej stacji, a przy własnym CQ pole jest puste.

### Mapa i dane stacji
- **Ścieżka do stacji bez lokatora** – konto QRZ bez subskrypcji XML nie podaje lokatora ani współrzędnych. Mapa nie rysowała wtedy ścieżki, a dystans i azymut liczyły się do środka kraju, więc każda polska stacja miała te same wartości. Teraz program szuka na mapach Apple miejscowości z QRZ/HamQTH i rysuje do niej ścieżkę z dopiskiem *przybliżone*.
- **Do środka kraju** – gdy nie ma też miejscowości, ścieżka jest przerywana, a przy odległości jest napisane, że prowadzi tylko do środka kraju. Położenia przybliżonego program nie zapisuje w dzienniku.
- **Ta sama stacja w dwóch miejscach** – FT8 przekazuje lokator 4-znakowy, więc po kliknięciu takiej łączności mapa pokazywała środek dużego kwadratu. Gdy w innej łączności z tym znakiem jest dokładny lokator z tego samego kwadratu, mapa używa dokładnego. Zapis w dzienniku się nie zmienia.
- **Podpowiedzi pod mapą** – czego brakuje i gdzie to ustawić (konto HamQTH, login i hasło zamiast klucza API). W Profilu stacji jest przycisk *Usuń konto* przy QRZ.com.
- **Dziennik programu** – logowanie i błędy QRZ/HamQTH trafiają do raportu dla testerów, bez loginów i haseł.
- Testy: 31 nowych (odległość na listach FT8, uściślanie lokatora, wybór położenia, zmiana znaku w trakcie szukania).

## 1.0.3 – 2026-12-27

### FT8 / FT4
- **Filtr krajów** (prośba SP5BOM; wzorem *Filters → Territory* w WSJT-X) – przycisk *Filtr krajów…* nad listą dekodów i dział FT8/FT4 w Konfiguracji. Kraje wybiera się z listy (szukanie po nazwie polskiej, angielskiej albo prefiksie), a znaki wpisuje jako początek znaku (`EU1`), zakres (`UA-UI`, `R0-R9`) albo pojedynczy znak (`=R1ABC`).
- **Auto-sekwencja pomija te stacje** przy wyborze wołającego po Twoim CQ i przy *Po QSO odpowiadaj następnemu wołającemu*. Program nie nadaje do nich także po dwukliku, po wywołaniu z GridTracker i po ręcznym wpisaniu znaku; wyjaśnia to pod panelem nadawania.
- Na listach dekodów stacje z filtra są ukryte albo przygaszone (do wyboru). Można je też pominąć w alertach FT8, DX Cluster i POTA (domyślnie włączone).
- Testy: 33 nowych (reguły filtra i prawdziwy sekwencer FT8).

### Zawody
- **Kalendarz zawodów** (prośba SP5XTF) – w zakładce *Zawody* przełącznik *Log zawodów / Kalendarz*. Lista trwających i nadchodzących zawodów: czas UTC i lokalny, odliczanie, link do regulaminu i *Rozpocznij log…*. Filtry: okres, emisja, krajowe, cotygodniowe mini-zawody, tylko z punktacją. Terminy program liczy sam z reguł regulaminów, więc kalendarz działa bez internetu i na kolejne lata. Krajowe zawody jednorazowe są wpisane do końca marca 2027 (wg kalendarza SP9CXN).
- **Eksport do Kalendarza…** – widoczne zawody w pliku .ics z przypomnieniem godzinę wcześniej.
- **14 nowych zawodów z punktacją i Cabrillo**: CQ WW RTTY, CQ WPX RTTY, CQ WW 160 m, ARRL RTTY Roundup, SP DX RTTY, OK/OM DX, LZ DX, SAC, PACC, HA DX, PGA-TEST, Russian DX Contest, CQ-M i RAEM (punkty z różnicy współrzędnych).
- **CQ WW i CQ WPX na RTTY** – dotąd liczone regułami CW/SSB, co dawało zły wynik. Teraz RTTY to osobne pozycje z własnymi regułami.
- **Pasmo spoza zawodów** (np. 30 m w CQ WW) daje 0 punktów i nie daje mnożnika; program ostrzega o tym przy wpisywaniu. Nie dotyczy *zawodów ogólnych*.
- Testy: 277 nowych (terminy 2026 i 2027 porównane z opublikowanymi kalendarzami, punktacja, Cabrillo).

### Bandmapa
- **Układ poziomy** – w szerokim, niskim panelu na dole okna głównego skala biegnie teraz wzdłuż panelu, a spoty stoją pod nią w kolumnach przy swoich częstotliwościach. Dotąd skala była zawsze pionowa: spoty tłoczyły się po lewej, a reszta panelu była pusta. *Układ*: *Automatyczny* (domyślnie: w wysokim oknie zostaje pionowy), *Poziomy* albo *Pionowy*.
- **Za dużo spotów na raz** – gdy nie mieszczą się w panelu, zostają najnowsze, a w rogu jest liczba pominiętych (np. *+12*). Dotąd nadmiar wychodził poza górną krawędź bez żadnej informacji.
- **Przewijanie** – w układzie poziomym kółko w górę przesuwa widok w stronę wyższych częstotliwości; na gładziku działa też przesuwanie w bok. Przewijanie nie „gubi się” już na krańcu pasma.
- Testy: 19 nowych (rozmieszczenie spotów, w tym 3000 losowych układów).

## 1.0.2 – 2026-12-22

### FT8 / FT4
- **Poziom TX osobno dla każdego radia i pasma** (jak w WSJT-X; prośba SP5XTF) – inna antena i inny SWR na każdym paśmie wymagają innego wysterowania, a dwa radia KF na różnych antenach mają na tym samym paśmie osobne wartości. Suwak *Poziom TX* zapamiętuje wartość dla bieżącego radia i pasma (nazwa pasma obok suwaka), a po zmianie pasma albo radia wraca do wartości ustawionej ostatnio dla tego radia na tym paśmie. Połączenie bez zapisanej wartości przejmuje bieżącą.

### Zawieszenia i obciążenie procesora (raport SP5XTF z 22.12, 7825 QSO)
- **Pęk kluczy na wątku głównym** – zrzuty zawieszeń pokazały, że program stał 11–20 s w odczycie hasła z pęku kluczy macOS (pobieranie potwierdzeń Club Log / QRZ zaraz po starcie, wysyłka QSO po zapisie łączności). Hasła są teraz pamiętane w programie (każde czytane z pęku najwyżej raz na uruchomienie), a przy starcie program wczytuje je w tle. Odczyt dłuższy niż 1 s trafia do dziennika programu.
- **Dziennik w oknie głównym przeliczany przy każdym odczycie radia** – okno główne odświeża się kilka razy na sekundę (stan CAT), a razem z nim cała tabela dziennika: filtrowanie i sortowanie wszystkich łączności do 5 razy na jedno odświeżenie. Raporty macOS o nadmiernym użyciu procesora (85–99% przez półtorej minuty, 10 raportów od 16.12) wskazują na tabelę. Teraz dziennik odświeża się tylko po zmianie dziennika, filtrów albo sortowania, a przefiltrowana lista i lista pasm są liczone raz na zmianę.
- **Strażnik zawieszeń** – zrzut stosów (`sample`) nie wstrzymuje już strażnika; czas zawieszenia jest mierzony poprawnie także podczas zrzutu.

### Dokumentacja
- **Wiki po angielsku** – wszystkie 17 stron przetłumaczone (strona startowa *English*, menu boczne w dwóch częściach, przełącznik języka na stronie głównej). Nazwy menu i przycisków jak w angielskiej wersji programu. Przy okazji uzupełnione strony polskie (menu paska bocznego, pęk kluczy, zawieszenia, Icom bez tunera, poziom TX dla radia i pasma).

### Aktualizacje
- **Sprawdzanie przy każdym uruchomieniu** i potem co 24 h, gdy program jest otwarty. Dotąd najwyżej raz na dobę i tylko przy starcie – przy programie otwartym kilka dni nowa wersja nie była zauważana, a po ponownym uruchomieniu w ciągu doby nie była sprawdzana.

### Icom bez tunera (raport SP5BOM, IC-9700)
- **IC-9700, IC-705, IC-905** – program co kilka sekund pytał o stan tunera (CI-V `1C 01`), a radio bez wbudowanego tunera odpowiadało NG: setki wpisów „NG (radio odrzuciło komendę 1C)” w Dzienniku CAT (700 w jednej sesji). Po pierwszym NG program przestaje pytać o tuner i zapisuje jedną informację.

## 1.0.1 – 2026-12-22

### Zawieszanie się programu (zgłoszenie SP5XTF, FT8)
- **Strażnik zawieszeń** – osobny wątek co pół sekundy sprawdza, czy interfejs odpowiada. Po 5 s bez odpowiedzi wpisuje do `qsostudio.log` „[Zawieszenie] wątek główny nie odpowiada” i zapisuje zrzut stosów wszystkich wątków (`/usr/bin/sample`, 3 s) do `zawieszenie-<czas>.txt` w folderze dzienników (do 3 zrzutów na uruchomienie, 5 ostatnich plików). Po odwieszeniu – wpis z czasem trwania. Zrzuty trafiają do *Raportu dla testerów* i pokazują dokładnie, w której funkcji program stoi.
- **Raport dla testerów** – dołącza też raporty zawieszeń macOS (wymuszone zakończenie: `.hang` / `.spin`) z `/Library/Logs/DiagnosticReports`.
- **Ślady w dzienniku programu** – kliknięcie stacji w FT8 (znak, częstotliwość) i zapis QSO (znak, liczba łączności w dzienniku), żeby było widać, co poprzedziło zawieszenie.
- **Radio w tle, które od razu zamyka połączenie** (np. IC-706MKIIG przez rigctld / CAT2RIG przy wyłączonym radiu) – dotąd próba co 5 s i dwa wpisy w dzienniku CAT za każdym razem (setki na godzinę). Teraz kolejne próby co 5, 10, 20, 40, 80, 120 s, w dzienniku tylko pierwszy błąd i jedna informacja; po pierwszym odczycie z radia albo po *Połącz* – znów normalnie.
- Testy: 9 nowych (wykrycie zawieszenia, jeden wpis na zawieszenie, wpis po odwieszeniu, odstępy prób).

## 0.9.30 – 2026-12-19

### Dla testerów
- **Raport dla testerów** – *Pomoc → Raport dla testerów…*: jedna paczka ZIP z opisem problemu („Co się stało?”), danymi środowiska (wersja, macOS, model Maca, radiostacje i porty, urządzenia audio, stan modułów), dziennikiem programu, dziennikiem CAT, komunikatami Hamlib, raportami awarii macOS z ostatnich 7 dni i zrzutem okna. Podgląd zawartości przed zapisem; dziennik łączności nie jest dołączany.
- **Dziennik programu na dysku** – `~/Library/Logs/QSO Studio/qsostudio.log` (do 3 plików po 2 MB): połączenie i stan radia, PTT, komunikaty audio, nadawanie FT8/RTTY/PSK/SSTV, DX Cluster, błędy pobierania spotów, rotor, czat ON4KST, klucznik, QO-100, wysyłka do serwisów, sprawdzanie aktualizacji, start i zamknięcie programu.
- **Dziennik CAT na dysku** – `cat.log` (do 2 plików po 3 MB); dotąd tylko ostatnie 200 linii w pamięci.
- **Hasła nigdy w dziennikach** – hasła, tokeny i klucze są maskowane (`password=••••`), a każde hasło odczytane z pęku kluczy jest dodatkowo zapamiętywane i usuwane z każdego wpisu.
- *Pomoc → Pokaż dzienniki programu* otwiera folder dzienników w Finderze.
- Testy: 19 nowych (maskowanie, rotacja plików, zapis z 8 wątków naraz).

## 0.9.29 – 2026-12-17

### Testy i poprawki z testów
- **POTA / SOTA / WWFF: błąd kompilacji** – tabela spotów miała 11 kolumn (SwiftUI przyjmuje najwyżej 10); program (POTA/SOTA/WWFF) jest teraz kolorowym oznaczeniem w kolumnie *Numer*. Nowy test `check_tables.py` wyłapuje takie tabele bez Maca.
- **Build przy każdej zmianie (GitHub Actions)** – `.github/workflows/build.yml`: `swift build` na macOS 15 z najnowszym Xcode (lista błędów i ostrzeżeń w podsumowaniu, log jako artefakt) i testy logiki na Linuksie.
- **Testy logiki na Linuksie** – `Tests/Linux/run_tests.sh` (Swift 5.10): składnia wszystkich plików i 123 testy – prognoza propagacji, spoty SOTA/WWFF, QO-100 i WB DATV, rotor z prawdziwym `rotctld` i `libhamlib`, cała sesja czatu ON4KST z podstawionym serwerem, grupowanie kart QSL.
- **ON4KST: logowanie** – serwer wysyła monity „Login:”, „Password:” jako pełne linie z CRLF; klient rozpoznawał je tylko bez końca linii i zatrzymywał się na logowaniu. W Swifcie „\r\n” to jeden znak, więc monit „Your choice :” też nie był wykrywany. Poprawione; monity rozpoznawane tylko podczas logowania (wiadomość kończąca się „Password:” nic nie psuje).
- **Rotor: Hamlib** – moduły rotorów ładowały się przed ustawieniem logu Hamlib (lista modeli trafiała na stderr) – teraz po.
- **QO-100 WB: WinterHill** – domyślny port 9921 (MiniTioune 6789) po zmianie programu, jak w QO-100 WB Quick Tune.
- Zadania na wątku głównym w czacie, rotorze, QO-100 WB i kluczniku przechwytują `self` poprawnie dla Swift 6 (mniej ostrzeżeń).

### Nowe funkcje
- **Prognoza propagacji do stacji** – Propagacja → *Prognoza do stacji*: siatka 24 h × pasma 80–6 m z niezawodnością łączności (kolor i %), MUF trasy w każdej godzinie, „teraz najlepiej” z siłą sygnału w S. Stacja z formularza dziennika albo wpisany znak / lokator; krótka i długa droga, dziś / jutro, emisja SSB / CW / FT8, moc, zysk anteny, poziom szumu; SFI z danych słonecznych. Model uproszczony (MUF z F2/E, tłumienie D, szum ITU-R P.372) – orientacyjny; link do VOACAP Online.
- **Spoty SOTA i WWFF** – zakładka *POTA / SOTA / WWFF*: obok parków POTA spoty szczytów SOTA (SOTAwatch, api2.sota.org.uk) i obszarów WWFF (Spotline, spots.wwff.co) z ostatniej godziny; przełączniki źródeł, filtr *Źródło*, oznaczenie programu przy numerze, „nowy” numer liczony z dziennika (POTA_REF, SOTA_REF, WWFF_REF / SIG_INFO). Kliknięcie stroi radio i zapisuje w łączności SOTA_REF albo SIG=WWFF + WWFF_REF. Spoty SOTA/WWFF także na bandmapie i w alertach.
- **Rotor anteny** – Konfiguracja → Rotor: Hamlib rotctld przez sieć albo rotor podłączony do Maca przez wbudowany Hamlib (GS-232A/B, SPID Rot2Prog/MD-01, EasyComm, DCU-1, RT-21, ERC, RC2800…), poprawka kierunku, zakres 360°/450°. Przyciski SP/LP przy azymucie w formularzu i karcie stacji, panel *Rotor* z różą kierunków (kliknięcie obraca), stop i parkowanie.
- **Druk QSL i etykiet** – panel *Druk QSL*: kolejka (QSL_SENT=R/Q z menu dziennika „Do kolejki QSL (papier)” albo niewysłane od daty), etykiety Avery (L7160, L7159, L7161, L7163, L7165, 5160), rolka Brother DK-11208, karty 14 × 9 cm (z obrazem w tle), kilka QSO na kartę, start od wybranej etykiety, PSE/TNX QSL, podgląd PDF, druk i zapis PDF; *Oznacz jako wysłane* – QSL_SENT=Y, QSLSDATE, QSL_SENT_VIA.
- **Klucznik głosowy (DVK)** – panel *Klucznik głosowy*: 6 pamięci nagrywanych mikrofonem Maca, nadawanie z PTT przez CAT (⌥1…⌥6), powtarzanie CQ z przerwą, Stop/Esc, poziom TX w dB z ALC, podsłuch w Macu.
- **Czat ON4KST** – panel w grupie *Spoty*: pokoje 50/70, 144/432 MHz, mikrofale, EME…; logowanie (hasło w pęku kluczy), lokator z profilu (/set qra), wiadomości z moim znakiem wyróżnione z dźwiękiem i powiadomieniem, lista stacji z odległością i azymutem, wiadomości prywatne (/cq), znak do dziennika, obrót anteny na stację.

### Emisje
- **Poziom TX i ALC w RTTY, PSK i SSTV** – suwak *Poziom TX* w dB (0 … -20 dB, kółko myszy co 0,5 dB, jak w FT8) i wskaźnik ALC radia obok. Dotychczasowe ustawienia poziomu (w procentach) zostają.
- **CW: moc i ALC** – w panelu nadawania suwak mocy nadajnika (W, przez CAT) i wskaźnik ALC; CW kluczuje radio, więc poziom dźwięku z Maca nie ma tam znaczenia.

### Jak mnie słychać
- **Czytelniejsze tabliczki ze znakami**: biały znak na ciemnej tabliczce z paskiem w kolorze kropki (SNR albo pasmo) i raportem dB w tym kolorze. Tabliczki nie nachodzą już na siebie: przy nakładaniu zostaje ta z silniejszym sygnałem, a po przybliżeniu mapy pojawiają się kolejne. Kropki odbiorców są widoczne zawsze.

### QO-100
- **Transponder WB (DATV)** – nowa zakładka *WB – szerokopasmowy* w panelu QO-100: widmo 10490,5–10499,5 MHz na żywo z monitora BATC / AMSAT-UK w Goonhilly, plan kanałów DATV (beacon, kanały szerokie, wąskie i bardzo wąskie wg BATC V3), wykryte sygnały z częstotliwością i prędkością symbolową (jak w QO-100 WB Quick Tune M0DTS). Kliknięcie sygnału albo kanału wybiera go: pokazuje nadawanie 2,4 GHz i częstotliwość za LNB, a gdy włączone – stroi MiniTioune albo WinterHill poleceniem UDP (LO z panelu konwerterów). Łączności DATV zapisywane jako MODE=ATV z FREQ/FREQ_RX wybranego sygnału.
- **Spoty QO-100 z DX Cluster** (wszystkie połączone węzły): znaki nad planem pasma NB i lista z ostatniej godziny (UTC, znak, downlink, komentarz, zgłaszający). Rozpoznawane spoty na downlinku 10489,x MHz, uplinku 2400,x MHz (przeliczane na downlink) i za LNB 9750 MHz (739,x MHz, gdy komentarz wspomina QO-100). Kliknięcie znaku albo dwuklik w spot stroi QO-100 i wpisuje znak do dziennika i karty stacji; *Pobierz ostatnie* prosi węzeł o spoty z pasm 3 cm i 13 cm.

## 0.9.28 – 2026-12-15

### QO-100
- Nowy panel **QO-100** (Narzędzia): transponder NB Es'hail-2 z częstotliwością w satelicie jako główną – plan pasma AMSAT-DL (kliknięcie stroi), szybkie przyciski (beacony, FT8, częstotliwość ratunkowa), strojenie kółkiem i przyciskami.
- **Konwertery**: LO odbioru (LNB) i nadawania (upkonwerter) z typowymi wartościami, poprawki w Hz i **kalibracja dryfu LNB na beaconie** (CW albo PSK) jednym kliknięciem.
- **Sterowanie radiem przez CAT**: split, tryb satelitarny MAIN/SUB, dwa radia albo sam odbiór; emisja USB / CW / DATA-U; gałka radia przestraja QO-100, a nadawanie idzie za odbiorem.
- **WebSDR BATC (Goonhilly)** w panelu, strojony razem z QO-100, oraz **dźwięk WebSDR do dekoderów** (FT8, CW, RTTY, PSK, SSTV) przez urządzenie pętli BlackHole – z odsłuchem na dotychczasowych głośnikach.
- WebSDR uruchamiany przyciskiem **Słuchaj WebSDR** i zatrzymywany **Wyłącz WebSDR**; gra dalej po przejściu do innego panelu (np. SSTV dekoduje obrazki z QO-100, FT8) – wcześniej trzeba było szukać przełącznika, żeby go wyłączyć.
- **Dziennik**: łączności z formularza, FT8, RTTY, PSK i SSTV jako QO-100 – PROP_MODE=SAT, SAT_NAME=QO-100, SAT_MODE=S/X, FREQ (13 cm) i FREQ_RX (3 cm); także bez podłączonego radia. FT8 i emisje cyfrowe zapisują teraz również pola satelitarne z panelu Satelity.

### Drobne
- **Skop RF**: tabliczki spotów znów stroją radio – uchwyt podziału widmo / waterfall leżał nad nimi i przejmował kliknięcia (tabliczka pokazywała podpowiedź uchwytu).
- **Edycja łączności**: RST w jednym wierszu – „RST nad. / RST odb.  +30 / +25”.
- **Przemienniki**: dwuklik na pinezce na mapie ustawia przemiennik w radiu – jak dwuklik na liście (FM – do pracy, inne – nasłuch).
- **CW → Sprawdź radio** w Iconach: BK-IN odczytywany z radia (CI-V 16 47) – zielony ✓ przy semi / full BK-IN, problem przy wyłączonym; *Popraw ustawienia* włącza semi BK-IN.
- **Satelity**: na obu mapach drugi, przerywany okrąg – obszar, z którego satelita jest co najmniej **10° nad horyzontem** (praktyczny zasięg łączności); zewnętrzny okrąg to jak dotąd horyzont 0°.
- **FTX-1 przez wbudowany Hamlib** (model 1840, wsparcie Hamlib 4.7 w wersji alfa) – gdy profil używa Hamlib zamiast wbudowanego sterownika.

### Radio
- **Yaesu FTX-1** jako jeden model (zamiast osobnych Field i Optima): program sam rozpoznaje wzmacniacz SPA-1 po odpowiedzi radia na komendę mocy (`PC1…` – sama głowica, do 10 W; `PC2…` – SPA-1, do 100 W ze skrzynką antenową) i pisze to w Dzienniku CAT. Bez SPA-1 przyciski tunera i *Strój* nie wysyłają komend, tylko wyjaśniają, że tuner jest we wzmacniaczu. Profile utworzone w 0.9.27 działają dalej.

### Tryb DATA i FT8
- **Zmiana pasma z trybem** (przyciski pasm FT8, spoty, POTA): najpierw częstotliwość, potem tryb i jeszcze raz tryb po chwili – radio po przejściu na inne pasmo brało tryb z pamięci pasma (USB zamiast USB-D, m.in. FTX-1). Tryb jest wysyłany także wtedy, gdy program uważał, że radio już jest w DATA.
- Program **nie zapamiętuje już „radio bez DATA”** po nieudanej próbie (stare wpisy skasowane) – jedna chwilowa porażka przełączała potem na stałe FT8 i przyciski pasm w USB. Radia bez DATA rozpoznaje profil (opcja *Tryby DATA*).
- Radia bez trybu DATA (IC-706 / MKII / MKIIG, IC-718, IC-746PRO, IC-910H, FT-817/818/857/897, FT-450, TS-480 i inne) rozpoznawane także po **nazwie modelu** – niezależnie od adresu CI-V i sterownika (Hamlib / rigctld). Wcześniej po wyłączeniu zapamiętywania IC-706MKIIG z innym adresem albo przez Hamlib dostawał DATA-U i FT8 pokazywał „Radio w trybie USB – Ustaw radio: DATA-U”.
- Icom: po zmianie trybu program po 1,5 s sprawdza odczyt z radia i, gdy DATA się nie włączyło, ponawia starym sposobem (06 + 1A 06) – część IC-7300 przyjmuje komendę 26, ale jej nie wykonuje. Dziennik CAT opisuje, co się stało.
- Panel FT8: nowa opcja **Ustaw radio** (domyślnie włączona) – po otwarciu panelu radio przechodzi na częstotliwość FT8/FT4 bieżącego pasma i w DATA-U. Wcześniej dekodów nie było, dopóki nie kliknęło się FT4 i z powrotem FT8.
- Wybór stacji w FT8 od razu pokazuje ją w **Karcie stacji** (dane, zdjęcie, mapa) – wcześniej zostawała poprzednio oglądana stacja z dziennika.

### Okno główne
- Pasek kart w oknie głównym chowany pewniej (także gdy macOS odtwarza go chwilę po starcie albo okno trafiło do grupy z panelami).
- Okno główne nie ma już paska kart („QSO Studio  +”) – był zbędny i zabierał miejsce. Karty dalej działają w oknach paneli.
- Po uruchomieniu górna część okna (pasek radia z częstotliwością) nie jest już przesunięta do góry – wcześniej trzeba było przewinąć myszą.

### Aktualizacje
- **Sprawdzanie aktualizacji**: po starcie (najwyżej raz na dobę) program sprawdza najnowsze opublikowane wydanie na GitHubie i pokazuje okno *Dostępna nowa wersja* z przyciskami *Pobierz DMG*, *Co nowego*, *Później* i *Pomiń tę wersję*. Ręcznie: *QSO Studio → Sprawdź aktualizacje…*; wyłączenie: *Sprawdzaj aktualizacje automatycznie* w tym samym menu. Szkice i wersje testowe są pomijane.

## 0.9.27 – 2026-12-14

### Radio
- **Yaesu FTX-1** w katalogu radiostacji: *FTX-1 Field (10 W)* i *FTX-1 Optima (SPA-1, 100 W)* – CAT jak FTDX101 (port CAT-1 / Enhanced COM, 38400 bps, firmware MAIN 1.08+), MAIN/SUB, mierniki RM4–6, moc komendą `PC1nnn` / `PC2nnn` (głowica / SPA-1), tryb VFO B przy satelitach `MD1`.

### DX Cluster i bandmapa
- DX Cluster: **jedno kliknięcie spotu stroi radio** (jak w POTA) – przełącznik *Kliknięcie stroi radio* (domyślnie włączony; wyłączony – kliknięcie wpisuje znak, stroi dwuklik albo strzałki).
- Bandmapa: wybór **części pasma** – *Całe pasmo / CW / Cyfrowe / Fonia*; wybrany odcinek planu pasma zajmuje całą wysokość (spoty CW nie są ściśnięte). Pasek ustawień zawija się w wąskim panelu.

### Dziennik
- Statystyki: filtr **emisji** – fonia, CW, wszystkie cyfrowe albo FT8 / FT4 / RTTY / inne cyfrowe.

### Audio
- Gdy z wejścia radia płynie sama cisza (cyfrowe zera) przez 4 s, panel Audio podpowiada przyczyny: zgoda na mikrofon dla QSO Studio, poziom wyjścia USB w menu radia, kanał z radia. Komunikat o braku zgody wskazuje QSO Studio (wcześniej „Terminal lub Xcode”).
- **Korektory (EQ odsłuchu i TX)** odświeżone: wartości dB i częstotliwości zawsze w jednej linii (wcześniej łamały się pionowo „+ / 0 / . / 0”), suwaki, gałki i wykres w kolorach systemu – czytelne w jasnym wyglądzie (wcześniej niewidoczna ścieżka i szary prostokąt), wykres z siatką ±6 dB i wypełnieniem, zmienione pasma wyróżnione kolorem. Gdy okno jest za wąskie, korektory układają się jeden pod drugim zamiast się ściskać.

## 0.9.26 – 2026-12-11

### Wydanie
- Pierwsze publiczne wydanie na GitHubie: opis wydania `docs/release-0.9.26.md` (PL + EN), workflow nadaje wydaniu nazwę i opis z tego pliku, DMG z sumą `.sha256` (sama nazwa pliku – `shasum -c` działa w Pobranych). Adres repozytorium `SP5XTF/QSOStudio` w README i wiki; README i wiki *Instalacja* z opisem pobrania DMG.

### O programie
- Menu *QSO Studio → O programie QSO Studio*: autor – **Tomasz SP5XTF**; podziękowania za wsparcie, testy i pomysły w rozwoju aplikacji – **Tomasz SP5BOM**. To samo w README i na stronie głównej wiki.

### Jak mnie słychać
- Mapa *Satelita*: domyślnie **tylko duże miasta** (stolice i największe miasta świata, duże miasta Polski) w delikatnym kolorze jak w Mapach Apple (#DAE4ED) zamiast gęstych nazw wszystkich miejscowości; przy oddaleniu nachodzące nazwy same się chowają. Przełącznik *Tylko duże miasta* (wyłączony – nazwy MapKit jak dotąd).
- Panel boczny z marginesami i szerszy (340 pt) – przełącznik okresów z liczbami odbiorców mieści się w całości, treść nie wchodzi na mapę ani poza prawą krawędź.
- Panel boczny nie „skacze” po zaznaczeniu PSKReporter / RBN: jest przyklejony do góry, a lista odbiorców zajmuje tylko pozostałą wysokość (wcześniej długa lista ściskała cały panel i przesuwała przełączniki).

### Poprawki
- Icom: tryb **DATA** (USB-D / LSB-D / FM-D) ustawiany komendą CI-V **26** (tryb, DATA i filtr naraz) w IC-7300MK2, IC-7300, IC-705, IC-9700, IC-7610 i IC-905 – IC-7300MK2 po wybraniu DATA-U zostawał w USB. Radio, które nie zna komendy 26 (NG), dostaje jak dotąd 06 + 1A 06; Dziennik CAT podaje teraz, którą komendę radio odrzuciło.
- Tryb DATA: program nie oznacza już na stałe IC-7300 / IC-7300MK2 / IC-705 / IC-9700 / IC-7610 / IC-905 (i innych Iconów z DATA) jako „radio bez DATA” po jednej nieudanej próbie – przez to FT8, przyciski pasm i nawet wybór DATA-U w oknie głównym wysyłały do radia USB. Stare zapamiętane oznaczenia są skasowane, a ręczny wybór DATA-U / DATA-L w oknie głównym kasuje oznaczenie także w innych radiach.
- Okna paneli otwierają się bez animacji, a pasek kart pojawia się dopiero, gdy okno jest na ekranie – przy otwieraniu panelu FT8 zostawał czasem pusty, rozmyty prostokąt.
- Zamknięcie osobnego okna **Karty stacji** albo **Dziennika** (czerwony przycisk) przywraca je do okna głównego – wcześniej karta znikała do czasu restartu. Nowa pozycja menu *Narzędzia → Karta stacji w osobnym oknie*. Przy zamykaniu programu odpięte okna zostają odpięte i wracają po starcie.
- FT8: uchwyty między kolumnami zmieniają tylko kolumnę po swojej lewej stronie (wcześniej obie listy dekodów skalowały się razem, więc przeciąganie jednego uchwytu zmieniało też drugą kolumnę). Przeciąganie liczy się od widocznej szerokości (bez martwej strefy), gdy brakuje miejsca „Częstotliwość odbioru” ustępuje do 260 pt, a panel nadawania zwęża się do 360 pt.
- POTA w wąskim oknie: statystyki, filtry i przełączniki przechodzą do kolejnego wiersza (wcześniej treść była ucięta z lewej, a „Wyróżnianie:” łamało się pionowo); poniżej 620 pt okno przewija się w poziomie.

## 0.9.25 – 2026-12-10

### Okna – karty i zapisane układy
- **Pasek kart** w oknach paneli i narzędzi (FT8, DX Cluster, skop RF, Dziennik, Jak mnie słychać, Pomiar SWR…): okno przeciąga się za kartę na pasek innego okna i robią się karty; kartę można wyciągnąć z powrotem do osobnego okna. Wyłączenie: *Okno → Pasek kart w oknach paneli*.
- *Okno → Zgrupuj wszystkie okna w karty* (⌥⌘G) i *Rozdziel wszystkie karty*; to samo w menu kart (ikona ⧉) w nagłówku okna.
- **Układy okien** (*Okno → Układy okien*): *Zapisz bieżący układ…* pamięta, które panele są w osobnych oknach, które okna są otwarte, ich położenie i wielkość (także na drugim monitorze), grupy kart z kolejnością i wybraną kartą oraz okno główne (położenie, panel na dole i jego wysokość, karta stacji). Przełączanie z menu albo ⌥⌘1…⌥⌘9 – okna spoza układu się zamykają, brakujące otwierają. Można zastąpić układ bieżącym albo go usunąć.
- *Przy starcie przywracaj ostatni układ* – program zapamiętuje układ przy zamknięciu i odtwarza go po uruchomieniu (z kartami).

### DX Cluster i POTA
- DX Cluster: **strzałki ↑↓** na liście spotów od razu stroją radio (jak w POTA); kliknięcie myszą – jak dotąd znak do dziennika, dwuklik – strojenie.
- DX Cluster w wąskim oknie: pasek połączenia, kafelki pasm i filtry przechodzą do kolejnego wiersza zamiast być ucięte po prawej.
- Dodatkowe węzły (Konfiguracja → DX Cluster i okienko w panelu): pola z podpowiedzią w środku (adres, port, znak, hasło) zamiast etykiet łamanych w formularzu („Por t”), przycisk *Połącz / Rozłącz* i pole *Łącz automatycznie*; bez podwójnego nagłówka.
- POTA: **kafelki pasm** jak w DX Cluster – kilka pasm naraz (np. 20–6 m), przy paśmie liczba spotów.

### Skop RF
- Widok 3D: przy przestrajaniu (tryb CENTER) historia przesuwa się razem z waterfallem – sygnały biegną prosto w głąb, a odsłonięty brzeg jest pusty (wcześniej po lewej zostawały płaskie „schodki” i czarne ząbki ze starych linii). Wyczyszczenie waterfalla czyści też widok 3D.
- Widok 2D: **linię między widmem a waterfallem można przeciągać** (kursor ↕), dwuklik – domyślne 30%. Zakres jak suwak w Konfiguracji → Ekran (teraz 10–75%).

### Jak mnie słychać
- Osobne przełączniki **PSKReporter** i **RBN** (z liczbą odbiorców) – mapa i lista pokazują wybrane źródła; na liście znacznik P / R.
- Napisy „Mapa” i „Kolor” nad przełącznikami (w wąskim panelu „Mapa” łamała się pionowo).

### Audio
- Na pasku narzędzi **wyjście odsłuchu** (głośniki / słuchawki) zamiast wejścia z radia – przełączane bez zatrzymywania odsłuchu, obok głośności. Wejście i wyjście radia (przypisane do radia) – w tym samym menu, niżej.

### Poprawki
- Dziennik w osobnym oknie: w wąskim oknie treść przewija się w poziomie (wcześniej była wyśrodkowana i ucięta z lewej strony).

## 0.9.24 – 2026-12-10

### Radio
- **PTT linią DTR albo RTS** (Ustawienia radia → PTT): dla interfejsów bez PTT przez CAT (Digirig, SignaLink z portem
  COM, kable z kluczowaniem PTT) i radiów bez PTT w CAT (IC-706, IC-718…). Port linii: osobny port interfejsu albo
  port CAT radia (wbudowane sterowniki - np. Icom z „USB SEND” = DTR). Działa wszędzie tam, gdzie PTT CAT: FT8/FT4,
  RTTY, SSTV, nadawanie głosu z Maca, limit czasu nadawania. Port linii trzymany otwarty, linie zerowane po otwarciu.

### Zawody
- TTC: w nagłówku zawodów bieżący etap i czas do jego końca (np. „Etap II · 06:12”), poza rundą – informacja
  o terminie.

### Satelity
- Lista satelitów i przelotów: **klik** – podgląd na mapie, **dwuklik** – od razu śledzenie radiem (albo przestawienie
  śledzenia na tego satelitę). Śledzony satelita ma na liście mocne niebieskie tło, podglądany – jasne.

### Skop RF
- W widoku 3D suwak **perspektywy** na pasku skopu (w lewo - bez pochylenia, linie równoległe).
- Przełącznik **2D / 3D** na pasku skopu (obok Kroku) – wcześniej tylko w Konfiguracji.
- Kursor łapki nad tabliczkami spotów ustawiany przy każdym ruchu myszy (widok skopu przestawiał go na strzałkę).
- Waterfall bez wysokich prostokątnych bloków przy wolnym CI-V: między ramkami przejście od poprzedniej do najnowszej
  (bez uśredniania w czasie).

### Przemienniki
- **Dwuklik** w przemiennik na liście od razu ustawia go w radiu (jak *Ustaw do pracy*: duplex i ton FM-TSQ;
  emisja cyfrowa - nasłuch na wyjściu). Prawy klik - menu Słuchaj / Ustaw do pracy / Ulubione.

### CW
- **Podsłuch w Macu** (sidetone): ton własnego kluczowania w głośnikach / słuchawkach Maca - przy linii DTR/RTS
  i przy kluczu radia przez CAT (radio przez USB w czasie nadawania nie podaje dźwięku); wysokość tonu i głośność
  obok prędkości.
- *Sprawdź radio* przy kluczu radia (CAT): zielony ✓ „Klucz radia - CI-V 17 przez port CAT”; przy BK-IN opis
  „nie do odczytu przez CAT - włącz w radiu” zamiast samego „ustaw w radiu” (ⓘ to nie błąd).
- Model językowy dekodera (AI) domyślnie wyłączony - w testach na żywo częściej psuł odczyt niż pomagał.

### Audio
- Zmiana urządzeń (z radia, głośniki / słuchawki, do radia) **bez zatrzymywania odsłuchu** - tory dźwięku startują
  od nowa same. W menu audio na pasku narzędzi nowa sekcja **Odsłuch (głośniki / słuchawki)**.

### Jak mnie słychać
- **RBN na żywo** (reversebeacon.net, skimmery CW / RTTY) obok PSKReporter: spoty z Twoim znakiem z
  telnet.reversebeacon.net, na mapie i liście (położenie skimmera - środek kraju).

### Poprawki
- Odpięte okno Dziennika w węższym oknie: zawartość była szersza niż okno (wszystkie polecenia w jednym rzędzie)
  i ucinała się z obu stron. Polecenia okna (Dodaj QSO, Statystyki, Mapa, Dyplomy, QSL, Usługi, Plik) są w osobnym
  rzędzie, a rzędy ustawień i poleceń przewijają się w poziomie zamiast rozpychać okno; tabela ma szerokość okna.
- DX Cluster w węższym (odpiętym) oknie: przyciski pasm i przełączniki nie są ściskane do liter w pionie -
  lista ma najmniejszą szerokość, a gdy okno jest za wąskie, pojawia się suwak poziomy. Przycisk dodatkowych węzłów
  krótszy (ikona i liczba połączonych).
- **Satelity i przemienniki w radiu KF.** Śledzenie satelity wysyłało częstotliwości 2 m / 70 cm także do radia,
  które ich nie ma (FT-710 dostał 436,795 / 145,850 MHz i ustawił przypadkowo 3,577 / 6,999 MHz w FM ze splitem).
  Teraz program sprawdza zakres radia (Najwyższe pasmo w profilu radia): śledzenie się nie włącza, a w panelu
  i Dzienniku CAT jest komunikat, np. „FT-710 nie odbiera 436,795 MHz”. To samo przy ustawianiu przemiennika.
- **Satelity: właściwe radio.** Śledzenie szło zawsze do aktywnego radia - po przełączeniu na FT-710 zamiast
  IC-706 przestrajał się FT-710. Nowe pole **Radio** w panelu satelitów (przy kilku radiach): wybrane radio staje się
  aktywnym przy włączaniu śledzenia; *Aktywne* – obecne radio, a gdy nie ma pasma satelity, pierwsze, które je ma
  (jak przy strojeniu w trybie kilku radiostacji). Zmiana aktywnego radia w trakcie śledzenia je wyłącza –
  do innego radia nic nie jest wysyłane.
- **Przemienniki: właściwe radio.** *Ustaw do pracy* / *Słuchaj* / dwuklik szły do aktywnego radia (FT-710 zamiast
  IC-706). Teraz - jak przy strojeniu w trybie kilku radiostacji - przemiennik trafia do radia z tym pasmem
  (lista pasm w profilu, potem zakres radia); gdy trzeba je najpierw połączyć, ustawienie czeka na połączenie.
- **Zawieszenie programu przy skopie FT-710 (FT4222).** Każda ramka skopu (ok. 28/s) była osobnym zadaniem
  dla głównego wątku; gdy ten był chwilę zajęty (np. okno FT8), kolejka rosła bez końca - po dwóch godzinach
  24 GB pamięci (szczyt 77 GB) i program nie odpowiadał. Teraz na główny wątek czeka najwyżej jedno zadanie
  z dwiema najnowszymi ramkami, starsze są odrzucane. Do tego wiersz waterfalla liczony bez odczytu ustawień
  dla każdego piksela (mniej pracy na każdą ramkę).
- CW, *Sprawdź radio* dla radia innego niż FT-710: sprawdza port klucza (wybrany, inny niż CAT, podłączony);
  dla Icomów z dwoma portami USB (IC-7300MK2, IC-705, IC-9700, IC-905) podpowiedź „USB Keying (CW) = USB (B) DTR”
  - port B to drugi port radia. Domyślny port klucza zgadywany też dla Icoma (cu.usbmodem…1 → …3).
- CW i RTTY: w węższym oknie dekoder nie jest już ściskany do wąskiej kolumny (napis „DEKODER” i „WPM” w pionie,
  skrócone przyciski) - ma stałą najmniejszą szerokość, a gdy okno jest za wąskie, pojawia się suwak poziomy.

## 0.9.23 – 2026-12-09

### Zawody – cotygodniowe mini-zawody CW
- **CWops Test (CWT)**, **K1USN Slow Speed Test (SST)**, **ICWC Medium Speed Test (MST)** i
  **Tuesday's Telegraphy Contest (TTC, SPCWC)** w *Nowe zawody… → Cotygodniowe mini-zawody CW*.
- CWT / SST / MST: pole **Imię** i wymiana bez RST; moja wymiana z imieniem (domyślnie z Profilu stacji);
  MST – imię + numer kolejny. Cabrillo bez RST (CWOPS-CWT, K1USN-SST, ICWC-MST).
- **Historia znaków**: imię i wymiana z poprzednich tygodni wpisują się same po wpisaniu znaku.
- Punktacja: 1 pkt za QSO (raz na pasmo); mnożnik CWT / MST / TTC – różne znaki, SST – stany, prowincje i kraje.
- TTC: dubel liczony na pasmo w każdym 15-minutowym etapie (do 8 QSO z jedną stacją), pasma 80 i 40 m,
  numer ciągły przez rundę, Cabrillo `TTC-SPCWC`.

### DX Cluster
- **Do 3 dodatkowych węzłów** naraz (np. RBN CW, RBN FT8, drugi DXSpider) – każdy z własnym adresem, znakiem,
  hasłem i łączeniem po starcie. Spoty trafiają do jednej listy bez dubli (ten sam znak ±1 kHz w 10 minut);
  komendy i konsola – główny węzeł.

### Satelity
- Po wybraniu innego satelity mapa (Mapa świata i Globus) przesuwa się na niego, przybliżenie zostaje.
- Śledzenie radiem: kliknięcie innego satelity na liście w trakcie śledzenia nie rusza już radia. Wcześniej radio
  od razu przestrajało się na nowego satelitę (tryb satelitarny, tryby, a przy satelicie bez częstotliwości
  odbioru - wyłączenie trybu satelitarnego), co w IC-9700 przełączało, skąd słychać dźwięk (głośnik radia /
  odsłuch w Macu). Radio zostaje na śledzonym satelicie.
- **IC-9700: odsłuch satelity w Macu.** IC-9700 przez USB daje dźwięk stereo – lewy kanał MAIN, prawy SUB.
  Program brał zawsze lewy (MAIN), a w trybie satelitarnym odbiór jest na SUB, więc w Macu było słychać pasmo
  nadawania (przy satelitach FM - szum otwartej blokady na częstotliwości uplinku), a satelitę tylko w głośniku
  radia. Nowe ustawienie **Kanał z radia** (Audio): *Auto* – SUB podczas śledzenia satelity w trybie
  satelitarnym, poza tym MAIN; do wyboru też lewy, prawy i oba. Wybrany kanał trafia do odsłuchu, widma i dekoderów.

### Skop RF
- Nowa paleta **Yaesu** i przycisk **Styl Yaesu** (EKRAN): spokojne, prawie czarne tło szumu, sygnały jasnoniebieskie
  → biel → żółć, jasnoniebieska linia widma z wypełnieniem - jak w FT-710 i FTDX10.
- Tabliczki spotów nad widmem: klikalna cała tabliczka (wcześniej tylko litery - kliknięcie obok stroiło na widmo),
  nad tabliczką kursor łapki (ustawiany przy każdym ruchu myszy - widok skopu przestawiał go na strzałkę)
  i podświetlenie; kliknięcie tabliczki ma pierwszeństwo przed strojeniem skopu.
- Waterfall ostry jak w radiu: wiersze z surowych ramek, bez uśredniania w czasie (między ramkami tylko przejście
  od poprzedniej do najnowszej - przy wolnym CI-V bez wysokich prostokątnych bloków); punkty radia bez interpolacji
  (IC-7300: 475 punktów na 850 kolumn rozmywało sąsiednie sygnały). Suwak **Wygładzanie** działa już tylko
  na linię widma.

### Poprawki
- Okno główne: przy zmniejszaniu okna dziennik nie znika (wcześniej z otwartym panelem dolnym chował się
  zupełnie). Zostaje co najmniej ok. 200 pt dziennika, a gdy okno jest za niskie - suwak z prawej strony okna.
- FT8 / FT4: crash dekodera (EXC_BAD_ACCESS w ftxw_decode) przy sygnale zaczętym przed początkiem cyklu
  (DT poniżej ok. −0,6 s) – przy odejmowaniu zdekodowanych sygnałów odczyt wychodził przed spektrogram.

## 0.9.22 – 2026-12-08

### Przemienniki
- Nowy panel **Przemienniki** (Narzędzia): baza z **przemienniki.net** (Polska, eksport RXF za zgodą SQ5LWN)
  i **HearHam** (cały świat, darmowe API), odświeżana co tydzień i trzymana na dysku (działa bez internetu).
- **Import plików**: CHIRP CSV (np. eksport z RepeaterBook, przemienniki.net), KML i GPX z map.
- Lista z filtrami (pasmo, emisja, promień 25–500 km od lokatora, tylko działające, ulubione, wyszukiwanie po znaku,
  QTH, częstotliwości), sortowana wg odległości; **mapa** z grupowaniem punktów (2 m – niebieskie, 70 cm – pomarańczowe).
- Szczegóły: wyjście / wejście, przesunięcie, CTCSS, emisja, lokator, odległość i azymut, stan, opis.
- **Strojenie przez CAT**: *Słuchaj* (wyjście, FM, simpleks) i *Ustaw do pracy* – jak ustawienie przemiennika
  w radiu: **duplex DUP− / DUP+** z przesunięciem i ton z blokadą szumów **FM-TSQ** (Icom 0F 11/12, 0D, 1B 00/01,
  16 43; Yaesu OS, CN, CT01; Kenwood OS, OF, CN, CT; FT-817 09, F9, 0A 2A; Hamlib / rigctld – R, O, ctcss_sql,
  TSQL). Przemiennik międzypasmowy – split VFO A/B. *Koniec* – simpleks bez tonu.
- Radio odrzucające częstotliwość tonu (np. IC-706MKIIG – CI-V bez tej komendy): czytelny komunikat w Dzienniku CAT,
  duplex i TSQL włączone, ton ustawia się w radiu.
- Dziennik: *Łączności przez ten przemiennik* – PROP_MODE=RPT i „via ZNAK” w uwagach.
- IC-9700: split VFO A/B w jednym paśmie (bez komendy 25, która w tym radiu dotyczy drugiego pasma).

### FT8 / FT4
- Szare dekody (stacja już w dzienniku) tylko przy łączności na tym paśmie **i w tej samej emisji** – FT8 osobno
  od FT4; podpowiedź „Już w dzienniku na tym paśmie w FT8/FT4”.

### Poprawki
- Satelity, Icom bez komendy 25 (IC-706MKIIG i starsze): tryby odbioru i nadawania trafiają na właściwe VFO.
  Pierwsza aktualizacja Dopplera usuwała z kolejki przełączenia VFO z przygotowania, więc oba tryby lądowały na
  jednym VFO (np. VFO A w LSB albo zostawało FM z poprzedniego satelity).
- Satelity, IC-706MKIIG: radio nie zostaje już na VFO B z częstotliwością odbioru. Gdy poprzednia aktualizacja
  jest jeszcze w kolejce, następna jest pomijana (zamiast wycinać jej komendy w połowie przełączania VFO);
  po wyłączeniu śledzenia radio wraca na VFO A.
- Satelity przez rigctld / CAT2RIG (np. IC-706MKIIG): bez narastającej kolejki komend – gdy serwer nie odpowiedział
  na poprzednie, aktualizacja Dopplera jest pomijana (wcześniej kolejka rosła, CAT2RIG zgłaszał RPRT -5 i radio
  przestrajało się jeszcze długo po wyłączeniu śledzenia); w trakcie śledzenia odpytywane są tylko częstotliwość
  i PTT (bez S-metra i trybu); po przerwanym przełączaniu VFO następna aktualizacja zaczyna od VFO A.
- Satelity, Globus: zasięg rysowany jako prawdziwe koło na kuli (punkty na kole wielkim). Wcześniej MKCircle
  (koło w rzucie Mercatora) przy dużym promieniu i dalekiej północy był przesunięty na południe i za duży.
- rigctld / CAT2RIG: moc (`l RFPOWER`) i tuner (`u TUNER`) nie są już odpytywane, gdy radio ich nie podaje
  (RPRT -11) – mniej ruchu na wolnym łączu.
- Audio: wybór urządzeń w menu na pasku narzędzi zapisuje się na stałe (dla radia i w ustawieniach Audio)
  i wraca po uruchomieniu programu – wcześniej po restarcie wracały stare ustawienia z zakładki Audio.
- Karta stacji: mapa z obiema stacjami z marginesem – pinezki nie są już przy krawędziach.

## 0.9.21 – 2026-12-08

### Osobne logi (Generic logbooks)
- Nowa pozycja **Osobne logi…** w menu Dziennik: oddzielne pliki łączności (np. wtorkowe RGR, aktywacja, próby) –
  **bez wysyłki** do QRZ, LoTW, eQSL, Club Log i innych serwisów, z **eksportem ADIF** (cały log albo zaznaczone).
- Przełącznik *Zapisuj tu łączności z okna głównego*: formularz (z danymi z QRZ / HamQTH, do poprawienia na żywo),
  FT8, CW, zawody i WSJT-X zapisują do tego logu zamiast do dziennika; w oknie głównym widać pomarańczowy pasek
  z nazwą logu i przyciskiem *Wróć do dziennika*.
- *Dopisz do uwag każdej łączności* (np. „Sesja nr 12”) – dopisywane przy zapisie, także do już zapisanych.
- Edycja łączności (dwuklik), usuwanie, wiele logów naraz; usunięty log trafia do Kosza.

### Okno główne
- **Dziennik i karta stacji (QRZ + mapa) w osobnych oknach**: przycisk w rogu dziennika / karty (albo *Dziennik
  w osobnym oknie* na pasku narzędzi) – w oknie głównym zostaje radio i formularz, resztę ustawiasz, gdzie chcesz
  (np. drugi monitor). *Do okna głównego* w oknie dziennika / karty przywraca je; odpięte okna otwierają się
  z programem. Zaznaczona łączność w odpiętym dzienniku pokazuje się w karcie stacji.

### FT8 / FT4
- Przycisk **Tune** (jak w WSJT-X): ciągły ton na częstotliwości nadawania z poziomem TX – strojenie tunera / anteny
  i ustawienie ALC; wyłącza się ponownym kliknięciem, po 2 minutach, przy nadawaniu komunikatu albo cofnięciu
  „Odblokuj TX”.

### Poprawki
- Stabilność: usuwanie kreski pod paskiem tytułu raz na okno, bez trzymania zamkniętych widoków (po awarii
  w AppKit przy sprzątaniu widoku w tle).
- FT8 / FT4: włączenie nadawania w trakcie „swojego” cyklu nadaje od razu, jak w WSJT-X (FT8 – do 7 s po
  początku cyklu, FT4 – do 2,5 s), z obciętym początkiem i łagodnym wejściem; wcześniej po 2 s czekało na następny
  cykl. Status pokazuje, o ile start był spóźniony.
- FT8 / FT4: wodospad w trakcie własnego nadawania – poziom szumu zamrożony; wcześniej śledził spadek szumu
  w czasie TX i własny sygnał rozlewał się na boki („tornado”). Sam sygnał TX jest poprawny (GFSK jak w WSJT-X,
  szerokość ok. 50 Hz przy −20 dB).
- Satelity, IC-9700 / IC-910H / IC-9100: *half-duplex (split)* działa przez tryb satelitarny – MAIN nadaje,
  SUB odbiera, tryb nadawania (np. LSB w transponderze odwracającym) ustawiany na MAIN. Wcześniej zwykły split
  ustawiał nadawanie na niewłaściwym paśmie i zostawiał tam FM.

## 0.9.20 – 2026-12-07

### Satelity
- Mapa satelity: **Mapa świata** (domyślna) – cała Ziemia naraz jak w klasycznych programach do śledzenia (podkład
  satelitarny powtarzany w poziomie, noc ze zmierzchem, Słońce, ślad przez południk 180° bez przerw), przybliżanie
  przyciskami + / − / ⟲, kółkiem i szczypaniem, przesuwanie myszą; albo **Globus** (MapKit) – oddalanie przyciskiem −
  i kółkiem nie jest już cofane.
- Radia bez komendy VFO nadawczego (IC-706MKIIG i starsze Icomy, FT-817/857/897, rigctld bez splitu): VFO nie
  przełącza się już co sekundę – odbiór poprawiany co 10 Hz bez przełączania, nadawanie dopiero po zmianie o *krok
  nadawania* (domyślnie 250 Hz); odczyt VFO B w chwili przełączenia nie jest brany za strojenie gałką.

### Alerty
- **Przelot satelity**: alert (dźwięk, powiadomienie macOS, lista) przed początkiem przelotu ulubionego satelity –
  do wyboru 2–30 min wcześniej i najwyższa elewacja od 10° do 60° (domyślnie 5 min, od 20°). Treść: za ile minut,
  godzina, najwyższa elewacja, kierunek, czas trwania, częstotliwość odbioru i tryb; kliknięcie otwiera panel
  Satelity z tym satelitą. Jeden alert na przelot; źródło *Satelity* w ustawieniach alertów.

### Poprawki
- Pasek boczny: przy przewijaniu nie pojawia się już pozioma kreska pod paskiem tytułu okna.

## 0.9.19 – 2026-12-07

### Satelity – etap 2: śledzenie radiem
- **Poprawka Dopplera przez CAT** (pole *Radio* w panelu Satelity): co sekundę odbiór i nadawanie wybranego nadajnika
  z poprawką. Układy: tylko odbiór, **half-duplex** (split VFO A/B, także między pasmami – np. IC-706MKIIG, FT-817),
  **full duplex** (tryb satelitarny MAIN/SUB – IC-9700, IC-910H) i **dwa radia** (drugie połączone w tle nadaje).
- FM: przestrajanie co wybrany krok (500 Hz – 5 kHz), **CTCSS** nadawania (podpowiedź: SO-50, AO-91 – 67 Hz,
  PO-101 – 141,3 Hz; zapamiętywany dla satelity).
- Transpondery liniowe: poprawka co 10 Hz, strojenie gałką odbioru przesuwa nadawanie (odwracający – w przeciwną
  stronę), przycisk *Środek transpondera*; tryby USB/LSB wg transpondera.
- Obsługa: Icom CI-V (0F, 25, 16 5A, 1B/16 42), Yaesu (FB, ST, CN/CT), FT-817/857/897 (CAT binarny), Kenwood (FB,
  FR/FT, TN/TO), Hamlib wbudowany i rigctld.
- Dziennik przy śledzeniu zapisuje częstotliwości nominalne po strojeniu gałką.
- rigctld / CAT2RIG bez komend splitu (S, I, X) i tonu (C, U TONE): po pierwszej odmowie (RPRT -11) nadawanie na
  VFO B przez przełączanie VFO (V VFOB, F, V VFOA), bez ponawiania odrzuconych komend; SPLIT i ton włącza się w radiu.
- Mapa satelity: przyciski przybliżania + / − / widok startowy, przełącznik Globus / Płaska.

### Dziennik
- **Eksport ADIF tylko zaznaczonych łączności**: przycisk *Eksportuj…* obok *Edytuj… / Usuń…*, pozycja
  *Eksportuj do ADIF…* w menu pod prawym przyciskiem, a w menu *Plik i kopie* – cały dziennik, zaznaczone albo
  widoczne wg filtra. Nazwa pliku z datą i liczbą QSO (jedna łączność – znak stacji).

### Poprawki
- Mapa łączności (kula): przesuwanie góra-dół nie przybliża już samo – przybliżenie tylko kółkiem, szczypaniem,
  dwuklikiem i przyciskami.

## 0.9.17 – 2026-12-07

### Poprawki
- Skop RF FT-710: wodospad i linia widma znów się wyświetlają. Widok skopu zostawał podpięty do modelu Icom
  (tworzonego jako pierwszy) i po przełączeniu na FT-710 był czarny, mimo że ramki przychodziły (ok. 28 kl./s).
  Teraz przy zmianie źródła obraz przełącza się na dane aktywnego radia.

## 0.9.16 – 2026-12-07

### Poprawki
- Naprawiony błąd kompilacji w oknie głównym (wybór kierunków przewijania, `Axis.Set`).
- Wyszukiwanie przelotów satelitów kończy pracę na głównym wątku bez ostrzeżenia Swift 6 o przechwyconym `self`.

## 0.9.15 – 2026-12-07

### Dodane
- **Satelity** (Narzędzia → Satelity) – śledzenie satelitów amatorskich, etap 1:
  - orbity z CelesTrak (grupa „amateur”, odświeżane raz na dobę, zapisane na dysku), nadajniki, przemienniki
    i transpondery z SatNOGS DB;
  - własny propagator SGP4 (orbity niskie, sprawdzony na wzorcowym teście Vallado);
  - lista przelotów ulubionych satelitów nad lokatorem stacji (najbliższa doba, filtr elewacji, odliczanie),
    lista wszystkich satelitów z wyszukiwaniem i gwiazdką ulubionych;
  - mapa: ślad satelity, koło zasięgu, położenie na żywo, Twoja stacja, noc;
  - wykres biegunowy bieżącego / następnego przelotu, azymut, elewacja, odległość, prędkość radialna;
  - częstotliwości odbioru i nadawania z poprawką na efekt Dopplera (do ustawienia ręcznie - sterowanie
    radiem przez CAT w kolejnym etapie);
  - dziennik: łączności z formularza jako satelitarne – PROP_MODE=SAT, SAT_NAME, SAT_MODE, FREQ (nadawanie)
    i FREQ_RX / BAND_RX (odbiór), jak wymaga LoTW.

## 0.9.14 – 2026-12-07

### Poprawione
- **Zawijanie w oknie głównym** (jak pasek FT8): w węższym oknie elementy schodzą do kolejnych rzędów zamiast
  wychodzić poza okno – pasek radia (sterowanie, częstotliwość i S-metr w jednym rzędzie, gdy jest miejsce,
  a w węższym oknie pod sobą), przyciski pasm (koniec przewijania w bok), pola formularza nowej łączności
  (emisja / znak / raporty, imię / QTH / lokator, czas i przyciski). Najmniejsza szerokość środka okna 720 pt.

## 0.9.13 – 2026-12-07

### Dodane
- **Wskaźnik ALC w panelu FT8** (obok suwaka *Poziom TX*): wysterowanie radia odczytywane przez CAT podczas
  nadawania – Yaesu (RM4), Icom (15 13), Hamlib („l ALC”), Kenwood (RM3); kolor zielony / żółty / czerwony,
  po nadawaniu zostaje ostatnia wartość. Przydatne zwłaszcza przy pracy zdalnej.

### Poprawione
- **Układ okna w niższym oknie** (np. 3/4 ekranu Full HD z panelem FT8): dziennik może zniknąć zupełnie, gdy
  otwarty panel potrzebuje miejsca (wraca, gdy jest miejsce), panel ma mniejszą najmniejszą wysokość, a suwak
  przewijania pojawia się tylko w kierunku, w którym brakuje miejsca (wcześniej brak wysokości włączał też suwak
  poziomy). Najmniejsza szerokość środka okna 1010 pt zamiast 1180.

## 0.9.12 – 2026-12-07

### Zmienione
- **Skop FT-710 jak w FT710Control**: osobny model obrazu dla FT-710 z ustawieniami i działaniem z FT710Control
  (wiersz waterfalla na każdą ramkę z FT4222, 320 wierszy, uśrednianie 0,6, gamma 1, prędkość *Waterfall*
  jak w FT710Control). Skop Icom zostaje przy odświeżaniu z częstotliwością ekranu. Ustawienia wyglądu (Tło,
  Kontrast, Gamma, Wygładzanie) zapamiętywane osobno dla FT-710 i dla Icom.
- **Sterowniki FTDI wbudowane w aplikację** (jak w FT710Control): `build_app.sh` dołącza D2XX i LibFT4222
  z Maca, na którym budujesz, z pełną licencją FTDI obok bibliotek i w obrazie .dmg – użytkownik nic nie instaluje.
  Dodatkowe zezwolenie do GPL-3 dla bibliotek FTDI (THIRD_PARTY_NOTICES). Dziennik skopu pokazuje, z której
  biblioteki korzysta.
- Waterfall (także widmo audio) znów z surowej linii widma, jak w FT710Control.

## 0.9.11 – 2026-12-07

### Poprawione
- **Skop RF – prędkość waterfalla** liczona jako czas przejścia przez całą wysokość obrazu: szybko 2,5 s,
  średnio 5 s, wolno 10 s, bardzo wolno 20 s – w każdym rozmiarze okna przesuw jest równy (przy „średnio” mniej
  więcej piksel na klatkę ekranu), a nie co kilka klatek o piksel.
- **Skop RF – pasek ustawień**: listy *Waterfall*, *Krok* i *Radio* zwijały się do samej strzałki mimo wolnego
  miejsca; mają teraz stałą szerokość i osobną etykietę.

## 0.9.10 – 2026-12-07

### Poprawione
- **Skop RF płynny jak w radiu / SDR**: obraz odświeżany z częstotliwością ekranu (CVDisplayLink), a nie
  w rytmie ramek z radia - linia widma przechodzi płynnie między ramkami (szczyty nie „klatkują”), waterfall
  przesuwa się równo. Prędkość ustawia tylko **Waterfall** (szybko / średnio / wolno / bardzo wolno), jak w radiu;
  „szybko” jest kilka razy szybsze niż dotąd. Menu *Przesuw* usunięte. Wygładzanie domyślnie mniejsze.
- Peak hold opada w stałym tempie (ok. 6 s) niezależnie od liczby odświeżeń linii.

## 0.9.9 – 2026-12-07

### Dodane
- **CAT Share** (Konfiguracja → CAT Share) – jak w FT710Control: serwer zgodny z Hamlib rigctld na 127.0.0.1:4532.
  WSJT-X, JTDX, programy do logów i inne sterują **aktywnym radiem** QSO Studio (dowolny model, także przy kilku
  radiach naraz): częstotliwość, tryb, PTT (tylko z włączonym „Pozwól na PTT”; rozłączenie programu zawsze
  wysyła TX0), SWR i S-metr. Tylko połączenia z tego Maca.

## 0.9.8 – 2026-12-06

### Poprawione
- Błąd kompilacji w 0.9.7 (`SpectrumModel.swift`: sklejone deklaracje, nazwa zmiennej taka jak metody).

## 0.9.7 – 2026-12-06

### Poprawione
- **Skop RF – płynność**: ramki z radia wypuszczane na ekran w równych odstępach (CI-V i USB przysyłają je
  nierówno, w paczkach); każda ramka może dawać kilka wierszy waterfalla z płynnym przejściem (*Przesuw* ×1–×5,
  domyślnie ×3) i dłuższa historia (600 wierszy); linia z IC-7300 (475 punktów) interpolowana zamiast schodków;
  waterfall lekko uśredniany w czasie - mniej „ziarna”.
- **Skop RF – Tło i Kontrast działają na cały obraz**: historia waterfalla trzymana w dB i przemalowywana po każdej
  zmianie (wcześniej zmieniały się tylko nowe wiersze i powstawał jasny pas); węższy zakres suwaka *Tło*.
- Nowe suwaki: **Gamma** (krzywa jasności: słabe sygnały vs. szum) i **Wygładzanie** (uśrednianie w czasie, jak
  „smoothing” w SDR). Ustawienia skopu są zapamiętywane.

## 0.9.6 – 2026-12-06

### Zmienione
- Wycofana integracja Winlink (Maclink) i serwera CAT z paczki testowej 0.9.5 – kod jak w 0.9.5 ze skopem RF,
  Maclink zostaje osobnym programem.

## 0.9.5 – 2026-12-05

### Dodane
- **Skop RF radia (wodospad) wraca** – nowy panel *Narzędzia → Skop RF (wodospad radia)*, na dole okna albo
  w osobnym oknie. Dwa źródła, wybierane samoczynnie według aktywnego radia:
  - **FT-710** – jak w FT710Control, przez wbudowany układ USB FT4222 (potrzebna biblioteka FTDI LibFT4222
    w /usr/local/lib – QSO Studio jej nie zawiera; w radiu SCU-LAN10 = ON);
  - **Icom IC-7300 i IC-7300MK2** (także IC-705, IC-9700, IC-7610, IC-905) – dane widma przez CI-V
    (komenda 27) na tym samym porcie co CAT; profil z protokołem „Icom CI-V”, najlepiej 115200 Bd.
  Kliknięcie stroi radio, kółko stroi krokiem, przeciąganie przesuwa; spoty DX Cluster i POTA nad widmem,
  plan pasma pod wodospadem, filtr odsłuchu na skopie. Radio wysyła widmo tylko wtedy, gdy panel jest otwarty.
- **Konfiguracja → Widmo i wodospad** znów w menu: włączenie i źródło skopu RF, paleta, tryb 2D/3D, prędkość,
  linia widma, spoty na skopie.

### Poprawione
- **Skop RF – strojenie bez skoków**: przy zmianie częstotliwości w trybie CENTER wodospad przesuwa się razem
  z widmem (jak na ekranie radia), zamiast przeskakiwać; czerwona linia VFO bierze środek z ramki skopu, więc nie
  „pływa”, gdy odczyt CAT spóźnia się za widmem; kolejne ząbki kółka i przeciąganie liczą się od ostatniego celu,
  a nie od opóźnionego odczytu z radia (strojenie się nie cofa). Linia widma mniej uśredniona.
- **Skop Icom – mniejsze opóźnienie**: wybór prędkości skopu w radiu (szybko / średnio / wolno, domyślnie średnio) –
  mniej danych widma na łączu CI-V, więc radio szybciej odpowiada; przy szybkim strojeniu komenda przełączenia na VFO
  (07) nie idzie już przed każdą częstotliwością; odczyt częstotliwości wysłany przed strojeniem nie cofa wyświetlacza.

## 0.9.4 – 2026-12-05

### Dodane
- **Audio osobno dla każdego radia (RX i TX)**: menu audio na pasku narzędzi ma teraz *Z radia (RX)* i *Do radia
  (TX)*; wybór – w menu albo w zakładce Audio – zapamiętuje się sam dla aktywnego radia i przełącza razem z radiem
  (także w trybie kilku radiostacji). Dwa urządzenia o tej samej nazwie („USB Audio Device”) mają wyróżnik portu USB.
- **GridTracker / JTAlert**: QSO Studio wysyła UDP w formacie WSJT-X (Konfiguracja → FT8/FT4): status radia,
  dekody FT8/FT4 i zapisane łączności (QSO Logged, Logged ADIF). Podwójne kliknięcie stacji w GridTracker wywołuje
  ją w QSO Studio (Reply), „Halt Tx” zatrzymuje nadawanie. Domyślnie 127.0.0.1:2238.
- **Kilka radiostacji naraz** (Radiostacje → „Kilka radiostacji naraz”): wszystkie radia połączone jednocześnie,
  każde na swoich pasmach (nowa sekcja „Pasma tego radia”, np. FT-710: 160 m – 4 m, IC-706: 2 m i 70 cm).
  Przycisk pasma, spot z klastra/POTA albo wpisana częstotliwość na pasmo innego radia samo przełącza aktywne radio
  (bez rozłączania; dźwięk przełącza się razem z radiem). Pasek radia pokazuje radia w tle z ich częstotliwością –
  kliknięcie przełącza na nie.
- **Karty okien**: okno panelu (Klaster, Bandmapa, Propagacja…) oraz okna Pomiar SWR, „Jak mnie słychać”, Dziennik,
  Radiostacje, Konfiguracja i Dziennik CAT można ręcznie dołączyć jako kartę do innego okna i odłączyć z powrotem
  (przycisk z kwadratami w nagłówku albo na pasku okna). Okna same się nie łączą.
- **FT8/FT4 – szerokość kolumn**: „Aktywność pasma” i „Częstotliwość odbioru” mają uchwyty do zmiany szerokości
  (zapamiętane, dwuklik – domyślna); kolumny wyrównane do lewej zamiast rozciągania aktywności na całe okno.
- **Kółko myszy na suwakach FT8** (jasność, kontrast, poziom TX).
- **FT8/FT4 i formularz**: gdy odpowiadasz stacji (albo ona Tobie), jej znak od razu trafia do formularza dziennika
  (dane z QRZ, „Zrobione”, DX Stats). Po pełnym cyklu (wysłane RR73 / 73) QSO zapisuje się samo, a formularz
  z tym znakiem się czyści – bez ryzyka podwójnego zapisu.

### Poprawione
- **Odbiór QSO z WSJT-X / JTDX** jest teraz też w Konfiguracja → Dziennik i serwisy (wcześniej tylko w osobnym
  oknie Dziennika, trudno go było znaleźć).
- **Wyjście audio przy dwóch radiach**: wybór RX dobierał wyjście TX po nazwie – przy dwóch „USB Audio Device”
  trafiało w złe radio i po zmianie radia nadawanie szło dalej do poprzedniego.
- **Uchwyty panelu dolnego i karty stacji** czasem „nie działały”: gdy zapamiętana wysokość/szerokość była większa
  niż mieści się w oknie, przeciąganie zmieniało niewidoczną wartość. Teraz zaczyna od tego, co widać. Panel można
  powiększać kosztem dziennika (do paska filtrów, najwyżej 75 % okna) – wcześniej rezerwa na dziennik blokowała panel
  na najmniejszej wysokości; ramka informacji o stacji zwęża się, żeby karta stacji miała więcej miejsca.
- **FT8/FT4 w wąskim oknie**: pasek sterowania zawija się do kolejnych rzędów (najpierw suwaki i zegar, potem
  pasma) zamiast łamać zegar literami; pasek stanu też; kolumny dekodów zwężają się, zanim wyjdą poza okno.
- **Konfiguracja**: ukryta sekcja „Widmo i wodospad” – dotyczyła skopu RF z FT710Control, którego tu nie ma
  (wodospad FT8 ma własne suwaki jasności i kontrastu).
- **GridTracker (Call Roster)**: kliknięcie stacji zaczyna z nią QSO i od razu włącza TX (jak w RUMlog) – nie
  trzeba wcześniej klikać „Włącz TX”, także po wyczerpaniu limitu wywołań.
- „Trzymaj TX” w opcjach FT8 nazywa się teraz **„Trzymaj częstotliwość TX”** (jak „Hold Tx Freq” w WSJT-X) – opcja
  dotyczy częstotliwości nadawania, nie utrzymywania włączonego TX.
- **FT8/FT4, PSK, SWR w radiu bez trybu DATA** (IC-706MKIIG, IC-718, TS-480, FT-817/857/897…): emisje cyfrowe
  w zwykłym **USB** – FT8 nie żąda już DATA-U i nie blokuje nadawania, przycisk ustawia „USB”. Spoty i pasma
  z trybem DATA-U/DATA-L ustawiają w takim radiu USB/LSB. Radio bez DATA rozpoznawane po adresie CI-V (IC-706/MKII/
  MKIIG, IC-718, IC-746PRO, IC-910H – także w starszych profilach) i w pracy: gdy po „Ustaw radio: DATA-U” radio
  zostaje w USB, program to zapamiętuje dla tego radia.
- **Wywracanie przy starcie** (powtórzony klucz w tłumaczeniach angielskich). `build_app.sh` sprawdza teraz
  powtórzenia przed kompilacją.
- **Konfiguracja → Audio**: szeroka sekcja (dwa korektory) wypychała pasek sekcji poza lewą krawędź okna. Część
  z ustawieniami ma teraz stałą szerokość (okno nieco szersze), sekcje się nie przesuwają.
- **Poziom TX w FT8/FT4 w dB** (jak „Pwr” w WSJT-X, 0 … -45 dB) zamiast procentów – procenty były za zgrubne
  i przy głośności 100 % urządzenia „Do radia” ALC wychodziło poza skalę. Zmiana działa od razu, także w trakcie
  nadawania. Dawne ustawienie przelicza się samo (50 % = -6 dB).
- **Wodospad FT8**: zapisana jasność i kontrast działają od startu (wcześniej dopiero po ruszeniu suwaka), a zmiana
  suwakiem przemalowuje **cały** wodospad, nie tylko wiersze od tej chwili.
- **Dziennik**: pasek filtrów nie ucina się z boków – filtry w pierwszym rzędzie, a Edytuj / Usuń / Filtry /
  Kolumny / licznik w drugim; kolumny tabeli mają szerokość mieszczącą nagłówek (np. „Godzina”).
- **FT8/FT4 „Wyłącz TX po 73”** nie działało razem z „Po QSO odpowiadaj następnemu wołającemu” – po QSO z CQ
  program wracał do wołania CQ. Teraz po 73 nadawanie kończy się; jeśli ktoś już czeka, odpowiadamy jemu,
  ale do CQ nie wracamy.
- **Okno główne w węższym oknie**: formularz i dziennik uciekały w lewo poza okno, a karta stacji i pasek TX w prawo
  (formularz + karta 360 pt były szersze niż okno). Teraz karta zwęża się do wolnego miejsca, a gdy go brak, chowa się
  sama (wraca po poszerzeniu okna); przyciski formularza przechodzą do drugiego rzędu, gdy nie mieszczą się obok czasu.
- **Usługi online**: kropka przy serwisie ma opis (zielona – wysyła sam, pomarańczowa – działa, wysyłka ręczna,
  czerwona – błąd, szara – brak ustawień); LoTW sprawdza program TQSL w pakiecie `tqsl.app`.
- **Menu szczytu S-metra** migało i nie dało się nic wybrać przy podłączonym radiu (odczyty kilka razy na sekundę
  odświeżały menu). Menu jest teraz poza odświeżaną częścią miernika; doszedł też mały przycisk 📌 w rogu miernika.

## 0.9.3 – 2026-12-03

### Dodane
- **Panele w osobnych oknach**: DX Cluster, POTA, Bandmapa, Alerty, Propagacja i Widmo audio wyskakują domyślnie
  jako osobne okna (jak Pomiar SWR) – można je ustawić obok albo na drugim monitorze. Każdy panel da się odpiąć
  (przycisk w nagłówku panelu, prawy przycisk w pasku bocznym, Konfiguracja → Program) i przypiąć z powrotem
  (*Do okna głównego*).
- **Dziennik – kolumny do wyboru i ułożenia** (przycisk *Kolumny*, macOS 14.4+): nowe kolumny **Nr** (numer
  łączności), osobno **Data** i **Godzina**, **Pasmo**, **Emisja**, **Odległość**; kolejność strzałkami, zapamiętana.
  Data w formacie jak w formularzu (3.12.2026).
- **Formularz**: osobne pola **Data (UTC)** i **Godzina (UTC)** w tym samym stylu co „Pasmo / częstotliwość”
  (godzinę można wpisać jako 1728, 17:28 albo 17:28:05).
- **„Jak mnie słychać”**: przy znakach na mapie opcjonalnie raport dB; przy okresie liczba odbiorców i zakres czasu
  pobranych raportów.
- **Mapa łączności**: przełącznik *Globus / Płaska*; przybliżanie przez wysokość kamery – przy biegunach mapa nie
  „skacze” z przybliżeniem.
- **Pasek boczny**: Radiostacje, Audio i Dziennik CAT w *Ustawieniach*, Widmo audio w *Narzędziach*, *Plik* na dole.
- **DX Cluster – filtry kafelkami** (jak „DX Spots” w RUMlog): pasma i emisje (CW / fonia / cyfrowe) z wielowyborem,
  np. tylko 20–10 m i tylko CW + SSB; kontynent spotującego i stacji DX (np. tylko spoty z Europy).
- **Pomiar SWR z nośną FM**: nośna z samego PTT, bez dźwięku i ustawień DATA w radiu (domyślnie). Tryb „DATA + ton”
  zostaje do wyboru.
- **LoTW**: wybór folderu danych TQSL (`.tqsl`), przekazywany do TQSL (`TQSLDIR`) i używany do listy lokalizacji.
- **Obraz DMG**: `./build_app.sh --dmg` (skrypt `scripts/make_dmg.sh`) – aplikacja, skrót do *Aplikacje*, licencja,
  instrukcja, suma SHA-256; opcjonalnie podpis Developer ID z hardened runtime i notaryzacja (`SIGN_ID`,
  `NOTARY_PROFILE`). GitHub Actions buduje DMG po wypchnięciu znacznika `v*`.
- Budowanie **tylko dla Apple Silicon (arm64)** – aplikacja i Hamlib; opcja `--universal` usunięta (Maki z Intel
  nie są obsługiwane). Hamlib buduje się dwa razy szybciej.
- **Bandmapa** (Spoty → Bandmapa): pionowa skala pasma z kolorowym planem pasma (CW, emisje cyfrowe, fonia, FM,
  beacony, satelity – uproszczony IARU R1), częstotliwością radia i spotami z DX Cluster i POTA. Kliknięcie spotu
  stroi radio i wpisuje znak, kliknięcie skali stroi radio, kółko myszy przesuwa widok, zakres od 25 kHz do całego pasma.
- **Siatka DX Stats** w formularzu: pasmo × emisja (CW / fonia / cyfrowe) dla kraju i dla stacji – zrobione
  i potwierdzone, z podpowiedzią „nowy kraj”, „nowe pasmo”, „nowa emisja”. Wyłączana w Konfiguracja → Program.
- **Profile stacji**: kilka profili (dom, działka, /P, znak okolicznościowy) ze znakiem, lokatorem, QTH i polami
  MY_POTA_REF, MY_SOTA_REF, MY_WWFF_REF, MY_IOTA, MY_RIG, MY_ANTENNA. Przełączanie z paska narzędzi.
- **Aktywności**: jednym kliknięciem profil stacji, radio (z połączeniem) i panel – np. „POTA /P”: profil parku,
  IC-705, panel POTA.
- **Zapisane filtry dziennika**: nazwane zestawy (pasmo, emisja, okres, QSL) z warunkami dodatkowymi – kraj,
  mój znak, komentarz, numer POTA/SOTA/WWFF/IOTA.

### Poprawione
- **LoTW**: „Final Status: Command Syntax Error (10)” – TQSL dostaje przełączniki w kolejności z dokumentacji
  (plik na końcu, `-a compliant`), a brak lokalizacji stacji jest zgłaszany przed uruchomieniem TQSL.
  Ścieżka do TQSL pokazuje samą aplikację `tqsl.app` (jak RUMlog), nie plik w środku pakietu.
- **Pomiar SWR**: przy nośnej z tonem radio przechodziło w DATA i dawało 0 W, gdy źródłem modulacji DATA nie był USB –
  stąd domyślna nośna FM.
- **Szczyt S-metra** nie skacze: po czasie przytrzymania wskazówka opada płynnie zamiast przeskakiwać na bieżący odczyt.
- **„Jak mnie słychać”**: mapa środkuje się na własnym QTH (wcześniej na Pacyfiku); *Cały świat* też wokół QTH.
- Dziennik w oknie głównym ma co najmniej kilka widocznych wierszy (mniej miejsca dla panelu dolnego w małym oknie).
- **Wodospad FT8/FT4** wrócił (jak w FT710Control): po otwarciu panelu FT8 dziennik na środku okna ustępuje miejsca
  dużemu wodospadowi, a wraca po wybraniu innego panelu. Przełącznik *Wodospad*: na środku / w panelu (nad listami,
  z regulowaną wysokością) / ukryty. Kliknięcie – częstotliwość odbioru, prawy przycisk albo Shift – nadawania.
- **Układ okna**: formularz (z siatką DX Stats) nie nachodzi już na pasek radia ani na panel dolny – wysokości są
  mierzone na bieżąco, panel dostaje tylko wolne miejsce, a gdy go brak, pojawiają się suwaki.
- **„Jak mnie słychać” – czytelność**: ciemna mapa z wyciszonymi nazwami (albo satelita do wyboru), kropki i linie
  w kolorze siły sygnału (SNR) albo pasma, grubsze linie, znaki na ciemnych plakietkach, ciemne dymki. Pasmo 2 m
  ma kolor fioletowy zamiast białego. Przyciski **+ / − / widok startowy** i przybliżanie kółkiem myszy.
- Strona nocna na mapach („Jak mnie słychać”, Propagacja) bez ciemnych pionowych pasów na łączeniach części; noc
  wyraźniejsza na mapie satelitarnej.

## 0.9.2 – 2026-12-02

Pierwsze publiczne wydanie (beta).

### Dodane
- **Szybki wybór audio** na pasku narzędzi i **audio zapamiętane dla radia** – przy dwóch radiostacjach dźwięk
  przełącza się razem z radiem.
- „Jak mnie słychać”: **znaki przy kropkach** i przycisk **Cały świat** (mapę można oddalić do całej Ziemi).
- Częstotliwość wyśrodkowana nad polem wpisu; **grubość cyfr** do wyboru (Konfiguracja → Program).
- Sterowniki i katalog radiostacji na podstawie **CAT2RIG** (SP5XTF):
  - binarny CAT **Yaesu FT-817/818, FT-857, FT-897** (częstotliwość, tryb, S-metr, moc, PTT),
  - nowe modele: Yaesu FTDX1200, FT-2000, FT-950; Icom IC-7200, IC-7410, IC-746PRO, IC-756PROIII, IC-718;
    Xiegu G90, X6100, X5105, X108G; Elecraft K2; QRP Labs QDX/QCX/QMX; (tr)uSDX,
  - 8-cyfrowa częstotliwość dla FTDX5000/3000/1200, FT-2000, FT-950, FT-450 (wcześniej strojenie nie działało),
  - ustawienia portu: bity stopu (Yaesu: 2) i RTS/CTS (Yaesu z „CAT RTS”), otwieranie portu na wyłączność
    z komunikatem „port zajęty”,
  - Icom: PTT przez CI-V tylko w radiach, które je mają, miernik mocy wg modelu, kalibracje S-metra i mocy z Hamlib,
    przejście z pamięci na VFO przed zmianą częstotliwości, pomijanie ramek z kolizją CI-V.
- **Wbudowany Hamlib**: biblioteka `libhamlib` dołączana do aplikacji i wczytywana przez `dlopen` – ponad 300
  radiostacji Hamlib bez osobnego programu `rigctld`. Wyszukiwarka modeli w oknie Radiostacje, częstotliwość, tryb,
  PTT, S-metr, moc, SWR, moc nadajnika, tuner, VFO, MAIN/SUB i klucz CW – o ile radio podaje je przez Hamlib.
  `build_app.sh` buduje Hamlib 4.7.2 (`scripts/build_hamlib.sh`, za CAT2RIG); `SKIP_HAMLIB=1` – bez niego.
- Sterownik **rigctld** używa zwykłego protokołu rigctl – działa z Hamlib `rigctld` i z **CAT2RIG**, więc jedno
  radio może obsługiwać równocześnie QSO Studio i WSJT-X/JTDX.
- Oznaczenie ✓ przy modelach sprawdzonych przy prawdziwym radiu (FT-710, IC-9700, IC-706MKIIG).
- Przycisk **⇅ MAIN ⇄ SUB** – zamiana pasm odbiorników (IC-9700/9100/910H/7610: `07 B0`, FTDX101: `SV`,
  Elecraft: A/B, Hamlib: `XCHG`). W IC-9700 nadaje tylko MAIN.
- Nowa ikona programu: większy rysunek wypełniający całą ikonę. Na macOS 26 (Tahoe) ikona w formacie Icon Composer
  (`Design/AppIcon.icon`, kompilowana przez Xcode 26 do `Assets.car`) – bez szarej ramki, którą Tahoe dodaje
  starym ikonom; na macOS 13–15 klasyczna `AppIcon.icns`.
- Automatyczne pobieranie bazy krajów `cty.dat` przy pierwszym uruchomieniu i co 14 dni.

### Poprawione
- **Mapa nocy** („Jak mnie słychać”, Propagacja): strona nocna rysowała się jako ukośny pas przez całą mapę.
- **Mały ekran**: gdy okno jest mniejsze niż treść, pojawiają się suwaki (wcześniej treść była ucinana z boków).
- **Formularz**: emisja na równi z polem częstotliwości, przyciski w rzędzie czasu na jednej linii (bez „schodków”).
- **„Szukaj w QRZ”** pobiera dane stacji ponownie (wcześniej przy pokazanej stacji nic się nie działo).
- **Widmo audio**: wodospad rośnie razem z panelem.
- Zmiana trybu (np. DATA-U dla FT8) nie jest cofana przez spóźniony odczyt z radia.
- **Icom: jedna ramka CI-V naraz** z czekaniem na odpowiedź (jak w CAT2RIG). Wysyłanie kilku ramek naraz radio
  gubiło – połączenie „zawieszało się” (IC-9700), a odczyty mocy i SWR nie przychodziły (IC-7300MK2).
- **Import i eksport ADIF z menu bocznego** – okno wyboru pliku zamykało się od razu.
- **LoTW**: wybór programu TQSL wskazuje `tqsl.app` (bez wchodzenia do środka pakietu), lokalizacje stacji do wyboru
  z TQSL (*Z TQSL*).
- **Club Log i HRDLog**: przycisk *Test* sprawdza wpisane dane i połączenie z serwerem.
- **Zawody**: duże pola wpisu i czytelniejszy wynik, jak w formularzu nowej łączności.
- Panel TX: przy nadawaniu bez mocy (np. sam PTT w SSB) zamiast pustego SWR – „brak mocy” z wyjaśnieniem.
- Środek okna zawsze mieści się na ekranie (panel dolny maks. 40 % wysokości, dziennik się kurczy).
- Płynne przeciąganie uchwytów dolnego panelu i karty stacji (bez „trzęsienia”).
- Ramka informacji o stacji nie zmienia wysokości co sekundę.
- Nazwa programu w raportach PSKReporter i w nagłówku plików Cabrillo.
- Opisy w panelu CW i Audio dopasowane do wielu radiostacji (bez odniesień tylko do FT-710 i pracy zdalnej).

## 0.9.1 – 2026-12-01

### Dodane
- Formularz nowej łączności w stylu QLog: duży znak i raporty, czas UTC z odliczaniem, ramka informacji o stacji
  (flaga, kraj, strefy, odległość i azymut, czas lokalny, „Nowa stacja” / „Pracowana”), filtr dziennika po znaku.
- Częstotliwość na środku paska radia z większym polem wpisu.
- S-metr: druga wskazówka szczytu, przytrzymanie 1–5 s albo do naciśnięcia PTT (sesje RGR); SWR na mierniku.
- Klawisz PTT (spacja, `, F1–F12), przytrzymanie albo przełączanie.
- Tuner: włącz/wyłącz i strojenie. VFO A/B, odbiorniki MAIN/SUB.
- Zdjęcie stacji z QRZ/HamQTH z podglądem. Karta stacji z mapą o zmiennej szerokości.
- Icom IC-7300MK2 (CI-V B6). Diagnostyka w Dzienniku CAT, w tym błędny adres CI-V.

### Poprawione
- Połączone radio bez odczytu nie pokazuje już częstotliwości ręcznej jako odczytu z radia.
- Podgląd zdjęcia w pełnym rozmiarze.

## 0.9.0 – 2026-12-01

- Zmiana nazwy z **MacLogger** na **QSO Studio**. Dane, ustawienia i hasła przenoszą się automatycznie
  z MacLoggera albo FT710Control.

## 0.1.0 (MacLogger) – 2026-11-30

- Wydzielenie z FT710Control: dziennik z usługami jako pierwsze okno, obsługa wielu radiostacji (Yaesu, Kenwood,
  Elecraft, Icom CI-V, Hamlib), pasma do 23 cm, układ z paskiem bocznym i panelem funkcji, S-metr i miernik mocy,
  DX Cluster, POTA, alerty, audio, FT8/FT4, CW, RTTY, PSK, SSTV, zawody, pomiar SWR, propagacja, „Jak mnie słychać”.
