"""Piezas que se repiten en varios iconos y la paleta común."""
import numpy as np

from kit import (
    F, Mat, Scene, Shape, ball, box, crystal, cut, disc, join, lathe, mix, noise, poly, puff, ramp, rgb, rock, spline,
    sstep, tone, torus, tube,
)

GOLD = Mat("#f2ab2e", 0.8, 30, metal=0.9, shade="#6d2f1c")
GOLD_SOFT = Mat("#ffc64d", 0.6, 30, metal=0.5, shade="#8c4420")
IRON = Mat("#8c97b8", 0.7, 30, metal=0.8, shade="#2b2b4e")
DARK_IRON = Mat("#4d5478", 0.6, 30, metal=0.7, shade="#1c1938")
WOOD = Mat("#9a6036", 0.15, 20)
LEATHER = Mat("#a5623a", 0.25, 18)
STONE = Mat("#a7a3b8", 0.12, 14)
PAPER = Mat("#f7e6bf", 0.1, 12, shade="#a9764f")
WHITE = Mat("#f4f6ff", 0.4, 30, shade="#7f86c4")
FIRE = {"spark": ("#ffe27a", "#ff8a24", "#e8361c"), "blue": ("#e6fbff", "#5fc4ff", "#2a5ce0"),
        "pink": ("#ffe3fb", "#ff7ad9", "#a02ed0"), "red": ("#ffd27a", "#ff4a2a", "#a3123a")}
ELEMENT = {"spark": "#ff7a2a", "frost": "#6fd0ff", "bolt": "#ffd83a", "wind": "#7ff0c0", "earth": "#c98a4a", "arcane": "#b070ff"}

FLAME = [(0.06, 1.0), (0.10, 0.62), (0.40, 0.30), (0.44, 0.52), (0.66, 0.02), (0.60, -0.48), (0.28, -0.84), (-0.16, -0.88),
         (-0.55, -0.62), (-0.68, -0.14), (-0.52, 0.26), (-0.40, 0.02), (-0.26, 0.42)]
FLAME_IN = [(0.02, 0.34), (0.16, 0.02), (0.34, -0.24), (0.28, -0.62), (0.0, -0.78), (-0.28, -0.62), (-0.34, -0.28), (-0.14, -0.04)]
DROP = [(0.0, 1.0), (0.16, 0.56), (0.46, 0.08), (0.56, -0.36), (0.36, -0.76), (0.0, -0.92), (-0.36, -0.76), (-0.56, -0.36),
        (-0.46, 0.08), (-0.16, 0.56)]
HEART = [(0.0, 0.42), (0.26, 0.74), (0.64, 0.74), (0.88, 0.40), (0.78, -0.06), (0.42, -0.46), (0.0, -0.86), (-0.42, -0.46),
         (-0.78, -0.06), (-0.88, 0.40), (-0.64, 0.74), (-0.26, 0.74)]
BOLT = [(0.20, 1.0), (-0.52, -0.02), (-0.10, -0.02), (-0.30, -1.0), (0.54, 0.22), (0.10, 0.22), (0.52, 1.0)]


def pts(p, s=1.0, x=0.0, y=0.0, flip=False):
    a = np.asarray(p, F) * s
    if flip:
        a = a * [-1, 1]
    return a + [x, y]


def star_pts(n=5, out=1.0, inn=0.45, turn=0.0):
    a = np.radians(90 + turn) + np.arange(2 * n) * np.pi / n
    r = np.where(np.arange(2 * n) % 2 == 0, out, inn)
    return np.stack([np.cos(a) * r, np.sin(a) * r], 1)


def ring_pts(n, r, turn=0.0):
    a = np.radians(90 + turn) - np.arange(n) * 2 * np.pi / n
    return np.stack([np.cos(a) * r, np.sin(a) * r], 1)


def flame(s, size=1.0, x=0.0, y=0.0, z=0.0, kind="spark", halo=0.75, flip=False):
    """Llama hinchada con otra más clara dentro."""
    hot, mid, low = FIRE[kind]
    k = -1 if flip else 1
    s.add(puff(np.asarray(FLAME) * [k, 1], 0.34, 0.34).size(size).at(x, y, z),
          Mat(ramp(("y", y - 0.9 * size, y + 0.9 * size), tone(rgb(low), -0.05), low, mid, mid), 0.15, 20, glow=0.5, halo=halo))
    s.add(puff(np.asarray(FLAME_IN) * [k, 1], 0.26, 0.26).size(size).at(x, y - 0.04 * size, z + 0.17 * size),
          Mat(ramp(("y", y - 0.8 * size, y + 0.35 * size), hot, hot, mid), 0.1, 20, glow=0.8, halo=halo, line=False))


def drop(s, size=1.0, x=0.0, y=0.0, z=0.0, colors=("#ffd0f6", "#ff6fd4", "#a92fc8"), halo=0.35, roll=0.0):
    top, mid, low = colors
    s.add(puff(DROP, 0.5, 0.5).turn(roll=roll).size(size).at(x, y, z),
          Mat(ramp(("y", y - 0.9 * size, y + 0.9 * size), low, mid, mid, top), 0.95, 26, glow=0.18, glass=0.8, halo=halo))
    s.add(ball(0.09, 0.19, 0.05).turn(roll=-28).size(size).at(x - 0.24 * size, y - 0.12 * size, z + 0.43 * size),
          Mat("#ffffff", 0, glow=1.0, halo=0, line=False))


def shard(s, size=1.0, x=0.0, y=0.0, z=0.0, roll=0.0, color="#62c4f2", w=0.34, spin=12.0, halo=0.25, up=0.95, down=0.75, tip=0.6):
    s.add(crystal(w, up, down, 6, tip, 0.45, spin).turn(pitch=14, roll=roll).size(size).at(x, y, z),
          Mat(color, 0.9, 16, glass=0.75, glow=0.12, halo=halo))


def arrows_up(s, x=0.0, y=0.0, z=0.4, size=1.0, mat=None, n=2):
    """Galones hacia arriba: potencia."""
    v = [(0, 0.42), (0.52, -0.06), (0.52, -0.36), (0, 0.10), (-0.52, -0.36), (-0.52, -0.06)]
    for k in range(n):
        s.add(poly(v, 0.12, 0.05).size(size).at(x, y + (k * 0.42 - 0.21 * (n - 1)) * size, z), mat or GOLD)


def sparkle(s, x, y, z=0.4, size=0.2, color="#ffffff", halo=0.5):
    s.add(poly(star_pts(4, 1, 0.24), 0.16, 0.05).size(size).at(x, y, z), Mat(color, 0.2, glow=0.9, halo=halo))


def swirl(turns=1.6, r0=0.95, r1=0.12, start=90, n=26, squash=1.0, way=1):
    """Espiral de fuera a dentro, de frente."""
    t = np.linspace(0, 1, n)
    a = np.radians(start) + way * t * turns * 2 * np.pi
    r = r0 + (r1 - r0) * t
    return np.stack([np.cos(a) * r, np.sin(a) * r * squash, np.zeros(n)], 1)
