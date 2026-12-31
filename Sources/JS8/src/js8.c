// JS8 - warstwa fizyczna: synchronizacja, LDPC (174,87), CRC-12, odejmowanie sygnałów (opis w include/js8.h).
// Metoda i progi za JS8Call (JS8.cpp, GPL-3.0). Różnice względem oryginału: kiss_fft zamiast FFTW, poziom szumu
// interpolowany między węzłami zamiast wielomianu, a sygnał spóźniony jest czytany do końca nagrania.
#include "js8.h"
#include "js8_tables.h"

#include <fft/kiss_fftr.h>

#include <math.h>
#include <stdbool.h>
#include <stdlib.h>
#include <string.h>

#define N_BITS 174
#define N_INFO 87                 // 72 bity treści + 3 bity rodzaju + CRC-12
#define N_CHECK 87
#define N_DATA 58                 // symboli danych
#define MAX_ROW 7                 // najwięcej bitów w jednym równaniu kontrolnym
#define TAU 6.283185307179586

#define SYNC_MIN 1.5f             // próg wstępnej synchronizacji (względem 40. percentyla)
#define MAX_CAND 300
#define TIME_OSR 4                // kroków spektrogramu na symbol
#ifndef RETRY_HITS
#define RETRY_HITS 9              // tyle zgodnych symboli synchronizacji, żeby próbować obok szczytu
#endif
#define BP_ITERATIONS 30
#define FILTER_LENGTH 1400        // wygładzanie amplitudy przy odejmowaniu, próbek

typedef struct {
    int speed, nsps, period, delay_ms;
    int down;                     // próbek na symbol po zmniejszeniu próbkowania
    int ndd;                      // binów widma na odstęp tonów
    int jz;                       // zakres szukania początku, w krokach po 1/4 symbolu
    float az;                     // odstęp kandydatów w odstępach tonów
    float base;                   // poprawka poziomu szumu, dB
    float snr_fix;                // zmierzona poprawka SNR, dB: JS8Call pokazuje o tyle mniej niż jest naprawdę
    int costas;
} speed_t;

static const speed_t speeds[] = {
    { JS8_NORMAL, 1920, 15, 500, 32, 100, 62, 0.64f, 40, 7.2f, 0 },
    { JS8_FAST, 1200, 10, 200, 20, 100, 144, 0.80f, 39, 11.4f, 1 },
    { JS8_TURBO, 600, 6, 100, 12, 120, 172, 0.60f, 38, 15.7f, 1 },
    { JS8_SLOW, 3840, 30, 500, 32, 96, 32, 0.64f, 42, 5.3f, 1 },
    { JS8_ULTRA, 384, 4, 100, 12, 125, 250, 0.64f, 36, 18.0f, 1 },
};

static const uint8_t costas[2][3][7] = {
    { { 4, 2, 5, 6, 1, 3, 0 }, { 4, 2, 5, 6, 1, 3, 0 }, { 4, 2, 5, 6, 1, 3, 0 } },
    { { 0, 6, 2, 3, 5, 4, 1 }, { 1, 5, 0, 2, 3, 6, 4 }, { 2, 5, 0, 6, 4, 1, 3 } }
};

static const char alphabet[] = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-+";

static const speed_t *find_speed(int speed)
{
    for (size_t i = 0; i < sizeof(speeds) / sizeof(speeds[0]); ++i)
        if (speeds[i].speed == speed) return &speeds[i];
    return NULL;
}

int js8_period(int speed) { const speed_t *s = find_speed(speed); return s ? s->period : 0; }
int js8_symbol_samples(int speed) { const speed_t *s = find_speed(speed); return s ? s->nsps : 0; }
float js8_start_delay(int speed) { const speed_t *s = find_speed(speed); return s ? s->delay_ms / 1000.0f : 0; }

// ---------------------------------------------------------------- kodowanie

/// CRC-12 (wielomian 0xC06) z 88 bitów, w których miejsce na CRC jest wyzerowane; na końcu XOR 42.
static uint16_t crc12(const uint8_t bytes[11])
{
    uint16_t r = 0;
    for (int i = 0; i < 88; ++i) {
        bool top = r & 0x800;
        r = (uint16_t)(((r << 1) | ((bytes[i / 8] >> (7 - i % 8)) & 1)) & 0xFFF);
        if (top) r ^= 0xC06;
    }
    return r ^ 42;
}

int js8_encode_frame(const char *frame, int flags, int speed, uint8_t *tones)
{
    const speed_t *s = find_speed(speed);
    if (!s || !frame || !tones || strlen(frame) != 12) return 0;
    uint8_t bytes[11] = { 0 };
    for (int i = 0; i < 12; ++i) {
        const char *p = strchr(alphabet, frame[i]);
        if (!p) return 0;
        int w = (int)(p - alphabet);
        for (int b = 0; b < 6; ++b)
            if (w >> (5 - b) & 1) bytes[(6 * i + b) / 8] |= (uint8_t)(0x80 >> ((6 * i + b) % 8));
    }
    bytes[9] = (uint8_t)((flags & 7) << 5);
    uint16_t crc = crc12(bytes);
    bytes[9] |= (crc >> 7) & 0x1F;
    bytes[10] = (uint8_t)((crc & 0x7F) << 1);

    for (int a = 0; a < 3; ++a) memcpy(tones + 36 * a, costas[s->costas][a], 7);
    int parity = 0, info = 0;
    for (int i = 0; i < N_INFO; ++i) {
        int sum = 0;
        for (int k = 0; k < 11; ++k) sum ^= __builtin_popcount(js8_generator[i][k] & bytes[k]) & 1;
        parity = (parity << 1 | sum) & 7;
        info = (info << 1 | (bytes[i / 8] >> (7 - i % 8) & 1)) & 7;
        if (i % 3 == 2) { tones[7 + i / 3] = (uint8_t)parity; tones[43 + i / 3] = (uint8_t)info; }
    }
    return 1;
}

// ---------------------------------------------------------------- LDPC

typedef struct { uint8_t count, bit[MAX_ROW], slot[MAX_ROW]; } check_t;

static void build_checks(check_t *checks)
{
    memset(checks, 0, sizeof(check_t) * N_CHECK);
    for (int i = 0; i < N_BITS; ++i)
        for (int j = 0; j < 3; ++j) {
            check_t *c = &checks[js8_bit_checks[i][j]];
            c->bit[c->count] = (uint8_t)i;
            c->slot[c->count++] = (uint8_t)j;
        }
}

/// Dekodowanie sumą i iloczynem. Zwraca liczbę poprawionych bitów albo -1.
static int ldpc_decode(const check_t *checks, const float *llr, uint8_t *cw)
{
    static const float LIMIT = 19.07f;      // 2·atanh(0,99999999…) w granicach float
    float tov[N_BITS][3];
    memset(tov, 0, sizeof(tov));
    int last = 0, stuck = 0;
    for (int iter = 0; iter <= BP_ITERATIONS; ++iter) {
        float zn[N_BITS];
        for (int i = 0; i < N_BITS; ++i) {
            zn[i] = llr[i] + tov[i][0] + tov[i][1] + tov[i][2];
            cw[i] = zn[i] > 0;
        }
        int bad = 0;
        for (int c = 0; c < N_CHECK; ++c) {
            int sum = 0;
            for (int k = 0; k < checks[c].count; ++k) sum ^= cw[checks[c].bit[k]];
            bad += sum;
        }
        if (bad == 0) {
            int errors = 0;
            for (int i = 0; i < N_BITS; ++i) errors += (cw[i] ? llr[i] : -llr[i]) < 0;
            return errors;
        }
        if (iter > 0) {
            stuck = bad < last ? 0 : stuck + 1;
            if (stuck >= 5 && iter >= 10 && bad > 15) return -1;     // nie zbiega się
        }
        last = bad;
        for (int c = 0; c < N_CHECK; ++c) {
            const check_t *ck = &checks[c];
            float t[MAX_ROW];
            for (int k = 0; k < ck->count; ++k)
                t[k] = tanhf((tov[ck->bit[k]][ck->slot[k]] - zn[ck->bit[k]]) * 0.5f);
            for (int k = 0; k < ck->count; ++k) {
                float product = 1;
                for (int m = 0; m < ck->count; ++m) if (m != k) product *= t[m];
                float v = 2 * atanhf(-product);
                tov[ck->bit[k]][ck->slot[k]] = v > LIMIT ? LIMIT : (v < -LIMIT ? -LIMIT : v);
            }
        }
    }
    return -1;
}

// ---------------------------------------------------------------- dekoder

typedef struct { float freq, start, sync; } candidate_t;

typedef struct {
    const speed_t *s;
    int nmax;                     // próbek w cyklu
    int nfft1, nstep, nhsym;      // spektrogram: okno 2 symbole, krok 1/4 symbolu
    int nbig, nsmall;             // FFT całego cyklu i odwrotna FFT wycinka
    int nbase;                    // próbek wycinka, które pochodzą z nagrania
    float *dd;                    // sygnał, z którego odejmujemy zdekodowane stacje
    float *window, *power, *savg, *noise;
    kiss_fft_cpx *spectrum, *big, *small_f, *cd0, *ref, *mix, *filter;
    float *big_in, *win_in;
    kiss_fftr_cfg fft_win, fft_big;
    kiss_fft_cfg fft_small, fft_symbol, fft_fwd, fft_inv;
    kiss_fft_cpx sync_wave[3][7][32];
    check_t checks[N_CHECK];
} decoder_t;

static float cabs2(kiss_fft_cpx a) { return a.r * a.r + a.i * a.i; }

static void decoder_free(decoder_t *d)
{
    if (!d) return;
    free(d->dd); free(d->window); free(d->power); free(d->savg); free(d->noise);
    free(d->spectrum); free(d->big); free(d->small_f); free(d->cd0); free(d->ref); free(d->mix); free(d->filter);
    free(d->big_in); free(d->win_in);
    kiss_fftr_free(d->fft_win); kiss_fftr_free(d->fft_big);
    kiss_fft_free(d->fft_small); kiss_fft_free(d->fft_symbol); kiss_fft_free(d->fft_fwd); kiss_fft_free(d->fft_inv);
    free(d);
}

static decoder_t *decoder_new(const speed_t *s)
{
    decoder_t *d = calloc(1, sizeof(decoder_t));
    if (!d) return NULL;
    d->s = s;
    d->nmax = s->period * JS8_SAMPLE_RATE;
    d->nfft1 = 2 * s->nsps;
    d->nstep = s->nsps / TIME_OSR;
    d->nhsym = (d->nmax - d->nfft1) / d->nstep + 1;
    d->nbig = s->nsps * s->ndd;
    d->nsmall = s->down * s->ndd;
    d->nbase = (int)((long)d->nmax * s->down / s->nsps);
    d->dd = calloc((size_t)d->nmax, sizeof(float));
    d->window = malloc(sizeof(float) * (size_t)d->nfft1);
    d->win_in = malloc(sizeof(float) * (size_t)d->nfft1);
    d->power = calloc((size_t)s->nsps * (size_t)d->nhsym, sizeof(float));
    d->savg = calloc((size_t)s->nsps, sizeof(float));
    d->noise = calloc((size_t)s->nsps, sizeof(float));
    d->spectrum = malloc(sizeof(kiss_fft_cpx) * (size_t)(d->nfft1 / 2 + 1));
    d->big_in = calloc((size_t)d->nbig, sizeof(float));
    d->big = malloc(sizeof(kiss_fft_cpx) * (size_t)(d->nbig / 2 + 1));
    d->small_f = malloc(sizeof(kiss_fft_cpx) * (size_t)d->nsmall);
    d->cd0 = malloc(sizeof(kiss_fft_cpx) * (size_t)d->nsmall);
    d->ref = malloc(sizeof(kiss_fft_cpx) * (size_t)(JS8_NUM_TONES * s->nsps));
    d->mix = malloc(sizeof(kiss_fft_cpx) * (size_t)d->nmax);
    d->filter = malloc(sizeof(kiss_fft_cpx) * (size_t)d->nmax);
    d->fft_win = kiss_fftr_alloc(d->nfft1, 0, NULL, NULL);
    d->fft_big = kiss_fftr_alloc(d->nbig, 0, NULL, NULL);
    d->fft_small = kiss_fft_alloc(d->nsmall, 1, NULL, NULL);
    d->fft_symbol = kiss_fft_alloc(s->down, 0, NULL, NULL);
    d->fft_fwd = kiss_fft_alloc(d->nmax, 0, NULL, NULL);
    d->fft_inv = kiss_fft_alloc(d->nmax, 1, NULL, NULL);
    if (!d->dd || !d->window || !d->win_in || !d->power || !d->savg || !d->noise || !d->spectrum || !d->big_in || !d->big
        || !d->small_f || !d->cd0 || !d->ref || !d->mix || !d->filter || !d->fft_win || !d->fft_big || !d->fft_small
        || !d->fft_symbol || !d->fft_fwd || !d->fft_inv) { decoder_free(d); return NULL; }

    // okno Nuttalla, skala jak w JS8Call (od niej zależy poprawka poziomu szumu)
    double sum = 0;
    for (int i = 0; i < d->nfft1; ++i) {
        double x = TAU * i / d->nfft1;
        double w = 0.3635819 - 0.4891775 * cos(x) + 0.1365995 * cos(2 * x) - 0.0106411 * cos(3 * x);
        d->window[i] = (float)w;
        sum += w;
    }
    for (int i = 0; i < d->nfft1; ++i) d->window[i] *= (float)(d->nfft1 / 300.0 / sum);

    for (int a = 0; a < 3; ++a)
        for (int k = 0; k < 7; ++k)
            for (int i = 0; i < s->down; ++i) {
                double phase = TAU * costas[s->costas][a][k] * i / s->down;
                d->sync_wave[a][k][i].r = (float)cos(phase);
                d->sync_wave[a][k][i].i = (float)sin(phase);
            }

    // filtr amplitudy do odejmowania: cos² o długości FILTER_LENGTH, od razu w dziedzinie częstotliwości
    memset(d->mix, 0, sizeof(kiss_fft_cpx) * (size_t)d->nmax);
    sum = 0;
    for (int j = -FILTER_LENGTH / 2; j <= FILTER_LENGTH / 2; ++j) sum += pow(cos(TAU / 2 * j / FILTER_LENGTH), 2);
    for (int j = -FILTER_LENGTH / 2; j <= FILTER_LENGTH / 2; ++j)
        d->mix[(j + d->nmax) % d->nmax].r = (float)(pow(cos(TAU / 2 * j / FILTER_LENGTH), 2) / sum / d->nmax);
    kiss_fft(d->fft_fwd, d->mix, d->filter);
    build_checks(d->checks);
    return d;
}

static int compare_float(const void *a, const void *b)
{
    float x = *(const float *)a, y = *(const float *)b;
    return (x > y) - (x < y);
}

/// Poziom szumu (dB) w każdym binie: 10. percentyl w sześciu odcinkach pasma 500-2500 Hz, między nimi interpolacja.
static void noise_baseline(decoder_t *d)
{
    enum { NODES = 6 };
    float df = (float)JS8_SAMPLE_RATE / d->nfft1;
    int lo = (int)lroundf(500 / df), size = (int)lroundf(2500 / df) - lo + 1, arm = size / (2 * NODES);
    float x[NODES], y[NODES];
    float *span = d->noise;                     // bufor roboczy, i tak zaraz nadpisany
    for (int k = 0; k < NODES; ++k) {
        int at = lo + size * (2 * k + 1) / (2 * NODES), n = 0;
        for (int i = at - arm; i < at + arm; ++i) span[n++] = d->savg[i];
        qsort(span, (size_t)n, sizeof(float), compare_float);
        x[k] = (float)at;
        y[k] = 10 * log10f(span[n / 10] + 1e-30f) + 0.65f;
    }
    for (int i = 0; i < d->s->nsps; ++i) {
        int k = 0;
        while (k < NODES - 2 && i > x[k + 1]) ++k;
        float t = (i - x[k]) / (x[k + 1] - x[k]);
        t = t < 0 ? 0 : (t > 1 ? 1 : t);
        d->noise[i] = y[k] + t * (y[k + 1] - y[k]);
    }
}

static int by_sync(const void *a, const void *b)
{
    float x = ((const candidate_t *)a)->sync, y = ((const candidate_t *)b)->sync;
    return (x < y) - (x > y);
}

/// Wstępna synchronizacja na spektrogramie. Zwraca kandydatów od najsilniejszego.
static int find_candidates(decoder_t *d, int f_min, int f_max, candidate_t *out)
{
    const speed_t *s = d->s;
    int nh = d->nhsym;
    memset(d->savg, 0, sizeof(float) * (size_t)s->nsps);
    for (int j = 0; j < nh; ++j) {
        const float *in = d->dd + j * d->nstep;
        for (int i = 0; i < d->nfft1; ++i) d->win_in[i] = in[i] * d->window[i];
        kiss_fftr(d->fft_win, d->win_in, d->spectrum);
        for (int i = 0; i < s->nsps; ++i) {
            float p = cabs2(d->spectrum[i]);
            d->power[i * nh + j] = p;
            d->savg[i] += p;
        }
    }
    noise_baseline(d);

    float df = (float)JS8_SAMPLE_RATE / d->nfft1, tstep = (float)d->nstep / JS8_SAMPLE_RATE;
    if (f_min < 100) f_min = 100;
    if (f_max > 4910) f_max = 4910;
    int ia = (int)lroundf(f_min / df), ib = (int)lroundf(f_max / df), n = ib - ia + 1;
    if (n < 10) return 0;
    int start = (int)(s->delay_ms / 1000.0f / tstep);
    candidate_t *all = malloc(sizeof(candidate_t) * (size_t)n);
    float *rank = malloc(sizeof(float) * (size_t)n);
    float *seven = malloc(sizeof(float) * (size_t)nh);       // suma siedmiu tonów w każdej chwili
    int count = 0;
    if (all && rank && seven) {
        for (int i = ia; i <= ib; ++i) {
            memset(seven, 0, sizeof(float) * (size_t)nh);
            for (int f = 0; f < 7; ++f) {
                const float *row = d->power + (i + 2 * f) * nh;
                for (int t = 0; t < nh; ++t) seven[t] += row[t];
            }
            float best = 0;
            int at = 0;
            for (int j = -s->jz; j <= s->jz; ++j) {
                float hit[3] = { 0 }, sum[3] = { 0 };
                for (int a = 0; a < 3; ++a)
                    for (int k = 0; k < 7; ++k) {
                        int t = j + start + TIME_OSR * (k + 36 * a);
                        if (t < 0 || t >= nh) continue;
                        hit[a] += d->power[(i + 2 * costas[s->costas][a][k]) * nh + t];
                        sum[a] += seven[t];
                    }
                for (int v = 0; v < 3; ++v) {              // wszystkie trzy, bez końcowej, bez początkowej
                    float h = hit[1] + (v != 2 ? hit[0] : 0) + (v != 1 ? hit[2] : 0);
                    float r = sum[1] + (v != 2 ? sum[0] : 0) + (v != 1 ? sum[2] : 0) - h;
                    float q = r > 0 ? 6 * h / r : 0;
                    if (q > best) { best = q; at = j; }
                }
            }
            all[i - ia] = (candidate_t){ i * df, tstep * (at + 0.5f), best };
            rank[i - ia] = best;
        }
        qsort(rank, (size_t)n, sizeof(float), compare_float);
        float scale = rank[n * 4 / 10];
        if (scale > 0) {
            qsort(all, (size_t)n, sizeof(candidate_t), by_sync);
            float gap = s->az * JS8_SAMPLE_RATE / s->nsps;
            for (int i = 0; i < n && count < MAX_CAND; ++i) {
                if (all[i].sync < SYNC_MIN * scale) break;
                bool near = false;
                for (int k = 0; k < count && !near; ++k) near = fabsf(out[k].freq - all[i].freq) <= gap;
                if (!near) out[count++] = all[i];
            }
        }
    }
    free(all); free(rank); free(seven);
    return count;
}

/// Wycinek pasma wokół stacji: 32, 20 albo 12 próbek zespolonych na symbol, ton 0 na częstotliwości zerowej.
static void downsample(decoder_t *d, float f0)
{
    const speed_t *s = d->s;
    int n = d->nsmall, taper = s->ndd;
    float df = (float)JS8_SAMPLE_RATE / d->nbig;
    int i0 = (int)lroundf(f0 / df), lo = i0 - 3 * s->ndd / 2, hi = i0 + 17 * s->ndd / 2;
    float scale = 1 / sqrtf((float)d->nbig * n);
    memset(d->small_f, 0, sizeof(kiss_fft_cpx) * (size_t)n);
    for (int i = lo; i <= hi; ++i) {
        if (i < 0 || i > d->nbig / 2) continue;
        int edge = i - lo < hi - i ? i - lo : hi - i;
        float w = edge < taper ? 0.5f * (1 - cosf((float)(TAU / 2) * edge / taper)) : 1;
        kiss_fft_cpx *c = &d->small_f[(i - i0 + n) % n];
        c->r = d->big[i].r * w * scale;
        c->i = d->big[i].i * w * scale;
    }
    kiss_fft(d->fft_small, d->small_f, d->cd0);
}

/// Moc tablic Costasa przy początku i0 (w próbkach wycinka) i odchyłce częstotliwości delta.
static float sync_power(const decoder_t *d, int i0, float delta)
{
    int nd = d->s->down;
    float rate = (float)JS8_SAMPLE_RATE * nd / d->s->nsps, total = 0;
    kiss_fft_cpx tweak[32];
    for (int i = 0; i < nd; ++i) {
        float phase = (float)TAU * delta * i / rate;
        tweak[i].r = cosf(phase);
        tweak[i].i = sinf(phase);
    }
    for (int a = 0; a < 3; ++a)
        for (int k = 0; k < 7; ++k) {
            int at = i0 + (36 * a + k) * nd;
            if (at < 0 || at + nd > d->nbase) continue;
            kiss_fft_cpx z = { 0, 0 };
            for (int i = 0; i < nd; ++i) {
                kiss_fft_cpx w = d->sync_wave[a][k][i], t = tweak[i], c = d->cd0[at + i];
                float r = w.r * t.r - w.i * t.i, m = w.r * t.i + w.i * t.r;
                z.r += c.r * r + c.i * m;
                z.i += c.i * r - c.r * m;
            }
            total += cabs2(z);
        }
    return total;
}

static void normalize(float *llr)
{
    float sum = 0, sq = 0;
    for (int i = 0; i < N_BITS; ++i) { sum += llr[i]; sq += llr[i] * llr[i]; }
    float mean = sum / N_BITS, var = sq / N_BITS - mean * mean;
    float sigma = sqrtf(var > 0 ? var : sq / N_BITS);
    if (!(sigma > 0)) return;
    for (int i = 0; i < N_BITS; ++i) llr[i] *= 2.83f / sigma;
}

static float max4(float a, float b, float c, float e) { return fmaxf(fmaxf(a, b), fmaxf(c, e)); }

static void bit_metrics(const float *p, float *out)
{
    out[0] = max4(p[4], p[5], p[6], p[7]) - max4(p[0], p[1], p[2], p[3]);
    out[1] = max4(p[2], p[3], p[6], p[7]) - max4(p[0], p[1], p[4], p[5]);
    out[2] = max4(p[1], p[3], p[5], p[7]) - max4(p[0], p[2], p[4], p[6]);
}

/// Odejmuje zdekodowany sygnał: amplituda i faza wygładzone wzdłuż nadawania, wzorzec odtworzony z tonów.
static void subtract(decoder_t *d, const uint8_t *tones, float f0, float start)
{
    int nsps = d->s->nsps, total = JS8_NUM_TONES * nsps, from = (int)lroundf(start * JS8_SAMPLE_RATE);
    double phase = 0;
    for (int k = 0; k < JS8_NUM_TONES; ++k) {
        double step = TAU * (f0 / JS8_SAMPLE_RATE + (double)tones[k] / nsps);
        double cs = cos(step), sn = sin(step), c = cos(phase), z = sin(phase);
        for (int i = 0; i < nsps; ++i) {
            d->ref[k * nsps + i].r = (float)c;
            d->ref[k * nsps + i].i = (float)z;
            double next = c * cs - z * sn;
            z = c * sn + z * cs;
            c = next;
        }
        phase = fmod(phase + step * nsps, TAU);
    }
    int a = from < 0 ? -from : 0, b = total < d->nmax - from ? total : d->nmax - from;
    if (b <= a) return;
    memset(d->mix, 0, sizeof(kiss_fft_cpx) * (size_t)d->nmax);
    for (int i = a; i < b; ++i) {
        float x = d->dd[from + i];
        d->mix[from + i].r = x * d->ref[i].r;
        d->mix[from + i].i = -x * d->ref[i].i;
    }
    // Miejsca na dwa bufory zespolone: big (nieużywany do następnego przebiegu) jest za mały, więc osobny.
    kiss_fft_cpx *freq = malloc(sizeof(kiss_fft_cpx) * (size_t)d->nmax);
    if (!freq) return;
    kiss_fft(d->fft_fwd, d->mix, freq);
    for (int i = 0; i < d->nmax; ++i) {
        kiss_fft_cpx x = freq[i], f = d->filter[i];
        freq[i].r = x.r * f.r - x.i * f.i;
        freq[i].i = x.r * f.i + x.i * f.r;
    }
    kiss_fft(d->fft_inv, freq, d->mix);
    for (int i = a; i < b; ++i)
        d->dd[from + i] -= 2 * (d->mix[from + i].r * d->ref[i].r - d->mix[from + i].i * d->ref[i].i);
    free(freq);
}

/// Amplitudy ośmiu tonów każdego symbolu przy początku start (próbki wycinka) i odchyłce częstotliwości delta.
static void tone_magnitudes(const decoder_t *d, int start, float delta, float mag[JS8_NUM_TONES][8])
{
    int nd = d->s->down;
    float step = -(float)TAU * delta * d->s->nsps / ((float)JS8_SAMPLE_RATE * nd);
    kiss_fft_cpx turn[32];
    for (int i = 0; i < nd; ++i) { turn[i].r = cosf(step * i); turn[i].i = sinf(step * i); }
    for (int k = 0; k < JS8_NUM_TONES; ++k) {
        kiss_fft_cpx in[32], sp[32];
        int at = start + k * nd;
        if (at < 0 || at + nd > d->nbase) { memset(mag[k], 0, sizeof(mag[k])); continue; }
        for (int i = 0; i < nd; ++i) {
            kiss_fft_cpx c = d->cd0[at + i];
            in[i].r = c.r * turn[i].r - c.i * turn[i].i;
            in[i].i = c.r * turn[i].i + c.i * turn[i].r;
        }
        kiss_fft(d->fft_symbol, in, sp);
        for (int i = 0; i < 8; ++i) mag[k][i] = sqrtf(cabs2(sp[i]));
    }
}

/// Ile z 21 symboli synchronizacji ma najsilniejszy właściwy ton.
static int costas_hits(const speed_t *s, float mag[JS8_NUM_TONES][8])
{
    int hits = 0;
    for (int a = 0; a < 3; ++a)
        for (int k = 0; k < 7; ++k) {
            const float *m = mag[36 * a + k];
            int peak = 0;
            for (int i = 1; i < 8; ++i) if (m[i] > m[peak]) peak = i;
            hits += peak == costas[s->costas][a][k] && m[peak] > 0;
        }
    return hits;
}

/// Bity z amplitud. Wypełnia frame i flags. Zwraca liczbę poprawionych bitów albo -1.
static int decode_bits(const decoder_t *d, float mag[JS8_NUM_TONES][8], int max_pass, js8_message_t *msg)
{
    float linear[N_BITS], logs[N_BITS];
    for (int j = 0; j < N_DATA; ++j) {
        const float *m = mag[j < 29 ? 7 + j : 14 + j];
        float lg[8];
        for (int i = 0; i < 8; ++i) lg[i] = logf(m[i] + 1e-12f);
        bit_metrics(m, linear + 3 * j);
        bit_metrics(lg, logs + 3 * j);
    }
    normalize(linear);
    normalize(logs);

    for (int pass = 1; pass <= max_pass; ++pass) {
        // 1: amplitudy, 2: logarytmy, 3 i 4: bez pierwszych 24 i 48 bitów (początek zakłócony)
        if (pass == 3) memset(linear, 0, 24 * sizeof(float));
        if (pass == 4) memset(linear, 0, 48 * sizeof(float));
        uint8_t cw[N_BITS];
        int errors = ldpc_decode(d->checks, pass == 2 ? logs : linear, cw);
        if (errors < 0 || errors >= 60 || (pass > 2 && errors > 39) || (pass == 4 && errors > 30)) continue;
        bool any = false;
        uint8_t bytes[11] = { 0 };
        const uint8_t *info = cw + N_CHECK;
        for (int i = 0; i < N_INFO; ++i) { any |= info[i]; if (info[i]) bytes[i / 8] |= (uint8_t)(0x80 >> (i % 8)); }
        if (!any) continue;
        uint16_t crc = (uint16_t)((bytes[9] & 0x1F) << 7 | bytes[10] >> 1);
        bytes[9] &= 0xE0;
        bytes[10] = 0;
        if (crc != crc12(bytes)) continue;
        for (int i = 0; i < 12; ++i) {
            int w = 0;
            for (int b = 0; b < 6; ++b) w = w << 1 | info[6 * i + b];
            msg->frame[i] = alphabet[w];
        }
        msg->frame[12] = 0;
        msg->flags = info[72] << 2 | info[73] << 1 | info[74];
        return errors;
    }
    return -1;
}

/// Dekoduje jednego kandydata. Przy powodzeniu wypełnia frame, flags, snr, dt, freq i quality.
static bool decode_candidate(decoder_t *d, candidate_t cand, bool remove, js8_result_t *out)
{
    const speed_t *s = d->s;
    int nd = s->down;
    float rate = (float)JS8_SAMPLE_RATE * nd / s->nsps;
    downsample(d, cand.freq);

    int i0 = (int)lroundf((cand.start + s->delay_ms / 1000.0f) * rate), best = i0;
    float top = 0, delta = 0;
    for (int i = i0 - nd / 4; i <= i0 + nd / 4; ++i) {
        float p = sync_power(d, i, 0);
        if (p > top) { top = p; best = i; }
    }
    top = 0;
    for (int k = -5; k <= 5; ++k) {
        float p = sync_power(d, best, k * 0.5f);
        if (p > top) { top = p; delta = k * 0.5f; }
    }

    float mag[JS8_NUM_TONES][8];
    tone_magnitudes(d, best, delta, mag);
    if (costas_hits(s, mag) <= 6) return false;
    js8_message_t *msg = &out->message;
    int errors = decode_bits(d, mag, 4, msg);
    // Dwie stacje na tej samej częstotliwości albo szum przesuwają szczyt synchronizacji - próby obok niego.
    int peak = best, reach = (nd + 4) / 8;                // do 1/8 symbolu w każdą stronę
    for (int k = 0; errors < 0 && k < 2 * reach; ++k) {
        int at = peak + (k % 2 ? -1 : 1) * (k / 2 + 1);
        tone_magnitudes(d, at, delta, mag);
        if (costas_hits(s, mag) < RETRY_HITS) continue;
        errors = decode_bits(d, mag, 4, msg);
        if (errors >= 0) best = at;
    }
    if (errors < 0) return false;

    uint8_t tones[JS8_NUM_TONES];
    if (!js8_encode_frame(msg->frame, msg->flags, s->speed, tones)) return false;
    float signal = 0;
    for (int k = 0; k < JS8_NUM_TONES; ++k) signal += mag[k][tones[k]] * mag[k][tones[k]];
    // Moc tonów wobec poziomu szumu ze spektrogramu, w dB dla pasma 2500 Hz.
    int bin = (int)lroundf(cand.freq * d->nfft1 / JS8_SAMPLE_RATE);
    float base = powf(10, 0.1f * (d->noise[bin] - s->base));
    float ratio = base > 0 ? signal * 1e-6f / base - 1 : 0;
    out->snr = 10 * log10f(ratio > 1e-3f ? ratio : 1e-3f) - 32 + s->snr_fix;
    if (out->snr < -30) out->snr = -30;
    out->speed = s->speed;
    out->freq = cand.freq + delta;
    out->dt = best / rate - s->delay_ms / 1000.0f;
    out->quality = 1 - errors / 60.0f;
    if (remove) subtract(d, tones, out->freq, best / rate);
    return true;
}

int js8_decode(const float *samples, int num_samples, int speed, int f_min, int f_max, int passes,
               js8_result_t *out, int max_out)
{
    const speed_t *s = find_speed(speed);
    if (!s || !samples || !out || max_out <= 0 || num_samples <= 0) return 0;
    decoder_t *d = decoder_new(s);
    candidate_t *cands = malloc(sizeof(candidate_t) * MAX_CAND);
    int count = 0;
    if (d && cands) {
        int n = num_samples < d->nmax ? num_samples : d->nmax;
        // Próbki w skali 16-bitowej, jak w JS8Call.
        for (int i = 0; i < n; ++i) d->dd[i] = samples[i] * 32768;
        if (passes < 1) passes = 1;
        if (passes > 4) passes = 4;
        for (int pass = 1; pass <= passes; ++pass) {
            int nc = find_candidates(d, f_min, f_max, cands);
            memcpy(d->big_in, d->dd, sizeof(float) * (size_t)d->nmax);
            kiss_fftr(d->fft_big, d->big_in, d->big);
            bool improved = false;
            for (int i = 0; i < nc && count < max_out; ++i) {
                js8_result_t r;
                memset(&r, 0, sizeof(r));
                if (!decode_candidate(d, cands[i], pass < passes, &r)) continue;
                int same = -1;
                for (int k = 0; k < count && same < 0; ++k)
                    if (strcmp(out[k].message.frame, r.message.frame) == 0 && out[k].message.flags == r.message.flags) same = k;
                if (same >= 0) {                       // ta sama ramka: zostaje mocniejsza
                    if (r.snr > out[same].snr) { r.message = out[same].message; out[same] = r; }
                    continue;
                }
                js8_unpack(r.message.frame, r.message.flags, &r.message);
                out[count++] = r;
                improved = true;
            }
            if (!improved) break;
        }
    }
    free(cands);
    decoder_free(d);
    return count;
}
