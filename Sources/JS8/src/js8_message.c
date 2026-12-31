// JS8 - rozpakowanie ramek: HB, CQ, polecenia do stacji, znaki złożone i tekst (opis w include/js8.h).
// Układ bitów i tabele za JS8Call (varicode.cpp, jsc.cpp, (C) 2018 Jordan Sherer KN4CRD, GPL-3.0).
#include "js8.h"
#include "js8_words.h"

#include <pthread.h>
#include <stdbool.h>
#include <stdio.h>
#include <string.h>

static const char alphabet64[] = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-+";
static const char alnum[] = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ /@";

#define CALL_BASE (37u * 36 * 10 * 27 * 27 * 27)      // pierwszy numer po zwykłych znakach
#define GRID_BASE (180 * 180)
#define GRID_USER (GRID_BASE + 10)                    // od tej wartości zamiast lokatora jest polecenie
#define GRID_NONE ((1 << 15) - 1)

/// Numery CALL_BASE + 1…: miejsce na znak złożony i grupy.
static const char *const groups[] = {
    "<....>", "@ALLCALL", "@JS8NET", "@DX/NA", "@DX/SA", "@DX/EU", "@DX/AS", "@DX/AF", "@DX/OC", "@DX/AN",
    "@REGION/1", "@REGION/2", "@REGION/3", "@GROUP/0", "@GROUP/1", "@GROUP/2", "@GROUP/3", "@GROUP/4", "@GROUP/5",
    "@GROUP/6", "@GROUP/7", "@GROUP/8", "@GROUP/9", "@COMMAND", "@CONTROL", "@NET", "@NTS", "@RESERVE/0",
    "@RESERVE/1", "@RESERVE/2", "@RESERVE/3", "@RESERVE/4", "@APRSIS", "@RAGCHEW", "@JS8", "@EMCOMM", "@ARES",
    "@MARS", "@AMRRON", "@RACES", "@RAYNET", "@RADAR", "@SKYWARN", "@CQ", "@HB", "@QSO", "@QSOPARTY", "@CONTEST",
    "@FIELDDAY", "@SOTA", "@IOTA", "@POTA", "@QRP", "@QRO"
};

/// Polecenia według numeru. Odstęp na początku należy do treści („ZNAK SNR?”, ale „ZNAK>”).
static const char *const commands[32] = {
    " SNR?", " DIT DIT", " NACK", " HEARING?", " GRID?", ">", " STATUS?", " STATUS", " HEARING", " MSG", " MSG TO:",
    " QUERY", " QUERY MSGS", " QUERY CALL", " ACK", " GRID", " INFO?", " INFO", " FB", " HW CPY?", " SK", " RR",
    " QSL?", " QSL", " CMD", " SNR", " NO", " YES", " 73", " HEARTBEAT SNR", " AGN?", " "
};
enum { CMD_SNR = 25, CMD_HB_SNR = 29 };

static const char *const cq_texts[8] = { "CQ CQ CQ", "CQ DX", "CQ QRP", "CQ CONTEST", "CQ FIELD", "CQ FD", "CQ CQ", "CQ" };

static const struct { char ch; const char *code; } huffman[] = {
    { ' ', "01" }, { 'E', "100" }, { 'T', "1101" }, { 'A', "0011" }, { 'O', "11111" }, { 'I', "11100" }, { 'N', "10111" },
    { 'S', "10100" }, { 'H', "00011" }, { 'R', "00000" }, { 'D', "111011" }, { 'L', "110011" }, { 'C', "110001" },
    { 'U', "101101" }, { 'M', "101011" }, { 'W', "001011" }, { 'F', "001001" }, { 'G', "000101" }, { 'Y', "000011" },
    { 'P', "1111011" }, { 'B', "1111001" }, { '.', "1110100" }, { 'V', "1100101" }, { 'K', "1100100" }, { '-', "1100001" },
    { '+', "1100000" }, { '?', "1011001" }, { '!', "1011000" }, { '"', "1010101" }, { 'X', "1010100" }, { '0', "0010101" },
    { 'J', "0010100" }, { '1', "0010001" }, { 'Q', "0010000" }, { '2', "0001001" }, { 'Z', "0001000" }, { '3', "0000101" },
    { '5', "0000100" }, { '4', "11110101" }, { '9', "11110100" }, { '8', "11110001" }, { '6', "11110000" },
    { '7', "11101011" }, { '/', "11101010" }
};

// ---------------------------------------------------------------- pomocnicze

static uint64_t take(const uint8_t *bits, int from, int count)
{
    uint64_t v = 0;
    for (int i = 0; i < count; ++i) v = v << 1 | bits[from + i];
    return v;
}

/// Dopisuje bajty Latin-1 jako UTF-8, nie przekraczając miejsca w text.
static void append(js8_message_t *m, const char *latin1, int length)
{
    size_t at = strlen(m->text);
    for (int i = 0; i < length; ++i) {
        unsigned char c = (unsigned char)latin1[i];
        if (at + 3 > sizeof(m->text)) break;
        if (c < 0x80) m->text[at++] = (char)c;
        else { m->text[at++] = (char)(0xC0 | c >> 6); m->text[at++] = (char)(0x80 | (c & 0x3F)); }
    }
    m->text[at] = 0;
}

static void append_text(js8_message_t *m, const char *s) { append(m, s, (int)strlen(s)); }

static void set_command(js8_message_t *m, int cmd)
{
    const char *s = commands[cmd];
    if (*s == ' ') ++s;
    snprintf(m->command, sizeof(m->command), "%s", s);
}

/// Dopisuje raport, np. „ -14” albo „ +02”. Pole ma wartość dB + 31.
static void append_report(js8_message_t *m, int number)
{
    char s[16];
    m->has_report = 1;
    m->report = number - 31;
    snprintf(s, sizeof(s), " %c%02d", m->report < 0 ? '-' : '+', m->report < 0 ? -m->report : m->report);
    append_text(m, s);
}

/// Zwykły znak (28 bitów) albo grupa.
static void unpack_call(uint32_t v, bool portable, char out[16])
{
    if (v > CALL_BASE && v <= CALL_BASE + sizeof(groups) / sizeof(groups[0])) {
        snprintf(out, 16, "%s", groups[v - CALL_BASE - 1]);
        return;
    }
    char w[7] = { 0 };
    for (int i = 5; i >= 3; --i) { w[i] = alnum[v % 27 + 10]; v /= 27; }
    w[2] = alnum[v % 10]; v /= 10;
    w[1] = alnum[v % 36]; v /= 36;
    w[0] = alnum[v];                                   // 28 bitów daje najwyżej 37
    char full[12];
    if (strncmp(w, "3D0", 3) == 0) snprintf(full, sizeof(full), "3DA0%s", w + 3);                            // Eswatini
    else if (w[0] == 'Q' && w[1] >= 'A' && w[1] <= 'Z') snprintf(full, sizeof(full), "3X%s", w + 1);         // Gwinea
    else snprintf(full, sizeof(full), "%s", w);
    int a = 0, b = (int)strlen(full);
    while (full[a] == ' ') ++a;
    while (b > a && full[b - 1] == ' ') --b;
    snprintf(out, 16, "%.*s%s", b - a, full + a, portable ? "/P" : "");
}

/// Znak złożony albo dowolna grupa (50 bitów), np. „SP5XTF/QRP”, „DL/SP5XTF”, „@SP”.
static void unpack_compound_call(uint64_t v, char out[16])
{
    char w[11];
    for (int i = 10; i >= 0; --i) {
        if (i == 7 || i == 3) { w[i] = v % 2 ? '/' : ' '; v /= 2; }
        else { int base = i == 0 ? 39 : 38; w[i] = alnum[v % (uint64_t)base]; v /= (uint64_t)base; }
    }
    int n = 0;
    for (int i = 0; i < 11; ++i) if (w[i] != ' ') out[n++] = w[i];
    out[n] = 0;
}

static void unpack_grid(int v, char out[5])
{
    out[0] = 0;
    if (v >= GRID_BASE) return;
    int lat = v % 180, lon = 179 - v / 180;            // stopnie od bieguna południowego; pola 2° od 180°W
    out[0] = (char)('A' + lon / 10);
    out[1] = (char)('A' + lat / 10);
    out[2] = (char)('0' + lon % 10);
    out[3] = (char)('0' + lat % 10);
    out[4] = 0;
}

// ---------------------------------------------------------------- tekst

static uint32_t word_start[JS8_WORD_COUNT + 1];
static pthread_once_t words_once = PTHREAD_ONCE_INIT;

static void index_words(void)
{
    const char *p = js8_words;
    for (int i = 0; i < JS8_WORD_COUNT; ++i) {
        word_start[i] = (uint32_t)(p - js8_words);
        const char *end = strchr(p, '\t');
        if (!end) end = p + strlen(p) - 1;
        p = end + 1;
    }
    word_start[JS8_WORD_COUNT] = (uint32_t)(p - js8_words);
}

/// Tekst ze słownika: numer słowa to cyfry po 4 bity (7-15 = dalszy ciąg, 0-6 = ostatnia, po niej bit odstępu).
static void unpack_words(js8_message_t *m, const uint8_t *bits, int count)
{
    enum { S = 7, C = 9 };
    pthread_once(&words_once, index_words);
    uint64_t j = 0, base = 0, span = S;
    for (int i = 0; i + 4 <= count;) {
        int digit = (int)take(bits, i, 4);
        i += 4;
        if (digit >= S) {
            j = j * C + (uint64_t)(digit - S);
            base += span;
            span *= C;
            if (j >= JS8_WORD_COUNT) return;
            continue;
        }
        bool space = i < count && bits[i];
        ++i;
        j = j * S + (uint64_t)digit + base;
        if (j >= JS8_WORD_COUNT) return;
        append(m, js8_words + word_start[j], (int)(word_start[j + 1] - word_start[j]) - 1);
        if (space) append(m, " ", 1);
        j = 0; base = 0; span = S;
    }
}

static void unpack_huffman(js8_message_t *m, const uint8_t *bits, int count)
{
    for (int i = 0; i < count;) {
        bool found = false;
        for (size_t k = 0; k < sizeof(huffman) / sizeof(huffman[0]) && !found; ++k) {
            const char *code = huffman[k].code;
            int n = (int)strlen(code);
            if (i + n > count) continue;
            int same = 0;
            while (same < n && bits[i + same] == code[same] - '0') ++same;
            if (same < n) continue;
            append(m, &huffman[k].ch, 1);
            i += n;
            found = true;
        }
        if (!found) return;
    }
}

// ---------------------------------------------------------------- ramki

int js8_unpack(const char *frame, int flags, js8_message_t *out)
{
    if (!frame || !out || strlen(frame) != 12) return 0;
    char copy[13];
    memcpy(copy, frame, 13);                           // frame może wskazywać na out->frame
    memset(out, 0, sizeof(*out));
    memcpy(out->frame, copy, 13);
    out->flags = flags & 7;

    uint8_t bits[72];
    for (int i = 0; i < 12; ++i) {
        const char *p = strchr(alphabet64, copy[i]);
        if (!p) return 0;
        for (int b = 0; b < 6; ++b) bits[6 * i + b] = (uint8_t)((p - alphabet64) >> (5 - b) & 1);
    }
    // Dopełnienie ramki tekstowej: zero i same jedynki.
    int end = 71;
    while (end >= 0 && bits[end]) --end;

    if (flags & JS8_FLAG_DATA) {
        if (end > 0) unpack_words(out, bits, end);
    } else if (bits[0]) {
        if (end > 2) { if (bits[1]) unpack_words(out, bits + 2, end - 2); else unpack_huffman(out, bits + 2, end - 2); }
    } else if (bits[1] && bits[2]) {                   // 011: polecenie do stacji
        int cmd = (int)take(bits, 59, 5), extra = (int)take(bits, 66, 6);
        unpack_call((uint32_t)take(bits, 3, 28), bits[64], out->from);
        unpack_call((uint32_t)take(bits, 31, 28), bits[65], out->to);
        out->kind = JS8_KIND_DIRECTED;
        set_command(out, cmd);
        append_text(out, out->from);
        append_text(out, ": ");
        append_text(out, out->to);
        append_text(out, commands[cmd]);
        if (extra && (cmd == CMD_SNR || cmd == CMD_HB_SNR)) append_report(out, extra);
        else if (extra) {
            char s[16];
            snprintf(s, sizeof(s), " %d", extra - 31);
            append_text(out, s);
        }
        append_text(out, " ");
        return 1;
    } else {                                           // 000 HB i CQ, 001 znak złożony, 010 znak z poleceniem
        int type = (int)take(bits, 0, 3), number = (int)take(bits, 53, 16), low = (int)take(bits, 69, 3);
        char call[16];
        unpack_compound_call(take(bits, 3, 50), call);
        if (type == 0) {
            bool cq = number & 0x8000;
            out->kind = cq ? JS8_KIND_CQ : JS8_KIND_HEARTBEAT;
            snprintf(out->from, sizeof(out->from), "%s", call);
            snprintf(out->to, sizeof(out->to), "%s", cq ? "@ALLCALL" : "@HB");
            snprintf(out->command, sizeof(out->command), "%s", cq ? "CQ" : "HEARTBEAT");
            unpack_grid(number & 0x7FFF, out->grid);
            append_text(out, call);
            append_text(out, cq ? ": @ALLCALL " : ": @HB ");
            append_text(out, cq ? cq_texts[low] : "HEARTBEAT");
            append_text(out, " ");
            append_text(out, out->grid);
            append_text(out, " ");
            return 1;
        }
        bool has_command = number >= GRID_USER && number < GRID_NONE;
        if (type == 1) {
            out->kind = JS8_KIND_COMPOUND;
            snprintf(out->from, sizeof(out->from), "%s", call);
            unpack_grid(number, out->grid);
            append_text(out, call);
            append_text(out, ": ");
            return 1;
        }
        out->kind = JS8_KIND_COMPOUND_DIRECTED;
        snprintf(out->to, sizeof(out->to), "%s", call);
        append_text(out, call);
        if (has_command) {
            int packed = (number - GRID_USER) & 0xFF;
            int cmd = packed & 0x80 ? (packed & 0x40 ? CMD_HB_SNR : CMD_SNR) : packed & 0x7F;
            if (cmd < 32) {
                set_command(out, cmd);
                append_text(out, commands[cmd]);
                if (packed & 0x80) append_report(out, packed & 0x3F);
            }
        }
        append_text(out, " ");
        return 1;
    }
    if (!out->text[0]) return 0;
    out->kind = JS8_KIND_DATA;
    return 1;
}
