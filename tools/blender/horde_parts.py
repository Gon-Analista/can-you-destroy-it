"""Piezas con las que se montan los de la horda: cuernos, colmillos, orejas, alas, correas, manos.

Las usan `horde_small.py` y `horde_bosses.py`. Todo en unidades del bicho (alto ~ 1), con el frente
en -Z y la derecha del bicho en +X.
"""

import math

import numpy as np

import critters as C
from forge import box, hoop, place, rot
from kit import (
    ROOT, Geo, ball, dark, facet, light, mix, rgb, spline, sstep, tube,
)

DATA = ROOT / "game/data/defense/critters"
OUT = ROOT / "game/defense/models/horde"
ICONS = ROOT / "game/defense/icons"

IRON, IRON_L, IRON_D = rgb("#6d7690"), rgb("#aab6cc"), rgb("#3d4258")
GOLD, GOLD_L = rgb("#e2a02e"), rgb("#ffd86a")
WOOD, WOOD_L, WOOD_D = rgb("#7d4f2e"), rgb("#b07a45"), rgb("#4c2f22")
LEATHER, LEATHER_L = rgb("#5b3626"), rgb("#8a5636")
HORN, HORN_D = rgb("#f0dfb6"), rgb("#9a7650")
STONE, STONE_L, STONE_D = rgb("#8f8a9c"), rgb("#bdb8c4"), rgb("#5a5668")
EMBER, EMBER_L = rgb("#ff7a1f"), rgb("#ffe27a")
ACID, ACID_L = rgb("#a8e01f"), rgb("#f2ff8a")
RUBY, SAPPHIRE = rgb("#e0304a"), rgb("#3f8fe8")
Y3 = np.array([0.0, 1.0, 0.0])


# --- Piezas ----------------------------------------------------------------------------------


def horn(pts, radii, rings=6, n=18, sides=9, base=HORN_D, tip=HORN, bump=0.12) -> Geo:
    """Cuerno con anillos marcados, oscuro en la raíz y claro en la punta."""
    t = tube(pts, radii, n, sides)
    wave = 0.5 + 0.5 * np.cos(t.along * math.tau * rings)
    ctr = spline(np.array(pts, float), n)
    idx = np.clip((t.along * (n - 1)).round().astype(int), 0, n - 1)
    t.v = ctr[idx] + (t.v - ctr[idx]) * (1 + bump * wave * (1 - t.along))[:, None]
    c = mix(mix(base, tip, sstep(0.0, 0.8, t.along)), dark(base, 0.35), 0.5 * (1 - wave) * (1 - t.along * 0.7))
    return facet(t.paint(c, 0.25))


def tusk(at, w, ln, lean=(0, 0, -0.02), color=C.TOOTH) -> Geo:
    """Colmillo que sube desde el labio de abajo."""
    at, lean = np.asarray(at, float), np.asarray(lean, float)
    t = tube([at - (0, ln * 0.2, 0), at + Y3 * ln * 0.45 + lean, at + Y3 * ln + lean * 0.4],
             [w, w * 0.85, w * 0.12], 7, 8)
    return t.paint(mix(dark(color, 0.25), color, sstep(0, 0.5, t.along)), 0.9)


def ear(at, tip, w, skin, inner, sway=0.5, flat=0.3) -> list:
    """Oreja en punta con su hueco por delante."""
    at, tip = np.asarray(at, float), np.asarray(tip, float)
    mid = at * 0.45 + tip * 0.55 + (0, 0.035, 0)
    hint = np.array([0.0, 0.0, 1.0])
    out = tube([at, mid, tip], [w * 0.75, w, w * 0.08], 9, 9, flat, hint=hint)
    out = facet(out.paint(mix(skin, dark(skin, 0.18), out.along), 0.0, out.along * sway))
    f = np.array([0, 0, -w * flat * 0.75])
    inn = tube([at * 0.85 + mid * 0.15 + f, mid + f, mid * 0.25 + tip * 0.75 + f * 0.6],
               [w * 0.35, w * 0.62, w * 0.06], 7, 7, flat * 0.7, hint=hint)
    return [out, facet(inn.paint(inner, 0.0, inn.along * sway))]


def rock(at, r, color, rng, squash=(1, 1, 1)) -> Geo:
    """Pedrusco de caras vivas."""
    b = ball((0, 0, 0), 1.0, 5, 7)
    b.v = b.v * rng.uniform(0.82, 1.14, (len(b.v), 1)) * np.asarray(squash) * r
    g = facet(place(b, at, rot(*rng.uniform(-40, 40, 3))))
    up = 0.5 + 0.5 * (g.n @ np.array([-0.3, 0.9, -0.3]))
    return g.paint(mix(dark(color, 0.3), light(color, 0.28), up), 0.05)


def rivets(points, r=0.018, color=GOLD) -> list:
    return [ball(p, r, 4, 7).paint(color, 0.8) for p in points]


def strap(y, rx, rz, w, color, buckle=True) -> list:
    """Cinturón que rodea la barriga, con su hebilla."""
    g = hoop(1.0, 0.045, color, sides=26, sec=6, height=w)
    g.v = g.v * np.array([rx, 1.0, rz]) + (0, y, 0)
    out = [g]
    if buckle:
        out.append(box((0, y, -rz - 0.035), (0.15, w * 2.6, 0.035), GOLD, 0.012, gloss=0.8))
        out.append(box((0, y, -rz - 0.055), (0.08, w * 1.4, 0.02), LEATHER, 0.005))
    return out


def skin_grade(g, d, y0, y1, belly=None):
    """Oscuro abajo, claro arriba y la barriga de su color: `belly` = (y, rx, ry)."""
    y = g.v[:, 1]
    c = mix(dark(d["body_color"], 0.28), d["body_color"], sstep(y0, y0 + (y1 - y0) * 0.45, y))
    c = mix(c, light(d["body_color"], 0.25), sstep(y0 + (y1 - y0) * 0.6, y1, y))
    if belly:
        by, rx, ry = belly
        k = 1 - sstep(0.7, 1.0, np.hypot(g.v[:, 0] / rx, (y - by) / ry))
        c = mix(c, d["belly_color"], k * sstep(0.06, 0.16, -g.v[:, 2]))
    return c
