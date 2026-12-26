"""Los siete papeles de la horda: modelo, huesos y animaciones de cada uno (ver `horde_rig.Beast`)."""

import math

import numpy as np
from mathutils import Vector

import critters as C
import horde_clips as K
from critters import cluster, fang, spot
from forge import box, extrude, hoop, lathe, pipe, place, rot, star
from horde_clips import keys, snap, stand, step, wave
from horde_parts import (
    ACID, ACID_L, EMBER, EMBER_L, GOLD, GOLD_L, HORN, HORN_D, IRON, IRON_D, IRON_L, LEATHER, LEATHER_L,
    WOOD, WOOD_D, WOOD_L, Y3, ear, horn, rivets, skin_grade, strap, tusk,
)
from horde_rig import Beast, glowing, pat
from kit import (
    Geo, _ring_faces, ball, bvh, chisel, dark, decimate, facet, join, light, mix, on_skin, rgb, sculpt, spline, sstep, tube,
)


def carve(g: Geo, planes, hard=0.42, wear=0.14, seed=1) -> Geo:
    """Talla menuda: planos pequeños y cantos apenas marcados, para que se lea el volumen y no la cara."""
    return chisel(g, planes, hard, wear, seed)


def skel_eyes(m: Beast):
    for i, (p, _) in enumerate(m.eyes):
        on = m.eye_on if m.eye_on in m.skel.at else f"stalk{i}"
        m.skel.bone(f"eye{i}", on, p).bone(f"pupil{i}", f"eye{i}", p).bone(f"lid{i}", f"eye{i}", p)


def fingers(at, d, spread, r, ln, n=3, thumb=None) -> list:
    """Dedos que salen de `at` hacia `d`, en abanico a lo largo de `spread`, algo cerrados hacia -Z."""
    at, d, spread = (np.asarray(q, float) for q in (at, d, spread))
    out = []
    for k in range(n):
        q = k - (n - 1) / 2
        b = at + spread * q * r * 1.75
        e = d + spread * q * 0.22
        out.append(tube([b, b + e * ln * 0.55 + (0, 0, -0.012), b + e * ln + (0, 0, -0.035)], [r, r * 0.95, r * 0.72], 6, 8))
    if thumb is not None:
        t = np.asarray(thumb, float)
        out.append(tube([at - d * r, at + t * ln * 0.45, at + t * ln * 0.8 + (0, 0, -0.012)], [r * 1.05, r, r * 0.75], 6, 8))
    return out


def toes(at, w, ln, n=3) -> list:
    """Pie apoyado en el suelo con los dedos hacia -Z."""
    at = np.asarray(at, float)
    out = [ball(at + (0, 0.0, -ln * 0.25), (w * 0.8, 0.042, ln * 0.5), 8, 12)]
    for k in range(n):
        q = k - (n - 1) / 2
        out.append(ball(at + (q * w * 0.72, -0.008, -ln * (0.72 - 0.06 * abs(q))), (w * 0.33, 0.034, w * 0.45), 7, 9))
    return out


def claws(at, w, ln, n=3, r=0.017, long=0.055, color=HORN) -> Geo:
    at, out = np.asarray(at, float), []
    for k in range(n):
        q = k - (n - 1) / 2
        p = at + (q * w * 0.72, 0.0, -ln * (0.72 - 0.06 * abs(q)) - w * 0.32)
        t = tube([p, p + (0, 0.004, -long * 0.5), p + (0, -0.022, -long)], [r, r * 0.8, r * 0.15], 5, 7)
        out.append(t.paint(mix(HORN_D, color, t.along), 0.6))
    return join(out)


def sided(g, s):
    return g if s > 0 else g.mirrored()


# --- Trasgo ----------------------------------------------------------------------------------


def grumo(d, eye):
    """Trasgo: cabezón de orejas en punta sobre un cuerpo flaco, manazas, colmillos y garrote."""
    m, sk = Beast(), None
    sk = m.skel
    sk.bone("pelvis", None, (0, 0.3, 0.01), (0, 0.36, 0.0), 0.15)
    sk.bone("chest", "pelvis", (0, 0.4, 0.0), (0, 0.5, -0.01), 0.15)
    sk.bone("head", "chest", (0, 0.55, -0.02), (0, 0.8, -0.03), 0.27)
    sk.bone("jaw", "head", (0, 0.6, -0.08), (0, 0.55, -0.24), 0.05)
    sk.limb(("arm", "fore", "hand"), "chest", [(0.15, 0.49, 0), (0.29, 0.38, 0.03), (0.38, 0.25, -0.03), (0.41, 0.15, -0.06)], (0.07, 0.06, 0.075))
    sk.limb(("thigh", "shin", "foot"), "pelvis", [(0.085, 0.28, 0), (0.11, 0.165, -0.03), (0.115, 0.05, 0.02), (0.12, 0.03, -0.12)], (0.08, 0.06, 0.06))
    sk.pair("ear", "head", (0.25, 0.75, 0.02), (0.6, 0.92, 0.1), 0.05)
    parts = [
        ball((0, 0.735, -0.015), (0.31, 0.235, 0.265), 16, 24),
        ball((0, 0.63, -0.1), (0.235, 0.12, 0.2), 12, 18),
        ball((0, 0.49, 0.01), (0.155, 0.12, 0.125), 10, 16),
        ball((0, 0.36, -0.015), (0.185, 0.145, 0.165), 12, 18),
        tube([(-0.21, 0.835, -0.185), (-0.08, 0.815, -0.262), (0, 0.8, -0.26), (0.08, 0.815, -0.262), (0.21, 0.835, -0.185)],
             [0.035, 0.05, 0.04, 0.05, 0.035], 14, 10),
    ]
    for s in (-1, 1):
        f = np.array([s, 1, 1])
        parts += [
            tube([p * f for p in map(np.array, ((0.12, 0.5, 0), (0.2, 0.46, 0.015), (0.29, 0.38, 0.03), (0.345, 0.31, 0.0), (0.38, 0.25, -0.03)))],
                 [0.068, 0.058, 0.047, 0.058, 0.042], 14, 11),
            ball(np.array((0.395, 0.21, -0.045)) * f, (0.052, 0.058, 0.05), 9, 12),
            tube([p * f for p in map(np.array, ((0.08, 0.29, 0), (0.11, 0.165, -0.03), (0.115, 0.1, 0.0), (0.115, 0.05, 0.015)))],
                 [0.088, 0.062, 0.05, 0.045], 11, 11),
        ]
        parts += [sided(q, s) for q in fingers((0.41, 0.17, -0.055), (0.18, -1, -0.12), (0, 0.1, 1), 0.021, 0.095, 3, (-0.55, -0.6, -0.5))]
        parts += [sided(q, s) for q in toes((0.115, 0.042, 0.0), 0.072, 0.15)]
    g = sculpt(parts, 0.0135, 3800, 3, cut_floor=0.004)
    c = skin_grade(g, d, 0.05, 0.98, (0.36, 0.15, 0.13))
    x, y, z = np.abs(g.v[:, 0]), g.v[:, 1], g.v[:, 2]
    # Morro claro, cuencas hundidas, manos y pies más oscuros y curtidos.
    c = mix(c, light(d["belly_color"], 0.1), (1 - sstep(0.6, 1.1, np.hypot(x / 0.2, (y - 0.58) / 0.09))) * sstep(0.12, 0.22, -z) * 0.55)
    c = mix(c, dark(d["body_color"], 0.42), (1 - sstep(0.6, 1.25, np.hypot((x - 0.115) / 0.12, (y - 0.74) / 0.11))) * sstep(0.12, 0.2, -z) * 0.7)
    c = mix(c, dark(d["body_color"], 0.34) * (1.0, 0.92, 0.8), np.maximum(sstep(0.33, 0.42, x) * (y < 0.4), (1 - sstep(0.04, 0.1, y))) * 0.75)
    g.paint(c, 0.12)
    g = m.skin = pat(carve(g, 300), "poros")
    tree = bvh(g)
    rng = np.random.default_rng(5)
    for s in (-1, 1):
        n = "R" if s > 0 else "L"
        e = ear((0.25 * s, 0.74, 0.02), (0.66 * s, 0.94, 0.12), 0.115, d["body_color"], light(d["cheek_color"], 0.1), 0.35)
        m.extras += [(q, "ear" + n) for q in e]
        # Una muesca y tres nervios en cada oreja.
        for k in range(3):
            a = np.array([(0.36 + 0.07 * k) * s, 0.79 + 0.04 * k, 0.005 + 0.02 * k])
            t = tube([a + (0, 0.035, 0), a + (0.05 * s, 0.0, -0.003), a + (0.1 * s, -0.02, 0.01)], [0.004, 0.006, 0.002], 6, 5)
            m.extras.append((t.paint(dark(d["cheek_color"], 0.3)), "ear" + n))
        m.extras.append((claws((0.115 * s, 0.04, 0.0), 0.072, 0.15, 3, 0.014, 0.045), "foot" + n))
        for k in range(3):
            p = np.array([(0.427 + 0.0) * s, 0.082, -0.09 + 0.037 * (k - 1)])
            t = tube([p, p + (0.004 * s, -0.02, -0.004), p + (0.0, -0.042, -0.014)], [0.013, 0.011, 0.002], 5, 6)
            m.extras.append((t.paint(mix(HORN_D, HORN, t.along), 0.6), "hand" + n))
    m.extras.append((hoop(0.05, 0.012, GOLD_L, (0.5, 0.73, 0.05), (0.3, 0, 1), 14, 6, 0.8), "earR"))
    m.extras.append((hoop(0.034, 0.009, GOLD, (-0.57, 0.8, 0.07), (0.3, 0, 1), 12, 6, 0.8), "earL"))
    p, _ = on_skin(tree, 0, 0.665)
    nose = sculpt([ball(p + (0, 0, -0.03), (0.055, 0.048, 0.08), 9, 12), tube([p + (0, 0.05, 0.02), p + (0, 0.02, -0.03), p + (0, -0.012, -0.095)], [0.03, 0.04, 0.036], 9, 10),
                   ball(p + (0.045, -0.016, -0.02), (0.03, 0.026, 0.034), 7, 9), ball(p + (-0.045, -0.016, -0.02), (0.03, 0.026, 0.034), 7, 9)], 0.009, 420, 3)
    m.extras.append((carve(nose.paint(mix(light(d["body_color"], 0.12), d["cheek_color"], sstep(0.02, 0.1, -(nose.v[:, 2] - p[2])) * 0.75), 0.35), 40), "head"))
    # Cresta de pelos tiesos.
    for k in range(13):
        t_ = k / 12
        a = np.array([0.018 * math.sin(k * 2.4), 0.955 - 0.2 * t_**1.7, -0.13 + 0.36 * t_])
        o = np.array([0.4 * math.sin(k * 2.1), 1.0 - 0.5 * t_, -0.2 + 0.9 * t_])
        ln = 0.2 - 0.07 * t_
        q = tube([a - o * 0.03, a + o * ln * 0.6, a + o * ln + (0, 0, 0.05)], [0.034, 0.03, 0.003], 6, 6, 0.5)
        m.extras.append((facet(q.paint(mix(d["accent_color"], light(d["accent_color"], 0.5), q.along), 0.0, q.along * 0.6)), "head"))
    for k in range(12):
        a = rng.uniform(1.2, math.tau - 1.2)
        m.extras.append(spot(tree, (0, 0.72, 0), (math.sin(a), rng.uniform(-0.2, 0.8), -math.cos(a)),
                             rng.uniform(0.012, 0.03), dark(d["body_color"], 0.3), 0.3, 0.1))
    # Chaleco, bandolera con botes, cinto y taparrabos de tiras.
    m.extras += [(q, "pelvis") for q in strap(0.285, 0.178, 0.165, 0.028, LEATHER_L)]
    band = [(math.sin(a) * 0.185, 0.4 + 0.115 * math.sin(a + 0.35), -math.cos(a) * 0.168 - 0.005) for a in np.linspace(0, math.tau, 19)]
    m.extras.append((pat(tube(band, [0.021] * 19, 40, 6, 0.45).paint(LEATHER), "veta"), "soft"))
    for a, col in ((-0.55, rgb("#c43c4e")), (0.15, rgb("#3f8fe8"))):
        q = np.array([math.sin(a) * 0.19, 0.4 + 0.115 * math.sin(a + 0.35), -math.cos(a) * 0.185])
        m.extras.append((join([lathe([(0.02, -0.035), (0.024, 0.0), (0.014, 0.025), (0.012, 0.035)], 9, col, q, gloss=0.8), lathe([(0.013, 0.032), (0.013, 0.05), (0, 0.052)], 8, WOOD_L, q)]), "chest"))
    for k in range(13):
        a = math.tau * k / 13
        o = np.array([math.sin(a), 0, -math.cos(a)])
        w, ln = 0.05, 0.115 + 0.035 * (k % 2)
        s = extrude([(-w, 0), (w, 0), (w * 0.8, -ln), (0, -ln * 1.25), (-w * 0.8, -ln)], 0.014, LEATHER if k % 2 else LEATHER_L,
                    o * (0.176, 0, 0.162) + (0, 0.275, 0), rot(y=-math.degrees(a)) @ rot(x=-9))
        s.sway = np.clip((0.27 - s.v[:, 1]) / ln, 0, 1) * 0.35
        m.extras.append((pat(s, "veta"), "pelvis"))
    # Hombrera de hierro con pinchos, muñequeras y tobillera.
    pad = [lathe([(0.105, -0.04), (0.108, 0.0), (0.08, 0.05), (0.0, 0.072)], 12, IRON_L, (0.185, 0.5, 0.0), (0.75, 0.75, 0), gloss=0.6), hoop(0.106, 0.012, GOLD, (0.176, 0.492, 0), (0.75, 0.75, 0), 16, 6, 0.8)]
    for a in (-0.6, 0.0, 0.6):
        q = np.array([0.23, 0.55, a * 0.09])
        t = tube([q, q + (0.025, 0.03, a * 0.03), q + (0.05, 0.065, a * 0.06)], [0.022, 0.015, 0.002], 5, 7)
        pad.append(facet(t.paint(mix(IRON, light(IRON_L, 0.3), t.along), 0.8)))
    m.extras.append((pat(join(pad), "metal"), "armR"))
    for s, n in ((1, "R"), (-1, "L")):
        ax = np.array([0.52 * s, -0.8, -0.3])
        m.extras.append((pat(hoop(0.05, 0.012, LEATHER_L, (0.362 * s, 0.283, -0.012), ax, 14, 6, 0.0, 0.05), "veta"), "fore" + n))
    # El garrote, en la derecha.
    club = pat(lathe([(0.022, -0.11), (0.027, 0.0), (0.03, 0.08), (0.05, 0.2), (0.09, 0.34), (0.1, 0.44), (0.072, 0.52), (0, 0.545)], 12, [WOOD_D, WOOD, WOOD, WOOD_L, WOOD, WOOD_L, WOOD_D]), "veta")
    bits = [club, hoop(0.084, 0.015, IRON, (0, 0.3, 0), None, 14, 6, 0.7), hoop(0.052, 0.012, LEATHER, (0, 0.19, 0), None, 12, 5)]
    bits += [hoop(0.03, 0.009, LEATHER_L, (0, y_, 0), None, 10, 5) for y_ in (-0.07, -0.035, 0.0, 0.035)]
    for k in range(9):
        a = k * 2.4
        o = np.array([math.cos(a), 0.15, math.sin(a)])
        p = np.array([0, 0.35 + 0.017 * k, 0]) + o * 0.085
        t = tube([p, p + o * 0.035, p + o * 0.08], [0.019, 0.013, 0.002], 5, 7)
        bits.append(t.paint(mix(IRON, light(IRON_L, 0.2), t.along), 0.8))
    m.extras.append((place(join(bits), (0.41, 0.145, -0.085), rot(x=-68, z=-8)), "handR"))
    m.eyes = [((-0.112, 0.745, -0.225), 1.0), ((0.115, 0.74, -0.228), 0.9)]
    m.mouth = {"y": 0.59, "w": 0.165, "h": 0.05, "curl": 0.42}
    for x, w, ln in ((-0.1, 0.021, 0.085), (0.085, 0.019, 0.062), (-0.045, 0.012, 0.032), (0.03, 0.012, 0.03)):
        q, _ = on_skin(tree, x, 0.555)
        m.teeth.append((tusk(q + (0, 0.0, -0.01), w, ln), "jaw"))
    m.cheeks = (0.21, 0.63, 0.05)
    m.lid = dark(d["body_color"], 0.18)
    m.hit = ((0, 0.5, 0), 0.45)
    skel_eyes(m)

    m.stride = 0.4 / 0.6

    def walk(p, t):
        a, b = wave(t), wave(2 * t)
        p.move("pelvis", -0.018 * wave(t, 0.05), -0.028 + 0.02 * wave(2 * t, 0.2), 0)
        p.turn("pelvis", -7, 9 * a, -4 * wave(t, 0.05))
        p.turn("chest", -7 + 3 * b, -16 * a, 5 * wave(t, 0.08))
        p.turn("head", 12 - 3 * wave(2 * t, 0.15), 8 * a, -4 * wave(t, 0.12))
        step(p, "R", t, 0.4, 0.1)
        step(p, "L", t + 0.5, 0.4, 0.1)
        # La del garrote, al hombro; la otra bracea.
        p.turn("armR", 30 + 9 * a, 0, 8).turn("foreR", 88 + 6 * b).turn("handR", 24)
        p.turn("armL", 42 * a, 0, -4).turn("foreL", 34 + 20 * a)
        p.both("ear", 0, 7 * wave(2 * t, 0.2), 9 * wave(2 * t, 0.3))

    def idle(p, t):
        a = wave(t)
        p.move("pelvis", 0.01 * a, -0.02 + 0.008 * wave(2 * t), 0)
        p.turn("pelvis", -4, 0, 1.5 * a).turn("chest", -6 + 3 * wave(2 * t, 0.1), 5 * a).turn("head", 8, -7 * a, 4 * wave(t, 0.2))
        p.turn("armR", 22 + 5 * wave(2 * t), 0, 6).turn("foreR", 70 + 12 * wave(2 * t, 0.1)).turn("handR", 20 + 8 * wave(2 * t, 0.2))
        p.turn("armL", 5 + 4 * a, 0, 2).turn("foreL", 30 + 6 * a)
        p.both("ear", 0, 5 * a, 6 * wave(2 * t, 0.2))
        stand(p, spread=0.015)

    def attack(p, t):
        up = keys(t, (0, 0), (0.4, 1), (0.5, 1.05), (0.57, 0), (1, 0))
        hit = snap(t, (0, 0), (0.48, 0), (0.56, 1), (0.7, 0.85), (1, 0))
        p.move("pelvis", 0, -0.02 + 0.03 * up - 0.07 * hit, 0.04 * up - 0.1 * hit)
        p.turn("pelvis", 6 * up - 16 * hit, -14 * up + 16 * hit).turn("chest", 14 * up - 30 * hit, -20 * up + 24 * hit)
        p.turn("head", -10 * up + 26 * hit, 24 * up - 24 * hit)
        p.turn("armR", 18 + 150 * up + 70 * hit, 0, 12 * up - 10 * hit).turn("foreR", 60 + 30 * up - 38 * hit).turn("handR", 20 - 25 * up - 30 * hit)
        p.turn("armL", 55 * up - 45 * hit, 0, -10 * up).turn("foreL", 40)
        p.both("ear", 0, -20 * up + 26 * hit, 14 * up - 12 * hit)
        stand(p, spread=0.02)

    def claw(p, t):
        """De lado, con el garrote a ras: al mago."""
        up = keys(t, (0, 0), (0.42, 1), (0.52, 1), (0.6, 0), (1, 0))
        hit = snap(t, (0, 0), (0.5, 0), (0.6, 1), (0.72, 0.9), (1, 0))
        p.move("pelvis", 0, 0.02 * up - 0.03 * hit, 0.05 * up - 0.12 * hit)
        p.turn("pelvis", -6, -34 * up + 34 * hit).turn("chest", -4 - 10 * hit, -40 * up + 46 * hit).turn("head", 6, 62 * up - 62 * hit)
        p.turn("armR", 40 + 20 * up + 30 * hit, 0, 62 * up + 12 * hit).turn("foreR", 40 - 16 * hit).turn("handR", -10 - 30 * hit)
        p.turn("armL", 30 * up - 40 * hit, 0, -20).turn("foreL", 50)
        p.both("ear", 0, -16 * up + 24 * hit, 10 * up)
        stand(p, spread=0.02)

    def flail(p, t):
        p.turn("head", 12 * wave(2 * t), 0, 10 * wave(3 * t))
        K.flail_limbs(p, t, ("armR", "armL", "foreR", "foreL"), ("thighR", "thighL"))

    m.clips = {"walk": (0.8, True, walk), "idle": (1.6, True, idle), "attack": (0.6, False, attack), "claw": (0.7, False, claw),
               "stun": (1.2, True, K.dizzy), "flail": (0.6, True, flail)}
    return m


# --- Carcoma ---------------------------------------------------------------------------------


def carcoma(d, eye):
    """Carcoma roepuertas: escarabajo de élitros brillantes que se abren, seis patas y tenazas que muerden."""
    m = Beast()
    sk = m.skel
    sk.bone("pelvis", None, (0, 0.38, 0.12), (0, 0.38, 0.42), 0.3)
    sk.bone("chest", "pelvis", (0, 0.37, -0.02), (0, 0.37, -0.14), 0.24)
    sk.bone("head", "chest", (0, 0.38, -0.22), (0, 0.38, -0.45), 0.22)
    sk.bone("jaw", "head", (0, 0.32, -0.45), (0, 0.29, -0.53), 0.05)
    sk.pair("mand", "head", (0.12, 0.3, -0.46))
    sk.pair("wing", "pelvis", (0.05, 0.62, -0.08))
    sk.pair("ant", "head", (0.09, 0.56, -0.42))
    legs = (("A", -0.14, -0.3, 0.17), ("B", 0.1, 0.1, 0.24), ("C", 0.34, 0.5, 0.2))
    for g, z0, z1, x0 in legs:
        sk.limb(("thigh" + g, "shin" + g, "foot" + g), "chest" if g == "A" else "pelvis",
                [(x0, 0.3, z0), (x0 + 0.17, 0.33, (z0 + z1) / 2), (x0 + 0.27, 0.05, z1), (x0 + 0.33, 0.01, z1 - 0.04)], (0.0, 0.0, 0.0))
    parts = [ball((0, 0.39, 0.2), (0.33, 0.25, 0.4), 16, 24), ball((0, 0.37, -0.12), (0.27, 0.23, 0.2), 12, 18), ball((0, 0.39, -0.36), (0.24, 0.215, 0.19), 14, 20),
             tube([(-0.16, 0.53, -0.47), (0, 0.51, -0.545), (0.16, 0.53, -0.47)], [0.035, 0.045, 0.035], 9, 9), ball((0, 0.29, -0.47), (0.13, 0.07, 0.09), 8, 12)]
    g = sculpt(parts, 0.018, 1900, 4)
    y, z = g.v[:, 1], g.v[:, 2]
    c = mix(d["belly_color"], dark(d["accent_color"], 0.1), sstep(0.2, 0.36, y))
    ring = 0.5 + 0.5 * np.cos(z * 42)
    c = mix(c, dark(d["accent_color"], 0.35), ring * sstep(0.0, 0.1, z) * 0.6)
    head = sstep(-0.2, -0.26, z)
    c = mix(c, mix(d["body_color"], light(d["body_color"], 0.3), sstep(0.35, 0.6, y)), head * sstep(0.15, 0.24, y))
    c = mix(c, dark(d["accent_color"], 0.1), (1 - sstep(0.7, 1.2, np.hypot((np.abs(g.v[:, 0]) - 0.12) / 0.12, (y - 0.47) / 0.1))) * head * 0.8)
    g = m.skin = pat(carve(g.paint(c, 0.35), 150), "poros")
    tree = bvh(g)
    for s, n in ((-1, "L"), (1, "R")):
        e = ball((0, 0, 0), (0.24, 0.31, 0.46), 16, 22)
        keep = [f for f in e.f if np.mean([e.v[i][1] for i in f]) > -0.03 and np.mean([e.v[i][0] for i in f]) * s > -0.05]
        used = sorted({i for f in keep for i in f})
        ix = {o: k for k, o in enumerate(used)}
        e = Geo(e.v[used], [tuple(ix[i] for i in f) for f in keep])
        yy, zz = e.v[:, 1], e.v[:, 2]
        rim = 1 - sstep(0.0, 0.07, yy)
        # Surcos a lo largo del élitro.
        groove = 0.5 + 0.5 * np.cos(np.arctan2(e.v[:, 0] * s + 0.05, yy + 0.05) * 13)
        e.v += np.array([0.115 * s, 0.42, 0.2]) + np.column_stack([sstep(0, 0.5, zz) * 0.05 * s, 0 * yy, 0 * yy])
        col = mix(dark(d["body_color"], 0.2), light(d["body_color"], 0.32), sstep(0.03, 0.3, yy))
        e.paint(mix(mix(col, dark(d["body_color"], 0.3), groove * 0.4), dark(d["accent_color"], 0.15), rim * 0.85), 1.0)
        shell = carve(e, 60, 0.35)
        st = bvh(shell)
        bits = [shell]
        for z_, xx, r in ((0.02, 0.24, 0.07), (0.27, 0.22, 0.085), (0.48, 0.2, 0.055), (0.14, 0.08, 0.04), (0.38, 0.09, 0.035)):
            bits += [spot(st, (xx * s, 0.4, z_), (0.55 * s, 1.0, 0.0), r * 1.22, light(d["belly_color"], 0.15), 0.12, 0.6),
                     spot(st, (xx * s, 0.41, z_), (0.55 * s, 1.0, 0.0), r, dark(d["accent_color"], 0.15), 0.24, 0.9)]
        m.extras.append((join(bits), "wing" + n))
        # El ala fina de debajo: se ve al abrirlos.
        film = extrude([(0, -0.05), (0.13, -0.02), (0.17, 0.3), (0.08, 0.56), (0.0, 0.5)], 0.008, light(d["cheek_color"], 0.45), (0.02 * s, 0.63, -0.02), rot(x=82, y=6 * s) @ np.diag([s, 1, 1]), gloss=0.9)
        m.extras.append((film, "pelvis"))
        # Tenazas con dientes.
        pts = [(0.13 * s, 0.28, -0.46), (0.29 * s, 0.25, -0.6), (0.29 * s, 0.24, -0.8), (0.07 * s, 0.25, -0.95)]
        mn = [horn(pts, [0.07, 0.072, 0.052, 0.005], 0, 18, 11, dark(d["accent_color"], 0.1), HORN, 0.0)]
        ctr = spline(np.array(pts), 12)
        for q in (5, 7, 9):
            o = np.array([-s, 0, 0.35])
            t = tube([ctr[q], ctr[q] + o * 0.045, ctr[q] + o * 0.085], [0.028, 0.019, 0.003], 5, 7)
            mn.append(t.paint(HORN, 0.8))
        m.extras.append((join(mn), "mand" + n))
        a = tube([(0.09 * s, 0.56, -0.42), (0.15 * s, 0.76, -0.5), (0.26 * s, 0.84, -0.62)], [0.02, 0.014, 0.01], 10, 7)
        fan = [a.paint(d["accent_color"], 0.3, a.along * 0.8)]
        for q in range(4):
            p = np.array([0.255 * s, 0.84, -0.615])
            o = np.array([(0.3 + 0.35 * q) * s, 0.55 - 0.3 * q, -0.6])
            t = tube([p, p + o * 0.05, p + o * 0.12], [0.011, 0.018, 0.006], 5, 6, 0.6)
            fan.append(t.paint(mix(d["accent_color"], light(d["body_color"], 0.35), t.along), 0.4, 0.8))
        m.extras.append((join(fan), "ant" + n))
        # Patas de tres tramos con espolones.
        for gname, z0, z1, x0 in legs:
            f = np.array([s, 1, 1])
            h, k, a_, e_ = (np.array(q) * f for q in ((x0, 0.3, z0), (x0 + 0.17, 0.33, (z0 + z1) / 2), (x0 + 0.27, 0.05, z1), (x0 + 0.33, 0.01, z1 - 0.04)))
            ac = d["accent_color"]
            th = tube([h, (h + k) / 2 + (0, 0.05, 0), k], [0.05, 0.055, 0.034], 8, 9).paint(light(ac, 0.08), 0.6)
            sh = tube([k, (k + a_) / 2 + (0.02 * s, 0.02, 0), a_], [0.036, 0.032, 0.018], 8, 8)
            sh.paint(mix(light(ac, 0.18), dark(ac, 0.2), sh.along), 0.6)
            sp = [sh]
            for q in (0.35, 0.6):
                p = k + (a_ - k) * q + (0.015 * s, 0.012, 0)
                t = tube([p, p + (0.03 * s, 0.0, 0), p + (0.055 * s, -0.02, 0)], [0.014, 0.01, 0.002], 4, 6)
                sp.append(t.paint(HORN, 0.6))
            ft = tube([a_, (a_ + e_) / 2, e_ + (0, -0.002, 0)], [0.02, 0.018, 0.006], 5, 7).paint(HORN_D, 0.5)
            m.extras += [(th, f"thigh{gname}{n}"), (join(sp), f"shin{gname}{n}"), (ft, f"foot{gname}{n}")]
    for k in range(11):
        a = math.radians(-95 + 19 * k)
        o = np.array([math.sin(a), math.cos(a), 0])
        p = np.array([0, 0.37, -0.15]) + o * (0.255, 0.235, 0)
        t = tube([p, p + o * 0.05 + (0, 0, -0.02), p + o * 0.1 + (0, 0, -0.07)], [0.044, 0.032, 0.004], 6, 7)
        m.extras.append((facet(t.paint(mix(d["accent_color"], light(d["belly_color"], 0.1), t.along), 0.5)), "chest"))
    m.eyes = [((-0.125, 0.47, -0.485), 1.0), ((0.125, 0.47, -0.485), 1.0)]
    m.mouth = {"y": 0.325, "w": 0.095, "h": 0.04, "curl": 0.35}
    p, _ = on_skin(tree, 0, 0.32)
    m.teeth += [(C.tooth(p + (0.026 * s, -0.012, -0.012), 0.021, 0.045, 0.014), "head") for s in (-1, 1)]
    m.cheeks = (0.17, 0.37, 0.04)
    m.lid = d["accent_color"]
    m.pupil = (0.85, 1.15)
    m.hit = ((0, 0.4, 0), 0.45)
    skel_eyes(m)
    m.stride = 0.3 / 0.55
    groups = [g[0] for g in legs]

    def feet(p, t=None, size=0.3, lift=0.1):
        for i, g in enumerate(groups):
            for j, s in enumerate("RL"):
                up = (0.55 * (1 if s == "R" else -1), 1, 0)
                if t is None:
                    p.reach([f"{b}{g}{s}" for b in K.LEG], p.s.at[f"foot{g}{s}"], None, up)
                else:
                    step(p, s, t + 0.5 * ((i + j) % 2), size, lift, g, up, 0.55, 14)

    def wings(p, k):
        p.both("wing", -10 * k, 24 * k, 34 * k)

    def feel(p, t):
        p.both("ant", 10 * wave(t, 0.1), 8 * wave(t, 0.3), 6 * wave(t))

    def walk(p, t):
        p.move("pelvis", 0.012 * wave(t), 0.015 * wave(2 * t), 0)
        p.turn("pelvis", 3 * wave(2 * t), 5 * wave(t), 4 * wave(t, 0.2)).turn("chest", 0, -5 * wave(t)).turn("head", 4 * wave(2 * t, 0.2), -6 * wave(t, 0.1))
        p.both("mand", 0, 9 + 9 * wave(2 * t), 0)
        wings(p, 0.1 + 0.08 * wave(2 * t))
        feel(p, 2 * t)
        feet(p, t)

    def idle(p, t):
        p.move("pelvis", 0, 0.012 * wave(t), 0).turn("head", 5 * wave(t, 0.1), 7 * wave(t))
        p.both("mand", 0, 6 + 8 * wave(3 * t), 0)
        wings(p, 0.06 + 0.05 * wave(t))
        feel(p, 2 * t)
        feet(p)

    def attack(p, t):
        back = keys(t, (0, 0), (0.42, 1), (0.5, 1), (0.58, 0), (1, 0))
        bite = snap(t, (0, 0), (0.48, 0), (0.56, 1), (0.74, 0.8), (1, 0))
        p.move("pelvis", 0, 0.03 * back - 0.03 * bite, 0.08 * back - 0.14 * bite).turn("pelvis", 12 * back - 7 * bite)
        p.turn("head", 16 * back - 12 * bite)
        p.both("mand", 0, 38 * back - 13 * bite, 0)
        wings(p, back)
        p.both("ant", 24 * back - 20 * bite)
        feet(p)

    def flail(p, t):
        wings(p, 0.8 + 0.3 * wave(3 * t))
        p.both("mand", 0, 20 + 20 * wave(3 * t), 0)
        K.flail_limbs(p, t, (), [f"thigh{g}{s}" for g in groups for s in "RL"], 24)

    def stun(p, t):
        p.turn("pelvis", 5 * wave(t), 0, 6 * wave(t, 0.25)).turn("head", 12 * wave(t, 0.2), 0, 16 * wave(t, 0.4))
        wings(p, 0.35)
        feet(p)

    m.clips = {"walk": (0.5, True, walk), "idle": (1.4, True, idle), "attack": (0.6, False, attack), "claw": (0.6, False, attack),
               "stun": (1.2, True, stun), "flail": (0.6, True, flail)}
    return m


# --- Sapo ------------------------------------------------------------------------------------


def sapo(d, eye):
    """Sapo escupidor: bocaza de verdad, papada que se hincha, ancas de salto y chimeneas de veneno."""
    m = Beast()
    sk = m.skel
    sk.bone("pelvis", None, (0, 0.3, 0.2), (0, 0.32, 0.36), 0.3)
    sk.bone("chest", "pelvis", (0, 0.33, 0.05), (0, 0.4, -0.05), 0.3)
    sk.bone("head", "chest", (0, 0.42, -0.02), (0, 0.55, -0.32), 0.24)
    sk.bone("jaw", "chest", (0, 0.34, 0.0), (0, 0.27, -0.36), 0.0)
    sk.bone("sac", "jaw", (0, 0.24, -0.16))
    sk.limb(("arm", "fore", "hand"), "chest", [(0.3, 0.3, -0.1), (0.46, 0.2, -0.12), (0.44, 0.05, -0.26), (0.45, 0.02, -0.36)], (0.1, 0.07, 0.07))
    sk.limb(("thigh", "shin", "foot"), "pelvis", [(0.28, 0.24, 0.32), (0.47, 0.25, 0.12), (0.46, 0.05, 0.34), (0.5, 0.02, 0.14)], (0.15, 0.08, 0.07))
    up = [ball((0, 0.32, 0.16), (0.37, 0.28, 0.38), 16, 24), ball((0, 0.49, -0.14), (0.38, 0.17, 0.29), 14, 24)]
    for s in (-1, 1):
        f = np.array([s, 1, 1])
        up += [ball((0.21 * s, 0.63, -0.17), (0.135, 0.14, 0.13), 10, 14), ball((0.045 * s, 0.56, -0.41), (0.03, 0.022, 0.03), 6, 8),
               tube([np.array(q) * f for q in ((0.26, 0.26, 0.34), (0.4, 0.29, 0.24), (0.47, 0.25, 0.12))], [0.17, 0.16, 0.1], 9, 13),
               tube([np.array(q) * f for q in ((0.47, 0.24, 0.12), (0.49, 0.13, 0.24), (0.46, 0.055, 0.34))], [0.085, 0.07, 0.05], 9, 11),
               tube([np.array(q) * f for q in ((0.28, 0.32, -0.08), (0.46, 0.21, -0.12), (0.455, 0.12, -0.19), (0.44, 0.045, -0.26))], [0.1, 0.075, 0.058, 0.05], 11, 11)]
        for q in (-1, 0, 1):
            up += [tube([np.array(w) * f for w in ((0.44, 0.03, -0.27), (0.44 + 0.05 * q, 0.03, -0.34), (0.44 + 0.085 * q, 0.022, -0.41 + 0.02 * abs(q)))], [0.034, 0.026, 0.032], 7, 8),
                   tube([np.array(w) * f for w in ((0.46, 0.035, 0.34), (0.49 + 0.045 * q, 0.03, 0.2), (0.5 + 0.09 * q, 0.022, 0.08 + 0.02 * abs(q)))], [0.042, 0.03, 0.034], 8, 8)]
    # Lo de arriba, sin el hueco de la boca.
    g = sculpt(up, 0.0165, 3500, 4, cut_floor=0.004)

    def tint(g):
        x, y, z = np.abs(g.v[:, 0]), g.v[:, 1], g.v[:, 2]
        c = skin_grade(g, d, 0.0, 0.75)
        c = mix(c, light(d["belly_color"], 0.05), (1 - sstep(0.16, 0.34, y)) * sstep(0.1, 0.3, -z) * (x < 0.33))
        stripe = np.exp(-(((x - 0.2) / 0.05) ** 2)) * sstep(0.35, 0.5, y) * sstep(-0.05, 0.1, z)
        band = (0.5 + 0.5 * np.cos(z * 34 + x * 9)) * sstep(0.34, 0.42, x) * (y < 0.36)
        blot = sstep(0.35, 0.8, np.sin(g.v[:, 0] * 17 + 1) * np.sin(z * 19) * np.sin(y * 15 + 2)) * sstep(0.25, 0.45, y)
        return mix(c, d["accent_color"], np.maximum(np.maximum(stripe * 0.75, band * 0.65), blot * 0.6))

    g = m.skin = pat(carve(g.paint(tint(g), 0.45), 210), "poros")
    tree = bvh(g)
    # Mandíbula: una pala ancha, con su papada aparte para hincharla.
    jaw = sculpt([ball((0, 0.3, -0.13), (0.365, 0.075, 0.3), 12, 24), ball((0, 0.26, -0.1), (0.3, 0.1, 0.24), 10, 20)], 0.0165, 800, 3)
    jc = mix(d["belly_color"], d["body_color"], sstep(0.27, 0.33, jaw.v[:, 1]))
    m.extras.append((pat(carve(jaw.paint(jc, 0.45), 60), "poros"), "jaw"))
    sac = ball((0, 0.2, -0.2), (0.24, 0.13, 0.19), 12, 20)
    m.extras.append((sac.paint(mix(light(d["belly_color"], 0.25), d["belly_color"], sstep(0.12, 0.28, sac.v[:, 1])), 0.7), "sac"))
    m.inside = [(ball((0, 0.35, -0.12), (0.33, 0.045, 0.27), 8, 22).paint(C.MOUTH_IN, 0.6), "jaw"), (ball((0, 0.405, -0.12), (0.33, 0.03, 0.265), 7, 22).paint(C.MOUTH, 0.4), "head")]
    tg = tube([(0, 0.385, 0.02), (0, 0.4, -0.14), (0, 0.39, -0.33)], [0.07, 0.085, 0.06], 9, 10, 0.35)
    m.inside.append((tg.paint(mix(C.TONGUE, dark(C.TONGUE, 0.2), tg.along), 0.9), "jaw"))
    rng = np.random.default_rng(9)
    for k in range(34):
        a = rng.uniform(0.9, math.tau - 0.9)
        r = rng.uniform(0.014, 0.045)
        m.extras.append(spot(tree, (0, 0.32, 0.1), (math.sin(a), rng.uniform(0.1, 0.9), -math.cos(a)), r, mix(d["accent_color"], d["body_color"], rng.uniform(0.1, 0.5)), 0.6, 0.5))
    for x, zz, h, r, tilt in ((0.0, 0.12, 0.24, 0.1, 0.0), (-0.21, 0.2, 0.17, 0.08, -0.5), (0.22, 0.26, 0.19, 0.075, 0.5), (0.03, 0.38, 0.14, 0.07, 0.1)):
        o = np.array([tilt, 1.0, 0.35 if zz > 0.2 else 0.05])
        o /= np.linalg.norm(o)
        hit, _, _, _ = tree.ray_cast(Vector((x, 1.5, zz)), Vector((0, -1, 0)))
        p = np.array(hit) - o * 0.05
        a = d["accent_color"]
        ch = [lathe([(r * 1.6, 0), (r * 1.15, h * 0.4), (r * 1.0, h * 0.75), (r * 1.25, h * 0.96), (r * 1.1, h * 1.04), (r * 0.8, h * 1.0), (r * 0.7, h * 0.75)], 14,
                    [d["body_color"], mix(a, d["body_color"], 0.5), light(a, 0.2), light(a, 0.3), a, dark(a, 0.4)], p, o)]
        ch += [glowing(ball(p + o * h * 0.93, (r * 0.78, r * 0.4, r * 0.78), 6, 12, axis=o).paint(mix(ACID, ACID_L, 0.35)))]
        ch += [glowing(ball(p + o * h * q + (r * w, 0, r * w * 0.6), r * u, 6, 8).paint(ACID_L)) for q, w, u in ((1.18, 0.4, 0.26), (1.4, -0.1, 0.17), (1.08, -0.5, 0.2))]
        t = tube([p + o * h + (-r, 0, -r * 0.4), p + o * h * 0.6 + (-r * 1.15, 0, -r * 0.5), p + o * h * 0.3 + (-r * 1.35, 0, -r * 0.5)], [r * 0.2, r * 0.17, r * 0.26], 7, 7)
        ch.append(glowing(t.paint(ACID)))
        m.extras.append(join(ch))
    m.extras += cluster(tree, (0, 0.3, 0.2), (0.95, 0.4, 0.5), 0.2, rng, 4)
    m.eyes = [((-0.215, 0.665, -0.235), 1.0), ((0.215, 0.665, -0.235), 1.0)]
    m.mouth = None
    m.jaw = lambda q: q.turn("jaw", -34).turn("head", 14)
    sk.tip["jaw"] = np.array([0, 0.36, -0.4])
    m.cheeks = (0.33, 0.47, 0.05)
    m.lid = mix(d["body_color"], d["accent_color"], 0.45)
    m.pupil = (1.35, 0.6)
    m.hit = ((0, 0.4, 0), 0.5)
    skel_eyes(m)
    ARM = ("arm", "fore", "hand")

    def hands(p, s=None, at=(0, 0, 0)):
        for q in "RL" if s is None else s:
            p.reach([b + q for b in ARM], p.s.at["hand" + q] + np.asarray(at, float) * (1 if q == "R" else -1, 1, 1), None, (0.8 if q == "R" else -0.8, 0.4, 0.4))

    def feet(p, at=(0, 0, 0), turn=0.0):
        for q in "RL":
            p.reach([b + q for b in K.LEG], p.s.at["foot" + q] + np.asarray(at, float) * (1 if q == "R" else -1, 1, 1), K.euler(turn), (0.5 if q == "R" else -0.5, 0.5, -1))

    def walk(p, t):
        """Un salto por vuelta: 0-0,22 se encoge; luego vuela con las ancas estiradas y cae de manos."""
        sq = keys(t, (0, 0.2), (0.12, 1), (0.22, 0), (0.86, 0), (1, 0.2))
        fly = keys(t, (0.16, 0), (0.34, 1), (0.6, 0.75), (0.86, 0), (1, 0))
        land = keys(t, (0.55, 0), (0.86, 1), (1, 0))
        p.move("pelvis", 0, -0.07 * sq, 0.04 * sq).turn("pelvis", 9 * sq + 26 * fly - 24 * land)
        p.turn("chest", -8 * sq + 4 * fly).turn("head", 6 * sq - 14 * fly + 14 * land)
        feet(p, (0.02 * fly, -0.1 * fly + 0.12 * land, 0.36 * fly * (1 - land) - 0.02), -50 * fly * (1 - land))
        hands(p, None, (-0.06 * fly, 0.16 * fly - 0.1 * land, 0.16 * fly - 0.26 * land))
        p.grow("sac", 1 + 0.12 * sq)

    def idle(p, t):
        a = wave(t)
        p.move("pelvis", 0, 0.012 * a, 0).turn("chest", 2 * a).turn("head", 3 * wave(t, 0.2), 5 * wave(t, 0.4))
        k = 0.5 + 0.5 * wave(2 * t)
        p.grow("sac", 1 + 0.28 * k, 1 + 0.5 * k, 1 + 0.3 * k)
        feet(p)
        hands(p)

    def attack(p, t):
        """Coge aire hasta que la papada parece un globo, y escupe."""
        air = keys(t, (0, 0), (0.45, 1), (0.52, 1), (0.6, 0), (1, 0))
        out = snap(t, (0, 0), (0.5, 0), (0.56, 1), (0.72, 0.7), (1, 0))
        p.move("pelvis", 0, 0.0, 0.07 * air - 0.1 * out).turn("pelvis", 15 * air - 9 * out).turn("chest", 8 * air - 6 * out).turn("head", 9 * air - 8 * out)
        p.grow("sac", 1 + 0.6 * air, 1 + 1.0 * air, 1 + 0.7 * air)
        feet(p)
        hands(p)

    def flail(p, t):
        K.flail_limbs(p, t, ("armR", "armL"), ("thighR", "thighL"), 45)
        p.grow("sac", 1.4 + 0.2 * wave(3 * t))

    def stun(p, t):
        p.turn("chest", 6 * wave(t), 0, 8 * wave(t, 0.25)).turn("head", 10 * wave(t, 0.2), 0, 12 * wave(t, 0.4))
        feet(p)
        hands(p)

    m.clips = {"walk": (0.9, True, walk), "idle": (1.6, True, idle), "attack": (0.7, False, attack), "claw": (0.7, False, attack),
               "stun": (1.2, True, stun), "flail": (0.6, True, flail)}
    return m


# --- Ariete ----------------------------------------------------------------------------------


def _spiral(s, at, r0, turns, out, n=34):
    """Cuerno de carnero que se enrosca al lado de la cabeza."""
    pts = []
    for k in range(n):
        t = k / (n - 1)
        a = math.radians(70) + turns * math.tau * t
        r = r0 * (1 - 0.66 * t)
        pts.append(np.asarray(at) * (s, 1, 1) + (s * out * t, math.sin(a) * r - r0 * 0.5, math.cos(a) * r))
    return pts


def ariete(d, eye):
    """Carnero ariete: bola de lana que trota, cuernos en espiral y testera de hierro que se le puede partir."""
    m = Beast()
    sk = m.skel
    rng = np.random.default_rng(14)
    face = d["belly_color"]
    sk.bone("pelvis", None, (0, 0.52, 0.32), (0, 0.52, 0.42), 0.3)
    sk.bone("chest", "pelvis", (0, 0.52, 0.1), (0, 0.54, -0.04), 0.3)
    sk.bone("neck", "chest", (0, 0.6, -0.1), (0, 0.64, -0.2), 0.15)
    sk.bone("head", "neck", (0, 0.66, -0.24), (0, 0.58, -0.5), 0.17)
    sk.bone("jaw", "head", (0, 0.54, -0.36), (0, 0.49, -0.52), 0.05)
    sk.bone("tail", "pelvis", (0, 0.6, 0.56))
    for g, z, par in (("F", -0.07, "chest"), ("B", 0.36, "pelvis")):
        k = 1 if g == "F" else -1
        sk.limb(("thigh" + g, "shin" + g, "foot" + g), par, [(0.17, 0.36, z), (0.18, 0.21, z + 0.035 * k), (0.18, 0.06, z), (0.18, 0.02, z - 0.05)], (0.0, 0.0, 0.0))
    parts, n = [ball((0, 0.52, 0.14), (0.3, 0.26, 0.36), 14, 20)], 64
    for k in range(n):
        y = 1 - 2 * (k + 0.5) / n
        q = math.sqrt(1 - y * y)
        a = k * 2.39996
        if y < -0.8:
            continue
        o = np.array([math.cos(a) * q, y, math.sin(a) * q])
        parts.append(ball(np.array([0, 0.53, 0.14]) + o * (0.31, 0.27, 0.375), rng.uniform(0.07, 0.108), 8, 11))
    wool = sculpt(parts, 0.0175, 3000, 2)
    r = np.linalg.norm((wool.v - (0, 0.53, 0.14)) / (0.4, 0.36, 0.46), axis=1)
    col = mix(dark(d["body_color"], 0.42) * (1.0, 0.95, 0.88), light(d["body_color"], 0.4), sstep(0.84, 1.03, r) * 0.65 + sstep(0.3, 0.85, wool.v[:, 1]) * 0.35)
    wool = pat(carve(wool.paint(col, 0.0), 260, 0.3), "pelo")
    tuft = sculpt([ball(q, 0.075, 8, 10) for q in ((0, 0.88, -0.27), (-0.08, 0.86, -0.22), (0.08, 0.86, -0.22), (0, 0.84, -0.14), (-0.05, 0.86, -0.3), (0.05, 0.86, -0.3))], 0.016, 500, 2)
    tuft = pat(carve(tuft.paint(light(d["body_color"], 0.25)), 50, 0.3), "pelo")
    head = sculpt([ball((0, 0.66, -0.3), (0.19, 0.19, 0.19), 14, 18), ball((0, 0.55, -0.44), (0.145, 0.12, 0.16), 12, 18), ball((0, 0.53, -0.55), (0.105, 0.08, 0.06), 9, 14),
                   tube([(0, 0.6, -0.02), (0, 0.61, -0.28)], [0.18, 0.165], 6, 12), tube([(-0.16, 0.75, -0.38), (0, 0.755, -0.475), (0.16, 0.75, -0.38)], [0.03, 0.04, 0.03], 9, 9)], 0.014, 1500, 3)
    c = mix(dark(face, 0.25), light(face, 0.12), sstep(0.45, 0.8, head.v[:, 1]))
    c = mix(c, light(face, 0.42), sstep(-0.42, -0.58, head.v[:, 2]) * 0.8)
    m.skin = pat(carve(head.paint(c, 0.1), 110), "poros")
    ht = bvh(m.skin)
    # La lana se reparte entre el pecho y la grupa: así el lomo ondula al trotar.
    back = sstep(-0.02, 0.36, wool.v[:, 2])
    m.extras += [(wool, {"pelvis": back, "chest": 1 - back}), (tuft, "head")]
    for s, nme in ((-1, "L"), (1, "R")):
        pts = _spiral(s, (0.16, 0.83, -0.25), 0.2, 1.3, 0.2)
        m.extras.append((horn(pts, np.linspace(0.085, 0.008, len(pts)), 14, 64, 11, dark(d["accent_color"], 0.25), light(d["accent_color"], 0.45), 0.15), "head"))
        m.extras += [(e, "head") for e in ear((0.17 * s, 0.61, -0.28), (0.38 * s, 0.49, -0.27), 0.055, face, light(d["cheek_color"], 0.1), 0.8, 0.4)]
        p, _ = on_skin(ht, 0.037 * s, 0.565)
        m.extras.append((ball(p, (0.013, 0.018, 0.01), 5, 7).paint(dark(face, 0.65)), "head"))
        for g, z in (("F", -0.07), ("B", 0.36)):
            k = 1 if g == "F" else -1
            h, kn, an = np.array([0.17 * s, 0.38, z]), np.array([0.18 * s, 0.21, z + 0.035 * k]), np.array([0.18 * s, 0.065, z])
            th = tube([h, (h + kn) / 2, kn], [0.085, 0.07, 0.048], 7, 10).paint(face)
            sh = tube([kn, (kn + an) / 2, an], [0.05, 0.04, 0.043], 7, 10).paint(dark(face, 0.12))
            fluff = join([ball(kn + (math.cos(q) * 0.035, 0.045, math.sin(q) * 0.035), 0.034, 6, 8) for q in np.linspace(0, 5.2, 6)]).paint(light(d["body_color"], 0.1))
            hoof = [lathe([(0.046, 0.075), (0.052, 0.05), (0.068, 0.012), (0.066, 0.0), (0, 0.0)], 12, [IRON_D, IRON, IRON_D, IRON_D], (0.18 * s, 0.0, z - 0.012), gloss=0.6)]
            hoof.append(box((0.18 * s, 0.03, z - 0.078), (0.012, 0.055, 0.03), dark(IRON_D, 0.4), 0.003))
            m.extras += [(pat(th, "poros"), f"thigh{g}{nme}"), (pat(fluff, "pelo"), f"shin{g}{nme}"), (pat(sh, "poros"), f"shin{g}{nme}"), (join(hoof), f"foot{g}{nme}")]
    m.extras.append((pat(sculpt([ball((0, 0.6, 0.6), 0.07, 8, 10), ball((0.03, 0.61, 0.65), 0.06, 8, 10), ball((-0.03, 0.57, 0.66), 0.055, 8, 10), ball((0, 0.62, 0.68), 0.05, 8, 10)], 0.015, 260, 2).paint(light(d["body_color"], 0.4)), "pelo"), "tail"))
    m.extras.append((hoop(0.185, 0.02, LEATHER_L, (0, 0.585, -0.17), (0, 0.15, 1), 22, 6), "neck"))
    bell = [lathe([(0.0, 0.03), (0.025, 0.022), (0.035, -0.015), (0.05, -0.045), (0.044, -0.045), (0, -0.01)], 12, [GOLD_L, GOLD, GOLD_L, GOLD], (0, 0.385, -0.2), gloss=0.9), ball((0, 0.338, -0.2), 0.014, 6, 8).paint(IRON_D, 0.6)]
    m.extras.append((join(bell), "neck"))
    # Armadura: testera con pincho, collar de placas y silla de hierro.
    A = m.armor
    A.append((lathe([(0.205, -0.02), (0.21, 0.02), (0.18, 0.1), (0.1, 0.17), (0.0, 0.19)], 18, IRON_L, (0, 0.74, -0.32), (0, 0.8, -0.45), gloss=0.7), "head"))
    A.append((hoop(0.205, 0.022, GOLD, (0, 0.745, -0.325), (0, 0.8, -0.45), 22, 7, 0.8), "head"))
    A.append((extrude([(-0.05, 0.05), (0.05, 0.05), (0.065, -0.05), (0.03, -0.15), (0, -0.18), (-0.03, -0.15), (-0.065, -0.05)], 0.03, IRON_L, (0, 0.73, -0.525), rot(x=14), gloss=0.7, puff=0.008), "head"))
    t = tube([(0, 0.84, -0.42), (0, 0.9, -0.56), (0, 0.98, -0.72)], [0.062, 0.042, 0.003], 9, 10)
    A.append((facet(t.paint(mix(IRON, light(IRON_L, 0.4), t.along), 0.9)), "head"))
    A.append((hoop(0.06, 0.016, GOLD, (0, 0.855, -0.45), (0, 0.6, -0.75), 14, 6, 0.8), "head"))
    A += [(q, "head") for q in rivets([(0.17 * math.sin(a), 0.735 + 0.07 * math.cos(a) * 0.5, -0.33 - 0.17 * math.cos(a)) for a in (-1.1, -0.65, 0.65, 1.1)], 0.015)]
    for i, zz in enumerate((-0.02, 0.15, 0.32)):
        on = ("chest", "chest", "pelvis")[i]
        for s in (-1, 0, 1):
            an = math.radians(46 * s)
            o = np.array([math.sin(an), math.cos(an), 0])
            c = np.array([0, 0.5, zz + 0.04]) + o * (0.42, 0.41 - 0.02 * abs(i - 1), 0)
            A.append((box(c, (0.31, 0.04, 0.2), IRON_L if (i + s) % 2 else light(IRON, 0.12), 0.018, rot(z=-46 * s, x=-6 + 6 * i), gloss=0.7), on))
            A.append((box(c + o * 0.012 + (0, 0, -0.088), (0.3, 0.03, 0.022), GOLD, 0.006, rot(z=-46 * s, x=-6 + 6 * i), gloss=0.8), on))
            A += [(q, on) for q in rivets([c + o * 0.028 + np.array([math.cos(an), -math.sin(an), 0]) * q for q in (-0.11, 0.11)], 0.017)]
        p = np.array([0, 0.935, 0.03 + 0.17 * i])
        t = tube([p, p + (0, 0.07, 0.0), p + (0, 0.16, 0.035)], [0.045, 0.031, 0.002], 6, 8)
        A.append((facet(t.paint(mix(IRON, light(IRON_L, 0.35), t.along), 0.9)), on))
    for q, _ in A:
        pat(q, "metal")
    m.eyes = [((-0.115, 0.685, -0.435), 1.0), ((0.115, 0.685, -0.435), 1.0)]
    m.mouth = {"y": 0.5, "w": 0.085, "h": 0.03, "curl": -0.3}
    p, _ = on_skin(ht, 0.0, 0.49)
    m.teeth += [(C.tooth(p + (0.022 * s, 0.002, -0.008), 0.019, 0.036, 0.012), "head") for s in (-1, 1)]
    m.cheeks = (0.12, 0.56, 0.035)
    m.lid = dark(face, 0.05)
    m.pupil = (1.35, 0.6)
    m.ao = 0.5
    m.hit = ((0, 0.56, 0), 0.5)
    skel_eyes(m)
    m.stride = 0.36 / 0.52
    BACK = (0, 0, 1)

    def feet(p):
        stand(p, ("F",))
        stand(p, ("B",), BACK)

    def walk(p, t):
        """Trote: van a la par la mano de un lado y la pata del otro."""
        b = wave(2 * t)
        p.move("pelvis", 0, 0.02 + 0.028 * wave(2 * t, 0.12), 0).turn("pelvis", 4 * b, 4 * wave(t), 3 * wave(t, 0.1))
        p.turn("chest", -7 * b, -7 * wave(t), -4 * wave(t, 0.1)).turn("neck", 9 * wave(2 * t, 0.15), 4 * wave(t)).turn("head", 3 + 8 * wave(2 * t, 0.3), 0, 3 * wave(t))
        p.turn("tail", 14 * wave(2 * t, 0.3), 22 * wave(2 * t))
        for s, o in (("R", 0.0), ("L", 0.5)):
            step(p, s, t + o, 0.36, 0.12, "F", plant=0.52, roll=34)
            step(p, s, t + o + 0.5, 0.36, 0.1, "B", BACK, 0.52, 34)

    def idle(p, t):
        p.move("pelvis", 0, 0.008 * wave(t), 0).turn("chest", 1.5 * wave(t)).turn("neck", 6 * wave(t, 0.2), 6 * wave(t, 0.5)).turn("head", 5 * wave(2 * t), 0, 4 * wave(t))
        p.turn("tail", 0, 24 * wave(4 * t))
        feet(p)
        # Escarba con una pata.
        z = max(0.0, wave(2 * t)) if t < 0.5 else 0.0
        p.reach([f"{b}FR" for b in K.LEG], p.s.at["footFR"] + (0, 0.05 * z, -0.05 + 0.1 * wave(2 * t, 0.25) * (t < 0.5) + 0.05 * (t >= 0.5) * 1.0), K.euler(-20 * z))

    def attack(p, t):
        back = keys(t, (0, 0), (0.42, 1), (0.5, 1), (0.56, 0), (1, 0))
        ram = snap(t, (0, 0), (0.48, 0), (0.56, 1), (0.72, 0.7), (1, 0))
        p.move("pelvis", 0, -0.04 * back + 0.02 * ram, 0.12 * back - 0.2 * ram).turn("pelvis", -5 * back + 8 * ram).turn("chest", 7 * back - 12 * ram)
        p.turn("neck", -22 * back - 14 * ram).turn("head", -30 * back - 8 * ram)
        p.turn("tail", 30 * back)
        feet(p)

    def flail(p, t):
        p.turn("head", 14 * wave(3 * t), 0, 12 * wave(2 * t))
        K.flail_limbs(p, t, (), [f"thigh{g}{s}" for g in "FB" for s in "RL"], 45)

    def stun(p, t):
        p.turn("chest", 4 * wave(t), 0, 6 * wave(t, 0.25)).turn("neck", 9 * wave(t, 0.1), 0, 12 * wave(t, 0.35)).turn("head", 10 * wave(t, 0.3), 0, 14 * wave(t))
        feet(p)

    m.clips = {"walk": (0.62, True, walk), "idle": (2.0, True, idle), "attack": (0.6, False, attack), "claw": (0.6, False, attack),
               "stun": (1.2, True, stun), "flail": (0.6, True, flail)}
    return m


# --- Calabomba -------------------------------------------------------------------------------


def calabomba(d, eye):
    """Calabaza bomba: gajos, sonrisa de sierra, brasas por las grietas, bracitos de zarcillo y la mecha encendida."""
    m = Beast()
    sk = m.skel
    a = d["accent_color"]
    sk.bone("pelvis", None, (0, 0.28, 0), (0, 0.34, 0), 0.34)
    sk.bone("head", "pelvis", (0, 0.42, 0), (0, 0.62, 0), 0.4)
    sk.bone("jaw", "head", (0, 0.42, -0.34), (0, 0.37, -0.38), 0.07)
    sk.bone("stem", "head", (0, 0.82, 0))
    sk.limb(("arm", "fore", "hand"), "head", [(0.39, 0.5, 0), (0.56, 0.42, -0.02), (0.65, 0.3, -0.1), (0.68, 0.24, -0.14)], (0.0, 0.0, 0.0))
    sk.limb(("thigh", "shin", "foot"), "pelvis", [(0.14, 0.24, 0), (0.15, 0.15, -0.02), (0.15, 0.05, 0.01), (0.15, 0.02, -0.12)], (0.0, 0.0, 0.0))
    n, rows, v = 70, 26, [[0, 0.16, 0]]
    for i in range(1, rows):
        t = math.pi * (1 - i / rows)
        for j in range(n):
            q = math.tau * j / n
            rib = abs(math.cos(q * 5))
            r = 0.42 * math.sin(t) ** 0.8 * (1 - 0.17 * (1 - rib) ** 2.0 * math.sin(t))
            y = 0.5 + 0.35 * math.cos(t) - 0.07 * math.exp(-((r / 0.15) ** 2)) * math.copysign(1, math.cos(t))
            v.append([math.sin(q) * r, y, -math.cos(q) * r * 0.95])
    v.append([0, 0.78, 0])
    fine = Geo(v, _ring_faces(rows - 1, n))
    g = decimate(fine, 2600)
    ang, y = np.arctan2(g.v[:, 0], -g.v[:, 2]), g.v[:, 1]
    crease = sstep(0.55, 0.0, np.abs(np.cos(ang * 5)))
    c = mix(dark(d["body_color"], 0.3) * (1, 0.82, 0.75), light(d["body_color"], 0.2), sstep(0.2, 0.8, y))
    c = mix(c, dark(d["body_color"], 0.55) * (1, 0.75, 0.75), crease * 0.7)
    c = mix(c, light(a, 0.1), sstep(0.76, 0.86, y + 0.03 * np.cos(ang * 5)) * 0.8)
    c = mix(c, dark(d["body_color"], 0.65), (1 - sstep(0.7, 1.25, np.hypot((np.abs(g.v[:, 0]) - 0.15) / 0.15, (y - 0.62) / 0.14))) * (g.v[:, 2] < -0.2) * 0.75)
    g = m.skin = pat(carve(g.paint(c, 0.4), 230, 0.35), "poros")
    tree = bvh(fine)
    rng = np.random.default_rng(31)
    # Rabo retorcido que hace de mecha, con hojas y zarcillos.
    m.extras.append((pat(horn([(0, 0.76, 0), (0.01, 0.9, 0.0), (0.06, 1.0, 0.02)], [0.105, 0.062, 0.05], 0, 12, 9, dark(a, 0.25), light(a, 0.25), 0), "veta"), "stem"))
    m.extras.append((pat(pipe([(0.06, 1.0, 0.02), (0.1, 1.09, 0.02), (0.17, 1.13, 0.0), (0.22, 1.2, -0.02)], 0.02, rgb("#cbb48a"), 12, 8), "veta"), "stem"))
    for k in range(7):
        q = math.tau * k / 7 + 0.4
        o = np.array([math.cos(q), 0, math.sin(q)])
        r_ = np.column_stack([np.cross(Y3, o), o, Y3])
        out = [(0, 0), (0.06, 0.05), (0.12, 0.05), (0.1, 0.12), (0.145, 0.2), (0.07, 0.2), (0, 0.31), (-0.07, 0.2), (-0.145, 0.2), (-0.1, 0.12), (-0.12, 0.05), (-0.06, 0.05)]
        lf = extrude(out, 0.014, light(a, 0.05 + 0.22 * (k % 2)), (0, 0, 0), None)
        lf.v = lf.v * (1.15, 1.15 - 0.2 * (k % 2), 1)
        lf.v[:, 2] += 0.03 - 0.95 * lf.v[:, 1] ** 2 - 0.7 * np.abs(lf.v[:, 0]) ** 1.5
        lf.sway = np.clip(lf.v[:, 1] * 1.6, 0, 1) * 0.3
        m.extras.append((place(lf, np.array([0, 0.85, 0]) + o * 0.05, r_), "head"))
    glow = [star(0.1, 0.09, EMBER_L, (0.23, 1.22, -0.02), points=7, inner=0.42, gloss=0.0), star(0.075, 0.07, EMBER, (0.23, 1.22, -0.02), rot(y=90, z=20), points=7, inner=0.42, gloss=0.0),
            star(0.06, 0.12, light(EMBER_L, 0.4), (0.23, 1.22, -0.02), rot(x=90), points=5, inner=0.4, gloss=0.0)]
    m.extras.append((glowing(join(glow)), "stem"))
    cracks = []
    for a0, y0, ln in ((0.95, 0.62, 6), (1.7, 0.42, 4), (2.2, 0.55, 7), (2.9, 0.66, 5), (3.5, 0.6, 7), (4.2, 0.4, 4), (4.6, 0.5, 6), (5.45, 0.66, 5)):
        q, yy, pts = a0, y0, []
        for k in range(ln):
            o = np.array([math.sin(q), 0, -math.cos(q)])
            h, _, _, _ = tree.ray_cast(Vector(o * 2 + (0, yy, 0)), Vector(-o))
            if h is not None:
                pts.append(np.array(h) + o * 0.003)
            q += 0.13 if k % 2 else -0.07
            yy -= 0.05
        cracks.append(tube(pts, [0.003] + [0.012] * (len(pts) - 2) + [0.002], len(pts) * 4, 6, 0.6).paint(mix(EMBER, EMBER_L, 0.45)))
    p, _ = on_skin(tree, 0, 0.545)
    cracks.append(extrude([(-0.035, -0.025), (0.035, -0.025), (0, 0.04)], 0.02, EMBER_L, p, rot(x=6)))
    m.extras.append((glowing(join(cracks)), "head"))
    for s, nme in ((-1, "L"), (1, "R")):
        f = np.array([s, 1, 1])
        J = [np.array(q) * f for q in ((0.37, 0.5, 0), (0.56, 0.42, -0.02), (0.65, 0.3, -0.1))]
        up_ = tube([J[0], (J[0] + J[1]) / 2 + (0, 0.02, 0), J[1]], [0.034, 0.026, 0.024], 9, 8).paint(light(a, 0.1))
        lo = tube([J[1], (J[1] + J[2]) / 2 + (0.02 * s, 0, 0), J[2]], [0.024, 0.022, 0.026], 9, 8).paint(light(a, 0.18))
        curl = tube([J[1] + np.array([0.02 * s + 0.045 * t_ * math.cos(t_ * 15), 0.05 * t_ + 0.045 * t_ * math.sin(t_ * 15), 0.06 * t_]) for t_ in np.linspace(0, 1, 16)], [0.01] * 16, 26, 5).paint(light(a, 0.3), 0, 0.4)
        # Guantes de cuero de artificiero.
        glove = [ball((0.655, 0.27, -0.12), (0.055, 0.06, 0.055), 10, 12)] + fingers((0.67, 0.235, -0.125), (0.2, -1, -0.2), (0, 0.1, 1), 0.023, 0.075, 3, (-0.6, -0.4, -0.5)) + [tube([(0.645, 0.335, -0.08), (0.65, 0.3, -0.1)], [0.058, 0.05], 4, 11)]
        hand = sided(pat(carve(sculpt(glove, 0.012, 420, 2).paint(LEATHER_L, 0.2), 46), "veta"), s)
        m.extras += [(pat(up_, "veta"), "arm" + nme), (pat(lo, "veta"), "fore" + nme), (curl, "arm" + nme), (hand, "hand" + nme)]
        th = tube([(0.13 * s, 0.27, 0), (0.15 * s, 0.15, -0.02)], [0.058, 0.044], 6, 9).paint(dark(a, 0.1))
        sh = tube([(0.15 * s, 0.155, -0.02), (0.15 * s, 0.06, 0.005)], [0.044, 0.04], 5, 9).paint(dark(a, 0.2))
        boot = sculpt([ball((0.15, 0.045, -0.06), (0.075, 0.045, 0.115), 9, 14), tube([(0.15, 0.05, 0.01), (0.15, 0.12, 0.0)], [0.06, 0.062], 5, 12)], 0.012, 420, 2, cut_floor=0.003)
        bt = join([pat(carve(boot.paint(LEATHER, 0.25), 50), "veta"), hoop(0.062, 0.012, LEATHER_L, (0.15, 0.118, 0.0), None, 14, 6), box((0.15, 0.075, -0.128), (0.045, 0.03, 0.012), GOLD, 0.006, gloss=0.8)])
        m.extras += [(pat(th, "veta"), "thigh" + nme), (pat(sh, "veta"), "shin" + nme), (sided(bt, s), "foot" + nme)]
    m.eyes = [((-0.145, 0.62, -0.3), 1.0), ((0.145, 0.62, -0.3), 1.0)]
    m.mouth = {"y": 0.455, "w": 0.23, "h": 0.075, "curl": 0.6}
    for x, up in ((-0.15, 0), (-0.075, 0), (0.0, 0), (0.075, 0), (0.15, 0), (-0.11, 1), (-0.037, 1), (0.037, 1), (0.11, 1)):
        q, _ = on_skin(tree, x, 0.44)
        top = 0.455 + 0.6 * 0.075 * (x / 0.23) ** 2 * 1.6
        if up:
            m.teeth.append((tusk((x, top - 0.075, q[2] - 0.004), 0.021, 0.045, (0, 0, -0.004), d["belly_color"]), "jaw"))
        else:
            m.teeth.append((fang((x, top + 0.01, q[2] - 0.006), 0.022, 0.048), "head"))
    m.cheeks = None
    m.lid = dark(d["body_color"], 0.25)
    m.hit = ((0, 0.52, 0), 0.47)
    skel_eyes(m)
    m.stride = 0.28 / 0.45

    def walk(p, t):
        """Corre con los brazos en alto, echada adelante."""
        a_ = wave(t)
        p.move("pelvis", -0.02 * a_, 0.012 + 0.034 * wave(2 * t, 0.15), 0).turn("pelvis", -9, 10 * a_, -7 * wave(t, 0.05)).turn("head", -3 + 4 * wave(2 * t, 0.2), -5 * a_, 5 * wave(t, 0.15))
        p.turn("stem", 9 * wave(2 * t, 0.3), 0, 12 * wave(t, 0.3))
        for s, k in (("R", 1), ("L", -1)):
            p.turn("arm" + s, 20 * a_ * k, 0, k * (74 + 14 * wave(2 * t, 0.1 * k))).turn("fore" + s, 30, 0, k * (28 + 22 * wave(2 * t, 0.2))).turn("hand" + s, 20 * wave(2 * t, 0.3))
        step(p, "R", t, 0.28, 0.1, plant=0.45, roll=40)
        step(p, "L", t + 0.5, 0.28, 0.1, plant=0.45, roll=40)

    def idle(p, t):
        a_ = wave(t)
        p.move("pelvis", 0.012 * a_, 0.01 * wave(2 * t), 0).turn("head", 3 * wave(2 * t), 5 * a_, 5 * wave(t, 0.1)).turn("stem", 6 * wave(2 * t, 0.2), 0, 8 * wave(t, 0.3))
        for s, k in (("R", 1), ("L", -1)):
            p.turn("arm" + s, 12, 0, k * (6 + 8 * wave(2 * t, 0.1))).turn("fore" + s, 40 + 14 * wave(2 * t, 0.2)).turn("hand" + s, 10 * a_)
        stand(p)

    def attack(p, t):
        """Se agacha, tiembla y salta con todo."""
        sq = keys(t, (0, 0), (0.35, 1), (0.5, 1), (0.58, 0), (1, 0))
        up = keys(t, (0, 0), (0.5, 0), (0.62, 1), (1, 1))
        sh = wave(t * 9) * sq
        p.move("pelvis", 0.008 * sh, -0.07 * sq + 0.05 * up, 0.02 * sq - 0.08 * up).turn("pelvis", -10 * sq + 12 * up, 0, 3 * sh).turn("stem", 0, 0, 14 * sh)
        for s, k in (("R", 1), ("L", -1)):
            p.turn("arm" + s, 60 * sq, 0, k * (-20 * sq + 110 * up)).turn("fore" + s, 80 * sq)
        stand(p)

    def flail(p, t):
        for s, k in (("R", 1), ("L", -1)):
            p.turn("arm" + s, 0, 0, k * (70 + 40 * wave(3 * t, 0.2 * k)))
        p.turn("stem", 0, 0, 20 * wave(3 * t))
        K.flail_limbs(p, t, (), ("thighR", "thighL"))

    def claw(p, t):
        """Bofetón con el guante."""
        up = keys(t, (0, 0), (0.42, 1), (0.52, 1), (0.6, 0), (1, 0))
        hit = snap(t, (0, 0), (0.5, 0), (0.6, 1), (0.72, 0.85), (1, 0))
        p.move("pelvis", 0, 0, 0.04 * up - 0.1 * hit).turn("pelvis", 0, -30 * up + 36 * hit).turn("head", 0, 8 * up - 10 * hit)
        p.turn("armR", 60 * up + 60 * hit, 0, 40 * up + 20 * hit).turn("foreR", 30 * up).turn("armL", 20, 0, -20 * up)
        stand(p)

    m.clips = {"walk": (0.5, True, walk), "idle": (1.4, True, idle), "attack": (0.8, False, attack), "claw": (0.6, False, claw),
               "stun": (1.2, True, lambda p, t: K.dizzy(p, t, "pelvis")), "flail": (0.6, True, flail)}
    return m


# --- Murcigordo ------------------------------------------------------------------------------


def murcigordo(d, eye):
    """Murciélago barrigón: orejotas, pechera de pelo, colmillos y alas de tres tramos que baten de verdad."""
    m = Beast()
    sk = m.skel
    rng = np.random.default_rng(6)
    sk.bone("pelvis", None, (0, 0.4, 0.02), (0, 0.44, 0.0), 0.3)
    sk.bone("head", "pelvis", (0, 0.58, -0.02), (0, 0.7, -0.08), 0.27)
    sk.bone("jaw", "head", (0, 0.5, -0.2), (0, 0.46, -0.28), 0.06)
    sk.pair("ear", "head", (0.15, 0.78, 0.0), (0.33, 1.17, 0.03), 0.0)
    W = [np.array(q) for q in ((0.2, 0.56, 0.08), (0.56, 0.98, 0.1), (0.9, 0.9, 0.12), (1.22, 0.78, 0.2))]
    sk.limb(("wing", "wrist", "wtip"), "pelvis", W, (0.0, 0.0, 0.0))
    sk.pair("thigh", "pelvis", (0.12, 0.2, 0.02))
    sk.bone("tail0", "pelvis", (0, 0.3, 0.22), (0, 0.2, 0.38), 0.0).bone("tail1", "tail0", (0, 0.19, 0.4)).bone("tail2", "tail1", (0.03, 0.23, 0.56))
    parts = [ball((0, 0.48, 0), (0.3, 0.31, 0.27), 16, 22), ball((0, 0.63, -0.05), (0.265, 0.21, 0.23), 14, 20), ball((0, 0.55, -0.235), (0.13, 0.085, 0.085), 10, 14),
             tube([(-0.21, 0.79, -0.16), (-0.08, 0.76, -0.24), (0.08, 0.76, -0.24), (0.21, 0.79, -0.16)], [0.03, 0.045, 0.045, 0.03], 12, 9)]
    g = sculpt(parts, 0.0165, 2100, 4)
    x, y, z = np.abs(g.v[:, 0]), g.v[:, 1], g.v[:, 2]
    c = skin_grade(g, d, 0.15, 0.85, (0.36, 0.22, 0.2))
    c = mix(c, dark(d["body_color"], 0.5), (1 - sstep(0.6, 1.2, np.hypot((x - 0.12) / 0.13, (y - 0.69) / 0.12))) * sstep(0.08, 0.18, -z) * 0.75)
    c = mix(c, light(d["cheek_color"], 0.1), (1 - sstep(0.5, 1.1, np.hypot(x / 0.13, (y - 0.55) / 0.08))) * sstep(0.2, 0.26, -z) * 0.5)
    g = m.skin = pat(carve(g.paint(c, 0.0), 170), "pelo")
    tree = bvh(g)
    for s, n in ((-1, "L"), (1, "R")):
        m.extras += [(e, "ear" + n) for e in ear((0.15 * s, 0.76, 0.0), (0.34 * s, 1.2, 0.03), 0.13, d["body_color"], light(d["cheek_color"], 0.05), 0.3, 0.32)]
        for k in range(4):
            a = np.array([(0.2 + 0.02 * k) * s, 0.86 + 0.07 * k, -0.035])
            t = tube([a + (-0.05 * s, 0.01, 0.008), a + (0, 0.0, -0.006), a + (0.05 * s, 0.02, 0.008)], [0.003, 0.006, 0.003], 6, 5)
            m.extras.append((t.paint(dark(d["cheek_color"], 0.3)), "ear" + n))
        # Patas prensiles.
        t = tube([(0.12 * s, 0.24, 0.02), (0.14 * s, 0.13, 0.0), (0.13 * s, 0.08, -0.05)], [0.06, 0.036, 0.036], 8, 9)
        leg = [facet(t.paint(d["accent_color"], 0.2))]
        for q in (-1, 0, 1):
            p = np.array([0.13 * s + 0.035 * q, 0.07, -0.07])
            c_ = tube([p, p + (0.01 * q, -0.03, -0.045), p + (0.01 * q, -0.09, -0.03)], [0.021, 0.017, 0.003], 6, 7)
            leg.append(c_.paint(mix(d["accent_color"], HORN, sstep(0.2, 0.7, c_.along)), 0.7))
        m.extras.append((join(leg), "thigh" + n))
    q, _ = on_skin(tree, 0, 0.6)
    m.extras.append((extrude([(-0.055, 0.02), (-0.035, 0.055), (0, 0.035), (0.035, 0.055), (0.055, 0.02), (0.025, -0.03), (-0.025, -0.03)], 0.045, dark(d["accent_color"], 0.1), q, puff=0.014, gloss=0.6), "head"))
    # Pechera y coronilla de mechones.
    for k in range(52):
        if k < 36:
            row = k // 12
            a = math.radians(-100 + 200 * (k % 12) / 11) + 0.14 * (row % 2)
            o = np.array([math.sin(a), 0.1, -math.cos(a)])
            p = np.array([0, 0.36 + 0.06 * row, 0]) + o * (0.288, 0, 0.258)
            down, ln, col, on = np.array([0, -1.0, 0]), 0.115, mix(d["belly_color"], d["body_color"], 0.1 + 0.25 * (k % 2) + 0.15 * row), "pelvis"
        else:
            a = (k - 36) * 2.4
            r = 0.033 * math.sqrt(k - 35)
            p = np.array([math.cos(a) * r, 0.825 - r * r * 2.2, 0.02 + math.sin(a) * r])
            o = np.array([math.cos(a) * 0.6, 1.0, 0.6 + math.sin(a) * 0.4])
            down, ln, col, on = np.array([0, 0.1, 0.5]), 0.14, light(d["body_color"], 0.15 + 0.2 * (k % 2)), "head"
        t = tube([p - o * 0.02, p + o * ln * 0.35 + down * ln * 0.4, p + o * ln * 0.45 + down * ln], [0.04, 0.036, 0.002], 5, 6, 0.45, hint=o)
        m.extras.append((pat(facet(t.paint(mix(dark(col, 0.3), light(col, 0.1), sstep(0.1, 0.9, t.along)), 0.0, t.along * 0.5)), "pelo"), on))
    t = tube([(0, 0.3, 0.22), (0, 0.19, 0.38)], [0.05, 0.034], 7, 8).paint(d["body_color"])
    m.extras.append((t, "tail0"))
    t = tube([(0, 0.19, 0.38), (0.01, 0.17, 0.47), (0.03, 0.23, 0.57)], [0.034, 0.024, 0.02], 8, 8)
    m.extras.append((t.paint(mix(d["body_color"], d["accent_color"], t.along)), "tail1"))
    t = tube([(0.03, 0.23, 0.57), (0.05, 0.36, 0.62)], [0.02, 0.016], 6, 7).paint(d["accent_color"])
    m.extras.append((join([t, extrude([(0, 0), (0.09, 0.02), (0, 0.19), (-0.09, 0.02)], 0.03, d["accent_color"], (0.05, 0.35, 0.62), rot(y=30), puff=0.012, gloss=0.4)]), "tail2"))
    m.extras += [(q, "pelvis") for q in cluster(tree, (0, 0.5, 0), (-0.5, 0.4, 0.9), 0.17, rng, 4, True)]
    wing_skin(m, W, light(d["cheek_color"], 0.0) * 0.45 + d["body_color"] * 0.55, d["accent_color"], C.TOOTH, (0.22, 0.4, 0.12))
    m.eyes = [((-0.12, 0.685, -0.21), 1.0), ((0.125, 0.685, -0.21), 0.92)]
    m.mouth = {"y": 0.52, "w": 0.135, "h": 0.055, "curl": 0.4}
    for x_, w, ln in ((-0.065, 0.022, 0.095), (0.065, 0.022, 0.095), (-0.025, 0.011, 0.03), (0.025, 0.011, 0.03)):
        q, _ = on_skin(tree, x_, 0.51)
        m.teeth.append((fang((x_, 0.53, q[2] - 0.006), w, ln), "head"))
    m.cheeks = (0.2, 0.55, 0.045)
    m.lid = dark(d["body_color"], 0.2)
    m.pupil = (0.6, 1.25)
    m.hit = ((0, 0.55, 0), 0.45)
    skel_eyes(m)

    def beat(p, t, amp=1.0, up=0.0):
        """Aletazo: baja abierta y fuerte, sube recogida; la punta va siempre por detrás."""
        w, w2, w3 = wave(t), wave(t, 0.13), wave(t, 0.24)
        rise = max(0.0, wave(t, 0.5))
        p.both("wing", 0, 12 * w2 * amp, (-14 + 46 * w + up) * amp).both("wrist", 0, 22 * rise * amp, (4 + 26 * w2 - 14 * rise) * amp).both("wtip", 0, 14 * rise * amp, (2 + 34 * w3) * amp)
        p.move("pelvis", 0, -0.075 * wave(t, 0.08) * amp, 0)

    def hang(p, t):
        p.both("thigh", -16 + 12 * wave(t, 0.3), 0, 5)
        K.tail(p, ("tail0", "tail1", "tail2"), t, 6, 14)
        p.both("ear", 9 * wave(t, 0.2), 0, 5 * wave(t, 0.3))

    def walk(p, t):
        beat(p, t)
        p.turn("pelvis", -12 + 5 * wave(t, 0.1)).turn("head", 12 - 5 * wave(t, 0.2))
        hang(p, t)

    def idle(p, t):
        beat(p, t, 0.85)
        p.turn("pelvis", 4 * wave(t, 0.1)).turn("head", -4 * wave(t, 0.2))
        hang(p, t)

    def attack(p, t):
        back = keys(t, (0, 0), (0.42, 1), (0.52, 1), (0.6, 0), (1, 0))
        hit = snap(t, (0, 0), (0.5, 0), (0.58, 1), (0.75, 0.7), (1, 0))
        beat(p, t * 2, 0.35)
        p.both("wing", 0, -34 * back + 18 * hit, 40 * back - 30 * hit).both("wrist", 0, -10 * back, 12 * back - 20 * hit)
        p.move("pelvis", 0, 0.08 * back - 0.05 * hit, 0.12 * back - 0.24 * hit).turn("pelvis", 24 * back - 34 * hit).turn("head", 4 * back + 16 * hit)
        p.both("thigh", 50 * back + 62 * hit)
        K.tail(p, ("tail0", "tail1", "tail2"), t, 4, 20)

    def flail(p, t):
        beat(p, 3 * t, 1.1)
        p.both("thigh", 40 * wave(3 * t))

    def stun(p, t):
        beat(p, 2 * t, 0.45, -20)
        p.turn("pelvis", 6 * wave(t), 0, 14 * wave(t, 0.2)).turn("head", 12 * wave(t, 0.3), 0, 14 * wave(t, 0.5))

    m.clips = {"walk": (0.42, True, walk), "idle": (0.5, True, idle), "attack": (0.6, False, attack), "claw": (0.6, False, attack),
               "stun": (1.0, True, stun), "flail": (0.6, True, flail)}
    return m


def wing_skin(m, W, membrane, bone, claw, inner, r=0.05, spans=((0.78, 0.08), (0.52, -0.08)), names=("wing", "wrist", "wtip")):
    """Alas de murciélago por las articulaciones `W` (hombro, muñeca, medio dedo, punta) hasta `inner`, en
    el costado: brazo, dedos, membrana festoneada y nervios. La membrana se dobla con los tres huesos."""
    W = [np.asarray(q, float) for q in W]
    inner = np.asarray(inner, float)
    tips = [W[3]] + [np.array([W[1][0] * 0.35 + W[3][0] * 0.65 * fx / 0.78, inner[1] + dy * 1.0 + 0.0, W[2][2] + 0.05]) for fx, dy in spans] + [inner]
    # Borde de salida, con sus ondas entre dedo y dedo.
    edge = []
    for a, b in zip(tips[:-1], tips[1:]):
        for k in range(8):
            u = k / 8
            q = a + (b - a) * u
            hub = W[1] * 0.75 + W[0] * 0.25
            edge.append(q + (hub - q) * 0.2 * math.sin(math.pi * u) ** 0.8)
    edge.append(inner)
    lead = [spline(np.array([W[0], (W[0] + W[1]) / 2 + (0.0, 0.03, 0), W[1], W[2], W[3]]), len(edge))[len(edge) - 1 - i] for i in range(len(edge))]
    lay = 7
    grid = np.array([[lead[i] + (edge[i] - lead[i]) * (j / (lay - 1)) for j in range(lay)] for i in range(len(edge))])
    u_ = np.linspace(0, 1, lay)
    grid[:, :, 2] += 0.05 * np.sin(math.pi * u_)[None] * np.linspace(0.6, 1.2, len(edge))[:, None]
    v = np.vstack([grid.reshape(-1, 3), grid.reshape(-1, 3) + (0, 0, 0.007)])
    n0, f = len(edge) * lay, []
    for i in range(len(edge) - 1):
        for j in range(lay - 1):
            q = (i * lay + j, i * lay + j + 1, (i + 1) * lay + j + 1, (i + 1) * lay + j)
            f += [q, tuple(n0 + k for k in q[::-1])]
    film = Geo(v, f)
    far = np.tile(np.tile(u_, len(edge)), 2)
    vein = np.abs(np.sin(v[:, 0] * 31 + v[:, 1] * 13))
    col = mix(light(membrane, 0.25), dark(membrane, 0.22), sstep(0.0, 1.0, far))
    film.paint(mix(col, dark(membrane, 0.4), (vein < 0.22) * 0.5), 0.15)
    # Dos caras pegadas: cada una con su normal, o el recálculo las deja mirando al mismo lado.
    nn = np.cross(np.gradient(grid, axis=0), np.gradient(grid, axis=1)).reshape(-1, 3)
    nn /= np.maximum(np.linalg.norm(nn, axis=1), 1e-9)[:, None]
    nn *= np.where(nn[:, 2] > 0, -1.0, 1.0)[:, None]
    film.n = np.vstack([nn, -nn])

    def spar(pts, radii, nn=12):
        t = tube(pts, radii, nn, 8)
        return t.paint(mix(bone, light(bone, 0.35), t.along), 0.25)

    pieces = [("wing", spar([W[0], (W[0] + W[1]) / 2 + (0, 0.03, 0), W[1]], [r * 1.25, r, r * 0.85])), ("wrist", spar([W[1], W[2]], [r * 0.85, r * 0.55])), ("wtip", spar([W[2], W[3]], [r * 0.55, r * 0.12], 8))]
    for tip in tips[1:-1]:
        mid = (W[1] + tip) / 2 + (0.03, 0.03, 0.01)
        pieces.append(("finger", spar([W[1], mid, tip], [r * 0.7, r * 0.42, r * 0.1])))
    c = tube([W[1], W[1] + (-0.01, r * 1.9, -0.02), W[1] + (0.05, r * 3.2, -0.04)], [r * 0.7, r * 0.5, r * 0.06], 7, 8)
    pieces.append(("wrist", c.paint(mix(HORN_D, claw, sstep(0.1, 0.5, c.along)), 0.8)))
    knob = ball(W[1], r * 0.95, 8, 10).paint(light(bone, 0.1), 0.3)
    pieces.append(("wrist", knob))
    sk = m.skel

    def soft(v_):
        """Cuánto manda cada tramo según lo lejos que cae del cuerpo."""
        x = v_[:, 0]
        a = sstep(W[1][0] - 0.12 * W[3][0], W[1][0] + 0.14 * W[3][0], x)
        b = sstep(W[2][0] - 0.1 * W[3][0], W[2][0] + 0.16 * W[3][0], x)
        root = 1 - sstep(inner[0] - 0.02, inner[0] + 0.16 * W[3][0], x)
        return root, (1 - root) * (1 - a), (1 - root) * a * (1 - b), (1 - root) * a * b

    for s, n in ((1, "R"), (-1, "L")):
        base = sk.parent[names[0] + "R"]
        for how, g in [("film", film)] + pieces:
            if how in ("film", "finger"):
                k = soft(g.v)
                m.extras.append((sided(g, s), dict(zip((base, names[0] + n, names[1] + n, names[2] + n), k))))
            else:
                m.extras.append((sided(g, s), how + n))


SPECIES = {f.__name__: f for f in (grumo, carcoma, sapo, ariete, calabomba, murcigordo)}
