"""El Pilón de Maná y la Jaula de Familiares   (python tools/blender/machines.py)
-> game/pylon/models/pylon.glb y game/familiars/models/nest.glb

Las piezas que se mueven (las marcas y los cristales) van sueltas y con el origen en
su eje. Las medidas son las de `pylon/mana_pylon.gd` y
`familiars/familiar_nest.gd`: si cambian allí, cambiarlas aquí.
"""

import math

import numpy as np
from forge import *  # noqa: F403
from hut import CYAN, GOLD, HONEY, LEAF, PAGE, PINK, STONE, VIOLET, WOOD, WOOD_D, WOOD_L, crystal, leafy
from sanctum import GOLD_L, MARBLE, MARBLE_D, MARBLES, ROOF, ROOF_L, SLATE, SLATE_L, moon, polar, ring

BRONZE = rgb("#b9822f")
WHITE = np.ones(3)


def rivet(at, d, r=0.03, color=GOLD_L):
    return place(lathe([(r, 0), (r * 0.8, r * 0.5), (r * 0.35, r * 0.75)], 7, color, angle=70, gloss=GOLD_GLOSS), at, basis_y(d))


def basis_y(d):
    r = basis(np.asarray(d, float)).T
    if np.linalg.det(r) < 0:
        r[:, 0] *= -1
    return r


# --- Pilón de Maná -----------------------------------------------------------------------------


def pylon_body(root):
    rng = np.random.default_rng(5)
    BASE, HEIGHT, R = 0.85, 5.0, 1.0
    top = BASE + HEIGHT
    p = []
    # Peana: dos escalones de sillares y un zócalo de pizarra con runas de oro.
    p.append(lathe([(1.68, -0.3), (1.68, 0.3), (1.36, 0.32), (1.36, 0.6)], 24, dark(MARBLE_D, 0.45)))
    p += ring(16, 1.2, 1.78, -0.3, 0.35, [MARBLE_D, mix(MARBLE_D, STONE, 0.5), mix(MARBLE_D, MARBLE, 0.4)], rng, 0.045)
    p += ring(12, 0.9, 1.47, 0.3, 0.65, MARBLES, rng, 0.04, 0.13)
    for k in range(8):
        a = math.tau * (k + 0.5) / 8
        d = polar(1, a)
        p.append(star(0.1, 0.04, GOLD, d * 1.475 + Y * 0.49, heading(d), 4 if k % 2 else 5, 0.42))
    p.append(lathe([(1.2, 0.64), (1.26, 0.68), (1.2, 0.72), (1.12, 0.76), (1.16, 0.82), (1.2, 0.86), (1.16, 0.9), (1.0, 0.9)], 32, BRONZE, angle=45, gloss=GOLD_GLOSS))
    for k in range(24):
        d = polar(1, math.tau * k / 24)
        p.append(rivet(d * 1.13 + Y * 0.79, d, 0.024))
    # Cuatro costillas de bronce: nacen en garras y rematan en volutas.
    for i in range(4):
        a = math.tau * (i + 0.5) / 4
        d = polar(1, a)
        t = np.cross(Y, d)
        pts = [d * 1.62 + Y * 0.36, d * 1.55 + Y * 0.56, d * 1.3 + Y * 0.72, d * 1.12 + Y * 0.98, d * 1.09 + Y * 1.6, d * 1.09 + Y * 3.4, d * 1.09 + Y * (top - 0.3),
               d * 1.14 + Y * (top - 0.05), d * 1.3 + Y * (top + 0.16)]
        p.append(pipe(pts, [0.09, 0.1, 0.1, 0.085, 0.07, 0.066, 0.075, 0.09, 0.05], BRONZE, 34, 8, GOLD_GLOSS))
        p.append(soft(ball(d * 1.62 + Y * 0.37, (0.13, 0.1, 0.13), 7, 10).paint(GOLD, GOLD_GLOSS)))
        for y in (1.02, 5.62):
            p.append(hoop(0.09, 0.025, GOLD, d * 1.1 + Y * y, sides=12, sec=6, gloss=GOLD_GLOSS))
        for s in (-1, 1):
            q = d * 1.12 + Y * 0.95
            p.append(pipe([q, q + t * s * 0.16 + Y * 0.16, q + t * s * 0.3 + Y * 0.06 - d * 0.04, q + t * s * 0.26 - Y * 0.04 - d * 0.03], [0.05, 0.042, 0.03, 0.014], GOLD, 12, 6, GOLD_GLOSS))
            q = d * 1.12 + Y * (top - 0.12)
            p.append(pipe([q, q + t * s * 0.16 - Y * 0.14, q + t * s * 0.29 - Y * 0.05 - d * 0.04, q + t * s * 0.25 + Y * 0.04 - d * 0.03], [0.05, 0.042, 0.03, 0.014], GOLD, 12, 6, GOLD_GLOSS))
        # Engaste con cristalito a media costilla.
        p.append(lathe([(0.1, 0), (0.11, 0.03), (0.075, 0.06)], 12, GOLD, d * 1.13 + Y * 3.35, d, gloss=GOLD_GLOSS))
        p.append(place(crystal(0.06, 0.12, CYAN if i % 2 else PINK, 6, rng, tip=0.9), d * 1.16 + Y * 3.35, basis_y(d)))
    # Corona: anillo de bronce con almenas, y cuatro garras que se cierran sobre el cristal.
    p.append(lathe([(1.0, top - 0.02), (1.14, top), (1.2, top + 0.05), (1.14, top + 0.1), (1.2, top + 0.17), (1.26, top + 0.22), (1.2, top + 0.27), (0.9, top + 0.3), (0.5, top + 0.36), (0.42, top + 0.44), (0.3, top + 0.46)],
                   32, np.array([BRONZE] * 6 + [SLATE] * 2 + [GOLD] * 2), angle=45, gloss=GOLD_GLOSS))
    for k in range(16):
        d = polar(1, math.tau * k / 16)
        p.append(extrude([(-0.09, 0), (0.09, 0), (0.09, 0.1), (0, 0.22 if k % 2 else 0.16), (-0.09, 0.1)], 0.05, GOLD, d * 1.17 + Y * (top + 0.24), heading(d), gloss=GOLD_GLOSS))
    for i in range(4):
        d = polar(1, math.tau * (i + 0.5) / 4)
        b = d * 1.02 + Y * (top + 0.24)
        p.append(pipe([b, b + d * 0.12 + Y * 0.3, b + d * 0.1 + Y * 0.72, b - d * 0.16 + Y * 1.06, b - d * 0.34 + Y * 1.18], [0.11, 0.1, 0.075, 0.045, 0.012], GOLD, 18, 8, GOLD_GLOSS))
        p.append(hoop(0.115, 0.022, GOLD_L, b + d * 0.1 + Y * 0.2, d * 0.3 + Y, 12, 6, GOLD_GLOSS))
        p.append(place(crystal(0.07, 0.16, VIOLET * 1.3, 6, rng), b + Y * 0.02 + d * 0.13, basis_y(d + Y * 0.2)))
    put("PylonBody", join(p), root, reach=0.5, strength=0.5, ground=0.0)
    # Una marca tallada (se repite a cinco alturas): banda con remaches.
    p = [lathe([(1.0, -0.045), (1.09, -0.05), (1.12, -0.025), (1.1, 0.0), (1.12, 0.025), (1.09, 0.05), (1.0, 0.045)], 36, BRONZE, angle=50, gloss=GOLD_GLOSS)]
    for k in range(4):
        d = polar(1, math.tau * k / 4)
        p.append(lathe([(0.075, 0), (0.08, 0.02), (0.05, 0.05)], 6, GOLD_L, d * 1.09, d, gloss=GOLD_GLOSS))
    put("PylonMark", join(p), root)
    put("PylonCrown", lathe([(0, -0.9), (0.26, -0.42), (0.34, -0.2), (0.34, 0.1), (0.24, 0.42), (0, 0.65)], 6, WHITE, angle=1), root)


# --- Jaula de Familiares -----------------------------------------------------------------------


def nest_base(root):
    rng = np.random.default_rng(61)
    BASE_R = 1.5
    p = [lathe([(1.6, -0.3), (1.6, 0.13), (1.35, 0.14), (1.35, 0.28)], 24, dark(MARBLE_D, 0.45))]
    p += ring(15, 1.15, 1.7, -0.3, 0.18, [MARBLE_D, STONE, mix(MARBLE, MARBLE_D, 0.4)], rng, 0.045)
    p += ring(13, 0.72, 1.42, 0.12, 0.32, MARBLES, rng, 0.03, 0.2)
    p += ring(8, 0.2, 0.72, 0.12, 0.315, [SLATE_L, light(SLATE_L, 0.12)], rng, 0.015)
    # Paja y ramitas esparcidas.
    for k in range(46):
        a, r = rng.uniform(0, math.tau), 1.2 * math.sqrt(rng.random())
        c = polar(r, a, 0.335 + rng.uniform(0, 0.02))
        e = rot(y=rng.uniform(0, 180), z=rng.uniform(-8, 8)) @ np.array([rng.uniform(0.07, 0.16), 0, 0])
        p.append(rod(c - e, c + e, 0.009, vary(rng, rgb("#d8b25c"), 0.15), 4))
    # Tronco vivo con raíces, y arriba el nido trenzado.
    trunk = [(0, 0.2, 0), (0.05, 0.9, 0.02), (-0.04, 1.6, -0.03), (0.03, 2.2, 0.02), (0, 2.78, 0)]
    p.append(pipe(trunk, [0.19, 0.14, 0.13, 0.12, 0.16], WOOD, 26, 11))
    for k in range(6):
        a = math.tau * k / 6 + 0.3
        p.append(pipe([polar(0.08, a, 0.62), polar(0.2, a, 0.4), polar(0.4, a + 0.15, 0.31), polar(0.56, a + 0.3, 0.27)], [0.07, 0.065, 0.045, 0.02], WOOD_D, 10, 6))
    vine = [polar(0.17 - 0.02 * t, t * 9.0, 0.35 + 2.3 * t) + np.array([0.04 * math.sin(t * 7), 0, 0]) for t in np.linspace(0, 1, 16)]
    p.append(pipe(vine, 0.018, LEAF, 40, 5))
    for q in vine[1::2]:
        p += leafy(rng, q, (0.07, 0.08, 0.07), 4, 0.13, 0.3)
    p.append(lathe([(0.16, 2.72), (0.34, 2.82), (0.4, 2.92), (0.34, 2.93), (0.24, 2.87)], 14, WOOD_D))
    for k in range(9):
        t = k / 8
        p.append(hoop(0.3 + 0.13 * math.sin(t * 2.0), 0.028, vary(rng, rgb("#a8774a"), 0.16), (rng.uniform(-0.02, 0.02), 2.78 + 0.02 * k, rng.uniform(-0.02, 0.02)), (rng.uniform(-0.1, 0.1), 1, rng.uniform(-0.1, 0.1)), 18, 4))
    for k in range(40):
        a = rng.uniform(0, math.tau)
        c = polar(0.42, a, rng.uniform(2.82, 2.98))
        d = np.cross(Y, polar(1, a)) + rng.normal(0, 0.28, 3)
        d = d / np.linalg.norm(d) * rng.uniform(0.1, 0.18)
        p.append(rod(c - d, c + d, 0.011, vary(rng, [WOOD_L, WOOD_D, rgb("#d8b25c")][k % 3], 0.1), 4, 0.006))
    egg = soft(ball((0, 3.0, 0), (0.13, 0.17, 0.13), 9, 12).paint(light(VIOLET, 0.45), 0.8))
    p.append(egg)
    for k in range(5):
        a = k * 1.35
        d = np.array([math.cos(a) * 0.8, 0.5 - 0.1 * k, math.sin(a) * 0.8])
        d /= np.linalg.norm(d)
        p.append(star(0.03, 0.012, HONEY, Y * 3.0 + d * np.array([0.13, 0.17, 0.13]), heading(d)))
    # Seis perchas en espiral: ramas con horquilla, tope de oro y un cascabel.
    for i in range(6):
        a = math.tau * i / 6 + 0.4
        h = 1.05 + 0.3 * i
        d = polar(1, a)
        t = np.cross(Y, d)
        ln = BASE_R - 0.35
        p.append(pipe([d * 0.05 + Y * (h - 0.1), d * 0.35 + Y * (h - 0.02), d * 0.7 + Y * h, d * (ln + 0.02) + Y * h], [0.07, 0.05, 0.044, 0.044], vary(rng, WOOD, 0.06), 12, 7))
        p.append(pipe([d * 0.4 + Y * (h - 0.02), d * 0.56 + t * 0.13 + Y * (h + 0.05), d * 0.62 + t * 0.24 + Y * (h + 0.13)], [0.03, 0.022, 0.008], WOOD, 7, 5))
        p += leafy(rng, d * 0.62 + t * 0.24 + Y * (h + 0.13), (0.04, 0.04, 0.04), 4, 0.11)
        p.append(lathe([(0.05, 0), (0.07, 0.025), (0.07, 0.07), (0.04, 0.1)], 10, GOLD, d * (ln - 0.04) + Y * h, d, gloss=GOLD_GLOSS))
        q = d * (ln - 0.1) + Y * (h - 0.05)
        p.append(rod(q, q - Y * 0.1, 0.005, PAGE, 4))
        p.append(soft(ball(q - Y * 0.13, 0.034, 6, 8).paint(GOLD_L, GOLD_GLOSS)))
    # Comedero con cristalitos.
    c = polar(0.75, 2.6, 0.3)
    p.append(lathe([(0.13, 0), (0.18, 0.03), (0.2, 0.09), (0.18, 0.1), (0.15, 0.05)], 14, rgb("#b5674a"), c))
    for k in range(9):
        q = c + polar(0.09 * math.sqrt(k / 9) * 1.5, k * 2.4, 0.06)
        p.append(place(crystal(0.03, rng.uniform(0.08, 0.13), [CYAN, PINK, VIOLET * 1.4][k % 3], 5, rng), q, rot(x=rng.uniform(-40, 40), z=rng.uniform(-40, 40))))
    put("NestBase", join(p), root, reach=0.4, strength=0.55, ground=0.0)


def nest_dome(root):
    rng = np.random.default_rng(62)
    BASE_R, TOP = 1.5, 3.6
    h0, r0 = 0.32, BASE_R - 0.08

    def bar(a, f):
        return polar(r0 * math.cos(f * math.pi / 2) + 0.32 * f, a, h0 + (TOP - 0.25 - h0) * math.sin(f * math.pi / 2))

    p = []
    for i in range(10):
        a = math.tau * i / 10
        p.append(pipe([bar(a, f) for f in np.linspace(0, 1, 8)], [0.045] + [0.034] * 6 + [0.04], GOLD, 18, 6, GOLD_GLOSS))
        q = polar(r0, a, h0)
        p.append(lathe([(0.075, -0.02), (0.08, 0.03), (0.05, 0.06), (0.06, 0.1), (0.035, 0.13)], 9, GOLD_L, q, gloss=GOLD_GLOSS))
        # Volutas entre barrote y barrote, a media altura.
        for s in (-1, 1):
            f = 0.31
            m = [bar(a + s * 0.02, f), bar(a + s * 0.15, f + 0.05), bar(a + s * 0.24, f + 0.0), bar(a + s * 0.19, f - 0.04), bar(a + s * 0.13, f - 0.005)]
            p.append(pipe(m, [0.02, 0.02, 0.017, 0.013, 0.008], GOLD_L, 12, 5, GOLD_GLOSS))
    for f, th in ((0.0, 0.035), (0.4, 0.028), (0.72, 0.024)):
        q = bar(0, f)
        p.append(hoop(q[0], th, GOLD, Y * q[1], sides=40, gloss=GOLD_GLOSS))
    # Tejadito de escamas con alero de madera y colgantes de luna y estrella.
    y0 = TOP - 0.3
    p.append(lathe([(0.3, y0 - 0.02), (0.44, y0), (0.46, y0 + 0.08), (0.62, y0 + 0.1), (0.66, y0 + 0.13), (0.5, y0 + 0.28), (0.3, y0 + 0.5), (0.05, y0 + 0.78)], 20,
                   np.array([WOOD_D, WOOD, WOOD_D, WOOD_D, dark(ROOF, 0.3), dark(ROOF, 0.3), dark(ROOF, 0.3)])))

    def rad(y):
        return float(np.interp(y, [y0 + 0.08, y0 + 0.28, y0 + 0.52, y0 + 0.82], [0.7, 0.49, 0.25, 0.06]))

    p.append(scale_roof(rad, y0 + 0.08, y0 + 0.82, 6, 0.17, [ROOF, light(ROOF, 0.08), mix(ROOF, ROOF_L, 0.5)], rng, 0.03, overlap=1.4))
    p.append(lathe([(0.09, y0 + 0.78), (0.1, y0 + 0.82), (0.04, y0 + 0.86), (0.07, y0 + 0.9)], 10, GOLD, gloss=GOLD_GLOSS))
    for k in range(5):
        a = math.tau * k / 5 + 0.3
        q = polar(0.63, a, y0 + 0.08)
        ln = 0.14 + 0.07 * (k % 2)
        p.append(rod(q, q - Y * ln, 0.006, GOLD, 4, gloss=0.6))
        r = heading(polar(1, a))
        p.append(star(0.06, 0.02, GOLD_L, q - Y * (ln + 0.05), r) if k % 2 else moon(0.055, 0.018, GOLD_L, q - Y * (ln + 0.05), r))
    put("NestDome", join(p), root, reach=0.2, strength=0.4)
    put("NestGem", lathe([(0, -0.14), (0.12, 0.0), (0.12, 0.14), (0, 0.32)], 6, WHITE, angle=1), root)


def pylon(root):
    pylon_body(root)


def nest(root):
    nest_base(root)
    nest_dome(root)


if __name__ == "__main__":
    main({"pylon": pylon}, ROOT / "game/pylon/models")
    main({"nest": nest}, ROOT / "game/familiars/models")
