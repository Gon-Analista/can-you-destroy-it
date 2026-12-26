"""Taller de los iconos: formas 3D por distancias (SDF), materiales y el dibujo final.

Un icono es una `Scene`: formas (`ball`, `box`, `tube`, `poly`, `puff`, `gem`...) que se colocan, se funden o se restan,
cada una con su material. `Scene.render` las mira de frente, con la luz arriba a la izquierda como el resto del juego, y
les pone sombra propia, brillo, borde oscuro y resplandor.

Unidades: el icono va de -1 a 1; x derecha, y arriba, z hacia quien mira.
"""
import colorsys

import numpy as np
from scipy import ndimage as ndi

F = np.float32
INK = np.array([20, 14, 42], F) / 255.0
KEY = np.array([-0.52, 0.70, 0.62], F)
KEY /= np.linalg.norm(KEY)
FILL = np.array([0.75, -0.35, 0.45], F)
FILL /= np.linalg.norm(FILL)


def rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i : i + 2], 16) for i in (0, 2, 4)], F) / 255.0


def mix(a, b, t):
    t = np.asarray(t, F)
    return a + (b - a) * (t[..., None] if t.ndim else t)


def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def tone(c, dv=0.0, ds=0.0, dh=0.0):
    """Color con otra luz, saturación o tono (0..1)."""
    h, s, v = colorsys.rgb_to_hsv(*[float(k) for k in np.clip(c, 0, 1)])
    return np.array(colorsys.hsv_to_rgb((h + dh) % 1, np.clip(s + ds, 0, 1), np.clip(v + dv, 0, 1)), F)


def matrix(yaw=0.0, pitch=0.0, roll=0.0):
    """Giro en grados: `yaw` a los lados, `pitch` enseña la tapa, `roll` contra el reloj."""
    a, b, c = np.radians([yaw, pitch, roll])
    ry = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    rx = np.array([[1, 0, 0], [0, np.cos(b), -np.sin(b)], [0, np.sin(b), np.cos(b)]])
    rz = np.array([[np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]])
    return (rz @ rx @ ry).astype(F)


def spline(pts, n=10, closed=False):
    """Catmull-Rom por los puntos."""
    p = np.asarray(pts, F)
    q = np.vstack([p[-1:], p, p[:2]]) if closed else np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(q) - 2):
        a, b, c, d = q[i - 1 : i + 3]
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2 + (3 * b - a - 3 * c + d) * t**3))
    if not closed:
        out.append(p[-1])
    return np.array(out, F)


def noise(p, scale=3.0, seed=0):
    """Ruido suave barato: senos cruzados, de -1 a 1."""
    r = np.random.default_rng(seed)
    v = 0.0
    for k in range(5):
        d = r.normal(size=3)
        d = (d / np.linalg.norm(d) * scale * (1 + 0.45 * k)).astype(F)
        v = v + np.sin(p @ d + F(r.uniform(0, 6.28))) / (1 + 0.5 * k)
    return v / 2.6


class Shape:
    """Una forma: `f(p)` da la distancia con signo de cada punto."""

    def __init__(self, f):
        self.f = f

    def __call__(self, p):
        return self.f(p)

    def at(self, x=0.0, y=0.0, z=0.0):
        o = np.array([x, y, z], F)
        return Shape(lambda p: self.f(p - o))

    def turn(self, yaw=0.0, pitch=0.0, roll=0.0):
        m = matrix(yaw, pitch, roll)
        return Shape(lambda p: self.f(p @ m))

    def size(self, s):
        return Shape(lambda p: self.f(p / F(s)) * F(s))

    def __or__(self, o):
        return Shape(lambda p: np.minimum(self.f(p), o.f(p)))

    def __and__(self, o):
        return Shape(lambda p: np.maximum(self.f(p), o.f(p)))

    def __sub__(self, o):
        return Shape(lambda p: np.maximum(self.f(p), -o.f(p)))

    def melt(self, o, k=0.1):
        def f(p):
            a, b = self.f(p), o.f(p)
            h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
            return b + (a - b) * h - k * h * (1 - h)

        return Shape(f)

    def grow(self, r):
        return Shape(lambda p: self.f(p) - F(r))

    def bump(self, amount, scale=5.0, seed=0):
        return Shape(lambda p: (self.f(p) - F(amount) * noise(p, scale, seed)) * F(0.8))


def join(shapes, k=0.0):
    out = shapes[0]
    for s in shapes[1:]:
        out = out.melt(s, k) if k else out | s
    return out


def ball(rx, ry=None, rz=None):
    r = np.array([rx, rx if ry is None else ry, rx if rz is None else rz], F)
    if r.min() == r.max():
        return Shape(lambda p: np.sqrt((p * p).sum(-1)) - r[0])

    def f(p):
        a = np.sqrt(((p / r) ** 2).sum(-1))
        b = np.sqrt(((p / r**2) ** 2).sum(-1))
        return a * (a - 1) / np.maximum(b, 1e-5)

    return Shape(f)


def box(x, y, z, r=0.04):
    h = np.array([x, y, z], F) - F(r)

    def f(p):
        q = np.abs(p) - h
        return np.sqrt((np.maximum(q, 0) ** 2).sum(-1)) + np.minimum(q.max(-1), 0) - F(r)

    return Shape(f)


def torus(R, r):
    """Aro de frente."""
    return Shape(lambda p: np.hypot(np.hypot(p[..., 0], p[..., 1]) - F(R), p[..., 2]) - F(r))


def disc(R, h, r=0.03):
    """Ficha de frente, de grosor 2h."""

    def f(p):
        a = np.hypot(p[..., 0], p[..., 1]) - F(R - r)
        b = np.abs(p[..., 2]) - F(h - r)
        return np.minimum(np.maximum(a, b), 0) + np.hypot(np.maximum(a, 0), np.maximum(b, 0)) - F(r)

    return Shape(f)


def tube(pts, radii, n=6, smooth=True):
    """Tubo por una curva, con un radio por punto (o uno para todos)."""
    p = np.asarray(pts, F)
    if p.shape[1] == 2:
        p = np.column_stack([p, np.zeros(len(p), F)])
    r = np.full(len(p), radii, F) if np.isscalar(radii) else np.asarray(radii, F)
    q = np.column_stack([p, r])
    q = spline(q, n) if smooth and len(q) > 2 else q

    def f(x):
        d = None
        for a, b in zip(q[:-1], q[1:]):
            ab = b[:3] - a[:3]
            t = np.clip((x - a[:3]) @ ab / max(float(ab @ ab), 1e-8), 0, 1)
            v = x - a[:3] - t[..., None] * ab
            k = np.sqrt((v * v).sum(-1)) - np.maximum(a[3] + (b[3] - a[3]) * t, 0.002)
            d = k if d is None else np.minimum(d, k)
        return d

    return Shape(f)


def _flat(pts, res=200, pad=0.5):
    """Distancia a un polígono en una rejilla, para leerla deprisa. Devuelve f(x, y)."""
    p = np.asarray(pts, F)
    lo, hi = p.min(0) - pad, p.max(0) + pad
    step = F(max(hi - lo) / res)
    nx, ny = [int(np.ceil(k / step)) + 1 for k in hi - lo]
    gx, gy = np.meshgrid(lo[0] + step * np.arange(nx, dtype=F), lo[1] + step * np.arange(ny, dtype=F))
    d2 = np.full(gx.shape, 1e9, F)
    inside = np.zeros(gx.shape, bool)
    for a, b in zip(p, np.roll(p, -1, 0)):
        e = b - a
        t = np.clip(((gx - a[0]) * e[0] + (gy - a[1]) * e[1]) / max(float(e @ e), 1e-9), 0, 1)
        d2 = np.minimum(d2, (gx - a[0] - t * e[0]) ** 2 + (gy - a[1] - t * e[1]) ** 2)
        cross = (a[1] > gy) != (b[1] > gy)
        if abs(e[1]) > 1e-9:
            inside ^= cross & (gx < e[0] * (gy - a[1]) / e[1] + a[0])
    grid = np.where(inside, -1, 1) * np.sqrt(d2)

    def f(x, y):
        u, v = (x - lo[0]) / step, (y - lo[1]) / step
        cu, cv = np.clip(u, 0, nx - 1.001), np.clip(v, 0, ny - 1.001)
        i, j = cu.astype(np.int32), cv.astype(np.int32)
        fu, fv = cu - i, cv - j
        g = (grid[j, i] * (1 - fu) + grid[j, i + 1] * fu) * (1 - fv) + (grid[j + 1, i] * (1 - fu) + grid[j + 1, i + 1] * fu) * fv
        return g + np.hypot(u - cu, v - cv) * step

    return f


def poly(pts, h=0.15, r=0.04, smooth=0, bevel=0.0):
    """Silueta recortada con grosor 2h y canto redondo. `smooth`: puntos de curva por tramo. `bevel`: chaflán ancho."""
    g = _flat(spline(pts, smooth, True) if smooth else pts)

    def f(p):
        a = g(p[..., 0], p[..., 1]) + F(r)
        b = np.abs(p[..., 2]) - F(h - r)
        d = np.minimum(np.maximum(a, b), 0) + np.hypot(np.maximum(a, 0), np.maximum(b, 0)) - F(r)
        if bevel:
            d = np.maximum(d, (a + np.abs(p[..., 2]) - F(h - bevel)) * F(0.7071))
        return d

    return Shape(f)


def puff(pts, h=0.3, r=0.35, smooth=8):
    """Silueta hinchada, como un cojín: sube hasta `h` a `r` del borde."""
    g = _flat(spline(pts, smooth, True) if smooth else pts)

    def f(p):
        a = g(p[..., 0], p[..., 1])
        t = np.clip(-a / F(r), 0, 1)
        top = F(h) * np.sqrt(np.maximum(1 - (1 - t) ** 2, 0))
        return np.where(a > 0, np.hypot(a, p[..., 2]) * F(0.8), (np.abs(p[..., 2]) - top) * F(0.5))

    return Shape(f)


def lathe(profile, smooth=0):
    """Pieza de torno: `profile` son puntos (radio, altura); gira alrededor de y."""
    p = np.asarray(profile, F)
    if smooth:
        p = spline(p, smooth)
    ring = np.vstack([p, (p * [-1, 1])[::-1]])
    g = _flat(ring)
    return Shape(lambda q: g(np.hypot(q[..., 0], q[..., 2]), q[..., 1]) * F(0.9))


def cut(planes, r=0.0):
    """Sólido de caras planas: cada plano es (nx, ny, nz, distancia al centro)."""
    a = np.asarray(planes, F)
    n = a[:, :3] / np.linalg.norm(a[:, :3], axis=1, keepdims=True)
    return Shape(lambda p: (p @ n.T - (a[:, 3] - F(r))).max(-1) - F(r))


def crystal(w=0.3, up=0.9, down=0.5, sides=6, tip=0.55, butt=0.3, spin=15.0, r=0.012):
    """Cristal alargado en vertical: prisma con punta larga arriba y corta abajo."""
    out = []
    for i in range(sides):
        t = np.radians(spin + 360 / sides * i)
        c, s = np.cos(t), np.sin(t)
        out.append((c, 0, s, w))
        for h, k in ((up, tip), (-down, butt)):
            v = np.array([c * k, np.sign(h) * w, s * k])
            v /= np.linalg.norm(v)
            out.append((*v, abs(h) * abs(v[1])))
    return cut(out, r)


def rock(rx, ry, rz, seed=0, faces=16, r=0.03):
    """Pedrusco tallado a caras."""
    g = np.random.default_rng(seed)
    i = np.arange(faces) + 0.5
    phi, th = np.arccos(1 - 2 * i / faces), np.pi * (1 + 5**0.5) * i
    n = np.stack([np.cos(th) * np.sin(phi), np.sin(th) * np.sin(phi), np.cos(phi)], 1) + g.normal(0, 0.16, (faces, 3))
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    s = np.array([rx, ry, rz])
    d = np.sqrt(((n * s) ** 2).sum(1)) * g.uniform(0.84, 0.98, faces)
    return cut(np.column_stack([n, d]), r)


class Mat:
    """Material. `color`: fijo o función de los puntos. `gloss`: brillo. `metal`: bandas de metal. `glow`: luz propia (0..1).
    `glass`: borde encendido y centro hondo. `halo`: cuánto resplandor deja alrededor."""

    def __init__(self, color, gloss=0.35, sharp=40.0, metal=0.0, glow=0.0, glass=0.0, halo=None, shade=None, line=True):
        self.color = rgb(color) if isinstance(color, str) else color
        self.gloss, self.sharp, self.metal, self.glow, self.glass = gloss, sharp, metal, glow, glass
        self.halo = glow if halo is None else halo
        self.shade = rgb(shade) if isinstance(shade, str) else shade
        self.line = line


def ramp(*stops):
    """Color según una coordenada: ramp(('y', -1, 1), '#a', '#b', ...)."""
    axis, lo, hi = stops[0]
    cols = np.array([rgb(c) if isinstance(c, str) else c for c in stops[1:]], F)
    k = "xyz".index(axis) if isinstance(axis, str) else None

    def f(p):
        v = p[..., k] if k is not None else axis(p)
        t = np.clip((v - lo) / (hi - lo), 0, 1) * (len(cols) - 1)
        i = np.minimum(t.astype(int), len(cols) - 2)
        u = (t - i)[..., None]
        u = u * u * (3 - 2 * u)
        return cols[i] * (1 - u) + cols[i + 1] * u

    return f


class Scene:
    def __init__(self, halo=None, ink=0.050):
        self.parts, self.ink, self.halo = [], ink, halo

    def add(self, shape, mat, z=0.0):
        """`z`: empuja la pieza hacia delante sin cambiarle el dibujo."""
        self.parts.append((shape.at(0, 0, z) if z else shape, mat))
        return self

    def _dist(self, p, ids=False):
        d = np.stack([s(p) for s, _ in self.parts])
        return (d.min(0), d.argmin(0)) if ids else d.min(0)

    def render(self, px=128, over=3, fit=True):
        """Imagen RGBA de `px` de lado, sin premultiplicar, 0..1."""
        lo, hi = np.array([-1.0, -1.0]), np.array([1.0, 1.0])
        if fit:
            z, _ = self._march(56, lo - 0.6, hi + 0.6)
            yy, xx = np.nonzero(z > -9)
            k = 3.2 / 56
            a = np.array([xx.min() * k - 1.6, 1.6 - (yy.max() + 1) * k])
            b = np.array([(xx.max() + 1) * k - 1.6, 1.6 - yy.min() * k])
            c, half = (a + b) / 2, max(b - a) / 2
            half *= 1.0 + self.ink * 2 + (0.05 if self.halo else 0.015)
            lo, hi = c - half, c + half
        n = px * over
        z, part = self._march(n, lo, hi)
        on = z > -9
        unit = float(hi[0] - lo[0]) / 2
        xs = lo[0] + (np.arange(n, dtype=F) + 0.5) * (hi[0] - lo[0]) / n
        ys = hi[1] - (np.arange(n, dtype=F) + 0.5) * (hi[1] - lo[1]) / n
        gx, gy = np.meshgrid(xs.astype(F), ys.astype(F))
        p = np.stack([gx[on], gy[on], z[on]], -1)
        ids = part[on]
        nrm = self._normal(p)
        col, glow = self._shade(p, nrm, ids)
        img = np.zeros((n, n, 3), F)
        img[on] = col
        emit = np.zeros((n, n, 3), F)
        emit[on] = col * glow[:, None]
        # Pliegues: donde una pieza pasa por delante de otra.
        w = max(1, round(n * 0.011))
        zz = np.where(on, z, -9)
        lined = np.array([m.line for _, m in self.parts])
        top = ndi.maximum_filter(zz, 2 * w + 1)
        step = sstep(0.07 * unit, 0.2 * unit, top - zz) * on * lined[part]
        img = mix(img, INK, ndi.uniform_filter(step.astype(F), w) * 0.78)
        # Borde: silueta engordada.
        far = ndi.distance_transform_edt(~on) if on.any() else np.zeros((n, n))
        rim = n * self.ink / 2
        edge = np.clip(rim + 0.5 - far, 0, 1).astype(F)
        rgba = np.concatenate([np.where(on[..., None], img, INK), edge[..., None]], -1)
        rgba = self._down(rgba, over)
        if self.halo is not False and emit.max() > 0:
            rgba = self._bloom(rgba, self._down(np.concatenate([emit, np.ones((n, n, 1), F)], -1), over)[..., :3], px)
        return np.clip(rgba, 0, 1)

    @staticmethod
    def _down(a, k):
        n = a.shape[0] // k
        pre = np.concatenate([a[..., :3] * a[..., 3:], a[..., 3:]], -1).reshape(n, k, n, k, 4).mean((1, 3))
        return np.concatenate([pre[..., :3] / np.maximum(pre[..., 3:], 1e-4), pre[..., 3:]], -1)

    def _bloom(self, rgba, emit, px):
        strong = 0.75 if self.halo in (None, True) else float(self.halo)
        g = sum(ndi.gaussian_filter(emit, (px * s, px * s, 0)) * k for s, k in ((0.03, 0.5), (0.085, 0.75)))
        v = g.max(-1)
        # Se apaga antes del borde de la imagen: sin cortes rectos.
        t = np.abs(np.linspace(-1, 1, px, dtype=F))
        fall = sstep(1.0, 0.72, np.maximum(*np.meshgrid(t, t)))
        a = np.clip(v * strong, 0, 0.8) * fall
        tint = g / np.maximum(v[..., None], 1e-4)
        out = a[..., None] * (1 - rgba[..., 3:])
        alpha = rgba[..., 3:] + out
        c = (rgba[..., :3] * rgba[..., 3:] + tint * out) / np.maximum(alpha, 1e-4)
        c = c + g * 0.22 * rgba[..., 3:] * strong
        return np.concatenate([c, alpha], -1)

    def _march(self, n, lo, hi):
        xs = lo[0] + (np.arange(n, dtype=F) + 0.5) * F(hi[0] - lo[0]) / n
        ys = hi[1] - (np.arange(n, dtype=F) + 0.5) * F(hi[1] - lo[1]) / n
        gx, gy = np.meshgrid(xs.astype(F), ys.astype(F))
        p = np.stack([gx.ravel(), gy.ravel(), np.full(n * n, 1.5, F)], -1)
        z = np.full(n * n, -10, F)
        part = np.zeros(n * n, np.int32)
        live = np.arange(n * n)
        for _ in range(90):
            q = p[live]
            d, i = self._dist(q, True)
            hit = d < 0.0022
            z[live[hit]], part[live[hit]] = q[hit, 2], i[hit]
            p[live, 2] = q[:, 2] - np.maximum(d, 0.002) * F(0.95)
            live = live[~hit & (p[live, 2] > -1.5)]
            if not len(live):
                break
        return z.reshape(n, n), part.reshape(n, n)

    def _normal(self, p, e=0.006):
        k = np.array([[1, -1, -1], [-1, -1, 1], [-1, 1, -1], [1, 1, 1]], F)
        v = sum(k[i] * self._dist(p + k[i] * F(e))[:, None] for i in range(4))
        return v / np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-6)

    def _shade(self, p, n, ids):
        ao = np.ones(len(p), F)
        for h, w in ((0.05, 0.9), (0.12, 0.7), (0.24, 0.45)):
            ao -= np.clip(h - self._dist(p + n * F(h)), 0, h) / h * F(w) * F(0.42)
        ao = np.clip(ao, 0.2, 1)
        sun = np.ones(len(p), F)
        t = 0.05
        for _ in range(12):
            d = self._dist(p + n * F(0.02) + KEY * F(t))
            sun = np.minimum(sun, np.clip(d / (0.16 * t) + 0.35, 0, 1))
            t += 0.085
        lam = n @ KEY
        view = np.clip(n[:, 2], 0, 1)
        half = KEY + np.array([0, 0, 1], F)
        half /= np.linalg.norm(half)
        spec = np.clip(n @ half, 0, 1)
        back = np.clip(n @ FILL, 0, 1)
        col, glow = np.zeros((len(p), 3), F), np.zeros(len(p), F)
        for i, (_, m) in enumerate(self.parts):
            s = ids == i
            if not s.any():
                continue
            base = m.color(p[s]) if callable(m.color) else np.broadcast_to(m.color, (s.sum(), 3))
            dark = m.shade if m.shade is not None else base * np.array([0.36, 0.30, 0.52], F) + np.array([0.035, 0.015, 0.09], F)
            # Luz por escalones de borde blando, como el sombreado del valle.
            lit = np.clip(lam[s] * 0.5 + 0.5, 0, 1) * (0.45 + 0.55 * sun[s])
            band = 0.42 * sstep(0.22, 0.46, lit) + 0.40 * sstep(0.52, 0.72, lit) + 0.18 * sstep(0.78, 0.95, lit)
            band = band * (0.35 + 0.65 * ao[s])
            c = mix(dark, base, np.clip(band * 1.25, 0, 1))
            hi = np.clip(base * 1.1 + 0.30, 0, 1.0)
            c = mix(c, hi, np.clip(band - 0.8, 0, 1) * 2.6 * sun[s])
            if m.metal:
                r = 2 * n[s, 2:3] * n[s] - np.array([0, 0, 1], F)
                sky = sstep(-0.1, 0.75, r[:, 1] - 0.3 * r[:, 0])
                c = mix(c, mix(dark * 0.9, np.clip(base * 1.25 + 0.22, 0, 1.05), sky), m.metal * 0.62)
            if m.glass:
                fres = (1 - view[s]) ** 1.5
                c = mix(c, base * 0.55 + dark * 0.35, m.glass * 0.45 * view[s] ** 2)
                c = c + (base * 0.75 + 0.25) * (fres * m.glass * 0.55)[:, None]
                low = np.clip(-(n[s] @ KEY), 0, 1)
                c = c + base * (low * m.glass * 0.65)[:, None]
            c = c + np.array([0.34, 0.42, 0.95], F) * (back[s] ** 2 * (1 - view[s]) * 0.55)[:, None]
            c = c + (sstep(0.55, 0.9, spec[s] ** m.sharp) * m.gloss * sun[s])[:, None]
            c = c + ((1 - view[s]) ** 3 * np.clip(lam[s] + 0.25, 0, 1) * 0.35)[:, None]
            if m.glow:
                hot = np.clip(base * 1.08 + 0.10 + 0.35 * (view[s] ** 3)[:, None] * base, 0, 1.2)
                c = mix(c, hot, m.glow)
            col[s] = c
            glow[s] = m.halo
        return np.clip(col, 0, 1.15), glow
