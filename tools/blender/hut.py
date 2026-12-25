"""La casucha del aprendiz -> game/world/models/hut.glb   (python tools/blender/hut.py)

Casa de entramado con tejado de sombrero de mago, y dentro la cama, la mesa del aprendiz, la
chimenea, el caldero... Las medidas son las de `world/apprentice_hut.gd` (W, D, H, DOOR_*): si
cambian allí, cambiarlas aquí; si se mueve un mueble, mover también su collider
(`_build_furniture_collision`; lo comprueba `tests/smoke/hut_smoke.gd`). Colisiones, luces, puerta y llamas siguen en el código del juego.
"""

import math

import numpy as np
from forge import *  # noqa: F403

W, D, H, DOOR_W, DOOR_H, T = 4.6, 4.2, 2.7, 1.2, 2.15, 0.2
HW, HD = W / 2, D / 2
PLASTER, PLASTER_2 = rgb("#efe2cf"), rgb("#d9c6b4")
WOOD, WOOD_D, WOOD_L = rgb("#8a5a3b"), rgb("#5e3a26"), rgb("#a8754c")
ROOF, ROOF_D = rgb("#5b3f9e"), rgb("#43307a")
STONE, STONE_D = rgb("#b9b3c4"), rgb("#8c86a0")
GOLD, PAGE, VIOLET = rgb("#d8a23a"), rgb("#f1e8d8"), rgb("#654fae")
RUG, RUG_E = rgb("#a8384a"), rgb("#e0b04a")
CYAN, PINK, GREEN, HONEY = rgb("#a5dae5"), rgb("#ff7ad9"), rgb("#7be36b"), rgb("#ffd27a")
IRON, IRON_L = rgb("#3a3446"), rgb("#5a5468")
LEAF, LEAF_L = rgb("#3f8f3a"), rgb("#6cc152")
STONES = [STONE, light(STONE, 0.15), STONE_D, mix(STONE, PLASTER_2, 0.5)]
BOOKS = [RUG, VIOLET, rgb("#2f6b8a"), GOLD, rgb("#3f7a4a"), rgb("#c46a3a")]


# --- Trastos sueltos ---------------------------------------------------------------------------


def book(rng, w, h, t, color, at, r=None):
    """Libro de pie (lomo hacia +X): tapas, lomo con nervios dorados y hojas."""
    c = vary(rng, color, 0.1)
    p = [
        box((0, h / 2, 0), (w, h, t), c, 0.008),
        box((-0.012, h / 2, 0), (w - 0.012, h - 0.03, t - 0.02), PAGE, 0.0),
    ]
    p[0] = box((w / 2 - 0.01, h / 2, 0), (0.024, h, t + 0.006), c, 0.008)
    for s in (-1, 1):
        p.append(box((0, h / 2, s * (t / 2 - 0.004)), (w, h, 0.009), c, 0.003))
    for y in (0.2, 0.8):
        p.append(box((w / 2 + 0.002, h * y, 0), (0.012, 0.012, t + 0.01), GOLD, 0.0, gloss=0.7))
    return place(join(p), at, r)


def flask(kind, color, at, s=1.0):
    """Frasco de poción: redondo, cónico o de cuello largo, con su corcho y el líquido dentro."""
    glass = light(color, 0.55)
    liq = color
    if kind == 0:
        prof = [(0.05, 0), (0.085, 0.03), (0.1, 0.09), (0.085, 0.15), (0.035, 0.185), (0.03, 0.25), (0.042, 0.262)]
        col = [liq, liq, liq, glass, glass, glass]
    elif kind == 1:
        prof = [(0.095, 0), (0.1, 0.02), (0.07, 0.11), (0.03, 0.2), (0.028, 0.26), (0.042, 0.272)]
        col = [liq, liq, liq, glass, glass]
    else:
        prof = [(0.055, 0), (0.06, 0.02), (0.06, 0.14), (0.03, 0.18), (0.028, 0.29), (0.04, 0.3)]
        col = [liq, liq, glass, glass, glass]
    top = prof[-1][1]
    g = join([
        lathe(prof, 12, np.array(col), gloss=GLASS_GLOSS, angle=60),
        lathe([(0.024, top - 0.01), (0.03, top + 0.045)], 7, rgb("#b98a5a")),
        lathe([(prof[2][0] + 0.002, 0.06), (prof[2][0] + 0.002, 0.1)], 12, PAGE) if kind == 2 else None,
    ])
    return place(g, at, scale=s)


def candle(h, r, at, rng, dish=True):
    """Vela con goterones (y platillo de latón)."""
    wax = rgb("#f4e9cf")
    p = [lathe([(r, 0), (r * 0.96, h * 0.9), (r * 1.05, h), (r * 0.7, h - 0.008)], 10, wax, angle=50)]
    for k in range(4):
        a = rng.uniform(0, math.tau)
        ln = rng.uniform(0.25, 0.7) * h
        e = np.array([math.cos(a), 0, math.sin(a)]) * r
        p.append(pipe([e + Y * h, e * 1.12 + Y * (h - ln * 0.6), e * 1.1 + Y * (h - ln)],
                      [0.008, 0.01, 0.013], wax, 5, 5))
    p.append(rod((0, h - 0.01, 0), (0.004, h + 0.025, 0), 0.004, IRON, 4))
    if dish:
        p.append(lathe([(r * 1.2, -0.012), (r * 2.4, 0.004), (r * 2.5, 0.022), (r * 2.2, 0.012), (r, 0.008)],
                       14, GOLD, gloss=GOLD_GLOSS))
        p.append(hoop(0.028, 0.006, GOLD, (r * 2.6, 0.02, 0), X, 10, 5, GOLD_GLOSS))
    return place(join(p), at)


def leafy(rng, at, spread, n, size, up=0.5, colors=(LEAF, LEAF_L)):
    """Mata de hojas: óvalos doblados en todas direcciones."""
    out = []
    for _ in range(n):
        a = rng.uniform(0, math.tau)
        d = np.array([math.cos(a), rng.uniform(0.1, 1.0) * up * 2, math.sin(a)])
        d /= np.linalg.norm(d)
        p = np.asarray(at) + d * np.asarray(spread) * rng.uniform(0.3, 1.0)
        ln = size * rng.uniform(0.7, 1.2)
        out.append(leaf(p, d, ln, size * 0.32, mix(colors[0], colors[1], rng.random())))
    return out


def blossom(rng, at, r, color):
    out = [soft(ball(at, (r * 0.4, r * 0.35, r * 0.4), 3, 5).paint(HONEY))]
    for k in range(5):
        a = math.tau * k / 5 + rng.uniform(-0.2, 0.2)
        d = np.array([math.cos(a), 0.25, math.sin(a)])
        out.append(leaf(np.asarray(at), d, r * 1.15, r * 0.42, color, fold=-0.15))
    return out


def crystal(r, h, color, sides=6, rng=None, tip=0.45, low=0.25):
    """Cristal tallado de dos puntas, con la cara de luz más clara."""
    off = 0.0 if rng is None else rng.uniform(0, 60)
    g = lathe([(0, -h * low), (r, 0), (r * 0.92, h * (1 - tip)), (0, h)], sides, color, angle=5, gloss=0.9, phase=off)
    k = (g.n @ np.array([-0.5, 0.6, 0.5]))[:, None]
    g.c = np.clip(g.c * (1 + 0.35 * k), 0, 1)
    return g


# --- La casa -----------------------------------------------------------------------------------


def shell(root):
    rng = np.random.default_rng(4)
    p = []
    # Tablones del suelo, cada uno partido por un sitio distinto y clavado.
    x = -HW - T
    n = 13
    pw = (W + 2 * T) / n
    for i in range(n):
        cut = rng.uniform(-1.2, 1.2)
        for a, b in ((-HD - T, cut), (cut, HD + T)):
            c = vary(rng, mix(WOOD, WOOD_L, rng.random()), 0.09)
            seg = slab((x + pw * (i + 0.5), 0.07 + rng.uniform(-0.004, 0.004), (a + b) / 2),
                       (pw - 0.014, 0.14, b - a - 0.012), c, 1, 1, 5, 0.035, rng)
            p.append(seg)
            for z in (a + 0.06, b - 0.06):
                for s in (-0.3, 0.3):
                    if abs(z) < HD:
                        p.append(box((x + pw * (i + 0.5 + s), 0.142, z), (0.016, 0.008, 0.016), IRON_L, 0.0))
    p.append(box((0, 0.05, 0), (W + 2 * T, 0.1, D + 2 * T), dark(WOOD_D, 0.5), 0.0))
    # Paredes de yeso.
    side = HW + T - DOOR_W / 2
    walls = [
        ((0, H / 2, HD + T / 2), (W + 2 * T, H, T), 12, 7, 1),
        ((-HW - T / 2, H / 2, 0), (T, H, D), 1, 7, 11),
        ((HW + T / 2, H / 2, 0), (T, H, D), 1, 7, 11),
        ((-(DOOR_W + side) / 2, H / 2, -HD - T / 2), (side, H, T), 5, 7, 1),
        (((DOOR_W + side) / 2, H / 2, -HD - T / 2), (side, H, T), 5, 7, 1),
        ((0, (DOOR_H + H) / 2, -HD - T / 2), (DOOR_W, H - DOOR_H, T), 4, 2, 1),
    ]
    for c, s, nx, ny, nz in walls:
        p.append(slab(c, s, PLASTER, nx, ny, nz, 0.018, rng))
    # Desconchones: asoman los ladrillos.
    brick = rgb("#b5705a")
    for wall, y0, u0 in (("l", 1.95, -1.5), ("r", 0.95, 1.45), ("b", 2.05, 1.0), ("b", 0.95, -1.5)):
        for k in range(4):
            for j in range(3 - k % 2 - (k == 3)):
                u, y = u0 + (j - 0.5 + 0.5 * (k % 2)) * 0.2 + rng.uniform(-0.02, 0.02), y0 + (k - 1.5) * 0.095
                c = vary(rng, brick, 0.12)
                if wall == "b":
                    p.append(box((u, y, HD + T), (0.185, 0.082, 0.03), c, 0.012))
                else:
                    sx = -1 if wall == "l" else 1
                    p.append(box((sx * (HW + T), y, u), (0.03, 0.082, 0.185), c, 0.012))
    # Zócalo de piedra por fuera.
    for sx, sz in ((0, 1), (-1, 0), (1, 0)):
        ln = (W if sz else D) + 2 * T + 0.1
        u = -ln / 2
        while u < ln / 2 - 0.05:
            w = min(rng.uniform(0.24, 0.46), ln / 2 - u)
            for row, hh in ((0, 0.26), (1, 0.2)):
                c = vary(rng, STONES[rng.integers(4)], 0.08)
                y = -0.08 + (0.17 if row == 0 else 0.4)
                h2 = hh * rng.uniform(0.92, 1.1)
                off = u + w / 2 + (0.1 if row else 0.0)
                if off + w / 2 > ln / 2 + 0.05:
                    continue
                pos = (off, y, HD + T + 0.02) if sz else (sx * (HW + T + 0.02), y, off)
                size = (w - 0.02, h2, 0.14) if sz else (0.14, h2, w - 0.02)
                p.append(box(pos, size, c, 0.035, wob=0.015, rng=rng))
            u += w
    for sx in (-1, 1):
        for row in range(2):
            u = DOOR_W / 2 + 0.16
            while u < HW + T:
                w = min(rng.uniform(0.25, 0.45), HW + T + 0.05 - u)
                if w > 0.08:
                    p.append(box((sx * (u + w / 2), 0.09 + 0.23 * row, -HD - T - 0.02), (w - 0.02, 0.22, 0.14),
                                 vary(rng, STONES[rng.integers(4)], 0.08), 0.035, wob=0.015, rng=rng))
                u += w
    # Entramado: postes, durmientes, travesaños y tornapuntas.
    def timber(a, b, w=0.17, d=0.1, c=WOOD_D, hint=Z):
        p.append(beam(a, b, w, d, vary(rng, c, 0.07), 0.025, hint, wob=0.012, rng=rng))

    for sx in (-1, 1):
        for sz in (-1, 1):
            timber((sx * (HW + T / 2), 0.0, sz * (HD + T / 2)), (sx * (HW + T / 2), H, sz * (HD + T / 2)), 0.32, 0.32)
        o = sx * (HW + T + 0.01)
        for y in (0.58, 1.02 + 1.5):
            timber((o, y, -HD), (o, y, HD), 0.1, 0.16, hint=Y)
        for z in (-0.78, 0.78):
            timber((o, 0.6, z), (o, 2.5, z), 0.1, 0.15, hint=Z)
        for s in (-1, 1):
            timber((o, 0.66, s * 0.86), (o, 1.75, s * (HD - 0.1)), 0.09, 0.13, hint=X)
    o = HD + T + 0.01
    for y in (0.58, 2.52):
        timber((-HW, y, o), (HW, y, o), 0.16, 0.1, hint=Z)
    for xx in (-1.15, 0.0, 1.15):
        timber((xx, 0.6, o), (xx, 2.5, o), 0.15, 0.1)
    timber((-1.08, 0.66, o), (-0.08, 2.45, o), 0.13, 0.08)
    timber((1.08, 0.66, o), (0.08, 2.45, o), 0.13, 0.08)
    for sx in (-1, 1):
        o = -HD - T - 0.01
        timber((sx * (DOOR_W / 2 + 0.14), 0.58, o), (sx * HW, 0.58, o), 0.14, 0.1)
        timber((sx * (DOOR_W / 2 + 0.2), 2.52, o), (sx * HW, 2.52, o), 0.14, 0.1)
        timber((sx * (DOOR_W / 2 + 0.24), 0.66, o), (sx * (HW - 0.12), 1.8, o), 0.12, 0.08)
        # Marco de la puerta, con jambas gruesas.
        timber((sx * (DOOR_W / 2 + 0.07), 0.0, -HD - T / 2), (sx * (DOOR_W / 2 + 0.07), DOOR_H + 0.02, -HD - T / 2),
               0.15, T + 0.14, WOOD)
    timber((-DOOR_W / 2 - 0.26, DOOR_H + 0.08, -HD - T / 2), (DOOR_W / 2 + 0.26, DOOR_H + 0.08, -HD - T / 2),
           0.17, T + 0.18, WOOD)
    # Friso de tablas por dentro, con zócalo y listón.
    top = 1.17
    back = dark(WOOD_D, 0.4)
    for sx in (-1, 1):
        p.append(box((sx * (HW - 0.012), 0.65, 0), (0.02, 1.0, D), back, 0.0))
        u = (HW + DOOR_W / 2 + 0.14) / 2
        p.append(box((sx * u, 0.65, -HD + 0.012), (HW - DOOR_W / 2 - 0.14, 1.0, 0.02), back, 0.0))
    p.append(box((-0.83, 0.65, HD - 0.012), (2 * (HW - 0.83), 1.0, 0.02), back, 0.0))

    def wain(a, b, fixed, axis):
        u = a
        while u < b - 0.02:
            w = min(rng.uniform(0.15, 0.21), b - u)
            c = vary(rng, WOOD, 0.09)
            if axis == "x":
                p.append(slab((u + w / 2, 0.14 + (top - 0.14) / 2, fixed), (w - 0.012, top - 0.14, 0.05), c, 1, 4, 1, 0.03, rng))
            else:
                p.append(slab((fixed, 0.14 + (top - 0.14) / 2, u + w / 2), (0.05, top - 0.14, w - 0.012), c, 1, 4, 1, 0.03, rng))
            u += w

    wain(-HW, 0.64, HD - 0.025, "x")
    wain(1.96, HW, HD - 0.025, "x")
    wain(-HD, HD, -HW + 0.025, "z")
    wain(-HD, HD, HW - 0.025, "z")
    wain(-HW, -DOOR_W / 2 - 0.14, -HD + 0.025, "x")
    wain(DOOR_W / 2 + 0.14, HW, -HD + 0.025, "x")
    for y, h, d, c in ((top + 0.02, 0.06, 0.11, WOOD_D), (0.21, 0.15, 0.08, WOOD_D)):
        p.append(box((-0.83, y, HD - d / 2), (2 * (HW - 0.83), h, d), c, 0.015))
        for sx in (-1, 1):
            p.append(box((sx * (HW - d / 2), y, 0), (d, h, D), c, 0.015))
            u = (HW + DOOR_W / 2 + 0.14) / 2
            p.append(box((sx * u, y, -HD + d / 2), (HW - DOOR_W / 2 - 0.14, h, d), c, 0.015))
    # Techo de tablas y vigas labradas, con sus ménsulas.
    for i in range(12):
        ww = (W + 2 * T) / 12
        p.append(slab((-HW - T + ww * (i + 0.5), H + 0.07, 0), (ww - 0.012, 0.14, D + 2 * T),
                      vary(rng, dark(WOOD, 0.22), 0.08), 1, 1, 8, 0.03, rng))
    for i in range(3):
        z = -HD + D * (i + 1) / 4
        p.append(box((0, H - 0.1, z), (W, 0.2, 0.19), vary(rng, WOOD, 0.06), 0.03, wob=0.01, rng=rng))
        for sx in (-1, 1):
            p.append(beam((sx * (HW - 0.02), H - 0.55, z), (sx * (HW - 0.4), H - 0.16, z), 0.09, 0.12, WOOD_D, 0.02))
    g = grade(join(p), -0.1, 0.7, 0.84, 1.0)
    put("Shell", g, root, reach=0.55, strength=0.62)


def roof(root):
    rng = np.random.default_rng(9)
    y0 = H + 0.14
    shades = [ROOF, light(ROOF, 0.08), ROOF_D, mix(ROOF, rgb("#7a4fb8"), 0.5)]
    p = []
    # Ala: cuerpo de tablas por debajo y tres filas de escamas por encima, un poco caída.
    under = [(2.2, y0 + 0.02), (3.3, y0 - 0.02), (3.95, y0 - 0.17), (4.02, y0 - 0.12), (3.3, y0 + 0.14), (2.9, y0 + 0.24)]
    p.append(lathe(under, 40, [dark(WOOD, 0.25), dark(WOOD, 0.2), WOOD_D, ROOF_D, ROOF_D], angle=50))
    for k in range(20):
        a = math.tau * k / 20
        d = np.array([math.cos(a), 0, math.sin(a)])
        p.append(beam(d * 2.75 + Y * (y0 - 0.04), d * 3.86 + Y * (y0 - 0.19), 0.09, 0.08, vary(rng, WOOD_D, 0.08), 0.015))

    def brim(y):
        return float(np.interp(y, [y0 - 0.15, y0 + 0.12, y0 + 0.3], [4.08, 3.4, 2.95]))

    p.append(scale_roof(brim, y0 - 0.15, y0 + 0.3, 4, 0.34, shades, rng, 0.05, overlap=1.4))
    # Cinta dorada con hebilla.
    band = [(3.0, y0 + 0.2), (3.06, y0 + 0.24), (3.0, y0 + 0.5), (2.9, y0 + 0.52)]
    p.append(lathe(band, 40, GOLD, gloss=0.5, angle=50))
    p.append(lathe([(3.05, y0 + 0.29), (3.05, y0 + 0.33)], 40, light(GOLD, 0.35), gloss=0.7))
    p.append(lathe([(3.02, y0 + 0.41), (3.02, y0 + 0.45)], 40, light(GOLD, 0.35), gloss=0.7))
    bz = -3.02
    for a, b, s in (((-0.3, 0), (-0.3, 0.42), 1), ((0.3, 0), (0.3, 0.42), 1), ((-0.34, 0), (0.34, 0), 1), ((-0.34, 0.42), (0.34, 0.42), 1),
                    ((0.0, 0.02), (0.0, 0.4), 1)):
        p.append(beam((a[0], y0 + 0.16 + a[1], bz - 0.06), (b[0], y0 + 0.16 + b[1], bz - 0.04), 0.08, 0.07, light(GOLD, 0.2), 0.02, gloss=GOLD_GLOSS))
    # Cono cóncavo que se tuerce hacia arriba.
    ys = [y0 + 0.48, y0 + 1.1, y0 + 1.9, y0 + 2.7, y0 + 3.3]
    rs = [2.95, 2.18, 1.35, 0.74, 0.47]

    def rad(y):
        return float(np.interp(y, ys, rs))

    def shift(y):
        k = max(0.0, (y - y0 - 1.2) / 2.1)
        return np.array([0.62, 0.2]) * k**2

    v, f = [], []
    m = 28
    levels = np.linspace(ys[0], ys[-1], 12)
    for y in levels:
        s = shift(y)
        for j in range(m):
            a = math.tau * j / m
            v.append((s[0] + math.cos(a) * rad(y) * 0.985, y, s[1] + math.sin(a) * rad(y) * 0.985))
    for i in range(len(levels) - 1):
        for j in range(m):
            f.append([i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j])
    f += [list(range(m)), list(range((len(levels) - 1) * m, len(levels) * m))]
    p.append(solid(v, f, dark(ROOF_D, 0.25)))
    p.append(scale_roof(rad, ys[0], ys[-1], 12, 0.36, shades, rng, 0.055, shift, 1.42))
    # La punta: tela que se dobla y cuelga, con la estrella.
    s = shift(ys[-1])
    pts = [(s[0], ys[-1] - 0.12, s[1]), (s[0] + 0.22, ys[-1] + 0.42, s[1] + 0.08), (s[0] + 0.62, ys[-1] + 0.78, s[1] + 0.2),
           (s[0] + 1.08, ys[-1] + 0.74, s[1] + 0.33), (s[0] + 1.32, ys[-1] + 0.4, s[1] + 0.4)]
    tip = tube(pts, [0.5, 0.36, 0.24, 0.13, 0.04], 14, 14)
    tip.paint(mix(ROOF, light(ROOF, 0.12), tip.along))
    p.append(soft(tip))
    for k, q in ((0.03, 0.51), (0.34, 0.36)):
        c = np.array(pts[0]) * (1 - k * 3) + np.array(pts[1]) * k * 3 if k > 0.1 else np.array(pts[0]) + Y * 0.12
        p.append(hoop(q + 0.01, 0.03, GOLD, c, np.array(pts[1]) - np.array(pts[0]), 18, 6, GOLD_GLOSS))
    end = np.array(pts[-1])
    p.append(rod(end + Y * 0.05, end - Y * 0.16, 0.012, GOLD, 5, gloss=0.8))
    p.append(star(0.26, 0.12, HONEY, end - Y * 0.36, rot(y=25)))
    # Estrellas y lunas bordadas por el cono.
    for k in range(9):
        a = math.tau * k / 9 + 0.35
        y = y0 + 0.85 + (k * 0.77 % 1.0) * 1.6
        sh = shift(y)
        d = np.array([math.cos(a), 0, math.sin(a)])
        q = np.array([sh[0], y, sh[1]]) + d * (rad(y) + 0.05)
        n = d + Y * 0.75
        p.append(star(0.17 - 0.03 * (k % 3), 0.05, light(GOLD, 0.15), q, heading(n) @ rot(z=17 * k)))
    # Un remiendo cosido.
    a = -1.95
    y = y0 + 1.15
    d = np.array([math.cos(a), 0, math.sin(a)])
    r = heading(d + Y * 0.8)
    q = d * (rad(y) + 0.07) + Y * y
    p.append(box(q, (0.62, 0.56, 0.03), rgb("#b0567c"), 0.012, r @ rot(z=8)))
    for k in range(12):
        t = k / 12 * 4
        i, u = int(t), t % 1 - 0.35
        e = [(u * 0.62, 0.28), (0.31, -u * 0.56), (-u * 0.62, -0.28), (-0.31, u * 0.56)][i]
        ang = 90 if i % 2 == 0 else 0
        p.append(box(q + r @ rot(z=8) @ np.array([e[0], e[1], 0.02]), (0.1, 0.022, 0.02), HONEY, 0.004, r @ rot(z=8 + ang)))
    put("Roof", join(p), root, reach=0.5, strength=0.5)


def chimney(root):
    rng = np.random.default_rng(12)
    p = []
    cx = 1.3
    # Tiro exterior, algo torcido, con corona y chimenea de barro.
    for k in range(3):
        p.append(masonry((cx + 0.03 * k, H + 0.75 + 0.8 * k, HD - 0.4), (0.76 - 0.06 * k, 0.82, 0.76 - 0.06 * k), STONES, rng, 0.2, proud=0.05))
    top = H + 2.36
    p.append(box((cx + 0.06, top + 0.04, HD - 0.4), (0.92, 0.14, 0.92), STONE_D, 0.04, wob=0.02, rng=rng))
    for s in (-1, 1):
        p.append(lathe([(0.15, 0), (0.13, 0.05), (0.11, 0.3), (0.145, 0.34), (0.145, 0.38), (0.09, 0.37)], 12,
                       rgb("#b5674a"), (cx + 0.06 + 0.2 * s, top + 0.1, HD - 0.4)))
    # Hogar: jambas, arco de dovelas, fondo negro de hollín, repisa y campana.
    z = HD - 0.25
    for s in (-1, 1):
        p.append(masonry((cx + s * 0.52, 0.55, z), (0.28, 0.94, 0.48), STONES, rng, 0.19, proud=0.03))
    n = 7
    for k in range(n):
        a0 = math.pi * (k + 0.5) / n
        c = np.array([cx + math.cos(a0) * 0.47, 0.72 + math.sin(a0) * 0.34, z])
        p.append(box(c, (0.17, 0.19, 0.5), vary(rng, STONES[k % 3], 0.07), 0.03, rot(z=math.degrees(a0) - 90), top=(1.15, 1.0)))
    p.append(box((cx, 1.13, z + 0.02), (1.26, 0.12, 0.44), STONE_D, 0.02))
    p.append(box((cx, 0.55, HD - 0.03), (0.84, 1.0, 0.04), rgb("#1b1218"), 0.0))
    p.append(box((cx, 0.165, z - 0.1), (1.5, 0.06, 0.78), STONE_D, 0.025, wob=0.01, rng=rng))
    p.append(box((cx, 1.25, z - 0.06), (1.62, 0.1, 0.66), WOOD_D, 0.03, wob=0.01, rng=rng))
    for s in (-1, 1):
        p.append(box((cx + s * 0.62, 1.13, z - 0.2), (0.12, 0.16, 0.2), WOOD, 0.03))
    p.append(masonry((cx, 2.0, HD - 0.16), (0.96, 1.4, 0.32), STONES, rng, 0.21, proud=0.03))
    # Leña y morillos.
    for k, (dx, y, a) in enumerate(((-0.12, 0.26, 12), (0.14, 0.26, -10), (0.0, 0.36, 28))):
        c, r = np.array([cx + dx, y, HD - 0.24]), rot(y=a)
        e = r @ np.array([0.26, 0, 0.0])
        p.append(rod(c - e, c + e, 0.055, vary(rng, dark(WOOD_D, 0.25), 0.1), 8))
    for s in (-1, 1):
        p.append(rod((cx + s * 0.27, 0.18, HD - 0.46), (cx + s * 0.27, 0.44, HD - 0.46), 0.018, IRON, 6, gloss=IRON_GLOSS))
        p.append(soft(ball((cx + s * 0.27, 0.46, HD - 0.46), 0.035, 6, 8).paint(GOLD, GOLD_GLOSS)))
    # Encima de la repisa: reloj de arena, vela, calavera de gato... y un cuadro del cristal.
    y = 1.3
    p.append(candle(0.16, 0.03, (cx - 0.6, y + 0.012, z - 0.12), rng))
    for yy in (0.0, 0.2):
        p.append(lathe([(0.065, yy), (0.065, yy + 0.02)], 8, GOLD, (cx + 0.58, y, z - 0.12), gloss=GOLD_GLOSS))
    p.append(lathe([(0.045, 0.02), (0.05, 0.06), (0.012, 0.11), (0.05, 0.16), (0.045, 0.2)], 10,
                   np.array([HONEY, HONEY, light(CYAN, 0.5), light(CYAN, 0.5)]), (cx + 0.58, y, z - 0.12), gloss=1.0))
    p.append(flask(0, PINK, (cx + 0.36, y, z - 0.1), 0.85))
    p.append(box((cx, 1.98, HD - 0.35), (0.62, 0.52, 0.05), GOLD, 0.02, gloss=0.6))
    p.append(box((cx, 1.98, HD - 0.375), (0.5, 0.4, 0.03), rgb("#2a4c8c"), 0.0))
    p.append(box((cx, 1.83, HD - 0.392), (0.5, 0.1, 0.012), LEAF, 0.0))
    for dx, h, w in ((0, 0.26, 0.07), (-0.09, 0.15, 0.05), (0.09, 0.17, 0.05)):
        p.append(extrude([(-w, 0), (-w * 0.8, h * 0.7), (0, h), (w * 0.8, h * 0.7), (w, 0)], 0.012, light(CYAN, 0.1 if dx else 0.4),
                         (cx + dx, 1.84, HD - 0.402)))
    put("Chimney", join(p), root, reach=0.4, strength=0.65)


def outside(root):
    rng = np.random.default_rng(21)
    p = []
    for sx in (-1, 1):
        o = sx * (HW + T + 0.03)
        rr = rot(y=90 * sx)

        def w(x, y, z, sx=sx, o=o):
            """Local de la ventana: x a lo ancho, z hacia fuera."""
            return (o + sx * z, y, -sx * x)

        # Marco, dos contraventanas de tablas con una luna calada y herrajes.
        for x in (-0.56, 0.56):
            p.append(box(w(x, 1.55, 0.02), (0.1, 1.08, 0.12), WOOD, 0.02, rr))
        for y, ww in ((1.0, 1.36), (2.1, 1.4)):
            p.append(box(w(0, y, 0.03), (ww, 0.11, 0.17), WOOD, 0.025, rr))
        for s in (-1, 1):
            for k in range(3):
                p.append(box(w(s * (0.1 + 0.155 * k), 1.55, 0.05), (0.145, 0.96, 0.05), vary(rng, ROOF, 0.09), 0.012, rr))
            for y in (1.24, 1.86):
                p.append(box(w(s * 0.26, y, 0.085), (0.46, 0.055, 0.025), IRON_L, 0.008, rr, gloss=IRON_GLOSS))
            mo = [(math.cos(a) * 0.1, math.sin(a) * 0.1) for a in np.linspace(0.6, math.tau - 0.6, 12)]
            mo += [(0.045 + math.cos(a) * 0.075, math.sin(a) * 0.075) for a in np.linspace(math.tau - 1.0, 1.0, 9)]
            p.append(extrude([(a * s, b) for a, b in mo], 0.02, HONEY, w(s * 0.26, 1.56, 0.085), rr, gloss=0.6))
        # Jardinera con flores que rebosan.
        p.append(box(w(0, 0.93, 0.2), (1.16, 0.2, 0.26), WOOD_L, 0.025, rr, wob=0.01, rng=rng))
        p.append(box(w(0, 1.02, 0.2), (1.2, 0.05, 0.3), WOOD, 0.012, rr))
        for s in (-0.42, 0.42):
            p.append(beam(w(s, 0.62, 0.03), w(s, 0.86, 0.26), 0.06, 0.06, WOOD_D, 0.012))
        for k in range(9):
            q = np.array(w(-0.5 + k * 0.125, 1.05, 0.2 + rng.uniform(-0.05, 0.07)))
            p += leafy(rng, q, (0.07, 0.05, 0.07), 5, 0.13)
            p += blossom(rng, q + Y * rng.uniform(0.09, 0.17), 0.062, [PINK, HONEY, CYAN, rgb("#f2f6ff")][k % 4])
        for k in range(5):
            q = np.array(w(-0.46 + k * 0.23, 0.98, 0.34))
            p.append(pipe([q, q - Y * 0.14 + np.array([sx * 0.05, 0, 0]), q - Y * rng.uniform(0.22, 0.36)], [0.012, 0.01, 0.005], LEAF, 6, 5))
            p += leafy(rng, q - Y * 0.15, (0.03, 0.1, 0.05), 5, 0.09, 0.0)
    # Hiedra que trepa por la esquina de atrás.
    for x0, z0, ax in ((HW + T + 0.03, 1.75, 0), (1.95, HD + T + 0.06, 1), (-1.9, HD + T + 0.06, 1)):
        for k in range(4):
            q = np.array([x0, 0.0, z0], float)
            pts = [q.copy()]
            for y in np.arange(0.35, rng.uniform(1.4, 2.5), 0.35):
                e = q.copy()
                e[2 if ax == 0 else 0] += rng.uniform(-0.12, 0.12) + (k - 1.5) * 0.09
                e[1] = y
                pts.append(e)
            p.append(pipe(pts, [0.02] * (len(pts) - 1) + [0.006], WOOD_D, 3 * len(pts), 5))
            for e in pts:
                p += leafy(rng, e, (0.1, 0.16, 0.1), 7, 0.13, 0.2)
    # Letrero de tablas colgado de una vigueta, con estrella y luna.
    y = DOOR_H + 0.42
    z = -HD - 0.52
    p.append(beam((-0.62, y + 0.33, z), (0.62, y + 0.33, z), 0.08, 0.08, WOOD_D, 0.015))
    for s in (-0.5, 0.5):
        p.append(beam((s, y + 0.33, z), (s, y + 0.33, -HD - T), 0.07, 0.07, WOOD_D, 0.015))
        for k in range(3):
            p.append(hoop(0.026, 0.008, IRON_L, (s * 0.7, y + 0.28 - k * 0.042, z), X if k % 2 else Z, 8, 4, 0.5))
    for k in range(3):
        p.append(box((rng.uniform(-0.02, 0.02), y + 0.1 - 0.115 * k, z), (0.92 - 0.05 * (k == 1), 0.108, 0.05), vary(rng, WOOD_L, 0.08), 0.015, wob=0.01, rng=rng))
    p.append(star(0.13, 0.05, HONEY, (0, y - 0.01, z - 0.035)))
    for s in (-1, 1):
        p.append(star(0.055, 0.03, GOLD, (s * 0.3, y - 0.01, z - 0.03), points=4, inner=0.35))
    # Farol: báculo de madera torcida que sujeta la linterna.
    lx, lz = DOOR_W / 2 + 0.75, -HD - 0.7
    p.append(pipe([(lx + 0.03, -0.1, lz), (lx - 0.03, 0.7, lz), (lx + 0.05, 1.5, lz), (lx + 0.1, 2.2, lz), (lx + 0.02, 2.5, lz),
                   (lx - 0.16, 2.55, lz), (lx - 0.22, 2.42, lz)], [0.085, 0.06, 0.055, 0.05, 0.045, 0.035, 0.02], WOOD_D, 20, 8))
    for k in range(6):
        a = k * 1.1
        p.append(box((lx + math.cos(a) * 0.14, 0.03, lz + math.sin(a) * 0.14), (0.16, 0.14, 0.13), vary(rng, STONE, 0.1), 0.04, rot(y=a * 57), wob=0.02, rng=rng))
    c = np.array([lx - 0.2, 1.96, lz])
    p.append(hoop(0.035, 0.008, IRON_L, c + Y * 0.36, Z, 10, 5, 0.5))
    p.append(lathe([(0.15, -0.16), (0.16, -0.12), (0.1, -0.1)], 6, IRON_L, c, gloss=0.5))
    p.append(lathe([(0.17, 0.13), (0.16, 0.17), (0.05, 0.27), (0.02, 0.33)], 6, IRON_L, c, gloss=0.5))
    for k in range(6):
        a = math.tau * k / 6
        d = np.array([math.cos(a), 0, math.sin(a)]) * 0.125
        p.append(rod(c + d - Y * 0.12, c + d + Y * 0.15, 0.011, IRON_L, 5, gloss=0.5))
    # Escalón de la puerta, barril de lluvia, leña y una calabaza.
    p.append(box((0, 0.02, -HD - T - 0.32), (1.5, 0.14, 0.52), STONE_D, 0.05, wob=0.03, rng=rng))
    b = np.array([-HW - T - 0.42, 0, HD - 0.55])
    for k in range(12):
        a = math.tau * k / 12
        d = np.array([math.cos(a), 0, math.sin(a)])
        st = [b + d * 0.27, b + d * 0.34 + Y * 0.4, b + d * 0.27 + Y * 0.8]
        for i in range(2):
            p.append(beam(st[i], st[i + 1], 0.045, 0.165, vary(rng, WOOD, 0.08) if i == 0 else p[-1].c[0], 0.012, hint=np.cross(d, Y)))
    for y in (0.16, 0.64):
        p.append(hoop(0.335, 0.012, IRON_L, b + Y * y, sides=20, sec=4, gloss=0.5, height=0.035))
    p.append(lathe([(0.27, 0.7), (0.27, 0.72)], 16, rgb("#3f78b8"), b, gloss=1.0))
    for row in range(3):
        for k in range(5 - row):
            q = np.array([-1.55 + (k + row * 0.5) * 0.2, 0.09 + row * 0.165, HD + T + 0.42])
            c = vary(rng, WOOD_D, 0.1)
            rr = rng.uniform(0.08, 0.1)
            p.append(lathe([(rr, -0.26), (rr, 0.26)], 8, np.array([light(WOOD_L, 0.25), c, light(WOOD_L, 0.25)]), q, Z + X * rng.uniform(-0.06, 0.06)))
    q = np.array([-DOOR_W / 2 - 0.62, 0.0, -HD - T - 0.42])
    for k in range(9):
        a = math.tau * k / 9
        d = np.array([math.cos(a), 0, math.sin(a)])
        p.append(soft(ball(q + d * 0.12 + Y * 0.15, (0.105, 0.155, 0.105), 7, 8).paint(vary(rng, rgb("#e58a35"), 0.05), 0.2)))
    p.append(pipe([q + Y * 0.27, q + Y * 0.36, q + Y * 0.42 + X * 0.06], [0.035, 0.022, 0.02], LEAF, 5, 6))
    g = join(p)
    put("Outside", g, root, reach=0.3, strength=0.5, ground=0.0)
    c = np.array([lx - 0.2, 1.96, lz])
    put("Lantern", lathe([(0.1, -0.11), (0.115, 0), (0.1, 0.14)], 8, rgb("#ffd48a"), c), root)


def door(root):
    """Origen en la bisagra; +X hacia el pomo (igual que la puerta de antes)."""
    rng = np.random.default_rng(30)
    p = []
    hh = DOOR_H - 0.16
    ws = [0.22, 0.26, 0.21, 0.27, 0.24]
    x = 0.0
    for i, w in enumerate(ws):
        p.append(slab((x + w / 2, hh / 2, rng.uniform(-0.004, 0.004)), (w - 0.012, hh, 0.07), vary(rng, WOOD_L if i % 2 else WOOD, 0.07), 1, 6, 1, 0.035, rng))
        x += w
    p.append(box((DOOR_W / 2, hh / 2, 0), (DOOR_W - 0.03, hh - 0.02, 0.04), dark(WOOD_D, 0.45), 0.0))
    for z in (-1, 1):
        for y in (0.32, 1.62):
            p.append(box((0.52, y, z * 0.045), (0.98, 0.09, 0.025), IRON_L, 0.01, gloss=IRON_GLOSS))
            p.append(star(0.085, 0.03, IRON_L, (1.02, y, z * 0.046), rot(z=30), 3, 0.4, 0.5))
            for k in range(5):
                p.append(soft(ball((0.1 + k * 0.2, y, z * 0.06), 0.02, 4, 6).paint(light(IRON_L, 0.3), 0.7)))
        p.append(beam((0.1, 0.42, z * 0.045), (1.08, 1.52, z * 0.045), 0.1, 0.03, WOOD_D, 0.01))
        p.append(lathe([(0.24, 0), (0.24, 0.025), (0.19, 0.03)], 20, WOOD_D, (0.6, 1.06, z * 0.052), (0, 0, z)))
        p.append(star(0.18, 0.06, GOLD, (0.6, 1.06, z * 0.085)))
        p.append(lathe([(0.06, 0), (0.06, 0.02), (0.03, 0.035)], 12, GOLD, (DOOR_W - 0.14, 1.0, z * 0.036), (0, 0, z), gloss=GOLD_GLOSS))
        p.append(hoop(0.062, 0.012, GOLD, (DOOR_W - 0.14, 0.945, z * 0.085), Z, 14, 6, GOLD_GLOSS))
    put("Door", join(p), root, reach=0.2, strength=0.5)


def furniture(root):
    rng = np.random.default_rng(40)
    p = []
    # Alfombra: cenefa, rombos y flecos, con alguna arruga.
    def rug(u, v):
        x, z = (u - 0.5) * 2.3, (v - 0.5) * 1.7
        lift = 0.008 * math.sin(x * 4.1 + z * 2) + 0.03 * math.exp(-(((x - 1.0) / 0.12) ** 2)) * (0.5 + 0.5 * math.sin(z * 2.2))
        return (x, 0.165 + max(lift, 0), 0.1 + z)

    def rug_c(i, j):
        e = min(i, 22 - i, j, 16 - j) if True else 0
        if e == 0 or e == 2:
            return RUG_E
        if e == 1:
            return VIOLET
        a, b = abs(i - 11), abs(j - 8)
        q = a * 0.72 + b
        if q < 1.6:
            return HONEY
        if q < 3.2:
            return VIOLET
        if 4.4 < q < 5.6:
            return RUG_E
        return vary(rng, RUG, 0.05)

    p.append(sheet(23, 17, rug, rug_c, 0.02))
    for s in (-1, 1):
        for k in range(34):
            z = 0.1 - 0.83 + k * 0.05
            p.append(box((s * 1.19, 0.152, z), (0.09, 0.012, 0.022), PAGE, 0.0, rot(y=rng.uniform(-14, 14))))
    # Cama: patas torneadas, cabecero con luna, colchón, colcha de retales y almohada.
    bx, bz = -HW + 0.6, HD - 1.1
    for sx in (-1, 1):
        for z, h in ((0.92, 1.2), (-0.92, 0.72)):
            p.append(lathe([(0.045, 0.14), (0.055, 0.2), (0.04, 0.26), (0.055, 0.34), (0.055, h - 0.2), (0.035, h - 0.15), (0.06, h - 0.07), (0.05, h), (0.0, h + 0.03)],
                           10, WOOD, (bx + sx * 0.46, 0, bz + z)))
        p.append(box((bx + sx * 0.46, 0.36, bz), (0.06, 0.2, 1.8), WOOD, 0.015))
    head = [(-0.42, 0.3), (0.42, 0.3), (0.42, 0.88), (0.3, 0.98), (0.12, 1.1), (0, 1.14), (-0.12, 1.1), (-0.3, 0.98), (-0.42, 0.88)]
    p.append(extrude(head, 0.05, WOOD_L, (bx, 0, bz + 0.92), side=WOOD_D))
    mo = [(math.cos(a) * 0.12, math.sin(a) * 0.12) for a in np.linspace(0.7, math.tau - 0.7, 12)]
    mo += [(0.05 + math.cos(a) * 0.09, math.sin(a) * 0.09) for a in np.linspace(math.tau - 1.1, 1.1, 9)]
    p.append(extrude(mo, 0.02, HONEY, (bx, 0.9, bz + 0.89), gloss=0.5))
    p.append(box((bx, 0.45, bz - 0.92), (0.84, 0.3, 0.05), WOOD_L, 0.02))
    p.append(box((bx, 0.5, bz), (0.88, 0.2, 1.76), PAGE, 0.06))
    quilt = [VIOLET, rgb("#4a6fc0"), rgb("#8a5fc8"), rgb("#3f4f9e"), PINK * 0.8, rgb("#5a9fc0")]

    def cover(u, v):
        x, z = (u - 0.5) * 1.12, -0.9 + v * 1.32
        side = max(0.0, abs(x) - 0.44)
        y = 0.63 - side * 2.6 + 0.012 * math.sin(x * 9 + z * 4) + 0.014 * math.sin(z * 11)
        # Bulto de los pies.
        y += 0.05 * math.exp(-((x / 0.2) ** 2) - ((z + 0.55) / 0.2) ** 2)
        return (bx + math.copysign(min(abs(x), 0.485), x), y, bz + z)

    p.append(sheet(16, 18, cover, lambda i, j: PAGE if j >= 16 else mix(quilt[(i // 2 * 5 + j // 2 * 3 + (i // 2) * (j // 2)) % 6], WHITE, 0.06 * ((i + j) % 2)), 0.03))
    pil = ball((0, 0, 0), (0.32, 0.1, 0.2), 10, 16)
    q = np.sign(pil.v) * np.abs(pil.v / np.array([0.32, 0.1, 0.2])) ** 0.7 * np.array([0.32, 0.1, 0.2])
    pil.v = q
    p.append(place(soft(pil.paint(rgb("#f7f3ff"))), (bx, 0.69, bz + 0.66), rot(x=-12, y=4)))
    # Arcón a los pies... y encima, un gorro doblado y calcetines.
    # Mesa: tablero grueso de tablas, patas torneadas y travesaño.
    tx, tz = HW - 0.75, -HD + 1.1
    for k in range(4):
        p.append(slab((tx, 0.845, tz - 0.285 + 0.19 * k), (1.12 + rng.uniform(-0.02, 0.02), 0.07, 0.184), vary(rng, WOOD_L, 0.07), 6, 1, 1, 0.03, rng))
    p.append(box((tx, 0.77, tz), (1.0, 0.1, 0.62), WOOD, 0.015))
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.append(lathe([(0.03, 0.14), (0.045, 0.18), (0.028, 0.24), (0.042, 0.34), (0.048, 0.5), (0.03, 0.62), (0.05, 0.67), (0.05, 0.76)], 10, WOOD_D,
                           (tx + sx * 0.45, 0, tz + sz * 0.27)))
        p.append(box((tx + sx * 0.45, 0.28, tz), (0.045, 0.05, 0.54), WOOD_D, 0.012))
    p.append(box((tx, 0.28, tz), (0.9, 0.05, 0.05), WOOD_D, 0.012))
    # Libro abierto con las hojas combadas y un dibujo.
    top = 0.882
    bk = [box((0, 0.012, 0), (0.6, 0.022, 0.4), VIOLET, 0.008)]
    for s in (-1, 1):
        def page(u, v, s=s):
            x = u * 0.27
            return (s * (0.004 + x), 0.03 + 0.05 * math.sin(min(u * 1.25, 1) * math.pi * 0.9) * (1 - 0.35 * u) + 0.008, (v - 0.5) * 0.355)

        bk.append(sheet(7, 3, page, lambda i, j: PAGE, 0.028))
        for k in range(6):
            u = 0.25
            bk.append(box((s * 0.15, 0.073 - 0.0035 * abs(k - 2.5), -0.125 + k * 0.05), (0.15 - 0.03 * (k % 3), 0.003, 0.012), rgb("#7a6a78"), 0.0, rot(z=-s * 7)))
    bk.append(star(0.05, 0.008, RUG, (0.21, 0.066, 0.11), rot(x=-90), gloss=0.0))
    bk.append(box((0.02, 0.05, 0.22), (0.025, 0.006, 0.12), RUG, 0.0, rot(x=16)))
    p.append(place(join(bk), (tx - 0.05, top, tz - 0.02), rot(y=9)))
    p.append(candle(0.17, 0.034, (tx + 0.36, top + 0.012, tz - 0.2), rng))
    for k, (dz, a) in enumerate(((0.2, 8), (0.27, -5), (0.235, 3))):
        c = np.array([tx + 0.33, top + 0.032 + (0.052 if k == 2 else 0), tz + dz])
        e = rot(y=a) @ np.array([0.16, 0, 0])
        p.append(rod(c - e, c + e, 0.031, vary(rng, rgb("#e6d2a8"), 0.05), 9))
        p.append(rod(c - e * 0.12, c + e * 0.12, 0.034, RUG, 9))
    p.append(lathe([(0.045, 0), (0.05, 0.03), (0.03, 0.06), (0.034, 0.075)], 10, rgb("#2b2440"), (tx - 0.43, top, tz - 0.22), gloss=1.0))
    f0 = np.array([tx - 0.43, top + 0.05, tz - 0.22])
    qd = np.array([-0.35, 1.0, -0.2])
    p.append(pipe([f0, f0 + qd * 0.12, f0 + qd * 0.27 + X * 0.04], [0.004, 0.004, 0.003], PAGE, 6, 5))
    fe = tube([f0 + qd * 0.09, f0 + qd * 0.17 + X * 0.012, f0 + qd * 0.29 + X * 0.05], [0.006, 0.034, 0.004], 7, 6, 0.15, hint=Z)
    p.append(soft(fe.paint(mix(rgb("#6fa8ff"), WHITE, fe.along))))
    # Taburete de tres patas.
    s0 = np.array([tx - 0.22, 0, tz + 0.66])
    p.append(lathe([(0.18, 0.45), (0.2, 0.47), (0.2, 0.5), (0.17, 0.515)], 16, WOOD_L, s0))
    p.append(lathe([(0.15, 0.515), (0.165, 0.54), (0.1, 0.56)], 14, RUG, s0, angle=80))
    for k in range(3):
        a = math.tau * k / 3 + 0.4
        d = np.array([math.cos(a), 0, math.sin(a)])
        p.append(rod(s0 + d * 0.19 + Y * 0.14, s0 + d * 0.1 + Y * 0.46, 0.022, WOOD_D, 7, 0.028))
    # Baldas con ménsulas, frascos, libros, un cráneo... todo distinto.
    sx = HW - 0.17
    for y in (1.36, 1.86):
        p.append(box((sx, y, 0.62), (0.32, 0.05, 1.5), vary(rng, WOOD_D, 0.06), 0.014, wob=0.006, rng=rng))
        for z in (0.05, 1.18):
            p.append(beam((HW - 0.02, y - 0.25, z), (sx - 0.1, y - 0.03, z), 0.045, 0.05, WOOD, 0.01))
            p.append(box((HW - 0.025, y - 0.14, z), (0.04, 0.26, 0.06), WOOD, 0.01))
    cols = [PINK, CYAN, GREEN, HONEY, rgb("#8f6be0"), rgb("#ff8a5a")]
    for i in range(4):
        p.append(flask(i % 3, cols[i], (sx - 0.02 + rng.uniform(-0.04, 0.04), 1.385, 0.36 + i * 0.27), rng.uniform(0.95, 1.2)))
    p.append(flask(2, cols[4], (sx, 1.885, 0.78), 1.1))
    p.append(flask(0, cols[5], (sx + 0.02, 1.885, 1.02), 1.25))
    p.append(flask(1, cols[1], (sx - 0.05, 1.885, 1.24), 0.95))
    z = -0.06
    for i in range(8):
        t, h = rng.uniform(0.05, 0.085), rng.uniform(0.22, 0.32)
        lean = rot(x=-13) if i == 7 else None
        p.append(place(book(rng, 0.2, h, t, BOOKS[i % 6], (0, 0, 0)), (sx, 1.886, z + t / 2 + (0.03 if i == 7 else 0)), (lean if lean is not None else np.eye(3)) @ rot(y=180)))
        z += t + 0.004
    # Tarro con setas y una bola en la balda de abajo.
    for k, (r0, h0) in enumerate(((0.03, 0.12), (0.022, 0.09))):
        c = np.array([sx, 1.386, 0.02 + k * 0.09])
        p.append(rod(c, c + Y * h0, r0 * 0.5, PAGE, 7))
        p.append(lathe([(r0 * 1.9, h0 - 0.01), (r0 * 1.7, h0 + 0.025), (r0, h0 + 0.05)], 10, rgb("#c8423a"), c, angle=80))
    # Escoba de ramas, junto a la puerta.
    b0 = np.array([-DOOR_W / 2 - 0.52, 0.0, -HD + 0.26])
    d = np.array([0.02, 1.0, -0.1]) / np.linalg.norm([0.02, 1.0, -0.1])
    p.append(pipe([b0 + d * 0.5, b0 + d * 1.0 + X * 0.015, b0 + d * 1.6], [0.022, 0.019, 0.017], WOOD_L, 8, 7))
    for k in range(34):
        a, rr = k * 2.4, 0.045 * math.sqrt(k / 34)
        o = np.array([math.cos(a), 0, math.sin(a)])
        p.append(rod(b0 + d * 0.56 + o * rr, b0 + d * (0.16 + 0.05 * rng.random()) + o * rr * 3.0, 0.011, vary(rng, rgb("#c99a4a"), 0.14), 4, 0.006))
    for h in (0.5, 0.44):
        p.append(hoop(0.062 + (0.5 - h) * 0.35, 0.011, RUG, b0 + d * h, d, 12, 5))
    # Perchero con la capa y el gorro de aprendiz (pared de la izquierda, junto a la puerta).
    wx = -HW + 0.06
    p.append(box((wx, 1.78, -1.42), (0.05, 0.12, 0.9), WOOD_D, 0.015))
    for z in (-1.72, -1.42, -1.12):
        p.append(pipe([(wx, 1.78, z), (wx + 0.09, 1.76, z), (wx + 0.12, 1.82, z)], [0.014, 0.013, 0.016], GOLD, 7, 6, GOLD_GLOSS))

    def cape(u, v):
        w = 0.11 + 0.24 * v**0.8
        a = (u - 0.5) * 2
        return (wx + 0.06 + 0.05 * (1 - a * a) + 0.035 * math.sin(u * 19) * v, 1.78 - v * 1.12, -1.68 + a * w)

    v, f = [], []
    nu, nv = 18, 9
    for lay in (0, 1):
        for i in range(nu + 1):
            for j in range(nv + 1):
                q = np.array(cape(i / nu, j / nv))
                v.append(q - X * 0.03 * lay)
    m, b1 = nv + 1, (nu + 1) * (nv + 1)
    fc = []
    for i in range(nu):
        for j in range(nv):
            q = i * m + j
            f += [[q, q + 1, q + m + 1, q + m], [b1 + q, b1 + q + m, b1 + q + m + 1, b1 + q + 1]]
            c = GOLD if j == nv - 1 else VIOLET
            fc += [c, dark(c, 0.4)]
    for j in range(nv):
        for i in (0, nu):
            q = i * m + j
            f.append([q, q + 1, b1 + q + 1, b1 + q])
            fc.append(VIOLET)
    for i in range(nu):
        for j in (0, nv):
            q = i * m + j
            f.append([q, q + m, b1 + q + m, b1 + q])
            fc.append(GOLD if j else VIOLET)
    p.append(solid(v, f, np.array(fc), 70))
    hc = np.array([wx + 0.13, 1.7, -1.15])
    ht = tube([hc, hc + Y * 0.18 + X * 0.02, hc + Y * 0.36 + X * 0.06, hc + Y * 0.44 + X * 0.15], [0.13, 0.085, 0.045, 0.008], 10, 12)
    p.append(soft(ht.paint(ROOF)))
    p.append(lathe([(0.2, 0), (0.21, 0.015), (0.12, 0.03)], 18, ROOF, hc))
    p.append(lathe([(0.134, 0.03), (0.128, 0.07)], 16, GOLD, hc, gloss=0.5))
    # Montón de libros en el suelo y un cojín.
    y = 0.14
    for k in range(4):
        t = rng.uniform(0.06, 0.09)
        g = book(rng, 0.26 - 0.02 * k, 0.34 - 0.02 * k, t, BOOKS[(k * 2 + 1) % 6], (0, 0, 0))
        p.append(place(g, (0.42 - 0.0, y + t / 2, HD - 0.32), rot(y=rng.uniform(-25, 25)) @ rot(x=90)))
        p[-1].v[:, 2] -= 0.12
        y += t + 0.004
    # Manojos de hierbas colgando de la viga.
    for x, z, c in ((-0.55, 0.0, LEAF), (-0.2, 0.0, rgb("#8a6fc0")), (0.35, 0.0, rgb("#c99a4a"))):
        q = np.array([x, H - 0.2, z + 1.05])
        p.append(rod(q, q - Y * 0.1, 0.005, PAGE, 4))
        for k in range(12):
            a = k * 2.4
            e = np.array([math.cos(a) * 0.07, -0.26 - 0.06 * rng.random(), math.sin(a) * 0.07])
            p.append(rod(q - Y * 0.08, q + e, 0.006, vary(rng, LEAF, 0.1), 4, 0.004))
            p.append(soft(ball(q + e, (0.022, 0.035, 0.022), 4, 6).paint(vary(rng, c, 0.12))))
    put("Furniture", join(p), root, reach=0.4, strength=0.6, ground=0.14)


WHITE = np.ones(3)


def cauldron(root):
    rng = np.random.default_rng(50)
    # Entre los pies de la cama y la capa del perchero (CAULDRON en apprentice_hut.gd).
    c = np.array([-HW + 0.8, 0.15, -0.64])
    p = [lathe([(0.12, 0.1), (0.3, 0.13), (0.42, 0.25), (0.455, 0.36), (0.42, 0.47), (0.385, 0.51), (0.45, 0.54), (0.465, 0.575), (0.43, 0.59), (0.37, 0.56),
                (0.36, 0.5), (0.0, 0.5)], 22, IRON, c, angle=45, gloss=IRON_GLOSS)]
    for k in range(3):
        a = math.tau * k / 3 + 0.5
        d = np.array([math.cos(a), 0, math.sin(a)])
        p.append(pipe([c + d * 0.27 + Y * 0.2, c + d * 0.36 + Y * 0.08, c + d * 0.33 - Y * 0.0], [0.05, 0.035, 0.045], IRON, 7, 7, IRON_GLOSS))
    for s in (-1, 1):
        p.append(hoop(0.075, 0.016, GOLD, c + np.array([0, 0.38, s * 0.48]), Z * 0.35 + Y * 0.0 + X * 0.0 + Z, 12, 6, GOLD_GLOSS))
        p.append(soft(ball(c + np.array([0, 0.45, s * 0.44]), 0.03, 5, 7).paint(GOLD, GOLD_GLOSS)))
    # Cucharón y leña con brasas debajo.
    p.append(pipe([c + np.array([0.05, 0.5, 0.05]), c + np.array([0.24, 0.78, 0.14]), c + np.array([0.36, 1.0, 0.2])], [0.018, 0.016, 0.02], WOOD_L, 8, 7))
    for k in range(5):
        a = math.tau * k / 5
        d = np.array([math.cos(a), 0, math.sin(a)])
        p.append(rod(c + d * 0.05 + Y * 0.05, c + d * 0.34 + Y * 0.03, 0.035, vary(rng, dark(WOOD_D, 0.2), 0.1), 7))
    put("Cauldron", join(p), root, reach=0.3, strength=0.6, ground=0.14)
    g = [lathe([(0.37, 0.535), (0.36, 0.55), (0.2, 0.56), (0.0, 0.555)], 20, GREEN, c, angle=80)]
    for k in range(9):
        a, rr = k * 2.4, 0.3 * math.sqrt((k + 0.5) / 9)
        r0 = rng.uniform(0.025, 0.06)
        g.append(soft(ball(c + np.array([math.cos(a) * rr, 0.56, math.sin(a) * rr]), (r0, r0 * 0.8, r0), 5, 8).paint(light(GREEN, 0.3 + 0.3 * rng.random()))))
    put("Brew", join(g), root)


def small(root):
    """Lo que se mueve solo: cristales colgados (origen en el hilo), llamas y ascuas."""
    rng = np.random.default_rng(60)
    for i, c in enumerate([CYAN, PINK, rgb("#c79bff"), CYAN, HONEY]):
        g = place(crystal(0.05, 0.17, c, 6, rng, 0.35, 0.35), (0, -0.07, 0))
        cap = lathe([(0.012, 0), (0.028, 0.012), (0.012, 0.035)], 7, GOLD, (0, 0.085, 0), gloss=GOLD_GLOSS)
        put(f"Hanging{i}", [g, cap, box((0, 0.28, 0), (0.007, 0.36, 0.007), PAGE, 0.0)], root)

    def flame(h, r, bend):
        t = tube([(0, 0, 0), (0, h * 0.25, 0), (bend * 0.5, h * 0.6, 0), (bend * 0.2, h, 0)], [r * 0.55, r, r * 0.6, 0.002], 9, 9)
        return soft(t.paint(WHITE))

    for i, (h, r, b) in enumerate(((0.36, 0.1, 0.05), (0.28, 0.08, -0.05), (0.2, 0.055, 0.02))):
        put(f"Flame{i}", flame(h, r, b), root)
    put("CandleFlame", flame(0.075, 0.018, 0.004), root)
    e = [soft(ball((rng.uniform(-0.26, 0.26), 0.2, rng.uniform(-0.1, 0.1)), rng.uniform(0.02, 0.045), 4, 6).paint(mix(rgb("#ff5a1f"), HONEY, rng.random() * 0.7)))
         for _ in range(16)]
    put("Embers", join(e), root)


def hut(root):
    for fn in (shell, roof, chimney, outside, door, furniture, cauldron, small):
        fn(root)


if __name__ == "__main__":
    main({"hut": hut}, ROOT / "game/world/models")
