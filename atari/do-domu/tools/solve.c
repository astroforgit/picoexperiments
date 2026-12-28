/* All plans of k steps on one board (tools/design.py).  m: 96 cells of . # * R D F.
 * out: solutions, steps and bumps of the shortest, its number, plans that end in a hole
 * or loop, solutions that win before the plan repeats once. */
#include <string.h>
static int run(const char *m, int start, const int *d, int k, int *bumps, unsigned char *path) {
    int p = start, has = 0, i = 0, b = 0;
    for (int n = 0; n < 96 * 2 * 8; n++) {
        int x = p % 12, y = p / 12, q = d[i];
        int nx = x + (q == 1) - (q == 3), ny = y + (q == 2) - (q == 0);
        if (nx < 0 || nx > 11 || ny < 0 || ny > 7 || m[ny * 12 + nx] == '#') b++; else p = ny * 12 + nx;
        if (path) path[p] = 1;
        if (m[p] == 'D') has = 1;
        if (m[p] == '*') return -(n + 1);
        if (has && m[p] == 'F') { *bumps = b; return n + 1; }
        if (++i == k) i = 0;
        if (n > 60) return 0;           /* nobody waits longer: counts as a loop */
    }
    return 0;
}
void solve(const char *m, int k, int *out, unsigned char *path) {
    int start = 0, d[8], b;
    while (m[start] != 'R') start++;
    memset(out, 0, 7 * sizeof(int));
    for (int c = 0; c < 1 << 2 * k; c++) {
        for (int i = 0; i < k; i++) d[i] = c >> 2 * (k - 1 - i) & 3;
        int r = run(m, start, d, k, &b, 0);
        if (r > 0) {
            if (!out[0]++ || r < out[1]) { out[1] = r; out[2] = b; out[3] = c; }
            if (r <= k) out[6]++;
        } else if (r) out[4]++; else out[5]++;
    }
    memset(path, 0, 96);
    if (out[0]) {
        for (int i = 0; i < k; i++) d[i] = out[3] >> 2 * (k - 1 - i) & 3;
        run(m, start, d, k, &b, path);
    }
}
