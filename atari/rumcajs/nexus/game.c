/* Captain Neat-O Time Nexus by Paranoid Cactus, adapted for Rumcajs/VBXE.
   World positions use original cartridge pixels; velocity uses signed 8.8. */
#include <string.h>
#include <stdlib.h>
typedef unsigned char u8;
typedef signed char s8;
typedef unsigned int u16;
typedef struct {
    u8 kind, x, y, width_or_lock, h, link;
} Object;
#include "../gen/world.h"
extern u8 cmd[], mapx, mapy, mapbank, front;
void blit(void);
void cache(void);
void show(void);
u8 tile(void);
#define IO(a) (*(volatile u8 *)(a))
#define COUNT 248
#define FLAG_BYTES ((COUNT + 7) / 8)
#define VIEW_W 128
#define VIEW_H 120
static const u8 order[] = {5, 4, 0, 1, 2, 3}, enemy_hp[] = {3, 4, 4, 4, 4, 6, 50, 16, 3, 3, 4, 4, 2, 1, 0},
                cast[] = {1, 0, 2, 3, 2, 0, 2, 3, 4, 5, 6, 7, 8, 9, 10};
static const u8 walks[] = {32, 36, 40, 44, 64, 68, 72, 76, 104, 106, 109};
static const u8 creature_height[] = {10, 11, 14, 13, 16, 20, 19, 19, 6, 5, 7};
static const u8 creature_width[] = {6, 7, 8, 8, 6, 5, 5, 6, 4, 4, 4};
#define IS_GUARDIAN(k) ((k) == 85 || (k) == 86)
static int previous_feet;
/* VRAM address zero retains the terrain, parallax and stationary objects. */
static u8 scenery_dirty, scenery_has_gem, scenery_phase;
static int scenery_x, scenery_y;
static int boss_timer, boss_vx, boss_vy;
static u8 boss_index, found_secret[6][FLAG_BYTES], secret_seen;
static u8 boss_xf, boss_yf, boss_run, boss_charge, boss_shots, moving[24], movingnum;
static u8 start_down;
static u8 crouch, walkphase, idle;
static u8 zone, area, count, clock60, buttons, last, edge, face, ground, boost, buffer, heldjump;
static int px, py, vx, vy, camx, camy, cachex, cachey, spawnx, spawny;
static u8 fx, fy, hp, maxhp, invul, gun, bombs, keys, shootcd, bombcd, winning, respawn, ride, checkpoint;
static u8 keyring[6], savedring[6], switchdir[6][2], savedswitch[6][2];
static u16 gems, savedgems;
static u8 savedhp, savedmax, savedgun, savedbomb, savedkeys;
static const Object *obj;
static u8 gone[6][FLAG_BYTES], saved[6][FLAG_BYTES], unlock[6][FLAG_BYTES], savedunlock[6][FLAG_BYTES];
static u8 kind[COUNT], wide[COUNT], tall[COUNT], removed[COUNT];
static u8 aim[COUNT];
static u8 mobile[90], nmobile;
static u8 plist[COUNT], mlist[COUNT], ilist[COUNT], np, nm, ni;
static u8 list[COUNT], num, localtime[COUNT], life[COUNT], state[COUNT], frac[COUNT], shield,
    mfall_frac[COUNT];
static u16 stun[COUNT];
static int mfall[COUNT];
static int ox[COUNT], oy[COUNT], listx, listy;
static s8 dir[COUNT], motion[COUNT];
static int platform_saved[6][32];
typedef struct {
    int x, y;
    s8 dx;
    u8 time, enemy, sub;
} Shot;
static Shot shots[12];
typedef struct {
    int x, y, v;
    u8 f, t, enemy;
} Bomb;
static Bomb charges[5];
#include "audio.h"
static int clamp(int x, int a, int b) { return x < a ? a : x > b ? b : x; }
static u8 flagged(u8 a[][FLAG_BYTES], u8 i) { return a[area][i >> 3] & (1 << (i & 7)); }
static void mark(u8 a[][FLAG_BYTES], u8 i) {
    if (kind[i] < 79)
        scenery_dirty = 1;
    if (a == gone)
        removed[i] = 1;
    a[area][i >> 3] |= 1 << (i & 7);
}
static int ox0(u8 i) { return (int)obj[i].x * 8; }
static int oy0(u8 i) { return (int)obj[i].y * 8; }
u8 wall(int x, int y);
static void save(void) {
    u8 i;
    memcpy(saved, gone, sizeof gone);
    memcpy(savedunlock, unlock, sizeof unlock);
    for (i = 0; i < count; i++)
        if (kind[i] == 68 || kind[i] == 69)
            platform_saved[area][obj[i].link] = kind[i] == 68 ? oy[i] - oy0(i) : ox[i] - ox0(i);
    savedhp = maxhp;
    savedmax = maxhp;
    savedgun = gun;
    savedbomb = bombs;
    savedkeys = keys;
    savedgems = gems;
}
static void load(void) {
    u8 i, k;
    area = order[zone];
    obj = objects + offsets[area];
    count = counts[area];
    mapbank = area << 5;
    memset(shots, 0, sizeof shots);
    memset(charges, 0, sizeof charges);
    nmobile = 0;
    boss_index = 255;
    for (i = 0; i < count; i++) {
        kind[i] = obj[i].kind;
        wide[i] = kind[i] == 72 ? 1 : obj[i].width_or_lock;
        tall[i] = obj[i].h;
        removed[i] = flagged(gone, i);
        k = kind[i];
        ox[i] = ox0(i);
        oy[i] = oy0(i);
        dir[i] = 1;
        aim[i] = state[i] = stun[i] = motion[i] = localtime[i] = frac[i] = 0;
        if (k == 68)
            oy[i] += platform_saved[area][obj[i].link];
        if (k == 69)
            ox[i] += platform_saved[area][obj[i].link];
        mfall[i] = mfall_frac[i] = 0;
        if (k == 68 || k == 69 || k >= 79)
            mobile[nmobile++] = i;
        if (IS_GUARDIAN(k))
            boss_index = i;
        if (k >= 79) {
            oy[i] += 8;
            life[i] = enemy_hp[k - 79];
            if (k == 86)
                dir[i] = -1;
        }
    }
    boss_timer = 300;
    boss_vx = area == 5 ? -102 : 102;
    boss_vy = boss_xf = boss_yf = boss_run = boss_charge = boss_shots = movingnum = 0;
    shield = 30;
    px = spawnx;
    py = spawny;
    vx = vy = fx = fy = ground = boost = heldjump = buffer = 0;
    invul = shootcd = bombcd = respawn = crouch = walkphase = idle = 0;
    ride = checkpoint = 255;
    cachex = listx = -3000;
}
static void newgame(void) {
    memset(found_secret, 0, sizeof found_secret);
    secret_seen = 0;
    memset(keyring, 0, 6);
    memset(savedring, 0, 6);
    memset(switchdir, 0, 12);
    memset(savedswitch, 0, 12);
    zone = RUM_PLAY_ZONE;
    spawnx = RUM_PLAY_X;
    spawny = RUM_PLAY_Y;
    hp = maxhp = 3;
    gun = 1;
    bombs = gems = keys = winning = 0;
    memset(gone, 0, sizeof gone);
    memset(unlock, 0, sizeof unlock);
    memset(platform_saved, 0, sizeof platform_saved);
    load();
    save();
}
static void retry(void) {
    memcpy(gone, saved, sizeof gone);
    memcpy(unlock, savedunlock, sizeof unlock);
    hp = savedhp;
    maxhp = savedmax;
    gun = savedgun;
    bombs = savedbomb;
    keys = savedkeys;
    gems = savedgems;
    load();
}
static void hurt(void) {
    if (!invul && !respawn) {
        sound(61);
        invul = 89;
        if (!--hp)
            respawn = 120;
    }
}
static void visible(void) {
    u8 i, n, statics;
    int x, y;
    u16 index, bankreg = ((u16)IO(0x81) << 8) + 0x5f, off;
    if (abs(px - listx) < 24 && abs(py - listy) < 24)
        return;
    scenery_dirty = 1;
    listx = px;
    listy = py;
    num = np = nm = ni = 0;
    index = (area * 128 + (clamp(py, 0, 1023) >> 7) * 16 + (clamp(px, 0, 2047) >> 7)) * 3;
    IO(bankreg) = 0x89;
    off = *(u16 *)(0x9000 + index);
    statics = IO(0x9002 + index);
    for (n = 0; n < statics + nmobile; n++) {
        if (n < statics) {
            IO(bankreg) = 0xf9 + (off >> 12);
            i = IO(0x9000 + (off & 4095));
            ++off;
        } else
            i = mobile[n - statics];
        if (removed[i])
            continue;
        x = ox[i];
        y = oy[i];
        if (x > px + 112 || x + (int)wide[i] * 8 < px - 112 || y > py + 104 ||
            y + (int)tall[i] * 8 < py - 104)
            continue;
        list[num++] = i;
        if (kind[i] >= 67 && kind[i] <= 69)
            plist[np++] = i;
        else if (kind[i] >= 79)
            mlist[nm++] = i;
        else
            ilist[ni++] = i;
    }
}
static int fpstep(int v, u8 *f) {
    int sum = v + *f;
    *f = (u8)sum;
    return sum >> 8;
}
static u8 overlaps(int x, int y, int w, int h, int l, int t, int r, int b) {
    return x + w > l && x - w < r && y > t && y - h < b;
}
static void player(void) {
    int nx, ny, left, right, top, bottom, delta;
    u8 n, i, k, land = 0, ceil = 0;
    if ((buttons & 2) && ground && vy == 0) {
        if (crouch < 8)
            ++crouch;
        if (crouch == 8 && (buttons & 12) && !(buttons & 48) && !shootcd) {
            face = (buttons & 4) != 0;
            vx = face ? -128 : 128;
        } else
            vx = fx = 0;
    } else {
        if (crouch)
            vx = fx = 0;
        crouch = 0;
    }
    if (!crouch && (buttons & 4)) {
        vx = clamp(vx - 64, -346, 346);
        face = 1;
    } else if (!crouch && (buttons & 8)) {
        vx = clamp(vx + 64, -346, 346);
        face = 0;
    } else if (!crouch) {
        delta = ground < 4 ? 3 : 32;
        vx += vx < 0 ? delta : -delta;
        if (abs(vx) < 38)
            vx = 0;
    }
    /* Some controller mappings assert Up or the second trigger with Fire.
       Discard pending jump input as well as the current jump edge. */
    if (buttons & 16) {
        buffer = 8;
        boost = 0;
    }
    k = (buttons & (2 | 16)) ? 0 : buttons & 33;
    if (k == 1) {
        for (n = 0; n < ni; n++) {
            i = ilist[n];
            if (kind[i] >= 70 && kind[i] <= 72 && abs(px - ox[i] - 4) < 12 && py == oy[i] + 8) {
                k = 0;
                break;
            }
        }
    }
    if (k && (edge & 33))
        buffer = 0;
    if (k && buffer < 8)
        ++buffer;
    if (!(buttons & 16) && !crouch && ground && buffer && buffer < 6) {
        sound(57);
        vy = -384;
        heldjump = ground = 0;
        boost = 1;
        ride = 255;
    }
    if (boost && heldjump < buffer) {
        vy -= 90;
        ++heldjump;
    } else {
        boost = 0;
        buffer = 8;
    }
    vy = clamp(vy + (vy < -256 ? 51 : 38), -2048, 896);
    nx = px + fpstep(vx, &fx);
    ny = py + fpstep(vy, &fy);
    if (vx) {
        delta = nx + (vx < 0 ? -5 : 5);
        if (wall(delta, py - 1) || wall(delta, py - 7) || wall(delta, py - 12)) {
            nx = (delta & ~7) + (vx < 0 ? 13 : -5);
            fx = vx = 0;
        }
    }
    if (vy > 0 && (wall(nx - 4, ny) || wall(nx + 4, ny))) {
        ny &= ~7;
        land = 1;
    }
    if (vy < 0 && (wall(nx - 4, ny - 13) || wall(nx + 4, ny - 13))) {
        ny = ((ny - 13) & ~7) + 21;
        ceil = 1;
    }
    ride = 255;
    for (n = 0; n < np; n++) {
        i = plist[n];
        k = kind[i];
        if (k < 67 || k > 69 || removed[i])
            continue;
        left = ox[i];
        top = oy[i];
        right = left + wide[i] * 8;
        bottom = top + tall[i] * 8;
        if (!overlaps(nx, ny + (vy >= 0), 5, 13, left, top, right, bottom))
            continue;
        if (py <= top + 4 && vy >= 0) {
            ny = top;
            land = 1;
            ride = i;
        } else if (py - 13 >= bottom && vy < 0) {
            ny = bottom + 13;
            ceil = 1;
        } else if (px + 5 <= left) {
            nx = left - 5;
            fx = vx = 0;
        } else if (px - 5 >= right) {
            nx = right + 5;
            fx = vx = 0;
        }
    }
    if (land || ceil)
        fy = vy = 0;
    if (ceil)
        boost = 0;
    if (ground)
        --ground;
    if (land)
        ground = 7;
    if (vx)
        ++walkphase;
    else
        walkphase = 0;
    if (!land || vx || crouch || shootcd || (buttons & 16))
        idle = 0;
    else if (++idle == 186)
        idle = 90;
    px = nx;
    py = ny;
}
static void fire(int x, int y, s8 dx, u8 enemy) {
    Shot *shot;
    for (shot = shots; shot != shots + 12; ++shot)
        if (!shot->time) {
            shot->x = x;
            shot->y = y;
            shot->dx = dx;
            shot->enemy = enemy;
            shot->time = 120;
            shot->sub = 0;
            break;
        }
}
static void drop(int x, int y, u8 enemy) {
    u8 i;
    for (i = 0; i < 5; i++)
        if (!charges[i].t) {
            charges[i].x = x;
            charges[i].y = y;
            charges[i].enemy = enemy;
            charges[i].v = charges[i].f = 0;
            charges[i].t = 120;
            break;
        }
}
static void activate(u8 i, s8 speed);
static void hit(u8 i, u8 amount) {
    u8 k = kind[i];
    if (k == 86 && !stun[i]) {
        if (shield > amount)
            shield -= amount;
        else {
            shield = 30;
            stun[i] = 240;
        }
        return;
    }
    if (k == 86 && amount == 1)
        return;
    if (k == 86 && stun[i])
        stun[i] = 1;
    if (life[i] > amount) {
        life[i] -= amount;
        if (k == 82 || k == 84) {
            dir[i] = ox[i] > px ? -1 : 1;
            if (localtime[i] < 10)
                localtime[i] = 10;
        }
        return;
    }
    mark(gone, i);
    if (k == 86)
        winning = 1;
    if (k == 85) {
        u8 j;
        for (j = 0; j < count; j++)
            if (obj[j].kind == 68 || obj[j].kind == 69) {
                activate(j, -1);
                break;
            }
    }
}
static u8 dynwall(int x, int y) {
    u8 n, i, k;
    if (wall(x, y))
        return 1;
    for (n = 0; n < np; n++) {
        i = plist[n];
        k = kind[i];
        if (k >= 67 && k <= 69 && !removed[i] && x >= ox[i] && x < ox[i] + wide[i] * 8 && y >= oy[i] &&
            y < oy[i] + tall[i] * 8)
            return 1;
    }
    return 0;
}
static u8 body_height(void) { return crouch >= 4 && !shootcd ? 9 : 13; }
static u8 patrol_beat(u8 i) { return (clock60 + i * 17) & 127; }
/* Guards use localtime for the crouch and motion for dodge recovery.
   A fast follow-up or a shot at close range can still hit them. */
static u8 guard_height(u8 i, Shot *s, u8 height) {
    int delta = ox[i] - s->x;
    if (!motion[i] && state[i] && s->y == oy[i] - 9 &&
        (s->dx > 0 ? delta : -delta) > 10 && abs(delta) <= 32) {
        localtime[i] = 13;
        motion[i] = 88;
        dir[i] = delta > 0 ? -1 : 1;
    }
    return localtime[i] ? 8 : height;
}
static void weapons(void) {
    u8 n, i, j, k;
    int h, w;
    Shot *s;
    Bomb *b;
    if (shootcd)
        --shootcd;
    if (bombcd)
        --bombcd;
    if ((edge & 16) && !shootcd) {
        fire(px + (face ? -9 : 9), py - 9, face ? -16 : 16, 0);
        shootcd = 16;
        sound(60);
    }
    if (bombs && (buttons & 34) == 34 && (edge & 34) && !bombcd) {
        drop(px, py - 4, 0);
        bombcd = 30;
    }
    for (j = 0; j < 12; j++) {
        s = shots + j;
        if (!s->time)
            continue;
        --s->time;
        s->sub += (u8)abs(s->dx);
        s->x += (s->dx < 0 ? -1 : 1) * (s->sub >> 2);
        s->sub &= 3;
        if (dynwall(s->x, s->y)) {
            s->time = 0;
            continue;
        }
        if (s->enemy) {
            if (abs(px - s->x) < 5 && s->y <= py && s->y > py - body_height()) {
                hurt();
                s->time = 0;
            }
            continue;
        }
        for (n = 0; n < nm; n++) {
            i = mlist[n];
            k = kind[i];
            if (k < 79 || removed[i])
                continue;
            h = k == 86 ? 24 : k >= 83 ? 16 : 8;
            w = k == 86 ? 28 : h / 2;
            if (!IS_GUARDIAN(k)) {
                w = creature_width[cast[k - 79]];
                h = creature_height[cast[k - 79]];
            }
            if (k == 93)
                continue;
            if (k >= 87 && k <= 90)
                h = guard_height(i, s, h);
            if (abs(ox[i] - s->x) <= w && s->y >= oy[i] - h && s->y <= oy[i]) {
                hit(i, 1);
                s->time = 0;
                break;
            }
        }
    }
    for (j = 0; j < 5; j++) {
        b = charges + j;
        if (!b->t)
            continue;
        --b->t;
        if (b->t > 30) {
            b->v = clamp(b->v + 26, 0, 1024);
            h = b->y + fpstep(b->v, &b->f);
            if (dynwall(b->x - 3, h) || dynwall(b->x + 3, h)) {
                b->y = h & ~7;
                b->v = b->f = 0;
            } else
                b->y = h;
        }
        if (b->t != 30)
            continue;
        sound(59);
        if (abs(px - b->x) < 12 && abs(py - 6 - b->y) < 12)
            hurt();
        for (n = 0; n < num; n++) {
            i = list[n];
            k = kind[i];
            if (removed[i])
                continue;
            if (k == 67 &&
                overlaps(b->x, b->y + 7, 15, 22, ox[i], oy[i], ox[i] + wide[i] * 8, oy[i] + tall[i] * 8))
                localtime[i] = 30;
            if (k >= 79 && k != 93 && !b->enemy && abs(ox[i] - b->x) < 20 && abs(oy[i] - 8 - b->y) < 20)
                hit(i, 4);
        }
    }
}

static void activate(u8 i, s8 speed) {
    u8 n;
    for (n = 0; n < movingnum; n++)
        if (moving[n] == i)
            break;
    if (n == movingnum && movingnum < 24)
        moving[movingnum++] = i;
    motion[i] = speed;
}
static void platforms(void) {
    u8 n, i, j, k;
    int x, y, w, h, lead;
    s8 d;
    for (n = 0; n < np; n++) {
        i = plist[n];
        if (kind[i] == 67 && localtime[i] && !--localtime[i])
            mark(gone, i);
    }
    for (n = movingnum; n;) {
        i = moving[--n];
        k = kind[i];
        d = motion[i];
        w = wide[i] * 8;
        h = tall[i] * 8;
        x = ox[i];
        y = oy[i];
        if (k == 68)
            y += d;
        else
            x += d;
        lead = k == 68 ? y + (d > 0 ? h : 0) : x + (d > 0 ? w : 0);
        if (wall(k == 68 ? x : lead, k == 68 ? lead : y))
            d = 0;
        if (d) {
            for (j = 0; j < count; j++)
                if (j != i && kind[j] >= 67 && kind[j] <= 69 && !removed[j] && x < ox[j] + wide[j] * 8 &&
                    x + w > ox[j] && y < oy[j] + tall[j] * 8 && y + h > oy[j]) {
                    d = 0;
                    break;
                }
        }
        if (!d) {
            if (k == 68)
                y = (lead & ~7) + (motion[i] < 0 ? 8 : -h);
            else
                x = (lead & ~7) + (motion[i] < 0 ? 8 : -w);
            motion[i] = 0;
            moving[n] = moving[--movingnum];
        }
        if (x != ox[i] || y != oy[i])
            scenery_dirty = 1;
        if (ride == i) {
            px += x - ox[i];
            py += y - oy[i];
        }
        ox[i] = x;
        oy[i] = y;
    }
}
static void interact(void) {
    u8 n, i, j, k, bit;
    int x, y;
    for (n = 0; n < ni; n++) {
        i = ilist[n];
        k = kind[i];
        if (removed[i])
            continue;
        x = ox[i];
        y = oy[i];
        if (k >= 64 && k <= 66) {
            if (px > x && px < x + wide[i] * 8 && py - 6 > y && py - 6 < y + tall[i] * 8) {
                if (!flagged(found_secret, i)) {
                    mark(found_secret, i);
                    ++secret_seen;
                }
                if (!state[i])
                    scenery_dirty = 1;
                state[i] = 60;
            } else if (state[i] && !--state[i])
                scenery_dirty = 1;
            continue;
        }
        if (k >= 70 && k <= 72) {
            if (!(edge & 1) || px <= x - 8 || px >= x + 16 || py != y + 8)
                continue;
            bit = 1 << obj[i].width_or_lock;
            if (k == 72 && !flagged(unlock, i)) {
                if (!(keyring[area] & bit))
                    continue;
                keyring[area] &= ~bit;
                --keys;
                mark(unlock, i);
            }
            bit = 1 << (obj[i].link & 7);
            scenery_dirty = 1;
            switchdir[area][obj[i].link >> 3] ^= bit;
            for (j = 0; j < count; j++)
                if ((obj[j].kind == 68 || obj[j].kind == 69) && obj[j].link == obj[i].link) {
                    s8 speed = k == 71 ? 4 : -4;
                    if (switchdir[area][obj[i].link >> 3] & bit)
                        speed = -speed;
                    activate(j, speed);
                    sound(63);
                    break;
                }
            continue;
        }
        if (k < 73 || k > 78 || abs(px - (x + 4)) >= 11 || py < y - 4 || py - 16 >= y + 8)
            continue;
        if (k == 75) {
            if (checkpoint != i) {
                scenery_dirty = 1;
                spawnx = x + 4;
                spawny = y + 8;
                checkpoint = i;
                save();
                memcpy(savedring, keyring, 6);
                memcpy(savedswitch, switchdir, 12);
            }
            continue;
        }
        if (k == 76 && hp >= maxhp)
            continue;
        mark(gone, i);
        sound(k == 74 ? 8 : k == 76 ? 9 : 62);
        if (k == 73) {
            ++keys;
            keyring[area] |= 1 << obj[i].link;
        }
        if (k == 74) {
            if (++gems % 100 == 0) {
                ++maxhp;
                ++hp;
            }
        }
        if (k == 76)
            ++hp;
        if (k == 77)
            gun = 1;
        if (k == 78)
            bombs = 1;
    }
}
static void boss_move(u8 i, u8 k) {
    int low = k == 85 ? 18 : 1920, high = k == 85 ? 102 : 1992;
    int x = ox[i], y = oy[i], dist = py - y - 4;
    if (px <= 12 || px >= 2020)
        return;
    if (boss_timer)
        --boss_timer;
    if (boss_run == 1) {
        dist = 940 - y;
        if (y <= 940) {
            boss_run = 2;
            boss_vx = dir[i] * 256;
            boss_vy = 0;
        }
    }
    if (boss_charge) {
        if (!--boss_charge)
            boss_vx = dir[i] * 8;
    } else if (boss_vx) {
        if (k == 85)
            boss_vx = clamp(boss_vx + boss_vx / 3, -1024, 1024);
        x = clamp(x + fpstep(boss_vx, &boss_xf), low, high);
        if (boss_run == 2 && (x & 15) == 5)
            drop(x, y - 16, 1);
        if ((boss_vx < 0 && x == low) || (boss_vx > 0 && x == high)) {
            dir[i] = x == low ? 1 : -1;
            boss_timer = 300;
            boss_run = boss_vx = 0;
        }
    } else if (!localtime[i] && abs(dist + 6) < 10) {
        if (!boss_timer && (y > 990 || y < 970)) {
            localtime[i] = 180;
            boss_vy = 0;
            if (k == 86)
                boss_run = 1;
            else
                boss_charge = 40;
        } else {
            fire(x - 8, y - 4, dir[i] * 12, 1);
            localtime[i] = k == 86 ? 30 : 37;
        }
    } else if (!boss_run || boss_run == 1)
        boss_vy = clamp(boss_vy + (dist < 0 ? -38 : 38), -320, 320);
    ox[i] = x;
    oy[i] = y + fpstep(boss_vy, &boss_yf);
}
static u8 guard_blocked(u8 i, int x, int y, s8 d, u8 w, u8 h) {
    int side = d > 0 ? x + w : x - w - 1;
    return abs(x + d - ox0(i)) > 40 || !wall(side, y + 2) ||
           dynwall(side, y - 2) || dynwall(side, y - 10) || dynwall(side, y - h + 1);
}
/* Hold aim before firing. Check the lane once at release, including gates. */
static u8 guard_aim(u8 i, int x, int y) {
    int distance = abs(px - x), probe;

    if (motion[i])
        --motion[i];
    if (localtime[i] || !state[i] || distance > 60 || abs(py - y) > 2) {
        aim[i] = 0;
        return localtime[i] != 0;
    }
    if (!aim[i] && patrol_beat(i) == 0)
        aim[i] = 32;
    if (!aim[i])
        return 0;
    dir[i] = px < x ? -1 : 1;
    if (--aim[i] == 10) {
        for (probe = 4; probe < distance; probe += 4)
            if (dynwall(x + (dir[i] < 0 ? -probe : probe), y - 10))
                return 1;
        fire(x + dir[i]*6, y - 10, dir[i]*6, 1);
    }
    return 1;
}
/* Home is three tiles above the floor. A dive retraces the same path
   so a flier cannot chase the player into the next room. */
static void swoop(u8 i, u8 raven) {
    u8 t = localtime[i];
    int x = ox[i], y = oy[i];
    if (!t) {
        dir[i] = px < x ? -1 : 1;
        if (abs(px-x) <= 46 && py >= y && py <= y+32)
            localtime[i] = 100;
        return;
    }
    if (t <= 92 && t > 68) {
        if (!dynwall(x,y+1)) {
            ++oy[i];
            if (raven && (t & 1))
                ox[i] += dir[i];
        }
    } else if (t <= 50 && t > 26) {
        if (y > oy0(i)+8)
            --oy[i];
        if (raven && (t & 1) && x != ox0(i))
            ox[i] -= dir[i];
    }
}
static void monsters(void) {
    u8 n, i, k, w, h;
    int x, y, side;
    s8 d;
    for (n = 0; n < nm; n++) {
        i = mlist[n];
        k = kind[i];
        if (k < 79 || removed[i])
            continue;
        x = ox[i];
        y = oy[i];
        w = k == 86 ? 28 : k >= 83 ? 8 : 4;
        h = k == 86 ? 24 : w * 2;

        if (!IS_GUARDIAN(k)) {
            h = creature_height[cast[k - 79]];
            w = creature_width[cast[k - 79]];
        }
        d = dir[i];
        if (localtime[i])
            --localtime[i];
        if (stun[i])
            --stun[i];
        if (k == 93) {
            u8 phase = patrol_beat(i);
            state[i] = phase < 48 ? 0 : phase < 64 ? 1 : 2;
            if (state[i] == 2 && abs(px-x) < 8 && py > y-7 && py <= y)
                hurt();
            continue;
        }
        if (k >= 91) {
            swoop(i, k == 91);
            x = ox[i];
            y = oy[i];
        } else if (IS_GUARDIAN(k) && !stun[i]) {
            boss_move(i, k);
            x = ox[i];
            y = oy[i];
        } else if (k >= 87 && guard_aim(i, x, y)) {
            if (localtime[i])
                h = 8;
        } else {
            if ((k == 82 || k == 83) && !stun[i] && patrol_beat(i) == 32 && wall(x, y))
                mfall[i] = -900;
            /* A resting walker needs gravity again only after it leaves its
               supporting terrain tile, or starts a hop. */
            if (IS_GUARDIAN(k) || !state[i] || mfall[i]) {
                state[i] = 0;
                mfall[i] = clamp(mfall[i] + (!IS_GUARDIAN(k) ? 56 : 26), -1024, 1024);
                y += fpstep(mfall[i], mfall_frac + i);
                if (mfall[i] < 0 && wall(x, y - h)) {
                    y = ((y - h) & ~7) + 8 + h;
                    mfall[i] = mfall_frac[i] = 0;
                } else if (wall(x, y)) {
                    y &= ~7;
                    state[i] = 1;
                    mfall[i] = mfall_frac[i] = 0;
                }
            }
            if (!stun[i]) {
                frac[i] += 2;
                if (frac[i] >= 5) {
                    /* Probe only on a whole-pixel step. Turn and take the
                       returning step together, even on a narrow ledge. */
                    if (d > 0)
                        side = x + w;
                    else
                        side = x - w - 1;
                    if (k >= 87) {
                        if (guard_blocked(i, x, y, d, w, h)) {
                            d = -d;
                            dir[i] = d;
                            if (guard_blocked(i, x, y, d, w, h))
                                d = 0;
                        }
                    } else if (wall(side, y - 2) || (!mfall[i] && !wall(side, y + 2))) {
                        d = -d;
                        dir[i] = d;
                    }
                    x += d;
                    if ((x ^ ox[i]) & 8)
                        state[i] = 0;
                    frac[i] -= 5;
                }
            }
        }
        /* Compare both actors' previous positions so an insect rising into a
           stationary player cannot register as a stomp. */
        ox[i] = x;
        if (px + 5 <= x - w || px - 5 >= x + w) {
            oy[i] = y;
            continue;
        }
        if (!IS_GUARDIAN(k) && !respawn && py > previous_feet && previous_feet <= oy[i] - h + 1 && py >= y - h) {
            mark(gone, i);
            py = y - h;
            fy = 0;
            vy = -512;
            boost = ground = 0;
            buffer = 8;
            ride = 255;
            sound(56);
        } else if (!stun[i] && py + 1 > y - h && py + 1 - body_height() < y + 1) {
            hurt();
        }
        oy[i] = y;
    }
}
static void update(void) {
    int l, r;
    last = buttons;
    buttons = (~IO(0xd300)) & 15;
    if (!IO(0xd010))
        buttons |= 16;
    if (!(IO(0xd20f) & 8) || !IO(0xd011))
        buttons |= 32;
    edge = buttons & ~last;
    ++clock60;
    audio_tick();
    if (winning) {
        if (edge & 16)
            newgame();
        return;
    }
    if (!(IO(0xd01f) & 1)) {
        if (!start_down) {
            start_down = 1;
            memcpy(keyring, savedring, 6);
            memcpy(switchdir, savedswitch, 12);
            retry();
            return;
        }
    } else
        start_down = 0;
    if (respawn) {
        if (!--respawn) {
            memcpy(keyring, savedring, 6);
            memcpy(switchdir, savedswitch, 12);
            retry();
        }
        return;
    }
    if (invul)
        --invul;
    visible();
    platforms();
    previous_feet = py;
    player();
    interact();
    weapons();
    monsters();
    l = bounds[area][0] * 8;
    r = l + bounds[area][2] * 8;
    if ((px < l - 4 && zone) || (px > r + 4 && zone < 5)) {
        u8 toleft = px < l;
        save();
        memcpy(savedring, keyring, 6);
        memcpy(savedswitch, switchdir, 12);
        zone += toleft ? -1 : 1;
        area = order[zone];
        spawnx = bounds[area][0] * 8 + (toleft ? bounds[area][2] * 8 - 8 : 8);
        spawny = py;
        load();
    } else if (py >= 1024)
        respawn = 1;
}
typedef struct {
    u16 addr;
    u8 bank, x, y, w, h, mirror;
} Frame;

static u8 hud_mode, full_screen, sprite_pixels;

static void rect(u8 bank, u16 addr, u16 stride, int x, int y, int w, int h, u8 keyed) {
    u16 dst, delta;
    int width = sprite_pixels ? 256 : 128, height = sprite_pixels ? 240 : 120;
    if (x >= width || y >= height || x + w <= 0 || y + h <= 0)
        return;
    if (x < 0) {
        addr += cmd[5] == 255 ? x : -x;
        w += x;
        x = 0;
    }
    if (y < 0) {
        delta = (0 - y) * stride;
        if ((u16)(addr + delta) < addr)
            ++bank;
        addr += delta;
        h += y;
        y = 0;
    }
    if (x + w > width)
        w = width - x;
    if (y + h > height)
        h = height - y;
    cmd[0] = addr;
    cmd[1] = addr >> 8;
    cmd[2] = bank;
    cmd[3] = stride;
    cmd[4] = stride >> 8;
    if (full_screen && !hud_mode) {
        if (!sprite_pixels) {
            x *= 2;
            y *= 2;
        }
        dst = (front ? 0x3000 : 0x4000) + ((u16)y << 8) + x;
        cmd[8] = (front ? 5 : 4) + (y >= (front ? 208 : 192));
        cmd[9] = 0;
        cmd[10] = 1;
        cmd[18] = sprite_pixels ? 0 : 0x11;
    } else {
        dst = ((u16)y << 7) + x + (hud_mode ? 0xb000 : 0);
        cmd[8] = hud_mode ? 7 : 0;
        cmd[9] = 128;
        cmd[10] = 0;
        cmd[11] = 1;
    }
    cmd[6] = dst;
    cmd[7] = dst >> 8;
    cmd[12] = w - 1;
    cmd[14] = h - 1;
    cmd[20] = keyed;
    blit();
    cmd[18] = 0;
}
static void icon(u8 id, int x, int y) { rect(7, 0x4000 + ((u16)id << 6), 8, x, y, 8, 8, 1); }
static void actor(u8 id, int x, int y) {
    const Frame *f = (const Frame *)0x9000 + id;
    IO(((u16)IO(0x81) << 8) + 0x5f) = 0xfc;
    sprite_pixels = 1;
    cmd[5] = f->mirror ? 255 : 1;
    rect(f->bank, f->addr, f->w, (x - camx) * 2 - 20 + f->x, (y - camy) * 2 - 42 + f->y, f->w, f->h, 1);
    cmd[5] = 1;
    sprite_pixels = 0;
}
/* Each face has 24 rows. Clip to the view before choosing the world-space
   phase so scrolling never moves the texture relative to adjacent rock. */
static void secret_strip(int left, int top, int right, int bottom, u8 kind_id, int edge_src) {
    int sx, sy, height;
    u16 base = (kind_id - 64) * 4032u;
    if (area == 1 && kind_id == 64)
        base = 12096u;
    if (left < 0) left = 0;
    if (top < 0) top = 0;
    if (right > 128) right = 128;
    if (bottom > 120) bottom = 120;
    if (left >= right || top >= bottom) return;
    sx = edge_src < 0 ? 8 + ((camx + left) & 31) : edge_src + ((camx + left) & 7);
    sy = (unsigned)(camy + top) % 24;
    while (top < bottom) {
        height = 24 - sy;
        if (height > bottom - top) height = bottom - top;
        rect(1, base + sy * 168u + sx, 168, left, top, right-left, height, 1);
        top += height;
        sy = 0;
    }
}
static void secret_face(u8 i, int x, int y) {
    int right = x + wide[i]*8, bottom = y + tall[i]*8;
    if (kind[i] == 65) {
        if (wide[i] > 1)
            secret_strip(x,y,x+8,bottom,65,0);
        secret_strip(right-8,y,right,bottom,65,160);
        x += 8;
        right -= 8;
    }
    secret_strip(x,y,right,bottom,kind[i],-1);
}
static void block(u8 i, int x, int y, u8 id) {
    int w = (int)wide[i] * 8, h = (int)tall[i] * 8, skip = 0;
    if (x < 0) {
        skip = (-x) & 7;
        w += x;
        x = 0;
    }
    if (y < 0) {
        h += y;
        y = 0;
    }
    if (w <= 0 || h <= 0)
        return;
    rect(id == 68 ? 2 : id == 69 ? 6 : 1, (id == 68 ? 0xac00 : id == 69 ? 0x8000 : id == 67 ? 0x4000 : 0) + skip, 136, x, y, w, h, 1);
}
/* Cache the high-contrast status strip in its own VRAM bank. */
static u8 hud_dirty = 1, oldhp, oldgun, oldbomb, oldkeys;
static u16 oldgems;
static void hud(void) {
    u8 i;
    if (hud_dirty || oldhp != hp || oldgun != gun || oldbomb != bombs || oldkeys != keys || oldgems != gems) {
        oldhp = hp;
        oldgun = gun;
        oldbomb = bombs;
        oldkeys = keys;
        oldgems = gems;
        hud_dirty = 0;
        hud_mode = 1;
        cmd[15] = 0;
        cmd[16] = 17;
        rect(0, 0, 0, 0, 0, 128, 10, 0);
        cmd[16] = 0;
        cmd[15] = 255;
        for (i = 0; i < hp; i++)
            icon(85, 1 + 8 * i, 1);
        if (keys)
            icon(72, 56, 1);
        if (gun)
            icon(87, 80, 1);
        if (bombs)
            icon(89, 68, 1);
        icon(104, 96, 1);
        if (gems >= 100)
            rect(7, 0x8400 + (gems / 100) * 64, 8, 104, 1, 8, 8, 1);
        if (gems >= 10)
            rect(7, 0x8400 + ((gems / 10) % 10) * 64, 8, 112, 1, 8, 8, 1);
        rect(7, 0x8400 + (gems % 10) * 64, 8, 120, 1, 8, 8, 1);
        hud_mode = 0;
    }
    rect(7, 0xb000, 128, 0, 0, 128, 10, 0);
}
static void meter(u8 x, u8 y, u8 width, u8 color) {
    if (!width)
        return;
    cmd[15] = 0;
    cmd[16] = color;
    rect(0, 0, 0, x, y, width, 2, 0);
    cmd[16] = 0;
    cmd[15] = 255;
}
static void render(void) {
    Shot *shot;
    int x, y;
    u8 i, n, k, id, row, frame;
    full_screen = 0;
    x = bounds[area][0] * 8;
    y = bounds[area][1] * 8;
    camx = clamp(px - 64, x, x + bounds[area][2] * 8 - 128);
    camy = clamp(py - 72, y, y + bounds[area][3] * 8 - 120);
    if (camx < cachex || camx - cachex > 32 || camy < cachey || camy - cachey > 32 || cachex == -3000) {
        cachex = clamp((camx - 16) & ~7, 0, 2048 - 160);
        cachey = clamp((camy - 16) & ~7, 0, 1024 - 152);
        mapx = cachex >> 3;
        mapy = cachey >> 3;
        cache();
    }
    if (scenery_dirty || camx != scenery_x || camy != scenery_y ||
        (scenery_has_gem && scenery_phase != ((clock60 >> 4) & 1))) {
        scenery_dirty = scenery_has_gem = 0;
        scenery_x = camx;
        scenery_y = camy;
        scenery_phase = (clock60 >> 4) & 1;
        if (area == 0 || area >= 4) {
            /* Fixed horizon, quarter-speed pan as in the standalone forest. */
            rect(1, 0x8000 + ((u16)camx >> 2), 640, 0, 0, 128, 120, 0);
        } else {
            cmd[15] = 0;
            rect(0, 0, 0, 0, 0, 128, 120, 0);
            cmd[15] = 255;
        }
        rect(0, 0xa000 + (camy - cachey) * 160 + camx - cachex, 160, 0, 0, 128, 120, 1);
        for (n = 0; n < num; n++) {
            i = list[n];
            if (removed[i])
                continue;
            k = kind[i];
            x = ox[i] - camx;
            y = oy[i] - camy;
            if (x + (int)wide[i] * 8 < -32 || y + (int)tall[i] * 8 < -16 || x > 148 || y > 146)
                continue;
            if (k <= 66)
                continue;
            if (k <= 69) {
                block(i, x, y, k);
                continue;
            }
            if (k <= 78) {
                switch (k) {
                case 70:
                case 71:
                case 72:
                    id = k == 72 && !flagged(unlock, i)
                             ? 73
                             : 70 + ((k == 71) ^
                                     !!(switchdir[area][obj[i].link >> 3] & (1 << (obj[i].link & 7))));
                    break;
                case 73:
                    id = 72;
                    break;
                case 74:
                    scenery_has_gem = 1;
                    id = 104;
                    break;
                case 75:
                    id = checkpoint == i ? 54 : 53;
                    break;
                case 76:
                    id = 85;
                    break;
                case 77:
                    id = 87;
                    break;
                default:
                    id = 89;
                }
                icon(id, x, y - (k == 74 ? ((clock60 >> 4) & 1) : 0));
                continue;
            }
        }
        /* Closed passages conceal their rewards regardless of record order. */
        for (n = 0; n < ni; n++) {
            i = ilist[n];
            if (kind[i] <= 66 && !state[i])
                secret_face(i, ox[i]-camx, oy[i]-camy);
        }
    }
    full_screen = 1;
    rect(0, 0, 128, 0, 0, 128, 120, 0);
    for (n = 0; n < nm; n++) {
        i = mlist[n];
        if (removed[i])
            continue;
        k = kind[i];
        row = cast[k - 79];
        frame = walks[row] + ((clock60 >> 3) & 3) + (dir[i] < 0 ? 16 : 0);
        if (k == 93)
            frame = 109 + state[i];
        else if (k >= 91) {
            frame = k == 91 ? 104 : 107;
            frame += ((clock60 >> 2) & 1) + (dir[i] < 0 ? 16 : 0);
            if (k == 92 && localtime[i] <= 26)
                frame = 106;
        } else if (k >= 87) {
            u8 pose = 96 + (k-87)*2 + (dir[i] < 0 ? 16 : 0);
            if (localtime[i])
                frame = pose;
            else if (aim[i])
                frame = pose+1;
        }
        actor(frame, ox[i], oy[i]);
    }
    for (shot = shots; shot != shots + 12; ++shot)
        if (shot->time)
            icon(shot->enemy ? 77 : 76, shot->x - camx - 4, shot->y - camy - 4);
    for (i = 0; i < 5; i++)
        if (charges[i].t)
            icon(charges[i].t > 30 ? 89 : 171 + (30 - charges[i].t) / 7, charges[i].x - camx - 4,
                 charges[i].y - camy - 8);
    if (shootcd)
        frame = 12 + ((16 - shootcd) >> 2);
    else if (!ground)
        frame = vy < -256 ? 4 : vy < 0 ? 5 : vy < 256 ? 6 : 7;
    else if (crouch) {
        /* Settle onto the knees, then alternate the planted hand and boot. */
        frame = crouch < 4 ? 11 : crouch < 8 ? 9 : 131 + ((walkphase >> 3) & 3);
    }
    else if (vx)
        frame = (walkphase >> 3) & 3;
    else if (idle < 90 || idle >= 146)
        frame = 128;
    else if (idle < 103 || idle >= 132)
        frame = 129;
    else
        frame = idle >= 112 && idle < 118 ? 130 : 135;
    if (!(invul & 8))
        actor(frame + (face ? 16 : 0), px, py);
    hud();
    if (boss_index != 255 && !removed[boss_index]) {
        i = boss_index;
        rect(7, 0x8800, 112, 8, 113, 112, 6, 1);
        meter(12, 115, (u16)life[i] * 104 / enemy_hp[kind[i] - 79], 56);
        if (kind[i] == 86) {
            rect(7, 0x8800, 112, 8, 106, 112, 6, 1);
            meter(12, 108, stun[i] ? (240 - stun[i]) * 104u / 240 : shield * 104u / 30, 61);
        }
    }
    if (!(IO(0xd01f) & 2)) {
        icon(72, 40, 9);
        rect(7, 0x8400 + (secret_seen / 10) * 64, 8, 50, 9, 8, 8, 1);
        rect(7, 0x8400 + (secret_seen % 10) * 64, 8, 58, 9, 8, 8, 1);
    }
    if (winning)
        rect(7, 0x8b00, 80, 24, 52, 80, 16, 1);
}
void game(void) {
    u8 now, elapsed, prev, units, pal;
    IO(0xd20f) = 3;
    IO(0xd208) = 0;
    IO(0xd201) = IO(0xd203) = IO(0xd205) = IO(0xd207) = 0;
    newgame();
    prev = IO(0x14);
    units = 5;
    pal = (IO(0xd014) & 15) == 1;
    for (;;) {
        while (units >= 5) {
            update();
            units -= 5;
        }
        render();
        while (IO(0x14) == prev) {
        }
        show();
        front ^= 1;
        now = IO(0x14);
        elapsed = now - prev;
        prev = now;
        /* Discard loading stalls; normal PAL frames carry a sixth update every five blanks. */
        if (elapsed > 3)
            elapsed = 3;
        units += elapsed * (pal ? 6 : 5);
    }
}
