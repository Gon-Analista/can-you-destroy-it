"""Clips de la mano: qué poses recorren, en cuántos cuadros y a qué velocidad.

Todos empiezan y acaban en una pose común (reposo, llama, juntas o empuje), así que el juego puede
encadenarlos sin saltos. Ver `HandAnimator` en `game/player/hands/hand_animator.gd`.
"""

import math

import numpy as np

from hand_poses import POSES

REST, HOLD, CRADLE, CAST, FIST, GATHER = (
    POSES[k] for k in ("rest", "hold", "cradle", "cast", "fist", "gather"))
FINGER_AT = [5 + i * 4 for i in range(4)]
# Cuánto se retrasa el meñique respecto al índice al moverse (parte del recorrido).
LAG = 0.22


def smooth(u):
    return u * u * (3 - 2 * u)


def out(u):
    return 1 - (1 - u) ** 3


def move(a, b, u, ease=smooth, lag=LAG):
    """De la pose `a` a la `b`: el pulgar y el índice llegan antes que el meñique."""
    p = a + (b - a) * ease(u)
    for i, at in enumerate(FINGER_AT):
        v = min(max(u * (1 + lag) - lag * i / 3, 0), 1)
        p[at:at + 4] = a[at:at + 4] + (b[at:at + 4] - a[at:at + 4]) * ease(v)
    return p


def loop(base, n, curl, sway):
    """Vaivén en bucle: una onda que recorre los dedos y un leve giro del antebrazo."""
    frames = []
    for k in range(n):
        a = 2 * math.pi * k / n
        p = base.copy()
        for i, at in enumerate(FINGER_AT):
            w = math.sin(a - i * 0.8) - math.sin(-i * 0.8)  # cero en el cuadro 0
            p[at] += curl * w
            p[at + 1] += curl * 1.2 * w
            p[at + 2] += curl * 0.6 * w
        p[21] += curl * 0.8 * math.sin(a)
        p[24] += curl * math.sin(a)
        p[0] += sway * math.sin(a)
        p[3] += sway * 0.5 * (1 - math.cos(a))
        frames.append(p)
    return frames


def path(*keys):
    """`keys` = (pose, cuadros hasta llegar, curva). La primera es de dónde sale (no se dibuja)."""
    frames, prev = [], keys[0]
    for target, n, ease in keys[1:]:
        frames += [move(prev, target, (k + 1) / n, ease) for k in range(n)]
        prev = target
    return frames


def beyond(a, b, k):
    """`b` pasado de largo en la dirección que trae desde `a` (sólo dedos y muñeca)."""
    p = b.copy()
    p[3:] += (b[3:] - a[3:]) * k
    return p


CAST_HARD = beyond(HOLD, CAST, 0.12)
FIST_TIGHT = beyond(HOLD, FIST, 0.05)

# nombre -> (cuadros, cuadros por segundo)
CLIPS = {
    "rest": (loop(REST, 12, 4.0, 2.0), 10),
    "raise": (path(REST, (HOLD, 7, smooth)), 28),
    "hold": (loop(HOLD, 16, 5.0, 2.5), 10),
    # Lo mueve la mezcla de juntar las manos, no el reloj.
    "join": (path(HOLD, (CRADLE, 8, smooth)), 0),
    "cradle": (loop(CRADLE, 10, 5.0, 2.0), 14),
    # El hechizo sale en el mismo instante del clic: el empujón ocupa los dos primeros cuadros.
    "cast": (path(HOLD, (CAST_HARD, 3, out), (CAST, 3, smooth)), 34),
    "release": (path(CRADLE, (CAST_HARD, 3, out), (CAST_HARD, 2, smooth), (CAST, 3, smooth)), 28),
    "relax": (path(CAST, (REST, 7, smooth)), 28),
    "recover": (path(CAST, (HOLD, 8, smooth)), 32),
    "wind": (path(HOLD, (GATHER, 3, out), (GATHER, 1, smooth), (HOLD, 5, smooth)), 28),
    "grab": (path(HOLD, (FIST_TIGHT, 3, out), (FIST, 1, smooth), (HOLD, 5, smooth)), 28),
}


def timeline():
    """Todos los cuadros seguidos y el índice {clip: (primero, cuántos, fps)}."""
    frames, index = [], {}
    for name, (clip, fps) in CLIPS.items():
        index[name] = (len(frames), len(clip), fps)
        frames += clip
    return np.array(frames), index
