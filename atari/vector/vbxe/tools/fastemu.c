/* The machine of tools/atari_emu.py in C (see tools/fastemu.py): 6502 with the documented opcodes and
 * their cycles, the vertical blank, joystick shadows, and VBXE's window, palette and blitter. */
#include <stdint.h>
typedef uint8_t u8; typedef uint16_t u16;
typedef struct {
    int64_t cycles, next_frame, blit_time, frame, blit_clocks, blit_blocks;
    int32_t pc, a, x, y, sp, p, bank, memc, csel, psel, random, skstat, kbcode, in_vbi, error, stop_pc, cart, consol, frame_len, blit_on, blit_addr;
    u8 *ram, *vram, *vregs, *palette, *rom;          /* rom: 1 MB AtariMax, cart: its bank, 128+ = off */
} M;
#define BAD(n) do { m->error = (n); return -1; } while (0)
/* The blitter runs beside the processor, block by block: a list that is changed too late is drawn wrong here too.
 * Memory clocks left for it per processor cycle: 912 a line for 105 cycles, less the 264 that the picture needs. */
static int64_t wait_cycles(M *m, int64_t from, int64_t clocks) {      /* when are so many clocks over? in 1/16 cycles */
    int64_t t = from;
    while (clocks > 0) {
        int64_t in = (t / 16 - (m->next_frame - m->frame_len)) % m->frame_len; if (in < 0) in += m->frame_len;
        int line = in / 105; int shown = line >= 88 && line < 304;    /* the frame begins at line 248 */
        int rate = shown ? 648 : 912;                                 /* clocks for 105 cycles */
        int64_t left = (105 - in % 105) * 16, can = left * rate / (105 * 16);
        if (can < 1) can = 1;
        if (can >= clocks) return t + clocks * 105 * 16 / rate;
        clocks -= can; t += left;
    }
    return t;
}
static void one(M *m) {
    u8 *vr = m->vram, b[21]; int addr = m->blit_addr; int64_t acc = 21;
    for (int i = 0; i < 21; i++) b[i] = vr[(addr + i) & 0x7ffff];
    int src = b[0] | b[1] << 8 | (b[2] & 7) << 16, ssy = (int16_t)((b[3] | b[4] << 8) << 3) >> 3, ssx = (int8_t)b[5];
    int dst = b[6] | b[7] << 8 | (b[8] & 7) << 16, dsy = (int16_t)((b[9] | b[10] << 8) << 3) >> 3, dsx = (int8_t)b[11];
    int w = (b[12] | (b[13] & 1) << 8) + 1, h = b[14] + 1, mode = b[20] & 7;
    if (b[17] || b[18] || b[19]) { m->error = 0x1000000 | addr; return; }
    if (mode > 5) { m->error = 0x2000000 | addr; return; }
    if (b[15]) acc += (int64_t)w * h;
    for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
        int sa = (src + y * ssy + x * ssx) & 0x7ffff, da = (dst + y * dsy + x * dsx) & 0x7ffff;
        u8 s = (b[15] ? vr[sa] & b[15] : 0) ^ b[16], d;
        if (!mode) { vr[da] = s; acc++; }
        else if (mode == 1) { if (s) { vr[da] = s; acc++; } }
        else if (s || mode == 4) { d = vr[da]; vr[da] = mode == 2 ? d + s : mode == 3 ? d | s : mode == 4 ? d & s : d ^ s; acc += 2; }
    }
    m->blit_clocks += acc; m->blit_blocks++;
    m->blit_time = wait_cycles(m, m->blit_time, acc);
    if (b[20] & 8) m->blit_addr += 21; else m->blit_on = 0;
}
static void blit_to_now(M *m) { while (m->blit_on && m->blit_time <= m->cycles * 16) one(m); }
static void blit(M *m) {
    u8 *v = m->vregs;
    if (m->blit_on || m->blit_time > m->cycles * 16) { m->error = 0x4000000; return; }      /* started while busy */
    m->blit_addr = v[0x50] | v[0x51] << 8 | (v[0x52] & 7) << 16; m->blit_on = 1; m->blit_time = m->cycles * 16;
}
#define BUSY(m) (blit_to_now(m), m->blit_on || m->blit_time > m->cycles * 16)
static inline u8 rd(M *m, int a) {
    a &= 0xffff;
    if (a >= 0x9000 && a < 0xa000 && (m->memc & 8) && (m->bank & 0x80)) return blit_to_now(m), m->vram[(m->bank & 0x7f) * 4096 + a - 0x9000];
    if (a >= 0xa000 && a < 0xc000 && m->cart < 128) return m->rom[m->cart * 8192 + a - 0xa000];
    if (a >= 0xd000 && a < 0xd800) {
        if (a >> 8 == 0xd5 && m->rom) m->cart = a & 255;
        if (a >> 8 == 0xd6) { int r = a & 255; return r == 0x40 ? 0x10 : r == 0x53 ? BUSY(m) : m->vregs[r]; }
        switch (a) {
        case 0xd40f: return 0x40; case 0xd014: return m->frame_len < 30000 ? 15 : 1; case 0xd01f: return m->consol;
        case 0xd20a: return m->random = (m->random * 73 + 41) & 255;
        case 0xd20f: return m->skstat; case 0xd209: return m->kbcode;
        case 0xd010: return m->ram[0x284]; case 0xd300: return m->ram[0x278] | 0xf0; }
    }
    return m->ram[a];
}
static inline void wr(M *m, int a, u8 v) {
    a &= 0xffff;
    if (a >= 0x9000 && a < 0xa000 && (m->memc & 8) && (m->bank & 0x80)) { blit_to_now(m); m->vram[(m->bank & 0x7f) * 4096 + a - 0x9000] = v; return; }
    if (a >> 8 == 0xd6) {
        int r = a & 255; m->vregs[r] = v;
        if (r == 0x5e) m->memc = v; else if (r == 0x5f) m->bank = v; else if (r == 0x44) m->csel = v; else if (r == 0x45) m->psel = v & 3;
        else if (r >= 0x46 && r <= 0x48) { m->palette[(m->psel * 256 + m->csel) * 3 + r - 0x46] = v; if (r == 0x48) m->csel = (m->csel + 1) & 255; }
        else if (r == 0x53 && (v & 1)) blit(m);
        return;
    }
    if (a >= 0xa000 && a < 0xc000 && m->cart < 128) return;
    if (a >> 8 == 0xd5 && m->rom) { m->cart = a & 255; return; }
    m->ram[a] = v;                      /* (POKEY's registers too, for tools/music.py) */
}
enum { C = 1, Z = 2, I = 4, D = 8, B = 16, U = 32, V = 64, N = 128 };
#define NZ(v) (m->p = (m->p & ~(N | Z)) | ((v) & 0x80) | (((v) & 255) ? 0 : Z))
static void push(M *m, int v) { m->ram[0x100 + m->sp] = v; m->sp = (m->sp - 1) & 255; }
static int pull(M *m) { m->sp = (m->sp + 1) & 255; return m->ram[0x100 + m->sp]; }
static void pushw(M *m, int v) { push(m, v >> 8 & 255); push(m, v & 255); }
static int pullw(M *m) { int l = pull(m); return l | pull(m) << 8; }
static int adc(M *m, int v) {          /* binary and decimal, flags as on the NMOS 6502 */
    int c = m->p & C, r = m->a + v + c;
    if (m->p & D) {
        int lo = (m->a & 15) + (v & 15) + c, hi = (m->a >> 4) + (v >> 4);
        if (lo > 9) { lo += 6; hi++; }
        m->p &= ~(C | V | N | Z); if (!(r & 255)) m->p |= Z; if (hi & 8) m->p |= N;
        if (~(m->a ^ v) & (m->a ^ hi << 4) & 0x80) m->p |= V;
        if (hi > 9) hi += 6; if (hi > 15) m->p |= C;
        return (hi << 4 | (lo & 15)) & 255;
    }
    m->p &= ~(C | V); if (r > 255) m->p |= C; if (~(m->a ^ v) & (m->a ^ r) & 0x80) m->p |= V;
    r &= 255; NZ(r); return r;
}
static int sbc(M *m, int v) {
    int c = m->p & C, r = m->a - v - !c, d = m->p & D, a = m->a;
    m->p &= ~(C | V); if (r >= 0) m->p |= C; if ((a ^ v) & (a ^ r) & 0x80) m->p |= V;
    NZ(r & 255);
    if (d) { int lo = (a & 15) - (v & 15) - !c, hi = (a >> 4) - (v >> 4); if (lo < 0) { lo -= 6; hi--; } if (hi < 0) hi -= 6; return (hi << 4 | (lo & 15)) & 255; }
    return r & 255;
}
static void cmp(M *m, int r, int v) { m->p = (m->p & ~C) | (r >= v ? C : 0); NZ((r - v) & 255); }
static int step(M *m) {
    int op, a = 0, v, cyc = 2, cross = 0, pc = m->pc, o;
    if (pc == 0xe45c) { int k = m->a == 7 ? 0x224 : 0x222; m->ram[k] = m->y; m->ram[k + 1] = m->x; m->pc = pullw(m) + 1; return 0; }
    if (pc == 0xe456) { m->pc = pullw(m) + 1; return 0; }
    if (pc == 0xe462) { m->y = pull(m); m->x = pull(m); m->a = pull(m); m->p = pull(m); m->pc = pullw(m); m->in_vbi = 0; return 0; }
    op = rd(m, pc); pc++;
#define B1 rd(m, pc)
#define W1 (rd(m, pc) | rd(m, pc + 1) << 8)
#define ZP (a = B1, pc++, cyc = 3)
#define ZPX (a = (B1 + m->x) & 255, pc++, cyc = 4)
#define ZPY (a = (B1 + m->y) & 255, pc++, cyc = 4)
#define ABS (a = W1, pc += 2, cyc = 4)
#define ABX (o = W1, a = (o + m->x) & 0xffff, cross = (o ^ a) >> 8 != 0, pc += 2, cyc = 4)
#define ABY (o = W1, a = (o + m->y) & 0xffff, cross = (o ^ a) >> 8 != 0, pc += 2, cyc = 4)
#define IZX (o = (B1 + m->x) & 255, a = rd(m, o) | rd(m, (o + 1) & 255) << 8, pc++, cyc = 6)
#define IZY (o = B1, o = rd(m, o) | rd(m, (o + 1) & 255) << 8, a = (o + m->y) & 0xffff, cross = (o ^ a) >> 8 != 0, pc++, cyc = 5)
#define IMM (a = pc, pc++, cyc = 2)
#define RD(mode, act) mode; cyc += cross; v = rd(m, a); act; break
#define GROUP(base, act) \
    case base + 0x01: RD(IZX, act); case base + 0x05: RD(ZP, act); case base + 0x09: RD(IMM, act); case base + 0x0d: RD(ABS, act); \
    case base + 0x11: RD(IZY, act); case base + 0x15: RD(ZPX, act); case base + 0x19: RD(ABY, act); case base + 0x1d: RD(ABX, act);
#define RMW(mode, c, act) mode; cyc = c; v = rd(m, a); act; wr(m, a, v); break
#define SHIFT(base, act) \
    case base + 0x06: RMW(ZP, 5, act); case base + 0x0a: v = m->a; act; m->a = v; break; case base + 0x0e: RMW(ABS, 6, act); \
    case base + 0x16: RMW(ZPX, 6, act); case base + 0x1e: RMW(ABX, 7, act);
#define ASL (m->p = (m->p & ~C) | v >> 7, v = v << 1 & 255, NZ(v))
#define LSR (m->p = (m->p & ~C) | (v & 1), v >>= 1, NZ(v))
#define ROL (o = m->p & C, m->p = (m->p & ~C) | v >> 7, v = (v << 1 | o) & 255, NZ(v))
#define ROR (o = m->p & C, m->p = (m->p & ~C) | (v & 1), v = v >> 1 | o << 7, NZ(v))
#define BR(cond) o = (int8_t)B1; pc++; if (cond) { a = (pc + o) & 0xffff; cyc = 3 + ((a ^ pc) >> 8 != 0); pc = a; } break
    switch (op) {
    GROUP(0x00, (m->a |= v, NZ(m->a))) GROUP(0x20, (m->a &= v, NZ(m->a))) GROUP(0x40, (m->a ^= v, NZ(m->a)))
    GROUP(0x60, m->a = adc(m, v)) GROUP(0xa0, (m->a = v, NZ(v))) GROUP(0xc0, cmp(m, m->a, v)) GROUP(0xe0, m->a = sbc(m, v))
    SHIFT(0x00, ASL) SHIFT(0x20, ROL) SHIFT(0x40, LSR) SHIFT(0x60, ROR)
    case 0x81: IZX; wr(m, a, m->a); break; case 0x85: ZP; wr(m, a, m->a); break; case 0x8d: ABS; wr(m, a, m->a); break;
    case 0x91: IZY; cyc = 6; wr(m, a, m->a); break; case 0x95: ZPX; wr(m, a, m->a); break;
    case 0x99: ABY; cyc = 5; wr(m, a, m->a); break; case 0x9d: ABX; cyc = 5; wr(m, a, m->a); break;
    case 0x86: ZP; wr(m, a, m->x); break; case 0x8e: ABS; wr(m, a, m->x); break; case 0x96: ZPY; wr(m, a, m->x); break;
    case 0x84: ZP; wr(m, a, m->y); break; case 0x8c: ABS; wr(m, a, m->y); break; case 0x94: ZPX; wr(m, a, m->y); break;
    case 0xa2: RD(IMM, (m->x = v, NZ(v))); case 0xa6: RD(ZP, (m->x = v, NZ(v))); case 0xae: RD(ABS, (m->x = v, NZ(v)));
    case 0xb6: RD(ZPY, (m->x = v, NZ(v))); case 0xbe: RD(ABY, (m->x = v, NZ(v)));
    case 0xa0: RD(IMM, (m->y = v, NZ(v))); case 0xa4: RD(ZP, (m->y = v, NZ(v))); case 0xac: RD(ABS, (m->y = v, NZ(v)));
    case 0xb4: RD(ZPX, (m->y = v, NZ(v))); case 0xbc: RD(ABX, (m->y = v, NZ(v)));
    case 0xe0: RD(IMM, cmp(m, m->x, v)); case 0xe4: RD(ZP, cmp(m, m->x, v)); case 0xec: RD(ABS, cmp(m, m->x, v));
    case 0xc0: RD(IMM, cmp(m, m->y, v)); case 0xc4: RD(ZP, cmp(m, m->y, v)); case 0xcc: RD(ABS, cmp(m, m->y, v));
    case 0x24: RD(ZP, (m->p = (m->p & ~(N | V | Z)) | (v & 0xc0) | (v & m->a ? 0 : Z)));
    case 0x2c: RD(ABS, (m->p = (m->p & ~(N | V | Z)) | (v & 0xc0) | (v & m->a ? 0 : Z)));
    case 0xe6: RMW(ZP, 5, (v = (v + 1) & 255, NZ(v))); case 0xee: RMW(ABS, 6, (v = (v + 1) & 255, NZ(v)));
    case 0xf6: RMW(ZPX, 6, (v = (v + 1) & 255, NZ(v))); case 0xfe: RMW(ABX, 7, (v = (v + 1) & 255, NZ(v)));
    case 0xc6: RMW(ZP, 5, (v = (v - 1) & 255, NZ(v))); case 0xce: RMW(ABS, 6, (v = (v - 1) & 255, NZ(v)));
    case 0xd6: RMW(ZPX, 6, (v = (v - 1) & 255, NZ(v))); case 0xde: RMW(ABX, 7, (v = (v - 1) & 255, NZ(v)));
    case 0xe8: m->x = (m->x + 1) & 255; NZ(m->x); break; case 0xc8: m->y = (m->y + 1) & 255; NZ(m->y); break;
    case 0xca: m->x = (m->x - 1) & 255; NZ(m->x); break; case 0x88: m->y = (m->y - 1) & 255; NZ(m->y); break;
    case 0xaa: m->x = m->a; NZ(m->x); break; case 0xa8: m->y = m->a; NZ(m->y); break;
    case 0x8a: m->a = m->x; NZ(m->a); break; case 0x98: m->a = m->y; NZ(m->a); break;
    case 0xba: m->x = m->sp; NZ(m->x); break; case 0x9a: m->sp = m->x; break;
    case 0x10: BR(!(m->p & N)); case 0x30: BR(m->p & N); case 0x50: BR(!(m->p & V)); case 0x70: BR(m->p & V);
    case 0x90: BR(!(m->p & C)); case 0xb0: BR(m->p & C); case 0xd0: BR(!(m->p & Z)); case 0xf0: BR(m->p & Z);
    case 0x18: m->p &= ~C; break; case 0x38: m->p |= C; break; case 0x58: m->p &= ~I; break; case 0x78: m->p |= I; break;
    case 0xb8: m->p &= ~V; break; case 0xd8: m->p &= ~D; break; case 0xf8: m->p |= D; break; case 0xea: break;
    case 0x48: push(m, m->a); cyc = 3; break; case 0x68: m->a = pull(m); NZ(m->a); cyc = 4; break;
    case 0x08: push(m, m->p | B | U); cyc = 3; break; case 0x28: m->p = pull(m) | B | U; cyc = 4; break;
    case 0x4c: pc = W1; cyc = 3; break; case 0x6c: a = W1; pc = rd(m, a) | rd(m, (a & 0xff00) | ((a + 1) & 255)) << 8; cyc = 5; break;
    case 0x20: a = W1; pushw(m, pc + 1); pc = a; cyc = 6; break; case 0x60: pc = (pullw(m) + 1) & 0xffff; cyc = 6; break;
    case 0x40: m->p = pull(m) | B | U; pc = pullw(m); cyc = 6; break;
    default: m->error = 0x3000000 | op << 16 | ((pc - 1) & 0xffff); return -1;
    }
    m->pc = pc & 0xffff; m->cycles += cyc; return m->error ? -1 : 0;
}
static void boundary(M *m) {
    u8 *r = m->ram;
    blit_to_now(m);
    m->next_frame += m->frame_len; if (!++r[0x14]) r[0x13]++;
    m->frame++;
    if (!(r[0xd301] & 1)) {
        if (!(r[0xd40e] & 0x40)) return;
        pushw(m, m->pc); push(m, m->p); m->p |= I; m->pc = r[0xfffa] | r[0xfffb] << 8; return;
    }
    if (m->in_vbi) return;
    m->in_vbi = 1; pushw(m, m->pc); push(m, m->p); push(m, m->a); push(m, m->x); push(m, m->y); m->pc = r[0x224] | r[0x225] << 8;
}
int frames(M *m, int n) {
    while (n--) {
        while (m->cycles < m->next_frame) { if (step(m)) return m->error; if (m->pc == m->stop_pc) return 0; }
        boundary(m);
    }
    return 0;
}
/* at least one instruction, then on to one of the places */
int run_to(M *m, int a, int *at, int n) {
    for (;;) {
        if (step(m)) return m->error;
        if (m->cycles >= m->next_frame) boundary(m);
        if (m->in_vbi) continue;
        if (m->pc == a) return 0;
        for (int i = 0; i < n; i++) if (m->pc == at[i]) return 0;
    }
}
