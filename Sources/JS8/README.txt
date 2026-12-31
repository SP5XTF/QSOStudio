JS8 - dekoder i koder emisji JS8 (JS8Call) w C, licencja GPL-3.0 (jak całe QSO Studio).

Na podstawie JS8Call, https://github.com/js8call/js8call, commit a7ff1be0b389d287fdc56e2ea0d06962aa68127d (5.12.2025):
macierz LDPC (174,87), CRC-12, tablice Costasa, sposób synchronizacji i odejmowania sygnałów, pakowanie ramek, słownik JSC.
Warstwa fizyczna JS8Call wywodzi się z WSJT-X.

  include/js8.h        interfejs
  src/js8.c            synchronizacja, demodulacja, LDPC, SNR, koder tonów
  src/js8_message.c    treść ramek (HB, CQ, znaki, polecenia, tekst)
  src/js8_tables.h     tablice przepisane z JS8Call
  src/js8_words.c      słownik kompresji JSC (262 144 wpisy, zwykły tekst rozdzielony tabulatorami)

FFT: kiss_fft z modułu FTX. Dekoder nie ma stanu globalnego.

SNR: skala jak w FT8 (szum w 2500 Hz), skalibrowana sygnałami o znanym poziomie. JS8Call pokazuje mniej: Slow o ok. 5 dB,
Normal 7, Fast 11, Turbo 16, Ultra 18 (poprawki w tablicy speeds[] w js8.c).

Testy: Tests/Linux/js8 (wzorce z oryginalnego kodera i nagranie z pasma z JS8Call).
