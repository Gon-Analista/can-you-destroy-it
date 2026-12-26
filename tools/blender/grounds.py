"""El decorado del castillo del modo de defensa   (python tools/blender/grounds.py [grounds] [heart])
-> game/defense/models/grounds.glb (foso, puentes, patio, calzada, jardines, ruinas, lavanda, islas
   flotantes, campamento de la horda...)
-> game/defense/models/heart.glb   (el cristal de la azotea, su altar y los obeliscos)

El foso, el patio y el altar ya van en su sitio, con el castillo en el origen (medidas de
`defense/fort_layout.gd`); lo demás nace en el origen y lo reparte `defense/fort_grounds.gd`.
"""

import math

import numpy as np
from forge import *  # noqa: F403
from crystals import grown, quartz
from hut import GOLD, HONEY, IRON_L, WOOD, WOOD_D, WOOD_L
from land import (
    BARK, GRASS_A, GRASS_B, GRASS_C, LEAF_D, LEAF_L, LEAF_M, LEAVES, ROCK, SLATE_B, SLATE_BL, STONE_1, STONE_2, TRUNK,
    WINDOW, boulder, broadleaf, clump, cloth, noise3, trunk,
)
from sanctum import GOLD_L, moon, polar

# Las mismas que en `fort_layout.gd`.
MOAT_IN, MOAT_OUT, DOME_R = 32.4, 36.9, 38.4
GATE_ANGLES = (90.0, -30.0)  # +Z y el paño del este, en el plano XZ (grados desde +X hacia +Z)
BRIDGE_HALF = 3.9
PLUM, PLUM_D = rgb("#6b4fb0"), rgb("#46307f")
PAVE = [rgb("#cfc4cb"), rgb("#bdb2c2"), rgb("#d9cfd0"), rgb("#aca2b8")]
WHITE = np.ones(3)


def near_gate(a, r, half):
    """Si el ángulo `a` (rad) a `r` m cae en el hueco de un puente."""
    for g in GATE_ANGLES:
        d = (a - math.radians(g) + math.pi) % math.tau - math.pi
        if abs(math.sin(d) * r) < half and abs(d) < 1:
            return True
    return False


# --- Foso, puentes, patio y calzada --------------------------------------------------------------


def moat(root):
    rng = np.random.default_rng(4)
    p = []
    # Los dos pretiles: sillares curvos, cada uno a su altura, con losa de remate.
    for r, w in ((MOAT_IN, 0.6), (MOAT_OUT, 0.6)):
        n = int(math.tau * r / 1.55)
        for k in range(n):
            a0, a1 = math.tau * k / n, math.tau * (k + 1) / n
            m = (a0 + a1) / 2
            if near_gate(m, r, BRIDGE_HALF + 0.5):
                continue
            h = 0.36 + rng.uniform(-0.03, 0.05)
            p.append(wedge(r - w / 2, r + w / 2, a0, a1, -0.3, h, vary(rng, STONE_2, 0.09), 0.05))
            if rng.random() < 0.8:
                p.append(wedge(r - w / 2 - 0.05, r + w / 2 + 0.05, a0, a1, h, h + 0.1, vary(rng, STONE_1, 0.06), 0.03))
    put("Moat", join(p), root, reach=0.5, strength=0.45, ground=0.0)
    # El aro del que nace el escudo: losas al ras con incrustaciones de oro.
    p = []
    n = 132
    for k in range(n):
        a0, a1 = math.tau * k / n, math.tau * (k + 1) / n
        c = SLATE_B if k % 11 == 0 else PAVE[k % 2 + 1]
        p.append(wedge(DOME_R - 0.55, DOME_R + 0.55, a0, a1, -0.2, 0.09, vary(rng, c, 0.07), 0.03))
        if k % 11 == 0:
            m = (a0 + a1) / 2
            p.append(star(0.36, 0.05, GOLD_L, polar(DOME_R, m, 0.1), rot(x=-90, z=0), points=4, inner=0.35))
    put("DomeRing", join(p), root, reach=0.2, strength=0.3, ground=0.0)
    # Nenúfares, para el agua.
    p = []
    for k in range(5):
        a = k * 2.4
        c = polar(0.2 + 0.32 * k * 0.6, a, 0.01)
        r = rng.uniform(0.22, 0.38)
        gap = rng.uniform(0, math.tau)
        o = [(0.0, 0.0)] + [(math.cos(t) * r, math.sin(t) * r) for t in np.linspace(gap + 0.25, gap + math.tau - 0.25, 11)]
        p.append(extrude(o, 0.02, vary(rng, LEAF_M, 0.1), c, rot(x=-90)))
    for k in range(7):
        a = math.tau * k / 7
        p.append(leaf(polar(0.18, 0, 0.03) + polar(0.02, a), polar(0.8, a) + Y * 0.7, 0.2, 0.1, rgb("#ffb8ea")))
    p.append(soft(ball(polar(0.18, 0, 0.1), 0.05, 5, 7).paint(HONEY)))
    put("Lily", join(p), root)


def bridge(root):
    """Puente de piedra a lo largo de Z (hacia fuera), del patio al aro del escudo; el centro, en el origen."""
    rng = np.random.default_rng(9)
    ln = MOAT_OUT - MOAT_IN + 3.0
    p = [box((0, -0.12, 0), (BRIDGE_HALF * 2, 0.34, ln), STONE_2, 0.05)]
    nz = 7
    for i in range(nz):
        z = -ln / 2 + ln * (i + 0.5) / nz
        x = -BRIDGE_HALF + 0.35
        while x < BRIDGE_HALF - 0.4:
            w = min(rng.uniform(0.8, 1.35), BRIDGE_HALF - 0.35 - x)
            p.append(box((x + w / 2, 0.05, z), (w - 0.04, 0.12, ln / nz - 0.04), vary(rng, PAVE[rng.integers(4)], 0.05), 0.03))
            x += w
    for s in (-1, 1):
        x = s * (BRIDGE_HALF + 0.08)
        for i in range(5):
            z = -ln / 2 + ln * (i + 0.5) / 5
            p.append(box((x, 0.32, z), (0.42, 0.75, ln / 5 - 0.03), vary(rng, STONE_1, 0.05), 0.05))
        p.append(box((x, 0.75, 0), (0.56, 0.14, ln + 0.1), STONE_2, 0.05))
        for e in (-1, 1):
            at = np.array([x, 0, e * ln / 2])
            p.append(box(at + Y * 0.55, (0.74, 1.3, 0.74), STONE_1, 0.07))
            p.append(box(at + Y * 1.25, (0.92, 0.18, 0.92), STONE_2, 0.05))
            p.append(lathe([(0.5, 1.33), (0.32, 1.6), (0.1, 1.95), (0.02, 2.1)], 4, np.array([SLATE_BL, SLATE_B, SLATE_B]), at, angle=25, phase=math.pi / 4))
            p.append(soft(ball(at + Y * 2.12, 0.1, 6, 8).paint(GOLD_L, GOLD_GLOSS)))
    put("Bridge", join(p), root, reach=0.6, strength=0.45, ground=0.0)


def plaza(root):
    """El patio: corros de losas alrededor de la torre y una rosa de los vientos ante la alcoba."""
    rng = np.random.default_rng(21)
    p = []
    r = 7.4
    row = 0
    while r < 18.6:
        w = [1.25, 1.05, 1.4, 0.5][row % 4]
        band = row % 4 == 3
        n = int(math.tau * r / (0.62 if band else 1.55))
        ph = rng.uniform(0, 1)
        for k in range(n):
            a0, a1 = math.tau * (k + ph) / n, math.tau * (k + 1 + ph) / n
            m = polar(r + w / 2, (a0 + a1) / 2)
            if max(abs(m[0]), abs(m[2])) < 6.6:
                continue
            # Hacia fuera faltan losas y asoma la hierba, salvo hacia las puertas.
            out = (r - 13.6) / 5.0
            if out > 0 and rng.random() < out * 1.15 and not near_gate((a0 + a1) / 2, r, 3.3):
                continue
            c = (SLATE_BL if k % 2 else GOLD) if band else PAVE[rng.integers(4)]
            p.append(wedge(r, r + w, a0, a1, -0.2, 0.05 + rng.uniform(0, 0.025), vary(rng, c, 0.06), 0.03))
        r += w
        row += 1
    # La rosa, en la salida de la alcoba.
    c = np.array([0, 0.075, 11.6])
    p.append(lathe([(0, 0), (2.5, 0), (2.5, 0.03), (0, 0.03)], 32, PLUM, c))
    p.append(place(hoop(2.42, 0.07, GOLD, sides=36, gloss=0.4), c + Y * 0.03))
    for k, (rr, col) in enumerate(((2.2, GOLD_L), (1.45, STONE_1))):
        p.append(star(rr, 0.05, col, c + Y * (0.05 + 0.012 * k), rot(x=-90, z=0) @ rot(z=45 * k), points=4, inner=0.24, gloss=0.3))
    p.append(moon(0.5, 0.05, SLATE_B, c + Y * 0.085, rot(x=-90)))
    put("Plaza", join(p), root, reach=0.25, strength=0.3, ground=0.0)


def cobbles(root):
    """Tramos de calzada de 6 m a lo largo de Z: losas apretadas, bordillo y huecos con hierba."""
    for v in range(3):
        rng = np.random.default_rng(60 + v)
        p = []
        rows = 6
        for i in range(rows):
            z = -3 + 6 * (i + 0.5) / rows
            x = -2.62 + rng.uniform(-0.12, 0.1)
            while x < 2.5:
                w = rng.uniform(0.62, 1.2)
                if x + w > 2.75:
                    w = 2.75 - x
                edge = abs(x + w / 2) > 1.9
                if w > 0.3 and rng.random() > (0.22 if edge else 0.05):
                    h = 0.07 + rng.uniform(0, 0.045)
                    g = box((x + w / 2, h / 2 - 0.1, z), (w - 0.07, h + 0.2, 6 / rows - 0.07), vary(rng, PAVE[rng.integers(4)], 0.07), 0.05, rot(y=rng.uniform(-3, 3)))
                    p.append(g)
                x += w
        # Bordillo de cantos rodados.
        for s in (-1, 1):
            for i in range(9):
                if rng.random() < 0.8:
                    z = -3 + 6 * (i + 0.5) / 9
                    r = rng.uniform(0.17, 0.27)
                    p.append(facet(ball((s * (2.98 + rng.uniform(-0.1, 0.12)), 0.03, z), (r, r * 0.75, r * 1.25), 4, 7).paint(vary(rng, STONE_2, 0.1))))
        put(f"Cobble{v}", join(p), root, reach=0.2, strength=0.35, ground=0.0)


# --- Jardín -------------------------------------------------------------------------------------


def bloom(rng, c, r, cols, n, size):
    """Florecillas de cuatro pétalos sobre una mata."""
    out = []
    for _ in range(n):
        d = rng.normal(size=3)
        d[1] = abs(d[1]) + 0.25
        d /= np.linalg.norm(d)
        at = np.asarray(c) + d * np.array([r, r * 0.86, r]) * 1.02
        col = cols[rng.integers(len(cols))]
        out.append(star(size * rng.uniform(0.8, 1.2), size * 0.4, vary(rng, col, 0.05), at, heading(d), points=4, inner=0.5, gloss=0.0))
    return out


PINKS = [rgb("#ff8fd0"), rgb("#ffd0ee"), rgb("#c58bff")]
WARM = [rgb("#ffd257"), rgb("#ff9f5a"), rgb("#fff0c0")]


def garden(root):
    # Arriate redondo de piedra con un arbolillo florido.
    rng = np.random.default_rng(31)
    p = ring_stones(rng, 1.5, 15, 0.5)
    p.append(lathe([(0, 0.34), (1.25, 0.34), (1.3, 0.2)], 18, rgb("#6b4a35")))
    p.append(pattern(pipe([(0, 0.2, 0), (0.1, 0.9, 0.05), (-0.05, 1.7, 0)], [0.14, 0.1, 0.09], TRUNK, 6, 7), BARK))
    for x, y, z, r in ((0, 2.35, 0, 0.85), (0.55, 1.95, 0.25, 0.55), (-0.5, 2.0, -0.3, 0.58)):
        col = vary(rng, rgb("#f08fc8"), 0.05)
        p.append(clump(rng, (x, y, z), r, col))
    for k in range(9):
        a = math.tau * k / 9
        c = polar(0.95, a, 0.42)
        p.append(clump(rng, c, 0.24, vary(rng, LEAF_M, 0.08), (4, 6)))
        p += bloom(rng, c, 0.24, WARM if k % 2 else PINKS, 3, 0.09)
    put("Planter", join(p), root, reach=0.5, strength=0.4, ground=0.0)
    # Matorral con flores, para el pie de la muralla y las orillas del foso.
    for v, cols in enumerate((PINKS, WARM, [rgb("#8fd0ff"), rgb("#e8f4ff")])):
        rng = np.random.default_rng(40 + v)
        p = []
        for k in range(4):
            c = polar(0.55 * (k > 0), k * 2.1 + v, 0.3 + 0.16 * (k == 0))
            r = rng.uniform(0.45, 0.62) * (1.2 if k == 0 else 1)
            p.append(clump(rng, c, r, vary(rng, mix(LEAF_D, LEAF_M, rng.random()), 0.05), (4, 7)))
            p += bloom(rng, c, r, cols, 7, 0.12)
        put(f"Bush{v}", join(p), root, reach=0.5, strength=0.35, ground=0.0)
    # Fuente de tres tazas (el agua la pone el juego).
    rng = np.random.default_rng(52)
    p = ring_stones(rng, 2.1, 20, 0.62)
    p.append(lathe([(0, 0.0), (1.85, 0.0), (1.85, 0.2), (0, 0.2)], 20, SLATE_BL))
    p.append(lathe([(0.55, 0), (0.42, 0.3), (0.24, 0.6), (0.22, 1.3), (0.4, 1.45), (1.05, 1.72), (1.15, 1.88), (1.02, 1.9), (0.3, 1.66)], 14, STONE_1, angle=35))
    p.append(lathe([(0.16, 1.6), (0.13, 2.3), (0.24, 2.4), (0.6, 2.55), (0.66, 2.67), (0.56, 2.68), (0.1, 2.52)], 12, STONE_2, angle=35))
    p.append(moon(0.34, 0.1, GOLD_L, (0, 3.02, 0)))
    p.append(rod((0, 2.5, 0), (0, 2.75, 0), 0.05, GOLD, 6, gloss=GOLD_GLOSS))
    put("Fountain", join(p), root, reach=0.6, strength=0.45, ground=0.0)
    # Árboles de flor del prado: copa rosa y copa malva.
    blobs = [(0, 3.7, 0, 1.5), (1.25, 3.1, 0.5, 1.1), (-1.15, 3.2, -0.45, 1.15), (0.2, 3.0, -1.2, 1.0), (-0.3, 3.05, 1.15, 0.95), (-0.25, 4.6, 0.2, 1.0)]
    broadleaf(root, "BlossomA", 71, blobs, (rgb("#c45a9f"), rgb("#f08fc8"), rgb("#ffc4e6")), 0.2)
    broadleaf(root, "BlossomB", 83, [(x * 0.95, y * 1.05, z, r) for x, y, z, r in blobs], (rgb("#6a4cb8"), rgb("#9a78e6"), rgb("#cdb2ff")), -0.2)


def ring_stones(rng, r, n, h):
    out = []
    for k in range(n):
        a0, a1 = math.tau * k / n, math.tau * (k + 1) / n
        hh = h + rng.uniform(-0.03, 0.03)
        out.append(wedge(r - 0.32, r, a0, a1, -0.1, hh, vary(rng, STONE_2, 0.08), 0.05))
        out.append(wedge(r - 0.38, r + 0.05, a0, a1, hh, hh + 0.1, vary(rng, STONE_1, 0.05), 0.03))
    return out


# --- El prado -----------------------------------------------------------------------------------


def meadow(root):
    # Hileras de lavanda y de trigo: 4 m a lo largo de X. Se ven desde la muralla.
    for name, low, col, tip in (("Lavender", rgb("#4f8f4a"), rgb("#7a3fe0"), rgb("#b07cff")), ("Wheat", rgb("#b98d3a"), rgb("#e8bd4f"), rgb("#ffe28a"))):
        rng = np.random.default_rng(len(name))
        p = []
        for k in range(24):
            x = -2 + 4 * (k + rng.uniform(0.2, 0.8)) / 24
            h = rng.uniform(0.36, 0.6) * (1.25 if name == "Wheat" else 1.0)
            at = np.array([x, h, rng.uniform(-0.3, 0.3)])
            g = facet(ball((0, 0, 0), (0.085, 0.24, 0.085), 3, 4).paint(vary(rng, mix(col, tip, rng.random()), 0.05)))
            p.append(place(g, at, rot(z=rng.uniform(-14, 14), x=at[2] * 60)))
        # Mata de abajo, para que no se transparente la hilera.
        p.append(box((0, 0.14, 0), (4.0, 0.3, 0.42), dark(low, 0.1), 0.1))
        put(name, join(p), root)
    # Valla de madera: 3 m a lo largo de X.
    rng = np.random.default_rng(12)
    p = []
    for x in (-1.5, 1.5):
        p.append(box((x, 0.5, 0), (0.17, 1.15, 0.17), vary(rng, WOOD, 0.06), 0.03, rot(z=rng.uniform(-3, 3))))
    for y in (0.38, 0.78):
        p.append(beam((-1.5, y + rng.uniform(-0.05, 0.05), 0.02), (1.5, y + rng.uniform(-0.05, 0.05), 0.02), 0.13, 0.07, vary(rng, WOOD_L, 0.06), 0.02))
    put("Fence", join(p), root, reach=0.3, strength=0.4, ground=0.0)


RUNES = [
    [((-0.2, -0.35), (-0.2, 0.35)), ((-0.2, 0.35), (0.2, 0.1)), ((0.2, 0.1), (-0.2, -0.05))],
    [((0, -0.4), (0, 0.4)), ((-0.25, 0.15), (0, 0.4)), ((0.25, 0.15), (0, 0.4)), ((-0.2, -0.2), (0.2, -0.05))],
    [((-0.22, -0.3), (0.22, 0.3)), ((-0.22, 0.3), (0.22, -0.3)), ((-0.22, 0.3), (0.22, 0.3))],
]


def ruins(root):
    """Menhires con runas que brillan, un arco roto y columnas caídas."""
    for k, (w, h, d) in enumerate(((1.0, 3.6, 0.7), (1.25, 2.7, 0.8), (0.85, 4.4, 0.65))):
        rng = np.random.default_rng(90 + k)
        g = slab((0, h / 2 - 0.3, 0), (w * 2, h + 0.6, d * 2), rgb("#8d8eab"), 4, 8, 3)
        t = np.clip(g.v[:, 1] / h, 0, 1)
        s = (1.05 - 0.42 * t**1.6)[:, None]
        g.v[:, [0, 2]] *= s * 0.62
        g.v += (noise3(g.v * 0.9 + k * 7, k) * 0.17)[:, None] * np.sign(g.v) * np.array([1, 0.5, 1])
        g.v[:, 0] += t * 0.25 * (k - 1)
        g = solid(g.v, [list(q) for q in g.f], rgb("#8d8eab"), 24)
        moss = np.clip(1.2 - g.v[:, 1] * 1.4 + 0.5 * noise3(g.v * 2, 3), 0, 1) * 0.75
        g.c = np.array([mix(rgb("#9293b4"), GRASS_B, m) for m in moss])
        put(f"Menhir{k}", pattern(g, ROCK), root, reach=0.6, strength=0.35, ground=0.0)
        p = []
        for i in range(2 + (k == 2)):
            y0 = h * 0.42 + i * 0.95
            for a, b in RUNES[(k + i) % 3]:
                t0 = np.clip(y0 / h, 0, 1)
                z = d * (1.05 - 0.42 * t0**1.6) * 0.62 + 0.13
                x = t0 * 0.25 * (k - 1)
                p.append(beam((x + a[0], y0 + a[1], z), (x + b[0], y0 + b[1], z), 0.09, 0.16, rgb("#9ff0ff"), 0.0))
        put(f"MenhirGlow{k}", join(p), root)
    # Arco roto.
    rng = np.random.default_rng(97)
    p = []
    for s, top in ((-1, 7), (1, 5)):
        for i in range(top):
            p.append(box((s * 2.3 + rng.uniform(-0.05, 0.05), 0.35 + i * 0.68, 0), (1.05, 0.66, 1.05), vary(rng, STONE_1, 0.08), 0.07, rot(y=rng.uniform(-4, 4))))
    n = 11
    for k in range(7):
        a = math.pi - math.pi * (k + 0.5) / n
        p.append(box((math.cos(a) * 2.3, 4.75 + math.sin(a) * 2.2, 0), (0.95, 0.64, 1.0), vary(rng, STONE_2, 0.07), 0.06, rot(z=math.degrees(a))))
    for k in range(4):
        p.append(box((1.0 + rng.uniform(0, 3.2), 0.22, rng.uniform(-1.8, 1.8)), (0.9, 0.62, 0.8), vary(rng, STONE_1, 0.08), 0.07, rot(rng.uniform(-20, 20), rng.uniform(0, 90), rng.uniform(-15, 15))))
    for k in range(6):
        c = (-2.3 + rng.uniform(-0.5, 0.6), 0.2 + k * 0.8, 0.52)
        p.append(clump(rng, c, rng.uniform(0.2, 0.36), vary(rng, LEAF_M, 0.08), (4, 6)))
    put("Arch", join(p), root, reach=0.7, strength=0.45, ground=0.0)
    # Columna en pie, partida, con un tambor en el suelo.
    p = [box((0, 0.2, 0), (1.5, 0.5, 1.5), STONE_2, 0.06)]
    for i in range(4):
        p.append(lathe([(0.52, 0.45 + i * 0.75), (0.5, 0.45 + i * 0.75 + 0.7)], 12, vary(rng, STONE_1, 0.05), angle=30))
    p.append(place(lathe([(0.52, -0.5), (0.5, 0.5)], 12, STONE_1, angle=30), (1.6, 0.45, 0.6), rot(z=90, y=25)))
    put("Column", join(p), root, reach=0.5, strength=0.45, ground=0.0)


def islands(root):
    """Islas flotantes: hierba arriba, roca en punta debajo, y cada una con lo suyo."""
    for k, (r, deep) in enumerate(((7.0, 9.0), (4.6, 6.5), (3.2, 5.0))):
        rng = np.random.default_rng(110 + k)
        n, rows = 20, 7
        ang = [math.tau * i / n for i in range(n)]
        edge = 1 + 0.16 * noise3(np.array([[math.cos(a) * 1.4, k * 3.0, math.sin(a) * 1.4] for a in ang]), k)
        v, f = [], []
        for i in range(rows + 1):
            t = i / rows
            for j in range(n):
                s = (1 - t) ** 0.62 * (1 if i else 1.0) + 0.02
                w = 1 + 0.22 * noise3(np.array([[math.cos(ang[j]) * 2, t * 5, math.sin(ang[j]) * 2]]), k + 4)[0] * (i > 0)
                v.append(polar(r * edge[j] * s * w, ang[j], -t * deep + (0.0 if i else 0.0)))
        for i in range(rows):
            for j in range(n):
                q = (j + 1) % n
                f.append([i * n + j, i * n + q, (i + 1) * n + q, (i + 1) * n + j])
        f.append([rows * n + j for j in range(n)])
        g = pattern(solid(v, f, rgb("#8a83b4"), 22), ROCK)
        p = [g]
        # La tapa de hierba, con un reborde que cuelga.
        v, f = [np.array([0, 0.55, 0])], []
        for i, (s, y) in enumerate(((0.55, 0.45), (0.92, 0.2), (1.06, -0.1), (1.02, -0.75))):
            for j in range(n):
                hang = (0.5 * noise3(np.array([[j * 0.9, k, i * 1.0]]), 8)[0]) if i == 3 else 0
                v.append(polar(r * edge[j] * s, ang[j], y + hang))
        for j in range(n):
            q = (j + 1) % n
            f.append([0, 1 + j, 1 + q])
            for i in range(3):
                f.append([1 + i * n + j, 1 + i * n + q, 1 + (i + 1) * n + q, 1 + (i + 1) * n + j])
        g = soft(solid(v, f, GRASS_B, 60))
        g.pat[:] = 1
        p.append(g)
        if k == 0:
            # Una torrecita con su capirote.
            p.append(lathe([(1.35, 0), (1.25, 0.6), (1.1, 1.0), (1.05, 4.6), (1.4, 5.0), (1.4, 5.6)], 12, STONE_1, (-1.5, 0.3, -1), angle=35))
            p.append(lathe([(1.65, 5.5), (1.0, 6.9), (0.45, 8.2), (0.04, 9.4)], 12, SLATE_B, (-1.5, 0.3, -1), angle=35))
            p.append(lathe([(0.35, 2.6), (0.36, 3.6), (0.05, 3.9)], 6, WINDOW, (-1.5, 0.3, 0.02), angle=35))
            for x, z, s in ((2.6, 1.2, 1.0), (1.8, -2.6, 0.8)):
                p += tree_at(rng, (x, 0.3, z), s, rgb("#f08fc8"))
        elif k == 1:
            p += tree_at(rng, (0.6, 0.4, 0.3), 1.25, rgb("#9a78e6"))
            p.append(place(boulder(rng, (0.9, 0.7, 0.8), 5), (-1.9, 0.4, 0.7)))
        else:
            p.append(place(boulder(rng, (0.8, 0.6, 0.7), 8), (0.8, 0.4, 0.5)))
        put(f"Island{k}", join(p), root, reach=2.0, strength=0.35)
        p = []
        for i in range(9 + 3 * (2 - k)):
            a = rng.uniform(0, math.tau)
            t = rng.uniform(0.25, 0.75)
            at = polar(r * (1 - t) ** 0.62 * 0.8, a, -t * deep)
            h = rng.uniform(0.7, 1.6) * (1.2 if k == 0 else 0.9)
            p.append(grown(quartz(rng, h * 0.25, h, h * 0.45, 6, base="buried"), at, polar(1, a, -0.7)))
        if k == 2:
            for i in range(5):
                a = math.tau * i / 5
                h = 1.0 + 1.5 * (i == 0)
                p.append(grown(quartz(rng, h * 0.24, h, h * 0.45, 6, base="buried"), polar(0.7 * (i > 0), a, 0.2), polar(0.4 * (i > 0), a, 1)))
        put(f"IslandCrystals{k}", join(p), root)


def tree_at(rng, at, s, col):
    at = np.asarray(at, float)
    out = [pattern(pipe([at - Y * 0.3, at + Y * 1.0 * s, at + Y * 2.0 * s + X * 0.1], [0.2 * s, 0.15 * s, 0.12 * s], TRUNK, 5, 6), BARK)]
    for x, y, z, r in ((0, 2.7, 0, 1.0), (0.7, 2.2, 0.3, 0.7), (-0.65, 2.3, -0.3, 0.72)):
        out.append(clump(rng, at + np.array([x, y, z]) * s, r * s, vary(rng, col, 0.05), (4, 8)))
    return out


def camp(root):
    """De dónde sale la horda: un portal de piedra negra con cuernos, y sus estacas."""
    rng = np.random.default_rng(130)
    blk, blk_l = rgb("#3f3658"), rgb("#5a4e7c")
    bone = rgb("#eadfca")
    p = []
    n = 17
    for k in range(n):
        a = -0.35 + (math.pi + 0.7) * k / (n - 1)
        rr = 5.6 + (0.25 if k % 2 else 0)
        p.append(box((math.cos(a) * rr, 4.4 + math.sin(a) * rr * 0.98, 0), (1.7 + 0.3 * (k % 2), 1.22, 1.9 + 0.4 * (k % 2)), vary(rng, blk if k % 2 else blk_l, 0.08), 0.12, rot(z=math.degrees(a))))
    for s in (-1, 1):
        p.append(box((s * 5.9, 0.7, 0), (3.0, 2.6, 3.0), blk, 0.2, top=(0.8, 0.8)))
        p.append(pipe([(s * 5.0, 8.6, 0), (s * 7.4, 10.4, 0.2), (s * 7.9, 12.8, 0.5), (s * 6.4, 14.6, 0.8)], [0.75, 0.58, 0.36, 0.05], bone, 12, 8))
        for i in range(3):
            p.append(hoop(0.72 - i * 0.05, 0.09, IRON_L, (s * (5.4 + i * 0.35), 8.95 + i * 0.3, 0.03), (s * 0.8, 0.6, 0), 12, 5, gloss=0.4))
    # Calavera en la clave.
    p.append(soft(ball((0, 10.6, 0.7), (1.05, 0.95, 0.9), 8, 12).paint(bone)))
    p.append(box((0, 9.75, 0.95), (1.0, 0.5, 0.7), bone, 0.12))
    for s in (-1, 1):
        p.append(ball((s * 0.42, 10.6, 1.42), (0.27, 0.32, 0.2), 6, 8).paint(rgb("#221530")))
    put("Portal", join(p), root, reach=1.4, strength=0.45, ground=0.0)
    p = []
    for s in (-1, 1):
        p.append(facet(ball((s * 0.42, 10.6, 1.56), (0.13, 0.16, 0.1), 5, 7).paint(rgb("#ff7ad9"))))
    for k in range(9):
        a = -0.1 + (math.pi + 0.2) * (k + 0.5) / 9
        p.append(star(0.36, 0.12, rgb("#ff8be8"), (math.cos(a) * 5.7, 4.4 + math.sin(a) * 5.6, 1.14), points=4, inner=0.4, gloss=0))
    put("PortalGlow", join(p), root)
    # Estacas en abanico y un estandarte de la horda.
    p = []
    for k in range(5):
        a = math.radians(-50 + 25 * k)
        d = np.array([math.sin(a), 0, math.cos(a)])
        p.append(rod(d * 0.2 - Y * 0.2, d * 1.4 + Y * 1.9, 0.15, vary(rng, WOOD_D, 0.1), 6, 0.02))
    p.append(rod((-1.0, 0.45, 0.75), (1.0, 0.45, 0.75), 0.1, WOOD, 6))
    put("Stakes", join(p), root, reach=0.4, strength=0.4, ground=0.0)
    p = [rod((0, -0.3, 0), (0, 6.2, 0), 0.13, WOOD_D, 7, 0.09), rod((-1.2, 5.6, 0.1), (1.2, 5.6, 0.1), 0.08, WOOD, 6)]
    p.append(place(cloth(2.0, 3.3, rgb("#a8324a"), 0.09, -0.8, rgb("#e0a04a")), (0, 5.55, 0.16)))
    p.append(soft(ball((0, 4.3, 0.28), (0.42, 0.38, 0.12), 6, 10).paint(bone)))
    for s in (-1, 1):
        p.append(ball((s * 0.16, 4.32, 0.38), 0.09, 4, 6).paint(rgb("#221530")))
        p.append(pipe([(s * 0.1, 6.1, 0), (s * 0.6, 6.4, 0), (s * 0.7, 6.95, 0)], [0.1, 0.07, 0.02], bone, 6, 6))
    put("HordeBanner", join(p), root, reach=0.4, strength=0.35, ground=0.0)


def grounds(root):
    moat(root)
    bridge(root)
    plaza(root)
    cobbles(root)
    garden(root)
    meadow(root)
    ruins(root)
    islands(root)
    camp(root)


# --- El cristal ---------------------------------------------------------------------------------


def heart(root):
    """Todo centrado en el eje de la torre, con el suelo de la azotea a 0."""
    rng = np.random.default_rng(200)
    p = []
    for r, y, n, c in ((3.1, 0.22, 24, STONE_2), (2.5, 0.46, 20, STONE_1), (1.9, 0.72, 16, STONE_2)):
        for k in range(n):
            p.append(wedge(0.4, r, math.tau * k / n, math.tau * (k + 1) / n, y - 0.3, y, vary(rng, c, 0.05), 0.04))
    p.append(lathe([(0, 0.7), (1.35, 0.7), (1.35, 0.78), (0, 0.78)], 24, PLUM))
    p.append(place(hoop(1.35, 0.08, GOLD, sides=28, gloss=GOLD_GLOSS), Y * 0.78))
    # Cuatro garras de oro que abrazan el cristal sin tocarlo.
    for k in range(4):
        d = polar(1, math.tau * (k + 0.5) / 4)
        p.append(box(d * 2.45 + Y * 0.7, (0.75, 0.9, 0.75), STONE_1, 0.06, heading(d)))
        p.append(box(d * 2.45 + Y * 1.2, (0.92, 0.16, 0.92), SLATE_BL, 0.04, heading(d)))
        p.append(pipe([d * 2.45 + Y * 1.2, d * 2.9 + Y * 2.3, d * 2.5 + Y * 3.5, d * 1.75 + Y * 4.3], [0.24, 0.2, 0.14, 0.03], GOLD, 14, 8, GOLD_GLOSS))
        p.append(star(0.2, 0.1, GOLD_L, d * 2.98 + Y * 2.3, heading(d), points=4, inner=0.4))
    put("Altar", join(p), root, reach=0.7, strength=0.45, ground=0.0)
    # El cristal: doble punta grande; el origen, en su centro.
    g = quartz(rng, 1.25, 1.1, 2.5, 7, 0.16, 0.1, base="point")
    low = quartz(rng, 1.18, 0.9, 2.1, 7, 0.16, 0.1, base="point")
    low.v[:, 1] *= -1
    low.n[:, 1] *= -1
    p = [place(g, Y * 0.1), low]
    for k in range(5):
        a = math.tau * k / 5 + 0.3
        h = rng.uniform(0.8, 1.3)
        p.append(grown(quartz(rng, h * 0.24, h, h * 0.5, 6, base="buried"), polar(0.8, a, rng.uniform(-0.6, 0.5)), polar(1, a, rng.uniform(0.3, 1.0))))
    put("Heart", join(p), root)
    # Esquirlas que le dan vueltas.
    for k in range(3):
        put(f"Splinter{k}", quartz(rng, 0.2 + 0.05 * k, 0.4, 0.45, 5, 0, 0.2, base="point"), root)
    # Dos aros de oro con runas, para que giren cada uno por su lado.
    for k, r in enumerate((2.2, 2.75)):
        p = [hoop(r, 0.075, GOLD, sides=48, sec=6, gloss=GOLD_GLOSS)]
        for i in range(8):
            a = math.tau * i / 8
            p.append(star(0.17, 0.12, GOLD_L if i % 2 else rgb("#8fe8ff"), polar(r, a), points=4, inner=0.45))
        put(f"Halo{k}", join(p), root)
    # Obelisco del patio: uno manda en el escudo y otro en el cristal.
    p = [box((0, 0.15, 0), (1.5, 0.4, 1.5), STONE_2, 0.06), box((0, 0.5, 0), (1.15, 0.4, 1.15), STONE_1, 0.06)]
    p.append(box((0, 1.6, 0), (0.8, 1.9, 0.8), STONE_1, 0.06, top=(0.75, 0.75)))
    p.append(box((0, 2.6, 0), (0.85, 0.16, 0.85), GOLD, 0.04, gloss=GOLD_GLOSS))
    for d in (X, -X, Z, -Z):
        p.append(star(0.2, 0.08, GOLD_L, np.asarray(d) * 0.41 + Y * 1.5, heading(d), points=4, inner=0.35))
    put("Obelisk", join(p), root, reach=0.4, strength=0.45, ground=0.0)
    put("ObeliskGem", quartz(rng, 0.24, 0.35, 0.45, 6, base="point"), root)


if __name__ == "__main__":
    main({"grounds": grounds, "heart": heart}, ROOT / "game/defense/models")
