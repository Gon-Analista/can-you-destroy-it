"""El Tragón: el bicho gordo que se come los cristales y le da su maná al Pilón.

    python tools/blender/glutton.py [--preview CARPETA] [--blend CARPETA]
-> game/pylon/models/glutton.glb

El frente es -Z y el origen está a ras del suelo. Es una bola blandita de una pieza, medio hámster:
Body (cuerpo, cabeza y mofletes; el juego le pone el pelaje por capas), Belly (esfera de radio 1: la
panza transparente y el hueco de la boca), Ear, Arm, Nose, Smile (la boca cerrada), Whiskers, Brow, Wink
(ojo contento), Tail, Cup (ventosa del trasero) y Hose (tubo al Pilón, en coordenadas del Pilón, con UV.x = recorrido 0..1). La boca y los ojos los pone
el juego sobre la cabeza, que es el elipsoide HEAD_C / HEAD_R. Las medidas son las de
`pylon/glutton_body.gd`, y el sitio y el giro del bicho, los de `core/world_layout.gd`.
"""

import argparse
import math
from pathlib import Path

import numpy as np
from forge import GOLD_GLOSS, hoop, lathe, rod
from kit import (
    ROOT,
    UP,
    bake_object,
    ball,
    bvh,
    dark,
    export,
    join,
    light,
    mix,
    new_scene,
    on_skin,
    preview,
    rgb,
    sculpt,
    shade,
    spline,
    sstep,
    tube,
)

OUT = ROOT / "game/pylon/models/glutton.glb"

FUR, FUR_D, FUR_L = rgb("#ffa86b"), rgb("#e07f63"), rgb("#ffcd9a")
CREAM, PINK, BLUSH = rgb("#fff1d8"), rgb("#ff9fb2"), rgb("#ff8d9c")
INK, STRIPE = rgb("#4a2438"), rgb("#b8604a")
BRONZE, GOLD, RUBBER = rgb("#b9822f"), rgb("#f0b93e"), rgb("#f27d92")

BELLY_C = np.array([0.0, 1.12, -0.72])
BELLY_R = np.array([1.5, 0.98, 1.42])
HEAD_C, HEAD_R = np.array([0.0, 2.95, -0.1]), np.array([1.78, 1.5, 1.66])
BASE_C, BASE_R = np.array([0.0, 1.45, 0.1]), np.array([2.05, 1.5, 1.92])
CUP = np.array([0.0, 1.02, 2.12])
# El mismo sitio que CHEEK en glutton_face.gdshaderinc (ahí se hincha).
CHEEK = np.array([0.96, 2.4, -1.12])
# WorldLayout.GLUTTON_LOCAL y GLUTTON_YAW_DEG.
AT = np.array([8.6, 0.0, 0.3])
YAW = -52.0


def lump():
    """Una pera gordita: cabeza sin cuello, culete y cuatro patas cortas."""
    parts = [
        ball(BASE_C, BASE_R, 20, 32),
        ball(HEAD_C, HEAD_R, 20, 32),
        ball((-0.66, 1.0, 1.5), (0.8, 0.84, 0.66), 12, 16),
        ball((0.66, 1.0, 1.5), (0.8, 0.84, 0.66), 12, 16),
    ]
    for s in (-1, 1):
        # Mofletes y almohadillas de los bigotes, de una pieza con la cara.
        parts.append(ball(CHEEK * (s, 1, 1), (0.62, 0.54, 0.52), 14, 20))
        parts.append(ball((0.23 * s, 2.76, -1.56), (0.3, 0.2, 0.26), 10, 16))
        parts.append(ball((1.12 * s, 0.24, -1.22), (0.5, 0.31, 0.5), 10, 16))
        for k in (-1, 0, 1):
            toe = (1.12 * s + 0.27 * k, 0.17, -1.64 + 0.07 * abs(k))
            parts.append(ball(toe, (0.16, 0.17, 0.18), 8, 12))
        parts.append(ball((1.45 * s, 0.3, 0.95), (0.6, 0.36, 0.68), 10, 16))
    return sculpt(parts, 0.045, 17000, 7, cut_floor=0.0)


def coat(g):
    """Pelo color miel, crema en la cara y alrededor de la panza."""
    x, y, z = g.v.T
    c = mix(FUR_D, FUR, sstep(-0.1, 1.1, y))
    c = mix(c, FUR_L, sstep(3.0, 4.4, y) * 0.7)
    q = np.linalg.norm((g.v - BELLY_C) / BELLY_R, axis=1)
    c = mix(c, CREAM, (1 - sstep(1.1, 1.24, q)) * sstep(0.5, -0.4, z))
    # Careta: el morro y dos medias lunas hacia los ojos.
    face = np.minimum(
        np.linalg.norm((g.v - (0, 2.45, -1.6)) / (1.2, 0.62, 0.9), axis=1),
        np.linalg.norm((g.v - (0, 3.0, -1.6)) / (0.42, 0.9, 0.9), axis=1),
    )
    c = mix(c, CREAM, (1 - sstep(0.86, 1.0, face)) * sstep(0.0, -0.7, z))
    # Lomo más tostado, con una raya que baja de la coronilla a la espalda.
    c = mix(c, FUR_D, sstep(0.5, 1.5, z) * sstep(1.2, 2.4, y) * 0.35)
    c = mix(c, STRIPE, (1 - sstep(0.1, 0.42, np.abs(x) + 0.05 * np.sin(y * 9.0))) * sstep(-0.2, 0.7, z) * sstep(1.9, 2.8, y) * 0.75)
    # Mofletes crema con colorete.
    ax = np.abs(x)
    d = np.linalg.norm((np.stack([ax, y, z], 1) - CHEEK) / (0.74, 0.62, 0.72), axis=1)
    c = mix(c, CREAM, (1 - sstep(0.8, 1.02, d)) * sstep(-0.35, -0.8, z))
    d = np.linalg.norm((np.stack([ax, y, z], 1) - (1.12, 2.5, -1.56)) / (0.36, 0.27, 0.5), axis=1)
    c = mix(c, BLUSH, (1 - sstep(0.35, 1.0, d)) * 0.85)
    # Calcetines crema.
    foot = (1 - sstep(0.3, 0.52, y)) * sstep(-1.15, -1.45, z) * sstep(0.45, 0.7, np.abs(x))
    return g.paint(mix(c, CREAM, foot))


def build(args):
    root = new_scene()
    body = coat(lump())
    tree = bvh(body)
    extra = []
    # Flequillo de mechones que bailan.
    for x, z, ln, lean in ((-0.24, -0.1, 0.3, -0.3), (-0.12, -0.2, 0.42, -0.16), (0.0, -0.12, 0.56, 0.05), (0.12, -0.22, 0.44, 0.2),
                           (0.24, -0.1, 0.3, 0.34), (0.02, 0.06, 0.4, -0.1)):
        q = np.array([x, 4.38, z])
        t = tube([q, q + (lean * 0.4, ln * 0.6, -0.04), q + (lean, ln, 0.06)], [0.13, 0.1, 0.02], 8, 9)
        extra.append(t.paint(mix(FUR_L, FUR, t.along), 0.0, t.along * 0.9))
    bake_object("Body", join([shade(body, [body], 0.7, 0.35)] + extra), root)

    # Oreja redonda con reborde y pelusilla dentro: origen en la base, se refleja en el juego.
    rim = [(math.cos(a) * 0.42, 0.36 + math.sin(a) * 0.43, -0.07) for a in np.linspace(-0.6, math.pi + 0.6, 15)]
    g = sculpt([ball((0, 0.34, 0.02), (0.46, 0.48, 0.13), 14, 24), tube(rim, [0.1] * 15, 40, 10)], 0.03, 2200, 4)
    k = np.linalg.norm((g.v - (0, 0.35, -0.1)) / (0.36, 0.38, 0.3), axis=1)
    pink = (1 - sstep(0.75, 1.0, k)) * sstep(0.0, -0.05, g.v[:, 2])
    ear = [g.paint(mix(FUR, mix(dark(PINK, 0.25), PINK, sstep(0.1, 0.6, g.v[:, 1])), pink))]
    for x, ln, lean in ((-0.16, 0.24, -0.1), (-0.05, 0.34, -0.03), (0.07, 0.3, 0.05), (0.18, 0.22, 0.12)):
        q = np.array([x, 0.02, -0.13])
        t = tube([q, q + (lean * 0.5, ln * 0.6, -0.07), q + (lean, ln, -0.03)], [0.06, 0.05, 0.01], 7, 7)
        ear.append(t.paint(mix(CREAM, FUR_L, t.along * 0.4), 0.0, t.along * 0.4))
    bake_object("Ear", join(ear), root)

    # Nariz y boquita cerrada, en su sitio de la cara (origen en el morro).
    nose = ball((0, 0, 0), (0.18, 0.125, 0.13), 14, 22)
    nose.v[:, 0] *= 1.0 + nose.v[:, 1] * 2.2
    bake_object("Nose", nose.paint(mix(PINK, light(PINK, 0.4), sstep(0.0, 0.1, nose.v[:, 1])), 0.8), root)
    lines = []
    for s in (-1, 1):
        pts = [(0.0, 2.76), (0.02 * s, 2.62), (0.14 * s, 2.52), (0.3 * s, 2.53), (0.4 * s, 2.64)]
        lines.append(tube([on_skin(tree, x, y, 0.012)[0] for x, y in pts], [0.034, 0.034, 0.034, 0.034, 0.02], 18, 8))
    bake_object("Smile", join(lines).paint(INK), root)
    # Bigotes: tres por lado, salen de las almohadillas y se mecen.
    lines = []
    for s in (-1, 1):
        for k, (y0, up, ln) in enumerate(((2.86, 0.2, 0.98), (2.78, 0.02, 1.1), (2.7, -0.17, 0.95))):
            q, _ = on_skin(tree, (0.4 - 0.03 * k) * s, y0, -0.01)
            t = tube([q, q + (ln * 0.5 * s, up * 0.7, -0.24), q + (ln * s, up - 0.1, -0.12)], [0.017, 0.013, 0.004], 9, 6)
            lines.append(t.paint(mix(INK, CREAM, sstep(0.0, 0.25, t.along)), 0.0, t.along * 1.3))
    bake_object("Whiskers", join(lines), root)
    # Ceja: un mechoncito, origen en el centro.
    t = tube([(-0.17, -0.03, 0.0), (-0.03, 0.05, -0.035), (0.17, 0.0, 0.0)], [0.02, 0.055, 0.015], 10, 9)
    bake_object("Brow", t.paint(STRIPE), root)
    # Ojo contento: un arquito "^", de radio 1.
    arc = [(math.cos(a), math.sin(a) * 0.85 - 0.3, 0.0) for a in np.linspace(0.12, math.pi - 0.12, 9)]
    bake_object("Wink", tube(arc, [0.08] + [0.17] * 7 + [0.08], 20, 8).paint(INK), root)

    # Colita de pompón.
    g = sculpt([ball((0, 0, 0), 0.4, 10, 14), ball((0.2, 0.16, 0.16), 0.25, 8, 12), ball((-0.2, 0.12, 0.18), 0.25, 8, 12)],
               0.05, 600, 3)
    bake_object("Tail", g.paint(mix(FUR_L, CREAM, sstep(-0.1, 0.25, g.v[:, 1]))), root)

    # Panza: elipsoide liso de radio 1 (el juego lo coloca, lo hincha y le da dos materiales).
    bake_object("Belly", ball((0, 0, 0), 1.0, 28, 48).paint((1, 1, 1), 1.0), root)

    # Bracito: origen en el hombro, manita con cuatro dedos y almohadillas. Se refleja en el juego.
    fingers = [ball((0.04 + x, y0, z0), (0.075, 0.075, 0.13), 8, 12)
               for x, y0, z0 in ((-0.19, -0.4, -0.7), (-0.065, -0.36, -0.79), (0.07, -0.36, -0.79), (0.2, -0.41, -0.69))]
    a = sculpt([tube([(0, 0, 0), (0.12, -0.2, -0.2), (0.06, -0.36, -0.46)], [0.36, 0.29, 0.22], 12, 16),
                ball((0.04, -0.4, -0.56), (0.25, 0.19, 0.21), 12, 16)] + fingers, 0.028, 3200, 4)
    a.paint(mix(FUR, CREAM, sstep(-0.34, -0.5, a.v[:, 2])))
    pads = [ball((0.04, -0.555, -0.56), (0.13, 0.05, 0.1), 8, 14)] + [ball((f.v[:, 0].mean(), -0.455, z), (0.045, 0.035, 0.05), 6, 10)
                                                                    for f, z in zip(fingers, (-0.72, -0.82, -0.82, -0.71))]
    bake_object("Arm", join([shade(a, [a], 0.3, 0.35)] + [p.paint(PINK, 0.4) for p in pads]), root)

    # Ventosa de goma con aro de bronce, pegada al trasero (eje +Z).
    cup = [
        lathe([(0.0, -0.32), (0.66, -0.34), (0.72, -0.27), (0.6, -0.12), (0.36, 0.06), (0.27, 0.22), (0.27, 0.34)], 28, RUBBER,
              CUP, (0, 0, 1), gloss=0.7),
        lathe([(0.27, 0.2), (0.36, 0.21), (0.38, 0.27), (0.36, 0.34), (0.27, 0.36)], 24, BRONZE, CUP, (0, 0, 1), gloss=GOLD_GLOSS),
        hoop(0.7, 0.04, dark(RUBBER, 0.3), CUP + (0, 0, -0.29), (0, 0, 1), 28, 6, 0.4),
    ]
    for k in range(6):
        an = math.tau * k / 6
        p = CUP + (math.cos(an) * 0.335, math.sin(an) * 0.335, 0.34)
        cup.append(rod(p, p + (0, 0, 0.04), 0.035, GOLD, 6, gloss=GOLD_GLOSS))
    bake_object("Cup", join(cup), root)

    # --- Tubo, en coordenadas del Pilón ---
    y = math.radians(YAW)
    turn = np.array([[math.cos(y), 0, math.sin(y)], [0, 1, 0], [-math.sin(y), 0, math.cos(y)]])
    start = turn @ (CUP + (0, 0, 0.3)) + AT
    back = turn @ np.array([0, 0, 1.0])
    path = [start, start + back * 0.35 + UP * -0.1, (5.1, 0.24, 2.3), (3.9, 0.24, 1.2), (2.75, 0.3, 0.75), (2.1, 0.75, 0.2), (2.05, 1.8, -0.25), (1.75, 3.0, -0.42), (1.0, 3.3, -0.24)]
    hose = tube(path, [0.2] * len(path), 72, 14)
    # Para `hose_length` de mana_hose.gdshader.
    print("Largo del tubo:", round(float(np.linalg.norm(np.diff(spline(np.array(path, float), 200), axis=0), axis=1).sum()), 2))
    hose.paint((1, 1, 1), 1.0, hose.along)
    bake_object("Hose", hose, root)
    # Aros del tubo y brida por donde entra en el vidrio.
    ctr = spline(np.array(path, float), 200)
    rings = []
    for k in (10, 40, 70, 100, 130, 164):
        d = ctr[k + 1] - ctr[k - 1]
        g = hoop(0.235, 0.035, BRONZE, ctr[k], d, 16, 7, GOLD_GLOSS)
        # Vaivén: los primeros suben con el tubo cuando salta (`lift` en mana_hose.gdshader).
        g.sway[:] = 1.0 - sstep(0.0, 0.3, k / 200)
        rings.append(g)
    d = np.array([1.0, 0, -0.24])
    rings.append(lathe([(0.24, 0.0), (0.4, 0.02), (0.42, 0.08), (0.36, 0.14), (0.26, 0.2), (0.24, 0.26)], 20, GOLD, d * 0.93 + UP * 3.3, d,
                       gloss=GOLD_GLOSS))
    bake_object("HoseRings", join(rings), root)

    export(OUT, args.blend)
    if args.preview:
        args.preview.mkdir(parents=True, exist_ok=True)
        preview(args.preview / "glutton.png", [], 3.8, (25, 100, 205), 0.5)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", type=Path)
    ap.add_argument("--blend", type=Path)
    build(ap.parse_args())
