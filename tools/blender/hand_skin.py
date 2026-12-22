"""Textura de la piel: máscaras dibujadas sobre la posición de reposo de la mano.

R = rayas y pliegues, G = rubor (nudillos y yemas), B = sello arcano que brilla con la carga.
Mitad izquierda, palma; mitad derecha, dorso (`hand_model.tex_uv`).
"""

import math

from mathutils import Vector
from PIL import Image, ImageChops, ImageDraw, ImageFilter

from hand_model import tex_uv

SIZE = (1024, 768)
SS = 3


def paint(j):
    w, h = SIZE[0] * SS, SIZE[1] * SS
    lines, blush, sigil = (Image.new("L", (w, h)) for _ in range(3))
    dl, db, ds = (ImageDraw.Draw(im) for im in (lines, blush, sigil))
    mm = w / 2 / 160  # píxeles por milímetro

    def px(x, z, back):
        u, v = tex_uv(x, z, back)
        return u * w, (1 - v) * h

    def stroke(d, pts, back, wide, ink=255):
        q = [px(x, z, back) for x, z in pts]
        d.line(q, fill=ink, width=max(1, round(wide * mm)), joint="curve")
        r = wide * mm / 2
        for x, y in (q[0], q[-1]):
            d.ellipse((x - r, y - r, x + r, y + r), fill=ink)

    def curve(pts, n=24):
        """Catmull-Rom por los puntos, en milímetros."""
        p = [pts[0], *pts, pts[-1]]
        out = []
        for i in range(1, len(p) - 2):
            for k in range(n):
                t = k / n
                out.append(tuple(
                    0.0005 * (2 * p[i][a] + (p[i + 1][a] - p[i - 1][a]) * t
                              + (2 * p[i - 1][a] - 5 * p[i][a] + 4 * p[i + 1][a] - p[i + 2][a]) * t * t
                              + (3 * p[i][a] - p[i - 1][a] - 3 * p[i + 1][a] + p[i + 2][a]) * t ** 3)
                    for a in (0, 1)))
        return out + [(pts[-1][0] / 1000, pts[-1][1] / 1000)]

    def ring(d, c, r, back, wide, a0=0, a1=360):
        stroke(d, [(c[0] + r * math.cos(math.radians(a)), c[1] + r * math.sin(math.radians(a)))
                   for a in range(a0, a1 + 1, 4)], back, wide)

    # Rayas de la palma.
    for line in ([(-32, 66), (-19, 62), (-9, 48), (-7, 30), (-12, 14)], [(-31, 70), (-12, 67), (8, 56), (20, 42)],
                 [(-10, 88), (2, 80), (18, 74), (32, 68)]):
        stroke(dl, curve(line), False, 0.9, 200)
    for name, pts in j.items():
        first = 1
        for i in range(first, len(pts) - 1):
            axis = (pts[i + 1] - pts[i - 1]).normalized()
            side = Vector((axis.z, 0, -axis.x))
            c = pts[i]
            reach = 0.0085
            # Pliegue por dentro y arruguitas por fuera del nudillo.
            if i > first or name == "thumb":
                a, b = c - side * reach, c + side * reach
                stroke(dl, [(a.x, a.z), (b.x, b.z)], False, 0.7, 170)
                for off in (-0.0018, 0.0002, 0.0022):
                    q = c + axis * off
                    a, b = q - side * 0.0042, q + side * 0.0042
                    stroke(dl, [(a.x, a.z), (b.x, b.z)], True, 0.45, 110)
            x, y = px(c.x, c.z, True)
            r = 7 * mm
            db.ellipse((x - r, y - r, x + r, y + r), fill=150)
        for back in (False, True):
            tip = pts[-1] - (pts[-1] - pts[-2]).normalized() * 0.006
            x, y = px(tip.x, tip.z, back)
            r = 9 * mm
            db.ellipse((x - r, y - r, x + r, y + r), fill=210)
    # Sello del dorso: círculo con el Cristal Madre y una vena por dedo hasta la uña.
    c = (-0.003, 0.052)
    ring(ds, c, 0.0205, True, 2.2)
    ring(ds, c, 0.0165, True, 1.2)
    for turn in (0, 45):
        stroke(ds, [(c[0] + 0.0165 * math.cos(math.radians(turn + 90 * k)),
                     c[1] + 0.0165 * math.sin(math.radians(turn + 90 * k))) for k in range(5)], True, 1.2)
    # El Cristal Madre en el centro.
    gem = [(0, 0.0098), (0.0048, 0.002), (0, -0.0088), (-0.0048, 0.002)]
    ds.polygon([px(c[0] + x, c[1] + z, True) for x, z in gem], fill=255)
    for f in ("index", "middle", "ring", "pinky"):
        p = j[f]
        a = Vector((p[1].x - c[0], 0, p[1].z - c[1])).normalized()
        start = (c[0] + a.x * 0.0205, c[1] + a.z * 0.0205)
        end = p[4] - (p[4] - p[3]).normalized() * 0.021
        stroke(ds, [start, (p[1].x, p[1].z), (p[2].x, p[2].z), (p[3].x, p[3].z), (end.x, end.z)], True, 2.0)
        for q in (p[1], p[2]):
            x, y = px(q.x, q.z, True)
            r = 2.4 * mm
            ds.polygon([(x, y - r * 1.4), (x + r, y), (x, y + r * 1.4), (x - r, y)], fill=255)
    stroke(ds, [(c[0], c[1] - 0.0205), (c[0], -0.02)], True, 2.0)
    # Sello de la palma: dos aros, marcas y una línea a cada yema.
    c = (0.0, 0.05)
    ring(ds, c, 0.0185, False, 2.1)
    ring(ds, c, 0.0085, False, 1.5)
    for k in range(8):
        a = math.radians(22.5 + 45 * k)
        r0, r1 = (0.0085, 0.0185) if k % 2 else (0.012, 0.0155)
        stroke(ds, [(c[0] + r0 * math.cos(a), c[1] + r0 * math.sin(a)), (c[0] + r1 * math.cos(a), c[1] + r1 * math.sin(a))],
               False, 1.5)
    for f in ("index", "middle", "ring", "pinky"):
        p = j[f]
        a = Vector((p[1].x - c[0], 0, p[1].z - c[1])).normalized()
        end = p[4] - (p[4] - p[3]).normalized() * 0.010
        stroke(ds, [(c[0] + a.x * 0.0185, c[1] + a.z * 0.0185), (p[1].x, p[1].z), (p[2].x, p[2].z),
                    (p[3].x, p[3].z), (end.x, end.z)], False, 1.5)
        x, y = px(end.x, end.z, False)
        r = 2.6 * mm
        ds.ellipse((x - r, y - r, x + r, y + r), fill=255)
    blush = blush.filter(ImageFilter.GaussianBlur(3.2 * mm))
    lines = ImageChops.lighter(lines.filter(ImageFilter.GaussianBlur(0.25 * mm)),
                               lines.filter(ImageFilter.GaussianBlur(1.2 * mm)).point(lambda v: v // 2))
    return Image.merge("RGB", [im.resize(SIZE, Image.LANCZOS) for im in (lines, blush, sigil)])
