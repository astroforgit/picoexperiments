#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include <stdint.h>
#include <assert.h>
#include "libatari800.h"
#include "feather_labels.h"
static int check_display;
static input_template_t inp;
static unsigned char *ram;
void frames(int n){
 while(n--){
    int ok=libatari800_next_frame(&inp);
    if(check_display){
        const unsigned char *screen=libatari800_get_screen_ptr();
        int i=0;
        assert(ok);
        while(i<384*240 && screen[i]==screen[0])++i;
        assert(i<384*240);
    }
 }
}
void steer(int action,int steps){
 int start=ram[INPUT_HEAD],wait=0;
 inp.trig0=(action&16)!=0;inp.joy0=action&15;
 while(((ram[INPUT_HEAD]-start)&255)<steps){frames(1);assert(++wait<300);}
}
/* Read the title as ANTIC displayed it, including fields during a move. */
static int menu_matches(int selection){
 static const char *entries[]={"  PLAY GAME","  HOW TO PLAY","  CHOOSE ROOM","  CREDITS","  YOUR BEST"};
 const unsigned char *screen=libatari800_get_screen_ptr();
 int first=selection==4;
 for(int row=0;row<5;++row){
    const char *text=row?entries[first+row-1]:"          KURCZE BLADE";
    int len=strlen(text);
    for(int col=0;col<32;++col){
        int c=(row && !col && first+row-1==selection)?'>':(col<len?text[col]:' ');
        for(int y=0;y<8;++y){
            int bits=ram[0xe000+8*(c-32)+y];
            for(int bit=0;bit<8;++bit){
                if(screen[(196+8*row+y)*384+64+8*col+bit]!=((bits&(128>>bit))?14:0))return 0;
            }
        }
    }
 }
 return 1;
}
static void check_menu(int count){
 int current=0;
 frames(5);
 assert(menu_matches(current));
 for(int n=0;n<2*count;++n){
    int down=n<count,next=(current+(down?1:count-1))%count;
    inp.joy0=down?2:1;
    for(int t=0;t<10;++t){
        if(t==5)inp.joy0=0;
        frames(1);assert(menu_matches(current)||menu_matches(next));
    }
    assert(menu_matches(next));current=next;
 }
}
/* Compare the static HUD pixels on every TV frame while hazards are moving.
   ANTIC narrow mode puts the 32-column display at (64,204) in this core. */
static void check_hud(void){
 const int stages[]={7,9,18,28};
 for(unsigned k=0;k<sizeof(stages)/sizeof(stages[0]);++k){
    ram[STAGE]=stages[k]-1;ram[WON]=1;ram[AGE]=1;
    frames(120);
    assert(ram[STAGE]==stages[k]);
    unsigned char expected[128];
    for(int i=0;i<128;++i)expected[i]=ram[HUD+i];
    assert(expected[5]==16+(stages[k]+1)/10 && expected[6]==16+(stages[k]+1)%10);
    for(int t=0;t<250;++t){
        frames(1);
        const unsigned char *screen=libatari800_get_screen_ptr();
        for(int y=0;y<32;++y)for(int col=0;col<32;++col){
            if(y<8 && ((col>=19 && col<=20)||(col>=28 && col<=30)))continue;
            if(y>=8 && y<16 && col>=5 && col<=9)continue;
            unsigned glyph=expected[(y/8)*32+col];
            unsigned bits=ram[0xe000+8*glyph+(y&7)];
            for(int bit=0;bit<8;++bit)
                assert(screen[(204+y)*384+64+8*col+bit]==((bits&(128>>bit))?14:0));
        }
    }
 }
 puts("HUD pixels stable across 1000 frames in rooms 8, 10, 19 and 29.");
}
int main(int argc,char **argv){
 if(!libatari800_init(argc-1,argv+1))return 2;
 libatari800_clear_input_array(&inp);ram=libatari800_get_main_memory_ptr();
 frames(210);printf("title %u frame %u\n",ram[SCENE],ram[FRAME]);
 check_menu(4);
 inp.trig0=1;frames(12);inp.trig0=0;frames(getenv("DELAY")?atoi(getenv("DELAY")):60);
 printf("room %u x %u y %u\n",ram[SCENE],ram[X],ram[Y]);assert(ram[SCENE]==1&&ram[X]==20);
 
 check_display=1;
 int route[]={8,8,24,24,24,8,8,8,8,24,24,24,16,21,20,4,0,4,20,20,20,20,4,4,4};
 for(int i=0;i<25;i++){
    inp.trig0=(route[i]&16)!=0;inp.joy0=route[i]&15;
    int start=ram[INPUT_HEAD];int wait=0;
    while(((ram[INPUT_HEAD]-start)&255)<4){frames(1);assert(++wait<200);}

 }
 inp.trig0=0;inp.joy0=0;frames(100);
 printf("normal joystick route: stage %d, deaths %d, x=%d y=%d\n",ram[STAGE],ram[DEATHS],ram[X],ram[Y]);assert(ram[STAGE]==1);

 assert(!ram[DEATHS]);
 check_hud();
 ram[STAGE]=28;ram[AGE]=1;ram[WON]=1;steer(0,45);assert(ram[SCENE]==2);
 steer(16,2);steer(0,2);assert(ram[SCENE]==0);
 check_menu(5);
 steer(2,2);steer(0,2);steer(16,2);steer(0,45);
 for(int n=29;n<34;++n){
   assert(ram[SCENE]==1 && ram[STAGE]==n);
   ram[AGE]=1;ram[WON]=1;steer(0,45);
 }
 assert(ram[SCENE]==0);
 steer(2,2);steer(0,2);steer(16,2);steer(0,2);assert(ram[SCENE]==3);
 steer(4,2);steer(0,2);steer(16,2);steer(0,45);
 assert(ram[SCENE]==1 && ram[STAGE]==28);
 ram[AGE]=1;ram[WON]=1;steer(0,8);assert(ram[SCENE]==3);
 puts("Victory, five tutorial transitions and practice return passed.");
}
