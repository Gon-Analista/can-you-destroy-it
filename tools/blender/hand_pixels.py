"""Del render de Blender a pixel art: paleta fija, sombra en bandas, contornos y normal map."""

import numpy as np
import OpenEXR

FRAME = 192
SS = 4
SKIN = np.array([(253, 179, 140), (240, 146, 106), (202, 80, 50)], np.uint8)
SKIN_HI = (255, 205, 168)
SKIN_LINE = (117, 7, 13)
SKIN_FOLD = (186, 46, 38)
GOLD = np.array([(245, 178, 24), (226, 148, 22), (173, 98, 11), (104, 52, 7)], np.uint8)
GOLD_HI = (255, 236, 150)
GEM = np.array([(47, 151, 227), (21, 93, 162)], np.uint8)
GEM_HI = (190, 232, 255)
SLEEVE = (61, 2, 46)
INK = (6, 4, 3)


def load(path):
    # Blender guarda cada pasada en una parte del EXR.
    ch = {}
    for part in OpenEXR.File(str(path), separate_channels=True).parts:
        ch.update(part.channels)

    def get(layer, comps):
        cols = []
        for c in comps:
            key = next(k for k in ch if k.endswith(f"{layer}.{c}"))
            cols.append(ch[key].pixels)
        return np.stack(cols, -1).astype(np.float32)

    return {"light": get("Combined", "R")[..., 0], "alpha": get("Combined", "A")[..., 0],
            "depth": get("Depth", "Z" if any(k.endswith("Depth.Z") for k in ch) else "V")[..., 0],
            "normal": get("Normal", "XYZ"), "ids": get("ids", "R")[..., 0], "paint": get("paint", "RGB")}


def blocks(a):
    return a.reshape(FRAME, SS, FRAME, SS, *a.shape[2:]).swapaxes(1, 2).reshape(
        FRAME, FRAME, SS * SS, *a.shape[2:])


def shift(a, dy, dx, fill):
    out = np.full_like(a, fill)
    h, w = a.shape[:2]
    out[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = \
        a[max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)]
    return out


def pixelize(r):
    """Devuelve (RGBA, normal RGB) de 192x192."""
    solid = r["alpha"] > 0.5
    mat = np.where(solid, np.rint(r["ids"] * 4), 0).astype(int)
    b_mat = blocks(mat)
    counts = np.stack([(b_mat == k).sum(-1) for k in range(5)], -1)
    opaque = counts[..., 1:].sum(-1) >= SS * SS // 2
    m = np.where(opaque, counts[..., 1:].argmax(-1) + 1, 0)
    same = b_mat == m[..., None]
    n_same = np.maximum(same.sum(-1), 1)

    def mean(a):
        b = blocks(a)
        k = same if b.ndim == 3 else same[..., None]
        return (b * k).sum(2) / (n_same if b.ndim == 3 else n_same[..., None])

    light = mean(r["light"])
    crease = mean(r["paint"][..., 1])
    nail = mean(r["paint"][..., 2])
    normal = mean(r["normal"])
    depth = mean(np.where(solid, r["depth"], 0))
    b_part = blocks(np.rint(r["paint"][..., 0] * 8).astype(int))
    part = np.stack([((b_part == k) & same).sum(-1) for k in range(6)], -1).argmax(-1)

    rgb = np.zeros((FRAME, FRAME, 3), np.uint8)
    skin, gold, gem, cloth = (m == k for k in (1, 2, 3, 4))
    band = np.digitize(-light, (-0.46, -0.20))
    rgb[skin] = SKIN[band][skin]
    rgb[skin & (light > 1.03)] = SKIN_HI
    nails = skin & (nail > 0.45)
    rgb[nails & (band == 0)] = SKIN_HI
    rgb[skin & (crease > 0.42)] = SKIN[2]
    rgb[skin & (crease > 0.30) & (crease <= 0.42) & (band == 0)] = SKIN[1]
    rgb[skin & (crease > 0.42) & (band == 2)] = SKIN_FOLD
    # Borde de la uña.
    around = np.zeros_like(nails)
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        around |= shift(nails, dy, dx, False)
    rgb[around & ~nails & skin] = SKIN[1]

    g = np.digitize(-light, (-0.62, -0.38, -0.16))
    rgb[gold] = GOLD[g][gold]
    rgb[gold & (light > 1.02)] = GOLD_HI
    rgb[gem] = GEM[(light < 0.55).astype(int)][gem]
    rgb[gem & (light > 0.94)] = GEM_HI
    rgb[cloth] = SLEEVE
    rgb[cloth & ((crease > 0.5) | (light < 0.20))] = INK

    # Contorno: por fuera y donde una parte tapa a otra (la línea cae en la de detrás).
    line = np.zeros_like(opaque)
    outer = np.zeros_like(opaque)
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        o2, d2, p2, m2 = (shift(a, dy, dx, 0) for a in (opaque, depth, part, m))
        if dy != -1:
            outer |= opaque & ~o2
        else:
            edge = np.ones_like(opaque)
            edge[-1] = False  # el borde de abajo del cuadro no es contorno
            outer |= opaque & ~o2 & edge
        behind = opaque & o2 & (depth > d2 + 0.6)
        fingers = (part != p2) & (part > 0) & (p2 > 0) & skin & (m2 == 1)
        line |= behind & (fingers | (depth > d2 + 7.0) | (m != m2))
    outer[:, 0] = outer[:, -1] = False
    rgb[line & skin] = SKIN_FOLD
    rgb[line & ~skin] = INK
    rgb[outer & skin] = SKIN_FOLD
    rgb[outer & skin & (band > 0)] = SKIN_LINE
    rgb[outer & (gold | gem | cloth)] = INK

    # Quita píxeles sueltos de sombra o de luz en la piel.
    flat = skin & ~line & ~outer & (crease < 0.3) & ~nails
    key = rgb.astype(int) @ np.array((65536, 256, 1))
    nb = np.stack([shift(key, dy, dx, -1) for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1))], -1)
    lone = flat & ~(nb == key[..., None]).any(-1) & (nb[..., 0] == nb[..., 1])
    rgb[lone] = shift(rgb, 1, 0, 0)[lone]

    # Normal en ejes de cámara (mira hacia +Y): X derecha, Y arriba, Z hacia el jugador.
    cam = np.stack([normal[..., 0], normal[..., 2], -normal[..., 1]], -1)
    cam /= np.maximum(np.linalg.norm(cam, axis=-1, keepdims=True), 1e-4)
    cam[~opaque] = (0, 0, 1)
    nrm = np.rint(cam * 127.5 + 127.5).clip(0, 255).astype(np.uint8)
    return np.dstack([rgb, np.where(opaque, 255, 0).astype(np.uint8)]), nrm
