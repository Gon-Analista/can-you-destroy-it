"""Criaturas que cruzan el cielo, modeladas en Blender -> game/sky_life/models/<id>.glb

    python tools/blender/sky_creatures.py [whale|serpent|manta|phoenix|jellyfish|skyship] [--preview CARPETA]

Una sola malla por criatura, con el frente en -Z; el tamaño en el valle lo pone `SkyVisitorDef.scale`. Las
mueve `sky_life/sky_creature.gdshader`, sin huesos: UV.x = cuánto aletea o se mece cada vértice (0 en la
raíz, 1 en la punta) y UV.y = cuánta luz propia tiene (estrellas, ascuas, faroles).
"""

import argparse
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import (  # noqa: E402
    ROOT, Geo, bake_object, ball, bvh, dark, export, facet, join, light, mix, new_scene, preview, rgb, sculpt,
    shade, spline, sstep, tube,
)
from mathutils import Vector  # noqa: E402  (lo trae bpy, que carga kit)

OUT = ROOT / "game/sky_life/models"
INK = rgb("#17152e")
GOLD = rgb("#f0b94a")


def loft(sections) -> Geo:
    """Piel cerrada que une anillos (n, lados, 3) y tapa los dos extremos."""
    s = np.asarray(sections, dtype=float)
    n, m = s.shape[:2]
    v = np.vstack([s.reshape(-1, 3), s[0].mean(axis=0), s[-1].mean(axis=0)])
    f = [
        (i * m + j, (i + 1) * m + j, (i + 1) * m + (j + 1) % m, i * m + (j + 1) % m)
        for i in range(n - 1)
        for j in range(m)
    ]
    f += [(n * m, j, (j + 1) % m) for j in range(m)]
    f += [(n * m + 1, (n - 1) * m + (j + 1) % m, (n - 1) * m + j) for j in range(m)]
    return Geo(v, f)


def blade(pts, widths, thick, color, tip=None, glow=0.0, sway=(0.0, 0.0), n=8) -> Geo:
    """Aleta o pluma: tubo plano (tumbado) por `pts`; `sway` = vaivén en la raíz y en la punta."""
    g = tube(pts, widths, n, 6, thick)
    k = g.along
    g.paint(mix(color, color if tip is None else tip, sstep(0.3, 1.0, k)), glow * k, sway[0] + (sway[1] - sway[0]) * k)
    g.along = k
    return g


def skin_point(tree, origin, direction, lift=0.0):
    """Donde la piel corta el rayo que sale de `origin` (dentro) hacia `direction`."""
    d = np.asarray(direction, float)
    d /= np.linalg.norm(d)
    hit, n, _, _ = tree.ray_cast(Vector(np.asarray(origin, float) + d * 6.0), Vector(-d))
    return None if hit is None else (np.array(hit) + d * lift, np.array(n))


def dots(tree, rng, count, span, size, color, low=-0.2):
    """Lunares de luz repartidos por el lomo y los costados."""
    out = []
    for _ in range(count):
        a = rng.uniform(low, math.pi - low)
        p = skin_point(tree, (0, 0, rng.uniform(*span)), (math.cos(a), math.sin(a), 0))
        if p is None:
            continue
        r = size * rng.choice([0.6, 0.8, 1.0, 1.6], p=[0.35, 0.35, 0.22, 0.08])
        out.append(ball(p[0], (r, r * 0.35, r), 4, 6, axis=p[1]).paint(color, 1.0))
    return out


def eyes(tree, origin, side, size, up=0.0):
    out = []
    for s in (-1, 1):
        p, n = skin_point(tree, origin, (s * side[0], up, side[1]))
        out.append(ball(p, (size, size * 0.5, size), 7, 12, axis=n).paint(INK, 0.0))
        out.append(ball(p + n * size * 0.4 + (0, size * 0.35, 0), size * 0.3, 5, 6).paint((1, 1, 1), 1.0))
    return out


# --- Ballena isla ------------------------------------------------------------------------------


def whale():
    """Ballena de noche estrellada con un islote en el lomo: hierba, abetos y un cristal."""
    rng = np.random.default_rng(5)
    back, side, belly = rgb("#43309a"), rgb("#8c7ce8"), rgb("#fff0dc")
    zs = np.array([-1.02, -0.97, -0.85, -0.6, -0.3, 0.05, 0.35, 0.6, 0.8, 0.95])
    wide = np.array([0.08, 0.17, 0.26, 0.345, 0.37, 0.33, 0.235, 0.14, 0.075, 0.045])
    tall = np.array([0.06, 0.12, 0.2, 0.28, 0.31, 0.285, 0.21, 0.135, 0.085, 0.05])
    mid = np.array([-0.02, -0.02, -0.01, 0.0, 0.0, 0.01, 0.03, 0.05, 0.06, 0.065])
    path = spline(np.column_stack([zs, wide, tall, mid]), 40)
    rings = []
    for z, w, h, y in path:
        a = np.linspace(0, math.tau, 28, endpoint=False)
        # Barriga más llena y mandíbula ancha.
        yy = np.sin(a) * h * np.where(np.sin(a) < 0, 1.12, 0.95)
        rings.append(np.column_stack([np.cos(a) * w, yy + y, np.full(28, z)]))
    b = loft(rings)
    x, y, z = b.v.T
    k = sstep(-0.16, 0.0, y - 0.05 * np.sin(z * 5.0))
    col = mix(belly, mix(side, back, sstep(0.0, 0.22, y)), k)
    # Pliegues de la garganta.
    groove = 0.5 + 0.5 * np.cos(np.arctan2(x, -y) * 26.0)
    col = mix(col, rgb("#c9a6d8"), (1 - k) * (1 - sstep(-0.1, 0.2, z)) * sstep(0.55, 0.95, groove) * 0.8)
    # Boca: una línea oscura que sonríe.
    line = np.abs(y - (-0.075 + 0.1 * sstep(-0.95, -0.5, z) ** 2))
    col = mix(col, back, (1 - sstep(0.005, 0.014, line)) * (1 - sstep(-0.58, -0.5, z)) * 0.8)
    # Hierba en el lomo, con borde irregular.
    isle = np.hypot(x / 0.24, (z + 0.17) / 0.4) + 0.1 * np.sin(z * 21.0) + 0.08 * np.sin(x * 34.0 + 1.0)
    turf = (1 - sstep(0.9, 1.0, isle)) * sstep(0.12, 0.2, y)
    col = mix(col, mix(rgb("#4f9a3f"), rgb("#8cc957"), sstep(0.24, 0.31, y)), turf)
    b.v[:, 1] += turf * 0.014
    b.paint(col)
    tree = bvh(b)
    parts = [b]
    for s in (-1, 1):
        parts.append(blade([(0.29 * s, -0.1, -0.42), (0.5 * s, -0.17, -0.3), (0.72 * s, -0.2, -0.1), (0.86 * s, -0.2, 0.12)],
                           [0.1, 0.125, 0.085, 0.02], 0.22, back, side, 0.0, (0.0, 1.0), 10))
        # Cola en media luna.
        parts.append(blade([(0.0, 0.065, 0.93), (0.17 * s, 0.07, 1.0), (0.34 * s, 0.075, 1.12), (0.46 * s, 0.08, 1.3)],
                           [0.075, 0.11, 0.085, 0.012], 0.2, back, side, n=9))
    parts.append(blade([(0, 0.2, 0.4), (0, 0.29, 0.5), (0, 0.31, 0.6)], [0.07, 0.05, 0.012], 0.25, back, side, n=5))
    parts += eyes(tree, (0, -0.02, -0.62), (1.0, -0.1), 0.026)
    parts += [d for d in dots(tree, rng, 170, (-0.85, 0.85), 0.0115, rgb("#fff0b8"), -0.05)
              if np.hypot(d.v[:, 0].mean() / 0.25, (d.v[:, 2].mean() + 0.17) / 0.42) > 1.05 or d.v[:, 1].mean() < 0.1]
    # Abetos y cristales del islote.
    for px, pz, h in ((-0.08, -0.36, 0.13), (0.07, -0.29, 0.17), (-0.1, -0.1, 0.15), (0.1, 0.0, 0.11), (0.0, 0.1, 0.12), (-0.03, -0.22, 0.1)):
        p, _ = skin_point(tree, (px, 0, pz), (0, 1, 0))
        parts.append(tube([p - (0, 0.02, 0), p + (0, h * 0.3, 0)], [0.012, 0.01], 3, 5).paint(rgb("#6b4630")))
        for i in range(3):
            y0 = h * (0.18 + 0.26 * i)
            r = 0.056 * (1.0 - 0.26 * i) * h / 0.14
            c = facet(tube([p + (0, y0, 0), p + (0, y0 + h * 0.36, 0)], [r, 0.002], 3, 7).paint(
                mix(rgb("#23684a"), rgb("#57a653"), i / 2)))
            parts.append(c)
    for px, pz, h, lean in ((0.03, -0.08, 0.17, 0.02), (0.065, -0.1, 0.1, 0.05), (0.0, -0.05, 0.09, -0.04)):
        p, _ = skin_point(tree, (px, 0, pz), (0, 1, 0))
        g = tube([p - (0, 0.02, 0), p + (lean * 0.6, h * 0.65, 0), p + (lean, h, 0)], [0.02, 0.026, 0.002], 4, 5)
        parts.append(facet(g.paint(mix(rgb("#8f7bff"), rgb("#c9f4ff"), g.along), 0.75)))
    return join(parts)


# --- Dragón de las nubes -----------------------------------------------------------------------


def serpent():
    """Dragón largo y perlado, de crin turquesa y cuernos de oro. Ondula entero en el shader."""
    pearl, belly, mane, tip = rgb("#eef2ff"), rgb("#f6d58c"), rgb("#1fb6b4"), rgb("#8ff5de")
    n, m = 90, 14
    zs = np.linspace(-2.6, 3.0, n)
    r = 0.21 * (0.74 + 0.28 * sstep(-2.6, -1.4, zs)) * (1.0 - 0.9 * sstep(0.6, 3.0, zs))
    a = np.linspace(0, math.tau, m, endpoint=False)
    b = loft([np.column_stack([np.cos(a) * q * 0.94, np.sin(a) * q, np.full(m, z)]) for z, q in zip(zs, r)])
    x, y, z = b.v.T
    rr = np.maximum(np.hypot(x, y), 1e-4)
    up = y / rr
    # Escamas: hileras algo más oscuras, y placas doradas por debajo.
    scale = 0.5 + 0.5 * np.sin(z * 34.0 + 3.0 * np.arctan2(y, x))
    col = mix(mix(pearl, rgb("#9fb8ea"), sstep(0.5, 1.0, scale) * 0.55), rgb("#6f9fe0"), sstep(0.45, 1.0, up) * 0.55)
    plate = 0.5 + 0.5 * np.sin(z * 46.0)
    col = mix(col, mix(belly, dark(belly, 0.28), sstep(0.6, 0.95, plate)), 1 - sstep(-0.75, -0.5, up))
    b.paint(col)
    parts = [b]
    # Crin a lo largo del lomo, más alta en el cuello.
    for i, cz in enumerate(np.linspace(-2.5, 2.85, 58)):
        q = float(np.interp(cz, zs, r))
        h = 0.1 + 0.2 * (1 - sstep(-2.5, -1.2, cz)) + 0.05 * (i % 2)
        lean = 0.07 * (1 if i % 2 else -1)
        parts.append(facet(blade([(0, q * 0.8, cz), (lean * 0.6, q + h * 0.55, cz + 0.07), (lean, q + h, cz + 0.22)],
                                 [0.07, 0.05, 0.006], 0.3, mane, tip, 0.5, n=4)))
    # Patas cortas recogidas hacia atrás.
    for cz in (-1.35, 0.75):
        q = float(np.interp(cz, zs, r))
        for s in (-1, 1):
            parts.append(tube([(s * q * 0.7, -q * 0.4, cz), (s * (q + 0.1), -q - 0.05, cz + 0.12), (s * (q + 0.07), -q - 0.1, cz + 0.32)],
                              [0.06, 0.05, 0.032], 6, 7).paint(pearl))
            for t in (-1, 0, 1):
                o = np.array([s * (q + 0.07) + t * 0.03, -q - 0.1, cz + 0.32])
                parts.append(tube([o, o + (t * 0.02, -0.02, 0.06), o + (t * 0.03, -0.06, 0.09)], [0.018, 0.014, 0.003], 4, 5).paint(GOLD))
            parts.append(facet(blade([(s * q, -q * 0.3, cz), (s * (q + 0.14), 0.02, cz + 0.16), (s * (q + 0.18), 0.06, cz + 0.4)],
                                     [0.06, 0.05, 0.006], 0.3, mane, tip, 0.5, n=4)))
    # Penacho de la cola.
    for t in np.linspace(-1, 1, 7):
        parts.append(facet(blade([(0, 0, 2.9), (t * 0.12, 0.03, 3.1), (t * 0.2, 0.05 * abs(t), 3.45 - 0.12 * abs(t))],
                                 [0.03, 0.055, 0.005], 0.35, mane, tip, 0.6, n=5)))
    neck, parts = parts, []
    # Cabeza: hocico largo, mandíbula, cejas.
    head = sculpt([
        ball((0, 0.03, -2.72), (0.17, 0.155, 0.24), 12, 18),
        ball((0, -0.005, -3.0), (0.115, 0.085, 0.26), 12, 18),
        ball((0, 0.025, -3.2), (0.095, 0.065, 0.08), 10, 14),
        ball((0.1, 0.12, -2.84), (0.05, 0.04, 0.1), 8, 10), ball((-0.1, 0.12, -2.84), (0.05, 0.04, 0.1), 8, 10),
        ball((0, -0.1, -2.92), (0.085, 0.045, 0.25), 10, 14),
    ], 0.018, 1500, 3)
    hy, hz = head.v[:, 1], head.v[:, 2]
    c = mix(belly, pearl, sstep(-0.11, -0.04, hy))
    c = mix(c, rgb("#6f9fe0"), sstep(0.06, 0.15, hy) * 0.6)
    c = mix(c, INK, (1 - sstep(0.007, 0.018, np.abs(hy + 0.062))) * (1 - sstep(-2.8, -2.72, hz)) * 0.8)
    parts.append(head.paint(c))
    tree = bvh(head)
    for s in (-1, 1):
        p, nn = skin_point(tree, (0, 0.045, -2.9), (s, 0.35, -0.35))
        parts.append(ball(p, (0.036, 0.018, 0.036), 7, 12, axis=nn).paint(rgb("#ffd34d"), 0.9))
        parts.append(ball(p + nn * 0.014, (0.012, 0.01, 0.03), 5, 8, axis=nn).paint(INK))
        parts.append(ball((0.045 * s, 0.075, -3.24), 0.022, 6, 8).paint(dark(pearl, 0.2)))
        # Cuernos de ciervo.
        horn = [(0.08 * s, 0.14, -2.66), (0.14 * s, 0.29, -2.55), (0.17 * s, 0.4, -2.36), (0.2 * s, 0.53, -2.26)]
        parts.append(tube(horn, [0.032, 0.026, 0.02, 0.004], 9, 7).paint(GOLD))
        parts.append(tube([horn[1], (0.2 * s, 0.4, -2.62), (0.22 * s, 0.48, -2.6)], [0.02, 0.015, 0.003], 5, 6).paint(GOLD))
        # Bigotes largos (se mecen) y barbas.
        w = tube([(0.085 * s, 0.0, -3.2), (0.3 * s, 0.05, -3.2), (0.44 * s, 0.08, -2.85), (0.5 * s, 0.02, -2.35), (0.62 * s, 0.05, -1.95)],
                 [0.016, 0.014, 0.012, 0.009, 0.003], 16, 5)
        parts.append(w.paint(mix(GOLD, tip, w.along), 0.4 * w.along, w.along))
        for k in range(5):
            o = np.array([0.13 * s, 0.03 - 0.04 * k, -2.68 + 0.02 * k])
            parts.append(facet(blade([o, o + (0.13 * s, 0.02 - 0.02 * k, 0.12), o + (0.17 * s, 0.03 - 0.05 * k, 0.36)],
                                     [0.05, 0.05, 0.005], 0.35, mane, tip, 0.5, n=5)))
    for k in (-1, 0, 1):
        parts.append(facet(blade([(0.03 * k, -0.13, -3.0), (0.04 * k, -0.22, -2.92), (0.05 * k, -0.27, -2.75)],
                                 [0.03, 0.028, 0.004], 0.5, mane, tip, 0.4, n=4)))
    # Un tercio más grande: de lejos es lo que se reconoce.
    skull = join(parts)
    pivot = np.array([0, 0, -2.6])
    skull.v = (skull.v - pivot) * 1.35 + pivot
    return join([*neck, skull])


# --- Manta de aurora ---------------------------------------------------------------------------


def manta():
    top, edge, belly = rgb("#6a3fc0"), rgb("#ff8fd0"), rgb("#ffd6f0")
    n, m = 41, 18
    rings = []
    for u in np.linspace(-1, 1, n):
        k = abs(u)
        lead = -0.46 + 0.62 * k**1.7
        trail = 0.36 - 0.42 * k**0.7 + 0.3 * k**2.4
        c, half = (lead + trail) / 2, max((trail - lead) / 2, 0.008)
        th = 0.125 * (1 - k**0.75) + 0.006
        a = np.linspace(0, math.tau, m, endpoint=False)
        prof = np.sin(a) * th * (0.55 + 0.45 * np.cos(a * 0.5) ** 2)
        rings.append(np.column_stack([np.full(m, u * 1.05), prof + 0.03 * k, c + np.cos(a) * half * -1.0]))
    b = loft(rings)
    x, y, z = b.v.T
    k = np.abs(x) / 1.05
    lead = -0.46 + 0.62 * k**1.7
    upper = sstep(-0.004, 0.006, y - 0.03 * k)
    col = mix(mix(top, rgb("#3f58d8"), sstep(0.0, 0.5, z)), edge, np.maximum(sstep(0.55, 1.0, k), 1 - sstep(0.02, 0.09, z - lead)))
    # Dos cintas claras en el lomo, como de aurora.
    band = 1 - sstep(0.02, 0.055, np.abs(z - (-0.12 + 0.5 * k + 0.04 * np.sin(k * 9.0))))
    band *= sstep(0.06, 0.16, k) * (1 - sstep(0.7, 0.9, k))
    col = mix(col, rgb("#9ff7ff"), band)
    b.paint(mix(belly, col, upper), np.maximum(band * 0.9, sstep(0.75, 1.0, k) * 0.5) * upper + 0.1 * (1 - upper), k)
    parts = [b]
    tail = tube([(0, 0.01, 0.3), (0, 0.02, 0.7), (0, 0.0, 1.15), (0, 0.03, 1.7)], [0.035, 0.02, 0.012, 0.003], 18, 6)
    parts.append(tail.paint(mix(top, edge, tail.along), tail.along * 0.7))
    for s in (-1, 1):
        parts.append(blade([(0.11 * s, 0.0, -0.4), (0.145 * s, -0.02, -0.53), (0.09 * s, -0.045, -0.64)], [0.045, 0.045, 0.012], 0.45, top, edge, n=6))
        parts.append(ball((0.165 * s, 0.03, -0.37), 0.022, 6, 8).paint(INK))
        parts.append(ball((0.178 * s, 0.043, -0.378), 0.007, 4, 6).paint((1, 1, 1), 1.0))
    return join(parts)


# --- Fénix -------------------------------------------------------------------------------------


def phoenix():
    red, orange, gold, hot = rgb("#b8181f"), rgb("#ff5414"), rgb("#ffa21f"), rgb("#ffd75a")
    b = sculpt([
        ball((0, 0, 0.0), (0.15, 0.14, 0.27), 12, 16), ball((0, 0.02, -0.2), (0.115, 0.115, 0.17), 12, 16),
        tube([(0, 0.03, -0.3), (0, 0.1, -0.44), (0, 0.15, -0.55)], [0.085, 0.06, 0.055], 8, 12),
        ball((0, 0.17, -0.6), (0.068, 0.066, 0.085), 10, 14), ball((0, 0.02, 0.26), (0.08, 0.06, 0.13), 10, 12),
    ], 0.018, 1500, 4)
    x, y, z = b.v.T
    b.paint(mix(mix(gold, orange, sstep(-0.12, 0.0, y)), red, sstep(0.0, 0.14, y - 0.12 * sstep(-0.3, -0.5, z)) * sstep(-0.6, -0.3, z)),
            0.25 * (1 - sstep(-0.1, 0.05, y)))
    tree = bvh(b)
    parts = [b]
    bk = tube([(0, 0.17, -0.66), (0, 0.165, -0.73), (0, 0.13, -0.775)], [0.03, 0.02, 0.003], 6, 8)
    parts.append(bk.paint(rgb("#ffe08a")))
    parts += eyes(tree, (0, 0.18, -0.61), (1.0, -0.35), 0.015)
    for k in range(5):
        o = np.array([0, 0.225 - 0.012 * k, -0.62 + 0.028 * k])
        parts.append(facet(blade([o, o + (0, 0.07, 0.06), o + (0.02 * (k - 2), 0.12 - 0.012 * k, 0.17)], [0.014, 0.02, 0.004], 0.4, orange, hot, 0.9, n=5)))
    # Alas en tres capas; UV.x crece con la distancia al hombro.
    bone = spline([(0.09, 0.05, -0.12), (0.36, 0.09, -0.27), (0.68, 0.09, -0.24), (1.0, 0.06, -0.06)], 30)
    span = 1.35
    wing = []
    arm = tube(bone[::4], [0.055, 0.055, 0.05, 0.045, 0.038, 0.03, 0.022, 0.012], 14, 7, 0.7)
    wing.append(arm.paint(mix(red, orange, arm.along)))
    for k in range(18):
        t = k / 17
        r = bone[int(29 - 27 * t)]
        ang = math.radians(8 + 80 * t**0.62)
        ln = 0.55 - 0.17 * t
        d = np.array([math.cos(ang), -0.03, math.sin(ang)])
        wing.append(facet(blade([r, r + d * ln * 0.5, r + d * ln + (0, 0.02, 0)], [0.028, 0.05, 0.007], 0.16, orange, hot, 0.95, n=6)))
    for row, (ln, lift, c0, c1) in enumerate(((0.3, 0.018, red, orange), (0.17, 0.034, dark(red, 0.15), red))):
        for k in range(17 - row):
            r = bone[int(1 + k * 1.7)] + (0, lift, 0)
            ang = math.radians(86 - 4.0 * k)
            d = np.array([math.cos(ang), -0.04, math.sin(ang)])
            wing.append(facet(blade([r, r + d * ln * 0.55, r + d * ln], [0.03, 0.044, 0.008], 0.2, c0, c1, n=4)))
    w = join(wing)
    w.sway = np.clip((w.v[:, 0] - 0.09) / span, 0, 1)
    parts += [w, w.mirrored()]
    # Cola: cinco cintas largas con un ojo de fuego en la punta.
    for t in np.linspace(-1, 1, 5):
        ln = 1.25 - 0.3 * abs(t)
        end = np.array([t * 0.42, 0.02 + 0.03 * (1 - abs(t)), 0.3 + ln])
        q = blade([(t * 0.04, 0.02, 0.28), (t * 0.17, 0.05, 0.3 + ln * 0.35), (t * 0.3, 0.0, 0.3 + ln * 0.7), end],
                  [0.022, 0.034, 0.024, 0.016], 0.25, orange, gold, 0.8, n=16)
        parts.append(q)
        parts.append(ball(end, (0.055, 0.014, 0.1), 7, 12).paint(gold, 0.9))
        parts.append(ball(end + (0, 0.008, 0), (0.028, 0.014, 0.05), 6, 10).paint(red, 0.4))
    for k in range(7):
        t = (k - 3) / 3
        parts.append(facet(blade([(t * 0.05, 0.03, 0.25), (t * 0.12, 0.04, 0.45), (t * 0.2, 0.03, 0.68 - 0.1 * abs(t))], [0.025, 0.045, 0.006], 0.2, red, gold, 0.6, n=5)))
    return join(parts)


# --- Medusa de luna ----------------------------------------------------------------------------


def jellyfish():
    dome, rim, core = rgb("#7fd8ff"), rgb("#d9a6ff"), rgb("#fff3d0")
    m = 24
    a = np.linspace(0, math.tau, m, endpoint=False)
    prof = [(0.05, 0.5), (0.2, 0.47), (0.35, 0.38), (0.45, 0.24), (0.49, 0.08), (0.47, -0.04), (0.4, 0.0), (0.3, 0.14), (0.1, 0.24)]
    rings = []
    for i, (r, y) in enumerate(prof):
        scallop = 1.0 + 0.05 * np.cos(a * 8) * (i in (4, 5))
        rings.append(np.column_stack([np.cos(a) * r * scallop, np.full(m, y) - 0.025 * np.cos(a * 8) * (i == 5), np.sin(a) * r * scallop]))
    b = loft(rings)
    r, y = np.hypot(b.v[:, 0], b.v[:, 2]), b.v[:, 1]
    ang = np.arctan2(b.v[:, 2], b.v[:, 0])
    vein = sstep(0.82, 1.0, np.cos(ang * 8)) * sstep(0.08, 0.3, r)
    b.paint(mix(mix(dome, light(dome, 0.45), sstep(0.2, 0.5, y)), rim, np.maximum(1 - sstep(-0.02, 0.14, y), vein * 0.8)),
            0.35 + 0.45 * np.maximum(1 - sstep(-0.02, 0.12, y), vein))
    parts = [b, ball((0, 0.16, 0), (0.17, 0.13, 0.17), 8, 12).paint(core, 1.0)]
    rng = np.random.default_rng(3)
    for k in range(12):
        t = math.tau * k / 12
        d = np.array([math.cos(t), 0, math.sin(t)])
        ln = rng.uniform(1.1, 1.7)
        g = tube([d * 0.45, d * 0.47 - (0, ln * 0.35, 0), d * 0.38 - (0, ln * 0.7, 0), d * 0.42 - (0, ln, 0)], [0.018, 0.014, 0.01, 0.003], 14, 5)
        parts.append(g.paint(mix(rim, light(dome, 0.4), g.along), 0.4 + 0.5 * g.along, g.along))
    for k in range(5):
        t = math.tau * (k + 0.3) / 5
        d = np.array([math.cos(t), 0, math.sin(t)])
        pts = [d * 0.1 + (0, 0.1, 0)]
        for i in range(1, 8):
            pts.append(d * (0.12 + 0.05 * math.sin(i * 1.9 + k)) + (0.05 * math.cos(i * 2.3 + k), 0.1 - 0.15 * i, 0.0))
        g = tube(pts, [0.03, 0.055, 0.06, 0.055, 0.05, 0.04, 0.026, 0.004], 20, 6, 0.35)
        parts.append(g.paint(mix(light(rim, 0.35), rim, g.along), 0.45, g.along * 0.8))
    return join(parts)


# --- Navío volador -----------------------------------------------------------------------------


def skyship():
    wood, deck, trim = rgb("#8a4b2c"), rgb("#c98f58"), rgb("#f0c060")
    sail, stripe, lamp = rgb("#fbf1dc"), rgb("#4a78d8"), rgb("#ffcf6b")
    zs = np.linspace(-1.0, 1.0, 26)
    rings = []
    for z in zs:
        beam = 0.27 * (1 - max(0.0, -z - 0.05) ** 2.1 * 1.08) * (1 - 0.25 * sstep(0.4, 1.0, z))
        beam = max(float(beam), 0.012)
        sheer = 0.12 * abs(z) ** 2.2 + 0.05 * float(sstep(0.45, 0.6, z)) + 0.02
        keel = -0.32 + 0.24 * max(0.0, -z - 0.35) ** 1.4 * 1.6 + 0.16 * max(0.0, z - 0.5)
        half = [(beam, sheer), (beam * 1.06, sheer - 0.1), (beam * 0.93, keel * 0.45), (beam * 0.55, keel * 0.85), (0.012, keel)]
        ring = [(q, h, z) for q, h in half] + [(-q, h, z) for q, h in half[::-1]]
        # Cubierta hundida tras la borda.
        ring += [(-beam * 0.88, sheer, z), (-beam * 0.88, sheer - 0.05, z), (beam * 0.88, sheer - 0.05, z), (beam * 0.88, sheer, z)]
        rings.append(ring)
    hull = loft(rings)
    m = len(rings[0])
    idx = np.arange(len(hull.v)) % m
    x, y, z = hull.v.T
    plank = sstep(0.75, 0.95, 0.5 + 0.5 * np.sin(y * 95.0))
    col = mix(mix(wood, dark(wood, 0.35), plank), trim, np.isin(idx, (0, 9, 10, 13)) * 0.85)
    col = mix(col, deck, np.isin(idx, (11, 12)) * 1.0)
    parts = [facet(hull.paint(col))]
    # Bauprés, mascarón, castillo de popa.
    parts.append(tube([(0, 0.12, -0.92), (0, 0.24, -1.18), (0, 0.34, -1.42)], [0.022, 0.017, 0.007], 6, 6).paint(wood))
    parts.append(ball((0, 0.02, -1.03), (0.035, 0.07, 0.05), 7, 10).paint(trim))
    for y0, w, z0, z1 in ((0.17, 0.2, 0.52, 0.98), (0.3, 0.165, 0.7, 0.99)):
        q = [np.array([(w, y0 - 0.12, zz), (w, y0 + 0.06, zz), (-w, y0 + 0.06, zz), (-w, y0 - 0.12, zz)]) for zz in (z0, z1)]
        parts.append(facet(loft(q).paint(wood)))
        q = [np.array([(w + 0.02, y0 + 0.06, zz), (w + 0.02, y0 + 0.085, zz), (-w - 0.02, y0 + 0.085, zz), (-w - 0.02, y0 + 0.06, zz)]) for zz in (z0 - 0.02, z1 + 0.02)]
        parts.append(facet(loft(q).paint(trim)))
    for s in (-1, 1):
        for zz in (0.6, 0.72, 0.84):
            parts.append(ball((0.2 * s, 0.17, zz), (0.012, 0.03, 0.03), 5, 8).paint(lamp, 1.0))
        for zz in np.linspace(-0.45, 0.35, 6):
            parts.append(ball((0.265 * s, 0.0, zz), (0.014, 0.022, 0.022), 5, 8).paint(lamp, 0.8))
        # Alas de lona, como aletas de pez volador.
        for k in range(4):
            t = k / 3
            parts.append(blade([(0.24 * s, -0.02, -0.2 + 0.13 * k), (0.5 * s, 0.05, -0.1 + 0.2 * k), (0.78 * s - 0.1 * s * t, 0.09, 0.1 + 0.27 * k)],
                               [0.07, 0.085, 0.03], 0.1, stripe if k % 2 else sail, light(stripe, 0.3) if k % 2 else sail, 0.0, (0.0, 1.0), 7))
    # Tres palos con velas hinchadas por delante.
    for mz, h, w in ((-0.55, 0.92, 0.33), (0.0, 1.14, 0.42), (0.5, 0.86, 0.29)):
        parts.append(tube([(0, -0.02, mz), (0, h, mz)], [0.022, 0.012], 4, 7).paint(dark(wood, 0.2)))
        for lo, hi, ww in ((0.2, 0.56, 1.0), (0.6, 0.88, 0.76)):
            y0, y1 = lo * h, hi * h
            u, v = np.linspace(-1, 1, 11), np.linspace(0, 1, 7)
            ring = []
            for q in u:
                bulge = -0.17 * w / 0.4 * (1 - q * q) * np.sin(math.pi * np.clip(v * 0.9 + 0.08, 0, 1))
                yy = y0 + (y1 - y0) * v + 0.03 * (q * q) * (1 - v)
                xx = np.full(7, q * w * ww) * (1 - 0.1 * v)
                front = np.column_stack([xx, yy, mz - 0.02 + bulge])
                ring.append(np.vstack([front, front[::-1] + (0, 0, 0.012)]))
            g = loft(ring)
            edge = np.abs(np.abs(g.v[:, 0]) / (w * ww) - 0.5)
            g.paint(mix(sail, stripe, 1 - sstep(0.1, 0.16, edge)))
            parts.append(g)
            for yy in (y0, y1):
                parts.append(tube([(-w * ww * 1.06, yy, mz), (w * ww * 1.06, yy, mz)], [0.011, 0.011], 3, 5).paint(wood))
        parts.append(blade([(0, h - 0.02, mz), (0, h + 0.01, mz + 0.12), (0, h - 0.01, mz + 0.28)], [0.03, 0.024, 0.004], 0.2, rgb("#e0523f"), n=6, sway=(0, 0.25)))
    # Farol de popa y el cristal de maná que lo sostiene en el aire.
    parts.append(tube([(0, 0.36, 0.98), (0, 0.5, 1.04)], [0.012, 0.01], 3, 5).paint(trim))
    parts.append(ball((0, 0.55, 1.05), (0.05, 0.065, 0.05), 7, 10).paint(lamp, 1.0))
    for cz, hh in ((-0.15, 0.2), (0.12, 0.27), (0.36, 0.17)):
        g = tube([(0, -0.24, cz), (0, -0.33 - hh * 0.3, cz), (0, -0.33 - hh, cz + 0.02)], [0.06, 0.075, 0.004], 4, 6)
        parts.append(facet(g.paint(mix(rgb("#6fe0ff"), rgb("#b69cff"), g.along), 0.9)))
    return join(parts)


BUILD = {"whale": whale, "serpent": serpent, "manta": manta, "phoenix": phoenix, "jellyfish": jellyfish, "skyship": skyship}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("only", nargs="*", choices=[[], *BUILD])
    ap.add_argument("--preview", type=Path)
    args = ap.parse_args()
    for name in args.only or BUILD:
        root = new_scene()
        g = BUILD[name]()
        # Oclusión horneada; las partes con luz propia no se ensucian.
        clean = g.c.copy()
        shade(g, [g], 0.25, 0.45, rays=24)
        g.c = mix(g.c, clean, g.gloss)
        bake_object("Body", g, root)
        export(OUT / f"{name}.glb")
        if args.preview:
            args.preview.mkdir(parents=True, exist_ok=True)
            size = float(np.ptp(g.v, axis=0).max())
            g.v -= (g.v.max(axis=0) + g.v.min(axis=0)) / 2
            new_scene()
            bake_object("Body", g, None)
            preview(args.preview / f"{name}.png", [], size * 0.8, at_y=0.0)


if __name__ == "__main__":
    main()
