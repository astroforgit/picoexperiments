/* A read-only emulator pilot: all game actions go through joystick port one.
   Plan at a fixed altitude using only already visible hazards. Keep each
   steering input for four updates; don't steer on every individual frame. */
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "libatari800.h"
#include "stocklabels.h"

enum { HOLD=4, HORIZON=48, WIDTH=128, LEFT=12, RIGHT=114 };
static int danger[HORIZON+1][WIDTH];
static int cost[2][WIDTH];
static UBYTE *ram;
static input_template_t input;

static void mark(int t, int x, int radius) {
    for(int offset=-radius-3;offset<=radius+3;offset++) {
        int lane=x+offset;
        if(lane<LEFT || lane>RIGHT) continue;
        int gap=abs(offset)-radius;
        int weight=gap<=0 ? 10000 : (4-gap)*18;
        danger[t][lane]+=weight;
    }
}

static int steer(void) {
    memset(danger,0,sizeof(danger));
    int y=ram[PY];
    for(int b=0;b<NB;b++) {
        if(!ram[BY+b] || ram[BDY+b]<SPIRAL) continue;
        int bx=ram[BX+b], by=ram[BY+b], heading=ram[BDX+b];
        for(int t=1;t<=HORIZON;t++) {
            int tick=ram[TICKS]+t;
            int preset=ram[ACTIVE_PRESET];
            int age=(tick-ram[BORN_TICK+b])&255;
            int motion=ram[MOTION_SPIRAL+64*preset+(age>>2)];
            int index=4*((heading+motion)&31)+(motion&128)+(tick&3);
            if(((motion&32) && (tick&1)) || ((motion&64) && (tick&7))) {
                if(abs(by-y)<=4) mark(t,bx,3);
                continue;
            }
            bx+=(signed char)ram[SPOKE_DX+index];
            by+=(signed char)ram[SPOKE_DY+index];
            if(bx<0 || bx>=123 || by<=0 || by>=123) break;
            if(abs(by-y)<=4) mark(t,bx,3);
        }
    }
    for(int t=1;t<=HORIZON;t++) {
        for(int b=0;b<NB;b++) {
            if(!ram[BY+b] || ram[BDY+b]>=SPIRAL) continue;
            int speed=ram[BDY+b], ribbon=speed==RIBBON || speed==REVERSE_RIBBON;
            int by=ram[BY+b]+t*(ribbon ? 1 : speed);
            if(by>=123 || abs(by-y)>4) continue;
            int bx=ram[BX+b]+t*(signed char)ram[BDX+b];
            if(ribbon) {
                int phase=by+(ram[WAVE_TICK]+t)/2+(speed==REVERSE_RIBBON ? 40 : 0);
                bx=ram[TRACE_PATH+(phase&127)];
            } else if(ram[BOSS_KIND]==3 && speed!=2) {
                int table=ram[BDY+b]==1 ? SLOW_OFFSET : FAST_OFFSET;
                bx=ram[BX+b]+(signed char)ram[table+(by&63)]
                              -(signed char)ram[table+(ram[BY+b]&63)];
            }
            if(bx>=0 && bx<123) mark(t,bx,3);
        }
        for(int e=0;e<NEN;e++) {
            if(!ram[EHP+e]) continue;
            int ey=ram[ENY+e]+(ram[ETYPE+e]==11 ? 0 : t/2);
            int ex=ram[ENX+e];
            if(ram[ETYPE+e]==14) ey=24;
            else if(ram[ETYPE+e]>=12) ey=5;
            if(abs(ey-y)<=8) mark(t,ex,8);
        }
        /* Leave warned laser lanes early. */
        if(ram[BEAM_PHASE]) mark(t,ram[BEAM_COLUMN]*4+2,3);
        if(ram[WATCH_PHASE]) mark(t,ram[WATCH_COLUMN]*4+2,3);
    }

    memset(cost,0,sizeof(cost));
    int turn=0, chosen=0;
    for(int start=HORIZON-HOLD;start>=0;start-=HOLD) {
        for(int x=LEFT;x<=RIGHT;x+=2) {
            int best=100000000;
            for(int dx=-2;dx<=2;dx+=2) {
                int end=x, score=0;
                for(int k=1;k<=HOLD;k++) {
                    end+=dx;
                    if(end<LEFT) end=LEFT;
                    if(end>RIGHT) end=RIGHT;
                    score+=danger[start+k][end];
                }
                score+=cost[turn][end]+abs(end-64)/4+(dx!=0);
                if(score<best) {
                    best=score;
                    if(!start && x==ram[PX]) chosen=dx;
                }
            }
            cost[1-turn][x]=best;
        }
        turn=1-turn;
    }
    return chosen<0 ? 4 : chosen>0 ? 8 : 0;
}

int main(int argc,char **argv) {
    assert(libatari800_init(argc-1,argv+1));
    libatari800_clear_input_array(&input);
    ram=libatari800_get_main_memory_ptr();
    int altitude=getenv("DODGE_Y") ? atoi(getenv("DODGE_Y")) : 100;
    assert(altitude>=70 && altitude<=120 && !(altitude&1));
    int patterns[3]={0}, formations[3]={0};
    int last_burst=0, completed=0, expected_preset=0;
    int lives=0, bosses=0, moves=0, active=0;
    for(int frame=0;frame<22000;frame++) {
        input.trig0=(frame==240);
        if(frame<240) {libatari800_next_frame(&input);continue;}
        input.joy0 &= 12;
        if(ram[MODE]!=1 || ram[COUNTING]) input.joy0=0;
        if(ram[MODE]==1 && !ram[COUNTING]) {
            if(!lives) lives=ram[LIVES];
            if(!ram[BOSS_KIND]) {
                int level=ram[LEVEL_INDEX], wave=ram[WAVE_KIND];
                for(int e=0;e<NEN;e++) if(ram[EHP+e]) {
                    int type=ram[ETYPE+e];
                    assert(wave==0 ? type<11 : wave==1 ? type==12 || type==13 : type==14);
                }
                if(wave!=2) last_burst=0;
                if(wave==2 && ram[SPIRAL_BURSTS]!=last_burst) {
                    assert(ram[SPIRAL_BURSTS]==last_burst+1);
                    int preset=ram[ACTIVE_PRESET], mask[32]={0};
                    assert(preset==expected_preset);
                    int arms=ram[ARM_COUNTS+preset];
                    for(int arm=0;arm<arms;arm++) {
                        int angle=(ram[BASE_HEADING]+ram[OFFSETS+ram[OFFSETS_START+preset]+arm])&31;
                        mask[angle]=1;
                    }
                    for(int b=0;b<NB;b++) {
                        if(ram[BDY+b]==SPIRAL && ram[BY+b] &&
                           abs(ram[BX+b]-64)<=3 && abs(ram[BY+b]-26)<=3 &&
                           ((ram[TICKS]-ram[BORN_TICK+b])&255)<=1) mask[ram[BDX+b]]=0;
                    }
                    for(int h=0;h<32;h++) assert(!mask[h]);
                    last_burst=ram[SPIRAL_BURSTS];
                }
                if(wave==2 && ram[WAVE_TICK]==210) {
                    assert(ram[SPIRAL_BURSTS]==ram[BURST_LIMIT]);
                    completed |= 1<<expected_preset;
                    expected_preset=(expected_preset+1)%6;
                }
                for(int b=0;b<NB;b++) if(ram[BY+b]) {
                    int kind=ram[BDY+b];
                    assert(wave==0 ? kind==3 : wave==1 ? kind==RIBBON || kind==REVERSE_RIBBON : kind==SPIRAL);
                }
                for(int e=0;e<NEN;e++)
                    if(ram[EHP+e] && ram[ETYPE+e]>=12)
                        formations[level] |= 1<<(ram[ETYPE+e]-12);
                for(int b=0;b<NB;b++)
                    if(ram[BY+b]) patterns[level] |= 1<<ram[BDY+b];
            }
            if(active++%HOLD==0) {
                int next=steer();
                moves+=next!=input.joy0;
                input.joy0=next;
            }
            if(ram[PY]<altitude) input.joy0 |= 2;
            if(ram[PY]>altitude) input.joy0 |= 1;
            if(ram[LIVES]!=lives) {
                fprintf(stderr,"Hit at frame %d, level %d boss %d, position %d,%d\n",
                        frame,ram[LEVEL_INDEX]+1,ram[BOSS_KIND],ram[PX],ram[PY]);
                return 1;
            }
            if(ram[BOSS_KIND]) bosses |= 1<<ram[BOSS_KIND];
        }
        if(bosses==14 && ram[MODE]==3 && ram[BOSS_KIND]==3) {
            assert(completed==63);
            for(int l=0;l<3;l++) assert(formations[l]==7 && (patterns[l]&120)==120);
            printf("%.2f Hz, y=%d: three levels and bosses, %d lives retained, %d steering changes.\n",
                   libatari800_get_fps(),altitude,lives,moves);
            return 0;
        }
        if(!libatari800_next_frame(&input) && !(frame<185 && libatari800_error_code==LIBATARI800_DLIST_ERROR)) return 2;
    }
    fprintf(stderr,"Campaign did not finish\n");
    return 1;
}
