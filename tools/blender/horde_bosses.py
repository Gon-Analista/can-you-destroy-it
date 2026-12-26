"""Los grandes de la horda: el trol y los tres jefes (ver `horde_rig.Beast`).

Los jefes miden en el juego como un edificio: llevan más malla y más detalle que los demás.
"""

import math

import numpy as np
from mathutils import Vector

import critters as C
import horde_clips as K
from critters import cluster, crystal, fang, spot
from forge import box, extrude, hoop, lathe, pipe, place, rot
from horde_clips import ease, keys, snap, stand, step, wave
from horde_parts import (
    EMBER, EMBER_L, GOLD, GOLD_L, HORN, HORN_D, IRON, IRON_D, IRON_L, LEATHER, LEATHER_L, RUBY, SAPPHIRE, STONE, STONE_D, STONE_L,
    WOOD, WOOD_D, WOOD_L, Y3, ear, horn, rock, skin_grade, strap, tusk,
)
from horde_rig import Beast, glowing, pat
from horde_small import carve, claws, fingers, sided, skel_eyes, toes, wing_skin
from kit import Geo, ball, basis, bvh, dark, facet, join, light, mix, on_skin, rgb, sculpt, spline, sstep, tube


def vary_wood(rng):
    return mix(WOOD, WOOD_L, rng.uniform(0, 0.7))


def trol(d, eye):
    """Trol de cantera: hombros de roca, cabeza hundida, mandíbula con colmillos y puños de pedrusco."""
    m = Beast()
    sk = m.skel
    rng = np.random.default_rng(17)
    sk.bone("pelvis", None, (0, 0.38, 0.03), (0, 0.42, 0.02), 0.26)
    sk.bone("chest", "pelvis", (0, 0.52, 0.03), (0, 0.72, 0.02), 0.3)
    sk.bone("head", "chest", (0, 0.72, -0.12), (0, 0.76, -0.3), 0.17)
    sk.bone("jaw", "head", (0, 0.66, -0.17), (0, 0.6, -0.42))
    sk.limb(("arm", "fore", "hand"), "chest", [(0.38, 0.75, 0.02), (0.56, 0.52, 0.03), (0.6, 0.25, -0.08), (0.61, 0.12, -0.12)], (0.15, 0.11, 0.13))
    sk.limb(("thigh", "shin", "foot"), "pelvis", [(0.165, 0.32, 0.02), (0.2, 0.19, -0.03), (0.2, 0.055, 0.03), (0.2, 0.03, -0.12)], (0.13, 0.1, 0.09))
    brow = [(-0.17, 0.85, -0.31), (-0.07, 0.835, -0.385), (0, 0.825, -0.385), (0.07, 0.835, -0.385), (0.17, 0.85, -0.31)]
    parts = [
        ball((0, 0.62, 0.04), (0.37, 0.27, 0.26), 16, 26),
        ball((0, 0.43, 0.01), (0.31, 0.2, 0.25), 14, 22),
        ball((0.13, 0.64, -0.13), (0.16, 0.12, 0.12), 10, 16),
        ball((-0.13, 0.64, -0.13), (0.16, 0.12, 0.12), 10, 16),
        ball((0, 0.8, -0.22), (0.175, 0.145, 0.17), 14, 20),
        ball((0, 0.735, -0.32), (0.155, 0.075, 0.12), 12, 18),
        tube(brow, [0.032, 0.05, 0.04, 0.05, 0.032], 13, 10),
    ]
    for s in (-1, 1):
        f = np.array([s, 1, 1])
        parts += [
            ball((0.36 * s, 0.76, 0.03), (0.18, 0.17, 0.18), 12, 16),
            tube([np.array(q) * f for q in ((0.38, 0.74, 0.02), (0.5, 0.63, 0.04), (0.56, 0.52, 0.03))], [0.14, 0.135, 0.095], 9, 14),
            tube([np.array(q) * f for q in ((0.56, 0.53, 0.03), (0.6, 0.41, -0.01), (0.6, 0.25, -0.08))], [0.1, 0.135, 0.1], 10, 14),
            ball(np.array((0.61, 0.17, -0.1)) * f, (0.115, 0.1, 0.11), 11, 15),
            tube([np.array(q) * f for q in ((0.15, 0.34, 0.02), (0.2, 0.19, -0.03), (0.2, 0.1, 0.01))], [0.155, 0.11, 0.09], 9, 14),
        ]
        parts += [ball(np.array((0.61 + 0.062 * q, 0.095, -0.165)) * f, (0.042, 0.05, 0.052), 8, 10) for q in (-1.3, -0.43, 0.43, 1.3)]
        parts.append(tube([np.array(q) * f for q in ((0.52, 0.2, -0.13), (0.5, 0.14, -0.2), (0.54, 0.1, -0.23))], [0.045, 0.043, 0.036], 7, 9))
        parts += [sided(q, s) for q in toes((0.2, 0.045, 0.02), 0.115, 0.2)]
    g = sculpt(parts, 0.0155, 4600, 3, cut_floor=0.004)
    c = skin_grade(g, d, 0.1, 1.0, (0.42, 0.22, 0.15))
    x, y, z = np.abs(g.v[:, 0]), g.v[:, 1], g.v[:, 2]
    # Pecho claro, cuencas hundidas, puños de piedra y rayas en los brazos.
    c = mix(c, light(d["belly_color"], 0.1), (1 - sstep(0.7, 1.2, np.hypot((x - 0.13) / 0.15, (y - 0.64) / 0.1))) * sstep(0.14, 0.2, -z) * 0.5)
    c = mix(c, dark(d["body_color"], 0.55), (1 - sstep(0.6, 1.25, np.hypot((x - 0.08) / 0.09, (y - 0.79) / 0.07))) * sstep(0.28, 0.34, -z) * 0.8)
    c = mix(c, STONE, np.maximum((1 - sstep(0.2, 0.36, y)) * sstep(0.44, 0.52, x), 1 - sstep(0.03, 0.09, y)) * 0.8)
    stripe = np.exp(-(((np.sin(y * 38 + x * 14) - 0.95) / 0.35) ** 2)) * sstep(0.4, 0.5, x) * sstep(0.4, 0.5, y)
    c = mix(c, dark(d["body_color"], 0.4), stripe * 0.55)
    g = m.skin = pat(carve(g.paint(c, 0.1), 330), "poros")
    tree = bvh(g)
    # Mandíbula de cascanueces, con sus colmillos.
    lip = [(-0.12, 0.69, -0.34), (0, 0.685, -0.43), (0.12, 0.69, -0.34)]
    jaw = sculpt([ball((0, 0.655, -0.27), (0.165, 0.062, 0.15), 11, 18), ball((0, 0.63, -0.37), (0.115, 0.05, 0.07), 9, 14), tube(lip, [0.026, 0.03, 0.026], 9, 9)], 0.012, 900, 3)
    chin = mix(dark(d["body_color"], 0.2), light(d["belly_color"], 0.05), sstep(0.3, 0.42, -jaw.v[:, 2]) * 0.6)
    m.extras.append((pat(carve(jaw.paint(chin, 0.1), 70), "poros"), "jaw"))
    m.inside = [(ball((0, 0.695, -0.28), (0.13, 0.025, 0.125), 7, 16).paint(C.MOUTH_IN, 0.6), "jaw"), (ball((0, 0.7, -0.27), (0.14, 0.035, 0.13), 7, 16).paint(C.MOUTH, 0.3), "head")]
    tg = tube([(0, 0.7, -0.2), (0, 0.715, -0.3), (0, 0.705, -0.385)], [0.05, 0.055, 0.035], 8, 9, 0.35)
    m.inside.append((tg.paint(C.TONGUE, 0.9), "jaw"))
    # Lomo y hombros de peñascos con musgo.
    rocks = []
    for x, y, z, r in ((0.36, 0.86, 0.06, 0.17), (-0.37, 0.85, 0.05, 0.18), (0.13, 0.92, 0.16, 0.17), (-0.15, 0.91, 0.18, 0.16),
                       (0.0, 0.78, 0.29, 0.17), (0.27, 0.72, 0.24, 0.14), (-0.28, 0.7, 0.25, 0.14), (0.0, 0.58, 0.31, 0.13),
                       (0.48, 0.76, 0.02, 0.11), (-0.5, 0.75, 0.05, 0.1)):
        rocks.append(rock((x, y, z), r, mix(d["accent_color"], STONE, rng.uniform(0.2, 0.7)), rng, (1.05, 0.85, 1.0)))
    for x, y, z, r in ((0.34, 0.99, 0.05, 0.12), (-0.38, 0.98, 0.04, 0.11), (0.1, 1.04, 0.17, 0.1), (-0.17, 1.02, 0.2, 0.09)):
        b = ball((x, y, z), (r, r * 0.35, r), 6, 10)
        b.v += rng.normal(size=b.v.shape) * 0.007
        m.extras.append(facet(b.paint(mix(C.MOSS_D, C.MOSS_L, rng.uniform(0.3, 0.9)), 0.0)))
        for _ in range(3):
            q = np.array([x, y, z]) + (*rng.uniform(-0.05, 0.05, 1), 0.02, *rng.uniform(-0.05, 0.05, 1))
            t = tube([q, q + (0.01, 0.06, 0), q + (0.03, 0.12, 0.01)], [0.012, 0.012, 0.002], 4, 4, 0.5)
            m.extras.append(t.paint(light(C.MOSS_L, 0.15), 0.0, t.along))
    stone = [crystal(p, o, h, h * 0.24, rng) for p, o, h in
             (((0.02, 0.88, 0.24), (0.1, 1, 0.5), 0.34), ((0.12, 0.84, 0.28), (0.5, 1, 0.7), 0.22), ((-0.1, 0.84, 0.29), (-0.5, 1, 0.8), 0.25),
              ((0.45, 0.84, 0.05), (1.0, 0.8, 0.1), 0.2), ((-0.47, 0.83, 0.02), (-1.0, 0.7, 0.0), 0.17))]
    m.extras += stone
    m.extras += [pat(e, "piedra") for e in rocks]
    for s, n in ((-1, "L"), (1, "R")):
        m.extras += [(e, "head") for e in ear((0.15 * s, 0.79, -0.18), (0.35 * s, 0.84, -0.2), 0.06, d["body_color"], light(d["cheek_color"], 0.1), 0.3, 0.4)]
        # Nudillos y antebrazo forrados de pedruscos, y brazalete de cadena.
        for x, y, z, r, on in ((0.62, 0.17, -0.02, 0.085, "hand"), (0.7, 0.18, -0.09, 0.06, "hand"), (0.6, 0.14, -0.19, 0.05, "hand"),
                               (0.68, 0.12, -0.17, 0.045, "hand"), (0.69, 0.42, 0.0, 0.075, "fore"), (0.66, 0.33, 0.02, 0.055, "fore")):
            m.extras.append((pat(rock((x * s, y, z), r, mix(STONE, STONE_L, rng.uniform(0, 1)), rng), "piedra"), on + n))
        m.extras.append((crystal((0.7 * s, 0.2, -0.06), (s, 0.5, 0.2), 0.16, 0.04, rng), "hand" + n))
        for q in range(9):
            a = math.tau * q / 9
            o = (math.cos(a) * (q % 2), 1 - q % 2, math.sin(a) * (q % 2) + 0.01)
            p = (0.605 * s + 0.112 * math.cos(a), 0.3 + 0.02 * math.sin(a), -0.055 + 0.11 * math.sin(a))
            m.extras.append((hoop(0.03, 0.009, IRON_L, p, o, 9, 5, 0.7), "fore" + n))
        m.extras.append((claws((0.2 * s, 0.045, 0.02), 0.115, 0.2, 3, 0.026, 0.065, STONE_L), "foot" + n))
    q, _ = on_skin(tree, 0, 0.775)
    nose = sculpt([ball(q + (0, -0.01, -0.03), (0.05, 0.05, 0.065), 9, 13), ball(q + (0.045, -0.025, -0.01), (0.032, 0.028, 0.035), 7, 9), ball(q + (-0.045, -0.025, -0.01), (0.032, 0.028, 0.035), 7, 9)], 0.009, 380, 2)
    m.extras.append((carve(nose.paint(mix(d["body_color"], d["cheek_color"], 0.5), 0.25), 36), "head"))
    m.extras.append((hoop(0.024, 0.006, GOLD_L, q + (0, -0.05, -0.07), (0.1, 0.2, 1), 12, 6, 0.9), "head"))
    # Cinturón, faldón de tiras de piel y una calavera de trofeo.
    m.extras += [(e, "pelvis") for e in strap(0.36, 0.322, 0.268, 0.045, LEATHER_L)]
    for k in range(15):
        a = math.tau * k / 15
        o = np.array([math.sin(a), 0, -math.cos(a)])
        ln, w = 0.13 + 0.05 * (k % 3), 0.075
        cutout = [(-w, 0), (w, 0), (w * 0.8, -ln * 0.8), (w * 0.25, -ln * 0.7), (0, -ln * 1.2), (-w * 0.4, -ln * 0.75), (-w * 0.85, -ln)]
        t = extrude(cutout, 0.02, LEATHER if k % 2 else dark(LEATHER_L, 0.1), o * (0.315, 0, 0.262) + (0, 0.345, 0), rot(y=-math.degrees(a)) @ rot(x=-12))
        t.sway = np.clip((0.34 - t.v[:, 1]) / ln, 0, 1) * 0.3
        m.extras.append((pat(t, "pelo"), "pelvis"))
    skull = [ball((0.2, 0.33, -0.25), (0.045, 0.045, 0.045), 9, 12).paint(C.BONE, 0.3), ball((0.2, 0.297, -0.268), (0.03, 0.022, 0.03), 7, 9).paint(C.BONE, 0.3)]
    skull += [ball((0.2 + x, 0.33, -0.29), (0.012, 0.014, 0.008), 5, 7).paint(rgb("#1c1420")) for x in (-0.016, 0.016)]
    m.extras.append((join(skull), "pelvis"))
    m.eyes = [((-0.08, 0.795, -0.355), 1.0), ((0.08, 0.795, -0.355), 1.0)]
    m.mouth = None
    sk.tip["jaw"] = np.array([0, 0.69, -0.44])
    m.jaw = lambda q: q.turn("jaw", -34)
    for x, w, ln in ((-0.1, 0.028, 0.13), (0.1, 0.028, 0.115), (-0.045, 0.015, 0.04), (0.0, 0.015, 0.035), (0.045, 0.015, 0.04)):
        m.teeth.append((tusk((x, 0.695, -0.425 + abs(x) * 0.75), w, ln, (0.012 * np.sign(x), 0, -0.02)), "jaw"))
    m.cheeks = None
    m.lid = dark(d["body_color"], 0.22)
    m.ao = 0.55
    m.hit = ((0, 0.6, 0), 0.5)
    skel_eyes(m)
    m.stride = 0.3 / 0.6
    ARM = ("arm", "fore", "hand")
    OUT = {"R": (0.7, 0.1, 0.7), "L": (-0.7, 0.1, 0.7)}

    def fists(p, at=(0, 0, 0), sides="RL"):
        for s in sides:
            k = 1 if s == "R" else -1
            p.reach([b + s for b in ARM], p.s.at["hand" + s] + np.asarray(at, float) * (k, 1, 1), None, OUT[s])

    def walk(p, t):
        """Anda apoyando los puños, como un gorila: el peso cae de lado a lado."""
        a = wave(t)
        p.move("pelvis", -0.035 * wave(t, 0.06), -0.02 + 0.022 * wave(2 * t, 0.2), 0).turn("pelvis", -5, 9 * a, -6 * wave(t, 0.06))
        p.turn("chest", -12 + 4 * wave(2 * t, 0.1), -15 * a, 8 * wave(t, 0.1)).turn("head", 15 - 4 * wave(2 * t, 0.2), 8 * a, -5 * wave(t, 0.15))
        for s, o in (("R", 0.0), ("L", 0.5)):
            step(p, s, t + o, 0.3, 0.085, roll=20)
            z, y, _ = K.footfall(t + o + 0.45, 0.5, 0.15, 0.55)
            p.reach([b + s for b in ARM], p.s.at["hand" + s] + (0, -0.05 + y, z - 0.12), K.euler(18), OUT[s])

    def idle(p, t):
        a = wave(t)
        p.move("pelvis", 0, 0.01 * a, 0).turn("pelvis", -3).turn("chest", -6 + 4 * a, 3 * wave(t, 0.3)).turn("head", 8 - 3 * wave(t, 0.1), -8 * wave(t, 0.3))
        stand(p)
        fists(p, (0, -0.04, -0.04))

    def attack(p, t):
        """Los dos puños por encima de la cabeza, y abajo con todo."""
        up = keys(t, (0, 0), (0.42, 1), (0.52, 1), (0.58, 0), (1, 0))
        hit = snap(t, (0, 0), (0.5, 0), (0.57, 1), (0.78, 0.9), (1, 0))
        p.move("pelvis", 0, 0.05 * up - 0.09 * hit, 0.05 * up - 0.08 * hit).turn("pelvis", 10 * up - 16 * hit).turn("chest", 20 * up - 38 * hit).turn("head", -4 * up + 34 * hit)
        stand(p)
        rest = 1 - max(up, hit)
        for s, k in (("R", 1), ("L", -1)):
            goal = (p.s.at["hand" + s] + (0, -0.03, -0.04)) * rest
            goal = goal + np.array([0.3 * k, 1.22, 0.02]) * up * (1 - hit) + np.array([0.24 * k, 0.12, -0.52]) * hit
            p.reach([b + s for b in ARM], goal / max(rest + up * (1 - hit) + hit, 1e-6), K.euler(-150 * up + 25 * hit), (0.9 * k, 0.1, 0.3))

    def claw(p, t):
        """Barrido de revés con el puño derecho."""
        up = keys(t, (0, 0), (0.42, 1), (0.52, 1), (0.6, 0), (1, 0))
        hit = snap(t, (0, 0), (0.5, 0), (0.6, 1), (0.75, 0.9), (1, 0))
        p.turn("pelvis", -4, -18 * up + 24 * hit).turn("chest", -8, -34 * up + 46 * hit, 6 * up).turn("head", 10, 44 * up - 50 * hit)
        stand(p)
        rest = 1 - max(up, hit)
        goal = p.s.at["handR"] * rest + np.array([0.86, 0.5, 0.2]) * up * (1 - hit) + np.array([0.1, 0.3, -0.72]) * hit
        p.reach([b + "R" for b in ARM], goal / max(rest + up * (1 - hit) + hit, 1e-6), K.euler(20 * hit, 0, 40 * up), (0.8, 0.2, 0.5))
        fists(p, (0, -0.03, -0.03), "L")

    def flail(p, t):
        p.turn("head", 12 * wave(3 * t), 0, 9 * wave(2 * t))
        K.flail_limbs(p, t, ("armR", "armL", "foreR", "foreL"), ("thighR", "thighL"), 40)

    def stun(p, t):
        K.dizzy(p, t, arms=("arm",))

    m.clips = {"walk": (1.1, True, walk), "idle": (2.0, True, idle), "attack": (0.9, False, attack), "claw": (0.8, False, claw),
               "stun": (1.4, True, stun), "flail": (0.6, True, flail)}
    return m


def gelaton(d, eye):
    """Rey Gelatón: montaña de gelatina con corona, manto de armiño, cetro y lo que se ha ido comiendo."""
    m = Beast()
    sk = m.skel
    sk.bone("pelvis", None, (0, 0.05, 0), (0, 0.16, 0), 0.42)
    sk.bone("chest", "pelvis", (0, 0.3, 0), (0, 0.44, 0), 0.36)
    sk.bone("head", "chest", (0, 0.56, 0), (0, 0.76, -0.02), 0.27)
    sk.bone("jaw", "head", (0, 0.47, -0.32), (0, 0.42, -0.38), 0.08)
    sk.bone("crown", "head", (0.03, 0.87, 0.0))
    for i in range(6):
        a = math.tau * i / 6
        o = np.array([math.sin(a), 0, -math.cos(a)])
        sk.bone(f"hem{i}", "pelvis", o * 0.34 + (0, 0.14, 0), o * 0.52 + (0, 0.05, 0), 0.16)
    sk.limb(("arm", "fore", "hand"), "chest", [(0.27, 0.52, -0.08), (0.44, 0.45, -0.12), (0.51, 0.5, -0.27), (0.5, 0.55, -0.34)], (0.09, 0.07, 0.085))
    rng = np.random.default_rng(40)
    parts = [
        ball((0, 0.42, 0), (0.4, 0.4, 0.38), 16, 26),
        ball((0, 0.15, 0), (0.5, 0.2, 0.47), 12, 28),
        ball((0, 0.66, -0.02), (0.29, 0.26, 0.27), 14, 22),
    ]
    for k in range(15):
        a = math.tau * (k + 0.3) / 15
        r = rng.uniform(0.07, 0.13)
        parts.append(ball((math.sin(a) * 0.46, 0.04, -math.cos(a) * 0.43), (r, r * 0.6, r), 8, 10))
    # Lorzas y goterones que le cuelgan.
    for k in range(13):
        a = math.tau * k / 13 + 0.2
        y = 0.36 + 0.05 * math.sin(k * 2.7)
        o = np.array([math.sin(a), 0, -math.cos(a)])
        ln = rng.uniform(0.07, 0.17)
        parts.append(tube([o * (0.39, 0, 0.37) + Y3 * (y + 0.06), o * (0.42, 0, 0.4) + Y3 * (y - ln * 0.5), o * (0.43, 0, 0.41) + Y3 * (y - ln)],
                          [0.045, 0.036, 0.048], 7, 8))
    # Bigotes de goma.
    for s in (-1, 1):
        parts.append(tube([(0.02 * s, 0.605, -0.29), (0.13 * s, 0.575, -0.32), (0.24 * s, 0.6, -0.27), (0.3 * s, 0.68, -0.23)],
                          [0.03, 0.036, 0.026, 0.012], 12, 9))
    # Brazos: el del cetro y el de mandar.
    for s in (-1, 1):
        f = np.array([s, 1, 1])
        parts += [tube([np.array(q) * f for q in ((0.24, 0.53, -0.06), (0.35, 0.47, -0.1), (0.44, 0.45, -0.12), (0.49, 0.47, -0.2), (0.51, 0.5, -0.27))], [0.11, 0.085, 0.07, 0.062, 0.056], 15, 13),
                  ball(np.array((0.51, 0.52, -0.31)) * f, (0.075, 0.07, 0.07), 10, 14)]
        parts += [sided(q, s) for q in fingers((0.5, 0.54, -0.35), (-0.1, 0.25, -1), (1, 0.15, 0), 0.028, 0.09, 3, (-0.7, 0.6, -0.3))]
    g = sculpt(parts, 0.013, 9000, 4, cut_floor=0.0)
    y = g.v[:, 1]
    c = mix(dark(d["accent_color"], 0.1), d["body_color"], sstep(0.0, 0.3, y))
    c = mix(c, light(d["body_color"], 0.42), sstep(0.5, 0.92, y))
    belly = 1 - sstep(0.55, 1.0, np.hypot(g.v[:, 0] / 0.32, (y - 0.3) / 0.24))
    c = mix(c, d["belly_color"], belly * sstep(0.15, 0.35, -g.v[:, 2]) * 0.8)
    c = mix(c, light(d["body_color"], 0.5), sstep(0.42, 0.52, np.abs(g.v[:, 0])) * sstep(0.35, 0.45, y) * 0.6)
    socket = 1 - sstep(0.6, 1.2, np.hypot((np.abs(g.v[:, 0]) - 0.125) / 0.13, (y - 0.71) / 0.11))
    c = mix(c, dark(d["accent_color"], 0.1), socket * sstep(0.12, 0.2, -g.v[:, 2]) * 0.5)
    g = m.skin = pat(carve(g.paint(c, 1.0), 620, 0.25, 0.08), "gel")
    tree = bvh(g)
    for k in range(60):
        a = rng.uniform(0.0, math.tau)
        yy = rng.uniform(0.1, 0.5)
        if abs((a + math.pi) % math.tau - math.pi) < 0.5 and yy > 0.42:
            continue
        m.extras.append(spot(tree, (0, yy, 0), (math.sin(a), 0.1, -math.cos(a)), rng.uniform(0.012, 0.034), light(d["body_color"], 0.32), 0.3, 0.5))

    def stuck(g_, a, y, lean=(0, 0, 0), out=0.0):
        """Algo que se tragó y le asoma por la piel."""
        o = np.array([math.sin(a), 0, -math.cos(a)])
        h, _, _, _ = tree.ray_cast(Vector(o * 2 + (0, y, 0)), Vector(-o))
        r = rot(y=-math.degrees(a)) @ rot(*lean)
        m.extras.append(place(g_, np.array(h) + o * out, r))

    # Un casco, una espada, un escudo, una puerta con su aldaba, un barril y huesos.
    helm = join([lathe([(0.075, -0.05), (0.08, 0.0), (0.06, 0.06), (0, 0.09)], 10, IRON_L, gloss=0.6), hoop(0.078, 0.012, GOLD, (0, -0.02, 0), None, 12, 5, 0.8)])
    stuck(helm, 1.05, 0.33, (-50, 0, 20))
    sword = join([box((0, 0.16, 0), (0.035, 0.26, 0.012), light(IRON_L, 0.3), 0.004, gloss=0.8, top=(0.3, 1)), box((0, 0.025, 0), (0.12, 0.022, 0.025), GOLD, 0.006, gloss=0.8),
                  pipe([(0, 0.02, 0), (0, -0.06, 0)], 0.012, LEATHER, 3, 6), ball((0, -0.07, 0), 0.02, 5, 7).paint(RUBY, 0.9)])
    stuck(sword, 5.2, 0.34, (-60, 0, -25), 0.02)
    shield = join([extrude([(-0.09, 0.08), (0, 0.1), (0.09, 0.08), (0.08, -0.03), (0, -0.12), (-0.08, -0.03)], 0.03, SAPPHIRE, gloss=0.3, puff=0.01, side=IRON),
                   extrude([(-0.02, 0.085), (0.02, 0.085), (0.02, -0.09), (-0.02, -0.09)], 0.05, GOLD, gloss=0.8)])
    stuck(shield, 2.3, 0.26, (10, 0, -24))
    planks = [box((x, 0, 0), (0.055, 0.28 - 0.03 * abs(x) * 10, 0.03), vary_wood(rng), 0.006) for x in (-0.09, -0.03, 0.03, 0.09)]
    door = join(planks + [box((0, q, 0.012), (0.24, 0.025, 0.03), IRON, 0.005, gloss=0.5) for q in (-0.07, 0.07)] + [hoop(0.022, 0.006, GOLD, (0.05, 0, 0.035), (0, 0, 1), 10, 5, 0.8)])
    stuck(door, 3.7, 0.22, (0, 180, 18))
    barrel = join([lathe([(0.055, -0.09), (0.075, -0.03), (0.075, 0.03), (0.055, 0.09), (0, 0.09)], 10, [WOOD, WOOD_L, WOOD, WOOD_D]), hoop(0.074, 0.009, IRON, (0, 0.035, 0), None, 12, 5), hoop(0.074, 0.009, IRON, (0, -0.035, 0), None, 12, 5)])
    stuck(barrel, 4.5, 0.16, (30, 0, 60))
    for a, yy, z in ((0.7, 0.14, 30), (5.75, 0.17, -40), (2.9, 0.4, 70)):
        b = join([tube([(-0.06, 0, 0), (0, 0, 0), (0.06, 0, 0)], [0.014, 0.01, 0.014], 5, 7)] + [ball((x, q, 0), 0.018, 6, 8) for x in (-0.065, 0.065) for q in (-0.013, 0.013)])
        stuck(b.paint(C.BONE, 0.3), a, yy, (0, 0, z), 0.005)
    # Manto real: terciopelo por detrás con vuelta de armiño.
    red, red_d = rgb("#5b2a9a"), rgb("#3a1a6e")
    n, rows = 45, 14
    v = []
    for lay in (0.0, 0.016):
        for i in range(rows):
            t = i / (rows - 1)
            for j in range(n):
                a = math.radians(68 + 224 * j / (n - 1))
                ruck = 0.022 * math.sin(j * 0.87) * t
                r = 0.31 + 0.27 * t**1.25 + ruck - lay
                v.append([math.sin(a) * r, 0.64 - 0.6 * t**0.9, -math.cos(a) * r * 0.96 + 0.015])
    f = []
    for lay in (0, 1):
        for i in range(rows - 1):
            for j in range(n - 1):
                q = lay * rows * n + i * n + j
                quad = (q, q + 1, q + n + 1, q + n)
                f.append(quad if lay else quad[::-1])
    cape = Geo(v, f)
    fold = np.tile(np.array([0.5 + 0.5 * math.sin(j * 0.87) for j in range(n)]), rows * 2)
    m.extras.append((facet(cape.paint(mix(red_d, light(red, 0.12), fold), 0.1, np.tile(np.repeat(np.linspace(0, 1, rows), n), 2) * 0.5)), "soft"))
    fur = rgb("#f6efe2")

    def ermine(pts, r):
        out = []
        c = spline(np.array(pts), max(6, len(pts) * 2))
        for k, p in enumerate(c):
            out.append((ball(p, r * rng.uniform(0.92, 1.15), 7, 9).paint(fur, 0.0), "soft"))
            if k % 3 == 1:
                o = np.array([p[0], 0.1, p[2]])
                o /= np.linalg.norm(o)
                out.append((ball(p + o * r * 0.85, (r * 0.22, r * 0.5, r * 0.22), 5, 7).paint(rgb("#2a2236"), 0.0), "soft"))
        return out

    top = [(math.sin(a) * 0.315, 0.645, -math.cos(a) * 0.3 + 0.015) for a in np.radians(np.linspace(52, 308, 17))]
    low = [(math.sin(a) * 0.585, 0.045, -math.cos(a) * 0.56 + 0.015) for a in np.radians(np.linspace(68, 292, 17))]
    m.extras += ermine(top, 0.05) + ermine(low, 0.04)
    for s in (-1, 1):
        a = math.radians(68)
        side = []
        for t in np.linspace(0, 1, 7):
            r = 0.31 + 0.27 * t**1.25
            side.append((s * math.sin(a) * r, 0.64 - 0.6 * t**0.9, -math.cos(a) * r * 0.96 + 0.015))
        m.extras += ermine(side, 0.036)
        m.extras.append(ball((0.235 * s, 0.615, -0.2), 0.034, 7, 9).paint(GOLD_L, 0.9))
    # La corona.
    q = [lathe([(0.2, -0.03), (0.215, 0.0), (0.21, 0.05), (0.185, 0.05), (0.18, -0.03)], 20, GOLD, gloss=0.8), hoop(0.212, 0.014, GOLD_L, (0, -0.02, 0), None, 22, 6, 0.8),
         hoop(0.21, 0.012, GOLD_L, (0, 0.05, 0), None, 22, 6, 0.8), lathe([(0.175, 0.0), (0.18, 0.09), (0.12, 0.15), (0, 0.17)], 14, red, gloss=0.1)]
    for k in range(7):
        a = math.tau * k / 7
        o = np.array([math.sin(a), 0, -math.cos(a)])
        r_ = rot(y=-math.degrees(a) + 180)
        q.append(extrude([(-0.075, 0), (0.075, 0), (0.05, 0.08), (0, 0.19), (-0.05, 0.08)], 0.028, GOLD_L, o * 0.2 + Y3 * 0.045, r_, gloss=0.8, puff=0.006))
        q.append(ball(o * 0.2 + Y3 * 0.245, 0.026, 6, 8).paint(GOLD_L, 0.9))
        q.append(facet(ball(o * 0.222 + Y3 * 0.012, (0.028, 0.026, 0.028), 4, 6)).paint((RUBY, SAPPHIRE, rgb("#3fc76a"))[k % 3], 0.95))
    m.extras.append((place(join(q), (0.03, 0.89, 0.0), rot(x=5, z=-8), 1.05), "crown"))
    # Racimos de cristal que ya le crecen dentro.
    m.extras += cluster(tree, (0, 0.2, 0), (0.95, 0.3, -0.55), 0.15, rng, 5) + cluster(tree, (0, 0.2, 0), (-1, 0.35, -0.4), 0.17, rng, 5)
    rodp = [lathe([(0.018, -0.22), (0.018, 0.34), (0.045, 0.36), (0.05, 0.4), (0.02, 0.43)], 9, [GOLD, GOLD_L, GOLD, GOLD_L], gloss=0.8), ball((0, -0.23, 0), 0.032, 6, 8).paint(RUBY, 0.9)]
    rodp += [hoop(0.02, 0.012, GOLD_L, (0, y_, 0), None, 9, 5, 0.8) for y_ in (-0.12, 0.12, 0.24)]
    for k in range(4):
        a = math.tau * k / 4
        o = np.array([math.cos(a), 0, math.sin(a)])
        rodp.append(pipe([o * 0.03 + Y3 * 0.4, o * 0.1 + Y3 * 0.47, o * 0.085 + Y3 * 0.57], [0.016, 0.014, 0.005], GOLD_L, 7, 6, 0.8))
    rodp.append(crystal((0, 0.43, 0), (0, 1, 0), 0.27, 0.06, rng, True))
    m.extras.append((place(join(rodp), (0.5, 0.55, -0.37), rot(x=-16, z=-12)), "handR"))
    m.extras += [(hoop(0.066, 0.015, GOLD_L, (0.505 * s, 0.495, -0.255), (0.0, 0.3, -1), 16, 7, 0.9), "fore" + n) for s, n in ((1, "R"), (-1, "L"))]
    for k, gem in enumerate((RUBY, SAPPHIRE, rgb("#3fc76a"))):
        x, y = -0.45 - 0.049 * k, 0.55 + 0.004 * k
        m.extras.append((join([hoop(0.031, 0.008, GOLD, (x, y, -0.385), (0, 0.25, -1), 11, 5, 0.9), facet(ball((x, 0.585, -0.385), 0.018, 4, 6)).paint(gem, 0.95)]), "handL"))
    m.eyes = [((-0.125, 0.715, -0.24), 1.0), ((0.13, 0.7, -0.245), 0.86)]
    # Cejas de rey ofendido.
    for s in (-1, 1):
        t = tube([(0.035 * s, 0.735, -0.36), (0.12 * s, 0.795, -0.35), (0.235 * s, 0.86, -0.23)], [0.026, 0.036, 0.012], 12, 9)
        m.extras.append((carve(t.paint(mix(d["accent_color"], dark(d["accent_color"], 0.3), t.along), 0.6), 30), "head"))
    m.mouth = {"y": 0.52, "w": 0.19, "h": 0.07, "curl": 0.1}
    for x, w, ln in ((-0.13, 0.024, 0.075), (0.12, 0.024, 0.07), (-0.05, 0.014, 0.03), (0.04, 0.014, 0.03)):
        p, _ = on_skin(tree, x, 0.52)
        m.teeth.append((fang((x, 0.535, p[2] - 0.006), w, ln), "head"))
    m.cheeks = (0.24, 0.52, 0.045)
    m.lid = mix(d["body_color"], d["accent_color"], 0.35)
    m.hit = ((0, 0.42, 0), 0.5)
    skel_eyes(m)
    limbs = [b + s for b in ("arm", "fore", "hand") for s in "RL"]

    def weigh(v, w):
        """Los brazos salen de una mole muy gorda: pasado el hombro, sólo mandan sus huesos."""
        k = sstep(0.33, 0.42, np.abs(v[:, 0])) * sstep(0.38, 0.43, v[:, 1]) * (1 - sstep(0.0, 0.04, v[:, 2]))
        return w * (1 - k)[:, None] + sk.weights(v, limbs) * k[:, None]

    m.weigh = weigh
    m.stride = 0.42

    def hem(p, t, amp, spin=0.0):
        """El faldón ondula alrededor."""
        for i in range(6):
            k = wave(t, i / 6 * spin)
            p.turn(f"hem{i}", -amp * k * math.cos(math.tau * i / 6), 0, -amp * k * math.sin(math.tau * i / 6)).move(f"hem{i}", 0, 0.0012 * amp * k, 0)

    def flare(p, k):
        """Todo el faldón se abre (> 0) o se recoge a la vez."""
        for i in range(6):
            a = math.tau * i / 6
            p.turn(f"hem{i}", k * math.cos(a), 0, k * math.sin(a))

    def arms(p, x=0.0, z=0.0, fore=0.0):
        p.both("arm", x, 0, z).both("fore", fore)

    def walk(p, t):
        """Un bote por vuelta: se aplasta, sube estirado y todo le llega tarde."""
        sq = keys(t, (0, 0.6), (0.1, 1), (0.22, 0), (0.88, 0), (1, 0.6))
        air = keys(t, (0.16, 0), (0.42, 1), (0.7, 0.9), (0.95, 0), (1, 0))
        late = keys(t, (0, 0.6), (0.12, 0), (0.6, 0), (0.95, 1), (1, 0.6))
        p.turn("chest", 7 * air - 9 * sq).turn("head", -10 * air + 14 * sq).turn("crown", 12 * wave(t, 0.7) - 5, 0, 5 * wave(2 * t)).move("crown", 0, 0.05 * late, 0)
        p.move("head", 0, 0.03 * air - 0.045 * sq, 0).move("chest", 0, 0.025 * air - 0.03 * sq, 0)
        arms(p, 14 * sq - 10 * air, 26 * air - 12 * sq, 18 * sq)
        flare(p, 26 * air - 20 * sq)

    def idle(p, t):
        a = wave(t)
        p.move("chest", 0.012 * a, 0.012 * wave(2 * t), 0).move("head", 0.016 * wave(t, 0.1), 0.012 * wave(2 * t, 0.1), 0).turn("head", 3 * wave(2 * t, 0.2), 6 * wave(t, 0.3), 3 * a)
        p.turn("crown", 0, 0, 5 * wave(t, 0.3))
        hem(p, t, 7, 1.0)
        p.turn("armR", 7 * a, 0, 3 * a).turn("foreR", 6 * wave(t, 0.2)).turn("armL", -8 + 7 * wave(t, 0.4), 0, -8).turn("handL", 14 * wave(2 * t))

    def attack(p, t):
        """Cetro en alto mientras salta y a plomo al caer (el salto lo pone el juego)."""
        sq = keys(t, (0, 0), (0.32, 1), (0.39, 0), (1, 0))
        up = keys(t, (0.32, 0), (0.5, 1), (0.68, 1), (0.73, 0), (1, 0))
        hit = snap(t, (0, 0), (0.7, 0), (0.73, 1), (0.88, 0.5), (1, 0))
        p.move("head", 0, -0.06 * sq + 0.05 * up - 0.09 * hit, 0).turn("chest", -10 * sq + 13 * up - 16 * hit).turn("head", 15 * sq - 9 * up + 14 * hit)
        arms(p, 20 * sq + 70 * up - 6 * hit, -12 * sq + 52 * up + 20 * hit, 22 * sq + 20 * up)
        p.turn("crown", 0, 0, 10 * wave(3 * t) * hit).move("crown", 0, 0.12 * hit * (1 - ease(0.8, 1, t)), 0)
        p.turn("handR", -66 * up - 40 * hit)
        flare(p, 30 * up - 26 * sq - 34 * hit)

    def claw(p, t):
        """Cetrazo."""
        up = keys(t, (0, 0), (0.42, 1), (0.52, 1), (0.6, 0), (1, 0))
        hit = snap(t, (0, 0), (0.5, 0), (0.59, 1), (0.78, 0.9), (1, 0))
        p.turn("chest", 10 * up - 22 * hit, -22 * up + 18 * hit).turn("head", -4 * up + 16 * hit, 16 * up - 14 * hit).turn("crown", 9 * hit - 6 * up)
        p.turn("armR", 82 * up - 34 * hit, 0, 26 * up - 8 * hit).turn("foreR", 26 * up - 40 * hit).turn("handR", -70 * up - 22 * hit)
        p.turn("armL", -16 * up, 0, -26 * up)
        hem(p, t, 12, 1.0)

    def roar(p, t):
        k = keys(t, (0, 0), (0.2, 1), (0.8, 1), (1, 0))
        sh = wave(9 * t) * k
        p.move("head", 0.006 * sh, 0.05 * k, 0).turn("chest", 9 * k, 0, 1.5 * sh).turn("head", 15 * k, 0, 3 * sh).turn("crown", 0, 0, 6 * sh)
        arms(p, 58 * k + 4 * sh, 54 * k, 16 * k)
        p.turn("handR", -62 * k)
        hem(p, 3 * t, 16 * k, 1.0)

    def flail(p, t):
        p.turn("head", 9 * wave(2 * t), 0, 14 * wave(3 * t)).turn("crown", 0, 0, 14 * wave(3 * t, 0.2))
        K.flail_limbs(p, t, ("armR", "armL", "foreR", "foreL"))
        hem(p, 2 * t, 18, 1.0)

    def stun(p, t):
        p.turn("chest", 5 * wave(t), 0, 7 * wave(t, 0.25)).turn("head", 9 * wave(t, 0.15), 0, 12 * wave(t, 0.4)).turn("crown", 0, 0, 12 * wave(t, 0.5))
        arms(p, -14, -12)
        hem(p, t, 9, 1.0)

    m.clips = {"walk": (1.0, True, walk), "idle": (2.0, True, idle), "attack": (1.7, False, attack), "claw": (1.1, False, claw),
               "roar": (1.1, False, roar), "stun": (1.4, True, stun), "flail": (0.6, True, flail)}
    return m


def caracolosa(d, eye):
    """Caracolosa: caracol de asedio con la concha de sillares, torre almenada y catapulta en lo alto."""
    m = Beast()
    sk = m.skel
    sk.bone("pelvis", None, (0, 0.1, 0.14), (0, 0.13, 0.02), 0.2)
    sk.bone("tail0", "pelvis", (0, 0.1, 0.34), (0, 0.08, 0.5), 0.16).bone("tail1", "tail0", (0, 0.07, 0.58), (0, 0.04, 0.82), 0.12)
    sk.bone("chest", "pelvis", (0, 0.13, -0.1), (0, 0.15, -0.24), 0.18)
    sk.bone("neck", "chest", (0, 0.19, -0.36), (0, 0.28, -0.5), 0.13)
    sk.bone("head", "neck", (0, 0.35, -0.55), (0, 0.41, -0.64), 0.15)
    sk.bone("jaw", "head", (0, 0.33, -0.72), (0, 0.29, -0.76), 0.05)
    sk.bone("shell", "pelvis", (0, 0.24, 0.14))
    sk.bone("tower", "shell", (0, 0.78, 0.16))
    sk.bone("sling", "tower", (0, 1.25, 0.16))
    for i, x in enumerate((-0.09, 0.09)):
        sk.bone(f"stalk{i}", "head", (x, 0.45, -0.66))
    rng = np.random.default_rng(51)
    parts = [
        tube([(0, 0.03, 0.86), (0, 0.06, 0.66), (0, 0.1, 0.38), (0, 0.13, 0.08), (0, 0.15, -0.22), (0, 0.22, -0.44), (0, 0.33, -0.56), (0, 0.4, -0.6)],
             [0.03, 0.09, 0.17, 0.2, 0.18, 0.145, 0.13, 0.13], 26, 18),
        ball((0, 0.4, -0.62), (0.175, 0.145, 0.155), 12, 18),
        ball((0, 0.34, -0.7), (0.14, 0.09, 0.1), 10, 16),
        ball((0, 0.03, 0.14), (0.25, 0.045, 0.7), 8, 26),
    ]
    for k in range(34):
        a = math.tau * k / 34
        z = 0.14 - math.cos(a) * 0.7
        w = 0.25 * math.sqrt(max(0.0, 1 - ((z - 0.14) / 0.72) ** 2))
        r = 0.045 + 0.014 * math.cos(k * math.pi)
        parts.append(ball((math.copysign(w, math.sin(a)), 0.028, z), (r * 1.2, r * 0.75, r * 1.1), 6, 8))
    g = sculpt(parts, 0.013, 6500, 4, cut_floor=0.0)
    y, z = g.v[:, 1], g.v[:, 2]
    c = mix(d["accent_color"], d["body_color"], sstep(0.03, 0.12, y))
    c = mix(c, light(d["body_color"], 0.32), sstep(0.3, 0.52, y))
    throat = (1 - sstep(0.07, 0.12, np.abs(g.v[:, 0]))) * sstep(0.4, 0.55, -z) * (1 - sstep(0.3, 0.36, y))
    c = mix(c, d["belly_color"], throat)
    blot = sstep(0.3, 0.8, np.sin(g.v[:, 0] * 23 + 1) * np.sin(z * 19) + 0.4 * np.sin(y * 40)) * sstep(0.1, 0.16, y)
    c = mix(c, dark(d["body_color"], 0.4), blot * 0.5)
    g = m.skin = pat(carve(g.paint(c, 0.9), 420), "poros")
    tree = bvh(g)
    for k in range(22):
        zz = -0.5 + 0.06 * k
        s = -1 if k % 2 else 1
        m.extras.append(spot(tree, (0, 0.14, zz), (s * rng.uniform(0.6, 1.4), 0.9, 0), rng.uniform(0.018, 0.034), d["accent_color"], 0.45, 0.2))
    start = len(m.extras)
    # La concha: una espiral de sillares, cada anillo con su tono y sus juntas.
    ctr = np.array([0.0, 0.42, 0.14])
    courses, sides = 34, 22
    n = courses * 3
    v, f, cols, sheen = [], [], [], []
    turns = 2.15
    for i in range(n):
        # Cada hilada: junta hundida, cara, y otra vez junta.
        t = min(1.0, (i // 3 + (0.0, 0.1, 0.9)[i % 3]) / courses)
        a = math.radians(-52) + turns * math.tau * t
        R = 0.245 * (1 - t) ** 1.0 + 0.012
        r = 0.205 * (1 - t) ** 0.92 + 0.02
        x_off = 0.0
        c0 = ctr + (x_off, math.sin(a) * R * 1.0, -math.cos(a) * R)
        o = np.array([0, math.sin(a), -math.cos(a)])
        for j in range(sides):
            b = math.tau * j / sides
            block = 1.0 if i % 3 else 0.925
            wide = 1.2 * (1 - 0.25 * t)
            v.append(c0 + (o * math.cos(b) + np.array([1.0, 0, 0]) * math.sin(b) * wide) * r * block)
    for i in range(n - 1):
        for j in range(sides):
            f.append((i * sides + j, i * sides + (j + 1) % sides, (i + 1) * sides + (j + 1) % sides, (i + 1) * sides + j))
    f.append(tuple(range(sides))[::-1])
    f.append(tuple((n - 1) * sides + j for j in range(sides)))
    shell = facet(Geo(v, f))
    # Colores por cara: `facet` parte los vértices de tres en tres, en el orden de las caras.
    tone = []
    for i in range(n - 1):
        for j in range(sides):
            blk = np.random.default_rng((i // 3) * 40 + (j + (i // 3) % 2) // 2)
            base = mix(STONE_D, STONE_L, blk.uniform(0.15, 0.9)) * (1.0, 0.97, 0.95)
            tone += [base if i % 3 == 1 else dark(base, 0.42)] * 2
    col = []
    for fc, tr in zip(tone + [STONE_D] * (2 * sides), shell.f):
        col += [fc] * 3
    col = np.array(col[: len(shell.v)]) if len(col) >= len(shell.v) else None
    if col is None:
        shell.paint(STONE_L, 0.05)
    else:
        shell.paint(col, 0.05)
    up = 0.5 + 0.5 * (shell.n @ np.array([-0.2, 0.95, -0.2]))
    shell.c = np.clip(shell.c * (0.72 + 0.42 * up)[:, None], 0, 1)
    moss = sstep(0.8, 0.98, up + 0.12 * np.sin(shell.v[:, 0] * 31) * np.sin(shell.v[:, 2] * 27))
    shell.c = mix(shell.c, mix(C.MOSS_D, C.MOSS_L, 0.55), moss * 0.75)
    m.extras.append(shell)
    # Remate de la espiral a cada lado: roseta de hierro.
    for s in (-1, 1):
        m.extras.append(lathe([(0.085, 0), (0.08, 0.03), (0.04, 0.055), (0, 0.075)], 10, IRON, (0.105 * s, 0.42, 0.14), (s, 0, 0), gloss=0.6))
        m.extras.append(hoop(0.082, 0.014, GOLD, (0.115 * s, 0.42, 0.14), (1, 0, 0), 16, 6, 0.8))
        for k in range(5):
            a = math.tau * k / 5 + 0.3
            p = np.array([0.21 * s, 0.42 + math.sin(a) * 0.29, 0.14 + math.cos(a) * 0.29])
            t = tube([p, p + (0.06 * s, 0, 0), p + (0.12 * s, 0.01, 0)], [0.035, 0.024, 0.003], 4, 6)
            m.extras.append(facet(t.paint(mix(IRON, light(IRON_L, 0.2), t.along), 0.7)))
    m.extras[start:] = [e if isinstance(e, tuple) else (pat(e, "piedra" if e is shell else "metal"), "shell") for e in m.extras[start:]]
    start = len(m.extras)
    # La torre: tronco de sillares, almenas, ventanas encendidas y estandartes.
    base = np.array([0, 0.8, 0.16])
    glow = []
    for lv in range(5):
        r = 0.205 - 0.012 * lv
        cnt = 11
        for j in range(cnt):
            a = math.tau * (j + 0.5 * (lv % 2)) / cnt
            o = np.array([math.cos(a), 0, math.sin(a)])
            tone_ = mix(STONE, STONE_L, rng.uniform(0, 1)) * (1.0, 0.97, 0.94)
            m.extras.append(box(base + o * (r - 0.03) + Y3 * (0.055 * lv + 0.01), (0.09, 0.052, math.tau * r / cnt * 0.95), tone_, 0.011, rot(y=-math.degrees(a)), wob=0.004, rng=rng))
    m.extras.append(lathe([(0.17, -0.05), (0.15, 0.25)], 12, STONE_D, base))
    m.extras.append(lathe([(0.17, 0.24), (0.225, 0.285), (0.23, 0.32), (0.0, 0.322)], 14, [STONE_D, STONE_L, WOOD_L], base))
    for j in range(8):
        a = math.tau * (j + 0.5) / 8
        o = np.array([math.cos(a), 0, math.sin(a)])
        m.extras.append(box(base + o * 0.2 + Y3 * 0.355, (0.055, 0.085, 0.092), mix(STONE, STONE_L, rng.uniform(0.2, 1)), 0.012, rot(y=-math.degrees(a))))
    for a in (-90, 30, 150):
        q = math.radians(a)
        o = np.array([math.cos(q), 0, math.sin(q)])
        r_ = rot(y=-a + 90)
        arch = [(-0.03, -0.045), (0.03, -0.045), (0.03, 0.02), (0.017, 0.045), (0, 0.055), (-0.017, 0.045), (-0.03, 0.02)]
        m.extras.append(extrude([(x * 1.5, y_ * 1.35) for x, y_ in arch], 0.03, STONE_D, base + o * 0.19 + Y3 * 0.12, r_))
        glow.append(extrude(arch, 0.036, EMBER_L, base + o * 0.194 + Y3 * 0.12, r_))
    for s in (-1, 1):
        p = base + (0.2 * s, 0.3, -0.02)
        m.extras.append(pipe([p, p + (0.02 * s, 0.32, 0)], 0.011, WOOD_D, 3, 6))
        fl = [(0, 0), (0.2, -0.03), (0.14, -0.065), (0.2, -0.11), (0, -0.13)]
        b = extrude(fl, 0.01, RUBY, p + (0.02 * s, 0.31, 0), rot(y=-70))
        b.sway = np.full(len(b.v), 0.35)
        m.extras.append(b)
        # Faldones con el emblema a los lados de la concha.
        bn = extrude([(-0.075, 0), (0.075, 0), (0.075, -0.2), (0, -0.26), (-0.075, -0.2)], 0.012, RUBY, (0.235 * s, 0.755, 0.16), rot(y=90, z=0) @ rot(x=0))
        m.extras.append(place(bn, (0.03 * s, 0, 0)))
        m.extras.append(extrude([(0, 0.035), (0.03, 0), (0, -0.045), (-0.03, 0)], 0.026, GOLD_L, (0.265 * s, 0.64, 0.16), rot(y=90), gloss=0.8))
    m.extras[start:] = [e if isinstance(e, tuple) else (e, "tower") for e in m.extras[start:]]
    start = len(m.extras)
    # Cadenas y correas que sujetan la torre a la concha.
    for s in (-1, 1):
        for zz in (-0.1, 0.4):
            m.extras.append(pipe([(0.17 * s, 0.86, 0.16 + (zz - 0.15) * 0.4), (0.245 * s, 0.68, zz), (0.24 * s, 0.45, zz * 1.05)], 0.016, IRON_D, 9, 6, 0.6))
    bits = cluster(tree, (0, 0.1, 0.6), (0.5, 1, 0.5), 0.17, rng, 5) + cluster(tree, (0, 0.1, 0.55), (-0.7, 1, 0.2), 0.14, rng, 4)
    for x, y_, zz in ((-0.22, 0.6, 0.35), (0.2, 0.68, -0.06), (0.16, 0.3, 0.5)):
        m.extras.append((crystal((x, y_, zz), (np.sign(x), 0.8, 0.3), 0.15, 0.035, rng), "shell"))
    m.extras[start:] = [e if isinstance(e, tuple) else (e, "shell") for e in m.extras[start:]] + bits
    start = len(m.extras)
    # La catapulta: el brazo gira por el eje (la pieza ArmR).
    top = base + Y3 * 0.32
    for s in (-1, 1):
        m.extras.append(box(top + (0.085 * s, 0.075, 0), (0.035, 0.16, 0.06), WOOD, 0.008))
        m.extras.append(box(top + (0.085 * s, 0.02, 0.0), (0.04, 0.035, 0.24), WOOD_D, 0.008))
        m.extras.append(lathe([(0.034, 0), (0.034, 0.02), (0, 0.025)], 9, IRON, top + (0.1 * s, 0.13, 0), (s, 0, 0), gloss=0.6))
    arm = [box((0, 0.0, 0.14), (0.045, 0.04, 0.42), WOOD_L, 0.008), pipe([(-0.09, 0, 0), (0.09, 0, 0)], 0.022, WOOD_D, 3, 8),
           lathe([(0.03, -0.03), (0.09, 0.0), (0.105, 0.05), (0.085, 0.05), (0.06, 0.02), (0, 0.012)], 11, [WOOD_D, WOOD, WOOD_L, WOOD_D, WOOD_D], (0, 0.02, 0.36)),
           rock((0, 0.09, 0.36), 0.085, STONE, rng), box((0, -0.035, -0.09), (0.09, 0.08, 0.08), IRON, 0.012, gloss=0.5)]
    arm += [hoop(0.032, 0.012, LEATHER_L, (0, 0, z_), (0, 0, 1), 9, 5) for z_ in (0.05, 0.2)]
    m.extras[start:] = [(e, "tower") for e in m.extras[start:]]
    m.extras.append((place(join(arm), top + (0, 0.13, 0)), "sling"))
    m.sling = ("sling", top + (0, 0.23, 0.36))
    start = len(m.extras)
    # Testera de hierro con pincho.
    m.extras.append(lathe([(0.13, -0.01), (0.12, 0.05), (0.06, 0.085), (0, 0.095)], 11, IRON_L, (0, 0.485, -0.605), (0, 1, -0.1), gloss=0.6))
    m.extras.append(hoop(0.128, 0.013, GOLD, (0, 0.485, -0.605), (0, 1, -0.1), 16, 6, 0.8))
    m.extras.append(horn([(0, 0.56, -0.62), (0, 0.63, -0.68), (0, 0.72, -0.71)], [0.035, 0.025, 0.003], 0, 7, 8, IRON, light(IRON_L, 0.3), 0))
    m.extras[start:] = [(e, "head") for e in m.extras[start:]]
    m.extras.append((glowing(join(glow)), "tower"))
    m.eyes = [((-0.09, 0.65, -0.66), 1.0), ((0.09, 0.65, -0.66), 0.95)]
    m.eye_on = "stalk"
    st = tube([(0, -0.04, 0), (0, 0.07, 0), (0, 0.15, 0), (0, 0.2, 0)], [0.042, 0.028, 0.025, 0.036], 8, 9)
    st.paint(mix(d["body_color"], light(d["body_color"], 0.35), st.along), 0.6)
    m.extras += [(st.moved((x, 0.45, -0.66)), f"stalk{i}") for i, x in enumerate((-0.09, 0.09))]
    m.mouth = {"y": 0.345, "w": 0.105, "h": 0.04, "curl": -0.2}
    for x in (-0.055, 0.055):
        p, _ = on_skin(tree, x, 0.33)
        m.teeth.append((tusk(p + (0, -0.005, -0.008), 0.017, 0.055), "jaw"))
    m.cheeks = (0.12, 0.375, 0.03)
    m.lid = mix(d["body_color"], d["accent_color"], 0.45)
    m.ao = 0.5
    m.hit = ((0, 0.5, 0.0), 0.5)
    skel_eyes(m)
    m.stride = 0.5

    def look(p, t):
        for i in range(2):
            p.turn(f"stalk{i}", 9 * wave(t, 0.3 * i), 0, (10 if i == 0 else -10) + 9 * wave(t, 0.2 + 0.35 * i))

    def walk(p, t):
        """La onda recorre el pie de atrás adelante y la torre se cimbrea detrás."""
        for i, b in enumerate(("tail1", "tail0", "pelvis", "chest")):
            k = wave(t, 0.17 * i)
            p.move(b, 0, 0.022 * max(k, 0.0), 0.03 * wave(t, 0.17 * i + 0.2))
        p.turn("neck", -7 * wave(t, 0.6), 5 * wave(t, 0.3)).turn("head", 8 * wave(t, 0.7), -5 * wave(t, 0.3)).turn("tail0", 0, 5 * wave(t)).turn("tail1", 0, 9 * wave(t, 0.15))
        p.turn("shell", 3.5 * wave(t, 0.45), 0, 3 * wave(t, 0.1)).turn("tower", 3 * wave(t, 0.65), 0, 4 * wave(t, 0.3)).turn("sling", 3 * wave(t, 0.8))
        look(p, t)

    def idle(p, t):
        a = wave(t)
        p.turn("neck", 4 * a, 9 * wave(t, 0.3)).turn("head", -3 * wave(t, 0.1), 6 * wave(t, 0.4)).turn("shell", 1.2 * a).turn("tower", 1.4 * wave(t, 0.2), 0, wave(t, 0.4)).turn("tail1", 0, 8 * a)
        look(p, t)

    def attack(p, t):
        """Se encoge, tensa la catapulta y suelta; el retroceso le sacude la torre."""
        pull = keys(t, (0, 0), (0.5, 1), (0.58, 1), (0.62, 0), (1, 0))
        fire = snap(t, (0, 0), (0.57, 0), (0.63, 1), (1, 0))
        after = max(0.0, t - 0.6) / 0.4
        kick = math.sin(after * 14) * (1 - after) * (t > 0.6)
        p.turn("sling", 16 * pull - 112 * fire).turn("tower", 5 * pull - 9 * kick).turn("shell", 3 * pull - 4 * kick)
        p.move("neck", 0, -0.04 * pull, 0.09 * pull).turn("neck", -10 * pull + 9 * fire).turn("head", 12 * pull)
        for i in range(2):
            p.turn(f"stalk{i}", 55 * pull - 12 * fire, 0, (12 if i == 0 else -12) * (1 - pull))

    def claw(p, t):
        """Cabezazo con la testera."""
        up = keys(t, (0, 0), (0.42, 1), (0.52, 1), (0.6, 0), (1, 0))
        hit = snap(t, (0, 0), (0.5, 0), (0.59, 1), (0.78, 0.8), (1, 0))
        p.turn("chest", 16 * up - 4 * hit).turn("neck", 30 * up - 34 * hit).turn("head", -20 * up - 12 * hit).move("neck", 0, 0, 0.05 * up - 0.12 * hit)
        p.turn("shell", -4 * up + 5 * hit).turn("tower", 5 * hit)
        for i in range(2):
            p.turn(f"stalk{i}", 50 * hit)

    def roar(p, t):
        k = keys(t, (0, 0), (0.2, 1), (0.8, 1), (1, 0))
        sh = wave(9 * t) * k
        p.turn("chest", 12 * k).turn("neck", 24 * k, 0, 2 * sh).turn("head", 4 * k, 0, 4 * sh).turn("tower", 0, 0, 2 * sh)
        for i in range(2):
            p.turn(f"stalk{i}", -16 * k, 0, (24 if i == 0 else -24) * k + 5 * sh)

    def flail(p, t):
        p.turn("neck", 14 * wave(2 * t), 14 * wave(3 * t)).turn("tail0", 14 * wave(2 * t, 0.2)).turn("tail1", 18 * wave(2 * t, 0.4))
        p.turn("tower", 6 * wave(3 * t), 0, 6 * wave(2 * t)).turn("sling", -40 + 40 * wave(2 * t))

    def stun(p, t):
        p.turn("neck", -10 + 8 * wave(t), 0, 10 * wave(t, 0.25)).turn("head", 8 * wave(t, 0.2), 0, 12 * wave(t, 0.4)).turn("tower", 2 * wave(t), 0, 3 * wave(t, 0.3))
        look(p, 2 * t)

    m.clips = {"walk": (1.4, True, walk), "idle": (2.4, True, idle), "attack": (1.5, False, attack), "claw": (1.1, False, claw),
               "roar": (1.1, False, roar), "stun": (1.4, True, stun), "flail": (0.7, True, flail)}
    return m


def dragon(d, eye):
    """Dragón Carbonilla: el último. Cuello en ese, cuernos, púas, alas enormes y coraza de guerra."""
    m = Beast()
    sk = m.skel
    rng = np.random.default_rng(77)
    neck = [(0, 0.55, 0.0), (0, 0.72, -0.14), (0, 0.88, -0.17), (0, 1.0, -0.23)]
    tail = [(0, 0.42, 0.2), (0.0, 0.28, 0.46), (0.0, 0.17, 0.74), (0.0, 0.13, 1.02), (0.0, 0.16, 1.28), (0.0, 0.25, 1.5)]
    sk.bone("pelvis", None, (0, 0.4, 0.1), (0, 0.46, 0.08), 0.28)
    sk.bone("chest", "pelvis", (0, 0.52, 0.02), (0, 0.6, -0.05), 0.25)
    sk.bone("neck0", "chest", neck[1], (0, 0.8, -0.155), 0.13).bone("neck1", "neck0", neck[2], (0, 0.94, -0.2), 0.12)
    sk.bone("head", "neck1", (0, 1.0, -0.23), (0, 1.02, -0.5), 0.15)
    sk.bone("jaw", "head", (0, 0.965, -0.27), (0, 0.93, -0.6))
    for i in range(5):
        sk.bone(f"tail{i}", "pelvis" if i == 0 else f"tail{i - 1}", tail[i], tail[i + 1], (0.17, 0.12, 0.085, 0.06, 0.045)[i])
    sk.limb(("arm", "fore", "hand"), "chest", [(0.2, 0.58, -0.12), (0.31, 0.46, -0.13), (0.3, 0.42, -0.29), (0.3, 0.4, -0.38)], (0.08, 0.06, 0.06))
    sk.limb(("thigh", "shin", "foot"), "pelvis", [(0.2, 0.38, 0.1), (0.25, 0.22, -0.02), (0.25, 0.07, 0.1), (0.25, 0.03, -0.06)], (0.15, 0.09, 0.08))
    parts = [
        ball((0, 0.47, 0.08), (0.26, 0.26, 0.29), 18, 26),
        ball((0, 0.59, -0.04), (0.235, 0.21, 0.22), 14, 22),
        tube(neck, [0.2, 0.14, 0.115, 0.115], 20, 16),
        tube(tail, [0.2, 0.135, 0.095, 0.064, 0.042, 0.018], 40, 14),
        # Cabeza: cráneo, hocico ancho, narices y cejas.
        ball((0, 1.03, -0.29), (0.15, 0.115, 0.155), 14, 20),
        ball((0, 1.005, -0.45), (0.112, 0.06, 0.16), 13, 20),
        ball((0, 1.0, -0.57), (0.092, 0.05, 0.06), 10, 16),
    ]
    for s in (-1, 1):
        f = np.array([s, 1, 1])
        parts += [ball((0.05 * s, 1.043, -0.595), (0.034, 0.03, 0.04), 8, 11),
                  tube([(0.04 * s, 1.09, -0.42), (0.1 * s, 1.125, -0.35), (0.155 * s, 1.1, -0.24)], [0.024, 0.038, 0.022], 10, 10),
                  tube([np.array(q) * f for q in ((0.16, 0.4, 0.12), (0.23, 0.32, 0.04), (0.25, 0.22, -0.02))], [0.17, 0.15, 0.095], 9, 15),
                  tube([np.array(q) * f for q in ((0.25, 0.23, -0.02), (0.26, 0.14, 0.06), (0.25, 0.07, 0.1))], [0.09, 0.066, 0.058], 8, 12),
                  tube([np.array(q) * f for q in ((0.17, 0.58, -0.1), (0.26, 0.52, -0.12), (0.31, 0.46, -0.13), (0.31, 0.43, -0.22), (0.3, 0.42, -0.29))], [0.1, 0.08, 0.058, 0.052, 0.042], 14, 12),
                  ball(np.array((0.3, 0.41, -0.32)) * f, (0.05, 0.038, 0.05), 8, 11)]
        parts += [sided(q, s) for q in toes((0.25, 0.05, 0.07), 0.115, 0.24)]
        parts += [sided(q, s) for q in fingers((0.3, 0.405, -0.345), (0, -0.25, -1), (1, 0, 0), 0.021, 0.085, 3, (-0.8, -0.2, -0.4))]
    g = sculpt(parts, 0.012, 11500, 4, cut_floor=0.003)
    y, z = g.v[:, 1], g.v[:, 2]
    c = skin_grade(g, d, 0.05, 1.12)
    c = mix(c, d["accent_color"], sstep(0.5, 1.4, z) * 0.75)
    # Patas y manos oscuras, bandas en el lomo, cuencas hundidas y hocico más claro.
    c = mix(c, dark(d["accent_color"], 0.1), np.maximum((1 - sstep(0.03, 0.14, y)) * (z < 0.4), sstep(0.24, 0.36, -z) * (y < 0.5)) * 0.75)
    band = (0.5 + 0.5 * np.cos(z * 24 + y * 9)) ** 3 * sstep(-0.05, 0.1, z) * sstep(0.12, 0.3, y)
    c = mix(c, dark(d["body_color"], 0.5), band * 0.5)
    socket = 1 - sstep(0.6, 1.2, np.hypot((np.abs(g.v[:, 0]) - 0.09) / 0.08, (y - 1.06) / 0.06))
    c = mix(c, dark(d["body_color"], 0.62), socket * sstep(0.28, 0.33, -z) * 0.85)
    c = mix(c, light(d["body_color"], 0.28), sstep(0.45, 0.6, -z) * sstep(0.95, 1.0, y) * 0.4)
    g = m.skin = pat(carve(g.paint(c, 0.4), 700, 0.4), "escamas")
    tree = bvh(g)
    # Mandíbula de abajo, garganta encendida y lengua.
    jaw = sculpt([ball((0, 0.935, -0.38), (0.11, 0.042, 0.17), 11, 18), ball((0, 0.93, -0.53), (0.078, 0.034, 0.07), 9, 14), ball((0, 0.945, -0.28), (0.12, 0.05, 0.07), 9, 14)], 0.0095, 1000, 3)
    m.extras.append((pat(carve(jaw.paint(mix(d["belly_color"], d["body_color"], sstep(0.91, 0.945, jaw.v[:, 1])), 0.4), 80), "escamas"), "jaw"))
    m.inside = [(ball((0, 0.962, -0.4), (0.085, 0.016, 0.16), 7, 16).paint(C.MOUTH_IN, 0.6), "jaw"), (ball((0, 0.965, -0.4), (0.09, 0.016, 0.16), 7, 16).paint(C.MOUTH, 0.4), "head"),
                (glowing(ball((0, 0.965, -0.27), (0.065, 0.022, 0.035), 7, 12).paint(EMBER)), "head")]
    tg = tube([(0, 0.968, -0.28), (0, 0.98, -0.42), (0, 0.972, -0.53)], [0.035, 0.036, 0.016], 9, 9, 0.35)
    m.inside.append((tg.paint(C.TONGUE, 0.9), "jaw"))
    # Placas del vientre, de la garganta a la barriga.
    for k in range(17):
        yy = 0.9 - 0.039 * k
        h, _, _, _ = tree.ray_cast(Vector((0, yy, -3 if yy < 0.8 else -0.3)), Vector((0, 0, 1)))
        if h is None:
            continue
        w = 0.07 + 0.105 * math.sin(math.pi * min(1, (k + 1) / 17)) ** 0.8
        b = ball((0, 0, 0), (w, 0.03, 0.032), 7, 18)
        b.v[:, 2] += (b.v[:, 0] ** 2) * 1.9
        col = mix(light(d["belly_color"], 0.2), dark(d["belly_color"], 0.18), k / 16)
        m.extras.append(facet(b.moved(np.array(h) + (0, 0, 0.004)).paint(mix(col, dark(col, 0.25), sstep(0.0, 0.025, -b.v[:, 1])), 0.15)))
    # Púas del lomo: de la nuca a la punta de la cola.
    spine = [(0, 1.12, -0.2), (0, 1.02, -0.1), (0, 0.88, -0.05), (0, 0.79, 0.04), (0, 0.74, 0.18), (0, 0.62, 0.32), (0, 0.42, 0.48), (0, 0.27, 0.74), (0, 0.2, 1.02), (0, 0.205, 1.28)]
    sp = spline(np.array(spine), 26)
    for k, p in enumerate(sp):
        tan = sp[min(k + 1, 25)] - sp[max(k - 1, 0)]
        tan /= np.linalg.norm(tan)
        o = np.cross(np.cross(tan, Y3), tan)
        o /= np.linalg.norm(o)
        if o[1] < 0:
            o = -o
        size = (0.1 + 0.075 * math.sin(math.pi * min(1, k / 15))) * (1 if k < 16 else 1 - 0.07 * (k - 15))
        side = np.cross(tan, o)
        r_ = np.column_stack([tan, o, side])
        pl = extrude([(-0.42, -0.25), (0.42, -0.25), (0.5, 0.25), (0.62, 1.0), (0.05, 0.45)], 0.2, d["accent_color"], puff=0.05)
        pl.v = pl.v * size
        pl = place(pl, p - o * 0.02, r_)
        kk = np.clip((pl.v - p) @ o / size, 0, 1)
        m.extras.append(pl.paint(mix(d["accent_color"], mix(d["body_color"], d["cheek_color"], 0.7), sstep(0.35, 1.0, kk)), 0.2))
    # Cuernos grandes, los pequeños de las mejillas y las orejas membranosas.
    for s in (-1, 1):
        m.extras.append(horn([(0.085 * s, 1.11, -0.22), (0.15 * s, 1.21, -0.1), (0.21 * s, 1.27, 0.06), (0.19 * s, 1.41, 0.15)], [0.047, 0.042, 0.03, 0.004], 8, 26, 10, IRON_D, HORN, 0.12))
        m.extras.append(horn([(0.125 * s, 0.97, -0.22), (0.2 * s, 0.97, -0.13), (0.25 * s, 1.0, -0.04)], [0.03, 0.024, 0.003], 4, 12, 8, IRON_D, HORN, 0.1))
        m.extras.append(horn([(0.105 * s, 0.9, -0.3), (0.15 * s, 0.86, -0.24), (0.18 * s, 0.85, -0.17)], [0.022, 0.018, 0.003], 0, 8, 7, IRON_D, HORN, 0))
        m.extras += ear((0.14 * s, 1.03, -0.2), (0.31 * s, 1.1, -0.06), 0.055, d["body_color"], light(d["cheek_color"], 0.05), 0.4, 0.3)
        m.extras.append(ball((0.052 * s, 1.05, -0.628), (0.017, 0.012, 0.008), 5, 7).paint(dark(d["accent_color"], 0.5)))
    # Escamas en relieve por el lomo y los muslos.
    for k in range(70):
        a = rng.uniform(0.9, math.tau - 0.9)
        yy = rng.uniform(0.34, 0.68)
        o = np.array([math.sin(a), rng.uniform(0.0, 0.7), -math.cos(a)])
        h, nn, _, _ = tree.ray_cast(Vector(np.array([0, yy, 0.05]) + o * 2), Vector(-o))
        if h is None:
            continue
        nn = np.array(nn)
        r = rng.uniform(0.022, 0.04)
        m.extras.append(facet(ball(h, (r, r * 0.35, r * 1.2), 3, 6, axis=nn)).paint(mix(d["accent_color"], d["body_color"], rng.uniform(0.2, 0.7)), 0.25))
    # Punta de la cola: maza de cristal negro. Y cristales en el lomo.
    for o, h in (((0, 0.7, 1), 0.26), ((1, 0.5, 0.5), 0.2), ((-1, 0.5, 0.5), 0.2), ((0.3, 1, -0.2), 0.17), ((0, -0.4, 1), 0.15)):
        m.extras.append((crystal((0, 0.25, 1.5), o, h, h * 0.24, rng, True), "tail4"))
    for s in (-1, 1):
        m.extras += cluster(tree, (0, 0.55, 0.12), (0.8 * s, 0.75, 0.5), 0.15, rng, 5, True)
    # Brasas: la garganta por dentro y grietas del pecho.
    glow = []
    for s in (-1, 1):
        for y0, x0, ln in ((0.63, 0.17, 5), (0.5, 0.21, 5), (0.76, 0.1, 4)):
            pts = []
            for k in range(ln):
                h, _, _, _ = tree.ray_cast(Vector((s * (x0 + 0.017 * (k % 2)), y0 - 0.032 * k, -3 if y0 < 0.8 else -0.3)), Vector((0, 0, 1)))
                if h is not None:
                    pts.append(np.array(h) + (0, 0, -0.003))
            if len(pts) > 2:
                glow.append(tube(pts, [0.004] + [0.011] * (len(pts) - 2) + [0.003], len(pts) * 3, 5).paint(mix(EMBER, EMBER_L, 0.5)))
        glow.append(ball((0.052 * s, 1.051, -0.632), (0.009, 0.007, 0.006), 5, 7).paint(EMBER_L))
    m.extras += [(glowing(q), "soft") for q in glow]
    # Coraza de guerra: gola, hombreras, testera y silla con púas.
    a = [lathe([(0.2, -0.05), (0.205, 0.0), (0.165, 0.07), (0.15, 0.07)], 16, [IRON_L, IRON, IRON_D], (0, 0.68, -0.09), (0, 0.85, -0.45), gloss=0.6),
         hoop(0.205, 0.018, GOLD, (0, 0.665, -0.08), (0, 0.85, -0.45), 20, 6, 0.8)]
    for k in range(7):
        an = math.tau * k / 7
        x, up, z_ = basis(np.array([0, 0.85, -0.45]))
        o = x * math.cos(an) + z_ * math.sin(an)
        p = np.array([0, 0.665, -0.08]) + o * 0.2
        t = tube([p, p + o * 0.05, p + o * 0.11], [0.028, 0.02, 0.002], 4, 6)
        a.append(facet(t.paint(mix(IRON, light(IRON_L, 0.3), t.along), 0.8)))
    for s in (-1, 1):
        for i in range(3):
            o = np.array([s, 0.75 - 0.35 * i, 0.0])
            o /= np.linalg.norm(o)
            c0 = np.array([0.2 * s, 0.6 - 0.06 * i, -0.02]) + o * 0.045
            a.append(lathe([(0.115 - 0.01 * i, -0.02), (0.11 - 0.01 * i, 0.012), (0.06, 0.045), (0, 0.055)], 10, IRON_L if i % 2 else IRON, c0, o, gloss=0.6))
            a.append(hoop(0.113 - 0.01 * i, 0.009, GOLD, c0 - o * 0.008, o, 14, 5, 0.8))
        t = horn([(0.27 * s, 0.68, -0.02), (0.33 * s, 0.76, -0.02), (0.35 * s, 0.86, -0.05)], [0.034, 0.026, 0.003], 0, 7, 8, IRON, light(IRON_L, 0.3), 0)
        a.append(t)
    h, _, _, _ = tree.ray_cast(Vector((0, 3, -0.34)), Vector((0, -1, 0)))
    a.append(extrude([(-0.05, 0.1), (0.05, 0.1), (0.062, 0.02), (0.035, -0.09), (0, -0.13), (-0.035, -0.09), (-0.062, 0.02)], 0.022, IRON_L, np.array(h) + (0, 0.008, 0), rot(x=-72), gloss=0.6, puff=0.008))
    a.append(facet(ball(np.array(h) + (0, 0.025, 0.0), (0.024, 0.016, 0.032), 4, 7)).paint(RUBY, 0.95))
    m.armor = [(pat(q, "metal"), "head") for q in a[-2:]] + [(pat(q, "metal"), "chest") for q in a[:-2]]
    # Alas de tres tramos y garras.
    W = [(0.15, 0.68, 0.1), (0.62, 1.22, 0.16), (1.2, 1.18, 0.22), (1.78, 0.92, 0.34)]
    sk.limb(("wing", "wrist", "wtip"), "chest", W, (0.0, 0.0, 0.0))
    wing_skin(m, W, mix(d["cheek_color"], d["body_color"], 0.45), d["accent_color"], HORN, (0.16, 0.42, 0.24), 0.058, ((0.8, -0.02), (0.5, -0.14)))
    for s, n in ((-1, "L"), (1, "R")):
        m.extras.append((claws((0.25 * s, 0.05, 0.07), 0.115, 0.24, 3, 0.026, 0.085), "foot" + n))
        for q in (-1, 0, 1):
            p = np.array([(0.3 + 0.037 * q) * s, 0.385, -0.42])
            t = tube([p, p + (0, -0.015, -0.035), p + (0, -0.05, -0.055)], [0.019, 0.015, 0.003], 6, 7)
            m.extras.append((t.paint(mix(HORN_D, HORN, t.along), 0.7), "hand" + n))
    m.eyes = [((-0.088, 1.068, -0.355), 1.0), ((0.088, 1.068, -0.355), 1.0)]
    m.pupil = (0.38, 1.3)
    m.mouth = None
    sk.tip["jaw"] = np.array([0, 0.965, -0.63])
    m.jaw = lambda q: q.turn("jaw", -36).turn("head", 9)
    for k in range(9):
        a_ = math.radians(-82 + 20.5 * k)
        x, zz = 0.088 * math.sin(a_), -0.53 - 0.085 * math.cos(a_)
        big = 1.0 if k in (2, 6) else 0.55
        m.teeth.append((fang((x, 0.978, zz), 0.014 * (0.7 + 0.5 * big), 0.062 * big), "head"))
        if k % 2:
            m.teeth.append((tusk((x * 0.86, 0.95, zz + 0.012), 0.011, 0.042, (0, 0, -0.004)), "jaw"))
    m.cheeks = None
    m.lid = dark(d["body_color"], 0.28)
    m.ao = 0.55
    m.hit = ((0, 0.6, -0.03), 0.46)
    skel_eyes(m)
    m.stride = 0.4 / 0.62
    TAIL = [f"tail{i}" for i in range(5)]

    def fold(p, k, t=0.0, flap=0.0):
        """`k` = 1: alas plegadas contra el lomo; 0: abiertas del todo."""
        p.both("wing", 0, 58 * k, -16 * k + flap * (28 * wave(t) + 6)).both("wrist", 0, -30 * k, -96 * k + flap * 24 * wave(t, 0.14)).both("wtip", 0, 0, 8 * k + flap * 30 * wave(t, 0.25))

    def bend(p, x, y=0.0):
        p.turn("neck0", x * 0.6, y * 0.5).turn("neck1", x * 0.4, y * 0.5)

    def walk(p, t):
        """Zancada pesada sobre dos patas; el cuello y la cola compensan, cada tramo un poco después."""
        a = wave(t)
        p.move("pelvis", -0.03 * wave(t, 0.06), -0.025 + 0.024 * wave(2 * t, 0.18), 0).turn("pelvis", -4, 9 * a, -5 * wave(t, 0.06)).turn("chest", -3 + 3 * wave(2 * t, 0.1), -11 * a, 5 * wave(t, 0.1))
        bend(p, -6 + 7 * wave(2 * t, 0.25), 7 * wave(t, 0.1))
        p.turn("head", 10 - 7 * wave(2 * t, 0.35), 4 * wave(t, 0.2), 3 * a)
        step(p, "R", t, 0.4, 0.13, roll=30, plant=0.62)
        step(p, "L", t + 0.5, 0.4, 0.13, roll=30, plant=0.62)
        K.tail(p, TAIL, t, 7, 2)
        fold(p, 0.9 + 0.06 * wave(2 * t, 0.2))
        p.both("arm", -8 + 8 * wave(2 * t)).both("fore", 8 * wave(2 * t, 0.2))
        p.turn("armR", 9 * a).turn("armL", -9 * a)

    def idle(p, t):
        a = wave(t)
        p.move("pelvis", 0, 0.008 * a, 0).turn("chest", 2.5 * a)
        bend(p, 4 * wave(t, 0.15), 9 * wave(t, 0.3))
        p.turn("head", -4 * wave(t, 0.25), 6 * wave(t, 0.45))
        fold(p, 0.84 + 0.07 * a)
        p.both("arm", 5 * wave(t, 0.1)).both("fore", 7 * wave(t, 0.3))
        K.tail(p, TAIL, t, 8, 2)
        stand(p)

    def attack(p, t):
        """Coge aire erguido y con las alas abiertas; luego echa el cuello adelante y escupe fuego."""
        air = keys(t, (0, 0), (0.28, 1), (0.34, 1), (0.42, 0), (1, 0))
        out = keys(t, (0.33, 0), (0.41, 1), (0.9, 1), (1, 0))
        sh = wave(26 * t) * out
        p.move("pelvis", 0, -0.02 * out, 0.06 * air - 0.05 * out).turn("pelvis", 9 * air - 7 * out).turn("chest", 13 * air - 10 * out)
        bend(p, 34 * air - 44 * out, 8 * wave(1.5 * t) * out)
        p.turn("head", -30 * air + 40 * out + 1.2 * sh, 0, 1.0 * sh)
        fold(p, 0.86 * (1 - max(air, out * 0.85)), 4 * t, 0.35 * out)
        p.both("arm", -28 * air + 22 * out, 0, 26 * max(air, out)).both("fore", 26 * air)
        for i, n in enumerate(TAIL):
            p.turn(n, 9 * air - 3 * out, 6 * wave(2 * t, 0.12 * i))
        stand(p)

    def claw(p, t):
        """Dentellada: el cuello sale disparado como una culebra."""
        up = keys(t, (0, 0), (0.42, 1), (0.52, 1), (0.6, 0), (1, 0))
        hit = snap(t, (0, 0), (0.5, 0), (0.58, 1), (0.78, 0.85), (1, 0))
        p.move("pelvis", 0, -0.05 * hit, 0.05 * up - 0.08 * hit).turn("pelvis", 5 * up - 13 * hit).turn("chest", 8 * up - 24 * hit, -8 * up)
        bend(p, 40 * up - 62 * hit, 12 * up)
        p.turn("head", -34 * up + 58 * hit)
        fold(p, 0.86 - 0.5 * max(up, hit))
        p.both("arm", -20 * up + 34 * hit, 0, 22 * up)
        for i, n in enumerate(TAIL):
            p.turn(n, -4 * up + 7 * hit, 10 * wave(t, 0.12 * i))
        stand(p)

    def roar(p, t):
        k = keys(t, (0, 0), (0.2, 1), (0.8, 1), (1, 0))
        sh = wave(10 * t) * k
        p.turn("pelvis", 7 * k).turn("chest", 13 * k)
        bend(p, 24 * k, 1.5 * sh)
        p.turn("head", 4 * k, 0, 3 * sh)
        fold(p, 0.86 * (1 - k), 2 * t, 0.4 * k)
        p.both("arm", -20 * k, 0, 38 * k)
        for i, n in enumerate(TAIL):
            p.turn(n, 8 * k, 5 * wave(3 * t, 0.1 * i) * k)
        stand(p)

    def flail(p, t):
        fold(p, 0.2, 3 * t, 0.8)
        bend(p, 14 * wave(2 * t), 14 * wave(3 * t))
        K.flail_limbs(p, t, ("armR", "armL"), ("thighR", "thighL"), 36)
        K.tail(p, TAIL, 2 * t, 12, 6)

    def stun(p, t):
        K.dizzy(p, t, arms=("arm",), amp=0.8)
        bend(p, -14 + 8 * wave(t), 9 * wave(t, 0.25))
        fold(p, 0.55)
        K.tail(p, TAIL, t, 6)

    m.clips = {"walk": (1.25, True, walk), "idle": (2.4, True, idle), "attack": (3.6, False, attack), "claw": (1.1, False, claw),
               "roar": (1.1, False, roar), "stun": (1.4, True, stun), "flail": (0.7, True, flail)}
    return m


SPECIES = {f.__name__: f for f in (trol, gelaton, caracolosa, dragon)}
