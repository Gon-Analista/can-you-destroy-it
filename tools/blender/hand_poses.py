"""Poses de la mano izquierda (ángulos en grados) y conversión a huesos."""

import math

import numpy as np
from mathutils import Matrix, Vector

FINGERS = ("index", "middle", "ring", "pinky")


def pose(roll, tilt, lean, wrist, dev, index, middle, ring, pinky, thumb):
    """`roll`: 0 = palma a la cámara, 90 = palma hacia el centro, 180 = dorso. `tilt`: la mano se
    aleja. `wrist`: flexión hacia la palma. Dedos: (nudillo, media, punta, abrir
    hacia el pulgar). Pulgar:
    (oponer, abrir, nudillo, punta)."""
    return np.array([roll, tilt, lean, wrist, dev, *index, *middle, *ring, *pinky, *thumb], float)


POSES = {
    # Relajada: de perfil, dedos cayendo.
    "rest": pose(106, 14, 6, 12, 0, (20, 26, 14, 3), (28, 32, 18, 1), (36, 38, 20, -1),
                 (42, 40, 22, -4), (18, 0, 12, 14)),
    # Palma arriba acunando la llama.
    "hold": pose(24, 33, 10, -30, 37, (38, 40, 24, 4), (44, 44, 24, 1), (50, 46, 26, -2),
                 (56, 48, 26, -5), (-6, 22, -4, -4)),
    # Dedos en C: las dos palmas se miran alrededor del hechizo.
    "cradle": pose(88, 14, 15, 0, 0, (16, 36, 26, 7), (22, 40, 28, 2), (30, 42, 28, -3),
                   (38, 44, 30, -9), (22, 28, -6, 2)),
    # Empuje: dorso a la cámara, dedos muy abiertos.
    "cast": pose(178, 12, 4, -8, 0, (-4, 6, 4, 19), (-6, 6, 4, 4), (-4, 8, 4, -10),
                 (-2, 10, 6, -27), (-6, 24, -6, -10)),
    "fist": pose(134, 16, 4, 6, 0, (84, 104, 62, 0), (86, 104, 62, 0), (88, 104, 62, 0),
                 (90, 104, 62, 0), (58, -22, 34, 48)),
    # Dedos juntos en punta reuniendo poder.
    "gather": pose(98, 16, 6, 6, 0, (56, 30, 14, -6), (55, 27, 14, -1), (57, 31, 14, 5),
                   (61, 37, 16, 12), (52, -2, 6, 4)),
}


def _axis(d, toward):
    a = Vector(d).cross(Vector(toward))
    return a.normalized()


def _rot(axis, deg):
    return Matrix.Rotation(math.radians(deg), 3, axis)


def bone_rotations(p, ch):
    """Rotación de cada hueso respecto a su padre, en ejes de la pose de reposo."""
    x, y, z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
    out = {"arm": _rot(y, p[2]) @ _rot(x, -p[1]) @ _rot(z, p[0]),
           "hand": _rot(x, p[3]) @ _rot(y, p[4])}
    for i, f in enumerate(FINGERS):
        a = p[5 + i * 4: 9 + i * 4]
        d = ch[f][1] - ch[f][0]
        flex = _axis(d, (0, -1, 0))
        lean = math.degrees(math.atan2(d[0], d[2]))  # abrir = 0: dedos paralelos
        out[f"{f}_1"] = _rot(y, -a[3] - lean) @ _rot(flex, a[0])
        out[f"{f}_2"] = _rot(flex, a[1])
        out[f"{f}_3"] = _rot(flex, a[2])
    t = p[21:25]
    d = [ch["thumb"][i + 1] - ch["thumb"][i] for i in range(3)]
    bend = (0.80, -0.56, 0.2)
    out["thumb_1"] = _rot(_axis(d[0], (0.35, -1, 0)), t[0]) @ _rot(_axis(d[0], (-1, 0, 0)), t[1])
    out["thumb_2"] = _rot(_axis(d[1], bend), t[2])
    out["thumb_3"] = _rot(_axis(d[2], bend), t[3])
    return out


def apply(rig, p, ch):
    for name, r in bone_rotations(p, ch).items():
        pb = rig.pose.bones[name]
        b = pb.bone.matrix_local.to_3x3()
        q = (b.inverted() @ r @ b).to_quaternion()
        if pb.rotation_quaternion.dot(q) < 0:
            q.negate()
        pb.rotation_quaternion = q
