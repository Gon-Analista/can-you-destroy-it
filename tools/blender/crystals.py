"""Cristales sueltos -> game/crystal/models/crystals.glb   (python tools/blender/crystals.py)

Fragmentos que saltan del Cristal Madre (tres por tipo, con las medidas de `data/shards/*.tres`),
brotes del suelo, geoda, lágrima, sellos y el Núcleo. Todo va en caras planas: `shard.gdshader`
da el color según hacia dónde mira cada faceta. El Cristal Madre no sale de aquí.
"""

import math

import numpy as np
from forge import *  # noqa: F403
from kit import read_tres
from land import noise3
from sanctum import polar

WHITE = np.ones(3)


def quartz(rng, r, h, tip, sides=6, bevel=0.14, wild=0.16, base="broken", color=WHITE):
    """Cuarzo tallado: caras desiguales, aristas matadas que cogen luz y punta descentrada."""
    m = sides * (2 if bevel else 1)
    ang, rad = [], []
    for k in range(sides):
        a = math.tau * (k + rng.uniform(-0.12, 0.12)) / sides
        q = r * (1 + rng.uniform(-wild, wild * 0.6))
        if bevel:
            ang += [a - bevel * math.pi / sides, a + bevel * math.pi / sides]
            rad += [q, q]
        else:
            ang.append(a)
            rad.append(q)
    ang, rad = np.array(ang), np.array(rad)
    shoulder = np.repeat(rng.uniform(-0.32, 0.3, sides), 2 if bevel else 1) * tip
    off = polar(r * rng.uniform(0.05, 0.3), rng.uniform(0, math.tau))
    rows = []
    if base == "broken":
        rows.append((0.62, rng.uniform(-0.05, 0.1, m) * h, np.zeros(3)))
        rows.append((1.0, np.full(m, 0.1 * h) + rng.uniform(0, 0.08, m) * h, np.zeros(3)))
    elif base == "point":
        rows.append((0.3, np.full(m, -tip * 0.55), -off * 0.5))
        rows.append((1.0, -shoulder * 0.4, np.zeros(3)))
    else:  # enterrado: el pie no se ve
        rows.append((0.86, np.zeros(m), np.zeros(3)))
    rows.append((0.95, h + shoulder, np.zeros(3)))
    rows.append((0.3, np.full(m, h + tip * 0.74), off * 0.75))
    v, f = [], []
    for s, y, o in rows:
        for j in range(m):
            v.append(polar(rad[j] * s, ang[j], y[j]) + o)
    for i in range(len(rows) - 1):
        for j in range(m):
            k = (j + 1) % m
            f.append([i * m + j, i * m + k, (i + 1) * m + k, (i + 1) * m + j])
    # Remate en bisel (una arista corta, no una aguja) y culo cerrado.
    t = (len(rows) - 1) * m
    edge = polar(r * 0.1, rng.uniform(0, math.tau))
    v += [off + Y * (h + tip) + edge, off + Y * (h + tip * 0.95) - edge]
    top = len(v) - 2
    near = [0 if np.dot(v[t + j] - off, edge) > 0 else 1 for j in range(m)]
    for j in range(m):
        k = (j + 1) % m
        f.append([t + j, t + k, top + near[j]])
        if near[j] != near[k]:
            f.append([t + k, top + near[k], top + near[j]])
    f.append(list(range(m)))
    return solid(v, f, color, 1.0)


def grown(g, at, axis):
    d = np.asarray(axis, float)
    return place(g, at, basis(d / np.linalg.norm(d)).T)


def chunk(rng, size, seed, tris):
    """Pedazo roto a golpes: poliedro irregular de tajos planos."""
    g = ball((0, 0, 0), (1, 1, 1), 10, 14)
    g.v = g.v * (1 + 0.15 * noise3(g.v * 1.4 + seed, seed))[:, None]
    for _ in range(11):
        n = rng.normal(size=3)
        n /= np.linalg.norm(n)
        g.v = g.v - n * np.maximum(g.v @ n - rng.uniform(0.6, 0.86), 0)[:, None]
    g.v = g.v * np.asarray(size)
    return facet(decimate(g, tris).paint(WHITE))


def shards(root):
    for path in sorted((ROOT / "game/data/shards").glob("*.tres")):
        d = read_tres(path)
        name = path.stem
        if name == "core_tear":
            continue
        # Lo que el .tres no dice vale lo de `data/defs/shard_type.gd`.
        r, h, tip = d.get("radius", 0.26), d.get("height", 0.45), d.get("tip", 0.3)
        sides = int(d.get("sides", 5))
        for k in range(3):
            rng = np.random.default_rng(sum(map(ord, name)) * 7 + k)
            s = [1.0, 0.92, 1.08][k]
            low = -h * 0.4
            if name == "splinter":
                p = [place(quartz(rng, r, h, tip, sides, 0, 0.25), Y * low, rot(z=rng.uniform(-10, 10)))]
                if k == 2:
                    p.append(place(quartz(rng, r * 0.6, h * 0.5, tip * 0.8, 4, 0), (r * 0.7, low, 0), rot(z=-20)))
            elif k == 0:
                # Punta entera con un hijo pegado.
                p = [place(quartz(rng, r, h, tip, sides), Y * low, rot(z=6)),
                     place(quartz(rng, r * 0.5, h * 0.55, tip * 0.7, 5), (r * 0.62, low * 0.9, r * 0.2), rot(z=-24, x=8))]
            elif k == 1:
                # Doble punta.
                p = [place(quartz(rng, r * 0.95, h * 0.8, tip * 0.9, sides, base="point"), Y * low * 0.8, rot(x=7, z=-5))]
            else:
                # Pedazo roto con dos puntas que asoman.
                p = [chunk(rng, (r * 1.05, h * 0.55, r * 0.92), k + 3, 46),
                     place(quartz(rng, r * 0.52, h * 0.42, tip * 0.8, 6, base="buried"), (r * 0.15, h * 0.1, 0), rot(z=-9)),
                     place(quartz(rng, r * 0.34, h * 0.3, tip * 0.6, 5, base="buried"), (-r * 0.42, h * 0.12, r * 0.12), rot(z=24))]
            put(f"{name}_{k}", place(join(p), scale=s), root)


def outcrops(root):
    """Racimos que brotan del suelo: una aguja grande y sus hijas, todas hacia el mismo lado."""
    for k in range(4):
        rng = np.random.default_rng(300 + k)
        p = []
        big = [1.9, 1.5, 2.3, 1.2][k]
        p.append(grown(quartz(rng, big * 0.21, big * 0.86, big * 0.4, 6, base="buried"), -Y * 0.35, (0.16, 1, 0)))
        n = [6, 7, 8, 5][k]
        for i in range(n):
            a = math.tau * (i + rng.uniform(-0.3, 0.3)) / n
            h = big * rng.uniform(0.26, 0.62) * (1.25 if math.cos(a) > 0 else 0.85)
            d = polar(1, a)
            p.append(grown(quartz(rng, h * rng.uniform(0.2, 0.28), h, h * 0.42, 6 if i % 3 else 5, base="buried"),
                           d * big * rng.uniform(0.17, 0.27) - Y * 0.3, d * rng.uniform(0.35, 0.8) + Y + X * 0.16))
        # Migajas alrededor.
        for i in range(4):
            c = polar(big * rng.uniform(0.45, 0.72), rng.uniform(0, math.tau), 0.02)
            p.append(place(quartz(rng, 0.05, 0.13, 0.08, 5, 0), c, rot(x=rng.uniform(-80, 80), z=rng.uniform(-80, 80))))
        put(f"Outcrop{k}", join(p), root)


def geode(root):
    rng = np.random.default_rng(77)
    p = []
    for k in range(13):
        c = polar(0.13 + 0.17 * math.sqrt(max(k - 1, 0) / 12), k * 2.4) if k else np.zeros(3)
        h = 0.78 if k == 0 else rng.uniform(0.22, 0.5) * (1.2 - 0.02 * k)
        p.append(grown(quartz(rng, h * 0.2, h * 0.75, h * 0.42, 6, base="buried"), c - Y * 0.05, c * 1.9 + Y * 0.8))
    put("GeodeCrystals", join(p), root)
    # Corteza: cuenco de roca rota, con una banda clara por dentro.
    n = 18
    v, f, fc = [], [], []
    crust, band, deep = rgb("#5d63a8"), rgb("#e9d8ff"), rgb("#7a4fb8")
    lip = 0.17 + 0.09 * noise3(np.array([[math.cos(math.tau * k / n) * 2, 0, math.sin(math.tau * k / n) * 2] for k in range(n)]), 6)
    for i, (r, y) in enumerate(((0.3, -0.16), (0.55, -0.05), (0.62, 0.45), (0.58, 1.0), (0.49, 0.92), (0.4, 0.2), (0.0, 0.0))):
        for k in range(n):
            yy = lip[k] * y if y > 0 else y
            v.append(polar(r * (1 + (0.09 * math.sin(k * 2.3 + i) if i < 4 else 0)), math.tau * k / n, yy))
    for i in range(6):
        for k in range(n):
            j = (k + 1) % n
            f.append([i * n + k, i * n + j, (i + 1) * n + j, (i + 1) * n + k] if i < 5 else [i * n + k, i * n + j, 6 * n])
            fc.append([crust, crust, crust, band, deep, deep][i])
    f.append(list(range(n)))
    fc.append(crust)
    put("GeodeCrust", solid(v, f, np.array(fc), 20), root, reach=0.3, strength=0.4)


def tear(root):
    """Lágrima del Núcleo, tallada en rombos (la misma silueta de gota)."""
    prof = [(-0.24, 0.0), (-0.2, 0.105), (-0.12, 0.175), (-0.02, 0.19), (0.09, 0.15), (0.21, 0.085), (0.31, 0.035), (0.4, 0.0)]
    n = 9
    v, rows = [], []
    for i, (y, r) in enumerate(prof):
        if r == 0:
            rows.append([len(v)] * n)
            v.append((0, y, 0))
        else:
            rows.append(list(range(len(v), len(v) + n)))
            v += [polar(r, math.tau * (k + 0.5 * (i % 2)) / n, y) for k in range(n)]
    f = []
    for i in range(len(rows) - 1):
        a, b = rows[i], rows[i + 1]
        s = i % 2
        for k in range(n):
            j = (k + 1) % n
            f += [[a[k], a[j], b[k] if s == 0 else b[j]], [b[k], b[j], a[j] if s == 0 else a[k]]]
    f = [t for t in f if len(set(t)) == 3]
    put("Tear", solid(np.array(v) * 1.3, f, WHITE, 1.0), root)


def seals(root):
    S = 2.4
    li, da = np.array([0.95, 0.9, 1.0]), np.array([0.45, 0.3, 0.75])
    n = 8
    rows = [(0.0, -0.62), (0.2, -0.36), (0.4, -0.02), (0.42, 0.06), (0.26, 0.42), (0.0, 0.8)]
    v, ids = [], []
    for i, (r, y) in enumerate(rows):
        if r == 0:
            ids.append([len(v)] * n)
            v.append((0, y * S, 0))
        else:
            ids.append(list(range(len(v), len(v) + n)))
            v += [polar(r * S * (1.0 if k % 2 == 0 else 0.86), math.tau * (k + 0.5 * (i in (1, 4))) / n, y * S) for k in range(n)]
    f, fc = [], []
    for i in range(5):
        a, b = ids[i], ids[i + 1]
        for k in range(n):
            j = (k + 1) % n
            for t in ([a[k], a[j], b[k]], [b[k], b[j], a[j]]):
                if len(set(t)) == 3:
                    f.append(t)
                    fc.append(mix(da, li, (i + (k % 2) * 0.8) / 5))
    put("SealGem", solid(v, f, np.array(fc), 1.0), root)
    # Aro del sello con ocho signos engastados.
    p = [hoop(S * 0.85, S * 0.035, WHITE, sides=40, sec=5, height=S * 0.06)]
    for k in range(8):
        a = math.tau * k / 8
        p.append(lathe([(0, -0.3), (0.2, 0), (0, 0.3)], 4, WHITE, polar(S * 0.85, a), angle=1))
        if k % 2 == 0:
            p.append(lathe([(0.09, 0), (0.0, 0.45)], 4, WHITE, polar(S * 0.9, a), polar(1, a), angle=1))
    put("SealRing", join(p), root)


def core(root):
    """El Núcleo: bola facetada de radio 1 con espinas de cristal que asoman."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
    bm.verts.ensure_lookup_table()
    v = np.array([w.co[:] for w in bm.verts])
    f = [[w.index for w in t.verts] for t in bm.faces]
    bm.free()
    # Placas: cada zona sobresale un poco distinto, como un cristal que ha crecido a capas.
    v = v * (0.97 + 0.05 * np.round((noise3(v * 2.2, 12) + 1) * 2) / 4)[:, None]
    p = [facet(Geo(v, f).paint(WHITE))]
    rng = np.random.default_rng(99)
    for k in range(26):
        y = 1 - 2 * (k + 0.5) / 26
        d = polar(math.sqrt(1 - y * y), k * 2.39996, y)
        h = rng.uniform(0.1, 0.24)
        p.append(grown(quartz(rng, h * 0.34, h * 0.5, h * 0.62, 5, 0, base="buried"), d * 0.93, d + rng.normal(0, 0.18, 3)))
    put("Core", join(p), root)
    # Pedazos de la última cáscara que se desprenden (grises: el color lo pone el juego).
    for k in range(4):
        rng = np.random.default_rng(500 + k)
        p = [chunk(rng, (0.62, 0.34, 0.5), k + 20, 40)]
        for i in range(3 + k % 2):
            a = math.tau * i / 3 + k
            h = rng.uniform(0.45, 0.85)
            p.append(grown(quartz(rng, h * 0.27, h * 0.6, h * 0.42, 6 if i % 2 else 5, 0.12, base="buried"), polar(0.22, a, 0.02), polar(0.45, a, 1.0)))
        g = join(p)
        g.c = np.repeat((0.55 + 0.45 * sstep(-0.4, 0.8, g.v[:, 1]))[:, None], 3, axis=1)
        put(f"CoreDebris{k}", g, root)
    rng = np.random.default_rng(700)
    g = quartz(rng, 0.22, 0.55, 0.32, 5, 0.12)
    g.v = g.v - Y * 0.4
    k = sstep(-0.4, 0.45, g.v[:, 1])[:, None]
    g.c = rgb("#8fd8ff") * (1 - k) + rgb("#e8fbff") * k
    put("RainShard", g, root)


def crystals(root):
    shards(root)
    outcrops(root)
    geode(root)
    tear(root)
    seals(root)
    core(root)


if __name__ == "__main__":
    main({"crystals": crystals}, ROOT / "game/crystal/models")
