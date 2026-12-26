#!/usr/bin/env python3
"""Ilustración de la pantalla de título: el aprendiz con su chispita ante el Cristal Madre.

    python3 tools/blender/title_scene.py [--layers world,front,icon] [--out DIR]

Monta la escena con los modelos del propio juego (castillo, montañas, bosque, casas) más el Cristal
Madre y el aprendiz de espaldas, que sólo existen aquí, y dibuja cada capa por separado con Cycles, al
doble de tamaño y con fondo transparente. `tools/title_art.py` las convierte en pixel art, pinta el cielo y
hace el logotipo y el icono. Requiere `pip install bpy`.
"""
import argparse
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import ROOT, Geo, ball, join, rgb, spline, to_blender, tube  # noqa: E402

GAME = ROOT / "game"
OUT = ROOT / "art_source" / "title"
W, H = 640, 360
PAD = 8  # margen por lado: las capas se mueven un poco con el ratón
# Cámara: mira al frente (+Y), con el horizonte a esta altura de la pantalla (px de 640x360).
HORIZON = 205
FOCAL = 686.0
FLOOR = -24.0  # el valle, por debajo de los ojos
FOG = rgb("#6a4fb0")
CRYSTAL_AT = (478, 330.0)  # px de pantalla y distancia
WIZARD_AT = (424, 18.6)
rng = np.random.default_rng(11)


def at_px(px, dist, z=None, py=None):
    """Punto del mundo que cae en la columna `px` a esa distancia (altura dada, o la fila `py`)."""
    if z is None:
        z = -(py - HORIZON) * dist / FOCAL
    return Vector(((px - W / 2) * dist / FOCAL, dist, z))


# --- Materiales ------------------------------------------------------------------------------


def painted(name, fog=0.0, emission=0.0):
    """Color por vértice (sRGB). `fog`: distancia a la que la niebla violeta tapa dos tercios.
    `emission`: luz propia."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    col = nt.nodes.new("ShaderNodeAttribute")
    col.attribute_name = "Color"
    gam = nt.nodes.new("ShaderNodeGamma")
    gam.inputs[1].default_value = 2.2
    nt.links.new(col.outputs["Color"], gam.inputs[0])
    if emission > 0.0:
        sh = nt.nodes.new("ShaderNodeEmission")
        sh.inputs[1].default_value = emission
    else:
        sh = nt.nodes.new("ShaderNodeBsdfDiffuse")
    nt.links.new(gam.outputs[0], sh.inputs[0])
    last = sh
    if fog > 0.0:
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs[0].default_value = (*(FOG**2.2), 1)
        mixer = nt.nodes.new("ShaderNodeMixShader")
        cam = nt.nodes.new("ShaderNodeCameraData")
        prev = cam.outputs["View Distance"]
        for op, k in (("DIVIDE", -fog), ("EXPONENT", None), ("SUBTRACT", None)):
            node = nt.nodes.new("ShaderNodeMath")
            node.operation = op
            if op == "SUBTRACT":
                node.inputs[0].default_value = 1.0
            nt.links.new(prev, node.inputs[1 if op == "SUBTRACT" else 0])
            if k is not None:
                node.inputs[1].default_value = k
            prev = node.outputs[0]
        nt.links.new(prev, mixer.inputs[0])
        nt.links.new(sh.outputs[0], mixer.inputs[1])
        nt.links.new(em.outputs[0], mixer.inputs[2])
        last = mixer
    nt.links.new(last.outputs[0], out.inputs[0])
    return m


# --- Piezas ----------------------------------------------------------------------------------

_models = {}


def load(name):
    """Mallas de un .glb del juego, por nombre."""
    if name not in _models:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(GAME / f"{name}.glb"))
        new = set(bpy.data.objects) - before
        _models[name] = {o.name.split(".")[0]: o.data for o in new if o.type == "MESH"}
        for o in new:
            bpy.data.objects.remove(o)
    return _models[name]


def put(layer, mesh, at, scale=1.0, turn=0.0, mat=None, center=None):
    """Copia de una malla en la capa. `center`: punto de la malla que va a `at`."""
    ob = bpy.data.objects.new(mesh.name, mesh)
    layer.objects.link(ob)
    if mat:
        if not mesh.materials:
            mesh.materials.append(mat)
        ob.material_slots[0].link = "OBJECT"
        ob.material_slots[0].material = mat
    c = Vector(center) if center is not None else Vector((0, 0, 0))
    s = Vector((scale,) * 3) if np.isscalar(scale) else Vector(scale)
    ob.matrix_world = (
        Matrix.Translation(Vector(at)) @ Matrix.Rotation(math.radians(turn), 4, "Z")
        @ Matrix.Diagonal((*s, 1)) @ Matrix.Translation(-c)
    )
    return ob


def raw_mesh(name, verts, faces, colors, smooth=False):
    """Malla con un color por cara (o por vértice si `colors` tiene uno por vértice)."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], [tuple(int(i) for i in f) for f in faces])
    colors = np.asarray(colors, float)
    attr = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    per_vertex = len(colors) == len(verts) and len(colors) != len(faces)
    data = []
    for p in me.polygons:
        for li in p.loop_indices:
            c = colors[me.loops[li].vertex_index if per_vertex else p.index]
            data.extend((*c, 1.0))
        p.use_smooth = smooth
    attr.data.foreach_set("color", data)
    return me


def geo_mesh(name, g: Geo):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in to_blender(g.v)], [], [t[::-1] for t in g.f])
    me.update()
    attr = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    attr.data.foreach_set("color", np.column_stack([g.c, np.ones(len(g.v))]).ravel())
    for p in me.polygons:
        p.use_smooth = True
    return me


# --- Cristal Madre ---------------------------------------------------------------------------

ICE = [rgb(c) for c in ("#2a2f7e", "#2f5fae", "#4a9ad0", "#86d4ea", "#c4f4fb", "#f4ffff")]


def ice(k):
    k = float(np.clip(k, 0, 1)) * (len(ICE) - 1)
    i = min(int(k), len(ICE) - 2)
    return ICE[i] * (1 - k + i) + ICE[i + 1] * (k - i)


def shard(layer, base, tip, radius, mats, sides=6, taper=0.82, shoulder=0.2, seed=0, thin=None):
    """Prisma facetado de `base` a `tip`: caras planas con degradado, cantos que brillan."""
    r = np.random.default_rng(seed)
    base, tip = np.asarray(base, float), np.asarray(tip, float)
    axis = tip - base
    length = np.linalg.norm(axis)
    axis /= length
    x = np.cross(axis, [0, 1, 0])
    x /= np.linalg.norm(x)
    y = np.cross(axis, x)
    phase = r.uniform(0, math.tau)
    ang = phase + (np.arange(sides) + r.uniform(-0.22, 0.22, sides)) * math.tau / sides
    rows = 7
    verts, faces, cols = [], [], []
    sh = 1.0 - shoulder * r.uniform(0.75, 1.25, sides)
    light = np.array([-0.72, -0.35, 0.6])
    light /= np.linalg.norm(light)
    ring = np.cos(ang)[:, None] * x + np.sin(ang)[:, None] * y
    line = lambda j, t: base + axis * length * sh[j] * t + ring[j] * radius * (1 - (1 - taper) * t)
    for j in range(sides):
        k = (j + 1) % sides
        n = np.cross(line(k, 0) - line(j, 0), line(j, 1) - line(j, 0))
        n /= np.linalg.norm(n)
        if np.dot(n, ring[j]) < 0:
            n = -n
        face = 0.42 + 0.44 * np.dot(n, light) + r.uniform(-0.05, 0.05)
        i0 = len(verts)
        for q in range(rows + 1):
            verts += [line(j, q / rows), line(k, q / rows)]
        for q in range(rows):
            a = i0 + q * 2
            faces.append((a, a + 1, a + 3, a + 2))
        for q in range(rows + 1):
            h = verts[i0 + q * 2][2] - FLOOR
            t = np.clip(h / 85.0, 0, 1)
            c = ice(face * (0.72 + 0.4 * t))
            heart = math.exp(-((h / 24.0) ** 2))
            c = c * (1 - 0.6 * heart) + rgb("#a24fe0") * 0.6 * heart * (0.6 + 0.7 * face)
            cols += [c, c]
        # Punta.
        i0 = len(verts)
        verts += [line(j, 1), line(k, 1), tip]
        faces.append((i0, i0 + 1, i0 + 2))
        c = ice(face + 0.16)
        cols += [c, c, ice(face + 0.3)]
    me = raw_mesh("shard", verts, faces, cols)
    put(layer, me, (0, 0, 0), mat=mats["glow"])
    # Cantos: un hilo de luz en cada arista.
    thin = thin or (0.16 if radius < 9 else 0.26)
    edges = []
    for j in range(sides):
        k = (j + 1) % sides
        edges += [(line(j, 0), line(j, 1)), (line(j, 1), line(k, 1)), (line(j, 1), tip)]
    for a, b in edges:
        wire(layer, a, b, thin, mats["edge"])
    return line


def wire(layer, a, b, width, mat):
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    x = d.orthogonal().normalized() * width
    y = d.cross(x)
    v = [p + o for p in (a, b) for o in (x, y, -x, -y)]
    f = [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)]
    put(layer, raw_mesh("edge", v, f, [(1, 1, 1)] * 4), (0, 0, 0), mat=mat)


def crystal(layer, mats):
    c = at_px(*CRYSTAL_AT, z=FLOOR)
    p = lambda dx, dy, dz: (c.x + dx, c.y + dy, FLOOR - 3 + dz)
    shard(layer, p(0, 0, 0), p(3, 0, 114), 17.5, mats, seed=3, taper=0.9, shoulder=0.24)
    ring = [  # desvío de la base, de la punta, alto y radio
        (-17, -6, -44, 66, 9.5, 5), (19, -7, 47, 58, 9.8, 6), (-9, -14, -19, 47, 8.0, 7),
        (12, -16, 24, 38, 7.6, 8), (-25, -3, -66, 37, 7.2, 9), (28, -4, 72, 32, 7.0, 10),
        (-15, 9, -26, 80, 8.0, 11), (15, 9, 28, 86, 8.0, 12), (0, -20, 2, 25, 6.6, 13),
        (-29, -11, -51, 18, 5.0, 14), (30, -12, 50, 17, 5.0, 15), (-20, -20, -30, 17, 4.4, 16),
        (22, -21, 31, 15, 4.2, 17), (-40, -5, -79, 15, 4.2, 18), (42, -6, 84, 14, 4.2, 19),
    ]
    for bx, by, tx, h, r, s in ring:
        shard(layer, p(bx, by, 0), p(tx, by * 1.5, h), r, mats, seed=s, shoulder=0.3)


def icon(layer, mats):
    """El Cristal Madre para el icono: pocas puntas y gordas, que se lean a 16 px."""
    for base, tip, radius, seed in [
        ((-9, 6), (-34, 58), 9.5, 5), ((10, 6), (35, 51), 9.5, 6), ((0, 0), (1, 90), 17.0, 3),
        ((-13, -14), (-25, 30), 8.0, 7), ((13, -16), (24, 26), 7.5, 8),
    ]:
        shard(layer, (base[0], base[1], FLOOR), (tip[0], base[1], FLOOR + tip[1]), radius, mats,
              seed=seed, taper=0.92, shoulder=0.3, thin=0.5)


# --- Aprendiz --------------------------------------------------------------------------------

ROBE, ROBE_D, GOLD = rgb("#5a3fb0"), rgb("#33206f"), rgb("#ffc65a")
SKIN, BOOT = rgb("#f0b088"), rgb("#3a2030")


def lathe(profile, color, sides=28, folds=0.0, n_folds=9, at=(0, 0, 0)):
    """Torneado (radio, alto) con pliegues que se abren hacia abajo."""
    pts = spline(np.asarray(profile, float), 22)
    v, c = [], []
    for i, (r, y) in enumerate(pts):
        k = 1 - i / (len(pts) - 1)
        for j in range(sides):
            a = math.tau * j / sides
            w = math.cos(a * n_folds)
            rr = r * (1 + folds * k * w)
            v.append((at[0] + math.cos(a) * rr, at[1] + y, at[2] + math.sin(a) * rr * 0.8))
            c.append(np.asarray(color) * (1 + 0.25 * folds * 6 * k * w))
    f = []
    for i in range(len(pts) - 1):
        for j in range(sides):
            q = (j + 1) % sides
            a, b = i * sides, (i + 1) * sides
            f.append((a + j, b + j, b + q, a + q))
    g = Geo(v, f)
    g.c = np.clip(np.array(c), 0, 1)
    return g


def wizard_geo():
    """De espaldas (el frente es -Z, hacia el cristal): 1,85 m con sombrero, la mano derecha en alto."""
    parts = [
        lathe([(0.47, 0.03), (0.40, 0.3), (0.29, 0.75), (0.22, 1.05), (0.2, 1.2), (0.08, 1.3)],
              ROBE, folds=0.09),
        lathe([(0.485, 0.02), (0.47, 0.06), (0.455, 0.1)], GOLD, folds=0.09),
        # Esclavina sobre los hombros, con su filo de oro.
        lathe([(0.34, 0.86), (0.3, 1.02), (0.24, 1.16), (0.1, 1.31)], ROBE_D, folds=0.05, n_folds=7),
        lathe([(0.35, 0.845), (0.345, 0.87), (0.335, 0.9)], GOLD, folds=0.05, n_folds=7),
        ball((0, 1.38, 0), (0.15, 0.16, 0.15)).paint(rgb("#8a4a2a")),
        ball((-0.13, 0.03, 0.05), (0.09, 0.07, 0.14)).paint(BOOT),
        ball((0.13, 0.03, 0.05), (0.09, 0.07, 0.14)).paint(BOOT),
        # Sombrero: ala ancha, cinta y cono que se dobla.
        ball((0, 1.45, 0), (0.44, 0.035, 0.42), sides=24).paint(ROBE_D),
        ball((0, 1.45, 0), (0.455, 0.018, 0.435), sides=24).paint(GOLD),
        tube([(0, 1.44, 0), (0.0, 1.62, 0), (-0.04, 1.82, 0.02), (-0.16, 1.97, 0.04),
              (-0.32, 1.98, 0.05)], [0.235, 0.17, 0.105, 0.06, 0.015], n=16, sides=16).paint(ROBE),
        tube([(0, 1.475, 0), (0, 1.55, 0)], [0.236, 0.212], n=4, sides=18).paint(GOLD),
        # Brazo derecho en alto con la manga caída; la izquierda, pegada al cuerpo.
        tube([(0.17, 1.17, -0.02), (0.38, 1.28, -0.1), (0.56, 1.5, -0.16)], [0.1, 0.12, 0.15],
             n=10, sides=12).paint(ROBE),
        tube([(0.555, 1.49, -0.158), (0.575, 1.52, -0.166)], [0.158, 0.158], n=3, sides=12).paint(GOLD),
        tube([(0.55, 1.48, -0.16), (0.63, 1.62, -0.18)], [0.05, 0.045], n=5, sides=8).paint(SKIN),
        ball((0.65, 1.66, -0.18), (0.065, 0.06, 0.06)).paint(SKIN),
        tube([(-0.17, 1.17, 0), (-0.3, 0.95, 0.02), (-0.34, 0.72, 0.0)], [0.1, 0.11, 0.13],
             n=10, sides=12).paint(ROBE),
        tube([(-0.34, 0.74, 0), (-0.342, 0.7, 0)], [0.14, 0.142], n=3, sides=12).paint(GOLD),
        ball((-0.345, 0.66, 0), (0.055, 0.07, 0.055)).paint(SKIN),
    ]
    return join(parts)


# --- Terreno ---------------------------------------------------------------------------------


def smooth_noise(x, y, seed):
    r = np.random.default_rng(seed)
    out = 0.0
    for k in range(5):
        a, p = r.uniform(0, math.tau, 2)
        f = 0.6 * 1.7**k
        out = out + np.sin((x * math.cos(a) + y * math.sin(a)) * f + p) / 1.6**k
    return out / 2.2


def hill_z(x, y):
    """La loma del aprendiz: sube hacia la derecha y se corta hacia el valle."""
    top = -2.86 + 0.07 * (x - 2.8) + 0.1 * smooth_noise(x, y, 4)
    top += 0.9 * np.clip((x - 5.5) / 5, 0, 1) ** 2 + 0.25 * np.clip((13 - y) / 6, 0, 1)
    lip = 20.6 + 0.8 * smooth_noise(x * 0.8, 0, 9)
    return top - 1.1 * np.clip(y - lip, 0, None) ** 1.6


def hill(layer, mats):
    xs, ys = np.linspace(-16, 16, 170), np.linspace(8, 26, 110)
    gx, gy = np.meshgrid(xs, ys)
    gz = hill_z(gx, gy)
    v = np.column_stack([gx.ravel(), gy.ravel(), gz.ravel()])
    n = smooth_noise(gx * 2.2, gy * 2.2, 21).ravel()
    col = np.where(n[:, None] > 0.15, rgb("#3f8f4e"), np.where(n[:, None] > -0.35, rgb("#2f7647"),
                                                              rgb("#235e41")))
    # Sendero hasta los pies del aprendiz.
    wx = at_px(*WIZARD_AT, z=0).x
    path = wx - 1.3 * np.sin((18.6 - v[:, 1]) * 0.28)
    d = np.abs(v[:, 0] - path) + 0.12 * n
    on = (d < 0.62) & (v[:, 1] < 19.2)
    col[on] = rgb("#a9805c")
    col[(d >= 0.62) & (d < 0.78) & (v[:, 1] < 19.3)] = rgb("#1f5238")
    nx = len(xs)
    f = [(a, a + 1, a + nx + 1, a + nx) for r in range(len(ys) - 1)
         for a in range(r * nx, r * nx + nx - 1)]
    put(layer, raw_mesh("hill", v, f, col, smooth=True), (0, 0, 0), mat=mats["near"])
    plants, nature = load("world/models/plants"), load("world/models/nature")
    for _ in range(420):
        y = rng.uniform(9.5, 20.4)
        x = rng.uniform(-9, 11)
        if abs(x - (wx - 1.3 * math.sin((18.6 - y) * 0.28))) < 0.75:
            continue
        flower = rng.random() < 0.3
        name = f"Flower{rng.integers(5)}" if flower else f"Grass{rng.integers(3)}"
        put(layer, plants[name], (x, y, float(hill_z(x, y)) - 0.02), rng.uniform(0.7, 1.25),
            rng.uniform(0, 360), mats["near"])
    for x, y, s, n in [(6.6, 17.5, 0.8, 0), (7.6, 18.2, 1.1, 1), (-1.0, 19.3, 0.6, 2), (0.6, 12.2, 0.4, 0),
                       (4.6, 19.8, 0.45, 2)]:
        put(layer, nature[f"Rock{n}"], (x, y, float(hill_z(x, y))), s, x * 77, mats["near"])
    # Abetos que enmarcan a la derecha, y el farol del camino.
    for x, y, s, n in [(9.9, 19.0, 1.2, "FirA"), (8.9, 20.6, 0.75, "FirB"), (9.6, 15.0, 1.0, "FirB")]:
        put(layer, nature[n], (x, y, float(hill_z(x, y)) - 0.2), s, x * 50, mats["near"])
    lx, ly = 1.15, 18.8
    lz = float(hill_z(lx, ly))
    put(layer, nature["LampPost"], (lx, ly, lz), 0.8, 20, mats["near"])
    put(layer, nature["LampGlow"], (lx, ly, lz), 0.8, 20, mats["lamp"])


def valley(layer, mats):
    """Suelo del valle, el bosque hasta el pie del cristal y la aldea con las ventanas encendidas."""
    v = [(-420, 90, FLOOR), (420, 90, FLOOR), (1200, 2200, FLOOR), (-1200, 2200, FLOOR)]
    put(layer, raw_mesh("floor", v, [(0, 1, 2, 3)], [rgb("#2c6a52")]), (0, 0, 0), mat=mats["far"])
    nature, realm = load("world/models/nature"), load("world/models/realm")
    c = at_px(*CRYSTAL_AT, z=FLOOR)
    houses = [(338, 205, 0), (358, 225, 2), (376, 200, 1), (318, 228, 1), (549, 210, 0), (570, 228, 1),
              (296, 208, 2)]
    spots = [at_px(px, d, z=FLOOR) for px, d, _ in houses]
    for s, (_, _, n) in zip(spots, houses):
        put(layer, realm[f"House{n}"], s, 0.95, rng.uniform(150, 210), mats["far"])
    put(layer, realm["Belfry"], at_px(347, 240, z=FLOOR), 0.9, 0, mats["far"])
    placed = 0
    while placed < 2100:
        d = 150 + 420 * rng.random() ** 1.2
        px = rng.uniform(-30, W + 30)
        p = at_px(px, d, z=FLOOR)
        if (p.x - c.x) ** 2 + ((p.y - c.y) * 1.5) ** 2 < 62**2 or (d < c.y and abs(p.x - c.x) < 48 and d > 215):
            continue
        # Claros: prados que serpentean entre el bosque.
        if smooth_noise(p.x * 0.035, p.y * 0.03, 31) > 0.42 and d < 300:
            continue
        if any((p - s).length < 11 or (abs(p.x - s.x) < 8 and 0 < s.y - p.y < 40) for s in spots):
            continue
        n = ["FirA", "FirB", "FirB", "OakA", "OakB"][rng.integers(5)]
        s = rng.uniform(0.95, 1.6)
        put(layer, nature[n], p, (s, s, s * rng.uniform(1, 1.25)), rng.uniform(0, 360),
            mats["far"])
        placed += 1


def peaks(layer, mats, dist, height, seed):
    """Cordillera de caras planas con nieve en lo alto; más baja detrás del cristal."""
    xs = np.linspace(-0.62, 0.62, 120) * dist
    ys = np.linspace(-0.09, 0.09, 13) * dist
    gx, gy = np.meshgrid(xs, ys)
    r = np.random.default_rng(seed)
    z = np.zeros_like(gx)
    for _ in range(26):
        cx, cy = r.uniform(-0.62, 0.62) * dist, r.uniform(-0.03, 0.03) * dist
        h = height * r.uniform(0.35, 1.0)
        w = h * r.uniform(0.9, 1.4)
        z = np.maximum(z, h - np.hypot(gx - cx, (gy - cy) * 1.1) * h / w)
    z += r.uniform(-0.05, 0.05, z.shape) * height
    v = np.column_stack([gx.ravel(), gy.ravel() + dist, z.ravel() + FLOOR])
    nx = len(xs)
    f = []
    for q in range(len(ys) - 1):
        for a in range(q * nx, q * nx + nx - 1):
            f += [(a, a + 1, a + nx), (a + 1, a + nx + 1, a + nx)]
    mid = np.array([v[list(t)][:, 2].mean() for t in f]) - FLOOR
    snow = mid > height * (0.42 + 0.1 * np.sin(np.arange(len(f)) * 1.7))
    col = np.where(snow[:, None], rgb("#eef2ff"), rgb("#5f62a8"))
    put(layer, raw_mesh("peaks", v, f, col), (0, 0, 0), mat=mats["far"])


def far(layer, mats):
    peaks(layer, mats, 1500, 330, 5)
    peaks(layer, mats, 1000, 130, 8)
    realm = load("world/models/realm")
    at = at_px(322, 470, z=FLOOR - 4)
    for n in ("CastleHill", "Castle"):
        put(layer, realm[n], at, 0.8, 0, mats["far"], center=(88, 217, 0))


# --- Escena ----------------------------------------------------------------------------------


def light(kind, name, color, energy, **kw):
    li = bpy.data.lights.new(name, kind)
    li.color = tuple(rgb(color) ** 2.2)
    li.energy = energy
    ob = bpy.data.objects.new(name, li)
    bpy.context.scene.collection.objects.link(ob)
    for k in ("location", "rotation_euler"):
        if k in kw:
            setattr(ob, k, kw.pop(k))
    for k, v in kw.items():
        setattr(li, k, v)
    return ob


def aim(ob, target):
    ob.rotation_euler = (Vector(target) - ob.location).to_track_quat("-Z", "Y").to_euler()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--layers", default="world,front,icon")
    ap.add_argument("--out", type=Path, default=OUT)
    ap.add_argument("--samples", type=int, default=24)
    args = ap.parse_args()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    mats = {
        "glow": painted("glow", emission=1.0), "edge": painted("edge", emission=1.0),
        "lamp": painted("lamp", emission=3.0), "near": painted("near"),
        "far": painted("far", fog=1500.0),
    }

    def world_layer(layer, mats):
        far(layer, mats)
        crystal(layer, mats)
        valley(layer, mats)

    build = {"world": world_layer, "front": hill, "icon": icon}
    wanted = args.layers.split(",")
    layers = {}
    for name in wanted:
        layers[name] = bpy.data.collections.new(name)
        sc.collection.children.link(layers[name])
        build[name](layers[name], mats)
    if "front" in wanted:
        w = at_px(*WIZARD_AT, z=0)
        z = float(hill_z(w.x, w.y))
        put(layers["front"], geo_mesh("wizard", wizard_geo()), (w.x, w.y, z), 1.12, 8, mats["near"])

    cam = bpy.data.cameras.new("cam")
    cam.sensor_width = 36.0
    cam.lens = 36.0 * FOCAL / (W + 2 * PAD)
    cam.shift_y = (HORIZON - H / 2) / (W + 2 * PAD)
    cam.clip_end = 5000
    co = bpy.data.objects.new("cam", cam)
    co.rotation_euler = (math.pi / 2, 0, 0)
    sc.collection.objects.link(co)
    sc.camera = co
    ico = bpy.data.objects.new("icon_cam", bpy.data.cameras.new("icon_cam"))
    ico.data.type, ico.data.ortho_scale, ico.data.clip_end = "ORTHO", 100.0, 1000
    ico.location, ico.rotation_euler = (0, -200, FLOOR + 47), (math.pi / 2, 0, 0)
    sc.collection.objects.link(ico)

    world = bpy.data.worlds.new("w")
    sc.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (*(rgb("#5c5fc8") ** 2.2), 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.75
    # Último sol, bajo y a la izquierda; el cristal ilumina de cara al que mira.
    sun = light("SUN", "sun", "#ffb27a", 3.2, angle=0.03)
    aim(sun, (0.75, 0.55, -0.42))
    c = at_px(*CRYSTAL_AT, z=30)
    glow = light("AREA", "crystal", "#7fe0ff", 9.0e5, location=(c.x, c.y - 40, 30), size=60)
    aim(glow, (c.x * 0.3, 60, FLOOR))
    near = light("AREA", "crystal_near", "#8fe6ff", 900, location=(5.5, 27, 5.0), size=5)
    aim(near, (2.4, 17, -2))
    w = at_px(*WIZARD_AT, z=0)
    z = float(hill_z(w.x, w.y))
    light("POINT", "spark", "#ff9a3a", 22, location=(w.x + 0.75, w.y - 0.35, z + 2.2),
          shadow_soft_size=0.1)
    light("POINT", "lamp", "#ffb04a", 26, location=(1.15, 18.5, float(hill_z(1.15, 18.8)) + 1.4),
          shadow_soft_size=0.1)

    sc.render.engine = "CYCLES"
    sc.cycles.samples = args.samples
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 2
    sc.render.film_transparent = True
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "Standard"
    args.out.mkdir(parents=True, exist_ok=True)
    for name in wanted:
        for k, col in layers.items():
            col.hide_render = k != name
        icon_shot = name == "icon"
        sc.camera = ico if icon_shot else co
        size = (512, 512) if icon_shot else ((W + 2 * PAD) * 2, (H + 2 * PAD) * 2)
        sc.render.resolution_x, sc.render.resolution_y = size
        sc.render.filepath = str(args.out / f"{name}.png")
        bpy.ops.render.render(write_still=True)
        print("capa", name)


if __name__ == "__main__":
    main()
