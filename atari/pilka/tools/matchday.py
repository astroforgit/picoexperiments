"""Generate the overlay list in the unused part of the season page."""
def build(gen, bcb):
    # The first blocks paint the ribbon. The final blocks run only at stoppages.
    blocks=[]
    def fill(x,y,w,h,colour):
        blocks.append(bcb(0,0,0,y*320+x,320,1,w,h,0,colour,ctrl=8))
    def text(x,y,n):
        for i in range(n):
            blocks.append(bcb(0,8,1,y*320+x+i*8,320,1,8,8,ctrl=8))
    fill(7,4,304,16,0xc0)
    fill(7,19,304,1,0xc4)
    fill(96,4,48,15,0xc2)
    fill(7,4,4,15,0xc4)
    fill(246,6,1,11,0xc4)
    text(18,9,9)
    text(100,9,5)
    text(152,9,9)
    text(259,9,5)
    last=len(blocks)-1
    fill(103,20,114,14,0xc2)
    fill(103,34,114,1,0xc4)
    text(112,25,12)
    assert len(blocks)*21<=1024
    code=['hud_last = $%04x'%(0x7200+21*last+20),'hud_target']
    code+=['        sta $%04x'%(0x7208+21*i) for i in range(len(blocks))]
    code+=['        rts']
    (gen/'hud-target.asm').write_text('\n'.join(code)+'\n')
    ribbon=b''.join(blocks)[:-1]+bytes([0])
    # A fixture card template lives beyond the 320x200 pixels of buffer 0.
    # The menu cells are idle during matches and hold the writable copy.
    blocks=[]
    fill(46,70,232,62,0xc3)
    fill(44,68,232,62,0xc4)
    fill(45,69,230,60,0xc0)
    fill(45,69,230,21,0xc2)
    for i in range(9):
        blocks.append(bcb(0,8,1,74*320+89+i*16,320,1,8,8,zoom=0x11,ctrl=8))
    text(55,98,9)
    text(140,98,5)
    text(196,98,9)
    text(96,116,2)
    text(132,116,7)
    text(208,116,2)
    card=b''.join(blocks)[:-1]+bytes([0])
    assert len(card)==47*21 and len(card)<=1008
    # Copy the card in a separate blit after the scoreboard.
    assert len(ribbon)+21<=1024
    return ribbon+bcb(0xfc00,256,1,0x7b800,256,1,256,4),card


def facts_page(code, bcb):
    """Use only the 1536-byte tail of the second display buffer."""
    page = bytearray(4096)
    assert len(code) <= 0x300
    page[0xa00:0xa00+len(code)] = code
    rectangles = [
        (46,35,232,128,0xc3), (44,33,232,128,0xc4),
        (45,34,230,126,0xc0), (45,34,230,16,0xc2),
        (45,144,230,16,0xc2), (45,49,230,1,0xc4),
        (45,144,230,1,0xc4), (91,51,1,92,0xc3), (229,51,1,92,0xc3),
    ]
    for i,(x,y,w,h,colour) in enumerate(rectangles):
        pos = 0xd00+21*i
        page[pos:pos+21] = bcb(0,0,0,y*320+x,320,1,w,h,0,colour,ctrl=8 if i<8 else 0)
    for i in range(22):
        pos = 0xe00+21*i
        page[pos:pos+21] = bcb(0,8,1,0,320,1,8,8,ctrl=8 if i<21 else 0)
    return page
