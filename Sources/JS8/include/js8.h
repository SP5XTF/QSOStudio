// JS8 - dekoder i koder emisji JS8 (JS8Call) dla QSO Studio.
//
// Napisany w C na podstawie JS8Call (https://github.com/js8call/js8call, GPL-3.0; (C) 2018 Jordan Sherer KN4CRD,
// (C) 2025 Allan Bazinet W6BAZ; warstwa fizyczna wywodzi się z WSJT-X, (C) Joe Taylor K1JT i współautorzy).
//
// Czym JS8 różni się od FT8, które obsługuje ft8_lib (moduł FTX):
//  - kod LDPC (174,87) z CRC-12 zamiast (174,91) z CRC-14, inna macierz;
//  - tony bez kodu Graya, a bity parzystości są przed bitami wiadomości;
//  - 72 bity treści + 3 bity rodzaju ramki; długi tekst to kilka ramek w kolejnych cyklach;
//  - pięć prędkości; wszystkie poza Normal mają trzy różne tablice Costasa zamiast jednej powtórzonej;
//  - zwykłe FSK bez wygładzania Gaussa.
#ifndef JS8_H
#define JS8_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define JS8_SAMPLE_RATE 12000
#define JS8_NUM_TONES 79

/// Prędkości - numery takie jak w JS8Call.
enum { JS8_NORMAL = 0, JS8_FAST = 1, JS8_TURBO = 2, JS8_SLOW = 4, JS8_ULTRA = 8 };

/// Bity rodzaju ramki (nadawane razem z treścią).
enum { JS8_FLAG_FIRST = 1, JS8_FLAG_LAST = 2, JS8_FLAG_DATA = 4 };

/// Co zawiera ramka.
enum {
    JS8_KIND_UNKNOWN = 0,
    JS8_KIND_HEARTBEAT,            // „ZNAK: @HB HEARTBEAT KO02”
    JS8_KIND_CQ,                   // „ZNAK: @ALLCALL CQ CQ CQ KO02”
    JS8_KIND_COMPOUND,             // sam znak złożony - nadawca następnej ramki
    JS8_KIND_COMPOUND_DIRECTED,    // znak złożony adresata z poleceniem
    JS8_KIND_DIRECTED,             // „ZNAK: ZNAK POLECENIE”
    JS8_KIND_DATA                  // tekst
};

typedef struct {
    char frame[13];      // 12 znaków po 6 bitów - surowa treść ramki
    int flags;           // JS8_FLAG_…
    int kind;            // JS8_KIND_…
    char text[512];      // treść czytelna, UTF-8; odstęp na końcu jest częścią treści
    char from[16];       // nadawca, gdy ramka go podaje („<....>” = znak w osobnej ramce)
    char to[16];         // adresat albo grupa (@ALLCALL, @HB…)
    char command[20];    // polecenie bez odstępów, np. „SNR”, „HEARTBEAT SNR”
    char grid[5];        // lokator z ramki HB, CQ albo ze znaku złożonego
    int has_report;      // 1 = report zawiera raport podany w treści
    int report;          // dB
} js8_message_t;

typedef struct {
    js8_message_t message;
    int speed;
    float snr;           // dB w paśmie 2500 Hz, skala jak w FT8 (JS8Call pokazuje mniej: w Normal o ok. 7 dB)
    float dt;            // s względem nominalnego początku nadawania
    float freq;          // Hz, ton 0
    float quality;       // 1 = bez poprawionych bitów; poniżej JS8_LOW_QUALITY dekod jest niepewny
} js8_result_t;

#define JS8_LOW_QUALITY 0.17f

/// Długość cyklu w sekundach (30, 15, 10, 6 albo 4); 0 = nieznana prędkość.
int js8_period(int speed);
/// Próbek na symbol przy 12 kHz.
int js8_symbol_samples(int speed);
/// Opóźnienie początku nadawania względem początku cyklu, s.
float js8_start_delay(int speed);

/// Dekoduje jeden cykl. samples: mono, 12 kHz, od początku cyklu (UTC). passes: 1..4 przebiegi z odejmowaniem.
/// Zwraca liczbę wyników zapisanych w out. Nie używa stanu globalnego - można wołać z różnych wątków.
int js8_decode(const float *samples, int num_samples, int speed, int f_min, int f_max, int passes,
               js8_result_t *out, int max_out);

/// Rozpakowuje ramkę (12 znaków) z bitami rodzaju. Zwraca 0, gdy treści nie da się odczytać.
int js8_unpack(const char *frame, int flags, js8_message_t *out);

/// Tony (79) ramki. Zwraca 0 przy nieprawidłowym znaku lub prędkości.
int js8_encode_frame(const char *frame, int flags, int speed, uint8_t *tones);

#ifdef __cplusplus
}
#endif

#endif
