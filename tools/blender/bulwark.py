"""El frente del castillo del modo de defensa   (python tools/blender/bulwark.py [bulwark] [warworks])
-> game/defense/models/bulwark.glb  (la muralla recta con su baluarte, las torres del frente, el foso y
   los acantilados que cierran los lados y la espalda)
-> game/defense/models/warworks.glb (la campana que llama a la horda y el cañón desintegrador)

El frente mira a +Z y va de acantilado a acantilado. La muralla, el foso y las torres nacen con el
origen en el eje del adarve (`FortLayout.WALL_Z`), a ras de suelo; las medidas son las de
`defense/fort_layout.gd`.
"""

import math

import numpy as np
from forge import *  # noqa: F403
from crystals import grown, quartz
from fortress import ashlars, stairs
from hut import GOLD, HONEY, IRON_L, WOOD, WOOD_D, WOOD_L
from land import (
    GRASS_A, GRASS_B, LEAF_D, LEAF_M, ROCK, SLATE_B, SLATE_BL, STONE_1, STONE_2, WINDOW, arch_window,
    battlement_ring, boulder, cloth, clump, courses, noise3, ridged,
)
from sanctum import GOLD_L, moon, polar

HALF_W = 43.0  # media muralla, con las puntas metidas en la roca
WALK = 7.0
FRONT, BACK = 1.8, -2.6
BASTION_W, BASTION_Z = 4.3, 5.6  # el saliente del centro, donde va el cañón
TOWER_X, TOWER_Z, TOWER_R = (7.5, 19.0, 31.0), 2.6, 3.0
STAIR_RUN = 11.2
MOAT_IN, MOAT_OUT = 6.6, 11.2  # desde el eje de la muralla
SHIELD_Z = 13.5  # dónde nace el escudo
PAVE = (rgb("#bdb2c2"), rgb("#d9cfd0"))
PLUM, PLUM_D = rgb("#6b4fb0"), rgb("#46307f")
OBSID, OBSID_L = rgb("#2f2a4a"), rgb("#4b4378")


def merlons(rng, x0, x1, z, step=1.95):
    """Antepecho y almenas bajas entre `x0` y `x1`, con la cara en `z`: hay que ver por encima."""
    w, m = x1 - x0, (x0 + x1) / 2
    p = [box((m, WALK - 0.1, z), (w, 0.6, 0.46), STONE_1, 0.05)]
    k = max(1, round(w / step))
    for i in range(k):
        x = x0 + w * (i + 0.5) / k
        p.append(box((x, WALK + 0.41, z), (1.05, 0.5, 0.5), vary(rng, STONE_1, 0.04), 0.07))
        p.append(box((x, WALK + 0.7, z), (1.17, 0.14, 0.62), SLATE_BL, 0.04))
    return p


def flags(rng, x0, x1, z0, z1):
    """Losas del adarve."""
    out = []
    nx, nz = max(2, int((x1 - x0) / 1.35)), max(1, round((z1 - z0) / 1.45))
    for i in range(nx):
        for j in range(nz):
            x, z = x0 + (x1 - x0) * (i + 0.5) / nx, z0 + (z1 - z0) * (j + 0.5) / nz
            out.append(box((x, WALK - 0.13, z), ((x1 - x0) / nx - 0.05, 0.28, (z1 - z0) / nz - 0.05), vary(rng, STONE_2, 0.06), 0.03))
    return out


def body(rng, x0, x1, z0, z1, ny=6):
    w, d = x1 - x0, z1 - z0
    c = ((x0 + x1) / 2, (WALK - 0.3) / 2, (z0 + z1) / 2)
    return courses(slab(c, (w, WALK - 0.3, d), STONE_1, max(2, int(w / 1.7)), ny, max(2, int(d / 1.5)), 0.05, rng), rng, 0.06, 0.8)


def rampart(root):
    rng = np.random.default_rng(11)
    p = []
    b = BASTION_W
    for s in (-1, 1):
        x0, x1 = (b, HALF_W) if s > 0 else (-HALF_W, -b)
        w, m = x1 - x0, (x0 + x1) / 2
        p.append(body(rng, x0, x1, BACK + 0.15, FRONT - 0.15))
        # Zócalo en talud, imposta y matacanes.
        p.append(box((m, 0.7, 0), (w, 1.7, FRONT - BACK + 0.5), STONE_2, 0.14, top=(1.0, 0.94)))
        for y in (3.2, WALK - 0.55):
            p.append(box((m, y, FRONT + 0.06), (w, 0.32, 0.42), STONE_2, 0.06))
        k = int(w / 1.5)
        for i in range(k):
            p.append(box((x0 + w * (i + 0.5) / k, WALK - 0.98, FRONT + 0.12), (0.42, 0.55, 0.46), STONE_2, 0.05, top=(1.0, 1.5)))
        p += flags(rng, x0, x1, BACK + 0.02, FRONT)
        p += merlons(rng, x0, x1, FRONT + 0.12)
        p += ashlars(rng, x0, x1, 1.6, WALK - 1.3, FRONT - 0.1, k=0.14)
        p += ashlars(rng, x0, x1, 1.0, WALK - 1.0, BACK + 0.1, k=0.1)
        # Entre torre y torre: contrafuertes, estandartes y una ventana de arquero.
        for x in (13.2, 25.0, 37.2):
            x *= s
            for e in (-1, 1):
                p.append(box((x + e * 2.5, 2.3, FRONT + 0.4), (1.1, 4.6, 1.0), STONE_2, 0.08, top=(0.84, 0.6)))
                p.append(box((x + e * 2.5, 4.65, FRONT + 0.25), (1.2, 0.22, 0.85), SLATE_B, 0.05))
            p.append(rod((x - 1.1, 5.7, FRONT + 0.4), (x + 1.1, 5.7, FRONT + 0.4), 0.08, GOLD, 6, gloss=GOLD_GLOSS))
            p.append(place(cloth(1.9, 3.9, PLUM, 0.06, -0.6), (x, 5.65, FRONT + 0.46)))
            p.append(moon(0.46, 0.08, GOLD_L, (x, 4.2, FRONT + 0.58), gloss=0.4))
    # El baluarte del centro: sale hacia el foso, con el portón alzado debajo del cañón.
    p.append(body(rng, -b, b, BACK + 0.15, BASTION_Z - 0.15))
    p.append(box((0, 0.7, (BACK + BASTION_Z) / 2), (2 * b + 0.4, 1.7, BASTION_Z - BACK + 0.4), STONE_2, 0.14, top=(0.97, 0.97)))
    p += flags(rng, -b, b, BACK + 0.02, BASTION_Z)
    for s in (-1, 1):
        p.append(box((s * b, WALK - 0.1, (FRONT + BASTION_Z) / 2), (0.46, 0.6, BASTION_Z - FRONT + 0.4), STONE_1, 0.05))
        for i in range(2):
            z = FRONT + 0.7 + i * 1.9
            p.append(box((s * b, WALK + 0.41, z), (0.5, 0.5, 1.05), STONE_1, 0.07))
            p.append(box((s * b, WALK + 0.7, z), (0.62, 0.14, 1.17), SLATE_BL, 0.04))
        p.append(box((s * (b - 0.6), WALK + 0.41, BASTION_Z), (1.0, 0.5, 0.5), STONE_1, 0.07))
        p.append(box((s * (b - 0.6), WALK + 0.7, BASTION_Z), (1.12, 0.14, 0.62), SLATE_BL, 0.04))
        p.append(box((s * (b - 0.35), 3.2, BASTION_Z - 0.1), (0.9, 6.4, 0.7), STONE_2, 0.1))
    # Bajo, para que el cañón pueda apuntar al suelo.
    p.append(box((0, WALK - 0.2, BASTION_Z), (2 * b, 0.4, 0.46), STONE_1, 0.05))
    # Portón: puente levadizo subido, con sus cadenas.
    for i in range(7):
        x = -2.4 + 4.8 * (i + 0.5) / 7
        p.append(box((x, 2.75, BASTION_Z + 0.12), (4.8 / 7 - 0.05, 5.2, 0.3), vary(rng, WOOD, 0.08), 0.04))
    for y in (0.9, 2.75, 4.6):
        p.append(box((0, y, BASTION_Z + 0.32), (5.0, 0.3, 0.16), IRON_L, 0.04, gloss=IRON_GLOSS))
        for i in range(6):
            p.append(soft(ball((-2.1 + 0.84 * i, y, BASTION_Z + 0.44), 0.09, 4, 6).paint(GOLD, GOLD_GLOSS)))
    n = 11
    for k in range(n):
        a0, a1 = math.pi * k / n + 0.012, math.pi * (k + 1) / n - 0.012
        q = [(math.cos(a) * 2.7 * r, 4.3 + math.sin(a) * 1.5 * (r + 0.06 * (r > 1))) for a, r in ((a0, 1), (a0, 1.22), (a1, 1.22), (a1, 1))]
        p.append(extrude(q, 0.7, vary(rng, GOLD if k == n // 2 else STONE_2, 0.05), (0, 0, BASTION_Z + 0.1), gloss=0.5 if k == n // 2 else 0.0))
    for s in (-1, 1):
        p.append(pipe([(s * 2.2, 5.1, BASTION_Z + 0.35), (s * 2.6, 6.0, BASTION_Z + 0.5), (s * 3.0, 6.6, BASTION_Z + 0.2)], 0.09, IRON_L, 6, 6, IRON_GLOSS))
    p.append(moon(0.8, 0.14, GOLD_L, (0, 3.0, BASTION_Z + 0.42), gloss=0.5))
    put("Rampart", join(p), root, reach=0.9, strength=0.5, ground=0.0)


def front_towers(root):
    """Torres redondas que asoman hacia el campo. Arriba, una plataforma abierta para la torreta."""
    r = TOWER_R
    for v, h in enumerate((13.5, 16.0, 19.0)):
        rng = np.random.default_rng(70 + v)
        shaft = [(r * 1.2, -0.4), (r * 1.14, 1.6), (r * 0.98, 2.4), (r * 0.94, h - 3.0)]
        p = [courses(lathe(shaft, 22, np.array([STONE_2, STONE_2, STONE_1]), angle=40), rng, 0.05, 0.8)]
        for y in np.arange(WALK - 0.4, h - 3.5, 4.0):
            p.append(lathe([(r * 0.95, y - 0.3), (r * 1.05, y - 0.18), (r * 1.05, y + 0.18), (r * 0.95, y + 0.3)], 22, STONE_2, angle=40))
        n = 14
        for k in range(n):
            d = polar(1, math.tau * (k + 0.5) / n)
            p.append(beam(d * r * 0.9 + Y * (h - 3.4), d * r * 1.2 + Y * (h - 2.0), 0.42, 0.5, STONE_2, 0.05))
        # La terraza vuela sobre los canes; una falda de teja azul por debajo le da remate.
        p.append(lathe([(r * 1.02, h - 2.2), (r * 1.3, h - 1.85), (r * 1.3, h - 0.02), (0, h)], 26, np.array([STONE_2, STONE_1, STONE_2]), angle=35))
        p.append(lathe([(r * 1.32, h - 1.0), (r * 1.5, h - 1.5), (r * 1.46, h - 1.6), (r * 1.3, h - 1.25)], 26, SLATE_BL, angle=30))
        p += battlement_ring(r * 1.32, h - 0.1, 10, STONE_1, 0.42, 0.75, 0.6)
        p.append(lathe([(2.2, h), (2.2, h + 0.05), (1.95, h + 0.05), (1.95, h)], 24, PLUM, angle=30, gloss=0.2))
        for k in range(4):
            a = math.pi / 2 + (k - 1.5) * 0.75
            d = polar(1, a)
            y = 3.6 + (k % 2) * 4.2
            while y < h - 5:
                p += arch_window(d * r * 0.94 + Y * y, d, 0.7, 1.7, WINDOW if rng.random() < 0.6 else OBSID)
                y += 5.0
        # Cuatro agujas en la corona: la torre se lee alta desde el campo.
        for k in range(4):
            at = polar(r * 1.22, math.tau * (k + 0.5) / 4)
            p.append(lathe([(0.42, h - 2.4), (0.46, h + 0.9), (0.62, h + 1.0), (0.3, h + 2.1), (0.03, h + 3.6)], 8, np.array([STONE_1, STONE_2, SLATE_B, SLATE_BL]), at, angle=30))
            p.append(soft(ball(at + Y * (h + 3.65), 0.12, 5, 7).paint(GOLD_L, GOLD_GLOSS)))
        p.append(place(cloth(1.7, 4.2, rgb("#2f56c4"), 0.06, -0.6), (0, h - 3.6, r * 1.0 + 0.12)))
        p.append(rod((-1.0, h - 3.55, r * 1.0 + 0.06), (1.0, h - 3.55, r * 1.0 + 0.06), 0.07, GOLD, 6, gloss=GOLD_GLOSS))
        p.append(star(0.42, 0.1, GOLD_L, (0, h - 5.2, r * 1.0 + 0.26), points=8, inner=0.45))
        put(f"Tower{v}", join(p), root, reach=1.0, strength=0.5, ground=0.0)


def moat(root):
    """Foso recto al pie de la muralla, con pretil a los dos lados, y la línea de donde nace el escudo."""
    rng = np.random.default_rng(4)
    p = []
    for z in (MOAT_IN, MOAT_OUT):
        x = -HALF_W
        while x < HALF_W:
            w = rng.uniform(1.2, 1.9)
            h = 0.36 + rng.uniform(-0.03, 0.05)
            p.append(box((x + w / 2, h / 2 - 0.15, z), (w - 0.03, h + 0.3, 0.6), vary(rng, STONE_2, 0.09), 0.05))
            if rng.random() < 0.85:
                p.append(box((x + w / 2, h + 0.05, z), (w - 0.03, 0.1, 0.7), vary(rng, STONE_1, 0.06), 0.03))
            x += w
    # La línea de la que nace el escudo: losas al ras con incrustaciones de oro.
    n = 56
    for k in range(n):
        x = -HALF_W + 2 * HALF_W * (k + 0.5) / n
        c = SLATE_B if k % 7 == 3 else PAVE[k % 2]
        p.append(box((x, -0.05, SHIELD_Z), (2 * HALF_W / n - 0.03, 0.28, 1.1), vary(rng, c, 0.07), 0.03))
        if k % 7 == 3:
            p.append(star(0.36, 0.05, GOLD_L, (x, 0.1, SHIELD_Z), rot(x=-90), points=4, inner=0.35))
    put("Moat", join(p), root, reach=0.5, strength=0.45, ground=0.0)


# --- Los acantilados -----------------------------------------------------------------------------


ROCKS = [rgb("#8a86b8"), rgb("#a29ac4"), rgb("#787bb0"), rgb("#b3a3bf")]


def cliff(root, k, w, h, seed):
    """Paño de acantilado de `w` m con la cara a +Z: estratos en escalones, grietas y cornisas con hierba."""
    rng = np.random.default_rng(seed)
    nx, ny = 34, 40
    ledges = np.sort(rng.uniform(0.12, 0.92, 5)) * h
    deep = rng.uniform(0.8, 2.0, 5)
    v = []
    for j in range(ny + 1):
        t = j / ny
        for i in range(nx + 1):
            x = -w / 2 + w * i / nx
            u = i / nx
            top = h * (1 + 0.13 * noise3(np.array([[x * 0.13, seed, 0.0]]), 4)[0])
            if t < 0.82:
                y = -2.5 + (top + 2.5) * (t / 0.82)
                tilt = noise3(np.array([[x * 0.09, y * 0.05, seed]]), 2)[0] * 1.8
                back = 0.12 * max(y, 0) + sum(d * sstep(l - 0.35, l + 0.35, y + tilt) for l, d in zip(ledges, deep))
                q = np.array([[x * 0.2, y * 0.07, seed * 1.7]])
                crag = (ridged(q, 3, seed)[0] - 0.5) * 4.6 + noise3(np.array([[x * 0.6, y * 0.35, seed]]), 6)[0] * 0.55
                z = -back + crag
            else:
                e = (t - 0.82) / 0.18
                y = top + 0.9 * noise3(np.array([[x * 0.2, e * 3, seed]]), 9)[0] * e
                z = v[-(nx + 1)][2] - 14.0 / (ny * 0.18)
            # Las puntas se retiran: así un paño entra detrás del siguiente sin costura a la vista.
            z -= 3.2 * (sstep(0.86, 1.0, u) + sstep(0.14, 0.0, u))
            v.append((x, y, z))
    v = np.array(v)
    f = []
    for j in range(ny):
        for i in range(nx):
            a = j * (nx + 1) + i
            f.append([a, a + 1, a + nx + 2, a + nx + 1])
    g = facet_rock(Geo(v, f), h, seed)
    p = [g]
    foot = []
    for i in range(9):
        x = -w / 2 + w * (i + rng.uniform(0.1, 0.9)) / 9
        s = rng.uniform(0.7, 2.0)
        near = v[np.argmin((v[:, 0] - x) ** 2 + (v[:, 1] - 1.0) ** 2)]
        foot.append(place(boulder(rng, (s, s * 0.85, s), seed + i), (x, s * 0.25, near[2] + s * 0.5)))
    # Matas que cuelgan de las cornisas.
    for i in range(16):
        x, y = rng.uniform(-w * 0.42, w * 0.42), ledges[rng.integers(5)] + rng.uniform(0.2, 0.7)
        near = v[np.argmin((v[:, 0] - x) ** 2 + (v[:, 1] - y) ** 2)]
        foot.append(clump(rng, near + Z * 0.2, rng.uniform(0.6, 1.25), vary(rng, mix(LEAF_D, LEAF_M, rng.random()), 0.06), (4, 7)))
    put(f"Cliff{k}", join(p + foot), root, reach=2.4, strength=0.45)
    # Vetas de cristal que asoman de la roca y alumbran de noche.
    p = []
    for i in range(4):
        x, y = rng.uniform(-w * 0.36, w * 0.36), rng.uniform(0.12, 0.7) * h
        near = v[np.argmin((v[:, 0] - x) ** 2 + (v[:, 1] - y) ** 2)]
        for m in range(4):
            s = rng.uniform(0.9, 2.1) * (1.3 if m == 0 else 0.8)
            d = np.array([rng.uniform(-0.8, 0.8), rng.uniform(-0.1, 0.9), 1.0])
            p.append(grown(quartz(rng, s * 0.23, s, s * 0.45, 6, base="buried"), near + X * rng.uniform(-0.6, 0.6) - Z * 0.4, d))
    put(f"CliffGems{k}", join(p), root)


def facet_rock(g, h, seed):
    """Normales quebradas y color por estratos; donde la roca mira arriba, hierba."""
    g = solid(g.v, [list(q) for q in g.f], ROCKS[0], 32)
    n = g.n
    # `solid` no sabe qué lado es fuera en una pieza abierta.
    if (n[:, 2] * (g.v[:, 1] < h * 0.7)).sum() < 0:
        n = g.n = -n
        g.f = [list(q)[::-1] for q in g.f]
    y = g.v[:, 1] + 1.4 * noise3(g.v * np.array([0.12, 0.05, 0.12]), seed)
    band = np.floor(y / 1.7).astype(int)
    tone = np.random.default_rng(seed).integers(0, len(ROCKS), 80)
    c = np.array(ROCKS)[tone[np.clip(band, 0, 79)]]
    c = c * (0.78 + 0.3 * sstep(0, h, g.v[:, 1]))[:, None] * (1 + 0.07 * noise3(g.v * 0.8, seed + 2))[:, None]
    grass = np.clip((n[:, 1] - 0.55) * 3.2 + 0.4 * noise3(g.v * 0.5, seed + 3), 0, 1)[:, None]
    g.c = np.clip(c * (1 - grass) + mix(GRASS_A, GRASS_B, 0.6) * grass, 0, 1)
    g.pat[:] = ROCK
    return g


def bulwark(root):
    rampart(root)
    front_towers(root)
    moat(root)
    stairs(root, np.random.default_rng(8), WALK, STAIR_RUN, 20)
    for k, (w, h, s) in enumerate(((22, 27, 301), (22, 32, 317), (22, 24, 331))):
        cliff(root, k, w, h, s)


# --- La campana ----------------------------------------------------------------------------------


def bell(root):
    """Una luna de piedra alzada sobre un risco: de su punta cuelga la campana."""
    rng = np.random.default_rng(400)
    p = [place(boulder(rng, (3.4, 1.5, 2.6), 410, 320), (0.3, 0.3, 0))]
    for k, (r, y) in enumerate(((2.5, 0.9), (2.0, 1.45))):
        for i in range(14):
            p.append(wedge(0.2, r, math.tau * i / 14, math.tau * (i + 1) / 14, y - 0.6, y, vary(rng, STONE_2 if k else STONE_1, 0.07), 0.05))
    # La media luna, a dovelas: gruesa abajo y afilada en las puntas.
    n = 22
    c = np.array([0.0, 6.8, 0.0])
    ring = []
    for i in range(n + 1):
        t = i / n
        a = math.radians(-248 + 296 * t)
        w = 0.35 + 1.25 * math.sin(math.pi * t) ** 0.8
        ring.append((a, 5.0 - w * 0.5, 5.0 + w * 0.5))
    for i in range(n):
        (a0, i0, o0), (a1, i1, o1) = ring[i], ring[i + 1]
        q = [(math.cos(a0) * i0, math.sin(a0) * i0), (math.cos(a0) * o0, math.sin(a0) * o0), (math.cos(a1) * o1, math.sin(a1) * o1), (math.cos(a1) * i1, math.sin(a1) * i1)]
        s = 0.55 + 0.75 * math.sin(math.pi * (i + 0.5) / n)
        p.append(extrude(q, s * 1.35, vary(rng, STONE_1 if i % 2 else STONE_2, 0.05), c))
        if 2 < i < n - 3:
            am, om = (a0 + a1) / 2, (o0 + o1) / 2
            p.append(box(c + np.array([math.cos(am) * om, math.sin(am) * om, 0]), (0.16, 1.05, s * 0.7), GOLD, 0.04, rot(z=math.degrees(am)), gloss=GOLD_GLOSS))
    # Yugo del que cuelga.
    p.append(pipe([(-3.1, 10.75, 0), (-1.4, 11.35, 0), (0, 11.0, 0), (1.4, 11.35, 0), (3.1, 10.75, 0)], [0.24, 0.3, 0.34, 0.3, 0.24], IRON_L, 20, 8, IRON_GLOSS))
    for s in (-1, 1):
        p.append(hoop(0.42, 0.12, GOLD, (s * 1.4, 11.35, 0), X, 14, 6, GOLD_GLOSS))
    put("BellFrame", join(p), root, reach=0.9, strength=0.45, ground=0.0)
    g = []
    for i in range(3, n - 3, 2):
        am = (ring[i][0] + ring[i + 1][0]) / 2
        for s in (-1, 1):
            z = s * (0.55 + 0.75 * math.sin(math.pi * (i + 0.5) / n)) * 0.69
            g.append(star(0.26, 0.12, rgb("#bff4ff"), c + np.array([math.cos(am) * 5.0, math.sin(am) * 5.0, z]), points=4, inner=0.35, gloss=0))
    put("BellRunes", join(g), root)
    # La campana: el origen, en el eje del que cuelga. Bronce oscuro con cenefas de oro.
    prof = [(0.0, -0.5), (0.55, -0.52), (0.95, -0.8), (1.12, -1.3), (1.2, -2.1), (1.38, -2.9), (1.72, -3.5), (1.95, -3.85), (1.9, -4.0), (1.62, -3.92), (1.3, -3.3), (1.05, -2.2), (0.9, -1.1), (0.0, -0.8)]
    cols = [HONEY, HONEY, HONEY, rgb("#b9782f"), rgb("#b9782f"), rgb("#a5652a"), GOLD, GOLD_L, GOLD, PLUM_D, PLUM_D, PLUM_D, PLUM_D]
    p = [lathe(prof[::-1], 32, np.array(cols[::-1]), angle=50, gloss=0.65)]
    for y, r in ((-1.35, 1.15), (-2.65, 1.33), (-3.45, 1.72)):
        p.append(hoop(r, 0.07, GOLD_L, (0, y, 0), None, 36, 6, GOLD_GLOSS))
    for k in range(8):
        d = polar(1, math.tau * k / 8)
        p.append(moon(0.27, 0.07, GOLD_L, d * 1.27 + Y * -2.02, heading(d), gloss=0.5) if k % 2 else star(0.27, 0.1, GOLD_L, d * 1.27 + Y * -2.0, heading(d), points=5))
    p.append(hoop(0.34, 0.11, IRON_L, (0, -0.2, 0), Z, 16, 6, IRON_GLOSS))
    put("Bell", join(p), root, reach=0.5, strength=0.35)
    put("Clapper", join([rod((0, -0.8, 0), (0, -3.5, 0), 0.07, IRON_L, 6, gloss=IRON_GLOSS), place(quartz(rng, 0.42, 0.35, 0.55, 6, base="point"), (0, -3.95, 0))]), root)


# --- El cañón ------------------------------------------------------------------------------------


def cannon(root):
    """Todo mira a +Z con el origen en el eje de giro (2 m sobre el adarve)."""
    rng = np.random.default_rng(500)
    # Plataforma giratoria: corona dentada, dos quijadas con la luna y el sitio del mago detrás.
    p = [lathe([(2.35, -2.0), (2.35, -1.78), (2.05, -1.7), (1.9, -1.45), (0, -1.4)], 32, np.array([IRON_L, GOLD, OBSID_L, OBSID]), angle=30, gloss=0.4)]
    for k in range(20):
        d = polar(2.36, math.tau * k / 20)
        p.append(box(d + Y * -1.89, (0.3, 0.2, 0.3), IRON_L, 0.04, heading(d), gloss=IRON_GLOSS))
    for s in (-1, 1):
        jaw = [(-1.5, -1.5), (1.5, -1.5), (1.15, -0.5), (0.62, 0.55), (0.0, 0.85), (-0.62, 0.55), (-1.15, -0.5)]
        p.append(extrude(jaw, 0.42, OBSID_L, (s * 1.5, 0, 0), rot(y=90), gloss=0.35))
        p.append(extrude([(a * 0.8, b * 0.8 - 0.1) for a, b in jaw], 0.52, OBSID, (s * 1.5, 0, 0), rot(y=90), gloss=0.35))
        p.append(lathe([(0.52, 0), (0.52, 0.16), (0.36, 0.3), (0, 0.34)], 18, GOLD, (s * 1.7, 0, 0), X * s, gloss=GOLD_GLOSS))
        p.append(moon(0.36, 0.1, GOLD_L, (s * 1.8, -0.85, 0), rot(y=90 * s), gloss=0.5))
        p.append(pipe([(s * 1.45, -1.45, -1.0), (s * 1.35, -1.2, -2.6), (s * 1.0, -1.25, -3.6)], [0.16, 0.13, 0.12], GOLD, 10, 8, GOLD_GLOSS))
    p.append(box((0, -1.3, -3.55), (2.4, 0.16, 1.5), OBSID_L, 0.05, gloss=0.3))
    for k in range(5):
        p.append(box((-0.96 + 0.48 * k, -1.2, -3.55), (0.42, 0.06, 1.36), vary(rng, WOOD_L, 0.06), 0.02))
    p.append(box((0, -1.62, -3.0), (0.7, 0.5, 2.6), OBSID, 0.08, gloss=0.3))
    put("Mount", join(p), root, reach=0.5, strength=0.4)
    # El tubo: recámara en jaula, caña de obsidiana con costillas de oro y tres garras en la boca.
    p = [lathe([(0.35, -1.75), (0.62, -1.6), (0.7, -1.35)], 24, GOLD, axis=Z, gloss=GOLD_GLOSS)]
    p.append(lathe([(0.78, 0.35), (0.95, 0.5), (0.98, 0.95), (0.74, 1.15), (0.62, 1.6), (0.56, 3.6), (0.5, 4.9), (0.66, 5.05), (0.7, 5.35), (0.5, 5.45), (0.34, 5.3), (0.32, 4.4), (0, 4.3)], 28, np.array([GOLD, OBSID_L, OBSID_L, GOLD, OBSID, OBSID, OBSID_L, GOLD, GOLD_L, OBSID, PLUM_D, PLUM_D]), axis=Z, angle=32, gloss=0.5))
    for k in range(6):
        d = polar(1, math.tau * (k + 0.5) / 6)
        d = np.array([d[0], d[2], 0])
        p.append(pipe([d * 0.62 - Z * 1.4, d * 1.02 - Z * 0.95, d * 1.08 - Z * 0.35, d * 0.86 + Z * 0.45], [0.09, 0.11, 0.11, 0.09], GOLD, 12, 7, GOLD_GLOSS))
    for z, r in ((1.9, 0.67), (2.75, 0.65), (3.6, 0.62)):
        p.append(place(hoop(r, 0.07, GOLD, sides=28, gloss=GOLD_GLOSS), Z * z, rot(x=90)))
    for k in range(3):
        a = math.tau * k / 3 + math.pi / 2
        d = np.array([math.cos(a), math.sin(a), 0])
        # Costilla que recorre la caña y acaba en garra.
        p.append(pipe([d * 0.72 + Z * 1.2, d * 0.7 + Z * 2.6, d * 0.68 + Z * 4.6, d * 0.95 + Z * 5.6, d * 0.98 + Z * 6.5, d * 0.52 + Z * 7.5], [0.13, 0.12, 0.13, 0.17, 0.14, 0.02], IRON_L, 22, 8, IRON_GLOSS))
        p.append(star(0.2, 0.12, GOLD_L, d * 0.92 + Z * 5.25, rot(z=math.degrees(a) - 90) @ rot(x=-90), points=4, inner=0.4))
    put("Barrel", join(p), root, reach=0.4, strength=0.35)
    # Lo que se enciende: venas de la caña y toberas de la recámara.
    p = []
    for k in range(3):
        a = math.tau * (k + 0.5) / 3 + math.pi / 2
        d = np.array([math.cos(a), math.sin(a), 0])
        for z in np.arange(1.5, 4.8, 0.42):
            r = 0.62 - (z - 1.5) * 0.03
            p.append(box(d * r + Z * z, (0.1, 0.16, 0.26), rgb("#ffffff"), 0.0, rot(z=math.degrees(a) - 90)))
    put("Veins", join(p), root)
    put("Core", facet(ball((0, 0, -0.55), (0.72, 0.72, 0.82), 6, 10).paint(np.ones(3))), root)
    put("Lens", place(quartz(rng, 0.27, 0.3, 0.5, 6, base="point"), (0, 0, 0), rot(x=90)), root)
    # Los aros que giran delante: uno por cada mejora.
    for k, (r, n) in enumerate(((1.15, 8), (1.5, 10), (1.9, 12), (2.35, 14))):
        p = [place(hoop(r, 0.07, GOLD if k % 2 else IRON_L, sides=44, height=0.14, gloss=GOLD_GLOSS), r=rot(x=90))]
        for i in range(n):
            a = math.tau * i / n
            d = np.array([math.cos(a), math.sin(a), 0])
            p.append(box(d * (r + 0.1), (0.24, 0.14, 0.2), OBSID_L if i % 2 else GOLD_L, 0.03, rot(z=math.degrees(a)), gloss=0.5))
        put(f"Ring{k}", join(p), root)
        g = []
        for i in range(n):
            a = math.tau * (i + 0.5) / n
            d = np.array([math.cos(a), math.sin(a), 0])
            g.append(star(0.13, 0.2, np.ones(3), d * r, points=4, inner=0.4, gloss=0))
        put(f"RingGlow{k}", join(g), root)


def warworks(root):
    bell(root)
    cannon(root)


if __name__ == "__main__":
    main({"bulwark": bulwark, "warworks": warworks}, ROOT / "game/defense/models")
