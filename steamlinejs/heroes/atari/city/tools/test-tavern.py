"""Exercise the actual Barracks popup, tavern pages and return path on both mappings."""
import importlib.util
import sys
from pathlib import Path

spec = importlib.util.spec_from_file_location('r', Path(__file__).with_name('test-runtime.py'))
r = importlib.util.module_from_spec(spec)
spec.loader.exec_module(r)


def capture(m, name):
    if '--screens' not in sys.argv or m.mem.page != 0xd600:
        return
    from PIL import Image
    out = Path(sys.argv[sys.argv.index('--screens')+1])
    out.mkdir(parents=True, exist_ok=True)
    start = m.get('front_bank')*65536
    image = Image.frombytes('P', (320,200), bytes(m.mem.vram[start:start+64000]))
    image.putpalette(m.mem.palette)
    image.resize((960,600), Image.Resampling.NEAREST).save(out/(name+'.png'))


def campaign(m):
    return (m.get('gold',2), m.array('army_units'), m.array('building_levels'),
            m.get('battle.encounter_seed'), m.get('region_wins',4), m.get('gallery.wins'))


for page in (0xd600,0xd700):
    m = r.Machine(page)
    before = campaign(m)
    m.fire()
    m.release()
    assert m.get('popup_open') and m.get('selected_plot') == 0
    for direction, expected in [(0,3),(1,0),(1,1),(1,2)]:
        m.cpu.a = direction
        m.call('navigate')
        assert m.get('popup_choice') == expected
    m.call('draw_city')
    capture(m, 'barracks')
    m.cpu.sp = 255
    m.cpu.stPushWord(0x5ff)
    m.cpu.pc = r.LABELS['poll_input']
    press = r.LABELS['tavern.open.press']
    release = r.LABELS['tavern.open.release']
    m.mem.ram[0xd010] = 0
    m.run_until(release)
    m.mem.ram[0xd010] = 1
    m.run_until(press)
    frames = set()
    count = r.LABELS['tavern.count']
    assert count == 6
    for i in range(count):
        address = m.mem.ram[r.LABELS['tavern.stories_lo']+i] + 256*m.mem.ram[r.LABELS['tavern.stories_hi']+i]
        lines = bytes(m.mem.ram[address:0x9000]).split(b'\0\0',1)[0].split(b'\0')
        assert len(lines) <= 8 and all(0 < len(line) <= 36 for line in lines)
        assert all(set(line) <= set(b'ABCDEFGHIJKLMNOPQRSTUVWXYZ .,?!-:') for line in lines)
        assert m.get('tavern.index') == i
        capture(m, 'rumor-'+str(i+1))
        start = m.get('front_bank')*65536
        frames.add(bytes(m.mem.vram[start:start+64000]))
        m.mem.ram[0xd010] = 0
        m.run_until(release)
        m.mem.ram[0xd010] = 1
        m.run_until(press)
    assert len(frames) == 6 and m.get('tavern.index') == 0
    m.mem.ram[0xd300] = 254
    m.run_until(release)
    m.mem.ram[0xd300] = 255
    m.run_until(press)
    assert m.get('tavern.index') == 5
    if page == 0xd600:
        m.mem.ram[0xd300] = 253
    else:
        m.mem.ram[0x2fc] = 28
    m.run_until(r.LABELS['tavern.open.finish'])
    m.mem.ram[0xd300] = 255
    m.run_until(0x600)
    assert campaign(m) == before and m.get('popup_choice') == 2
    m.release()
    m.key(0x3e)
    m.fire()
    m.release()
    assert not m.get('popup_open')
    m.put('selected_plot',1)
    m.call('confirm_action')
    m.cpu.a = 0
    m.call('navigate')
    assert m.get('popup_choice') == 2
    m.call('confirm_action')
    assert not m.get('popup_open')
    print(f'PASS ${page:04X}: six rumors, wrap both ways, exit, campaign unchanged, other building unchanged.')
