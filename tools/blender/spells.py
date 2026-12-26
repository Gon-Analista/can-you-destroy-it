"""Hechizos con cuerpo, modelados en Blender -> game/spells/models/*.glb

    python tools/blender/spells.py [nombres...] [--preview CARPETA] [--blend CARPETA]

Modelos (el frente, hacia donde vuelan, es -Z; miden ~1 de radio o de largo y el juego los escala):
  meteor       roca espacial tallada, con cráteres y grietas hondas (Meteoro)
  boulder      peñasco arrancado del suelo, en estratos y con vetas (Terremoto, Erupción)
  stone        canto con vetas (Tierra)
  fireball     Core (núcleo que hierve) y Shell (piel de lenguas de fuego) (Bola de Fuego)
  meteor_fire  Shell: las llamas que envuelven el meteoro, abiertas por delante
  ice_shard    cristal con hijuelos (Escarcha, Ventisca)
  ice_lance    lanza de hielo (Lanza de Hielo, Lanza Cargada, Eco de Hielo)
  stalactite   estalactita con su cepellón de roca (Lluvia de Estalactitas)
  ice_bloom, rock_bloom   corona de púas que brota donde golpean el hielo y la roca
  dragon_head, dragon_body, dragon_tail   el Dragón de Escarcha (Arte): cráneo, anillo y cola
  titan_head, titan_jaw, titan_chest, titan_shoulder, titan_arm, titan_forearm, titan_fist, titan_peak
               el Titán de Piedra (Arte), por piezas que flotan sueltas, y la montaña que arroja
  bits_ice, bits_rock     cuatro trozos en una malla; el shader de partículas enseña uno

El color no va en la malla: lo ponen los shaders con la rampa de cada hechizo. Las UV llevan datos:
  roca    UV.x = grieta (1 en el fondo), UV.y = luz (oclusión y aristas gastadas; 0,5 = neutro)
  hielo   UV.x = arista (1 en el borde de la cara), UV.y = a lo largo del cristal (1 en la punta)
          o, en la roca de la estalactita, 2
  fuego   UV.x = lengua (0 en la raíz, 1 en la punta), UV.y = pliegue (1 en lo hondo)
  trozos  UV.x = qué trozo ((i + 0,5) / 4), UV.y = luz
"""

import argparse
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector, noise

sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import (  # noqa: E402
    ROOT, Geo, ball, basis, bvh, chisel, decimate, export, join, new_scene, normals, sculpt, sstep, to_blender,
    tube, _mesh,
)

OUT = ROOT / "game/spells/models"
FWD = np.array([0.0, 0.0, -1.0])
BITS = 4


def unit(v):
    v = np.asarray(v, dtype=float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def fbm(p, scale, octaves=4, seed=0.0):
    """Ruido fractal (-1..1) en cada punto de `p`."""
    off = Vector((seed * 7.3, seed * 3.1, seed * 5.7))
    return np.array([noise.fractal(Vector(q) * scale + off, 1.0, 2.0, octaves) for q in p])


def set_data(g: Geo, u, v) -> Geo:
    """Datos de las UV (la pieza usa los dos huecos de `kit.Geo`: vaivén y brillo)."""
    n = len(g.v)
    g.sway = np.broadcast_to(np.asarray(u, float), (n,)).copy()
    g.gloss = np.broadcast_to(np.asarray(v, float), (n,)).copy()
    return g


def occlusion(g: Geo, reach, rays=36):
    """0..1: lo tapado que está cada vértice (pliegues y grietas)."""
    tree = bvh(g)
    n = normals(g)
    rng = np.random.default_rng(3)
    d = unit(rng.normal(size=(rays, 3)))
    out = np.zeros(len(g.v))
    for i, (p, nn) in enumerate(zip(g.v, n)):
        start = Vector(p + nn * reach * 0.03)
        tot = hit = 0.0
        for r in d:
            w = float(r @ nn)
            r = r if w >= 0.0 else -r
            w = abs(w)
            tot += w
            dist = tree.ray_cast(start, Vector(r), reach)[3]
            if dist is not None:
                hit += w * (1.0 - dist / reach)
        out[i] = hit / tot
    return out


def convexity(g: Geo):
    """Aristas salientes (> 0) y hondas (< 0): lo que asoma cada vértice sobre sus vecinos."""
    n = normals(g)
    acc = np.zeros(len(g.v))
    cnt = np.zeros(len(g.v))
    for f in g.f:
        for a, b in zip(f, f[1:] + f[:1]):
            e = g.v[a] - g.v[b]
            ln = np.linalg.norm(e) + 1e-9
            acc[a] += n[a] @ e / ln
            acc[b] -= n[b] @ e / ln
            cnt[a] += 1
            cnt[b] += 1
    return acc / np.maximum(cnt, 1)


# --- Roca --------------------------------------------------------------------------------------


def icosphere(sub) -> Geo:
    import bmesh

    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    g = Geo([tuple(v.co) for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces])
    bm.free()
    return g


def spread(n, rng, relax=30):
    """`n` direcciones repartidas por la esfera sin amontonarse."""
    p = unit(rng.normal(size=(n, 3)))
    for _ in range(relax):
        d = p[:, None] - p[None]
        r2 = (d**2).sum(-1) + np.eye(n)
        p = unit(p + 0.05 * (d / r2[..., None] ** 1.5).sum(1) / n * 4)
    return p


def rock(seed, tris, planes=20, craters=0, cells=16, crack=0.07, strata=0.0, stretch=(1, 1, 1),
         rough=0.03, sub=6) -> Geo:
    """Piedra tallada a golpes: una esfera recortada por planos, con cráteres, estratos y grietas
    que siguen celdas de voronoi. Al reducirla, los triángulos se quedan donde hay detalle."""
    rng = np.random.default_rng(seed)
    g = icosphere(sub)
    d = unit(g.v)
    # Caras de cantera: la más cercana de varios planos, con la arista algo redondeada.
    pn, ph = spread(planes, rng), rng.uniform(0.8, 1.0, planes)
    reach = ph / np.maximum(d @ pn.T, 0.12)
    r = -np.log(np.exp(-reach * 26.0).sum(1)) / 26.0
    r += fbm(d, 1.4, 3, seed) * 0.07 + fbm(d, 5.0, 4, seed + 1) * rough
    if strata:
        # Capas de sedimento: escalones a lo ancho, algo torcidos.
        h = d[:, 1] * 3.2 + d[:, 0] * 0.7 + fbm(d, 1.8, 2, seed + 2) * 0.9
        r += strata * (sstep(0.0, 0.25, h % 1.0) - (h % 1.0))
    # Cráteres: cuenco con el borde levantado.
    if craters:
        cn = spread(craters, rng)
        for c, w in zip(cn, rng.uniform(0.26, 0.55, craters)):
            x = np.arccos(np.clip(d @ c, -1, 1)) / w
            bowl = np.where(x < 1.0, (x * x - 1.0) * 0.55, 0.0)
            r += w * 0.6 * (bowl + 0.34 * np.exp(-(((x - 1.05) / 0.2) ** 2)))
    # Grietas: el borde entre las dos celdas más cercanas, con el trazo tembloroso.
    wob = np.stack([fbm(d, 3.2, 3, seed + 5 + i) for i in range(3)], 1) * 0.16
    dist = np.sort(np.linalg.norm((d + wob)[:, None] - spread(cells, rng)[None], axis=2), 1)
    edge = dist[:, 1] - dist[:, 0]
    # Unas anchas y otras casi cerradas.
    width = 0.035 + 0.05 * np.clip(fbm(d, 1.3, 2, seed + 9) + 0.4, 0.0, 1.0)
    groove = np.exp(-((edge / width) ** 2))
    r -= crack * groove
    g.v = d * r[:, None] * np.asarray(stretch)
    deep = groove
    # Los datos se leen después de reducir: del punto más cercano de la malla fina.
    fine = g
    out = decimate(fine, tris)
    from mathutils.kdtree import KDTree

    kd = KDTree(len(fine.v))
    for i, p in enumerate(fine.v):
        kd.insert(p, i)
    kd.balance()
    near = [kd.find(p)[1] for p in out.v]
    out.crack = deep[near]
    light = 0.5 - occlusion(out, 0.5) * 0.9 + np.clip(convexity(out) * 1.5, -0.15, 0.4)
    return set_data(out, sstep(0.35, 0.9, out.crack), np.clip(light, 0.0, 1.0))


# --- Hielo -------------------------------------------------------------------------------------


def facet(pts, along, rim) -> Geo:
    """Cara plana con un marco de ancho `rim`: el borde lleva arista 1 y el interior 0."""
    p = np.asarray(pts, float)
    c = p.mean(0)
    k = min(0.45, rim / max(np.linalg.norm(p - c, axis=1).mean(), 1e-6))
    q = p + (c - p) * k
    n = len(p)
    f = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    f.append(tuple(range(n, 2 * n)))
    a = np.asarray(along, float)
    g = Geo(np.vstack([p, q]), f)
    return set_data(g, [1.0] * n + [0.0] * n, np.concatenate([a, a + (a.mean() - a) * k]))


def crystal(base, axis, length, radius, rng, sides=6, shoulder=0.62, foot=0.12, rim=None) -> Geo:
    """Cristal hexagonal irregular: pie estrecho, fuste que engorda y punta descentrada."""
    x, y, z = basis(axis)
    base = np.asarray(base, float)
    ang = np.arange(sides) * math.tau / sides + rng.uniform(-0.2, 0.2, sides)
    rad = radius * rng.uniform(0.82, 1.15, sides)
    ring = np.cos(ang)[:, None] * x + np.sin(ang)[:, None] * z
    top_h = length * (shoulder + rng.uniform(-0.09, 0.09, sides))
    lo = base + ring * (rad * 0.62)[:, None] + y * length * foot
    hi = base + ring * rad[:, None] + y * top_h[:, None]
    tip = base + y * length + (x * rng.uniform(-1, 1) + z * rng.uniform(-1, 1)) * radius * 0.18
    root = base
    rim = rim or radius * 0.09
    parts = []
    for i in range(sides):
        j = (i + 1) % sides
        parts.append(facet([lo[j], lo[i], hi[i], hi[j]], [foot, foot, shoulder, shoulder], rim))
        parts.append(facet([hi[j], hi[i], tip], [shoulder, shoulder, 1.0], rim))
        parts.append(facet([lo[i], lo[j], root], [foot, foot, 0.0], rim))
    return join(parts)


def ice_shard(rng):
    parts = [crystal((0, 0, 0.62), FWD, 1.62, 0.36, rng, shoulder=0.55, foot=0.3)]
    for k in range(5):
        a = math.tau * k / 5 + 0.4
        out = np.array([math.cos(a), math.sin(a), 0.0])
        ax = FWD * rng.uniform(0.75, 1.1) + out * rng.uniform(0.6, 0.85)
        parts.append(crystal(out * 0.1 + (0, 0, 0.42), ax, rng.uniform(0.55, 0.85), 0.14, rng))
    return join(parts)


def ice_lance(rng):
    """Punta larga de tres cristales trenzados, guarda de púas hacia atrás y cola afilada."""
    parts = [crystal((0, 0, 0.35), FWD, 1.65, 0.15, rng, shoulder=0.42, foot=0.1)]
    for k in range(3):
        a = math.tau * k / 3 + 0.3
        out = np.array([math.cos(a), math.sin(a), 0.0])
        parts.append(crystal(out * 0.07 + (0, 0, 0.3), FWD + out * 0.07, rng.uniform(0.95, 1.15),
                             0.085, rng, shoulder=0.5))
    for row, (z, n, ln, r) in enumerate([(0.12, 6, 0.46, 0.055), (0.34, 5, 0.36, 0.05)]):
        for k in range(n):
            a = math.tau * (k + 0.5 * row) / n + rng.uniform(-0.15, 0.15)
            out = np.array([math.cos(a), math.sin(a), 0.0])
            parts.append(crystal(out * 0.05 + (0, 0, z), out - FWD * rng.uniform(0.9, 1.3),
                                 ln * rng.uniform(0.8, 1.15), r, rng))
    parts.append(crystal((0, 0, 0.2), -FWD, 0.8, 0.075, rng, shoulder=0.35))
    return join(parts)


def stalactite(rng):
    parts = [crystal((0, 0, 0.55), FWD, 1.6, 0.25, rng, sides=7, shoulder=0.25, foot=0.05)]
    for k in range(6):
        a = math.tau * k / 6 + rng.uniform(-0.2, 0.2)
        out = np.array([math.cos(a), math.sin(a), 0.0])
        parts.append(crystal(out * 0.24 + (0, 0, 0.5), FWD + out * 0.1, rng.uniform(0.5, 1.0),
                             0.11, rng, shoulder=0.25, foot=0.05))
    cap = rock(21, 420, planes=14, cells=9, crack=0.05, sub=5)
    cap.v = cap.v * (0.44, 0.44, 0.24) + (0, 0, 0.6)
    # La roca se reconoce por UV.y >= 2: 2 + luz.
    parts.append(set_data(cap, 0.0, 2.0 + cap.gloss))
    return join(parts)


def bloom(rng, spike, n=15):
    """Corona de púas sobre el plano XZ que se abre hacia +Y."""
    parts = []
    for k in range(n):
        t = (k + 0.5) / n
        a = k * 2.39996
        lean = math.sqrt(t) * 1.15
        out = np.array([math.cos(a), 0.0, math.sin(a)])
        ax = out * math.sin(lean) + np.array([0, math.cos(lean), 0])
        ln = (1.0 - 0.45 * t) * rng.uniform(0.75, 1.1)
        parts.append(spike(out * 0.3 * math.sqrt(t) - ax * 0.1, ax, ln, 0.15 * (1.0 - 0.35 * t), rng))
    return join(parts)


def rock_spike(base, axis, length, radius, rng) -> Geo:
    """Losa de piedra puntiaguda (la misma talla del cristal, más chata y con luz de roca)."""
    g = crystal(base, axis, length, radius * 1.5, rng, sides=5, shoulder=0.5, foot=0.0)
    along = g.gloss.copy()
    return set_data(g, sstep(0.35, 0.0, along) * 0.8, 0.25 + 0.3 * along + 0.25 * g.sway)


def bits(kind):
    """Cuatro trozos distintos, todos centrados: el shader esconde los tres que no tocan."""
    parts = []
    for i in range(BITS):
        rng = np.random.default_rng(100 + i)
        if kind == "ice":
            g = crystal((0, 0, 0.5), FWD, 1.0, 0.24 + 0.05 * i, rng, sides=5, shoulder=0.5, foot=0.3)
            light = 0.35 + 0.65 * g.sway
        else:
            g = rock(50 + i, 90, planes=9, cells=5, crack=0.0, sub=4,
                     stretch=rng.uniform(0.6, 1.0, 3))
            g.v *= 0.55
            light = g.gloss
        parts.append(set_data(g, (i + 0.5) / BITS, light))
    return join(parts)


# --- Dragón de Escarcha (Arte) -------------------------------------------------------------------


def spike(base, axis, length, radius, rng, flat=1.0, shoulder=0.35, sides=5) -> Geo:
    """Púa tallada; `flat` < 1 la aplasta de lado (aletas y crestas)."""
    g = crystal((0, 0, 0), FWD, length, radius, rng, sides=sides, shoulder=shoulder, foot=0.05)
    g.v = g.v * (flat, 1.0, 1.0)
    x, y, z = basis(axis)
    # FWD (-Z) pasa a `axis`; el lado ancho (Y) queda en el plano vertical del eje.
    up = np.array([0.0, 1.0, 0.0])
    side = unit(np.cross(y, up)) if abs(np.dot(y, up)) < 0.98 else np.array([1.0, 0.0, 0.0])
    top = np.cross(side, y)
    m = np.column_stack([side, top, -y])
    g.v = g.v @ m.T + np.asarray(base, float)
    return g


def both(fn):
    """Lo mismo a los dos lados (x y -x), dando la vuelta a las caras del reflejado."""
    a = fn(1.0)
    b = fn(1.0)
    b.v = b.v * (-1.0, 1.0, 1.0)
    b.f = [tuple(reversed(q)) for q in b.f]
    return [a, b]


def dragon_head(_rng):
    """Cráneo afilado con las fauces abiertas, cuernos hacia atrás y melena de púas."""
    seed = lambda i: np.random.default_rng(200 + i)
    parts = [
        # Morro, frente y nuca.
        spike((0, 0.1, 0.25), (0, -0.1, -1), 1.75, 0.36, seed(0), flat=0.8, sides=6),
        spike((0, 0.2, 0.55), (0, 0.12, -1), 1.05, 0.44, seed(1), flat=0.95, sides=7),
        spike((0, 0.05, -0.1), (0, 0.1, 1), 1.2, 0.48, seed(2), sides=7),
        # Mandíbula abierta.
        spike((0, -0.2, 0.3), (0, -0.42, -1), 1.35, 0.24, seed(3), flat=1.05, sides=6),
        # Cresta de la nariz.
        spike((0, 0.33, -0.55), (0, 1.0, 0.35), 0.38, 0.1, seed(4), flat=0.5),
    ]
    parts += both(lambda s: spike((0.24, 0.34, 0.2), (0.42, 0.55, 1.0), 1.75, 0.15, seed(5)))
    parts += both(lambda s: spike((0.36, 0.12, 0.3), (0.75, 0.2, 1.0), 1.15, 0.12, seed(6)))
    parts += both(lambda s: spike((0.3, -0.12, 0.35), (0.7, -0.35, 1.0), 0.95, 0.11, seed(7)))
    parts += both(lambda s: spike((0.2, 0.3, -0.25), (0.35, 0.55, 0.5), 0.5, 0.1, seed(8)))
    # Colmillos arriba y abajo.
    for k, z in enumerate((-1.15, -0.85, -0.55)):
        parts += both(lambda s, z=z, k=k: spike(
            (0.12 + 0.05 * k, -0.08, z), (0.06, -1, -0.1), 0.3 - 0.05 * k, 0.05, seed(10 + k)))
    for k, z in enumerate((-0.8, -0.5)):
        parts += both(lambda s, z=z, k=k: spike(
            (0.12, -0.42 + 0.12 * k, z), (0.06, 1, -0.2), 0.22, 0.04, seed(14 + k)))
    return join(parts)


def dragon_body(_rng):
    """Anillo del cuerpo: tronco tallado, cresta dorsal y escamas laterales hacia atrás."""
    seed = lambda i: np.random.default_rng(240 + i)
    parts = [
        spike((0, 0, -0.62), (0, 0, 1), 1.55, 0.46, seed(0), sides=8, shoulder=0.4),
        spike((0, 0, 0.62), (0, 0, -1), 1.4, 0.42, seed(1), sides=8, shoulder=0.4),
        spike((0, 0.3, 0.0), (0, 1.0, 0.75), 0.95, 0.2, seed(2), flat=0.35),
        spike((0, 0.28, -0.4), (0, 1.0, 0.8), 0.6, 0.15, seed(3), flat=0.35),
    ]
    parts += both(lambda s: spike((0.32, 0.05, -0.1), (0.8, 0.25, 1.0), 0.8, 0.14, seed(4), flat=0.6))
    parts += both(lambda s: spike((0.3, -0.18, 0.1), (0.7, -0.5, 1.0), 0.6, 0.12, seed(5), flat=0.6))
    return join(parts)


def dragon_tail(_rng):
    """Cola: se afila y se abre en un abanico de púas."""
    seed = lambda i: np.random.default_rng(270 + i)
    parts = [spike((0, 0, -0.6), (0, 0, 1), 2.6, 0.4, seed(0), sides=7, shoulder=0.2)]
    parts += [spike((0, 0.05, 0.7), (0, 0.8, 1.0), 1.1, 0.16, seed(1), flat=0.4)]
    parts += [spike((0, -0.05, 0.8), (0, -0.7, 1.0), 0.9, 0.14, seed(2), flat=0.4)]
    parts += both(lambda s: spike((0.08, 0, 0.7), (0.75, 0.1, 1.0), 1.15, 0.15, seed(3), flat=0.5))
    parts += both(lambda s: spike((0.1, 0, 0.3), (0.6, 0.3, 1.0), 0.7, 0.12, seed(4), flat=0.5))
    return join(parts)


# --- Titán de Piedra (Arte) ----------------------------------------------------------------------


def lump(seed, at, size, tris=520, turn=0.0, **kw) -> Geo:
    """Bloque de cantera de medio lado `size` puesto en `at`, girado `turn` sobre X."""
    g = rock(seed, tris, **{"planes": 11, "cells": 7, "crack": 0.05, "sub": 5, **kw})
    # Sin costuras de brasas en cada bloque: sólo las grietas más hondas.
    g.sway = sstep(0.8, 1.0, g.sway) * 0.6
    c, s = math.cos(turn), math.sin(turn)
    v = g.v * np.asarray(size, float)
    g.v = v @ np.array([[1, 0, 0], [0, c, s], [0, -s, c]]) + np.asarray(at, float)
    return g


def carve(parts, tris, planes, seed, voxel=0.045, rough=0.02) -> Geo:
    """Funde las piezas en un solo bloque de piedra y lo talla en `planes` caras, con los pliegues
    hondos y los cantos gastados (UV.y). Sin brasas: las vetas las pone el shader."""
    g = sculpt(parts, voxel, tris * 3, smooth=3)
    g.v = g.v + normals(g) * (fbm(g.v, 3.2, 3, seed) * rough * 2.0)[:, None]
    g = decimate(g, tris)
    g.c = np.zeros_like(g.v)
    out = chisel(g, planes, 1.0, 1.0, seed)
    edge = np.clip(out.c[:, 0] / 0.12, 0.0, 1.0)
    # La luz se mide en la piel cerrada: la tallada tiene los vértices de cada cara sueltos.
    from mathutils.kdtree import KDTree

    dark = occlusion(g, 0.45)
    kd = KDTree(len(g.v))
    for i, p in enumerate(g.v):
        kd.insert(p, i)
    kd.balance()
    near = [kd.find(p)[1] for p in out.v]
    return set_data(out, 0.0, np.clip(0.56 - dark[near] * 0.95 + edge * 0.3, 0.0, 1.0))


def ember(at, size) -> Geo:
    """Hueco encendido (ojos, boca, corazón): todo grieta."""
    g = icosphere(2)
    g.v = g.v * np.asarray(size, float) + np.asarray(at, float)
    return set_data(g, 1.0, 0.5)


def crag(base, axis, length, radius, seed) -> Geo:
    g = rock_spike(np.asarray(base, float), axis, length, radius, np.random.default_rng(seed))
    g.sway = g.sway * 0.0
    return g


def pair(at, size, axis=None):
    """Una bola a cada lado."""
    x, y, z = at
    return [ball((s * x, y, z), size, 10, 16, None if axis is None else (s * axis[0], axis[1], axis[2]))
            for s in (1.0, -1.0)]


def titan_head(_rng):
    """Cráneo de ídolo: ceño que tapa los ojos, pómulos, dientes de arriba y dos cuernos enormes que
    se cierran hacia delante. La mandíbula es otra pieza: la abre para rugir."""
    skull = [
        ball((0, 0.1, 0.06), (0.47, 0.5, 0.52), 12, 18),
        ball((0, 0.24, -0.4), (0.5, 0.13, 0.2), 10, 16),
        ball((0, -0.03, -0.5), (0.1, 0.24, 0.13), 8, 12),
        ball((0, -0.24, -0.36), (0.3, 0.12, 0.2), 8, 14),
        *pair((0.33, -0.12, -0.3), (0.17, 0.21, 0.22)),
        *pair((0.4, 0.28, -0.1), (0.2, 0.2, 0.26)),
    ]
    parts = [carve(skull, 1500, 80, 301, 0.032, 0.012)]
    parts += both(lambda s: ember((0.2, 0.05, -0.47), (0.12, 0.07, 0.09)))
    parts.append(ember((0, -0.36, -0.2), (0.25, 0.1, 0.24)))
    parts += both(lambda s: carve([
        tube([(0.36, 0.34, 0.02), (0.86, 0.5, 0.16), (1.24, 0.95, 0.06), (1.22, 1.5, -0.28), (0.98, 1.8, -0.62)],
             [0.25, 0.22, 0.17, 0.1, 0.015], 26, 10),
        *[ball(c, r, 6, 12, a) for c, r, a in (
            ((0.6, 0.41, 0.1), (0.29, 0.06, 0.29), (1, 0.3, 0.2)),
            ((0.88, 0.52, 0.16), (0.27, 0.06, 0.27), (0.9, 0.7, 0)),
            ((1.13, 0.77, 0.12), (0.23, 0.05, 0.23), (0.5, 1, -0.1)))],
    ], 620, 46, 302, 0.035, 0.0))
    # Dientes y una cresta corta: los cuernos mandan.
    parts += both(lambda s: crag((0.1, -0.3, -0.5), (0.05, -1.0, -0.1), 0.17, 0.05, 303))
    parts += both(lambda s: crag((0.24, -0.29, -0.42), (0.1, -1.0, -0.1), 0.24, 0.06, 304))
    for k in range(3):
        parts.append(crag((0, 0.46 - 0.04 * k, -0.22 + 0.26 * k), (0, 1.0, 0.35 + 0.3 * k), 0.42, 0.12, 305 + k))
    return join(parts)


def titan_jaw(_rng):
    """Mandíbula, con la bisagra en el origen."""
    parts = [carve([
        ball((0, -0.17, -0.42), (0.34, 0.15, 0.2), 10, 16),
        ball((0, -0.24, -0.52), (0.2, 0.15, 0.14), 8, 12),
        *pair((0.33, -0.07, -0.16), (0.12, 0.17, 0.34)),
    ], 620, 40, 391, 0.03, 0.01)]
    parts += both(lambda s: crag((0.16, -0.1, -0.52), (0.1, 1.0, -0.15), 0.26, 0.06, 392))
    parts += both(lambda s: crag((0.28, -0.08, -0.38), (0.15, 1.0, -0.05), 0.18, 0.05, 393))
    # Barba de estalactitas.
    for k, x in enumerate((-0.2, -0.07, 0.08, 0.21)):
        parts.append(crag((x, -0.25, -0.46), (x * 0.6, -1.0, -0.1), 0.42 - 0.1 * (k % 2), 0.08, 394 + k))
    return join(parts)


def titan_chest(_rng):
    """Torso de coloso: pectorales, abdominales de sillería, cintura estrecha y caderas; en el
    esternón, un hogar encendido con su corona de losas."""
    body = [
        ball((0, 0.36, 0.08), (1.22, 0.78, 0.72), 14, 22),
        *pair((0.56, 0.48, -0.42), (0.58, 0.42, 0.36), (0.25, 1, 0.1)),
        *pair((0.62, 1.0, 0.18), (0.62, 0.3, 0.44), (-0.45, 1, 0)),
        ball((0, 1.12, 0.12), (0.4, 0.42, 0.4), 10, 16),
        ball((0, -0.62, 0.08), (0.66, 0.75, 0.46), 12, 18),
        *pair((0.62, -0.32, -0.05), (0.26, 0.62, 0.4), (0.35, 1, 0)),
        ball((0, -1.42, 0.05), (1.0, 0.42, 0.66), 12, 20),
        *pair((0.95, 0.15, 0.2), (0.4, 0.62, 0.45)),
    ]
    for k, y in enumerate((-0.3, -0.62, -0.94)):
        body += pair((0.22, y, -0.42 + 0.02 * k), (0.215 - 0.012 * k, 0.15, 0.16))
    parts = [carve(body, 3000, 150, 311, 0.045, 0.02), ember((0, 0.3, -0.72), (0.27, 0.3, 0.12))]
    for k in range(8):
        a = math.tau * (k + 0.5) / 8
        out = np.array([math.cos(a), math.sin(a), 0.0])
        parts.append(crag(out * 0.27 + (0, 0.3, -0.7), out + (0, 0, -0.85), 0.42, 0.13, 312 + k))
    for k, (x, y, ln) in enumerate(((0.3, 0.95, 1.5), (0.72, 0.75, 1.15), (0.3, 0.25, 1.1), (0.75, 0.1, 0.8))):
        parts += both(lambda s, x=x, y=y, ln=ln, k=k: crag(
            (x, y, 0.5), (0.3 + 0.2 * k, 0.9 - 0.2 * k, 1.0), ln, 0.24, 322 + k))
    return join(parts)


def titan_shoulder(_rng):
    """Hombrera de losas montadas unas sobre otras, con tres riscos hacia fuera."""
    parts = [
        carve([ball((0, 0, 0), (0.66, 0.6, 0.64), 12, 18)], 420, 30, 331),
        carve([ball((0.1, 0.24, 0), (0.86, 0.34, 0.86), 12, 20, (0.35, 1, 0))], 520, 26, 332, 0.045, 0.03),
        carve([ball((0.3, 0.02, 0), (0.74, 0.24, 0.8), 12, 20, (0.8, 1, 0))], 460, 24, 333, 0.045, 0.03),
    ]
    for k, (x, z, ln) in enumerate(((0.5, 0.0, 1.35), (0.25, 0.38, 0.95), (0.25, -0.38, 0.95))):
        parts.append(crag((x, 0.35, z), (0.55, 1.0, 0.9 * z), ln, 0.25, 334 + k))
    return join(parts)


def titan_arm(_rng):
    """Brazo, a lo largo de -Z."""
    return carve([
        tube([(0, 0, 0.62), (0, 0.04, 0.2), (0, 0.02, -0.3), (0, 0, -0.66)], [0.36, 0.47, 0.42, 0.3], 16, 14),
        ball((0, 0.24, 0.05), (0.32, 0.26, 0.42), 10, 14),
    ], 760, 44, 341)


def titan_forearm(_rng):
    """Antebrazo que engorda hacia la muñeca (-Z), con tres brazaletes y el fuego entre ellos."""
    parts = [carve([
        tube([(0, 0, 0.8), (0, 0.03, 0.3), (0, 0, -0.3), (0, 0, -0.85)], [0.36, 0.56, 0.6, 0.5], 18, 16)],
        900, 50, 351)]
    for k, (z, r) in enumerate(((0.12, 0.7), (-0.32, 0.76), (-0.76, 0.72))):
        parts.append(carve([ball((0, 0, z), (r, 0.15, r), 10, 22, (0, 0, 1))], 420, 26, 352 + k, 0.04, 0.02))
        if k:
            parts.append(set_data(ball((0, 0, z + 0.22), (r * 0.9, 0.05, r * 0.9), 6, 20, (0, 0, 1)), 1.0, 0.5))
    for k in range(4):
        a = math.tau * (k + 0.5) / 4
        out = np.array([math.cos(a), math.sin(a), 0.0])
        parts.append(crag(out * 0.55 + (0, 0, -0.25), out * 0.6 + (0, 0, 1.0), 1.15, 0.2, 356 + k))
    return join(parts)


def titan_fist(_rng):
    """Puño cerrado que golpea hacia -Z: cuatro dedos enroscados, nudillos de risco y el pulgar."""
    parts = [carve([
        ball((0, 0.02, 0.1), (0.74, 0.5, 0.55), 12, 18),
        ball((0, 0.22, -0.2), (0.7, 0.26, 0.36), 10, 18),
        ball((0, 0, 0.55), (0.46, 0.42, 0.3), 10, 16),
    ], 900, 48, 361)]
    for k in range(4):
        x = -0.54 + 0.36 * k
        low = 0.05 * abs(k - 1.4)
        parts.append(carve([tube(
            [(x, 0.3, -0.12), (x, 0.36 - low, -0.55), (x, 0.08, -0.82 + low), (x, -0.26, -0.68), (x, -0.3, -0.3)],
            [0.17, 0.19, 0.185, 0.17, 0.14], 16, 10)], 330, 22, 362 + k, 0.035, 0.008))
        parts.append(crag((x, 0.44 - low, -0.52), (0.0, 0.75, -1.0), 0.42, 0.13, 367 + k))
    parts.append(carve([tube([(0.72, -0.05, 0.1), (0.8, -0.2, -0.35), (0.45, -0.34, -0.78), (0.1, -0.36, -0.86)],
                             [0.2, 0.22, 0.2, 0.15], 16, 10)], 360, 24, 372, 0.035, 0.008))
    return join(parts)


def titan_peak(_rng):
    """Una montaña arrancada de cuajo: cumbres arriba y raíz de roca partida abajo."""
    parts = [
        lump(371, (0, -0.1, 0), (1.05, 0.5, 1.0), 1500, planes=18, cells=16, crack=0.08),
        lump(372, (0.05, -0.6, 0), (0.7, 0.6, 0.66), 800, planes=13, crack=0.08),
        lump(373, (-0.1, 0.45, 0.05), (0.62, 0.62, 0.6), 900, planes=12),
        lump(374, (0.5, 0.25, -0.2), (0.42, 0.45, 0.42), 420),
    ]
    rng = np.random.default_rng(375)
    for k in range(9):
        a = k * 2.39996
        r = 0.0 if k == 0 else 0.3 + 0.06 * k
        up = np.array([math.cos(a) * r * 0.35, 1.0, math.sin(a) * r * 0.35])
        # Una cumbre que manda y sus contrafuertes, anchos de base: montaña y no erizo.
        parts.append(crag((math.cos(a) * r, -0.1, math.sin(a) * r), up, 2.1 if k == 0 else 1.3 - 0.07 * k,
                          0.62 if k == 0 else 0.4, 376 + k))
        parts.append(crag((math.cos(a) * r, -0.5, math.sin(a) * r), up * (1, -1, 1),
                          rng.uniform(0.7, 1.1), 0.24, 390 + k))
    return join(parts)


# --- Fuego -------------------------------------------------------------------------------------


def flames(seed, tongues, core, length, tris, open_front=False) -> Geo:
    """Piel de fuego: lenguas que nacen en la bola, se pegan a ella y se escapan hacia atrás (+Z)
    en espiral, fundidas en una sola malla."""
    rng = np.random.default_rng(seed)
    parts = [] if open_front else [Geo(icosphere(4).v * core, icosphere(4).f)]
    for k in range(tongues):
        t = (k + 0.5) / tongues
        # De casi el frente (o de antes del ecuador, si va abierta) hasta la cola.
        polar = (0.3 + 0.5 * t if open_front else 0.2 + 0.72 * t) * math.pi
        a = k * 2.39996 + rng.uniform(-0.25, 0.25)
        ln = length * rng.uniform(0.6, 1.2) * (0.5 + 0.5 * t)
        w = 0.27 * rng.uniform(0.75, 1.2)
        pts = []
        for s in np.linspace(0, 1, 7):
            # Se arrastra por la bola, se despega pasado el ecuador y ondea hacia atrás girando.
            p = max(polar, min(polar + s * 1.3, math.pi * 0.62))
            z = -math.cos(p) * core + max(0.0, s - 0.2) * ln
            rr = math.sin(p) * core * (1.0 + 0.16 * math.sin(s * math.pi) - 0.3 * s * s)
            b = a + s * 0.8
            wave = 0.09 * math.sin(s * 7.0 + k)
            pts.append((math.cos(b) * (rr + wave), math.sin(b) * (rr + wave), z))
        # Hoja de llama: afilada por los dos lados y algo aplastada contra la bola.
        mid = np.array(pts[3]) * (1, 1, 0)
        parts.append(tube(pts, [w * q for q in (0.12, 0.7, 1.0, 0.95, 0.68, 0.36, 0.03)], 16, 8,
                          0.75, hint=unit(mid + 1e-4)))
    g = sculpt(parts, 0.036, tris, 2)
    back = sstep(core * 0.35, core + length * 0.75, g.v[:, 2])
    out = sstep(core * 1.0, core * 1.35, np.linalg.norm(g.v[:, :2], axis=1))
    return set_data(g, np.clip(back + 0.25 * out, 0, 1), np.clip(occlusion(g, 0.6) * 1.8, 0, 1))


def boiling_core() -> Geo:
    """Bola con bultos de coliflor: lo que arde por dentro."""
    g = icosphere(4)
    d = unit(g.v)
    p = spread(26, np.random.default_rng(9))
    near = np.sort(np.linalg.norm(d[:, None] - p[None], axis=2), 1)
    lump = np.sqrt(np.clip(1.0 - (near[:, 0] / 0.46) ** 2, 0, 1))
    g.v = d * (0.78 + 0.16 * lump)[:, None]
    return set_data(g, 0.0, 1.0 - lump)


# --- Salida ------------------------------------------------------------------------------------


def put(name, g: Geo, root, sharp_deg=None, flat=False):
    """Objeto final sólo con normales y UV (sin color por vértice)."""
    me = _mesh(g, name)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.parent = root
    if flat:
        me.shade_flat()
    else:
        me.shade_smooth()
        if sharp_deg:
            me.set_sharp_from_angle(angle=math.radians(sharp_deg))
    uv = me.uv_layers.new(name="UVMap")
    idx = np.empty(len(me.loops), dtype=np.int32)
    me.loops.foreach_get("vertex_index", idx)
    # El exportador da la vuelta a V.
    uv.data.foreach_set("uv", np.column_stack([g.sway, 1.0 - g.gloss])[idx].ravel())
    return ob


def rock_model(**kw):
    return lambda root, name: put(name, rock(**kw), root, sharp_deg=32)


def ice_model(fn, seed):
    return lambda root, name: put(name, fn(np.random.default_rng(seed)), root, flat=True)


def titan_model(fn):
    return lambda root, name: put(name, fn(None), root, sharp_deg=26)


def fireball(root, _name):
    put("Core", boiling_core(), root)
    put("Shell", flames(5, 34, 0.86, 1.9, 5600), root)


MODELS = {
    "meteor": rock_model(seed=4, tris=5200, planes=18, craters=8, cells=15, crack=0.1,
                         stretch=(0.95, 0.88, 1.12)),
    "boulder": rock_model(seed=12, tris=3600, planes=15, cells=13, crack=0.07, strata=0.05,
                          stretch=(1.05, 0.92, 1.0)),
    "stone": rock_model(seed=31, tris=1300, planes=12, cells=8, crack=0.08, stretch=(1.0, 0.85, 1.1),
                        sub=5),
    "fireball": fireball,
    "meteor_fire": lambda root, _n: put("Shell", flames(8, 30, 1.0, 3.0, 5200, True), root),
    "ice_shard": ice_model(ice_shard, 3),
    "ice_lance": ice_model(ice_lance, 7),
    "stalactite": ice_model(stalactite, 11),
    "ice_bloom": ice_model(lambda r: bloom(r, crystal), 13),
    "rock_bloom": ice_model(lambda r: bloom(r, rock_spike, 13), 17),
    "dragon_head": ice_model(dragon_head, 0),
    "dragon_body": ice_model(dragon_body, 0),
    "dragon_tail": ice_model(dragon_tail, 0),
    **{f"titan_{n}": titan_model(fn) for n, fn in (
        ("head", titan_head), ("jaw", titan_jaw), ("chest", titan_chest), ("shoulder", titan_shoulder), ("arm", titan_arm),
        ("forearm", titan_forearm), ("fist", titan_fist), ("peak", titan_peak))},
    "bits_ice": ice_model(lambda _r: bits("ice"), 0),
    "bits_rock": ice_model(lambda _r: bits("rock"), 0),
}


def preview(path: Path):
    """Workbench no va sin pantalla: Cycles con pocas muestras; el rojo son los datos de UV.x."""
    sc = bpy.context.scene
    mat = bpy.data.materials.new("prev")
    mat.use_nodes = True
    nt = mat.node_tree
    uv = nt.nodes.new("ShaderNodeUVMap")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs[6].default_value = (0.35, 0.35, 0.38, 1)
    mix.inputs[7].default_value = (1.0, 0.25, 0.03, 1)
    nt.links.new(uv.outputs[0], sep.inputs[0])
    nt.links.new(sep.outputs[0], mix.inputs[0])
    nt.links.new(mix.outputs[2], nt.nodes["Principled BSDF"].inputs["Base Color"])
    src = [o for o in sc.objects if o.type == "MESH"]
    for o in src:
        o.data.materials.append(mat)
    size = max(max(o.dimensions) for o in src)
    for k, turn in enumerate((20, 110, 215)):
        pivot = bpy.data.objects.new("p", None)
        sc.collection.objects.link(pivot)
        pivot.location = ((k - 1) * size * 1.15, 0, 0)
        pivot.rotation_euler = (0.2, 0, math.radians(turn))
        for o in src:
            c = bpy.data.objects.new("c", o.data)
            sc.collection.objects.link(c)
            c.parent = pivot
    for o in src:
        o.hide_render = True
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.location = (0, -size * 5, size * 1.2)
    cam.rotation_euler = (math.radians(76.5), 0, 0)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = size * 3.5
    sc.camera = cam
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.5
    sun.rotation_euler = (math.radians(45), math.radians(-35), 0)
    sc.collection.objects.link(sun)
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.25, 0.3, 0.4, 1)
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 12
    sc.cycles.use_denoising = False
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x, sc.render.resolution_y = 1050, 340
    sc.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("ids", nargs="*", default=[])
    ap.add_argument("--preview", type=Path)
    ap.add_argument("--blend", type=Path)
    args = ap.parse_args()
    for i in args.ids or MODELS:
        scene_root = new_scene()
        MODELS[i](scene_root, "Model")
        export(OUT / f"{i}.glb", args.blend)
        if args.preview:
            args.preview.mkdir(parents=True, exist_ok=True)
            preview(args.preview / f"{i}.png")
