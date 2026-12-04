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
    assert(ram[MODE] == 1 && ram[LIVES] == ram[LIFE_LIMITS+ram[DIFFICULTY]]);
}

/* Advance the campaign clock to exercise each scheduled encounter. */
static void start_test_boss(int boss) {
    ram[MODE]=2;
    restart();
    input.trig0=0;
    int time=(libatari800_get_fps()>55 ? 3600 : 3000)-1;
    ram[LEVEL_INDEX]=boss-1;
    ram[STAGE_TIME]=time&255;
    ram[STAGE_TIME+1]=time>>8;
    advance(3);
    countdown(BOSS_DL);
}

static void verify_stationary_laser(int boss) {
    const int hz = libatari800_get_fps()>55 ? 60 : 50;
    start_test_boss(boss);
    /* A real six-pixel move sets a new anchor. Two more steps remain inside. */
    input.joy0=8;
    advance(3);
    assert(ram[PX]==ram[WATCH_X]);
    assert(ram[WATCH_TIME]+256*ram[WATCH_TIME+1]==3*hz);
    advance(2);
    input.joy0=0;
    for (int elapsed=2; elapsed<3*hz; ++elapsed) {
        assert(!ram[WATCH_PHASE]);
        ram[IFRAMES]=20;
        advance(1);
    }
    assert(ram[WATCH_PHASE]==1 && ram[WATCH_COLUMN]==ram[PX]/4);
    int column=ram[WATCH_COLUMN], lives=ram[LIVES];
    if (boss!=1) input.joy0=4;
    advance(5);
    input.joy0=0;
    for (int i=5;i<hz/2-1;++i) {
        assert(ram[WATCH_PHASE]==1 && ram[WATCH_COLUMN]==column);
        ram[IFRAMES]=20;
        advance(1);
    }
    assert(ram[WATCH_PHASE]==1 && ram[LIVES]==lives);
    memset(ram+BY,0,NB);
    ram[IFRAMES]=0;
    advance(1);
    assert(ram[WATCH_PHASE]==2 && ram[WATCH_COLUMN]==column);
    assert(ram[LIVES]==lives-(boss==1));
    advance(hz/5);
    assert(!ram[WATCH_PHASE]);

}

/* Stay off the firing line so a normal boss survives several transitions. */
static void verify_boss_phases(int boss) {
    start_test_boss(boss);
    int hz=libatari800_get_fps()>55 ? 60 : 50;
    int duration=8*hz, changes=0, last_change=0, preset=-1, seen_round=0;
    int rotation=ram[NEXT_PRESET];
    int previous=ram[PHASE_LEFT]+256*ram[PHASE_LEFT+1];
    assert(!ram[BOSS_HTML] && ram[PHASE_LENGTH]+256*ram[PHASE_LENGTH+1]==duration);
    for(int frame=1;changes<5 && frame<=50*hz;frame++) {
        input.joy0=frame<29 ? 4 : 0;
        ram[IFRAMES]=20;
        advance(1);
        assert(ram[BOSS_KIND]==boss && ram[MODE]==1 && ram[NEXT_PRESET]==rotation);
        int left=ram[PHASE_LEFT]+256*ram[PHASE_LEFT+1];
        if(left>previous) {
            assert(seen_round && abs(frame-last_change-duration)<=(changes ? 2 : 8));
            changes++;
            if(changes==1) assert(ram[BOSS_HTML]);
            last_change=frame;
            seen_round=0;
            duration=(ram[BOSS_HTML] ? 10 : 8)*hz;
            assert(ram[PHASE_LENGTH]+256*ram[PHASE_LENGTH+1]==duration);
            preset=ram[ACTIVE_PRESET];
        }
        previous=left;
        if(ram[BOSS_HTML]) {
            assert(preset>=0 && preset<6 && ram[ACTIVE_PRESET]==preset);
            assert(!ram[BEAM_PHASE] && !ram[WATCH_PHASE]);
        }
        for(int b=0;b<NB;b++) if(ram[BY+b]) {
            assert((ram[BDY+b]==SPIRAL)==!!ram[BOSS_HTML]);
            seen_round=1;
        }
    }
    assert(changes==5);
    printf("Boss %d: five timed transitions at %d Hz.\n",boss,hz);
}

static int word_at(int address) {
    return ram[address]+256*ram[address+1];
}

static void verify_survival(int energy) {
    ram[MODE]=2;
    ram[METER_MODE]=energy;
    restart();
    int hz=ram[GAME_HZ], original=ram[HULL_INDEX];
    assert(!ram[HULL_TIER] && !ram[SHIELD_SECONDS]);
    input.trig0=0;
    advance(4);
    /* A damaging hit one update before the upgrade cancels the streak. */
    ram[STREAK_LEFT]=1; ram[STREAK_LEFT+1]=0;
    ram[IFRAMES]=0;
    ram[BX]=ram[PX]; ram[BY]=ram[PY]; ram[BDX]=0; ram[BDY]=0;
    advance(1);
    assert(!ram[HULL_TIER] && ram[HULL_INDEX]==original);
    assert(word_at(STREAK_LEFT)==10*hz);
    while(ram[RESPAWN_TIME]) advance(1);
    input.trig0=1;
    advance(1);
    assert(word_at(SHIELD_WAIT)==30*hz && ram[SHIELD_SECONDS]==30);
    input.trig0=0;
    for(int tier=1;tier<=2;tier++) {
        int left=word_at(STREAK_LEFT);
        int elapsed=0;
        while(ram[HULL_TIER]<tier && elapsed<left+3) {
            ram[IFRAMES]=20;
            advance(1);
            ++elapsed;
        }
        assert(ram[HULL_TIER]==tier && abs(elapsed-left)<=2);
        assert(ram[HULL_INDEX]==(original+3*tier)%9);
        int wait=word_at(SHIELD_WAIT);
        assert(ram[SHIELD_SECONDS]==(wait+hz-1)/hz);
        if(tier==1) {
            assert(wait>=15*hz && wait<=15*hz+3);
            /* Damage keeps the first upgrade. Test its full recharge. */
            ram[IFRAMES]=0;
            ram[BX]=ram[PX]; ram[BY]=ram[PY]; ram[BDX]=0; ram[BDY]=0;
            advance(1);
            assert(ram[HULL_TIER]==1 && word_at(STREAK_LEFT)==10*hz);
            while(ram[RESPAWN_TIME]) advance(1);
            ram[SHIELD_WAIT]=ram[SHIELD_WAIT+1]=ram[SHIELD_SECONDS]=0;
            input.trig0=1;
            advance(1);
            assert(word_at(SHIELD_WAIT)==25*hz);
            input.trig0=0;
        }
    }
    int wait=word_at(SHIELD_WAIT);
    assert(wait>=10*hz && wait<=10*hz+3);
    for(int t=0;t<wait;t++) {ram[IFRAMES]=20; advance(1);}
    advance(2);
    assert(!word_at(SHIELD_WAIT) && !ram[SHIELD_SECONDS]);
    assert(ram[HUD+61]==0xfc && ram[HUD+224+27]==0xfc);
    input.trig0=1;
    advance(1);
    assert(word_at(SHIELD_WAIT)==20*hz);
    input.trig0=0;
    advance(2);
    assert(ram[HUD+224+22]==0x54 && ram[HUD+63]==0xfc);
    printf("%d Hz, %s: both streaks, three recharge times and HUD passed.\n",
           hz,energy ? "energy" : "lives");
}

/* Set up each parking location just before the normal sine encounter. */
static void verify_parked_fighters(void) {
    int hits=0,cases=0;
    const int heights[]={84,100,112}, columns[]={12,32,64,96,114};
    for(int row=0;row<3;row++) for(int col=0;col<5;col++) {
        int x=columns[col], y=heights[row];
        input.joy0=0;
        ram[MODE]=2;
        restart();
        input.trig0=0;
        ram[PX]=x; ram[PY]=y; ram[IFRAMES]=0;
        ram[WAVE_TICK]=libatari800_get_fps()>55 ? 239 : 249;
        int lives=ram[LIVES];
        advance(2);
        while(ram[WAVE_KIND]==1 && ram[LIVES]==lives) advance(1);
        hits+=ram[LIVES]<lives;
        cases++;
        if(ram[LIVES]==lives) printf("Park survived at %d,%d\n",x,y);
    }
    printf("Stationary sine encounter: %d/%d positions hit.\n",hits,cases);
    assert(hits==cases);
}

int main(int argc, char **argv) {
    if (!libatari800_init(argc-1, argv+1)) return 2;
    libatari800_clear_input_array(&input);
    ram = libatari800_get_main_memory_ptr();
    advance(200);
    assert(ram[MODE] == 0 && ram[0x230] + 256*ram[0x231] == TITLE_DL);
    capture("title.ppm");
    input.keychar='c'; advance(6);
    assert(ram[CREDITS_OPEN] && ram[0x230]+256*ram[0x231]==CREDITS_DL);
    capture("credits.ppm");
    input.trig0=1; input.keychar='2'; advance(5);
    assert(ram[MODE]==0 && ram[CREDITS_OPEN]);
    input.keychar='c'; advance(3);
    assert(!ram[CREDITS_OPEN] && !ram[COUNTING] && ram[MODE]==0);
    input.trig0=0; input.keychar=0; advance(3);
    int pulse_levels = 0, matched = 0;
    for (int frame=0;frame<300;++frame) {
        advance(1);
        int level=(ram[SCORE_CTRL]&15)>>2;
        matched += ram[TITLE+190*32+4]==ram[LAUNCH_LIGHT+level];
        pulse_levels |= 1<<level;
    }
    assert((pulse_levels & (pulse_levels-1)) && matched>250);
    for(int ch=0; ch<4; ++ch) assert(ram[SCORE_CTRL+ch]==ram[0x4948+ch]);
    assert(!ram[MUSIC_OFF] && !ram[DIFFICULTY] && !ram[METER_MODE]);
    input.keychar='b'; advance(8);
    assert(ram[BLINK_OFF] && !ram[MUSIC_OFF] && !ram[ENGINE_LIT]);
    for(int f=0; f<60; ++f) {
        advance(1);
        assert(!ram[TITLE+190*32+4] && !ram[ENGINE_LIT]);
    }
    input.keychar=0; advance(2);
    input.keychar='b'; advance(3);
    assert(!ram[BLINK_OFF]);
    input.keychar='m'; advance(8);
    assert(ram[MUSIC_OFF] && !ram[TITLE+190*32+4]);
    for(int ch=0;ch<4;ch++) assert(!POKEY_AUDC[ch]);
    input.keychar='d'; advance(3);
    assert(ram[DIFFICULTY]==1);
    input.keychar=0; advance(2);
    input.keychar='d'; advance(3);
    assert(ram[DIFFICULTY]==2);
    input.keychar='l'; advance(3);
    assert(ram[METER_MODE]);
    assert(!memcmp(ram+TITLE+132*32,ram+MENU_ART+7*256,16));

    for (int key='1';key<='4';++key) {
        input.keychar=key; advance(5);
        assert(!ram[COUNTING] && !ram[BOSS_KIND] && ram[MODE]==0);
    }
    input.keychar=0; advance(2);
    start_test_boss(1);
    assert(ram[LIVES]==20 && ram[HUD+96+13]==255 && ram[HUD+96+20]==255);
    advance(42);
    assert(ram[MODE]==1);
    input.keychar = 0;
    advance(2);
    assert(!GTIA_COLBK);
    int speeds=0;
    for (int i=0;i<NB;++i) if(ram[BY+i]) speeds |= 1 << ram[BDY+i];
    assert((speeds & 14)==14);
    /* Inspect the displayed tile bank, then lower HP and check the bar. */
    int boss_y = 0, boss_x = 0;
    for (int e=0;e<NEN;++e) if (ram[EHP+e] && ram[ETYPE+e]==11) {
        boss_x=ram[ENX+e]; boss_y=ram[ENY+e];
    }
    assert(ram[VOLLEY] && ram[BOSS_HP]+256*ram[BOSS_HP+1] < (libatari800_get_fps()>55 ? 1350 : 1125));
    int bar = ram[WALKER_ROW_LO+boss_y] + 256*ram[WALKER_ROW_HI+boss_y]
              - 32 + ram[WALKER_LEFT+boss_x];
    int front=SCREEN0 + ((ram[0x230]+256*ram[0x231]==GAME1_DL)?1024:0);
    assert(bar>=0 && ram[front+bar]==BAR_FULL && ram[front+bar+9]==BAR_FULL);
    ram[BOSS_HP]=120; ram[BOSS_HP+1]=0;
    advance(3);
    front=SCREEN0 + ((ram[0x230]+256*ram[0x231]==GAME1_DL)?1024:0);
    assert(ram[front+bar]==BAR_FULL && ram[front+bar+9]==BAR_EMPTY);
    start_test_boss(2);
    assert(ram[BOSS_KIND]==2);
    advance(35);
    int curtain=0;
    for(int i=0;i<NB;++i) curtain += ram[BY+i] && !ram[BDX+i];
    assert(curtain>=16);
    start_test_boss(3);
    assert(ram[BOSS_KIND]==3);
    while(ram[BOSS_CLOCK]<16) advance(1);
    assert(ram[BEAM_PHASE]==1 && ram[LIVES]==20);
    while(ram[BOSS_CLOCK]<63) {
        memset(ram+BY,0,NB); /* Isolate the warning from the curved wing shots. */
        advance(1);
    }
    assert(ram[BEAM_PHASE]==1 && ram[LIVES]==20);
    advance(1);
    assert(ram[BEAM_PHASE]==2 && ram[LIVES]==19);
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
    for(int boss=1;boss<=3;++boss) verify_stationary_laser(boss);
    ram[MUSIC_OFF]=0;
    ram[MODE]=2;
    restart();
    input.joy0 = 8;
    advance(6);
    assert(ram[PX] > 64 && ram[VOLLEY] > 0);
    input.joy0 = 0;
    int chosen_hull=ram[HULL_INDEX];
    for(int key='1';key<='4';++key) {
        input.keychar=key; advance(3);
        if(key<='3') {
            assert(ram[HULL_INDEX]==chosen_hull);
            int pose=ram[HULL_POSE_LO+ram[HULL_INDEX]+1]+256*ram[HULL_POSE_HI+ram[HULL_INDEX]+1];
            assert(!memcmp(ram+PMRAM+0x500+ram[SHIP_PREV],ram+pose,14));
        }
        assert(ram[MODE]==1 && !ram[COUNTING] && !ram[BOSS_KIND]);
    }
    input.keychar=0;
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
    int last_volume = ram[SCORE_CTRL+2] & 15;
    for (int i = 0; i < 500; ++i) {
        advance(1);
        int volume = ram[SCORE_CTRL+2] & 15;
        int flash = volume >= 5 && last_volume < 5;
        last_volume = volume;
        assert(GTIA_COLBK == (flash ? 0x6e : 0));
        flashes += flash;
        int changed = 0, audible_music = 0;
        for (int ch = 0; ch < 4; ++ch) {
            if (POKEY_AUDF[ch] == ram[SCORE_FREQ+ch] && POKEY_AUDC[ch] == ram[SCORE_CTRL+ch]) {
                audible_music |= POKEY_AUDC[ch] & 15;
            } else {
                ++changed;
                assert((ram[SCORE_CTRL+ch] & 15) <= 2);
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
    int cheers = 0;
    while (video < 27000) {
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
        int display = ram[0x230]+256*ram[0x231];
        if (ram[MODE]==1 && ram[BOSS_KIND] && !ram[COUNTING] && !fight_began)
            fight_began=video;
        if (fight_began && display==CHEER_DL && ram[COUNTING]==2) {
            assert(++cheers==last_boss);
            double duration=(video-fight_began)/libatari800_get_fps();
            printf("Boss %d, sustained fire: %.2f seconds.\n",last_boss,duration);
            assert(duration>14 && duration<18);
            fight_began=0;
        }
        if (ram[COUNTING]==1 && display==FIGHT_DL && levels<cheers) {
            assert(!ram[BOSS_KIND] && ram[LEVEL_INDEX]==cheers);
            ++levels;
        }
        if (cheers==3 && !ram[COUNTING] && ram[MODE]==3 &&
            (display==GAME0_DL || display==GAME1_DL)) break;
        if (ram[COUNTING] && ram[BOSS_KIND] && ram[BOSS_KIND] != last_boss) {
            assert(ram[BOSS_KIND] == ++last_boss);
            assert(ram[0x230]+256*ram[0x231]==BOSS_DL);
            if (!boss_frame) {
                assert(ram[VOLLEY]);
                boss_frame = video;
            }
            input.trig0 = 1;
        }
    }
    printf("Walker reached at frame %d with automatic fire.\n", boss_frame);
    int expected = libatari800_get_fps()>55 ? 3600 : 3000;
    assert(abs(boss_frame-expected)<10 && last_boss==3 && cheers==3 && levels==2 && regular_waves==7);
    assert(ram[MODE] == 3 && ram[EVENT] + 256*ram[EVENT+1] == EVENTCOUNT);
    printf("Three bosses cleared: %d presentations in %d video frames including cards.\n",
           rendered, video);
    restart();
    input.trig0 = 0;
    advance(2); /* Register the released trigger after restart. */
    int hz = libatari800_get_fps()>55 ? 60 : 50;
    input.joy0=2;
    advance(2);
    assert(!ram[SHIELD_TIME]);
    input.joy0=0;
    input.trig0=1;
    advance(1);
    assert(ram[SHIELD_TIME]==hz);
    for (int frame=1; frame<hz; ++frame) {
        ram[BX]=ram[PX]; ram[BY]=ram[PY]; ram[BDX]=0; ram[BDY]=0;
        advance(1);
        assert(ram[LIVES]==ram[LIFE_LIMITS+ram[DIFFICULTY]] && ram[SHIELD_TIME]==hz-frame);
        assert(ram[RING_PREVIOUS] && ram[PMRAM+0x600+ram[RING_PREVIOUS]]==3 &&
               ram[PMRAM+0x700+ram[RING_PREVIOUS]]==192);
    }
    ram[BX]=ram[PX]; ram[BY]=ram[PY]; ram[BDX]=0; ram[BDY]=0;
    advance(1);
    assert(!ram[SHIELD_TIME] && ram[LIVES]==ram[LIFE_LIMITS+ram[DIFFICULTY]]-1);
    input.trig0=0;
    advance(1);
    input.trig0=1;
    advance(1);
    assert(!ram[SHIELD_TIME] && !ram[RING_PREVIOUS]);
    for(int t=0; t<30*hz && (ram[SHIELD_WAIT] || ram[SHIELD_WAIT+1]); ++t)
        advance(1);
    assert(!ram[SHIELD_WAIT] && !ram[SHIELD_WAIT+1] && !ram[SHIELD_TIME]);
    input.trig0=0;
    advance(1);
    input.trig0=1;
    advance(1);
    assert(ram[SHIELD_TIME]==hz);
    input.trig0=0;
    advance(hz);
    ram[MODE]=2;
    restart();
    input.trig0=0;
    for(int hp=ram[LIVES]; hp>1; --hp) {
        ram[IFRAMES]=0;
        /* A video-frame boundary can fall between hit() and retirement of
           the previous test round. Reinject until one damage event lands. */
        for (int attempt=0; attempt<4 && ram[LIVES]==hp; ++attempt) {
            ram[BX]=ram[PX]; ram[BY]=ram[PY]; ram[BDX]=0; ram[BDY]=0;
            advance(1);
        }
        assert(ram[LIVES]==hp-1 && ram[MODE]==1);
    }
    ram[IFRAMES] = 0;
    ram[BX] = ram[PX];
    ram[BY] = ram[PY] - 2;
    ram[BDX] = 0;
    advance(4);
    assert(ram[MODE] == 2 && ram[0x230]+256*ram[0x231]==LOSS_DL);
    advance(20);
    capture("game-over.ppm");
    assert(ram[0x230]+256*ram[0x231]==LOSS_DL);
    input.trig0=1;
    restart();
    assert(!ram[SHIELD_TIME] && !ram[SHIELD_WAIT] && !ram[SHIELD_WAIT+1]);
    /* A lives-mode loss explodes in place, then respawns with TV-timed grace. */
    ram[METER_MODE]=0;
    ram[DIFFICULTY]=0;
    ram[MODE]=2;
    restart();
    assert(ram[LIVES]==50);
    input.trig0=0;
    ram[PX]=44; ram[PY]=82;
    ram[BX]=44; ram[BY]=82; ram[BDX]=0; ram[BDY]=0;
    advance(1);
    assert(ram[RESPAWN_TIME] && ram[LIVES]==49);
    while (ram[RESPAWN_TIME]) advance(1);
    assert(ram[PX]==64 && ram[PY]==100 && ram[IFRAMES]==hz/2);
    for(int frame=1; frame<hz/2; ++frame) {
        ram[BX]=64; ram[BY]=100; ram[BDX]=0; ram[BDY]=0;
        advance(1);
        assert(ram[LIVES]==49);
    }
    ram[BX]=64; ram[BY]=100;
    advance(1);
    assert(ram[LIVES]==48);
    int hulls=0;
    for (int run=0;run<48 && hulls!=7;++run) {
        ram[MODE]=2;
        restart();
        int hull=ram[HULL_INDEX];
        assert(hull==0 || hull==3 || hull==6);
        hulls |= 1<<(hull/3);
    }
    assert(hulls==7);
    verify_survival(0);
    verify_survival(1);
    for(int boss=1;boss<=3;boss++) verify_boss_phases(boss);
    verify_parked_fighters();
    puts("Movement, held secondary, game over and both restart paths passed.");
    return 0;
}
