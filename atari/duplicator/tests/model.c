/* The rules of Duplicators as a fast model: tested against the official engine, and used as a solver.
   build:  python3 tools/levels.py > bin/levels.h && gcc -O2 -Ibin -o bin/model tests/model.c
   bin/model play < games.txt        the same answers as tests/engine.js
   bin/model random SEED N           N random games: LEVEL PATH
   bin/model solve LEVEL [MB]        shortest solution                                                        */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "levels.h"
#define N 187
typedef unsigned char u8;
enum { NONE, P, C, K, E, D, DX };
static const int dx[4] = {0, 0, -1, 1}, dy[4] = {-1, 1, 0, 0};      /* up down left right */
static int nb[4][N];
static const u8 *base;
typedef struct { u8 obj[N], gate[N], an[N], anobj[N], on[N], sv[N], sh[N]; } S;   /* gate: 1 = closed */
static int again, won;

static void init(int lv, S *s) {
  memset(s, 0, sizeof *s);
  base = BASE[lv];
  for (int i = 0; i < N; i++) {
    s->obj[i] = OBJ[lv][i] & 7;
    s->gate[i] = base[i] == 9 || base[i] == 10;
    s->on[i] = (base[i] == 5 || base[i] == 6) && !(OBJ[lv][i] & 8);
    for (int d = 0; d < 4; d++) {
      int x = i % 17 + dx[d], y = i / 17 + dy[d];
      nb[d][i] = x < 0 || x > 16 || y < 0 || y > 10 ? -1 : y * 17 + x;
    }
  }
}
static int wall(int i) { return base[i] >= 1 && base[i] <= 4; }
static int full(S *s, int i) { return s->obj[i] || wall(i) || s->gate[i]; }
static int thing(int o) { return o >= P && o <= E; }

static void tick(S *s, int in) {                /* in: direction or -1 */
  signed char mv[N];
  memset(mv, -1, N);
  again = 0;
  if (in >= 0) {
    for (int i = 0; i < N; i++) if (s->obj[i] == P)
      for (int k = i; k >= 0 && thing(s->obj[k]); k = nb[in][k]) mv[k] = in;
    for (int i = 0; i < N; i++) if (s->obj[i] == K && mv[i] >= 0) {
      int k = nb[in][i];
      if (k >= 0 && s->obj[k] == D) { s->obj[i] = 0; mv[i] = -1; s->obj[k] = DX; again = 1; }
    }
  }
  for (int d = 0; d < 4; d++) for (int i = 0; i < N; i++) if (s->obj[i] == E) {
    int k = nb[d][i];
    u8 *seen = d < 2 ? s->sv : s->sh;
    if (k >= 0 && seen[k] && !full(s, k) ) { mv[i] = d; seen[k] = 0; again = 1; }
    else if (k >= 0 && seen[k] && s->obj[k] == P) { mv[i] = d; seen[k] = 0; again = 1; }
  }
  for (int d = 0; d < 4; d++) for (int i = 0; i < N; i++) if (s->obj[i] == E && mv[i] == d) {
    int k = nb[d][i];
    if (k >= 0 && s->obj[k] == P) { s->obj[i] = 0; mv[i] = -1; s->obj[k] = E; mv[k] = -1; again = 1; }
  }
  for (int i = 0; i < N; i++) if (s->an[i]) {
    again = 1;
    if (s->anobj[i]) { if (s->an[i] == 4) { s->obj[i] = s->anobj[i]; s->an[i] = s->anobj[i] = 0; mv[i] = -1; } else s->an[i]++; }
    else if (s->an[i] == 5) s->an[i] = 0; else s->an[i]++;
  }
  for (int more = 1; more;) {
    more = 0;
    for (int c = 0; c < N; c++) {               /* column by column, like the engine */
      int i = c % 11 * 17 + c / 11, k = mv[i] >= 0 ? nb[(int)mv[i]][i] : -1;
      if (k >= 0 && !full(s, k)) { s->obj[k] = s->obj[i]; s->obj[i] = 0; mv[i] = -1; more = 1; }
    }
  }
  /* late */
  for (int g = 0; g < 2; g++) {
    int up = 0, down = 0;
    for (int i = 0; i < N; i++) if (base[i] == 7 + g) { if (thing(s->obj[i])) down = 1; else up = 1; }
    for (int i = 0; i < N; i++) if (base[i] == 9 + g) { if (down) s->gate[i] = 0; else if (up && !thing(s->obj[i])) s->gate[i] = 1; }
  }
  for (int more = 1; more;) {
    more = 0;
    for (int i = 0; i < N; i++) if (s->obj[i] == DX) for (int d = 0; d < 4; d++) {
      int k = nb[d][i];
      if (k >= 0 && s->obj[k] == D) { s->obj[k] = DX; more = again = 1; }
    }
  }
  for (int i = 0; i < N; i++) if (s->obj[i] == DX) s->obj[i] = 0;
  memset(s->sv, 0, N); memset(s->sh, 0, N);
  for (int i = 0; i < N; i++) if (s->obj[i] == P) {
    s->sv[i] = s->sh[i] = 1;
    for (int d = 0; d < 4; d++)
      for (int k = nb[d][i]; k >= 0 && !wall(k) && !s->gate[k] && s->obj[k] != E && s->obj[k] != D; k = nb[d][k]) (d < 2 ? s->sv : s->sh)[k] = 1;
  }
  for (int i = 0; i < N; i++) if (s->obj[i] == E) for (int d = 0; d < 4; d++) {
    int k = nb[d][i];
    if (k >= 0 && (d < 2 ? s->sv : s->sh)[k]) again = 1;
  }
  int a = -1, b = -1;
  for (int i = 0; i < N; i++) { if (base[i] == 5) a = i; if (base[i] == 6) b = i; }
  if (a >= 0 && b >= 0 && s->on[a] && s->on[b]) {
    int oa = s->obj[a], ob = s->obj[b];
    if (thing(oa) && !thing(ob)) { s->an[b] = 1; s->anobj[b] = oa; s->on[a] = s->on[b] = 0; again = 1; }
    else if (thing(ob) && !thing(oa)) { s->an[a] = 1; s->anobj[a] = ob; s->on[a] = s->on[b] = 0; again = 1; }
    else if (thing(oa) && oa == ob) { s->obj[a] = s->obj[b] = 0; s->an[a] = s->an[b] = 1; s->anobj[a] = s->anobj[b] = 0; s->on[a] = s->on[b] = 0; again = 1; }
  }
  if (a >= 0 && !s->on[a] && !thing(s->obj[a]) && !s->an[a]) s->on[a] = 1;
  if (b >= 0 && !s->on[b] && !thing(s->obj[b]) && !s->an[b]) s->on[b] = 1;
  for (int i = 0; i < N; i++) if (s->obj[i] == P && base[i] >= 11 && base[i] <= 13) won = 1;
}
static void turn(S *s, int d) {
  S old = *s;
  won = 0;
  tick(s, d);
  while (again && !won && memcmp(&old, s, sizeof old)) { old = *s; tick(s, -1); }
}
static void show(S *s) {
  for (int i = 0; i < N; i++)
    putchar(s->obj[i] ? " PCKED"[s->obj[i]] : s->gate[i] ? 'G' : (base[i] == 5 || base[i] == 6) && !s->on[i] ? 'o' : wall(i) ? '#' : '.');
}
static int dir(int c) { return (int)(strchr("UDLR", c) - "UDLR"); }

/* ---- solver: every state at rest is obj + gates + pads, packed to 4 bits a field that is no wall ---- */
static int cells[N], nc, bytes;
static void pack(S *s, u8 *p) {
  memset(p, 0, bytes);
  for (int n = 0; n < nc; n++) { int i = cells[n], v = s->obj[i] | (s->gate[i] | s->on[i]) << 3; p[n / 2] |= v << (n & 1) * 4; }
}
static void unpack(const u8 *p, S *s) {
  memset(s, 0, sizeof *s);
  for (int n = 0; n < nc; n++) { int i = cells[n], v = p[n / 2] >> (n & 1) * 4 & 15; s->obj[i] = v & 7; if (v & 8) { if (base[i] == 9 || base[i] == 10) s->gate[i] = 1; else s->on[i] = 1; } }
  for (int i = 0; i < N; i++) if (s->obj[i] == P) { s->sv[i] = s->sh[i] = 1; }      /* rest: the look only matters next to an enemy */
  for (int i = 0; i < N; i++) if (s->obj[i] == P) for (int d = 0; d < 4; d++)
    for (int k = nb[d][i]; k >= 0 && !wall(k) && !s->gate[k] && s->obj[k] != E && s->obj[k] != D; k = nb[d][k]) (d < 2 ? s->sv : s->sh)[k] = 1;
}
static void solve(int lv, long mb) {
  S s;
  init(lv, &s);
  for (int i = 0; i < N; i++) if (!wall(i)) cells[nc++] = i;
  bytes = (nc + 1) / 2;
  long max = mb * 1048576 / (bytes + 5 + 8), size = 1;
  while (size < max * 1.4) size *= 2;
  u8 *st = malloc(max * bytes), *how = malloc(max);
  int *from = malloc(max * 4), *hash = calloc(size, 4);
  long n = 1, at = 0;
  u8 t[N];
  pack(&s, st); from[0] = -1;
  for (; at < n && n < max - 4; at++) for (int d = 0; d < 4; d++) {
    if (at) unpack(st + at * bytes, &s); else init(lv, &s);
    turn(&s, d);
    int live = 0;
    for (int i = 0; i < N; i++) live |= s.obj[i] == P;
    if (won) {
      char path[4096]; int l = 0;
      path[l++] = "UDLR"[d];
      for (long k = at; k > 0; k = from[k]) path[l++] = "UDLR"[how[k]];
      printf("%d ", lv + 1);
      while (l) putchar(path[--l]);
      printf("\n"); fprintf(stderr, "level %d: %ld states\n", lv + 1, n);
      return;
    }
    if (!live) continue;
    pack(&s, t);
    unsigned long h = 1469598103934665603ul;
    for (int i = 0; i < bytes; i++) h = (h ^ t[i]) * 1099511628211ul;
    h ^= h >> 29;
    for (h &= size - 1; hash[h] && memcmp(st + (long)(hash[h] - 1) * bytes, t, bytes); h = (h + 1) & (size - 1));
    if (hash[h]) continue;
    memcpy(st + n * bytes, t, bytes); from[n] = at; how[n] = d; hash[h] = ++n;
  }
  printf("%d ? %s after %ld states\n", lv + 1, at >= n ? "NO SOLUTION" : "memory full", n);
}
int main(int c, char **v) {
  static char line[9999], path[9000];
  int lv;
  if (c > 2 && !strcmp(v[1], "solve")) solve(atoi(v[2]) - 1, c > 3 ? atol(v[3]) : 300);
  else if (c > 3 && !strcmp(v[1], "random")) {
    srand(atoi(v[2]));
    for (int n = atoi(v[3]), i = 0; i < n; i++) {
      printf("%d ", i % LEVELS + 1);
      for (int l = 30 + rand() % 120, d = 0; l--;) { if (rand() % 3 == 0) d = rand() % 4; putchar("UDLR"[d]); }
      puts("");
    }
  } else while (fgets(line, sizeof line, stdin)) if (sscanf(line, "%d %8999s", &lv, path) == 2) {
    S s;
    init(lv - 1, &s);
    printf("%d %s", lv, path);
    for (char *p = path; *p; p++) { turn(&s, dir(*p)); putchar(' '); show(&s); if (won) { printf(" won"); break; } }
    puts("");
  }
}
