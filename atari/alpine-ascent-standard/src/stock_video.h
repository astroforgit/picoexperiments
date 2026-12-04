/* ANTIC 5 mountain, GTIA hardware sprites, and a fixed ANTIC 2 HUD. */
extern byte pm_x[4], pm_y[4], pm_shape[4], pm_color[4];
extern byte fine_y, scene_color, rock_glow, map_page, hud[128];
extern word screen_top;
extern void title_screen(void), begin_frame(void);
extern byte hud_dirty, meter_fill, meter_capacity, meter_hot;
extern void make_meter(void);

static void actor(byte slot, int xx, int yy, byte shape, byte color)
{
    if (xx <= -8 || xx >= 128 || yy < -7 || yy >= 96) return;
    pm_x[slot] = (byte)(64 + xx);
    pm_y[slot] = (byte)(7 + yy);
    pm_shape[slot] = shape;
    pm_color[slot] = color;
}

static void words(byte offset, const char *s)
{
    while (*s) {
        if (*s == ' ') hud[offset] = 0;
        else hud[offset] = (byte)(*s - 'a' + 80);
        ++s;
        ++offset;
    }
}

static void decimal(byte end, word n)
{
    do {
        hud[--end] = (byte)(106 + n % 10);
        n /= 10;
    } while (n);
}

static void draw(void)
{
    byte i, j, slot = 2, frame = coin_anim / 4;
    int xx = x - (int)stage * 128, yy = y - cam;
    byte shape = (sprite >= 49 && sprite <= 54 ? sprite - 49 : 0) * 2 + (face ? 12 : 0);
    static byte hud_ready, last_capacity, last_reserves, last_stage;
    static int last_stamina;
    static byte last_hot;
    byte hot;
    static word last_score;
    word score = high_score + 100 * ncoins;
    begin_frame();
    screen_top = ((word)map_page << 8) + ((word)(cam >> 3) << 5);
    fine_y = (byte)((cam & 7) * 2 + (cam_fraction >= 8));
    scene_color = stage < 4 ? 0x84 : stage < 6 ? 0x32 : 0x82;
    rock_glow = phase ? 0x38 : 0x28;
    for (i = 0; i < 4; ++i) pm_x[i] = 0;
    actor(0, xx, yy, shape, 0xc8);
    actor(1, xx, yy, shape + 1, 0x2e);
    for (j = first_item[stage]; j < first_item[stage + 1] && slot < 4; ++j) {
        i = item_order[j];
        if (collected[i] || coin_y[i] <= cam - 8 || coin_y[i] >= cam + 96) continue;
        actor(slot++, coin_x[i] - (int)stage * 128, coin_y[i] - cam,
              24 + frame + (i < 6 ? 3 : 0), i < 6 ? 0x1e : 0xca);
    }
    if (stage == 6) {
        byte flag = flag_sprite == 39 ? 31 : flag_sprite == 41 ? 32 :
                    flag_sprite == 55 ? 33 : flag_sprite == 62 ? 34 : 30;
        actor(2, 55, flag_y - cam, flag, 0x3c);
    }
    hot = climbing && (probe(face ? -1 : 8, 2) & MAGMA);
    if (!hud_ready) {
        words(32, "items");
        words(42, "ascent");
        words(53, "score");
    }
    if (!hud_ready || stamina != last_stamina || capacity != last_capacity || hot != last_hot) {
        meter_fill = stamina > 0 ? (byte)stamina : 0;
        meter_capacity = capacity;
        meter_hot = hot;
        make_meter();
        last_stamina = stamina;
        last_capacity = capacity;
        last_hot = hot;
        hud_dirty = 1;
    }
    if (!hud_ready || reserves != last_reserves || stage != last_stage || score != last_score) {
        hud[38] = 106 + reserves;
        hud[49] = 107 + stage;
        for (i = 58; i < 63; ++i) hud[i] = 0;
        decimal(63, score);
        last_score = score;
        last_reserves = reserves;
        last_stage = stage;
        hud_dirty = 1;
    }
    hud_ready = 1;
    if (won && !hud[64]) {
        hud_dirty = 1;
        words(64, "summit    time");
        decimal(83, seconds / 60);
        hud[83] = 116;
        hud[84] = 106 + seconds % 60 / 10;
        hud[85] = 106 + seconds % 10;
        if (never_fell) words(96, "no falls");
        if (ncoins == 18) words(108, "all coins");
        else if (!ncoins) words(108, "no gold coins");
    }
}
