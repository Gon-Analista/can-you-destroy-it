"""Animaciones de la mano izquierda. La derecha usa las mismas, reflejadas.

Cada clip es una lista de poses a 30 cuadros por segundo. Empiezan y acaban en poses comunes
(REST, HOLD, CRADLE), y el juego funde unas con otras: ver `game/player/hands/hand_animator.gd`.
"""

import math

import numpy as np

from hand_poses import CUP, FINGER_AT, FINGERS, LEAN, MOVE, ROLL, SIZE, THUMB_AT, TILT, WRIST, pose

FPS = 30
# Retraso del meñique respecto al índice (parte del recorrido).
LAG = 0.25

REST = pose(112, 10, 4, 14, 4, (20, 24, 12, 2), (26, 30, 16, 0), (32, 36, 18, -1), (38, 40, 20, -3),
            (12, 2, 8, 12), 0.2, (0, 0, -4))
# La llama flota sobre la palma, dentro de la garra que hacen los dedos.
HOLD = pose(34, 34, 6, -30, 10, (26, 46, 30, 9), (30, 48, 30, 2), (36, 48, 30, -5), (40, 46, 28, -14),
            (14, 14, 6, 20), 0.9)
CRADLE = pose(84, 16, 12, -14, 4, (10, 30, 20, 10), (14, 34, 22, 2), (20, 36, 22, -6), (24, 36, 22, -15),
              (16, 18, 2, 12), 0.7)
# Palma abierta hacia el blanco.
PUSH = pose(176, 16, 6, -44, 0, (-8, 8, 4, 14), (-10, 8, 4, 3), (-8, 9, 4, -8), (-6, 10, 5, -20),
            (4, 9, -2, -4), 0.0, (3, 10, 5))
PUSH_BACK = pose(120, 8, -4, 10, 0, (34, 48, 28, 4), (38, 52, 30, 1), (42, 54, 30, -3), (46, 54, 30, -8),
                 (22, 6, 14, 24), 0.5, (-2, -5, 1))
# Dos dedos señalando, los otros recogidos bajo el pulgar.
POINT = pose(150, 58, 14, -8, 0, (-4, 4, 2, 3), (-2, 5, 3, -1), (74, 92, 50, 0), (78, 94, 50, 0),
             (38, -8, 26, 44), 0.6, (6, 10, 7))
POINT_BACK = pose(128, -4, -10, 20, 0, (22, 26, 12, 2), (24, 28, 14, 0), (76, 94, 50, 0), (80, 96, 50, 0),
                  (36, -8, 26, 44), 0.6, (-3, -5, 4))
# Tajo con el canto de la mano: de fuera y arriba a dentro.
BLADE_BACK = pose(60, 4, -26, 10, -8, (14, 20, 10, -2), (14, 20, 10, 0), (15, 21, 10, 1), (17, 22, 10, 3),
                  (22, -8, 16, 16), 0.3, (-6, -3, 6))
BLADE = pose(166, 30, 50, -14, 10, (2, 8, 4, -2), (2, 8, 4, 0), (3, 9, 4, 1), (5, 10, 5, 3),
             (18, -6, 12, 10), 0.1, (12, 7, 5))
FIST = pose(72, 18, 6, 6, 0, (86, 110, 74, 0), (87, 110, 74, 0), (88, 110, 74, 0), (88, 110, 74, 0),
            (46, -14, 46, 58), 0.8)
FIST_UP = pose(66, 18, 4, 10, 0, (86, 110, 74, 0), (87, 110, 74, 0), (88, 110, 74, 0), (88, 110, 74, 0),
               (48, -14, 46, 58), 0.8, (2, 0, -3))
BURST = pose(18, 30, 2, -34, 4, (-8, 6, 4, 18), (-10, 6, 4, 4), (-8, 8, 4, -9), (-4, 10, 5, -21),
             (0, 14, -4, -6), 0.0, (0, 2, 6))
# Chasquido: el corazón aprieta contra el pulgar y cae a la palma.
SNAP_SET = pose(74, 16, 2, -8, 0, (8, 22, 12, 6), (48, 50, 26, 0), (64, 74, 40, 0), (70, 80, 44, 0),
                (42, -4, 12, 22), 0.7, (1, 0, 3))
SNAP = pose(92, 22, 10, 8, 0, (-2, 8, 4, 8), (82, 92, 50, 0), (76, 84, 46, 0), (76, 84, 46, 0),
            (26, 2, 14, 30), 0.7, (3, 2, 5))
REACH = pose(118, 42, 10, -12, 0, (4, 22, 14, 11), (4, 24, 16, 3), (8, 26, 16, -6), (12, 28, 16, -16),
             (8, 20, 2, 10), 0.3, (5, 9, 4))
CATCH = pose(62, 24, 8, 8, 0, (84, 108, 72, 0), (86, 108, 72, 0), (88, 108, 72, 0), (88, 108, 72, 0),
             (46, -14, 44, 56), 0.8, (1, 0, 1))
# Enseñar el dorso: el sello y el anillo.
SHOW = pose(168, 22, 8, -10, 4, (6, 12, 6, 8), (10, 16, 8, 2), (18, 22, 12, -4), (26, 28, 14, -12),
            (6, 14, 4, 8), 0.2, (1, 0, 3))

# Sujetar el Libro de Hechizos: los dedos estirados por detrás de la tapa y el pulgar delante,
# sobre el margen de la página (`game/ui/book/tome_view.gd`).
BOOK = pose(12, 14, 12, -14, 4, (4, 14, 8, 8), (4, 14, 8, 2), (6, 15, 8, -4), (8, 16, 8, -10),
            (44, 4, 14, 16), 0.2)


def smooth(u):
    return u * u * (3 - 2 * u)


def out(u):
    return 1 - (1 - u) ** 3


def into(u):
    return u ** 2.4


def back(u):
    """Llega, se pasa un poco y vuelve."""
    c = 1.9
    return 1 + (c + 1) * (u - 1) ** 3 + c * (u - 1) ** 2


def move(a, b, u, ease, lag):
    p = a + (b - a) * ease(u)
    for i, f in enumerate(FINGERS):
        k = i if lag >= 0 else 3 - i
        v = min(max(u * (1 + abs(lag)) - abs(lag) * k / 3, 0), 1)
        s = slice(FINGER_AT[f], FINGER_AT[f] + 4)
        p[s] = a[s] + (b[s] - a[s]) * ease(v)
    return p


def path(start, *keys):
    """`keys` = (pose, cuadros, curva[, retraso entre dedos; negativo = empieza el meñique])."""
    frames, prev = [start], start
    for target, n, ease, *lag in keys:
        frames += [move(prev, target, (k + 1) / n, ease, lag[0] if lag else LAG) for k in range(n)]
        prev = target
    return frames


def shake(frames, first, last, amp):
    """Temblor de tensión entre dos cuadros."""
    for k in range(first, min(last, len(frames))):
        s = math.sin((k - first + 1) / (last - first + 1) * math.pi) * amp
        frames[k] = frames[k].copy()
        frames[k][ROLL] += s * (1 if k % 2 else -1)
        frames[k][WRIST] += s * 0.6 * (1 if k % 4 < 2 else -1)
    return frames


def breathe(base, n, curl, turn, bob):
    """Bucle: una ola lenta recorre los dedos, el antebrazo gira un poco y la mano sube y baja."""
    frames = []
    for k in range(n + 1):
        a = math.tau * k / n
        p = base.copy()
        for i, f in enumerate(FINGERS):
            at = FINGER_AT[f]
            w = math.sin(a - i * 0.75) + math.sin(i * 0.75)
            p[at:at + 3] += curl * np.array((1.0, 1.3, 0.8)) * w
        p[THUMB_AT] += curl * 0.8 * math.sin(a)
        p[THUMB_AT + 3] += curl * 1.2 * math.sin(a)
        p[ROLL] += turn * math.sin(a)
        p[WRIST] += turn * 0.5 * (1 - math.cos(a))
        p[MOVE + 2] += bob * math.sin(a)
        frames.append(p)
    return frames


def charging(n):
    """Bucle de carga: las manos amasan el hechizo, con los dedos tensos y abiertos."""
    frames = []
    for k in range(n + 1):
        a = math.tau * k / n
        p = CRADLE.copy()
        p[ROLL] += 13 * math.sin(a)
        p[LEAN] += 4 * math.sin(a)
        p[WRIST] += 7 * (math.cos(a) - 1)
        p[MOVE] += 0.6 * (math.cos(a) - 1)
        p[MOVE + 2] += 1.3 * math.sin(a)
        for i, f in enumerate(FINGERS):
            at = FINGER_AT[f]
            w = math.sin(2 * a - i * 0.9) + math.sin(i * 0.9)
            p[at:at + 3] += np.array((5.0, 7.0, 5.0)) * w
        frames.append(p)
    return frames


def ripple(times):
    """Los dedos se cierran y se abren en cascada, del meñique al índice, jugando con la llama."""
    n = 44 * times // 2
    frames = []
    for k in range(n + 1):
        u = k / n
        env = math.sin(math.pi * u) ** 0.6 if 0 < u < 1 else 0.0
        p = HOLD.copy()
        for i, f in enumerate(FINGERS):
            at = FINGER_AT[f]
            w = max(0.0, math.sin(math.tau * times * u - (3 - i) * 0.85)) * env
            p[at:at + 3] += np.array((42.0, 44.0, 24.0)) * w
        p[ROLL] += 9 * env * math.sin(math.tau * times * u)
        p[THUMB_AT + 3] += 18 * env * max(0.0, math.sin(math.tau * times * u + 0.8))
        frames.append(p)
    return frames


def circle():
    """Molinete de muñeca, con los dedos barriendo el aire."""
    n = 34
    frames = []
    for k in range(n + 1):
        u = smooth(k / n)
        a = math.tau * u
        env = math.sin(math.pi * u)
        p = HOLD.copy()
        p[ROLL] += 62 * env * math.sin(a / 2)
        p[WRIST] += 34 * env * math.sin(a)
        p[LEAN] += 12 * math.sin(a)
        p[TILT] += 10 * (math.cos(a) - 1)
        p[MOVE] += 1.6 * math.sin(a)
        p[MOVE + 2] += 1.6 * (1 - math.cos(a))
        for i, f in enumerate(FINGERS):
            p[FINGER_AT[f]] += 26 * env * math.sin(a - i * 0.6)
        frames.append(p)
    return frames


def tense(p, k):
    """Dedos más abiertos y estirados que en `p`."""
    q = p.copy()
    for f, s in zip(FINGERS, (5, 1, -3, -7)):
        q[FINGER_AT[f]:FINGER_AT[f] + 3] *= 1 - 0.45 * k
        q[FINGER_AT[f] + 3] += s * k
    q[CUP] *= 1 - k
    return q


# nombre -> (poses, ¿bucle?)
CLIPS = {
    "rest": (breathe(REST, 80, 3.0, 2.5, 0.25), True),
    "hold": (breathe(HOLD, 72, 3.6, 3.0, 0.35), True),
    # De la mano caída a la llama: gira y los dedos se despliegan desde el meñique.
    "raise": (path(REST, (HOLD, 13, back, -0.45)), False),
    "lower": (path(HOLD, (REST, 12, smooth)), False),
    "cradle": (charging(48), True),
    # Tres lanzamientos distintos que se van turnando. El hechizo sale en el clic, así que la
    # anticipación son dos cuadros y el golpe llega enseguida.
    "cast_push": (path(HOLD, (PUSH_BACK, 2, out, 0), (PUSH, 3, out, 0.1), (tense(PUSH, 0.6), 4, smooth, 0),
                       (REST, 11, smooth)), False),
    "cast_point": (path(HOLD, (POINT_BACK, 2, out, 0), (POINT, 3, out, 0), (POINT, 5, smooth, 0),
                        (REST, 11, smooth)), False),
    "cast_slash": (path(HOLD, (BLADE_BACK, 2, out, 0), (BLADE, 4, out, 0), (BLADE, 3, smooth, 0),
                        (REST, 12, smooth)), False),
    # Soltar el combinado: recoge, empuja con las dos palmas, aguanta el retroceso y baja.
    "release": (shake(path(CRADLE, (PUSH_BACK, 2, out, 0), (PUSH, 3, out, 0), (tense(PUSH, 1.0), 9, smooth, 0),
                           (REST, 15, smooth)), 6, 15, 4.0), False),
    # Cambiar de elemento: chasquido de dedos.
    "snap": (path(HOLD, (SNAP_SET, 6, smooth, 0), (SNAP_SET, 2, smooth, 0), (SNAP, 2, out, 0), (SNAP, 4, smooth, 0),
                  (HOLD, 10, back, -0.4)), False),
    "grab": (path(HOLD, (REACH, 4, out), (CATCH, 3, into, 0.3), (CATCH, 4, smooth), (HOLD, 11, smooth, -0.4)), False),
    # Subir de nivel: aprieta el poder en el puño y estalla hacia arriba.
    "power": (shake(path(HOLD, (FIST_UP, 7, smooth), (FIST_UP, 11, smooth), (BURST, 3, out, 0), (tense(BURST, 0.4), 9, smooth),
                         (HOLD, 14, smooth, -0.4)), 6, 19, 5.0), False),
    # Gestos sueltos mientras sujeta la llama sin hacer nada.
    "idle_ripple": (ripple(3), False),
    "idle_circle": (circle(), False),
    "idle_show": (path(HOLD, (SHOW, 14, smooth), (tense(SHOW, 0.5), 12, smooth), (SHOW, 12, smooth), (FIST, 9, smooth, -0.4),
                       (FIST, 4, smooth), (HOLD, 14, back, -0.5)), False),
    "book": (breathe(BOOK, 72, 1.5, 1.0, 0.1), True),
}
assert all(len(p) == SIZE for clip, _ in CLIPS.values() for p in clip)
