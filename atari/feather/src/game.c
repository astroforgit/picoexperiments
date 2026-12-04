/* Native Feathered Escape. Positions are room-local pixels, velocities use
   sixteenths of a pixel per 30 Hz game tick. */
typedef unsigned char u8;
typedef signed char i8;
typedef unsigned int u16;
typedef struct { u8 x,y,w,h; int px,py; u8 left; u16 first; u8 count; } Room;
typedef struct { u8 kind; int x,y; u8 motion; int rate,param; u8 count; u16 initial; u8 flood,follows; } Actor;
typedef struct { int x,y; } Point;
#include "../build/rooms.h"
extern const i8 sine[];
extern const u8 flags[];
#include "../build/map-index.h"
extern const u8 maps[];
#define REG(a) (*(volatile u8*)(a))
extern u8 back;
extern void present(void),submit_frame(void),frame_ready(void);
extern u8 sx,sy,id,cropx,cropy,sw,sh,stamp,hud[];
extern volatile u8 effect;
extern u8 bgphase;
extern volatile u8 input_head,input_tail,inputs[64];
extern void clone_bg(void);
extern u8 fixed_hit(void);
#ifdef VBXE
#include "../build/views.h"
extern void __fastcall__ load_view(u8 index);
#endif
extern void tile(void),sprite(void),restore(void),copyback(void),begin_draw(void),video_init(void),audio_init(void);
enum {TITLE,PLAY,RESULT,SELECTOR,BEST,CREDITS};
enum {LEFT=4,RIGHT=8,UP=1,DOWN=2,FIRE=16};
enum {SMALL=1,SAW,FEATHER,CANNON,LAVA};
typedef struct {int x,y; u16 phase; u8 part,delay;} Live;
typedef struct {int x,y; u8 d,on,travel; } Shot;
typedef struct {u8 x,y,w,h;} Rect;
#pragma bss-name(push, "EXTRA")
Live live[16];
static u8 roommap[576];

#ifdef VBXE
static u8 broken_x[100],broken_y[100];
#endif

#ifndef VBXE
Rect dirty[2][80];
u8 fallx[32],fally[32];
u8 viewmap[256];
extern void bake_tiles(void);
extern void * __fastcall__ memcpy(void *,const void *,u16);
extern void * __fastcall__ memset(void *,int,u16);

#endif
#pragma bss-name(pop)
u8 fixed_start,fixed_end;
static Shot shots[20];
#ifdef VBXE
static u8 broken_n;
#else
u8 oldcount[2];
extern void __fastcall__ remove_platform(u8 timer);
u8 fullcopy[2];
#endif
u8 imageheight=8;
u8 dirty_n;
#ifndef VBXE
u8 stage;
static u8 scene;
#else
static u8 scene,stage;
#endif
static u8 menu,selected,practice,buttons,prev,press,won,found,feathers;
static u16 deaths,seconds,best,bestdeaths;
static u8 bestfeathers,subsec,age,frame,clocklast,hz;
int x,y;
static int vx,vy,xf,yf;
int camx,camy,worldw,worldh;
static u8 grounded,jumped,leftwall,rightwall,facing,wallhold,ceilrun,lock,refresh;
#ifndef VBXE
#pragma bss-name(push, "EXTRA")
#endif
static u16 falling[32];
static u8 nfall,countdown[32];
#ifndef VBXE
#pragma bss-name(pop)
#endif
u8 *rows[64];
static const Room *room;
static u8 loaded_stage=255,edited,starting;
const Actor *defs;
extern const Actor *actor_cursor;
extern Live *live_cursor;
#pragma zpsym("actor_cursor")
#pragma zpsym("live_cursor")
u8 actor_count;
extern u8 tick_blades(void);
extern void advance_saw(void);
static int clamp(int a,int lo,int hi){return a<lo?lo:a>hi?hi:a;}
static int absval(int a){return a<0?-a:a;}
#ifdef VBXE
static void line(u8 row,const char *s){
    u8 i=0,*p=hud+((u16)row<<5);
#else
static void write_line(u8 *p,const char *s){
    u8 i=0;
#endif
    while(*s && i<32)p[i++]=*s++-32;
    while(i<32)p[i++]=0;
}
#ifndef VBXE
#define line(row,s) write_line(hud+((u16)(row)<<5),s)
#endif
static void digits(u8 pos,u16 n,u8 len){
    while(len--){hud[pos--]=16+n%10;n/=10;}
}
static u8 at(int xx,int yy){
    if(xx<0||yy<0||xx>=worldw||yy>=worldh)return 64;
    return rows[yy>>3][xx>>3];
}
extern u8 __fastcall__ solid(int xx,int yy);
static u8 hit(int ax,int ay,int w,int h){
    return x+2>ax && x-2<ax+w && y>ay && y-6<ay+h;
}
void die(void){
    if(!age){age=17;won=0;++deaths;effect=6;}
}
static void reset_room(void){
    u8 i,j;
    u16 off=0,from;
    room=&rooms[stage]; nfall=0; defs=&actors[room->first];
    actor_count=room->count;worldw=room->w*8;worldh=room->h*8;
    if(loaded_stage!=stage || edited){
    from=mapoffset[stage];
    while(off<room->w*room->h){
        u8 token=maps[from++];
        if(token<128)roommap[off++]=token;
        else{
            u16 distance=((u16)(token&3)<<8)+maps[from++];
            u8 n=3+((token&127)>>2);
            while(n--){roommap[off]=roommap[off-distance];++off;}
        }
    }
    off=0;
    for(i=0;i<room->h;++i){
        rows[i]=roommap+off;
        for(j=0;j<room->w;++j){
            if(roommap[off]==126)roommap[off]=125;
            ++off;
        }
    }
    fixed_start=fixed_index[stage];fixed_end=fixed_index[stage+1];
#ifdef VBXE
    broken_n=0;
#endif
    loaded_stage=stage;edited=0;refresh=1;
    camx=camy=-999;dirty_n=0;
    }
    for(i=0;i<room->count;++i){
        const Actor *a=defs+i;
        live[i].x=a->x;live[i].y=a->y;
        if(a->kind==LAVA){
            live[i].x=a->param/a->count;
            live[i].y=live[i].x*a->motion/100;
        }
        live[i].phase=a->initial;live[i].part=0;
        live[i].delay=a->kind==CANNON?(a->initial+1)/2:0;
    }
    for(i=0;i<20;++i)shots[i].on=0;
    x=clamp(room->px,2,worldw-2);y=clamp(room->py,6,worldh);
    while(y>6 && solid(x,y-1))--y;
    grounded=solid(x,y);jumped=0;leftwall=rightwall=wallhold=ceilrun=lock=0;
    facing=room->left;xf=yf=vx=vy=0;age=won=found=0;
    scene=PLAY;
}
static void move_player(void){
    int dir=(buttons&RIGHT?1:0)-(buttons&LEFT?1:0),step,n,dx;
    u8 contact;
    leftwall=solid(x-3,y-3);rightwall=solid(x+2,y-3);
    if(dir)facing=dir<0;
    if(lock)--lock;
    else if(dir)vx=clamp(vx+dir*6,-27,27);
    else vx=vx>0?clamp(vx-8,0,100):clamp(vx+8,-100,0);
    if(grounded && dir){
        u8 slope=at(x,y);
        if((slope==68&&dir>0)||(slope==67&&dir<0))
            vx=clamp(vx+dir*6,-52,52);
    }
    if(press&FIRE && (!jumped||leftwall||rightwall||ceilrun)){
        if(ceilrun){ceilrun=0;vy=14;}else{
            vy=-48;
            if(!grounded && (leftwall||rightwall)){vx=leftwall?57:-57;lock=6;facing=vx<0;}
        }
        wallhold=0;jumped=1;grounded=0;effect=4;
    }
    if((prev&FIRE)&&!(buttons&FIRE)&&vy<-12)vy=-12;
    if(ceilrun){
        if(!(buttons&UP)||!solid(x,y-7)){ceilrun=0;vy=10;}
        else{--ceilrun;vy=0;vx=facing?-36:36;}
    }else{
        contact=(leftwall&&dir<0)||(rightwall&&dir>0);
        if(contact && (buttons&UP) && vy<=0 && !grounded && !wallhold){wallhold=12;effect=7;}
        if(wallhold && contact && (buttons&UP)){vy=-26;--wallhold;}
        else{wallhold=0;vy=clamp(vy+(vy>5?4:2),-48,contact&&!(buttons&DOWN)?5:43);}
    }
    xf+=vx;dx=xf/16;xf-=dx*16;step=dx<0?-1:1;
    for(n=absval(dx);n;--n){
        int nx=x+step,edge=nx+(step>0?1:-2);
        if(solid(edge,y-4)||solid(edge,y-2)){
            if(grounded&&!solid(edge,y-3)&&!solid(edge,y-7)){--y;}
            else{vx=xf=0;break;}
        }
        x=nx;
        if(grounded && solid(x,y-1) && !solid(x,y-7))--y;
        else if(grounded&&!solid(x,y)&&solid(x,y+1))++y;
    }
    yf+=vy;dx=yf/16;yf-=dx*16;step=dx<0?-1:1;
    for(n=absval(dx);n;--n){
        int probe=step>0?y:y-7;
        if(solid(x,probe)||solid(x-1,probe)||solid(x+1,probe)){
            if(step<0&&(buttons&UP)&&!ceilrun){ceilrun=10;effect=8;}
            vy=yf=0;break;
        }
        y+=step;
    }
    contact=solid(x,y)||solid(x-1,y)||solid(x+1,y);
    if(contact && vy>=0){if(!grounded)effect=5;grounded=1;jumped=0;vy=yf=0;}else grounded=0;
}
extern u8 near_object(void);
static void terrain_contact(void){
    int tx,ty,ax,ay,maxx,maxy;u8 t;
    if(!near_object())return;
    maxx=clamp((x+2)>>3,0,room->w-1);maxy=clamp(y>>3,0,room->h-1);
    for(ty=clamp((y-7)>>3,0,room->h-1);ty<=maxy;++ty)
      for(tx=clamp((x-3)>>3,0,room->w-1);tx<=maxx;++tx){
        t=rows[ty][tx];ax=tx*8;ay=ty*8;
        if(t==109 && hit(ax+3,ay+4,2,3) && !age){won=1;age=14;effect=3;}
        if(t==125 && nfall<32){
            u16 off=rows[ty]+tx-roommap;u8 i;
            for(i=0;i<nfall && falling[i]!=off;++i){}
            if(i==nfall){
#ifndef VBXE
                fallx[i]=tx;fally[i]=ty;
#endif
                falling[nfall]=off;countdown[nfall++]=25;
            }
        }
        if((t==72&&hit(ax,ay+5,7,3))||(t==88&&hit(ax,ay,7,3))||
           (t==104&&hit(ax+5,ay+1,3,7))||(t==120&&hit(ax,ay+1,3,7)))die();
      }
}
static void shoot(int ax,int ay,u8 d){
    u8 j;for(j=0;j<20;++j)if(!shots[j].on){
        shots[j].travel=0;shots[j].on=1;shots[j].x=ax;shots[j].y=ay;shots[j].d=d;return;
    }
}
static void lava(const Actor *a,Live *b,u8 draw);
static void actors_tick(void){
    u8 i;
    if(fixed_hit())die();
    for(i=tick_blades();i;--i,++actor_cursor,++live_cursor){
        if(actor_cursor->kind==FEATHER){
            live_cursor->y=actor_cursor->y+(sine[(u8)(frame*9)]>>6);
            if(!found && (u16)(x-live_cursor->x)<9 && (u16)(y-live_cursor->y)<13 && hit(live_cursor->x+1,live_cursor->y+1,6,6)){found=1;effect=11;}
        }else if(actor_cursor->kind==CANNON){
            if(live_cursor->delay)--live_cursor->delay;else{shoot(actor_cursor->x,actor_cursor->y,actor_cursor->param);live_cursor->delay=(actor_cursor->count-1)/2;}
        }else if(actor_cursor->kind==LAVA){
            live_cursor->phase=(live_cursor->phase+actor_cursor->rate)&4095;
            if((u16)(x-actor_cursor->x)<9)lava(actor_cursor,live_cursor,0);
        }
    }
    for(i=0;i<20;++i)if(shots[i].on){
        Shot *s=shots+i;
        if(s->d==0)s->y-=2;else if(s->d==2)s->y+=2;
        else if(s->d==1)s->x+=2;else s->x-=2;
        if(s->travel<12)s->travel+=2;
        if(s->travel>=12 && solid(s->x+4,s->y+4))s->on=0;
        else if((u16)(x-s->x)<9 && (u16)(y-s->y)<13 && hit(s->x+1,s->y+1,5,5))die();
    }
}
static u8 reflected(u8 t,u8 flip){
    if(!flip)return t;
    if(t==10)t=9;else if(t==16)t=10;else if(t==24)t=11;
    else if(t==22)t=12;else if(t==23)t=13;
    return 128+t*3+flip-1;
}
int picx,picy;
extern void paint8(void);
#ifndef VBXE
extern void big_stock(void);
#endif
#define image(t,xx,yy) do {picx=(xx);picy=(yy);id=(t);paint8();} while(0)
#ifdef VBXE
/* Larger FX source images let one blit draw a clipped blade or hazard column. */
static void blit_area(u8 pose,int xx,int yy,u8 w,int h){
    int dx=xx-camx,dy=yy-camy;
    int right=dx+w,bottom=dy+h;
    if(right<=0||bottom<=0||dx>=128||dy>=128)return;
    sx=dx<0?0:dx;sy=dy<0?0:dy;
    cropx=sx-dx;cropy=sy-dy;
    if(pose<254)cropy&=7;
    sw=(right>128?128:right)-sx;
    sh=(bottom>128?128:bottom)-sy;
    id=pose;sprite();
}
#endif
static void saw_pic(u8 k,int ax,int ay,u8 phase){
    u8 t=22+phase;
    if(ax+8<=camx||ax-8>=camx+128||ay+8<=camy||ay-8>=camy+128)return;
    if(k==SMALL){image(t-2,ax-4,ay-4);return;}
#ifdef VBXE
    blit_area(254+phase,ax-8,ay-8,16,16);
#else
    if(ax-camx>=8 && ax-camx<=120){
        int top=ay-8-camy;
        sx=ax-8-camx;sy=top<0?0:top;cropy=sy-top;sw=16;sh=16-cropy;
        if(sy+sh>128)sh=128-sy;
        id=phase;big_stock();return;
    }
    image(t,ax-8,ay-8);image(164+phase*3,ax,ay-8);
    image(165+phase*3,ax-8,ay);image(166+phase*3,ax,ay);
#endif
}
static void backdrop(void){
    u8 i;
    int ty;
#ifdef VBXE
    int tx;
#endif
#ifdef VBXE
    i=view_first[stage];
    while(view_x[i]!=camx||view_y[i]!=camy)++i;
    load_view(i);
    cropx=cropy=0;sw=sh=8;id=126;
    for(i=0;i<broken_n;++i){
        tx=8*(int)broken_x[i]-camx;ty=8*(int)broken_y[i]-camy;
        if(tx>=0 && tx<128 && ty>=0 && ty<128){
            sx=tx;sy=ty;bgphase=0;tile();bgphase=64;tile();
        }
    }
#else
    {
        int left=camx>>3,top=camy>>3;
        u8 margin=left<0?-left:0,source=left<0?0:left;
        u8 width=room->w-source;
        if(width>16-margin)width=16-margin;
        memset(viewmap,0,256);
        for(i=0;i<16;++i){
            ty=top+i;
            if(ty>=0 && ty<room->h)
                memcpy(viewmap+((u16)i<<4)+margin,rows[ty]+source,width);
        }
    }
    stamp=1;bake_tiles();
    for(bgphase=0;bgphase<=64;bgphase+=64){
    for(i=fixed_start;i<fixed_end;++i){
        int cx=((u16)lefthi[i]<<8)+leftlo[i]+8;
        int cy=((u16)tophi[i]<<8)+toplo[i]+6;
        saw_pic(radius_offset[i]?SMALL:SAW,cx,cy,bgphase!=0);
    }
    for(i=0;i<room->count;++i){
        const Actor *a=defs+i;
        if(a->kind==CANNON)image(17,a->x,a->y);
    }
    }
#endif
    bgphase=0;
    stamp=0;dirty_n=0;copyback();
}
static int camera(int player,int size){
    if(size<128)return -(((128-size)/16)*8);
    return clamp((player-64+16)&~31,0,size-128);
}
static void lava(const Actor *a,Live *b,u8 draw){
    u8 j;int spacing,len,offset,top,end;
    if(draw){if(a->x+8<=camx||a->x>=camx+128||a->y+5>=camy+128||a->y+5+a->param<=camy)return;}
    else if(y<=a->y+5||y-6>=a->y+5+a->param||x+2<=a->x+1||x-2>=a->x+7)return;
    spacing=b->x;len=b->y;
    offset=(int)(((long)b->phase*spacing)>>12);
    top=a->y+5;end=top+a->param;
    for(j=0;j<=a->count;++j){
        int py=top+offset+((int)j-1)*spacing,stop=clamp(py+len,top,end);
        py=clamp(py,top,end);
        if(stop<=py)continue;
        if(!draw){if(hit(a->x+1,py,6,stop-py))die();}
        else{
#ifdef VBXE
            blit_area(252,a->x,py,8,stop-py);
#else
            int lo=clamp(py,camy-7,camy+128),hi=clamp(stop,camy-7,camy+128);
            for(;lo<hi;lo+=8){imageheight=clamp(hi-lo,1,8);image(90,a->x,lo);}
            imageheight=8;
#endif
        }
    }
}
static void draw_room(void){
    u8 i,t,flip;
    int nx=camera(x,worldw),ny=camera(y,worldh);
    frame_ready();
    if(nx!=camx||ny!=camy||refresh){
        camx=nx;camy=ny;backdrop();refresh=0;
#ifndef VBXE
        oldcount[0]=oldcount[1]=0;fullcopy[back]=0;fullcopy[back^1]=1;
#endif
    }else{
#ifdef VBXE
        begin_draw();
#else
        dirty_n=oldcount[back];
        if(fullcopy[back]){copyback();dirty_n=0;fullcopy[back]=0;}
        while(dirty_n){Rect *r=&dirty[back][--dirty_n];sx=r->x;sy=r->y;sw=r->w;sh=r->h;restore();}
#endif
    }
    for(i=0,actor_cursor=defs,live_cursor=live;i<actor_count;++i,++actor_cursor,++live_cursor){
        if(actor_cursor->kind<=SAW && actor_cursor->motion){
            saw_pic(actor_cursor->kind,live_cursor->x,live_cursor->y,(frame>>1)&1);
            if(actor_cursor->flood){
#ifdef VBXE
                if(live_cursor->y+8<camy+128)blit_area(253,live_cursor->x-4,live_cursor->y+8,8,camy+120-live_cursor->y);
#else
                int py;for(py=live_cursor->y+8;py<camy+128;py+=8)if(py>=camy-7)image(85,live_cursor->x-4,py);
#endif
            }
        }else if(actor_cursor->kind==FEATHER&&!found)image(122,live_cursor->x,live_cursor->y);
        else if(actor_cursor->kind==LAVA)lava(actor_cursor,live_cursor,1);
    }
    for(i=0;i<20;++i)if(shots[i].on)image(17+((frame>>1)%3),shots[i].x,shots[i].y);
    t=grounded?(vx?(frame>>2)%3:0):ceilrun?16:wallhold?4+((frame>>1)&3):
        (leftwall||rightwall)?3:vy<0?8:absval(vx)>5?10:24;
    flip=facing+(ceilrun?2:0);
    if(!age||((age&2)!=0))image(reflected(t,flip),x-4,y-8);
#ifndef VBXE
    oldcount[back]=dirty_n;
#endif
    submit_frame();
}
static char rank(u16 time,u8 items,u16 lost){
    if(items==29 && time<=300)return time<=240&&!lost?'+':'A';
    return time<=900?'B':time<=1200?'C':time<=1800?'D':'F';
}
#ifndef VBXE
static void update_counters(void){
    if(stage>=29)return;
    digits(20,feathers+found,2);digits(30,deaths,3);
    digits(38,seconds/60,2);digits(41,seconds%60,2);
}
#else
#define update_counters stats
#endif
static void stats(void){
    line(0,stage>=29?"TUTORIAL 00":"ROOM 00   FEATHERS 00  LOST 000");
    if(stage>=29){
        digits(10,stage-28,2);
        switch(stage){
        case 29:line(1,"MOVE WITH STICK. FIRE TO JUMP.");line(2,"WALK OFF, THEN JUMP IN MIDAIR.");break;
        case 30:line(1,"FIRE AT A WALL TO KICK AWAY.");line(2,"RELEASE FIRE FOR A SHORT JUMP.");break;
        case 31:line(1,"HOLD UP AND INTO A WALL TO RUN.");line(2,"KEEP UP HELD TO RUN ON CEILINGS.");break;
        case 32:line(1,"HOLD DOWN TO DROP FROM A WALL.");line(2,"");break;
        default:line(1,"JUMP INTO THE WALL AND HOLD UP.");line(2,"CROSS THE CEILING TO THE EXIT.");break;
        }
    }else{digits(6,stage+1,2);
#ifdef VBXE
        digits(20,feathers+found,2);digits(30,deaths,3);
        line(1,"TIME 00:00     FIND THE EXIT");digits(38,seconds/60,2);digits(41,seconds%60,2);
#else
        line(1,"TIME 00:00     FIND THE EXIT");update_counters();
#endif
        line(2,"");}
    line(3,"");
}
extern void title_rows(void),game_rows(void);
#ifndef VBXE
static const char *const entries[]={"  PLAY GAME","  HOW TO PLAY","  CHOOSE ROOM","  CREDITS","  YOUR BEST"};
#define GAME_TITLE "          KURCZE BLADE"
extern u8 title_text[];
extern void __fastcall__ select_title_row(u8 choice);
static void init_title_text(void){
    u8 i;
    write_line(title_text,GAME_TITLE);
    for(i=0;i<5;++i)write_line(title_text+32+((u16)i<<5),entries[i]);
}
#endif
static void menuscreen(void){
#ifdef VBXE
    game_rows();
    if(scene==TITLE){
        static const char *const entries[]={"  PLAY GAME","  HOW TO PLAY","  CHOOSE ROOM","  CREDITS","  YOUR BEST"};
        u8 first=menu>3?1:0,row;
        line(0,"          KURCZE BLADE");
        for(row=0;row<4;++row)line(row+1,entries[first+row]);
        hud[(menu-first+1)*32]='>'-32;title_rows();
    }else
#else
    if(scene==TITLE){select_title_row(menu);return;}
    game_rows();
#endif
    if(scene==CREDITS){
        line(0,"            CREDITS");
        line(1,"FEATHERED ESCAPE (PICO-8) CLONE");
        line(2,"ATARI VERSION BY ASTROFOR");
        line(3,"FIRE TO RETURN TO THE TITLE");
    }else if(scene==SELECTOR){
        line(0,"         CHOOSE A ROOM");line(1,"        <  ROOM 00  >");digits(17,selected+1,2);
        line(2,"LEFT / RIGHT TO CHOOSE");line(3,"FIRE TO PLAY. UP TO GO BACK.");
    }else{
        u16 tm=scene==BEST?best:seconds,loss=scene==BEST?bestdeaths:deaths;
        u8 items=scene==BEST?bestfeathers:feathers;
        char r=rank(tm,items,loss);
        line(0,scene==BEST?"           YOUR BEST":"            ESCAPED!");
        line(1,"TIME 00:00   FEATHERS 00 OF 29");
        digits(38,tm/60,2);digits(41,tm%60,2);digits(55,items,2);
        line(2,"DEATHS 0000  RANK");
        digits(74,loss,4);hud[82]=(r=='+'?'A':r)-32;
        if(r=='+')hud[83]='+'-32;
        line(3,"FIRE TO RETURN TO THE TITLE");
    }
}
static void title_art(void){
    u8 i,j,t;frame_ready();camx=camy=0;stamp=1;dirty_n=0;
    for(i=0;i<16;++i)for(j=0;j<16;++j){
        t=0;if(j==0)t=94;else if(j==15)t=92;if(i==15)t=0;
        if(i>=8&&i<12&&j>=5&&j<10)t=11+j-5+(i-8)*16;
        if(i==13&&j>=6&&j<=8)t=j==6?92:j==7?111:94;
        sx=j*8;sy=i*8;cropx=cropy=0;sw=sh=8;id=t;tile();
    }
    image(0,58,112);clone_bg();
    for(bgphase=0;bgphase<=64;bgphase+=64){
        saw_pic(SAW,36,6,bgphase!=0);saw_pic(SAW,64,3,bgphase!=0);saw_pic(SAW,91,6,bgphase!=0);
    }
    stamp=bgphase=0;copyback();present();copyback();present();menuscreen();
}
static void newrun(u8 level,u8 single){
    game_rows();starting=1;loaded_stage=255;stage=level;practice=single;seconds=deaths=feathers=subsec=0;
    reset_room();stats();
}
static void finish_room(void){
    if(!won){reset_room();update_counters();return;}
    feathers+=found;
    if(practice){scene=SELECTOR;title_art();return;}
    if(++stage==29){
        scene=RESULT;
        if(!best||seconds<best){best=seconds;bestdeaths=deaths;bestfeathers=feathers;}
        title_art();return;
    }
    if(stage==34){scene=TITLE;title_art();return;}
    reset_room();stats();
}
static void play_tick(void){
    u8 i;
    
    if(age){if(!--age){finish_room();return;}}
    else{
        move_player();terrain_contact();actors_tick();
        for(i=nfall;i;){
            --i;
            if(!--countdown[i]){
                #ifdef VBXE
                broken_x[broken_n]=falling[i]%room->w;
                broken_y[broken_n++]=falling[i]/room->w;
#else
                if(!refresh)remove_platform(i);
#endif
                edited=1;roommap[falling[i]]=126;effect=12;
#ifdef VBXE
                refresh=1;
#endif
                --nfall;falling[i]=falling[nfall];countdown[i]=countdown[nfall];
#ifndef VBXE
                fallx[i]=fallx[nfall];fally[i]=fally[nfall];
#endif
            }
        }

    }
}
static void update(void){
    if(scene==PLAY){play_tick();return;}
    if(scene==RESULT||scene==BEST||scene==CREDITS){if(press&FIRE){scene=TITLE;menuscreen();}return;}
    if(scene==SELECTOR){
        if(press&LEFT)selected=selected?selected-1:28;
        if(press&RIGHT)selected=selected==28?0:selected+1;
        if(press&UP)scene=TITLE;
        if(press&FIRE){newrun(selected,1);return;}
    }else{
        if(press&UP)menu=menu?menu-1:(best?4:3);
        if(press&DOWN)menu=menu==(best?4:3)?0:menu+1;
        if(press&FIRE){
            effect=1;
            if(menu==4)scene=BEST;
            else if(menu==3)scene=CREDITS;
            else if(menu==2)scene=SELECTOR;
            else{newrun(menu?29:0,0);return;}
        }
    }
    if(press)menuscreen();
}
void game(void){
    video_init();audio_init();hz=(REG(0xd014)&14)?60:50;
    #ifndef VBXE
    init_title_text();
    #endif
    scene=TITLE;title_art();clocklast=REG(20);
    input_tail=input_head;
    for(;;){
        u8 count=input_head-input_tail;
        u8 now,elapsed;
        if(!count)continue;
        now=REG(20);elapsed=now-clocklast;clocklast=now;
        if(scene==PLAY){
            u16 sum=subsec+elapsed;
            if(sum>=hz){seconds+=sum/hz;update_counters();}
            subsec=sum%hz;
        }
        while(count-- && input_tail!=input_head){
            prev=buttons;buttons=inputs[input_tail&63];++input_tail;
            press=buttons&~prev;++frame;
            update();
            if(scene==PLAY && starting)break;
        }
        if(scene==PLAY){
            draw_room();
            if(starting){starting=0;input_tail=input_head;clocklast=REG(20);}
        }else if((frame&3)==0)present();
    }
}
