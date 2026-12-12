/* kz: LZ compressor for the Knights of Xentar pictures (decoder: src/kz.asm).
 *
 *   kz IN OUT WB [P] compress IN (rows of WB bytes, at most 64K) to OUT;
 *                    P = extra cost of a match in bits (decoding speed)
 *
 * Format: a bit stream (bits taken MSB first from bytes of the stream, a new
 * byte fetched when the bits run out) mixed with whole bytes (literals and
 * offset low bytes, read where they come).  gamma(n), n >= 1: k zero bits,
 * then n in k + 1 bits (its top bit is the 1 that ends the zeros).
 *
 *   literals: n = gamma, n bytes
 *   then (after literals) bit 0: match at the last offset, length gamma
 *                         bit 1: new offset
 *        (after a match)  bit 0: literals, bit 1: new offset
 *   new offset: rows back r + 1 = gamma (256: end), then the columns back
 *   c: a byte, and one more bit (c + 256) when WB > 255; offset = r * WB +
 *   c (the decoder needs no division); length gamma + 1
 * The stream starts with literals; the last offset starts at 1.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define MAXN 65536
#define INF 0x3fffffff
#define DEPTH 256
#define MAXLIT 256

static unsigned char in[MAXN];
static int n, pen, wb;
static int head[1 << 16], prevp[MAXN];

static int gbits(int v) { int k = 0; while ((v >> k) > 1) k++; return 2 * k + 1; }

/* states: 0 = after literals, 1 = after a match */
static int cost[2][MAXN + 1], from[2][MAXN + 1], fkind[2][MAXN + 1], foff[2][MAXN + 1], last[2][MAXN + 1];

static unsigned char out[MAXN * 2];
static int op, bitpos, bitbyte;
static void putbit(int b) {
    if (bitpos == 0) { bitbyte = op++; out[bitbyte] = 0; bitpos = 8; }
    bitpos--;
    if (b) out[bitbyte] |= 1 << bitpos;
}
static void putgamma(int v) {
    int k = 0; while ((v >> k) > 1) k++;
    for (int i = 0; i < k; i++) putbit(0);
    for (int i = k; i >= 0; i--) putbit((v >> i) & 1);
}
static void putbyte(int b) { out[op++] = b; }

static int offcost(int off) { return gbits(off / wb + 1) + 8 + (wb > 255); }

static void relax(int s, int i, int c, int kind, int off, int lastoff) {
    if (c < cost[s][i]) { cost[s][i] = c; from[s][i] = -1; fkind[s][i] = kind; foff[s][i] = off; last[s][i] = lastoff; }
}

int main(int argc, char **argv) {
    FILE *f = fopen(argv[1], "rb");
    n = fread(in, 1, MAXN, f); fclose(f);
    wb = atoi(argv[3]);
    pen = argc > 4 ? atoi(argv[4]) : 0;
    for (int s = 0; s < 2; s++) for (int i = 0; i <= n; i++) cost[s][i] = INF;
    static int src[2][MAXN + 1];
    /* start: as if after a match (literals first, no flag) */
    cost[1][0] = -1; last[1][0] = 1;
    memset(head, -1, sizeof head);
    for (int i = 0; i < n; i++) {
        /* from state 1 at i (after a match, or the start): literals */
        if (cost[1][i] < INF) {
            int base = cost[1][i] + 1;
            for (int L = 1; L <= MAXLIT && i + L <= n; L++) {
                int c = base + gbits(L) + 8 * L;
                if (c < cost[0][i + L]) { cost[0][i + L] = c; src[0][i + L] = i; fkind[0][i + L] = 0; foff[0][i + L] = L; last[0][i + L] = last[1][i]; }
            }
        }
        /* matches from both states */
        if (i + 1 < n) {
            int cand[DEPTH + 2], nc = 0;
            int hk = in[i] | in[i + 1] << 8;
            for (int p = head[hk], d = 0; p >= 0 && d < DEPTH; p = prevp[p], d++) cand[nc++] = i - p;
            for (int s = 0; s < 2; s++) {
                if (cost[s][i] >= INF) continue;
                int lo = last[s][i];
                /* rep match (only after literals) */
                if (s == 0 && lo <= i) {
                    int m = 0; while (i + m < n && in[i + m] == in[i + m - lo]) m++;
                    for (int L = 1; L <= m; L++) {
                        int c = cost[0][i] + 1 + gbits(L) + pen;
                        if (c < cost[1][i + L]) { cost[1][i + L] = c; src[1][i + L] = i | (s << 30); fkind[1][i + L] = 1; foff[1][i + L] = lo; last[1][i + L] = lo; }
                    }
                }
                for (int k = 0; k < nc; k++) {
                    int off = cand[k];
                    if (off > 65535 || off / wb + 1 >= 256) continue;
                    int m = 0; while (i + m < n && in[i + m] == in[i + m - off]) m++;
                    if (m < 2) continue;
                    int oc = cost[s][i] + 1 + offcost(off) + pen;
                    for (int L = 2; L <= m; L++) {
                        if (L > 40 && L < m && (L & (L - 1))) continue;
                        int c = oc + gbits(L - 1);
                        if (c < cost[1][i + L]) { cost[1][i + L] = c; src[1][i + L] = i | (s << 30); fkind[1][i + L] = 2; foff[1][i + L] = off; last[1][i + L] = off; }
                    }
                }
            }
            prevp[i] = head[hk]; head[hk] = i;
        }
    }
    /* back-track */
    int s = cost[0][n] <= cost[1][n] ? 0 : 1, i = n;
    static int sk[MAXN], so[MAXN], sl[MAXN]; int ns = 0;
    while (i > 0) {
        int k = fkind[s][i], o = foff[s][i];
        int j = src[s][i] & 0x3fffffff, ps = (k == 0) ? 1 : (src[s][i] >> 30) & 1;
        sk[ns] = k; so[ns] = o; sl[ns] = i - j; ns++;
        i = j; s = ps;
    }
    op = 0; bitpos = 0;
    int pos = 0, st = 1;
    for (int t = ns - 1; t >= 0; t--) {
        int k = sk[t], L = sl[t], o = so[t];
        if (k == 0) {
            if (st == 1 && pos > 0) putbit(0);
            putgamma(L); for (int q = 0; q < L; q++) putbyte(in[pos + q]); st = 0;
        } else if (k == 1) {
            putbit(0); putgamma(L); st = 1;
        } else {
            putbit(1);
            putgamma(o / wb + 1); putbyte((o % wb) & 255); if (wb > 255) putbit((o % wb) >> 8);
            putgamma(L - 1); st = 1;
        }
        pos += L;
    }
    putbit(1); putgamma(256);           /* end */
    f = fopen(argv[2], "wb"); fwrite(out, 1, op, f); fclose(f);
    return 0;
}
