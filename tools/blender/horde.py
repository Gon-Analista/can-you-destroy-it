"""La horda del modo de defensa, modelada en Blender -> game/defense/models/horde/<especie>.glb

    python tools/blender/horde.py [especie ...] [--preview CARPETA] [--blend CARPETA] [--portraits]

`--portraits` saca además las caras del marcador -> game/defense/icons/<especie>.png y _small.png

Siete papeles que se distinguen por la silueta y tres jefes. Colores, tamaño y ojos salen de
`game/data/defense/critters/<especie>.tres`. Además de las piezas de los bichos del valle (ver
critters.py) pueden traer: Armor (se cae al romperla), Glow (brasas y veneno: brilla sola), WingR/L
y ArmR/L, que giran por su origen. Los usa `defense/foe.gd`.
"""

import argparse
import math
from pathlib import Path

import numpy as np

import critters as C
from critters import Model, cluster, crystal, fang, foot_leg, spot, tooth
from forge import box, extrude, hoop, lathe, pipe, place, rot
from kit import (
    ROOT, Geo, ball, basis, bvh, chisel, dark, facet, join, light, mix, on_skin, preview, rgb, sculpt, spline, sstep, tube,
)

DATA = ROOT / "game/data/defense/critters"
OUT = ROOT / "game/defense/models/horde"
ICONS = ROOT / "game/defense/icons"

IRON, IRON_L, IRON_D = rgb("#6d7690"), rgb("#aab6cc"), rgb("#3d4258")
GOLD, GOLD_L = rgb("#e2a02e"), rgb("#ffd86a")
WOOD, WOOD_L, WOOD_D = rgb("#7d4f2e"), rgb("#b07a45"), rgb("#4c2f22")
LEATHER, LEATHER_L = rgb("#5b3626"), rgb("#8a5636")
HORN, HORN_D = rgb("#f0dfb6"), rgb("#9a7650")
STONE, STONE_L, STONE_D = rgb("#8f8a9c"), rgb("#bdb8c4"), rgb("#5a5668")
EMBER, EMBER_L = rgb("#ff7a1f"), rgb("#ffe27a")
ACID, ACID_L = rgb("#a8e01f"), rgb("#f2ff8a")
RUBY, SAPPHIRE = rgb("#e0304a"), rgb("#3f8fe8")
Y3 = np.array([0.0, 1.0, 0.0])


# --- Piezas ----------------------------------------------------------------------------------


def horn(pts, radii, rings=6, n=18, sides=9, base=HORN_D, tip=HORN, bump=0.12) -> Geo:
    """Cuerno con anillos marcados, oscuro en la raíz y claro en la punta."""
    t = tube(pts, radii, n, sides)
    wave = 0.5 + 0.5 * np.cos(t.along * math.tau * rings)
    ctr = spline(np.array(pts, float), n)
    idx = np.clip((t.along * (n - 1)).round().astype(int), 0, n - 1)
    t.v = ctr[idx] + (t.v - ctr[idx]) * (1 + bump * wave * (1 - t.along))[:, None]
    c = mix(mix(base, tip, sstep(0.0, 0.8, t.along)), dark(base, 0.35), 0.5 * (1 - wave) * (1 - t.along * 0.7))
    return facet(t.paint(c, 0.25))


def tusk(at, w, ln, lean=(0, 0, -0.02), color=C.TOOTH) -> Geo:
    """Colmillo que sube desde el labio de abajo."""
    at, lean = np.asarray(at, float), np.asarray(lean, float)
    t = tube([at - (0, ln * 0.2, 0), at + Y3 * ln * 0.45 + lean, at + Y3 * ln + lean * 0.4],
             [w, w * 0.85, w * 0.12], 7, 8)
    return t.paint(mix(dark(color, 0.25), color, sstep(0, 0.5, t.along)), 0.9)


def ear(at, tip, w, skin, inner, sway=0.5, flat=0.3) -> list:
    """Oreja en punta con su hueco por delante."""
    at, tip = np.asarray(at, float), np.asarray(tip, float)
    mid = at * 0.45 + tip * 0.55 + (0, 0.035, 0)
    hint = np.array([0.0, 0.0, 1.0])
    out = tube([at, mid, tip], [w * 0.75, w, w * 0.08], 9, 9, flat, hint=hint)
    out = facet(out.paint(mix(skin, dark(skin, 0.18), out.along), 0.0, out.along * sway))
    f = np.array([0, 0, -w * flat * 0.75])
    inn = tube([at * 0.85 + mid * 0.15 + f, mid + f, mid * 0.25 + tip * 0.75 + f * 0.6],
               [w * 0.35, w * 0.62, w * 0.06], 7, 7, flat * 0.7, hint=hint)
    return [out, facet(inn.paint(inner, 0.0, inn.along * sway))]


def rock(at, r, color, rng, squash=(1, 1, 1)) -> Geo:
    """Pedrusco de caras vivas."""
    b = ball((0, 0, 0), 1.0, 5, 7)
    b.v = b.v * rng.uniform(0.82, 1.14, (len(b.v), 1)) * np.asarray(squash) * r
    g = facet(place(b, at, rot(*rng.uniform(-40, 40, 3))))
    up = 0.5 + 0.5 * (g.n @ np.array([-0.3, 0.9, -0.3]))
    return g.paint(mix(dark(color, 0.3), light(color, 0.28), up), 0.05)


def rivets(points, r=0.018, color=GOLD) -> list:
    return [ball(p, r, 4, 7).paint(color, 0.8) for p in points]


def strap(y, rx, rz, w, color, buckle=True) -> list:
    """Cinturón que rodea la barriga, con su hebilla."""
    g = hoop(1.0, 0.045, color, sides=26, sec=6, height=w)
    g.v = g.v * np.array([rx, 1.0, rz]) + (0, y, 0)
    out = [g]
    if buckle:
        out.append(box((0, y, -rz - 0.035), (0.15, w * 2.6, 0.035), GOLD, 0.012, gloss=0.8))
        out.append(box((0, y, -rz - 0.055), (0.08, w * 1.4, 0.02), LEATHER, 0.005))
    return out


def bat_wing(s, membrane, bone, claw=C.TOOTH, fingers=3, curve=0.16) -> Geo:
    """Ala de murciélago hacia +X, de envergadura `s`: dedos, membrana festoneada y garra. El origen es
    el hombro."""
    wrist = np.array([0.36, 0.42])
    tips = [np.array(p) for p in ((1.0, 0.3), (0.86, -0.12), (0.56, -0.36), (0.3, -0.42))[: fingers + 1]]
    edge = [np.zeros(2), wrist * 0.55 + (0.03, -0.05), wrist]
    for a, b in zip(tips[:-1], tips[1:]):
        edge.append(a)
        mid = (a + b) / 2
        for k in (0.25, 0.5, 0.75):
            q = a + (b - a) * k
            edge.append(q + (wrist * 0.6 - mid) * 0.34 * math.sin(math.pi * k))
    edge += [tips[-1], np.array([0.1, -0.24]), np.array([0.0, -0.14])]
    # La membrana, en abanico desde la muñeca: por capas, para que se curve y se degrade.
    ring = np.array(edge)
    lay, n = 5, len(ring)
    v, f = [], []
    for side in (1, -1):
        off = len(v)
        for i in range(lay + 1):
            for p in ring:
                q = wrist * 0.6 + (p - wrist * 0.6) * (i / lay)
                v.append([q[0], q[1], side * 0.008])
        for i in range(lay):
            for j in range(n):
                a, b = off + i * n + j, off + i * n + (j + 1) % n
                c_, d_ = b + n, a + n
                f.append((a, b, c_, d_) if side > 0 else (d_, c_, b, a))
    g = Geo(v, f)
    out = np.clip(np.linalg.norm(g.v[:, :2] - wrist * 0.6, axis=1), 0, 1)
    g.paint(mix(light(membrane, 0.22), dark(membrane, 0.18), sstep(0.05, 0.6, out)), 0.1)
    parts = [facet(g)]

    def spar(a, b, r0, r1, sag=0.04):
        m = (np.array(a) + b) / 2 + (0.02, sag)
        t = tube([(*a, 0), (*m, 0), (*b, 0)], [r0, (r0 + r1) / 2, r1], 8, 7)
        return facet(t.paint(mix(bone, light(bone, 0.3), t.along), 0.1))

    parts.append(spar((0, 0), wrist, 0.055, 0.042, 0.02))
    parts += [spar(wrist, t, 0.036, 0.008) for t in tips]
    c = tube([(*wrist, 0), (wrist[0] - 0.02, wrist[1] + 0.09, -0.02), (wrist[0] + 0.05, wrist[1] + 0.15, -0.03)],
             [0.034, 0.026, 0.004], 6, 7)
    parts.append(c.paint(claw, 0.7))
    g = join(parts)
    g.v = g.v * s
    g.v[:, 2] += curve * s * (g.v[:, 0] / s) ** 2
    return g


def arm_geo(pts, radii, skin, tip, claws=None, voxel=0.02, tris=420, fist=None, planes=34) -> Geo:
    """Brazo esculpido que cuelga del hombro (el origen)."""
    parts = [tube(pts, radii, 12, 10)]
    if fist is not None:
        c, r = np.asarray(fist[0], float), fist[1]
        parts.append(ball(c, (r, r * 0.92, r), 9, 12))
        for q in (-1, 0, 1):
            parts.append(ball(c + (q * r * 0.52, -r * 0.42, -r * 0.62), (r * 0.36, r * 0.42, r * 0.4), 6, 8))
        parts.append(ball(c + (-np.sign(pts[-1][0] or 1) * r * 0.85, r * 0.1, -r * 0.35), r * 0.36, 6, 8))
    g = sculpt(parts, voxel, tris, 3)
    k = np.linalg.norm(g.v, axis=1) / max(np.linalg.norm(g.v, axis=1).max(), 1e-6)
    g = chisel(g.paint(mix(skin, tip, sstep(0.45, 0.95, k)), 0.0), planes, 0.75, 0.2)
    extra = []
    for p, d, r, ln in claws or []:
        p, d = np.asarray(p, float), np.asarray(d, float)
        t = tube([p, p + d * ln * 0.5 + (0, 0.01, 0), p + d * ln], [r, r * 0.75, r * 0.12], 5, 7)
        extra.append(t.paint(mix(HORN_D, HORN, t.along), 0.6))
    return join([g] + extra)


def two(g: Geo, at) -> dict:
    """La pieza derecha y su reflejo."""
    at = np.asarray(at, float)
    return g, at, g.mirrored(), at * (-1, 1, 1)


def skin_grade(g, d, y0, y1, belly=None):
    """Oscuro abajo, claro arriba y la barriga de su color: `belly` = (y, rx, ry)."""
    y = g.v[:, 1]
    c = mix(dark(d["body_color"], 0.28), d["body_color"], sstep(y0, y0 + (y1 - y0) * 0.45, y))
    c = mix(c, light(d["body_color"], 0.25), sstep(y0 + (y1 - y0) * 0.6, y1, y))
    if belly:
        by, rx, ry = belly
        k = 1 - sstep(0.7, 1.0, np.hypot(g.v[:, 0] / rx, (y - by) / ry))
        c = mix(c, d["belly_color"], k * sstep(0.06, 0.16, -g.v[:, 2]))
    return c


# --- Los siete papeles -----------------------------------------------------------------------


def grumo(d, eye):
    """Trasgo: cabezón de orejas en punta, narizota, colmillos de abajo, cinto y garrote."""
    m = Model()
    parts = [
        ball((0, 0.66, -0.01), (0.33, 0.27, 0.29), 14, 20),
        ball((0, 0.57, -0.1), (0.27, 0.16, 0.24), 10, 16),
        ball((0, 0.36, 0.01), (0.25, 0.23, 0.22), 12, 18),
        tube([(-0.23, 0.79, -0.19), (0, 0.835, -0.265), (0.23, 0.79, -0.19)], [0.04, 0.055, 0.04], 10, 9),
        tube([(0.2, 0.44, 0), (0.33, 0.37, -0.02), (0.36, 0.27, -0.09), (0.32, 0.24, -0.16)],
             [0.075, 0.06, 0.052, 0.06], 9, 9),
    ]
    g = sculpt(parts, 0.021, 1900, 5)
    g.paint(skin_grade(g, d, 0.15, 0.95, (0.33, 0.18, 0.17)), 0.0)
    g = m.skin = chisel(g, 92, 0.75, 0.2)
    tree = bvh(g)
    rng = np.random.default_rng(5)
    for s in (-1, 1):
        m.extras += ear((0.27 * s, 0.7, 0.02), (0.66 * s, 0.88, 0.1), 0.105, d["body_color"], light(d["cheek_color"], 0.1))
    # Aro en una oreja y narizota por encima de la boca.
    m.extras.append(hoop(0.05, 0.013, GOLD_L, (0.5, 0.71, 0.05), (0.3, 0, 1), 12, 5, 0.8))
    p, _ = on_skin(tree, 0, 0.625)
    nose = ball(p + (0, 0, -0.03), (0.075, 0.062, 0.085), 8, 12)
    m.extras.append(chisel(nose.paint(mix(light(d["body_color"], 0.15), d["cheek_color"], 0.3), 0.2), 18, 0.6, 0.2))
    # Cresta de pelos tiesos.
    for k in range(9):
        t_ = k / 8
        a = np.array([0.02 * math.sin(k * 2.4), 0.9 - 0.16 * t_**1.6, -0.12 + 0.36 * t_])
        o = np.array([0.35 * math.sin(k * 2.1), 1.0 - 0.5 * t_, -0.15 + 0.9 * t_])
        ln = 0.2 - 0.06 * t_
        q = tube([a - o * 0.03, a + o * ln * 0.6, a + o * ln + (0, 0, 0.05)], [0.04, 0.038, 0.004], 5, 5, 0.5)
        m.extras.append(facet(q.paint(mix(d["accent_color"], light(d["accent_color"], 0.45), q.along), 0.0, q.along * 0.5)))
    for k in range(9):
        a = rng.uniform(1.2, math.tau - 1.2)
        m.extras.append(spot(tree, (0, 0.62, 0), (math.sin(a), rng.uniform(-0.2, 0.8), -math.cos(a)),
                             rng.uniform(0.018, 0.04), dark(d["body_color"], 0.3), 0.3, 0.0))
    m.extras += strap(0.285, 0.235, 0.215, 0.032, LEATHER_L)
    # Taparrabos de tiras y hombrera de cuero.
    for k in range(11):
        a = math.tau * k / 11
        o = np.array([math.sin(a), 0, -math.cos(a)])
        w = 0.07
        r_ = rot(y=-math.degrees(a))
        ln = 0.11 + 0.03 * (k % 2)
        m.extras.append(extrude([(-w, 0), (w, 0), (w * 0.7, -ln), (0, -ln * 1.25), (-w * 0.7, -ln)], 0.018,
                                LEATHER if k % 2 else LEATHER_L, o * (0.235, 0, 0.215) + (0, 0.27, 0), r_))
    pad = lathe([(0.13, -0.05), (0.13, 0.0), (0.09, 0.06), (0.0, 0.085)], 9, LEATHER, (0.23, 0.45, 0.0), (0.85, 0.7, 0))
    m.extras.append(pad)
    m.extras += rivets([(0.3, 0.52, -0.05), (0.33, 0.49, 0.03)])
    m.eyes = [((-0.125, 0.725, -0.235), 1.0), ((0.13, 0.715, -0.24), 0.86)]
    m.mouth = {"y": 0.52, "w": 0.17, "h": 0.06, "curl": 0.35}
    for x, w, ln in ((-0.105, 0.026, 0.095), (0.085, 0.022, 0.065)):
        q, _ = on_skin(tree, x, 0.475)
        m.teeth.append(tusk(q + (0, 0.005, -0.012), w, ln))
    m.cheeks = (0.225, 0.56, 0.05)
    m.lid = dark(d["body_color"], 0.15)
    m.leg = foot_leg(0.2, 0.052, 0.075, 0.17, d["body_color"], dark(d["body_color"], 0.12), HORN, claws=True)
    m.hips = [(-0.115, 0.2, 0.0), (0.115, 0.2, 0.0)]
    # El brazo del garrote.
    arm = arm_geo([(0, 0.0, 0), (-0.12, -0.05, -0.03), (-0.16, -0.02, -0.14), (-0.15, 0.02, -0.21)],
                  [0.075, 0.06, 0.055, 0.05], d["body_color"], light(d["body_color"], 0.12),
                  fist=((-0.15, 0.03, -0.23), 0.072))
    club = lathe([(0.026, -0.1), (0.032, 0.06), (0.05, 0.2), (0.095, 0.34), (0.105, 0.44), (0.07, 0.52), (0, 0.54)],
                 9, [WOOD_D, WOOD, WOOD, WOOD_L, WOOD, WOOD_D][:6])
    bits = [club, hoop(0.088, 0.018, IRON, (0, 0.3, 0), None, 12, 5, 0.7)]
    for k in range(6):
        a = k * 2.4
        o = np.array([math.cos(a), 0.15, math.sin(a)])
        p = np.array([0, 0.37 + 0.022 * k, 0]) + o * 0.09
        t = tube([p, p + o * 0.035, p + o * 0.08], [0.022, 0.016, 0.002], 4, 6)
        bits.append(t.paint(IRON_L, 0.7))
    arm = join([arm, place(join(bits), (-0.15, 0.03, -0.235), rot(x=-28, z=14))])
    m.pieces["ArmL"] = (arm, (-0.21, 0.45, -0.01))
    m.hit = ((0, 0.5, 0), 0.45)
    return m


def carcoma(d, eye):
    """Carcoma roepuertas: escarabajo rechoncho de élitros con lunares y tenazas enormes."""
    m = Model()
    parts = [
        ball((0, 0.4, 0.2), (0.35, 0.29, 0.42), 14, 20),
        ball((0, 0.36, -0.12), (0.29, 0.25, 0.22), 10, 16),
        ball((0, 0.38, -0.36), (0.26, 0.235, 0.21), 12, 18),
    ]
    g = sculpt(parts, 0.022, 1500, 4)
    y = g.v[:, 1]
    c = mix(d["belly_color"], dark(d["accent_color"], 0.1), sstep(0.2, 0.36, y))
    head = sstep(-0.2, -0.26, g.v[:, 2])
    c = mix(c, mix(d["body_color"], light(d["body_color"], 0.35), sstep(0.35, 0.6, y)), head * sstep(0.15, 0.24, y))
    g.paint(c, 0.3)
    g = m.skin = chisel(g, 74, 0.7, 0.2)
    tree = bvh(g)
    # Élitros: dos cáscaras brillantes que se abren un poco por detrás.
    for s in (-1, 1):
        e = ball((0, 0, 0), (0.24, 0.31, 0.46), 12, 16)
        keep = [f for f in e.f if np.mean([e.v[i][1] for i in f]) > -0.03 and np.mean([e.v[i][0] for i in f]) * s > -0.05]
        used = sorted({i for f in keep for i in f})
        ix = {o: n for n, o in enumerate(used)}
        e = Geo(e.v[used], [tuple(ix[i] for i in f) for f in keep])
        yy = e.v[:, 1]
        rim = 1 - sstep(0.0, 0.07, yy)
        e.v += np.array([0.115 * s, 0.42, 0.2]) + np.column_stack([sstep(0, 0.5, e.v[:, 2]) * 0.07 * s, 0 * yy, 0 * yy])
        e.paint(mix(mix(dark(d["body_color"], 0.12), light(d["body_color"], 0.3), sstep(0.05, 0.3, yy)),
                    dark(d["accent_color"], 0.15), rim * 0.8), 0.7)
        shell = chisel(e, 26, 0.7, 0.2)
        m.extras.append(shell)
        st = bvh(shell)
        for zz, xx, r in ((0.02, 0.24, 0.07), (0.27, 0.22, 0.085), (0.48, 0.2, 0.055), (0.14, 0.08, 0.04)):
            b = spot(st, (xx * s, 0.4, zz), (0.55 * s, 1.0, 0.0), r, dark(d["accent_color"], 0.05), 0.22, 0.6)
            m.extras.append(b)
    # Collar dentado entre la cabeza y el caparazón.
    for k in range(9):
        a = math.radians(-88 + 22 * k)
        o = np.array([math.sin(a), math.cos(a), 0])
        p = np.array([0, 0.37, -0.16]) + o * (0.27, 0.25, 0)
        t = tube([p, p + o * 0.05 + (0, 0, -0.02), p + o * 0.09 + (0, 0, -0.07)], [0.05, 0.036, 0.006], 5, 6)
        m.extras.append(facet(t.paint(mix(d["accent_color"], light(d["belly_color"], 0.1), t.along), 0.4)))
    # Tenazas con dientes: con esto se come las puertas.
    for s in (-1, 1):
        pts = [(0.13 * s, 0.28, -0.5), (0.27 * s, 0.25, -0.64), (0.25 * s, 0.24, -0.82), (0.06 * s, 0.25, -0.93)]
        m.extras.append(horn(pts, [0.07, 0.068, 0.05, 0.006], 0, 14, 9, dark(d["accent_color"], 0.1), HORN, 0.0))
        ctr = spline(np.array(pts), 12)
        for q in (6, 8, 10):
            p = ctr[q]
            o = np.array([-s, 0, 0.35])
            t = tube([p, p + o * 0.04, p + o * 0.075], [0.026, 0.018, 0.003], 4, 6)
            m.extras.append(t.paint(HORN, 0.7))
        a = tube([(0.1 * s, 0.57, -0.42), (0.15 * s, 0.76, -0.5), (0.26 * s, 0.84, -0.62)], [0.02, 0.014, 0.012], 8, 6)
        m.extras.append(a.paint(d["accent_color"], 0.3, a.along * 0.8))
        m.extras.append(ball((0.265 * s, 0.845, -0.625), 0.034, 6, 8).paint(light(d["body_color"], 0.3), 0.6, 0.8))
    m.eyes = [((-0.125, 0.5, -0.5), 1.0), ((0.125, 0.5, -0.5), 1.0)]
    m.mouth = {"y": 0.335, "w": 0.095, "h": 0.05, "curl": 0.45}
    p, _ = on_skin(tree, 0, 0.33)
    m.teeth += [tooth(p + (0.026 * s, -0.018, -0.012), 0.022, 0.05, 0.014) for s in (-1, 1)]
    m.cheeks = (0.17, 0.37, 0.04)
    m.lid = d["accent_color"]
    a = d["accent_color"]
    m.leg = foot_leg(0.22, 0.04, 0.05, 0.12, dark(a, 0.05), a, HORN, claws=True)
    m.hips = [(-0.24, 0.22, -0.12), (0.24, 0.22, -0.12), (-0.26, 0.22, 0.28), (0.26, 0.22, 0.28)]
    m.hit = ((0, 0.4, 0), 0.45)
    return m


def sapo(d, eye):
    """Sapo escupidor: bocaza, papada hinchada y chimeneas de veneno en el lomo."""
    m = Model()
    parts = [
        ball((0, 0.33, 0.12), (0.43, 0.31, 0.42), 14, 22),
        ball((0, 0.44, -0.16), (0.42, 0.24, 0.31), 12, 22),
        ball((0, 0.23, -0.3), (0.31, 0.2, 0.2), 10, 18),
    ]
    for s in (-1, 1):
        parts += [
            ball((0.21 * s, 0.63, -0.2), (0.145, 0.15, 0.14), 9, 12),
            # Ancas y patas de delante.
            ball((0.4 * s, 0.2, 0.26), (0.16, 0.2, 0.25), 9, 14),
            tube([(0.45 * s, 0.1, 0.3), (0.52 * s, 0.04, 0.12), (0.53 * s, 0.03, -0.02)], [0.09, 0.055, 0.05], 8, 9),
            tube([(0.34 * s, 0.32, -0.14), (0.46 * s, 0.19, -0.2), (0.42 * s, 0.04, -0.3)], [0.09, 0.07, 0.055], 9, 9),
        ]
        for q in (-1, 0, 1):
            parts.append(ball((0.42 * s + 0.055 * q, 0.025, -0.37 + 0.02 * abs(q)), (0.036, 0.028, 0.06), 6, 8))
            parts.append(ball((0.53 * s + 0.055 * q, 0.025, -0.08 + 0.02 * abs(q)), (0.036, 0.028, 0.07), 6, 8))
    g = sculpt(parts, 0.021, 2500, 5, cut_floor=0.0)
    y, z = g.v[:, 1], g.v[:, 2]
    c = skin_grade(g, d, 0.0, 0.75)
    sac = 1 - sstep(0.75, 1.05, np.hypot(g.v[:, 0] / 0.34, (y - 0.2) / 0.2))
    c = mix(c, d["belly_color"], sac * sstep(0.2, 0.34, -z))
    stripe = np.exp(-(((np.abs(g.v[:, 0]) - 0.2) / 0.06) ** 2)) * sstep(0.35, 0.5, y) * sstep(-0.05, 0.1, z)
    c = mix(c, d["accent_color"], stripe * 0.75)
    g.paint(c, 0.25)
    g = m.skin = chisel(g, 116, 0.7, 0.18)
    tree = bvh(g)
    rng = np.random.default_rng(9)
    for k in range(20):
        a = rng.uniform(0.9, math.tau - 0.9)
        m.extras.append(spot(tree, (0, 0.32, 0.1), (math.sin(a), rng.uniform(0.1, 0.8), -math.cos(a)),
                             rng.uniform(0.022, 0.05), mix(d["accent_color"], d["body_color"], 0.3), 0.55, 0.2))
    # Chimeneas del lomo, llenas de veneno que brilla.
    glow = []
    for x, zz, h, r, tilt in ((0.0, 0.12, 0.24, 0.105, 0.0), (-0.21, 0.2, 0.17, 0.085, -0.5), (0.22, 0.26, 0.19, 0.08, 0.5),
                              (0.03, 0.38, 0.14, 0.075, 0.1)):
        from mathutils import Vector

        o = np.array([tilt, 1.0, 0.35 if zz > 0.2 else 0.05])
        o /= np.linalg.norm(o)
        hit, _, _, _ = tree.ray_cast(Vector((x, 1.5, zz)), Vector((0, -1, 0)))
        p = np.array(hit) - o * 0.05
        a = d["accent_color"]
        m.extras.append(lathe([(r * 1.5, 0), (r * 1.12, h * 0.45), (r, h * 0.8), (r * 1.22, h), (r * 0.8, h * 1.02), (r * 0.7, h * 0.75)],
                              10, [d["body_color"], mix(a, d["body_color"], 0.5), light(a, 0.25), a, dark(a, 0.4)], p, o))
        glow.append(ball(p + o * h * 0.92, (r * 0.78, r * 0.45, r * 0.78), 6, 10, axis=o).paint(mix(ACID, ACID_L, 0.35)))
        glow.append(ball(p + o * h * 1.2 + (r * 0.4, 0, 0), r * 0.28, 5, 7).paint(ACID_L))
        # Un chorretón por fuera.
        q = tube([p + o * h + (-r, 0, -r * 0.4), p + o * h * 0.6 + (-r * 1.15, 0, -r * 0.5), p + o * h * 0.35 + (-r * 1.25, 0, -r * 0.5)],
                 [r * 0.2, r * 0.17, r * 0.24], 6, 6)
        glow.append(q.paint(ACID))
    m.pieces["Glow"] = (join(glow), (0, 0, 0))
    m.extras += cluster(tree, (0, 0.3, 0.2), (0.95, 0.4, 0.5), 0.2, rng, 4)
    m.eyes = [((-0.215, 0.67, -0.27), 1.0), ((0.215, 0.67, -0.27), 1.0)]
    m.mouth = {"y": 0.45, "w": 0.3, "h": 0.07, "curl": 0.5}
    for s in (-1, 1):
        q, _ = on_skin(tree, 0.035 * s, 0.52)
        m.extras.append(ball(q, (0.012, 0.016, 0.01), 4, 6).paint(dark(d["accent_color"], 0.5)))
    m.cheeks = (0.33, 0.44, 0.05)
    m.lid = mix(d["body_color"], d["accent_color"], 0.45)
    m.hit = ((0, 0.4, 0), 0.5)
    return m


def spiral(s, at, r0, turns, out, n=26):
    """Puntos de un cuerno de carnero que se enrosca al lado de la cabeza."""
    pts = []
    for k in range(n):
        t = k / (n - 1)
        a = math.radians(70) + turns * math.tau * t
        r = r0 * (1 - 0.66 * t)
        pts.append(np.asarray(at) * (s, 1, 1) + (s * out * t, math.sin(a) * r - r0 * 0.5, -math.cos(a) * r * -1.0))
    return pts


def ariete(d, eye):
    """Carnero ariete: bola de lana, cuernos en espiral y testera de hierro que se le puede partir."""
    m = Model()
    rng = np.random.default_rng(14)
    face_c = d["belly_color"]
    parts = [ball((0, 0.52, 0.14), (0.3, 0.26, 0.36), 12, 18)]
    n = 46
    for k in range(n):
        y = 1 - 2 * (k + 0.5) / n
        q = math.sqrt(1 - y * y)
        a = k * 2.39996
        o = np.array([math.cos(a) * q, y, math.sin(a) * q])
        if y < -0.8:
            continue
        r = rng.uniform(0.085, 0.125)
        parts.append(ball(np.array([0, 0.53, 0.14]) + o * (0.3, 0.26, 0.36), r, 7, 9))
    # Flequillo de lana.
    for x, y, z in ((0, 0.86, -0.24), (-0.1, 0.83, -0.2), (0.1, 0.83, -0.2), (0, 0.8, -0.1)):
        parts.append(ball((x, y, z), 0.1, 8, 10))
    wool = sculpt(parts, 0.022, 2100, 2)
    y = wool.v[:, 1]
    r = np.linalg.norm((wool.v - (0, 0.53, 0.14)) / (0.4, 0.36, 0.46), axis=1)
    wool.paint(mix(dark(d["body_color"], 0.32), light(d["body_color"], 0.35), sstep(0.82, 1.02, r) * 0.6 + sstep(0.3, 0.85, y) * 0.4), 0.0)
    wool = chisel(wool, 170, 0.55, 0.22)
    head = sculpt([ball((0, 0.66, -0.3), (0.2, 0.2, 0.2), 12, 16), ball((0, 0.55, -0.43), (0.165, 0.135, 0.16), 10, 16),
                   tube([(0, 0.6, -0.1), (0, 0.6, -0.3)], [0.17, 0.17], 5, 10)], 0.018, 800, 4)
    k = sstep(-0.42, -0.56, head.v[:, 2])
    head.paint(mix(mix(dark(face_c, 0.25), light(face_c, 0.12), sstep(0.45, 0.8, head.v[:, 1])), light(face_c, 0.32), k * 0.7), 0.0)
    head = chisel(head, 60, 0.7, 0.2)
    m.skin = head
    m.extras.append(wool)
    for s in (-1, 1):
        pts = spiral(s, (0.17, 0.83, -0.25), 0.2, 1.25, 0.2)
        rad = np.linspace(0.085, 0.012, len(pts))
        m.extras.append(horn(pts, rad, 11, 40, 9, dark(d["accent_color"], 0.2), light(d["accent_color"], 0.45), 0.16))
        m.extras += ear((0.17 * s, 0.61, -0.28), (0.36 * s, 0.5, -0.27), 0.055, face_c, light(d["cheek_color"], 0.1), 0.5, 0.4)
        for q in (0.035,):
            p, _ = on_skin(bvh(head), q * s, 0.6)
            m.extras.append(ball(p, (0.013, 0.02, 0.01), 4, 6).paint(dark(face_c, 0.6)))
    # Mantilla de guerra a rayas sobre el lomo.
    m.extras.append(ball((0, 0.6, 0.63), 0.1, 8, 10).paint(light(d["body_color"], 0.4), 0.0, 0.3))
    # Armadura: testera con pincho, collar de placas y silla de hierro.
    a = [lathe([(0.205, -0.02), (0.21, 0.02), (0.18, 0.1), (0.1, 0.17), (0.0, 0.19)], 12, IRON_L, (0, 0.74, -0.32), (0, 0.8, -0.45), gloss=0.6)]
    a.append(hoop(0.205, 0.025, GOLD, (0, 0.745, -0.325), (0, 0.8, -0.45), 16, 6, 0.8))
    a.append(extrude([(-0.05, 0.05), (0.05, 0.05), (0.065, -0.05), (0.03, -0.15), (0, -0.18), (-0.03, -0.15), (-0.065, -0.05)], 0.03,
                     IRON_L, (0, 0.73, -0.525), rot(x=14), gloss=0.6))
    t = tube([(0, 0.84, -0.42), (0, 0.9, -0.56), (0, 0.98, -0.7)], [0.065, 0.045, 0.004], 7, 8)
    a.append(facet(t.paint(mix(IRON, light(IRON_L, 0.4), t.along), 0.8)))
    a.append(hoop(0.062, 0.018, GOLD, (0, 0.855, -0.45), (0, 0.6, -0.75), 12, 5, 0.8))
    for i, zz in enumerate((0.0, 0.17, 0.34)):
        for s in (-1, 0, 1):
            an = math.radians(46 * s)
            o = np.array([math.sin(an), math.cos(an), 0])
            c = np.array([0, 0.5, zz + 0.02]) + o * (0.41, 0.4 - 0.02 * abs(i - 1), 0)
            a.append(box(c, (0.3, 0.045, 0.19), IRON_L if (i + s) % 2 else IRON, 0.02, rot(z=-46 * s, x=-6 + 6 * i), gloss=0.6))
            a += rivets([c + o * 0.03 + np.array([math.cos(an), -math.sin(an), 0]) * q for q in (-0.11, 0.11)], 0.02)
    for i in range(3):
        p = np.array([0, 0.93, 0.02 + 0.17 * i])
        t = tube([p, p + (0, 0.07, 0.0), p + (0, 0.15, 0.03)], [0.05, 0.035, 0.003], 4, 6)
        a.append(facet(t.paint(light(IRON_L, 0.2), 0.8)))
    m.pieces["Armor"] = (join(a), (0, 0, 0))
    m.eyes = [((-0.125, 0.68, -0.44), 1.0), ((0.125, 0.68, -0.44), 1.0)]
    m.mouth = {"y": 0.5, "w": 0.105, "h": 0.04, "curl": -0.25}
    p, _ = on_skin(bvh(head), 0.0, 0.49)
    m.teeth += [tooth(p + (0.024 * s, 0.002, -0.01), 0.021, 0.04, 0.012) for s in (-1, 1)]
    m.cheeks = (0.12, 0.54, 0.035)
    m.lid = dark(face_c, 0.05)
    m.ao = 0.5
    m.leg = foot_leg(0.28, 0.06, 0.06, 0.12, face_c, IRON_D, IRON)
    m.hips = [(-0.19, 0.28, -0.08), (0.19, 0.28, -0.08), (-0.19, 0.28, 0.36), (0.19, 0.28, 0.36)]
    m.hit = ((0, 0.56, 0), 0.5)
    return m


def calabomba(d, eye):
    """Calabaza bomba: gajos, sonrisa de sierra, brasas por las grietas y la mecha encendida."""
    m = Model()
    n, rows, v = 60, 22, []
    v.append([0, 0.16, 0])
    for i in range(1, rows):
        t = math.pi * (1 - i / rows)
        for j in range(n):
            a = math.tau * j / n
            rib = abs(math.cos(a * 5))
            r = 0.42 * math.sin(t) ** 0.8 * (1 - 0.15 * (1 - rib) ** 2.2 * math.sin(t))
            y = 0.5 + 0.35 * math.cos(t) - 0.07 * math.exp(-((r / 0.15) ** 2)) * math.copysign(1, math.cos(t))
            v.append([math.sin(a) * r, y, -math.cos(a) * r * 0.95])
    v.append([0, 0.78, 0])
    from kit import _ring_faces, decimate

    fine = Geo(v, _ring_faces(rows - 1, n))
    g = decimate(fine, 2100)
    ang = np.arctan2(g.v[:, 0], -g.v[:, 2])
    y = g.v[:, 1]
    crease = sstep(0.55, 0.0, np.abs(np.cos(ang * 5)))
    c = mix(dark(d["body_color"], 0.2) * (1, 0.85, 0.8), light(d["body_color"], 0.18), sstep(0.2, 0.8, y))
    c = mix(c, dark(d["body_color"], 0.5) * (1, 0.8, 0.8), crease * 0.65)
    c = mix(c, d["accent_color"], sstep(0.79, 0.86, y + 0.03 * np.cos(ang * 5)) * 0.8)
    g.paint(c, 0.25)
    g = m.skin = chisel(g, 120, 0.65, 0.18)
    tree = bvh(fine)
    rng = np.random.default_rng(31)
    a = d["accent_color"]
    # Rabo retorcido que hace de mecha, con hojas y zarcillos.
    m.extras.append(horn([(0, 0.76, 0), (0.01, 0.92, 0.0), (0.07, 1.02, 0.02)], [0.1, 0.06, 0.055], 0, 9, 7, dark(a, 0.2), light(a, 0.25), 0))
    m.extras.append(pipe([(0.07, 1.02, 0.02), (0.1, 1.1, 0.02), (0.18, 1.14, 0.0), (0.22, 1.2, -0.02)], 0.022, rgb("#cbb48a"), 9, 6))
    for k in range(5):
        q = math.tau * k / 5 + 0.4
        o = np.array([math.cos(q), 0, math.sin(q)])
        r_ = np.column_stack([np.cross(Y3, o), o, Y3])
        out = [(0, 0), (0.07, 0.05), (0.13, 0.04), (0.11, 0.13), (0.16, 0.2), (0.07, 0.21), (0, 0.33), (-0.07, 0.21), (-0.16, 0.2), (-0.11, 0.13), (-0.13, 0.04), (-0.07, 0.05)]
        lf = extrude(out, 0.018, light(a, 0.05 + 0.2 * (k % 2)), (0, 0, 0), None)
        lf.v = lf.v * (1.15, 1.15, 1)
        lf.v[:, 2] += 0.03 - 0.95 * lf.v[:, 1] ** 2 - 0.7 * np.abs(lf.v[:, 0]) ** 1.5
        m.extras.append(place(lf, np.array([0, 0.85, 0]) + o * 0.05, r_))
    for s in (-1, 1):
        pts = [np.array([0.1 * s, 0.84, 0.05])]
        for k in range(1, 22):
            t = k / 21
            pts.append(np.array([s * (0.12 + 0.3 * t), 0.88 + 0.05 * math.sin(t * 3), 0.08]) + 0.055 * t * np.array([math.cos(t * 17), math.sin(t * 17), 0]))
        m.extras.append(tube(pts, [0.013] * len(pts), 34, 5).paint(light(a, 0.2), 0.0, 0.3))
    # Grietas encendidas.
    from forge import star

    glow = [star(0.1, 0.09, EMBER_L, (0.23, 1.22, -0.02), points=6, inner=0.42, gloss=0.0),
            star(0.075, 0.07, EMBER, (0.23, 1.22, -0.02), rot(y=90, z=20), points=6, inner=0.42, gloss=0.0)]
    from mathutils import Vector

    for a0, y0, ln in ((0.95, 0.62, 5), (2.2, 0.5, 6), (3.5, 0.6, 6), (4.6, 0.45, 5), (5.45, 0.66, 4)):
        q, yy, pts = a0, y0, []
        for k in range(ln):
            o = np.array([math.sin(q), 0, -math.cos(q)])
            h, nn, _, _ = tree.ray_cast(Vector(o * 2 + (0, yy, 0)), Vector(-o))
            if h is not None:
                pts.append(np.array(h) + o * 0.004)
            q += 0.13 if k % 2 else -0.06
            yy -= 0.055
        glow.append(tube(pts, [0.004] + [0.013] * (len(pts) - 2) + [0.003], len(pts) * 4, 5, 0.6).paint(mix(EMBER, EMBER_L, 0.45)))
    p, _ = on_skin(tree, 0, 0.545)
    glow.append(extrude([(-0.035, -0.025), (0.035, -0.025), (0, 0.04)], 0.02, EMBER_L, p, rot(x=6)))
    m.pieces["Glow"] = (join(glow), (0, 0, 0))
    m.eyes = [((-0.15, 0.62, -0.31), 1.0), ((0.15, 0.62, -0.31), 1.0)]
    m.mouth = {"y": 0.46, "w": 0.22, "h": 0.085, "curl": 0.55}
    for x, up in ((-0.13, 0), (-0.05, 0), (0.04, 0), (0.125, 0), (-0.085, 1), (0.0, 1), (0.085, 1)):
        q, _ = on_skin(tree, x, 0.44)
        top = 0.46 + 0.55 * 0.085 * (x / 0.22) ** 2 * 1.6
        if up:
            m.teeth.append(tusk((x, top - 0.085, q[2] - 0.004), 0.024, 0.05, (0, 0, -0.004), d["belly_color"]))
        else:
            m.teeth.append(fang((x, top + 0.012, q[2] - 0.006), 0.026, 0.055))
    m.cheeks = None
    m.lid = dark(d["body_color"], 0.18)
    m.leg = foot_leg(0.24, 0.045, 0.08, 0.18, dark(a, 0.1), LEATHER, LEATHER_L)
    m.hips = [(-0.15, 0.24, 0.0), (0.15, 0.24, 0.0)]
    m.hit = ((0, 0.52, 0), 0.47)
    return m


def murcigordo(d, eye):
    """Murciélago barrigón: orejotas, pechera de pelo, colmillos y alas de verdad."""
    m = Model()
    rng = np.random.default_rng(6)
    parts = [ball((0, 0.5, 0), (0.31, 0.32, 0.28), 14, 20), ball((0, 0.62, -0.06), (0.26, 0.21, 0.23), 12, 18),
             tube([(-0.2, 0.76, -0.17), (0, 0.8, -0.24), (0.2, 0.76, -0.17)], [0.03, 0.045, 0.03], 9, 8),
             ball((0, 0.555, -0.24), (0.12, 0.085, 0.08), 8, 12)]
    g = sculpt(parts, 0.021, 1700, 5)
    g.paint(skin_grade(g, d, 0.15, 0.85, (0.38, 0.2, 0.2)), 0.0)
    g = m.skin = chisel(g, 84, 0.7, 0.2)
    tree = bvh(g)
    for s in (-1, 1):
        m.extras += ear((0.15 * s, 0.76, 0.0), (0.33 * s, 1.17, 0.03), 0.125, d["body_color"], light(d["cheek_color"], 0.05), 0.6, 0.32)
    q, _ = on_skin(tree, 0, 0.59)
    m.extras.append(extrude([(-0.05, 0.02), (-0.03, 0.045), (0, 0.03), (0.03, 0.045), (0.05, 0.02), (0.02, -0.03), (-0.02, -0.03)],
                            0.04, dark(d["accent_color"], 0.2), q, puff=0.01))
    # Pechera y coronilla de mechones.
    for k in range(34):
        if k < 20:
            a = math.radians(-100 + 200 * (k % 10) / 9)
            row = k // 10
            a += 0.17 * row
            o = np.array([math.sin(a), 0.1, -math.cos(a)])
            p = np.array([0, 0.41 + 0.075 * row, 0]) + o * (0.285, 0, 0.255)
            down, ln, col = np.array([0, -1.0, 0]), 0.12, mix(d["belly_color"], d["body_color"], 0.15 + 0.3 * (k % 2))
        else:
            a = (k - 20) * 2.4
            r = 0.035 * math.sqrt(k - 19)
            p = np.array([math.cos(a) * r, 0.8 - r * r * 2.2, 0.02 + math.sin(a) * r])
            o = np.array([math.cos(a) * 0.6, 1.0, 0.6 + math.sin(a) * 0.4])
            down, ln, col = np.array([0, 0.1, 0.5]), 0.13, light(d["body_color"], 0.15 + 0.2 * (k % 2))
        t = tube([p - o * 0.02, p + o * ln * 0.35 + down * ln * 0.4, p + o * ln * 0.45 + down * ln], [0.045, 0.045, 0.003], 4, 5, 0.5, hint=o)
        m.extras.append(facet(t.paint(mix(dark(col, 0.25), col, sstep(0.1, 0.9, t.along)), 0.0, t.along * 0.4)))
    # Patitas colgando con garras y rabo en flecha.
    for s in (-1, 1):
        t = tube([(0.12 * s, 0.24, 0.02), (0.14 * s, 0.13, 0.0), (0.13 * s, 0.08, -0.05)], [0.055, 0.035, 0.035], 7, 8)
        m.extras.append(facet(t.paint(d["accent_color"], 0.0)))
        for q in (-1, 0, 1):
            p = np.array([0.13 * s + 0.03 * q, 0.07, -0.07])
            c = tube([p, p + (0.01 * q, -0.03, -0.04), p + (0.01 * q, -0.08, -0.03)], [0.02, 0.016, 0.003], 5, 6)
            m.extras.append(c.paint(HORN, 0.6))
    t = tube([(0, 0.3, 0.22), (0, 0.18, 0.4), (0.03, 0.22, 0.56), (0.05, 0.36, 0.62)], [0.05, 0.03, 0.02, 0.016], 14, 7)
    m.extras.append(t.paint(mix(d["body_color"], d["accent_color"], t.along), 0.0, t.along * 0.7))
    m.extras.append(extrude([(0, 0), (0.08, 0.02), (0, 0.17), (-0.08, 0.02)], 0.03, d["accent_color"], (0.05, 0.35, 0.62), rot(y=30), puff=0.01))
    m.extras += cluster(tree, (0, 0.5, 0), (-0.5, 0.4, 0.9), 0.17, rng, 4, True)
    w = bat_wing(0.98, light(d["cheek_color"], 0.0) * 0.45 + d["body_color"] * 0.55, d["accent_color"])
    a, pa, b, pb = two(w, (0.22, 0.56, 0.08))
    m.pieces["WingR"], m.pieces["WingL"] = (a, pa), (b, pb)
    m.eyes = [((-0.12, 0.69, -0.215), 1.0), ((0.125, 0.69, -0.215), 0.9)]
    m.mouth = {"y": 0.52, "w": 0.13, "h": 0.06, "curl": 0.4}
    for x in (-0.06, 0.06):
        q, _ = on_skin(tree, x, 0.51)
        m.teeth.append(fang((x, 0.53, q[2] - 0.006), 0.022, 0.085))
    m.cheeks = (0.2, 0.55, 0.045)
    m.lid = dark(d["body_color"], 0.2)
    m.hit = ((0, 0.55, 0), 0.45)
    return m


def trol(d, eye):
    """Trol de cantera: hombros de roca, cabeza hundida, mandíbula con colmillos y puños de pedrusco."""
    m = Model()
    rng = np.random.default_rng(17)
    parts = [
        ball((0, 0.58, 0.03), (0.39, 0.3, 0.28), 14, 22),
        ball((0, 0.4, 0.0), (0.31, 0.2, 0.25), 12, 18),
        ball((0, 0.74, -0.22), (0.185, 0.16, 0.17), 12, 16),
        ball((0, 0.64, -0.3), (0.18, 0.105, 0.14), 10, 16),
        tube([(-0.16, 0.81, -0.33), (0, 0.835, -0.385), (0.16, 0.81, -0.33)], [0.038, 0.05, 0.038], 9, 9),
    ]
    for s in (-1, 1):
        parts.append(ball((0.33 * s, 0.74, 0.03), (0.19, 0.17, 0.19), 10, 14))
    g = sculpt(parts, 0.02, 2300, 4)
    c = skin_grade(g, d, 0.2, 0.95, (0.42, 0.23, 0.16))
    g.paint(c, 0.0)
    g = m.skin = chisel(g, 96, 0.85, 0.28)
    tree = bvh(g)
    # Lomo y hombros de peñascos con musgo.
    for x, y, z, r in ((0.36, 0.86, 0.06, 0.17), (-0.37, 0.85, 0.05, 0.18), (0.13, 0.92, 0.16, 0.17), (-0.15, 0.91, 0.18, 0.16),
                       (0.0, 0.78, 0.29, 0.17), (0.27, 0.72, 0.24, 0.14), (-0.28, 0.7, 0.25, 0.14), (0.0, 0.58, 0.31, 0.13),
                       (0.48, 0.76, 0.02, 0.11), (-0.5, 0.75, 0.05, 0.1)):
        m.extras.append(rock((x, y, z), r, mix(d["accent_color"], STONE, rng.uniform(0.2, 0.7)), rng, (1.05, 0.85, 1.0)))
    for x, y, z, r in ((0.34, 0.99, 0.05, 0.12), (-0.38, 0.98, 0.04, 0.11), (0.1, 1.04, 0.17, 0.1), (-0.17, 1.02, 0.2, 0.09)):
        b = ball((x, y, z), (r, r * 0.35, r), 6, 10)
        b.v += rng.normal(size=b.v.shape) * 0.007
        m.extras.append(facet(b.paint(mix(C.MOSS_D, C.MOSS_L, rng.uniform(0.3, 0.9)), 0.0)))
        for _ in range(3):
            q = np.array([x, y, z]) + (*rng.uniform(-0.05, 0.05, 1), 0.02, *rng.uniform(-0.05, 0.05, 1))
            t = tube([q, q + (0.01, 0.06, 0), q + (0.03, 0.12, 0.01)], [0.012, 0.012, 0.002], 4, 4, 0.5)
            m.extras.append(t.paint(light(C.MOSS_L, 0.15), 0.0, t.along))
    stone = [crystal(p, o, h, h * 0.24, rng) for p, o, h in
             (((0.02, 0.88, 0.24), (0.1, 1, 0.5), 0.34), ((0.12, 0.84, 0.28), (0.5, 1, 0.7), 0.22), ((-0.1, 0.84, 0.29), (-0.5, 1, 0.8), 0.25),
              ((0.45, 0.84, 0.05), (1.0, 0.8, 0.1), 0.2), ((-0.47, 0.83, 0.02), (-1.0, 0.7, 0.0), 0.17))]
    m.extras += stone
    # Orejas mordidas, narizota y cinturón de cuerda con taparrabos de piel.
    for s in (-1, 1):
        m.extras += ear((0.15 * s, 0.74, -0.2), (0.33 * s, 0.77, -0.24), 0.06, d["body_color"], light(d["cheek_color"], 0.1), 0.3, 0.4)
    q, _ = on_skin(tree, 0, 0.72)
    m.extras.append(chisel(ball(q + (0, -0.005, -0.03), (0.06, 0.07, 0.075), 8, 12).paint(mix(d["body_color"], d["cheek_color"], 0.45), 0.1), 16, 0.7, 0.2))
    m.extras += strap(0.33, 0.3, 0.25, 0.04, LEATHER_L)
    m.extras.append(extrude([(-0.14, 0), (0.14, 0), (0.12, -0.12), (0.05, -0.1), (0, -0.17), (-0.06, -0.11), (-0.12, -0.14)], 0.025, LEATHER, (0, 0.31, -0.262), rot(x=-4)))
    m.eyes = [((-0.082, 0.765, -0.352), 1.0), ((0.082, 0.765, -0.352), 1.0)]
    m.mouth = {"y": 0.615, "w": 0.13, "h": 0.045, "curl": -0.3}
    for x, w, ln in ((-0.105, 0.032, 0.13), (0.105, 0.032, 0.11), (-0.03, 0.016, 0.04), (0.025, 0.016, 0.04)):
        q, _ = on_skin(tree, x, 0.585)
        m.teeth.append(tusk(q + (0, 0, -0.012), w, ln, (0.012 * np.sign(x), 0, -0.02)))
    m.cheeks = None
    m.lid = dark(d["body_color"], 0.22)
    m.ao = 0.55
    m.leg = foot_leg(0.27, 0.095, 0.105, 0.2, d["body_color"], dark(d["body_color"], 0.15), STONE_L, claws=True)
    m.hips = [(-0.165, 0.28, 0.0), (0.165, 0.28, 0.0)]
    # Brazos hasta el suelo con los puños de piedra.
    arm = arm_geo([(0, 0, 0), (0.1, -0.12, 0.0), (0.12, -0.3, -0.05), (0.08, -0.47, -0.13)], [0.13, 0.1, 0.115, 0.1], d["body_color"],
                  dark(d["body_color"], 0.1), tris=520)
    bits = [arm, rock((0.08, -0.55, -0.16), 0.165, STONE, rng), rock((0.17, -0.47, -0.12), 0.09, STONE_L, rng), rock((0.02, -0.45, -0.24), 0.08, STONE_L, rng),
            crystal((0.2, -0.5, -0.16), (1, 0.3, -0.3), 0.14, 0.035, rng), hoop(0.115, 0.022, LEATHER, (0.105, -0.36, -0.08), (-0.1, 1, 0.35), 14, 5)]
    a, pa, b, pb = two(join(bits), (0.42, 0.7, 0.0))
    m.pieces["ArmR"], m.pieces["ArmL"] = (a, pa), (b, pb)
    m.hit = ((0, 0.6, 0), 0.5)
    return m


# --- Los tres jefes --------------------------------------------------------------------------


def gelaton(d, eye):
    """Rey Gelatón: montaña de gelatina con corona, manto de armiño, cetro y lo que se ha ido comiendo."""
    m = Model()
    rng = np.random.default_rng(40)
    parts = [
        ball((0, 0.42, 0), (0.4, 0.4, 0.38), 16, 26),
        ball((0, 0.15, 0), (0.5, 0.2, 0.47), 12, 28),
        ball((0, 0.66, -0.02), (0.29, 0.26, 0.27), 14, 22),
    ]
    for k in range(15):
        a = math.tau * (k + 0.3) / 15
        r = rng.uniform(0.07, 0.13)
        parts.append(ball((math.sin(a) * 0.46, 0.04, -math.cos(a) * 0.43), (r, r * 0.6, r), 8, 10))
    # Lorzas y goterones que le cuelgan.
    for k in range(13):
        a = math.tau * k / 13 + 0.2
        y = 0.36 + 0.05 * math.sin(k * 2.7)
        o = np.array([math.sin(a), 0, -math.cos(a)])
        ln = rng.uniform(0.07, 0.17)
        parts.append(tube([o * (0.39, 0, 0.37) + Y3 * (y + 0.06), o * (0.42, 0, 0.4) + Y3 * (y - ln * 0.5), o * (0.43, 0, 0.41) + Y3 * (y - ln)],
                          [0.045, 0.036, 0.048], 7, 8))
    # Bigotes de goma.
    for s in (-1, 1):
        parts.append(tube([(0.02 * s, 0.605, -0.29), (0.13 * s, 0.575, -0.32), (0.24 * s, 0.6, -0.27), (0.3 * s, 0.68, -0.23)],
                          [0.03, 0.036, 0.026, 0.012], 12, 9))
    g = sculpt(parts, 0.0145, 5200, 7, cut_floor=0.0)
    y = g.v[:, 1]
    c = mix(dark(d["accent_color"], 0.1), d["body_color"], sstep(0.0, 0.3, y))
    c = mix(c, light(d["body_color"], 0.42), sstep(0.5, 0.92, y))
    belly = 1 - sstep(0.55, 1.0, np.hypot(g.v[:, 0] / 0.32, (y - 0.3) / 0.24))
    c = mix(c, d["belly_color"], belly * sstep(0.15, 0.35, -g.v[:, 2]) * 0.8)
    tash = sstep(0.03, 0.012, np.abs(g.v[:, 2] + 0.33)) * 0
    g.paint(mix(c, c, tash), 0.45, sstep(0.1, 0.5, y) * 0.15)
    g = m.skin = chisel(g, 210, 0.6, 0.15)
    tree = bvh(g)
    for k in range(26):
        a = rng.uniform(0.0, math.tau)
        yy = rng.uniform(0.1, 0.5)
        if abs((a + math.pi) % math.tau - math.pi) < 0.5 and yy > 0.42:
            continue
        m.extras.append(spot(tree, (0, yy, 0), (math.sin(a), 0.1, -math.cos(a)), rng.uniform(0.012, 0.034), light(d["body_color"], 0.32), 0.3, 0.5))

    def stuck(g_, a, y, lean=(0, 0, 0), out=0.0):
        """Algo que se tragó y le asoma por la piel."""
        from mathutils import Vector

        o = np.array([math.sin(a), 0, -math.cos(a)])
        h, _, _, _ = tree.ray_cast(Vector(o * 2 + (0, y, 0)), Vector(-o))
        r = rot(y=-math.degrees(a)) @ rot(*lean)
        m.extras.append(place(g_, np.array(h) + o * out, r))

    # Un casco, una espada, un escudo, una puerta con su aldaba, un barril y huesos.
    helm = join([lathe([(0.075, -0.05), (0.08, 0.0), (0.06, 0.06), (0, 0.09)], 10, IRON_L, gloss=0.6), hoop(0.078, 0.012, GOLD, (0, -0.02, 0), None, 12, 5, 0.8)])
    stuck(helm, 1.05, 0.33, (-50, 0, 20))
    sword = join([box((0, 0.16, 0), (0.035, 0.26, 0.012), light(IRON_L, 0.3), 0.004, gloss=0.8, top=(0.3, 1)), box((0, 0.025, 0), (0.12, 0.022, 0.025), GOLD, 0.006, gloss=0.8),
                  pipe([(0, 0.02, 0), (0, -0.06, 0)], 0.012, LEATHER, 3, 6), ball((0, -0.07, 0), 0.02, 5, 7).paint(RUBY, 0.9)])
    stuck(sword, 5.2, 0.34, (-60, 0, -25), 0.02)
    shield = join([extrude([(-0.09, 0.08), (0, 0.1), (0.09, 0.08), (0.08, -0.03), (0, -0.12), (-0.08, -0.03)], 0.03, SAPPHIRE, gloss=0.3, puff=0.01, side=IRON),
                   extrude([(-0.02, 0.085), (0.02, 0.085), (0.02, -0.09), (-0.02, -0.09)], 0.05, GOLD, gloss=0.8)])
    stuck(shield, 2.3, 0.26, (10, 0, -24))
    planks = [box((x, 0, 0), (0.055, 0.28 - 0.03 * abs(x) * 10, 0.03), vary_wood(rng), 0.006) for x in (-0.09, -0.03, 0.03, 0.09)]
    door = join(planks + [box((0, q, 0.012), (0.24, 0.025, 0.03), IRON, 0.005, gloss=0.5) for q in (-0.07, 0.07)] + [hoop(0.022, 0.006, GOLD, (0.05, 0, 0.035), (0, 0, 1), 10, 5, 0.8)])
    stuck(door, 3.7, 0.22, (0, 180, 18))
    barrel = join([lathe([(0.055, -0.09), (0.075, -0.03), (0.075, 0.03), (0.055, 0.09), (0, 0.09)], 10, [WOOD, WOOD_L, WOOD, WOOD_D]), hoop(0.074, 0.009, IRON, (0, 0.035, 0), None, 12, 5), hoop(0.074, 0.009, IRON, (0, -0.035, 0), None, 12, 5)])
    stuck(barrel, 4.5, 0.16, (30, 0, 60))
    for a, yy, z in ((0.7, 0.14, 30), (5.75, 0.17, -40), (2.9, 0.4, 70)):
        b = join([tube([(-0.06, 0, 0), (0, 0, 0), (0.06, 0, 0)], [0.014, 0.01, 0.014], 5, 7)] + [ball((x, q, 0), 0.018, 6, 8) for x in (-0.065, 0.065) for q in (-0.013, 0.013)])
        stuck(b.paint(C.BONE, 0.3), a, yy, (0, 0, z), 0.005)
    # Manto real: terciopelo por detrás con vuelta de armiño.
    red, red_d = rgb("#5b2a9a"), rgb("#3a1a6e")
    n, rows = 27, 9
    v = []
    for lay in (0.0, 0.016):
        for i in range(rows):
            t = i / (rows - 1)
            for j in range(n):
                a = math.radians(68 + 224 * j / (n - 1))
                wave = 0.022 * math.sin(j * 1.45) * t
                r = 0.31 + 0.27 * t**1.25 + wave - lay
                v.append([math.sin(a) * r, 0.64 - 0.6 * t**0.9, -math.cos(a) * r * 0.96 + 0.015])
    f = []
    for lay in (0, 1):
        for i in range(rows - 1):
            for j in range(n - 1):
                q = lay * rows * n + i * n + j
                quad = (q, q + 1, q + n + 1, q + n)
                f.append(quad if lay else quad[::-1])
    cape = Geo(v, f)
    fold = np.tile(np.array([0.5 + 0.5 * math.sin(j * 1.45) for j in range(n)]), rows * 2)
    m.extras.append(facet(cape.paint(mix(red_d, light(red, 0.12), fold), 0.1, np.tile(np.repeat(np.linspace(0, 1, rows), n), 2) * 0.35)))
    fur = rgb("#f6efe2")

    def ermine(pts, r):
        out = []
        c = spline(np.array(pts), max(6, len(pts) * 2))
        for k, p in enumerate(c):
            out.append(ball(p, r * rng.uniform(0.92, 1.15), 6, 8).paint(fur, 0.0))
            if k % 3 == 1:
                o = np.array([p[0], 0.1, p[2]])
                o /= np.linalg.norm(o)
                out.append(ball(p + o * r * 0.85, (r * 0.22, r * 0.5, r * 0.22), 5, 7).paint(rgb("#2a2236"), 0.0))
        return out

    top = [(math.sin(a) * 0.315, 0.645, -math.cos(a) * 0.3 + 0.015) for a in np.radians(np.linspace(52, 308, 13))]
    hem = [(math.sin(a) * 0.585, 0.045, -math.cos(a) * 0.56 + 0.015) for a in np.radians(np.linspace(68, 292, 17))]
    m.extras += ermine(top, 0.05) + ermine(hem, 0.04)
    for s in (-1, 1):
        a = math.radians(68)
        side = []
        for t in np.linspace(0, 1, 7):
            r = 0.31 + 0.27 * t**1.25
            side.append((s * math.sin(a) * r, 0.64 - 0.6 * t**0.9, -math.cos(a) * r * 0.96 + 0.015))
        m.extras += ermine(side, 0.036)
        m.extras.append(ball((0.235 * s, 0.615, -0.2), 0.034, 7, 9).paint(GOLD_L, 0.9))
    # La corona.
    q = [lathe([(0.2, -0.03), (0.215, 0.0), (0.21, 0.05), (0.185, 0.05), (0.18, -0.03)], 20, GOLD, gloss=0.8), hoop(0.212, 0.014, GOLD_L, (0, -0.02, 0), None, 22, 6, 0.8),
         hoop(0.21, 0.012, GOLD_L, (0, 0.05, 0), None, 22, 6, 0.8), lathe([(0.175, 0.0), (0.18, 0.09), (0.12, 0.15), (0, 0.17)], 14, red, gloss=0.1)]
    for k in range(7):
        a = math.tau * k / 7
        o = np.array([math.sin(a), 0, -math.cos(a)])
        r_ = rot(y=-math.degrees(a) + 180)
        q.append(extrude([(-0.075, 0), (0.075, 0), (0.05, 0.08), (0, 0.19), (-0.05, 0.08)], 0.028, GOLD_L, o * 0.2 + Y3 * 0.045, r_, gloss=0.8, puff=0.006))
        q.append(ball(o * 0.2 + Y3 * 0.245, 0.026, 6, 8).paint(GOLD_L, 0.9))
        q.append(facet(ball(o * 0.222 + Y3 * 0.012, (0.028, 0.026, 0.028), 4, 6)).paint((RUBY, SAPPHIRE, rgb("#3fc76a"))[k % 3], 0.95))
    m.extras.append(place(join(q), (0.03, 0.89, 0.0), rot(x=5, z=-8), 1.05))
    # Racimos de cristal que ya le crecen dentro.
    m.extras += cluster(tree, (0, 0.2, 0), (0.95, 0.3, -0.55), 0.15, rng, 5) + cluster(tree, (0, 0.2, 0), (-1, 0.35, -0.4), 0.17, rng, 5)
    # Brazos: el del cetro y el de mandar.
    pts = [(0, 0, 0), (0.12, -0.04, -0.03), (0.18, -0.02, -0.13), (0.17, 0.02, -0.22)]
    jelly, tip = light(d["body_color"], 0.08), light(d["body_color"], 0.3)
    armr = arm_geo(pts, [0.085, 0.07, 0.06, 0.055], jelly, tip, voxel=0.015, tris=700, fist=((0.17, 0.03, -0.25), 0.075), planes=44)
    rodp = [lathe([(0.018, -0.22), (0.018, 0.34), (0.045, 0.36), (0.05, 0.4), (0.02, 0.43)], 9, [GOLD, GOLD_L, GOLD, GOLD_L], gloss=0.8), ball((0, -0.23, 0), 0.032, 6, 8).paint(RUBY, 0.9)]
    rodp += [hoop(0.02, 0.012, GOLD_L, (0, y_, 0), None, 9, 5, 0.8) for y_ in (-0.12, 0.12, 0.24)]
    for k in range(4):
        a = math.tau * k / 4
        o = np.array([math.cos(a), 0, math.sin(a)])
        rodp.append(pipe([o * 0.03 + Y3 * 0.4, o * 0.1 + Y3 * 0.47, o * 0.085 + Y3 * 0.57], [0.016, 0.014, 0.005], GOLD_L, 7, 6, 0.8))
    rodp.append(crystal((0, 0.43, 0), (0, 1, 0), 0.27, 0.06, rng, True))
    m.pieces["ArmR"] = (join([armr, place(join(rodp), (0.17, 0.03, -0.26), rot(x=-14, z=-10))]), (0.3, 0.52, -0.08))
    arml = arm_geo([(-p[0], p[1], p[2]) for p in pts], [0.085, 0.07, 0.06, 0.055], jelly, tip, voxel=0.015, tris=700, fist=((-0.17, 0.03, -0.25), 0.08), planes=44)
    rings = [hoop(0.062, 0.016, GOLD_L, (-0.18, 0.0, -0.17), (0.0, 0.2, -1), 12, 6, 0.8)]
    m.pieces["ArmL"] = (join([arml] + rings), (-0.3, 0.52, -0.08))
    m.eyes = [((-0.125, 0.715, -0.24), 1.0), ((0.13, 0.7, -0.245), 0.86)]
    m.mouth = {"y": 0.52, "w": 0.19, "h": 0.07, "curl": 0.3}
    for x, w, ln in ((-0.12, 0.022, 0.06), (0.1, 0.018, 0.045)):
        p, _ = on_skin(tree, x, 0.52)
        m.teeth.append(fang((x, 0.535, p[2] - 0.006), w, ln))
    m.cheeks = (0.24, 0.52, 0.045)
    m.lid = mix(d["body_color"], d["accent_color"], 0.35)
    m.hit = ((0, 0.42, 0), 0.5)
    return m


def vary_wood(rng):
    return mix(WOOD, WOOD_L, rng.uniform(0, 0.7))


def caracolosa(d, eye):
    """Caracolosa: caracol de asedio con la concha de sillares, torre almenada y catapulta en lo alto."""
    m = Model()
    rng = np.random.default_rng(51)
    parts = [
        tube([(0, 0.03, 0.86), (0, 0.06, 0.66), (0, 0.1, 0.38), (0, 0.13, 0.08), (0, 0.15, -0.22), (0, 0.22, -0.44), (0, 0.33, -0.56), (0, 0.4, -0.6)],
             [0.03, 0.09, 0.17, 0.2, 0.18, 0.145, 0.13, 0.13], 26, 18),
        ball((0, 0.4, -0.62), (0.175, 0.145, 0.155), 12, 18),
        ball((0, 0.34, -0.7), (0.14, 0.09, 0.1), 10, 16),
        ball((0, 0.03, 0.14), (0.25, 0.045, 0.7), 8, 26),
    ]
    for k in range(34):
        a = math.tau * k / 34
        z = 0.14 - math.cos(a) * 0.7
        w = 0.25 * math.sqrt(max(0.0, 1 - ((z - 0.14) / 0.72) ** 2))
        r = 0.045 + 0.014 * math.cos(k * math.pi)
        parts.append(ball((math.copysign(w, math.sin(a)), 0.028, z), (r * 1.2, r * 0.75, r * 1.1), 6, 8))
    g = sculpt(parts, 0.0145, 3400, 5, cut_floor=0.0)
    y, z = g.v[:, 1], g.v[:, 2]
    c = mix(d["accent_color"], d["body_color"], sstep(0.03, 0.12, y))
    c = mix(c, light(d["body_color"], 0.32), sstep(0.3, 0.52, y))
    throat = (1 - sstep(0.07, 0.12, np.abs(g.v[:, 0]))) * sstep(0.4, 0.55, -z) * (1 - sstep(0.3, 0.36, y))
    c = mix(c, d["belly_color"], throat)
    g.paint(c, 0.3)
    g = m.skin = chisel(g, 150, 0.7, 0.18)
    tree = bvh(g)
    for k in range(22):
        zz = -0.5 + 0.06 * k
        s = -1 if k % 2 else 1
        m.extras.append(spot(tree, (0, 0.14, zz), (s * rng.uniform(0.6, 1.4), 0.9, 0), rng.uniform(0.018, 0.034), d["accent_color"], 0.45, 0.2))
    # La concha: una espiral de sillares, cada anillo con su tono y sus juntas.
    ctr = np.array([0.0, 0.42, 0.14])
    courses, sides = 23, 14
    n = courses * 3
    v, f, cols, sheen = [], [], [], []
    turns = 2.15
    for i in range(n):
        # Cada hilada: junta hundida, cara, y otra vez junta.
        t = min(1.0, (i // 3 + (0.0, 0.1, 0.9)[i % 3]) / courses)
        a = math.radians(-52) + turns * math.tau * t
        R = 0.245 * (1 - t) ** 1.0 + 0.012
        r = 0.205 * (1 - t) ** 0.92 + 0.02
        x_off = 0.0
        c0 = ctr + (x_off, math.sin(a) * R * 1.0, -math.cos(a) * R)
        o = np.array([0, math.sin(a), -math.cos(a)])
        for j in range(sides):
            b = math.tau * j / sides
            block = 1.0 if i % 3 else 0.925
            wide = 1.2 * (1 - 0.25 * t)
            v.append(c0 + (o * math.cos(b) + np.array([1.0, 0, 0]) * math.sin(b) * wide) * r * block)
    for i in range(n - 1):
        for j in range(sides):
            f.append((i * sides + j, i * sides + (j + 1) % sides, (i + 1) * sides + (j + 1) % sides, (i + 1) * sides + j))
    f.append(tuple(range(sides))[::-1])
    f.append(tuple((n - 1) * sides + j for j in range(sides)))
    shell = facet(Geo(v, f))
    # Colores por cara: `facet` parte los vértices de tres en tres, en el orden de las caras.
    tone = []
    for i in range(n - 1):
        for j in range(sides):
            blk = np.random.default_rng((i // 3) * 40 + (j + (i // 3) % 2) // 2)
            base = mix(STONE_D, STONE_L, blk.uniform(0.15, 0.9)) * (1.0, 0.97, 0.95)
            tone += [base if i % 3 == 1 else dark(base, 0.42)] * 2
    col = []
    for fc, tr in zip(tone + [STONE_D] * (2 * sides), shell.f):
        col += [fc] * 3
    col = np.array(col[: len(shell.v)]) if len(col) >= len(shell.v) else None
    if col is None:
        shell.paint(STONE_L, 0.05)
    else:
        shell.paint(col, 0.05)
    up = 0.5 + 0.5 * (shell.n @ np.array([-0.2, 0.95, -0.2]))
    shell.c = np.clip(shell.c * (0.72 + 0.42 * up)[:, None], 0, 1)
    moss = sstep(0.8, 0.98, up + 0.12 * np.sin(shell.v[:, 0] * 31) * np.sin(shell.v[:, 2] * 27))
    shell.c = mix(shell.c, mix(C.MOSS_D, C.MOSS_L, 0.55), moss * 0.75)
    m.extras.append(shell)
    # Remate de la espiral a cada lado: roseta de hierro.
    for s in (-1, 1):
        m.extras.append(lathe([(0.085, 0), (0.08, 0.03), (0.04, 0.055), (0, 0.075)], 10, IRON, (0.105 * s, 0.42, 0.14), (s, 0, 0), gloss=0.6))
        m.extras.append(hoop(0.082, 0.014, GOLD, (0.115 * s, 0.42, 0.14), (1, 0, 0), 16, 6, 0.8))
        for k in range(5):
            a = math.tau * k / 5 + 0.3
            p = np.array([0.21 * s, 0.42 + math.sin(a) * 0.29, 0.14 + math.cos(a) * 0.29])
            t = tube([p, p + (0.06 * s, 0, 0), p + (0.12 * s, 0.01, 0)], [0.035, 0.024, 0.003], 4, 6)
            m.extras.append(facet(t.paint(mix(IRON, light(IRON_L, 0.2), t.along), 0.7)))
    # La torre: tronco de sillares, almenas, ventanas encendidas y estandartes.
    base = np.array([0, 0.8, 0.16])
    glow = []
    for lv in range(5):
        r = 0.205 - 0.012 * lv
        cnt = 11
        for j in range(cnt):
            a = math.tau * (j + 0.5 * (lv % 2)) / cnt
            o = np.array([math.cos(a), 0, math.sin(a)])
            tone_ = mix(STONE, STONE_L, rng.uniform(0, 1)) * (1.0, 0.97, 0.94)
            m.extras.append(box(base + o * (r - 0.03) + Y3 * (0.055 * lv + 0.01), (0.09, 0.052, math.tau * r / cnt * 0.95), tone_, 0.011, rot(y=-math.degrees(a)), wob=0.004, rng=rng))
    m.extras.append(lathe([(0.17, -0.05), (0.15, 0.25)], 12, STONE_D, base))
    m.extras.append(lathe([(0.17, 0.24), (0.225, 0.285), (0.23, 0.32), (0.0, 0.322)], 14, [STONE_D, STONE_L, WOOD_L], base))
    for j in range(8):
        a = math.tau * (j + 0.5) / 8
        o = np.array([math.cos(a), 0, math.sin(a)])
        m.extras.append(box(base + o * 0.2 + Y3 * 0.355, (0.055, 0.085, 0.092), mix(STONE, STONE_L, rng.uniform(0.2, 1)), 0.012, rot(y=-math.degrees(a))))
    for a in (-90, 30, 150):
        q = math.radians(a)
        o = np.array([math.cos(q), 0, math.sin(q)])
        r_ = rot(y=-a + 90)
        arch = [(-0.03, -0.045), (0.03, -0.045), (0.03, 0.02), (0.017, 0.045), (0, 0.055), (-0.017, 0.045), (-0.03, 0.02)]
        m.extras.append(extrude([(x * 1.5, y_ * 1.35) for x, y_ in arch], 0.03, STONE_D, base + o * 0.19 + Y3 * 0.12, r_))
        glow.append(extrude(arch, 0.036, EMBER_L, base + o * 0.194 + Y3 * 0.12, r_))
    for s in (-1, 1):
        p = base + (0.2 * s, 0.3, -0.02)
        m.extras.append(pipe([p, p + (0.02 * s, 0.32, 0)], 0.011, WOOD_D, 3, 6))
        fl = [(0, 0), (0.2, -0.03), (0.14, -0.065), (0.2, -0.11), (0, -0.13)]
        b = extrude(fl, 0.01, RUBY, p + (0.02 * s, 0.31, 0), rot(y=-70))
        b.sway = np.full(len(b.v), 0.35)
        m.extras.append(b)
        # Faldones con el emblema a los lados de la concha.
        bn = extrude([(-0.075, 0), (0.075, 0), (0.075, -0.2), (0, -0.26), (-0.075, -0.2)], 0.012, RUBY, (0.235 * s, 0.755, 0.16), rot(y=90, z=0) @ rot(x=0))
        m.extras.append(place(bn, (0.03 * s, 0, 0)))
        m.extras.append(extrude([(0, 0.035), (0.03, 0), (0, -0.045), (-0.03, 0)], 0.026, GOLD_L, (0.265 * s, 0.64, 0.16), rot(y=90), gloss=0.8))
    # Cadenas y correas que sujetan la torre a la concha.
    for s in (-1, 1):
        for zz in (-0.1, 0.4):
            m.extras.append(pipe([(0.17 * s, 0.86, 0.16 + (zz - 0.15) * 0.4), (0.245 * s, 0.68, zz), (0.24 * s, 0.45, zz * 1.05)], 0.016, IRON_D, 9, 6, 0.6))
    m.extras += cluster(tree, (0, 0.1, 0.6), (0.5, 1, 0.5), 0.17, rng, 5) + cluster(tree, (0, 0.1, 0.55), (-0.7, 1, 0.2), 0.14, rng, 4)
    for x, y_, zz in ((-0.22, 0.6, 0.35), (0.2, 0.68, -0.06), (0.16, 0.3, 0.5)):
        m.extras.append(crystal((x, y_, zz), (np.sign(x), 0.8, 0.3), 0.15, 0.035, rng))
    # La catapulta: el brazo gira por el eje (la pieza ArmR).
    top = base + Y3 * 0.32
    for s in (-1, 1):
        m.extras.append(box(top + (0.085 * s, 0.075, 0), (0.035, 0.16, 0.06), WOOD, 0.008))
        m.extras.append(box(top + (0.085 * s, 0.02, 0.0), (0.04, 0.035, 0.24), WOOD_D, 0.008))
        m.extras.append(lathe([(0.034, 0), (0.034, 0.02), (0, 0.025)], 9, IRON, top + (0.1 * s, 0.13, 0), (s, 0, 0), gloss=0.6))
    arm = [box((0, 0.0, 0.14), (0.045, 0.04, 0.42), WOOD_L, 0.008), pipe([(-0.09, 0, 0), (0.09, 0, 0)], 0.022, WOOD_D, 3, 8),
           lathe([(0.03, -0.03), (0.09, 0.0), (0.105, 0.05), (0.085, 0.05), (0.06, 0.02), (0, 0.012)], 11, [WOOD_D, WOOD, WOOD_L, WOOD_D, WOOD_D], (0, 0.02, 0.36)),
           rock((0, 0.09, 0.36), 0.085, STONE, rng), box((0, -0.035, -0.09), (0.09, 0.08, 0.08), IRON, 0.012, gloss=0.5)]
    arm += [hoop(0.032, 0.012, LEATHER_L, (0, 0, z_), (0, 0, 1), 9, 5) for z_ in (0.05, 0.2)]
    m.pieces["ArmR"] = (join(arm), top + (0, 0.13, 0))
    # Testera de hierro con pincho.
    m.extras.append(lathe([(0.13, -0.01), (0.12, 0.05), (0.06, 0.085), (0, 0.095)], 11, IRON_L, (0, 0.485, -0.605), (0, 1, -0.1), gloss=0.6))
    m.extras.append(hoop(0.128, 0.013, GOLD, (0, 0.485, -0.605), (0, 1, -0.1), 16, 6, 0.8))
    m.extras.append(horn([(0, 0.56, -0.62), (0, 0.63, -0.68), (0, 0.72, -0.71)], [0.035, 0.025, 0.003], 0, 7, 8, IRON, light(IRON_L, 0.3), 0))
    m.pieces["Glow"] = (join(glow), (0, 0, 0))
    m.eyes = [((-0.09, 0.45, -0.66), 1.0), ((0.09, 0.45, -0.66), 0.95)]
    m.stalk_len = 0.2
    st = tube([(0, -0.04, 0), (0, 0.07, 0), (0, 0.15, 0), (0, 0.2, 0)], [0.042, 0.028, 0.025, 0.036], 8, 9)
    m.stalk = st.paint(mix(d["body_color"], light(d["body_color"], 0.35), st.along), 0.15)
    m.mouth = {"y": 0.345, "w": 0.105, "h": 0.04, "curl": -0.2}
    for x in (-0.055, 0.055):
        p, _ = on_skin(tree, x, 0.33)
        m.teeth.append(tusk(p + (0, -0.005, -0.008), 0.017, 0.055))
    m.cheeks = (0.12, 0.375, 0.03)
    m.lid = mix(d["body_color"], d["accent_color"], 0.45)
    m.ao = 0.5
    m.hit = ((0, 0.5, 0.0), 0.5)
    return m


def dragon(d, eye):
    """Dragón Carbonilla: el último. Cuello en ese, cuernos, púas, alas enormes y coraza de guerra."""
    m = Model()
    rng = np.random.default_rng(77)
    neck = [(0, 0.55, 0.0), (0, 0.72, -0.13), (0, 0.86, -0.16), (0, 0.97, -0.22)]
    tail = [(0, 0.4, 0.2), (0.02, 0.26, 0.45), (0.1, 0.13, 0.7), (0.24, 0.09, 0.9), (0.42, 0.13, 1.02), (0.55, 0.24, 1.04)]
    parts = [
        ball((0, 0.48, 0.05), (0.27, 0.27, 0.3), 16, 24),
        ball((0, 0.58, -0.04), (0.23, 0.21, 0.22), 12, 20),
        tube(neck, [0.2, 0.135, 0.115, 0.115], 18, 14),
        tube(tail, [0.2, 0.135, 0.09, 0.062, 0.04, 0.02], 30, 12),
        # Cabeza: cráneo, hocico ancho, narices, cejas y mandíbula.
        ball((0, 1.0, -0.28), (0.15, 0.125, 0.155), 12, 18),
        ball((0, 0.965, -0.42), (0.118, 0.085, 0.13), 11, 18),
        ball((0, 0.92, -0.38), (0.115, 0.05, 0.15), 9, 16),
    ]
    for s in (-1, 1):
        parts += [ball((0.055 * s, 1.03, -0.5), (0.038, 0.032, 0.045), 7, 10),
                  tube([(0.045 * s, 1.095, -0.38), (0.105 * s, 1.11, -0.33), (0.155 * s, 1.08, -0.24)], [0.026, 0.036, 0.02], 8, 8),
                  # Muslos.
                  ball((0.2 * s, 0.34, 0.08), (0.12, 0.17, 0.17), 10, 14)]
    g = sculpt(parts, 0.0125, 5600, 5)
    y, z = g.v[:, 1], g.v[:, 2]
    c = skin_grade(g, d, 0.05, 1.1)
    tail_k = sstep(0.4, 1.0, z)
    c = mix(c, d["accent_color"], tail_k * 0.7)
    front = sstep(0.1, 0.0, np.abs(g.v[:, 0]) - 0.075) * (g.n[:, 2] < -0.25 if g.n is not None else (z < -0.05))
    snout = sstep(0.4, 0.55, -z) * 0.25
    g.paint(mix(c, light(d["body_color"], 0.3), snout), 0.15)
    g = m.skin = chisel(g, 240, 0.8, 0.24)
    tree = bvh(g)
    from mathutils import Vector

    # Placas del vientre, de la garganta a la barriga.
    for k in range(13):
        yy = 0.88 - 0.05 * k
        h, _, _, _ = tree.ray_cast(Vector((0, yy, -3 if yy < 0.8 else -0.3)), Vector((0, 0, 1)))
        if h is None:
            continue
        w = 0.07 + 0.105 * math.sin(math.pi * min(1, (k + 1) / 13)) ** 0.8
        b = ball((0, 0, 0), (w, 0.036, 0.034), 6, 14)
        b.v[:, 2] += (b.v[:, 0] ** 2) * 1.9
        col = mix(light(d["belly_color"], 0.2), dark(d["belly_color"], 0.18), k / 12)
        m.extras.append(facet(b.moved(np.array(h) + (0, 0, 0.004)).paint(mix(col, dark(col, 0.25), sstep(0.0, -0.03, b.v[:, 1])), 0.15)))
    # Púas del lomo: de la nuca a la punta de la cola.
    spine = [(0, 1.09, -0.2), (0, 1.0, -0.09), (0, 0.86, -0.03), (0, 0.76, 0.05), (0, 0.76, 0.2), (0, 0.66, 0.33), (0.01, 0.42, 0.45), (0.09, 0.24, 0.7), (0.24, 0.16, 0.9), (0.42, 0.18, 1.02)]
    sp = spline(np.array(spine), 19)
    for k, p in enumerate(sp):
        tan = sp[min(k + 1, 18)] - sp[max(k - 1, 0)]
        tan /= np.linalg.norm(tan)
        o = np.cross(np.cross(tan, Y3), tan)
        o /= np.linalg.norm(o)
        if o[1] < 0:
            o = -o
        size = (0.1 + 0.075 * math.sin(math.pi * min(1, k / 11))) * (1 if k < 12 else 1 - 0.09 * (k - 11))
        side = np.cross(tan, o)
        r_ = np.column_stack([tan, o, side])
        pl = extrude([(-0.42, -0.25), (0.42, -0.25), (0.5, 0.25), (0.62, 1.0), (0.05, 0.45)], 0.2, d["accent_color"], puff=0.05)
        pl.v = pl.v * size
        pl = place(pl, p - o * 0.02, r_)
        kk = np.clip((pl.v - p) @ o / size, 0, 1)
        m.extras.append(pl.paint(mix(d["accent_color"], mix(d["body_color"], d["cheek_color"], 0.7), sstep(0.35, 1.0, kk)), 0.2))
    # Cuernos grandes, los pequeños de las mejillas y las orejas membranosas.
    for s in (-1, 1):
        m.extras.append(horn([(0.085 * s, 1.09, -0.21), (0.14 * s, 1.2, -0.1), (0.19 * s, 1.27, 0.05), (0.17 * s, 1.4, 0.13)], [0.047, 0.042, 0.03, 0.004], 8, 26, 10, IRON_D, HORN, 0.12))
        m.extras.append(horn([(0.125 * s, 0.97, -0.22), (0.2 * s, 0.97, -0.13), (0.25 * s, 1.0, -0.04)], [0.03, 0.024, 0.003], 4, 12, 8, IRON_D, HORN, 0.1))
        m.extras.append(horn([(0.105 * s, 0.9, -0.3), (0.15 * s, 0.86, -0.24), (0.18 * s, 0.85, -0.17)], [0.022, 0.018, 0.003], 0, 8, 7, IRON_D, HORN, 0))
        m.extras += ear((0.14 * s, 1.03, -0.2), (0.31 * s, 1.1, -0.06), 0.055, d["body_color"], light(d["cheek_color"], 0.05), 0.4, 0.3)
        m.extras.append(ball((0.056 * s, 1.035, -0.542), (0.017, 0.012, 0.008), 5, 7).paint(dark(d["accent_color"], 0.5)))
    # Escamas en relieve por el lomo y los muslos.
    for k in range(44):
        a = rng.uniform(0.9, math.tau - 0.9)
        yy = rng.uniform(0.34, 0.68)
        o = np.array([math.sin(a), rng.uniform(0.0, 0.7), -math.cos(a)])
        h, nn, _, _ = tree.ray_cast(Vector(np.array([0, yy, 0.05]) + o * 2), Vector(-o))
        if h is None:
            continue
        nn = np.array(nn)
        r = rng.uniform(0.022, 0.04)
        m.extras.append(facet(ball(h, (r, r * 0.35, r * 1.2), 3, 6, axis=nn)).paint(mix(d["accent_color"], d["body_color"], rng.uniform(0.2, 0.7)), 0.25))
    # Punta de la cola: maza de cristal negro. Y cristales en el lomo.
    for o, h in (((0.6, 1, 0.1), 0.2), ((1, 0.3, 0.4), 0.15), ((0.2, 0.9, 0.8), 0.14), ((0.3, 0.7, -0.8), 0.13)):
        m.extras.append(crystal((0.54, 0.23, 1.04), o, h, h * 0.24, rng, True))
    for s in (-1, 1):
        m.extras += cluster(tree, (0, 0.55, 0.12), (0.8 * s, 0.75, 0.5), 0.15, rng, 5, True)
    # Brasas: la garganta por dentro y grietas del pecho.
    glow = []
    for s in (-1, 1):
        for y0, x0, ln in ((0.63, 0.17, 5), (0.5, 0.21, 5), (0.76, 0.1, 4)):
            pts = []
            for k in range(ln):
                h, _, _, _ = tree.ray_cast(Vector((s * (x0 + 0.017 * (k % 2)), y0 - 0.032 * k, -3 if y0 < 0.8 else -0.3)), Vector((0, 0, 1)))
                if h is not None:
                    pts.append(np.array(h) + (0, 0, -0.003))
            if len(pts) > 2:
                glow.append(tube(pts, [0.004] + [0.011] * (len(pts) - 2) + [0.003], len(pts) * 3, 5).paint(mix(EMBER, EMBER_L, 0.5)))
        glow.append(ball((0.056 * s, 1.036, -0.546), (0.009, 0.006, 0.006), 4, 6).paint(EMBER_L))
    m.pieces["Glow"] = (join(glow), (0, 0, 0))
    # Coraza de guerra: gola, hombreras, testera y silla con púas.
    a = [lathe([(0.2, -0.05), (0.205, 0.0), (0.165, 0.07), (0.15, 0.07)], 16, [IRON_L, IRON, IRON_D], (0, 0.68, -0.09), (0, 0.85, -0.45), gloss=0.6),
         hoop(0.205, 0.018, GOLD, (0, 0.665, -0.08), (0, 0.85, -0.45), 20, 6, 0.8)]
    for k in range(7):
        an = math.tau * k / 7
        x, up, z_ = basis(np.array([0, 0.85, -0.45]))
        o = x * math.cos(an) + z_ * math.sin(an)
        p = np.array([0, 0.665, -0.08]) + o * 0.2
        t = tube([p, p + o * 0.05, p + o * 0.11], [0.028, 0.02, 0.002], 4, 6)
        a.append(facet(t.paint(mix(IRON, light(IRON_L, 0.3), t.along), 0.8)))
    for s in (-1, 1):
        for i in range(3):
            o = np.array([s, 0.75 - 0.35 * i, 0.0])
            o /= np.linalg.norm(o)
            c0 = np.array([0.2 * s, 0.6 - 0.06 * i, -0.02]) + o * 0.045
            a.append(lathe([(0.115 - 0.01 * i, -0.02), (0.11 - 0.01 * i, 0.012), (0.06, 0.045), (0, 0.055)], 10, IRON_L if i % 2 else IRON, c0, o, gloss=0.6))
            a.append(hoop(0.113 - 0.01 * i, 0.009, GOLD, c0 - o * 0.008, o, 14, 5, 0.8))
        t = horn([(0.27 * s, 0.68, -0.02), (0.33 * s, 0.76, -0.02), (0.35 * s, 0.86, -0.05)], [0.034, 0.026, 0.003], 0, 7, 8, IRON, light(IRON_L, 0.3), 0)
        a.append(t)
    h, _, _, _ = tree.ray_cast(Vector((0, 3, -0.34)), Vector((0, -1, 0)))
    a.append(extrude([(-0.05, 0.1), (0.05, 0.1), (0.062, 0.02), (0.035, -0.09), (0, -0.13), (-0.035, -0.09), (-0.062, 0.02)], 0.022, IRON_L, np.array(h) + (0, 0.008, 0), rot(x=-72), gloss=0.6, puff=0.008))
    a.append(facet(ball(np.array(h) + (0, 0.025, 0.0), (0.024, 0.016, 0.032), 4, 7)).paint(RUBY, 0.95))
    m.pieces["Armor"] = (join(a), (0, 0, 0))
    # Alas y garras de delante.
    w = bat_wing(1.0, mix(d["cheek_color"], d["body_color"], 0.45), d["accent_color"], HORN, 3, 0.2)
    for k, (x, yy) in enumerate(((0.62, 0.37), (0.8, 0.33), (0.18, 0.26))):
        p = np.array([x, yy, 0.2 * x * x])
        t = tube([p, p + (0.01, 0.05, 0), p + (0.04, 0.1, 0.0)], [0.022, 0.016, 0.002], 4, 6)
        w = join([w, t.paint(HORN, 0.5)])
    r, pr, l, pl_ = two(place(w, (0, 0, 0), rot(y=-14, z=16), 1.3), (0.14, 0.66, 0.1))
    m.pieces["WingR"], m.pieces["WingL"] = (r, pr), (l, pl_)
    claws = [((0.02 + 0.03 * q, -0.17, -0.19), (0.05 * q, -0.75, -0.6), 0.016, 0.065) for q in (-1, 0, 1)]
    ar = arm_geo([(0, 0, 0), (0.05, -0.09, 0.0), (0.05, -0.15, -0.09), (0.02, -0.15, -0.17)], [0.062, 0.05, 0.04, 0.045], d["body_color"], d["accent_color"], claws, 0.0125, 500, planes=36)
    r, pr, l, pl_ = two(ar, (0.21, 0.55, -0.12))
    m.pieces["ArmR"], m.pieces["ArmL"] = (r, pr), (l, pl_)
    m.eyes = [((-0.088, 1.045, -0.365), 1.0), ((0.088, 1.045, -0.365), 1.0)]
    m.mouth = {"y": 0.95, "w": 0.09, "h": 0.032, "curl": 0.9}
    for x, wd, ln in ((-0.066, 0.012, 0.042), (-0.034, 0.009, 0.026), (0.034, 0.009, 0.026), (0.066, 0.012, 0.042)):
        p, _ = on_skin(tree, x, 0.945)
        m.teeth.append(fang((x, 0.956, p[2] - 0.004), wd, ln))
    m.cheeks = None
    m.lid = dark(d["body_color"], 0.28)
    m.ao = 0.55
    m.leg = foot_leg(0.3, 0.09, 0.1, 0.23, d["body_color"], d["accent_color"], HORN, claws=True)
    m.hips = [(-0.21, 0.31, 0.06), (0.21, 0.31, 0.06)]
    m.hit = ((0, 0.6, -0.03), 0.46)
    return m


SPECIES = {f.__name__: f for f in (grumo, carcoma, sapo, ariete, calabomba, murcigordo, trol, gelaton, caracolosa, dragon)}

# --- Retratos --------------------------------------------------------------------------------


def portrait(path: Path, extra, size):
    """El bicho de tres cuartos sobre transparente: entero (el aviso) y su cara (el marcador)."""
    import bpy
    from mathutils import Vector
    from PIL import Image
    from scipy import ndimage as ndi

    sc = bpy.context.scene
    turn = bpy.data.objects.new("turn", None)
    sc.collection.objects.link(turn)
    raw = path.with_name(path.stem + "_raw.png")
    sc.render.film_transparent = True
    preview(raw, extra, size, turns=(24,))
    cam = sc.camera
    pts = [c.matrix_world @ Vector(q) for c in sc.objects if c.name.startswith("c") and c.type == "MESH" for q in c.bound_box]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    mid = (lo + hi) / 2
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = max(hi.x - lo.x, hi.z - lo.z) * 1.12
    cam.location = (mid.x, mid.y - 20 * size, mid.z + 20 * size * math.tan(math.radians(12)))
    cam.data.clip_end = 200
    sc.render.resolution_x = sc.render.resolution_y = 512
    sc.cycles.samples = 24
    sc.render.filepath = str(raw)
    bpy.ops.render.render(write_still=True)
    im = Image.open(raw).convert("RGBA")
    im = im.crop(im.getbbox())
    raw.unlink()
    for px, tag, head in ((256, "", 1.0), (128, "_small", 0.72)):
        # En pequeño, sólo de medio cuerpo para arriba: lo que importa es la cara. El juego los reduce al
        # tamaño justo de pantalla (`GameIcons.fit`).
        cut = im.crop((0, 0, im.width, int(im.height * head)))
        if tag:
            wide = min(cut.width, int(cut.height * 1.3))
            x0 = (cut.width - wide) // 2
            cut = cut.crop((x0, 0, x0 + wide, cut.height))
        ink = max(2, round(px * 0.028))
        k = (px - 2 * ink) / max(cut.size)
        cut = cut.resize((max(1, round(cut.width * k)), max(1, round(cut.height * k))), Image.LANCZOS)
        a = np.pad(np.asarray(cut).astype(float), ((ink, ink), (ink, ink), (0, 0)))
        body = a[..., 3:] / 255
        # Borde oscuro como el de los iconos (`tools/icons`): la silueta engordada.
        ring = np.clip(ink + 0.5 - ndi.distance_transform_edt(a[..., 3] < 128), 0, 1)[..., None]
        col = np.clip((a[..., :3] - 128) * 1.12 + 138, 0, 255)
        out = np.concatenate([col * body + np.array([20, 14, 42]) * (1 - body), np.maximum(body, ring) * 255], -1)
        ICONS.mkdir(parents=True, exist_ok=True)
        Image.fromarray((out + 0.5).astype(np.uint8)).save(ICONS / f"{path.stem}{tag}.png")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("species", nargs="*", default=[])
    ap.add_argument("--preview", type=Path)
    ap.add_argument("--blend", type=Path)
    ap.add_argument("--portraits", action="store_true")
    args = ap.parse_args()
    if args.portraits:
        import tempfile

        args.preview, args.shoot = Path(tempfile.mkdtemp()), portrait
    for sp in args.species or list(SPECIES):
        C.build(sp, args, SPECIES, DATA, OUT)
