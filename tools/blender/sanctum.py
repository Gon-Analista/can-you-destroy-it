"""El Santuario y sus muebles -> game/sanctum/models/sanctum.glb   (python tools/blender/sanctum.py)

Templete, atril, Grimorio y los objetos que se van comprando (cada uno mira hacia +Z y nace en el
suelo), la Mesa de Runas, el Espejo del Archimago y los pedestales de los trofeos. Las medidas que
manda el juego (radio del templete, ranuras, cristal del espejo...) son las de `sanctum/*.gd`.
"""

import math

import numpy as np
from forge import *  # noqa: F403
from hut import (
    BOOKS, CYAN, GOLD, HONEY, IRON, IRON_L, LEAF, LEAF_L, PAGE, PINK, RUG, STONE, STONE_D, VIOLET,
    WOOD, WOOD_D, WOOD_L, blossom, book, candle, crystal, flask, leafy,
)

MARBLE, MARBLE_D = rgb("#e6dddb"), rgb("#b9aeb8")
ROOF, ROOF_L = rgb("#2a43a7"), rgb("#3d5fd0")
SLATE, SLATE_L, SLATE_D = rgb("#5b4d8a"), rgb("#7d6db8"), rgb("#352b58")
GOLD_L = rgb("#ffd27a")
RADIUS, FLOOR, PILLARS = 3.0, 0.45, 6
MARBLES = [MARBLE, light(MARBLE, 0.3), mix(MARBLE, MARBLE_D, 0.5), mix(MARBLE, STONE, 0.4)]


def ring(n, r0, r1, y0, y1, colors, rng, bev=0.02, phase=0.0, **kw):
    out = []
    for k in range(n):
        a = phase + math.tau * k / n
        c = colors[k % len(colors)] if kw.pop("cycle", False) else colors[rng.integers(len(colors))]
        out.append(wedge(r0, r1, a, a + math.tau / n, y0, y1 + rng.uniform(-0.006, 0.006), vary(rng, c, 0.06), bev))
    return out


def polar(r, a, y=0.0):
    return np.array([math.cos(a) * r, y, math.sin(a) * r])


def moon(r, depth, color, at, r_=None, gloss=GOLD_GLOSS):
    o = [(math.cos(a) * r, math.sin(a) * r) for a in np.linspace(0.7, math.tau - 0.7, 16)]
    o += [(r * 0.42 + math.cos(a) * r * 0.75, math.sin(a) * r * 0.75) for a in np.linspace(math.tau - 1.05, 1.05, 12)]
    return extrude(o, depth, color, at, r_, gloss=gloss)


# --- Templete ----------------------------------------------------------------------------------


def temple(root):
    rng = np.random.default_rng(3)
    p = []
    # Dos escalones de sillares curvos y un suelo de losas con una estrella de mosaico.
    p.append(lathe([(3.5, -0.3), (3.5, 0.2), (3.1, 0.22), (3.1, 0.41)], 32, dark(MARBLE_D, 0.45)))
    p += ring(26, 2.95, 3.62, -0.3, 0.25, [MARBLE_D, mix(MARBLE_D, STONE, 0.5), mix(MARBLE_D, MARBLE, 0.4)], rng, 0.045)
    p += ring(22, 2.55, 3.22, 0.2, 0.45, MARBLES, rng, 0.035, 0.1)
    p += ring(18, 1.75, 2.55, 0.3, 0.447, MARBLES, rng, 0.015)
    p += ring(30, 1.58, 1.75, 0.3, 0.45, [ROOF_L, GOLD_L, VIOLET, GOLD_L], rng, 0.01)
    p += ring(12, 0.95, 1.58, 0.3, 0.447, [SLATE_L, light(SLATE_L, 0.15)], rng, 0.015, 0.2)
    p.append(lathe([(0.95, 0.3), (0.95, 0.445)], 24, SLATE))
    st = [(math.cos(math.pi * k / 8) * (0.92 if k % 4 == 0 else 0.7 if k % 2 == 0 else 0.32),
           math.sin(math.pi * k / 8) * (0.92 if k % 4 == 0 else 0.7 if k % 2 == 0 else 0.32)) for k in range(16)]
    p.append(extrude(st, 0.02, GOLD, (0, 0.445, 0), rot(x=-90), gloss=0.4))
    # Columnas de madera: basa de mármol, fuste con cinta de oro enroscada y capitel.
    for i in range(PILLARS):
        a = math.tau * (i + 0.5) / PILLARS
        c = polar(RADIUS, a, FLOOR)
        p.append(lathe([(0.32, -0.02), (0.32, 0.09), (0.27, 0.12), (0.29, 0.17), (0.25, 0.23), (0.21, 0.26)], 14, MARBLE, c))
        prof = [(0.17, 0.24), (0.185, 0.5), (0.18, 1.6), (0.155, 2.7), (0.17, 2.78)]
        p.append(lathe(prof, 14, vary(rng, WOOD, 0.05), c))
        for w in range(2):
            pts = []
            for k in range(19):
                t = k / 18
                q = 0.19 - 0.03 * t
                pts.append(c + polar(q, t * math.tau * 1.5 + math.pi * w, 0.34 + t * 2.32))
            p.append(pipe(pts, 0.026, GOLD if w == 0 else WOOD_D, 40, 5, GOLD_GLOSS if w == 0 else 0.0))
        p.append(lathe([(0.19, 2.72), (0.21, 2.76), (0.19, 2.8), (0.2, 2.9), (0.3, 3.08), (0.32, 3.12), (0.32, 3.2), (0.26, 3.24)], 14, GOLD, c, gloss=GOLD_GLOSS))
        for k in range(8):
            b = math.tau * k / 8
            d = polar(1, b)
            p.append(leaf(c + d * 0.19 + Y * 2.84, d * 0.45 + Y, 0.25, 0.06, light(GOLD, 0.2), droop=-0.35))
        # Tornapuntas curvas hacia las columnas vecinas.
        for s in (-1, 1):
            e = polar(RADIUS, a + s * 0.3, 0)
            m = polar(RADIUS, a + s * 0.08, 0)
            p.append(pipe([m + Y * 2.95, m * 0.5 + polar(RADIUS, a + s * 0.12) * 0.5 + Y * 3.4, e + Y * 3.82], [0.05, 0.055, 0.07], WOOD_D, 9, 6))
    # Anillo de vigas con estrellas y un faldón de tela.
    for k in range(PILLARS * 2):
        a = math.tau * k / (PILLARS * 2)
        p.append(wedge(2.78, 3.24, a, a + math.tau / 12, 3.8, 4.1, vary(rng, WOOD, 0.06), 0.03))
        d = polar(1, a + math.tau / 24)
        p.append(star(0.13, 0.05, GOLD, d * 3.25 + Y * 3.95, heading(d)))
        p.append(star(0.1, 0.05, GOLD, d * 2.77 + Y * 3.95, heading(-d)))
    # Tejado cónico: alero ancho, tablas por debajo, escamas y remate.
    ys, rs = [4.02, 4.3, 5.0, 5.8, 6.5, 6.85], [4.02, 3.45, 2.3, 1.22, 0.45, 0.13]

    def rad(y):
        return float(np.interp(y, ys, rs))

    p.append(lathe([(2.7, 4.14), (3.4, 4.08), (3.95, 3.96), (3.98, 4.02)] + [(rad(y) * 0.98, y) for y in ys[1:]], 36,
                   np.array([dark(WOOD, 0.1), dark(WOOD, 0.1), WOOD_D] + [dark(ROOF, 0.35)] * 6), angle=50))
    for k in range(24):
        d = polar(1, math.tau * k / 24)
        p.append(beam(d * 0.4 + Y * 4.16, d * 3.85 + Y * 3.95, 0.09, 0.09, vary(rng, WOOD_D, 0.08), 0.015))
    p.append(lathe([(0.45, 3.98), (0.5, 4.02), (0.5, 4.18)], 16, GOLD, gloss=GOLD_GLOSS))
    shades = [ROOF, light(ROOF, 0.08), mix(ROOF, ROOF_L, 0.5), dark(ROOF, 0.12)]
    p.append(scale_roof(rad, 4.0, 6.85, 15, 0.38, shades, rng, 0.055, overlap=1.42))
    for k in range(12):
        a = math.tau * k / 12
        pts = [polar(rad(y) + 0.05, a, y + 0.02) for y in np.linspace(4.02, 6.8, 9)]
        if k % 2 == 0:
            p.append(pipe(pts, [0.06] * 8 + [0.03], GOLD, 20, 6, GOLD_GLOSS))
            tip = polar(4.05, a, 4.0)
            p.append(pipe([tip, tip + polar(0.16, a, 0.0), tip + polar(0.24, a, 0.14), tip + polar(0.14, a, 0.2)], [0.06, 0.045, 0.03, 0.015], GOLD, 10, 6, GOLD_GLOSS))
        else:
            y = 5.0
            d = polar(1, a)
            p.append(star(0.2, 0.05, light(GOLD, 0.2), d * (rad(y) + 0.08) + Y * y, heading(d + Y * 0.62)))
    p.append(lathe([(0.2, 6.72), (0.22, 6.8), (0.1, 6.9), (0.13, 6.98), (0.05, 7.06), (0.03, 7.4)], 12, GOLD, gloss=GOLD_GLOSS))
    p.append(soft(ball((0, 7.02, 0), 0.13, 8, 12).paint(GOLD, GOLD_GLOSS)))
    p.append(moon(0.26, 0.07, GOLD_L, (0, 7.6, 0), rot(z=90)))
    p.append(star(0.11, 0.06, GOLD_L, (0, 7.68, 0)))
    # Hiedra con flores en dos columnas y macetas al pie de la entrada.
    for i, turns in ((1, 1.6), (4, 1.2)):
        a = math.tau * (i + 0.5) / PILLARS
        c = polar(RADIUS, a, FLOOR)
        pts = [c + polar(0.22 - 0.03 * t, t * math.tau * turns, 0.05 + 2.3 * t) for t in np.linspace(0, 1, 15)]
        p.append(pipe(pts, [0.024] * 14 + [0.006], LEAF, 30, 5))
        for q in pts[1:]:
            p += leafy(rng, q, (0.08, 0.1, 0.08), 6, 0.15, 0.2)
        for q in pts[2::3]:
            p += blossom(rng, q + (q - c) * np.array([0.5, 0, 0.5]), 0.07, [PINK, rgb("#f2f6ff")][i % 2])
    for a in (-math.pi / 2 - 0.62, -math.pi / 2 + 0.62):
        c = polar(3.2, a, 0.24)
        p.append(lathe([(0.13, 0), (0.17, 0.05), (0.2, 0.24), (0.23, 0.27), (0.23, 0.32), (0.19, 0.32), (0.18, 0.28)], 14, rgb("#b5674a"), c))
        p += leafy(rng, c + Y * 0.32, (0.15, 0.14, 0.15), 22, 0.2)
        for k in range(6):
            p += blossom(rng, c + polar(0.13, k * 1.05, 0.46 + 0.08 * (k % 2)), 0.075, [HONEY, PINK, CYAN][k % 3])
    put("Temple", join(p), root, reach=0.6, strength=0.55, ground=0.0)


def lectern(root):
    p = []
    # Tres garras de león, fuste torneado y tablero inclinado con su listón.
    for k in range(3):
        a = math.tau * k / 3 + math.pi / 2
        d = polar(1, a)
        p.append(pipe([d * 0.06 + Y * 0.66, d * 0.2 + Y * 0.62, d * 0.27 + Y * 0.52, d * 0.34 + Y * 0.48], [0.05, 0.05, 0.04, 0.05], WOOD_D, 10, 7))
        p.append(soft(ball(d * 0.34 + Y * 0.49, 0.055, 6, 8).paint(GOLD, GOLD_GLOSS)))
    p.append(lathe([(0.1, 0.6), (0.12, 0.66), (0.07, 0.72), (0.1, 0.82), (0.115, 0.9), (0.06, 1.02), (0.055, 1.14), (0.09, 1.2), (0.07, 1.24), (0.14, 1.32)], 14, WOOD))
    p.append(hoop(0.108, 0.016, GOLD, (0, 0.86, 0), sides=16, gloss=GOLD_GLOSS))
    p.append(hoop(0.075, 0.014, GOLD, (0, 1.2, 0), sides=16, gloss=GOLD_GLOSS))
    r = rot(x=-20)
    t = [box((0, 0, 0), (0.82, 0.05, 0.56), WOOD_D, 0.015), box((0, 0.03, 0), (0.72, 0.02, 0.48), WOOD_L, 0.006),
         box((0, 0.05, -0.28), (0.84, 0.09, 0.04), WOOD, 0.014)]
    for s in (-1, 1):
        t.append(pipe([(s * 0.41, 0, -0.28), (s * 0.46, 0.02, -0.05), (s * 0.41, 0, 0.28)], [0.02, 0.03, 0.02], GOLD, 10, 6, GOLD_GLOSS))
        t.append(star(0.07, 0.03, GOLD, (s * 0.3, 0.05, -0.305)))
    t.append(star(0.13, 0.04, GOLD, (0, -0.02, 0.29)))
    p.append(place(join(t), (0, 1.36, 0), r))
    put("Lectern", join(p), root, reach=0.35, strength=0.5, ground=FLOOR)

    # Grimorio abierto: tapas con cantoneras, hojas combadas, signos y cinta.
    p = [box((0, -0.01, 0), (0.78, 0.035, 0.54), VIOLET, 0.012), box((0, -0.015, 0), (0.08, 0.05, 0.55), dark(VIOLET, 0.15), 0.015)]
    ink = rgb("#6b4fa0")
    for s in (-1, 1):
        def page(u, v, s=s):
            return (s * (0.004 + u * 0.345), 0.02 + 0.075 * math.sin(min(u * 1.25, 1) * math.pi * 0.9) * (1 - 0.35 * u) + 0.012, (v - 0.5) * 0.47)

        p.append(sheet(9, 3, page, lambda i, j: PAGE, 0.03))
        for x in (0.36,):
            for z in (-0.24, 0.24):
                p.append(box((s * x, -0.005, z), (0.08, 0.05, 0.08), GOLD, 0.014, gloss=GOLD_GLOSS))
        for k in range(7):
            if s == 1 and k > 3:
                continue
            w = 0.2 - 0.04 * ((k * 2) % 3)
            p.append(box((s * 0.19, 0.092, 0.17 - k * 0.053), (w, 0.003, 0.014), ink, 0.0, rot(z=-s * 7)))
    p.append(star(0.085, 0.008, rgb("#c8559a"), (0.2, 0.091, -0.1), rot(x=-90) @ rot(y=-7), gloss=0.0))
    p.append(hoop(0.1, 0.005, ink, (0.2, 0.091, -0.1), rot(z=-7) @ Y, 20, 4))
    p.append(box((0.02, 0.05, -0.31), (0.03, 0.006, 0.16), RUG, 0.0, rot(x=-20)))
    put("Book", join(p), root, reach=0.12, strength=0.3)


# --- Objetos que aparecen al comprar -----------------------------------------------------------


def flame(at, s=1.0):
    g = lathe([(0.0, 0.0), (0.022, 0.018), (0.026, 0.04), (0.014, 0.075), (0.0, 0.12)], 8, GOLD_L, angle=80)
    return place(g, at, scale=s)


def candles(root):
    rng = np.random.default_rng(11)
    p, glow = [], []
    # Candelabro de hierro de cinco brazos y velas derretidas a sus pies.
    p.append(lathe([(0.17, 0), (0.18, 0.03), (0.07, 0.07), (0.03, 0.12), (0.028, 0.55), (0.055, 0.6), (0.028, 0.65), (0.026, 0.95), (0.05, 0.98)], 12, IRON_L, gloss=IRON_GLOSS))
    for k in range(5):
        x = (k - 2) * 0.17
        y = 1.06 - 0.075 * abs(k - 2)
        if k != 2:
            p.append(pipe([(0, 0.62, 0), (x * 0.6, 0.62 - 0.04, 0), (x, y - 0.18, 0), (x, y, 0)], [0.02, 0.017, 0.015, 0.02], IRON_L, 12, 6, IRON_GLOSS))
            p.append(pipe([(x * 0.55, 0.6, 0), (x * 0.75, 0.68, 0), (x * 0.6, 0.72, 0)], [0.012, 0.01, 0.006], GOLD, 8, 5, GOLD_GLOSS))
        p.append(lathe([(0.02, -0.03), (0.055, -0.01), (0.06, 0.012), (0.04, 0.005)], 10, GOLD, (x, y, 0), gloss=GOLD_GLOSS))
        h = 0.2 + 0.05 * ((k * 3) % 4)
        p.append(candle(h, 0.026, (x, y + 0.01, 0), rng, dish=False))
        glow.append(flame((x, y + 0.02 + h, 0)))
    for x, z, h, r in ((-0.25, 0.12, 0.2, 0.05), (0.24, 0.14, 0.13, 0.055), (0.33, 0.02, 0.26, 0.045), (-0.34, -0.02, 0.1, 0.05)):
        p.append(lathe([(r * 1.7, 0), (r * 1.5, 0.012), (r, 0.02)], 10, rgb("#f4e9cf"), (x, 0, z)))
        p.append(candle(h, r, (x, 0, z), rng, dish=False))
        glow.append(flame((x, h + 0.012, z), 1.2))
    put("Candles", join(p), root, reach=0.2, strength=0.45, ground=0.0)
    put("CandlesGlow", join(glow), root)


def bookshelf(root, name, seed):
    rng = np.random.default_rng(seed)
    p = []
    w, h, d = 1.04, 1.86, 0.34
    for s in (-1, 1):
        p.append(box((s * (w / 2 - 0.03), h / 2, 0), (0.07, h, d), WOOD, 0.015))
        p.append(lathe([(0.045, 0), (0.05, 0.04), (0.03, 0.09), (0.035, 0.12)], 8, GOLD, (s * (w / 2 - 0.03), h, d / 2 - 0.05), gloss=GOLD_GLOSS))
    p.append(slab((0, h / 2, -d / 2 + 0.02), (w - 0.08, h, 0.03), WOOD_D, 6, 10, 1, 0.03, rng))
    for k in range(5):
        p.append(box((-0.4 + 0.2 * k, h / 2, -d / 2), (0.19, h - 0.04, 0.03), vary(rng, WOOD, 0.08), 0.01))
    for y in (0.3, 1.5):
        p.append(box((0, y, -d / 2 - 0.02), (w - 0.06, 0.09, 0.03), WOOD_D, 0.012))
    p.append(star(0.17, 0.05, GOLD, (0, 0.95, -d / 2 - 0.02)))
    levels = [0.1, 0.55, 1.0, 1.43, h - 0.02]
    for y in levels:
        p.append(box((0, y, 0.005), (w - 0.06, 0.045, d - 0.01), vary(rng, WOOD_L, 0.05), 0.01))
    p.append(box((0, 0.05, 0.01), (w, 0.1, d), WOOD_D, 0.015))
    # Copete tallado con luna o estrella.
    top = [(-w / 2, 0), (w / 2, 0), (w / 2, 0.06), (0.34, 0.1), (0.2, 0.22), (0, 0.27), (-0.2, 0.22), (-0.34, 0.1), (-w / 2, 0.06)]
    p.append(extrude(top, 0.05, WOOD, (0, h, d / 2 - 0.05), side=WOOD_D))
    p.append(star(0.09, 0.04, GOLD, (0, h + 0.13, d / 2 - 0.015)) if seed % 2 else moon(0.085, 0.03, GOLD, (0, h + 0.13, d / 2 - 0.015)))
    turn = rot(y=-90)
    for row in range(4):
        y = levels[row] + 0.023
        x = -w / 2 + 0.09
        end = w / 2 - 0.09
        if row == (seed % 4):
            end = 0.02
        if row == ((seed + 2) % 4):
            x = -0.08
        while x < end - 0.05:
            t = rng.uniform(0.045, 0.085)
            hh = rng.uniform(0.25, 0.36)
            if x + t > end:
                break
            c = BOOKS[rng.integers(6)] if rng.random() < 0.8 else [ROOF_L, rgb("#c8423a")][rng.integers(2)]
            lean = rot(z=rng.uniform(-3, 3)) if rng.random() < 0.8 else rot(z=-10)
            p.append(place(book(rng, 0.2, hh, t, c, (0, 0, 0)), (x + t / 2, y, 0.03 + rng.uniform(-0.02, 0.02)), lean @ turn))
            x += t + 0.004
    # Curiosidades en los huecos: un bote, un cristal, pergaminos, un libro tumbado.
    y = levels[seed % 4] + 0.023
    p.append(flask(seed % 3, [CYAN, PINK, HONEY][seed % 3], (0.17, y, 0.04), 1.15))
    p.append(place(crystal(0.055, 0.2, mix(PINK, VIOLET, 0.4), 6, rng, low=0.0), (0.34, y, 0.02), rot(z=-8)))
    p.append(place(crystal(0.035, 0.13, mix(PINK, VIOLET, 0.2), 6, rng, low=0.0), (0.4, y, 0.06), rot(z=-24)))
    y = levels[(seed + 2) % 4] + 0.023
    for k in range(3):
        q = np.array([-0.32 + (k % 2) * 0.07 + (k == 2) * -0.035, y + 0.035 + (k == 2) * 0.06, 0.0])
        q[0] = -0.34 + [0, 0.078, 0.039][k]
        p.append(rod(q - Z * 0.13, q + Z * 0.13, 0.036, vary(rng, rgb("#e6d2a8"), 0.05), 9))
        p.append(rod(q + Z * 0.02, q + Z * 0.06, 0.039, RUG, 9))
    # Encima: libros tumbados y una planta que cuelga.
    y = h + 0.004
    for k in range(2):
        g = book(rng, 0.2, 0.28, 0.07, BOOKS[(seed + k * 2) % 6], (0, 0, 0))
        p.append(place(g, (-0.42, y + 0.035 + 0.075 * k, -0.02), rot(y=12 * k - 90) @ rot(z=90)))
    c = np.array([0.3, y, -0.03])
    p.append(lathe([(0.06, 0), (0.085, 0.1), (0.095, 0.11), (0.08, 0.13)], 10, rgb("#b5674a"), c))
    p += leafy(rng, c + Y * 0.14, (0.1, 0.08, 0.1), 14, 0.13)
    for k in range(3):
        q = c + np.array([-0.06 + 0.08 * k, 0.12, 0.06])
        e = [q, q + np.array([0, 0.03, 0.12]), q + np.array([0.02, -0.2, 0.19]), q + np.array([0.0, -0.42 + 0.1 * k, 0.18])]
        p.append(pipe(e, [0.01, 0.009, 0.008, 0.004], LEAF, 8, 4))
        for z in e[1:]:
            p += leafy(rng, z, (0.03, 0.07, 0.02), 5, 0.08, 0.0)
    put(name, join(p), root, reach=0.28, strength=0.6, ground=0.0)


def ball_stand(root):
    p = []
    for k in range(3):
        d = polar(1, math.tau * k / 3 + 0.5)
        p.append(pipe([d * 0.05 + Y * 0.2, d * 0.16 + Y * 0.16, d * 0.22 + Y * 0.05, d * 0.27 + Y * 0.02], [0.035, 0.032, 0.026, 0.035], GOLD, 10, 7, GOLD_GLOSS))
    p.append(lathe([(0.05, 0.14), (0.07, 0.2), (0.035, 0.27), (0.06, 0.38), (0.065, 0.44), (0.035, 0.54), (0.03, 0.66), (0.06, 0.71), (0.1, 0.76), (0.15, 0.79), (0.15, 0.81), (0.09, 0.81)], 14, GOLD, gloss=GOLD_GLOSS))
    for k in range(4):
        d = polar(1, math.tau * k / 4)
        p.append(pipe([d * 0.1 + Y * 0.77, d * 0.2 + Y * 0.8, d * 0.245 + Y * 0.92, d * 0.225 + Y * 1.03], [0.02, 0.02, 0.016, 0.008], GOLD, 10, 6, GOLD_GLOSS))
    # Cojín violeta con borlas para que no ruede.
    p.append(lathe([(0.1, 0.8), (0.155, 0.825), (0.1, 0.85)], 14, VIOLET, angle=80))
    put("BallStand", join(p), root, reach=0.2, strength=0.45, ground=0.0)
    put("Ball", facet(ball((0, 1.02, 0), 0.21, 7, 10).paint((1, 1, 1))), root)


def potions(root):
    rng = np.random.default_rng(15)
    p = []
    for k in range(3):
        p.append(slab((0, 0.52, -0.17 + 0.17 * k), (1.0 + rng.uniform(-0.02, 0.02), 0.06, 0.164), vary(rng, WOOD_L, 0.07), 5, 1, 1, 0.03, rng))
    p.append(box((0, 0.46, 0), (0.86, 0.08, 0.4), WOOD, 0.012))
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.append(lathe([(0.03, 0), (0.042, 0.05), (0.026, 0.12), (0.04, 0.25), (0.028, 0.36), (0.045, 0.42)], 9, WOOD_D, (sx * 0.4, 0, sz * 0.17)))
        p.append(box((sx * 0.4, 0.13, 0), (0.035, 0.04, 0.34), WOOD_D, 0.01))
    p.append(slab((0, 0.15, 0), (0.86, 0.03, 0.3), WOOD, 3, 1, 1))

    def runner(u, v):
        z = (v - 0.5) * 0.98
        y = 0.558 - max(0, abs(z) - 0.265) * 1.0
        return (-0.02 + (u - 0.5) * 0.4, y, math.copysign(min(abs(z), 0.27 + (abs(z) - 0.27) * 0.12 if abs(z) > 0.27 else abs(z)), z))

    p.append(sheet(4, 12, runner, lambda i, j: GOLD if j in (0, 11) else VIOLET, 0.012))
    cols = [PINK, CYAN, HONEY, rgb("#7be36b"), rgb("#ff8a5a")]
    for k, (x, z, s, kind) in enumerate(((-0.38, -0.08, 1.35, 0), (-0.2, 0.06, 1.0, 1), (-0.24, -0.14, 1.2, 2), (0.12, 0.12, 0.9, 0))):
        p.append(flask(kind, cols[k], (x, 0.565, z), s))
    # Alambique: matraz sobre trípode y pico que gotea en un vaso.
    c = np.array([0.08, 0.56, -0.08])
    p.append(hoop(0.075, 0.008, GOLD, c + Y * 0.1, sides=14, sec=5, gloss=GOLD_GLOSS))
    for k in range(3):
        d = polar(1, math.tau * k / 3)
        p.append(rod(c + d * 0.11, c + d * 0.075 + Y * 0.1, 0.007, GOLD, 5, gloss=GOLD_GLOSS))
    p.append(lathe([(0.03, 0.08), (0.1, 0.13), (0.11, 0.18), (0.08, 0.24), (0.03, 0.28), (0.03, 0.36)], 14, np.array([cols[3], cols[3], light(cols[3], 0.6), light(CYAN, 0.6), light(CYAN, 0.6)]), c, angle=60, gloss=1.0))
    p.append(pipe([c + Y * 0.34, c + Y * 0.42 + X * 0.05, c + Y * 0.36 + X * 0.18, c + np.array([0.28, 0.17, 0.05])], [0.028, 0.024, 0.016, 0.008], light(CYAN, 0.6), 14, 7, 1.0))
    p.append(lathe([(0.035, 0), (0.045, 0.02), (0.045, 0.1), (0.05, 0.11), (0.035, 0.1)], 10, np.array([cols[3], cols[3], light(CYAN, 0.6), light(CYAN, 0.6)]), c + np.array([0.29, 0, 0.055]), gloss=1.0))
    # Mortero, y botes y un cesto en la balda de abajo.
    p.append(lathe([(0.04, 0), (0.05, 0.015), (0.035, 0.03), (0.075, 0.09), (0.08, 0.1), (0.06, 0.09)], 12, MARBLE_D, (0.4, 0.55, 0.11)))
    p.append(rod((0.4, 0.6, 0.11), (0.47, 0.74, 0.13), 0.012, MARBLE, 7, 0.02))
    for k in range(3):
        c = np.array([-0.26 + 0.17 * k, 0.166, 0.0])
        p.append(lathe([(0.06, 0), (0.065, 0.02), (0.065, 0.13), (0.045, 0.15)], 10, light(cols[(k + 3) % 5], 0.35), c, gloss=0.8))
        p.append(lathe([(0.05, 0.15), (0.05, 0.175)], 9, WOOD_L, c))
    put("Potions", join(p), root, reach=0.25, strength=0.5, ground=0.0)


def banner(root):
    p = [lathe([(0.16, 0), (0.17, 0.03), (0.06, 0.08), (0.035, 0.14)], 12, IRON_L, gloss=IRON_GLOSS),
         lathe([(0.03, 0.1), (0.026, 2.3)], 9, WOOD_D),
         lathe([(0.045, 2.28), (0.05, 2.32), (0.025, 2.36), (0.04, 2.41), (0.0, 2.6)], 10, GOLD, gloss=GOLD_GLOSS),
         rod((-0.42, 2.16, 0.05), (0.42, 2.16, 0.05), 0.02, WOOD_D, 8)]
    for s in (-1, 1):
        p.append(soft(ball((s * 0.44, 2.16, 0.05), 0.04, 7, 9).paint(GOLD, GOLD_GLOSS)))
        p.append(rod((s * 0.4, 2.15, 0.05), (s * 0.4, 1.96, 0.05), 0.008, GOLD, 5, gloss=0.6))
        p.append(lathe([(0.012, 0), (0.03, 0.02), (0.018, 0.1)], 7, GOLD, (s * 0.4, 1.88, 0.05), gloss=0.5))

    def cloth(u, v):
        x = (u - 0.5) * 0.66
        low = 1.28 - 0.2 * (1 - abs(u - 0.5) * 2)
        y = 2.17 + (low - 2.17) * v
        return (x, y, 0.075 + 0.028 * math.sin(u * 13) * v + 0.02 * v)

    v, f, fc = [], [], []
    nu, nv = 14, 14
    for lay in (0, 1):
        for i in range(nu + 1):
            for j in range(nv + 1):
                v.append(np.array(cloth(i / nu, j / nv)) - Z * 0.014 * lay)
    m, b = nv + 1, (nu + 1) * (nv + 1)
    for i in range(nu):
        for j in range(nv):
            q = i * m + j
            c = GOLD if j >= nv - 1 or i in (0, nu - 1) else VIOLET if j < nv - 3 else dark(VIOLET, 0.25)
            f += [[q, q + 1, q + m + 1, q + m], [b + q, b + q + m, b + q + m + 1, b + q + 1]]
            fc += [c, dark(c, 0.2)]
    p.append(solid(v, f, np.array(fc), 80))
    p.append(moon(0.15, 0.02, GOLD_L, (0, 1.78, 0.125), gloss=0.5))
    p.append(star(0.085, 0.03, PINK, (0.05, 1.78, 0.13), gloss=0.4))
    for x, y in ((-0.18, 2.0), (0.18, 2.0), (0, 1.48)):
        p.append(star(0.045, 0.02, GOLD_L, (x, y, 0.12), points=4, inner=0.35, gloss=0.4))
    put("Banner", join(p), root, reach=0.2, strength=0.4, ground=0.0)


GLYPHS = [
    [((-0.04, -0.07), (0, 0.08)), ((0, 0.08), (0.04, -0.07)), ((-0.025, -0.01), (0.025, -0.01))],
    [((0, -0.08), (0, 0.08)), ((0, 0.08), (0.05, 0.03)), ((0, 0.01), (0.05, -0.04))],
    [((-0.045, 0.06), (0.045, 0.06)), ((0.045, 0.06), (-0.045, -0.06)), ((-0.045, -0.06), (0.045, -0.06))],
    [((-0.04, 0.05), (0, 0.0)), ((0.04, 0.05), (0, 0.0)), ((0, 0.0), (0, -0.08))],
]


def runes(root):
    rng = np.random.default_rng(17)
    p, glow = [], []
    for k in range(4):
        a = math.tau * k / 4
        c = polar(1.0, a, 0.15 * (k % 2))
        r = heading(polar(1, a)) @ rot(z=rng.uniform(-8, 8))
        out = [(-0.085, -0.13), (0.07, -0.15), (0.1, -0.05), (0.095, 0.1), (0.03, 0.16), (-0.07, 0.14), (-0.1, 0.02)]
        p.append(extrude(out, 0.05, vary(rng, SLATE_L, 0.06), c, r, side=SLATE, puff=0.006))
        for s in (-1, 1):
            for q, w in GLYPHS[k]:
                q, w = np.array([*q, 0.035 * s]), np.array([*w, 0.035 * s])
                glow.append(beam(c + r @ q, c + r @ w, 0.018, 0.014, light(CYAN, 0.3), 0.0, hint=r @ Z))
    put("Runes", join(p), root)
    put("RunesGlow", join(glow), root)


def telescope(root):
    p = []
    hub = np.array([0, 0.98, 0])
    for k in range(3):
        d = polar(1, math.tau * k / 3 + math.pi / 2)
        p.append(beam(d * 0.36, hub + d * 0.05 - Y * 0.04, 0.045, 0.035, WOOD, 0.01))
        p.append(lathe([(0.03, 0), (0.02, 0.06)], 7, GOLD, d * 0.36 - Y * 0.0, gloss=GOLD_GLOSS))
        e = math.tau * (k + 1) / 3 + math.pi / 2
        p.append(rod(d * 0.23 + Y * 0.35, polar(0.23, e, 0.35), 0.01, GOLD, 5, gloss=GOLD_GLOSS))
    p.append(lathe([(0.075, -0.08), (0.08, 0.0), (0.05, 0.05), (0.03, 0.12)], 12, GOLD, hub, gloss=GOLD_GLOSS))
    ax = np.array([0.0, 0.62, -0.8])
    ax /= np.linalg.norm(ax)
    c = hub + Y * 0.16
    parts = [(-0.42, -0.36, 0.03, IRON), (-0.38, -0.1, 0.046, GOLD), (-0.12, 0.28, 0.062, rgb("#2f4fb0")), (0.24, 0.6, 0.08, GOLD)]
    for a, b, r, col in parts:
        p.append(rod(c + ax * a, c + ax * b, r, col, 16, gloss=GOLD_GLOSS if col is not IRON else 0.4))
    for t, r in ((-0.1, 0.066), (0.02, 0.068), (0.26, 0.086), (0.58, 0.088)):
        p.append(hoop(r, 0.013, light(GOLD, 0.2), c + ax * t, ax, 18, 6, GOLD_GLOSS))
    p.append(rod(c + ax * 0.585, c + ax * 0.605, 0.07, light(CYAN, 0.4), 14, gloss=1.0))
    for k in range(3):
        p.append(star(0.03, 0.012, GOLD_L, c + ax * (0.06 + 0.07 * k) + np.array([0, 0.8, 0.62]) * 0.064, heading((0, 0.8, 0.62))))
    p.append(lathe([(0.035, 0), (0.035, 0.025)], 10, GOLD, c + np.array([0.07, -0.02, 0]), X, gloss=GOLD_GLOSS))
    # Carta enrollada y compás a los pies.
    p.append(rod((0.24, 0.035, 0.2), (-0.05, 0.035, 0.3), 0.034, rgb("#e6d2a8"), 9))
    put("Telescope", join(p), root, reach=0.2, strength=0.45, ground=0.0)


def star_map(root):
    rng = np.random.default_rng(19)
    p = []
    # Caballete con un gran mapa del cielo: círculos, constelaciones y las fases de la luna.
    for s in (-1, 1):
        p.append(beam((s * 0.42, 0, 0.12), (s * 0.12, 1.95, -0.08), 0.05, 0.04, WOOD, 0.01))
    p.append(beam((0, 0, -0.42), (0, 1.85, -0.1), 0.045, 0.04, WOOD_D, 0.01))
    r = rot(x=-6)
    g = [box((0, 0, 0), (1.0, 1.2, 0.035), ROOF, 0.0)]
    for x, y, w, h in ((0, 0.61, 1.08, 0.06), (0, -0.61, 1.08, 0.06), (0.51, 0, 0.06, 1.2), (-0.51, 0, 0.06, 1.2)):
        g.append(box((x, y, 0.005), (w, h, 0.07), GOLD, 0.015, gloss=0.6))
    for rr in (0.18, 0.3, 0.42):
        g.append(hoop(rr, 0.005, ROOF_L, (0, 0.06, 0.02), Z, 32, 4))
    g.append(star(0.09, 0.03, GOLD_L, (0, 0.06, 0.025), points=8, inner=0.55))
    for con in (((-0.38, 0.42), (-0.24, 0.48), (-0.14, 0.36), (-0.26, 0.26)), ((0.2, 0.46), (0.33, 0.4), (0.4, 0.24), (0.28, 0.16)), ((-0.4, -0.12), (-0.28, -0.2), (-0.14, -0.16), (-0.1, -0.3)), ((0.16, -0.12), (0.3, -0.18), (0.38, -0.32))):
        for a, b in zip(con[:-1], con[1:]):
            g.append(beam((*a, 0.021), (*b, 0.021), 0.007, 0.006, light(ROOF_L, 0.5), 0.0))
        for a in con:
            g.append(star(0.03 + 0.012 * rng.random(), 0.015, GOLD_L, (*a, 0.024), points=4, inner=0.35))
    for k in range(5):
        x = (k - 2) * 0.17
        g.append(lathe([(0.05, 0), (0.05, 0.012)], 14, PAGE, (x, -0.46, 0.015), Z))
        if k != 2:
            g.append(lathe([(0.046, 0), (0.046, 0.012)], 14, dark(ROOF, 0.3), (x + (k - 2) * 0.017, -0.46, 0.02), Z))
    p.append(place(join(g), (0, 1.12, 0.04), r))
    p.append(box((0, 0.48, 0.11), (1.0, 0.05, 0.12), WOOD_D, 0.012))
    put("StarMap", join(p), root, reach=0.15, strength=0.4, ground=0.0)


def lanterns(root):
    p, glow = [], []
    for s, h in ((-1, 1.75), (1, 1.5)):
        x = s * 0.3
        p.append(lathe([(0.13, 0), (0.14, 0.03), (0.05, 0.07), (0.03, 0.12)], 10, IRON_L, (x, 0, 0), gloss=IRON_GLOSS))
        p.append(pipe([(x, 0.08, 0), (x, h * 0.6, 0), (x, h - 0.05, 0), (x + s * 0.06, h + 0.1, 0.02), (x + s * 0.18, h + 0.1, 0.05), (x + s * 0.2, h, 0.05)],
                      [0.026, 0.024, 0.022, 0.02, 0.016, 0.01], IRON_L, 20, 7, IRON_GLOSS))
        p.append(pipe([(x, h - 0.3, 0), (x + s * 0.09, h - 0.2, 0.02), (x + s * 0.12, h - 0.06, 0.03)], [0.012, 0.012, 0.008], GOLD, 8, 5, GOLD_GLOSS))
        c = np.array([x + s * 0.2, h - 0.24, 0.05])
        p.append(hoop(0.03, 0.007, GOLD, c + Y * 0.22, Z, 10, 5, GOLD_GLOSS))
        p.append(lathe([(0.03, 0.2), (0.05, 0.17), (0.12, 0.1), (0.13, 0.08), (0.1, 0.07)][::-1], 6, GOLD, c, gloss=GOLD_GLOSS))
        p.append(lathe([(0.04, -0.17), (0.11, -0.13), (0.12, -0.1), (0.1, -0.09)], 6, GOLD, c, gloss=GOLD_GLOSS))
        for k in range(6):
            d = polar(0.1, math.tau * k / 6)
            p.append(rod(c + d - Y * 0.1, c + d + Y * 0.08, 0.009, GOLD, 5, gloss=GOLD_GLOSS))
        glow.append(lathe([(0.07, -0.095), (0.088, -0.02), (0.075, 0.075)], 10, GOLD_L, c, angle=70))
    put("Lanterns", join(p), root, reach=0.2, strength=0.45, ground=0.0)
    put("LanternsGlow", join(glow), root)


# --- Mesa de Runas -----------------------------------------------------------------------------


def rune_table(root):
    rng = np.random.default_rng(23)
    SY = 1.02
    p = []
    for (x, z, w, d) in ((-0.57, 0, 0.56, 1.0), (0, 0, 0.56, 1.02), (0.57, 0, 0.56, 1.0)):
        p.append(box((x, 0.06, z), (w - 0.012, 0.24, d), vary(rng, MARBLE_D, 0.06), 0.035, wob=0.01, rng=rng))
    p.append(box((0, 0.22, 0), (1.3, 0.1, 0.78), MARBLE, 0.025))
    # Pie: dos patas talladas con volutas y una hornacina con cristal violeta.
    for s in (-1, 1):
        o = [(0.0, 0), (0.24, 0), (0.24, 0.08), (0.17, 0.16), (0.15, 0.32), (0.2, 0.46), (0.3, 0.55), (0.3, 0.62), (0.0, 0.62)]
        p.append(extrude([(a * s, b) for a, b in o], 0.6, MARBLE, (s * 0.24, 0.26, 0), side=mix(MARBLE, MARBLE_D, 0.4)))
        for z in (-0.31, 0.31):
            p.append(hoop(0.06, 0.018, GOLD, (s * 0.44, 0.76, z), Z, 14, 6, GOLD_GLOSS))
            p.append(soft(ball((s * 0.44, 0.76, z), 0.03, 5, 8).paint(GOLD, GOLD_GLOSS)))
    p.append(box((0, 0.57, 0), (0.5, 0.62, 0.44), MARBLE_D, 0.02))
    for s in (-1, 1):
        p.append(extrude([(-0.17, 0), (0.17, 0), (0.17, 0.3), (0.1, 0.42), (0, 0.46), (-0.1, 0.42), (-0.17, 0.3)], 0.03, SLATE_D, (0, 0.33, s * 0.225)))
        p.append(place(crystal(0.07, 0.3, rgb("#b98cff"), 6, rng, low=0.0), (0, 0.34, s * 0.27)))
        p.append(place(crystal(0.045, 0.18, rgb("#8f6be0"), 6, rng, low=0.0), (0.08, 0.34, s * 0.29), rot(z=-16)))
        p.append(place(crystal(0.04, 0.15, rgb("#d9a8ff"), 6, rng, low=0.0), (-0.08, 0.34, s * 0.29), rot(z=18)))
    p.append(box((0, 0.9, 0), (1.5, 0.08, 0.86), MARBLE, 0.025))
    # Losa violeta con canto de oro, cenefa grabada y las tres ranuras.
    p.append(box((0, SY - 0.03, 0), (2.04, 0.1, 1.14), GOLD, 0.03, gloss=GOLD_GLOSS))
    p.append(slab((0, SY + 0.02, 0), (1.88, 0.07, 0.99), SLATE_L, 14, 1, 8, 0.03, rng))
    top = SY + 0.055
    for z in (-0.42, 0.42):
        p.append(box((0, top, z), (1.72, 0.008, 0.018), GOLD, 0.0, gloss=0.6))
    for s in (-1, 1):
        p.append(box((s * 0.86, top, 0), (0.018, 0.008, 0.84), GOLD, 0.0, gloss=0.6))
        for z in (-0.42, 0.42):
            p.append(star(0.06, 0.02, GOLD, (s * 0.86, top, z), rot(x=-90), 4, 0.4))
    for x in (-0.55, 0.0, 0.55):
        p.append(lathe([(0.15, 0), (0.19, 0.004), (0.2, 0.016), (0.17, 0.018), (0.15, 0.004)], 20, GOLD, (x, top, 0.12), gloss=GOLD_GLOSS))
        p.append(lathe([(0.155, 0), (0.155, 0.006)], 20, rgb("#241c40"), (x, top, 0.12)))
        p.append(star(0.1, 0.008, SLATE_L, (x, top + 0.007, 0.12), rot(x=-90), 6, 0.5, 0.0))
        p.append(pipe([(x, top, -0.08), (x * 0.96, top, -0.2), (x * 0.6, top, -0.3), (0, top, -0.33)], 0.008, GOLD, 12, 4, 0.6))
    # Postes del arco: columnitas de mármol con un cristal engastado.
    for s in (-1, 1):
        c = np.array([s * 1.05, 0, -0.42])
        p.append(lathe([(0.13, -0.06), (0.14, 0.06), (0.09, 0.1), (0.075, 0.2), (0.065, 1.3), (0.09, 1.34), (0.1, 1.4), (0.06, 1.42)], 12, MARBLE, c))
        for y in (0.24, 0.8, 1.26):
            p.append(hoop(0.08, 0.014, GOLD, c + Y * y, sides=14, gloss=GOLD_GLOSS))
        for k in range(4):
            d = polar(1, math.tau * k / 4 + 0.78)
            p.append(pipe([c + d * 0.07 + Y * 1.4, c + d * 0.11 + Y * 1.47, c + d * 0.05 + Y * 1.6], [0.018, 0.016, 0.006], GOLD, 7, 5, GOLD_GLOSS))
        p.append(place(crystal(0.07, 0.22, rgb("#c79bff"), 6, rng), c + Y * 1.5))
    put("RuneTable", join(p), root, reach=0.35, strength=0.5, ground=0.0)

    # Cadenas del sello: eslabones de verdad cruzando la losa y colgando por los lados.
    p = []
    ch, chl = rgb("#4a4652"), rgb("#6a6474")
    for d in (-1, 1):
        a, b = np.array([-1.04, SY + 0.09, -d * 0.42]), np.array([1.04, SY + 0.09, d * 0.42])
        pts = [a - Y * 0.42, a - Y * 0.2, a, mix(a, b, 0.25), mix(a, b, 0.5) + Y * (0.04 + 0.03 * d), mix(a, b, 0.75), b, b - Y * 0.2, b - Y * 0.42]
        line = [np.array(q) for q in pts]
        path = []
        for q, w in zip(line[:-1], line[1:]):
            n = max(1, int(round(np.linalg.norm(w - q) / 0.105)))
            path += [mix(q, w, k / n) for k in range(n)]
        path.append(line[-1])
        for k in range(len(path) - 1):
            q, w = path[k], path[k + 1]
            t = (w - q) / np.linalg.norm(w - q)
            sd = np.cross(t, Y)
            sd = X if np.linalg.norm(sd) < 0.1 else sd / np.linalg.norm(sd)
            up = np.cross(sd, t)
            ax = up if k % 2 else sd
            link = hoop(0.04, 0.014, ch if k % 2 else chl, sides=10, sec=5, gloss=0.5)
            link = place(link, scale=(1.0, 1.0, 1.75))
            p.append(place(link, (q + w) / 2, np.column_stack([np.cross(ax, t), ax, t])))
    put("Chains", join(p), root, reach=0.08, strength=0.4)

    # Piedra de runa: laja con canto biselado y zócalo de oro (el glifo va delante, en z = 0,045).
    o = [(-0.13, -0.18), (0.13, -0.18), (0.155, -0.1), (0.155, 0.1), (0.1, 0.17), (0.0, 0.2), (-0.1, 0.17), (-0.155, 0.1), (-0.155, -0.1)]
    p = [extrude([(a * 0.86, b * 0.88) for a, b in o], 0.076, SLATE_L), extrude(o, 0.056, SLATE, side=SLATE)]
    p.append(box((0, -0.2, 0), (0.32, 0.05, 0.1), GOLD, 0.014, gloss=GOLD_GLOSS))
    for s in (-1, 1):
        p.append(pipe([(s * 0.13, -0.19, 0), (s * 0.18, -0.1, 0), (s * 0.165, 0.0, 0)], [0.022, 0.018, 0.008], GOLD, 7, 6, GOLD_GLOSS))
    put("RuneStone", join(p), root, reach=0.05, strength=0.3)


# --- Espejo del Archimago ----------------------------------------------------------------------


def mirror(root):
    rng = np.random.default_rng(29)
    BASE, ARCH, HALF = 0.45, 2.45, 0.74
    back = rgb("#2a1d4a")
    p = []
    for x, w in ((-0.65, 0.64), (0, 0.64), (0.65, 0.64)):
        p.append(box((x, 0.08, 0), (w - 0.012, 0.44, 0.94), vary(rng, MARBLE_D, 0.05), 0.04, wob=0.01, rng=rng))
    p.append(box((0, 0.375, 0), (1.72, 0.15, 0.74), MARBLE, 0.035))
    p.append(box((0, 0.375, 0), (1.5, 0.06, 0.78), GOLD, 0.02, gloss=GOLD_GLOSS))
    p.append(star(0.13, 0.05, GOLD, (0, 0.17, 0.48)))
    for s in (-1, 1):
        p.append(moon(0.09, 0.03, GOLD, (s * 0.5, 0.17, 0.475), rot(y=0 if s < 0 else 180)))
        # Columnas salomónicas, con su basa y capitel.
        c = np.array([s * HALF, 0, 0.0])
        p.append(lathe([(0.12, BASE), (0.13, BASE + 0.05), (0.1, BASE + 0.08), (0.11, BASE + 0.13), (0.08, BASE + 0.16)], 12, GOLD, c, gloss=GOLD_GLOSS))
        p.append(rod(c + Y * (BASE + 0.1), c + Y * (ARCH - 0.05), 0.066, GOLD, 10, gloss=GOLD_GLOSS))
        for w in range(2):
            pts = [c + polar(0.055, s * t * math.tau * 4 + math.pi * w, BASE + 0.14 + t * (ARCH - BASE - 0.24)) for t in np.linspace(0, 1, 49)]
            p.append(pipe(pts, 0.038, GOLD_L if w else GOLD, 64, 6, GOLD_GLOSS))
        p.append(lathe([(0.075, ARCH - 0.12), (0.11, ARCH - 0.06), (0.09, ARCH - 0.03), (0.135, ARCH + 0.03), (0.135, ARCH + 0.07), (0.1, ARCH + 0.1)], 12, GOLD, c, gloss=GOLD_GLOSS))
        # Filo oscuro que hace de sombra junto al cristal.
        p.append(box((s * (HALF - 0.075), (BASE + ARCH) / 2, 0.0), (0.03, ARCH - BASE, 0.14), rgb("#7a4f17"), 0.0))
        # Volutas de follaje a media altura y en los hombros.
        for y, k in ((1.05, 1.0), (1.75, 0.8), (ARCH + 0.1, 1.15)):
            q = c + np.array([s * 0.06, y, 0])
            pts = [q, q + np.array([s * 0.14, 0.05, 0]) * k, q + np.array([s * 0.2, 0.2, 0]) * k, q + np.array([s * 0.1, 0.27, 0]) * k, q + np.array([s * 0.06, 0.19, 0]) * k, q + np.array([s * 0.11, 0.16, 0]) * k]
            p.append(pipe(pts, [0.035 * k, 0.034 * k, 0.03 * k, 0.024 * k, 0.018 * k, 0.012 * k], GOLD, 18, 6, GOLD_GLOSS))
    p.append(box((0, BASE + 0.03, 0.0), (HALF * 2, 0.09, 0.2), GOLD, 0.025, gloss=GOLD_GLOSS))
    # Arco: moldura doble con perlas y rayos.
    arc = [np.array([math.cos(a) * HALF, ARCH + math.sin(a) * HALF, 0]) for a in np.linspace(0, math.pi, 17)]
    p.append(pipe(arc, 0.085, GOLD, 34, 8, GOLD_GLOSS))
    p.append(pipe([np.array([0, ARCH, 0.05]) + (q - Y * ARCH) * 0.915 for q in arc], 0.03, rgb("#7a4f17"), 30, 5))
    for k in range(1, 12):
        a = math.pi * k / 12
        d = np.array([math.cos(a), math.sin(a), 0])
        p.append(soft(ball(d * HALF + Y * ARCH + Z * 0.085, 0.028, 5, 8).paint(GOLD_L, GOLD_GLOSS)))
        if k in (5, 6, 7):
            continue
        ln = 0.24 if k % 2 else 0.15
        q = Y * ARCH + d * (HALF + 0.06)
        p.append(rod(q, q + d * ln, 0.035, GOLD_L if k % 2 else GOLD, 5, 0.002, GOLD_GLOSS))
    # Trasera de madera oscura con una luna grabada.
    o = [(-HALF, BASE), (HALF, BASE)] + [(math.cos(a) * HALF, ARCH + math.sin(a) * HALF) for a in np.linspace(0, math.pi, 17)]
    p.append(extrude(o, 0.06, back, (0, 0, -0.07)))
    p.append(moon(0.32, 0.03, GOLD, (0, 2.0, -0.11)))
    for x, y in ((0.3, 2.5), (-0.38, 1.6), (0.36, 1.5), (-0.2, 2.75)):
        p.append(star(0.08, 0.03, GOLD, (x, y, -0.11)))
    for x in (-0.4, 0, 0.4):
        p.append(box((x, 0.95, -0.11), (0.34, 0.6, 0.03), light(back, 0.12), 0.012))
    # Remate: peana con hojas para el escudo del rango.
    ty = ARCH + HALF
    p.append(lathe([(0.17, 0), (0.18, 0.04), (0.1, 0.08), (0.09, 0.12), (0.14, 0.17), (0.12, 0.2)], 12, GOLD, (0, ty, 0), gloss=GOLD_GLOSS))
    for s in (-1, 1):
        pts = [np.array([s * 0.1, ty + 0.06, 0]), np.array([s * 0.3, ty + 0.02, 0]), np.array([s * 0.42, ty + 0.16, 0]), np.array([s * 0.36, ty + 0.3, 0]), np.array([s * 0.28, ty + 0.22, 0])]
        p.append(pipe(pts, [0.05, 0.045, 0.036, 0.024, 0.012], GOLD, 16, 6, GOLD_GLOSS))
    p.append(place(crystal(0.05, 0.14, PINK, 6, rng), (0, ty + 0.02, 0.17)))
    put("Mirror", join(p), root, reach=0.25, strength=0.45, ground=0.0)


# --- Trofeos -----------------------------------------------------------------------------------


def trophies(root):
    rng = np.random.default_rng(37)
    p = [lathe([(0.44, -0.15), (0.45, 0.08), (0.4, 0.12), (0.38, 0.18), (0.27, 0.22), (0.23, 0.32), (0.21, 0.6), (0.23, 0.88), (0.28, 0.96), (0.33, 1.02), (0.35, 1.06)], 8, MARBLE, angle=40, phase=22.5),
         lathe([(0.35, 1.05), (0.38, 1.08), (0.38, 1.14), (0.34, 1.18)], 8, GOLD, angle=30, gloss=GOLD_GLOSS, phase=22.5),
         hoop(0.255, 0.022, GOLD, (0, 0.29, 0), sides=20, gloss=GOLD_GLOSS), hoop(0.25, 0.02, GOLD, (0, 0.9, 0), sides=20, gloss=GOLD_GLOSS)]
    for k in range(4):
        d = polar(1, math.tau * k / 4)
        p.append(star(0.09, 0.04, GOLD, d * 0.215 + Y * 0.6, heading(d)))
    p += leafy(rng, (0.36, 0.12, 0.16), (0.1, 0.05, 0.1), 10, 0.14)
    put("Pedestal", join(p), root, reach=0.3, strength=0.5, ground=0.0)
    # Esfera armilar para la chispa eterna.
    c = Y * 1.56
    p = [lathe([(0.12, 1.17), (0.13, 1.2), (0.05, 1.23), (0.035, 1.27)], 12, GOLD, gloss=GOLD_GLOSS)]
    for ax, r, col in ((X, 0.31, GOLD), ((0.5, 1, 0.1), 0.285, GOLD_L), ((-0.7, 0.8, 0.5), 0.26, GOLD)):
        p.append(hoop(r, 0.014, col, c, ax, 30, 6, GOLD_GLOSS, 0.026))
    for k in range(8):
        a = math.tau * k / 8
        p.append(soft(ball(c + _hoop_point((0.5, 1, 0.1), 0.3, a), 0.024, 5, 7).paint(GOLD_L, GOLD_GLOSS)))
    put("ArmillarySphere", join(p), root)
    # Frasco del vórtice: vidrio, y el tapón con su cuello de oro y lacre.
    put("Jar", lathe([(0.2, 1.18), (0.235, 1.22), (0.24, 1.5), (0.2, 1.62), (0.12, 1.68), (0.12, 1.73)], 12, np.ones(3), angle=5), root)
    p = [hoop(0.13, 0.02, GOLD, (0, 1.7, 0), sides=18, gloss=GOLD_GLOSS), hoop(0.24, 0.016, GOLD, (0, 1.21, 0), sides=22, gloss=GOLD_GLOSS),
         lathe([(0.11, 1.72), (0.125, 1.76), (0.12, 1.84), (0.08, 1.86)], 12, WOOD_L), star(0.06, 0.03, RUG, (0, 1.86, 0), rot(x=-90), gloss=0.3),
         pipe([(0.13, 1.7, 0), (0.19, 1.62, 0.02), (0.2, 1.5, 0.05)], 0.008, GOLD, 8, 4, 0.6),
         extrude([(-0.05, -0.09), (0.05, -0.09), (0.05, 0.03), (0, 0.07), (-0.05, 0.03)], 0.012, PAGE, (0.245, 1.45, 0.06), rot(y=78))]
    put("Cork", join(p), root)
    # Losa del Rompefacetas: hexágono tallado de cantos biselados (centro en el origen).
    v = lambda r, z: [(math.cos(math.tau * k / 6 + 0.2) * r, math.sin(math.tau * k / 6 + 0.2) * r, z) for k in range(6)]  # noqa: E731
    pts = v(0.3, 0.085) + v(0.43, 0.02) + v(0.43, -0.02) + v(0.3, -0.085)
    f = [list(range(6)), list(range(18, 24))]
    for r in range(3):
        f += [[r * 6 + k, r * 6 + (k + 1) % 6, r * 6 + 6 + (k + 1) % 6, r * 6 + 6 + k] for k in range(6)]
    put("Slab", solid(pts, f, (1, 1, 1), 1.0), root)


def _hoop_point(axis, r, a):
    b = basis(np.asarray(axis, float)).T
    return b @ np.array([math.cos(a) * r, 0, math.sin(a) * r])


def sanctum(root):
    temple(root)
    lectern(root)
    candles(root)
    bookshelf(root, "Bookshelf", 1)
    bookshelf(root, "Bookshelf2", 2)
    ball_stand(root)
    potions(root)
    banner(root)
    runes(root)
    telescope(root)
    star_map(root)
    lanterns(root)
    rune_table(root)
    mirror(root)
    trophies(root)


if __name__ == "__main__":
    main({"sanctum": sanctum}, ROOT / "game/sanctum/models")
