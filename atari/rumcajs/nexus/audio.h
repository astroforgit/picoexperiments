#include "../gen/audio.h"
static u8 fxid = 255, fxnote, fxdelay;
static void sound(u8 id) {
    fxid = id;
    fxnote = fxdelay = 0;
}
static void audio_tick(void) {
    u16 off;
    if (fxid == 255)
        return;
    if (fxdelay) {
        --fxdelay;
        return;
    }
    if (fxnote >= noteend[fxid]) {
        fxid = 255;
        IO(0xd207) = 0;
        return;
    }
    IO(((u16)IO(0x81) << 8) + 0x5f) = 0x88;
    off = 0x9000 + ((u16)fxid << 6) + fxnote * 2;
    IO(0xd206) = IO(off);
    IO(0xd207) = IO(off + 1);
    ++fxnote;
    fxdelay = (speed[fxid] - 1) / 2;
}
