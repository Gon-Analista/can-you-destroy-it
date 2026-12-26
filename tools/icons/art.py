"""Los iconos, uno por función. Se dibujan con `build.py`."""
from pieces import *  # noqa: F403

ICONS = {}
ICE = Mat("#9fe3ff", 0.9, 18, glass=0.6, glow=0.15, halo=0.3, shade="#2f56b8")
DARK = Mat("#2a1d4a", 0.3, 20)


def icon(*names, **kw):
    def deco(f):
        for n in names or (f.__name__,):
            ICONS[n] = (f, kw)
        return f

    return deco


# --- Elementos y constelaciones -------------------------------------------------------------


def snow(s, size=1.0, x=0.0, y=0.0, z=0.0):
    arm = tube([(0, 0), (0, 0.92)], 0.115, smooth=False)
    arm |= tube([(0, 0.44), (0.28, 0.74)], 0.09, smooth=False) | tube([(0, 0.44), (-0.28, 0.74)], 0.09, smooth=False)
    s.add(join([arm.turn(roll=60 * k) for k in range(6)]).size(size).at(x, y, z), ICE)
    s.add(crystal(0.27, 0.27, 0.27, 6, 1, 1).turn(pitch=90).size(size).at(x, y, z), Mat("#e8fbff", 1, 14, glass=0.5, glow=0.3, halo=0.4))


def bolt(s, size=1.0, x=0.0, y=0.0, z=0.0, roll=-8, halo=0.7):
    s.add(poly(BOLT, 0.2, 0.03, bevel=0.14).turn(yaw=-14, pitch=8, roll=roll).size(size).at(x, y, z),
          Mat(ramp(("y", y - size, y + size), "#ff9a1f", "#ffc928", "#fff07a"), 0.7, 20, glow=0.4, halo=halo, shade="#c4521a"))


def gust(s, size=1.0, x=0.0, y=0.0, z=0.0):
    air = Mat(ramp(("x", x - size, x + size), "#38b8a4", "#7ff0cc", "#e6fff4"), 0.5, 18, glow=0.3, halo=0.35, shade="#1d6f86")
    for q, r in (
        ([(-0.95, 0.24), (-0.2, 0.26), (0.38, 0.30), (0.62, 0.56), (0.42, 0.86), (0.14, 0.76), (0.18, 0.56)], (0.03, 0.10, 0.13, 0.13, 0.12, 0.10, 0.07)),
        ([(-0.80, -0.08), (0.0, -0.06), (0.66, -0.04), (0.92, 0.14), (0.84, 0.36), (0.66, 0.32)], (0.03, 0.10, 0.13, 0.12, 0.10, 0.07)),
        ([(-0.95, -0.38), (-0.2, -0.38), (0.30, -0.40), (0.56, -0.62), (0.38, -0.90), (0.12, -0.82), (0.14, -0.64)], (0.03, 0.10, 0.13, 0.13, 0.12, 0.10, 0.07)),
    ):
        s.add(tube(q, r, 7).size(size).at(x, y, z), air)


def earth(s, size=1.0, x=0.0, y=0.0, z=0.0):
    """Peñasco con vetas encendidas y brotes de cristal."""
    s.add(rock(0.86, 0.66, 0.6, 11, 18).size(size).at(x, y - 0.22 * size, z), Mat("#b57d4c", 0.15, 12, shade="#4a2740"))
    s.add(rock(0.42, 0.46, 0.4, 4, 14).turn(roll=14).size(size).at(x - 0.30 * size, y + 0.42 * size, z + 0.05), Mat("#d3a065", 0.15, 12, shade="#5a2f44"))
    s.add(rock(0.30, 0.34, 0.3, 9, 13).turn(roll=-16).size(size).at(x + 0.34 * size, y + 0.38 * size, z + 0.12), Mat("#c08a55", 0.15, 12, shade="#4f2a42"))
    crack = tube([(-0.42, 0.16), (-0.20, -0.10), (-0.26, -0.34), (0.05, -0.52)], (0.02, 0.06, 0.05, 0.015), smooth=False)
    crack |= tube([(-0.20, -0.10), (0.14, -0.06), (0.36, -0.28)], (0.05, 0.05, 0.015), smooth=False)
    s.add(crack.at(0, 0, 0.60).size(size).at(x, y, z), Mat("#ffb14a", 0, glow=1, halo=0.8))


def arcane(s, size=1.0, x=0.0, y=0.0, z=0.0, iris="#b56bff", ring="#d9a6ff", halo=0.7):
    """Ojo arcano: anillo, iris y pupila de estrella."""
    s.add(torus(0.84, 0.11).size(size).at(x, y, z), Mat(ring, 0.8, 20, glow=0.35, halo=halo, shade="#5a2aa8"))
    for q in ring_pts(4, 0.84, 45):
        s.add(ball(0.17).size(size).at(x + q[0] * size, y + q[1] * size, z + 0.04), GOLD)
    s.add(ball(0.56, 0.56, 0.42).size(size).at(x, y, z), Mat(ramp((lambda p: np.hypot(p[..., 0] - x, p[..., 1] - y), 0, 0.56 * size),
          "#ffe6ff", iris, tone(rgb(iris), -0.35)), 0.9, 24, glass=0.4, glow=0.35, halo=halo))
    s.add(poly(star_pts(4, 0.42, 0.13), 0.06, 0.02).size(size).at(x, y, z + 0.42 * size), Mat("#fff6ff", 0, glow=1, halo=halo))


@icon()
def element_spark(s):
    flame(s)


@icon()
def element_frost(s):
    snow(s)


@icon()
def element_bolt(s):
    bolt(s)


@icon()
def element_wind(s):
    gust(s)


@icon()
def element_earth(s):
    earth(s)


@icon()
def element_arcane(s):
    arcane(s)


@icon()
def page_mage(s):
    """Sombrero de mago."""
    felt = Mat("#6a4ad8", 0.15, 14, shade="#2a1a70")
    s.add(ball(1.0, 0.24, 0.62).turn(pitch=8).at(0, -0.62, 0), felt)
    s.add(tube([(0, -0.6, 0), (0.02, -0.1, 0), (0.0, 0.38, 0), (0.22, 0.78, 0), (0.60, 0.80, 0.1)], (0.60, 0.46, 0.29, 0.17, 0.05), 6), felt)
    s.add((torus(0.555, 0.09).turn(pitch=80).at(0, -0.44, 0)), GOLD)
    s.add(poly(star_pts(5, 0.24, 0.11), 0.07, 0.03).at(-0.02, -0.02, 0.44), Mat("#ffe27a", 0.5, glow=0.7, halo=0.6))
    sparkle(s, 0.74, 0.62, 0.3, 0.2, "#fff2b0", 0.8)


def tear(s, size=1.0, x=0.0, y=0.0, z=0.0, roll=0.0):
    drop(s, size, x, y, z, ("#fbe6ff", "#b877ff", "#5a2ad0"), 0.6, roll)


@icon("page_core", "tear")
def _tear(s):
    tear(s)
    s.add(poly(star_pts(4, 0.30, 0.09), 0.05, 0.02).at(0.02, -0.34, 0.52), Mat("#ffffff", 0, glow=1, halo=0.8, line=False))


def owl(s, body="#8fb8ff", belly="#eaf3ff", eye="#ffd45a", halo=0.2):
    b = Mat(body, 0.25, 16, glow=0.1, halo=halo)
    s.add(ball(0.74, 0.80, 0.55).at(0, -0.08, 0).melt(ball(0.66, 0.46, 0.5).at(0, 0.26, 0), 0.2), b)
    for k in (-1, 1):
        s.add(tube([(k * 0.36, 0.52, 0), (k * 0.62, 0.98, 0)], (0.24, 0.03), smooth=False), b)
        s.add(ball(0.20, 0.50, 0.3).turn(roll=k * 14).at(k * 0.72, -0.18, 0.08), Mat(tone(rgb(body), -0.22, 0.12), 0.25, 16))
        s.add(ball(0.34, 0.34, 0.14).at(k * 0.31, 0.26, 0.44), Mat(belly, 0.2, 16))
        s.add(ball(0.235, 0.235, 0.12).at(k * 0.29, 0.25, 0.53), Mat(eye, 0.6, 20, glow=0.5, halo=0.2))
        s.add(ball(0.125, 0.14, 0.1).at(k * 0.27, 0.25, 0.62), Mat("#1a1030", 0.9, 30))
        s.add(ball(0.045).at(k * 0.27 - 0.05, 0.31, 0.72), Mat("#ffffff", 0, glow=1, halo=0, line=False))
        s.add(ball(0.17, 0.09, 0.14).at(k * 0.24, -0.86, 0.3), GOLD_SOFT)
    s.add(ball(0.46, 0.42, 0.3).at(0, -0.40, 0.36), Mat(belly, 0.2, 16))
    s.add(tube([(0, 0.14, 0.6), (0, -0.07, 0.64)], (0.11, 0.02), smooth=False), GOLD_SOFT)


@icon("page_owl", "familiar")
def _owl(s):
    owl(s)


# --- Potencia y tamaño: el elemento con sus galones, o creciendo ----------------------------


def powered(name, art):
    def f(s):
        art(s, 0.84, -0.20, 0.12, 0.0)
        arrows_up(s, 0.60, -0.52, 0.62, 0.66, Mat("#ffd34f", 0.8, 30, metal=0.35, glow=0.25, halo=0.3, shade="#9a4a1c"))

    ICONS[name] = (f, {})


powered("spark_power", flame)
powered("frost_power", snow)
powered("bolt_power", bolt)
powered("wind_power", gust)
powered("earth_power", earth)
powered("arcane_power", arcane)


def fireball(s, size=1.0, x=0.0, y=0.0, z=0.0, tail=True):
    """Bola de fuego con su cola."""
    if tail:
        for a, b, r, c in ((0.0, 1.45, 0.52, "#ff7a24"), (0.42, 1.15, 0.32, "#f0441f"), (-0.42, 1.18, 0.32, "#f0441f")):
            t = np.radians(48)
            d, n = np.array([np.cos(t), np.sin(t)]), np.array([-np.sin(t), np.cos(t)])
            q = [n * a * 0.9, n * a + d * b * 0.5, n * a * 0.7 + d * b]
            s.add(tube([(*k, -0.05) for k in q], (r, r * 0.62, 0.02), 6).size(size).at(x, y, z), Mat(c, 0.1, 20, glow=0.6, halo=0.8, line=False))
    r = lambda p: np.sqrt((p[..., 0] - x + 0.10 * size) ** 2 + (p[..., 1] - y + 0.08 * size) ** 2)
    s.add(ball(0.62).bump(0.05, 6, 4).size(size).at(x, y, z + 0.05), Mat(ramp((r, 0, 0.62 * size), "#fffbd0", "#ffd84f", "#ff8a24", "#e8361c"), 0.1, 20, glow=0.8, halo=0.9))


@icon()
def fireball_power(s):
    fireball(s)


@icon()
def fireball_size(s):
    fireball(s, 0.72, -0.14, -0.16)
    grow_marks(s)


def grow_marks(s, z=0.7):
    """Cuatro esquinas que se abren: más grande."""
    m = Mat("#ffd34f", 0.8, 30, metal=0.35, glow=0.25, halo=0.3, shade="#9a4a1c")
    for k in range(4):
        a = poly([(0, 0), (0.44, 0), (0.44, 0.17), (0.17, 0.17), (0.17, 0.44), (0, 0.44)], 0.1, 0.03)
        s.add(a.at(-1.02, -1.02, 0).turn(roll=90 * k).at(0, 0, z), m)


def sized(name, art):
    def f(s):
        art(s, 0.86)
        grow_marks(s)

    ICONS[name] = (f, {})


def thermal(s, size=1.0, x=0.0, y=0.0, z=0.0):
    """Fuego y hielo que chocan."""
    flame(s, 0.80 * size, x - 0.36 * size, y - 0.02, z, halo=0.6)
    s.add(crystal(0.34, 0.98, 0.72, 6, 0.6, 0.5, 8).turn(roll=-10, pitch=12).size(0.86 * size).at(x + 0.40 * size, y - 0.06, z + 0.22), ICE)
    s.add(poly(star_pts(6, 0.36, 0.13), 0.08, 0.02).size(size).at(x + 0.03, y - 0.12, z + 0.62), Mat("#ffffff", 0, glow=1, halo=0.9))


sized("spark_size", flame)
sized("frost_size", snow)
sized("thermal_size", thermal)
ICONS["thermal_power"] = (thermal, {})


# --- Mago -----------------------------------------------------------------------------------


@icon("mana")
def _mana(s):
    drop(s)


def shards(s, size=1.0, x=0.0, y=0.0, z=0.0):
    shard(s, size, x - 0.10 * size, y + 0.04 * size, z + 0.1, -14)
    shard(s, 0.55 * size, x + 0.46 * size, y - 0.42 * size, z + 0.3, -36, "#9be6ff")


@icon("shard")
def _shard(s):
    shards(s)


@icon()
def reserve(s):
    """Frasco lleno de maná."""
    s.add(lathe([(0, -0.90), (0.40, -0.88), (0.70, -0.58), (0.74, -0.26), (0.52, 0.12), (0.24, 0.32), (0.20, 0.56), (0, 0.58)], 6).turn(pitch=8),
          Mat(ramp(("y", -0.9, 0.35), "#2f49d8", "#4a8cff", "#74d8ff", "#dff6ff"), 1.0, 16, glass=0.7, glow=0.25, halo=0.55))
    s.add(lathe([(0, 0.48), (0.30, 0.48), (0.30, 0.62), (0, 0.62)]).turn(pitch=10), GOLD)
    s.add(lathe([(0, 0.58), (0.19, 0.58), (0.23, 0.90), (0, 0.92)]).turn(pitch=10), WOOD)
    for x, y, r in ((-0.22, -0.32, 0.12), (0.20, -0.10, 0.09), (0.10, -0.55, 0.075)):
        s.add(ball(r).at(x, y, 0.62), Mat("#e6fbff", 0.5, glow=0.8, halo=0.3, line=False))


@icon()
def reserve_flow(s):
    drop(s, 0.66, 0, 0.12, 0.2, ("#e6fbff", "#58b8ff", "#2446cf"), 0.5)
    m = Mat(ramp(("x", -1, 1), "#3f6cf0", "#7fd8ff"), 0.7, 18, glow=0.3, halo=0.4)
    for k in range(2):
        a = np.radians(np.linspace(15, 150, 9) + 180 * k - 60)
        s.add(tube(np.stack([np.cos(a), np.sin(a), 0 * a], 1) * 0.90, np.linspace(0.05, 0.11, 9), 3), m)
        e = np.array([np.cos(a[-1]), np.sin(a[-1])]) * 0.90
        s.add(poly([(0, 0.34), (0.28, -0.10), (-0.28, -0.10)], 0.11, 0.04).turn(roll=np.degrees(a[-1])).at(e[0], e[1], 0), m)


@icon()
def channeling(s):
    """Reloj de arena con arena de luz."""
    for y in (-0.86, 0.86):
        s.add(lathe([(0, -0.11), (0.62, -0.11), (0.62, 0.11), (0, 0.11)]).turn(pitch=10).at(0, y), GOLD)
    for k in (-1, 1):
        s.add(tube([(k * 0.54, -0.8, 0.1), (k * 0.54, 0.8, 0.1)], 0.07, smooth=False), GOLD)
    s.add(lathe([(0, -0.78), (0.44, -0.76), (0.44, -0.46), (0.08, -0.02), (0.08, 0.02), (0.44, 0.46), (0.44, 0.76), (0, 0.78)], 5),
          Mat(ramp(("y", -0.75, 0.75), "#ffb52e", "#ffcf4a", "#cfe9ff", "#ffd95e", "#eaf6ff"), 1.0, 18, glass=0.4, glow=0.35, halo=0.4))


@icon()
def resonance(s):
    """Campana que suena."""
    s.add(lathe([(0, 0.62), (0.20, 0.58), (0.36, 0.34), (0.42, -0.10), (0.56, -0.42), (0.68, -0.52), (0.66, -0.62), (0, -0.62)], 3).turn(pitch=10, roll=-10), GOLD)
    s.add(ball(0.17).at(-0.08, -0.68, 0.15), GOLD)
    s.add(torus(0.13, 0.05).at(0.12, 0.76, 0), GOLD)
    for k in (-1, 1):
        for r in (0.82, 1.08):
            a = np.radians(np.linspace(-26, 26, 7)) + (0 if k > 0 else np.pi)
            s.add(tube(np.stack([np.cos(a) * r, np.sin(a) * r - 0.05, 0 * a], 1), (0.02, 0.05, 0.065, 0.07, 0.065, 0.05, 0.02), 3),
                  Mat("#8fe6ff", 0.3, glow=0.8, halo=0.7))


@icon()
def autocast(s):
    """Ráfaga: tres chispas en fila."""
    for k, z in ((0.44, 0.0), (0.62, 0.2), (0.84, 0.4)):
        i = {0.44: -0.86, 0.62: -0.32, 0.84: 0.42}[k]
        fireball(s, k * 0.92, i, i * 0.85, z, False)
    for x, y, r in ((-0.1, 0.72, 0.07), (0.72, -0.35, 0.08), (-0.75, 0.05, 0.06)):
        s.add(ball(r).at(x, y, 0.2), Mat("#ffd84f", 0, glow=1, halo=0.8))


@icon()
def vortex(s):
    m = Mat(ramp((lambda p: np.hypot(p[..., 0], p[..., 1]), 0, 1), "#f6e6ff", "#c58cff", "#6a5cff", "#3a3ad0"), 0.6, 16, glow=0.35, halo=0.5)
    for k in range(3):
        s.add(tube(swirl(0.62, 0.95, 0.10, 120 * k, 14), np.linspace(0.05, 0.16, 14), 2), m)
    s.add(ball(0.20).at(0, 0, 0.1), Mat("#ffffff", 0.2, glow=1, halo=1.0))


@icon()
def facet_break(s):
    """Cristal partido."""
    tall = crystal(0.50, 1.0, 0.9, 6, 0.55, 0.45, 10).turn(pitch=12, roll=-8)
    zig = poly([(-1.5, 0.30), (-0.45, 0.02), (-0.15, 0.26), (0.18, -0.08), (0.42, 0.10), (1.5, -0.18), (1.5, 2), (-1.5, 2)], 2, 0.0)
    m = Mat("#6cc6f4", 0.9, 16, glass=0.7, glow=0.12, halo=0.3)
    s.add((tall & zig).turn(roll=-14).at(0.20, 0.14, 0), m)
    s.add((tall - zig.grow(0.03)).at(-0.10, -0.06, 0), m)
    for x, y, r, k in ((-0.72, 0.36, 20, 0.26), (0.78, -0.24, -50, 0.30), (-0.62, 0.72, 60, 0.18)):
        shard(s, k, x, y, 0.3, r, "#c8f2ff")
    s.add(poly(star_pts(4, 0.34, 0.09), 0.05, 0.01).at(-0.42, 0.10, 0.62), Mat("#ffffff", 0, glow=1, halo=0.9))


@icon("telekinesis", "legacy_telekinesis")
def telekinesis(s):
    """Fragmentos que flotan sobre un remolino de luz."""
    ring = Mat("#c08cff", 0.5, glow=0.6, halo=0.7)
    for y, r, w in ((-0.80, 0.42, 0.06), (-0.50, 0.68, 0.07)):
        s.add(torus(r, w).turn(pitch=70).at(0, y, 0), ring)
    shard(s, 0.62, 0.0, 0.34, 0.2, 10)
    shard(s, 0.38, -0.66, 0.18, 0.1, 28, "#ff9ae2")
    shard(s, 0.38, 0.66, 0.10, 0.1, -26, "#a9ecff")


def wing(s, x=0.0, y=0.0, z=0.0, size=1.0, k=1, color="#f4f8ff", tip="#9fc4ff"):
    """Ala de plumas hacia el lado `k`."""
    for i, (a, ln) in enumerate(((68, 1.02), (44, 1.10), (20, 0.98), (-4, 0.78), (-28, 0.52))):
        t = np.radians(a)
        d = np.array([np.cos(t) * k, np.sin(t)])
        s.add(tube([(0, 0, 0), (*(d * ln * 0.55), 0), (*(d * ln), 0)], (0.12, 0.165, 0.05), 5).size(size).at(x, y, z + 0.05 * i),
              Mat(ramp((lambda p, x=x, y=y: np.hypot(p[..., 0] - x, p[..., 1] - y), 0.2 * size, 1.05 * size), color, color, tip), 0.3, 18, glow=0.12, halo=0.25))
    s.add(ball(0.22).size(size).at(x, y, z + 0.28), Mat(color, 0.3, 18))


def boot(s, size=1.0, x=0.0, y=0.0, z=0.0):
    lea = Mat("#b0673a", 0.35, 18)
    up = tube([(-0.16, 0.62, 0), (-0.16, 0.0, 0), (-0.14, -0.36, 0)], (0.29, 0.25, 0.27), 4)
    foot = tube([(-0.12, -0.44, 0), (0.24, -0.50, 0), (0.56, -0.52, 0)], (0.27, 0.24, 0.20), 4)
    s.add(up.melt(foot, 0.16).size(size).at(x, y, z), lea)
    s.add(poly([(-0.44, -0.80), (0.80, -0.80), (0.80, -0.66), (-0.10, -0.66), (-0.44, -0.66)], 0.26, 0.05).size(size).at(x, y, z), DARK)
    s.add(tube([(-0.44, 0.66, 0.08), (-0.16, 0.60, 0.3), (0.12, 0.66, 0.08)], 0.11, 4).size(size).at(x, y, z), GOLD)
    s.add(ball(0.09).size(size).at(x + 0.05 * size, y - 0.16 * size, z + 0.27 * size), GOLD)


@icon()
def swift_step(s):
    boot(s, 1.0, 0.22, 0)
    wing(s, -0.10, 0.06, 0.34, 0.78, -1)


@icon()
def double_jump(s):
    boot(s, 0.80, 0.0, 0.34)
    for i, (y, w) in enumerate(((-0.52, 0.66), (-0.90, 0.44))):
        s.add(tube([(-w, y - 0.12, 0.2), (0, y + 0.10, 0.2), (w, y - 0.12, 0.2)], (0.05, 0.12, 0.05), 5), Mat("#8ff2e0", 0.3, glow=0.7, halo=0.7))


@icon()
def levitation(s):
    """Nubecita que sube."""
    w = Mat("#eef3ff", 0.2, 14, shade="#7d8ad8")
    s.add(join([ball(r).at(x, y, 0) for x, y, r in ((-0.50, 0.02, 0.36), (0.02, 0.20, 0.48), (0.52, 0.02, 0.36), (0.0, -0.06, 0.40))], 0.12).at(0, 0.38, 0), w)
    for x, y, h in ((-0.46, -0.34, 0.34), (0.0, -0.46, 0.46), (0.46, -0.34, 0.34)):
        s.add(poly([(0, 0.24), (0.21, -0.06), (0.09, -0.06), (0.05, -h), (-0.05, -h), (-0.09, -0.06), (-0.21, -0.06)], 0.08, 0.03).at(x, y, 0.1),
              Mat("#8fe6ff", 0.3, glow=0.7, halo=0.7))


@icon()
def free_flight(s):
    wing(s, 0.10, -0.42, 0, 0.98, 1)
    wing(s, -0.10, -0.42, 0, 0.98, -1)
    s.add(cut([(0.7, 0.7, 0.45, 0.24), (-0.7, 0.7, 0.45, 0.24), (0.7, -0.7, 0.45, 0.24), (-0.7, -0.7, 0.45, 0.24), (0, 0, 1, 0.20), (0, 0, -1, 0.2)], 0.02)
          .at(0, -0.42, 0.50), Mat("#5fd0ff", 1, 16, glass=0.5, glow=0.35, halo=0.6))


@icon()
def crystal_impulse(s):
    shard(s, 0.86, 0, 0.20, 0.2, 0)
    for k in (-1, 1):
        s.add(tube([(k * 0.86, 0.26, 0), (k * 0.70, -0.40, 0), (k * 0.12, -0.84, 0)], (0.03, 0.10, 0.12), 6), Mat("#8ff2e0", 0.3, glow=0.6, halo=0.7))
        s.add(poly([(0, 0.40), (0.24, 0.06), (-0.24, 0.06)], 0.09, 0.03).turn(roll=-k * 6).at(k * 0.86, 0.22, 0.05), Mat("#8ff2e0", 0.3, glow=0.6, halo=0.7))


# --- Artes ----------------------------------------------------------------------------------


@icon()
def art_solar_forge(s):
    """Cruel Sun."""
    for i, q in enumerate(ring_pts(12, 1.0)):
        ln = 1.08 if i % 2 == 0 else 0.86
        d = q / np.linalg.norm(q)
        side = np.array([-d[1], d[0]])
        s.add(tube([(*(d * 0.50), 0), (*(d * 0.76 + side * 0.05), 0), (*(d * ln - side * 0.04), 0)], (0.16, 0.10, 0.01), 5),
              Mat("#ff9326" if i % 2 == 0 else "#ffc53a", 0.1, glow=0.7, halo=0.9))
    r = lambda p: np.hypot(p[..., 0] + 0.08, p[..., 1] - 0.08)
    s.add(ball(0.62).bump(0.03, 7, 2), Mat(ramp((r, 0, 0.66), "#fffce0", "#ffe25a", "#ffab2a", "#f2601c"), 0.1, glow=0.85, halo=1.0))


@icon()
def art_frost_dragon(s):
    """Cabeza de dragón de hielo, de perfil."""
    ice = Mat(ramp(("y", -0.8, 0.8), "#3f7fe0", "#79c8f8", "#d6f6ff"), 0.9, 16, glass=0.45, glow=0.1, halo=0.3, shade="#2445a8")
    skull = tube([(0.62, -0.62, 0), (0.50, -0.05, 0), (0.18, 0.24, 0)], (0.42, 0.36, 0.34), 5)
    snout = tube([(0.12, 0.20, 0), (-0.36, 0.06, 0), (-0.82, 0.02, 0)], (0.30, 0.21, 0.15), 5)
    s.add(skull.melt(snout, 0.12), ice)
    s.add(tube([(0.20, -0.24, 0), (-0.22, -0.34, 0), (-0.62, -0.34, 0)], (0.20, 0.13, 0.07), 5), ice)
    s.add(ball(0.10, 0.09, 0.1).at(-0.84, 0.16, 0.06), ice)
    horn = Mat("#f2fbff", 0.9, 18, glass=0.3, glow=0.2, halo=0.4, shade="#6a8ae0")
    for q in ([(0.26, 0.44, 0.1), (0.52, 0.76, 0.1), (0.98, 0.92, 0.1)], [(0.50, 0.24, 0.1), (0.78, 0.40, 0.1), (1.08, 0.42, 0.1)], [(0.72, -0.08, 0.1), (0.96, 0.02, 0.1), (1.14, -0.02, 0.1)]):
        s.add(tube(q, (0.14, 0.10, 0.01), 5), horn)
    for x, k in ((-0.72, -1), (-0.48, -1), (-0.24, -1)):
        s.add(tube([(x, -0.08, 0.10), (x - 0.02, -0.25, 0.12)], (0.065, 0.008), smooth=False), horn)
    s.add(tube([(-0.02, 0.34, 0.27), (0.14, 0.24, 0.31), (0.24, 0.26, 0.30)], (0.02, 0.075, 0.03), 4), Mat("#fff2a0", 0, glow=1, halo=0.9))


@icon()
def art_constellation(s):
    """La figura que se dibuja en el cielo."""
    p = [(-0.86, 0.46), (-0.36, 0.80), (0.12, 0.30), (0.78, 0.58), (0.62, -0.28), (0.06, -0.80), (-0.52, -0.42)]
    path = p + [p[2]]
    s.add(join([tube([(*a, 0), (*b, 0)], 0.045, smooth=False) for a, b in zip(path[:-1], path[1:])]), Mat("#86b4ff", 0, glow=0.9, halo=0.6, line=False))
    for i, (x, y) in enumerate(p):
        big = i in (2, 5)
        s.add(poly(star_pts(4, 1, 0.34), 0.35, 0.05, bevel=0.3).size(0.40 if big else 0.27).at(x, y, 0.1),
              Mat("#ffc93a" if big else "#e8f0ff", 0.3, glow=0.45, halo=0.8, shade="#d9661c" if big else "#5a7ae0"))


@icon()
def art_dimensional_cut(s):
    """Un tajo que abre el espacio."""
    q = [(-1.0, -0.86), (-0.30, -0.02), (0.96, 1.0), (0.24, 0.18)]
    s.add(poly([(-1.02, -0.92), (-0.55, -0.12), (0.12, 0.46), (1.0, 1.0), (0.52, 0.10), (-0.10, -0.50)], 0.12, 0.03, smooth=6),
          Mat("#a04dff", 0.5, 20, glow=0.5, halo=0.9))
    s.add(poly([(-0.86, -0.78), (-0.40, -0.10), (0.18, 0.36), (0.84, 0.86), (0.36, 0.10), (-0.16, -0.38)], 0.05, 0.02, smooth=6).at(0, 0, 0.12),
          Mat(ramp(("x", -0.9, 0.9), "#1c0a48", "#3a1590", "#12062e"), 0, glow=0.8, halo=0, line=False))
    s.add(tube([(-0.95, -0.84, 0.2), (-0.46, -0.10, 0.2), (0.14, 0.42, 0.2), (0.94, 0.94, 0.2)], (0.01, 0.05, 0.05, 0.01), 7), Mat("#ffffff", 0, glow=1, halo=0.9, line=False))
    for x, y, k in ((-0.05, 0.0, 0.14), (0.35, 0.36, 0.10), (-0.44, -0.42, 0.10)):
        sparkle(s, x, y, 0.22, k, "#ffd6ff", 0.6)
    for x, y, r, k in ((-0.58, 0.50, 30, 0.30), (0.62, -0.42, 40, 0.34), (0.10, -0.82, 10, 0.20)):
        s.add(cut([(0.8, 0.6, 0.5, 0.5), (-0.8, 0.6, 0.5, 0.45), (0, -1, 0.5, 0.5), (0, 0, 1, 0.42), (0, 0, -1, 0.3)], 0.02).turn(roll=r).size(k).at(x, y, 0.1),
              Mat("#c79bff", 0.8, 16, glass=0.6, glow=0.2, halo=0.4))


@icon()
def art_stone_titan(s):
    """Cara de roca con cuernos y ojos de brasa."""
    st = Mat("#8d8794", 0.12, 12, shade="#33284e")
    s.add(rock(0.66, 0.62, 0.5, 21, 20).at(0, 0.10, 0), st)
    s.add(rock(0.50, 0.36, 0.5, 6, 15).at(0, -0.56, 0.12), Mat("#7a7486", 0.12, 12, shade="#2c2246"))
    s.add(rock(0.62, 0.17, 0.34, 9, 14).at(0, 0.32, 0.36), Mat("#a39cac", 0.12, 12, shade="#3a2e58"))
    s.add(rock(0.13, 0.24, 0.2, 2, 12).at(0, -0.04, 0.52), st)
    for k in (-1, 1):
        s.add(tube([(k * 0.50, 0.42, 0), (k * 0.94, 0.56, 0), (k * 0.98, 1.06, 0.1)], (0.20, 0.16, 0.02), 6), Mat("#d9c39a", 0.3, 16, shade="#6a4350"))
        s.add(ball(0.17, 0.085, 0.08).turn(roll=k * 18).at(k * 0.28, 0.08, 0.50), Mat("#ffa02a", 0, glow=1, halo=0.9))
    s.add(tube([(-0.24, -0.50, 0.58), (-0.08, -0.56, 0.62), (0.08, -0.50, 0.62), (0.26, -0.56, 0.58)], 0.04, smooth=False), Mat("#ff8a2a", 0, glow=1, halo=0.8))


@icon()
def art_hurricane_eye(s):
    """Embudo del huracán."""
    for i, (y, r) in enumerate(((0.74, 0.92), (0.40, 0.72), (0.08, 0.52), (-0.22, 0.36), (-0.50, 0.23), (-0.76, 0.12))):
        x = 0.10 * np.sin(i * 1.3)
        s.add(torus(1, 0.16 / r ** 0.55).turn(pitch=66, roll=(-1) ** i * 6).size(r).at(x, y, 0),
              Mat(["#d8fff0", "#a4f7da", "#74e6c6", "#4fcfb8", "#3bb2ad", "#3393a4"][i], 0.4, 16, glow=0.25, halo=0.35, shade="#1d6c84"))
    s.add(ball(0.42, 0.13, 0.42).at(0, 0.76, 0), Mat("#fffbd0", 0, glow=1, halo=0.8, line=False))
    bolt(s, 0.34, 0.62, -0.38, 0.4, -10)
    s.add(rock(0.15, 0.13, 0.13, 3, 13).at(-0.60, -0.22, 0.3), STONE)
    s.add(rock(0.10, 0.10, 0.10, 5, 13).at(-0.42, -0.62, 0.3), STONE)


@icon("doom")
def doom(s):
    skull(s, "#f0d9b0", "#ff2a22", horns=True)


def skull(s, bone="#fbeefa", eyes="#ff7ad0", horns=False):
    b = Mat(bone, 0.35, 16, shade="#7d4a78" if not horns else "#6d2a30")
    head = ball(0.80, 0.70, 0.62).at(0, 0.24, 0).melt(box(0.44, 0.34, 0.34, 0.14).at(0, -0.46, 0.12), 0.16)
    for k in (-1, 1):
        head = head - ball(0.27, 0.29 if not horns else 0.22, 0.4).turn(roll=k * (10 if not horns else 24)).at(k * 0.34, 0.10, 0.62)
    head = head - join([box(0.022, 0.2, 0.3, 0.01).at(x, -0.72, 0.4) for x in (-0.22, 0, 0.22)])
    head = head - poly([(0, 0.13), (0.11, -0.10), (-0.11, -0.10)], 0.3, 0.02).at(0, -0.22, 0.6)
    s.add(head, b)
    for k in (-1, 1):
        s.add(ball(0.13).at(k * 0.33, 0.09, 0.36), Mat(eyes, 0, glow=1, halo=1.0))
        if horns:
            s.add(tube([(k * 0.52, 0.66, 0), (k * 0.88, 0.80, 0), (k * 0.92, 1.18, 0.1)], (0.20, 0.15, 0.02), 6), Mat("#8a2430", 0.5, 18))


# --- Búho, Pilón y Santuario ----------------------------------------------------------------


@icon("bag")
def _bag(s):
    s.add(ball(0.74, 0.62, 0.55).at(0, -0.32, 0).melt(ball(0.32, 0.30, 0.28).at(0, 0.24, 0), 0.25).bump(0.02, 5, 3), LEATHER)
    s.add(lathe([(0.20, 0.36), (0.46, 0.76), (0.38, 0.80), (0.0, 0.5)]).turn(pitch=18), Mat("#b9723f", 0.2, 18))
    s.add(torus(0.29, 0.075).turn(pitch=72).at(0, 0.33, 0.02), GOLD)
    shard(s, 0.44, -0.15, 0.86, 0.0, 16, "#7fd6ff")
    shard(s, 0.38, 0.20, 0.82, 0.05, -20, "#ff8ade")
    s.add(poly(star_pts(4, 0.30, 0.11), 0.05, 0.02).at(0, -0.36, 0.55), GOLD_SOFT)


@icon("glutton", "gears")
def glutton(s):
    """El Tragón, con la boca abierta."""
    fur = Mat("#f5b769", 0.15, 14, shade="#8a4a3c")
    for k in (-1, 1):
        s.add(ball(0.25, 0.25, 0.14).at(k * 0.60, 0.66, -0.05), fur)
        s.add(ball(0.14, 0.14, 0.1).at(k * 0.60, 0.65, 0.06), Mat("#ff9aa8", 0.1))
    s.add(ball(0.88, 0.78, 0.62), fur)
    s.add(ball(0.62, 0.52, 0.42).at(0, -0.24, 0.28), Mat("#fff3e0", 0.1, shade="#b58a8a"))
    s.add(ball(0.40, 0.33, 0.16).at(0, -0.32, 0.62), Mat("#6b1c3c", 0.3, shade="#2c0a24"))
    s.add(ball(0.26, 0.15, 0.1).at(0, -0.50, 0.73), Mat("#ff7a94", 0.6))
    for k in (-1, 1):
        s.add(ball(0.21, 0.24, 0.14).at(k * 0.42, 0.26, 0.52), Mat("#241230", 1.0, 20))
        s.add(ball(0.075).at(k * 0.42 - 0.07, 0.35, 0.65), Mat("#ffffff", 0, glow=1, halo=0, line=False))
        s.add(ball(0.13, 0.09, 0.06).at(k * 0.68, 0.0, 0.42), Mat("#ff8a94", 0.1, line=False))
        s.add(box(0.06, 0.08, 0.04, 0.03).at(k * 0.07, -0.04, 0.76), Mat("#ffffff", 0.4, shade="#a8a0c8"))
    s.add(ball(0.10, 0.07, 0.07).at(0, 0.10, 0.70), Mat("#ff7a94", 0.6))


@icon()
def direct_send(s):
    """Fragmento que vuela solo."""
    shard(s, 0.80, 0.34, 0.20, 0.2, -58)
    m = Mat(ramp(("x", -1, 0.2), "#5a6cff", "#9fe0ff"), 0.2, glow=0.7, halo=0.7)
    for y, a, r in ((0.12, -0.95, 0.10), (-0.26, -1.0, 0.09), (-0.56, -0.62, 0.075)):
        s.add(tube([(a, y - 0.32, 0), ((a - 0.1) / 2, y - 0.22, 0), (0.06, y + 0.02, 0)], (0.01, r * 0.8, r), 5), m)


@icon()
def purity(s):
    drop(s, 0.86, 0, -0.10, 0.1, ("#ffffff", "#ffb3ec", "#e65cc8"), 0.6)
    sparkle(s, 0.66, 0.62, 0.3, 0.36, "#fff6c8", 0.9)
    sparkle(s, -0.62, 0.42, 0.3, 0.24, "#ffffff", 0.8)
    sparkle(s, 0.72, -0.38, 0.3, 0.20, "#ffffff", 0.8)


def _pylon(s, y0=0.0, size=1.0):
    p = lambda f: f.turn(pitch=8).size(size).at(0, y0, 0)
    s.add(p(lathe([(0, -0.96), (0.66, -0.96), (0.62, -0.74), (0.42, -0.66), (0.42, -0.60), (0, -0.60)])), GOLD)
    s.add(p(lathe([(0, -0.62), (0.30, -0.62), (0.30, 0.22), (0, 0.22)])), Mat(ramp(("y", y0 - 0.6 * size, y0 + 0.2 * size), "#d13ab8", "#ff7ad9", "#ffd0f4"), 1, 18, glass=0.6, glow=0.35, halo=0.6))
    s.add(p(lathe([(0, 0.18), (0.44, 0.18), (0.50, 0.38), (0.30, 0.40), (0, 0.40)])), GOLD)
    s.add(p(lathe([(0, -0.28), (0.38, -0.28), (0.38, -0.16), (0, -0.16)])), GOLD)
    s.add(crystal(0.24, 0.42, 0.30, 6, 0.7, 0.7).size(size).at(0, y0 + 0.74 * size, 0), Mat("#7fdcff", 1, 16, glass=0.6, glow=0.4, halo=0.9))


@icon()
def pylon(s):
    _pylon(s)


@icon()
def pylon_resonance(s):
    _pylon(s)
    for k in (-1, 1):
        bolt(s, 0.40, k * 0.70, 0.36, 0.3, k * -22)


def book(s, cover="#7a3fd0", size=1.0):
    """Libro abierto."""
    f = lambda q: q.turn(pitch=24).size(size)
    for k in (-1, 1):
        a = [(0, -0.60), (k * 0.96, -0.52), (k * 0.96, 0.62), (0, 0.54)]
        b = [(0, -0.50), (k * 0.30, -0.42), (k * 0.86, -0.46), (k * 0.86, 0.54), (k * 0.30, 0.60), (0, 0.50)]
        s.add(f(poly(a, 0.07, 0.03).at(0, 0, -0.06)), Mat(cover, 0.35, 18))
        s.add(f(poly(b, 0.10, 0.05).at(0, 0, 0.08)), PAPER)
        for i in range(3):
            s.add(f(tube([(k * 0.20, 0.30 - i * 0.24, 0.185), (k * (0.70 if i < 2 else 0.5), 0.29 - i * 0.24, 0.185)], 0.035, smooth=False)), Mat("#b07a5c", 0, line=False))
    s.add(f(tube([(0, -0.62, 0.02), (0, 0.56, 0.02)], 0.075, smooth=False)), GOLD)


@icon("book", "sanctum")
def _book(s):
    book(s)
    s.add(poly(star_pts(4, 0.36, 0.11), 0.07, 0.02).at(0, 0.72, 0.4), Mat("#ffe27a", 0, glow=1, halo=1.0))


@icon("legacy_memory")
def _memory(s):
    book(s, "#5a56d8")
    arcane(s, 0.36, 0, 0.06, 0.55)


@icon()
def familiar_wings(s):
    wing(s, -0.55, -0.50, 0, 1.25, 1, "#eef6ff", "#7fa8ff")
    for y in (-0.70, -0.92):
        s.add(tube([(-0.95, y, 0.1), (-0.3, y + 0.02, 0.1), (0.3 + y * 0.2, y + 0.1, 0.1)], (0.01, 0.06, 0.01), 5), Mat("#a9ecff", 0, glow=0.8, halo=0.6))


@icon()
def familiar_caster(s):
    owl(s, "#ff8a4a", "#ffe9c8", "#ffe45a", 0.35)
    flame(s, 0.42, 0.70, -0.52, 0.6)


# --- Núcleo ---------------------------------------------------------------------------------


@icon()
def core_eye(s):
    s.add(poly([(-1.0, 0), (-0.52, 0.46), (0, 0.62), (0.52, 0.46), (1.0, 0), (0.52, -0.46), (0, -0.62), (-0.52, -0.46)], 0.16, 0.08, smooth=6), Mat("#5a2a9a", 0.5, 18, shade="#24104e"))
    s.add(puff([(-0.84, 0), (-0.42, 0.34), (0, 0.46), (0.42, 0.34), (0.84, 0), (0.42, -0.34), (0, -0.46), (-0.42, -0.34)], 0.22, 0.4).at(0, 0, 0.08), Mat("#fff0fb", 0.8, 20, shade="#b88ad8"))
    r = lambda p: np.hypot(p[..., 0], p[..., 1])
    s.add(ball(0.36, 0.36, 0.2).at(0, 0, 0.24), Mat(ramp((r, 0, 0.36), "#ffe6ff", "#ff7ad9", "#a02ec8"), 0.9, 20, glow=0.5, halo=0.8))
    tear_dark = poly([(0, 0.24), (0.09, 0), (0, -0.24), (-0.09, 0)], 0.05, 0.02).at(0, 0, 0.42)
    s.add(tear_dark, Mat("#2a0a40", 0.4))
    s.add(ball(0.07).at(-0.13, 0.14, 0.42), Mat("#ffffff", 0, glow=1, halo=0, line=False))


HEART_PINK = dict(gloss=0.95, sharp=18, glass=0.45, glow=0.2, halo=0.6)


@icon()
def heart_fracture(s):
    zig = poly([(0.10, 1.5), (0.10, 0.52), (-0.16, 0.26), (0.14, -0.02), (-0.12, -0.30), (0.02, -0.60), (0, -1.5), (2, -1.5), (2, 1.5)], 2, 0.0)
    h = puff(HEART, 0.42, 0.5)
    m = Mat(ramp(("y", -0.8, 0.8), "#8a1fae", "#ff4fb8", "#ff9ae0"), **HEART_PINK)
    s.add((h & zig).turn(roll=-7).at(0.10, 0.02), m)
    s.add((h - zig.grow(0.02)).turn(roll=7).at(-0.10, -0.02), m)
    s.add(puff(HEART, 0.15, 0.5).size(0.72).at(0, 0, -0.1), Mat("#fff2c0", 0, glow=1, halo=1.0, line=False))


@icon()
def heart_seer(s):
    s.add(puff(HEART, 0.42, 0.5), Mat(ramp(("y", -0.8, 0.8), "#8a1fae", "#ff4fb8", "#ff9ae0"), **HEART_PINK))
    s.add(puff([(-0.50, 0), (0, 0.28), (0.50, 0), (0, -0.28)], 0.14, 0.24, 6).at(0, 0.12, 0.38), Mat("#ffffff", 0.6, shade="#c890e0"))
    s.add(ball(0.19, 0.19, 0.1).at(0, 0.12, 0.48), Mat("#7a2ae0", 0.9, 20, glow=0.4, halo=0.4))
    s.add(ball(0.09, 0.09, 0.06).at(0, 0.12, 0.57), Mat("#1a0830", 0.9))


@icon()
def grand_convergence(s):
    """Los cinco elementos hacia una estrella."""
    for q, c in zip(ring_pts(5, 0.80), ("#ff7a2a", "#7fd8ff", "#ffd83a", "#7ff0c0", "#d9964e")):
        s.add(tube([(*(q * 0.3), 0), (*(q * 0.6), 0), (*q, 0)], (0.12, 0.09, 0.05), 3), Mat(c, 0, glow=0.8, halo=0.7, line=False))
        s.add(ball(0.225).at(*q, 0.1), Mat(c, 0.9, 20, glass=0.4, glow=0.3, halo=0.8))
    s.add(poly(star_pts(5, 0.52, 0.24, 36), 0.24, 0.02, bevel=0.2).at(0, 0, 0.12), Mat("#fff8ff", 0.4, glow=0.7, halo=1.0, shade="#c08aff"))


# --- Báculo ---------------------------------------------------------------------------------


def gem(s, size=1.0, x=0.0, y=0.0, z=0.0, color="#c06bff", halo=0.7):
    a = np.arange(6) * np.pi / 3
    pl = [(np.cos(t), np.sin(t) * 1.0, 0.75, 0.52) for t in a] + [(np.cos(t), np.sin(t), -0.75, 0.52) for t in a] + [(0, 0, 1, 0.40), (0, 0, -1, 0.4)]
    s.add(cut(pl, 0.02).size(size).at(x, y, z), Mat(color, 1.0, 14, glass=0.6, glow=0.3, halo=halo))


@icon()
def staff(s):
    w = [(0.62, -1.0, 0), (0.26, -0.40, 0), (-0.06, 0.12, 0), (-0.22, 0.34, 0)]
    s.add(tube(w, (0.10, 0.115, 0.12, 0.13), 5).bump(0.012, 12, 1), WOOD)
    for k in (-1, 1):
        q = np.array([(0, 0), (k * 0.34, 0.12), (k * 0.40, 0.48), (k * 0.20, 0.72)])
        t = np.radians(28)
        q = q @ np.array([[np.cos(t), np.sin(t)], [-np.sin(t), np.cos(t)]]) + (-0.20, 0.28)
        s.add(tube([(*p, 0) for p in q], (0.12, 0.11, 0.09, 0.02), 5), GOLD)
    gem(s, 0.48, -0.39, 0.66, 0.1)
    s.add(ball(0.13, 0.13, 0.13).at(-0.17, 0.26, 0.05), GOLD)


@icon()
def staff_power(s):
    flame(s, 1.02, 0, 0.06, -0.3, "pink", 0.7)
    gem(s, 0.82, 0, -0.24, 0.3)


@icon()
def staff_focus(s):
    gem(s, 0.70)
    for q in ring_pts(8, 1.0):
        a = np.degrees(np.arctan2(q[1], q[0])) + 90
        s.add(poly([(0, 0.17), (0.11, -0.16), (-0.11, -0.16)], 0.07, 0.03).turn(roll=a).at(q[0] * 0.80, q[1] * 0.80, 0.1), Mat("#ffe27a", 0.2, glow=0.7, halo=0.6))


# --- Runas: piedras talladas con su signo encendido -----------------------------------------


def slab(s, color, signs, seed=2, bare=False):
    """Losa de runa: `signs` son las formas del signo, en el plano de la cara."""
    a = np.arange(8) * np.pi / 4 + np.pi / 8
    d = np.array([0.98, 0.93, 0.97, 0.92, 0.98, 0.94, 0.96, 0.93])
    pl = [(np.cos(t), np.sin(t), 0, k) for t, k in zip(a, d)] + [(0, 0, 1, 0.16), (0, 0, -1, 0.16)]
    pl += [(np.cos(t), np.sin(t), 1.1, k * 0.735) for t, k in zip(a, d)]
    c = rgb(color)
    if bare:
        # Sólo el signo, para llevarlo flotando en las manos y en las piedras de la mesa.
        s.add(join([f.grow(0.012) for f in signs]), Mat(c * 0.92, 0.3, glow=0.7, halo=0.5))
        return
    stone = mix(rgb("#5d5580"), c, 0.20)
    s.add(cut(pl, 0.02).bump(0.014, 9, seed), Mat(stone, 0.12, 12, shade=stone * np.array([0.32, 0.26, 0.5], F)))
    s.add(disc(0.72, 0.02, 0.01).at(0, 0, 0.15), Mat(mix(rgb("#1c1236"), c, 0.16), 0, glow=0.6, halo=0))
    for f in signs:
        s.add(f.at(0, 0, 0.17), Mat(np.clip(c * 0.95 + 0.03, 0, 1), 0, glow=1.0, halo=0.75, line=False))


def line(*p, r=0.085):
    return tube([(*q, 0) for q in p], r, smooth=False)


def arrow_head(x, y, roll, k=0.20):
    return poly([(0, k), (k * 0.95, -k * 0.7), (-k * 0.95, -k * 0.7)], 0.05, 0.02).turn(roll=roll).at(x, y, 0)


def rune_icon():
    def deco(f):
        ICONS[f.__name__] = (f, {})
        ICONS[f.__name__ + "_sign"] = (lambda s: f(s, bare=True), {})
        return f

    return deco


@rune_icon()
def rune_multishot(s, **kw):
    sg = [line((0, -0.50), (0, 0.30)), arrow_head(0, 0.42, 0)]
    for k in (-1, 1):
        sg += [line((0, -0.42), (k * 0.34, 0.14)), arrow_head(k * 0.40, 0.25, -k * 31)]
    slab(s, "#ffb84a", sg, **kw)


@rune_icon()
def rune_bounce(s, **kw):
    slab(s, "#ff5ad0", [line((-0.50, 0.40), (-0.18, -0.30), (0.12, 0.22), (0.36, -0.22), r=0.085), arrow_head(0.46, -0.36, -150, 0.23),
                        line((-0.48, -0.50), (0.10, -0.50), r=0.06)], **kw)


@rune_icon()
def rune_pierce(s, **kw):
    slab(s, "#ff4a5e", [line((0, -0.54), (0, 0.26)), arrow_head(0, 0.42, 0, 0.24), line((-0.42, -0.02), (-0.15, -0.02)), line((0.15, -0.02), (0.42, -0.02)),
                        line((-0.34, -0.32), (-0.15, -0.32)), line((0.15, -0.32), (0.34, -0.32))], **kw)


@rune_icon()
def rune_echo(s, **kw):
    slab(s, "#c08aff", [torus(0.52, 0.07), torus(0.29, 0.07), ball(0.12, 0.12, 0.07)], **kw)


@rune_icon()
def rune_harvest(s, **kw):
    leaf = [(0, 0), (0.20, 0.14), (0.24, 0.40), (0, 0.30), (-0.06, 0.12)]
    sg = [line((0, -0.56), (0, 0.18))]
    sg += [poly(np.asarray(leaf) * [k, 1], 0.05, 0.03, smooth=5).turn(roll=-k * 12).at(0, y, 0) for y in (-0.30, 0.04) for k in (-1, 1)]
    sg += [poly([(0, 0.62), (0.11, 0.40), (0, 0.18), (-0.11, 0.40)], 0.05, 0.03, smooth=5)]
    slab(s, "#7ee84f", sg, **kw)


@icon("rune")
def _rune(s, **kw):
    slab(s, "#ff6f40", [line((0, 0.52), (0.42, 0), (0, -0.52), (-0.42, 0), (0, 0.52), r=0.08), ball(0.16, 0.16, 0.07)], **kw)


@rune_icon()
def rune_seal(s, **kw):
    slab(s, "#b7a8e8", [line((-0.34, -0.34), (0.34, 0.34), r=0.08), line((-0.34, 0.34), (0.34, -0.34), r=0.08), ball(0.17, 0.17, 0.08)], **kw)


@icon("lock")
def _lock(s):
    s.add(tube([(-0.38, -0.05, 0), (-0.38, 0.36, 0), (-0.27, 0.64, 0), (0, 0.76, 0), (0.27, 0.64, 0), (0.38, 0.36, 0), (0.38, -0.05, 0)], 0.115, 5), IRON)
    s.add(box(0.66, 0.50, 0.26, 0.14).at(0, -0.40, 0.02), GOLD)
    s.add(ball(0.13, 0.13, 0.06).at(0, -0.32, 0.28) | poly([(-0.05, 0), (0.05, 0), (0.09, -0.32), (-0.09, -0.32)], 0.05, 0.02).at(0, -0.34, 0.27), Mat("#2a1420", 0.2))


@icon("check")
def _check(s):
    s.add(tube([(-0.72, 0.0, 0), (-0.22, -0.52, 0), (0.78, 0.62, 0)], 0.21, smooth=False), Mat("#6fe05a", 0.6, 18, glow=0.2, halo=0.3, shade="#1f7a4a"))


@icon("no_reserve")
def _dry(s):
    drop(s, 0.95, 0, 0, 0, ("#ffd6d0", "#ff4a5a", "#a01238"), 0.4)


# --- Sueños y defensa -----------------------------------------------------------------------


def stones(s, size=1.0, x=0.0, y=0.0):
    m = lambda c: Mat(c, 0.18, 12, shade="#54385a")
    for r, seed, at, c in (((0.52, 0.42, 0.42), 3, (-0.42, -0.36, 0.1), "#cfae86"), ((0.48, 0.40, 0.40), 8, (0.50, -0.40, 0.2), "#b9967a"),
                           ((0.50, 0.42, 0.40), 5, (0.02, 0.34, 0.0), "#e2c79c")):
        s.add(rock(*r, seed, 15).at(*at).size(size).at(x, y, 0), m(c))


@icon("stone")
def _stone(s):
    stones(s)


@icon()
def wall(s):
    """Lienzo de muralla."""
    tones = ("#b9b4cc", "#a29cba", "#cbc6d8", "#948eb0")
    f = lambda q: q.turn(yaw=-20, pitch=12)
    n = 0
    for row, y in enumerate((-0.68, -0.30, 0.08)):
        xs = ((-0.62, 0.36), (0.06, 0.30), (0.66, 0.28)) if row % 2 == 0 else ((-0.74, 0.22), (-0.16, 0.34), (0.56, 0.36))
        for x, w in xs:
            s.add(f(box(w - 0.012, 0.18, 0.30, 0.05).at(x, y, 0)), Mat(tones[(n * 3 + row) % 4], 0.12, 12, shade="#453a70"))
            n += 1
    for x in (-0.70, 0.02, 0.72):
        s.add(f(box(0.21, 0.22, 0.30, 0.05).at(x, 0.50, 0)), Mat("#c4bfd4", 0.12, 12, shade="#4a3f74"))
    s.add(f(box(0.92, 0.94, 0.2, 0.02).at(0, -0.2, -0.06) & box(3, 0.5, 3, 0).at(0, -0.36, 0)), Mat("#4a4270", 0, line=False))


@icon("tower")
def _tower(s):
    st = Mat("#b3aec6", 0.12, 12, shade="#453a70")
    s.add(lathe([(0, -0.95), (0.74, -0.95), (0.74, -0.78), (0.58, -0.66), (0.50, 0.12), (0.72, 0.28), (0.72, 0.40), (0, 0.40)]).turn(pitch=14), st)
    s.add(join([box(0.155, 0.14, 0.10, 0.03).at(0, 0.48, 0.64).turn(yaw=k * 45 + 22) for k in range(8)]).turn(pitch=14), st)
    s.add(poly([(-0.17, -0.28), (0.17, -0.28), (0.17, 0.05), (0, 0.22), (-0.17, 0.05)], 0.1).at(0, -0.22, 0.52), Mat("#ffd45a", 0, glow=1.0, halo=0.6))
    s.add(crystal(0.25, 0.50, 0.36, 6, 0.6, 0.6).at(0, 0.84, 0), Mat("#ff9a3a", 0.9, 16, glass=0.5, glow=0.45, halo=0.95))


@icon("clock")
def _clock(s):
    s.add(disc(0.92, 0.16, 0.08), GOLD)
    s.add(disc(0.72, 0.05, 0.02).at(0, 0, 0.15), Mat("#fff3d6", 0.3, shade="#b98a6a"))
    for i, q in enumerate(ring_pts(12, 0.60)):
        s.add(ball(0.07 if i % 3 == 0 else 0.035).at(*q, 0.20), Mat("#8a4a2c", 0.1, line=False))
    s.add(tube([(0, 0, 0.25), (0, 0.44, 0.25)], (0.07, 0.03), smooth=False) | tube([(0, 0, 0.25), (0.32, -0.16, 0.25)], (0.08, 0.04), smooth=False), Mat("#3a2466", 0.3))
    s.add(ball(0.10).at(0, 0, 0.26), GOLD)
    for k in (-1, 1):
        s.add(ball(0.24, 0.20, 0.2).turn(roll=-k * 38).at(k * 0.56, 0.86, -0.05), GOLD)
    s.add(tube([(0, 0.9, 0), (0, 1.04, 0)], 0.09, smooth=False), GOLD)


@icon("star")
def _star(s):
    s.add(poly(star_pts(5, 1.0, 0.46), 0.42, 0.03, bevel=0.38), Mat(ramp(("y", -0.8, 0.9), "#ff9a2a", "#ffd23f", "#fff3a0"), 0.6, 18, glow=0.35, halo=0.8, shade="#c25a1c"))


def hand(s, k, x, y, roll, skin="#f2b48c"):
    m = Mat(skin, 0.15, 14, shade="#a5505a")
    t = lambda q: q.turn(roll=roll).at(x, y, 0)
    s.add(t(join([ball(0.30, 0.32, 0.17)] + [tube([(fx, 0.16, 0), (fx * 1.35, 0.16 + ln, 0.03)], (0.095, 0.075), smooth=False)
                                            for fx, ln in ((-0.21, 0.40), (-0.07, 0.50), (0.08, 0.47), (0.21, 0.34))]
                  + [tube([(-k * 0.20, -0.10, 0.04), (-k * 0.42, 0.10, 0.08), (-k * 0.46, 0.26, 0.10)], (0.12, 0.10, 0.07), 4)], 0.05)), m)
    s.add(t(tube([(0, -0.26, 0), (0, -0.62, 0)], (0.24, 0.32), smooth=False)), Mat("#6a3fc0", 0.15, 14))
    s.add(t(torus(0.235, 0.075).turn(pitch=80).at(0, -0.29, 0)), GOLD)


@icon()
def hands(s):
    """Las dos manos juntan un hechizo."""
    hand(s, -1, -0.56, -0.30, 16)
    hand(s, 1, 0.56, -0.30, -16)
    fireball(s, 0.52, 0, 0.58, 0.25, False)
    sparkle(s, -0.44, 0.82, 0.3, 0.16, "#ffd0f4", 0.8)
    sparkle(s, 0.46, 0.86, 0.3, 0.13, "#ffe27a", 0.8)


ICONS["flame"] = (element_spark, {})
ICONS["snow"] = (element_frost, {})


@icon("heart")
def _heart(s):
    """Corazón de piedra viva: las murallas que se curan."""
    s.add(puff(HEART, 0.42, 0.5), Mat(ramp(("y", -0.8, 0.8), "#1f8a52", "#5fd64a", "#c4f77a"), 0.9, 18, glass=0.35, glow=0.2, halo=0.5))
    s.add(box(0.12, 0.32, 0.07, 0.04).at(0, 0.08, 0.42) | box(0.32, 0.12, 0.07, 0.04).at(0, 0.08, 0.42), Mat("#f6fff0", 0.2, glow=0.7, halo=0.4))


@icon()
def thorn(s):
    """Corona de zarza con espinas."""
    vine = Mat("#a03a62", 0.35, 16, shade="#3a1040")
    tip = Mat(ramp((lambda v: np.hypot(v[..., 0], v[..., 1]), 0.66, 1.05), "#ff5a78", "#ffe0d0"), 0.6, 18, glow=0.2, halo=0.5)
    a = np.linspace(0, 2 * np.pi, 49)
    for k in (0, np.pi):
        r = 0.60 + 0.09 * np.sin(4 * a + k)
        s.add(tube(np.stack([np.cos(a) * r, np.sin(a) * r, 0.10 * np.cos(4 * a + k)], 1), 0.115, smooth=False), vine)
    for i in range(10):
        t = i * np.pi / 5 + 0.2
        d, n = np.array([np.cos(t), np.sin(t)]), np.array([-np.sin(t), np.cos(t)])
        ln = 1.04 if i % 2 else 0.94
        s.add(tube([(*(d * 0.62), 0.05), (*(d * ln + n * 0.10), 0.05)], (0.15, 0.008), smooth=False), tip)
        if i % 2:
            s.add(tube([(*(d * 0.58), 0.05), (*(d * 0.26 - n * 0.06), 0.10)], (0.12, 0.008), smooth=False), tip)


@icon("skull")
def _skull(s):
    skull(s)


@icon()
def comet(s):
    t = np.array([-0.7071, 0.7071])
    n = np.array([0.7071, 0.7071])
    for a, ln, r, c in ((0, 1.55, 0.26, "#8fd0ff"), (0.26, 1.15, 0.15, "#5a78ff"), (-0.26, 1.2, 0.15, "#b98aff")):
        o = np.array([0.34, -0.34])
        s.add(tube([(*(o + n * a), 0), (*(o + n * a * 0.9 + t * ln * 0.5), 0), (*(o + n * a * 0.5 + t * ln), 0)], (r, r * 0.6, 0.01), 5), Mat(c, 0.1, glow=0.65, halo=0.7, line=False))
    s.add(poly(star_pts(5, 1.0, 0.48, 14), 0.42, 0.03, bevel=0.38).size(0.62).at(0.36, -0.36, 0.2), Mat(ramp(("y", -0.9, 0.2), "#ffb02e", "#ffe25a", "#fffbd0"), 0.5, 18, glow=0.45, halo=1.0, shade="#d0701c"))


@icon("legacy_star")
def _shooting(s):
    comet(s)


@icon()
def moon(s):
    a = np.radians(np.linspace(62, 298, 22))
    b = np.radians(np.linspace(285, 75, 18))
    q = np.vstack([np.stack([np.cos(a), np.sin(a)], 1) * 0.95, np.stack([np.cos(b) * 0.72 + 0.36, np.sin(b) * 0.76], 1)])
    s.add(puff(q, 0.34, 0.34, 0).bump(0.006, 8, 3), Mat("#ffe9a8", 0.3, 14, glow=0.25, halo=0.6, shade="#a8649a"))
    sparkle(s, 0.52, 0.34, 0.1, 0.30, "#ffffff", 0.9)
    sparkle(s, 0.70, -0.28, 0.1, 0.18, "#c8d8ff", 0.8)


# --- Herencia -------------------------------------------------------------------------------


@icon()
def legacy_fury(s):
    flame(s, 0.62, -0.56, -0.28, -0.1, "red", 0.6)
    flame(s, 0.62, 0.56, -0.28, -0.1, "red", 0.6, True)
    flame(s, 1.0, 0, 0.06, 0.2)


@icon()
def legacy_interest(s):
    """Hucha de barro con maná dentro."""
    m = Mat("#ff8fb8", 0.6, 16, shade="#9a2f78")
    s.add(ball(0.78, 0.60, 0.54).at(0.04, -0.10, 0).melt(ball(0.24, 0.24, 0.2).at(-0.70, -0.06, 0.16), 0.12), m)
    for x in (-0.36, 0.42):
        s.add(tube([(x, -0.50, 0.14), (x, -0.82, 0.14)], (0.17, 0.15), smooth=False), m)
    for x in (-0.44, 0.0):
        s.add(poly([(-0.17, -0.10), (0.15, -0.10), (-0.10, 0.28)], 0.08, 0.05).at(x, 0.48, 0.05), m)
    for x in (-0.82, -0.68):
        s.add(ball(0.045, 0.07, 0.04).at(x, -0.05, 0.37), Mat("#8a2460", 0, line=False))
    s.add(ball(0.075, 0.09, 0.05).at(-0.42, 0.10, 0.48), Mat("#2a0f30", 1))
    s.add(tube([(0.76, 0.0, 0), (0.98, 0.10, 0), (0.92, 0.28, 0), (0.80, 0.18, 0)], 0.05, 4), m)
    s.add(poly(star_pts(4, 0.24, 0.09), 0.04, 0.02).at(0.18, -0.12, 0.53), GOLD_SOFT)
    drop(s, 0.36, 0.22, 0.78, 0.1)


@icon()
def legacy_mana(s):
    """Bolsillo con maná."""
    drop(s, 0.62, 0.0, 0.42, -0.05)
    s.add(poly([(-0.74, 0.12), (0.74, 0.12), (0.68, -0.56), (0.30, -0.92), (-0.30, -0.92), (-0.68, -0.56)], 0.26, 0.14, smooth=5).at(0, 0, 0.12), Mat("#4668d8", 0.2, 14))
    s.add(box(0.80, 0.12, 0.30, 0.09).at(0, 0.10, 0.14), GOLD)
    s.add(poly(star_pts(4, 0.28, 0.10), 0.05, 0.02).at(0, -0.42, 0.40), GOLD_SOFT)


@icon("legacy_owl")
def _legacy_owl(s):
    owl(s, "#a9c4ff", "#ffffff", "#8ff2ff", 0.6)
    s.add(puff(HEART, 0.3, 0.5).size(0.22).at(0, -0.42, 0.72), Mat("#ff7ad0", 0.6, glow=0.4, halo=0.5))


# --- Ratón ----------------------------------------------------------------------------------


def mouse(s, left=False, right=False):
    body = Mat("#e9edff", 0.5, 16, shade="#7079b8")
    egg = ball(0.66, 0.96, 0.42)
    top = box(2, 1, 2, 0.0).at(0, 1.14, 0)
    s.add(egg - top.grow(0.02) - box(0.0, 0, 0, 0), body)
    hot = Mat("#ff9430", 0.6, 16, glow=0.45, halo=0.7, shade="#b0401c")
    for k, on in ((-1, left), (1, right)):
        s.add(egg & top & box(1, 2, 2, 0.0).at(k * 1.03, 0, 0), hot if on else body)
    s.add(tube([(0, 0.42, 0.38), (0, 0.66, 0.30)], 0.09, smooth=False), Mat("#3a3f78", 0.5))


@icon()
def mouse_idle(s):
    mouse(s)


@icon()
def mouse_left(s):
    mouse(s, True)


@icon()
def mouse_right(s):
    mouse(s, False, True)


@icon()
def mouse_both(s):
    mouse(s, True, True)


# --- Escudos de rango -----------------------------------------------------------------------

SHIELD = [(-0.78, 0.92), (-0.30, 0.98), (0, 1.02), (0.30, 0.98), (0.78, 0.92), (0.80, 0.30), (0.68, -0.28), (0.40, -0.72), (0, -1.02),
          (-0.40, -0.72), (-0.68, -0.28), (-0.80, 0.30)]
# Borde, campo, campo oscuro: los colores de `data/ranks/*.tres`.
RANKS = [("#aab6d2", "#4f86c8", "#284b86"), ("#aab6d2", "#3f9ad8", "#2a5da8"), ("#e0b060", "#8558d8", "#4a2f9a"),
         ("#f2ab2e", "#c8562a", "#8a3f1a"), ("#f2ab2e", "#c23fa8", "#6a1f6e"), ("#ffcf5a", "#4a3aa0", "#241a5e")]


def _crown(s):
    for x, h in ((-0.42, 0.34), (-0.22, 0.12), (0, 0.44), (0.22, 0.12), (0.42, 0.34)):
        if h > 0.2:
            s.add(ball(0.085).at(x, h + 0.06, 0.32), Mat("#ffffff", 1, 20, glow=0.5, halo=0.6))
    s.add(poly([(-0.42, -0.34), (0.42, -0.34), (0.44, 0.34), (0.20, 0.02), (0, 0.44), (-0.20, 0.02), (-0.44, 0.34)], 0.1, 0.04).at(0, 0, 0.28), GOLD_SOFT)
    for x in (-0.24, 0, 0.24):
        s.add(ball(0.075, 0.075, 0.06).at(x, -0.20, 0.40), Mat("#ff5a8a" if x else "#5fd0ff", 1, 20, glow=0.4, halo=0.3))


def _peak(s):
    s.add(cut([(0.80, 0.62, 0.5, 0.30), (-0.80, 0.62, 0.5, 0.30), (0, -1, 0, 0.38), (0.2, 0.3, 1, 0.26), (-0.3, 0.2, 1, 0.24), (0, 0, -1, 0.1)], 0.01).size(0.72).at(0, -0.16, 0.24), Mat("#d8c0b0", 0.2, 14, shade="#5a3050"))
    fireball(s, 0.24, 0.04, 0.34, 0.4)


def crest(rank):
    rim, field, deep = RANKS[rank]

    def f(s):
        s.add(poly(SHIELD, 0.14, 0.06, smooth=5) - poly(np.asarray(SHIELD) * 0.80, 1, 0.0, smooth=5), Mat(rim, 0.8, 26, metal=0.9))
        s.add(puff(np.asarray(SHIELD) * 0.86, 0.12, 0.5, 5), Mat(ramp(("y", -0.8, 0.8), deep, field), 0.5, 14))
        z = 0.32
        [lambda: flame(s, 0.56, 0, 0.04, z, "blue"), lambda: snow(s, 0.52, 0, 0.08, z), lambda: bolt(s, 0.62, 0, 0.06, z),
         lambda: _peak(s), lambda: arcane(s, 0.50, 0, 0.10, z, "#ff6ad0", "#ffc8f0"), lambda: _crown(s)][rank]()

    return f


for _k in range(6):
    ICONS[f"rank_{_k}"] = (crest(_k), {})


# --- Retrato del mago: cuerpo y sombrero aparte, para que se mezan ---------------------------

CLOTH = [("#4a4aa8", "#4f86c8"), ("#3f5cb8", "#3f9ad8"), ("#5a3cb8", "#8558d8"), ("#8a3a4a", "#e0702e"), ("#7a2f98", "#e055b8"), ("#5a4a9a", "#e8b040")]
GEMS = ["#2f97e3", "#7fe7ff", "#c79bff", "#ff8a3a", "#ff7ad9", "#ffffff"]


def wizard_body(rank):
    def f(s):
        cloth, trim = CLOTH[rank]
        c = Mat(cloth, 0.12, 12)
        s.add(ball(0.98, 0.66, 0.5).at(0, -1.12, -0.1), c)
        s.add(ball(0.62, 0.66, 0.42).at(0, -0.28, -0.05), c)
        s.add(ball(0.48, 0.48, 0.30).at(0, -0.20, 0.16), Mat("#1b1236", 0.0, shade="#0e0a22"))
        hair = Mat("#dfe4f7", 0.2, 14, shade="#7d84b8")
        beard = [(-0.42, -0.44), (-0.18, -0.38), (0.18, -0.38), (0.42, -0.44), (0.38, -0.66), (0.20, -0.86), (0.03, -1.10), (-0.18, -0.88), (-0.38, -0.66)]
        s.add(puff(beard, 0.24, 0.24, 5).at(0, 0, 0.32), hair)
        for x0, x1 in ((-0.22, -0.08), (-0.02, 0.02), (0.20, 0.10)):
            s.add(tube([(x0, -0.56, 0.53), (x0 * 0.9 + 0.02, -0.72, 0.55), (x1, -0.92, 0.48)], (0.02, 0.045, 0.01), 5), hair)
        for k in (-1, 1):
            s.add(tube([(0, -0.46, 0.50), (k * 0.18, -0.50, 0.52), (k * 0.38, -0.40, 0.44)], (0.08, 0.09, 0.02), 5), hair)
            s.add(tube([(k * 0.60, -0.62, 0.2), (k * 0.40, -0.98, 0.42), (k * 0.10, -1.3, 0.46)], 0.075, 5), Mat(trim, 0.6, 20, metal=0.4))

    return f


def wizard_hat(rank):
    def f(s):
        cloth, trim = CLOTH[rank]
        c = Mat(cloth, 0.12, 12)
        s.add(ball(0.98, 0.20, 0.62).turn(pitch=10).at(0, 0.16, 0.1), c)
        s.add(tube([(0, 0.16, 0.05), (0.0, 0.46, 0.05), (0.05, 0.72, 0.05), (0.24, 0.86, 0.05), (0.46, 0.74, 0.1)], (0.56, 0.40, 0.24, 0.15, 0.05), 6) & box(2, 1, 2, 0).at(0, 1.14, 0), c)
        s.add(torus(0.525, 0.085).turn(pitch=78).at(0, 0.30, 0.08), GOLD if rank > 1 else IRON)
        gem(s, 0.30, 0, 0.27, 0.62, GEMS[rank], 0.6)

    return f


for _k in range(6):
    ICONS[f"wizard_body_{_k}"] = (wizard_body(_k), {"fit": False})
    ICONS[f"wizard_hat_{_k}"] = (wizard_hat(_k), {"fit": False})


@icon()
def mic(s):
    m = Mat("#f4f6ff", 0.5, 18, shade="#8088bc")
    s.add(tube([(0, 0.02, 0), (0, 0.62, 0)], 0.32, smooth=False), m)
    s.add(tube([(-0.54, 0.14, 0), (-0.42, -0.30, 0), (0, -0.50, 0), (0.42, -0.30, 0), (0.54, 0.14, 0)], 0.085, 6), m)
    s.add(tube([(0, -0.5, 0), (0, -0.86, 0)], 0.09, smooth=False) | box(0.36, 0.09, 0.14, 0.08).at(0, -0.90, 0), m)


@icon()
def mic_off(s):
    mic(s)
    s.add(tube([(-0.78, 0.80, 0.5), (0.78, -0.80, 0.5)], 0.10, smooth=False), Mat("#ffffff", 0.3, glow=0.5, halo=0))
