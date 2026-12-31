# Licencje komponentów zewnętrznych / Third-party licences

QSO Studio jest wydany na licencji GNU GPL v3.0 (plik LICENSE). Poniższe komponenty mają licencje
zgodne z GPL-3 (BSD, MIT, Apache 2.0, LGPL 2.1). Aplikacja w obrazie .dmg zawiera biblioteki FTDI D2XX i LibFT4222
(skop RF FT-710; licencja FTDI, opis niżej) – na podstawie dodatkowego zezwolenia do GPL-3 (sekcja „Wyjątek GPL-3”).

QSO Studio is released under the GNU GPL v3.0 (LICENSE file). The components below have licences
compatible with GPL-3 (BSD, MIT, Apache 2.0, LGPL 2.1). The application in the .dmg image includes the FTDI D2XX and
LibFT4222 libraries (FT-710 RF scope; FTDI licence, see below) – under an additional permission to GPL-3 (section "GPL-3 exception").

## RNNoise (Xiph.Org) – redukcja szumu siecią neuronową (poziom „AI”)

Źródło: https://github.com/xiph/rnnoise, wydanie v0.1.1, kod w `Sources/RNNoise` (jedyna zmiana: w `src/rnn.c` dwie linie `*(int*)0=0;` zamienione na `__builtin_trap();` – opis w `Sources/RNNoise/README.txt`)
(dołączone pliki: `denoise.c`, `rnn.c`, `rnn_data.c`, `pitch.c`, `kiss_fft.c`, `celt_lpc.c` i ich nagłówki).
Licencja BSD (3-klauzulowa):

```
Copyright (c) 2017, Mozilla
Copyright (c) 2007-2017, Jean-Marc Valin
Copyright (c) 2005-2017, Xiph.Org Foundation
Copyright (c) 2003-2004, Mark Borgerding

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions
are met:

- Redistributions of source code must retain the above copyright
notice, this list of conditions and the following disclaimer.

- Redistributions in binary form must reproduce the above copyright
notice, this list of conditions and the following disclaimer in the
documentation and/or other materials provided with the distribution.

- Neither the name of the Xiph.Org Foundation nor the names of its
contributors may be used to endorse or promote products derived from
this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
``AS IS'' AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
A PARTICULAR PURPOSE ARE DISCLAIMED.  IN NO EVENT SHALL THE FOUNDATION
OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT
LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY
THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```


---

## libspecbleach (Luciano Dato) – poziom NR4 redukcji szumu

Źródło: https://github.com/lucianodato/libspecbleach, wydanie v0.5.0, kod bez zmian w `Sources/SpecBleach/src` i
`Sources/SpecBleach/include`. Copyright 2022 Luciano Dato. Licencja: GNU Lesser General Public License 2.1 lub nowsza,
pełny tekst w `Sources/SpecBleach/COPYING`.

Biblioteka zawiera PFFFT (https://github.com/marton78/pffft), kod w `Sources/SpecBleach/pffft`:

```
Copyright (c) 2020  Dario Mambro ( dario.mambro@gmail.com )
Copyright (c) 2019  Hayati Ayguen ( h_ayguen@web.de )
Copyright (c) 2013  Julien Pommier ( pommier@modartt.com )

Copyright (c) 2004 the University Corporation for Atmospheric
Research ("UCAR"). All rights reserved. Developed by NCAR's
Computational and Information Systems Laboratory, UCAR,
www.cisl.ucar.edu.

Redistribution and use of the Software in source and binary forms,
with or without modification, is permitted provided that the
following conditions are met:

- Neither the names of NCAR's Computational and Information Systems
Laboratory, the University Corporation for Atmospheric Research,
nor the names of its sponsors or contributors may be used to
endorse or promote products derived from this Software without
specific prior written permission.  

- Redistributions of source code must retain the above copyright
notices, this list of conditions, and the disclaimer below.

- Redistributions in binary form must reproduce the above copyright
notice, this list of conditions, and the disclaimer below in the
documentation and/or other materials provided with the
distribution.

THIS SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
EXPRESS OR IMPLIED, INCLUDING, BUT NOT LIMITED TO THE WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
NONINFRINGEMENT. IN NO EVENT SHALL THE CONTRIBUTORS OR COPYRIGHT
HOLDERS BE LIABLE FOR ANY CLAIM, INDIRECT, INCIDENTAL, SPECIAL,
EXEMPLARY, OR CONSEQUENTIAL DAMAGES OR OTHER LIABILITY, WHETHER IN AN
ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS WITH THE
SOFTWARE.
```

Filtry SNB, BIN i blokada szumów (`Sources/QSOStudio/ReceiveFilters.swift`) działają podobnie jak w Thetis, ale napisano je
od nowa na podstawie publikacji; nie ma w nich kodu Thetis ani WDSP.

---

## JS8Call (Jordan Sherer KN4CRD, Allan Bazinet W6BAZ) – dekoder JS8 (zakładka JS8)

Źródło: https://github.com/js8call/js8call (commit a7ff1be, 5.12.2025). Kod w `Sources/JS8` napisano w C na podstawie
JS8Call: metoda dekodowania, macierz LDPC, tablice Costasa, format ramek i słownik kompresji tekstu JSC. Składanie
wiadomości z ramek (`Sources/QSOStudio/JS8Messages.swift`) trzyma się tych samych zasad. Warstwa fizyczna JS8Call wywodzi się
z WSJT-X, © Joe Taylor K1JT i współautorzy. Nagranie `Tests/Linux/js8/onair.wav` pochodzi z tego samego repozytorium.

Copyright (C) 2018 Jordan Sherer KN4CRD, (C) 2025 Allan Bazinet W6BAZ.
Licencja: GNU General Public License v3.0 – ta sama co QSO Studio, pełny tekst w pliku `LICENSE`.

---

## ft8_lib (Kārlis Goba YL3JG) – kodowanie i dekodowanie FT8/FT4 (zakładka FT8/FT4)

Źródło: https://github.com/kgoba/ft8_lib (commit 9fec6ca, 24.08.2025), kod w `Sources/FTX/src`
(katalogi `ft8/`, `fft/`, pliki `common/monitor.*`, `common/common.h`; bez programów demonstracyjnych
i bez katalogu `ft4_ft8_public`). Jedyna zmiana: w `common/monitor.c` poziom komunikatów `LOG_ERROR`
zamiast `LOG_INFO` – opis w `Sources/FTX/README.txt`. Warstwa `Sources/FTX/src/ftxw.c` (odejmowanie
sygnałów, SNR, tablica skrótów znaków, synteza GFSK) jest częścią QSO Studio.
Licencja MIT:

```
MIT License

Copyright (c) 2018 Kārlis Goba

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

Pliki `fft/kiss_fft*` w ft8_lib pochodzą z KISS FFT (https://github.com/mborgerding/kissfft):
Copyright (c) 2003-2010, Mark Borgerding. All rights reserved. Licencja BSD (3-klauzulowa),
SPDX-License-Identifier: BSD-3-Clause – te same warunki co przy RNNoise powyżej.

Protokoły FT8 i FT4 opracowali Joe Taylor K1JT, Steve Franke K9AN i Bill Somerville G4WJS (projekt WSJT-X);
QSO Studio nie zawiera kodu WSJT-X.

## CAT2RIG (Tomasz SP5XTF) – katalog radiostacji i szczegóły protokołów CAT

Źródło: https://github.com/SP5XTF/CAT2RIG (wersja 1.7.1). Na podstawie CAT2RIG w QSO Studio są: sterownik
binarnego CAT Yaesu FT-817/818/857/897 (przepisany na model sterowników QSO Studio), lista modeli z adresami CI-V,
prędkościami i liczbą cyfr częstotliwości Yaesu, kalibracje S-metra i miernika mocy Icom (pochodzące z Hamlib 4.7),
przejście Icom z pamięci na VFO przed zmianą częstotliwości, pomijanie ramek z kolizją CI-V, ustawienia portu
(2 bity stopu, RTS/CTS) i otwieranie portu na wyłączność. Licencja MIT:

    MIT License

    Copyright (c) 2026 Tomasz SP5XTF

    Permission is hereby granted, free of charge, to any person obtaining a copy
    of this software and associated documentation files (the "Software"), to deal
    in the Software without restriction, including without limitation the rights
    to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
    copies of the Software, and to permit persons to whom the Software is
    furnished to do so, subject to the following conditions:

    The above copyright notice and this permission notice shall be included in all
    copies or substantial portions of the Software.

    THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
    IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
    FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
    AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
    LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
    OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
    SOFTWARE.

## Hamlib – wbudowany sterownik radiostacji (LGPL 2.1)

Źródło: https://github.com/Hamlib/Hamlib, wydanie 4.7.2 (bez zmian). Biblioteka `libhamlib.4.dylib` nie jest częścią
repozytorium – `scripts/build_hamlib.sh` pobiera oficjalne źródła (z kontrolą SHA-256) i buduje ją, a `build_app.sh`
dołącza ją do `QSO Studio.app/Contents/Frameworks` jako osobną, wymienialną bibliotekę wczytywaną przez `dlopen`,
z tekstem licencji i informacją o źródłach w `Contents/Resources/Hamlib`. Można ją zastąpić własną kompilacją Hamlib 4.x.

    Hamlib – © the Hamlib Group and contributors (https://hamlib.github.io)
    GNU Lesser General Public License 2.1 – https://www.gnu.org/licenses/old-licenses/lgpl-2.1.html

Kod ładujący bibliotekę i sterownik (`Sources/QSOStudio/Hamlib.swift`, `scripts/build_hamlib.sh`) powstał na podstawie
CAT2RIG (licencja MIT, opis wyżej).

## wfview i n1mm-scope-bridge – opis okna w ramce skopu FT-710

Znaczenie pól w `Sources/QSOStudio/FT710ScopeFrame.swift` (span w młodszych 4 bitach, początek okna w CURSOR i FIX,
znacznik nadawania) i zasada potwierdzania okna drugą ramką pochodzą z projektów:
https://github.com/wf-group/wfview i https://github.com/Reid-n0rc/n1mm-scope-bridge

    wfview is copyright 2017-2026 Elliott H. Liggett (W6EL) and Phil Taylor (M0VSE)
    n1mm-scope-bridge: Copyright 2026 Reid Crowe, N0RC
    GNU General Public License v3.0 (treść w pliku LICENSE)

Zmiany względem oryginałów: kod napisany od nowa w Swifcie.

## RigControl Web – protokół skopu FT-710

Pliki `FT4222ScopeReader.swift` i `FT4222Library.swift` zawierają kod przeniesiony na Swift
z pliku `ft4222-scope-reader.c` projektu RigControl Web:
https://github.com/jbdubbs/Rig-Control-Web

    Copyright 2026 Jason Weisberger NT0Y
    Licensed under the Apache License, Version 2.0

Zmiany względem oryginału: przepisanie z C na Swift, wątek zamiast osobnego procesu,
zdarzenia zamiast NDJSON na stdout, ograniczenie liczby ponownych otwarć urządzenia,
wyszukiwanie biblioteki w typowych katalogach macOS i wsparcie osobnej libftd2xx.dylib.

                                 Apache License
                           Version 2.0, January 2004
                        http://www.apache.org/licenses/

   TERMS AND CONDITIONS FOR USE, REPRODUCTION, AND DISTRIBUTION

   1. Definitions.

      "License" shall mean the terms and conditions for use, reproduction,
      and distribution as defined by Sections 1 through 9 of this document.

      "Licensor" shall mean the copyright owner or entity authorized by
      the copyright owner that is granting the License.

      "Legal Entity" shall mean the union of the acting entity and all
      other entities that control, are controlled by, or are under common
      control with that entity. For the purposes of this definition,
      "control" means (i) the power, direct or indirect, to cause the
      direction or management of such entity, whether by contract or
      otherwise, or (ii) ownership of fifty percent (50%) or more of the
      outstanding shares, or (iii) beneficial ownership of such entity.

      "You" (or "Your") shall mean an individual or Legal Entity
      exercising permissions granted by this License.

      "Source" form shall mean the preferred form for making modifications,
      including but not limited to software source code, documentation
      source, and configuration files.

      "Object" form shall mean any form resulting from mechanical
      transformation or translation of a Source form, including but
      not limited to compiled object code, generated documentation,
      and conversions to other media types.

      "Work" shall mean the work of authorship made available under
      the License, as indicated by a copyright notice that is included in
      or attached to the work (an example is provided in the Appendix below).

      "Derivative Works" shall mean any work, whether in Source or Object
      form, that is based on (or derived from) the Work and for which the
      editorial revisions, annotations, elaborations, or other modifications
      represent, as a whole, an original work of authorship. For the purposes
      of this License, Derivative Works shall not include works that remain
      separable from, or merely link (or bind by name) to the interfaces of,
      the Work and Derivative Works thereof.

      "Contribution" shall mean, as submitted to the Licensor for inclusion
      in the Work by the copyright owner or by an individual or Legal Entity
      authorized to submit on behalf of the copyright owner. For the purposes
      of this definition, "submitted" means any form of electronic, verbal,
      or written communication sent to the Licensor or its representatives,
      including but not limited to communication on electronic mailing lists,
      source code control systems, and issue tracking systems that are managed
      by, or on behalf of, the Licensor for the purpose of discussing and
      improving the Work, but excluding communication that is conspicuously
      marked or otherwise designated in writing by the copyright owner as
      "Not a Contribution."

      "Contributor" shall mean Licensor and any Legal Entity on behalf of
      whom a Contribution has been received by the Licensor and subsequently
      incorporated within the Work.

   2. Grant of Copyright License. Subject to the terms and conditions of
      this License, each Contributor hereby grants to You a perpetual,
      worldwide, non-exclusive, no-charge, royalty-free, irrevocable
      copyright license to reproduce, prepare Derivative Works of,
      publicly display, publicly perform, sublicense, and distribute the
      Work and such Derivative Works in Source or Object form.

   3. Grant of Patent License. Subject to the terms and conditions of
      this License, each Contributor hereby grants to You a perpetual,
      worldwide, non-exclusive, no-charge, royalty-free, irrevocable
      (except as stated in this section) patent license to make, have made,
      use, offer to sell, sell, import, and otherwise transfer the Work,
      where such license applies only to those patent claims licensable
      by such Contributor that are necessarily infringed by their
      Contribution(s) alone or by combination of their Contribution(s)
      with the Work to which such Contribution(s) was submitted. If You
      institute patent litigation against any entity (including a cross-claim
      or counterclaim in a lawsuit) alleging that the Work or any Derivative
      Work thereof constitutes direct or contributory patent infringement,
      then any patent licenses granted to You under this License for that
      Work shall terminate as of the date such litigation is filed.

   4. Redistribution. You may reproduce and distribute copies of the
      Work or Derivative Works thereof in any medium, with or without
      modifications, and in Source or Object form, provided that You
      meet the following conditions:

      (a) You must give any other recipients of the Work or Derivative
          Works a copy of this License; and

      (b) You must cause any modified files to carry prominent notices
          stating that You changed the files; and

      (c) You must retain, in the Source form of any Derivative Works
          that You distribute, all copyright, patent, trademark, and
          attribution notices from the Source form of the Work,
          excluding those notices that do not pertain to any part of
          the Derivative Works; and

      (d) If the Work includes a "NOTICE" text file as part of its
          distribution, You must include a readable copy of the
          attribution notices contained within such NOTICE file, in
          at least one of the following places: within a NOTICE text
          file distributed as part of the Derivative Works; within
          the Source form or documentation, if provided along with the
          Derivative Works; or, within a display generated by the
          Derivative Works, if and wherever such third-party notices
          normally appear. The contents of the NOTICE file are for
          informational purposes only and do not modify the License.
          You may add Your own attribution notices within Derivative
          Works that You distribute, alongside or as an addendum to
          the NOTICE text from the Work, provided that such additional
          attribution notices cannot be construed as modifying the License.

      You may add Your own license statement for Your modifications and
      may provide additional grant of rights to use, copy, modify, merge,
      publish, distribute, sublicense, and/or sell copies of the Work,
      and to permit persons to whom the Work is furnished to do so,
      subject to the following conditions.

   5. Submission of Contributions. Unless You explicitly state otherwise,
      any Contribution intentionally submitted for inclusion in the Work
      by You to the Licensor shall be under the terms and conditions of
      this License, without any additional terms or conditions.
      Notwithstanding the above, nothing herein shall supersede or modify
      the terms of any separate license agreement you may have executed
      with Licensor regarding such Contributions.

   6. Trademarks. This License does not grant permission to use the trade
      names, trademarks, service marks, or product names of the Licensor,
      except as required for reasonable and customary use in describing the
      origin of the Work and reproducing the content of the NOTICE file.

   7. Disclaimer of Warranty. Unless required by applicable law or
      agreed to in writing, Licensor provides the Work (and each
      Contributor provides its Contributions) on an "AS IS" BASIS,
      WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or
      implied, including, without limitation, any warranties or conditions
      of TITLE, NONINFRINGEMENT, MERCHANTABILITY, or FITNESS FOR A
      PARTICULAR PURPOSE. You are solely responsible for determining the
      appropriateness of using or reproducing the Work and assume any
      risks associated with Your exercise of permissions under this License.

   8. Limitation of Liability. In no event and under no legal theory,
      whether in tort (including negligence), contract, or otherwise,
      unless required by applicable law (such as deliberate and grossly
      negligent acts) or agreed to in writing, shall any Contributor be
      liable to You for damages, including any direct, indirect, special,
      incidental, or exemplary damages of any character arising as a
      result of this License or out of the use or inability to use the
      Work (including but not limited to damages for loss of goodwill,
      work stoppage, computer failure or malfunction, or all other
      commercial damages or losses), even if such Contributor has been
      advised of the possibility of such damages.

   9. Accepting Warranty or Liability. While redistributing the Work or
      Derivative Works thereof, You may choose to offer, and charge a fee
      for, acceptance of support, warranty, indemnity, or other liability
      obligations and/or rights consistent with this License. However,
      in accepting such obligations, You may act only on Your own behalf
      and on Your sole responsibility, not on behalf of any other
      Contributor, and only if You agree to indemnify, defend, and hold
      each Contributor harmless for any liability incurred by, or claims
      asserted against, such Contributor by reason of your accepting any
      such warranty or additional liability.

   END OF TERMS AND CONDITIONS

## FTDI D2XX i LibFT4222 – skop RF (układ FT4222 w FT-710)

Aplikacja w obrazie .dmg zawiera biblioteki libftd2xx.dylib (D2XX) i libft4222.dylib (LibFT4222)
firmy Future Technology Devices International Limited (FTDI), bez zmian w ich kodzie (zmienione są
tylko ścieżki ładowania wewnątrz aplikacji). Kod źródłowy QSO Studio (repozytorium) ich nie zawiera.

    Copyright © Future Technology Devices International Limited
    Licence terms: https://ftdichip.com/driver-licence-terms-details/

Biblioteki mogą być używane wyłącznie z oryginalnymi układami FTDI („Genuine FTDI Components”) –
w tym programie z układem FT4222 radia Yaesu FT-710. Oprogramowanie FTDI jest dostarczane „tak jak jest”.

FTDI wyraziło zgodę na dołączenie bibliotek do FT-710 Control (e-mail, 18.11.2026), z którego wydzielono
QSO Studio, pod warunkiem dołączenia warunków licencji: pełny tekst licencji FTDI jest w aplikacji obok bibliotek
(Contents/Frameworks/FTDI-Driver-Licence.txt) i w obrazie .dmg (plik „Licencja FTDI - FTDI Licence.txt”).
Najnowsze wersje bibliotek: ftdichip.com.

FTDI has given permission to include the libraries with FT-710 Control (e-mail, 18 Nov 2026), from which
QSO Studio was derived, on condition that the licence terms are included: the full FTDI licence text is inside the application next to the
libraries and in the .dmg image. The latest library versions are available at ftdichip.com.

The application in the .dmg image includes the FTDI libraries libftd2xx.dylib (D2XX) and
libft4222.dylib (LibFT4222), unmodified (only their load paths inside the application are changed).
They may be used only with Genuine FTDI Components – here the FT4222 chip of the Yaesu FT-710.
The QSO Studio source code (repository) does not contain them.

## Wyjątek GPL-3 / GPL-3 exception

Dodatkowe zezwolenie na podstawie sekcji 7 licencji GNU GPL w wersji 3: jeśli zmodyfikujesz ten
program albo dowolne dzieło nim objęte, łącząc je lub zestawiając z bibliotekami FTDI D2XX i LibFT4222
(albo ich zmodyfikowanymi wersjami), zawierającymi części objęte licencją FTDI, licencjodawcy tego
programu udzielają Ci dodatkowego zezwolenia na przekazywanie tak powstałego dzieła.

Additional permission under GNU GPL version 3 section 7: If you modify this Program, or any covered
work, by linking or combining it with the FTDI D2XX and LibFT4222 libraries (or a modified version of
those libraries), containing parts covered by the terms of the FTDI Driver Licence, the licensors of
this Program grant you additional permission to convey the resulting work.

## Dane satelitów / Satellite data

- Orbity (TLE): CelesTrak (https://celestrak.org), grupa „amateur” – pobierane przez program.
- Nadajniki, przemienniki i transpondery: SatNOGS DB (https://db.satnogs.org), Libre Space Foundation –
  dane na licencji CC BY-SA 4.0 (pobierane przez program, nie są częścią kodu).
- Propagator SGP4 (`SatelliteOrbit.swift`): własna implementacja w Swifcie według opublikowanego algorytmu
  (Vallado, Crawford, Hujsak, Kelso, „Revisiting Spacetrack Report #3”, AIAA 2006-6753).

Orbits (TLE): CelesTrak. Transmitters: SatNOGS DB, Libre Space Foundation, CC BY-SA 4.0 (downloaded at run time).
SGP4: own Swift implementation of the published algorithm (Vallado et al., AIAA 2006-6753).

## Dane przemienników

- **przemienniki.net** – baza przemienników w Polsce; eksport RXF używany za zgodą administratora (SQ5LWN).
  Dane należą do przemienniki.net i ich współtwórców.
- **HearHam** (hearham.com) – lista przemienników z całego świata, udostępniana bezpłatnie do użycia
  w aplikacjach (JSON API).
- Pliki importowane przez użytkownika (CHIRP CSV, KML, GPX) – na zasadach ich źródła; RepeaterBook nie jest
  pobierany automatycznie (jego API wymaga zgody i tokena).
