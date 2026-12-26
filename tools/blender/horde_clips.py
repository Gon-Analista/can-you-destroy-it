"""Cómo se mueven los de la horda: piezas de animación que comparten las especies.

Una animación es una función(pose, t) con t de 0 a 1. Aquí están los pasos (con los pies clavados al
suelo mientras pisan), las curvas y lo que hacen casi todos igual: aturdirse y patalear.
"""

import math

from horde_rig import Pose, euler
from kit import sstep

TAU = math.tau
LEG = ("thigh", "shin", "foot")


def wave(t, lag=0.0):
    return math.sin(TAU * (t - lag))


def ease(a, b, t):
    """0 antes de `a`, 1 después de `b`, suave entre medias."""
    return float(sstep(a, b, t))


def keys(t, *ks):
    """Curva suave por parejas (t, valor)."""
    for (a, x), (b, y) in zip(ks[:-1], ks[1:]):
        if t <= b:
            return x + (y - x) * float(sstep(a, b, t))
    return ks[-1][1]


def snap(t, *ks):
    """Como `keys`, pero llega de golpe a cada valor (los zarpazos)."""
    for (a, x), (b, y) in zip(ks[:-1], ks[1:]):
        if t <= b:
            u = max(0.0, (t - a) / max(b - a, 1e-6))
            return x + (y - x) * u * u
    return ks[-1][1]


def footfall(ph, step, lift, plant=0.6, roll=26.0):
    """Dónde va el pie en su vuelta: (z, y, giro). De 0 a `plant` pisa y se queda atrás; luego vuelve."""
    ph %= 1.0
    if ph < plant:
        u = ph / plant
        heel = 1.0 - sstep(0.0, 0.18, u)
        toe = sstep(0.72, 1.0, u)
        return step * (u - 0.5), lift * 0.28 * float(toe), roll * float(0.55 * heel - 1.0 * toe)
    u = (ph - plant) / (1.0 - plant)
    z = step * (0.5 - float(sstep(-0.12, 1.0, u)) * 1.0)
    y = lift * math.sin(math.pi * min(1.0, u * 0.92 + 0.08)) ** 0.9
    return z, y, roll * (-1.0 + 1.55 * float(sstep(0.0, 0.85, u)))


def stand(p: Pose, legs=("",), pole=(0, 0, -1), spread=0.0):
    """Los pies, en su sitio pase lo que pase por arriba."""
    for g in legs:
        for s in "RL":
            at = p.s.at[f"foot{g}{s}"]
            p.reach([f"{b}{g}{s}" for b in LEG], at + (spread * (1 if s == "R" else -1), 0, 0), None, pole)


def step(p: Pose, side, ph, size, lift, group="", pole=(0, 0, -1), plant=0.6, roll=26.0, out=0.0):
    f = f"foot{group}{side}"
    z, y, a = footfall(ph, size, lift, plant, roll)
    s = 1 if side == "R" else -1
    p.reach([f"{b}{group}{side}" for b in LEG], p.s.at[f] + (out * s * (y / max(lift, 1e-6)), y, z), euler(a), pole)


def tail(p: Pose, names, t, y=10.0, x=0.0, lag=0.12, cycles=1):
    for i, n in enumerate(names):
        p.turn(n, x * wave(t * cycles, 0.25 + lag * i), y * (1 + 0.35 * i) * wave(t * cycles, lag * i))


def flail_limbs(p: Pose, t, arms=(), legs=(), amp=55.0):
    for i, n in enumerate(arms):
        p.turn(n, amp * wave(2 * t, 0.27 * i), 0, amp * 0.5 * wave(2 * t, 0.4 + 0.21 * i))
    for i, n in enumerate(legs):
        p.turn(n, amp * wave(2 * t, 0.5 * i))


def dizzy(p: Pose, t, body="chest", head="head", legs=("",), arms=("arm",), pole=(0, 0, -1), amp=1.0):
    """Aturdido: el tronco da vueltas y la cabeza va detrás."""
    a, b = wave(t), wave(t, 0.25)
    p.move("pelvis", 0.02 * a * amp, -0.03 * amp, 0.015 * b * amp)
    p.turn("pelvis", 5 * b * amp, 0, 6 * a * amp)
    if body != "pelvis":
        p.turn(body, 8 * b * amp, 0, 9 * a * amp)
    p.turn(head, 14 * wave(t, 0.4) * amp, 0, 18 * wave(t, 0.15) * amp)
    for n in arms:
        p.both(n, 10 + 8 * a, 0, -6)
    if legs:
        stand(p, legs, pole)
