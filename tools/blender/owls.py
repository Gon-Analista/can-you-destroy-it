"""Buhitos familiares, modelados en Blender -> game/familiars/models/{collector,caster}.glb

    python tools/blender/owls.py [collector|caster] [--preview CARPETA] [--blend CARPETA]

Colores de `game/data/familiars/<id>.tres`; el modelo mide 1 y el juego lo escala con `size`.
Partes: Body (con plumas, garras y complementos), Eyes (discos que brillan), WingR y WingL (con el
origen en el hombro). El recolector lleva una alforja cruzada; el hechicero, sombrero de mago.
Los usa `familiars/familiar.gd`.
"""

import argparse
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import (  # noqa: E402
    ROOT, Geo, bake_object, ball, bvh, chisel, dark, export, facet, join, light, mix, new_scene, on_skin, preview,
    read_tres, rgb, sculpt, shade, spline, sstep, tube,
)

DATA = ROOT / "game/data/familiars"
OUT = ROOT / "game/familiars/models"
PUPIL = rgb("#1b1838")
SHOULDER = np.array([0.25, 0.04, 0.02])


def feather(root, axis, up, ln, w, c0, c1, th=0.22, seg=6) -> Geo:
    """Pluma: hoja aplastada con raquis, de `c0` (raíz) a `c1` (punta)."""
    root, axis = np.asarray(root, float), np.asarray(axis, float)
    axis = axis / np.linalg.norm(axis)
    up = np.asarray(up, float)
    tip = root + axis * ln + up * ln * 0.05
    g = tube([root, root + axis * ln * 0.4, root + axis * ln * 0.78, tip],
             [w * 0.55, w, w * 0.85, w * 0.2], seg, 4, th, hint=up)
    return facet(g.paint(mix(c0, c1, sstep(0.45, 0.95, g.along)), 0.0))


def body(d, caster):
    c, belly, wing = d["body_color"], d["belly_color"], d["wing_color"]
    g = sculpt([
        ball((0, -0.12, 0.02), (0.31, 0.33, 0.29), 14, 22),
        ball((0, 0.2, -0.02), (0.315, 0.25, 0.28), 14, 22),
        tube([(-0.2, 0.36, -0.06), (-0.27, 0.47, -0.05), (-0.33, 0.55, 0.0)], [0.1, 0.06, 0.015], 7, 9),
        tube([(0.2, 0.36, -0.06), (0.27, 0.47, -0.05), (0.33, 0.55, 0.0)], [0.1, 0.06, 0.015], 7, 9),
    ], 0.02, 2200, 5)
    x, y, z = g.v.T
    col = mix(dark(c, 0.22), c, sstep(-0.42, -0.1, y))
    col = mix(col, mix(c, wing, 0.35), sstep(0.3, 0.45, y))
    col = mix(col, wing, sstep(0.4, 0.5, y))
    front = sstep(0.02, 0.14, -z)
    col = mix(col, belly, (1 - sstep(0.8, 1.05, np.hypot(x / 0.24, (y + 0.17) / 0.24))) * front)
    g = chisel(g.paint(col, 0.0), 110, 0.7, 0.15)
    tree = bvh(g)
    parts = [g]
    # Disco facial: dos medias lunas de plumas alrededor de los ojos.
    face = light(belly, 0.45)
    for s in (-1, 1):
        for k in range(11):
            a = math.tau * k / 11
            q = np.array([0.112 * s + math.cos(a) * 0.09, 0.225 + math.sin(a) * 0.095])
            p, n = on_skin(tree, *q, 0.006)
            ax = np.array([math.cos(a), math.sin(a), 0.32])
            tip = mix(face, wing, 0.5) if math.sin(a) > -0.3 else mix(face, wing, 0.25)
            parts.append(feather(p, ax, n, 0.08, 0.045, face, tip, 0.24, 4))
        p, n = on_skin(tree, 0.112 * s, 0.225)
        parts.append(ball(p, (0.115, 0.03, 0.115), 6, 16, axis=n).paint(face, 0.0))
        # Ceja arqueada: mirada de sabio bonachón.
        brow = []
        for t in np.linspace(0, 1, 5):
            p, n = on_skin(tree, (0.035 + 0.2 * t) * s, 0.352 + 0.022 * math.sin(math.pi * t) - 0.05 * t, 0.04)
            brow.append(p)
        b = tube(brow, [0.012, 0.03, 0.034, 0.026, 0.006], 9, 7, 0.7)
        parts.append(b.paint(mix(wing, light(wing, 0.15), b.along), 0.0))
    # Pechera de plumitas en escamas.
    for row in range(5):
        for k in range(-3, 4):
            px = (k + 0.5 * (row % 2)) * 0.068
            py = -0.02 - row * 0.066
            if math.hypot(px / 0.23, (py + 0.15) / 0.25) > 1:
                continue
            p, n = on_skin(tree, px, py, 0.004)
            ax = np.array([px * 0.4, -1.0, 0.0])
            ax = ax - n * np.dot(ax, n) + n * 0.2
            parts.append(feather(p, ax, n, 0.088, 0.05, belly, mix(belly, c if caster else wing, 0.55), 0.24, 4))
    # Lomo: tres filas de plumas grandes en capa.
    for row in range(4):
        for k in range(-3, 4):
            a = (k + 0.5 * (row % 2)) * 0.36
            o = np.array([math.sin(a), 0.0, math.cos(a)])
            from mathutils import Vector

            hit, n, _, _ = tree.ray_cast(Vector(o * 2 + (0, 0.1 - row * 0.085, 0)), Vector(-o))
            n = np.array(n)
            ax = np.array([0, -1.0, 0]) - n * n[1] * -1.0 + n * 0.2
            tip = mix(c, wing, 0.3 + 0.14 * row)
            parts.append(feather(np.array(hit) + n * 0.004, ax, n, 0.16, 0.088, c, tip, 0.2, 5))
    # Pico ganchudo.
    p, _ = on_skin(tree, 0, 0.185)
    beak = tube([p + (0, 0.03, 0.03), p + (0, 0.01, -0.045), p + (0, -0.045, -0.08), p + (0, -0.09, -0.066)],
                [0.03, 0.046, 0.032, 0.004], 9, 9)
    parts.append(beak.paint(mix(d["beak_color"], dark(d["beak_color"], 0.35), sstep(0.5, 1, beak.along)), 0.8))
    # Garras.
    for s in (-1, 1):
        for q in (-1, 0, 1):
            o = np.array([0.095 * s, -0.42, -0.05])
            e = o + np.array([0.042 * q, -0.045, -0.075 + 0.015 * abs(q)])
            t = tube([o, (o + e) / 2 + (0, 0.012, 0), e], [0.024, 0.024, 0.02], 5, 7).paint(d["beak_color"], 0.3)
            u = tube([e, e + (0, -0.012, -0.022), e + (0, -0.04, -0.028)], [0.017, 0.012, 0.003], 4, 6)
            parts += [t, u.paint(dark(PUPIL, 0.0), 0.8)]
        parts.append(ball((0.095 * s, -0.4, -0.03), (0.055, 0.06, 0.055), 7, 10).paint(light(belly, 0.2)))
    # Cola en abanico.
    for k in range(-2, 3):
        ax = np.array([0.22 * k, -0.62, 1.0])
        parts.append(feather((0.045 * k, -0.26, 0.2), ax, (0, 1, 0.5), 0.3 - 0.025 * abs(k), 0.052,
                             wing, d["wing_tip_color"], 0.22))
    parts += hat(d) if caster else satchel(d, tree)
    # Pupilas: van aquí (oscuras) delante de los discos que brillan.
    eyes = []
    for s in (-1, 1):
        p, n = on_skin(tree, 0.112 * s, 0.225)
        n = np.array([0.18 * s, 0.0, -1.0]) / np.hypot(0.18, 1)
        eyes.append(ball(p + n * 0.012, (0.083, 0.04, 0.083), 8, 18, axis=n).paint((1, 1, 1)))
        pu = p + n * 0.042 + np.array([-0.014 * s, 0.0, 0])
        parts.append(ball(pu, (0.05, 0.02, 0.05), 7, 14, axis=n).paint(PUPIL, 1.0))
        parts.append(ball(pu + n * 0.017 + (-0.017, 0.02, 0), 0.0125, 5, 8).paint((1, 1, 1), 1.0))
    whole = join(parts)
    shade(whole, [whole], 0.2, 0.4, rays=28)
    return whole, join(eyes)


def hat(d):
    """Sombrero de mago con la punta doblada, cinta y estrella."""
    cloth, trim = mix(d["wing_color"], rgb("#5a1f5e"), 0.55), d["wing_tip_color"]
    ax = np.array([0.0, 1.0, 0.12])
    brim = ball((0, 0.425, -0.005), (0.27, 0.026, 0.26), 6, 26, axis=ax)
    a = np.arctan2(brim.v[:, 2], brim.v[:, 0])
    brim.v[:, 1] += 0.018 * np.sin(a * 3 + 0.6) * np.hypot(brim.v[:, 0], brim.v[:, 2]) / 0.27
    cone = tube([(0, 0.4, 0), (0, 0.52, 0.02), (0.01, 0.66, 0.06), (0.05, 0.77, 0.14), (0.12, 0.8, 0.23)],
                [0.185, 0.155, 0.1, 0.06, 0.012], 14, 16)
    band = tube([(0, 0.445, 0.004), (0, 0.485, 0.012)], [0.187, 0.176], 4, 18)
    out = [brim.paint(cloth, 0.05), band.paint(trim, 0.35),
           facet(cone.paint(mix(cloth, light(cloth, 0.22), cone.along), 0.0, cone.along**2 * 0.4))]
    star = []
    for k in range(10):
        r = 0.06 if k % 2 == 0 else 0.026
        t = math.pi / 2 + math.pi * k / 5
        star.append([math.cos(t) * r, math.sin(t) * r + 0.555, -0.139 + math.sin(t) * r * 0.3])
    c = np.array([0, 0.555, -0.158])
    b = np.array([0, 0.555, -0.1])
    v = np.array(star + [c, b])
    f = [(10, k, (k + 1) % 10) for k in range(10)] + [(11, (k + 1) % 10, k) for k in range(10)]
    out.append(Geo(v, f).paint(rgb("#ffe38a"), 0.8))
    return out


def satchel(d, tree):
    """Alforja de cuero cruzada, para los fragmentos."""
    from mathutils import Vector

    leather = rgb("#9a5a34")
    strap = []
    for a in np.linspace(0, math.tau, 25):
        o = np.array([math.sin(a), 0.0, -math.cos(a)])
        y = -0.1 - 0.17 * math.sin(a)
        hit, n, _, _ = tree.ray_cast(Vector(o * 2 + (0, y, 0)), Vector(-o))
        strap.append(np.array(hit + n * 0.028))
    s = tube(strap, [0.026] * 25, 40, 6, 0.6)
    bag = ball((0.0, 0, 0), 1.0, 10, 14)
    bag.v = np.sign(bag.v) * np.abs(bag.v) ** 0.6 * np.array([0.055, 0.085, 0.1])
    at = np.array([0.335, -0.29, -0.03])
    flap = ball((0, 0, 0), 1.0, 10, 14)
    flap.v = np.sign(flap.v) * np.abs(flap.v) ** 0.6 * np.array([0.062, 0.045, 0.107]) + (0.003, 0.05, 0)
    return [s.paint(dark(leather, 0.2), 0.15), bag.moved(at).paint(leather, 0.15),
            flap.moved(at).paint(dark(leather, 0.25), 0.2),
            ball(at + (0.066, 0.015, 0), (0.012, 0.02, 0.02), 6, 8).paint(d["beak_color"], 0.9)]


def wing(d):
    """Ala derecha (+X) con tres capas de plumas; origen en el hombro."""
    w, tip = d["wing_color"], d["wing_tip_color"]
    bone = spline([(0.0, 0.02, -0.02), (0.17, 0.05, -0.1), (0.36, 0.045, -0.085), (0.5, 0.02, 0.0)], 20)
    arm = tube(bone[::3], [0.06, 0.062, 0.058, 0.052, 0.045, 0.036, 0.022], 12, 8, 0.75)
    parts = [arm.paint(mix(w, light(w, 0.12), arm.along), 0.05)]
    up = np.array([0, 1.0, 0])
    # Remeras: seis largas en la punta, abiertas en abanico, y cinco secundarias.
    for k in range(6):
        t = k / 5
        a = math.radians(-8 + 72 * t)
        r = bone[19 - int(round(t * 8))] + (0, -0.008 * k / 5, 0)
        parts.append(feather(r, (math.cos(a), -0.05, math.sin(a)), up, 0.33 - 0.05 * t, 0.042,
                             dark(w, 0.1), tip, 0.2))
    for k in range(5):
        r = bone[10 - 2 * k] + (0, -0.012, 0.01)
        parts.append(feather(r, (0.28 - 0.06 * k, -0.06, 1.0), up, 0.28 - 0.014 * k, 0.048, dark(w, 0.12),
                             mix(w, tip, 0.8), 0.2))
    # Coberteras: dos filas que tapan las raíces.
    for row, (ln, lift, cc) in enumerate(((0.17, 0.02, mix(w, tip, 0.3)), (0.1, 0.038, light(w, 0.2)))):
        for k in range(8 - row):
            r = bone[int(1 + k * 2.4)] + (0.0, lift, 0.0)
            a = math.radians(80 - 7 * k)
            parts.append(feather(r, (math.cos(a), -0.12, math.sin(a)), up, ln, 0.04, w, cc, 0.25, 4))
    g = join(parts)
    return shade(g, [g], 0.12, 0.45, rays=28)


def build(name, args):
    d = read_tres(DATA / f"{name}.tres")
    root = new_scene()
    b, eyes = body(d, name == "caster")
    w = wing(d)
    bake_object("Body", b, root)
    bake_object("Eyes", eyes, root)
    r = bake_object("WingR", w, root, SHOULDER)
    lf = bake_object("WingL", w.mirrored(), root, SHOULDER * (-1, 1, 1))
    export(OUT / f"{name}.glb", args.blend)
    if args.preview:
        args.preview.mkdir(parents=True, exist_ok=True)
        del r, lf
        preview(args.preview / f"{name}.png", [], 1.0, at_y=0.0)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("ids", nargs="*", default=[])
    ap.add_argument("--preview", type=Path)
    ap.add_argument("--blend", type=Path)
    a = ap.parse_args()
    for i in a.ids or ["collector", "caster"]:
        build(i, a)
