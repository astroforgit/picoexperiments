"""Check the stock maps, cached artwork and game state against the cartridge/VBXE."""
import random
from pathlib import Path

import numpy as np
from emu import Atari, load_labels
from make_font import FONT

ROOT = Path(__file__).resolve().parents[1]
COLORS = np.array([0,1,1,1,2,1,3,3,2,2,3,2,1,1,2,3], dtype=np.uint8)


class Machine:
    def __init__(self, stock):
        name = 'celeste-standard' if stock else 'celeste'
        self.stock = stock
        self.labels = load_labels(ROOT / (name + '.lab'))
        self.atari = Atari(ROOT / (name + '.xex'))
        self.atari.boot()
        self.ram = self.atari.mem.ram
        if stock:
            self.call('STOCK_UNPACK')
        self.ram[0xa000:0xad00] = bytes(0xd00)
        self.call('STOCK_SETUP' if stock else 'VBXE_SETUP')
        rng = self.labels['RNG']
        self.ram[rng:rng+2] = bytes([5,12])
        self.call('INIT_EFFECTS')
        self.ram[self.labels['MAX_DJUMP']] = 1

    def call(self, routine):
        self.atari.call(self.labels[routine])

    def load_room(self, room):
        self.atari.cpu.a = room % 8
        self.atari.cpu.y = room // 8
        self.call('LOAD_ROOM')

    def tick(self, buttons, skip_video):
        start = self.labels['BTN_L']
        self.ram[start:start+6] = bytes(buttons)
        self.call('GAME_UPDATE')
        if not self.ram[self.labels['FREEZE']]:
            if self.stock:
                self.ram[self.labels['ST_SKIP']] = int(skip_video)
            self.call('GAME_DRAW')
            if self.stock:
                self.ram[self.labels['ST_SKIP']] = 0
            if not (self.stock and skip_video):
                self.ram[self.labels['BACK_BANK']] ^= 1

    def state(self):
        # All object slots, fruit flags and game globals up to the video state.
        l = self.labels
        return (bytes(self.ram[l['O_TYPE']:l['O_END']]),
                bytes(self.ram[l['GOT_FRUIT']:l['GOT_FRUIT']+32]),
                bytes(self.ram[l['G']:l['G']+54]))


def verify_art(stock):
    world = np.frombuffer((ROOT/'data/map.bin').read_bytes(),dtype='u1').reshape(64,128)
    packed = np.frombuffer((ROOT/'data/gfx.bin').read_bytes(),dtype='u1').reshape(128,64)
    sheet = ((packed[:,:,None] >> np.array([0,4])) & 15).reshape(128,128)
    flags = (ROOT/'pico/cart.bin').read_bytes()[0x3000:0x3100]
    for room in range(32):
        stock.load_room(room)
        top, left = (room//8)*16, (room%8)*16
        tiles = world[top:top+16,left:left+16]
        assert bytes(stock.ram[0xa600:0xa700]) == tiles.tobytes(), room
        expected = np.zeros((128,128), dtype='u1')
        for layer in (4,2):
            for (y,x), tile in np.ndenumerate(tiles):
                if not tile or not flags[tile] & layer:
                    continue
                ty,tx = (tile//16)*8,(tile%16)*8
                art = sheet[ty:ty+8,tx:tx+8]
                if layer == 4:
                    art = np.where(np.indices((8,8)).sum(axis=0)%2==0,art,0)
                dx = x*8 - (4 if room==31 and layer==2 else 0)
                part = art[:,max(-dx,0):]
                target = expected[8*y:8*y+8,max(0,dx):dx+8]
                target[part!=0] = COLORS[part[part!=0]]
        if room == 31:
            credits = [(58,80,'x+c'),(42,96,'matt thorson'),(46,102,'noel berry'),
                       (8,116,'atari version: astrofor')]
            for x,y,string in credits:
                for i,char in enumerate(string):
                    for yy,row in enumerate(FONT[char].split(',')):
                        for xx,bit in enumerate(row):
                            if bit == '#':
                                expected[y+yy,x+i*4+xx] = 3
        packed = np.frombuffer(stock.ram,dtype='u1',count=4096,offset=0xb000)
        actual = ((packed[:,None]>>np.array([6,4,2,0]))&3).reshape(128,128)
        assert np.array_equal(expected, actual), ('room background', room)
    print('Matched all 32 room maps and backgrounds.', flush=True)


if __name__ == '__main__':
    verify_art(Machine(stock=True))
    stock = Machine(stock=True)
    vbxe = Machine(stock=False)
    rng = random.Random(44)
    for room in range(32):
        stock.load_room(room)
        vbxe.load_room(room)
        for tick in range(100):
            if tick % 6 == 0:
                buttons = [rng.random()<p for p in (.27,.41,.25,.12,.43,.38)]
            stock.tick(buttons, skip_video=tick%3==1)
            vbxe.tick(buttons, skip_video=False)
            assert stock.state()==vbxe.state(), ('game state', room, tick)
        print(f'Room {room}: 100 matching ticks.', flush=True)
