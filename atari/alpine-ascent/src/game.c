/* Alpine Ascent by Tyler R. Davis. Native game logic for Atari XL/XE. */
typedef unsigned char byte;
typedef unsigned int word;
typedef signed char sbyte;

extern const byte tiles[8192], flags[256];
extern byte back, buttons, dark_palette, scroll_phase;
extern volatile byte music, sfx;
extern void __fastcall__ bake_section(byte section);
extern void queue(void), flush(void), present(void), next_tick(void);

/* FX 1.26 21-byte blitter control block. Addresses are 16-bit offset + bank. */
extern struct Command {
    word source;
    byte src_bank;
    word src_stride;
    sbyte sx;
    word target;
    byte dst_bank;
    word dst_stride;
    byte dx;
    word width;
    byte height, mask, color, collision, zoom, pattern, mode;
} cmd;

enum { UP = 1, DOWN = 2, LEFT = 4, RIGHT = 8, FIRE = 16, REFILL = 32 };
enum { SOLID = 1, CLIMB = 2, MAGMA = 4, ICE = 8, BUMPER = 64, OBSIDIAN = 128 };
#ifdef STOCK_ATARI
enum { CAMERA_BOTTOM=415, FOLLOW_UP=54, FOLLOW_DOWN=80 };
#else
enum { CAMERA_BOTTOM=392, FOLLOW_UP=80, FOLLOW_DOWN=104 };
#endif
static int x, y, cam;
static byte cam_fraction; /* sixteenths of a world pixel */
static byte xf, yf;                   /* fractional parts of world coordinates */
static int dx, dy;                    /* signed 8.8 pixels per tick */
static byte stage, ground, face, climbing, ice_time, climb_time, air, held, down_ticks;
static byte sprite, anim, capacity, reserves, won, never_fell;
#ifdef STOCK_ATARI
static int stamina, target;
static word target_fraction;
/* Integer and fractional halves of the PICO-8 signed 16.16 stamina target. */
#define SET_TARGET(value) do { target=(value); target_fraction=0; } while (0)
#define BELOW_CAPACITY (target < (int)capacity)
#define HAS_STAMINA (stamina > 0)
static void drain_stamina(void)
{
    if (target_fraction < 6554u) --target;
    target_fraction -= 6554u; /* PICO-8 literal 0.1 */
}
#else
static byte stamina;
static int target;                    /* tenths of a stamina point */
#define SET_TARGET(value) (target = (int)(value) * 10)
#define BELOW_CAPACITY (target < capacity * 10)
#define HAS_STAMINA stamina
#define drain_stamina() (--target)
#endif
static byte collected[18], ncoins, flag_y, flag_sprite, prev, subsec, phase, anim_clock, coin_anim;
static word high_score, seconds;
static const int coin_x[] = {40, 160, 348, 400, 536, 736, 28, 67, 195, 196, 348, 268, 408, 408, 620, 536, 652, 736};
static const int coin_y[] = {200, 176, 240, 192, 224, 112, 400, 288, 376, 132, 460, 196, 488, 84, 364, 92, 360, 208};

#ifndef STOCK_ATARI
/* Expanded inline because cc65 software-stack arguments cost a large
   part of a frame when these setters run for every primitive. */
#define address(xx, yy) do { \
    cmd.target = ((word)((yy) + 64) << 8) + (byte)((xx) + 64); \
    cmd.dst_bank = back; \
    cmd.dst_stride = 256; \
} while (0)

#define shape(w, h, op, and_mask, xor_color) do { \
    cmd.width = (w) - 1; \
    cmd.height = (byte)((h) - 1); \
    cmd.mode = (op); \
    cmd.mask = (and_mask); \
    cmd.color = (xor_color); \
} while (0)

static void fill(int xx, int yy, byte w, byte h, byte col)
{
    if (!w || !h) return;
    address(xx, yy);
    shape(w, h, 0, 0, col ? col : 16);
    queue();
}

static word sprite_addr(byte t)
{
    return ((word)(t & 240) << 6) + ((t & 15) << 3);
}

static void image(byte t, int xx, int yy, byte flip, byte w, byte h)
{
    if (xx <= -(int)w || xx >= 128 || yy <= -(int)h || yy >= 128) return;
    address(xx, yy);
    cmd.source = sprite_addr(t) + (flip ? w - 1 : 0);
    cmd.src_bank = 2;
    cmd.src_stride = 128;
    cmd.sx = flip ? -1 : 1;
    shape(w, h, 1, 255, 0);
    queue();
}

static void layer(byte bank, int top, byte height, int dest_y)
{
    address(0, dest_y);
    cmd.src_bank = bank;
    cmd.source = (word)top << 7;
    cmd.src_stride = 128;
    cmd.sx = 1;
    shape(128, height, 1, 255, 0);
    queue();
}

static void background(int top, byte color)
{
    int first = 0, h = 128;
    fill(0, 0, 128, 128, color);
    if (top < 0) {
        first = -top;
        h += top;
        top = 0;
    }
    if (top + h > 512) h = 512 - top;
    if (h > 0) layer(3, top, (byte)h, first);
}

static void label(const char *s, int xx, int yy, byte col)
{
    address(xx, yy);
    cmd.src_bank = 2;
    cmd.src_stride = 3;
    cmd.sx = 1;
    shape(3, 5, 1, col, 0);
    while (*s) {
        cmd.source = 0x5000 + ((word) * s++ << 4);
        queue();
        cmd.target += 4;
    }
}

static char digits[6];
static byte number(word n)
{
    byte pos = 5;
    digits[pos] = 0;
    do {
        digits[--pos] = '0' + n % 10;
        n /= 10;
    } while (n);
    return pos;
}

static void result_text(const char *text, int xx, int yy)
{
    label(text, xx + 1, yy, 16);
    label(text, xx, yy, 10);
}

static void result(void)
{
    byte start;
    result_text("you sent it!", 40, 56);
    if (never_fell) result_text("without falling", 34, 64);
    if (ncoins == 18) result_text("and collected all coins", 18, 72);
    if (!ncoins) result_text("without gold coins", 28, 72);
    result_text("score:", 40, 80);
    start = number(high_score + 100 * ncoins);
    result_text(digits + start, 64, 80);
    result_text("time:", 40, 88);
    start = number(seconds / 60);
    result_text(digits + start, 60, 88);
    result_text(":", 60 + (5 - start) * 4, 88);
    {
        byte xx = 64 + (5 - start) * 4;
        start = number(seconds % 60);
        if (start == 4) digits[--start] = '0';
        result_text(digits + start, xx, 88);
    }
}

#endif

static const byte item_order[] = {0, 6, 7, 1, 8, 9, 2, 10, 11, 3, 12, 13, 4, 14, 15, 5, 16, 17};
static const byte first_item[] = {0, 3, 6, 9, 12, 15, 18, 18};
static byte probe(int ox, int oy)
{
    int xx = x + ox, yy = y + oy;
    if ((word)xx >= 1024 || (word)yy >= 512) return 0;
    return flags[tiles[((word)(yy >> 3) << 7) + (xx >> 3)]];
}

static byte floor_hit(void)
{
    return dy >= 0 && ((probe(2, 8) | probe(5, 8))&SOLID);
}

static void move_x(void)
{
    int v = xf + dx;
    xf = (byte)v;
    x += v >> 8;
}

static void move_y(void)
{
    int v = yf + dy;
    yf = (byte)v;
    y += v >> 8;
}

static void animate(byte first, byte last, byte speed)
{
    if (++anim % speed == 0 && ++sprite > last) sprite = first;
}

static void release_wall(void)
{
    climbing = climb_time = 0;
    dx = face ? 77 : -77;
    move_x();
}

static void update_stamina(void)
{
#ifdef STOCK_ATARI
    /* The cart's two ordered comparisons approach floor(stamtarget).
       Its stamina can go negative after an almost-exhausted jump. */
    if (stamina < target) ++stamina;
    else if (stamina > target) --stamina;
#else
    if (target < 0) target = 0;
    if (stamina * 10 < target) ++stamina;
    if (stamina && stamina * 10 > target) --stamina;
#endif
}

static void player(byte pressed)
{
    int side = face ? -1 : 8;
    byte wall = probe(side, 2);
    if ((wall & CLIMB) && HAS_STAMINA && !(wall & OBSIDIAN)) {
        climbing = 1;
        dy = 0;
    }
    if (probe(4, 4)&BUMPER) {
        if (dy > 0) dy *= -2;
        dx *= 2;
    }
    if ((buttons & FIRE) && stamina > 1) {
        byte grounded = ground || air < 5;
        byte new_jump = down_ticks < 10;
        if (!down_ticks && grounded) SET_TARGET((int)stamina - 14);
        if (down_ticks < 255) ++down_ticks;
        if (held || ((grounded || climbing) && new_jump)) {
            if (held < 255) ++held;
            if (held < 12) {
                if (climbing && held < 5) {
                    climbing = climb_time = 0;
                    dx += face ? 38 : -38;
                }
                dy = -486;
                if (air < 255) ++air;
                if (down_ticks == 1) sfx = 0;
            }
        }
    } else if (!(buttons & FIRE) && held && held < 5) {
        dy = -486;
        ++held;
    } else {
        held = down_ticks = 0;
    }
    if (!climbing && (buttons & (LEFT | RIGHT))) {
        face = !!(buttons & LEFT);
        dx += face ? -77 : 77;
        animate(49, 51, 4);
    } else if (ground) dx = (dx * 3) / 5;
    if (dx > 256) dx = 256;
    if (dx < -256) dx = -256;
    if (!climbing && !(probe(dx > 0 ? 8 : -1, 7)&SOLID)) move_x();
    if (floor_hit()) {
        y &= ~7;
        yf = 0;
        ground = 1;
        if (air) sfx = 1;
        air = 0;
        SET_TARGET(capacity);
    } else if (!climbing) {
        ground = 0;
        sprite = 54;
        if (air < 255) ++air;
        dy += 51;
        if (dy > 512) dy = 512;
        if (dy < -512) dy = -512;
    }
    if (dy <= 0 && (probe(4, 0)&SOLID)) {
        dy = 51;
        move_y();
        held = 26;
    } else if (!climbing) move_y();

    side = face ? -1 : 8;
    if (climbing && HAS_STAMINA) {
        if (climb_time < 2) sprite = 52;
        if (climb_time < 255) ++climb_time;
        dx = dy = air = 0;
        if (probe(side, 6)&ICE) {
            if (ice_time < 255) ++ice_time;
            if (ice_time > 15) {
                dy = 102;
                move_y();
            }
        } else ice_time = 0;
        if (probe(side, 2)&MAGMA) drain_stamina();
        if (!(probe(face ? -1 : 9, 9)&SOLID)) release_wall();
        if (buttons & UP) {
            if (!(probe(face ? -2 : 9, -1)&SOLID)) {
                climbing = climb_time = 0;
                dy -= 461;
                dx += face ? -128 : 128;
                move_y();
                move_x();
            } else if (dy <= 0 && (probe(4, 0)&SOLID)) dy = 0;
            else {
                if (!(probe(side, 2)&OBSIDIAN)) dy -= 77;
                drain_stamina();
                animate(52, 53, 5);
                move_y();
                dx = 0;
            }
        } else if (buttons & DOWN) {
            if (probe(4, 9)&SOLID) release_wall();
            else {
                dy += 77;
                drain_stamina();
                animate(52, 53, 5);
                move_y();
                dx = 0;
            }
        } else if (buttons & (LEFT | RIGHT)) {
            if (climbing && ((buttons & RIGHT) ? face : !face)) {
                climbing = climb_time = 0;
                {
                    int old = dx;
                    dx = face ? 128 : -128;
                    move_x();
                    dx = old;
                }
            } else climbing = 1;
        } else {
            dy = dy * 3 / 5;
            sprite = 52;
        }
    } else if (floor_hit()) {
        climbing = climb_time = 0;
        ground = 1;
        y &= ~7;
        yf = 0;
    } else if (climbing) release_wall();
    update_stamina();
    if (!HAS_STAMINA) never_fell = 0;
    if ((pressed & REFILL) && reserves && BELOW_CAPACITY) {
        --reserves;
        SET_TARGET(capacity);
    }
    update_stamina();
}

#ifdef STOCK_ATARI
#include "stock_video.h"
#else
static void draw(void)
{
    byte i, j, start, frame = coin_anim / 4;
    int xx = x - (int)stage * 128, yy = y - cam;
    int height = 512 - cam;
    background(392 + (cam - 392) * 3 / 10 - (stage >= 4 ? 256 : 0), stage == 4 || stage == 5 ? 2 : stage == 6 ? 1 : 12);
    layer(stage >= 3 && phase ? 5 : 4, cam, height < 128 ? height : 128, 0);
    for (j = first_item[stage]; j < first_item[stage + 1]; ++j) {
        i = item_order[j];
        if (!collected[i] && coin_y[i] > cam - 8
                && coin_y[i] < cam + 128) image((i < 6 ? 36 : 20) + frame, coin_x[i] - (int)stage * 128, coin_y[i] - cam, 1,
                                                    8, 8);
    }
    if (stage == 6) image(flag_sprite, 823 - (int)stage * 128, flag_y - cam, 0, 8, 8);
    image(sprite, xx, yy, face, 8, 8);
    fill(0, 120, 128, 8, 17);
    fill(1, 121, capacity > 126 ? 126 : capacity, 6, 0);
    fill(1, 121, stamina > 126 ? 126 : stamina, 6, 3);
    if (climbing && (probe(face ? -1 : 8, 2)&MAGMA) && stamina < 127)
        fill(stamina, 121, 1, 6, 8);
    address(0, 120);
    cmd.src_bank = 2;
    cmd.source = 0x4000;
    cmd.src_stride = 128;
    cmd.sx = 1;
    shape(128, 8, 1, 255, 0);
    queue();
    address(0, 113);
    cmd.source = 0x4400 + ((word)reserves << 8);
    cmd.src_stride = 33;
    shape(33, 7, 0, 255, 0);
    queue();
    start = number(high_score + 100 * ncoins);
    fill(127 - (5 - start) * 4, 113, (5 - start) * 4 + 1, 7, 0);
    label(digits + start, 128 - (5 - start) * 4, 114, 7);
    if (won) result();
}

#endif

/* Keep the player within the vertical dead zone. Ease toward its edge
   with the fractional player position so a slow climb has a steady rate.
   A fast jump can pull the camera up faster than the old one-pixel cap. */
static void follow_camera(void)
{
    int distance = (y - cam) * 16 + (yf >> 4) - cam_fraction;
    int step;
    if (distance < FOLLOW_UP * 16) {
        step = (distance - FOLLOW_UP * 16) >> 3;
        if (step < -40) step = -40;
    } else if (distance > FOLLOW_DOWN * 16) {
        step = (distance - FOLLOW_DOWN * 16 + 7) >> 3;
        if (step > 40) step = 40;
    } else return;

    step += cam_fraction;
    cam += step >> 4;
    cam_fraction = step & 15;
    if (cam < 8) { cam = 8; cam_fraction = 0; }
    if (cam >= CAMERA_BOTTOM) { cam = CAMERA_BOTTOM; cam_fraction = 0; }
    if (cam & 1)
        scroll_phase = cam_fraction >= 11 ? 6 : 4;
    else
        scroll_phase = cam_fraction >= 6 ? 2 : 0;
}

static void update(byte pressed)
{
    int score, ax, ay;
    byte i;
    if (!won) {
        player(pressed);
        score = (496 - y + 496 * (int)stage - (yf != 0)) / 2;
        if (score > (int)high_score) high_score = score;
        if (y < 8 && stage < 6) {
            ++stage;
            x += 128;
            y += 494;
            cam = CAMERA_BOTTOM;
            cam_fraction = scroll_phase = 0;
            if (stage == 4 || stage == 5) music = 5;
            if (stage == 6) music = 0;
            bake_section(stage);
        } else if ((y > 512 || (y == 512 && yf)) && stage) {
            --stage;
            x -= 128;
            y -= 506;
            cam = 8;
            cam_fraction = scroll_phase = 0;
            bake_section(stage);
        }
        dark_palette = stage == 4 || stage == 5;
        for (i = 0; i < 18; ++i) {
            if (collected[i]) continue;
            ax = x - coin_x[i];
            ay = y - coin_y[i];
            if ((ax > -8 || (ax == -8 && xf)) && ax < 8 &&
                    (ay > -8 || (ay == -8 && yf)) && ay < 8) {
                collected[i] = 1;
                ++ncoins;
                sfx = 3;
                if (i < 6) capacity += 14;
                else if (reserves < 3) ++reserves;
            }
        }
        if (stage == 6 && x > 760 && y < 160) {
            flag_sprite = ncoins == 18 && never_fell ? 62 : !ncoins ? 41 :
                          never_fell ? 39 : ncoins == 18 ? 55 : 23;
            ax = x - 826;
            ay = y - flag_y;
            if ((ax >= -6 || (ax == -7 && xf > 128)) && (ax < 6 || (ax == 6 && xf < 128)) &&
                    ay < 8 && (ay > -8 || (ay == -8 && yf))) won = 1;
        }
        if (!won && ++subsec == 30) {
            subsec = 0;
            ++seconds;
        }
    }
    if (won && flag_y > 32) --flag_y;
    follow_camera();
    if (++anim_clock == 15) {
        anim_clock = 0;
        if (stage >= 3) phase ^= 1;
    }
    if (++coin_anim == 12) coin_anim = 0;
}
void game(void)
{
#ifndef STOCK_ATARI
    int scroll = 0;
#endif
    music = 0;
#ifdef STOCK_ATARI
    title_screen();
#else
    cmd.dx = cmd.sx = 1;
#endif
    for (;;) {
        next_tick();
        if ((buttons & FIRE) && !(prev & FIRE)) break;
        prev = buttons;
#ifndef STOCK_ATARI
        background(256 + scroll / 10, 12);
        image(64, 34, 40, 0, 72, 32);
        label("press fire to start", 27, 81, 16);
        label("press fire to start", 26, 80, 10);
        label("vbxe version by astrofor", 17, 107, 16);
        label("vbxe version by astrofor", 16, 106, 7);
        present();
        if (++scroll > 1800) scroll = 0;
#endif
    }
    x = 48;
    y = 496;
    cam = CAMERA_BOTTOM;
    sprite = 49;
    capacity = stamina = 56;
    SET_TARGET(56);
    ground = never_fell = 1;
    flag_y = 47;
    flag_sprite = 23;
    music = 0;
    prev = buttons;
    bake_section(stage);
    for (;;) {
        next_tick();
        update(buttons & ~prev);
        prev = buttons;
        draw();
        present();
    }
}

