#!/usr/bin/env python3
"""Feed port 1 quadrature signals to the assembled driver and native menus."""
import importlib.util
from pathlib import Path
spec = importlib.util.spec_from_file_location('r', Path(__file__).with_name('test-runtime.py'))
r = importlib.util.module_from_spec(spec)
spec.loader.exec_module(r)

# Phase order follows the Atari800 Amiga and ST input models.
# https://github.com/atari800/atari800/blob/master/src/input.c
AMIGA = ((0,2,10,8), (0,1,5,4))
ST = ((0,2,3,1), (0,8,12,4))


def motion(m, axis, distance, wiring):
    # Sweep through multiple edges inside one real wait_frame, including
    # stable intervals. Changing port 2 must never affect the decoder.
    m.cpu.sp = 255
    m.cpu.stPushWord(0x5ff)
    m.cpu.pc = r.LABELS['wait_frame']
    m.cpu.x, m.cpu.y = 31, 57
    poll = r.LABELS['mouse.wait.again']
    for i in range(1,abs(distance)+1):
        for _ in range(150):
            if m.cpu.pc==poll:break
            m.cpu.step()
        assert m.cpu.pc==poll
        m.mem.ram[0xd300] = wiring[axis][(i if distance>0 else -i)%4] | ((i%16)<<4)
        m.cpu.step()
    m.run_until(0x600)
    assert (m.cpu.x,m.cpu.y)==(31,57)


for page in (0xd600,0xd700):
    m = r.Machine(page,menu=True)
    assert m.get('mouse.mode')==0
    m.mem.ram[0x270] = 228
    m.mem.ram[0xd300] = 0xfe  # Non-neutral mouse phase on joystick boot
    m.mem.ram[0x2fc] = 0x25
    m.run_until(r.LABELS['release_ui.show.redraw'])
    assert m.get('mouse.mode')==1 and m.get('release_ui.choice')==5
    m.run_until(r.LABELS['release_ui.show.loop'])
    m.mem.ram[0xd300] = 0
    m.call('new_city')
    for mode, wiring in enumerate((ST,AMIGA),1):
        m.put('mouse.mode',mode-1)
        m.call('mouse.cycle')
        threshold=8
        # Check all simultaneous X/Y phases, including reversals and
        # stationary signals. The decoder must never use the other port.
        for x in range(4):
            for y in range(4):
                for sx,sy in ((1,1),(-1,1),(1,-1),(-1,-1),(0,0)):
                    m.put('mouse.last',wiring[0][x]|wiring[1][y])
                    m.put('mouse.dx',0)
                    m.put('mouse.dy',0)
                    m.mem.ram[0xd300]=0xa0|wiring[0][(x+sx)%4]|wiring[1][(y+sy)%4]
                    m.call('mouse.sample')
                    assert (m.get('mouse.dx'),m.get('mouse.dy'))==(sx&255,sy&255)
        m.mem.ram[0xd300]=0
        m.put('mouse.last',0)
        for axis in (0,1):
            for sign in (-1,1):
                motion(m,axis,sign*threshold,wiring)
                assert m.get(('mouse.dx','mouse.dy')[axis])==(sign*threshold)&255
                m.call('mouse.stick')
                assert m.cpu.a==((11,7),(14,13))[axis][sign>0]
                m.idle(3)
        # One missed pair is ambiguous, not a step or a reversal.
        m.mem.ram[0xd300]=wiring[0][2]
        m.call('mouse.sample')
        m.mem.ram[0xd300]=0
        m.call('mouse.sample')
        assert m.get('mouse.dx')==m.get('mouse.dy')==0
        motion(m,1,threshold,wiring)
        m.call('release_ui.input')
        assert m.cpu.a==2
        m.idle(3)
        motion(m,0,threshold,wiring)
        m.call('poll_input')
        assert m.get('selected_plot')==1
        m.fire()
        m.release()
        assert m.get('popup_open')==1
        m.mem.ram[0x270]=1
        m.call('poll_input')
        assert not m.get('popup_open')
        m.mem.ram[0x270]=228
        m.idle(3)
        # Move up to the gate, click through the map and choose Fight.
        motion(m,1,-threshold,wiring)
        m.call('poll_input')
        assert m.get('selected_plot')==5
        m.fire()
        m.release()
        assert m.get('screen_mode')==1
        for sign, location in [(1,1),(-1,0)]:
            motion(m,0,sign*threshold,wiring)
            m.call('poll_input')
            assert m.get('selected_location')==location
            m.idle(3)
        m.fire()
        m.release()
        assert m.get('popup_open') and m.get('popup_choice')==0
        m.fire()
        m.release()
        assert m.get('screen_mode')==2 and m.get('battle.cursor_cell')==0
        motion(m,0,threshold,wiring)
        m.call('poll_input')
        assert m.get('battle.cursor_cell')==1
        m.mem.ram[0x270]=1
        m.call('poll_input')
        assert m.get('popup_open') and m.get('popup_choice')==2
        m.mem.ram[0x270]=228
        m.call('new_city')
        assert m.get('mouse.mode')==mode
        m.idle(3)
    m.call('mouse.cycle')
    assert m.get('mouse.mode')==0
    m.mem.ram[0x270]=1
    m.stick(7)
    assert m.get('selected_plot')==1 and not m.get('popup_open')
    print(f'PASS ${page:04X}: M shortcut, Atari ST/Amiga, both axes, buttons, city, gate, map, battle menu, joystick.')
