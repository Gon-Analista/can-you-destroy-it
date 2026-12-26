"""Los avanzados de la horda: lobo, chamán, medusa, erizo, gólem y caballero (ver `horde_rig.Beast`).

Casi todos salen con un escudo elemental (`defense/foe_ward.gd`), así que llevan un color dominante
propio y una silueta que se reconoce aunque el escudo los tape."""

import math

import numpy as np
from mathutils import Vector

import critters as C
import horde_clips as K
from critters import crystal, fang, spot
from forge import box, extrude, hoop, lathe, place, rot, star
from horde_clips import keys, snap, stand, step, wave
from horde_parts import (
    GOLD, GOLD_L, HORN, HORN_D, IRON, IRON_D, IRON_L, LEATHER, LEATHER_L, RUBY, STONE, STONE_D, STONE_L, WOOD, WOOD_D,
    WOOD_L, ear, horn, rivets, rock, skin_grade, strap, tusk,
)
from horde_rig import Beast, glowing, pat
from horde_small import carve, claws, fingers, sided, skel_eyes, toes
from kit import Geo, ball, bvh, chisel, dark, facet, join, light, mix, on_skin, rgb, sculpt, sstep, tube

BACK = (0, 0, 1)
ELBOW = {"R": (0.2, 0.0, 1.0), "L": (-0.2, 0.0, 1.0)}


def lock(p, o, down, ln, r, col, sway=0.4) -> Geo:
    """Mechón de pelo: sale hacia `o` y cae hacia `down`."""
    p, o, down = (np.asarray(q, float) for q in (p, o, down))
    t = tube([p - o * 0.02, p + o * ln * 0.35 + down * ln * 0.4, p + o * ln * 0.45 + down * ln], [r, r * 0.9, r * 0.06], 5, 6, 0.45, hint=o)
    return pat(facet(t.paint(mix(dark(col, 0.3), light(col, 0.15), sstep(0.1, 0.9, t.along)), 0.0, t.along * sway)), "pelo")


# --- Lobo ------------------------------------------------------------------------------------


def lobo(d, eye):
    """Lobo de niebla: hocico largo que se abre, crin erizada, cola de pluma y galope tendido."""
    m = Beast()
    sk = m.skel
    rng = np.random.default_rng(21)
    fur, pale, mane = d["body_color"], d["belly_color"], d["accent_color"]
    sk.bone("pelvis", None, (0, 0.6, 0.36), (0, 0.6, 0.46), 0.2)
    sk.bone("chest", "pelvis", (0, 0.61, 0.12), (0, 0.6, -0.1), 0.24)
    sk.bone("neck", "chest", (0, 0.68, -0.18), (0, 0.78, -0.32), 0.17)
    sk.bone("head", "neck", (0, 0.82, -0.36), (0, 0.78, -0.62), 0.15)
    sk.bone("jaw", "head", (0, 0.755, -0.44), (0, 0.7, -0.78))
    sk.bone("tail0", "pelvis", (0, 0.66, 0.58), (0, 0.62, 0.7), 0.07).bone("tail1", "tail0", (0, 0.6, 0.78)).bone("tail2", "tail1", (0, 0.55, 0.98))
    sk.pair("ear", "head", (0.09, 0.93, -0.36), (0.14, 1.12, -0.33), 0.0)
    sk.limb(("thighF", "shinF", "footF"), "chest", [(0.14, 0.5, -0.1), (0.15, 0.3, -0.04), (0.15, 0.06, -0.1), (0.15, 0.03, -0.2)], (0.11, 0.06, 0.06))
    sk.limb(("thighB", "shinB", "footB"), "pelvis", [(0.13, 0.52, 0.42), (0.15, 0.27, 0.52), (0.15, 0.06, 0.42), (0.15, 0.03, 0.32)], (0.13, 0.06, 0.06))
    parts = [
        ball((0, 0.6, 0.0), (0.215, 0.24, 0.27), 14, 20), ball((0, 0.62, 0.24), (0.17, 0.175, 0.26), 12, 18), ball((0, 0.61, 0.43), (0.18, 0.19, 0.17), 12, 18),
        tube([(0, 0.66, -0.12), (0, 0.76, -0.26), (0, 0.82, -0.36)], [0.2, 0.17, 0.14], 9, 14),
        ball((0, 0.84, -0.42), (0.15, 0.13, 0.15), 12, 18), tube([(0, 0.82, -0.48), (0, 0.8, -0.62), (0, 0.79, -0.76)], [0.1, 0.075, 0.055], 9, 12),
        tube([(-0.125, 0.955, -0.45), (-0.06, 0.915, -0.525), (0, 0.885, -0.55), (0.06, 0.915, -0.525), (0.125, 0.955, -0.45)], [0.024, 0.036, 0.03, 0.036, 0.024], 13, 9),
        tube([(0, 0.66, 0.56), (0, 0.62, 0.7)], [0.07, 0.055], 6, 10),
    ]
    for s in (-1, 1):
        f = np.array([s, 1, 1])
        parts += [
            tube([np.array(q) * f for q in ((0.13, 0.54, -0.1), (0.16, 0.42, -0.06), (0.15, 0.3, -0.04), (0.15, 0.17, -0.07), (0.15, 0.06, -0.1))], [0.12, 0.085, 0.052, 0.043, 0.042], 13, 11),
            tube([np.array(q) * f for q in ((0.11, 0.55, 0.42), (0.15, 0.4, 0.42), (0.15, 0.27, 0.51), (0.15, 0.15, 0.47), (0.15, 0.06, 0.42))], [0.14, 0.115, 0.05, 0.04, 0.042], 13, 11),
        ]
        for z in (-0.1, 0.42):
            parts += [ball((0.15 * s, 0.04, z - 0.04), (0.056, 0.038, 0.075), 8, 11)]
            parts += [ball((0.15 * s + 0.032 * q, 0.03, z - 0.105 + 0.012 * abs(q)), (0.023, 0.026, 0.036), 6, 8) for q in (-1, 0, 1)]
    g = sculpt(parts, 0.0135, 3000, 3, cut_floor=0.004)
    x, y, z = np.abs(g.v[:, 0]), g.v[:, 1], g.v[:, 2]
    c = mix(dark(fur, 0.12), light(fur, 0.12), sstep(0.2, 0.9, y))
    c = mix(c, dark(mane, 0.05), sstep(0.7, 0.82, y) * (1 - sstep(0.02, 0.13, x)) * sstep(-0.42, -0.3, z))
    under = (1 - sstep(0.42, 0.56, y)) * sstep(0.34, 0.42, y) * (x < 0.14)
    c = mix(c, pale, np.maximum(under, (1 - sstep(0.76, 0.86, y)) * sstep(-0.44, -0.56, z)) * 0.8)
    c = mix(c, dark(mane, 0.2), (1 - sstep(0.05, 0.2, y)) * 0.75)
    c = mix(c, dark(mane, 0.25), (1 - sstep(0.6, 1.2, np.hypot((x - 0.07) / 0.06, (y - 0.865) / 0.06))) * sstep(-0.44, -0.5, z) * 0.85)
    m.skin = pat(carve(g.paint(c), 260), "pelo")
    tree = bvh(m.skin)
    # Mandíbula de verdad, con su fila de dientes.
    jaw = sculpt([tube([(0, 0.745, -0.42), (0, 0.715, -0.58), (0, 0.715, -0.735)], [0.085, 0.058, 0.04], 9, 12, 0.7)], 0.011, 420, 3)
    m.extras.append((pat(carve(jaw.paint(mix(fur, pale, 0.65)), 40), "pelo"), "jaw"))
    m.inside = [(tube([(0, 0.752, -0.44), (0, 0.742, -0.6), (0, 0.735, -0.72)], [0.06, 0.045, 0.028], 8, 9, 0.35).paint(C.MOUTH_IN, 0.6), "jaw")]
    tg = tube([(0, 0.76, -0.46), (0, 0.757, -0.6), (0, 0.735, -0.735)], [0.03, 0.036, 0.024], 8, 9, 0.35)
    m.inside.append((tg.paint(C.TONGUE, 0.9), "jaw"))
    m.eye_on = "head"
    for s in (-1, 1):
        for zz, w, ln, on in ((-0.735, 0.013, 0.07, "head"), (-0.66, 0.009, 0.035, "head"), (-0.6, 0.009, 0.032, "head"), (-0.71, 0.012, 0.055, "jaw"), (-0.63, 0.008, 0.028, "jaw")):
            xx = (0.034 + (zz + 0.735) * 0.22) * s
            m.teeth.append((fang((xx, 0.762, zz), w, ln) if on == "head" else tusk((xx * 0.92, 0.735, zz), w, ln, (0, 0, 0)), on))
    m.extras.append((ball((0, 0.825, -0.8), (0.036, 0.028, 0.03), 8, 11).paint(rgb("#1c1a2a"), 0.9), "head"))
    for s, n in ((-1, "L"), (1, "R")):
        m.extras += [(e, "ear" + n) for e in ear((0.085 * s, 0.93, -0.37), (0.15 * s, 1.13, -0.34), 0.058, dark(fur, 0.15), dark(d["cheek_color"], 0.35), 0.25, 0.45)]
        for k in range(5):
            m.extras.append((lock((0.13 * s, 0.86 - 0.05 * k, -0.37 + 0.012 * k), (s * 0.9, 0.1 - 0.12 * k, 0.1), (0.25 * s, -0.5, 0.75), 0.13, 0.034, mix(fur, pale, 0.25 + 0.12 * k)), "head"))
        m.extras += [(claws((0.15 * s, 0.028, -0.035), 0.05, 0.13, 3, 0.012, 0.045, HORN), "footF" + n), (claws((0.15 * s, 0.028, 0.485), 0.05, 0.13, 3, 0.012, 0.045, HORN), "footB" + n)]
        for k in range(4):
            m.extras.append((lock((0.17 * s, 0.4 - 0.035 * k, 0.5 + 0.02 * k), (0.5 * s, 0, 0.8), (0, -0.7, 0.5), 0.1, 0.03, mix(fur, mane, 0.4)), "thighB" + n))
            m.extras.append((lock((0.155 * s, 0.36 - 0.035 * k, -0.01), (0.4 * s, 0, 0.8), (0, -0.7, 0.4), 0.09, 0.026, mix(fur, mane, 0.4)), "thighF" + n))
    # Crin erizada de la nuca a la grupa y gorguera clara.
    for k in range(30):
        u = (k // 2) / 14
        s = 1 if k % 2 else -1
        z_ = -0.3 + 0.78 * u
        y_ = 0.95 - 0.2 * min(1.0, u * 2.2) + 0.02 * math.sin(u * 5)
        on = "neck" if u < 0.22 else ("chest" if u < 0.6 else "pelvis")
        m.extras.append((lock((0.035 * s, y_, z_), (0.35 * s, 1.0, 0.25), (0.1 * s, 0.05, 1.0), 0.2 - 0.09 * u, 0.045, mix(mane, light(mane, 0.3), rng.uniform(0, 1)), 0.6), on))
    for k in range(18):
        a = math.radians(-105 + 210 * (k % 9) / 8)
        row = k // 9
        o = np.array([math.sin(a), -0.25, -math.cos(a) * 0.7])
        m.extras.append((lock(np.array([0, 0.66 - 0.07 * row, -0.14 + 0.02 * row]) + o * (0.19, 0.12, 0.17), o, (0, -1.0, 0.15), 0.15, 0.05, mix(pale, fur, 0.15 + 0.3 * (k % 2))), "chest"))
    # Cola de pluma en tres tramos, con la punta clara.
    for i, (a, b, r) in enumerate((((0, 0.62, 0.66), (0, 0.6, 0.8), 0.075), ((0, 0.6, 0.78), (0, 0.56, 0.98), 0.1), ((0, 0.55, 0.96), (0, 0.53, 1.22), 0.09))):
        a, b = np.array(a), np.array(b)
        t = tube([a, (a + b) / 2, b], [r * 0.8, r, r * (0.9 if i < 2 else 0.05)], 8, 10)
        col = mix(mix(fur, mane, 0.4), pale, 0.0 if i < 2 else sstep(0.2, 0.8, t.along))
        m.extras.append((pat(facet(t.paint(col, 0.0, t.along * 0.2)), "pelo"), f"tail{i}"))
        for k in range(7):
            q = math.tau * k / 7 + i
            o = np.array([math.cos(q), math.sin(q), 0.2])
            m.extras.append((lock(a + (b - a) * 0.5 + o * r * 0.8, o, (0, -0.1, 1.0), 0.15, 0.04, mix(mane if k % 2 else fur, pale, 0.5 * (i == 2)), 0.5), f"tail{i}"))
    # Collar de hierro roto con su cadena: se escapó de alguien.
    m.extras.append((pat(hoop(0.2, 0.024, IRON_L, (0, 0.735, -0.235), (0, 0.62, -0.78), 20, 6, 0.7), "metal"), "neck"))
    for k in range(4):
        m.extras.append((hoop(0.024, 0.0075, IRON, (0.03, 0.52 - 0.038 * k, -0.33 + 0.004 * k), (k % 2, 0, 1 - k % 2 + 0.01), 9, 5, 0.7), "neck"))
    m.eyes = [((-0.075, 0.868, -0.505), 1.0), ((0.075, 0.868, -0.505), 1.0)]
    m.mouth = None
    sk.tip["jaw"] = np.array([0, 0.75, -0.76])
    m.jaw = lambda q: q.turn("jaw", -36).turn("head", 10)
    m.cheeks = None
    m.lid = dark(mane, 0.1)
    m.pupil = (0.6, 1.1)
    m.hit = ((0, 0.62, 0.0), 0.45)
    skel_eyes(m)
    m.stride = 0.62 / 0.4

    def feet(p):
        stand(p, ("F",), BACK)
        stand(p, ("B",), BACK)

    def ears(p, x):
        p.both("ear", x, 0, 0)

    def walk(p, t):
        """Galope: se estira en el aire y se encoge al recoger las patas."""
        a, b = wave(t), wave(t, 0.25)
        p.move("pelvis", 0, 0.03 + 0.05 * wave(t, 0.1), 0).turn("pelvis", 9 * b)
        p.turn("chest", -14 * b + 2).turn("neck", 6 + 8 * wave(t, 0.35)).turn("head", 8 * wave(t, 0.5) - 4)
        ears(p, 26 + 6 * a)
        for i, n in enumerate(("tail0", "tail1", "tail2")):
            p.turn(n, 10 + 13 * wave(t, 0.2 + 0.13 * i), 5 * wave(t, 0.1 * i))
        for s, o in (("R", 0.0), ("L", 0.13)):
            step(p, s, t + o, 0.62, 0.17, "B", BACK, 0.4, 44)
            step(p, s, t + o + 0.52, 0.62, 0.17, "F", BACK, 0.4, 44)

    def idle(p, t):
        a = wave(t)
        p.move("pelvis", 0, -0.02 + 0.01 * a, 0).turn("chest", 3 + 2 * a).turn("neck", -14 + 4 * wave(t, 0.2), 10 * wave(t, 0.4)).turn("head", 12 - 3 * a, 0, 6 * wave(t, 0.3))
        ears(p, 4 * wave(3 * t))
        K.tail(p, ("tail0", "tail1", "tail2"), t, 12, 4)
        feet(p)

    def attack(p, t):
        """Se agazapa, salta con las manos por delante y cierra las fauces."""
        low = keys(t, (0, 0), (0.4, 1), (0.48, 1), (0.56, 0), (1, 0))
        hit = snap(t, (0, 0), (0.44, 0), (0.56, 1), (0.72, 0.8), (1, 0))
        p.move("pelvis", 0, -0.13 * low + 0.1 * hit, 0.12 * low - 0.3 * hit).turn("pelvis", -6 * low + 12 * hit).turn("chest", -6 * low + 14 * hit)
        p.turn("neck", -10 * low - 14 * hit).turn("head", 16 * low - 6 * hit)
        ears(p, 40 * max(low, hit))
        K.tail(p, ("tail0", "tail1", "tail2"), 2 * t, 6, 10)
        stand(p, ("B",), BACK)
        for s, k in (("R", 1), ("L", -1)):
            p.reach([f"{b}F{s}" for b in K.LEG], p.s.at["footF" + s] + np.array([0.03 * k, 0.3, -0.4]) * hit, K.euler(-40 * hit), BACK)

    def flail(p, t):
        p.turn("neck", 14 * wave(3 * t), 10 * wave(2 * t))
        K.tail(p, ("tail0", "tail1", "tail2"), 3 * t, 26, 20)
        K.flail_limbs(p, t, (), [f"thigh{g}{s}" for g in "FB" for s in "RL"], 45)

    def stun(p, t):
        p.move("pelvis", 0, -0.04, 0).turn("chest", 4 * wave(t), 0, 6 * wave(t, 0.25)).turn("neck", 10 * wave(t, 0.1) - 14, 0, 14 * wave(t, 0.35)).turn("head", 10 * wave(t, 0.3), 0, 18 * wave(t))
        ears(p, 50)
        feet(p)

    m.clips = {"walk": (0.5, True, walk), "idle": (1.8, True, idle), "attack": (0.6, False, attack), "claw": (0.6, False, attack),
               "stun": (1.2, True, stun), "flail": (0.6, True, flail)}
    return m


# --- Chamán ----------------------------------------------------------------------------------


def chaman(d, eye):
    """Chamán de hueso: máscara de calavera con cornamenta, manto de plumas y báculo con un orbe que late."""
    m = Beast()
    sk = m.skel
    rng = np.random.default_rng(33)
    skin, bone, cloth, glow = d["body_color"], d["belly_color"], d["accent_color"], d["iris_color"]
    sk.bone("pelvis", None, (0, 0.27, 0.02), (0, 0.32, 0.02), 0.17)
    sk.bone("chest", "pelvis", (0, 0.4, 0.02), (0, 0.54, 0.0), 0.17)
    sk.bone("head", "chest", (0, 0.6, -0.04), (0, 0.76, -0.08), 0.2)
    sk.bone("jaw", "head", (0, 0.61, -0.12), (0, 0.55, -0.32))
    sk.limb(("arm", "fore", "hand"), "chest", [(0.15, 0.53, 0.0), (0.29, 0.42, 0.02), (0.37, 0.33, -0.11), (0.39, 0.29, -0.16)], (0.07, 0.055, 0.06))
    sk.limb(("thigh", "shin", "foot"), "pelvis", [(0.08, 0.24, 0.01), (0.1, 0.14, -0.03), (0.1, 0.045, 0.01), (0.1, 0.03, -0.1)], (0.0, 0.0, 0.05))
    sk.bone("cape", "chest", (0, 0.55, 0.12), (0, 0.1, 0.26))
    parts = [ball((0, 0.48, 0.01), (0.17, 0.15, 0.14), 12, 18), ball((0, 0.33, 0.01), (0.19, 0.15, 0.17), 12, 18), ball((0, 0.7, -0.04), (0.19, 0.17, 0.18), 12, 18)]
    for s in (-1, 1):
        f = np.array([s, 1, 1])
        parts.append(tube([np.array(q) * f for q in ((0.12, 0.54, 0), (0.22, 0.48, 0.02), (0.29, 0.42, 0.02), (0.33, 0.37, -0.05), (0.37, 0.33, -0.11))], [0.062, 0.05, 0.044, 0.048, 0.036], 12, 10))
        parts.append(ball(np.array((0.385, 0.315, -0.135)) * f, (0.042, 0.045, 0.045), 8, 11))
        parts += [sided(q, s) for q in fingers((0.39, 0.3, -0.16), (0.1, -0.8, -0.5), (0.2, 0.2, 1), 0.017, 0.07, 3, (-0.6, -0.4, -0.4))]
        parts += [tube([np.array(q) * f for q in ((0.08, 0.26, 0), (0.1, 0.14, -0.03), (0.1, 0.05, 0.0))], [0.07, 0.05, 0.04], 8, 10)]
        parts += [sided(q, s) for q in toes((0.1, 0.038, 0.0), 0.062, 0.13)]
    g = sculpt(parts, 0.0135, 2000, 3, cut_floor=0.004)
    m.skin = pat(carve(g.paint(mix(dark(skin, 0.35), light(skin, 0.1), sstep(0.0, 0.7, g.v[:, 1])), 0.1), 160), "poros")
    # La calavera: hocico largo de ciervo, cuencas hondas y dientes.
    skull = sculpt([ball((0, 0.76, -0.09), (0.215, 0.175, 0.2), 14, 20), tube([(0, 0.73, -0.2), (0, 0.67, -0.34), (0, 0.63, -0.45)], [0.125, 0.09, 0.062], 9, 14),
                    tube([(-0.17, 0.85, -0.18), (-0.07, 0.835, -0.265), (0, 0.82, -0.28), (0.07, 0.835, -0.265), (0.17, 0.85, -0.18)], [0.035, 0.05, 0.035, 0.05, 0.035], 12, 9),
                    ball((0.15, 0.69, -0.17), (0.06, 0.045, 0.09), 8, 11), ball((-0.15, 0.69, -0.17), (0.06, 0.045, 0.09), 8, 11)], 0.013, 1500, 2)
    x, y, z = np.abs(skull.v[:, 0]), skull.v[:, 1], skull.v[:, 2]
    c = mix(dark(bone, 0.3) * (1.0, 0.94, 0.85), light(bone, 0.25), sstep(0.6, 0.88, y))
    hole = 1 - sstep(0.7, 1.15, np.hypot((x - 0.09) / 0.085, (y - 0.765) / 0.075))
    c = mix(c, rgb("#2a1830"), hole * sstep(-0.12, -0.18, z) * 0.95)
    crack = np.exp(-(((x - 0.035 - 0.02 * np.sin(y * 60)) / 0.006) ** 2)) * sstep(0.84, 0.88, y)
    c = mix(c, dark(bone, 0.6), crack * 0.8)
    paint_ = np.exp(-(((y - 0.715 + 0.1 * (z + 0.3)) / 0.013) ** 2)) * sstep(-0.2, -0.26, z)
    c = mix(c, cloth, paint_ * 0.85)
    skull = pat(carve(skull.paint(c, 0.25), 130), "poros")
    st = bvh(skull)
    m.extras.append((skull, "head"))
    for s in (-1, 1):
        q, _ = on_skin(st, 0.026 * s, 0.645)
        m.extras.append((ball(q, (0.014, 0.022, 0.012), 6, 8).paint(rgb("#2a1830")), "head"))
        for k in range(4):
            zz = -0.42 + 0.045 * k
            m.teeth.append((fang((0.038 * s + 0.014 * s * k, 0.612 + 0.011 * k, zz), 0.012, 0.045 if k else 0.06), "head"))
    jaw = tube([(0, 0.6, -0.14), (0, 0.565, -0.28), (0, 0.565, -0.4)], [0.095, 0.066, 0.04], 9, 11, 0.55)
    m.extras.append((pat(facet(jaw.paint(mix(dark(bone, 0.25), bone, jaw.along), 0.25)), "poros"), "jaw"))
    for s in (-1, 1):
        for k in range(3):
            m.teeth.append((tusk((0.034 * s + 0.01 * k * s, 0.585, -0.385 + 0.045 * k), 0.01, 0.036, (0, 0, 0)), "jaw"))
    # Cornamenta con cintas y dijes.
    for s in (-1, 1):
        f = np.array([s, 1, 1])
        a = [np.array(q) * f for q in ((0.12, 0.89, -0.06), (0.24, 1.02, 0.02), (0.34, 1.16, 0.0), (0.33, 1.33, -0.06))]
        m.extras.append((horn(a, [0.04, 0.034, 0.026, 0.004], 7, 18, 8, WOOD_D, HORN), "head"))
        for p0, p1, p2 in (((0.23, 1.01, 0.01), (0.3, 1.0, -0.09), (0.33, 1.07, -0.17)), ((0.32, 1.12, 0.0), (0.43, 1.16, 0.0), (0.48, 1.25, 0.02)), ((0.34, 1.2, -0.02), (0.27, 1.26, -0.06), (0.25, 1.34, -0.07))):
            m.extras.append((horn([np.array(q) * f for q in (p0, p1, p2)], [0.024, 0.018, 0.003], 3, 9, 7, WOOD_L, HORN), "head"))
        for k, (px, py) in enumerate(((0.44, 1.16), (0.3, 1.09))):
            ln = 0.16 + 0.05 * k
            t = tube([(px * s, py, 0.0), (px * s, py - ln, 0.01)], [0.005, 0.005], 4, 5).paint(LEATHER)
            b = [t, ball((px * s, py - ln * 0.55, 0.01), 0.018, 6, 8).paint(cloth if k else GOLD_L, 0.6), extrude([(0, 0.02), (0.028, -0.03), (0, -0.12), (-0.028, -0.03)], 0.008, light(cloth, 0.2) if k else skin, (px * s, py - ln, 0.01))]
            q = join(b)
            q.sway = np.clip((py - q.v[:, 1]) / (ln + 0.12), 0, 1) * 0.6
            m.extras.append((q, "head"))
        m.extras += [(e, "head") for e in ear((0.17 * s, 0.72, 0.0), (0.4 * s, 0.75, 0.08), 0.06, skin, light(d["cheek_color"], 0.05), 0.4, 0.35)]
    # Manto de plumas y pieles en tres capas, faldón de tiras y collar de colmillos.
    for row in range(3):
        n = 15 + 2 * row
        for k in range(n):
            a = math.radians(38 + (284) * k / (n - 1)) + 0.06 * (row % 2)
            o = np.array([math.sin(a), 0, -math.cos(a)])
            y0, r0, ln = 0.585 - 0.05 * row, 0.165 + 0.026 * row, 0.13 + 0.025 * row
            col = (cloth, dark(skin, 0.1), light(cloth, 0.22))[(k + row) % 3]
            q = extrude([(0, 0.02), (0.034, -0.02), (0.03, -ln * 0.7), (0, -ln * 1.15), (-0.03, -ln * 0.7), (-0.034, -0.02)], 0.01, col, o * (r0, 0, r0 * 0.92) + (0, y0, 0.0), rot(y=-math.degrees(a)) @ rot(x=-32 + 8 * row), puff=0.005)
            q.sway = np.clip((y0 - q.v[:, 1]) / ln, 0, 1) * 0.35
            m.extras.append((pat(q, "pelo"), "chest"))
    for k in range(9):
        a = math.radians(100 + 160 * k / 8)
        o = np.array([math.sin(a), 0, -math.cos(a)])
        ln = 0.36 + 0.05 * (k % 2)
        t = tube([o * (0.17, 0, 0.16) + (0, 0.52, 0.02), o * (0.21, 0, 0.21) + (0, 0.52 - ln * 0.5, 0.03), o * (0.24, 0, 0.26) + (0, 0.52 - ln, 0.05)], [0.04, 0.05, 0.03], 8, 7, 0.3, hint=o)
        m.extras.append((pat(facet(t.paint(mix(cloth, dark(cloth, 0.45), t.along) if k % 2 else mix(LEATHER_L, LEATHER, t.along), 0.0, t.along * 0.5)), "veta"), "cape"))
    for k in range(14):
        a = math.tau * k / 14
        o = np.array([math.sin(a), 0, -math.cos(a)])
        ln = 0.15 + 0.035 * (k % 2)
        s = extrude([(-0.05, 0), (0.05, 0), (0.045, -ln * 0.8), (0, -ln * 1.15), (-0.045, -ln * 0.8)], 0.012, cloth if k % 2 else LEATHER_L, o * (0.18, 0, 0.165) + (0, 0.28, 0.01), rot(y=-math.degrees(a)) @ rot(x=-10))
        s.sway = np.clip((0.28 - s.v[:, 1]) / ln, 0, 1) * 0.35
        m.extras.append((pat(s, "veta"), "pelvis"))
    m.extras += [(q, "pelvis") for q in strap(0.29, 0.2, 0.185, 0.026, LEATHER)]
    for k in range(9):
        a = math.radians(-64 + 16 * k)
        p = np.array([math.sin(a) * 0.19, 0.5 - 0.075 * math.cos(a), -0.02 - math.cos(a) * 0.165])
        m.extras.append((fang(p, 0.014, 0.06 if k % 2 else 0.045), "chest"))
        m.extras.append((ball(p, 0.013, 5, 7).paint(GOLD, 0.7), "chest"))
    # El báculo: madera retorcida, garra y orbe.
    path = [(0.012, -0.36, 0.0), (-0.012, -0.12, 0.006), (0.014, 0.12, -0.006), (-0.006, 0.36, 0.0), (0.0, 0.56, 0.0)]
    wood = tube(path, [0.02, 0.022, 0.024, 0.026, 0.034], 18, 8)
    staff = [pat(facet(wood.paint(mix(WOOD_D, WOOD_L, 0.5 + 0.5 * np.sin(wood.along * 26)))), "veta")]
    for k in range(4):
        a = math.tau * k / 4 + 0.4
        o = np.array([math.cos(a), 0, math.sin(a)])
        staff.append(horn([(0, 0.55, 0) + o * 0.02, (0, 0.63, 0) + o * 0.1, (0, 0.76, 0) + o * 0.045], [0.022, 0.017, 0.003], 3, 9, 7, WOOD_D, bone))
    staff += [hoop(0.034, 0.009, GOLD, (0, 0.52, 0), None, 12, 5, 0.7), hoop(0.03, 0.008, cloth, (0, 0.44, 0), None, 12, 5)]
    for k in range(3):
        a = 2.1 * k
        q = extrude([(0, 0.0), (0.022, -0.05), (0, -0.16 - 0.02 * k), (-0.022, -0.05)], 0.007, (cloth, skin, light(cloth, 0.2))[k], (math.cos(a) * 0.035, 0.48, math.sin(a) * 0.035), rot(y=60 * k))
        q.sway = np.clip((0.48 - q.v[:, 1]) / 0.16, 0, 1) * 0.6
        staff.append(q)
    orb = [glowing(ball((0, 0.665, 0), 0.062, 10, 14).paint(glow)), glowing(ball((0.0, 0.665, 0), (0.09, 0.012, 0.09), 5, 16).paint(light(glow, 0.4)))]
    m.extras.append((place(join(staff + orb), (0.395, 0.36, -0.17), rot(x=-6, z=4)), "handR"))
    m.sling = ("handR", (0.42, 1.02, -0.25))
    m.eyes = [((-0.09, 0.768, -0.215), 1.0), ((0.09, 0.768, -0.215), 1.0)]
    m.mouth = None
    sk.tip["jaw"] = np.array([0, 0.6, -0.42])
    m.jaw = lambda q: q.turn("jaw", -26)
    m.cheeks = None
    m.lid = rgb("#3a2440")
    m.hit = ((0, 0.48, 0), 0.42)
    skel_eyes(m)
    m.stride = 0.22 / 0.62

    def hold(p, dx=0.0, dy=0.0, dz=0.0, tilt=0.0):
        p.reach(["armR", "foreR", "handR"], p.s.at["handR"] + (dx, dy, dz), K.euler(tilt), ELBOW["R"])

    def off(p, dx=0.0, dy=0.0, dz=0.0, tilt=0.0):
        p.reach(["armL", "foreL", "handL"], p.s.at["handL"] + (-dx, dy, dz), K.euler(tilt), ELBOW["L"])

    def walk(p, t):
        """Renquea apoyándose en el báculo: planta, pasa, planta."""
        a = wave(t)
        z, y, _ = K.footfall(t + 0.5, 0.26, 0.07, 0.55)
        p.move("pelvis", 0.02 * a, -0.015 + 0.02 * wave(2 * t, 0.2), 0).turn("pelvis", -6, 6 * a, -5 * a).turn("chest", -8 + 3 * wave(2 * t), -8 * a, 4 * a)
        p.turn("head", 12 - 4 * wave(2 * t, 0.2), 5 * a, 7 * wave(t, 0.15)).turn("cape", 12 + 7 * wave(2 * t, 0.3), 0, 5 * a)
        step(p, "R", t, 0.22, 0.06)
        step(p, "L", t + 0.5, 0.22, 0.06)
        hold(p, 0.02, y, z - 0.02, 4 - 10 * z)
        off(p, 0.0, 0.03 * a, 0.05 * a)

    def idle(p, t):
        a = wave(t)
        p.move("pelvis", 0.01 * a, 0.006 * wave(2 * t), 0).turn("chest", -4 + 2 * a, 5 * a).turn("head", 8, -8 * a, 7 * wave(t, 0.25)).turn("cape", 6 + 3 * a)
        stand(p)
        hold(p)
        off(p, 0.02, 0.04 + 0.03 * wave(2 * t), -0.04, -10)

    def attack(p, t):
        """Alza el báculo, lo hace girar y lanza la descarga."""
        up = keys(t, (0, 0), (0.42, 1), (0.52, 1), (0.6, 0), (1, 0))
        hit = snap(t, (0, 0), (0.5, 0), (0.58, 1), (0.75, 0.85), (1, 0))
        p.move("pelvis", 0, 0.03 * up - 0.03 * hit, 0.03 * up - 0.06 * hit).turn("chest", 14 * up - 20 * hit, 12 * up - 16 * hit).turn("head", -4 * up + 12 * hit)
        p.turn("cape", 10 + 22 * max(up, hit))
        stand(p)
        hold(p, 0.02 * up - 0.12 * hit, 0.24 * up + 0.12 * hit, 0.06 * up - 0.18 * hit, 14 * up - 52 * hit)
        off(p, 0.1 * up, 0.3 * up + 0.06 * hit, -0.02 * up - 0.12 * hit, -50 * up)

    def claw(p, t):
        """Bastonazo de lado a lado."""
        up = keys(t, (0, 0), (0.42, 1), (0.52, 1), (0.6, 0), (1, 0))
        hit = snap(t, (0, 0), (0.5, 0), (0.6, 1), (0.74, 0.9), (1, 0))
        p.turn("pelvis", -4, -20 * up + 24 * hit).turn("chest", -4, -30 * up + 40 * hit).turn("head", 6, 40 * up - 46 * hit).turn("cape", 14)
        stand(p)
        p.reach(["armR", "foreR", "handR"], p.s.at["handR"] + np.array([0.08, 0.12, 0.08]) * up + np.array([-0.2, 0.05, -0.16]) * hit, K.euler(-20 * up - 74 * hit, 40 * hit, -20 * up), ELBOW["R"])
        off(p, 0.06, 0.06)

    def flail(p, t):
        p.turn("head", 12 * wave(2 * t), 0, 12 * wave(3 * t)).turn("cape", 40 + 20 * wave(3 * t))
        K.flail_limbs(p, t, ("armR", "armL", "foreR", "foreL"), ("thighR", "thighL"))

    def stun(p, t):
        K.dizzy(p, t)
        p.turn("cape", 8)

    m.clips = {"walk": (0.95, True, walk), "idle": (2.0, True, idle), "attack": (0.9, False, attack), "claw": (0.75, False, claw),
               "stun": (1.2, True, stun), "flail": (0.6, True, flail)}
    return m


# --- Medusa ----------------------------------------------------------------------------------


def medusa(d, eye):
    """Medusa de tormenta: campana de gelatina que late, volantes, tentáculos en tres tramos y rayos dentro."""
    m = Beast()
    sk = m.skel
    rng = np.random.default_rng(8)
    skin, pale, deep, spark = d["body_color"], d["belly_color"], d["accent_color"], d["iris_color"]
    sk.bone("pelvis", None, (0, 0.66, 0), (0, 0.72, 0), 0.3)
    sk.bone("head", "pelvis", (0, 0.7, 0), (0, 0.9, 0), 0.4)
    sk.bone("rim", "pelvis", (0, 0.62, 0))
    sk.bone("jaw", "head", (0, 0.68, -0.3), (0, 0.63, -0.38), 0.05)
    N = 7
    arms = []
    for k in range(N):
        a = math.tau * (k + 0.5) / N
        o = np.array([math.sin(a), 0, -math.cos(a)])
        ln = 1.0 if k % 2 else 1.25
        pts = [o * 0.24 + (0, 0.6, 0), o * 0.3 + (0, 0.6 - 0.27 * ln, 0), o * 0.26 + (0, 0.6 - 0.56 * ln, 0), o * 0.32 + (0, 0.6 - 0.9 * ln, 0)]
        for i in range(3):
            sk.bone(f"t{k}{i}", "pelvis" if i == 0 else f"t{k}{i - 1}", pts[i], pts[i + 1])
        arms.append((o, pts))
    bell = sculpt([ball((0, 0.76, 0), (0.42, 0.33, 0.4), 18, 28), ball((0, 0.94, 0.02), (0.3, 0.2, 0.3), 12, 20), ball((0, 0.67, -0.22), (0.24, 0.13, 0.17), 10, 16),
                   tube([(-0.25, 0.925, -0.27), (-0.13, 0.87, -0.37), (-0.03, 0.81, -0.4), (0.03, 0.81, -0.4), (0.13, 0.87, -0.37), (0.25, 0.925, -0.27)], [0.03, 0.05, 0.05, 0.05, 0.05, 0.03], 18, 9)], 0.018, 2300, 5)
    x, y, z = bell.v[:, 0], bell.v[:, 1], bell.v[:, 2]
    ang = np.arctan2(x, -z)
    c = mix(mix(deep, skin, sstep(0.5, 0.78, y)), light(skin, 0.35), sstep(0.88, 1.12, y))
    c = mix(c, pale, sstep(0.55, 0.95, np.cos(ang * 9)) * sstep(0.72, 0.9, y) * 0.6)
    ring = np.exp(-(((y - 0.86 - 0.02 * np.cos(ang * 9)) / 0.022) ** 2))
    c = mix(c, deep, ring * 0.7)
    c = mix(c, pale, (1 - sstep(0.7, 1.1, np.hypot(x / 0.2, (y - 0.7) / 0.1))) * sstep(0.24, 0.34, -z) * 0.65)
    m.skin = pat(carve(bell.paint(c, 0.95), 240, 0.2, 0.06), "gel")
    tree = bvh(m.skin)
    # Falda de volantes en dos capas: late con el hueso «rim».
    for lay, (r0, r1, y0, y1, n, col) in enumerate(((0.37, 0.47, 0.66, 0.5, 48, pale), (0.3, 0.4, 0.62, 0.41, 40, light(d["cheek_color"], 0.1)))):
        v, f = [], []
        rows = 5
        for i in range(rows):
            u = i / (rows - 1)
            for j in range(n):
                a = math.tau * j / n
                w = 0.035 * u * math.cos(a * (n / 4))
                r = r0 + (r1 - r0) * u**0.7 + w
                v.append([math.sin(a) * r, y0 + (y1 - y0) * u + 0.02 * u * math.sin(a * (n / 4) + 1), -math.cos(a) * r])
        v = np.array(v)
        nv = len(v)
        for i in range(rows - 1):
            for j in range(n):
                q = (i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j)
                f += [q, tuple(nv + k for k in q[::-1])]
        g = Geo(np.vstack([v, v * (0.985, 1, 0.985)]), f)
        u = np.tile(np.repeat(np.linspace(0, 1, rows), n), 2)
        g.paint(mix(mix(skin, col, sstep(0.0, 0.5, u)), light(col, 0.45), sstep(0.75, 1.0, u)), 0.7, u * 0.35)
        out = np.column_stack([v[:, 0], np.full(nv, 0.08), v[:, 2]])
        out /= np.linalg.norm(out, axis=1)[:, None]
        g.n = np.vstack([out, -out])
        m.extras.append((g, "rim"))
    # Tentáculos con ventosas y la punta encendida.
    for k, (o, pts) in enumerate(arms):
        r = 0.056 if k % 2 else 0.044
        for i in range(3):
            a, b = pts[i], pts[i + 1]
            q0, q1 = r * (1 - 0.27 * i), r * (1 - 0.27 * (i + 1))
            t = tube([a, (a + b) / 2 + o * 0.015, b], [q0, (q0 + q1) / 2 * 1.06, q1 if i < 2 else 0.006], 8, 9)
            col = mix(mix(deep, skin, 0.35 * i), light(d["cheek_color"], 0.1), 0.3 * i + 0.3 * t.along)
            m.extras.append((pat(t.paint(col, 0.9), "gel"), f"t{k}{i}"))
            for j in range(3):
                p = a + (b - a) * (0.2 + 0.3 * j) - o * (q0 * 0.9)
                m.extras.append((ball(p, 0.017 * (1 - 0.2 * i), 5, 7).paint(pale, 0.8), f"t{k}{i}"))
        m.extras.append((glowing(ball(pts[3], (0.03, 0.036, 0.03), 7, 9).paint(spark)), f"t{k}2"))
    # Brazos orales rizados en el centro.
    for k in range(4):
        a = math.tau * k / 4 + 0.4
        o = np.array([math.sin(a), 0, -math.cos(a)])
        pts = [o * 0.1 + (0, 0.62 - 0.1 * i, 0) + np.array([math.cos(a), 0, math.sin(a)]) * 0.045 * (-1) ** i for i in range(5)]
        t = tube(pts, [0.07, 0.085, 0.07, 0.055, 0.01], 16, 8, 0.4)
        m.extras.append((pat(t.paint(mix(light(d["cheek_color"], 0.2), pale, t.along), 0.6, t.along * 0.5), "gel"), "rim"))
    # Chispazos que le recorren la campana y manchas que brillan.
    for k in range(5):
        a = 0.95 + (math.tau - 1.9) * k / 4
        line = []
        for i in range(6):
            q = a + 0.13 * (-1) ** i
            h = 0.72 + 0.07 * i
            s = math.sqrt(max(0.0, 1 - ((h - 0.76) / 0.37) ** 2))
            line.append(np.array([math.sin(q) * 0.43 * s, h, -math.cos(q) * 0.41 * s]))
        for u, w in zip(line[:-1], line[1:]):
            m.extras.append((glowing(tube([u, (u + w) / 2, w], [0.013, 0.015, 0.011], 4, 5).paint(spark)), "head"))
    for k in range(16):
        a = rng.uniform(1.0, math.tau - 1.0)
        m.extras.append((spot(tree, (0, 0.78, 0), (math.sin(a), rng.uniform(-0.1, 1.1), -math.cos(a)), rng.uniform(0.018, 0.042), light(pale, 0.3), 0.3, 0.9), "head"))
    crown = [horn([(0.1 * math.sin(a), 1.09, -0.1 * math.cos(a)), (0.17 * math.sin(a), 1.2, -0.17 * math.cos(a)), (0.15 * math.sin(a), 1.31, -0.15 * math.cos(a))], [0.035, 0.024, 0.004], 3, 9, 7, deep, spark) for a in np.linspace(0, math.tau, 7)[:-1]]
    m.extras.append((join(crown), "head"))
    m.eyes = [((-0.13, 0.78, -0.33), 1.0), ((0.13, 0.78, -0.33), 1.0)]
    m.mouth = {"y": 0.66, "w": 0.12, "h": 0.05, "curl": 0.4}
    m.cheeks = (0.22, 0.68, 0.05)
    m.lid = dark(skin, 0.15)
    m.ao = 0.4
    m.hit = ((0, 0.68, 0), 0.5)
    skel_eyes(m)

    def drift(p, t, amp=1.0, cyc=1, spread=0.0):
        """La onda baja por cada tentáculo, uno detrás de otro."""
        for k, (o, _) in enumerate(arms):
            side = np.array([o[2], 0, -o[0]])
            for i in range(3):
                w = (13 + 7 * i) * amp * wave(cyc * t, 0.16 * i + 0.09 * k)
                tilt = (spread * (1.0 - 0.25 * i)) + w
                p.turn(f"t{k}{i}", tilt * side[0], 0, tilt * side[2])

    def pulse(p, k):
        """0 = abierta, 1 = recogida."""
        p.grow("head", 1 - 0.08 * k, 1 + 0.1 * k, 1 - 0.08 * k).grow("rim", 1.08 - 0.26 * k, 1 + 0.12 * k, 1.08 - 0.26 * k)

    def walk(p, t):
        k = keys(t, (0, 0), (0.28, 1), (1, 0))
        pulse(p, k)
        p.move("pelvis", 0, -0.06 + 0.13 * keys(t, (0, 0), (0.45, 1), (1, 0)), 0).turn("pelvis", -14 + 5 * wave(t, 0.1), 0, 3 * wave(t))
        drift(p, t, 1.0, 1, 24 - 30 * k)

    def idle(p, t):
        k = keys(t, (0, 0), (0.35, 1), (1, 0))
        pulse(p, k * 0.8)
        p.move("pelvis", 0, 0.05 * wave(t, 0.1), 0).turn("pelvis", 0, 0, 3 * wave(t))
        drift(p, t, 0.8, 1, 10 - 16 * k)

    def attack(p, t):
        """Se encoge cargando y suelta los tentáculos abiertos."""
        up = keys(t, (0, 0), (0.42, 1), (0.52, 1), (0.58, 0), (1, 0))
        hit = snap(t, (0, 0), (0.5, 0), (0.58, 1), (0.75, 0.8), (1, 0))
        pulse(p, 1.2 * up - 0.7 * hit)
        p.move("pelvis", 0, 0.12 * up - 0.1 * hit, 0.05 * up - 0.12 * hit).turn("pelvis", 16 * up + 24 * hit)
        drift(p, t, 0.4, 2, -34 * up + 62 * hit)

    def flail(p, t):
        pulse(p, 0.5 + 0.5 * wave(3 * t))
        drift(p, t, 2.2, 3, 30)

    def stun(p, t):
        pulse(p, 0.2)
        p.turn("pelvis", 10 * wave(t), 0, 14 * wave(t, 0.25))
        drift(p, t, 0.7, 1, 6)

    m.stride = 0.8
    m.clips = {"walk": (0.95, True, walk), "idle": (1.4, True, idle), "attack": (0.7, False, attack), "claw": (0.7, False, attack),
               "stun": (1.2, True, stun), "flail": (0.7, True, flail)}
    return m


# --- Erizo -----------------------------------------------------------------------------------


def erizo(d, eye):
    """Erizo rodador: se hace una bola de púas y rueda; de pie, un morrudo con puños y tripa blanda."""
    m = Beast()
    sk = m.skel
    rng = np.random.default_rng(44)
    skin, belly, quill = d["body_color"], d["belly_color"], d["accent_color"]
    MID = np.array([0, 0.47, 0.03])
    R = 0.36
    sk.bone("pelvis", None, MID, MID + (0, 0.05, 0), 0.36)
    sk.bone("head", "pelvis", (0, 0.5, -0.2), (0, 0.5, -0.45), 0.2)
    sk.bone("jaw", "head", (0, 0.44, -0.4), (0, 0.4, -0.5), 0.04)
    sk.bone("quills", "pelvis", MID)
    sk.pair("ear", "head", (0.17, 0.72, -0.2))
    sk.limb(("arm", "fore", "hand"), "pelvis", [(0.24, 0.47, -0.18), (0.37, 0.37, -0.2), (0.4, 0.27, -0.31), (0.41, 0.2, -0.36)], (0.07, 0.055, 0.07))
    sk.limb(("thigh", "shin", "foot"), "pelvis", [(0.13, 0.27, 0.0), (0.16, 0.15, -0.05), (0.16, 0.05, 0.0), (0.16, 0.03, -0.13)], (0.09, 0.06, 0.06))
    parts = [ball(MID, (R, R * 0.98, R), 18, 26), ball((0, 0.53, -0.25), (0.235, 0.2, 0.2), 13, 18), ball((0, 0.47, -0.42), (0.12, 0.09, 0.12), 10, 14),
             tube([(0, 0.49, -0.45), (0, 0.51, -0.58)], [0.07, 0.04], 6, 10),
             tube([(-0.18, 0.67, -0.35), (-0.07, 0.645, -0.43), (0.07, 0.645, -0.43), (0.18, 0.67, -0.35)], [0.03, 0.045, 0.045, 0.03], 12, 9)]
    for s in (-1, 1):
        f = np.array([s, 1, 1])
        parts += [tube([np.array(q) * f for q in ((0.24, 0.47, -0.18), (0.33, 0.42, -0.19), (0.37, 0.37, -0.2), (0.4, 0.31, -0.26), (0.4, 0.27, -0.31))], [0.08, 0.065, 0.055, 0.06, 0.045], 12, 10),
                  ball(np.array((0.41, 0.235, -0.34)) * f, (0.066, 0.06, 0.068), 9, 12),
                  tube([np.array(q) * f for q in ((0.13, 0.28, 0), (0.16, 0.15, -0.05), (0.16, 0.06, -0.01))], [0.1, 0.066, 0.05], 8, 11)]
        parts += [ball(np.array((0.41 + 0.04 * q, 0.2, -0.385)) * f, (0.028, 0.034, 0.034), 7, 9) for q in (-1, 0, 1)]
        parts += [sided(q, s) for q in toes((0.16, 0.042, 0.0), 0.085, 0.17)]
    g = sculpt(parts, 0.0165, 2600, 3, cut_floor=0.004)
    x, y, z = np.abs(g.v[:, 0]), g.v[:, 1], g.v[:, 2]
    c = mix(dark(skin, 0.3), light(skin, 0.18), sstep(0.05, 0.75, y))
    c = mix(c, belly, (1 - sstep(0.7, 1.05, np.hypot(x / 0.23, (y - 0.33) / 0.18))) * sstep(0.12, 0.24, -z))
    c = mix(c, light(belly, 0.1), (1 - sstep(0.7, 1.15, np.hypot(x / 0.16, (y - 0.48) / 0.1))) * sstep(0.36, 0.44, -z) * 0.8)
    c = mix(c, dark(skin, 0.5), (1 - sstep(0.6, 1.2, np.hypot((x - 0.1) / 0.1, (y - 0.585) / 0.08))) * sstep(0.32, 0.4, -z) * 0.75)
    c = mix(c, dark(skin, 0.4), (1 - sstep(0.04, 0.1, y)) * 0.7)
    c = mix(c, dark(quill, 0.1), sstep(-0.12, 0.02, z) * sstep(0.16, 0.26, y) * (x < 0.4))
    m.skin = pat(carve(g.paint(c, 0.05), 200), "pelo")
    tree = bvh(m.skin)
    # Púas de roca en espiral: gordas, con anillos y la punta clara.
    n = 118
    for k in range(n):
        h = 1 - 2 * (k + 0.5) / n
        q = math.sqrt(1 - h * h)
        a = k * 2.39996
        o = np.array([math.cos(a) * q, h, math.sin(a) * q])
        if o[2] < -0.28 + 0.1 * max(0.0, o[1]) or (o[1] < -0.55 and o[2] < 0.35):
            continue
        lean = o + np.array([0, 0.08, 0.3])
        lean /= np.linalg.norm(lean)
        ln = 0.225 * rng.uniform(0.85, 1.15) * (1.0 + 0.22 * max(0.0, o[1]))
        p = MID + o * R * 0.93
        t = tube([p, p + lean * ln * 0.45, p + (lean * 0.9 + (0, 0, 0.12)) * ln], [0.052, 0.043, 0.003], 5, 6)
        band = 0.5 + 0.5 * np.cos(t.along * 13)
        col = mix(mix(quill, light(quill, 0.25), band), light(d["goo_color"], 0.35), sstep(0.55, 0.95, t.along))
        m.extras.append((facet(t.paint(col, 0.35)), "quills"))
    # Cristales sueltos entre las púas.
    for o in ((0.3, 1, 0.5), (-0.5, 0.8, 0.7), (0.1, 0.6, 1.0), (0.8, 0.5, 0.5), (-0.85, 0.3, 0.4)):
        o = np.array(o) / np.linalg.norm(o)
        m.extras.append((crystal(MID + o * R * 0.9, o, 0.27, 0.058, rng), "quills"))
    for s, nme in ((-1, "L"), (1, "R")):
        m.extras += [(e, "ear" + nme) for e in ear((0.16 * s, 0.68, -0.2), (0.31 * s, 0.83, -0.18), 0.075, skin, light(d["cheek_color"], 0.1), 0.2, 0.42)]
        m.extras.append((claws((0.16 * s, 0.04, 0.0), 0.085, 0.17, 3, 0.02, 0.06), "foot" + nme))
        for q in (-1, 0, 1):
            p = np.array([(0.41 + 0.04 * q) * s, 0.21, -0.41])
            t = tube([p, p + (0, 0.004, -0.04), p + (0, -0.02, -0.085)], [0.018, 0.014, 0.002], 5, 7)
            m.extras.append((t.paint(mix(HORN_D, HORN, t.along), 0.6), "hand" + nme))
        # Vendas en los puños.
        for q in range(3):
            c0 = np.array([(0.383 + 0.007 * q) * s, 0.335 - 0.022 * q, -0.235 - 0.026 * q])
            m.extras.append((pat(hoop(0.06, 0.012, light(RUBY, 0.08 * q), c0, (0.12 * s, -0.62, -0.75), 14, 5, 0.0, 0.016), "veta"), "fore" + nme))
    p, _ = on_skin(tree, 0, 0.515)
    m.extras.append((ball(p + (0, 0.005, -0.012), (0.045, 0.036, 0.04), 9, 12).paint(rgb("#2a1a26"), 0.95), "head"))
    # Pañuelo de luchador en la frente.
    band = []
    for a in np.linspace(-1.9, 1.9, 13):
        o = Vector((math.sin(a), 0.42, -math.cos(a)))
        hit, _, _, _ = tree.ray_cast(Vector((0, 0.6, -0.24)) + o * 2, -o)
        band.append(np.array(hit) + np.array(o) * 0.006)
    m.extras.append((pat(tube(band, [0.026] * 13, 26, 6, 0.45).paint(RUBY, 0.1), "veta"), "head"))
    m.eyes = [((-0.1, 0.59, -0.395), 1.0), ((0.1, 0.59, -0.395), 1.0)]
    m.mouth = {"y": 0.42, "w": 0.085, "h": 0.036, "curl": -0.35}
    for xx, w, ln in ((-0.045, 0.014, 0.045), (0.045, 0.014, 0.045)):
        q, _ = on_skin(tree, xx, 0.405)
        m.teeth.append((tusk(q + (0, 0, -0.006), w, ln), "jaw"))
    m.cheeks = (0.17, 0.5, 0.04)
    m.lid = dark(skin, 0.2)
    m.hit = ((0, 0.48, 0), 0.48)
    skel_eyes(m)
    m.stride = math.tau * 0.47

    def ball_up(p, k):
        """0 = de pie, 1 = hecho una bola."""
        p.move("head", 0, -0.02 * k, 0.24 * k).turn("head", -40 * k).grow("head", 1 - 0.4 * k)
        p.both("ear", 0, 0, -30 * k).both_grow("ear", 1 - 0.6 * k)
        for s, f in (("R", -1), ("L", 1)):
            p.move("arm" + s, 0.1 * f * k, 0, 0.08 * k).move("thigh" + s, 0, 0.08 * k, 0)
        p.both("arm", 50 * k, 0, -46 * k).both("fore", 85 * k).both_grow("arm", 1 - 0.6 * k)
        p.both("thigh", 70 * k, 0, -8 * k).both("shin", -90 * k).both_grow("thigh", 1 - 0.65 * k)
        p.grow("quills", 1 + 0.05 * k)

    def walk(p, t):
        """Una vuelta entera por zancada: ruedan las púas por el suelo."""
        p.move("pelvis", 0, 0.05 + 0.02 * wave(2 * t), 0)
        p.rot["pelvis"] = K.euler(-360.0 * t)
        # Nunca quieta del todo: al exportar se pierden los huesos que no cambian en toda la vuelta.
        ball_up(p, 0.97 + 0.03 * wave(2 * t))

    def feet(p):
        stand(p, spread=0.01)

    def idle(p, t):
        a = wave(t)
        p.move("pelvis", 0, -0.015 + 0.015 * wave(2 * t), 0).turn("pelvis", 0, 5 * a, 2 * a).turn("head", 4 * wave(2 * t, 0.2), -6 * a)
        p.turn("armR", 30 + 10 * wave(2 * t), 0, -4).turn("foreR", 40 + 14 * wave(2 * t, 0.1)).turn("armL", 30 - 10 * wave(2 * t), 0, 4).turn("foreL", 40 - 14 * wave(2 * t, 0.1))
        p.both("ear", 10 * wave(2 * t, 0.3)).grow("quills", 1 + 0.025 * wave(2 * t))
        feet(p)

    def attack(p, t):
        """Se encoge, se eriza y se lanza de cabeza hecho una bola: una vuelta y golpe."""
        up = keys(t, (0, 0), (0.36, 1), (0.42, 1), (0.52, 0), (1, 0))
        k = keys(t, (0, 0), (0.1, 0), (0.36, 0.85), (0.56, 1), (0.72, 0.7), (0.92, 0), (1, 0))
        hit = snap(t, (0, 0), (0.42, 0), (0.56, 1), (0.9, 0), (1, 0))
        spin = keys(t, (0, 0), (0.34, 0), (0.84, 1), (1, 1))
        p.move("pelvis", 0, 0.06 * up + 0.12 * hit, 0.14 * up - 0.3 * hit)
        p.rot["pelvis"] = K.euler(14 * up - 360.0 * spin)
        ball_up(p, k)
        p.grow("quills", 1 + 0.1 * hit)

    def claw(p, t):
        """Un directo con el puño derecho."""
        up = keys(t, (0, 0), (0.42, 1), (0.5, 1), (0.58, 0), (1, 0))
        hit = snap(t, (0, 0), (0.48, 0), (0.57, 1), (0.72, 0.85), (1, 0))
        p.move("pelvis", 0, -0.02 * up, 0.05 * up - 0.12 * hit).turn("pelvis", 6 * up - 10 * hit, -28 * up + 34 * hit).turn("head", 0, 24 * up - 28 * hit)
        p.turn("armR", -20 * up + 86 * hit, 0, 10 * up).turn("foreR", 80 * up - 20 * hit).turn("armL", 46, 0, 0).turn("foreL", 62)
        p.grow("quills", 1 + 0.08 * up)
        feet(p)

    def flail(p, t):
        p.turn("head", 12 * wave(3 * t), 0, 12 * wave(2 * t))
        K.flail_limbs(p, t, ("armR", "armL", "foreR", "foreL"), ("thighR", "thighL"))

    def stun(p, t):
        K.dizzy(p, t, body="pelvis")

    m.clips = {"walk": (0.8, True, walk), "idle": (1.6, True, idle), "attack": (0.8, False, attack), "claw": (0.6, False, claw),
               "stun": (1.2, True, stun), "flail": (0.6, True, flail)}
    return m


# --- Gólem -----------------------------------------------------------------------------------


def gem(at, axis, h, r, rng, lo, hi) -> Geo:
    """Cristal de la geoda, con luz propia."""
    g = crystal(at, axis, h, r, rng)
    ax = np.asarray(axis, float) / np.linalg.norm(axis)
    k = np.clip((g.v - np.asarray(at, float)) @ ax / h, 0, 1)
    face = 0.5 + 0.5 * (g.n @ np.array([-0.4, 0.8, -0.45]))
    g.paint(mix(mix(lo, hi, k), light(hi, 0.55), face * 0.55), 1.0)
    return g


def golem(d, eye):
    """Gólem de geoda: pedrusco hueco lleno de cristales encendidos, brazos de columna y ojos en la rendija."""
    m = Beast()
    sk = m.skel
    rng = np.random.default_rng(55)
    slate, pale, lo, hi = d["body_color"], d["belly_color"], d["accent_color"], d["iris_color"]
    sk.bone("pelvis", None, (0, 0.33, 0.03), (0, 0.37, 0.03), 0.22)
    sk.bone("chest", "pelvis", (0, 0.44, 0.03), (0, 0.72, 0.03), 0.34)
    sk.bone("head", "chest", (0, 0.83, -0.12), (0, 0.9, -0.2), 0.14)
    sk.bone("jaw", "head", (0, 0.8, -0.16), (0, 0.76, -0.34))
    sk.bone("core", "chest", (0, 0.6, -0.12))
    sk.limb(("arm", "fore", "hand"), "chest", [(0.4, 0.76, 0.03), (0.6, 0.53, 0.04), (0.63, 0.27, -0.08), (0.64, 0.12, -0.1)], (0.0, 0.0, 0.0))
    sk.limb(("thigh", "shin", "foot"), "pelvis", [(0.17, 0.3, 0.03), (0.2, 0.18, -0.02), (0.2, 0.06, 0.03), (0.2, 0.03, -0.12)], (0.0, 0.0, 0.0))

    def boulder(parts, tris, planes, voxel=0.019, seed=1):
        g = sculpt(parts, voxel, tris, 2)
        up = sstep(g.v[:, 1].min(), g.v[:, 1].max(), g.v[:, 1])
        n = 0.5 + 0.5 * np.sin(g.v[:, 0] * 13 + 2) * np.sin(g.v[:, 1] * 17) * np.sin(g.v[:, 2] * 15 + 1)
        return pat(chisel(g.paint(mix(mix(dark(slate, 0.3), slate, up), pale, 0.35 * up * n + 0.08), 0.12), planes, 0.8, 0.3, seed), "piedra")

    # Torso: una geoda con la tapa partida; por la raja del pecho salen los cristales.
    shell = [ball((0, 0.62, 0.07), (0.4, 0.31, 0.27), 16, 24), ball((0.3, 0.76, 0.05), (0.2, 0.18, 0.2), 11, 15), ball((-0.3, 0.76, 0.05), (0.2, 0.18, 0.2), 11, 15), ball((0, 0.42, 0.04), (0.27, 0.17, 0.22), 11, 16)]
    m.skin = boulder(shell, 2100, 60, seed=3)
    lips = []
    for k in range(11):
        a = math.tau * k / 11 + 0.15
        q = np.array([math.sin(a) * (0.225 + 0.025 * (k % 2)), 0.6 + math.cos(a) * 0.185, -0.175 + 0.03 * abs(math.sin(a))])
        lips.append(rock(q, 0.088 + 0.02 * (k % 3 == 0), mix(slate, pale, 0.25 + 0.3 * (k % 2)), rng, (1.0, 1.0, 0.8)))
    m.extras += [(pat(q, "piedra"), "chest") for q in lips]
    hollow = ball((0, 0.6, -0.15), (0.2, 0.16, 0.07), 9, 16).paint(mix(lo, rgb("#2a1038"), 0.55), 0.6)
    m.extras.append((hollow, "chest"))
    for k in range(17):
        a = k * 2.39996
        r = 0.045 * math.sqrt(k)
        q = np.array([math.cos(a) * r, 0.6 + math.sin(a) * r * 0.8, -0.17])
        o = np.array([math.cos(a) * r * 2.6, math.sin(a) * r * 2.2, -1.0])
        m.extras.append((gem(q, o, rng.uniform(0.11, 0.17) * (1.25 - r * 2.0), 0.032, rng, lo, hi), "core"))
    m.extras.append((glowing(ball((0, 0.6, -0.225), 0.05, 8, 11).paint(light(hi, 0.4))), "core"))
    # Cabeza: un canto con visera; los ojos, dentro de la rendija.
    head = [ball((0, 0.92, -0.14), (0.17, 0.125, 0.155), 13, 18), box((0, 0.955, -0.24), (0.31, 0.055, 0.12), slate, 0.02), ball((0, 0.835, -0.2), (0.125, 0.045, 0.1), 9, 13)]
    m.extras.append((boulder(head, 900, 30, 0.013, 5), "head"))
    m.extras.append((ball((0, 0.9, -0.235), (0.135, 0.035, 0.055), 8, 16).paint(rgb("#1c1030"), 0.3), "head"))
    jaw = boulder([box((0, 0.79, -0.23), (0.25, 0.07, 0.17), slate, 0.02), ball((0, 0.785, -0.32), (0.1, 0.045, 0.035), 7, 11)], 420, 16, 0.012, 6)
    m.extras.append((jaw, "jaw"))
    m.inside = [(ball((0, 0.827, -0.24), (0.1, 0.02, 0.075), 6, 12).paint(mix(lo, hi, 0.4), 1.0), "jaw")]
    for k in range(5):
        xx = -0.08 + 0.04 * k
        m.teeth.append((gem((xx, 0.82, -0.315 + abs(xx) * 0.4), (0, 1, -0.1), 0.05 if k % 2 else 0.07, 0.017, rng, pale, light(pale, 0.4)), "jaw"))
    for q, o, h in (((0, 1.0, -0.1), (0, 1, 0.1), 0.2), ((0.07, 0.99, -0.07), (0.45, 1, 0.2), 0.15), ((-0.075, 0.99, -0.08), (-0.5, 1, 0.1), 0.17), ((0.02, 0.98, 0.0), (0.1, 1, 0.8), 0.15)):
        m.extras.append((gem(q, o, h, 0.036, rng, lo, hi), "head"))
    # Lomo: racimos grandes.
    for q, o, h, r in (((0.32, 0.88, 0.1), (0.5, 1, 0.3), 0.36, 0.07), ((0.42, 0.85, 0.05), (1.0, 0.8, 0.0), 0.24, 0.05), ((0.22, 0.88, 0.17), (0.1, 1, 0.8), 0.27, 0.055), ((-0.32, 0.88, 0.1), (-0.5, 1, 0.2), 0.42, 0.075),
                       ((-0.43, 0.84, 0.08), (-1.0, 0.7, 0.2), 0.27, 0.052), ((-0.2, 0.88, 0.18), (-0.1, 0.9, 0.9), 0.25, 0.055), ((0.0, 0.8, 0.28), (0.1, 0.7, 1.0), 0.32, 0.065), ((0.12, 0.64, 0.31), (0.4, 0.3, 1.0), 0.22, 0.05),
                       ((-0.14, 0.62, 0.31), (-0.5, 0.2, 1.0), 0.24, 0.052)):
        m.extras.append((gem(q, o, h, r, rng, lo, hi), "chest"))
    # Brazos y piernas de bloques sueltos: entre uno y otro se ve la luz que los une.
    for s, n in ((-1, "L"), (1, "R")):
        f = np.array([s, 1, 1])
        up = boulder([tube([np.array(q) * f for q in ((0.43, 0.74, 0.03), (0.52, 0.64, 0.04), (0.57, 0.57, 0.04))], [0.105, 0.125, 0.09], 8, 12)], 420, 16, 0.017, 7 + s)
        lo_ = boulder([tube([np.array(q) * f for q in ((0.61, 0.47, 0.03), (0.64, 0.36, -0.02), (0.635, 0.28, -0.07))], [0.1, 0.15, 0.13], 8, 13)], 520, 18, 0.017, 9 + s)
        fist = [ball(np.array((0.64, 0.15, -0.1)) * f, (0.13, 0.105, 0.125), 11, 15)] + [box(np.array((0.64 + 0.07 * q, 0.1, -0.21)) * f, (0.062, 0.1, 0.09), slate, 0.018) for q in (-1.4, -0.45, 0.45, 1.4)]
        fist.append(tube([np.array(q) * f for q in ((0.53, 0.18, -0.15), (0.51, 0.13, -0.22), (0.55, 0.1, -0.25))], [0.05, 0.047, 0.04], 6, 9))
        m.extras += [(up, "arm" + n), (lo_, "fore" + n), (boulder(fist, 760, 26, 0.0165, 11 + s), "hand" + n)]
        for q, b, r in (((0.6, 0.52, 0.035), "fore", 0.062), ((0.638, 0.235, -0.085), "hand", 0.07), ((0.39, 0.77, 0.03), "arm", 0.075)):
            m.extras.append((glowing(ball(np.array(q) * f, r, 8, 11).paint(mix(lo, hi, 0.6))), b + n))
        for q, o, h in (((0.73, 0.4, 0.0), (1, 0.6, 0.1), 0.2), ((0.72, 0.34, 0.04), (1, 0.0, 0.5), 0.15), ((0.69, 0.45, 0.06), (0.6, 0.9, 0.6), 0.17)):
            m.extras.append((gem(np.array(q) * f, np.array(o) * f, h, 0.04, rng, lo, hi), "fore" + n))
        for q in (-1, 0, 1):
            m.extras.append((gem(np.array((0.65 + 0.07 * q, 0.19, -0.19)) * f, np.array((0.1 * q, 0.6, -1.0)) * f, 0.1, 0.027, rng, lo, hi), "hand" + n))
        th = boulder([tube([np.array(q) * f for q in ((0.16, 0.31, 0.03), (0.19, 0.24, 0.0), (0.2, 0.19, -0.01))], [0.11, 0.12, 0.1], 7, 12)], 320, 14, 0.017, 13 + s)
        ft = boulder([ball(np.array((0.2, 0.09, 0.0)) * f, (0.125, 0.085, 0.13), 9, 13), box(np.array((0.2, 0.04, -0.06)) * f, (0.23, 0.075, 0.24), slate, 0.02)], 420, 18, 0.0165, 15 + s)
        m.extras += [(th, "thigh" + n), (ft, "foot" + n), (glowing(ball(np.array((0.2, 0.165, -0.005)) * f, 0.075, 7, 11).paint(mix(lo, hi, 0.5))), "shin" + n)]
        for q in (-1, 0, 1):
            m.extras.append((gem(np.array((0.2 + 0.07 * q, 0.045, -0.16)) * f, (0.1 * q, 0.15, -1.0), 0.07, 0.025, rng, pale, light(pale, 0.4)), "foot" + n))
    # Vetas encendidas por la espalda y los hombros.
    tree = bvh(m.skin)
    for a0, h0 in ((2.2, 0.55), (3.0, 0.7), (3.9, 0.5), (1.55, 0.8), (4.75, 0.8)):
        line = []
        for i in range(5):
            a = a0 + 0.12 * (-1) ** i
            h = h0 + 0.055 * i - 0.1
            o = np.array([math.sin(a), 0, -math.cos(a)])
            hit, _, _, _ = tree.ray_cast(Vector((0, h, 0.05)) + Vector(o * 2.0), Vector(-o))
            if hit is not None:
                line.append(np.array(hit) - o * 0.004)
        for u, w in zip(line[:-1], line[1:]):
            m.extras.append((glowing(tube([u, (u + w) / 2, w], [0.013, 0.017, 0.013], 4, 5).paint(hi)), "chest"))
    m.eyes = [((-0.065, 0.902, -0.262), 1.0), ((0.065, 0.902, -0.262), 1.0)]
    m.mouth = None
    sk.tip["jaw"] = np.array([0, 0.83, -0.36])
    m.jaw = lambda q: q.turn("jaw", -30).turn("head", 8)
    m.cheeks = None
    m.lid = dark(slate, 0.35)
    m.ao = 0.55
    m.hit = ((0, 0.6, 0), 0.5)
    skel_eyes(m)
    m.stride = 0.26 / 0.62
    ARM = ("arm", "fore", "hand")
    OUT = {"R": (0.6, 0.0, 0.8), "L": (-0.6, 0.0, 0.8)}

    def fists(p, at=(0, 0, 0), sides="RL"):
        for s in sides:
            k = 1 if s == "R" else -1
            p.reach([b + s for b in ARM], p.s.at["hand" + s] + np.asarray(at, float) * (k, 1, 1), None, OUT[s])

    def walk(p, t):
        """Pisotones: el cuerpo entero cae de un lado a otro y los brazos van detrás, colgando."""
        a = wave(t)
        p.move("pelvis", -0.055 * wave(t, 0.05), -0.01 + 0.028 * wave(2 * t, 0.2), 0).turn("pelvis", -4, 8 * a, -9 * wave(t, 0.05))
        p.turn("chest", -5 + 5 * wave(2 * t, 0.12), -18 * a, 11 * wave(t, 0.1)).turn("head", 6 - 5 * wave(2 * t, 0.25), 12 * a, -6 * wave(t, 0.15))
        p.grow("core", 1 + 0.06 * wave(2 * t))
        for s, o in (("R", 0.0), ("L", 0.5)):
            step(p, s, t + o, 0.26, 0.1, roll=12)
        p.turn("armR", 24 * wave(t, 0.08), 0, 6).turn("foreR", 14 + 12 * wave(t, 0.16)).turn("armL", -24 * wave(t, 0.08), 0, -6).turn("foreL", 14 - 12 * wave(t, 0.16))

    def idle(p, t):
        a = wave(t)
        p.move("pelvis", 0, 0.01 * a, 0).turn("chest", 3 * a, 4 * wave(t, 0.3)).turn("head", 3 - 3 * wave(t, 0.1), -10 * wave(t, 0.3))
        p.grow("core", 1 + 0.08 * wave(2 * t))
        stand(p)
        fists(p, (0.01, 0.015 * wave(t, 0.2), -0.02))

    def attack(p, t):
        """Alza un brazo entero y lo descarga como un pilón, con el pecho encendido."""
        up = keys(t, (0, 0), (0.42, 1), (0.52, 1), (0.58, 0), (1, 0))
        hit = snap(t, (0, 0), (0.5, 0), (0.57, 1), (0.8, 0.9), (1, 0))
        p.move("pelvis", 0, 0.03 * up - 0.07 * hit, 0.04 * up - 0.08 * hit).turn("pelvis", 6 * up - 12 * hit, -12 * up + 14 * hit).turn("chest", 14 * up - 30 * hit, -20 * up + 24 * hit, 8 * up)
        p.turn("head", -6 * up + 26 * hit, 24 * up - 24 * hit).grow("core", 1 + 0.35 * up + 0.1 * hit)
        stand(p)
        rest = 1 - max(up, hit)
        goal = p.s.at["handR"] * rest + np.array([0.42, 1.28, 0.06]) * up * (1 - hit) + np.array([0.16, 0.12, -0.6]) * hit
        p.reach([b + "R" for b in ARM], goal / max(rest + up * (1 - hit) + hit, 1e-6), K.euler(-150 * up + 20 * hit), OUT["R"])
        fists(p, (0.04, 0.05 * up, -0.05), "L")

    def claw(p, t):
        """Barrido con los dos brazos: gira la cintura como una peonza."""
        up = keys(t, (0, 0), (0.42, 1), (0.52, 1), (0.6, 0), (1, 0))
        hit = snap(t, (0, 0), (0.5, 0), (0.6, 1), (0.75, 0.9), (1, 0))
        p.turn("pelvis", -3, -14 * up + 18 * hit).turn("chest", -6, -50 * up + 64 * hit).turn("head", 6, 56 * up - 70 * hit).grow("core", 1 + 0.2 * up)
        stand(p)
        p.turn("armR", 30, 0, 44 * max(up, hit)).turn("foreR", 20).turn("armL", 10, 0, -40 * max(up, hit)).turn("foreL", 20)

    def flail(p, t):
        p.turn("head", 12 * wave(3 * t), 0, 9 * wave(2 * t)).grow("core", 1.2 + 0.2 * wave(3 * t))
        K.flail_limbs(p, t, ("armR", "armL", "foreR", "foreL"), ("thighR", "thighL"), 40)

    def stun(p, t):
        K.dizzy(p, t, arms=("arm",))
        p.grow("core", 0.8)

    m.clips = {"walk": (1.2, True, walk), "idle": (2.2, True, idle), "attack": (1.0, False, attack), "claw": (0.9, False, claw),
               "stun": (1.4, True, stun), "flail": (0.6, True, flail)}
    return m


# --- Caballero -------------------------------------------------------------------------------


def caballero(d, eye):
    """Caballero hueco: armadura sin nadie dentro, llama azul en el yelmo, capa rota, mandoble y escudo."""
    m = Beast()
    sk = m.skel
    steel, bright, cloth, flame = d["body_color"], d["belly_color"], d["accent_color"], d["iris_color"]
    ghost, soul = rgb("#1b2440"), mix(d["goo_color"], rgb("#2a6fd8"), 0.45)
    sk.bone("pelvis", None, (0, 0.42, 0.02), (0, 0.46, 0.02), 0.14)
    sk.bone("chest", "pelvis", (0, 0.52, 0.02), (0, 0.68, 0.01), 0.17)
    sk.bone("head", "chest", (0, 0.77, -0.01), (0, 0.9, -0.03), 0.14)
    sk.bone("jaw", "head", (0, 0.86, -0.02), (0, 0.8, -0.18))
    sk.limb(("arm", "fore", "hand"), "chest", [(0.2, 0.69, 0.01), (0.31, 0.53, 0.04), (0.35, 0.4, -0.08), (0.36, 0.33, -0.12)], (0.07, 0.055, 0.06))
    sk.limb(("thigh", "shin", "foot"), "pelvis", [(0.1, 0.4, 0.01), (0.13, 0.23, -0.04), (0.13, 0.06, 0.01), (0.13, 0.03, -0.12)], (0.09, 0.065, 0.06))
    sk.bone("cape0", "chest", (0, 0.72, 0.13), (0, 0.5, 0.18)).bone("cape1", "cape0", (0, 0.5, 0.18), (0, 0.3, 0.22)).bone("cape2", "cape1", (0, 0.3, 0.22), (0, 0.05, 0.28))
    sk.bone("plume", "head", (0, 1.03, 0.0), (0, 1.3, 0.1))
    # Lo de dentro: una sombra con el alma encendida.
    parts = [ball((0, 0.62, 0.01), (0.165, 0.15, 0.12), 12, 18), ball((0, 0.46, 0.01), (0.12, 0.1, 0.1), 10, 14), tube([(0, 0.7, 0), (0, 0.85, -0.02)], [0.06, 0.09], 6, 11), ball((0, 0.9, -0.02), (0.11, 0.115, 0.11), 10, 14)]
    for s in (-1, 1):
        f = np.array([s, 1, 1])
        parts += [tube([np.array(q) * f for q in ((0.17, 0.69, 0.01), (0.26, 0.6, 0.03), (0.31, 0.53, 0.04), (0.34, 0.46, -0.02), (0.35, 0.4, -0.08))], [0.06, 0.05, 0.045, 0.045, 0.038], 12, 10),
                  tube([np.array(q) * f for q in ((0.1, 0.42, 0.01), (0.13, 0.23, -0.04), (0.13, 0.07, 0.0))], [0.075, 0.055, 0.045], 10, 10), ball(np.array((0.355, 0.36, -0.105)) * f, (0.045, 0.045, 0.045), 8, 10)]
    g = sculpt(parts, 0.0145, 1500, 3)
    vein = sstep(0.75, 1.0, np.sin(g.v[:, 1] * 44 + 3 * np.sin(g.v[:, 0] * 14) + 2))
    m.skin = pat(g.paint(mix(ghost, soul, vein * 0.8), 0.4), "gel")
    m.extras.append((glowing(ball((0, 0.63, -0.09), (0.055, 0.065, 0.05), 8, 12).paint(flame)), "chest"))

    def plate(g, on, where=None):
        (m.extras if where is None else where).append((pat(g, "metal"), on))

    A = m.armor
    # Peto con costilla central, espaldar, gola y escarcelas: salta al romperla.
    breast = sculpt([ball((0, 0.63, -0.025), (0.205, 0.165, 0.15), 14, 22), ball((0, 0.655, -0.13), (0.09, 0.1, 0.06), 9, 13), ball((0, 0.62, 0.05), (0.19, 0.165, 0.12), 12, 18)], 0.014, 1000, 2)
    y = breast.v[:, 1]
    c = mix(mix(dark(steel, 0.2), bright, sstep(0.48, 0.78, y)), dark(steel, 0.35), np.exp(-((breast.v[:, 0] / 0.012) ** 2)) * 0.6)
    plate(chisel(breast.paint(c, 0.75), 40, 0.7, 0.25, 4), "chest", A)
    A.append((star(0.055, 0.02, GOLD_L, (0, 0.655, -0.2), rot(x=-8), 4, 0.4), "chest"))
    A.append((hoop(0.105, 0.022, GOLD, (0, 0.765, -0.005), None, 18, 6, 0.8), "chest"))
    for k in range(3):
        g = hoop(1.0, 0.09, mix(steel, bright, 0.25 * k), sides=22, sec=6, gloss=0.7, height=0.032)
        g.v = g.v * (0.185 - 0.008 * k, 1, 0.15 - 0.006 * k) + (0, 0.5 - 0.04 * k, 0.01)
        plate(g, "pelvis", A)
    for s, n in ((-1, "L"), (1, "R")):
        # Hombreras de tres láminas con púa.
        for k in range(3):
            o = np.array([(0.8 + 0.1 * k) * s, 0.75 - 0.22 * k, 0])
            at = np.array([(0.215 + 0.034 * k) * s, 0.705 - 0.036 * k, 0.012])
            r = 0.118 - 0.012 * k
            plate(lathe([(r, -0.035), (r * 1.02, 0.0), (r * 0.8, 0.045), (r * 0.35, 0.074), (0, 0.08)], 14, [dark(steel, 0.1), GOLD if k == 0 else steel, bright, light(bright, 0.15)], at, o, gloss=0.75), "arm" + n, A)
        p0 = np.array([0.27 * s, 0.77, 0.012])
        t = tube([p0, p0 + (0.035 * s, 0.07, 0), p0 + (0.055 * s, 0.16, 0.01)], [0.034, 0.022, 0.002], 6, 7)
        plate(facet(t.paint(mix(IRON, light(IRON_L, 0.3), t.along), 0.9)), "arm" + n, A)
        # Codos, brazales, guanteletes, quijotes, rodilleras, grebas y escarpes.
        f = np.array([s, 1, 1])
        plate(lathe([(0.062, -0.03), (0.066, 0), (0.035, 0.04), (0, 0.05)], 11, [steel, GOLD, bright], np.array((0.32, 0.525, 0.055)) * f, (0.6 * s, -0.1, 0.8), gloss=0.7), "fore" + n)
        t = tube([np.array(q) * f for q in ((0.325, 0.5, 0.01), (0.34, 0.45, -0.035), (0.35, 0.405, -0.075))], [0.06, 0.062, 0.05], 7, 10)
        plate(facet(t.paint(mix(steel, bright, 0.5 + 0.5 * np.sin(t.along * 14)), 0.7)), "fore" + n)
        plate(hoop(0.062, 0.012, GOLD, np.array((0.328, 0.49, 0.0)) * f, (0.2 * s, -0.75, -0.7), 13, 5, 0.8), "fore" + n)
        hand = [box(np.array((0.357, 0.375, -0.115)) * f, (0.085, 0.07, 0.09), steel, 0.015, gloss=0.7)]
        hand += [box(np.array((0.357 + 0.024 * q, 0.345, -0.155)) * f, (0.021, 0.055, 0.045), bright, 0.006, rot(x=25), gloss=0.7) for q in (-1.4, -0.45, 0.45, 1.4)]
        plate(join(hand), "hand" + n)
        t = tube([np.array(q) * f for q in ((0.11, 0.39, 0.0), (0.125, 0.32, -0.02), (0.13, 0.26, -0.035))], [0.09, 0.085, 0.066], 7, 11)
        plate(facet(t.paint(mix(bright, steel, t.along), 0.7)), "thigh" + n)
        plate(lathe([(0.066, -0.03), (0.07, 0), (0.04, 0.042), (0, 0.056)], 11, [steel, GOLD, bright], np.array((0.13, 0.235, -0.075)) * f, (0, 0.1, -1), gloss=0.7), "shin" + n)
        t = tube([np.array(q) * f for q in ((0.13, 0.2, -0.03), (0.13, 0.13, -0.005), (0.13, 0.07, 0.01))], [0.066, 0.07, 0.056], 7, 11)
        plate(facet(t.paint(mix(steel, bright, 0.35 + 0.35 * np.cos(np.arctan2(t.v[:, 0] - 0.13 * s, -t.v[:, 2]) * 2)), 0.7)), "shin" + n)
        boot = [box(np.array((0.13, 0.035, -0.03 - 0.055 * q)) * f, (0.115 - 0.018 * q, 0.07 - 0.014 * q, 0.075), mix(steel, bright, 0.3 * q), 0.014, rot(x=-5 * q), gloss=0.7) for q in range(3)]
        boot += [box(np.array((0.13, 0.04, 0.035)) * f, (0.1, 0.08, 0.07), steel, 0.015, gloss=0.7)]
        plate(join(boot), "foot" + n)
        for k in range(2):
            g = extrude([(-0.07, 0.04), (0.07, 0.04), (0.06, -0.07), (0, -0.11), (-0.06, -0.07)], 0.02, mix(steel, bright, 0.3 + 0.3 * k), np.array((0.075 + 0.075 * k, 0.4, -0.13 + 0.07 * k)) * f, rot(y=(-18 - 38 * k) * s) @ rot(x=-10), gloss=0.7, puff=0.008)
            plate(g, "pelvis")
    # Yelmo hueco: visera con rendija y respiraderos, cresta y la llama por penacho.
    helm = sculpt([ball((0, 0.92, -0.015), (0.152, 0.16, 0.165), 14, 20), tube([(0, 0.79, 0), (0, 0.9, 0)], [0.135, 0.15], 6, 16), ball((0, 0.9, -0.12), (0.095, 0.11, 0.08), 9, 13), tube([(0, 1.05, -0.12), (0, 1.09, 0.0), (0, 1.03, 0.13)], [0.02, 0.026, 0.02], 9, 8)], 0.012, 1100, 2)
    x, y, z = np.abs(helm.v[:, 0]), helm.v[:, 1], helm.v[:, 2]
    c = mix(mix(dark(steel, 0.2), bright, sstep(0.78, 1.05, y)), dark(steel, 0.4), np.exp(-(((y - 0.855) / 0.008) ** 2)) * sstep(0.02, 0.08, -z) * 0.8)
    c = mix(c, rgb("#0d0f1e"), (1 - sstep(0.75, 1.02, np.abs(y - 0.925) / 0.042)) * sstep(0.06, 0.1, -z) * (x < 0.135))
    helm = pat(chisel(helm.paint(c, 0.75), 46, 0.65, 0.25, 8), "metal")
    ht = bvh(helm)
    m.extras.append((helm, "head"))
    for s in (-1, 1):
        for k in range(4):
            q, _ = on_skin(ht, (0.026 + 0.022 * (k % 2)) * s, 0.83 - 0.022 * (k // 2))
            m.extras.append((ball(q, (0.0065, 0.0085, 0.006), 5, 6).paint(rgb("#0d0f1e")), "head"))
        a = [np.array(q) * (s, 1, 1) for q in ((0.13, 0.98, 0.0), (0.24, 1.03, 0.03), (0.29, 1.15, 0.0), (0.26, 1.26, -0.05))]
        m.extras.append((horn(a, [0.04, 0.035, 0.024, 0.003], 5, 16, 8, IRON_D, HORN), "head"))
        m.extras.append((ball((0.135 * s, 0.945, -0.02), (0.02, 0.028, 0.028), 7, 9).paint(GOLD_L, 0.9), "head"))
    m.extras.append((hoop(0.145, 0.014, GOLD, (0, 0.79, -0.005), None, 20, 6, 0.8), "head"))
    for k in range(9):
        a = 2.4 * k
        r = 0.012 * math.sqrt(k)
        q = np.array([math.cos(a) * r, 1.04, 0.02 + math.sin(a) * r * 1.6])
        o = np.array([math.cos(a) * 0.25, 1.0, 0.25 + 0.2 * math.sin(a)])
        ln = 0.3 - 0.014 * k
        t = tube([q, q + o * ln * 0.35 + (0, 0, 0.0), q + o * ln * 0.7 + (0, 0, 0.04), q + o * ln + (0, 0, 0.13)], [0.026, 0.045, 0.03, 0.002], 9, 7)
        m.extras.append((glowing(t.paint(mix(light(flame, 0.6), soul, sstep(0.1, 0.9, t.along)), 0.0, t.along * 0.9)), "plume"))
    # Capa rota en tres tramos.
    nx, ny = 13, 13
    v = []
    for i in range(ny):
        u = i / (ny - 1)
        for j in range(nx):
            q = j / (nx - 1) * 2 - 1
            w = 0.17 + 0.16 * u
            tear_ = 0.07 * (1 + math.sin(j * 2.3)) * (u > 0.9)
            v.append([q * w, 0.735 - 0.67 * u + tear_, 0.135 + 0.16 * u - 0.07 * q * q * (1 - 0.3 * u) + 0.018 * math.cos(q * 9) * u])
    v = np.array(v)
    nv, fc = len(v), []
    for i in range(ny - 1):
        for j in range(nx - 1):
            if i > ny - 5 and (i * 7 + j * 5) % 11 == 0:
                continue
            q = (i * nx + j, i * nx + j + 1, (i + 1) * nx + j + 1, (i + 1) * nx + j)
            fc += [q, tuple(nv + k for k in q[::-1])]
    cape = Geo(np.vstack([v, v - (0, 0, 0.008)]), fc)
    u = np.tile(np.repeat(np.linspace(0, 1, ny), nx), 2)
    fold = 0.5 + 0.5 * np.cos(np.tile(np.tile(np.linspace(-1, 1, nx), ny), 2) * 9)
    cape.paint(mix(mix(cloth, dark(cloth, 0.45), sstep(0.2, 1.0, u)), light(cloth, 0.25), fold * 0.35), 0.0, u * 0.3)
    nn = np.cross(np.gradient(v.reshape(ny, nx, 3), axis=0), np.gradient(v.reshape(ny, nx, 3), axis=1)).reshape(-1, 3)
    nn /= np.maximum(np.linalg.norm(nn, axis=1), 1e-9)[:, None]
    nn *= np.where(nn[:, 2] < 0, -1.0, 1.0)[:, None]
    cape.n = np.vstack([nn, -nn])
    k0, k1 = sstep(0.22, 0.42, u), sstep(0.55, 0.75, u)
    m.extras.append((pat(cape, "veta"), {"cape0": 1 - k0, "cape1": k0 * (1 - k1), "cape2": k0 * k1}))
    for s in (-1, 1):
        m.extras.append((ball((0.155 * s, 0.735, 0.09), (0.03, 0.03, 0.02), 7, 9).paint(GOLD_L, 0.9), "chest"))
    # Faldón delantero con su insignia.
    tab = extrude([(-0.065, 0), (0.065, 0), (0.06, -0.2), (0.0, -0.25), (-0.06, -0.2)], 0.012, cloth, (0, 0.42, -0.155), rot(x=-5))
    tab.sway = np.clip((0.42 - tab.v[:, 1]) / 0.25, 0, 1) * 0.35
    m.extras += [(pat(tab, "veta"), "pelvis"), (star(0.035, 0.012, GOLD_L, (0, 0.31, -0.158), rot(x=-5), 4, 0.4), "pelvis")]
    m.extras += [(q, "pelvis") for q in strap(0.425, 0.175, 0.15, 0.024, LEATHER)]
    # El mandoble, en la derecha: hoja ancha mellada con runas encendidas.
    edge = [(-0.052, 0.0), (0.052, 0.0), (0.05, 0.2), (0.041, 0.235), (0.049, 0.27), (0.046, 0.62), (0.0, 0.78), (-0.046, 0.62), (-0.047, 0.44), (-0.036, 0.41), (-0.048, 0.37)]
    sword = [pat(extrude(edge, 0.012, IRON_L, (0, 0.12, 0), None, gloss=0.95, puff=0.016), "metal")]
    sword += [glowing(box((0, 0.24 + 0.095 * k, s * 0.0175), (0.011, 0.055, 0.004), flame, 0.001, rot(z=26 * (-1) ** k))) for k in range(5) for s in (-1, 1)]
    sword += [box((0, 0.105, 0), (0.24, 0.036, 0.045), GOLD, 0.012, gloss=0.8), lathe([(0.016, -0.14), (0.02, 0.0), (0.016, 0.1)], 8, LEATHER), ball((0, -0.155, 0), 0.03, 7, 10).paint(GOLD_L, 0.9)]
    sword += [ball((0.12 * s, 0.105, 0), 0.025, 6, 8).paint(GOLD_L, 0.9) for s in (-1, 1)] + [ball((0, 0.105, -0.025), 0.02, 6, 8).paint(RUBY, 0.9)]
    m.extras.append((place(join(sword), (0.358, 0.35, -0.135), rot(x=-52, z=-6), 1.12), "handR"))
    # Escudo de cometa, en la izquierda, con una grieta y su blasón.
    out = [(-0.17, 0.15), (-0.09, 0.19), (0, 0.205), (0.09, 0.19), (0.17, 0.15), (0.165, -0.02), (0.1, -0.18), (0, -0.3), (-0.1, -0.18), (-0.165, -0.02)]
    sh = [pat(extrude(out, 0.026, steel, gloss=0.7, puff=0.03), "metal"), pat(extrude([(a * 0.82, b * 0.84) for a, b in out], 0.034, cloth, (0, 0, -0.004), puff=0.034), "veta")]
    rim = [np.array([a, b, -0.012]) for a, b in out]
    for a, b in zip(rim, rim[1:] + rim[:1]):
        sh.append(tube([a, (a + b) / 2, b], [0.014, 0.014, 0.014], 3, 6).paint(GOLD, 0.8))
    sh.append(extrude([(-0.045, -0.12), (0, -0.17), (0.045, -0.12), (0.075, 0.02), (0.05, 0.09), (0.03, 0.05), (0, 0.11), (-0.03, 0.05), (-0.05, 0.09), (-0.075, 0.02)], 0.016, GOLD_L, (0, 0.0, -0.047), gloss=0.9, puff=0.006))
    sh += [q for q in rivets([(0.14 * s, y_, -0.026) for s in (-1, 1) for y_ in (0.12, 0.0)], 0.014)]
    crack = [np.array(q) for q in ((0.12, 0.17, -0.036), (0.07, 0.09, -0.047), (0.1, 0.03, -0.043), (0.045, -0.05, -0.05))]
    sh += [glowing(tube([a, (a + b) / 2, b], [0.006, 0.009, 0.006], 3, 5).paint(flame)) for a, b in zip(crack[:-1], crack[1:])]
    m.extras.append((place(join(sh), (-0.385, 0.42, -0.16), rot(y=32) @ rot(x=-4)), "foreL"))
    m.eyes = [((-0.052, 0.925, -0.158), 1.0), ((0.052, 0.925, -0.158), 1.0)]
    m.mouth = None
    sk.tip["jaw"] = np.array([0, 0.84, -0.2])
    m.jaw = lambda q: q.turn("jaw", -20)
    m.cheeks = None
    m.lid = rgb("#161a30")
    m.hit = ((0, 0.58, 0), 0.42)
    skel_eyes(m)
    m.stride = 0.36 / 0.6

    def cape(p, t, k=1.0, lift=0.0):
        for i, n in enumerate(("cape0", "cape1", "cape2")):
            p.turn(n, lift + 6 * i + 7 * k * wave(2 * t, 0.12 + 0.16 * i), 3 * k * wave(t, 0.2 * i))
        p.turn("plume", 10 * k + 7 * wave(3 * t), 0, 6 * wave(2 * t, 0.2))

    def guard(p, x=0.0, y=0.0, z=0.0):
        """El escudo por delante."""
        p.turn("armL", 34 + x, 0, 8 + z).turn("foreL", 46 + y)

    def walk(p, t):
        """Marcha pesada, con el mandoble al hombro."""
        a = wave(t)
        p.move("pelvis", -0.022 * wave(t, 0.05), -0.02 + 0.02 * wave(2 * t, 0.2), 0).turn("pelvis", -5, 8 * a, -4 * wave(t, 0.05))
        p.turn("chest", -5 + 3 * wave(2 * t, 0.1), -13 * a, 5 * wave(t, 0.1)).turn("head", 7 - 3 * wave(2 * t, 0.2), 6 * a, -3 * a)
        step(p, "R", t, 0.36, 0.09, roll=22)
        step(p, "L", t + 0.5, 0.36, 0.09, roll=22)
        p.turn("armR", 26 - 10 * a, 0, 10).turn("foreR", 92 + 5 * wave(2 * t)).turn("handR", 38)
        guard(p, 6 * a)
        cape(p, t, 1.0, 14)

    def idle(p, t):
        a = wave(t)
        p.move("pelvis", 0, -0.008 + 0.008 * a, 0).turn("chest", -2 + 2.5 * a, 4 * wave(t, 0.3)).turn("head", 3, -9 * wave(t, 0.3), 3 * a)
        stand(p, spread=0.01)
        p.turn("armR", 20 + 3 * a, 0, 8).turn("foreR", 60 + 5 * a).turn("handR", 10)
        guard(p, 3 * a)
        cape(p, t, 0.6, 3)

    def attack(p, t):
        """Mandoblazo de arriba abajo."""
        up = keys(t, (0, 0), (0.42, 1), (0.52, 1), (0.58, 0), (1, 0))
        hit = snap(t, (0, 0), (0.5, 0), (0.57, 1), (0.78, 0.9), (1, 0))
        p.move("pelvis", 0, 0.03 * up - 0.08 * hit, 0.05 * up - 0.12 * hit).turn("pelvis", 6 * up - 12 * hit, -16 * up + 18 * hit).turn("chest", 14 * up - 28 * hit, -22 * up + 26 * hit)
        p.turn("head", -6 * up + 24 * hit, 28 * up - 28 * hit)
        p.turn("armR", 20 + 146 * up + 58 * hit, 0, 14 * up - 12 * hit).turn("foreR", 60 + 26 * up - 44 * hit).turn("handR", 10 - 6 * up - 32 * hit)
        guard(p, 14 * up - 30 * hit, 10 * up, 14 * hit)
        cape(p, t, 1.0, 8 + 26 * hit)
        stand(p, spread=0.02)

    def claw(p, t):
        """Tajo de lado a lado, a la altura del mago."""
        up = keys(t, (0, 0), (0.42, 1), (0.52, 1), (0.6, 0), (1, 0))
        hit = snap(t, (0, 0), (0.5, 0), (0.6, 1), (0.75, 0.9), (1, 0))
        p.move("pelvis", 0, -0.02 * hit, 0.04 * up - 0.1 * hit).turn("pelvis", -4, -30 * up + 34 * hit).turn("chest", -4 - 8 * hit, -40 * up + 52 * hit).turn("head", 6, 58 * up - 68 * hit)
        p.turn("armR", 44 + 14 * up + 26 * hit, 0, 64 * up + 8 * hit).turn("foreR", 40 - 20 * hit).turn("handR", -4 - 30 * hit)
        guard(p, 10 * up - 20 * hit, 0, -18 * up)
        cape(p, t, 1.0, 10 + 20 * hit)
        stand(p, spread=0.02)

    def flail(p, t):
        p.turn("head", 14 * wave(3 * t), 30 * wave(2 * t), 10 * wave(3 * t, 0.2))
        K.flail_limbs(p, t, ("armR", "armL", "foreR", "foreL"), ("thighR", "thighL"), 45)
        cape(p, 2 * t, 2.0, 40)

    def stun(p, t):
        K.dizzy(p, t)
        p.turn("foreL", 30).turn("foreR", 26)
        cape(p, t, 0.5)

    m.clips = {"walk": (0.95, True, walk), "idle": (2.0, True, idle), "attack": (0.8, False, attack), "claw": (0.8, False, claw),
               "stun": (1.3, True, stun), "flail": (0.6, True, flail)}
    return m


SPECIES = {f.__name__: f for f in (lobo, chaman, medusa, erizo, golem, caballero)}
