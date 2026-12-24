#!/usr/bin/env python3
"""Dibuja el cielo del Grimorio (game/ui/sky/): la nebulosa y las figuras de las constelaciones.

Uso:
    python3 tools/sky_art.py [--only nebula|figures] [--preview DIR] [--scale 1.0]

- `nebula.webp`: panorámica equirrectangular (sin costura) con la Vía Láctea y una nube del color
  de cada constelación en su sitio del cielo (el orden y los colores son los de `StarChart.PAGES`:
  si cambian allí, cambiarlos en PAGES_RING). Las estrellas nítidas no van aquí: las dibuja el
  juego (`SkyDome`).
- `figure_<nombre>.webp`: la figura mitológica de cada constelación como un grabado de luz, en un
  lienzo de 440x300 (las mismas unidades que `UpgradeNode.star_pos` y `StarChart.SPINES`), a
  SCALE puntos por unidad. Canales: R = trazo, G = cuerpo (borde que brilla y curvas de nivel hacia
  dentro), B = polvo de estrellas. El color lo pone el juego.

Deterministas: semillas fijas. Requiere numpy, scipy y Pillow.
"""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

OUT = Path(__file__).resolve().parent.parent / "game" / "ui" / "sky"
W, H = 440, 300
SCALE = 3
CX = 220.0

# Color de la nube de cada constelación, en el orden del anillo (40 grados entre una y otra).
PAGES_RING = [
    ("mage", (0.95, 0.70, 0.30), (0.24, 0.30, 0.95)),
    ("phoenix", (1.00, 0.42, 0.12), (0.80, 0.10, 0.42)),
    ("stag", (0.40, 0.85, 1.00), (0.12, 0.32, 0.85)),
    ("serpent", (1.00, 0.86, 0.32), (0.36, 0.26, 0.95)),
    ("ship", (0.42, 1.00, 0.78), (0.05, 0.45, 0.62)),
    ("turtle", (0.88, 0.62, 0.30), (0.22, 0.46, 0.26)),
    ("eye", (0.80, 0.52, 1.00), (0.36, 0.14, 0.88)),
    ("heart", (1.00, 0.36, 0.72), (0.52, 0.06, 0.48)),
    ("owl", (0.62, 0.80, 1.00), (0.16, 0.40, 0.70)),
]


# --- Curvas ---------------------------------------------------------------------------------


def curve(pts, closed=False, n=14):
    """Catmull-Rom centrípeta por los puntos. Un punto con un tercer valor es una esquina."""
    p = [(float(a[0]), float(a[1])) for a in pts]
    corner = [len(a) > 2 for a in pts]
    m = len(p)
    out = []
    for i in range(m if closed else m - 1):
        p1, p2 = np.array(p[i]), np.array(p[(i + 1) % m])
        p0 = np.array(p[(i - 1) % m]) if (closed or i > 0) and not corner[i] else p1
        j = (i + 2) % m
        p3 = np.array(p[j]) if (closed or i + 2 < m) and not corner[(i + 1) % m] else p2
        d = np.linalg.norm(p2 - p1)
        t1 = (p2 - p0) / max(np.linalg.norm(p2 - p1) + np.linalg.norm(p1 - p0), 1e-6) * d
        t2 = (p3 - p1) / max(np.linalg.norm(p3 - p2) + np.linalg.norm(p2 - p1), 1e-6) * d
        for k in range(n):
            t = k / n
            h1 = 2 * t**3 - 3 * t**2 + 1
            h2 = t**3 - 2 * t**2 + t
            h3 = -2 * t**3 + 3 * t**2
            h4 = t**3 - t**2
            out.append(tuple(h1 * p1 + h2 * t1 + h3 * p2 + h4 * t2))
    if not closed:
        out.append(p[-1])
    return out


def mir(pts):
    """Refleja respecto al eje de la figura."""
    return [(2 * CX - a[0],) + tuple(a[1:]) for a in pts]


def ellipse(cx, cy, rx, ry, a0=0.0, a1=360.0, n=60):
    t = np.radians(np.linspace(a0, a1, n))
    return [(cx + np.cos(u) * rx, cy + np.sin(u) * ry) for u in t]


class Figure:
    """Junta formas cerradas (cuerpo) y trazos sueltos y los convierte en los tres canales."""

    def __init__(self, seed):
        self.shapes = []
        self.strokes = []
        self.rng = np.random.default_rng(seed)

    def shape(self, pts, closed=True, light=1.0, raw=False):
        self.shapes.append((pts if raw else curve(pts, closed), light))

    def line(self, pts, w=1.0, light=1.0, raw=False):
        self.strokes.append((pts if raw else curve(pts), w, light))

    def both(self, pts, **kw):
        self.shape(pts, **kw)
        self.shape(mir(pts), **kw)

    def lines2(self, pts, **kw):
        self.line(pts, **kw)
        self.line(mir(pts), **kw)

    def render(self):
        s = SCALE
        size = (W * s, H * s)
        line = np.zeros((H * s, W * s), np.float32)
        body = np.zeros_like(line)
        dust = np.zeros_like(line)
        for pts, light in self.shapes:
            q = [(x * s, y * s) for x, y in pts]
            im = Image.new("L", size, 0)
            ImageDraw.Draw(im).polygon(q, fill=255)
            mask = np.asarray(im) > 127
            if not mask.any():
                continue
            # Lo de delante tapa los trazos de lo que queda detrás.
            line[mask] *= 0.12
            body[mask] *= 0.35
            dist = ndi.distance_transform_edt(mask).astype(np.float32) / s
            rim = np.exp(-dist / 4.5) * 0.75 + np.exp(-dist / 16.0) * 0.4
            # Curvas de nivel: el grabado sigue la forma hacia dentro y se apaga.
            wave = 0.5 + 0.5 * np.cos(dist * 2 * np.pi / 5.0)
            etch = np.clip((wave - 0.82) / 0.18, 0, 1) * np.exp(-dist / 22.0) * (dist > 2.5)
            body = np.maximum(body, np.where(mask, (rim * 0.62 + etch * 0.4) * light, 0))
            self._stroke(line, q + [q[0]], 1.5, light)
        for pts, w, light in self.strokes:
            self._stroke(line, [(x * s, y * s) for x, y in pts], 1.25 * w, light * 0.85)
        # Halo suave del trazo.
        glow = ndi.gaussian_filter(line, 2.2 * s) * 1.5 + ndi.gaussian_filter(line, 6 * s) * 1.6
        self.halo = glow
        # Polvo: puntos sueltos, más juntos donde hay trazo.
        dens = np.clip(glow * 0.9 + body * 0.7, 0, 1)
        n = 2600
        ys = self.rng.integers(2, H * s - 3, n * 6)
        xs = self.rng.integers(2, W * s - 3, n * 6)
        keep = self.rng.random(n * 6) < dens[ys, xs] ** 1.5 * 0.5
        for x, y in zip(xs[keep], ys[keep]):
            v = self.rng.random() ** 3 * 0.85 + 0.15
            dust[y, x] = max(dust[y, x], v)
            if v > 0.6:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    dust[y + dy, x + dx] = max(dust[y + dy, x + dx], v * 0.45)
        r = np.clip(line * 0.85 + glow * 0.45, 0, 1)
        g = np.clip(ndi.gaussian_filter(body, 0.8), 0, 1)
        # Los bordes del lienzo siempre a cero: la textura no corta.
        return np.stack([r, g, np.clip(dust, 0, 1)], -1)

    def _stroke(self, acc, q, w, light):
        s2 = 2
        im = Image.new("L", (acc.shape[1] * s2, acc.shape[0] * s2), 0)
        ImageDraw.Draw(im).line(
            [(x * s2, y * s2) for x, y in q], fill=255, width=max(1, round(w * s2)), joint="curve"
        )
        a = np.asarray(im.resize((acc.shape[1], acc.shape[0]), Image.BOX), np.float32) / 255
        np.maximum(acc, a * light, out=acc)


# --- Figuras --------------------------------------------------------------------------------


def feather_fan(f, root, tips, width, light=0.9):
    """Abanico de plumas de `root` a cada punta (de atrás adelante)."""
    r = np.array(root, float)
    for tip in tips:
        t = np.array(tip[:2], float)
        w = tip[2] if len(tip) > 2 else width
        d = t - r
        length = np.linalg.norm(d)
        n = np.array([-d[1], d[0]]) / length
        pts = [
            r + n * w * 0.25,
            r + d * 0.45 + n * w * 0.55,
            r + d * 0.8 + n * w * 0.5,
            tuple(t) + (1,),
            r + d * 0.8 - n * w * 0.35,
            r + d * 0.45 - n * w * 0.45,
            r - n * w * 0.25,
        ]
        f.shape([tuple(p) for p in pts], light=light)
        f.line([tuple(r + d * 0.2), tuple(r + d * 0.9)], w=0.7, light=0.5)


def fig_mage():
    f = Figure(1)
    # Hombros y capa.
    f.shape([(92, 296), (104, 246), (142, 214), (186, 200), (254, 200), (298, 214), (336, 246), (348, 296, 1)])
    f.lines2([(150, 216), (142, 250), (146, 294)], light=0.6)
    f.lines2([(120, 236), (116, 266), (118, 294)], light=0.45)
    # Bastón con su gema, a la derecha.
    f.shape([(362, 98), (368, 98), (374, 296, 1), (366, 296, 1)], light=0.9)
    f.line([(365, 100), (344, 84), (344, 52), (366, 36), (388, 52), (386, 80), (372, 88)], w=1.8)
    f.shape([(366, 48, 1), (377, 64, 1), (366, 82, 1), (355, 64, 1)])
    f.line([(355, 64), (377, 64)], light=0.6, raw=True)
    # Mano que lo agarra.
    f.shape([(336, 188), (356, 178), (378, 182), (382, 196), (374, 208), (352, 208), (336, 204)])
    f.line([(352, 188), (376, 190)], light=0.6)
    f.line([(352, 197), (376, 199)], light=0.6)
    f.line([(338, 206), (326, 236), (330, 280)], light=0.7)
    # Pelo a los lados y barba larga.
    f.shape([(172, 118), (160, 160), (166, 206), (190, 224), (220, 226), (250, 224), (274, 206), (280, 160), (268, 118)], light=0.7)
    f.shape([(180, 146), (176, 186), (190, 232), (208, 268), (222, 292, 1), (234, 266), (250, 232), (264, 186), (260, 146), (242, 164), (220, 158), (198, 164)])
    for x, b in ((196, 196), (208, 212), (232, 212), (244, 196)):
        f.line([(x, 172), (x + (b - 204) * 0.1, 210), (CX + (x - CX) * 0.35, 262)], light=0.5)
    # Cara: nariz, ojos, bigote.
    f.line([(217, 126), (213, 144), (220, 150), (227, 144), (223, 126)], light=0.8)
    f.lines2([(190, 128), (200, 123), (211, 128), (200, 132), (190, 128)], light=1.0)
    f.lines2([(186, 119), (199, 113), (212, 119)], w=1.5, light=0.9)
    f.shape([(220, 154), (204, 156), (186, 172), (178, 188, 1), (200, 180), (220, 166)])
    f.shape(mir([(220, 154), (204, 156), (186, 172), (178, 188, 1), (200, 180), (220, 166)]))
    # Sombrero: ala y copa doblada.
    f.shape([(176, 108), (182, 78), (196, 44), (218, 14), (250, 6), (272, 24, 1), (252, 26), (246, 40), (252, 72), (264, 108)])
    f.shape([(118, 124), (150, 104), (190, 98), (220, 100), (250, 98), (290, 104), (322, 124), (286, 122), (250, 114), (220, 112), (190, 114), (154, 122)])
    f.line([(181, 92), (220, 84), (259, 92)], light=0.8)
    f.line([(200, 60), (214, 50), (236, 48)], light=0.5)
    star(f, 220, 72, 8)
    return f


def star(f, x, y, r, n=5, light=1.0):
    pts = []
    for k in range(n * 2):
        a = -np.pi / 2 + np.pi * k / n
        q = r if k % 2 == 0 else r * 0.42
        pts.append((x + np.cos(a) * q, y + np.sin(a) * q))
    f.shape(pts, raw=True, light=light)


def fig_phoenix():
    f = Figure(2)
    # Cola: plumas largas que caen y se rizan.
    for dx, dy, w in ((-92, 72, 14), (92, 72, 14), (-54, 92, 15), (54, 92, 15), (0, 100, 16)):
        tip = (CX + dx, 196 + dy)
        feather_fan(f, (CX + dx * 0.05, 188), [(tip[0], tip[1], w)], w, 0.85)
        f.shape(ellipse(CX + dx * 0.92, 196 + dy * 0.9, 5, 6), raw=True)
    # Alas: tres filas de plumas, de fuera a dentro.
    prim = [(24, 146, 17), (8, 112, 17), (10, 76, 17), (26, 42, 17), (56, 16, 17), (92, 8, 15)]
    sec = [(66, 158, 16), (56, 132, 16), (58, 104, 16), (72, 78, 15), (94, 58, 14)]
    for side in (0, 1):
        def m(t):
            return (2 * CX - t[0],) + tuple(t[1:]) if side else t
        root = m((158, 128))
        feather_fan(f, root, [m(t) for t in prim], 16, 0.95)
        feather_fan(f, m((176, 136)), [m(t) for t in sec], 15, 0.8)
        cov = [(204, 156), (176, 160), (142, 148), (122, 122), (118, 92), (130, 72, 1), (140, 96), (160, 112), (186, 122), (206, 130)]
        f.shape([m(t) for t in cov])
        for k in range(4):
            x = 134 + k * 16
            f.line([m((x, 98 + k * 9)), m((x + 2, 118 + k * 7)), m((x + 14, 130 + k * 6))], light=0.5)
    # Cuerpo y cuello en S.
    f.shape([(206, 122), (196, 150), (200, 178), (212, 202), (220, 214, 1), (230, 200), (242, 176), (244, 148), (236, 124), (234, 100), (242, 80), (252, 66), (248, 52), (232, 46), (218, 54), (210, 74), (208, 98)])
    for y in (140, 154, 168, 182):
        f.line([(208, y), (221, y + 8), (234, y)], light=0.55)
    # Cabeza: pico, ojo y cresta de llamas.
    f.shape([(246, 54), (262, 60), (272, 72, 1), (256, 70), (248, 68)])
    f.shape(ellipse(237, 58, 3.4, 3.4), raw=True)
    for tip, w in (((196, 20), 9), ((212, 6), 9), ((232, 2), 9), ((250, 14), 8)):
        feather_fan(f, (230, 50), [(tip[0], tip[1], w)], w, 0.95)
    return f


def fig_stag():
    f = Figure(3)

    def tine(base, mid, tip, w):
        b, m, t = (np.array(v, float) for v in (base, mid, tip))
        d = (t - b) / np.linalg.norm(t - b)
        n = np.array([-d[1], d[0]])
        return [tuple(b + n * w), tuple(m + n * w * 0.75), tuple(t) + (1,), tuple(m - n * w * 0.75), tuple(b - n * w)]

    # Cuello y pecho con pelaje.
    f.shape([(178, 196), (160, 232), (140, 296, 1), (300, 296, 1), (280, 232), (262, 196)], light=0.7)
    for x, y in ((170, 236), (186, 254), (204, 266), (236, 266), (254, 254), (270, 236)):
        f.line([(x, y), (x + (CX - x) * 0.1, y + 14), (x + (CX - x) * 0.25, y + 24)], light=0.6)
    # Astas: el tronco y sus puntas (mismas curvas a los dos lados).
    for side in (0, 1):
        def m(p):
            return [((2 * CX - a[0]),) + tuple(a[1:]) for a in p] if side else p
        for base, mid, tip, w in (
            ((288, 116), (312, 112), (338, 122), 4.5),
            ((318, 88), (352, 84), (388, 96), 5.0),
            ((334, 62), (366, 44), (396, 42), 4.5),
            ((296, 104), (296, 76), (284, 44), 4.5),
            ((326, 74), (326, 44), (312, 14), 4.5),
        ):
            f.shape(m(tine(base, mid, tip, w)))
        f.shape(m([(238, 126), (262, 122), (290, 110), (316, 88), (334, 58), (344, 30), (352, 6, 1), (352, 36), (344, 66), (326, 98), (298, 122), (268, 134), (240, 138)]))
        # Oreja.
        f.shape(m([(252, 146), (276, 140), (304, 146), (316, 158, 1), (292, 168), (264, 166)]))
        f.line(m([(262, 154), (284, 152), (304, 156)]), light=0.6)
    # Cabeza.
    f.shape([(184, 140), (190, 122), (206, 114), (220, 112), (234, 114), (250, 122), (256, 140), (250, 172), (240, 204), (238, 232), (232, 250), (220, 256), (208, 250), (202, 232), (200, 204), (190, 172)])
    f.lines2([(196, 158), (204, 152), (212, 160), (204, 164), (196, 158)], w=1.3)
    f.shape([(206, 230), (220, 226), (234, 230), (230, 242), (220, 247), (210, 242)])
    f.line([(220, 247), (220, 254)], light=0.7)
    f.lines2([(212, 172), (210, 200), (208, 222)], light=0.6)
    f.line([(220, 120), (214, 138), (220, 158), (226, 138), (220, 120)], light=0.9)
    f.lines2([(200, 124), (206, 138), (204, 148)], light=0.5)
    return f


SERPENT_BODY = [
    (52, 262), (96, 278), (150, 276), (206, 262), (262, 250), (312, 246), (352, 226), (356, 194),
    (318, 178), (262, 180), (204, 182), (148, 176), (110, 152), (118, 120), (162, 106), (216, 108),
    (262, 100), (288, 74), (282, 44),
]


def serpent_fit(p):
    return (CX + (p[0] - CX) * 0.95, 16 + p[1] * 0.94)


def fig_serpent():
    f = Figure(4)
    # Nubes de tormenta detrás.
    f.line([(20, 128), (40, 108), (66, 112), (82, 92), (108, 96)], light=0.35)
    f.line([(336, 128), (362, 112), (388, 122), (412, 106), (430, 116)], light=0.35)
    body = curve(SERPENT_BODY, n=24)
    b = np.array(body)
    n = len(b)
    k = np.linspace(0, 1, n)
    w = 3.0 + 13.5 * np.sin(np.clip(k * 1.15 + 0.04, 0, 1) * np.pi) ** 0.55
    w = np.maximum(w, np.interp(k, [0.5, 0.75], [0.0, 9.5]))  # el cuello no se afina
    d = np.gradient(b, axis=0)
    d /= np.linalg.norm(d, axis=1)[:, None]
    nn = np.stack([-d[:, 1], d[:, 0]], 1)
    f.shape([tuple(p) for p in b + nn * w[:, None]] + [tuple(p) for p in (b - nn * w[:, None])[::-1]], raw=True)
    f.line([tuple(p) for p in b + nn * w[:, None]], raw=True, w=1.3)
    f.line([tuple(p) for p in b - nn * w[:, None]], raw=True, w=1.3)
    # Escamas: arcos que cruzan el cuerpo.
    for i in range(6, n - 8, 5):
        p0 = b[i] + nn[i] * w[i] * 0.92
        p1 = b[i] + d[i] * w[i] * 0.55
        p2 = b[i] - nn[i] * w[i] * 0.92
        f.line([tuple(p0), tuple(p1), tuple(p2)], light=0.5, w=0.8)
    # Aletas de rayo en el lomo.
    for i in range(20, n - 30, 26):
        s = -1 if nn[i][1] > 0 else 1
        base = b[i] + nn[i] * w[i] * s
        tip = base + nn[i] * s * 15 - d[i] * 8
        f.shape([tuple(base + d[i] * 6), tuple(tip) + (1,), tuple(base - d[i] * 6)], light=0.9)
    # Cabeza con cuernos, mandíbula abierta y lengua de rayo.
    f.shape([(266, 58), (262, 38), (272, 20), (294, 12), (322, 16), (352, 28, 1), (326, 34), (308, 40), (330, 48), (342, 58, 1), (314, 62), (296, 66), (280, 70)])
    f.shape([(272, 22), (256, 8), (232, 2, 1), (244, 18), (264, 34)])
    f.shape([(284, 14), (276, -2), (258, -12, 1), (266, 4), (274, 20)])
    f.shape(ellipse(294, 27, 4.5, 3.4), raw=True)
    f.line([(330, 41), (346, 42), (342, 47), (360, 48), (372, 42)], raw=True, w=1.2)
    f.line([(360, 48), (370, 54)], raw=True, w=1.2)
    # Rayos que caen de la cola y del cielo.
    for pts in (
        [(52, 262), (38, 244), (46, 240), (26, 216), (36, 214), (18, 190)],
        [(392, 122), (380, 146), (392, 146), (376, 174), (390, 172), (378, 204)],
        [(58, 114), (50, 134), (60, 134), (48, 160)],
    ):
        f.line(pts, raw=True, w=1.6)
    # Un poco más pequeña y más abajo: los cuernos se salían del lienzo.
    f.shapes = [([serpent_fit(q) for q in pts], light) for pts, light in f.shapes]
    f.strokes = [([serpent_fit(q) for q in pts], w2, light) for pts, w2, light in f.strokes]
    return f


def fig_ship():
    f = Figure(5)
    # Olas de viento.
    for y, a in ((268, 0.8), (280, 0.6), (291, 0.4)):
        f.line([(x, y + 6 * np.sin(x / 19.0 + y)) for x in range(24, 420, 6)], raw=True, light=a)
    # Velas: tres palos, cada vela hinchada hacia la derecha.
    def sail(x, y, w, h, b, light=1.0):
        f.shape([(x - w * 0.5, y, 1), (x, y - 3), (x + w * 0.5, y, 1), (x + w * 0.5 + b * 0.75, y + h * 0.5), (x + w * 0.56, y + h, 1), (x, y + h + 5 + b * 0.2), (x - w * 0.56, y + h, 1), (x - w * 0.5 + b * 0.5, y + h * 0.5)], light=light)
        for k in (-0.25, 0.0, 0.25):
            f.line([(x + w * k, y), (x + w * k + b * 0.62, y + h * 0.5), (x + w * k * 1.1, y + h + 3)], light=0.45)
    for x, top, bot in ((132, 74, 216), (220, 30, 222), (304, 84, 214)):
        f.shape([(x - 2, top, 1), (x + 2, top, 1), (x + 3, bot, 1), (x - 3, bot, 1)], light=0.9)
    sail(132, 92, 56, 40, 15)
    sail(132, 142, 72, 52, 20)
    sail(304, 100, 52, 38, 15)
    sail(304, 148, 66, 48, 20)
    sail(220, 56, 58, 40, 16)
    sail(220, 104, 78, 44, 20)
    sail(220, 156, 92, 50, 24)
    # Gallardetes.
    for x, y, l in ((132, 74, 34), (220, 30, 60), (304, 84, 30)):
        f.shape([(x, y, 1), (x + l * 0.4, y - 7), (x + l * 0.75, y + 2), (x + l * 1.15, y - 4, 1), (x + l * 0.75, y + 8), (x + l * 0.4, y + 2), (x, y + 9, 1)])
    # Bauprés, foque y jarcia.
    f.line([(350, 212), (416, 172)], raw=True, w=2.0)
    f.shape([(410, 175, 1), (366, 160), (326, 104, 1), (346, 170), (352, 206, 1)], light=0.8)
    for a, b in (((132, 76), (84, 214)), ((220, 34), (136, 82)), ((220, 34), (304, 90)), ((304, 88), (408, 176))):
        f.line([a, b], raw=True, light=0.45, w=0.8)
    # Casco: castillo de popa, borda y quilla.
    f.shape([(62, 186, 1), (98, 190), (112, 212), (180, 220), (270, 220), (334, 212), (366, 200, 1), (350, 236), (318, 262), (250, 274), (160, 274), (104, 262), (78, 232)])
    f.line([(74, 212), (112, 228), (190, 236), (270, 236), (350, 220)], light=0.8)
    f.line([(82, 230), (120, 244), (190, 252), (270, 252), (338, 236)], light=0.6)
    for x in range(126, 330, 26):
        f.shape(ellipse(x, 244 - abs(x - 220) * 0.05, 4.2, 4.2), raw=True)
    # Mascarón: cabeza de ave.
    f.shape([(362, 204), (378, 196), (390, 184), (404, 186), (414, 194, 1), (400, 196), (388, 206), (368, 216)])
    # Soplo del viento, arriba a la izquierda.
    for y, l in ((38, 70), (54, 92), (70, 54)):
        f.line([(16, y), (16 + l * 0.6, y - 5), (16 + l, y), (16 + l * 0.98, y - 11), (16 + l * 0.8, y - 10)], light=0.6)
    return f


def fig_turtle():
    f = Figure(6)
    # Aletas traseras y delanteras.
    f.shape([(96, 226), (66, 232), (38, 252), (24, 278, 1), (62, 276), (104, 262), (126, 244)])
    f.shape([(286, 236), (300, 262), (330, 284), (372, 294, 1), (366, 268), (346, 246), (322, 228)])
    f.shape([(176, 246), (166, 272), (176, 294, 1), (204, 282), (222, 256)], light=0.8)
    for pts in ([(80, 240), (56, 258), (40, 270)], [(306, 246), (326, 268), (352, 282)]):
        f.line(pts, light=0.55)
    f.shape([(84, 222), (62, 214), (40, 214, 1), (60, 228), (86, 232)])
    # Cuello y cabeza.
    f.shape([(306, 214), (330, 196), (346, 172), (366, 158), (392, 158), (412, 172), (414, 186), (396, 194), (376, 198), (360, 216), (334, 238), (308, 240)])
    f.shape(ellipse(388, 172, 4.6, 4.6), raw=True)
    f.line([(412, 182), (398, 184), (386, 182)], light=0.8)
    for x, y in ((330, 208), (344, 194), (356, 182)):
        f.line([(x, y), (x + 8, y + 10), (x + 6, y + 20)], light=0.5)
    # Montaña sobre el caparazón, con sus cumbres nevadas y bosque.
    f.shape([(92, 186, 1), (118, 150, 1), (130, 156, 1), (158, 104, 1), (172, 116, 1), (214, 30, 1), (232, 58, 1), (244, 52, 1), (276, 116, 1), (288, 108, 1), (308, 150, 1), (320, 186, 1)], raw=False)
    f.line([(214, 30), (206, 62), (216, 84), (204, 110), (212, 140)], raw=True, light=0.7)
    f.line([(190, 80), (200, 74), (206, 84), (216, 74), (226, 86), (238, 76), (250, 82)], raw=True, light=0.9)
    f.line([(158, 104), (154, 124), (164, 142)], raw=True, light=0.6)
    f.line([(147, 128), (156, 122), (164, 130), (174, 122)], raw=True, light=0.8)
    f.line([(288, 108), (284, 128), (292, 146)], raw=True, light=0.6)
    f.line([(276, 116), (268, 138), (274, 158)], raw=True, light=0.5)
    for x, y, h in ((108, 182, 18), (122, 180, 22), (138, 177, 17), (266, 177, 18), (282, 179, 23), (298, 183, 19)):
        f.shape([(x - 5, y, 1), (x, y - h, 1), (x + 5, y, 1)], light=0.8)
    # Cascada.
    f.line([(236, 130), (238, 160), (234, 196)], light=0.8)
    f.line([(242, 132), (244, 162), (242, 196)], light=0.6)
    # Caparazón.
    f.shape([(70, 218), (82, 192), (118, 174), (200, 166), (288, 174), (324, 194), (336, 220), (314, 236), (270, 252), (200, 258), (132, 250), (92, 236)])
    f.line([(78, 220), (140, 214), (204, 212), (270, 214), (328, 220)], light=0.8)
    f.line([(150, 172), (142, 192), (146, 213)], light=0.6)
    f.line([(204, 168), (204, 212)], light=0.6)
    f.line([(258, 172), (268, 192), (264, 213)], light=0.6)
    for x0, x1 in ((116, 108), (152, 146), (190, 188), (228, 232), (266, 274), (300, 308)):
        f.line([(x0, 212), ((x0 + x1) / 2, 228), (x1, 244 - abs(x0 - 204) * 0.08)], light=0.7)
    return f


def fig_eye():
    f = Figure(7)
    # Rayos alrededor.
    for k in range(24):
        a = 2 * np.pi * k / 24
        r0 = 122 + (6 if k % 2 else 0)
        r1 = 146 if k % 2 == 0 else 134
        ex = 1.42
        c, s = np.cos(a), np.sin(a)
        p0 = np.array((CX + c * r0 * ex, 150 + s * r0 * 0.94))
        p1 = np.array((CX + c * r1 * ex, 150 + s * r1 * 0.94))
        n = np.array((-s, c)) * (4.0 if k % 2 == 0 else 2.0)
        f.shape([tuple(p0 + n) + (1,), tuple(p1) + (1,), tuple(p0 - n) + (1,)], light=0.9)
    # Anillo de runas.
    f.line(ellipse(CX, 150, 118 * 1.42, 118 * 0.94, n=140), raw=True, light=0.7)
    f.line(ellipse(CX, 150, 110 * 1.42, 110 * 0.94, n=140), raw=True, light=0.45)
    # Párpados.
    lid = [(46, 152, 1), (92, 98), (152, 62), (220, 50), (288, 62), (348, 98), (394, 152, 1), (348, 204), (288, 238), (220, 250), (152, 238), (92, 204)]
    f.shape(lid)
    f.line([(66, 134), (110, 84), (164, 54), (220, 42), (276, 54), (330, 84), (374, 134)], light=0.6)
    f.line([(84, 178), (124, 216), (170, 240), (220, 249)], light=0.4)
    # Iris con radios y pupila.
    f.shape(ellipse(CX, 150, 84, 84, n=120), raw=True)
    f.line(ellipse(CX, 150, 76, 76, n=120), raw=True, light=0.6)
    rng = np.random.default_rng(3)
    for k in range(60):
        a = 2 * np.pi * k / 60
        r0, r1 = 34 + rng.random() * 8, 56 + rng.random() * 18
        f.line([(CX + np.cos(a) * r0, 150 + np.sin(a) * r0), (CX + np.cos(a + 0.05) * r1, 150 + np.sin(a + 0.05) * r1)], raw=True, light=0.45, w=0.8)
    f.shape(ellipse(CX, 150, 30, 30, n=80), raw=True, light=1.0)
    return f


def fig_heart():
    f = Figure(8)
    # Raíces y venas que salen del corazón.
    for pts in (
        [(150, 90), (110, 66), (92, 34), (60, 20)], [(120, 74), (84, 78), (52, 64)],
        [(132, 180), (92, 196), (64, 232), (34, 240)], [(98, 194), (74, 188), (44, 200)],
        [(176, 238), (160, 266), (130, 284)],
    ):
        f.line(pts, w=1.6, light=0.7)
        f.line(mir(pts), w=1.6, light=0.7)
    # Esquirlas flotantes.
    for x, y, r in ((74, 128, 11), (48, 152, 6), (88, 158, 7), (100, 252, 8), (140, 36, 8)):
        for sx in (x, 2 * CX - x):
            f.shape([(sx, y - r * 1.5), (sx + r * 0.7, y - r * 0.2), (sx, y + r * 1.4), (sx - r * 0.7, y - r * 0.2)], raw=True)
    # El corazón, tallado en facetas.
    out = [(220, 88), (196, 58), (162, 46), (130, 62), (116, 98), (122, 142), (146, 188), (184, 234), (220, 272)]
    right = [(2 * CX - x, y) for x, y in out[::-1]][1:-1]
    f.shape(out + right, raw=True)
    inner = [(220, 118), (194, 88), (162, 84), (148, 108), (156, 142), (184, 184), (220, 222)]
    f.shape(inner + [(2 * CX - x, y) for x, y in inner[::-1]][1:-1], raw=True)
    for a, b in (((196, 58), (194, 88)), ((162, 46), (162, 84)), ((130, 62), (162, 84)), ((116, 98), (148, 108)), ((122, 142), (156, 142)), ((146, 188), (184, 184)), ((184, 234), (184, 184)), ((162, 46), (194, 88)), ((122, 142), (148, 108)), ((146, 188), (156, 142))):
        f.lines2([a, b], raw=True, light=0.75)
    f.line([(220, 88), (220, 118)], raw=True)
    f.line([(220, 222), (220, 272)], raw=True)
    # Núcleo que late.
    f.shape([(220, 126), (240, 152), (220, 190), (200, 152)], raw=True)
    f.line([(200, 152), (240, 152)], raw=True, light=0.7)
    # Corona de luz.
    for k in range(-4, 5):
        a = np.radians(-90 + k * 17)
        r1 = 62 if k % 2 == 0 else 48
        f.line([(CX + np.cos(a) * 34, 78 + np.sin(a) * 34), (CX + np.cos(a) * r1, 78 + np.sin(a) * r1)], raw=True, light=0.8, w=1.4)
    return f


def fig_owl():
    f = Figure(9)
    # Alas abiertas: plumas en tres filas.
    prim = [(34, 214, 18), (16, 184, 18), (8, 150, 18), (10, 114, 18), (22, 80, 17), (44, 52, 16)]
    sec = [(86, 216, 16), (66, 192, 16), (56, 164, 16), (56, 134, 16), (66, 106, 15)]
    for side in (0, 1):
        def m(t):
            return (2 * CX - t[0],) + tuple(t[1:]) if side else t
        feather_fan(f, m((156, 138)), [m(t) for t in prim], 18, 0.95)
        feather_fan(f, m((168, 146)), [m(t) for t in sec], 16, 0.8)
        f.shape([m(t) for t in [(188, 120), (156, 104), (120, 92), (92, 78), (66, 66, 1), (82, 100), (100, 128), (128, 152), (160, 172), (184, 178)]])
        for k in range(5):
            f.line([m((100 + k * 17, 92 + k * 6)), m((106 + k * 17, 112 + k * 7)), m((120 + k * 15, 124 + k * 9))], light=0.5)
    # Cola.
    feather_fan(f, (220, 222), [(180, 286, 13), (260, 286, 13), (200, 294, 14), (240, 294, 14), (220, 298, 14)], 13, 0.8)
    # Cuerpo con plumas en escama.
    f.shape([(180, 112), (172, 150), (176, 194), (194, 232), (220, 248), (246, 232), (264, 194), (268, 150), (260, 112)])
    for r, y in enumerate(range(142, 232, 13)):
        half = 36 - abs(y - 172) * 0.32
        n = 5 - (r % 2)
        for k in range(n):
            x = CX + (k - (n - 1) / 2) * (half * 2 / 5)
            f.line([(x - 6, y - 3), (x, y + 6), (x + 6, y - 3)], light=0.6)
    # Garras.
    f.lines2([(202, 240), (198, 254), (190, 260)], w=1.4)
    f.lines2([(202, 240), (204, 256), (202, 264)], w=1.4)
    # Cabeza con penachos.
    f.shape([(172, 100), (170, 76), (166, 50), (158, 28, 1), (184, 42), (204, 48), (220, 50), (236, 48), (256, 42), (282, 28, 1), (274, 50), (270, 76), (268, 100), (248, 122), (220, 130), (192, 122)])
    for x in (198, 242):
        f.shape(ellipse(x, 84, 21, 22), raw=True)
        for k in range(16):
            a = 2 * np.pi * k / 16
            f.line([(x + np.cos(a) * 14, 84 + np.sin(a) * 14), (x + np.cos(a) * 19, 84 + np.sin(a) * 20)], raw=True, light=0.5)
        f.shape(ellipse(x, 84, 11, 11), raw=True)
        f.shape(ellipse(x, 84, 5, 5), raw=True)
    f.shape([(213, 92), (220, 88), (227, 92), (220, 112, 1)])
    f.line([(180, 60), (200, 58), (220, 76), (240, 58), (260, 60)], light=0.9)
    return f


FIGURES = {
    "mage": fig_mage, "phoenix": fig_phoenix, "stag": fig_stag, "serpent": fig_serpent,
    "ship": fig_ship, "turtle": fig_turtle, "eye": fig_eye, "heart": fig_heart, "owl": fig_owl,
}


def save_figures(preview: Path | None, only: str) -> None:
    for name, make in FIGURES.items():
        if only and name != only:
            continue
        rgb = make().render()
        # Se apaga hacia los bordes del lienzo.
        yy, xx = np.mgrid[0:rgb.shape[0], 0:rgb.shape[1]].astype(np.float32)
        e = np.minimum.reduce([xx, yy, rgb.shape[1] - 1 - xx, rgb.shape[0] - 1 - yy]) / (6 * SCALE)
        rgb *= np.clip(e, 0, 1)[..., None]
        im = Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8))
        if preview:
            im.save(preview / f"figure_{name}.png")
        else:
            im.save(OUT / f"figure_{name}.webp", quality=88, method=4)
        print("figure", name)


# --- Nebulosa -------------------------------------------------------------------------------


def lattice(rng, n=32):
    return rng.random((n, n, n)).astype(np.float32)


def noise3(lat, p):
    """Ruido de valor suave y periódico en los puntos `p` (3 x N)."""
    q = p - np.floor(p)
    q = np.floor(p) + q * q * (3 - 2 * q)
    return ndi.map_coordinates(lat, q % lat.shape[0], order=1, mode="grid-wrap", prefilter=False)


def fbm(rng, p, octaves, gain=0.5):
    out = np.zeros(p.shape[1], np.float32)
    amp, total = 1.0, 0.0
    for _ in range(octaves):
        out += noise3(lattice(rng), p + rng.random(3)[:, None] * 32) * amp
        total += amp
        amp *= gain
        p = p * 2.03
    return out / total


def nebula(w: int) -> np.ndarray:
    h = w // 2
    rng = np.random.default_rng(20)
    lon = (np.arange(w, dtype=np.float32) + 0.5) / w * 2 * np.pi
    lat = np.pi / 2 - (np.arange(h, dtype=np.float32) + 0.5) / h * np.pi
    lo, la = np.meshgrid(lon, lat)
    d = np.stack([np.sin(lo) * np.cos(la), np.sin(la), np.cos(lo) * np.cos(la)]).reshape(3, -1)
    # Deformación del dominio: remolinos y filamentos en vez de manchas.
    warp = np.stack([fbm(rng, d * 2.2, 4) for _ in range(3)]) - 0.5
    q = d * 2.6 + warp * 2.6
    clouds = fbm(rng, q, 7, 0.55).reshape(h, w)
    fine = fbm(rng, q * 2.4 + warp * 1.5, 6, 0.58).reshape(h, w)
    ridge = 1 - np.abs(fbm(rng, q * 1.5 + 9, 6, 0.55).reshape(h, w) * 2 - 1)
    # Vía Láctea: una banda que ondula alrededor del anillo de constelaciones.
    mid = 0.10 * np.sin(lo * 2 + 0.6) + 0.07 * np.sin(lo * 5 + 2.0)
    band = np.exp(-(((la - mid) / 0.42) ** 2))
    wide = np.exp(-(((la - mid) / 0.95) ** 2))
    c1 = np.clip((clouds - 0.40) / 0.30, 0, 1)
    c2 = np.clip((fine - 0.42) / 0.30, 0, 1)
    fil = np.clip((ridge - 0.80) / 0.20, 0, 1) ** 1.6
    dark = np.clip((fbm(rng, q * 1.1 + 5, 6, 0.6).reshape(h, w) - 0.50) / 0.14, 0, 1)
    # Color de cada constelación según su sitio en el anillo.
    a = np.zeros((h, w, 3), np.float32)
    b = np.zeros_like(a)
    tot = np.zeros((h, w), np.float32)
    n = len(PAGES_RING)
    wob = (clouds - 0.5) * 0.9
    for i, (_name, ca, cb) in enumerate(PAGES_RING):
        dl = (lo + wob - i * 2 * np.pi / n + np.pi) % (2 * np.pi) - np.pi
        k = np.exp(-((dl / 0.36) ** 2)) + 1e-4
        a += k[..., None] * np.array(ca, np.float32)
        b += k[..., None] * np.array(cb, np.float32)
        tot += k
    a /= tot[..., None]
    b /= tot[..., None]
    base_top = np.array([0.010, 0.014, 0.050], np.float32)
    base_mid = np.array([0.030, 0.034, 0.115], np.float32)
    img = base_top + (base_mid - base_top) * wide[..., None]
    img = img + b * ((c1 * 0.30 + c1 * c2 * 0.32) * (0.25 + 0.75 * wide))[..., None]
    img = img + a * ((c1 ** 2 * c2 * 0.72 + fil * c1 * 0.38) * (0.12 + 0.88 * band))[..., None]
    core = c1 ** 2 * c2 ** 2 * band
    img = img + np.array([1.0, 0.92, 0.86], np.float32) * (core * 0.2)[..., None]
    img *= (1 - 0.72 * dark * (0.35 + 0.65 * band))[..., None]
    # Polvo de estrellas muy fino (las estrellas de verdad las pone el juego).
    grain = rng.random((h, w)).astype(np.float32)
    dust = np.clip((grain - 0.9965) / 0.0035, 0, 1) ** 2 * (0.25 + 0.75 * band)
    img += dust[..., None] * np.array([0.7, 0.8, 1.0], np.float32) * 0.6
    return np.clip(1 - np.exp(-img * 1.55), 0, 1)


def save_nebula(preview: Path | None, scale: float) -> None:
    img = nebula(int(4096 * scale))
    im = Image.fromarray((img ** (1 / 1.35) * 255 + 0.5).astype(np.uint8))
    im.save(preview / "nebula.png") if preview else im.save(OUT / "nebula.webp", quality=90, method=4)
    print("nebula", im.size)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--preview", type=Path)
    ap.add_argument("--scale", type=float, default=1.0)
    args = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    if args.only in ("", "nebula"):
        save_nebula(args.preview, args.scale)
    if args.only != "nebula":
        save_figures(args.preview, "" if args.only in ("", "figures") else args.only)


if __name__ == "__main__":
    main()
