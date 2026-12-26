"""Bichos del valle, modelados en Blender -> game/critters/models/<especie>.glb

    python tools/blender/critters.py [especie ...] [--preview CARPETA] [--blend CARPETA]

Hace falta `pip install bpy` (Blender como módulo de Python). Colores, tamaño y radio de los ojos
salen de `game/data/critters/<especie>.tres`: tras cambiarlos allí, volver a ejecutar esto.
Cada .glb trae: Body, Mouth (con la forma «Open»), Tongue, Teeth, Leg, Stalk, Lid (párpado),
Xray (esqueleto) y los anclajes Eye0/Eye1 (su escala es el radio), MouthAt y Hip0..3.
Los usa `critters/critter_rig.gd`.
"""

import argparse
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import (  # noqa: E402
    ROOT, Geo, anchor, bake_object, ball, basis, bvh, chisel, dark, decimate, export, facet, join, light, mix,
    new_scene, normals, on_skin, preview, read_tres, rgb, sculpt, shade, spline, sstep, tube,
)

DATA = ROOT / "game/data/critters"
OUT = ROOT / "game/critters/models"

MOUTH = rgb("#3a1026")
MOUTH_IN = rgb("#8a2444")
TONGUE = rgb("#ff6f9a")
TOOTH = rgb("#f3e6c4")
BONE = rgb("#f4f1e6")
SOCKET = rgb("#1d1424")
# Los cristales del valle: les brotan a todos los que viven al pie del Cristal Madre.
CRYSTAL_D, CRYSTAL_M, CRYSTAL_L = rgb("#2f5fae"), rgb("#5fb0dc"), rgb("#d4f3fb")
VIOLET_D, VIOLET_M, VIOLET_L = rgb("#4c35a0"), rgb("#9a74ea"), rgb("#ead9ff")
MOSS_D, MOSS_L = rgb("#2f7d3a"), rgb("#6cc152")


class Model:
    """Lo que devuelve cada especie, en unidades de su tamaño (alto ~ 1)."""

    def __init__(self):
        self.skin = None  # la piel esculpida (para apoyar cara, dientes y manchas)
        self.extras = []  # hojas, pelo, cuernos...
        self.eyes = []  # [(posición, factor del radio)]
        self.mouth = {}  # x, y, w, h, curl
        self.teeth = []
        self.leg = None
        self.hips = []
        self.stalk = None
        self.lid = None  # color del párpado
        self.cheeks = None  # (x, y, r)
        self.ao = 0.62
        # Piezas sueltas que mueve el juego (alas, brazos, armadura, brasas): {nombre: (Geo, dónde)}.
        self.pieces = {}
        self.hit = None  # (centro, radio) del golpe; sin él lo pone el juego según la forma
        self.stalk_len = 0.3


def cheeks(g: Geo, d, x, y, r):
    """Colorete difuminado en la piel, a los dos lados de la cara."""
    tree = bvh(g)
    for side in (-1, 1):
        p, _ = on_skin(tree, x * side, y)
        k = (1.0 - sstep(r * 0.5, r * 1.3, np.linalg.norm(g.v - p, axis=1))) * 0.8
        g.c = mix(g.c, d["cheek_color"], k)


def spot(tree, at, out, r, color, lift=0.25, gloss=0.3):
    """Lunar en relieve apoyado en la piel, donde un rayo desde fuera (`out`) la toca."""
    from mathutils import Vector

    o = np.asarray(out, float)
    o = o / np.linalg.norm(o)
    hit, n, _, _ = tree.ray_cast(Vector(np.asarray(at) + o * 3.0), Vector(-o))
    if hit is None:
        return None
    if n.dot(Vector(o)) < 0:
        n = -n
    return ball(hit, (r, r * lift, r), 5, 9, axis=np.array(n)).paint(color, gloss)


def crystal(at, axis, h, r, rng, violet=False) -> Geo:
    """Punta de cristal de caras planas, como los brotes del valle, hincada en la piel."""
    at, ax = np.asarray(at, float), np.asarray(axis, float)
    x, y, z = basis(ax)
    n, v = 5, []
    turn = rng.uniform(0, math.tau)
    wide = rng.uniform(0.85, 1.12, n)
    for t, k in ((-0.25, 0.8), (0.62, 1.0)):
        for j in range(n):
            a = turn + math.tau * j / n
            up = h * (t + (rng.uniform(-0.1, 0.08) if t > 0 else 0.0))
            v.append(at + y * up + (x * math.cos(a) + z * math.sin(a)) * r * k * wide[j])
    v.append(at + y * h + x * r * 0.15)
    f = [(j, (j + 1) % n, n + (j + 1) % n, n + j) for j in range(n)]
    f += [(n + j, n + (j + 1) % n, 2 * n) for j in range(n)]
    g = Geo(v, f)
    lo, md, hi = (VIOLET_D, VIOLET_M, VIOLET_L) if violet else (CRYSTAL_D, CRYSTAL_M, CRYSTAL_L)
    g = facet(g)
    k = np.clip((g.v - at) @ y / h, 0, 1)
    # Cada cara con su tono, como `shard.gdshader`: las que miran arriba, claras.
    face = 0.5 + 0.5 * (g.n @ np.array([-0.45, 0.8, -0.4]))
    g.paint(mix(mix(lo, md, sstep(0.0, 0.6, k)), hi, sstep(0.35, 1.0, k * 0.45 + face * 0.65)), 0.8)
    return g


def cluster(tree, at, out, size, rng, n=4, violet=False):
    """Racimo de cristales donde un rayo desde fuera (`out`) toca la piel."""
    from mathutils import Vector

    o = np.asarray(out, float)
    o = o / np.linalg.norm(o)
    hit, _, _, _ = tree.ray_cast(Vector(np.asarray(at, float) + o * 3.0), Vector(-o))
    if hit is None:
        return []
    hit = np.array(hit)
    x, _, z = basis(o)
    parts = [crystal(hit, o + x * 0.12, size, size * 0.2, rng, violet)]
    for k in range(n - 1):
        a = math.tau * (k + rng.uniform(-0.2, 0.2)) / (n - 1)
        d = x * math.cos(a) + z * math.sin(a)
        s = size * rng.uniform(0.42, 0.7)
        parts.append(crystal(hit + d * size * 0.17, o + d * 0.75, s, s * 0.22, rng, violet))
    return parts


# --- Especies --------------------------------------------------------------------------------


def gelatin(d, eye):
    """Gominola que se derrite: falda de gotas, brazos muñón y un rizo que tiembla en la cima."""
    m = Model()
    parts = [
        ball((0, 0.40, 0), (0.41, 0.42, 0.39), 14, 22),
        ball((0, 0.13, 0), (0.475, 0.19, 0.45), 10, 22),
        tube([(0, 0.7, 0), (0.0, 0.86, 0.03), (0.07, 0.98, 0.04), (0.17, 1.0, 0.02)],
             [0.2, 0.1, 0.065, 0.045], 10, 10),
        ball((0.2, 0.965, 0.01), 0.07, 8, 10),
    ]
    rng = np.random.default_rng(4)
    for k in range(9):
        a = math.tau * (k + 0.3) / 9
        r = rng.uniform(0.09, 0.14)
        parts.append(ball((math.sin(a) * 0.42, 0.05, -math.cos(a) * 0.4), (r, r * 0.62, r), 8, 10))
    for s in (-1, 1):
        parts.append(tube([(0.33 * s, 0.36, -0.08), (0.47 * s, 0.33, -0.13), (0.54 * s, 0.25, -0.16)],
                          [0.09, 0.075, 0.06], 6, 8))
    g = sculpt(parts, 0.022, 2300, 8, cut_floor=0.0)
    y = g.v[:, 1]
    c = mix(dark(d["accent_color"], 0.1), d["body_color"], sstep(0.0, 0.32, y))
    c = mix(c, light(d["body_color"], 0.45), sstep(0.5, 1.0, y))
    belly = 1 - sstep(0.6, 1.0, np.hypot(g.v[:, 0] / 0.32, (y - 0.24) / 0.25))
    c = mix(c, d["belly_color"], belly * sstep(0.1, 0.3, -g.v[:, 2]) * 0.85)
    g.paint(c, 0.35, sstep(0.72, 1.0, y) * 0.9)
    g = m.skin = chisel(g, 105, 0.7, 0.16)
    tree = bvh(g)
    # Burbujas atrapadas en la gelatina.
    for k in range(11):
        a = rng.uniform(0.7, math.tau - 0.7)
        yy = rng.uniform(0.2, 0.68)
        b = spot(tree, (0, yy, 0), (math.sin(a), 0.1, -math.cos(a)), rng.uniform(0.018, 0.045),
                 light(d["body_color"], 0.3), 0.3, 0.3)
        m.extras.append(b)
    # Cristales tragados que ya asoman.
    for at, out, s, n in (((0, 0.6, 0), (0.85, 0.8, 0.1), 0.26, 5), ((0, 0.34, 0), (-0.75, 0.5, 0.55), 0.2, 4)):
        m.extras += cluster(tree, at, out, s, rng, n)
    m.eyes = [((-0.17, 0.62, -0.225), 1.0), ((0.18, 0.6, -0.235), 0.88)]
    m.mouth = {"y": 0.36, "w": 0.145, "h": 0.075, "curl": 0.35}
    m.cheeks = (0.29, 0.4, 0.065)
    m.lid = mix(d["body_color"], d["accent_color"], 0.35)
    return m


def dienton(d, eye):
    """Zanahoria con surcos, penacho de hojas, bracitos de raíz y dos paletas."""
    m = Model()
    prof = spline([(0.0, 0.07), (0.06, 0.12), (0.2, 0.2), (0.42, 0.275), (0.66, 0.325),
                   (0.84, 0.32), (0.95, 0.25), (0.985, 0.12), (0.955, 0.0)], 44)
    n = 40
    v = [[0, prof[0][0] - 0.0, 0]]
    rng = np.random.default_rng(8)
    grooves = [(rng.uniform(0.14, 0.9), rng.uniform(0, math.tau), rng.uniform(0.5, 1.3))
               for _ in range(26)]
    for h, r in prof[1:-1]:
        for j in range(n):
            a = math.tau * j / n
            rr = r * (1 + 0.025 * math.sin(3 * a + h * 5))
            for gy, ga, gw in grooves:
                da = abs((a - ga + math.pi) % math.tau - math.pi)
                if da < gw:
                    rr -= 0.02 * math.exp(-(((h - gy) / 0.014) ** 2)) * (1 - (da / gw) ** 2)
            bend = 0.03 * math.sin(h * 3.0)
            v.append([math.sin(a) * rr + bend, h, -math.cos(a) * rr])
    v.append([0.03 * math.sin(2.9), prof[-1][0], 0])
    from kit import _ring_faces

    g = Geo(v, _ring_faces(len(prof) - 2, n))
    fine = bvh(g)
    g = decimate(g, 2000)
    yy = g.v[:, 1]
    c = mix(d["body_color"], d["belly_color"], 1 - sstep(0.0, 0.42, yy))
    c = mix(c, dark(d["body_color"], 0.12) * np.array([1, 0.86, 0.8]), sstep(0.8, 0.97, yy))
    # Surcos más oscuros.
    depth = np.zeros(len(g.v))
    ang = np.arctan2(g.v[:, 0], -g.v[:, 2]) % math.tau
    for gy, ga, gw in grooves:
        da = np.abs((ang - ga + math.pi) % math.tau - math.pi)
        depth = np.maximum(depth, np.exp(-(((yy - gy) / 0.016) ** 2)) * np.clip(1 - (da / gw) ** 2, 0, 1))
    c = mix(c, dark(d["body_color"], 0.45) * np.array([1, 0.8, 0.7]), depth * 0.6)
    # Musgo en los hombros.
    moss = sstep(0.8, 0.93, yy + 0.05 * np.sin(ang * 5.0) + 0.03 * np.sin(ang * 11.0 + 1.0))
    c = mix(c, mix(MOSS_D, MOSS_L, sstep(0.86, 1.0, yy)), moss * 0.9)
    g.paint(c, 0.0)
    g = m.skin = chisel(g, 95, 0.75, 0.2)
    leaf = d["accent_color"]
    for k in range(7):
        a = math.tau * k / 7 + 0.35
        out = np.array([math.cos(a), 0, math.sin(a)])
        ln = rng.uniform(0.3, 0.42) * (1.15 if k % 2 else 0.9)
        pts = [np.array([0.03, 0.94, 0]) + out * 0.03,
               np.array([0.03, 0.94 + ln * 0.55, 0]) + out * 0.09,
               np.array([0.03, 0.94 + ln * 0.9, 0]) + out * 0.2,
               np.array([0.03, 0.94 + ln * 0.95, 0]) + out * 0.31]
        s = tube(pts, [0.022, 0.017, 0.012, 0.006], 7, 5)
        s.paint(mix(dark(leaf, 0.35), light(leaf, 0.2), s.along), 0.15, s.along**1.5)
        m.extras.append(s)
        mid = spline(pts, 9)
        for q in range(2, 9):
            t = q / 8
            side = np.cross(mid[q] - mid[q - 1], out + 0.001)
            side = np.cross(UP3, out) if np.linalg.norm(side) < 1e-6 else side / np.linalg.norm(side)
            fwd = (mid[q] - mid[q - 1]) / np.linalg.norm(mid[q] - mid[q - 1])
            for s_ in ((-1, 1) if q < 8 else (0,)):
                ax = side * s_ * 0.9 + fwd * 0.8
                ax = ax / np.linalg.norm(ax)
                L = 0.1 * (1.15 - 0.45 * t)
                lf = tube([mid[q], mid[q] + ax * L * 0.5, mid[q] + ax * L], [0.01, 0.03, 0.004],
                          4, 5, 0.3, hint=np.cross(side, fwd) + 0.001)
                lf.paint(mix(leaf, light(leaf, 0.4), lf.along * 0.8), 0.15, t**1.3)
                m.extras.append(facet(lf))
    m.extras += cluster(fine, (0, 0.78, 0), (-1.0, 0.7, -0.05), 0.24, rng, 5)
    m.extras += cluster(fine, (0, 0.5, 0), (0.6, 0.35, 0.8), 0.17, rng, 4)
    # Brazos y punta de raíz.
    for s in (-1, 1):
        arm = tube([(0.27 * s, 0.5, -0.02), (0.38 * s, 0.45, -0.05), (0.43 * s, 0.35, -0.12),
                    (0.4 * s, 0.29, -0.19)], [0.05, 0.036, 0.03, 0.018], 9, 7)
        arm.paint(mix(d["body_color"], light(d["belly_color"], 0.1), arm.along), 0.0)
        m.extras.append(facet(arm))
        for q in (-1, 1):
            t = tube([(0.42 * s, 0.34, -0.13), (0.45 * s, 0.29 + 0.03 * q, -0.18 - 0.02 * q),
                      (0.455 * s, 0.25 + 0.05 * q, -0.21)], [0.02, 0.013, 0.005], 4, 5)
            m.extras.append(t.paint(light(d["belly_color"], 0.1), 0.2))
    m.eyes = [((-0.125, 0.8, -0.235), 1.0), ((0.135, 0.765, -0.25), 0.8)]
    m.mouth = {"y": 0.575, "w": 0.15, "h": 0.085, "curl": 0.25}
    tree = fine
    for s, w, ln in ((-1, 0.043, 0.115), (1, 0.043, 0.105)):
        p, _ = on_skin(tree, 0.046 * s, 0.565)
        m.teeth.append(tooth(p + np.array([0, -ln * 0.35, -0.022]), w, ln, 0.022))
    m.cheeks = (0.235, 0.6, 0.055)
    m.lid = dark(d["body_color"], 0.12)
    fc = dark(d["accent_color"], 0.15)
    m.leg = foot_leg(0.13, 0.036, 0.06, 0.17, dark(fc, 0.2), light(fc, 0.12), light(fc, 0.35))
    m.hips = [(-0.12, 0.13, 0.0), (0.12, 0.13, 0.0)]
    return m


UP3 = np.array([0.0, 1.0, 0.0])


def pelusin(d, eye):
    """Pompón de mechones peinados con remolino, orejas blandas y cuatro patitas con almohadilla."""
    m = Model()
    c0 = np.array([0, 0.5, 0])
    core = ball(c0, (0.3, 0.29, 0.29), 14, 20)
    core.paint(mix(dark(d["accent_color"], 0.15), d["body_color"], 0.35), 0.0)
    # La cara: hocico claro que asoma entre el pelo.
    face = ball((0, 0.45, -0.13), (0.215, 0.19, 0.2), 14, 22)
    face.paint(mix(d["belly_color"], d["body_color"], 0.12), 0.1)
    m.skin = join([core, chisel(face, 40, 0.6, 0.12)])
    rng = np.random.default_rng(12)
    n = 120
    for k in range(n):
        y = 1 - 2 * (k + 0.5) / n
        ring = math.sqrt(1 - y * y)
        a = k * 2.39996
        di = np.array([math.cos(a) * ring, y, math.sin(a) * ring])
        if di[2] < -0.42 and -0.75 < y < 0.42 and abs(di[0]) < 0.72:
            continue
        if y < -0.88:
            continue
        ln = rng.uniform(0.2, 0.29) * (1.25 if y > 0.75 else 1.0)
        # Cae por su peso, se peina hacia atrás y gira en la coronilla.
        side = np.cross(di, UP3)
        comb = np.array([0, -0.85, 0.35]) * (1 - max(y, 0)) + side * 0.35 + rng.normal(size=3) * 0.12
        p0 = c0 + di * 0.25
        p1 = c0 + di * (0.29 + ln * 0.45)
        p2 = p1 + (di * 0.45 + comb * 0.75) * ln * 0.75
        # Mechones anchos en punta, como las ramas de los abetos del valle.
        t = tube([p0, p1, p2], [0.085, 0.088, 0.004], 4, 4, 0.42, hint=di)
        tip = light(d["body_color"], 0.28 if k % 4 else 0.5)
        root = mix(d["accent_color"], d["body_color"], 0.25 + 0.3 * rng.random())
        t.paint(mix(root, tip, sstep(0.15, 1.0, t.along)), 0.0, sstep(0.5, 1, t.along) * 0.35)
        t = facet(t)
        nn = t.v - c0
        nn = nn / np.linalg.norm(nn, axis=1)[:, None]
        t.n = nn * 0.45 + t.n * 0.55
        t.n /= np.linalg.norm(t.n, axis=1)[:, None]
        m.extras.append(t)
    # Orejas redondas y blandas.
    for s in (-1, 1):
        ax = np.array([0.55 * s, 1, 0.1])
        at = np.array([0.225 * s, 0.86, 0.0])
        e = ball(at, (0.11, 0.17, 0.05), 8, 12, axis=ax).paint(d["accent_color"], 0.0)
        e.sway = sstep(0.72, 0.95, e.v[:, 1]) * 0.6
        i = ball(at + np.array([0, -0.005, -0.028]), (0.072, 0.125, 0.034), 7, 10, axis=ax)
        i.paint(light(d["cheek_color"], 0.45), 0.0, sstep(0.72, 0.95, i.v[:, 1]) * 0.6)
        m.extras += [e, i]
    # Copete de cristales violeta.
    m.extras += [crystal((x, 0.84, 0.02), (x * 2.2, 1.0, 0.12), h, h * 0.2, rng, True)
                 for x, h in ((0.0, 0.27), (-0.085, 0.19), (0.08, 0.17))]
    # Rabito.
    m.extras.append(ball((0, 0.42, 0.36), 0.085, 7, 9).paint(light(d["belly_color"], 0.3), 0.0))
    m.eyes = [((-0.105, 0.6, -0.205), 1.0), ((0.105, 0.605, -0.205), 1.0)]
    m.mouth = {"y": 0.385, "w": 0.085, "h": 0.055, "curl": 0.45}
    p, _ = on_skin(bvh(m.skin), 0.02, 0.38)
    m.teeth.append(tooth(p + np.array([0, -0.022, -0.012]), 0.024, 0.055, 0.015))
    m.cheeks = (0.165, 0.42, 0.045)
    m.lid = mix(d["accent_color"], d["body_color"], 0.4)
    m.ao = 0.42
    a = d["accent_color"]
    m.leg = foot_leg(0.24, 0.042, 0.055, 0.12, dark(a, 0.1), a, light(d["body_color"], 0.5))
    m.hips = [(-0.13, 0.26, -0.1), (0.13, 0.26, -0.1), (-0.13, 0.26, 0.12), (0.13, 0.26, 0.12)]
    return m


def babosin(d, eye):
    """Babosa de verdad: manto, falda ondulada, cola en punta, lunares en relieve y antenas."""
    m = Model()
    parts = [
        tube([(0, 0.05, 0.86), (0, 0.09, 0.66), (0, 0.17, 0.38), (0, 0.22, 0.08), (0, 0.22, -0.2),
              (0, 0.3, -0.42), (0, 0.42, -0.5)],
             [0.035, 0.09, 0.17, 0.225, 0.215, 0.185, 0.17], 22, 16),
        ball((0, 0.43, -0.5), (0.215, 0.2, 0.2), 10, 16),
        ball((0, 0.035, 0.14), (0.27, 0.05, 0.7), 8, 24),
        # Manto: la joroba lisa detrás de la cabeza.
        ball((0, 0.3, 0.0), (0.225, 0.19, 0.3), 10, 16),
    ]
    # Falda ondulada alrededor del pie.
    for k in range(30):
        a = math.tau * k / 30
        z = 0.14 - math.cos(a) * 0.68
        w = 0.25 * math.sqrt(max(0.0, 1 - ((z - 0.14) / 0.7) ** 2))
        r = 0.055 + 0.018 * math.cos(k * math.pi)
        parts.append(ball((math.copysign(w, math.sin(a)), 0.035, z),
                          (r * 1.2, r * 0.75, r * 1.1), 6, 8))
    g = sculpt(parts, 0.02, 2300, 5, cut_floor=0.0)
    y, z = g.v[:, 1], g.v[:, 2]
    c = mix(d["body_color"], light(d["body_color"], 0.3), sstep(0.3, 0.6, y))
    c = mix(d["accent_color"], c, sstep(0.03, 0.12, y))
    throat = (1 - sstep(0.1, 0.17, np.abs(g.v[:, 0]))) * sstep(0.3, 0.5, -z) * (1 - sstep(0.4, 0.52, y))
    c = mix(c, d["belly_color"], throat)
    back = np.exp(-((g.v[:, 0] / 0.1) ** 2)) * sstep(0.2, 0.3, y) * sstep(-0.35, -0.1, z)
    c = mix(c, mix(d["body_color"], d["accent_color"], 0.45), back * 0.7)
    g.paint(c, 0.3, 0.0)
    g = m.skin = chisel(g, 100, 0.7, 0.18)
    tree = bvh(g)
    rng = np.random.default_rng(3)
    for k in range(13):
        zz = -0.22 + 0.075 * k + rng.uniform(-0.02, 0.02)
        s = -1 if k % 2 else 1
        out = np.array([s * rng.uniform(0.25, 1.1), 1.0, 0.0])
        r = rng.uniform(0.035, 0.06) * (1 - 0.45 * k / 13)
        m.extras.append(spot(tree, (0, 0.2 - 0.12 * max(0, zz), zz), out, r, d["accent_color"], 0.4, 0.2))
    # La casa a cuestas: una geoda abierta con sus cristales.
    for at, out, s, n in (((0, 0.3, 0.02), (0.1, 1.0, 0.15), 0.36, 6), ((0, 0.25, 0.3), (-0.15, 1.0, 0.5), 0.22, 4),
                          ((0, 0.3, -0.12), (-0.55, 1.0, -0.1), 0.2, 4)):
        m.extras += cluster(tree, at, out, s, rng, n, True)
    m.eyes = [((-0.1, 0.56, -0.5), 1.0), ((0.1, 0.56, -0.5), 0.92)]
    ln = 0.3
    st = tube([(0, -0.05, 0), (0, ln * 0.35, 0), (0, ln * 0.75, 0), (0, ln, 0)],
              [0.06, 0.04, 0.034, 0.05], 8, 8)
    m.stalk = st.paint(mix(d["body_color"], light(d["body_color"], 0.35), st.along), 0.15)
    m.mouth = {"y": 0.4, "w": 0.105, "h": 0.05, "curl": 0.4}
    m.cheeks = (0.145, 0.43, 0.04)
    m.lid = mix(d["body_color"], d["accent_color"], 0.4)
    # Tentáculos cortos junto a la boca.
    for s in (-1, 1):
        t = tube([(0.09 * s, 0.31, -0.64), (0.12 * s, 0.27, -0.72), (0.14 * s, 0.27, -0.77)],
                 [0.035, 0.026, 0.024], 5, 7)
        m.extras.append(t.paint(mix(d["body_color"], d["accent_color"], t.along), 0.15, t.along * 0.4))
    return m


def ciclope(d, eye):
    """Barrigón de un ojo: cuernos con anillos, cejota, brazos con garras, cola y colmillos."""
    m = Model()
    parts = [
        ball((0, 0.62, 0), (0.345, 0.32, 0.31), 14, 22),
        ball((0, 0.42, -0.01), (0.37, 0.24, 0.34), 12, 22),
        # Ceja: un rodete encima del ojo.
        tube([(-0.25, 0.76, -0.2), (-0.13, 0.875, -0.245), (0.0, 0.905, -0.255), (0.13, 0.875, -0.245),
              (0.25, 0.76, -0.2)], [0.04, 0.06, 0.066, 0.06, 0.04], 14, 10),
        tube([(0, 0.34, 0.26), (0, 0.28, 0.42), (0.02, 0.34, 0.54), (0.03, 0.44, 0.58)],
             [0.12, 0.07, 0.045, 0.03], 10, 9),
    ]
    for s in (-1, 1):
        parts.append(tube([(0.3 * s, 0.5, -0.02), (0.42 * s, 0.44, -0.05), (0.47 * s, 0.33, -0.12),
                           (0.45 * s, 0.26, -0.19)], [0.075, 0.055, 0.048, 0.058], 9, 9))
    g = sculpt(parts, 0.021, 2500, 6)
    y = g.v[:, 1]
    c = mix(dark(d["body_color"], 0.25), d["body_color"], sstep(0.18, 0.5, y))
    c = mix(c, light(d["body_color"], 0.22), sstep(0.65, 0.95, y))
    belly = 1 - sstep(0.75, 1.0, np.hypot(g.v[:, 0] / 0.26, (y - 0.33) / 0.2))
    c = mix(c, d["belly_color"], belly * sstep(0.12, 0.2, -g.v[:, 2]))
    g.paint(c, 0.0)
    g = m.skin = chisel(g, 110, 0.75, 0.2)
    tree = bvh(g)
    rng = np.random.default_rng(21)
    deep = mix(d["body_color"], rgb("#2a43a7"), 0.65)
    for k in range(15):
        a = rng.uniform(1.0, math.tau - 1.0)
        out = np.array([math.sin(a), rng.uniform(-0.1, 1.1), -math.cos(a)])
        m.extras.append(spot(tree, (0, 0.58, 0), out, rng.uniform(0.025, 0.06), deep, 0.22, 0.0))
    for at, out, s, n in (((0, 0.6, 0), (0.95, 0.75, 0.15), 0.25, 5), ((0, 0.6, 0), (-0.3, 0.6, 1.0), 0.24, 5)):
        m.extras += cluster(tree, at, out, s, rng, n)
    horn = light(d["belly_color"], 0.35)
    for s, k in ((1, 1.0), (-1, 0.72)):
        pts = [(0.15 * s, 0.84, 0.0), (0.225 * s, 0.84 + 0.12 * k, 0.0),
               (0.25 * s, 0.84 + 0.23 * k, -0.02), (0.2 * s, 0.84 + 0.33 * k, -0.05)]
        t = tube(pts, [0.068 * k**0.5, 0.055 * k**0.5, 0.036, 0.006], 17, 9)
        rings = 0.5 + 0.5 * np.cos(t.along * math.tau * 5)
        ctr = spline(np.array(pts), 17)
        idx = np.clip((t.along * 16).round().astype(int), 0, 16)
        t.v = ctr[idx] + (t.v - ctr[idx]) * (1 + 0.1 * rings * (1 - t.along))[:, None]
        t.paint(mix(mix(horn, dark(d["belly_color"], 0.45), 0.55 * (1 - rings)), light(horn, 0.4), t.along**2), 0.15)
        m.extras.append(facet(t))
    claw = d["accent_color"]
    for s in (-1, 1):
        for q in (-1, 0, 1):
            p = np.array([0.45 * s + 0.03 * q, 0.235, -0.205 - 0.012 * (1 - abs(q))])
            t = tube([p, p + (0.006 * q, -0.03, -0.025), p + (0.0, -0.06, -0.03)], [0.022, 0.017, 0.004], 4, 6)
            m.extras.append(t.paint(claw, 0.6))
    # Borla de la cola.
    for k in range(9):
        a = math.tau * k / 9
        o = np.array([math.cos(a) * 0.5, 1.0, math.sin(a) * 0.5 + 0.3])
        p = np.array([0.03, 0.43, 0.58])
        t = tube([p, p + o * 0.06, p + o * 0.13 * np.array([0.7, 1, 0.7])], [0.03, 0.035, 0.004], 4, 5)
        m.extras.append(t.paint(mix(deep, d["body_color"], t.along), 0.0, t.along * 0.5))
    m.eyes = [((0.0, 0.655, -0.15), 1.0)]
    m.mouth = {"y": 0.37, "w": 0.2, "h": 0.085, "curl": 0.3}
    for x, w, ln in ((-0.115, 0.022, 0.06), (-0.045, 0.02, 0.04), (0.03, 0.02, 0.04), (0.12, 0.026, 0.075)):
        p, _ = on_skin(tree, x, 0.37)
        top = 0.37 + 0.3 * 0.085 * (x / 0.2) ** 2
        m.teeth.append(fang((p[0], top + 0.012, p[2] - 0.008), w, ln))
    m.cheeks = (0.275, 0.42, 0.05)
    m.lid = mix(d["body_color"], deep, 0.35)
    m.leg = foot_leg(0.26, 0.05, 0.075, 0.17, d["body_color"], dark(d["body_color"], 0.1), claw, claws=True)
    m.hips = [(-0.15, 0.26, 0.0), (0.15, 0.26, 0.0)]
    return m


SPECIES = {"gelatin": gelatin, "dienton": dienton, "pelusin": pelusin, "babosin": babosin,
           "ciclope": ciclope}


# --- Piezas comunes ---------------------------------------------------------------------------


def tooth(at, w, ln, th) -> Geo:
    """Paleta redondeada."""
    g = ball((0, 0, 0), 1.0, 8, 12)
    g.v = np.sign(g.v) * np.abs(g.v) ** 0.55 * np.array([w, ln * 0.5, th])
    y = g.v[:, 1] / ln + 0.5
    return g.moved(at).paint(mix(TOOTH, rgb("#e8d3a4"), sstep(0.6, 1.0, y) * 0.6), 0.9)


def fang(at, w, ln) -> Geo:
    at = np.asarray(at)
    t = tube([at, at + (0, -ln * 0.5, -0.008), at + (0, -ln, -0.004)], [w, w * 0.8, w * 0.15], 5, 7)
    return t.paint(mix(rgb("#e8d3a4"), TOOTH, sstep(0, 0.4, t.along)), 0.9)


def foot_leg(ln, r, fw, fl, col, foot, pad, claws=False) -> Geo:
    """Pata que cuelga de la cadera (el origen) con un pie de tres dedos hacia -Z."""
    parts = [
        tube([(0, 0.04, 0), (0, -ln * 0.5, 0.012), (0, -ln + 0.035, 0)], [r * 1.25, r, r * 0.95], 6, 9),
        ball((0, -ln + 0.036, -fl * 0.2), (fw * 0.85, 0.036, fl * 0.5), 7, 11),
    ]
    toes = []
    for q in (-1, 0, 1):
        p = np.array([q * fw * 0.62, -ln + 0.03, -fl * (0.62 if q else 0.7)])
        parts.append(ball(p, (fw * 0.36, 0.03, fw * 0.45), 6, 8))
        if claws:
            t = tube([p + (0, 0.005, -fw * 0.3), p + (0, 0.0, -fw * 0.62), p + (0, -0.02, -fw * 0.85)],
                     [0.018, 0.014, 0.004], 4, 6)
            toes.append(t.paint(pad, 0.6))
    g = sculpt(parts, 0.012, 420, 3, cut_floor=-ln)
    k = sstep(-ln + 0.05, -ln + 0.1, g.v[:, 1])
    c = mix(foot, col, k)
    if not claws:
        c = mix(c, pad, sstep(0.45, 0.8, -g.v[:, 2] / fl) * 0.8)
    return join([chisel(g.paint(c, 0.0), 34, 0.7, 0.15)] + toes)


def mouth_geo(tree, y, w, h, curl, base):
    """Sonrisa pegada a la piel: borde oscuro, garganta roja y lengua. Devuelve cerrada y abierta."""
    nu, nv = 17, 8
    lip = 0.016

    def surface(open_k):
        hh = h * (1.0 + open_k * 1.9)
        ww = w * (1.0 - open_k * 0.12)
        pts = []
        for j in range(nv):
            for i in range(nu):
                u = -1 + 2 * i / (nu - 1)
                t = j / (nv - 1)
                top = curl * h * u * u * 1.6
                x = u * ww
                yy = y + top - hh * t * math.sqrt(max(0.0, 1 - u * u) + 0.012)
                p, _ = on_skin(tree, x, yy, 0.007 if 0 < j < nv - 1 and 0 < i < nu - 1 else 0.0)
                pts.append(p)
        pts = np.array(pts)
        # Se aparta un pelo de la piel: así no parpadea con ella a lo lejos.
        pts[:, 2] -= 0.006
        return pts

    f = [(j * nu + i, j * nu + i + 1, (j + 1) * nu + i + 1, (j + 1) * nu + i)
         for j in range(nv - 1) for i in range(nu - 1)]
    a, b = surface(0.0), surface(1.0)
    g = Geo(a - base, f)
    u = np.tile(np.linspace(-1, 1, nu), nv)
    t = np.repeat(np.linspace(0, 1, nv), nu)
    c = mix(MOUTH, MOUTH_IN, sstep(0.1, 0.6, t))
    c = mix(c, TONGUE, (1 - sstep(0.4, 0.62, np.abs(u))) * sstep(0.5, 0.72, t))
    edge = np.maximum(sstep(0.86, 1.0, np.abs(u)), np.maximum(sstep(0.85, 1, t), 1 - sstep(0, 0.12, t)))
    g.paint(mix(c, dark(MOUTH, 0.3), edge), 0.5)
    return g, b - base


def tongue_geo(w) -> Geo:
    """Lengua que sale hacia -Z y cuelga."""
    t = tube([(0, -0.03, 0.03), (0, -0.035, -0.07), (0, -0.065, -0.15), (0, -0.12, -0.175)],
             [w * 0.42, w * 0.46, w * 0.5, w * 0.36], 11, 10, 0.32)
    mid = 1 - sstep(0.0, w * 0.16, np.abs(t.v[:, 0]))
    return t.paint(mix(TONGUE, dark(TONGUE, 0.28), mid * 0.8), 0.9)


def lid_geo(color) -> Geo:
    """Párpado: media cáscara de radio 1 con el polo hacia -Z y un borde grueso (el juego la gira)."""
    rings, sides, v = 5, 12, []
    for r_, sgn in ((1.11, 1), (1.04, -1)):
        for i in range(rings + 1):
            a = math.pi * 0.5 * (i / rings if sgn > 0 else 1 - i / rings)
            for j in range(sides):
                b = math.tau * j / sides
                v.append([math.cos(b) * math.sin(a) * r_, math.sin(b) * math.sin(a) * r_, -math.cos(a) * r_])
    n = (rings + 1) * 2
    f = [(i * sides + j, i * sides + (j + 1) % sides, (i + 1) * sides + (j + 1) % sides, (i + 1) * sides + j)
         for i in range(n - 1) for j in range(sides)]
    g = Geo(v, f)
    edge = sstep(-0.35, -0.02, g.v[:, 2])
    return facet(g.paint(mix(color, dark(color, 0.3), edge), 0.0))


def xray_geo(m: Model, size, radius, height) -> Geo:
    """Esqueleto de dibujos animados que enseña el rayo: calavera, columna, costillas y brazos."""
    p0 = np.mean([np.asarray(p) for p, _ in m.eyes], axis=0)
    if m.stalk is not None:
        p0 = p0 + (0, -0.08, 0.04)
    r = 0.24 * min(1.0, height)
    c = np.array([0, p0[1] - 0.02, p0[2] * 0.35])
    skull = sculpt([ball(c, (r, r * 0.92, r * 0.95), 12, 18),
                    ball(c + (0, -r * 0.75, -r * 0.35), (r * 0.62, r * 0.42, r * 0.55), 10, 14)], 0.022, 700, 4)
    skull.paint(BONE, 0.2)
    parts = [skull]
    tree = bvh(skull)
    xs = (-0.42, 0.42) if len(m.eyes) > 1 else (0.0,)
    for x in xs:
        p, n = on_skin(tree, x * r, c[1] + 0.05 * r)
        s = r * (0.33 if len(xs) > 1 else 0.5)
        parts.append(ball(p, (s, s * 0.18, s * 1.1), 6, 12, axis=n).paint(SOCKET))
    p, n = on_skin(tree, 0, c[1] - 0.42 * r)
    if len(xs) > 1:
        parts.append(ball(p, (r * 0.1, r * 0.08, r * 0.14), 5, 8, axis=n).paint(SOCKET))
    for k in range(5):
        x = (k - 2) * r * 0.19
        p, n = on_skin(tree, x, c[1] - 0.85 * r)
        parts.append(ball(p, (r * 0.015, r * 0.05, r * 0.13), 4, 6).paint(SOCKET))
    neck = c[1] - r * 1.1
    low = 0.12
    for k in range(5):
        y = neck + (low - neck) * k / 4
        parts.append(ball((0, y, c[2] * 0.4), (0.04, 0.032, 0.04), 5, 8).paint(BONE, 0.2))
        if 0 < k < 4 and neck - low > 0.12:
            w = 0.24 * (1 - 0.18 * (k - 1))
            pts = [(math.sin(a) * w, y - 0.03 * math.cos(a), c[2] * 0.4 - (math.cos(a) - 1) * -w * 0.55)
                   for a in np.linspace(-2.2, 2.2, 9)]
            parts.append(tube(pts, [0.017] * 9, 15, 5).paint(BONE, 0.2))
    return join(parts)


# --- Montaje ----------------------------------------------------------------------------------


def build(name, args, species=None, data=DATA, out=OUT):
    """`species`, `data` y `out`: de dónde salen y adónde van (la horda del castillo usa los suyos)."""
    d = read_tres(data / f"{name}.tres")
    size, eye_r = d["size"], d["eye_radius"] / d["size"]
    root = new_scene()
    m = (species or SPECIES)[name](d, eye_r)
    tree = bvh(m.skin)
    if m.cheeks:
        cheeks(m.skin, d, *m.cheeks)
    body = join([m.skin] + [e for e in m.extras if e is not None])
    eyes = []
    if m.stalk is None:
        eyes = [ball(p, eye_r * k, 10, 16) for p, k in m.eyes]
    shade(body, [body] + eyes, 0.3, m.ao)
    for tag, (g, _) in m.pieces.items():
        if tag != "Glow":
            shade(g, [g], 0.15, 0.45)
    base, _ = on_skin(tree, 0.0, m.mouth["y"])
    mouth, opened = mouth_geo(tree, **{k: v for k, v in m.mouth.items()}, base=base)
    top = max(p[1] for p in body.v)

    def put(tag, g, at=(0, 0, 0), morph=None):
        if g is None:
            return None
        g = g.copy()
        g.v = g.v * size
        return bake_object(tag, g, root, np.asarray(at) * size, None if morph is None else morph * size)

    put("Body", body)
    mo = put("Mouth", mouth, base, opened)
    tg = put("Tongue", tongue_geo(min(m.mouth["w"], 0.13)), base)
    if m.teeth:
        t = join(m.teeth)
        t.v = t.v - base
        put("Teeth", t, base)
    hidden = [tg]
    if m.leg is not None:
        hidden.append(put("Leg", shade(m.leg, [m.leg], 0.08, 0.4)))
    if m.stalk is not None:
        hidden.append(put("Stalk", m.stalk))
        anchor("StalkTop", root, (0, m.stalk_len * size, 0))
    hidden.append(bake_object("Lid", lid_geo(m.lid), root))
    hidden.append(put("Xray", xray_geo(m, size, 0.45, top)))
    for tag, (g, at) in m.pieces.items():
        put(tag, g, at)
    if m.hit:
        anchor("Hit", root, np.asarray(m.hit[0]) * size, m.hit[1] * size)
    for i, (p, k) in enumerate(m.eyes):
        anchor(f"Eye{i}", root, np.asarray(p) * size, d["eye_radius"] * k)
    anchor("MouthAt", root, base * size)
    anchor("Top", root, (0, top * size, 0))
    for i, p in enumerate(m.hips):
        anchor(f"Hip{i}", root, np.asarray(p) * size)
    export(out / f"{name}.glb", args.blend)
    if args.preview:
        args.preview.mkdir(parents=True, exist_ok=True)
        for o in hidden:
            if o:
                o["skip"] = 1
        extra = []
        for p, k in m.eyes:
            q = np.asarray(p, float)
            if m.stalk is not None:
                s = m.stalk.copy()
                s.v = (s.v + q) * size
                extra.append(s)
                q = q + (0, m.stalk_len, 0)
            e = ball(q * size, eye_r * k * size, 14, 24)
            pd = np.array([0.15, 0.0, -1.0]) / np.hypot(0.15, 1)
            dt = ((e.v - q * size) / (eye_r * k * size)) @ pd
            extra.append(e.paint(mix(rgb("#fbfbff"), rgb("#120e1a"), (dt > 0.82).astype(float)), 1.0))
        for p in m.hips:
            s = m.leg.copy()
            s.v = (s.v + np.asarray(p)) * size
            extra.append(s)
        shoot = getattr(args, "shoot", None) or preview
        shoot(args.preview / f"{name}.png", extra, size)


def build_bits(args):
    """Trozos del reventón: tres pegotes de baba (blancos: el juego los tiñe), diente y hueso."""
    root = new_scene()
    rng = np.random.default_rng(50)
    for k in range(3):
        parts = [ball((0, 0, 0), 0.36, 10, 14)]
        for _ in range(5):
            o = rng.normal(size=3)
            o /= np.linalg.norm(o)
            parts.append(ball(o * 0.27, rng.uniform(0.13, 0.24), 8, 10))
        bake_object(f"Blob{k}", sculpt(parts, 0.05, 260, 4).paint((1, 1, 1), 1.0), root)
    bake_object("Tooth", tooth((0, 0, 0), 0.036, 0.1, 0.02), root)
    b = [tube([(-0.1, 0, 0), (0, 0, 0), (0.1, 0, 0)], [0.024, 0.017, 0.024], 7, 8)]
    b += [ball((x, 0, z), 0.032, 7, 9) for x in (-0.112, 0.112) for z in (-0.024, 0.024)]
    bake_object("Bone", sculpt(b, 0.009, 300, 2).paint(BONE, 0.3), root)
    export(OUT / "bits.glb", args.blend)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("species", nargs="*", default=[])
    ap.add_argument("--preview", type=Path)
    ap.add_argument("--blend", type=Path)
    a = ap.parse_args()
    for sp in a.species or list(SPECIES):
        build(sp, a)
    if not a.species:
        build_bits(a)
