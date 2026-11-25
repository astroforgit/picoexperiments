/* Stock-machine regression test. Build and run using verify.sh. */
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "libatari800.h"
#include "stocklabels.h"

static UBYTE *ram;
static input_template_t input;
extern int Colours_table[256];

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

static void countdown(void) {
    assert(ram[COUNTING]);
    for (int step=0;step<4;++step) {
        assert(ram[CARD]==step);
        int world=ram[WORLD]+256*ram[WORLD+1];
        int frames=0;
        while(ram[COUNTING] && ram[CARD]==step) {
            assert(++frames<=55);
            advance(1);
            assert(ram[WORLD]+256*ram[WORLD+1]==world);
        }
    }
    advance(3);
}

static void restart(void) {
    input.trig0 = 0;
    advance(4);
    input.trig0 = 1;
    advance(4);
    countdown();
    assert(ram[MODE] == 1 && ram[LIVES] == 3);
}

int main(int argc, char **argv) {
    if (!libatari800_init(argc-1, argv+1)) return 2;
    libatari800_clear_input_array(&input);
    ram = libatari800_get_main_memory_ptr();
    advance(200);
    assert(ram[MODE] == 0 && ram[0x230] + 256*ram[0x231] == TITLE_DL);
    capture("title.ppm");

    /* Use the actual keyboard input path. Holding 2 must toggle only once. */
    input.keychar = '2';
    advance(45);
    assert(ram[PRACTICE] && ram[MODE]==1);
    input.keychar = 0;
    advance(2);
    int speeds=0;
    for (int i=0;i<NB;++i) if(ram[BY+i]) speeds |= 1 << ram[BDY+i];
    assert((speeds & 14)==14);
    input.keychar='2';
    advance(3);
    assert(!ram[PRACTICE] && ram[MODE]==0);
    input.keychar=0;
    advance(3);
    input.trig0 = 1;
    advance(8);
    countdown();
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
    input.keychar=0;
    advance(42);
    /* End practice through a real shot hitting the boss. */
    int boss=-1;
    for(int i=0;i<NEN;++i) if(ram[ETYPE+i]==11 && ram[EHP+i])boss=i;
    assert(boss>=0);
    ram[EHP+boss]=1;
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
    advance(260);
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
    int video = 0, rendered = 0;
    while (video < 15000 && ram[MODE] == 1) {
        /* Protect the stationary test pilot. Scrolling, spawning and damage run normally. */
        ram[IFRAMES] = 20;
        UBYTE previous = ram[PRESENTED];
        advance(1);
        rendered += (UBYTE)(ram[PRESENTED] - previous);
        ++video;
    }
    assert(ram[MODE] == 3 && ram[EVENT] + 256*ram[EVENT+1] == EVENTCOUNT);
    printf("Stage: %d encounters, %d presentations in %d video frames. Victory.\n",
           EVENTCOUNT, rendered, video);
    restart();
    input.trig0 = 0;
    ram[LIVES] = 1;
    ram[IFRAMES] = 0;
    ram[BX] = ram[PX];
    ram[BY] = ram[PY] - 2;
    ram[BDX] = 0;
    advance(4);
    assert(ram[MODE] == 2);
    restart();
    puts("Movement, held secondary, game over and both restart paths passed.");
    return 0;
}
