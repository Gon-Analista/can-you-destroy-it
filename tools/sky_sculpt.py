#!/usr/bin/env python3
"""Taller de esculturas de luz para las constelaciones (lo usa `sky_art.py`).

Cada figura se modela en 3D con formas redondas que se funden (bolas alargadas y tubos), se mira de
frente y se graba como un dibujo antiguo: contorno, pliegues donde una parte pasa por delante de
otra y miles de trazos cortos que siguen el pelo, la pluma o la piedra y se encienden donde da la
luz. Así tiene volumen de verdad, no una silueta plana.

Unidades: las del lienzo de la figura (440x300), x derecha, y abajo, z hacia quien mira.
"""
import numpy as np
from scipy import ndimage as ndi

W, H = 440, 300


def vec(*a):
    return np.array(a, np.float32)


def unit(v):
    v = np.asarray(v, np.float32)
    return v / max(float(np.linalg.norm(v)), 1e-6)


def rot(yaw=0.0, pitch=0.0, roll=0.0):
    """Giro en grados: `yaw` a los lados, `pitch` arriba y abajo, `roll` ladea."""
    a, b, c = np.radians([yaw, pitch, roll])
    ry = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    rx = np.array([[1, 0, 0], [0, np.cos(b), -np.sin(b)], [0, np.sin(b), np.cos(b)]])
    rz = np.array([[np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]])
    return (ry @ rx @ rz).astype(np.float32)


def spline(pts, n=12):
    """Catmull-Rom por puntos de cualquier dimensión."""
    p = np.asarray(pts, np.float32)
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(q) - 2):
        for t in np.linspace(0, 1, n, endpoint=False):
            a, b, c, d = q[i - 1], q[i], q[i + 1], q[i + 2]
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2
                              + (3 * b - a - 3 * c + d) * t**3))
    out.append(p[-1])
    return np.array(out, np.float32)


class Pose:
    """Coloca puntos del modelo en el lienzo: giro, escala y sitio."""

    def __init__(self, at=(0, 0, 0), r=None, s=1.0, parent=None):
        self.at, self.r, self.s, self.parent = vec(*at), (rot() if r is None else r), s, parent

    def __call__(self, p):
        q = (np.asarray(p, np.float32) @ self.r.T) * self.s + self.at
        return self.parent(q) if self.parent else q

    def dir(self, v):
        q = np.asarray(v, np.float32) @ self.r.T
        return self.parent.dir(q) if self.parent else q

    def basis(self):
        return self.parent.basis() @ self.r if self.parent else self.r

    def scale(self):
        return self.s * (self.parent.scale() if self.parent else 1.0)


class Part:
    """Una pieza: sus formas se funden entre sí; con las demás piezas, no (queda un pliegue)."""

    def __init__(self, pose, blend=6.0, fur=1.0, length=12.0, light=1.0, jitter=0.25, edge=1.0):
        self.pose, self.blend, self.fur, self.length = pose, blend, fur, length
        self.light, self.jitter, self.edge = light, jitter, edge
        self.prims = []

    def ball(self, at, radii, r=None, flow=(0, 1, 0), cut=False, power=2.0):
        """Bola alargada. `flow`: hacia dónde cae el pelo. `cut`: en vez de sumar, vacía. `power`
        mayor que 2 la acerca a una caja. `flow` también puede ser un centro: ("radial", punto)."""
        s = self.pose.scale()
        m = self.pose.basis() @ (rot() if r is None else r)
        rr = np.asarray(radii, np.float32) * s
        c = self.pose(at)
        ext = np.sqrt(((m * rr) ** 2).sum(1))
        self.prims.append(("ball", c, m, rr, ext * (1.0 if power == 2 else 1.45), self._flow(flow), cut, power))
        return self

    def _flow(self, flow):
        if isinstance(flow[0], str):
            return self.pose(flow[1])[None]
        return unit(self.pose.dir(flow))

    def tube(self, pts, radii, n=8, flow=None):
        """Tubo por una curva, con un radio por punto."""
        q = spline(np.column_stack([np.asarray(pts, np.float32), np.asarray(radii, np.float32)]), n)
        p, r = self.pose(q[:, :3]), np.maximum(q[:, 3], 0.25) * self.pose.scale()
        for i in range(len(p) - 1):
            f = p[i + 1] - p[i] if flow is None else self.pose.dir(flow)
            self.prims.append(("cone", p[i], p[i + 1], float(r[i]), float(r[i + 1]), unit(f), False))
        return self


def _smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def _dist(prim, x, y, z):
    if prim[0] == "ball":
        _, c, m, rr = prim[:4]
        dx, dy, dz = x - c[0], y - c[1], z - c[2]
        u = [(m[0, i] * dx + m[1, i] * dy + m[2, i] * dz) for i in range(3)]
        if prim[7] != 2:
            e = prim[7]
            k0 = sum(np.abs(u[i] / rr[i]) ** e for i in range(3)) ** (1.0 / e)
            return (k0 - 1.0) * float(min(rr)) * 0.8
        k0 = np.sqrt(sum((u[i] / rr[i]) ** 2 for i in range(3)))
        k1 = np.sqrt(sum((u[i] / rr[i] ** 2) ** 2 for i in range(3)))
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)
    _, a, b, ra, rb = prim[:5]
    ab = b - a
    t = ((x - a[0]) * ab[0] + (y - a[1]) * ab[1] + (z - a[2]) * ab[2]) / max(float(ab @ ab), 1e-6)
    t = np.clip(t, 0, 1)
    d = np.sqrt((x - a[0] - ab[0] * t) ** 2 + (y - a[1] - ab[1] * t) ** 2 + (z - a[2] - ab[2] * t) ** 2)
    return d - (ra + (rb - ra) * t)


class Sculpture:
    def __init__(self, seed, scale=3):
        self.parts = []
        self.scale = scale
        self.rng = np.random.default_rng(seed)
        self.extra = []
        self.back = []
        self.glints = []
        self.meshes = []

    def glint(self, p, r=2.0, light=1.0):
        """Destello redondo en el lienzo (un ojo, una gema)."""
        self.glints.append((float(p[0]), float(p[1]), r, light))

    def facets(self, tris, light=1.0, fur=0.5, length=10.0):
        """Triángulos planos (cristal tallado): cada cara con su luz."""
        self.meshes.append((np.asarray(tris, np.float32), light))
        self.parts.append(Part(Pose(), fur=fur, length=length, light=light, jitter=0.02))
        self.parts[-1].mesh = self.meshes[-1][0]

    def _trace_mesh(self, tris):
        s = self.scale
        z = np.full((H * s, W * s), -1e4, np.float32)
        nor = np.zeros((H * s, W * s, 3), np.float32)
        flo = np.zeros_like(nor)
        for tri in tris:
            a, b, c = tri
            n = unit(np.cross(b - a, c - a))
            n = -n if n[2] < 0 else n
            lo, hi = tri.min(0), tri.max(0)
            y0, y1 = int(max(0, lo[1] * s)), int(min(H * s, hi[1] * s + 2))
            x0, x1 = int(max(0, lo[0] * s)), int(min(W * s, hi[0] * s + 2))
            ys, xs = np.mgrid[y0:y1, x0:x1].astype(np.float32)
            x, y = (xs + 0.5) / s, (ys + 0.5) / s
            det = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
            if abs(det) < 1e-5:
                continue
            u = ((b[1] - c[1]) * (x - c[0]) + (c[0] - b[0]) * (y - c[1])) / det
            v = ((c[1] - a[1]) * (x - c[0]) + (a[0] - c[0]) * (y - c[1])) / det
            q = u * a[2] + v * b[2] + (1 - u - v) * c[2]
            sl = (slice(y0, y1), slice(x0, x1))
            m = (u >= -1e-3) & (v >= -1e-3) & (u + v <= 1.001) & (q > z[sl])
            z[sl] = np.where(m, q, z[sl])
            nor[sl][m] = n
            f = np.array([0.35, 1.0, 0.0]) - n * float(n @ np.array([0.35, 1.0, 0.0]))
            flo[sl][m] = f
        return z, nor, flo

    def part(self, pose, **kw):
        p = Part(pose, **kw)
        self.parts.append(p)
        return p

    def line_back(self, pts, width=0.6, light=0.6):
        """Como `line`, pero tapada por la figura (jarcias, olas)."""
        self.back.append((np.asarray(pts, np.float32)[:, :2], width, light))

    def line(self, pts, w=1.0, light=1.0):
        """Trazo suelto, ya en el lienzo (x, y)."""
        self.extra.append((np.asarray(pts, np.float32)[:, :2], w, light))

    def _bounds(self, prim, margin):
        if prim[0] == "ball":
            lo, hi = prim[1] - prim[4], prim[1] + prim[4]
        else:
            r = max(prim[3], prim[4])
            lo, hi = np.minimum(prim[1], prim[2]) - r, np.maximum(prim[1], prim[2]) + r
        s = self.scale
        x0, y0 = [int(max(0, np.floor((lo[i] - margin) * s))) for i in (0, 1)]
        x1 = int(min(W * s, np.ceil((hi[0] + margin) * s)))
        y1 = int(min(H * s, np.ceil((hi[1] + margin) * s)))
        return slice(y0, max(y0, y1)), slice(x0, max(x0, x1)), lo[2], hi[2]

    def _trace(self, part):
        """Profundidad, normal y dirección del pelo de una pieza vista de frente."""
        s = self.scale
        k = part.blend
        z = np.full((H * s, W * s), -1e4, np.float32)
        items = [(q, *self._bounds(q, k * 0.6)) for q in part.prims]
        items = [i for i in items if i[1].stop > i[1].start and i[2].stop > i[2].start]
        if not items:
            return z, None, None
        by = slice(min(i[1].start for i in items), max(i[1].stop for i in items))
        bx = slice(min(i[2].start for i in items), max(i[2].stop for i in items))
        ys, xs = np.mgrid[by, bx].astype(np.float32)
        x, y = (xs + 0.5) / s, (ys + 0.5) / s
        items = [(q, (slice(a.start - by.start, a.stop - by.start), slice(b.start - bx.start, b.stop - bx.start)))
                 for q, a, b, _, _ in items]
        near = max(self._bounds(q, 0)[3] for q, _ in items) + 4.0
        far = min(self._bounds(q, 0)[2] for q, _ in items) - 4.0
        zz = np.full(x.shape, near, np.float32)

        def field(px, py, pz):
            d = np.full(x.shape, 60.0, np.float32)
            for q, sl in items:
                e = _dist(q, px[sl], py[sl], pz[sl])
                d[sl] = -_smin(-d[sl], e, k * 0.5) if q[6] else _smin(d[sl], e, k)
            return d

        for _ in range(64):
            zz -= np.clip(field(x, y, zz), -2, 40) * 0.8
        d = field(x, y, zz)
        hit = (np.abs(d) < 0.35) & (zz > far)
        e = 0.35
        n = np.stack([field(x + e, y, zz) - field(x - e, y, zz), field(x, y + e, zz) - field(x, y - e, zz),
                      field(x, y, zz + e) - field(x, y, zz - e)], -1)
        n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-6)
        flow = np.zeros(x.shape + (3,), np.float32)
        for q, sl in items:
            if not q[6]:
                w = np.exp(-np.clip(_dist(q, x[sl], y[sl], zz[sl]), 0, 60) / (k * 0.5 + 0.6))
                if q[5].ndim == 2:
                    c = np.stack([x[sl] - q[5][0, 0], y[sl] - q[5][0, 1], zz[sl] * 0], -1)
                    flow[sl] += c / np.maximum(np.linalg.norm(c, axis=-1, keepdims=True), 1e-3) * w[..., None]
                else:
                    flow[sl] += q[5] * w[..., None]
        full_n = np.zeros((H * s, W * s, 3), np.float32)
        full_f = np.zeros_like(full_n)
        z[by, bx] = np.where(hit, zz, -1e4)
        full_n[by, bx] = np.where(hit[..., None], n, 0)
        # Sobre la superficie: se le quita lo que entra en ella.
        f = flow - n * (flow * n).sum(-1, keepdims=True)
        full_f[by, bx] = np.where(hit[..., None], f, 0)
        return z, full_n, full_f

    def render(self, fade=None, key=(-0.45, -0.6, 0.66), density=1.0):
        """Los canales trazo y cuerpo. `fade(x, y)`: 0..1, para que la figura se deshaga en polvo."""
        s = self.scale
        shape = (H * s, W * s)
        depth = np.full(shape, -1e4, np.float32)
        nor = np.zeros(shape + (3,), np.float32)
        flo = np.zeros(shape + (3,), np.float32)
        ident = np.full(shape, -1, np.int16)
        for i, p in enumerate(self.parts):
            mesh = getattr(p, "mesh", None)
            z, n, f = self._trace(p) if mesh is None else self._trace_mesh(mesh)
            if n is None:
                continue
            m = z > depth
            depth[m], nor[m], flo[m], ident[m] = z[m], n[m], f[m], i
        inside = ident >= 0
        light = np.array([p.light for p in self.parts] + [0.0], np.float32)[ident]
        edge_k = np.array([p.edge for p in self.parts] + [0.0], np.float32)[ident]
        lk = unit(key)
        lam = np.clip((nor * lk).sum(-1), 0, 1)
        rimv = np.clip(1 - nor[..., 2], 0, 1) ** 2.2
        # Sombra de contacto: lo que queda más hondo que sus vecinos se apaga.
        dd = np.where(inside, depth, np.nan)
        base = np.nan_to_num(dd, nan=0.0)
        cnt = ndi.gaussian_filter(inside.astype(np.float32), 5 * s)
        ao = ndi.gaussian_filter(base, 5 * s) / np.maximum(cnt, 1e-3) - base
        ao = np.clip(1 - np.clip(ao, 0, 30) / 22, 0.25, 1) * inside
        shade = (0.08 + 1.05 * lam ** 2.0) * ao
        body = (shade * 0.42 + rimv * 0.4) * light * inside
        # Contornos: el borde y donde una parte pasa por delante de otra.
        dz = np.where(inside, depth, -60.0)
        r = max(1, round(0.45 * s))
        jump = ndi.maximum_filter(dz, 2 * r + 1) - dz
        near = dz - ndi.minimum_filter(dz, 2 * r + 1)
        edge = np.clip((near - 5.0) / 6.0, 0, 1) * inside
        ids = ident.astype(np.float32)
        seam = (ndi.maximum_filter(ids, 3) != ndi.minimum_filter(ids, 3)) & inside & (near > 0.8)
        edge = np.maximum(edge, seam * 0.75) * edge_k
        del jump
        line = ndi.gaussian_filter(edge.astype(np.float32), 0.7) * (0.55 + 0.6 * lam) * 1.15
        line = np.clip(line, 0, 1)
        hatch = self._engrave(ident, nor, flo, shade, rimv, density)
        line = np.maximum(line, hatch)
        self.depth, self.ident = depth, ident
        extra = self._extras(shape)
        if fade is not None:
            yy, xx = np.mgrid[0:shape[0], 0:shape[1]].astype(np.float32) / s
            k = np.clip(fade(xx, yy), 0, 1)
            line *= k
            body *= k
        line = np.maximum(line, extra)
        return line, body

    def _extras(self, shape):
        from PIL import Image, ImageDraw

        s = self.scale
        acc = np.zeros(shape, np.float32)
        for pts, w, light, hidden in [(*e, False) for e in self.extra] + [(*e, True) for e in self.back]:
            im = Image.new("L", (shape[1] * 2, shape[0] * 2), 0)
            q = [(float(x) * s * 2, float(y) * s * 2) for x, y in pts]
            ImageDraw.Draw(im).line(q, fill=255, width=max(1, round(w * 2.5)), joint="curve")
            a = np.asarray(im.resize((shape[1], shape[0]), Image.BOX), np.float32) / 255
            np.maximum(acc, a * light * ((self.ident < 0) if hidden else 1.0), out=acc)
        yy, xx = np.mgrid[0:shape[0], 0:shape[1]].astype(np.float32) / s
        self.sparks = np.zeros(shape, np.float32)
        for x, y, r, light in self.glints:
            d2 = (xx - x) ** 2 + (yy - y) ** 2
            self.sparks = np.maximum(self.sparks, light * np.exp(-d2 / (r * r)))
            acc = np.maximum(acc, light * np.clip(np.exp(-d2 / (r * r)) * 1.3 + np.exp(-d2 / (r * r * 9)) * 0.35, 0, 1))
        return acc

    def _engrave(self, ident, nor, flo, shade, rimv, density):
        """Trazos que siguen el pelo: más juntos y brillantes donde da la luz."""
        s = self.scale
        h, w = ident.shape
        acc = np.zeros((h, w), np.float32)
        lens = np.array([p.length for p in self.parts], np.float32)
        furs = np.array([p.fur for p in self.parts], np.float32)
        jit = np.array([p.jitter for p in self.parts], np.float32)
        ys, xs = np.nonzero(ident >= 0)
        if len(ys) == 0:
            return acc
        n = int(len(ys) / (s * s) * 0.55 * density)
        pick = self.rng.integers(0, len(ys), n)
        y, x = ys[pick].astype(np.float32), xs[pick].astype(np.float32)
        gid = ident[ys[pick], xs[pick]]
        keep = self.rng.random(n) < furs[gid] * np.clip(shade[ys[pick], xs[pick]] * 1.5 + 0.12, 0, 1)
        y, x, gid = y[keep], x[keep], gid[keep]
        m = len(x)
        steps = int(lens.max() * s / 1.0)
        life = (lens[gid] * s * (0.5 + self.rng.random(m) * 0.9)).astype(np.float32)
        bend = (self.rng.random(m) - 0.5) * 2 * jit[gid]
        bright = 0.35 + 0.65 * self.rng.random(m) ** 1.5
        alive = np.ones(m, bool)
        for i in range(steps):
            iy, ix = np.clip(y.astype(int), 0, h - 1), np.clip(x.astype(int), 0, w - 1)
            alive &= (ident[iy, ix] == gid) & (i < life)
            if not alive.any():
                break
            a = np.nonzero(alive)[0]
            t = i / life[a]
            v = np.sin(np.pi * np.clip(t, 0, 1)) ** 0.6 * bright[a]
            v = v * np.clip(shade[iy[a], ix[a]] * 1.15 + rimv[iy[a], ix[a]] * 0.25, 0, 1)
            # Reparte cada punto entre los cuatro píxeles vecinos (trazo fino sin dientes).
            fy, fx = y[a] - 0.5, x[a] - 0.5
            y0, x0 = np.floor(fy).astype(int), np.floor(fx).astype(int)
            wy, wx = fy - y0, fx - x0
            for oy, ox, q in ((0, 0, (1 - wy) * (1 - wx)), (0, 1, (1 - wy) * wx), (1, 0, wy * (1 - wx)), (1, 1, wy * wx)):
                np.maximum.at(acc, (np.clip(y0 + oy, 0, h - 1), np.clip(x0 + ox, 0, w - 1)), v * np.sqrt(q))
            f = flo[iy[a], ix[a]]
            fl = np.maximum(np.hypot(f[:, 0], f[:, 1]), 1e-4)
            ux, uy = f[:, 0] / fl, f[:, 1] / fl
            c, q = np.cos(bend[a] * (0.4 + t)), np.sin(bend[a] * (0.4 + t))
            x[a] += ux * c - uy * q
            y[a] += ux * q + uy * c
        return np.clip(acc * 0.8, 0, 1)


# --- El Ciervo ------------------------------------------------------------------------------


def stag():
    """Busto de tres cuartos, con la cornamenta entera y el cuello deshaciéndose en polvo."""
    sc = Sculpture(31)
    head = Pose((212, 154, 40), rot(yaw=22, pitch=0, roll=-3), 1.16)
    fur_down = (0, 1, 0.1)
    # Cuello con melena y arranque del pecho.
    body = Pose((212, 158, -6))
    neck = sc.part(body, blend=26, fur=1.0, length=24, light=0.85, jitter=0.35)
    neck.tube([(-2, 4, 6), (-10, 40, 0), (-16, 84, 2), (-14, 132, 8), (-10, 170, 0)], [21, 25, 31, 41, 52], flow=fur_down)
    neck.ball((-58, 156, -14), (40, 34, 30), flow=(-0.3, 1, 0))
    neck.ball((36, 156, -14), (40, 34, 30), flow=(0.3, 1, 0))
    for k, (x, y, z) in enumerate([(-24, 70, 26), (-4, 78, 34), (-30, 104, 32), (0, 112, 40), (16, 92, 26), (-16, 134, 48)]):
        neck.ball((x, y, z), (10, 26, 10), rot(roll=(x + 8) * -0.5), flow=(x * 0.012, 1, 0.1))
    # Cráneo, hocico y quijada: el pelo va de la nariz hacia atrás.
    sk = sc.part(head, blend=7, fur=1.15, length=9, jitter=0.2)
    back = (0, -1, -0.55)
    sk.ball((0, -7, -6), (21, 20, 24), flow=back)
    sk.tube([(0, -4, 10), (0, 16, 25), (0, 38, 40), (0, 58, 52)], [15.5, 13, 10, 10], flow=back)
    sk.tube([(0, 4, 24), (0, 24, 38), (0, 48, 54)], [6, 5.5, 5], flow=back)
    for m in (-1, 1):
        sk.ball((m * 13, 15, 4), (8, 18, 15), rot(roll=m * 10), flow=(m * 0.6, -1, -0.7))
        sk.tube([(m * 9, -9, 17), (m * 17, -6, 14), (m * 21, 0, 6)], [2.6, 3.0, 2.0], flow=(m, -0.5, -0.4))
        sk.tube([(m * 16, 15, 16), (m * 12, 26, 24), (m * 8, 40, 36)], [4.2, 4, 3], flow=back)
        sk.ball((m * 9, -20, -4), (6, 8, 6), flow=(m * 0.2, -1, 0))
        sk.ball((m * 7, 58, 55), (5, 6, 6), flow=back)
        sk.ball((m * 19, 5, 18), (5.5, 4.6, 4), rot(roll=m * 20), cut=True)
    # Trufa y boca.
    nose = sc.part(head, blend=3, fur=0.15, length=4, light=1.25)
    nose.ball((0, 61, 64), (9, 6, 6))
    nose.ball((0, 66, 61), (5, 5, 5))
    for m in (-1, 1):
        nose.ball((m * 5.6, 62, 69), (2.8, 2.6, 3.4), rot(roll=m * 25), cut=True)
    lip = sc.part(head, blend=5, fur=0.7, length=6, light=0.8)
    lip.tube([(0, 40, 20), (0, 58, 38), (0, 70, 50)], [9, 9, 7], flow=back)
    # Ojos con sus párpados.
    for m in (-1, 1):
        eye = sc.part(head, blend=1, fur=0.0, light=2.2, edge=1.3)
        eye.ball((m * 16.8, 5, 17.5), (7.4, 5.4, 6.2), rot(roll=m * 14, yaw=m * 35))
        if m < 0:
            sc.glint(head((m * 18.4, 4.4, 23)), 1.8)
        lid = sc.part(head, blend=2, fur=0.4, length=5, light=1.2)
        lid.tube([(m * 9.5, 8, 22), (m * 13, 1.5, 24), (m * 18, -0.8, 22), (m * 24.5, 3.5, 13)], [0.7, 1.3, 1.4, 0.8])
        lid.tube([(m * 9.5, 8, 22), (m * 14, 11, 23), (m * 19, 10.4, 20.5), (m * 24.5, 3.5, 13)], [0.5, 0.7, 0.7, 0.5])
    # Orejas: hoja con su hueco.
    for m in (-1, 1):
        ear = sc.part(head, blend=6, fur=1.2, length=12, light=0.95)
        r = rot(roll=m * 72, yaw=m * -12)
        ear.ball((m * 42, -12, -10), (9.5, 25, 7), r, flow=(m, -0.25, 0))
        ear.ball((m * 60, -17, -9), (4.5, 13, 4), r, flow=(m, -0.25, 0))
        ear.ball((m * 45, -12, -2), (5.2, 19, 6.5), r, cut=True)
    # Cornamenta.
    beam_pts = [(10, -22, -6), (20, -40, -14), (46, -62, -26), (80, -82, -28), (108, -108, -18), (120, -136, -2)]
    beam_r = [6.4, 5.8, 5.4, 5.0, 4.4, 3.4]
    tines = [
        ([(14, -30, -8), (22, -44, 14), (24, -66, 26), (17, -86, 28)], [4.4, 3.8, 2.8, 0.5]),
        ([(24, -45, -14), (42, -56, 6), (52, -76, 16), (50, -96, 18)], [3.8, 3.4, 2.5, 0.5]),
        ([(62, -72, -28), (68, -92, -14), (72, -116, -6), (66, -140, -4)], [4.2, 3.8, 2.8, 0.5]),
        ([(92, -92, -24), (98, -112, -14), (96, -134, -8), (88, -154, -6)], [4.0, 3.4, 2.6, 0.5]),
        ([(118, -130, -4), (116, -142, 2), (108, -154, 8)], [3.2, 2.4, 0.5]),
        ([(110, -110, -16), (128, -118, -14), (142, -132, -12), (150, -150, -8)], [3.8, 3.2, 2.3, 0.5]),
        ([(119, -134, -2), (127, -146, 2), (130, -158, 6)], [3.2, 2.2, 0.5]),
    ]
    ant = Pose((212, 148, 40), rot(yaw=12, pitch=0, roll=-2), 0.88)
    for m in (-1, 1):
        a = sc.part(ant, blend=5, fur=1.3, length=16, light=1.15, jitter=0.08, edge=1.1)
        a.tube([(p[0] * m, p[1], p[2]) for p in beam_pts], beam_r)
        for pts, r in tines:
            a.tube([(p[0] * m, p[1], p[2]) for p in pts], r)
        a.ball((m * 10.5, -23, -6), (8.4, 3.6, 8), rot(roll=m * 20))
    sc.beam = [ant(np.array(p, np.float32)) for p in spline(beam_pts, 8)]
    rng = np.random.default_rng(5)
    noise = ndi.zoom(rng.random((12, 16)), (H * 3 / 12, W * 3 / 16), order=3)

    def fade(x, y):
        n = noise[:x.shape[0], :x.shape[1]] - 0.5
        side = np.abs(x - 200) / 100
        return np.clip((296 + n * 26 - y - side**2 * 34) / 70, 0, 1)

    return sc, fade


# --- Plumas y alas --------------------------------------------------------------------------


def feather(sc, pose, base, angle, length, width, z=0.0, curl=0.0, light=1.0, tilt=14.0):
    """Una pluma plana con su cañón, de `base` hacia `angle` (grados; 0 = derecha, 90 = abajo)."""
    a = np.radians(angle)
    d, q = vec(np.cos(a), np.sin(a), 0), vec(-np.sin(a), np.cos(a), 0)
    ts = np.linspace(0, 1, 7)
    mid = [vec(base[0], base[1], z) + d * length * t + q * curl * length * t * t for t in ts]
    p = sc.part(pose, blend=2.0, fur=0.9, length=9, light=light, jitter=0.12)
    prof = [0.45, 0.8, 1.0, 1.0, 0.82, 0.42]
    for i in range(6):
        v = mid[i + 1] - mid[i]
        ang = np.degrees(np.arctan2(v[1], v[0]))
        r = rot(roll=ang) @ rot(pitch=tilt)
        c = (mid[i] + mid[i + 1]) / 2
        p.ball(c, (length / 6 * 0.98, width * 0.5 * prof[i], 1.3), r, flow=unit(v) + q * 0.25)
    p.tube([m + vec(0, 0, 1.2) for m in mid[:-1]], [0.8, 0.75, 0.7, 0.6, 0.5, 0.4], n=2)
    return p


def wing(sc, pose, m, bones, prim, sec, light=1.0):
    """Ala abierta. `m` = 1 derecha, -1 izquierda. `bones`: hombro, codo, muñeca y punta.
    `prim` y `sec`: (cuántas, ángulo inicial, ángulo final, largo inicial, largo final, ancho)."""
    def mx(p):
        return (p[0] * m, p[1])

    def ang(a):
        return a if m > 0 else 180 - a

    sh, el, wr, tip = [np.array(b, np.float32) for b in bones]
    n, a0, a1, l0, l1, w = sec
    for i in range(n):
        t = i / max(n - 1, 1)
        b = sh + (el - sh) * min(1, t * 2) if t < 0.5 else el + (wr - el) * (t * 2 - 1)
        feather(sc, pose, mx(b), ang(a0 + (a1 - a0) * t), l0 + (l1 - l0) * t, w, z=i * 0.7, curl=0.10 * m, light=0.85 * light, tilt=-16 * m)
    n, a0, a1, l0, l1, w = prim
    for i in range(n):
        t = i / max(n - 1, 1)
        b = wr + (tip - wr) * t
        feather(sc, pose, mx(b), ang(a0 + (a1 - a0) * t), l0 + (l1 - l0) * np.sin(t * np.pi * 0.62) / np.sin(np.pi * 0.62), w, z=8 + i * 0.8, curl=0.10 * m, light=light, tilt=-16 * m)
    # Coberteras: dos filas cortas por encima.
    path = spline([sh, el, wr, tip], 8)
    for row, (k, ln, wd) in enumerate(((13, 0.42, 0.85), (13, 0.24, 0.75))):
        for i in range(k):
            t = i / (k - 1)
            b = path[int(t * (len(path) - 1))]
            a = sec[1] + (sec[2] - sec[1]) * min(1, t * 1.6) if t < 0.62 else sec[2] + (prim[2] - sec[2]) * ((t - 0.62) / 0.38)
            feather(sc, pose, mx(b), ang(a), prim[4] * ln, w * wd, z=18 + row * 8 + i * 0.4, curl=0.08 * m, light=(0.95 + 0.1 * row) * light, tilt=-18 * m)
    arm = sc.part(pose, blend=5, fur=1.2, length=7, light=1.05 * light)
    arm.tube([mx(q) + (30,) for q in path[::4]], np.linspace(6.5, 2.5, len(path[::4])), flow=(m, 0.6, 0))


def dust_fade(seed, bottom, soft=50, wob=26):
    rng = np.random.default_rng(seed)
    noise = ndi.zoom(rng.random((12, 16)), (H * 3 / 12, W * 3 / 16), order=3)

    def fade(x, y):
        return np.clip((bottom + (noise[:x.shape[0], :x.shape[1]] - 0.5) * wob - y) / soft, 0, 1)

    return fade


# --- El Búho --------------------------------------------------------------------------------


def owl():
    sc = Sculpture(91)
    g = Pose((220, 152, 0), s=0.86)
    b = Pose((0, 0, 0), parent=g)
    for i, a in enumerate((118, 62, 106, 74, 98, 82, 90)):
        feather(sc, b, ((a - 90) * -0.35, 66), a, 74, 17, z=-20 + i, light=0.8)
    for m in (-1, 1):
        wing(sc, b, m, [(22, -18), (74, -46), (128, -84), (150, -104)], (9, 82, -42, 96, 92, 20), (9, 104, 84, 70, 100, 21))
    body = sc.part(b, blend=16, fur=1.0, length=9, light=0.9)
    body.ball((0, 22, 22), (38, 58, 30))
    body.ball((0, -14, 24), (36, 30, 28))
    # Plumón del pecho en escamas.
    for row in range(8):
        y = -4 + row * 11.5
        half = 33 * np.sqrt(max(0.0, 1 - ((y - 16) / 66) ** 2))
        k = 6 - row % 2 - (row > 5)
        for i in range(k):
            x = (i - (k - 1) / 2) * half * 2 / k
            z = 52 * np.sqrt(max(0.0, 1 - (x / 46) ** 2 - ((y - 16) / 90) ** 2)) + 4 - row * 0.3
            c = sc.part(b, blend=2, fur=1.0, length=8, light=1.0)
            c.ball((x, y, z), (7.2, 10.5, 2.2), rot(yaw=x * 1.1, pitch=-24, roll=-x * 0.5), flow=(x * 0.01, 1, 0))
    for m in (-1, 1):
        leg = sc.part(b, blend=5, fur=1.0, length=6)
        leg.tube([(m * 17, 66, 30), (m * 18, 84, 34)], [9, 6])
        for dx in (-7, 0, 7):
            t = sc.part(b, blend=2, fur=0.4, length=4, light=1.15)
            t.tube([(m * 18 + dx * 0.4, 86, 38), (m * 18 + dx, 96, 42), (m * 18 + dx * 1.1, 105, 36)], [3, 2.6, 0.4])
    # Cabeza: discos faciales, ceño, pico y penachos.
    h = Pose((0, -66, 40), rot(pitch=4), 1.0, parent=g)
    hd = sc.part(h, blend=12, fur=1.1, length=8, light=0.95)
    hd.ball((0, 2, 0), (45, 37, 30), flow=("radial", (0, 10, 30)))
    for m in (-1, 1):
        tuft = sc.part(h, blend=5, fur=1.3, length=12, light=1.1)
        tuft.tube([(m * 10, -24, 24), (m * 26, -34, 18), (m * 42, -50, 8), (m * 52, -70, 0)], [6, 8, 6, 0.6])
        disc = sc.part(h, blend=3, fur=1.5, length=9, light=1.05, jitter=0.05)
        disc.ball((m * 19, 3, 22), (21, 23, 9), rot(yaw=m * 14), flow=("radial", (m * 18, 3, 30)))
        disc.ball((m * 18.5, 3, 34), (15, 16, 7.5), cut=True)
        eye = sc.part(h, blend=1, fur=0.5, length=4, light=1.5, edge=1.4)
        eye.ball((m * 18, 3, 23), (10.5, 10.5, 9), flow=("radial", (m * 18, 3, 30)))
        pup = sc.part(h, blend=1, fur=0, light=0.05, edge=1.5)
        pup.ball((m * 17.5, 3.4, 29), (5.2, 5.6, 4.5))
        sc.glint(h((m * 17.5 - 2.2, 0.6, 30)), 1.5)
        brow = sc.part(h, blend=3, fur=1.2, length=9, light=1.2)
        brow.tube([(m * 2, 8, 37), (m * 12, -12, 35), (m * 30, -21, 26), (m * 41, -24, 18)], [2.4, 4, 4, 1])
    beak = sc.part(h, blend=2, fur=0.4, length=6, light=1.3, edge=1.3)
    beak.tube([(0, 6, 34), (0, 16, 41), (0, 27, 36)], [4.4, 5, 0.6])
    return sc, dust_fade(9, 330)


# --- El Fénix -------------------------------------------------------------------------------


def phoenix():
    sc = Sculpture(21)
    b = Pose((220, 142, 0), s=0.9)
    # Cola: plumas largas que caen y se rizan, con su ojo en la punta.
    for i, (x, y, c, w) in enumerate(((-112, 92, 0.42, 21), (112, 92, -0.42, 21), (-74, 124, 0.34, 22), (74, 124, -0.34, 22), (-34, 146, 0.2, 22), (34, 146, -0.2, 22), (0, 156, 0.06, 23))):
        st = np.array((x * 0.06, 52.0))
        d = np.array((x, y)) - st
        ln = float(np.hypot(*d))
        a = np.degrees(np.arctan2(d[1], d[0]))
        feather(sc, b, st, a - np.degrees(c) * 0.75, ln, w, z=-20 + i, curl=c, light=0.95)
        # El "ojo" de la pluma: una gota clara cerca de la punta, girada con ella.
        q = np.radians(a - np.degrees(c) * 0.75)
        u, v = vec(np.cos(q), np.sin(q), 0), vec(-np.sin(q), np.cos(q), 0)
        o = vec(st[0], st[1], -8 + i) + u * ln * 0.72 + v * c * ln * 0.52
        e = sc.part(b, blend=1, fur=0.8, length=5, light=1.5, edge=1.2)
        e.ball(o, (9, 4.6, 3), rot(roll=np.degrees(q + c * 1.2)), flow=("radial", o))
        sc.glint(b(o), 1.3, 0.8)
    for m in (-1, 1):
        wing(sc, b, m, [(14, -10), (58, -14), (104, -48), (126, -78)], (10, 48, -66, 104, 84, 19), (9, 82, 52, 64, 104, 20), light=1.05)
    body = sc.part(b, blend=10, fur=1.1, length=9, light=1.0)
    body.ball((0, 26, 14), (23, 40, 20), flow=(0, 1, 0))
    body.tube([(0, 6, 18), (4, -24, 20), (-6, -50, 22), (-2, -74, 26), (12, -92, 28), (24, -94, 30)], [22, 15, 10.5, 9.5, 10.5, 9], flow=(-0.1, 1, 0))
    for row in range(7):
        y = 2 + row * 9.5
        k = 4 - row % 2
        half = 20 * np.sqrt(max(0.0, 1 - ((y - 22) / 52) ** 2))
        for i in range(k):
            x = (i - (k - 1) / 2) * half * 2 / k
            c = sc.part(b, blend=2, fur=1.0, length=7, light=1.05)
            c.ball((x, y, 35 - abs(x) * 0.35 - row * 0.4), (6.4, 9, 2), rot(yaw=x * 1.8, pitch=-24, roll=-x * 0.8))
    # Cresta de llamas, cabeza de perfil, pico y ojo.
    for i, (a, ln, c) in enumerate(((-178, 38, 0.36), (-164, 46, 0.34), (-150, 50, 0.3), (-136, 50, 0.26), (-122, 46, 0.22), (-108, 38, 0.18))):
        feather(sc, b, (14 - i * 0.5, -98), a, ln, 7, z=24 + i, curl=c, light=1.2)
    beak = sc.part(b, blend=2, fur=0.4, length=6, light=1.35, edge=1.3)
    beak.tube([(28, -96, 32), (42, -93, 32), (52, -83, 30)], [6, 4, 0.5])
    beak.tube([(28, -90, 31), (40, -87, 30)], [4, 1.0])
    sc.glint(b((22, -98, 40)), 1.9)
    return sc, dust_fade(3, 345)


# --- La Serpiente ---------------------------------------------------------------------------

SERPENT_PATH = [
    (52, 262, -6), (96, 278, 0), (150, 276, 6), (206, 262, 8), (262, 250, 8), (312, 246, 6), (352, 226, 0),
    (356, 194, -8), (318, 178, -8), (262, 180, 0), (204, 182, 8), (148, 176, 8), (110, 152, 2), (118, 120, 0),
    (162, 106, 6), (216, 108, 14), (262, 100, 20), (284, 78, 26), (288, 54, 32),
]


def serpent():
    sc = Sculpture(41)
    path = [(220 + (x - 220) * 0.95, 16 + y * 0.94, z) for x, y, z in SERPENT_PATH]
    p = spline(path, 16)
    n = len(p)
    k = np.linspace(0, 1, n)
    w = 2.0 + 14.0 * np.sin(np.clip(k * 1.1 + 0.03, 0, 1) * np.pi) ** 0.6
    w = np.maximum(w, np.interp(k, [0.5, 0.75], [0.0, 11.0]))
    ps = Pose()
    core = sc.part(ps, blend=2, fur=0.3, length=6, light=0.7)
    core.tube(p[::3], w[::3] * 0.94, n=2)
    d = np.gradient(p, axis=0)
    d /= np.linalg.norm(d, axis=1)[:, None]
    # Escamas de verdad, en filas alternas que envuelven el cuerpo.
    seg = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p[:, :2], axis=0), axis=1))])
    groups = [sc.part(ps, blend=0.4, fur=0.5, length=4, light=1.0) for _ in range(2)]
    s0, row = 6.0, 0
    while s0 < seg[-1] - 3:
        i = int(np.searchsorted(seg, s0))
        r = float(w[i])
        side = vec(-d[i][1], d[i][0], 0)
        m = 7
        for j in range(m):
            a = np.radians(-78 + 156 * (j + 0.5 * (row % 2)) / (m - 0.5))
            c = p[i] + (side * np.sin(a) + vec(0, 0, 1) * np.cos(a)) * r * 0.95
            roll = np.degrees(np.arctan2(d[i][1], d[i][0]))
            rr = rot(roll=roll) @ rot(pitch=-np.degrees(a)) @ rot(yaw=-14)
            groups[row % 2].ball(c, (r * 0.36 + 1.4, r * 0.24 + 0.7, 1.5), rr, flow=-d[i])
        s0 += r * 0.36 + 1.6
        row += 1
    # Cresta de rayos por el lomo.
    for i in range(30, n - 12, 9):
        side = vec(-d[i][1], d[i][0], 0)
        side = side if side[1] < 0 else -side
        f = sc.part(ps, blend=1.5, fur=0.8, length=6, light=1.25)
        b0 = p[i] + side * w[i] * 0.85
        ln = 7 + 9 * np.sin(k[i] * np.pi)
        f.tube([b0 + vec(0, 0, 2), b0 + side * ln * 0.6 - d[i] * ln * 0.25, b0 + side * ln - d[i] * ln * 0.8], [2.6, 1.8, 0.3])
    # Cabeza de dragón, de tres cuartos.
    h = Pose((290, 54, 40), rot(yaw=20, roll=4), 1.2)
    hd = sc.part(h, blend=6, fur=0.9, length=7, jitter=0.12)
    bk = (-1, -0.1, 0)
    hd.ball((0, 0, 0), (21, 16, 15), flow=bk)
    hd.tube([(8, -1, 4), (28, 0, 8), (48, 1, 9), (58, 0, 9)], [13, 9.5, 7, 5], flow=bk)
    hd.ball((56, -4, 10), (5, 4.5, 6), flow=bk)
    hd.tube([(2, -11, 11), (14, -11, 14), (26, -5, 14)], [4, 4, 1.6], flow=bk)
    hd.ball((-4, 9, 8), (12, 9, 10), flow=bk)
    jaw = sc.part(h, blend=4, fur=0.8, length=6, light=0.85)
    jaw.tube([(-6, 12, 4), (14, 18, 6), (34, 23, 7), (47, 22, 7)], [8, 6.5, 4.6, 2.6], flow=bk)
    for x, y, ln, s in ((52, 6, 10, 1), (43, 7, 6, 1), (34, 8, 5, 1), (26, 8, 5, 1), (44, 20, 8, -1), (36, 20, 5, -1), (28, 19, 5, -1)):
        t = sc.part(h, blend=1, fur=0, light=1.6, edge=1.3)
        t.tube([(x, y, 13), (x - 1.5, y + ln * s, 12)], [1.6, 0.3])
    for m, (dx, dy) in ((1, (0, 0)), (0, (9, -5))):
        horn = sc.part(h, blend=3, fur=1.2, length=8, light=1.15, jitter=0.05)
        z = 9 if m else -7
        horn.tube([(-4 + dx, -12 + dy, z), (-22 + dx, -24 + dy, z - 2), (-42 + dx, -26 + dy, z - 5), (-62 + dx, -30 + dy, z - 8)], [5, 4.4, 3, 0.5])
        frill = sc.part(h, blend=3, fur=1.0, length=7, light=1.0)
        frill.tube([(-12 + dx, 2 + dy, z), (-30 + dx, 2 + dy, z - 3), (-44 + dx, -6 + dy, z - 5)], [5, 3.6, 0.5])
        frill.tube([(-10 + dx, 9 + dy, z), (-24 + dx, 14 + dy, z - 3), (-34 + dx, 14 + dy, z - 5)], [4.4, 3, 0.5])
    e = sc.part(h, blend=1, fur=0, light=1.8, edge=1.4)
    e.ball((13, -4, 15.5), (5, 3.2, 3), rot(roll=12))
    sc.glint(h((13.5, -4, 18)), 2.0)
    for pts in ([(56, 2, 14), (70, -4, 16), (82, 4, 16), (96, -2, 14)], [(54, 3, 5), (66, 12, 6), (80, 12, 6), (90, 20, 6)]):
        q = sc.part(h, blend=1, fur=0, light=1.2)
        q.tube(pts, [1.4, 1.1, 0.8, 0.3])
    # Rayos.
    for pts in ([(40, 246), (30, 232), (38, 229), (20, 206), (30, 204), (12, 178)],
                [(396, 122), (384, 146), (396, 146), (380, 174), (394, 172), (382, 206)],
                [(58, 114), (50, 134), (60, 134), (46, 162)]):
        sc.line(pts, 1.6, 0.9)
        x, y = pts[2]
        sc.line([(x, y), (x + 14, y + 12), (x + 10, y + 14), (x + 22, y + 28)], 0.9, 0.55)
    return sc, None


# --- El Mago --------------------------------------------------------------------------------


def mage():
    sc = Sculpture(11)
    g = Pose((214, 158, 0), s=1.0)
    # Capa y hombros con pliegues.
    cl = sc.part(g, blend=16, fur=0.8, length=26, light=0.75, jitter=0.1)
    cl.ball((0, 122, -26), (96, 76, 34), flow=(0, 1, 0))
    for x in (-1, 1):
        cl.ball((x * 66, 96, -20), (36, 32, 28), flow=(x * 0.4, 1, 0))
    for i, x in enumerate((-92, -72, -52, -34, 34, 52, 72, 92)):
        f = sc.part(g, blend=6, fur=0.9, length=28, light=0.85, jitter=0.06)
        f.tube([(x * 0.55, 70, 0), (x * 0.9, 96, 10), (x * 1.05, 130, 8), (x * 1.12, 160, 4)], [4, 8, 10, 12])
    collar = sc.part(g, blend=5, fur=0.8, length=14, light=1.0)
    for x in (-1, 1):
        collar.tube([(x * 46, 34, -6), (x * 44, 58, 6), (x * 26, 80, 18), (x * 6, 96, 24)], [4, 9, 9, 5])
    # Cara.
    h = Pose((0, 0, 26), rot(yaw=-10, pitch=0), 1.0, parent=g)
    hair = sc.part(h, blend=2.5, fur=1.3, length=26, light=0.9, jitter=0.18)
    for x in (-1, 1):
        for j in range(5):
            w = j * 5.0
            hair.tube([(x * (22 + j * 2), -26, 4 - j * 3), (x * (31 + w * 0.6), 2, 4 - j * 3), (x * (27 + w * 0.9), 30 + j * 2, 6 - j * 3), (x * (33 + w * 1.3), 58 + j * 4, 2 - j * 3), (x * (28 + w * 1.7), 84 - j * 3, 0 - j * 3)], [5, 6, 5.6, 4.4, 0.6])
    face = sc.part(h, blend=7, fur=0.8, length=7, light=1.0, jitter=0.1)
    face.ball((0, -8, 0), (29, 34, 27), flow=(0, 1, 0))
    for x in (-1, 1):
        face.ball((x * 14, 5, 18), (9, 8, 8), flow=(x, 0.5, 0))
        face.tube([(x * 4, -18, 27), (x * 14, -21, 24), (x * 25, -17, 14)], [3.4, 4, 3], flow=(x, 0, 0))
        face.ball((x * 12.5, -11, 25), (7.5, 5.5, 5), cut=True)
    nose = sc.part(h, blend=4, fur=0.5, length=6, light=1.15)
    nose.tube([(0, -16, 27), (1, -4, 32), (2, 6, 38)], [3.6, 4.6, 5.4])
    for x in (-1, 1):
        nose.ball((x * 5.5, 7, 32), (4, 3.6, 4.5))
    for x in (-1, 1):
        e = sc.part(h, blend=1, fur=0, light=1.8, edge=1.3)
        e.ball((x * 12.5, -10.5, 21.5), (5, 3.2, 4))
        sc.glint(h((x * 12.5, -10.5, 25)), 1.5)
        b = sc.part(h, blend=3, fur=1.5, length=9, light=1.35, jitter=0.4)
        b.tube([(x * 3, -16, 32), (x * 13, -23, 31), (x * 24, -21, 23), (x * 34, -12, 12)], [2.6, 4.4, 4, 0.8])
    # Barba: mechones largos que se cruzan, y el bigote por encima.
    rng = np.random.default_rng(8)
    under = sc.part(h, blend=10, fur=1.2, length=26, light=0.9, jitter=0.14)
    under.tube([(0, 24, 14), (0, 52, 16), (2, 84, 14), (4, 122, 8)], [24, 25, 17, 2])
    for i, x in enumerate((-24, 24, -19, 19, -13, 13, -7, 7, 0)):
        w = rng.uniform(-5, 5)
        lk = sc.part(h, blend=4, fur=1.3, length=26, light=1.05, jitter=0.1)
        end = 74 + (26 - abs(x)) * 2.3 + rng.uniform(-6, 6)
        lk.tube([(x, 16 + abs(x) * -0.4, 20), (x * 1.15, 40, 27 - abs(x) * 0.3), (x * 0.75 + w, 66, 29 - abs(x) * 0.4), (x * 0.3 + w * 0.4, end, 22)], [5, 7.4, 6.4, 0.8])
    for x in (-1, 1):
        mo = sc.part(h, blend=4, fur=1.4, length=16, light=1.25, jitter=0.12)
        mo.tube([(x * 1, 13, 36), (x * 11, 17, 34), (x * 22, 30, 28), (x * 30, 48, 22), (x * 38, 54, 18)], [3.6, 6.4, 5.4, 3.4, 0.5])
    lip = sc.part(h, blend=2, fur=0, light=0.4)
    lip.ball((0, 21, 33), (6, 2.6, 3))
    # Sombrero: ala ancha y copa que se dobla.
    ht = Pose((0, -34, 26), rot(roll=-5), 1.0, parent=g)
    cone = sc.part(ht, blend=6, fur=1.0, length=16, light=1.0, jitter=0.12)
    cone.tube([(0, 0, 0), (2, -26, -2), (0, -52, -4), (8, -78, -2), (28, -96, 2), (52, -98, 4), (68, -86, 6)], [35, 30, 22.5, 16, 11.5, 7, 1], flow=(0.15, -1, 0))
    for y, a, rr in ((-34, -8, 27), (-56, 10, 21), (-76, 24, 16)):
        cone.tube([(-rr, y + a * 0.6, 6), (-rr * 0.3, y + 7, rr * 0.9), (rr * 0.6, y + 2, rr * 0.8), (rr * 1.05, y - a * 0.5, 4)], [1.5, 3.2, 3, 1])
    band = sc.part(ht, blend=3, fur=0.8, length=10, light=1.25, edge=1.2)
    band.tube([(-35, -5, 0), (-24, 0, 25), (0, 3, 36), (24, 0, 25), (35, -5, 0)], [4.6, 5, 5, 5, 4.6], n=5)
    gem = sc.part(ht, blend=1, fur=0.2, light=1.8, edge=1.4)
    gem.ball((3, 2, 42), (6.5, 7.5, 4))
    sc.glint(ht((3, 2, 46)), 2.2)
    brim = sc.part(ht, blend=5, fur=1.0, length=18, light=1.05, jitter=0.06)
    for m in (-1, 1):
        brim.ball((m * 34, 4, 14), (54, 6, 40), rot(roll=-9 * m, pitch=10), flow=(1, 0, 0))
    brim.tube([(np.cos(a) * 86, 6 - np.cos(a) ** 2 * 13 + np.sin(a) * 9, 10 + np.sin(a) * 44) for a in np.linspace(0, np.pi, 13)], [2.4] + [3.4] * 11 + [2.4], n=3)
    # Bastón con su cristal, a la derecha.
    st = Pose((146, -6, 40), rot(roll=3), parent=g)
    rod = sc.part(st, blend=4, fur=1.1, length=22, light=1.0, jitter=0.08)
    rod.tube([(0, 170, 0), (2, 110, 0), (-2, 50, 0), (0, -30, 0)], [4.6, 4.4, 4.8, 5])
    for m, top in ((-1, -92), (1, -84)):
        rod.tube([(0, -26, 0), (m * 17, -40, 2), (m * 25, -62, 4), (m * 15, top + 6, 4), (m * 4, top, 4)], [5, 5, 4.2, 3, 0.6])
    c = np.array(((0, -86), (11, -66), (7, -47), (0, -40), (-8, -48), (-11, -66)), np.float32)
    top = [st((x, y, 6)) for x, y in c]
    mid = [st((-2, -66, 16)), st((1, -54, 15))]
    tr = [(top[i], top[(i + 1) % 6], mid[0] if i in (0, 4, 5) else mid[1]) for i in range(6)] + [(top[1], mid[0], mid[1]), (top[4], mid[0], mid[1])]
    sc.facets(tr, light=1.7, fur=0.3)
    sc.glint(st((-1, -62, 16)), 3.2, 0.9)
    hand = sc.part(st, blend=3, fur=0.5, length=6, light=1.1)
    for j in range(4):
        hand.tube([(-11, 42 + j * 8, 2), (-2, 40 + j * 8, 10), (9, 42 + j * 8, 5)], [4, 4.6, 3.6])
    hand.tube([(-10, 40, 4), (-2, 32, 9), (6, 31, 7)], [4, 3.8, 3])
    slv = sc.part(st, blend=8, fur=1.0, length=22, light=0.9, jitter=0.08)
    slv.tube([(-12, 58, -2), (-30, 78, -10), (-54, 100, -22)], [11, 19, 26], flow=(-0.4, 1, 0))
    slv.tube([(-16, 72, -4), (-20, 104, -6), (-26, 136, -10)], [13, 13, 4], flow=(0, 1, 0))
    return sc, dust_fade(2, 316, 60, 40)


# --- La Tortuga -----------------------------------------------------------------------------


def turtle():
    sc = Sculpture(61)
    g = Pose((202, 200, 0), s=0.98)
    # Montaña tallada en facetas: crestas que bajan en zigzag y la nieve arriba.
    rng = np.random.default_rng(12)
    rock, snow = [], []
    for x, top, w, z in ((-58, -92, 52, -30), (66, -96, 54, -30), (4, -176, 92, -8), (-40, -78, 42, 22), (50, -72, 40, 24)):
        hgt = -14 - top
        n, rings = 15, 7
        ang = np.linspace(-1.5, 1.5, n)
        grid = []
        for j in range(rings + 1):
            v = j / rings
            row = []
            for i, a in enumerate(ang):
                ridge = (1.0 if (i + j // 2) % 2 else 0.80) + rng.uniform(-0.16, 0.14)
                rad = w * v ** 1.12 * ridge
                row.append(g((x + np.sin(a) * rad + rng.uniform(-2, 2) * min(1, v * 3), top + hgt * v + rng.uniform(-6, 6) * (0 < j < rings), z + np.cos(a) * rad * 0.8)))
            grid.append(row)
        for j in range(rings):
            for i in range(n - 1):
                line_y = 0.36 + (0.12 if i % 2 else -0.08)
                out = snow if (j + 0.5) / rings < line_y else rock
                p0, p1, q0, q1 = grid[j][i], grid[j][i + 1], grid[j + 1][i], grid[j + 1][i + 1]
                out.extend([(p0, q0, q1), (p0, q1, p1)] if i % 2 else [(p0, q0, p1), (p1, q0, q1)])
    sc.facets(rock, light=0.85, fur=1.2, length=11)
    sc.facets(snow, light=2.6, fur=0.35, length=8)
    for x in list(range(-92, -30, 9)) + list(range(48, 100, 9)):
        s = rng.uniform(0.8, 1.25)
        y = -30 + abs(x) * 0.10
        tr = sc.part(g, blend=1, fur=1.0, length=5, light=1.05)
        for j in range(3):
            tr.tube([(x, y - 18 * s + j * 5 * s, 30), (x, y - 6 * s + j * 6 * s, 30)], [0.5, 3.6 * s + j * 1.0], n=1)
    # Caparazón: cúpula con placas.
    dome = sc.part(g, blend=6, fur=0.5, length=8, light=0.75)
    dome.ball((0, 8, 0), (128, 46, 60), flow=(0, 1, 0))
    rows = [(-22, 6, 0.0, 17), (0, 7, 0.5, 19), (24, 8, 0.0, 17)]
    for j, (y, n, off, hh) in enumerate(rows):
        half = 128 * np.sqrt(1 - ((y - 8) / 50) ** 2)
        for i in range(n):
            a = -1.32 + 2.64 * (i + 0.5) / n
            x = np.sin(a) * half * 0.98
            q = 1 - (x / 128) ** 2 - ((y - 8) / 46) ** 2
            z = 60 * np.sqrt(max(q, 0.02))
            sq = sc.part(g, blend=2, fur=0.9, length=7, light=1.0, jitter=0.1, edge=1.2)
            wx = 128 * 1.18 / n * max(0.35, np.cos(a) ** 0.8) + 2
            rr = rot(yaw=np.degrees(a) * 0.75, pitch=(8 - y) * 0.9)
            sq.ball((x, y, z), (wx, hh * 0.72, 5), rr, power=3.2, flow=("radial", (x, y, z)))
            sq.ball((x, y, z + 3), (wx * 0.5, hh * 0.36, 5), rr, power=3, flow=("radial", (x, y, z)))
    rim = sc.part(g, blend=3, fur=0.9, length=9, light=1.1, edge=1.2)
    pts = [(np.sin(a) * 134, 36 + np.cos(a) * 8 - abs(np.sin(a)) ** 3 * 16, 8 + np.cos(a) * 56) for a in np.linspace(-1.57, 1.57, 14)]
    rim.tube(pts, [4] + [6] * 12 + [4], n=4)
    # Piel: cuello, cabeza, aletas y cola.
    def scales(part_pts, rad, count, seed):
        q = spline(np.column_stack([np.array(part_pts, np.float32), np.array(rad, np.float32)]), 10)
        rg = np.random.default_rng(seed)
        s = sc.part(g, blend=0.6, fur=0.3, length=4, light=1.0)
        for _ in range(count):
            i = rg.integers(1, len(q) - 1)
            a = rg.uniform(-1.3, 1.3)
            d = unit(q[i + 1][:3] - q[i - 1][:3])
            side = vec(-d[1], d[0], 0)
            c = q[i][:3] + (side * np.sin(a) + vec(0, 0, 1) * np.cos(a)) * q[i][3] * 0.97
            e = rg.uniform(1.8, 3.4)
            s.ball(c, (e, e * 0.8, 1.2), rot(roll=np.degrees(np.arctan2(d[1], d[0])), yaw=0))

    neck_p, neck_r = [(96, 30, 14), (126, 20, 22), (146, -4, 26), (162, -22, 28)], [24, 20, 17, 16]
    nk = sc.part(g, blend=8, fur=0.7, length=8, light=0.85)
    nk.tube(neck_p, neck_r)
    scales(neck_p, neck_r, 90, 1)
    hd = sc.part(g, blend=7, fur=0.7, length=7, light=1.05, jitter=0.12)
    hd.ball((170, -32, 30), (23, 18, 18), flow=(-1, 0.1, 0))
    hd.tube([(178, -33, 32), (193, -29, 32), (203, -22, 31), (205, -13, 31)], [14, 10, 6, 1.2], flow=(-1, 0.1, 0))
    hd.tube([(160, -44, 40), (174, -45, 44), (187, -38, 42)], [2, 3.6, 2], flow=(-1, 0.1, 0))
    jw = sc.part(g, blend=5, fur=0.6, length=6, light=0.85)
    jw.tube([(162, -17, 32), (180, -12, 34), (195, -9, 32)], [9, 6, 2.6], flow=(-1, 0.1, 0))
    mouth = sc.part(g, blend=1, fur=0, light=0.05)
    mouth.tube([(178, -20, 45), (190, -17, 42), (201, -14, 37)], [1.0, 1.3, 0.8])
    e = sc.part(g, blend=1, fur=0, light=1.8, edge=1.4)
    e.ball((177, -35, 45.5), (5, 4.2, 4))
    sc.glint(g((177, -35.6, 49)), 1.9)

    def flipper(pts, rad, tilt, light=1.0, seed=2):
        q = spline(np.column_stack([np.array(pts, np.float32), np.array(rad, np.float32)]), 6)
        f = sc.part(g, blend=6, fur=1.0, length=12, light=light, jitter=0.08, edge=1.2)
        for i in range(0, len(q) - 1, 2):
            d = unit(q[min(i + 2, len(q) - 1)][:3] - q[i][:3])
            f.ball(q[i][:3], (11, q[i][3] * 1.1, 5), rot(roll=np.degrees(np.arctan2(d[1], d[0]))) @ rot(pitch=tilt), flow=d)

    flipper([(84, 44, 40), (112, 62, 50), (144, 78, 48), (176, 82, 40)], [13, 18, 15, 5], -28, 1.1)
    flipper([(-84, 44, 34), (-112, 60, 42), (-140, 72, 40), (-166, 72, 34)], [12, 16, 13, 4], 28, 1.0)
    flipper([(96, 44, -20), (130, 50, -22), (164, 50, -24), (190, 40, -26)], [12, 14, 10, 3], -20, 0.55, 5)
    flipper([(-70, 50, -20), (-84, 70, -22), (-104, 90, -24)], [11, 13, 4], 20, 0.55, 6)
    tail = sc.part(g, blend=4, fur=1, length=9, light=0.9)
    tail.tube([(-126, 30, 6), (-146, 28, 6), (-166, 20, 4)], [9, 6, 0.6])
    # Cascada que nace en la nieve y cae por el caparazón.
    for dx in (-3, 0, 3.4):
        q = spline([(214 + dx, 92), (218 + dx * 1.2, 118), (212 + dx * 1.4, 148), (216 + dx * 2, 174), (213 + dx * 2.8, 196)], 10)
        sc.line(q, 0.9, 0.95)
    return sc, dust_fade(7, 334)


# --- El Navío -------------------------------------------------------------------------------


def ship():
    sc = Sculpture(51)
    g = Pose((212, 150, 0), rot(yaw=0), 1.0)
    masts = [(-82, -86, 66), (4, -132, 70), (86, -74, 62)]
    for x, top, bot in masts:
        m = sc.part(g, blend=1, fur=1, length=14, light=0.95)
        m.tube([(x, bot, 0), (x + 2, (top + bot) / 2, 0), (x + 3, top, 0)], [3.6, 3, 1.6])

    def sail(x, y, w, h, b, z=8, light=1.0):
        """Vela hinchada: paños verticales que se comban, cosidos entre sí."""
        n = max(4, round(w / 13))
        s = sc.part(g, blend=1.6, fur=0.95, length=16, light=light, jitter=0.04, edge=1.2)
        for i in range(n):
            u = (i + 0.5) / n * 2 - 1
            pts, rr = [], []
            for v in np.linspace(0, 1, 6):
                wide = w * 0.5 * (0.86 + 0.18 * v + 0.05 * np.sin(v * np.pi))
                belly = np.sin(v ** 0.8 * np.pi) * b
                pts.append((x + u * wide + belly * 0.75, y + v * h + np.sin(v * np.pi / 2) * (1 - u * u) * 5, z + belly * (1.25 - 0.6 * u * u)))
                rr.append(wide / n * 1.12)
            s.tube(pts, rr, n=3)
        yard = sc.part(g, blend=1, fur=0.6, length=10, light=1.15)
        yard.tube([(x - w * 0.5, y - 1, z + 3), (x, y - 3, z + 5), (x + w * 0.5, y - 1, z + 3)], [1.2, 2.4, 1.2])

    sail(-82, -66, 50, 36, 12); sail(-82, -22, 66, 50, 16)
    sail(86, -56, 48, 34, 12); sail(86, -14, 62, 46, 16)
    sail(4, -108, 48, 34, 12, 12); sail(4, -66, 68, 42, 15, 12); sail(4, -16, 84, 50, 19, 12)
    # Foque y vela de popa.
    for pts, rr in (([(150, 22, 6), (126, -10, 10), (112, -56, 6)], [15, 12, 0.6]), ([(166, 30, 4), (146, 4, 8), (124, -34, 4)], [11, 9, 0.6])):
        j = sc.part(g, blend=3, fur=1, length=15, light=0.95, jitter=0.04)
        j.tube(pts, rr)
    # Gallardetes.
    for (x, top, _), ln in zip(masts, (34, 54, 32)):
        fl = sc.part(g, blend=2, fur=1, length=12, light=1.2)
        for k in range(2):
            fl.tube([(x + 3, top + 3 + k * 5, 4), (x + ln * 0.35, top - 3 + k * 5, 7), (x + ln * 0.7, top + 5 + k * 4, 4), (x + ln * 1.1, top - 1 + k * 3, 6)], [3, 3, 2.4, 0.4])
    # Casco: tracas de madera que siguen el arrufo.
    def sheer(u):
        return 50 + 13 * (1 - np.cos(np.pi * (abs(u) ** 1.7))) * -0.5 - (6 if u < 0 else 9) * abs(u) ** 2.2

    planks = 8
    for k in range(planks):
        v = k / (planks - 1)
        half = 1 - 0.34 * v ** 1.6
        pl = sc.part(g, blend=1, fur=1.0, length=26, light=1.0 - 0.3 * v, jitter=0.03, edge=0.9)
        pts, rr = [], []
        for u in np.linspace(-1, 1, 13):
            x = u * 142 * half + 6
            pts.append((x, sheer(u) + 4 + v * 58 * (1 - 0.35 * abs(u) ** 3), 34 * np.sqrt(max(0.02, 1 - abs(u) ** 2.6)) * np.cos(v * 1.15) + 4))
            rr.append(5.4)
        pl.tube(pts, rr, n=3)
    rail = sc.part(g, blend=2, fur=0.5, length=12, light=1.35, edge=1.3)
    rail.tube([(u * 146 + 6, sheer(u) - 3, 36 * np.sqrt(max(0.02, 1 - abs(u) ** 2.6)) + 6) for u in np.linspace(-1, 1, 13)], [2.6] * 13, n=3)
    # Castillo de popa con ventanas.
    st = sc.part(g, blend=2, fur=0.9, length=14, light=0.95, jitter=0.03)
    st.ball((-112, 34, 6), (28, 17, 20), rot(roll=-6), power=5, flow=(1, 0, 0))
    st.ball((-122, 16, 4), (20, 8, 16), rot(roll=-6), power=5, flow=(1, 0, 0))
    for i in range(4):
        w = sc.part(g, blend=1, fur=0, light=1.7, edge=1.3)
        w.ball((-130 + i * 12, 33 + i * 1.2, 27), (3.4, 5, 2), power=3.5)
    for i in range(7):
        x = -62 + i * 25
        pt = sc.part(g, blend=1, fur=0.1, light=1.4, edge=1.4)
        pt.ball((x, 74 - abs(x) * 0.02, 38 - abs(x) * 0.08), (4.8, 4.8, 3))
        ho = sc.part(g, blend=1, fur=0, light=0.05, edge=1.2)
        ho.ball((x, 74 - abs(x) * 0.02, 41 - abs(x) * 0.08), (3, 3, 2))
    # Bauprés y mascarón.
    bow = sc.part(g, blend=3, fur=0.9, length=14, light=1.1)
    bow.tube([(118, 40, 8), (156, 18, 8), (192, -4, 8)], [4, 3, 1.2])
    fig = sc.part(g, blend=4, fur=1.0, length=9, light=1.25)
    fig.tube([(138, 52, 8), (156, 42, 12), (166, 28, 12), (178, 26, 12), (190, 32, 12)], [7, 6, 5, 4.6, 0.5])
    fig.tube([(154, 44, 16), (142, 34, 18), (128, 30, 16)], [4.6, 3.6, 0.5])
    # Jarcia.
    P = lambda x, y: g((x, y, 0))[:2]
    for a, b in (((-79, -84), (-138, 20)), ((-79, -84), (-40, 40)), ((7, -130), (-79, -80)), ((7, -130), (89, -72)), ((89, -72), (190, -4)), ((7, -130), (48, 40)), ((89, -72), (124, 34))):
        sc.line_back([P(*a), P(*b)], 0.8, 0.7)
    # Olas de viento bajo la quilla.
    for j, (y, li) in enumerate(((256, 0.95), (266, 0.8), (276, 0.6), (286, 0.42))):
        for k in range(3):
            x = np.arange(20 + j * 14, 424 - j * 12, 4.0)
            yy = y + k * 2.4 + 5.5 * np.sin(x / 21.0 + j * 1.7) + 2 * np.sin(x / 8.5 + j)
            sc.line_back(np.column_stack([x, yy]), 0.9 if k == 0 else 0.5, li * (1 - 0.3 * k))
    return sc, None


# --- El Ojo ---------------------------------------------------------------------------------


def eye():
    sc = Sculpture(71)
    g = Pose((220, 150, 0))
    n = 28
    for i in range(n):
        a = 2 * np.pi * i / n
        big = i % 2 == 0
        c, s = np.cos(a), np.sin(a)
        r0, r1 = (120, 147 if big else 134)
        ry = sc.part(g, blend=1.5, fur=0.8, length=12, light=1.1 if big else 0.8, edge=1.2)
        p0, p1 = vec(c * r0 * 1.40, s * r0 * 0.95, -20), vec(c * r1 * 1.42, s * r1 * 0.97, -20)
        ry.tube([p0, (p0 * 0.6 + p1 * 0.4) + vec(-s, c, 0) * 2, p1], [2, 4.6 if big else 2.8, 0.4])
    for r, w, li in ((1.04, 2.0, 1.0),):
        ring = sc.part(g, blend=1, fur=0.6, length=12, light=li)
        ring.tube([(np.cos(a) * 163 * r, np.sin(a) * 110 * r, -14) for a in np.linspace(0, 2 * np.pi, 49)], [w] * 49, n=2)

    def lid(u, k):
        """Borde del párpado: `u` de -1 a 1; `k` = -1 arriba, 1 abajo."""
        return k * (78 if k < 0 else 66) * (1 - abs(u) ** 2.1) ** 0.86

    ball = sc.part(g, blend=2, fur=0.35, length=9, light=0.6)
    ball.ball((0, 0, -58), (140, 110, 80), flow=("radial", (0, 0, 0)))
    iris = sc.part(g, blend=2, fur=2.2, length=20, light=1.15, jitter=0.05, edge=1.4)
    iris.ball((0, -4, 14), (62, 62, 14), flow=("radial", (0, -4, 0)))
    iris.ball((0, -4, 32), (40, 40, 9), cut=True)
    rg = np.random.default_rng(4)
    fib = [sc.part(g, blend=1, fur=0.6, length=9, light=1.25) for _ in range(2)]
    for i in range(54):
        a = 2 * np.pi * i / 54 + rg.uniform(-0.04, 0.04)
        r0, r1 = 26, rg.uniform(40, 57)
        fib[i % 2].tube([(np.cos(a) * r0, -4 + np.sin(a) * r0, 25), (np.cos(a + 0.05) * (r0 + r1) / 2, -4 + np.sin(a + 0.05) * (r0 + r1) / 2, 28), (np.cos(a) * r1, -4 + np.sin(a) * r1, 25)], [0.7, 1.5, 0.5], n=2)
    lim = sc.part(g, blend=1, fur=0.8, length=8, light=1.2)
    lim.tube([(np.cos(a) * 61, -4 + np.sin(a) * 61, 17) for a in np.linspace(0, 2 * np.pi, 41)], [2.4] * 41, n=2)
    pup = sc.part(g, blend=1, fur=0, light=0.04, edge=1.6)
    pup.ball((0, -4, 27), (22, 24, 7))
    sc.glint(g((-13, -18, 0)), 4.5, 1.0)
    sc.glint(g((12, 9, 0)), 2.2, 0.8)
    # Párpados en pliegues, que dan la vuelta al ojo.
    us = np.linspace(-1, 1, 25)
    for k in (-1, 1):
        for j in range(4 if k < 0 else 3):
            p = sc.part(g, blend=3, fur=1.2, length=16, light=1.15 - 0.12 * j, jitter=0.05, edge=1.2)
            pts = [(u * (150 + j * 1.5), lid(u, k) + k * j * 6.2 * (1 - abs(u) ** 3), 38 - j * 7 - abs(u) ** 2 * 30) for u in us]
            p.tube(pts, [1.0 + 4.2 * (1 - abs(u) ** 4) for u in us], n=2)
        # Pestañas.
        for u in np.linspace(-0.86, 0.86, 17 if k < 0 else 13):
            b = vec(u * 152, lid(u, k) + k * (21 if k < 0 else 15) * (1 - abs(u) ** 3), 14 - abs(u) ** 2 * 30)
            ln = (22 if k < 0 else 13) * (1 - 0.35 * abs(u))
            ls = sc.part(g, blend=1, fur=0.3, length=6, light=1.2)
            ls.tube([b, b + vec(u * ln * 0.45, k * ln * 0.45, 4), b + vec(u * ln * 1.15, k * ln, 3)], [2.2, 1.6, 0.25], n=3)
    return sc, None


# --- El Corazón -----------------------------------------------------------------------------


def heart():
    sc = Sculpture(81)
    g = Pose((220, 150, 0))
    half = [(0, -56), (18, -84), (46, -99), (76, -92), (98, -66), (104, -32), (92, 8), (66, 50), (34, 88), (0, 120)]
    mid = [(0, -30, 26), (24, -58, 34), (50, -66, 38), (72, -46, 34), (74, -16, 34), (54, 20, 38), (28, 52, 36), (0, 78, 26)]
    tab = [(0, -12, 40), (34, -36, 50), (54, -22, 50), (38, 12, 52), (0, 46, 44)]
    tris = []
    for m in (-1, 1):
        o = [g((x * m, y, 0)) for x, y in half]
        q = [g((x * m, y, z)) for x, y, z in mid]
        c = [g((x * m, y, z)) for x, y, z in tab]
        core = g((14 * m, 4, 62))
        for a, b, d in ((o[0], o[1], q[0]), (o[1], q[1], q[0]), (o[1], o[2], q[1]), (o[2], q[2], q[1]), (o[2], o[3], q[2]), (o[3], q[3], q[2]),
                        (o[3], o[4], q[3]), (o[4], o[5], q[3]), (o[5], q[4], q[3]), (o[5], o[6], q[4]), (o[6], q[5], q[4]), (o[6], o[7], q[5]),
                        (o[7], q[6], q[5]), (o[7], o[8], q[6]), (o[8], o[9], q[7]), (o[8], q[7], q[6]),
                        (q[0], q[1], c[0]), (q[1], c[1], c[0]), (q[1], q[2], c[1]), (q[2], c[2], c[1]), (q[2], q[3], c[2]), (q[3], q[4], c[2]),
                        (q[4], c[3], c[2]), (q[4], q[5], c[3]), (q[5], q[6], c[3]), (q[6], c[4], c[3]), (q[6], q[7], c[4]),
                        (c[0], c[1], core), (c[1], c[2], core), (c[2], c[3], core), (c[3], c[4], core), (c[4], c[0], core)):
            tris.append((a, b, d))
            for u, v, li in ((a, b, 0.75), (b, d, 0.6), (d, a, 0.6)):
                sc.line([u, v], 0.7, li)
    sc.facets(tris, light=1.15, fur=0.7, length=18)
    # Núcleo que late.
    sc.glint(g((0, 6, 0)), 7.0, 0.95)
    # Raíces de cristal que lo sujetan.
    rg = np.random.default_rng(6)
    for m in (-1, 1):
        for pts, r in (([(70, -88), (100, -106), (124, -132), (158, -140)], 6), ([(98, -60), (134, -70), (170, -60), (200, -74)], 6),
                       ([(94, 6), (128, 24), (152, 60), (186, 76)], 7), ([(60, 60), (84, 90), (112, 104), (136, 134)], 6), ([(103, -28), (146, -18), (186, -10)], 5)):
            v = sc.part(g, blend=4, fur=1.2, length=16, light=0.9, jitter=0.1)
            q = [(x * m, y, -14 - i * 3) for i, (x, y) in enumerate(pts)]
            v.tube(q, np.linspace(r, 0.6, len(q)))
            for i in range(1, len(q) - 1):
                b = vec(*q[i])
                e = b + vec(m * rg.uniform(10, 24), rg.uniform(-26, 26), -4)
                v.tube([b, (b + e) / 2 + vec(0, rg.uniform(-5, 5), 0), e], [r * 0.5, r * 0.34, 0.4], n=4)
    # Esquirlas talladas que flotan alrededor.
    for x, y, r, tw in ((136, -36, 13, 0.3), (164, 26, 9, -0.4), (112, 58, 9, 0.5), (92, -118, 10, -0.3), (190, -34, 7, 0.2), (56, 118, 8, 0.4)):
        for m in (-1, 1):
            c = vec(220 + x * m, 150 + y, 20)
            def at(u, v, z):
                co, si = np.cos(tw * m), np.sin(tw * m)
                return c + vec(u * co - v * si, u * si + v * co, z) * r
            t, bt, lf, rt, ce = at(0, -1.7, 0), at(0, 1.5, 0), at(-0.75, -0.1, 0), at(0.75, -0.1, 0), at(0.12, -0.25, 0.8)
            fs = [(t, rt, ce), (rt, bt, ce), (bt, lf, ce), (lf, t, ce)]
            sc.facets(fs, light=1.2, fur=0.3)
            for f in fs:
                sc.line(np.array([f[0], f[1], f[2]]), 0.6, 0.65)
    # Corona de luz.
    for i in range(-5, 6):
        a = np.radians(-90 + i * 13)
        r1 = 64 if i % 2 == 0 else 50
        sc.line([(220 + np.cos(a) * 34, 82 + np.sin(a) * 34), (220 + np.cos(a) * r1, 82 + np.sin(a) * r1)], 1.0 if i % 2 == 0 else 0.6, 0.8)
    return sc, None
