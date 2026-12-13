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
    frames = []
    count = r.LABELS['tavern.count']
    assert count == 6
    for visit in range(count+1):
        i = visit % count
        m.cpu.sp = 255
        m.cpu.stPushWord(0x5ff)
        m.cpu.pc = r.LABELS['poll_input']
        m.mem.ram[0xd010] = 0
        m.run_until(r.LABELS['gallery.wait_button.release'])
        # Holding the entry press must keep this same rumor on screen.
        m.cpu.step()
        m.run_until(r.LABELS['gallery.wait_button.release'])
        m.mem.ram[0xd010] = 1
        m.run_until(r.LABELS['gallery.wait_button.press'])
        m.mem.ram[0xd300] = 254
        m.cpu.step()
        m.run_until(r.LABELS['gallery.wait_button.press'])
        m.mem.ram[0xd300] = 255
        address = m.mem.ram[r.LABELS['tavern.stories_lo']+i] + 256*m.mem.ram[r.LABELS['tavern.stories_hi']+i]
        lines = bytes(m.mem.ram[address:0x9000]).split(b'\0\0',1)[0].split(b'\0')
        assert len(lines) <= 8 and all(0 < len(line) <= 36 for line in lines)
        assert all(set(line) <= set(b'ABCDEFGHIJKLMNOPQRSTUVWXYZ .,?!-:') for line in lines)
        assert m.get('tavern.index') == i
        capture(m, 'rumor-'+str(i+1))
        start = m.get('front_bank')*65536
        frames.append(bytes(m.mem.vram[start:start+64000]))
        if visit % 2:
            m.mem.ram[0x2fc] = 28  # Escape
        else:
            m.mem.ram[0xd010] = 0
        m.run_until(r.LABELS['gallery.wait_button.finish'])
        m.mem.ram[0xd010] = 1
        m.run_until(0x600)
        assert campaign(m) == before and m.get('popup_choice') == 2
        assert m.get('popup_open') and m.get('tavern.index') == (i+1) % count
        m.release()
        m.call('draw_city')
    assert len(set(frames[:count])) == count and frames[0] == frames[count]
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
    print(f'PASS ${page:04X}: one rumor per visit, seventh repeats first, Fire/Escape exit, campaign unchanged, other building unchanged.')
