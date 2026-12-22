"""El paisaje del valle   (python tools/blender/land.py)
-> game/world/models/nature.glb (árboles, rocas, setas, faroles y losas)
-> game/world/models/plants.glb (hierba y flores; se importa sin niveles de detalle)
-> game/world/models/realm.glb  (sierra, colina, castillo, casas de la aldea y campanario)

Lo que se repite nace en el origen y el juego lo reparte (`world/valley.gd`, `valley_details.gd`);
la sierra y el castillo ya van en su sitio del mundo. El alfa del color elige el dibujo de
`world/terrain.gdshader` y, en la sierra, UV.x es la altura de la nieve de cada cumbre.
"""

import math

import numpy as np
from forge import *  # noqa: F403
from forge import box as forge_box
from hut import GOLD, HONEY, IRON_L, LEAF, PAGE, PINK, RUG, WOOD, WOOD_D, WOOD_L
from sanctum import GOLD_L, moon, polar

GRASS_A, GRASS_B, GRASS_C = rgb("#4fae3f"), rgb("#3f9a3c"), rgb("#5cbf48")
PINE_D, PINE_M, PINE_L = rgb("#24663a"), rgb("#2f8a3e"), rgb("#47a84a")
LEAF_D, LEAF_M, LEAF_L = rgb("#2f7d3a"), rgb("#46a046"), rgb("#6cc152")
TRUNK = rgb("#6b4430")
C_ROCK, C_ROCK_D = rgb("#7d86c9"), rgb("#5d63a8")
STONE_1, STONE_2 = rgb("#e6dddb"), rgb("#c9bfc4")
SLATE_B, SLATE_BL = rgb("#2a43a7"), rgb("#3d5fd0")
TILE_R, WALL = rgb("#c8423a"), rgb("#f1e8d8")
WINDOW = rgb("#ffd890")


def box(c, s, color, bev=0.02, *args, **kw):
    """Como la del taller, sin matar los cantos de lo pequeño: esto se ve desde lejos."""
    return forge_box(c, s, color, 0.0 if min(s) < 0.5 else bev, *args, **kw)


# --- Ruido -------------------------------------------------------------------------------------


def _hash(i, j, k, seed):
    h = (i * 374761393 + j * 668265263 + k * 2147483647 + seed * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0


def noise3(p, seed=0):
    """Ruido de valor suave en -1..1."""
    p = np.asarray(p, float)
    i = np.floor(p).astype(np.int64)
    f = p - i
    f = f * f * (3 - 2 * f)
    out = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                w = (f[:, 0] if a else 1 - f[:, 0]) * (f[:, 1] if b else 1 - f[:, 1]) * (f[:, 2] if c else 1 - f[:, 2])
                out = out + w * _hash(i[:, 0] + a, i[:, 1] + b, i[:, 2] + c, seed)
    return out * 2 - 1


def ridged(p, octaves, seed=0):
    """Crestas afiladas (0..1), para lomas y aristas de roca."""
    amp, tot, out = 1.0, 0.0, 0
    for o in range(octaves):
        out = out + amp * (1 - np.abs(noise3(np.asarray(p) * 2.03**o, seed + o * 13))) ** 2
        tot += amp
        amp *= 0.5
    return out / tot


def ground_height(x, z):
    """La misma cuenta que `Valley.ground_height`."""
    edge = np.hypot(x, z) - 78.0
    rise = sstep(38.0, 148.0, edge) * 24.0
    waves = np.sin(x * 0.045) * np.cos(z * 0.05) * 2.2 + np.sin(x * 0.11 + z * 0.07) * 0.8
    return rise + waves * sstep(28.0, 68.0, edge)


# --- Árboles -----------------------------------------------------------------------------------


def trunk(pts, radii, sides=8, roots=5, rng=None):
    """Tronco con raíces que se agarran al suelo."""
    p = [pattern(pipe(pts, radii, TRUNK, 3 * len(pts), sides), BARK)]
    for k in range(roots):
        a = math.tau * k / roots + rng.uniform(-0.3, 0.3)
        r = radii[0]
        p.append(pattern(pipe([polar(r * 0.3, a, 0.42), polar(r * 1.1, a, 0.14), polar(r * 2.1, a, -0.12)], [r * 0.5, r * 0.42, r * 0.16], dark(TRUNK, 0.08), 4, 5), BARK))
    return p


def fir_tier(rng, y0, h, radius, lobes, col, top=False):
    """Un piso de ramas: faldón de gajos que cuelgan en punta, con el bajo en sombra."""
    segs = lobes * 2
    phase = rng.uniform(0, math.tau)
    reach = rng.uniform(0.9, 1.1, lobes)
    tilt = rng.uniform(-0.06, 0.06, 2)
    prof = [(0.0, 1.0), (0.3, 0.84), (0.62, 0.5), (1.0, 0.0)] if not top else [(0.0, 1.0), (0.26, 0.74), (0.6, 0.36), (1.0, 0.0)]
    v, f, c = [(0, y0 + h, 0)], [], [light(col, 0.12)]
    for fr, fy in prof[1:]:
        for j in range(segs):
            a = phase + math.tau * j / segs
            tip = j % 2 == 0
            k = fr**1.5
            r = radius * fr * ((1 + 0.12 * k) * mix(1, reach[j // 2], k) if tip else 1 - 0.2 * k)
            y = y0 + h * fy + (-0.16 if tip else 0.12) * k * h * 0.7
            q = polar(r, a, y)
            q[1] += q[0] * tilt[0] + q[2] * tilt[1]
            v.append(q)
            c.append(mix(dark(col, 0.22), light(col, 0.2), fr) if tip else mix(dark(col, 0.2), dark(col, 0.1), fr))
    for j in range(segs):
        f.append((0, 1 + (j + 1) % segs, 1 + j))
        for i in range(len(prof) - 2):
            a, b = 1 + i * segs, 1 + (i + 1) * segs
            k = (j + 1) % segs
            f.append((a + j, a + k, b + k, b + j))
    g = Geo(np.array(v, float), f)
    g.c = np.array(c)
    g = soft(g)
    g.n = g.n * np.where((g.n * (g.v * np.array([1, 0, 1]) + Y * 0.3)).sum(axis=1) < 0, -1, 1)[:, None]
    # Bajo del piso.
    hem = np.array(v[-segs:])
    inner = hem * np.array([0.3, 1, 0.3]) + Y * h * 0.22
    u = Geo(np.vstack([hem, inner]), [(j, (j + 1) % segs, segs + (j + 1) % segs, segs + j) for j in range(segs)])
    u.n = np.tile(np.array([0, -1.0, 0]), (2 * segs, 1))
    u.paint(dark(col, 0.45))
    return pattern(join([g, u]), LEAVES)


def fir(root, name, seed, tiers):
    rng = np.random.default_rng(seed)
    p = trunk([(0, -0.3, 0), (0.02, 0.5, 0), (0, 1.5, 0.02)], [0.27, 0.19, 0.15], 7, 4, rng)
    n = len(tiers)
    for i, (y, h, r, lobes) in enumerate(tiers):
        col = mix(PINE_D, PINE_L, i / (n - 1)) if i else PINE_D
        p.append(fir_tier(rng, y, h, r, lobes, vary(rng, mix(col, PINE_M, 0.35), 0.03), i == n - 1))
    put(name, join(p), root, reach=0.9, strength=0.5)


def clump(rng, c, r, col, detail=(5, 9), lift=0.13):
    """Bola de follaje abollada."""
    g = ball(c, (r, r * 0.88, r), *detail)
    d = (g.v - np.asarray(c)) / r
    g.v = g.v + d * (noise3(d * 2.1 + rng.uniform(0, 50, 3), 3) * lift * r)[:, None]
    k = sstep(-0.7, 0.9, d[:, 1])[:, None]
    g.paint(col)
    g.c = np.clip(g.c * (0.8 + 0.34 * k), 0, 1)
    g = soft(g)
    # Las hojas dejan pasar la luz: normales algo levantadas, o la panza de la copa sale negra.
    g.n = g.n + Y * 0.45
    g.n /= np.linalg.norm(g.n, axis=1)[:, None]
    return pattern(g, LEAVES)


def sprigs(rng, c, r, col, n, size):
    """Penachos de hojas que rompen la silueta de la copa (dos caras, luz de bola)."""
    v, f, nn, cc = [], [], [], []
    for _ in range(n):
        d = rng.normal(size=3)
        d[1] = abs(d[1]) * 0.9 - 0.25
        d /= np.linalg.norm(d)
        p = np.asarray(c) + d * r * np.array([1, 0.88, 1]) * rng.uniform(0.86, 1.0)
        t = np.cross(d, rng.normal(size=3))
        t /= np.linalg.norm(t)
        out = d * 0.62 + np.cross(t, d) * 0.6 + Y * 0.12
        s = size * rng.uniform(0.7, 1.25)
        q = [p - t * s * 0.3, p + out * s * 0.55 - t * s * 0.42, p + out * s * 1.05, p + out * s * 0.55 + t * s * 0.42, p + t * s * 0.3]
        k = mix(dark(col, 0.12), light(col, 0.24), sstep(-0.4, 0.9, d[1]) * rng.uniform(0.6, 1))
        for s2 in (0, 1):
            b = len(v)
            v += q
            nn += [d] * 5
            cc += [dark(k, 0.2), k, light(k, 0.12), k, dark(k, 0.2)]
            f += [(b, b + 1, b + 3, b + 4), (b + 1, b + 2, b + 3)] if s2 == 0 else [(b + 4, b + 3, b + 1, b), (b + 3, b + 2, b + 1)]
    g = Geo(np.array(v), f)
    g.n, g.c = np.array(nn), np.array(cc)
    return pattern(g, LEAVES)


def broadleaf(root, name, seed, blobs, cols, lean):
    rng = np.random.default_rng(seed)
    p = trunk([(0, -0.3, 0), (lean * 0.4, 1.0, 0.04), (lean, 2.1, 0), (lean * 0.8, 3.0, 0)], [0.33, 0.22, 0.2, 0.14], 8, 5, rng)
    for x, y, z, r in blobs[1:4]:
        p.append(pattern(pipe([(lean * 0.9, 1.7, 0), (x * 0.5 + lean * 0.4, y - r * 0.9, z * 0.5), (x * 0.9, y - r * 0.2, z * 0.9)], [0.12, 0.09, 0.05], TRUNK, 5, 6), BARK))
    d, m, li = cols
    for x, y, z, r in blobs:
        col = vary(rng, mix(d, m, sstep(2.6, 3.6, y)) if y < 3.6 else mix(m, li, sstep(3.6, 5.0, y) * 0.7), 0.03)
        p.append(clump(rng, (x, y, z), r, col))
        p.append(sprigs(rng, (x, y, z), r, col, int(10 * r), 0.5))
    put(name, join(p), root, reach=1.1, strength=0.35)


def trees(root):
    fir(root, "FirA", 3, [(0.75, 1.7, 2.0, 10), (1.55, 1.6, 1.72, 9), (2.35, 1.5, 1.42, 9), (3.1, 1.4, 1.12, 8), (3.8, 1.3, 0.8, 7), (4.45, 1.3, 0.5, 6)])
    fir(root, "FirB", 20, [(0.6, 1.8, 1.6, 9), (1.5, 1.7, 1.42, 8), (2.45, 1.6, 1.12, 8), (3.35, 1.5, 0.8, 7), (4.15, 1.45, 0.48, 6)])
    broadleaf(root, "OakA", 41, [(0, 3.7, 0, 1.55), (1.2, 3.05, 0.5, 1.1), (-1.1, 3.15, -0.45, 1.15), (0.2, 3.0, -1.15, 1.0), (-0.3, 3.0, 1.1, 0.95), (-0.25, 4.7, 0.2, 1.1)], (LEAF_D, LEAF_M, LEAF_L), 0.12)
    broadleaf(root, "OakB", 64, [(0, 4.0, 0, 1.45), (0.95, 3.3, -0.4, 1.05), (-0.85, 3.35, 0.7, 1.05), (-0.35, 3.45, -0.95, 0.85), (0.15, 5.1, 0.05, 1.0)], (PINE_M, GRASS_B, GRASS_C), -0.15)


# --- Rocas, setas, troncos ---------------------------------------------------------------------


def boulder(rng, size, seed, tris=170):
    """Roca de caras partidas, con musgo por arriba."""
    g = ball((0, 0, 0), (1, 1, 1), 12, 18)
    d = g.v.copy()
    r = 1 + 0.22 * noise3(d * 1.3 + seed, seed) + 0.1 * noise3(d * 3.1 + seed, seed + 5)
    v = d * r[:, None]
    # Tajos planos: le quitan lo redondo.
    for _ in range(9):
        n = rng.normal(size=3)
        n /= np.linalg.norm(n)
        h = rng.uniform(0.68, 0.9)
        over = np.maximum(v @ n - h, 0)
        v = v - n * over[:, None]
    g.v = v * np.asarray(size)
    g = decimate(g, tris)
    g = facet_soft(g, 28)
    k = np.clip(g.n[:, 1] * 1.2 + 0.35 * noise3(g.v * 2.5, seed + 9) - 0.42, 0, 1)
    base = rgb("#8d8eab")
    g.c = np.array([mix(base * (0.9 + 0.2 * kk), GRASS_B * 0.95, min(1, kk * 1.7)) for kk in k])
    return pattern(g, ROCK)


def facet_soft(g, angle):
    return solid(g.v, [list(t) for t in g.f], C_ROCK, angle)


def rocks(root):
    for k, (s, seed) in enumerate(((((1.15, 0.8, 0.95)), 5), ((0.95, 1.05, 0.9), 12), ((1.3, 0.55, 1.05), 23))):
        rng = np.random.default_rng(seed)
        put(f"Rock{k}", boulder(rng, s, seed), root, reach=0.5, strength=0.35, ground=-0.3)


def props(root):
    rng = np.random.default_rng(77)
    # Corro de setas: tres con lunares, laminillas y faldita.
    p = []
    cap, stem = rgb("#c8423a"), rgb("#f1e8d8")
    for x, z, h, lean in ((0, 0, 0.32, 0.03), (0.17, 0.09, 0.2, 0.05), (-0.13, 0.12, 0.15, -0.04)):
        c = np.array([x, 0, z])
        t = c + np.array([lean, h, 0])
        p.append(pipe([c - Y * 0.03, c + Y * h * 0.5 + X * lean * 0.3, t], [h * 0.17, h * 0.11, h * 0.13], stem, 5, 7))
        r = h * 0.62
        p.append(lathe([(r * 0.25, -0.01), (r * 0.94, -r * 0.06), (r, r * 0.05), (r * 0.86, r * 0.38), (r * 0.5, r * 0.66), (0, r * 0.76)], 11,
                       np.array([dark(stem, 0.18), cap * 0.9, cap, light(cap, 0.08), light(cap, 0.14)]), t, angle=60, gloss=0.25))
        for k in range(7):
            a, b = k * 2.4, 0.35 + 0.5 * (k % 3) / 2
            d = np.array([math.cos(a) * math.sin(b * 1.5), math.cos(b * 1.5), math.sin(a) * math.sin(b * 1.5)])
            q = t + np.array([d[0] * r * 0.93, d[1] * r * 0.72, d[2] * r * 0.93])
            p.append(lathe([(r * 0.12, 0), (r * 0.07, r * 0.05)], 6, light(stem, 0.5), q, d + Y * 0.2))
        p.append(hoop(h * 0.17, h * 0.03, stem, c + Y * h * 0.68, sides=8, sec=4))
    put("Mushrooms", join(p), root, reach=0.12, strength=0.45, ground=0.0)
    # Tocón con anillos, raíces, un brote y setas de repisa.
    p = []
    n = 14
    rr = 0.44 * (1 + 0.1 * noise3(np.array([[math.cos(math.tau * k / n) * 1.5, 0, math.sin(math.tau * k / n) * 1.5] for k in range(n)]), 4))
    v, f, fc = [], [], []
    bark, wood = dark(TRUNK, 0.05), rgb("#c39a6b")
    rows = [(1.45, -0.15), (1.12, 0.12), (1.0, 0.45), (0.98, 0.5), (0.86, 0.505), (0.55, 0.5), (0.52, 0.5), (0.0, 0.5)]
    for s, y in rows:
        for k in range(n):
            wob = 1.12 if (y < 0.1 and k % 3 == 0) else 1.0
            v.append(polar(rr[k] * s * wob, math.tau * k / n, y + (0.03 * math.sin(k * 1.7) if 0.4 < y else 0)))
    for i in range(len(rows) - 1):
        for k in range(n):
            j = (k + 1) % n
            f.append([i * n + k, i * n + j, (i + 1) * n + j, (i + 1) * n + k] if rows[i + 1][0] else [i * n + k, i * n + j, (i + 1) * n])
            fc.append([bark, bark, bark, dark(bark, 0.2), wood, dark(wood, 0.25), wood][i])
    g = solid(v, f, np.array(fc), 40)
    g.pat[:] = np.where(np.abs(g.c - bark).sum(axis=1) < 0.05, BARK, 0)
    p.append(g)
    for k, a in enumerate((0.4, 2.6, 4.4)):
        p.append(pattern(pipe([polar(0.38, a, 0.18), polar(0.62, a + 0.1, 0.04), polar(0.95, a + 0.25, -0.1)], [0.13, 0.1, 0.04], bark, 5, 6), BARK))
    for k in range(3):
        a = 1.2 + 0.3 * k
        p.append(lathe([(0.12 - 0.02 * k, 0), (0.13 - 0.02 * k, 0.02), (0.05, 0.06)], 9, light(rgb("#d98a4a"), 0.1), polar(0.45, a, 0.14 + 0.11 * k)))
    q = polar(0.3, 5.3, 0.48)
    p.append(pipe([q, q + Y * 0.16, q + Y * 0.3 + X * 0.05], [0.016, 0.012, 0.006], LEAF, 5, 4))
    for s in (-1, 1):
        p.append(leaf(q + Y * 0.2, (s, 0.6, 0.3), 0.2, 0.06, LEAF_L))
        p.append(leaf(q + Y * 0.3 + X * 0.05, (s * 0.6, 0.9, -0.3), 0.17, 0.05, LEAF_L))
    put("Stump", join(p), root, reach=0.3, strength=0.5, ground=0.0)
    # Tronco caído a lo largo de Z, hueco, con musgo y una rama partida.
    p = []
    v, f, fc = [], [], []
    rows = [(0.2, -1.2), (0.23, -1.58), (0.34, -1.62), (0.33, -0.8), (0.31, 0.2), (0.33, 1.0), (0.3, 1.55), (0.2, 1.6), (0.17, 1.2)]
    n = 12
    for s, z in rows:
        for k in range(n):
            a = math.tau * k / n
            s2 = s * (1 + 0.09 * math.sin(a * 3 + z) + 0.05 * math.sin(a * 5 - z * 2))
            v.append((math.cos(a) * s2, 0.3 + math.sin(a) * s2, z + 0.05 * math.sin(a * 4)))
    inner = rgb("#3a2418")
    for i in range(len(rows) - 1):
        for k in range(n):
            j = (k + 1) % n
            f.append([i * n + k, i * n + j, (i + 1) * n + j, (i + 1) * n + k])
            up = math.sin(math.tau * (k + 0.5) / n)
            mossy = 2 <= i <= 4 and up > 0.55 + 0.25 * math.sin(i * 2.1 + k)
            fc.append([inner, wood, bark, bark, bark, bark, wood, inner][i] if not mossy else GRASS_B * 0.95)
    f += [list(range(n)), list(range((len(rows) - 1) * n, len(rows) * n))]
    fc += [inner, inner]
    g = solid(v, f, np.array(fc), 45)
    g.pat[:] = np.where(np.abs(g.c - bark).sum(axis=1) < 0.05, BARK, 0)
    p.append(g)
    p.append(pattern(pipe([(0.2, 0.45, 0.4), (0.5, 0.75, 0.55), (0.62, 1.0, 0.8)], [0.1, 0.07, 0.03], bark, 6, 6), BARK))
    for k in range(4):
        p.append(lathe([(0.1, 0), (0.11, 0.02), (0.04, 0.05)], 8, rgb("#e2a35c"), (-0.31, 0.3 + 0.05 * (k % 2), -0.9 + 0.22 * k)))
    put("Log", join(p), root, reach=0.35, strength=0.5, ground=0.0)
    # Losas del camino.
    for k in range(3):
        m = 7 + k % 2
        o = [(math.cos(math.tau * i / m + rng.uniform(-0.2, 0.2)) * rng.uniform(0.85, 1.1) * (1.15 if k == 1 else 1), math.sin(math.tau * i / m) * rng.uniform(0.85, 1.08)) for i in range(m)]
        v = [(a, -0.15, b) for a, b in o] + [(a, 0.035, b) for a, b in o] + [(a * 0.86, 0.075, b * 0.86) for a, b in o]
        f = [[m * 2 + i for i in range(m)]] + [[r * m + i, r * m + (i + 1) % m, (r + 1) * m + (i + 1) % m, (r + 1) * m + i] for r in (0, 1) for i in range(m)]
        fc = [rgb("#bdb3bf")] + [rgb("#968aa3")] * m + [rgb("#a99eb2")] * m
        g = solid(v, f, np.array(fc), 25)
        g.pat[g.n[:, 1] > 0.9] = ROCK
        put(f"PathStone{k}", g, root)
    # Farol del camino: poste de piedra, brazo de hierro, jaula y tejadillo; la luz, aparte.
    st, sd = rgb("#bdb3bf"), rgb("#968aa3")
    p = [lathe([(0.24, -0.3), (0.25, 0.06), (0.2, 0.12), (0.16, 0.2)], 8, sd, angle=25), lathe([(0.12, 0.18), (0.1, 0.8), (0.09, 1.3)], 8, st, angle=25),
         lathe([(0.1, 1.28), (0.17, 1.36), (0.18, 1.42), (0.1, 1.46)], 8, sd, angle=25), hoop(0.115, 0.022, IRON_L, (0, 0.72, 0), sides=8, sec=5, gloss=0.5)]
    p.append(star(0.07, 0.03, GOLD, (0, 1.0, 0.1)))
    p.append(star(0.07, 0.03, GOLD, (0, 1.0, -0.1)))
    for a in range(4):
        d = polar(0.155, math.tau * (a + 0.5) / 4)
        p.append(rod(d + Y * 1.45, d * 1.05 + Y * 1.96, 0.016, IRON_L, 5, gloss=0.5))
    p.append(lathe([(0.27, 1.94), (0.28, 1.98), (0.17, 2.08), (0.07, 2.2), (0.03, 2.24)], 8, np.array([IRON_L, SLATE_B, SLATE_B, GOLD]), angle=30, gloss=0.4))
    p.append(soft(ball((0, 2.28, 0), 0.045, 6, 8).paint(GOLD, GOLD_GLOSS)))
    p.append(lathe([(0.17, 1.46), (0.18, 1.5), (0.14, 1.52)], 8, IRON_L, gloss=0.5))
    put("LampPost", join(p), root, reach=0.15, strength=0.45, ground=0.0)
    put("LampGlow", lathe([(0.08, 1.5), (0.125, 1.62), (0.125, 1.82), (0.09, 1.94)], 8, HONEY, angle=60), root)


# --- Hierba y flores ---------------------------------------------------------------------------


def blade(base, d, h, w, bend, c0, c1, segs=2):
    """Brizna que se arquea y acaba en punta, con dos caras y luz de suelo (no de pared)."""
    d = np.asarray(d, float)
    side = np.array([-d[2], 0, d[0]])
    pts, n, c = [], [], []
    for k in range(segs + 1):
        t = k / (segs + 0.0)
        q = np.asarray(base) + d * bend * t**1.7 + Y * h * (t - 0.18 * bend * t**3)
        ww = w * (1 - 0.72 * t) if k < segs else 0
        pts += [q - side * ww, q + side * ww] if ww else [q]
        m = (Y * 1.0 + d * 0.25) / np.linalg.norm(Y + d * 0.25)
        n += [m] * (2 if ww else 1)
        c += [mix(c0, c1, t**0.8)] * (2 if ww else 1)
    m = len(pts)
    f = []
    for off in (0, m):
        for k in range(segs - 1):
            q = [2 * k + off, 2 * k + 1 + off, 2 * k + 3 + off, 2 * k + 2 + off]
            f.append(tuple(q))
        f.append((2 * segs - 2 + off, 2 * segs - 1 + off, 2 * segs + off))
    g = Geo(np.array(pts * 2), f)
    g.n = np.array(n * 2)
    g.c = np.array(c * 2)
    g.two = m
    return g


def two_sided(parts):
    """Junta briznas y pétalos: la segunda copia de cada cara va del revés."""
    out = []
    for g in parts:
        half = len(g.f) // 2
        g.f = [tuple(t) for t in g.f[:half]] + [tuple(t[::-1]) for t in g.f[half:]]
        out.append(g)
    return join(out)


def put_plant(name, parts, root):
    """Como `put`, pero respetando el giro de cada cara: las normales apuntan al cielo a propósito."""
    g = two_sided(parts)
    me = bpy.data.meshes.new(name)
    me.from_pydata(to_blender(g.v).tolist(), [], g.f)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.parent = root
    me.shade_smooth()
    col = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    col.data.foreach_set("color", np.column_stack([np.clip(g.c, 0, 1), np.ones(len(g.v))]).ravel())
    me.color_attributes.active_color = col
    me.normals_split_custom_set_from_vertices(to_blender(g.n).tolist())
    print(f"  {name}: {sum(len(t) - 2 for t in g.f)} tri")


def tuft(rng, n, spread, h, w, c0, c1, bend=(0.4, 1.0)):
    out = []
    for k in range(n):
        a = k * 2.4 + rng.uniform(-0.4, 0.4)
        r = spread * math.sqrt((k + 0.3) / n)
        hh = h * rng.uniform(0.62, 1.1) * (1.12 - 0.35 * r / spread)
        d = polar(1, a + rng.uniform(-0.5, 0.5))
        out.append(blade(polar(r, a, -0.02), d, hh, w * rng.uniform(0.8, 1.2), hh * rng.uniform(*bend), c0, light(vary(rng, c1, 0.06), 0.05 * rng.random())))
    return out


def tufts(rng, m, n, spread, h, w, c0, c1, bend=(0.4, 1.0)):
    """Varias matas juntas, la primera la mayor: así cada copia llena un buen corro de prado."""
    out = []
    for k in range(m):
        at = polar(0.0 if k == 0 else rng.uniform(0.4, 0.62), math.tau * k / max(m - 1, 1) + 0.5)
        s = 1.0 if k == 0 else rng.uniform(0.62, 0.85)
        for g in tuft(rng, n, spread * s, h * s, w, c0, c1, bend):
            g.v = g.v + at
            out.append(g)
    return out


def petals(rng, at, n, r, w, up, c0, c1, phase=0.0, tilt=None):
    """Corola de `n` pétalos de cuatro puntos."""
    out = []
    at = np.asarray(at, float)
    m = np.eye(3) if tilt is None else tilt
    for k in range(n):
        a = phase + math.tau * k / n
        d, s = polar(1, a), polar(1, a + math.pi / 2)
        pts = [np.zeros(3), d * r * 0.62 + s * w + Y * r * up * 0.8, d * r + Y * r * up * 0.75, d * r * 0.62 - s * w + Y * r * up * 0.8]
        g = Geo(np.array([at + m @ q for q in pts] * 2), [(0, 3, 2, 1), (4, 7, 6, 5)])
        g.n = np.tile(m @ (Y + d * 0.15) / np.linalg.norm(Y + d * 0.15), (8, 1))
        g.c = np.array([c0, c1, light(c1, 0.15), c1] * 2)
        out.append(g)
    return out


def stem(a, b, w, c):
    a, b = np.asarray(a, float), np.asarray(b, float)
    out = []
    for k in range(2):
        s = polar(w, math.pi / 2 * k + 0.4)
        g = Geo(np.array([a - s, a + s, b + s * 0.7, b - s * 0.7] * 2), [(0, 1, 2, 3), (4, 5, 6, 7)])
        g.n = np.tile(Y, (8, 1))
        g.c = np.array([dark(c, 0.25), dark(c, 0.25), c, c] * 2)
        out.append(g)
    return out


def bead(at, r, c):
    """Botón de la flor: pirámide de cuatro caras (cerrada, sin envés)."""
    at = np.asarray(at, float)
    v = [at + polar(r, math.tau * k / 5) for k in range(5)] + [at + Y * r * 0.9]
    f = [(k, 5, (k + 1) % 5) for k in range(5)]
    g = Geo(np.array(v * 2), f + [(a + 6, b + 6, c2 + 6) for a, b, c2 in f])
    g.n = np.tile(Y, (12, 1))
    g.paint(c)
    return g


def plants(root):
    rng = np.random.default_rng(17)
    ground = GRASS_B * 0.55  # el pie, más oscuro que el prado: si no, la mata no se ve
    put_plant("Grass0", tufts(rng, 3, 11, 0.1, 0.42, 0.034, ground, light(GRASS_C, 0.04)), root)
    put_plant("Grass1", tufts(rng, 4, 9, 0.09, 0.3, 0.034, ground, light(GRASS_A, 0.06), (0.5, 1.1)), root)
    tall = tufts(rng, 2, 13, 0.1, 0.52, 0.032, ground, light(GRASS_C, 0.06), (0.3, 0.7))
    for k in range(3):
        a = k * 2.1
        q = polar(0.08, a, 0.0)
        e = polar(0.2, a, 0.5 + 0.05 * k)
        tall += stem(q, e, 0.006, GRASS_C)
        tall.append(blade(e, polar(1, a), 0.11, 0.018, 0.05, rgb("#c9b86a"), rgb("#e6d68c"), 2))
    put_plant("Grass2", tall, root)
    g1 = GRASS_A * 0.95
    leafage = lambda n, s, h: tuft(rng, n + 2, s * 0.7, h * 1.25, 0.03, ground, g1, (0.6, 1.3))  # noqa: E731

    # Rosa: tres margaritas; miel: tulipanes; blanca: campanillas; lila: espigas; celeste: estrellas.
    pink = leafage(6, 0.09, 0.14)
    for a, h, r in ((0.3, 0.34, 0.085), (2.5, 0.27, 0.07), (4.5, 0.22, 0.06)):
        t = polar(0.075, a, h)
        tl = rot(x=rng.uniform(-22, 22), z=rng.uniform(-22, 22))
        pink += stem(polar(0.02, a), t, 0.007, g1) + petals(rng, t, 8, r, r * 0.24, 0.22, dark(PINK, 0.12), PINK, 0, tl)
        pink.append(bead(t + Y * 0.008, r * 0.32, HONEY))
    put_plant("Flower0", pink, root)
    tulip = leafage(5, 0.06, 0.2)
    for a, h in ((0.8, 0.36), (3.4, 0.28)):
        t = polar(0.05, a, h)
        tulip += stem(polar(0.015, a), t, 0.008, g1)
        tulip += petals(rng, t, 4, 0.05, 0.034, 2.0, rgb("#e08a2e"), HONEY, 0.0) + petals(rng, t, 4, 0.036, 0.03, 2.9, rgb("#e08a2e"), light(HONEY, 0.1), math.pi / 4)
    put_plant("Flower1", tulip, root)
    white = leafage(6, 0.08, 0.13)
    for a, h, r in ((0.0, 0.3, 0.07), (1.7, 0.24, 0.062), (3.2, 0.33, 0.066), (4.8, 0.2, 0.055)):
        t = polar(0.085, a, h)
        tl = rot(x=rng.uniform(-28, 28), z=rng.uniform(-28, 28))
        white += stem(polar(0.02, a), t, 0.006, g1) + petals(rng, t, 5, r, r * 0.42, 0.35, rgb("#cfd8f2"), rgb("#f6f8ff"), 0, tl)
        white.append(bead(t + Y * 0.008, r * 0.28, HONEY))
    put_plant("Flower2", white, root)
    lav = leafage(6, 0.07, 0.15)
    for a, h in ((0.4, 0.4), (2.3, 0.33), (4.2, 0.36)):
        b, t = polar(0.02, a), polar(0.075, a, h)
        lav += stem(b, t, 0.006, g1)
        for k in range(4):
            q = mix(b, t, 0.58 + 0.14 * k)
            lav += petals(rng, q, 4, 0.036 - 0.006 * k, 0.014, 0.9, rgb("#8f5fd0"), light(rgb("#b98cff"), 0.08 * k), k * 0.8)
    put_plant("Flower3", lav, root)
    blue = leafage(6, 0.08, 0.14)
    for a, h, r in ((0.6, 0.31, 0.09), (3.0, 0.24, 0.075), (4.9, 0.19, 0.06)):
        t = polar(0.075, a, h)
        tl = rot(x=rng.uniform(-22, 22), z=rng.uniform(-22, 22))
        cy = rgb("#7fe3ff")
        blue += stem(polar(0.02, a), t, 0.007, g1) + petals(rng, t, 6, r, r * 0.2, 0.3, rgb("#4f8fe0"), cy, 0, tl) + petals(rng, t + Y * 0.006, 6, r * 0.55, r * 0.16, 0.7, rgb("#dff6ff"), light(cy, 0.5), 0.52, tl)
        blue.append(bead(t + Y * 0.012, r * 0.22, HONEY))
    put_plant("Flower4", blue, root)


def nature(root):
    trees(root)
    rocks(root)
    props(root)


# --- Sierra ------------------------------------------------------------------------------------


def mountains(root):
    """Una cordillera entera alrededor del valle: lomas verdes al pie, crestas y cumbres nevadas."""
    rng = np.random.default_rng(7)
    peaks = []
    count = 22
    for i in range(count):
        a = math.tau * i / count + rng.uniform(-0.08, 0.08)
        peaks.append((a, rng.uniform(345, 415), rng.uniform(105, 185), rng.uniform(80, 125)))
        if i % 2 == 0:  # picos bajos por delante: dan fondo
            peaks.append((a + rng.uniform(0.08, 0.2), rng.uniform(300, 325), rng.uniform(52, 80), rng.uniform(48, 66)))
    na = 340
    radii = np.concatenate([np.linspace(222, 262, 4), np.linspace(274, 440, 23), np.array([462, 500])])
    nr = len(radii)
    aa, rr = np.meshgrid(np.arange(na) * math.tau / na, radii, indexing="ij")
    aa = aa + (np.indices(aa.shape)[1] % 2) * (math.tau / na / 2)
    x, z = np.cos(aa) * rr, np.sin(aa) * rr
    flat = np.column_stack([x.ravel(), z.ravel()])
    q = np.column_stack([flat[:, 0] / 62, np.zeros(len(flat)), flat[:, 1] / 62])
    warp = np.column_stack([noise3(q * 1.1, 31), noise3(q * 1.1 + 9, 32)]) * 13
    w = flat + warp
    crest = ridged(np.column_stack([w[:, 0] / 46, np.zeros(len(w)), w[:, 1] / 46]), 4, 3)
    h = np.full(len(flat), -40.0)
    snow = np.full(len(flat), 70.0)
    for a, d, top, rad in peaks:
        c = np.array([math.cos(a) * d, math.sin(a) * d])
        off = w - c
        dist = np.hypot(off[:, 0], off[:, 1])
        ang = np.arctan2(off[:, 1], off[:, 0])
        # Espolones: la planta del monte es una estrella irregular.
        spur = 1 + 0.2 * np.cos(ang * 3 + a * 7) + 0.13 * np.cos(ang * 5 - a * 11)
        t = np.clip(dist / (rad * spur), 0, 1.6)
        prof = np.where(t < 1, np.maximum(1 - t, 0) ** 1.12, -(t - 1) * 0.6)
        y = -8 + top * (prof * (0.72 + 0.42 * crest) + 0.03 * (1 - np.minimum(t, 1)))
        better = y > h
        h = np.where(better, y, h)
        snow = np.where(better, -8 + top * (0.56 if top > 90 else 0.86), snow)
    ground = ground_height(flat[:, 0], flat[:, 1])
    hills = ground + 3 + 9 * noise3(q * 1.7, 41) * sstep(236, 285, rr.ravel()) + sstep(240, 300, rr.ravel()) * 16 - sstep(330, 440, rr.ravel()) * 30
    k = sstep(236, 252, rr.ravel())
    blend = np.maximum(h, hills)
    y = (ground - 5.0) * (1 - k) + blend * k
    y = np.where(rr.ravel() > 470, y - 60, y)
    v = np.column_stack([flat[:, 0], y, flat[:, 1]])
    f = []
    for i in range(na):
        j = (i + 1) % na
        for r in range(nr - 1):
            p00, p10, p01, p11 = i * nr + r, j * nr + r, i * nr + r + 1, j * nr + r + 1
            f += [(p00, p10, p01), (p10, p11, p01)] if r % 2 == 0 else [(p00, p10, p11), (p00, p11, p01)]
    g = Geo(v, f)
    g = soft(g)
    g.n = g.n * np.where(g.n[:, 1] < 0, -1, 1)[:, None]
    rock = sstep(-3, 6, h - hills)
    g.c = np.array([mix(GRASS_B, mix(C_ROCK_D, C_ROCK, np.clip((yy + 8) / 70, 0, 1)), 1.0 if r > 0.5 else 0.0) for r, yy in zip(rock, y)])
    cv = np.clip((crest - 0.45) * 0.5, -0.14, 0.12)
    g.c = np.clip(g.c * (1 + cv * rock)[:, None], 0, 1)
    g.pat[:] = np.where(rock > 0.5, SNOWY, GRASS)
    g.sway[:] = snow
    # Bordes entre hierba y roca: cada cara, de un solo dibujo (el alfa no se puede mezclar).
    g = split_by_pattern(g)
    put("Mountains", g, root)


def split_by_pattern(g, rock=SNOWY):
    """Un dibujo por cara; en la frontera, la roca nace del color de la hierba (sin dientes)."""
    v, f, n, c, pat, sw = [], [], [], [], [], []
    cache = {}
    for t in g.f:
        ps = g.pat[list(t)]
        p = GRASS if (ps == GRASS).sum() * 2 >= len(t) else rock
        tt = []
        for i in t:
            key = (i, p)
            if key not in cache:
                cache[key] = len(v)
                v.append(g.v[i])
                # Lo que es hierba no puede estar tan de canto que el shader la vuelva roca.
                up = max(0.0, 0.78 - g.n[i][1]) if p == GRASS and rock == ROCK else 0.0
                n.append((g.n[i] + Y * up * 2.2) / np.linalg.norm(g.n[i] + Y * up * 2.2))
                c.append(GRASS_B if p == GRASS else g.c[i])
                pat.append(p)
                sw.append(g.sway[i])
            tt.append(cache[key])
        f.append(tuple(tt))
    o = Geo(np.array(v), f)
    o.n, o.c, o.pat, o.sway = np.array(n), np.vstack(c), np.array(pat, float), np.array(sw, float)
    return o


# --- Castillo ----------------------------------------------------------------------------------

HILL = np.array([85.0, -5.0, -215.0])
HILL_H = 62.0


def hill(root):
    """Peñón del castillo: meseta llana, farallones de roca y faldas de hierba."""
    radii = [0, 10, 19, 24.5, 26.5, 29, 33, 38, 44, 50, 57, 65, 74, 84, 96]
    heights = [1, 1, 1, 1, 0.985, 0.86, 0.75, 0.68, 0.5, 0.42, 0.3, 0.18, 0.08, 0.0, -0.12]
    n = 56
    v = [HILL + Y * HILL_H]
    for i, (r, h) in enumerate(zip(radii[1:], heights[1:])):
        for j in range(n):
            a = math.tau * j / n
            d = np.array([[math.cos(a) * 2.2, h * 2.5, math.sin(a) * 2.2]])
            wob = 0.0 if i < 3 else 0.17 * noise3(d, 8)[0] + 0.09 * noise3(d * 3.1, 9)[0]
            crag = 0.0 if i < 4 or i > 10 else (ridged(d * 1.9, 3, 5)[0] - 0.5) * 7
            v.append(HILL + polar(r * (1 + wob), a, HILL_H * h + crag))
    f = [(0, 1 + (j + 1) % n, 1 + j) for j in range(n)]
    for i in range(len(radii) - 2):
        a, b = 1 + i * n, 1 + (i + 1) * n
        f += [(a + j, a + (j + 1) % n, b + (j + 1) % n, b + j) for j in range(n)]
    g = soft(Geo(np.array(v), f))
    g.n = g.n * np.where(g.n[:, 1] < 0, -1, 1)[:, None]
    # Donde cae a pico, roca; con el color fundido en la hierba.
    k = sstep(0.78, 0.6, g.n[:, 1])
    tone = 1 + 0.12 * noise3(g.v * 0.12, 21)[:, None]
    g.c = mix(np.tile(GRASS_B, (len(g.v), 1)), rgb("#8485ab") * tone, k)
    rr = np.hypot(g.v[:, 0] - HILL[0], g.v[:, 2] - HILL[2])
    g.pat[:] = np.where((rr > 23) & (rr < 80), ROCK, GRASS)
    return [split_by_pattern(g, ROCK)]


def courses(g, rng, k=0.05, step=1.6):
    """Hiladas de piedra insinuadas en el color, según la altura."""
    row = np.floor(g.v[:, 1] / step).astype(int)
    tone = np.random.default_rng(3).uniform(1 - k, 1 + k, 400)
    g.c = np.clip(g.c * tone[row % 400][:, None], 0, 1)
    return g


def battlement_ring(r, y, n, c, t=0.7, h=1.3, w=0.62):
    out = []
    for k in range(n):
        a = math.tau * k / n
        out.append(wedge(r - t, r, a, a + math.tau / n * w, y, y + h, c, 0.06, 0.0))
    return out


def arch_window(at, d, w, h, lit, frame=STONE_2):
    """Ventana en arco: marco de piedra y hueco (encendido u oscuro), de cara a `d`."""
    o = [(-w / 2, 0), (w / 2, 0), (w / 2, h * 0.62)] + [(math.cos(a) * w / 2, h * 0.62 + math.sin(a) * h * 0.38) for a in np.linspace(0.5, math.pi - 0.5, 4)] + [(-w / 2, h * 0.62)]
    r = heading(d)
    big = [(a * 1.45, b * 1.14 - h * 0.08) for a, b in o]
    return [extrude(big, 0.3, frame, at, r), extrude(o, 0.5, lit, at, r)]


def tower(rng, base, h, r, roof, sides=14):
    """Torre redonda: zócalo, fuste, matacanes, almenas y capirote de tejas a su altura exacta."""
    base = np.asarray(base, float)
    p = []
    shaft = [(r * 1.14, -4), (r * 1.12, 1.0), (r, 2.2), (r * 0.97, h * 0.5), (r * 0.97, h - 2.6)]
    p.append(lathe(shaft, sides, np.array([STONE_2, STONE_2, STONE_1, STONE_1]), base, angle=40))
    p.append(lathe([(r * 0.98, h * 0.5 - 0.3), (r * 1.06, h * 0.5 - 0.2), (r * 1.06, h * 0.5 + 0.2), (r * 0.98, h * 0.5 + 0.3)], sides, STONE_2, base, angle=40))
    for k in range(sides):
        d = polar(1, math.tau * (k + 0.5) / sides)
        p.append(beam(base + d * r * 0.95 + Y * (h - 3.4), base + d * r * 1.14 + Y * (h - 2.4), 0.5, 0.5, STONE_2, 0.06))
    p.append(lathe([(r * 1.0, h - 2.6), (r * 1.18, h - 2.3), (r * 1.18, h - 0.9)], sides, STONE_1, base, angle=40))
    p += [place(g, base) for g in battlement_ring(r * 1.18, h - 1.0, sides // 2 + 2, STONE_1)]
    # Capirote: arranca en la terraza y sube a r * 2.6 sobre `h`, con hiladas de teja que vuelan.
    rows = 6
    prof, col = [(r * 0.98, h - 0.9), (r * 1.0, h - 0.2)], [STONE_2]
    for k in range(rows):
        t0, t1 = k / rows, (k + 1) / rows
        rad = lambda t: r * 1.24 * (1 - t) ** 1.18 + 0.05  # noqa: E731
        prof += [(rad(t0) + 0.16, h - 0.2 + r * 2.6 * t0 - 0.12), (rad(t1) * 1.0 + 0.02, h + r * 2.6 * t1 - 0.12)]
        col += [dark(roof, 0.35), vary(rng, light(roof, 0.05 * (k % 2)), 0.05)]
    p.append(lathe(prof, sides, np.array(col + [roof] * (len(prof) - 1 - len(col))), base, angle=32))
    p.append(lathe([(0.22, h + r * 2.6 - 0.5), (0.3, h + r * 2.6 - 0.2), (0.12, h + r * 2.6 + 0.2), (0.04, h + r * 2.6 + 1.4)], 7, GOLD, base, gloss=GOLD_GLOSS))
    # Ventanas alrededor, unas encendidas.
    for y in np.arange(5.0, h - 5.0, 6.0):
        for k in range(3):
            a = math.pi / 2 + (k - 1) * 1.25 + (0.4 if int(y) % 2 else 0)
            d = polar(1, a)
            p += arch_window(base + d * (r * 0.96) + Y * y, d, 0.85, 1.9, WINDOW if rng.random() < 0.55 else rgb("#2f2a4a"))
    return p


def castle(root):
    rng = np.random.default_rng(85)
    c = HILL + Y * HILL_H
    p = []
    # Murallas huecas: cuatro lienzos con talud, adarve y almenas (la de delante, en z = +11).
    walls = [((0, 9.9), (30, 2.2), 0), ((0, -9.9), (30, 2.2), 0), ((-13.9, 0), (2.2, 22), 1), ((13.9, 0), (2.2, 22), 1)]
    for (x, z), (sx, sz), ax in walls:
        p.append(slab(c + np.array([x, 2.5, z]), (sx, 11.0, sz), STONE_1, 12 if ax == 0 else 1, 7, 1 if ax == 0 else 9))
        ln = sx if ax == 0 else sz
        m = int(ln / 1.9)
        for s in (-1, 1):
            for k in range(m):
                u = -ln / 2 + ln * (k + 0.5) / m
                q = np.array([x + u, 8.5, z + s * 0.85]) if ax == 0 else np.array([x + s * 0.85, 8.5, z + u])
                p.append(box(c + q, (1.05, 1.2, 0.5) if ax == 0 else (0.5, 1.2, 1.05), vary(rng, STONE_1, 0.03), 0.06))
        size = (sx + 0.3, 0.35, sz + 0.5) if ax == 0 else (sx + 0.5, 0.35, sz + 0.3)
        p.append(box(c + np.array([x, 7.85, z]), size, STONE_2, 0.08))
        p.append(box(c + np.array([x, -0.2, z]), (size[0] + 0.3, 1.6, size[2] + 0.4), STONE_2, 0.2))
    # Portón: dos cubos, arco, puerta de madera con rastrillo.
    for s in (-1, 1):
        p += [place(g, c + np.array([s * 2.9, 0, 11.0])) for g in
              [lathe([(1.35, -2), (1.3, 0.6), (1.15, 1.0), (1.1, 8.8), (1.4, 9.3), (1.4, 10.0)], 10, STONE_1, angle=40)] + battlement_ring(1.4, 9.95, 6, STONE_1, 0.4, 0.9)]
    p.append(box(c + np.array([0, 8.6, 11.0]), (4.6, 2.6, 1.4), STONE_1, 0.1))
    o = [(-1.6, -0.6), (1.6, -0.6), (1.6, 3.2)] + [(math.cos(a) * 1.6, 3.2 + math.sin(a) * 1.7) for a in np.linspace(0.4, math.pi - 0.4, 6)] + [(-1.6, 3.2)]
    p.append(extrude([(a * 1.22, b * 1.08) for a, b in o], 0.4, STONE_2, c + np.array([0, 0, 11.05])))
    p.append(extrude(o, 0.6, rgb("#6b4430"), c + np.array([0, 0, 11.05])))
    for k in range(5):
        p.append(box(c + np.array([-1.2 + 0.6 * k, 1.9, 11.4]), (0.12, 5.2 - 0.35 * abs(k - 2), 0.12), IRON_L, 0.0))
    for k in range(3):
        p.append(box(c + np.array([0, 0.6 + 1.4 * k, 11.42]), (3.1, 0.12, 0.1), IRON_L, 0.0))
    # Palacio y capilla dentro de las murallas, con tejados a dos aguas.
    for (x, z, w, d, h, roof) in ((-0.5, 3.6, 13.0, 6.5, 12.5, SLATE_B), (9.0, -4.0, 6.0, 9.0, 10.5, TILE_R), (-10.0, 3.5, 5.0, 8.0, 10.0, SLATE_BL)):
        q = c + np.array([x, 0, z])
        p.append(slab(q + Y * (h / 2 - 1), (w, h + 2, d), WALL if roof is TILE_R else STONE_1, 4, 5, 4))
        along = w > d
        ln, half = (w, d / 2) if along else (d, w / 2)
        rh = half * 1.35
        r = np.eye(3) if along else rot(y=90)
        for s in (-1, 1):
            a = r @ np.array([-ln / 2 - 0.5, rh, 0]) + q + Y * h
            b = r @ np.array([ln / 2 + 0.5, rh, 0]) + q + Y * h
            e = r @ np.array([ln / 2 + 0.5, -0.5, s * (half + 0.55)]) + q + Y * h
            g = r @ np.array([-ln / 2 - 0.5, -0.5, s * (half + 0.55)]) + q + Y * h
            p.append(flat_roof(a, b, e, g, 6, int(ln / 1.1), [roof, light(roof, 0.08), dark(roof, 0.1)], rng, 0.18))
        gab = [(-half, 0), (half, 0), (0, rh)]
        for s in (-1, 1):
            p.append(extrude(gab, 0.4, WALL if roof is TILE_R else STONE_1, q + Y * h + r @ np.array([s * (ln / 2 - 0.2), 0, 0]), r @ rot(y=90)))
        for k in range(int(ln / 2.6)):
            u = -ln / 2 + ln * (k + 0.5) / int(ln / 2.6)
            for s in (-1, 1):
                dd = r @ np.array([0, 0, s])
                p += arch_window(q + r @ np.array([u, h - 3.6, s * half]), dd, 0.9, 2.2, WINDOW if rng.random() < 0.6 else rgb("#2f2a4a"))
    towers = [(-15, -11, 14, SLATE_B), (15, -11, 16, SLATE_B), (-15, 11, 13, SLATE_BL), (15, 11, 15, SLATE_BL), (-6, -4, 26, SLATE_B), (6, 3, 22, SLATE_B), (0, -2, 38, SLATE_B)]
    for x, z, h, roof in towers:
        r = 3.2 if h < 30 else 4.0
        p += tower(rng, c + np.array([x, 0, z]), h, r, roof, 14 if h < 20 else 16)
        # Pendón rojo con la luna, colgado de cada torre.
        q = c + np.array([x, h * 0.6, z + r * 1.0 + 0.18])
        p.append(rod(q + np.array([-1.0, 2.1, 0]), q + np.array([1.0, 2.1, 0]), 0.09, GOLD, 6, gloss=0.6))
        p.append(extrude([(-0.8, 2.1), (0.8, 2.1), (0.8, -1.5), (0, -2.3), (-0.8, -1.5)], 0.1, rgb("#c8423a"), q))
        p.append(star(0.45, 0.14, GOLD_L, q + np.array([0, 0.4, 0.05])))
    # Torrecilla voladiza y pasarela entre las torres altas.
    p.append(beam(c + np.array([-6, 17.5, -4]), c + np.array([0, 17.5, -2]), 1.6, 1.8, STONE_1, 0.1, hint=Z))
    q = c + np.array([3.4, 24.0, 0.2])
    p.append(lathe([(0.2, -3.2), (1.2, -1.2), (1.3, 0), (1.3, 5.0), (1.55, 5.3)], 9, STONE_1, q, angle=40))
    p.append(lathe([(1.75, 5.2), (1.0, 7.2), (0.05, 9.6)], 9, SLATE_BL, q, angle=40))
    p += arch_window(q + np.array([0.9, 1.6, 0.9]), (1, 0, 1), 0.7, 1.7, WINDOW)
    g = courses(join(p), rng, 0.035)
    put("Castle", g, root, reach=4.0, strength=0.5)
    # Abetos agarrados a las faldas del peñón.
    h = hill(root)[0]
    tr = []
    for k in range(34):
        a, rr = rng.uniform(0, math.tau), rng.uniform(52, 84)
        d = HILL + polar(rr, a)
        near = np.argmin((h.v[:, 0] - d[0]) ** 2 + (h.v[:, 2] - d[2]) ** 2)
        if h.n[near][1] < 0.72:
            continue
        s = rng.uniform(1.5, 2.6)
        t = [fir_tier(rng, yy, hh, r, 7, vary(rng, mix(PINE_D, PINE_M, i / 3), 0.05), i == 2) for i, (yy, hh, r) in enumerate(((0.5, 2.0, 1.7), (1.8, 1.9, 1.25), (3.0, 2.0, 0.75)))]
        t.append(pattern(lathe([(0.25, -1), (0.2, 0.8)], 5, TRUNK), BARK))
        tr.append(place(join(t), h.v[near] - Y * 0.4, scale=s))
    put("CastleHill", join([h] + tr), root)


# --- Aldea -------------------------------------------------------------------------------------


def cottage(root, name, seed, w, d, h, roof, wing):
    """Casa de aldea: zócalo de piedra, entramado, tejado de tejas a dos aguas y chimenea."""
    rng = np.random.default_rng(seed)
    p = [slab((0, h / 2, 0), (w, h, d), WALL, 5, 3, 4, 0.02, rng), box((0, -0.55, 0), (w + 0.3, 2.3, d + 0.3), rgb("#a9a2b8"), 0.08)]
    for sx in (-1, 1):
        for sz in (-1, 1):
            for k in range(3):
                p.append(box((sx * w / 2, 0.75 - 0.42 * k, sz * d / 2), (0.55 + 0.16 * (k % 2), 0.38, 0.71 - 0.16 * (k % 2)), vary(rng, rgb("#b9b3c4"), 0.08), 0.06))
            p.append(beam((sx * w / 2, 0.6, sz * d / 2), (sx * w / 2, h, sz * d / 2), 0.26, 0.26, WOOD_D, 0.03))
    t = 0.18
    for s in (-1, 1):
        for y in (0.68, h - 0.08):
            p.append(box((0, y, s * d / 2), (w, t, t), WOOD_D, 0.02))
            p.append(box((s * w / 2, y, 0), (t, t, d), WOOD_D, 0.02))
        for u in (-1, 1):
            p.append(beam((u * (w / 2 - 0.15), h - 0.2, s * d / 2), (u * (w / 2 - 1.15), 0.75, s * d / 2), 0.15, 0.13, WOOD_D, 0.02))
    rh, over = d * 0.62, 0.45
    cols = [roof, light(roof, 0.08), dark(roof, 0.1), mix(roof, rgb("#8a3a5a"), 0.25)]
    slope = lambda s, x0, x1: [np.array(q, float) for q in ((x0, h + rh, 0), (x1, h + rh, 0), (x1, h - over * rh / (d / 2), s * (d / 2 + over)), (x0, h - over * rh / (d / 2), s * (d / 2 + over)))]  # noqa: E731
    for s in (-1, 1):
        a, b, c, e = slope(s, -w / 2 - 0.4, w / 2 + 0.4)
        p.append(flat_roof(a + Y * 0.12, b + Y * 0.12, c, e, 5, int(w / 0.8), cols, rng, 0.09))
        p.append(solid([a, b, c, e, a - Y * 0.14, b - Y * 0.14, c - Y * 0.14, e - Y * 0.14], [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], WOOD_D))
        # Hastial con su entramado y un ventanuco redondo.
        p.append(extrude([(-d / 2, 0), (d / 2, 0), (0, rh)], 0.16, WALL, (s * (w / 2 - 0.08), h, 0), rot(y=90)))
        for u in (-1, 1):
            p.append(beam((s * (w / 2 + 0.34), h - 0.35, u * (d / 2 + 0.36)), (s * (w / 2 + 0.34), h + rh, 0), 0.2, 0.12, WOOD, 0.02, hint=X))
        p.append(beam((s * w / 2, h, 0), (s * w / 2, h + rh, 0), 0.16, 0.16, WOOD_D, 0.02))
        p.append(lathe([(0.3, 0), (0.3, 0.1)], 10, WOOD, (s * (w / 2 + 0.02), h + rh * 0.36, 0), (s, 0, 0)))
        p.append(lathe([(0.2, 0), (0.2, 0.14)], 10, WINDOW, (s * (w / 2 + 0.02), h + rh * 0.36, 0), (s, 0, 0)))
    for k in range(int(w / 0.55)):
        p.append(box((-w / 2 - 0.2 + 0.55 * k + 0.2, h + rh + 0.14, 0), (0.58, 0.2, 0.34), dark(roof, 0.12), 0.06))

    def window(x, y, s, ww=0.8, hh=0.95):
        z = s * (d / 2 + 0.03)
        p.append(box((x, y, z), (ww + 0.24, hh + 0.24, 0.12), WOOD, 0.02))
        p.append(box((x, y, z + s * 0.04), (ww, hh, 0.12), WINDOW, 0.0))
        p.append(box((x, y, z + s * 0.09), (0.07, hh, 0.06), WOOD_D, 0.0))
        p.append(box((x, y, z + s * 0.09), (ww, 0.07, 0.06), WOOD_D, 0.0))
        for u in (-1, 1):
            p.append(box((x + u * (ww / 2 + 0.3), y, z + s * 0.06), (0.36, hh + 0.12, 0.07), [SLATE_B, rgb("#3f7a4a"), TILE_R][seed % 3], 0.02))
        p.append(box((x, y - hh / 2 - 0.2, z + s * 0.16), (ww + 0.3, 0.2, 0.26), WOOD_L, 0.03))
        for u in range(5):
            q = np.array([x - ww / 2 + ww * u / 4, y - hh / 2 - 0.06, z + s * 0.18])
            p.append(soft(ball(q, 0.13, 4, 6).paint([PINK, HONEY, LEAF][u % 3])))

    door_x = -w * 0.2
    for x in ((w * 0.24,) if w < 5.5 else (w * 0.12, w * 0.36)):
        window(x, 1.75, 1)
    for x in (-w * 0.25, w * 0.25):
        window(x, 1.75, -1)
    o = [(-0.5, 0), (0.5, 0), (0.5, 1.5), (0.32, 1.85), (0, 2.0), (-0.32, 1.85), (-0.5, 1.5)]
    p.append(extrude([(a * 1.32, b * 1.08) for a, b in o], 0.24, rgb("#b9b3c4"), (door_x, 0.6, d / 2)))
    p.append(extrude(o, 0.34, WOOD_L, (door_x, 0.6, d / 2)))
    p.append(soft(ball((door_x + 0.32, 1.45, d / 2 + 0.2), 0.06, 5, 6).paint(GOLD, GOLD_GLOSS)))
    p.append(box((door_x, 0.3, d / 2 + 0.5), (1.6, 0.6, 0.8), rgb("#a9a2b8"), 0.06))
    p.append(box((door_x, 0.05, d / 2 + 1.05), (1.9, 0.5, 0.7), rgb("#968aa3"), 0.06))
    # Chimenea de piedra y, en algunas, un ala o un porche.
    cx = w * 0.3
    p.append(box((cx, h + rh * 0.75, -d * 0.2), (0.85, rh * 1.2, 0.85), rgb("#b9b3c4"), 0.08))
    p.append(box((cx, h + rh * 1.37, -d * 0.2), (1.05, 0.2, 1.05), rgb("#968aa3"), 0.05))
    p.append(lathe([(0.2, 0), (0.17, 0.4), (0.22, 0.45)], 8, rgb("#b5674a"), (cx, h + rh * 1.4, -d * 0.2)))
    if wing:
        q = np.array([-w / 2 - 1.1, 0, -d * 0.12])
        p.append(slab(q + Y * h * 0.32, (2.3, h * 0.64, d * 0.66), WALL, 2, 2, 3))
        p.append(box(q - Y * 0.55, (2.5, 2.2, d * 0.66 + 0.24), rgb("#a9a2b8"), 0.08))
        a, b = q + np.array([1.2, h * 0.95, -d * 0.42]), q + np.array([1.2, h * 0.95, d * 0.42])
        c, e = q + np.array([-1.5, h * 0.55, d * 0.42]), q + np.array([-1.5, h * 0.55, -d * 0.42])
        p.append(flat_roof(a, b, c, e, 4, 6, cols, rng, 0.09))
        p.append(solid([a, b, c, e, a - Y * 0.16, b - Y * 0.16, c - Y * 0.16, e - Y * 0.16], [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], WOOD_D))
    put(name, join(p), root, reach=0.9, strength=0.5)


def belfry(root):
    """Campanario: torre de 3 x 10 con arcos abiertos arriba, campana y chapitel rojo."""
    rng = np.random.default_rng(50)
    p = [slab((0, 3.3, 0), (3.0, 8.0, 3.0), WALL, 3, 7, 3, 0.02, rng), box((0, -0.4, 0), (3.6, 2.6, 3.6), rgb("#a9a2b8"), 0.1)]
    for y in (3.6, 7.3):
        p.append(box((0, y, 0), (3.3, 0.28, 3.3), STONE_2, 0.06))
    for sx in (-1, 1):
        for sz in (-1, 1):
            for k in range(8):
                p.append(box((sx * 1.4, 1.2 + k * 0.78, sz * 1.4), (0.62 if k % 2 else 0.42, 0.7, 0.42 if k % 2 else 0.62), vary(rng, rgb("#c9c2d0"), 0.05), 0.05))
            p.append(box((sx * 1.28, 8.45, sz * 1.28), (0.48, 2.3, 0.48), WALL, 0.04))
    for k in range(4):
        r = rot(y=90 * k)
        o = [(-1.05, 0), (1.05, 0), (1.05, 0.5), (0.85, 0.5)] + [(math.cos(a) * 0.85, 0.5 - math.sin(a) * 0.85) for a in np.linspace(0.3, math.pi - 0.3, 6)] + [(-0.85, 0.5), (-1.05, 0.5)]
        p.append(extrude([(a, 0.5 - b) for a, b in o], 0.36, WALL, r @ np.array([0, 9.1, 1.3]), r))
        p.append(box(r @ np.array([0, 7.75, 1.4]), (2.3, 0.5, 0.2), STONE_2, 0.04, r))
        p += arch_window(r @ np.array([0, 4.8, 1.5]), r @ Z, 0.7, 1.6, WINDOW)
        p.append(lathe([(0.55, 0), (0.55, 0.12)], 16, PAGE, r @ np.array([0, 2.4, 1.5]) + Y * 0.0, r @ Z)) if k % 2 == 0 else None
        if k % 2 == 0:
            q = r @ np.array([0, 2.4, 1.64])
            p.append(hoop(0.56, 0.06, GOLD, q, r @ Z, 18, 5, GOLD_GLOSS))
            p.append(beam(q, q + Y * 0.42, 0.05, 0.04, WOOD_D, 0.0, hint=r @ Z))
            p.append(beam(q, q + r @ np.array([0.28, -0.1, 0]), 0.05, 0.04, WOOD_D, 0.0, hint=r @ Z))
    p = [g for g in p if g is not None]
    p.append(lathe([(0.12, 9.0), (0.3, 8.9), (0.36, 8.5), (0.5, 8.2), (0.55, 8.12), (0.3, 8.14)][::-1], 14, GOLD, gloss=GOLD_GLOSS))
    p.append(rod((-1.2, 9.05, 0), (1.2, 9.05, 0), 0.09, WOOD_D, 7))
    p.append(box((0, 9.75, 0), (3.5, 0.3, 3.5), WOOD_D, 0.05))
    top = np.array([0, 14.5, 0])
    for k in range(4):
        r = rot(y=90 * k)
        lo = 10.0 - 0.2
        a, b = r @ np.array([-1.9, lo, 1.9]), r @ np.array([1.9, lo, 1.9])
        m0, m1 = mix(a, top, 0.36) * np.array([0.82, 1, 0.82]), mix(b, top, 0.36) * np.array([0.82, 1, 0.82])
        cols = [TILE_R, light(TILE_R, 0.08), dark(TILE_R, 0.1)]
        p.append(flat_roof(m0, m1, b, a, 3, 6, cols, rng, 0.09))
        e = 0.06
        p.append(flat_roof(top + r @ np.array([-e, 0, e]), top + r @ np.array([e, 0, e]), m1, m0, 6, 4, cols, rng, 0.08))
        p.append(solid([a, b, m1, m0, top, a * 0.98, b * 0.98], [[0, 1, 2, 3], [3, 2, 4]], dark(TILE_R, 0.3)))
        p.append(pipe([a, m0 * np.array([1.02, 1, 1.02]), top], [0.1, 0.09, 0.05], dark(TILE_R, 0.12), 8, 5))
    p.append(lathe([(0.12, 14.3), (0.16, 14.45), (0.05, 14.7), (0.04, 15.6)], 7, GOLD, gloss=GOLD_GLOSS))
    p.append(star(0.32, 0.1, GOLD_L, (0, 15.8, 0)))
    put("Belfry", join(p), root, reach=1.1, strength=0.5)
    put("BelfryGlow", lathe([(0.7, 7.95), (0.95, 8.2), (0.95, 9.0), (0.7, 9.4)], 12, rgb("#ff9be8"), angle=60), root)


def village(root):
    cottage(root, "House0", 1, 4.8, 4.4, 3.2, TILE_R, False)
    cottage(root, "House1", 2, 6.4, 4.8, 3.5, rgb("#b5503a"), True)
    cottage(root, "House2", 3, 5.4, 5.2, 4.0, rgb("#c8543a"), False)
    belfry(root)


# --- Adornos de los hitos ----------------------------------------------------------------------


def cloth(w, h, col, waves, cut, trim=GOLD_L):
    """Paño colgado (origen arriba al centro) con ondas, cenefa y punta en cola."""
    nu, nv = 10, 10
    v, f, fc = [], [], []
    for lay in (0, 1):
        for i in range(nu + 1):
            for j in range(nv + 1):
                u, t = i / nu, j / nv
                low = -h + cut * (1 - abs(u - 0.5) * 2) * (1 if cut > 0 else 1)
                v.append(((u - 0.5) * w, low * t, waves * math.sin(u * 11 + t * 2) * (0.3 + t) + 0.1 * (0.5 - lay)))
    m, b = nv + 1, (nu + 1) * (nv + 1)
    for i in range(nu):
        for j in range(nv):
            q = i * m + j
            c = trim if j == nv - 1 or i in (0, nu - 1) else col
            f += [[q, q + 1, q + m + 1, q + m], [b + q, b + q + m, b + q + m + 1, b + q + 1]]
            fc += [c, dark(c, 0.15)]
    return solid(v, f, np.array(fc), 80)


def festive(root):
    flags = [rgb("#7a4fd0"), rgb("#ff7ad9"), rgb("#4fb8e8")]
    # Farol de maná de la aldea: báculo de madera y cristal rosa entre garras.
    p = [lathe([(0.45, -0.6), (0.45, 0.1), (0.3, 0.25)], 8, rgb("#968aa3"), angle=30),
         pipe([(0, 0, 0), (0.06, 1.2, 0.03), (-0.04, 2.4, 0), (0, 3.4, 0)], [0.2, 0.16, 0.14, 0.17], WOOD_D, 14, 8),
         lathe([(0.18, 3.3), (0.42, 3.42), (0.44, 3.5), (0.3, 3.54)], 8, GOLD, gloss=GOLD_GLOSS)]
    for k in range(4):
        d = polar(1, math.tau * (k + 0.5) / 4)
        p.append(pipe([d * 0.38 + Y * 3.46, d * 0.56 + Y * 3.8, d * 0.46 + Y * 4.2, d * 0.2 + Y * 4.42], [0.05, 0.05, 0.045, 0.04], GOLD, 10, 6, GOLD_GLOSS))
    p.append(lathe([(0.34, 4.34), (0.36, 4.4), (0.16, 4.58), (0.06, 4.75)], 8, SLATE_B, angle=30))
    p.append(star(0.17, 0.08, GOLD_L, (0, 4.92, 0)))
    put("ManaLamp", join(p), root, reach=0.4, strength=0.45, ground=0.0)
    put("ManaLampGlow", facet(lathe([(0, 3.5), (0.32, 3.75), (0.34, 4.0), (0, 4.36)], 6, rgb("#ff9be8"))), root)
    for k in range(2):
        col = flags[k]
        p = [rod((-1.7, 8.35, 0.1), (1.7, 8.35, 0.1), 0.14, GOLD, 8, gloss=GOLD_GLOSS)]
        for s in (-1, 1):
            p.append(soft(ball((s * 1.75, 8.35, 0.1), 0.26, 6, 8).paint(GOLD_L, GOLD_GLOSS)))
        p.append(place(cloth(2.8, 6.6, col, 0.09, -1.1), (0, 8.3, 0.12)))
        p.append(moon(0.72, 0.14, GOLD_L, (0, 5.6, 0.3), gloss=0.4))
        p.append(star(0.36, 0.14, GOLD_L, (0.28, 5.6, 0.32)))
        put(f"WallBanner{k}", join(p), root)
    for k, col in enumerate(flags):
        p = [rod((0, 0, 0), (0, 7.5, 0), 0.17, GOLD, 7, 0.1, GOLD_GLOSS), star(0.5, 0.2, GOLD_L, (0, 7.9, 0))]
        v, f, fc = [], [], []
        nu = 12
        for lay in (0, 1):
            for i in range(nu + 1):
                u = i / nu
                for j in range(3):
                    t = j / 2
                    hh = 1.3 * (1 - 0.25 * u)
                    x = 0.1 + 4.6 * u - (0.9 * (1 - abs(t - 0.5) * 2) if i == nu else 0)
                    v.append((x, 6.2 + (0.5 - t) * 2 * hh - 0.25 * u, 0.32 * math.sin(u * 7) * (0.25 + u) + 0.07 * (0.5 - lay)))
        m, b = 3, (nu + 1) * 3
        for i in range(nu):
            for j in range(2):
                q = i * m + j
                c = GOLD_L if i in (0, nu - 1) else col
                f += [[q, q + 1, q + m + 1, q + m], [b + q, b + q + m, b + q + m + 1, b + q + 1]]
                fc += [c, dark(c, 0.12)]
        p.append(solid(v, f, np.array(fc), 80))
        for s in (-1, 1):
            p.append(star(0.52, 0.16, GOLD_L, (1.75, 6.1, 0.1 + s * 0.16)))
        put(f"Flag{k}", join(p), root)
    p = [rod((-2.1, 4.6, 0), (2.1, 4.6, 0), 0.18, GOLD, 8, gloss=GOLD_GLOSS)]
    for s in (-1, 1):
        p.append(soft(ball((s * 2.15, 4.6, 0), 0.32, 6, 8).paint(GOLD_L, GOLD_GLOSS)))
    p.append(place(cloth(3.6, 9.6, flags[0], 0.12, -1.6), (0, 4.6, 0.05)))
    p.append(moon(1.0, 0.16, GOLD_L, (0, 1.1, 0.26), gloss=0.4))
    p.append(star(0.5, 0.16, flags[1], (0.38, 1.1, 0.28)))
    for y in (-1.4, -2.6, -3.7):
        p.append(star(0.34, 0.12, GOLD_L, (0, y, 0.26), points=4, inner=0.35))
    put("KeepBanner", join(p), root)


def realm(root):
    mountains(root)
    castle(root)
    village(root)
    festive(root)


if __name__ == "__main__":
    main({"nature": nature, "plants": plants, "realm": realm}, ROOT / "game/world/models")
