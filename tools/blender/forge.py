"""Taller de edificios, muebles y paisaje para Blender (lo usan hut.py, sanctum.py, machines.py,
land.py y crystals.py). Amplía `kit.py`: piezas con canto matado, torneadas, tejas, remaches...

Mismas reglas que el kit: coordenadas de Godot, color sRGB por vértice con la sombra de los rincones
ya pintada, UV.y = brillo (metal, vidrio) y, en el paisaje, el alfa del color = dibujo de
`world/terrain.gdshader` (hierba, roca, hojas, corteza...).
"""

import math
import sys
from pathlib import Path

import bpy  # antes que bmesh
import bmesh  # isort: skip
import numpy as np
from mathutils import Vector
from mathutils.geometry import tessellate_polygon

sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import (  # noqa: E402, F401
    ROOT, Geo, ball, basis, bvh, dark, decimate, export, from_blender, join, light, mix, new_scene,
    rgb, sculpt, spline, sstep, to_blender, tube,
)
from kit import _mesh as kit_mesh  # noqa: E402

# Dibujos de world/terrain.gdshader (los mismos números que MeshKit.PAT_*).
GRASS, DIRT, ROCK, LEAVES, BARK, SNOWY = 1, 2, 3, 4, 5, 6
X, Y, Z = np.eye(3)
IRON_GLOSS, GOLD_GLOSS, GLASS_GLOSS = 0.45, 0.85, 1.0


def rot(x=0.0, y=0.0, z=0.0):
    """Matriz de giro (grados, orden Y·X·Z como en Godot) para vectores columna."""
    a, b, c = (math.radians(k) for k in (x, y, z))
    rx = np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]])
    ry = np.array([[math.cos(b), 0, math.sin(b)], [0, 1, 0], [-math.sin(b), 0, math.cos(b)]])
    rz = np.array([[math.cos(c), -math.sin(c), 0], [math.sin(c), math.cos(c), 0], [0, 0, 1]])
    return ry @ rx @ rz


def place(g: Geo, at=(0, 0, 0), r=None, scale=1.0) -> Geo:
    """Copia girada, escalada y movida (con sus normales)."""
    g = g.copy()
    g.v = g.v * np.asarray(scale)
    if g.n is not None:
        g.n = g.n / np.asarray(scale)
        g.n = g.n / np.linalg.norm(g.n, axis=1)[:, None]
    if r is not None:
        g.v = g.v @ r.T
        if g.n is not None:
            g.n = g.n @ r.T
    g.v = g.v + np.asarray(at, float)
    return g


def around(g: Geo, n, radius=0.0, phase=0.0, at=(0, 0, 0)):
    """`n` copias en corro (la pieza mira hacia +X)."""
    out = []
    for k in range(n):
        a = phase + 360.0 * k / n
        r = rot(y=-a)
        out.append(place(g, np.asarray(at) + r @ np.array([radius, 0, 0]), r))
    return out


# --- Sólidos con aristas vivas donde toca ------------------------------------------------------


def solid(v, faces, color, angle=35.0, gloss=0.0) -> Geo:
    """Pieza cerrada: normales suaves salvo en aristas de más de `angle` grados y donde cambia el
    color. `color`: uno, o uno por cara."""
    color = np.asarray(color, float)
    per_face = color.ndim == 2
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in np.asarray(v, float)]
    fs, seen = [], []
    for i, f in enumerate(faces):
        try:
            fs.append(bm.faces.new([vs[k] for k in dict.fromkeys(int(q) for q in f)]))
            seen.append(i)
        except ValueError:
            continue
    bm.faces.index_update()
    bm.verts.index_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bm.calc_volume(signed=True) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    lim = math.cos(math.radians(angle))
    nor = [f.normal.copy() * max(f.calc_area(), 1e-9) for f in fs]
    unit = [f.normal.copy() for f in fs]
    col = [tuple(np.round(color[seen[i]], 4)) if per_face else 0 for i in range(len(fs))]
    slot, ov, on, oc = {}, [], [], []
    for vert in bm.verts:
        left = {f.index for f in vert.link_faces}
        while left:
            stack, group = [left.pop()], []
            while stack:
                i = stack.pop()
                group.append(i)
                for e in fs[i].edges:
                    if vert not in e.verts:
                        continue
                    for o in e.link_faces:
                        j = o.index
                        if j in left and unit[i].dot(unit[j]) > lim and col[i] == col[j]:
                            left.discard(j)
                            stack.append(j)
            n = Vector((0, 0, 0))
            for i in group:
                n += nor[i]
                slot[(i, vert.index)] = len(ov)
            n = n.normalized() if n.length > 1e-12 else unit[group[0]]
            ov.append(tuple(vert.co))
            on.append(tuple(n))
            oc.append(color[seen[group[0]]] if per_face else color)
    of = []
    for i, f in enumerate(fs):
        of.append([slot[(i, w.index)] for w in f.verts])
    bm.free()
    g = Geo(np.array(ov), of)
    g.n = np.array(on)
    g.c = np.array(oc, float).reshape(-1, 3)
    g.gloss[:] = gloss
    return g


def soft(g: Geo, angle=180.0) -> Geo:
    """Normales suaves para una pieza del kit (ball, tube, sculpt), sin perder su color."""
    me = kit_mesh(g)
    n = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("normal", n)
    bpy.data.meshes.remove(me)
    g = g.copy()
    g.n = from_blender(n.reshape(-1, 3))
    return g


def facet(g: Geo) -> Geo:
    """Caras planas (cristal tallado, roca viva)."""
    v, f, n, idx = [], [], [], []
    for t in g.f:
        p = g.v[list(t)]
        nn = sum(np.cross(p[i] - p[0], p[i + 1] - p[0]) for i in range(1, len(t) - 1))
        ln = np.linalg.norm(nn)
        if ln < 1e-12:
            continue
        f.append(range(len(v), len(v) + len(t)))
        v += list(p)
        n += [nn / ln] * len(t)
        idx += list(t)
    o = Geo(np.array(v), f)
    o.n = np.array(n)
    o.c, o.gloss, o.sway, o.pat = g.c[idx], g.gloss[idx], g.sway[idx], g.pat[idx]
    return o


def box(c, s, color, bev=0.02, r=None, top=(1.0, 1.0), wob=0.0, rng=None, gloss=0.0, top_color=None):
    """Caja con los cantos matados (`bev` m; 0 = viva). `top` estrecha la cara de arriba en x, z."""
    h = np.asarray(s, float) * 0.5
    bev = min(bev, h.min() * 0.6)
    sg = np.array([[sx, sy, sz] for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)], float)
    corner = sg * h
    if wob and rng is not None:
        corner = corner + rng.uniform(-wob, wob, (8, 3))
    k = np.where(sg[:, 1] > 0)[0]
    corner[k, 0] *= top[0]
    corner[k, 2] *= top[1]
    v, n = [], []
    for i in range(8):
        for ax in range(3):
            p = corner[i] - sg[i] * bev
            p[ax] = corner[i][ax]
            v.append(p)
            nn = np.zeros(3)
            nn[ax] = sg[i][ax]
            n.append(nn)
    f = []

    def cid(a, b, d):
        return a * 4 + b * 2 + d

    for ax in range(3):
        o1, o2 = [a for a in range(3) if a != ax]
        for s0 in (0, 1):
            q = []
            for a, b in ((0, 0), (1, 0), (1, 1), (0, 1)):
                t = [0, 0, 0]
                t[ax], t[o1], t[o2] = s0, a, b
                q.append(cid(*t) * 3 + ax)
            f.append(q)
    if bev > 0:
        for ax in range(3):
            o1, o2 = [a for a in range(3) if a != ax]
            for a in (0, 1):
                for b in (0, 1):
                    t0, t1 = [0, 0, 0], [0, 0, 0]
                    t0[o1], t0[o2], t1[o1], t1[o2], t1[ax] = a, b, a, b, 1
                    i, j = cid(*t0), cid(*t1)
                    f.append([i * 3 + o1, j * 3 + o1, j * 3 + o2, i * 3 + o2])
        for i in range(8):
            f.append([i * 3, i * 3 + 1, i * 3 + 2])
    g = Geo(np.array(v), f)
    g.n = np.array(n)
    g.paint(color, gloss)
    if top_color is not None:
        g.c[(g.n[:, 1] > 0.5)] = top_color
    if r is not None:
        g.v, g.n = g.v @ r.T, g.n @ r.T
    g.v = g.v + np.asarray(c, float)
    return g


def beam(a, b, w, d, color, bev=0.02, hint=Z, **kw):
    """Viga de `a` a `b`, de sección `w` x `d`."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    ln = np.linalg.norm(b - a)
    way = (b - a) / ln
    hint = np.asarray(hint, float)
    if abs(way @ hint) > 0.95 * np.linalg.norm(hint):
        hint = X
    r = basis(way, hint).T
    if np.linalg.det(r) < 0:
        r[:, 0] *= -1
    return box((a + b) / 2, (w, ln, d), color, bev, r, **kw)


def bend(g: Geo) -> Geo:
    """Enrosca una pieza alrededor del eje Y: x = radio, z = arco medido a ese radio medio."""
    g = g.copy()
    a = g.v[:, 2] / (np.min(g.v[:, 0]) + np.max(g.v[:, 0])) * 2
    c, s = np.cos(a), np.sin(a)
    g.v = np.column_stack([g.v[:, 0] * c, g.v[:, 1], g.v[:, 0] * s])
    n = g.n
    g.n = np.column_stack([n[:, 0] * c - n[:, 2] * s, n[:, 1], n[:, 0] * s + n[:, 2] * c])
    return g


def wedge(r0, r1, a0, a1, y0, y1, color, bev=0.02, gap=0.012, **kw):
    """Dovela: trozo de corona circular entre los ángulos `a0` y `a1` (rad)."""
    m = (r0 + r1) / 2
    g = box((m, (y0 + y1) / 2, 0), (r1 - r0 - gap, y1 - y0, (a1 - a0) * m - gap), color, bev, **kw)
    return place(bend(g), r=rot(y=-math.degrees((a0 + a1) / 2)))


def slab(c, s, color, nx=1, ny=1, nz=1, blotch=0.0, rng=None):
    """Caja de caras subdivididas (paredes, suelos): la sombra pintada tiene dónde agarrar."""
    h = np.asarray(s, float) * 0.5
    cnt = (nx, ny, nz)
    v, f, n = [], [], []
    for ax in range(3):
        o1, o2 = [a for a in range(3) if a != ax]
        for sg in (-1, 1):
            base = len(v)
            for i in range(cnt[o1] + 1):
                for j in range(cnt[o2] + 1):
                    p = np.zeros(3)
                    p[ax] = sg * h[ax]
                    p[o1] = (2 * i / cnt[o1] - 1) * h[o1]
                    p[o2] = (2 * j / cnt[o2] - 1) * h[o2]
                    v.append(p)
                    nn = np.zeros(3)
                    nn[ax] = sg
                    n.append(nn)
            m = cnt[o2] + 1
            for i in range(cnt[o1]):
                for j in range(cnt[o2]):
                    q = base + i * m + j
                    f.append([q, q + 1, q + m + 1, q + m])
    g = Geo(np.array(v) + np.asarray(c, float), f)
    g.n = np.array(n)
    g.paint(color)
    if blotch and rng is not None:
        g.c = np.clip(g.c * (1 + rng.normal(0, blotch, (len(g.v), 1))), 0, 1)
    return g


def lathe(prof, sides, color, at=(0, 0, 0), axis=None, angle=35.0, gloss=0.0, phase=0.0, squash=1.0):
    """Torno: `prof` = [(radio, altura)] de abajo a arriba. `color`: uno o uno por tramo."""
    prof = [(max(0.0, float(r)), float(y)) for r, y in prof]
    color = np.asarray(color, float)
    seg = color if color.ndim == 2 else None
    if prof[0][0] > 0:
        prof = [(0.0, prof[0][1])] + prof
        seg = None if seg is None else np.vstack([seg[:1], seg])
    if prof[-1][0] > 0:
        prof = prof + [(0.0, prof[-1][1])]
        seg = None if seg is None else np.vstack([seg, seg[-1:]])
    v, rows = [], []
    for r, y in prof:
        if r == 0.0:
            rows.append([len(v)] * sides)
            v.append((0, y, 0))
        else:
            rows.append(list(range(len(v), len(v) + sides)))
            for j in range(sides):
                a = math.radians(phase) + math.tau * j / sides
                v.append((math.cos(a) * r, y, math.sin(a) * r * squash))
    f, fc = [], []
    for i in range(len(rows) - 1):
        for j in range(sides):
            k = (j + 1) % sides
            q = list(dict.fromkeys([rows[i][j], rows[i + 1][j], rows[i + 1][k], rows[i][k]]))
            if len(q) >= 3:
                f.append(q)
                fc.append(seg[min(i, len(seg) - 1)] if seg is not None else color)
    g = solid(v, f, np.array(fc), angle, gloss)
    if axis is not None:
        r = basis(axis).T
        if np.linalg.det(r) < 0:
            r[:, 0] *= -1
        g.v, g.n = g.v @ r.T, g.n @ r.T
    g.v = g.v + np.asarray(at, float)
    return g


def rod(a, b, r, color, sides=8, r1=None, gloss=0.0):
    a, b = np.asarray(a, float), np.asarray(b, float)
    ln = np.linalg.norm(b - a)
    return lathe([(r, 0), (r1 if r1 is not None else r, ln)], sides, color, a, b - a, gloss=gloss)


def pipe(pts, r, color, n=12, sides=8, gloss=0.0, flat=1.0):
    """Tubo suave por varios puntos (radio fijo o uno por punto)."""
    rr = [r] * len(pts) if np.isscalar(r) else r
    return soft(tube(pts, rr, n, sides, flat).paint(color, gloss))


def hoop(radius, thick, color, at=(0, 0, 0), axis=None, sides=20, sec=6, gloss=0.0, height=None):
    """Aro (toro) alrededor del eje Y; `height` lo aplasta en banda."""
    height = thick if height is None else height
    v, f = [], []
    for i in range(sides):
        a = math.tau * i / sides
        for j in range(sec):
            b = math.tau * j / sec
            r = radius + math.cos(b) * thick
            v.append((math.cos(a) * r, math.sin(b) * height, math.sin(a) * r))
    for i in range(sides):
        for j in range(sec):
            k, m = (i + 1) % sides, (j + 1) % sec
            f.append([i * sec + j, i * sec + m, k * sec + m, k * sec + j])
    return place(solid(v, f, color, 50.0, gloss), at, None if axis is None else _axis_rot(axis))


def _axis_rot(axis):
    r = basis(axis).T
    if np.linalg.det(r) < 0:
        r[:, 0] *= -1
    return r


def extrude(outline, depth, color, at=(0, 0, 0), r=None, angle=35.0, gloss=0.0, side=None, puff=0.0):
    """Silueta plana (x, y) con grosor en z, centrada en z = 0. `puff` abomba la cara (en m)."""
    p = [(float(a), float(b)) for a, b in outline]
    n = len(p)
    tris = tessellate_polygon([[Vector((a, b, 0)) for a, b in p]])
    v = [(a, b, depth / 2) for a, b in p] + [(a, b, -depth / 2) for a, b in p]
    f, fc = [], []
    side = color if side is None else side
    if puff:
        c = np.mean(p, axis=0)
        v += [(c[0], c[1], depth / 2 + puff), (c[0], c[1], -depth / 2 - puff)]
        for i in range(n):
            f += [[i, (i + 1) % n, 2 * n], [n + i, n + (i + 1) % n, 2 * n + 1]]
            fc += [color, color]
    else:
        for t in tris:
            f += [[int(i) for i in t], [n + int(i) for i in t]]
            fc += [color, color]
    for i in range(n):
        k = (i + 1) % n
        f.append([i, k, n + k, n + i])
        fc.append(side)
    return place(solid(v, f, np.array(fc), angle, gloss), at, r)


def star(radius, depth, color, at=(0, 0, 0), r=None, points=5, inner=0.45, gloss=GOLD_GLOSS):
    """Estrella abombada, de cara a +Z y -Z."""
    out = []
    for k in range(points * 2):
        a = math.pi / 2 + math.pi * k / points
        q = radius * (1.0 if k % 2 == 0 else inner)
        out.append((math.cos(a) * q, math.sin(a) * q))
    return extrude(out, depth * 0.3, color, at, r, 20.0, gloss, puff=depth * 0.5)


def leaf(p, d, ln, w, color, fold=0.25, droop=0.2):
    """Hoja o pétalo doblado por el nervio, con las dos caras (16 triángulos)."""
    p, d = np.asarray(p, float), np.asarray(d, float)
    d = d / np.linalg.norm(d)
    side = np.cross(d, Y)
    side = X if np.linalg.norm(side) < 1e-3 else side / np.linalg.norm(side)
    up = np.cross(side, d)
    mid = p + d * ln * 0.5 + up * ln * 0.08
    end = p + d * ln - up * ln * droop
    pts = [p, mid, end, mid + side * w + up * w * fold, mid - side * w + up * w * fold]
    v, n, f = [], [], []
    for s in (1, -1):
        b = len(v)
        v += [q + up * 0.0015 * s for q in pts]
        n += [up * s, up * s, (up + d * 0.6) * s, up * s + side * 0.7, up * s - side * 0.7]
        f += [(b, b + 3, b + 1), (b + 3, b + 2, b + 1), (b, b + 1, b + 4), (b + 1, b + 2, b + 4)]
    g = Geo(np.array(v), f)
    g.n = np.array(n)
    g.n /= np.linalg.norm(g.n, axis=1)[:, None]
    g.paint(color)
    g.c[[0, 5]] = dark(color, 0.3)
    g.c[[2, 7]] = light(np.asarray(color), 0.2)
    return g


def heading(d, up=Y):
    """Giro que lleva +Z a la dirección `d` (para poner adornos de cara hacia fuera)."""
    z = np.asarray(d, float)
    z = z / np.linalg.norm(z)
    x = np.cross(up, z)
    x = X if np.linalg.norm(x) < 1e-6 else x / np.linalg.norm(x)
    return np.column_stack([x, np.cross(z, x), z])


def sheet(nx, nz, at, colors, thick=0.03, angle=60.0, gloss=0.0):
    """Tela o papel: rejilla con grosor. `at(u, v)` -> punto (0..1); `colors(i, j)` -> color del cuadro."""
    v, f, fc = [], [], []
    for lay in (0, 1):
        for i in range(nx + 1):
            for j in range(nz + 1):
                p = np.array(at(i / nx, j / nz), float)
                v.append(p - np.array([0, thick * lay, 0]))
    m = nz + 1
    b = (nx + 1) * m
    for i in range(nx):
        for j in range(nz):
            q = i * m + j
            f += [[q, q + 1, q + m + 1, q + m], [b + q, b + q + m, b + q + m + 1, b + q + 1]]
            c = np.asarray(colors(i, j), float)
            fc += [c, dark(c, 0.3)]
    rim = [(i, 0) for i in range(nx)] + [(nx, j) for j in range(nz)]
    rim += [(i, nz) for i in range(nx, 0, -1)] + [(0, j) for j in range(nz, 0, -1)]
    for k, (i, j) in enumerate(rim):
        i2, j2 = rim[(k + 1) % len(rim)]
        q, w = i * m + j, i2 * m + j2
        f.append([q, w, b + w, b + q])
        fc.append(dark(np.asarray(colors(min(i, nx - 1), min(j, nz - 1)), float), 0.12))
    return solid(v, f, np.array(fc), angle, gloss)


def masonry(c, s, colors, rng, course=0.2, bev=0.03, proud=0.03, gap=0.012, faces="xz"):
    """Muro macizo de sillares irregulares alrededor de una caja (con su relleno de argamasa)."""
    c, s = np.asarray(c, float), np.asarray(s, float)
    out = [box(c, s - 0.03, dark(colors[0], 0.45), 0.0)]
    rows = max(1, int(round(s[1] / course)))
    hh = s[1] / rows
    for k in range(rows):
        y = c[1] - s[1] / 2 + hh * (k + 0.5)
        for ax in (0, 2):
            if "xyz"[ax] not in faces:
                continue
            o = 2 - ax
            for sg in (-1, 1):
                ln = s[o] + 0.04
                cnt = max(1, int(round(ln / (course * 1.55))))
                cuts = np.linspace(-ln / 2, ln / 2, cnt + 1)
                if cnt > 1:
                    cuts[1:-1] += rng.uniform(-0.22, 0.22, cnt - 1) * ln / cnt + (
                        (k % 2) - 0.5) * 0.3 * ln / cnt
                for a, b in zip(cuts[:-1], cuts[1:]):
                    p = np.zeros(3)
                    p[ax] = c[ax] + sg * (s[ax] / 2 - 0.03)
                    p[o] = c[o] + (a + b) / 2
                    p[1] = y
                    z = np.zeros(3)
                    z[ax] = 0.08 + proud * rng.uniform(0.2, 1.4)
                    z[o] = b - a - gap
                    z[1] = hh - gap
                    col = vary(rng, colors[rng.integers(len(colors))], 0.1)
                    out.append(box(p, z, col, bev, wob=0.008, rng=rng))
    return join(out)


# --- Tejas -------------------------------------------------------------------------------------


def tile(w, ln, t, color, tip=0.35):
    """Teja de escama: cara redondeada por abajo, en el plano XY mirando a +Z, colgando hacia -Y."""
    o = [(-w / 2, 0), (-w / 2, -ln * (1 - tip)), (-w * 0.27, -ln * (1 - tip * 0.25)), (0, -ln),
         (w * 0.27, -ln * (1 - tip * 0.25)), (w / 2, -ln * (1 - tip)), (w / 2, 0)]
    v, n, f = [], [], []
    for x, y in o:
        k = -y / ln
        v.append((x, y, t * (0.35 + 0.65 * k)))
        n.append((x / w * 0.7, -0.05 - 0.35 * k, 1.0))
    f.append(list(range(7)))
    b = len(v)
    for x, y in o:
        v.append((x, y, t * (0.35 + 0.65 * (-y / ln))))
        n.append((x / w * 1.6, y / ln if abs(y) > 0 else 0.0, 0.25))
    for x, y in o:
        v.append((x, y, -t * 0.6))
        n.append((x / w * 1.6, y / ln if abs(y) > 0 else 0.0, 0.25))
    for i in range(6):
        f.append([b + i, b + i + 1, b + 7 + i + 1, b + 7 + i])
    g = Geo(np.array(v, float), f)
    g.n = np.array(n, float)
    g.n /= np.linalg.norm(g.n, axis=1)[:, None]
    g.paint(color)
    g.c[7:] = dark(color, 0.35)
    edge = np.array([3, 2, 4])
    g.c[edge] = light(np.asarray(color), 0.12)
    return g


def scale_roof(radius_at, y0, y1, rows, width, colors, rng, t=0.05, shift=None, overlap=1.5):
    """Tejado de escamas alrededor del eje Y. `radius_at(y)`, `shift(y)` = desvío del eje (x, z)."""
    out = []
    ys = np.linspace(y0, y1, rows + 1)
    for k in range(rows):
        y = ys[k + 1]
        dy = ys[k + 1] - ys[k]
        r1, r0 = radius_at(y), radius_at(ys[k])
        slope = np.array([r0 - r1, -dy])
        ln = np.linalg.norm(slope)
        m = max(6, int(round(math.tau * r0 / width)))
        off = np.zeros(2) if shift is None else np.asarray(shift(y))
        off0 = np.zeros(2) if shift is None else np.asarray(shift(ys[k]))
        for j in range(m):
            a = math.tau * (j + 0.5 * (k % 2) + rng.uniform(-0.06, 0.06)) / m
            d = np.array([math.cos(a), 0, math.sin(a)])
            top = np.array([off[0], y, off[1]]) + d * r1
            low = np.array([off0[0], ys[k], off0[1]]) + d * r0
            up = (top - low) / np.linalg.norm(top - low)
            side = np.cross(up, d)
            side /= np.linalg.norm(side)
            nrm = np.cross(side, up)
            base = np.asarray(colors[rng.integers(len(colors))], float)
            c = np.clip(base * rng.uniform(0.88, 1.1), 0, 1)
            w = math.tau * r0 / m * 1.08
            g = tile(w, ln * overlap * rng.uniform(0.96, 1.05), t, c)
            r = np.column_stack([side, up, nrm])
            if np.linalg.det(r) < 0:
                r[:, 0] *= -1
            out.append(place(g, top, r))
    return join(out)


def flat_roof(a, b, c, d, rows, cols, colors, rng, t=0.05, overlap=1.45, tip=0.35):
    """Faldón de tejas: `a`-`b` es la cumbrera y `d`-`c` el alero (a sobre d, b sobre c)."""
    a, b, c, d = (np.asarray(p, float) for p in (a, b, c, d))
    out = []
    for k in range(rows):
        u0, u1 = k / rows, (k + 1) / rows
        for j in range(cols + (k % 2)):
            s = (j + 0.5 - 0.5 * (k % 2)) / cols
            s = min(max(s, 0.25 / cols), 1 - 0.25 / cols)
            top = mix(mix(a, b, s), mix(d, c, s), u0)
            low = mix(mix(a, b, s), mix(d, c, s), u1)
            up = top - low
            ln = np.linalg.norm(up)
            up = up / ln
            side = b - a
            side = side - up * side.dot(up)
            side /= np.linalg.norm(side)
            nrm = np.cross(side, up)
            if nrm[1] < 0:
                side, nrm = -side, -nrm
            wd = np.linalg.norm(mix(d, c, 1.0) - mix(d, c, 0.0)) * u1 + np.linalg.norm(b - a) * (1 - u1)
            base = np.asarray(colors[rng.integers(len(colors))], float)
            g = tile(wd / cols * 1.04, ln * overlap * rng.uniform(0.95, 1.06), t,
                     np.clip(base * rng.uniform(0.86, 1.1), 0, 1), tip)
            out.append(place(g, top, np.column_stack([side, up, nrm])))
    return join(out)


# --- Color y remate ----------------------------------------------------------------------------


def vary(rng, c, k=0.08):
    """Un color parecido (cada tabla y cada piedra, distinta)."""
    return np.clip(np.asarray(c, float) * rng.uniform(1 - k, 1 + k) + rng.uniform(-k, k, 3) * 0.12, 0, 1)


def grade(g: Geo, y0, y1, low=0.8, high=1.06):
    """Degradado de abajo (más oscuro y sucio) a arriba."""
    k = sstep(y0, y1, g.v[:, 1])[:, None]
    g.c = np.clip(g.c * (low + (high - low) * k), 0, 1)
    return g


def pattern(g: Geo, p) -> Geo:
    g.pat[:] = p
    return g


def ao(g: Geo, reach, strength=0.6, rays=32, blockers=None, ground=None) -> Geo:
    """Sombra de rincones horneada en el color. `ground`: altura de un suelo que también tapa."""
    tree = bvh(*(blockers or [g]))
    rng = np.random.default_rng(7)
    d = rng.normal(size=(rays, 3))
    d /= np.linalg.norm(d, axis=1)[:, None]
    dots = g.n @ d.T
    out = np.zeros(len(g.v))
    cache = {}
    for i in range(len(g.v)):
        p, nn = g.v[i], g.n[i]
        key = (*np.round(p, 3), *np.round(nn, 1))
        if key in cache:
            out[i] = cache[key]
            continue
        start = Vector(p + nn * max(reach * 0.03, 0.004))
        tot = hit = 0.0
        for q in range(rays):
            w = dots[i, q]
            r = d[q] if w >= 0 else -d[q]
            w = abs(w)
            tot += w
            dist = tree.ray_cast(start, Vector(r), reach)[3]
            if ground is not None and r[1] < 0:
                gd = max(p[1] - ground, 0.0) / -r[1]
                if gd < reach and (dist is None or gd < dist):
                    dist = gd
            if dist is not None:
                hit += w * (1 - dist / reach)
        out[i] = cache[key] = hit / max(tot, 1e-6)
    k = np.clip(out * strength * 1.6, 0, strength)[:, None]
    g.c = g.c * (1 - k * np.array([1.0, 0.92, 0.8]))
    return g


def put(name, parts, root, at=(0, 0, 0), reach=0.0, strength=0.6, blockers=None, ground=None, r=None):
    """Objeto final. `reach` > 0 pinta la sombra de los rincones. `r`: giro del nodo."""
    g = join(parts) if isinstance(parts, (list, tuple)) else parts.copy()
    if g.n is None:
        g = soft(g)
    if reach:
        others = [g] + ([] if blockers is None else list(blockers))
        g = ao(g, reach, strength, blockers=others, ground=ground)
    # Las caras se orientan según sus normales: nadie tiene que pensar en el sentido de giro.
    faces = []
    for t in g.f:
        p = g.v[list(t)]
        nn = sum(np.cross(p[i] - p[0], p[i + 1] - p[0]) for i in range(1, len(t) - 1))
        faces.append(tuple(t) if nn @ g.n[list(t)].sum(axis=0) >= 0 else tuple(t[::-1]))
    me = bpy.data.meshes.new(name)
    me.from_pydata(to_blender(g.v).tolist(), [], faces)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.parent = root
    ob.location = to_blender(np.array([at], float))[0]
    me.shade_smooth()
    col = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    rgba = np.column_stack([np.clip(g.c, 0, 1), 1.0 - g.pat * 0.1])
    col.data.foreach_set("color", rgba.ravel())
    me.color_attributes.active_color = col
    uv = me.uv_layers.new(name="UVMap")
    idx = np.empty(len(me.loops), dtype=np.int32)
    me.loops.foreach_get("vertex_index", idx)
    uv.data.foreach_set("uv", np.column_stack([g.sway, 1.0 - g.gloss])[idx].ravel())
    me.normals_split_custom_set_from_vertices(to_blender(g.n).tolist())
    print(f"  {name}: {sum(len(t) - 2 for t in g.f)} tri")
    return ob


def main(builders, out: Path):
    """Línea de comandos común: `python X.py [modelo ...] [--blend CARPETA]`."""
    args = sys.argv[1:]
    blend = None
    if "--blend" in args:
        i = args.index("--blend")
        blend = Path(args[i + 1])
        del args[i : i + 2]
    for name, fn in builders.items():
        if args and name not in args:
            continue
        root = new_scene()
        print(name)
        fn(root)
        export(out / f"{name}.glb", blend)
