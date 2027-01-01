"""Ozdoby: wić, chabry, muchomory, przerywniki. Czysty SVG, jednostka = 1 mm."""
import math, random

def leaf(x, y, ang, s, fill, vein):
    return (f'<g transform="translate({x:.2f} {y:.2f}) rotate({ang:.1f}) scale({s:.2f})"><path d="M0 0C.8-1.5 2.6-1.7 4.4-.2 2.8 1 1 1.1 0 0Z" fill="{fill}"/>'
            f'<path d="M.2 0Q2-.7 3.7-.25" stroke="{vein}" stroke-width=".13" fill="none"/></g>')

def flower(x, y, s, c, rot=0):
    """chaber: lejkowate, ząbkowane płatki"""
    o = f'<g transform="translate({x:.2f} {y:.2f}) rotate({rot}) scale({s:.2f})">'
    for n, r, col in ((9, 1, c['petal2']), (9, .72, c['petal'])):
        for i in range(n):
            a = 360 / n * (i + (.5 if r < 1 else 0))
            o += f'<path transform="rotate({a:.1f}) scale({r})" d="M0 0C.5-1.4-.7-2.2-1.15-3.5L-.55-3.1-.3-4 .1-3.2.55-4 .75-3.1 1.35-3.3C.9-2.2.5-1.4 0 0Z" fill="{col}"/>'
    o += f'<circle r=".85" fill="{c["heart"]}"/>'
    for i in range(7):
        a = i * 2 * math.pi / 7
        o += f'<circle cx="{math.cos(a) * .6:.2f}" cy="{math.sin(a) * .6:.2f}" r=".17" fill="{c["gold"]}"/>'
    return o + '</g>'

def toadstool(x, y, s, c, rot=0):
    return (f'<g transform="translate({x:.2f} {y:.2f}) rotate({rot}) scale({s:.2f})"><path d="M-.6 0C-.4-1.2-.5-2-.4-3H.4C.5-2 .4-1.2.7 0Z" fill="{c["stem"]}"/>'
            f'<path d="M-2.3-2.7C-2.1-5.4 2.1-5.4 2.3-2.7 1-2.2-1-2.2-2.3-2.7Z" fill="{c["cap"]}"/>'
            f'<g fill="{c["stem"]}"><circle cx="-1.1" cy="-3.4" r=".33"/><circle cx=".2" cy="-4.1" r=".36"/><circle cx="1.3" cy="-3.3" r=".28"/><circle cx="0" cy="-3" r=".2"/></g></g>')

def spiral(x, y, r, start, turns, d, c, w):
    p = []
    for i in range(41):
        t = i / 40
        a, q = start + d * t * turns * 2 * math.pi, r * (1 - t) ** 1.2
        p.append(f'{x + q * math.cos(a):.2f} {y + q * math.sin(a):.2f}')
    return f'<path d="M{"L".join(p)}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round"/>'

def vine(x0, y0, x1, y1, c, seed, waves):
    """falująca łodyga z liśćmi, wąsami i jagodami od punktu do punktu"""
    rnd = random.Random(seed)
    L = math.hypot(x1 - x0, y1 - y0); ux, uy = (x1 - x0) / L, (y1 - y0) / L; nx, ny = -uy, ux
    base = math.degrees(math.atan2(uy, ux)); amp = 1.35
    P = lambda t: (x0 + ux * L * t + nx * amp * math.sin(t * waves * 2 * math.pi), y0 + uy * L * t + ny * amp * math.sin(t * waves * 2 * math.pi))
    N = int(waves * 24)
    o = f'<path d="M{"L".join("%.2f %.2f" % P(i / N) for i in range(N + 1))}" fill="none" stroke="{c["vine"]}" stroke-width=".42" stroke-linecap="round"/>'
    for k in range(int(waves * 2)):
        t = (k + .5) / (waves * 2); side = 1 if k % 2 == 0 else -1
        x, y = P(t)
        o += leaf(x, y, base + side * -38, .78, c['leaf'], c['vein']) + leaf(x, y, base + side * -128, .56, c['leaf2'], c['vein'])
        if k % 3 == 1:
            bx, by = x + nx * side * 1.5 + ux * .2, y + ny * side * 1.5 + uy * .2
            o += f'<path d="M{x:.2f} {y:.2f}L{bx:.2f} {by:.2f}" stroke="{c["vine"]}" stroke-width=".2"/><circle cx="{bx:.2f}" cy="{by:.2f}" r=".5" fill="{c["berry"]}"/><circle cx="{bx - .15:.2f}" cy="{by - .15:.2f}" r=".13" fill="{c["stem"]}"/>'
        elif k % 3 == 2:
            q = math.atan2(ny * side, nx * side)
            o += spiral(x - nx * side * 1.0 + ux * 1.3, y - ny * side * 1.0 + uy * 1.3, .95, q, 1.4, side, c['vine'], .2)
    return o

LIGHT = dict(vine='#54703f', leaf='#6d8a4b', leaf2='#8aa35f', vein='#3f5a31', petal='#3f63b8', petal2='#2c4692', heart='#2a1f55', gold='#d9a441', berry='#b0402c', cap='#b0402c', stem='#e3c894', line='#8a6a3a', bg='#f3e9cf')
DARK = dict(vine='#8f7436', leaf='#5f7a3e', leaf2='#7d8d46', vein='#2c3a1e', petal='#6f93e6', petal2='#4263b8', heart='#1c1440', gold='#f0c35a', berry='#cf5a3a', cap='#c14a30', stem='#f1e3bd', line='#a8823c', bg='#120f17')

def frame(c, seed, no=None):
    W, H, m = 148, 210, 8.5
    o = f'<svg class="frame" viewBox="0 0 {W} {H}">'
    for d, w in ((4.6, .5), (5.6, .18), (12, .18)):
        r = 2.5
        o += f'<rect x="{d}" y="{d}" width="{W - 2 * d}" height="{H - 2 * d}" rx="{r}" fill="none" stroke="{c["line"]}" stroke-width="{w}"/>'
    g = 7.5
    o += vine(m + g, m, W / 2 - g, m, c, seed, 4) + vine(W - m - g, m, W / 2 + g, m, c, seed + 1, 4)
    b = H - m
    o += vine(m + g, b, W / 2 - g, b, c, seed + 2, 4) + vine(W - m - g, b, W / 2 + g, b, c, seed + 3, 4)
    for x in (m, W - m):
        o += vine(x, H / 2 - g, x, m + g, c, seed, 7) + vine(x, H / 2 + g, x, b - g, c, seed + 1, 7)
        o += flower(x, H / 2, .92, c, 10)
    for i, (x, y) in enumerate(((m, m), (W - m, m), (m, b), (W - m, b))):
        o += f'<circle cx="{x}" cy="{y}" r="5.6" fill="{c["bg"]}" stroke="{c["line"]}" stroke-width=".3"/>' + flower(x, y, 1.2, c, i * 20)
    o += toadstool(W / 2, m + 2.6, 1.05, c) + toadstool(W / 2 - 3.4, m + 2.6, .65, c, -12) + toadstool(W / 2 + 3.4, m + 2.6, .65, c, 12)
    if no:
        o += f'<ellipse cx="{W / 2}" cy="{b}" rx="6.4" ry="4.3" fill="{c["bg"]}" stroke="{c["line"]}" stroke-width=".3"/><text x="{W / 2}" y="{b + 1.55}" text-anchor="middle" font-family="Grenze" font-size="5" font-weight="600" fill="{c["line"]}">{no}</text>'
    else:
        o += flower(W / 2, b, 1, c)
    return o + '</svg>'

def rule(c, w=70, big=False):
    """przerywnik: dwie rozbiegające się wici z kwiatem w środku"""
    h = 11 if big else 7
    o = f'<svg class="rule" viewBox="{-w / 2} {-h / 2} {w} {h}" style="width:{w}mm;height:{h}mm">'
    for s in (1, -1):
        o += f'<g transform="scale({s} 1)"><path d="M3 0C{w * .15} -3.2 {w * .22} 3 {w * .36} .4" fill="none" stroke="{c["vine"]}" stroke-width=".45"/>' + spiral(w * .36 + .2, -1.1, 1.6, 1.6, 1.5, -1, c['vine'], .32)
        for x, y, a, z in ((w * .1, -1, -35, .75), (w * .15, -.9, 38, .62), (w * .21, .4, -28, .8), (w * .27, 1.1, 30, .6), (w * .32, 1, -40, .55)):
            o += leaf(x, y, a, z, c['leaf'], c['vein'])
        o += f'<circle cx="{w * .45}" cy="0" r=".45" fill="{c["berry"]}"/><circle cx="{w * .48}" cy="0" r=".28" fill="{c["gold"]}"/></g>'
    return o + flower(0, 0, 1.15 if big else .8, c) + '</svg>'

def initial(ch, c, seed):
    """inicjał w kafelku z wicią"""
    o = f'<svg class="ini" viewBox="0 0 16 16"><rect x=".3" y=".3" width="15.4" height="15.4" rx="1.4" fill="{c["petal2"]}" stroke="{c["gold"]}" stroke-width=".45"/><rect x="1.1" y="1.1" width="13.8" height="13.8" rx=".8" fill="none" stroke="{c["gold"]}" stroke-width=".15"/>'
    k = dict(c, vine='#7f9bdc', leaf='#6f8fd8', leaf2='#5878c4', vein='#2c4692', stem='#dfe7ff')
    o += vine(2.4, 14, 2.4, 2.4, k, seed, 1.5) + vine(13.6, 2.4, 13.6, 14, k, seed + 1, 1.5)
    return o + f'<text x="8" y="12.6" text-anchor="middle" font-family="Grenze" font-weight="700" font-size="14" fill="#fff3cf" stroke="{c["heart"]}" stroke-width=".5" paint-order="stroke">{ch}</text></svg>'
