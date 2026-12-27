"""El castillo del modo de defensa   (python tools/blender/fortress.py)
-> game/defense/models/fortress.glb (la torre del homenaje con su alcoba)
-> game/defense/models/engines.glb  (peana y cabezas de las torretas, cama y estandartes)

La muralla y las torres del frente están en `bulwark.py`, que toma de aquí los sillares y la escalera.
"""

import math

import numpy as np
from forge import *  # noqa: F403
from hut import GOLD, HONEY, IRON_L, PAGE, RUG, WOOD, WOOD_D, WOOD_L
from land import (
    SLATE_B, SLATE_BL, STONE_1, STONE_2, TILE_R, WALL, WINDOW, arch_window, battlement_ring, cloth, courses, tower,
)
from sanctum import GOLD_L, moon, polar

KEEP_H = 18.0  # la azotea
PLUM, PLUM_D = rgb("#6b4fb0"), rgb("#46307f")
ICE, ICE_L = rgb("#8fdcff"), rgb("#e2fbff")
EMBER, EMBER_L = rgb("#ff8a2a"), rgb("#ffd36a")
BOLT, BOLT_L = rgb("#ffe45c"), rgb("#fffbd0")
ROCK = rgb("#a79b9a")


def ashlars(rng, x0, x1, y0, y1, z, step=1.0, k=0.16):
    """Sillares sueltos que asoman de la cara: la muralla no es una pared lisa."""
    out = []
    for _ in range(int((x1 - x0) * k * 3)):
        x, y = rng.uniform(x0 + 0.8, x1 - 0.8), y0 + step * (0.5 + rng.integers(0, max(1, int((y1 - y0) / step))))
        out.append(box((x, y, z), (rng.uniform(0.9, 1.7), step * 0.86, 0.12), vary(rng, STONE_2, 0.08), 0.03))
    return out


def stairs(root, rng, walk, run, n):
    """Escalera pegada por dentro a la muralla: sube hacia +X hasta el adarve, a `walk` m."""
    w = 2.0
    p = []
    for k in range(n):
        x = -run / 2 + run * (k + 0.5) / n
        h = walk * (k + 1) / n
        p.append(box((x, h / 2, 0), (run / n + 0.02, h, w), vary(rng, STONE_1, 0.04), 0.02))
        p.append(box((x - 0.03, h - 0.05, 0), (run / n + 0.08, 0.12, w + 0.1), STONE_2, 0.02))
    g = join(p)
    put("StairsL", g, root, reach=0.5, strength=0.5, ground=0.0)
    put("StairsR", g.mirrored(), root, reach=0.5, strength=0.5, ground=0.0)


def keep(root, rng):
    """Torre del homenaje: 14 x 14, con la alcoba del mago abierta a +Z en un gran arco."""
    h, hw, hall_w, hall_d, hall_h, zf = KEEP_H, 7.0, 9.0, 8.0, 4.6, 7.0
    p = []
    wall = lambda c, s, nx, ny, nz: courses(slab(c, s, STONE_1, nx, ny, nz, 0.05, rng), rng, 0.05, 0.9)  # noqa: E731
    # Tres lados macizos, el piso de encima y la fachada con el hueco de la alcoba.
    side = hw - hall_w / 2
    for s in (-1, 1):
        p.append(wall((s * (hw - side / 2), hall_h / 2, 0), (side, hall_h, 2 * hw), 2, 5, 8))
    p.append(wall((0, hall_h / 2, (zf - hall_d - hw) / 2), (hall_w, hall_h, 2 * hw - hall_d), 6, 5, 4))
    p.append(wall((0, (h + hall_h) / 2, 0), (2 * hw, h - hall_h, 2 * hw), 8, 10, 8))
    p.append(box((0, 0.5, -hw - 0.1), (2 * hw + 0.5, 1.2, 0.5), STONE_2, 0.1))
    for s in (-1, 1):
        p.append(box((s * (hw + 0.1), 0.5, 0), (0.5, 1.2, 2 * hw + 0.4), STONE_2, 0.1))
        p.append(box((s * (hw - side / 2 + 0.1), 0.5, hw + 0.1), (side + 0.3, 1.2, 0.5), STONE_2, 0.1))
    # Suelo de tarima y techo con vigas en la alcoba.
    for k in range(9):
        x = -hall_w / 2 + hall_w * (k + 0.5) / 9
        p.append(box((x, 0.03, zf - hall_d / 2), (hall_w / 9 - 0.04, 0.1, hall_d), vary(rng, WOOD_L, 0.08), 0.01))
    for k in range(4):
        p.append(box((0, hall_h - 0.2, zf - 1.2 - k * 2.0), (hall_w, 0.36, 0.34), WOOD_D, 0.04))
    # Arco de la fachada: pilares, dovelas y clave.
    a_w = hall_w / 2
    for s in (-1, 1):
        p.append(box((s * (a_w + 0.05), 1.5, zf + 0.05), (0.8, 3.0, 0.9), STONE_2, 0.08))
        p.append(box((s * (a_w + 0.05), 3.05, zf + 0.05), (1.05, 0.24, 1.1), STONE_2, 0.05))
    n = 13
    for k in range(n):
        a0, a1 = math.pi * k / n + 0.01, math.pi * (k + 1) / n - 0.01
        q = [(math.cos(a) * a_w * r, 3.0 + math.sin(a) * 1.55 * (r + (r - 1) * 0.9)) for a, r in ((a0, 1), (a0, 1.13), (a1, 1.13), (a1, 1))]
        p.append(extrude(q, 0.95, vary(rng, GOLD if k == n // 2 else STONE_2, 0.05), (0, 0, zf + 0.05), gloss=0.5 if k == n // 2 else 0.0))
    arc = [(math.cos(a) * a_w, 3.0 + math.sin(a) * 1.55) for a in np.linspace(0, math.pi, 15)]
    p.append(extrude([(a_w, 3.0), (a_w, hall_h + 0.05), (-a_w, hall_h + 0.05), (-a_w, 3.0)] + arc[::-1][1:-1], 0.5, STONE_1, (0, 0, zf - 0.25)))
    # Cornisas, ventanas y el gran rosetón de la luna.
    for y in (5.4, 11.6, h - 1.1):
        p.append(box((0, y, 0), (2 * hw + 0.4, 0.4, 2 * hw + 0.4), STONE_2, 0.06))
    for d in (Z, -Z, X, -X):
        s = np.cross(Y, d)
        for k in (-1, 1):
            p += arch_window(d * hw + s * k * 3.6 + Y * 7.0, d, 1.0, 2.6, WINDOW)
        if d is not Z:
            p += arch_window(d * hw + Y * 7.0, d, 1.0, 2.6, WINDOW)
        # Un piso más, con contrafuertes de aguja: la torre manda sobre la muralla.
        for k in (-1, 0, 1):
            p += arch_window(d * hw + s * k * 2.6 + Y * 12.6, d, 0.95, 2.9, WINDOW)
        for k in (-1, 1):
            at = d * (hw + 0.45) + s * k * 5.0
            p.append(box(at + Y * (h * 0.36), (0.9, h * 0.72, 1.1), STONE_2, 0.08, heading(d), top=(0.85, 0.7)))
            p.append(lathe([(0.5, 0), (0.62, 0.2), (0.3, 1.4), (0.03, 3.0)], 4, np.array([STONE_2, SLATE_B, SLATE_BL]), at + Y * (h * 0.72), angle=30, phase=math.pi / 4))
    p.append(lathe([(0, 0), (1.7, 0.02), (1.8, 0.2), (1.55, 0.3), (0, 0.34)], 24, PLUM, (0, 8.6, hw), Z, gloss=0.3))
    p.append(hoop(1.72, 0.16, GOLD, (0, 8.6, hw + 0.25), Z, 28, 6, GOLD_GLOSS))
    p.append(moon(1.1, 0.2, GOLD_L, (0, 8.6, hw + 0.45), gloss=0.5))
    p.append(star(0.42, 0.16, GOLD_L, (0.45, 8.6, hw + 0.45)))
    # Almenas y cuatro torres.
    for d in (Z, -Z, X, -X):
        s = np.cross(Y, d)
        for k in range(-3, 4):
            p.append(box(d * (hw + 0.05) + s * k * 1.7 + Y * (h + 0.4), (1.0, 1.1, 0.5), STONE_1, 0.07, heading(d)))
    for sx in (-1, 1):
        for sz in (-1, 1):
            p += tower(rng, (sx * hw, 0, sz * hw), h + 3.0 if sz > 0 else h + 9.0, 2.1, SLATE_B if sx * sz > 0 else PLUM, 14)
    # Azotea abierta: aquí va el cristal (`grounds.py heart`). Losas en damero y un cerco de oro.
    p.append(box((0, h + 0.0, 0), (2 * hw - 0.6, 0.12, 2 * hw - 0.6), STONE_2, 0.02))
    k = 9
    for i in range(k):
        for j in range(k):
            c = STONE_1 if (i + j) % 2 else mix(STONE_2, PLUM, 0.12)
            w = (2 * hw - 0.8) / k
            at = (-hw + 0.4 + w * (i + 0.5), h + 0.08, -hw + 0.4 + w * (j + 0.5))
            p.append(box(at, (w - 0.04, 0.1, w - 0.04), vary(rng, c, 0.05), 0.02))
    p.append(hoop(4.6, 0.09, GOLD, (0, h + 0.14, 0), None, 48, 5, 0.4))
    put("Keep", join(p), root, reach=1.6, strength=0.5, ground=0.0)
    # Muebles de la alcoba: alfombra, estantería, candelabros y baúl.
    # La alfombra son tres discos, cada uno algo más alto: `lathe` tapa los extremos del perfil, así
    # que un aro con hueco dejaría una tapa al ras de la tela, parpadeando.
    p = [
        lathe([(0, 0.02), (r, 0.02), (r, y), (0, y)], 26, c, (0, 0, 2.6))
        for r, y, c in ((2.3, 0.12, RUG), (1.75, 0.14, GOLD_L), (1.5, 0.16, RUG))
    ]
    for s in (-1, 1):
        x = s * 4.1
        for y in (0.15, 1.05, 1.95, 2.85):
            p.append(box((x, y, 0.6), (0.7, 0.1, 2.6), WOOD, 0.02))
        for z in (-0.7, 1.9):
            p.append(box((x, 1.5, z), (0.72, 3.0, 0.12), WOOD_D, 0.02))
        for y in (0.2, 1.1, 2.0):
            z = -0.55
            while z < 1.7:
                t, hh = rng.uniform(0.1, 0.2), rng.uniform(0.5, 0.72)
                c = [TILE_R, SLATE_BL, PLUM, HONEY, rgb("#3f8f5a")][rng.integers(5)]
                p.append(box((x, y + hh / 2, z + t / 2), (0.46, hh, t), vary(rng, c, 0.1), 0.01, gloss=0.15))
                z += t + 0.015 + (0.25 if rng.random() < 0.12 else 0)
    put("Furniture", join(p), root, reach=0.4, strength=0.5, ground=0.1)


def bed(root, rng):
    """Cama con dosel: aquí se duerme para que llegue la mañana. Cabecero hacia -Z."""
    p = []
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.append(lathe([(0.1, 0), (0.12, 0.2), (0.07, 0.35), (0.07, 2.5), (0.12, 2.6), (0.05, 2.75)], 8, WOOD, (sx * 1.0, 0, sz * 1.35)))
            p.append(soft(ball((sx * 1.0, 2.82, sz * 1.35), 0.1, 6, 8).paint(GOLD_L, GOLD_GLOSS)))
        p.append(box((sx * 1.0, 0.42, 0), (0.12, 0.24, 2.7), WOOD_D, 0.02))
        p.append(beam((sx, 2.5, -1.35), (sx, 2.5, 1.35), 0.09, 0.09, WOOD, 0.01))
        # Cortinas recogidas en el cabecero.
        p.append(pipe([(sx * 0.98, 2.45, -1.2), (sx * 1.0, 1.7, -1.12), (sx * 1.03, 0.9, -1.2), (sx * 1.02, 0.3, -1.12)], [0.2, 0.17, 0.09, 0.2], PLUM, 10, 8))
    for z in (-1.35, 1.35):
        p.append(beam((-1, 2.5, z), (1, 2.5, z), 0.09, 0.09, WOOD, 0.01))
    p.append(box((0, 0.95, -1.38), (2.0, 1.2, 0.12), WOOD, 0.03))
    p.append(moon(0.32, 0.08, GOLD_L, (0, 1.2, -1.28), gloss=0.5))
    p.append(box((0, 0.5, 1.38), (2.0, 0.5, 0.1), WOOD, 0.03))
    p.append(box((0, 0.58, 0), (1.9, 0.34, 2.6), PAGE, 0.1))
    p.append(box((0, 0.72, 0.35), (2.02, 0.22, 1.95), PLUM, 0.09))
    p.append(box((0, 0.75, -0.55), (2.04, 0.2, 0.34), PAGE, 0.08))
    for k in range(5):
        p.append(star(0.12, 0.04, GOLD_L, (-0.7 + 0.35 * k, 0.84, 0.15 + 0.5 * (k % 2)), rot(x=-90), points=4, inner=0.35))
    for s in (-1, 1):
        p.append(soft(ball((s * 0.48, 0.84, -1.0), (0.42, 0.14, 0.26), 7, 12).paint(light(PAGE, 0.3))))
    top = solid([(-1.08, 2.56, -1.42), (1.08, 2.56, -1.42), (1.08, 2.56, 1.42), (-1.08, 2.56, 1.42), (-0.5, 2.85, -0.9), (0.5, 2.85, -0.9), (0.5, 2.85, 0.9), (-0.5, 2.85, 0.9)],
                [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], PLUM_D, 20)
    p.append(top)
    put("Bed", join(p), root, reach=0.35, strength=0.5, ground=0.0)


def engines(root):
    rng = np.random.default_rng(5)
    bed(root, rng)
    # Peana de todas las torretas: octógono con runas doradas.
    p = [lathe([(1.15, 0), (1.15, 0.2), (0.95, 0.35), (0.8, 0.8), (0.95, 1.0), (0.95, 1.15)], 8, np.array([STONE_2, STONE_1, STONE_1, STONE_2, STONE_2]), angle=20)]
    p.append(hoop(0.84, 0.05, GOLD, (0, 0.62, 0), None, 24, 6, GOLD_GLOSS))
    for k in range(8):
        a = math.tau * (k + 0.5) / 8
        d = np.array([math.cos(a), 0, math.sin(a)])
        p.append(star(0.13, 0.05, GOLD_L, d * 1.04 + Y * 0.26, heading(d), points=4, inner=0.35))
    put("Base", join(p), root, reach=0.3, strength=0.45, ground=0.0)
    # Solar vacío: aro de piedra con la marca de «aquí se construye».
    p = [lathe([(1.2, -0.05), (1.2, 0.1), (0.95, 0.12), (0, 0.12)], 24, STONE_2, angle=30), hoop(1.07, 0.05, GOLD, (0, 0.13, 0), None, 28, 6, GOLD_GLOSS)]
    for k in range(4):
        a = math.tau * k / 4
        p.append(star(0.16, 0.06, GOLD_L, (math.cos(a) * 0.62, 0.13, math.sin(a) * 0.62), rot(x=-90), points=4, inner=0.35))
    put("Plot", join(p), root)
    # Aro que se suma con cada nivel.
    p = [hoop(1.02, 0.06, GOLD_L, (0, 0, 0), None, 28, 6, GOLD_GLOSS)]
    for k in range(6):
        a = math.tau * k / 6
        p.append(facet(ball((math.cos(a) * 1.02, 0, math.sin(a) * 1.02), 0.09, 4, 6).paint(PLUM, 0.6)))
    put("Ring", join(p), root)
    # Brasas: pebetero de hierro con un gajo de lava. Mira a -Z.
    p = [lathe([(0.2, 0), (0.24, 0.3), (0.66, 0.62), (0.78, 1.0), (0.66, 1.0), (0.5, 0.75)], 10, np.array([IRON_L, IRON_L, IRON_L, GOLD, IRON_L]), angle=25, gloss=IRON_GLOSS)]
    for k in range(5):
        a = math.tau * k / 5
        d = np.array([math.cos(a), 0, math.sin(a)])
        p.append(pipe([d * 0.7 + Y * 0.8, d * 0.95 + Y * 1.1, d * 0.85 + Y * 1.5], [0.08, 0.07, 0.02], GOLD, 6, 6, GOLD_GLOSS))
    put("Ember", join(p), root, reach=0.25, strength=0.4)
    put("EmberGlow", join([facet(ball((0, 1.02, 0), (0.55, 0.3, 0.55), 5, 9).paint(EMBER)), facet(ball((0.12, 1.22, 0), (0.26, 0.34, 0.26), 5, 7).paint(EMBER_L))]), root)
    # Escarcha: cristales de hielo en una corola de plata.
    p = [lathe([(0.3, 0), (0.55, 0.2), (0.6, 0.35), (0.4, 0.45)], 10, light(IRON_L, 0.4), gloss=0.7)]
    for k in range(6):
        a = math.tau * k / 6
        d = np.array([math.cos(a), 0, math.sin(a)])
        p.append(leaf(d * 0.45 + Y * 0.3, d + Y * 0.9, 0.8, 0.34, light(IRON_L, 0.5)))
    put("Frost", join(p), root, reach=0.2, strength=0.35)
    g = [_shard((0, 0.3, 0), Y, 1.5, 0.34, ICE_L)]
    for k in range(5):
        a = math.tau * k / 5 + 0.3
        g.append(_shard((math.cos(a) * 0.2, 0.3, math.sin(a) * 0.2), (math.cos(a) * 0.55, 1, math.sin(a) * 0.55), 0.95, 0.2, ICE))
    put("FrostGlow", join(g), root)
    # Trueno: bobina con aros y bola.
    p = [lathe([(0.5, 0), (0.42, 0.15), (0.2, 0.3), (0.16, 1.35), (0.26, 1.45)], 10, np.array([GOLD, WOOD_D, WOOD_D, GOLD]), angle=25, gloss=0.5)]
    for k in range(4):
        p.append(hoop(0.46 - k * 0.06, 0.055, GOLD if k % 2 else HONEY, (0, 0.4 + k * 0.26, 0), None, 20, 6, GOLD_GLOSS))
    for s in (-1, 1):
        p.append(pipe([(s * 0.25, 0.3, 0), (s * 0.75, 0.8, 0), (s * 0.62, 1.7, 0), (s * 0.4, 1.95, 0)], [0.07, 0.07, 0.05, 0.02], GOLD, 10, 6, GOLD_GLOSS))
    put("Storm", join(p), root, reach=0.2, strength=0.35)
    put("StormGlow", soft(ball((0, 1.75, 0), 0.32, 8, 12).paint(BOLT_L)), root)
    # Roca: cuchara de catapulta sobre un marco. Lanza hacia -Z.
    p = []
    for s in (-1, 1):
        p.append(beam((s * 0.5, 0, 0.6), (s * 0.5, 0, -0.6), 0.16, 0.18, WOOD_D, 0.02))
        p.append(beam((s * 0.5, 0.05, 0.4), (s * 0.5, 1.0, -0.1), 0.14, 0.16, WOOD, 0.02))
        p.append(beam((s * 0.5, 0.05, -0.5), (s * 0.5, 1.0, -0.1), 0.14, 0.16, WOOD, 0.02))
    p.append(rod((-0.62, 0.95, -0.1), (0.62, 0.95, -0.1), 0.08, IRON_L, 8, gloss=IRON_GLOSS))
    put("Rock", join(p), root, reach=0.25, strength=0.4)
    p = [beam((0, 0, 0), (0, 0.25, 1.35), 0.13, 0.13, WOOD_L, 0.02), lathe([(0.1, 0), (0.36, 0.12), (0.42, 0.3), (0.32, 0.26), (0.08, 0.12)], 10, WOOD_D, (0, 0.25, 1.4)), facet(ball((0, 0.58, 1.4), 0.32, 5, 7).paint(ROCK))]
    put("RockArm", join(p), root, (0, 0.95, -0.1), reach=0.2, strength=0.35)
    put("Boulder", facet(ball((0, 0, 0), 0.42, 5, 7).paint(ROCK)), root)


def _shard(at, d, h, r, c):
    """Aguja de hielo de seis caras."""
    at, d = np.asarray(at, float), np.asarray(d, float)
    return facet(lathe([(r * 0.7, 0), (r, h * 0.35), (0, h)], 6, c, at, d))


def fortress(root):
    rng = np.random.default_rng(11)
    keep(root, rng)


if __name__ == "__main__":
    main({"fortress": fortress, "engines": engines}, ROOT / "game/defense/models")
