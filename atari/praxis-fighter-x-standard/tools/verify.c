/* Stock-machine regression test. Build and run using verify.sh. */
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "libatari800.h"
#include "stocklabels.h"

static UBYTE *ram;
static input_template_t input;
extern UBYTE GTIA_COLBK;
extern int Colours_table[256];
extern UBYTE POKEY_AUDF[], POKEY_AUDC[];

static void advance(int frames) {
    for (int i = 0; i < frames; ++i) {
        if (libatari800_next_frame(&input)) continue;
        if (libatari800_get_frame_number() < 185 &&
            libatari800_error_code == LIBATARI800_DLIST_ERROR) continue;
        fprintf(stderr, "Frame %d: %s\n", libatari800_get_frame_number(),
                libatari800_error_message());
        exit(1);
    }
}

static void capture(const char *name) {
    if (!getenv("PRAXIS_CAPTURES")) return;
    FILE *out = fopen(name, "wb");
    assert(out);
    fprintf(out, "P6\n384 240\n255\n");
    UBYTE *screen = libatari800_get_screen_ptr();
    for (int i = 0; i < 384 * 240; ++i) {
        int rgb = Colours_table[screen[i]];
        fputc(rgb >> 16, out);
        fputc(rgb >> 8, out);
        fputc(rgb, out);
    }
    fclose(out);
}

static void refill_pools(void) {
    for (int i = 0; i < NEN; ++i) {
        ram[EHP+i] = 100;
        ram[ETYPE+i] = i ? 6 : 11;
        ram[ENX+i] = 18 + (i % 6) * 16;
        ram[ENY+i] = 12 + (i / 6) * 14;
        ram[HITW+i] = i ? 16 : 40;
        ram[HITH+i] = i ? 10 : 21;
        ram[HITY+i] = ram[HITH+i] / 2;
        ram[HITX+i] = ram[HITW+i] / 2;
    }
    for (int i = 0; i < NS; ++i) {
        ram[SX+i] = 12 + i * 8;
        ram[SY+i] = 115 - (i % 3) * 6;
    }
    for (int i = 0; i < NB; ++i) {
        ram[BX+i] = 7 + (i % 12) * 10;
        ram[BY+i] = 45 + (i / 12) * 12;
        ram[BDX+i] = 0;
        ram[BDY+i] = 2;
    }
}

static void countdown(int display_list) {
    assert(ram[COUNTING]);
    int world = ram[WORLD] + 256*ram[WORLD+1];
    int frames = 0, bright = 0;
    while (ram[COUNTING]) {
        assert(ram[0x230] + 256*ram[0x231] == display_list);
        assert(++frames <= 54);
        advance(1);
        bright += GTIA_COLBK != 0;
        assert(ram[WORLD] + 256*ram[WORLD+1] == world);
    }
    assert(ram[MUSIC_OFF] ? bright == 0 : (bright > 0 && bright < frames));
    advance(3);
}

static void restart(void) {
    input.trig0 = 0;
    advance(4);
    input.trig0 = 1;
    advance(4);
    countdown(FIGHT_DL);
    assert(ram[MODE] == 1 && ram[LIVES] == STARTING_LIVES);
}

int main(int argc, char **argv) {
    if (!libatari800_init(argc-1, argv+1)) return 2;
    libatari800_clear_input_array(&input);
    ram = libatari800_get_main_memory_ptr();
    advance(200);
    assert(ram[MODE] == 0 && ram[0x230] + 256*ram[0x231] == TITLE_DL);
    capture("title.ppm");
    assert(!ram[MUSIC_OFF] && !ram[DIFFICULTY] && !ram[METER_MODE]);
    input.keychar='m'; advance(8);
    assert(ram[MUSIC_OFF]);
    for(int ch=0;ch<4;ch++) assert(!POKEY_AUDC[ch]);
    input.keychar='d'; advance(3);
    assert(ram[DIFFICULTY]==1);
    input.keychar=0; advance(2);
    input.keychar='d'; advance(3);
    assert(ram[DIFFICULTY]==2);
    input.keychar='l'; advance(3);
    assert(ram[METER_MODE]);
    assert(!memcmp(ram+TITLE+78*32,ram+MENU_ART+6*256,256));

    /* Use the actual keyboard input path. Holding 2 must toggle only once. */
    input.keychar = '2';
    advance(3);
    countdown(BOSS_DL);
    advance(42);
    assert(ram[PRACTICE] && ram[MODE]==1);
    input.keychar = 0;
    advance(2);
    assert(!GTIA_COLBK);
    assert(ram[HUD+96+13]==255 && ram[HUD+96+20]==255);
    int speeds=0;
    for (int i=0;i<NB;++i) if(ram[BY+i]) speeds |= 1 << ram[BDY+i];
    assert((speeds & 14)==14);
    /* Inspect the displayed tile bank, then lower HP and check the bar. */
    int boss_y = 0, boss_x = 0;
    for (int e=0;e<NEN;++e) if (ram[EHP+e] && ram[ETYPE+e]==11) {
        boss_x=ram[ENX+e]; boss_y=ram[ENY+e];
    }
    assert(ram[BOSS_HP]+256*ram[BOSS_HP+1] == (libatari800_get_fps()>55 ? 1350 : 1125));
    int bar = ram[WALKER_ROW_LO+boss_y] + 256*ram[WALKER_ROW_HI+boss_y]
              - 32 + ram[WALKER_LEFT+boss_x];
    int front=SCREEN0 + ((ram[0x230]+256*ram[0x231]==GAME1_DL)?1024:0);
    assert(bar>=0 && ram[front+bar]==BAR_FULL && ram[front+bar+9]==BAR_FULL);
    ram[BOSS_HP]=1; ram[BOSS_HP+1]=0;
    advance(3);
    front=SCREEN0 + ((ram[0x230]+256*ram[0x231]==GAME1_DL)?1024:0);
    assert(ram[front+bar]==BAR_FULL && ram[front+bar+9]==BAR_EMPTY);
    input.keychar='3';
    advance(3);
    countdown(BOSS_DL);
    assert(ram[BOSS_KIND]==2);
    advance(35);
    int curtain=0;
    for(int i=0;i<NB;++i) curtain += ram[BY+i] && !ram[BDX+i];
    assert(curtain>=17);
    input.keychar='4';
    advance(3);
    countdown(BOSS_DL);
    assert(ram[BOSS_KIND]==3);
    while(ram[BOSS_CLOCK]<16) advance(1);
    assert(ram[BEAM_PHASE]==1 && ram[LIVES]==255);
    while(ram[BOSS_CLOCK]<63) advance(1);
    assert(ram[BEAM_PHASE]==1 && ram[LIVES]==255);
    advance(1);
    assert(ram[BEAM_PHASE]==2 && ram[LIVES]==254);
    advance(12);
    assert(!ram[BEAM_PHASE]);
    while (ram[BOSS_CLOCK] < 144) advance(1);
    assert(ram[BEAM_PHASE]==1);
    input.joy0=8;
    advance(8);
    input.joy0=0;
    assert((ram[PX]>>2)!=ram[BEAM_COLUMN]);
    while (ram[BOSS_CLOCK]<191) advance(1);
    ram[IFRAMES]=0;
    memset(ram + BY, 0, NB); /* Isolate the laser from the wing volleys. */
    int before_beam = ram[LIVES];
    advance(1);
    assert(ram[BEAM_PHASE]==2 && ram[LIVES]==before_beam);
    input.keychar=0;
    advance(3);
    input.keychar='4';
    advance(3);
    assert(!ram[PRACTICE] && ram[MODE]==0);
    input.keychar='m'; advance(3);
    assert(!ram[MUSIC_OFF]);
    input.keychar=0;
    advance(3);
    input.trig0 = 1;
    advance(8);
    countdown(FIGHT_DL);
    input.joy0 = 8;
    advance(6);
    assert(ram[PX] > 64 && ram[VOLLEY] > 0);
    input.joy0 = 0;
    int stage_cursor = ram[EVENT] + 256*ram[EVENT+1];
    int stage_pos = ram[WORLD] + 256*ram[WORLD+1];
    int original_score = ram[SCORE];
    input.trig0=0;
    input.keychar='2';
    advance(3);
    assert(ram[PRACTICE]);
    countdown(BOSS_DL);
    input.keychar=0;
    advance(42);
    /* End practice through a real shot hitting the boss. */
    int boss=-1;
    for(int i=0;i<NEN;++i) if(ram[ETYPE+i]==11 && ram[EHP+i])boss=i;
    assert(boss>=0);
    ram[BOSS_HP]=1; ram[BOSS_HP+1]=0;
    ram[SX]=ram[ENX+boss]; ram[SY]=ram[ENY+boss]+6;
    advance(4);
    assert(ram[MODE]==3 && ram[PRACTICE]);
    for(int i=0;i<64 && ram[PRACTICE];++i) advance(1);
    assert(!ram[PRACTICE] && ram[MODE]==1 && ram[SCORE]==original_score);
    assert(ram[EVENT]+256*ram[EVENT+1]==stage_cursor);
    assert(abs(ram[WORLD]+256*ram[WORLD+1]-stage_pos)<=4);
    input.trig0=1;
    input.shift = 1;
    advance(24);
    assert(ram[CHARGE] == 18);
    input.trig1 = 1;
    input.shift = 0;
    advance(3);
    assert(ram[CHARGE] == 18);
    input.trig1 = 0;
    advance(3);
    assert(ram[CHARGE] == 0);
    /* Hold the trigger through the opening bars and check the actual chip mix. */
    int music_frames = 0, cannon_frames = 0, flashes = 0;
    int last_volume = ram[0x494a] & 15;
    for (int i = 0; i < 500; ++i) {
        advance(1);
        int volume = ram[0x494a] & 15;
        int flash = volume >= 5 && last_volume < 5;
        last_volume = volume;
        assert(GTIA_COLBK == (flash ? 0x6e : 0));
        flashes += flash;
        int changed = 0, audible_music = 0;
        for (int ch = 0; ch < 4; ++ch) {
            if (POKEY_AUDF[ch] == ram[0x4944+ch] && POKEY_AUDC[ch] == ram[0x4948+ch]) {
                audible_music |= POKEY_AUDC[ch] & 15;
            } else {
                ++changed;
                assert((ram[0x4948+ch] & 15) <= 2);
            }
        }
        assert(changed <= 1);
        music_frames += audible_music != 0;
        if (changed && (ram[MIX_EFFECT] == LASER-FX_TABLE ||
                        ram[MIX_EFFECT] == LASER-FX_TABLE+2)) ++cannon_frames;
    }
    printf("Held fire: music audible on %d/500 frames, cannon on %d frames.\n",
           music_frames, cannon_frames);
    assert(music_frames > 400 && cannon_frames > 0 && flashes > 0);
    capture("game.ppm");

    input.trig0 = 0;
    int shown = 0;
    for (int i = -12; i < 120; ++i) {
        refill_pools();
        UBYTE previous = ram[PRESENTED];
        advance(1);
        if (i >= 0) shown += (UBYTE)(ram[PRESENTED] - previous);
    }
    printf("%.2f Hz, full pools: %d presentations in 120 video frames\n",
           libatari800_get_fps(), shown);
    assert(shown == 120);
    capture("stress.ppm");

    ram[MODE] = 2;
    restart();
    input.trig0 = 0;
    int video = 0, rendered = 0, boss_frame = 0, last_boss = 0;
    int fight_began = 0, levels = 0, regular_waves = 0;
    while (video < 27000 && (ram[MODE] == 1 || (ram[MODE]==3 && ram[BOSS_KIND]<3))) {
        /* Protect the stationary test pilot. Scrolling, spawning and damage run normally. */
        ram[IFRAMES] = 20;
        UBYTE previous = ram[PRESENTED];
        advance(1);
        rendered += (UBYTE)(ram[PRESENTED] - previous);
        ++video;
        if (!ram[BOSS_KIND] && !ram[COUNTING]) {
            for (int e=0;e<NEN;++e)
                if (ram[EHP+e] && ram[ETYPE+e]!=11) regular_waves |= 1<<ram[LEVEL_INDEX];
        }
        if (ram[BOSS_KIND] && !ram[COUNTING] && !fight_began) fight_began=video;
        if (fight_began && ((!ram[BOSS_KIND] && ram[COUNTING] && ram[0x230]+256*ram[0x231]==FIGHT_DL) || (ram[MODE]==3 && ram[BOSS_KIND]==3))) {
            double duration=(video-fight_began)/libatari800_get_fps();
            printf("Boss %d, sustained fire: %.2f seconds.\n",last_boss,duration);
            assert(duration>14 && duration<18);
            fight_began=0;
            if (!ram[BOSS_KIND]) {
                assert(ram[COUNTING] && ram[0x230]+256*ram[0x231]==FIGHT_DL);
                ++levels;
            }
        }
        if (ram[COUNTING] && ram[BOSS_KIND] && ram[BOSS_KIND] != last_boss) {
            assert(ram[BOSS_KIND] == ++last_boss);
            assert(ram[0x230]+256*ram[0x231]==BOSS_DL);
            if (!boss_frame) {
                assert(!ram[SCORE] && !ram[SCORE+1] && !ram[SCORE+2]);
                boss_frame = video;
            }
            input.trig0 = 1;
        }
    }
    printf("Walker reached at frame %d with zero score.\n", boss_frame);
    int expected = libatari800_get_fps()>55 ? 3600 : 3000;
    assert(abs(boss_frame-expected)<10 && last_boss==3 && levels==2 && regular_waves==7);
    assert(ram[MODE] == 3 && ram[EVENT] + 256*ram[EVENT+1] == EVENTCOUNT);
    printf("Three bosses cleared: %d presentations in %d video frames including cards.\n",
           rendered, video);
    restart();
    input.trig0 = 0;
    int hz = libatari800_get_fps()>55 ? 60 : 50;
    input.joy0=2;
    advance(2);
    assert(!ram[SHIELD_TIME]);
    input.joy0=0;
    input.keychar=' ';
    advance(1);
    assert(ram[SHIELD_TIME]==hz);
    for (int frame=1; frame<hz; ++frame) {
        ram[BX]=ram[PX]; ram[BY]=ram[PY]; ram[BDX]=0; ram[BDY]=0;
        advance(1);
        assert(ram[LIVES]==STARTING_LIVES && ram[SHIELD_TIME]==hz-frame);
        assert(ram[RING_PREVIOUS] && ram[PMRAM+0x600+ram[RING_PREVIOUS]]==3 &&
               ram[PMRAM+0x700+ram[RING_PREVIOUS]]==192);
    }
    ram[BX]=ram[PX]; ram[BY]=ram[PY]; ram[BDX]=0; ram[BDY]=0;
    advance(1);
    assert(!ram[SHIELD_TIME] && ram[LIVES]==STARTING_LIVES-1);
    input.keychar=0;
    advance(1);
    input.keychar=' ';
    advance(1);
    assert(!ram[SHIELD_TIME] && !ram[RING_PREVIOUS]);
    advance(29*hz-3);
    assert(ram[SHIELD_WAIT]==1 && !ram[SHIELD_WAIT+1]);
    advance(1);
    assert(!ram[SHIELD_WAIT] && !ram[SHIELD_WAIT+1] && !ram[SHIELD_TIME]);
    input.keychar=0;
    advance(1);
    input.keychar=' ';
    advance(1);
    assert(ram[SHIELD_TIME]==hz);
    input.keychar=0;
    advance(hz);
    ram[MODE]=2;
    restart();
    input.trig0=0;
    for(int hp=255; hp>1; --hp) {
        ram[IFRAMES]=0;
        ram[BX]=ram[PX]; ram[BY]=ram[PY]; ram[BDX]=0; ram[BDY]=0;
        advance(1);
        if (ram[LIVES]==hp) advance(1);
        assert(ram[LIVES]==hp-1 && ram[MODE]==1);
    }
    ram[IFRAMES] = 0;
    ram[BX] = ram[PX];
    ram[BY] = ram[PY] - 2;
    ram[BDX] = 0;
    advance(4);
    assert(ram[MODE] == 2);
    input.keychar=' ';
    restart();
    assert(!ram[SHIELD_TIME] && !ram[SHIELD_WAIT] && !ram[SHIELD_WAIT+1]);
    puts("Movement, held secondary, game over and both restart paths passed.");
    return 0;
}
