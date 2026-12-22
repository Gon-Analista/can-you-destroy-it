"""Poses de la mano izquierda (grados) y conversión a giros de los huesos."""

import math

import numpy as np
from mathutils import Matrix, Vector

FINGERS = ("index", "middle", "ring", "pinky")
# Posición de cada dato en el vector de una pose.
ROLL, TILT, LEAN, WRIST, DEV = range(5)
FINGER_AT = {f: 5 + 4 * i for i, f in enumerate(FINGERS)}
THUMB_AT = 21
CUP = 25
MOVE = 26
SIZE = 29
# Lo que aguanta una muñeca y una mano de verdad: pasarse de aquí es lo que las deformaba.
LIMITS = {WRIST: (-50, 55), DEV: (-18, 24), CUP: (0, 1)}
for _at in FINGER_AT.values():
    LIMITS |= {_at: (-22, 88), _at + 1: (-4, 112), _at + 2: (-6, 76), _at + 3: (-22, 22)}
LIMITS |= {THUMB_AT: (-14, 52), THUMB_AT + 1: (-22, 34), THUMB_AT + 2: (-18, 58), THUMB_AT + 3: (-22, 76)}


def pose(roll=0, tilt=0, lean=0, wrist=0, dev=0, index=(8, 12, 6, 2), middle=(10, 14, 8, 0),
         ring=(12, 16, 9, -1), pinky=(14, 18, 10, -4), thumb=(8, 4, 4, 6), cup=0.0, move=(0, 0, 0)):
    """`roll`: 0 = palma al jugador, 90 = palma hacia el centro, 180 = dorso. `tilt`: el brazo se
    aleja. `lean`: se inclina hacia el centro. `wrist`: flexión hacia la palma. `dev`: hacia el
    meñique. Dedos: (nudillo, media, punta, abrir hacia el pulgar). Pulgar: (oponer, abrir, nudillo,
    punta). `cup`: ahuecar la palma, 0..1. `move`: centímetros (derecha, fondo, arriba)."""
    return np.array([roll, tilt, lean, wrist, dev, *index, *middle, *ring, *pinky, *thumb, cup, *move],
                    float)


def clamp(p):
    q = p.copy()
    for i, (lo, hi) in LIMITS.items():
        q[i] = min(max(q[i], lo), hi)
    return q


def _rot(axis, deg):
    return Matrix.Rotation(math.radians(deg), 3, axis)


def _axis(d, toward):
    return Vector(d).cross(Vector(toward)).normalized()


def bone_rotations(p, j):
    """Giro de cada hueso respecto a su padre, en ejes de la pose de reposo."""
    x, y, z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
    out = {"arm": _rot(y, p[LEAN]) @ _rot(x, -p[TILT]) @ _rot(z, p[ROLL]),
           "hand": _rot(x, p[WRIST]) @ _rot(y, p[DEV])}
    for i, f in enumerate(FINGERS):
        a = p[FINGER_AT[f]:FINGER_AT[f] + 4]
        pts = j[f]
        d = [pts[k + 1] - pts[k] for k in range(4)]
        lean = math.degrees(math.atan2(d[1].x, d[1].z))
        # Al cerrar el puño los dedos convergen: la apertura se pierde con la flexión.
        spread = a[3] * math.cos(math.radians(min(max(a[0], 0), 85))) - lean
        # Metacarpos: anular y meñique se adelantan al ahuecar la palma.
        out[f"{f}_0"] = _rot(_axis(d[0], (0.25, -1, 0)), p[CUP] * (0, 3, 9, 16)[i])
        out[f"{f}_1"] = _rot(y, -spread - 2 * lean) @ _rot(_axis(d[1], (0, -1, 0)), a[0])
        out[f"{f}_2"] = _rot(_axis(d[2], (0, -1, 0)), a[1])
        out[f"{f}_3"] = _rot(_axis(d[3], (0, -1, 0)), a[2])
    t = p[THUMB_AT:THUMB_AT + 4]
    d = [j["thumb"][k + 1] - j["thumb"][k] for k in range(3)]
    bend = Vector((0.86, -0.42, 0.25))
    out["thumb_1"] = _rot(_axis(d[0], (0.55, -1, 0.1)), t[0]) @ _rot(_axis(d[0], (-1, 0.1, 0)), t[1])
    out["thumb_2"] = _rot(_axis(d[1], bend), t[2])
    out["thumb_3"] = _rot(_axis(d[2], bend), t[3])
    return out


def apply(rig, p, j, sleeve=(0.0, 0.0)):
    """Pone la pose `p` en el esqueleto. `sleeve`: vaivén de la manga (grados en X e Y)."""
    rots = bone_rotations(clamp(p), j)
    rots["sleeve"] = _rot(Vector((1, 0, 0)), sleeve[0]) @ _rot(Vector((0, 1, 0)), sleeve[1])
    for name, r in rots.items():
        pb = rig.pose.bones[name]
        b = pb.bone.matrix_local.to_3x3()
        q = (b.inverted() @ r @ b).to_quaternion()
        if pb.rotation_quaternion.dot(q) < 0:
            q.negate()
        pb.rotation_quaternion = q
    root = rig.pose.bones["root"]
    root.location = root.bone.matrix_local.to_3x3().inverted() @ (Vector(p[MOVE:MOVE + 3]) * 0.01)
