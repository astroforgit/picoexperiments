"""Execute the shipped AtariMax ROM in the native game's py65/VBXE model."""
import importlib.util
from pathlib import Path
import struct

spec = importlib.util.spec_from_file_location('runtime', Path(__file__).with_name('test-runtime.py'))
r = importlib.util.module_from_spec(spec)
spec.loader.exec_module(r)
image = (r.ROOT.parent/'prince-and-the-nymph.car').read_bytes()
rom = image[16:]
assert len(rom) == 1048576 and rom[:8192] == rom[-8192:]
assert image[:16] == struct.pack('>4sIII', b'CART', 42, sum(rom), 0)


class Memory(r.Memory):
    cart = 127

    def __getitem__(self, a):
        if self.cart < 128 and 0xa000 <= a < 0xc000:
            return rom[self.cart*8192+a-0xa000]
        return super().__getitem__(a)

    def __setitem__(self, a, v):
        if 0xd500 <= a <= 0xd5ff:
            self.cart = a & 255
        else:
            assert self.cart >= 128 or not 0xa000 <= a < 0xc000
            super().__setitem__(a, v)


m = r.Machine.__new__(r.Machine)
m.mem = Memory(0xd700)
m.mem.story_disk = None
m.cpu = r.MPU(memory=m.mem)
m.cpu.pc = m.mem[0xbffa] + 256*m.mem[0xbffb]
m.run_until(r.LABELS['story_intro'], 40000000)
print('Reached intro')
for i in range(3):
    m.run_until(r.LABELS['story_intro.wait_action.press'])
    m.mem.ram[0xd010] = 0
    m.run_until(r.LABELS['story_intro.wait_action.finish'])
    m.mem.ram[0xd010] = 1
m.run_until(r.LABELS['main_loop'], 80000000)
assert m.mem.cart >= 128 and m.get('savegame.boot_disk') == 1
assert m.mem.vram == r.Machine().mem.vram
print('Reached city with exact XEX video memory')
m.call('savegame.load')
assert not m.cpu.p & 1
m.put('gold', 1234, 2)
m.call('savegame.save')
assert m.cpu.p & 1
m.call('new_city')
for i in range(12):
    bank = m.get('back_bank')
    m.put('render_bank', bank)
    m.cpu.a = i
    m.call('story.load')
    assert m.cpu.p & 1 and m.mem.cart >= 128
    assert m.mem.vram[bank*65536:bank*65536+64000] == (r.ROOT/f'generated/story-{i+1}.bin').read_bytes()
    print('Verified picture', i+1)
m.call('savegame.load')
assert m.cpu.p & 1 and m.get('gold', 2) == 1234
assert not m.mem.story_reads and not m.mem.story_writes
print('PASS: standalone boot, all pictures and RAM save/load')
