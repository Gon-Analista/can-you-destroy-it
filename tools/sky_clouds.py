#!/usr/bin/env python3
"""Esculpe las nubes del valle y pinta la noche (game/world/sky/).

Uso:
    python3 tools/sky_clouds.py [--only clouds|night] [--nebula RUTA] [--preview DIR]

- `clouds_a.webp` y `clouds_b.webp` (4096x2048): cúmulos esculpidos como volúmenes (bolas que
  crecen sobre bolas) con la luz ya calculada desde seis lados, para que el juego los ilumine con
  el sol o la luna estén donde estén (`world/sky/clouds.gdshaderinc`).
    a: R = luz desde la derecha, G = desde arriba, B = desde la izquierda, alfa = cobertura.
    b: R = luz de frente (del lado del que mira), G = desde detrás, B = desde abajo.
  De arriba abajo: banco lejano (512 px), cúmulos medios (1024 px); los dos dan media vuelta al
  cielo y se repiten sin costura. Debajo, cuatro nubes sueltas de 1024x512 (`CrystalClouds`).
- `night_sky.webp` (2048x1024): panorámica equirrectangular con la nebulosa del Grimorio
  (`game/ui/sky/nebula.webp`, de tools/sky_art.py) más tenue y una Vía Láctea que cruza el valle.
  Alfa = Vía Láctea (ahí el juego pone más estrellas).

Deterministas: semillas fijas. Requiere numpy, scipy y Pillow.
"""
import argparse
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "game" / "world" / "sky"
WIDTH = 4096
FAR_H, MID_H, CARD_H = 512, 1024, 512
# Volumen de una nube: ancho, alto y fondo.
VX, VY, VZ = 640, 320, 224


# --- Nubes ----------------------------------------------------------------------------------


def noise3(rng, shape, cell):
    """Ruido suave en 3D (~N(0, 1)) con manchas de `cell` vóxeles."""
    small = rng.standard_normal([s // cell + 3 for s in shape]).astype(np.float32)
    big = ndi.zoom(small, [(s + cell) / (n - 1) for s, n in zip(shape, small.shape)], order=1)
    return big[: shape[0], : shape[1], : shape[2]]


def puffs(rng, tall, fill):
    """Bolas de una nube: una fila de grandes y, sobre cada una, otras más pequeñas."""
    out = []
    n = int(rng.integers(5, 8))
    half = VX * 0.5 * fill
    peak = rng.uniform(-0.35, 0.35)
    for i in range(n):
        u = (i + 0.5) / n * 2 - 1 + rng.uniform(-0.1, 0.1)
        env = np.exp(-(((u - peak) / 0.6) ** 2))
        r = VY * (0.12 + 0.17 * env) * rng.uniform(0.85, 1.1)
        x = VX / 2 + u * (half - r)
        out.append((x, r * 0.35, VZ / 2 + rng.uniform(-0.1, 0.1) * VZ, r))
        # Torre: bolas apiladas donde la nube sube.
        y = r * 0.35
        rr = r
        while rng.random() < env * tall and y + rr < VY * 0.72:
            y += rr * rng.uniform(0.65, 0.85)
            rr *= rng.uniform(0.74, 0.9)
            out.append((x + rng.uniform(-0.35, 0.35) * rr, y, VZ / 2 + rng.uniform(-0.2, 0.2) * rr, rr))
    level = out[:]
    # Las bolas madre, algo encogidas: mandan las pequeñas y no asoma ninguna calva lisa.
    out = [(x, y, z, r * 0.82) for x, y, z, r in out]
    for count, lo, hi in ((11, 0.32, 0.55), (8, 0.3, 0.5)):
        nxt = []
        for x, y, z, r in level:
            for _ in range(count):
                d = rng.standard_normal(3)
                d /= np.linalg.norm(d)
                d[1] = abs(d[1]) * 0.9 - 0.1
                q = r * rng.uniform(lo, hi)
                s = r * rng.uniform(0.75, 1.0)
                nxt.append((x + d[0] * s, y + d[1] * s, z + d[2] * s, q))
        out += nxt
        level = nxt
    return out


def cloud(seed, tall=0.75, fill=0.86):
    """Una nube: [alto, ancho, 7] premultiplicada (derecha, arriba, izq., frente, detrás, abajo, alfa)."""
    rng = np.random.default_rng(seed)
    sdf = np.full((VZ, VY, VX), -40.0, np.float32)
    base = VY * 0.06
    for x, y, z, r in puffs(rng, tall, fill):
        y += base
        m = r + 10
        lo = [max(0, int(c - m)) for c in (z, y, x)]
        hi = [min(s, int(c + m) + 1) for c, s in zip((z, y, x), sdf.shape)]
        if any(a >= b for a, b in zip(lo, hi)):
            continue
        g = np.ogrid[lo[0]:hi[0], lo[1]:hi[1], lo[2]:hi[2]]
        d = r - np.sqrt((g[0] - z) ** 2 + (g[1] - y) ** 2 + (g[2] - x) ** 2).astype(np.float32)
        box = sdf[lo[0]:hi[0], lo[1]:hi[1], lo[2]:hi[2]]
        np.maximum(box, d, out=box)
    # Bordes deshilachados y base casi plana.
    sdf += noise3(rng, sdf.shape, 14) * 2.6 + noise3(rng, sdf.shape, 6) * 1.7
    yy = np.arange(VY, dtype=np.float32)[None, :, None]
    sdf = np.minimum(sdf, (yy - base) * 0.28 + noise3(rng, sdf.shape, 20) * 2.6)
    ey = np.minimum(np.arange(VY), VY - 1 - np.arange(VY))[:, None]
    edge = np.minimum(ey, np.minimum(np.arange(VX), VX - 1 - np.arange(VX)))
    sdf = np.minimum(sdf, edge.astype(np.float32) * 0.6 - 1.0)
    dens = np.clip(sdf / 5.0, 0, 1)
    del sdf

    def reach(axis, flip):
        """Luz que llega a cada vóxel entrando por un lado (con algo de luz que rebota dentro)."""
        d = np.flip(dens, axis) if flip else dens
        tau = np.cumsum(d, axis=axis, dtype=np.float32)
        if flip:
            tau = np.flip(tau, axis)
        return 0.62 * np.exp(-tau * 0.075) + 0.38 * np.exp(-tau * 0.014)

    # Lo que se ve de cada vóxel desde delante (z = 0 es el lado del que mira).
    tau = np.cumsum(dens, axis=0, dtype=np.float32)
    see = np.exp(-(tau - dens) * 0.16) * (1 - np.exp(-dens * 0.16))
    out = np.zeros((VY, VX, 7), np.float32)
    for k, (axis, flip) in enumerate(((2, True), (1, True), (2, False), (0, False), (0, True), (1, False))):
        out[..., k] = (see * reach(axis, flip)).sum(0)
    out[..., 6] = see.sum(0)
    return out[::-1]


def paste(layer, img, cx, bottom, w, h):
    """Pone la nube encima de lo que hay (sin costura en horizontal)."""
    s = ndi.zoom(img, (h / img.shape[0], w / img.shape[1], 1), order=1) if w < img.shape[1] else (
        ndi.zoom(img, (h / img.shape[0], w / img.shape[1], 1), order=2))
    s = np.clip(s, 0, 1)
    y1 = layer.shape[0] - bottom
    y0 = max(0, y1 - s.shape[0])
    s = s[s.shape[0] - (y1 - y0):]
    xs = (np.arange(s.shape[1]) + int(cx) - s.shape[1] // 2) % layer.shape[1]
    layer[y0:y1, xs] = s + layer[y0:y1, xs] * (1 - s[..., 6:7])


def make_clouds(preview):
    talls = (0.9, 0.5, 0.8, 0.25, 0.7, 0.85, 0.4, 0.6)
    with Pool(4) as pool:
        lib = pool.starmap(cloud, [(100 + i, t) for i, t in enumerate(talls)])
    rng = np.random.default_rng(7)
    far = np.zeros((FAR_H, WIDTH, 7), np.float32)
    # Banco lejano: tres filas, de atrás (alta y pequeña) adelante.
    for row, (n, w0, w1, b) in enumerate(((13, 420, 760, 70), (12, 380, 640, 30), (15, 300, 520, 0))):
        for i in range(n):
            w = int(rng.uniform(w0, w1))
            h = int(w * rng.uniform(0.38, 0.5))
            img = lib[int(rng.integers(len(lib)))]
            if rng.random() < 0.5:
                img = flip(img)
            paste(far, img, (i + rng.uniform(-0.35, 0.35)) * WIDTH / n + row * 90, b, w, h)
    mid = np.zeros((MID_H, WIDTH, 7), np.float32)
    # Cúmulos medios: pocos y con aire entre medias; los altos, más anchos (la proyección los estrecha).
    for cx, b, w, k in (
        (420, 470, 860, 5), (1180, 180, 640, 1), (1720, 560, 620, 3), (2330, 250, 1040, 0),
        (3020, 610, 700, 6), (3380, 150, 560, 7), (3830, 330, 660, 4), (820, 90, 420, 3),
        (2760, 90, 460, 6), (2000, 100, 380, 1),
    ):
        paste(mid, lib[k], cx, b, w, int(w * 0.46))
    cards = np.zeros((CARD_H, WIDTH, 7), np.float32)
    for i, k in enumerate((0, 2, 4, 6)):
        paste(cards, lib[k], 512 + 1024 * i, 4, 1000, 500)
    full = np.concatenate([far, mid, cards])
    a = np.maximum(full[..., 6:7], 1e-4)
    light = np.clip(full[..., :6] / a, 0, 1)
    # Fuera de las nubes, la luz del borde: así el filtrado no mete un cerco oscuro.
    solid = full[..., 6] > 0.02
    idx = ndi.distance_transform_edt(~solid, return_distances=False, return_indices=True)
    light = light[idx[0], idx[1]]
    alpha = np.clip(full[..., 6:7], 0, 1)
    save(np.concatenate([light[..., :3], alpha], -1), "clouds_a.webp")
    save(light[..., 3:6], "clouds_b.webp")
    if preview:
        r, t, left, f, b, _ = np.moveaxis(light, -1, 0)
        lit = np.clip(0.5 * t + 0.35 * left + 0.35 * f, 0, 1)[..., None]
        c = (1 - lit) * np.array([0.42, 0.47, 0.72]) + lit * np.array([1.0, 0.98, 0.94])
        c = c * alpha + np.array([0.25, 0.42, 0.75]) * (1 - alpha)
        Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).save(preview / "clouds.png")


def flip(img):
    f = img[:, ::-1].copy()
    f[..., [0, 2]] = f[..., [2, 0]]
    return f


# --- Noche ----------------------------------------------------------------------------------


def fbm_dir(rng, d, octaves, freq):
    """fbm sobre la esfera (sin costuras ni polos): ruido 3D muestreado en la dirección."""
    out = np.zeros(d.shape[:2], np.float32)
    amp = 0.5
    for _ in range(octaves):
        n = 64
        vol = rng.random((n, n, n)).astype(np.float32)
        p = (d * freq + 100.0) % n
        out += amp * ndi.map_coordinates(vol, np.moveaxis(p, -1, 0), order=1, mode="grid-wrap")
        amp *= 0.5
        freq *= 2.1
    return out / (1 - 0.5**octaves)


def make_night(nebula, preview):
    w, h = 2048, 1024
    rng = np.random.default_rng(31)
    neb = Image.open(nebula).convert("RGB").resize((w, h), Image.LANCZOS)
    neb = (np.asarray(neb, np.float32) / 255) ** 2.2
    # Misma orientación que el Grimorio: u = -atan(x, z) / TAU, v = 0,5 - asin(y) / PI.
    az = -(np.arange(w) + 0.5) / w * 2 * np.pi
    el = (0.5 - (np.arange(h) + 0.5) / h) * np.pi
    az, el = np.meshgrid(az, el)
    d = np.stack([np.sin(az) * np.cos(el), np.sin(el), np.cos(az) * np.cos(el)], -1).astype(np.float32)
    # Vía Láctea: un arco inclinado que sale tras el castillo y pasa alto sobre el valle.
    pole = np.array([0.72, 0.42, 0.55])
    pole /= np.linalg.norm(pole)
    core = np.array([-0.55, 0.28, -0.6])
    core -= pole * (core @ pole)
    core /= np.linalg.norm(core)
    warp = fbm_dir(rng, d, 4, 3.0) - 0.5
    lat = d @ pole + warp * 0.16
    bulge = np.clip(d @ core, 0, 1) ** 2
    width = 0.13 + 0.1 * bulge
    band = np.exp(-((lat / width) ** 2))
    clumps = np.clip(fbm_dir(rng, d, 7, 6.0) * 2.9 - 1.0, 0, 1)
    ridge = 1 - np.abs(fbm_dir(rng, d, 6, 4.0) * 2 - 1) * 3.2
    rift = np.clip(ridge, 0, 1) * np.exp(-(((lat + 0.015) / (width * 0.55)) ** 2))
    milk = band * (0.22 + 1.1 * clumps) * (1 - 0.82 * rift)
    warm = (np.exp(-((lat / (width * 0.6)) ** 2)) * bulge)[..., None]
    tint = np.array([0.30, 0.40, 0.95]) * (1 - warm) + np.array([1.0, 0.64, 0.80]) * warm
    glow = milk[..., None] * tint * (0.24 + 0.28 * bulge[..., None])
    # La nebulosa asoma sobre todo a lo largo de la Vía Láctea; el resto del cielo queda hondo.
    lum = neb @ np.array([0.3, 0.5, 0.2])
    cloudy = neb * np.clip(lum * 9 - 0.12, 0, 1)[..., None]
    rgb = cloudy * (0.5 + 1.1 * band[..., None]) * (1 - 0.5 * rift[..., None]) + glow
    rgb = np.clip(rgb, 0, 1) ** (1 / 2.2)
    out = np.concatenate([rgb, np.clip(milk, 0, 1)[..., None]], -1)
    save(out, "night_sky.webp", 90)
    if preview:
        Image.fromarray((rgb * 255).astype(np.uint8)).save(preview / "night.png")


def save(arr, name, quality=93):
    OUT.mkdir(parents=True, exist_ok=True)
    img = Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8))
    img.save(OUT / name, quality=quality, method=6, exact=True)
    print(name, img.size, (OUT / name).stat().st_size // 1024, "KB")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--only", choices=("clouds", "night"))
    ap.add_argument("--nebula", type=Path, default=ROOT / "game/ui/sky/nebula.webp")
    ap.add_argument("--preview", type=Path)
    args = ap.parse_args()
    if args.preview:
        args.preview.mkdir(parents=True, exist_ok=True)
    if args.only != "night":
        make_clouds(args.preview)
    if args.only != "clouds":
        make_night(args.nebula, args.preview)


if __name__ == "__main__":
    main()
