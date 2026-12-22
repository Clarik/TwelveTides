/* Makes all of the game's music and sound effects. Everything here was written
 * for Twelve Tides: no samples, no borrowed tunes.
 * Build and run with tool/make_audio.sh. */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define SR 32000
#define PI 3.14159265358979
typedef struct { float *l, *r, *sl, *sr; int n; int wrap; } Buf; /* s* = reverb send */

static uint32_t seed = 1;
static double rnd(void) { seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5; return seed / 2147483648.0 - 1.0; }
static double hz(double m) { return 440.0 * pow(2, (m - 69) / 12.0); }

static Buf make(double secs, int wrap) {
    Buf b; b.n = (int)(secs * SR + 0.5); b.wrap = wrap;
    b.l = calloc(b.n, 4); b.r = calloc(b.n, 4); b.sl = calloc(b.n, 4); b.sr = calloc(b.n, 4);
    return b;
}
static void put(Buf *b, int i, double v, double pan, double send) {
    if (i >= b->n) { if (!b->wrap) return; i %= b->n; }
    if (i < 0) return;
    double l = v * cos((pan + 1) * PI / 4), r = v * sin((pan + 1) * PI / 4);
    b->l[i] += l; b->r[i] += r; b->sl[i] += l * send; b->sr[i] += r * send;
}
static double env(double t, double dur, double a, double rel) {
    if (t < a) return t / a;
    if (t < dur) return 1;
    double x = (t - dur) / rel; return x >= 1 ? 0 : (1 - x) * (1 - x);
}

/* --- Instruments --------------------------------------------------------- */
static void pluck(Buf *b, double at, double m, double vol, double pan) {
    int p = (int)(SR / hz(m) + 0.5); if (p < 2) return;
    float *d = malloc(p * sizeof *d); double lp = 0;
    for (int i = 0; i < p; i++) { lp += 0.45 * (rnd() - lp); d[i] = lp * 2; }
    int n = (int)(1.6 * SR), s = (int)(at * SR), k = 0;
    for (int i = 0; i < n; i++) {
        double v = d[k]; int q = (k + 1) % p;
        d[k] = 0.996 * (0.5 * d[k] + 0.5 * d[q]); k = q;
        put(b, s + i, v * vol * (1 - (double)i / n), pan, 0.25);
    }
    free(d);
}
/* Squeezebox: a reedy lead */
static void reed(Buf *b, double at, double dur, double m, double vol, double pan) {
    int n = (int)((dur + 0.12) * SR), s = (int)(at * SR); double ph = 0, ph2 = 0;
    for (int i = 0; i < n; i++) {
        double t = (double)i / SR, vib = 1 + 0.004 * sin(2 * PI * 5.2 * t) * fmin(1, t / 0.3);
        ph += hz(m) * vib / SR; ph2 += hz(m) * 1.0035 * vib / SR; double v = 0;
        for (int h = 1; h <= 9 && hz(m) * h < SR * 0.42; h++)
            v += (h % 2 ? 1.0 : 0.55) / pow(h, 1.15) * (sin(2 * PI * h * ph) + 0.6 * sin(2 * PI * h * ph2));
        put(b, s + i, 0.32 * v * vol * env(t, dur, 0.03, 0.12), pan, 0.3);
    }
}
static void strings(Buf *b, double at, double dur, double m, double vol, double pan, double bright, double attack) {
    double rel = attack > 0.2 ? 1.2 : 0.12; int n = (int)((dur + rel) * SR), s = (int)(at * SR);
    double p[4] = {0.1, 0.37, 0.61, 0.83}, det[4] = {0.996, 0.999, 1.002, 1.005}, lp = 0, lp2 = 0;
    double c = 1 - exp(-2 * PI * bright / SR);
    for (int i = 0; i < n; i++) {
        double t = (double)i / SR, v = 0;
        for (int k = 0; k < 4; k++) { p[k] += hz(m) * det[k] / SR; p[k] -= floor(p[k]); v += 2 * p[k] - 1; }
        lp += c * (v * 0.25 - lp); lp2 += c * (lp - lp2);
        put(b, s + i, lp2 * vol * env(t, dur, attack, rel), pan, 0.4);
    }
}
static void choir(Buf *b, double at, double dur, double m, double vol, double pan) {
    int n = (int)((dur + 0.9) * SR), s = (int)(at * SR); double p = 0, q = 0.4; double a1 = 0, a2 = 0, c1 = 0, c2 = 0;
    double w1 = 2 * PI * 620 / SR, w2 = 2 * PI * 1080 / SR, r = 0.985;
    for (int i = 0; i < n; i++) {
        double t = (double)i / SR, vib = 1 + 0.005 * sin(2 * PI * 4.6 * t + m);
        p += hz(m) * vib / SR; p -= floor(p); q += hz(m) * 1.004 * vib / SR; q -= floor(q);
        double x = (2 * p - 1 + 2 * q - 1) * 0.5;
        double y1 = x * 0.03 + 2 * r * cos(w1) * a1 - r * r * a2; a2 = a1; a1 = y1;
        double y2 = x * 0.03 + 2 * r * cos(w2) * c1 - r * r * c2; c2 = c1; c1 = y2;
        put(b, s + i, (y1 + 0.6 * y2) * vol * env(t, dur, 0.5, 0.9), pan, 0.6);
    }
}
static void glass(Buf *b, double at, double m, double vol, double pan, double decay) {
    int n = (int)(decay * 4 * SR), s = (int)(at * SR); double f = hz(m);
    for (int i = 0; i < n; i++) {
        double t = (double)i / SR, e = exp(-t / decay) * fmin(1, t / 0.002);
        double v = sin(2 * PI * f * t + 1.4 * exp(-t / (decay * 0.25)) * sin(2 * PI * f * 3.01 * t)) + 0.25 * sin(2 * PI * f * 2 * t) * e;
        put(b, s + i, 0.6 * v * vol * e, pan, 0.55);
    }
}
static void low(Buf *b, double at, double dur, double m, double vol) {
    int n = (int)((dur + 0.1) * SR), s = (int)(at * SR);
    for (int i = 0; i < n; i++) { double t = (double)i / SR, x = 2 * PI * hz(m) * t;
        put(b, s + i, tanh(1.5 * (sin(x) + 0.35 * sin(2 * x) + 0.12 * sin(3 * x))) * 0.7 * vol * env(t, dur, 0.015, 0.1), 0, 0.05); }
}
static void drum(Buf *b, double at, double f, double decay, double vol, double pan) {
    int n = (int)(decay * 5 * SR), s = (int)(at * SR); double ph = 0, lp = 0;
    for (int i = 0; i < n; i++) { double t = (double)i / SR; ph += f * (1 + 1.6 * exp(-t / 0.025)) / SR; lp += 0.12 * (rnd() - lp);
        put(b, s + i, (sin(2 * PI * ph) * exp(-t / decay) + 1.6 * lp * exp(-t / 0.02)) * vol, pan, 0.3); }
}
static void tick(Buf *b, double at, double decay, double vol, double pan) {
    int n = (int)(decay * 5 * SR), s = (int)(at * SR); double prev = 0;
    for (int i = 0; i < n; i++) { double x = rnd(), t = (double)i / SR; put(b, s + i, (x - prev) * 0.5 * exp(-t / decay) * vol, pan, 0.15); prev = x; }
}
static void sea(Buf *b, double vol, double period) {
    double a = 0, c = 0; int turns = b->wrap ? (int)(b->n / (period * SR) + 0.5) : 1;
    for (int pass = 0; pass < 2; pass++) for (int i = 0; i < b->n; i++) {
        double s = 0.5 - 0.5 * cos(2 * PI * turns * (double)i / b->n), k = 0.015 + 0.09 * s;
        a += k * (rnd() - a); c += k * (rnd() - c);
        if (pass) { b->l[i] += a * vol * (0.3 + s); b->r[i] += c * vol * (0.3 + s); }
    }
}

/* --- Room and output ----------------------------------------------------- */
static void room(Buf *b, double wet, double fb) {
    static const int L[8] = {1187, 1361, 1559, 1733, 1951, 2129, 2341, 2593};
    float *d[8]; int k[8] = {0}; double lp[8] = {0};
    for (int j = 0; j < 8; j++) d[j] = calloc(L[j], 4);
    for (int pass = b->wrap ? 0 : 1; pass < 2; pass++) for (int i = 0; i < b->n; i++) {
        double o[8], sum = 0;
        for (int j = 0; j < 8; j++) { lp[j] += 0.45 * (d[j][k[j]] - lp[j]); o[j] = lp[j]; sum += o[j]; }
        for (int j = 0; j < 8; j++) { d[j][k[j]] = (j % 2 ? b->sr[i] : b->sl[i]) + fb * (o[j] - sum * 0.25); k[j] = (k[j] + 1) % L[j]; }
        if (pass) { b->l[i] += wet * (o[0] + o[2] + o[4] + o[6]) * 0.5; b->r[i] += wet * (o[1] + o[3] + o[5] + o[7]) * 0.5; }
    }
    for (int j = 0; j < 8; j++) free(d[j]);
}
static void w32(FILE *f, uint32_t v) { fwrite(&v, 4, 1, f); }
static void w16(FILE *f, uint16_t v) { fwrite(&v, 2, 1, f); }
static void save(Buf *b, const char *name, double peak, int stereo) {
    double m = 1e-9, rms = 0, jump = 0; int ch = stereo ? 2 : 1;
    for (int i = 0; i < b->n; i++) { if (fabs(b->l[i]) > m) m = fabs(b->l[i]); if (fabs(b->r[i]) > m) m = fabs(b->r[i]); }
    char path[256]; snprintf(path, sizeof path, "audio/%s.wav", name); FILE *f = fopen(path, "wb");
    if (!f) { perror(path); exit(1); }
    uint32_t bytes = b->n * 2 * ch;
    fwrite("RIFF", 4, 1, f); w32(f, 36 + bytes); fwrite("WAVEfmt ", 8, 1, f); w32(f, 16); w16(f, 1); w16(f, ch);
    w32(f, SR); w32(f, SR * 2 * ch); w16(f, 2 * ch); w16(f, 16); fwrite("data", 4, 1, f); w32(f, bytes);
    for (int i = 0; i < b->n; i++) {
        double g = 1; int left = b->n - i;
        if (!b->wrap && left < SR / 50) g = left / (SR / 50.0);
        double l = b->l[i] / m, r = b->r[i] / m; l = tanh(1.25 * l) / tanh(1.25) * peak * g; r = tanh(1.25 * r) / tanh(1.25) * peak * g;
        rms += l * l + r * r;
        if (stereo) { w16(f, (int16_t)lrint(l * 32767)); w16(f, (int16_t)lrint(r * 32767)); } else w16(f, (int16_t)lrint((l + r) / 2 * 32767));
    }
    /* The seam is fine if it steps no more than notes inside the piece do. */
    double most = 0; for (int i = 1; i < b->n; i++) { double d = fabs(b->l[i] - b->l[i - 1]) / m; if (d > most) most = d; }
    fclose(f); jump = fabs(b->l[0] - b->l[b->n - 1]) / m;
    printf("%-10s %6.2fs  rms %5.1f dB  %s\n", name, (double)b->n / SR, 10 * log10(rms / (2.0 * b->n)), b->wrap ? (jump <= most * 0.8 ? "loop ok" : "LOOP CLICK") : "");
    free(b->l); free(b->r); free(b->sl); free(b->sr);
}

/* --- Music --------------------------------------------------------------- */
typedef struct { int m; double len; } Note; /* m = 0 is a rest */
enum { DM, C, BB, F, A, GM, EB, CM };
static const int CH[8][3] = {{50, 57, 65}, {48, 55, 64}, {46, 53, 62}, {53, 57, 60}, {45, 52, 61}, {43, 50, 58}, {51, 55, 58}, {48, 51, 55}};

/* "Lamp Room": the menu. Slow, a glass melody over soft strings and the sea. */
static void menu(void) {
    const double e = 60.0 / 68 / 2, bar = 8 * e; Buf b = make(16 * bar, 1);
    static const int prog[16] = {DM, BB, F, C, GM, DM, BB, A, DM, BB, F, C, GM, BB, A, DM};
    static const Note tune[] = {
        {81,3},{77,1},{76,4}, {74,2},{77,2},{81,4}, {84,3},{81,1},{79,4}, {76,6},{0,2},
        {82,3},{81,1},{79,2},{74,2}, {77,4},{81,4}, {74,3},{77,1},{82,4}, {81,4},{73,4},
        {86,3},{84,1},{81,4}, {82,2},{81,2},{77,4}, {79,3},{81,1},{84,4}, {79,6},{0,2},
        {74,2},{79,2},{82,4}, {81,3},{77,1},{74,4}, {76,4},{73,4}, {74,8}};
    double t = 0;
    for (unsigned i = 0; i < sizeof tune / sizeof *tune; i++) { if (tune[i].m) glass(&b, t, tune[i].m, 0.30, 0.15, 0.55 + 0.1 * tune[i].len); t += tune[i].len * e; }
    static const int arp[8] = {0, 1, 2, 1, 0, 1, 2, 1};
    for (int k = 0; k < 16; k++) {
        const int *c = CH[prog[k]];
        for (int j = 0; j < 3; j++) strings(&b, k * bar, bar, c[j] + (j ? 0 : 12), 0.34, (j - 1) * 0.5, 900, 0.7);
        low(&b, k * bar, bar * 0.9, c[0] - 12 < 34 ? c[0] : c[0] - 12, 0.20);
        for (int j = 0; j < 8; j++) pluck(&b, (k * 8 + j) * e, c[arp[j]] + (j == 3 || j == 7 ? 12 : 0), 0.16 + (j % 4 == 0 ? 0.05 : 0), -0.35);
    }
    sea(&b, 0.30, 7); room(&b, 0.55, 0.80); save(&b, "menu", 0.72, 1);
}

/* "Hold the Light": fights. A rolling 6/8 with squeezebox, plucks and drums. */
static void battle(void) {
    const double e = 60.0 / 106 / 3, bar = 6 * e; Buf b = make(32 * bar, 1);
    static const int prog[32] = {DM,DM,C,DM, BB,F,C,A, DM,DM,C,DM, BB,C,DM,DM, GM,GM,DM,DM, BB,C,F,A, GM,A,DM,BB, GM,A,DM,A};
    static const Note tune[] = {
        {69,2},{74,1},{77,2},{76,1}, {74,3},{69,3}, {67,2},{72,1},{76,2},{74,1}, {69,5},{0,1},
        {70,2},{74,1},{77,2},{74,1}, {72,3},{69,2},{72,1}, {67,2},{64,1},{67,2},{72,1}, {73,3},{76,3},
        {77,2},{76,1},{74,2},{69,1}, {74,2},{77,1},{81,3}, {79,2},{76,1},{72,2},{76,1}, {74,5},{0,1},
        {74,1},{77,1},{74,1},{70,2},{65,1}, {76,1},{79,1},{76,1},{72,2},{76,1}, {74,2},{73,1},{74,3}, {0,6},
        {74,3},{79,3}, {82,4},{81,2}, {77,3},{74,3}, {69,6},
        {70,3},{74,3}, {76,3},{79,3}, {81,4},{77,2}, {76,3},{73,3},
        {74,2},{70,1},{67,3}, {76,2},{73,1},{69,3}, {77,2},{74,1},{69,2},{74,1}, {70,2},{74,1},{77,3},
        {79,2},{77,1},{74,2},{70,1}, {69,2},{73,1},{76,2},{79,1}, {77,1},{76,1},{74,1},{74,3}, {0,3},{69,1},{73,1},{76,1}};
    double t = 0; int count = 0;
    for (unsigned i = 0; i < sizeof tune / sizeof *tune; i++) {
        double at = t * e;
        if (tune[i].m) { reed(&b, at, tune[i].len * e * 0.92, tune[i].m, 0.26, 0.12); if (t >= 96) strings(&b, at, tune[i].len * e * 0.95, tune[i].m - 12, 0.30, -0.3, 1800, 0.05); }
        t += tune[i].len; count++;
    }
    if (fabs(t - 192) > 0.01) { fprintf(stderr, "battle tune is %g eighths, not 192\n", t); exit(1); }
    for (int k = 0; k < 32; k++) {
        const int *c = CH[prog[k]]; double s = k * bar; int root = c[0] > 48 ? c[0] - 12 : c[0];
        static const int pat[6] = {0, 2, 1, 0, 2, 1};
        for (int j = 0; j < 6; j++) pluck(&b, s + j * e, c[pat[j]] + 12, j % 3 ? 0.20 : 0.30, j % 2 ? 0.45 : -0.45);
        low(&b, s, e * 2.6, root, 0.42); low(&b, s + 3 * e, e * 2.4, root + (k % 2 ? 7 : 0), 0.34);
        for (int j = 0; j < 6; j++) strings(&b, s + j * e, e * 0.6, root + 12, j % 3 ? 0.22 : 0.36, -0.15, 1100, 0.01);
        drum(&b, s, 62, 0.20, 0.85, 0); drum(&b, s + 3 * e, 78, 0.15, 0.55, 0.1);
        if (k % 2) drum(&b, s + 5 * e, 92, 0.12, 0.42, -0.2);
        if (k % 8 == 7) for (int j = 3; j < 6; j++) drum(&b, s + j * e, 80 + 14 * (j - 3), 0.13, 0.5, 0.2 * (j - 4));
        for (int j = 0; j < 6; j++) tick(&b, s + j * e, j % 3 ? 0.018 : 0.035, j % 3 ? 0.10 : 0.17, 0.3);
    }
    room(&b, 0.32, 0.72); save(&b, "battle", 0.80, 1);
}

/* "Under Everything": the last wave. Heavy, low, half a step from home. */
static void abyss(void) {
    const double e = 60.0 / 92 / 2, bar = 8 * e; Buf b = make(16 * bar, 1);
    static const int prog[16] = {DM, DM, EB, DM, DM, CM, EB, A, DM, DM, EB, GM, CM, EB, A, A};
    static const int riff[4][8] = {{38,38,50,38,39,38,45,38},{38,38,50,38,41,40,39,38},{39,39,51,39,41,39,46,39},{38,45,44,45,38,41,40,39}};
    static const int rp[16] = {0,1,2,1,0,3,2,3,0,1,2,0,3,2,3,1};
    static const Note horn[] = {{62,6},{63,2}, {62,8}, {67,4},{65,2},{63,2}, {62,8}, {65,6},{67,2}, {68,4},{67,4}, {70,6},{67,2}, {69,8},
        {74,6},{75,2}, {74,4},{69,4}, {70,4},{67,2},{63,2}, {67,8}, {68,4},{72,4}, {75,4},{70,4}, {73,8}, {69,4},{0,4}};
    double t = 0;
    for (unsigned i = 0; i < sizeof horn / sizeof *horn; i++) { if (horn[i].m) { strings(&b, t * e, horn[i].len * e * 0.95, horn[i].m, 0.34, 0.2, 1300, 0.09); strings(&b, t * e, horn[i].len * e * 0.95, horn[i].m - 12, 0.34, -0.2, 900, 0.09); } t += horn[i].len; }
    if (fabs(t - 128) > 0.01) { fprintf(stderr, "abyss tune is %g eighths, not 128\n", t); exit(1); }
    for (int k = 0; k < 16; k++) {
        double s = k * bar; const int *c = CH[prog[k]];
        for (int j = 0; j < 8; j++) { int m = riff[rp[k]][j]; strings(&b, s + j * e, e * 0.7, m, 0.62, 0, 700, 0.008); low(&b, s + j * e, e * 0.8, m, j % 4 ? 0.22 : 0.36); }
        for (int j = 0; j < 3; j++) choir(&b, s, bar * 0.95, c[j] + 12, 0.30, (j - 1) * 0.6);
        drum(&b, s, 46, 0.34, 1.0, 0); drum(&b, s + 3 * e, 52, 0.22, 0.6, -0.15); drum(&b, s + 4 * e, 46, 0.30, 0.85, 0.1);
        if (k % 2) { drum(&b, s + 6 * e, 70, 0.14, 0.5, 0.3); drum(&b, s + 7 * e, 62, 0.16, 0.6, -0.3); }
        tick(&b, s + 2 * e, 0.09, 0.22, 0.2); tick(&b, s + 6 * e, 0.09, 0.22, -0.2);
        if (k % 4 == 0) glass(&b, s, 50, 0.40, 0, 1.6);
        if (k % 4 == 2) glass(&b, s + 4 * e, 87, 0.07, 0.5, 0.8);
    }
    room(&b, 0.42, 0.80); save(&b, "abyss", 0.82, 1);
}

/* --- Sound effects ------------------------------------------------------- */
/* Filtered noise that sweeps from f1 to f2: wind, water, whooshes. */
static void sweep(Buf *b, double at, double dur, double f1, double f2, double q, double vol, double peak_at) {
    int n = (int)(dur * SR), s = (int)(at * SR); double lo = 0, bd = 0;
    for (int i = 0; i < n; i++) { double x = (double)i / n, f = 2 * sin(PI * fmin(f1 * pow(f2 / f1, x), SR / 7.0) / SR);
        double hi = rnd() - lo - q * bd; bd += f * hi; lo += f * bd;
        double e = x < peak_at ? x / peak_at : pow(1 - (x - peak_at) / (1 - peak_at), 1.6);
        put(b, s + i, bd * vol * e, 0, 0.3); }
}
static void growl(Buf *b, double at, double dur, double f1, double f2, double vol) {
    int n = (int)(dur * SR), s = (int)(at * SR); double p = 0, lp = 0, lq = 0;
    for (int i = 0; i < n; i++) { double x = (double)i / n, t = (double)i / SR; p += f1 * pow(f2 / f1, x) * (1 + 0.05 * sin(2 * PI * 23 * t)) / SR; p -= floor(p);
        double v = tanh(3 * ((2 * p - 1) * (0.6 + 0.4 * sin(2 * PI * 31 * t)) + 0.4 * rnd())), k = 0.03 + 0.13 * sin(PI * x);
        lp += k * (v - lp); lq += k * (lp - lq); put(b, s + i, lq * vol * pow(sin(PI * pow(x, 0.6)), 0.8), 0, 0.4); }
}
static void effects(void) {
    Buf b;
    b = make(0.09, 0); glass(&b, 0, 79, 0.5, 0, 0.012); tick(&b, 0, 0.004, 0.4, 0); save(&b, "tap", 0.45, 0);
    b = make(0.16, 0); sweep(&b, 0, 0.15, 900, 3200, 0.7, 0.8, 0.25); save(&b, "deal", 0.35, 0);
    b = make(0.34, 0); sweep(&b, 0, 0.32, 350, 3800, 0.4, 1, 0.75); save(&b, "throw", 0.60, 0);
    b = make(0.60, 0); drum(&b, 0, 70, 0.11, 1, 0); sweep(&b, 0, 0.35, 2600, 300, 0.6, 0.9, 0.02); tick(&b, 0, 0.03, 0.7, 0); room(&b, 0.25, 0.6); save(&b, "hit", 0.85, 0);
    b = make(0.90, 0); drum(&b, 0, 48, 0.2, 1.2, 0); drum(&b, 0.03, 90, 0.08, 0.8, 0); sweep(&b, 0, 0.7, 3600, 180, 0.5, 1, 0.02); room(&b, 0.35, 0.7); save(&b, "bighit", 0.92, 0);
    b = make(1.30, 0); glass(&b, 0, 81, 0.5, 0, 0.25); glass(&b, 0.07, 86, 0.45, 0, 0.25); glass(&b, 0.14, 93, 0.35, 0, 0.3); room(&b, 0.5, 0.75); save(&b, "lamp", 0.55, 0);
    b = make(1.00, 0); for (int i = 0; i < 6; i++) { glass(&b, i * 0.045, 62 + (i * 5) % 7, 0.25, 0, 0.03); tick(&b, i * 0.045, 0.012, 0.4, 0); } drum(&b, 0.30, 52, 0.18, 1.2, 0); glass(&b, 0.30, 45, 0.6, 0, 0.12); room(&b, 0.3, 0.7); save(&b, "anchor", 0.80, 0);
    b = make(2.00, 0); static const double part[6] = {1, 2.0, 2.4, 3.0, 4.2, 5.4}; for (int i = 0; i < 6; i++) glass(&b, 0, 62 + 12 * log2(part[i]), 0.55 / (i + 1), 0, 0.55 / sqrt(i + 1)); tick(&b, 0, 0.01, 0.3, 0); room(&b, 0.5, 0.78); save(&b, "bell", 0.62, 0);
    b = make(1.20, 0); growl(&b, 0, 1.0, 95, 52, 1); room(&b, 0.4, 0.75); save(&b, "roar", 0.75, 0);
    b = make(1.20, 0); drum(&b, 0.02, 40, 0.26, 1.3, 0); sweep(&b, 0, 1.0, 1800, 140, 0.35, 1.1, 0.06); growl(&b, 0, 0.35, 140, 60, 0.8); room(&b, 0.35, 0.72); save(&b, "strike", 0.95, 0);
    b = make(1.00, 0); for (int i = 0; i < 4; i++) glass(&b, i * 0.08, 57 + i * 3, 0.4, 0, 0.2); sweep(&b, 0, 0.7, 300, 1200, 0.6, 0.3, 0.5); room(&b, 0.5, 0.75); save(&b, "heal", 0.50, 0);
    b = make(1.80, 0); static const int up[6] = {62, 66, 69, 74, 78, 81}; for (int i = 0; i < 6; i++) glass(&b, i * 0.085, up[i], 0.4, 0, 0.35); room(&b, 0.55, 0.8); save(&b, "tame", 0.65, 0);
    b = make(1.30, 0); sweep(&b, 0, 0.6, 250, 2400, 0.5, 0.8, 0.6); glass(&b, 0.35, 74, 0.5, 0, 0.35); glass(&b, 0.35, 81, 0.35, 0, 0.35); room(&b, 0.5, 0.78); save(&b, "beacon", 0.70, 0);
    b = make(1.60, 0); growl(&b, 0, 0.8, 70, 34, 0.7); sweep(&b, 0.1, 1.3, 900, 120, 0.4, 1, 0.2); for (int i = 0; i < 9; i++) glass(&b, 0.3 + i * 0.11, 60 + (i * 7) % 13, 0.12, 0, 0.03); room(&b, 0.4, 0.78); save(&b, "sink", 0.75, 0);
    b = make(1.50, 0); sweep(&b, 0, 1.2, 140, 1500, 0.4, 1, 0.65); drum(&b, 0.75, 44, 0.25, 0.9, 0); growl(&b, 0.6, 0.8, 60, 84, 0.6); room(&b, 0.4, 0.76); save(&b, "arrive", 0.75, 0);
    b = make(4.20, 0); static const Note w[] = {{69,1},{74,1},{78,1},{81,2},{79,1},{81,4}}; double t = 0; for (int i = 0; i < 6; i++) { reed(&b, t, w[i].len * 0.24, w[i].m, 0.4, 0); glass(&b, t, w[i].m + 12, 0.25, 0, 0.5); t += w[i].len * 0.24; }
    for (int i = 0; i < 3; i++) { static const int c[3] = {50, 57, 66}; strings(&b, 1.4, 1.4, c[i], 0.6, 0, 1500, 0.08); } drum(&b, 1.44, 55, 0.3, 1, 0); room(&b, 0.5, 0.82); save(&b, "win", 0.80, 0);
    b = make(3.80, 0); static const int d[4] = {65, 63, 60, 57}; for (int i = 0; i < 4; i++) { strings(&b, i * 0.42, i == 3 ? 1.2 : 0.4, d[i], 0.6, 0, 900, 0.06); strings(&b, i * 0.42, i == 3 ? 1.2 : 0.4, d[i] - 15, 0.6, 0, 600, 0.06); } drum(&b, 1.26, 40, 0.4, 1, 0); sweep(&b, 1.3, 2.0, 700, 90, 0.4, 0.5, 0.2); room(&b, 0.5, 0.82); save(&b, "lose", 0.75, 0);
}

int main(int argc, char **argv) {
    const char *what = argc > 1 ? argv[1] : "all"; int all = !strcmp(what, "all");
    seed = 20261223;
    if (all || !strcmp(what, "menu")) menu();
    if (all || !strcmp(what, "battle")) battle();
    if (all || !strcmp(what, "abyss")) abyss();
    if (all || !strcmp(what, "effects")) effects();
    return 0;
}
