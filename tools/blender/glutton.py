"""El Tragón: el bicho gordo que se come los cristales y le da su maná al Pilón.

    python tools/blender/glutton.py [--preview CARPETA] [--blend CARPETA]
-> game/pylon/models/glutton.glb

El frente es -Z y el origen está a ras del suelo. Piezas: Body (cuerpo con la boca abierta por
arriba), Head (tapa de la boca: el origen es la bisagra de la nuca), Throat, Tongue, Belly (la panza
transparente), Arm, Lid (párpado), Cup (ventosa del trasero) y Hose (tubo al Pilón, en coordenadas
del Pilón, con UV.x = recorrido 0..1). Las medidas de la panza, la bisagra y los ojos son las de
`pylon/glutton_body.gd`, y el sitio y el giro del bicho, los de `core/world_layout.gd`.
"""

import argparse
import math
from pathlib import Path

import numpy as np
from critters import cluster, lid_geo, spot, tooth
from forge import GOLD_GLOSS, hoop, lathe, rod
from kit import (
    ROOT, UP, Geo, anchor, bake_object, ball, bvh, chisel, dark, export, join, light, mix, new_scene, normals,
    preview, rgb, sculpt, shade, spline, sstep, tube,
)
from mathutils import Vector

OUT = ROOT / "game/pylon/models/glutton.glb"

SKIN, SKIN_D, SKIN_L = rgb("#e2674f"), rgb("#8f2f4a"), rgb("#ffa877")
CREAM, SPOT = rgb("#ffe0a8"), rgb("#a83a5c")
LIP = rgb("#b63e5b")
MOUTH, MOUTH_D = rgb("#e0567a"), rgb("#7a1f48")
TONGUE, TONGUE_D = rgb("#ff7f9f"), rgb("#c8436c")
HORN = rgb("#f7dca0")
BRONZE, GOLD, RUBBER = rgb("#b9822f"), rgb("#f0b93e"), rgb("#c8423a")

BELLY_C = np.array([0.0, 1.12, -0.72])
BELLY_R = np.array([1.5, 0.98, 1.42])
HINGE = np.array([0.0, 2.72, 1.2])
EYES = (((-0.62, 3.6, -1.02), 0.47), ((0.6, 3.68, -0.98), 0.4))
CUP = np.array([0.0, 1.02, 2.12])
# WorldLayout.GLUTTON_LOCAL y GLUTTON_YAW_DEG.
AT = np.array([4.7, 0.0, 0.3])
YAW = -52.0


def seam(x, z):
    """Altura de la raya de la boca: sonríe (las comisuras suben) y sube un poco hacia la nuca."""
    return 2.42 + 0.3 * (x / 1.5) ** 2 + 0.1 * sstep(-0.6, 1.2, z)


def lump():
    """Todo el bicho de una pieza: luego se abre por la raya de la boca."""
    parts = [
        ball((0, 1.12, 0.12), (2.0, 1.14, 1.92), 18, 30),
        ball((0, 2.1, 0.0), (1.66, 1.0, 1.6), 16, 28),
        ball((0, 2.75, -0.08), (1.6, 1.02, 1.56), 16, 28),
        # Papos, a los lados de la boca.
        ball((-1.35, 2.2, -0.5), (0.52, 0.46, 0.6), 10, 14),
        ball((1.35, 2.2, -0.5), (0.52, 0.46, 0.6), 10, 14),
        # Nalgas: de ahí sale la ventosa.
        ball((-0.66, 1.0, 1.55), (0.78, 0.8, 0.62), 12, 16),
        ball((0.66, 1.0, 1.55), (0.78, 0.8, 0.62), 12, 16),
    ]
    for (p, r), s in zip(EYES, (-1, 1)):
        parts.append(ball(np.array(p) + (0, 0.02, 0.2), r * 1.12, 10, 16))
    for s in (-1, 1):
        # Patas delanteras y traseras: muñones con pie.
        for z, x, w in ((-1.0, 1.42, 0.5), (1.05, 1.5, 0.55)):
            parts.append(ball((x * s, 0.42, z), (w, 0.5, w), 10, 14))
            parts.append(ball((x * s * 1.08, 0.16, z - 0.3), (0.46, 0.2, 0.56), 8, 14))
    return sculpt(parts, 0.085, 7000, 7, cut_floor=0.0)


def coat(g):
    """Piel: coral, más oscura abajo y clara arriba, con el morro y el cerco de la panza crema."""
    x, y, z = g.v.T
    c = mix(SKIN_D, SKIN, sstep(0.0, 1.0, y))
    c = mix(c, SKIN_L, sstep(2.7, 4.0, y) * 0.75)
    q = np.linalg.norm((g.v - BELLY_C) / BELLY_R, axis=1)
    c = mix(c, CREAM, (1 - sstep(1.1, 1.28, q)) * sstep(0.5, -0.4, z))
    snout = np.linalg.norm((g.v - (0, 2.62, -1.55)) / (1.15, 0.42, 0.6), axis=1)
    c = mix(c, light(SKIN_L, 0.35), (1 - sstep(0.7, 1.05, snout)) * 0.8)
    return g.paint(c)


def outline(g):
    """Contorno de la piel a la altura de la raya de la boca: radio por ángulo (0 = delante)."""
    tree = bvh(g)
    ang = np.linspace(-math.pi, math.pi, 97)
    rad = []
    for a in ang:
        d = np.array([math.sin(a), 0, -math.cos(a)])
        y = 2.5
        for _ in range(4):
            hit = tree.ray_cast(Vector((d[0] * 4, y, d[2] * 4)), Vector(-d))[0]
            y = seam(hit.x, hit.z)
        rad.append(math.hypot(hit.x, hit.z))
    return ang, np.array(rad)


def rim(line, lift):
    """La raya de la boca, de comisura a comisura por delante."""
    pts = []
    for a in np.radians(np.linspace(-118, 118, 33)):
        r = np.interp(a, *line) - 0.03
        x, z = math.sin(a) * r, -math.cos(a) * r
        pts.append(np.array([x, seam(x, z) + lift, z]))
    return pts


def lips(pts, r, color):
    k = np.sin(np.linspace(0.12, math.pi - 0.12, len(pts))) ** 0.45
    t = tube(pts, r * k, 44, 9)
    return t.paint(mix(color, light(color, 0.25), 0.5 + 0.5 * normals(t)[:, 1]), 0.35)


def open_at_seam(whole, line, top):
    """Media criatura: lo que pasa de la raya se aplasta contra ella (paladar o cuenco de la boca)."""
    g = whole.copy()
    s = seam(g.v[:, 0], g.v[:, 2])
    over = g.v[:, 1] < s if top else g.v[:, 1] > s
    r = np.hypot(g.v[:, 0], g.v[:, 2])
    most = np.interp(np.arctan2(g.v[:, 0], -g.v[:, 2]), *line) - 0.02
    k = np.where(over, np.minimum(1.0, most / np.maximum(r, 1e-6)), 1.0)
    g.v[:, 0] *= k
    g.v[:, 2] *= k
    s = seam(g.v[:, 0], g.v[:, 2])
    dish = np.clip(1 - (r * k / most) ** 2, 0, 1) ** 0.7
    g.v[over, 1] = (s + dish * (0.5 if top else -0.24))[over]
    g.c[over] = mix(MOUTH, MOUTH_D, sstep(0.25, 0.95, dish))[over]
    g.n[over] = (0, -1, 0) if top else (0, 1, 0)
    return g


def build(args):
    root = new_scene()
    rng = np.random.default_rng(12)
    whole = coat(lump())
    line = outline(whole)
    pts_low, pts_up = rim(line, -0.07), rim(line, 0.05)
    tree = bvh(whole)
    whole = chisel(whole, 270, 0.7, 0.16)

    # --- Cuerpo ---
    body = open_at_seam(whole, line, False)
    extra = [lips(pts_low, 0.13, LIP)]
    for k in range(26):
        a = rng.uniform(0.9, math.tau - 0.9)
        o = np.array([math.sin(a), rng.uniform(-0.1, 0.75), -math.cos(a)])
        e = spot(tree, (0, 1.3, 0.1), o, rng.uniform(0.09, 0.24), SPOT, 0.16, 0.0)
        if e is not None and e.v[:, 1].max() < 2.35:
            extra.append(e)
    for s in (-1, 1):
        for z, x in ((-1.0, 1.42), (1.05, 1.5)):
            for q in (-1, 0, 1):
                p = np.array([x * s * 1.08 + 0.24 * q, 0.13, z - 0.8 + 0.07 * abs(q)])
                extra.append(ball(p, (0.105, 0.1, 0.14), 6, 9).paint(HORN, 0.5))
    # Dos dientecitos de abajo que asoman.
    for x, w in ((-0.74, 0.1), (0.8, 0.085)):
        z = -math.sqrt(max(0.0, 1 - (x / 1.64) ** 2)) * 1.6
        extra.append(tooth((x, seam(x, z) + 0.06, z + 0.16), w, 0.26, 0.07))
    # Rabito enroscado encima de la ventosa.
    tail = [(0, 1.72, 1.7), (0, 1.86, 1.98), (0.13, 2.02, 2.1), (0.2, 1.88, 2.2), (0.06, 1.82, 2.24)]
    t = tube(tail, [0.15, 0.1, 0.075, 0.06, 0.03], 18, 8)
    extra.append(t.paint(mix(SKIN, SPOT, t.along)))
    for at, o, sz, n in (((0, 1.4, 0.2), (0.95, 0.55, 0.55), 0.6, 5), ((0, 1.4, 0.2), (-0.8, 0.8, 0.7), 0.7, 6)):
        extra += cluster(tree, at, o, sz, rng, n)
    body = join([shade(body, [body], 0.8, 0.5)] + extra)
    bake_object("Body", body, root)

    # --- Cabeza (gira en la nuca) ---
    head = open_at_seam(whole, line, True)
    extra = [lips(pts_up, 0.115, LIP)]
    # Paletas de conejo y dos agujeros de nariz.
    for x, w in ((-0.17, 0.165), (0.18, 0.16)):
        extra.append(tooth((x, seam(x, -1.5) - 0.13, -1.56), w, 0.46, 0.085))
    for s in (-1, 1):
        hit, n, _, _ = tree.ray_cast(Vector((0.2 * s, 2.86, -4)), Vector((0, 0, 1)))
        extra.append(ball(np.array(hit), (0.085, 0.035, 0.06), 6, 10, axis=np.array(n)).paint(dark(SPOT, 0.55)))
    for k in range(12):
        a = rng.uniform(1.5, math.tau - 1.5)
        o = np.array([math.sin(a), rng.uniform(0.35, 1.6), -math.cos(a)])
        extra.append(spot(tree, (0, 2.8, 0), o, rng.uniform(0.09, 0.2), SPOT, 0.16, 0.0))
    # Tres pelos tiesos con una bolita que bailan.
    for x, ln, lean in ((-0.13, 0.5, -0.24), (0.02, 0.68, 0.04), (0.16, 0.46, 0.3)):
        p = np.array([x, 3.68, -0.1])
        t = tube([p, p + (lean * 0.3, ln * 0.5, 0.02), p + (lean, ln, -0.05)], [0.035, 0.028, 0.02], 9, 6)
        extra.append(t.paint(SPOT, 0.0, t.along * 1.4))
        extra.append(ball(p + (lean, ln + 0.04, -0.05), 0.085, 7, 10).paint(GOLD, 0.7, 1.4))
    extra += cluster(tree, (0, 2.7, 0.2), (0.75, 1.0, 0.75), 0.46, rng, 5, True)
    head = join([shade(head, [head], 0.7, 0.45)] + extra)
    bake_object("Head", head.moved(-HINGE), root, HINGE)

    # Garganta: cierra por dentro el hueco de la bisagra al abrir la boca.
    g = sculpt([ball((0, 2.62, 0.62), (1.22, 0.56, 0.62), 12, 20), ball((0, 2.5, 0.3), (1.25, 0.2, 0.7), 10, 20)], 0.08, 700, 4)
    front = sstep(0.75, 0.05, g.v[:, 2])
    throat = g.paint(mix(MOUTH_D, dark(MOUTH, 0.35), front * 0.5))
    bake_object("Throat", throat, root)

    # Lengua: origen en la raíz.
    base = np.array([0.0, 2.47, 0.0])
    t = tube([(0, 0, 0.2), (0, 0.06, -0.35), (0, 0.1, -0.85), (0, 0.12, -1.25), (0, 0.06, -1.42)],
             [0.42, 0.56, 0.58, 0.46, 0.2], 16, 16, flat=0.24)
    groove = np.exp(-((t.v[:, 0] / 0.09) ** 2)) * (t.v[:, 1] > 0.05)
    t.v[:, 1] -= groove * 0.05
    t.paint(mix(mix(TONGUE_D, TONGUE, sstep(0.0, 0.16, t.v[:, 1])), TONGUE_D, groove * 0.6), 0.8)
    bake_object("Tongue", t, root, base)

    # Panza: elipsoide liso de radio 1 (el juego lo coloca, lo hincha y le da dos materiales).
    bake_object("Belly", ball((0, 0, 0), 1.0, 28, 48).paint((1, 1, 1), 1.0), root)

    # Bracito: origen en el hombro, cuelga hacia -Y y adelante. Se refleja en el juego.
    a = sculpt([tube([(0, 0, 0), (0.2, -0.22, -0.16), (0.2, -0.42, -0.42)], [0.24, 0.17, 0.15], 10, 10),
                ball((0.17, -0.48, -0.52), (0.2, 0.17, 0.2), 9, 12)], 0.035, 700, 4)
    a.paint(mix(SKIN, SKIN_L, sstep(-0.3, 0.2, a.v[:, 1]) * 0.4))
    a = chisel(a, 34, 0.7, 0.16)
    nails = [ball((0.17 + 0.11 * q, -0.55, -0.7 + 0.03 * abs(q)), (0.05, 0.05, 0.075), 6, 8).paint(HORN, 0.5) for q in (-1, 0, 1)]
    bake_object("Arm", join([a] + nails), root)
    bake_object("Lid", lid_geo(mix(SKIN, SPOT, 0.3)), root)

    # Ventosa de goma con aro de bronce, pegada al trasero (eje +Z).
    cup = [
        lathe([(0.0, -0.32), (0.66, -0.34), (0.72, -0.27), (0.6, -0.12), (0.36, 0.06), (0.27, 0.22), (0.27, 0.34)], 28, RUBBER,
              CUP, (0, 0, 1), gloss=0.7),
        lathe([(0.27, 0.2), (0.36, 0.21), (0.38, 0.27), (0.36, 0.34), (0.27, 0.36)], 24, BRONZE, CUP, (0, 0, 1), gloss=GOLD_GLOSS),
        hoop(0.7, 0.04, dark(RUBBER, 0.3), CUP + (0, 0, -0.29), (0, 0, 1), 28, 6, 0.4),
    ]
    for k in range(6):
        an = math.tau * k / 6
        p = CUP + (math.cos(an) * 0.335, math.sin(an) * 0.335, 0.34)
        cup.append(rod(p, p + (0, 0, 0.04), 0.035, GOLD, 6, gloss=GOLD_GLOSS))
    bake_object("Cup", join(cup), root)

    # --- Tubo, en coordenadas del Pilón ---
    y = math.radians(YAW)
    turn = np.array([[math.cos(y), 0, math.sin(y)], [0, 1, 0], [-math.sin(y), 0, math.cos(y)]])
    start = turn @ (CUP + (0, 0, 0.3)) + AT
    back = turn @ np.array([0, 0, 1.0])
    path = [start, start + back * 0.35 + UP * -0.1, (1.95, 0.42, 1.5), (2.0, 0.62, 0.35), (2.05, 1.7, -0.25), (1.75, 3.0, -0.42), (1.0, 3.3, -0.24)]
    hose = tube(path, [0.2] * len(path), 72, 14)
    hose.paint((1, 1, 1), 1.0, hose.along)
    bake_object("Hose", hose, root)
    # Aros del tubo y brida por donde entra en el vidrio.
    ctr = spline(np.array(path, float), 200)
    rings = []
    for k in (14, 52, 90, 128, 164):
        d = ctr[k + 1] - ctr[k - 1]
        rings.append(hoop(0.235, 0.035, BRONZE, ctr[k], d, 16, 7, GOLD_GLOSS))
    d = np.array([1.0, 0, -0.24])
    rings.append(lathe([(0.24, 0.0), (0.4, 0.02), (0.42, 0.08), (0.36, 0.14), (0.26, 0.2), (0.24, 0.26)], 20, GOLD, d * 0.93 + UP * 3.3, d,
                       gloss=GOLD_GLOSS))
    bake_object("HoseRings", join(rings), root)

    for i, (p, r) in enumerate(EYES):
        anchor(f"Eye{i}", root, p, r)
    export(OUT, args.blend)
    if args.preview:
        args.preview.mkdir(parents=True, exist_ok=True)
        import bpy

        for n in ("Belly", "Arm", "Lid", "Hose", "HoseRings"):
            bpy.data.objects[n]["skip"] = 1
        ex = []
        for p, r in EYES:
            e = ball(p, r, 14, 24)
            k = ((e.v - p) / r) @ (np.array([0.1, -0.1, -1.0]) / 1.01)
            ex.append(e.paint(mix(rgb("#fbfbff"), rgb("#120e1a"), (k > 0.85).astype(float)), 1.0))
        for s in (-1, 1):
            m = a if s > 0 else a.mirrored()
            ex.append(m.moved((1.62 * s, 2.02, -0.75)))
        ex.append(Geo(ball(BELLY_C, BELLY_R, 20, 30).v, ball((0, 0, 0), 1, 20, 30).f).paint(rgb("#9a4fd0"), 1.0))
        preview(args.preview / "glutton.png", ex, 3.8, (25, 100, 205), 0.5)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", type=Path)
    ap.add_argument("--blend", type=Path)
    build(ap.parse_args())
