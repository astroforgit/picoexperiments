#!/usr/bin/env python3
"""Where the time goes at full throttle: cycles by routine, missed frames."""
import sys, bisect
from collections import Counter
from play import boot, Robot
a, L = boot()
r = a.mem.ram
a.run_frames(20)
a.run_frames(5, lambda f: dict(trig=1))
a.run_frames(40)
r[L['CRASH']] = 0x60
r[L['SECTION']] = int(sys.argv[1]) if len(sys.argv) > 1 else 7
r[L['KSTATE']] = 2
a.run_frames(130, Robot(a, L, 'up'))
big = ('gen_row copy_bg draw_scene draw_hud blit_run blit_wait logic sound show_xdl wait_frame colours '
       'blit_add draw_img span bank draw_row gen_rows objects throttle steer fire burn hit_bank rnd vsel '
       'new_segment spawn spawn_decor unit_x obj_image obj_at land_src line_y draw_text gloop').upper().split()
marks = sorted((L[n], n) for n in big)
keys = [m[0] for m in marks]
c, t0, miss, robot = Counter(), r[L['TICK']], 0, Robot(a, L, 'up')
N = 200
end = a.frame + N
while a.frame < end:
    a.set_input(**robot(a.frame))
    while a.cpu.processorCycles < a.next_frame:
        pc, b = a.cpu.pc, a.cpu.processorCycles
        a.step()
        c[marks[max(0, bisect.bisect(keys, pc) - 1)][1]] += a.cpu.processorCycles - b
    a.next_frame += 32760
    a.vblank()
    miss += r[L['TICK']] == t0
    t0 = r[L['TICK']]
print('missed', miss, 'of', N)
for n, v in c.most_common(16):
    print(f'{n:12} {v // N}')
