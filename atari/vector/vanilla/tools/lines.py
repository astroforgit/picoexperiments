"""The loops of the line drawer, four copies of each: one for every pixel of a byte (gen/lines.asm)."""


def loops(colour):
    out, names = '', []
    for shallow in (0, 1):
        for left in (0, 1):
            order = [3, 2, 1, 0] if left else [0, 1, 2, 3]
            n = lambda i: f'l{colour}{"rl"[left]}{"vh"[shallow]}{i}'
            names += [n(i) for i in range(4)]
            for at, i in enumerate(order):
                step = ('        dey\n' if left else '        iny\n') if at == 3 else ''
                follow = n(order[(at + 1) % 4])
                out += f'{n(i)}   lda (p),y\n        ora #{colour << (6 - 2 * i)}\n        sta (p),y\n        dec cnt\n        beq x{n(i)}\n'
                if shallow:                                 # along x: always the next pixel, sometimes the next row
                    out += f'        txa\n        adc slo\n        tax\n        bcc y{n(i)}\n        inc p+1\n        clc\ny{n(i)}\n{step}'
                    if at == 3:
                        out += f'        jmp {follow}\n'
                else:
                    out += f'        inc p+1\n        txa\n        adc slo\n        tax\n        bcc {n(i)}\n        clc\n{step}'
                    if at == 3:
                        out += f'        jmp {follow}\n'
                out += f'x{n(i)} = ldone\n' if 0 else ''
            out = out.replace('beq x' + n(order[0]), 'beq z' + n(0)).replace('beq x' + n(order[1]), 'beq z' + n(0)) \
                .replace('beq x' + n(order[2]), 'beq z' + n(0)).replace('beq x' + n(order[3]), 'beq z' + n(0))
            out += f'z{n(0)} rts\n'
    out += f'lv{colour}_l dta ' + ','.join(f'l({x})' for x in names) + '\n'
    out += f'lv{colour}_h dta ' + ','.join(f'h({x})' for x in names) + '\n'
    return out


def text():
    return '; made by tools/lines.py\n' + loops(1) + loops(2)
