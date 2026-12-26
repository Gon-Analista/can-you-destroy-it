#!/usr/bin/env python3
"""Dibuja el cielo del Grimorio (game/ui/sky/): la nebulosa y las figuras de las constelaciones.

Uso:
    python3 tools/sky_art.py [--only nebula|figures|<nombre>] [--preview DIR] [--scale 1.0]

- `nebula.webp`: panorámica equirrectangular (sin costura) con la Vía Láctea y una nube del color
  de cada constelación en su sitio del cielo (el orden y los colores son los de `StarChart.PAGES`:
  si cambian allí, cambiarlos en PAGES_RING). Las estrellas nítidas no van aquí: las dibuja el
  juego (`SkyDome`).
- `figure_<nombre>.webp`: la figura mitológica de cada constelación como un grabado de luz, en un
  lienzo de 440x300 (las mismas unidades que `UpgradeNode.star_pos` y `StarChart.TRUNKS`), a
  SCALE puntos por unidad. Se esculpen en 3D en `sky_sculpt.py`; aquí sólo se les pone halo y
  polvo. Canales: R = trazo, G = cuerpo (volumen; por encima de 0,85, un destello:
  ojos y gemas), B = polvo de estrellas. El color lo pone el juego.

Deterministas: semillas fijas. Requiere numpy, scipy y Pillow.
"""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

import sky_sculpt

OUT = Path(__file__).resolve().parent.parent / "game" / "ui" / "sky"
W, H = 440, 300
SCALE = 3

# Color de la nube de cada constelación, en el orden del anillo (40 grados entre una y otra).
PAGES_RING = [
    ("mage", (0.95, 0.70, 0.30), (0.24, 0.30, 0.95)),
    ("phoenix", (1.00, 0.42, 0.12), (0.80, 0.10, 0.42)),
    ("stag", (0.40, 0.85, 1.00), (0.12, 0.32, 0.85)),
    ("serpent", (1.00, 0.86, 0.32), (0.36, 0.26, 0.95)),
    ("ship", (0.42, 1.00, 0.78), (0.05, 0.45, 0.62)),
    ("turtle", (0.88, 0.62, 0.30), (0.22, 0.46, 0.26)),
    ("eye", (0.80, 0.52, 1.00), (0.36, 0.14, 0.88)),
    ("heart", (1.00, 0.36, 0.72), (0.52, 0.06, 0.48)),
    ("owl", (0.62, 0.80, 1.00), (0.16, 0.40, 0.70)),
]


# --- Figuras --------------------------------------------------------------------------------

FIGURES = {
    "mage": sky_sculpt.mage, "phoenix": sky_sculpt.phoenix, "stag": sky_sculpt.stag,
    "serpent": sky_sculpt.serpent, "ship": sky_sculpt.ship, "turtle": sky_sculpt.turtle,
    "eye": sky_sculpt.eye, "heart": sky_sculpt.heart, "owl": sky_sculpt.owl,
}


def compose(line: np.ndarray, body: np.ndarray, sparks: np.ndarray, seed: int) -> np.ndarray:
    """Del trazo y el cuerpo de la escultura a los tres canales: suma el halo y el polvo."""
    s = SCALE
    glow = ndi.gaussian_filter(line, 2.2 * s) * 0.55 + ndi.gaussian_filter(line, 7 * s) * 0.45
    # Polvo: puntos sueltos, más juntos donde hay trazo.
    rng = np.random.default_rng(seed)
    dust = np.zeros_like(line)
    dens = np.clip(glow * 1.3, 0, 1)
    n = 16000
    ys = rng.integers(2, H * s - 3, n)
    xs = rng.integers(2, W * s - 3, n)
    keep = rng.random(n) < dens[ys, xs] ** 1.5 * 0.5
    for x, y in zip(xs[keep], ys[keep]):
        v = rng.random() ** 3 * 0.85 + 0.15
        dust[y, x] = max(dust[y, x], v)
        if v > 0.6:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                dust[y + dy, x + dx] = max(dust[y + dy, x + dx], v * 0.45)
    r = np.clip(line * 0.95 + glow * 0.22, 0, 1)
    return np.stack([r, np.maximum(np.clip(body * 1.5, 0, 0.8), sparks), dust], -1)


def save_figures(preview: Path | None, only: str) -> None:
    for i, (name, make) in enumerate(FIGURES.items()):
        if only and name != only:
            continue
        sculpture, fade = make()
        rgb = compose(*sculpture.render(fade), sculpture.sparks, seed=i + 1)
        # Se apaga hacia los bordes del lienzo: la textura no corta.
        yy, xx = np.mgrid[0:rgb.shape[0], 0:rgb.shape[1]].astype(np.float32)
        e = np.minimum.reduce([xx, yy, rgb.shape[1] - 1 - xx, rgb.shape[0] - 1 - yy]) / (6 * SCALE)
        rgb *= np.clip(e, 0, 1)[..., None]
        im = Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8))
        if preview:
            im.save(preview / f"figure_{name}.png")
        else:
            im.save(OUT / f"figure_{name}.webp", quality=88, method=4)
        print("figure", name)


# --- Nebulosa -------------------------------------------------------------------------------


def lattice(rng, n=32):
    return rng.random((n, n, n)).astype(np.float32)


def noise3(lat, p):
    """Ruido de valor suave y periódico en los puntos `p` (3 x N)."""
    q = p - np.floor(p)
    q = np.floor(p) + q * q * (3 - 2 * q)
    return ndi.map_coordinates(lat, q % lat.shape[0], order=1, mode="grid-wrap", prefilter=False)


def fbm(rng, p, octaves, gain=0.5):
    out = np.zeros(p.shape[1], np.float32)
    amp, total = 1.0, 0.0
    for _ in range(octaves):
        out += noise3(lattice(rng), p + rng.random(3)[:, None] * 32) * amp
        total += amp
        amp *= gain
        p = p * 2.03
    return out / total


def nebula(w: int) -> np.ndarray:
    h = w // 2
    rng = np.random.default_rng(20)
    lon = (np.arange(w, dtype=np.float32) + 0.5) / w * 2 * np.pi
    lat = np.pi / 2 - (np.arange(h, dtype=np.float32) + 0.5) / h * np.pi
    lo, la = np.meshgrid(lon, lat)
    d = np.stack([np.sin(lo) * np.cos(la), np.sin(la), np.cos(lo) * np.cos(la)]).reshape(3, -1)
    # Deformación del dominio: remolinos y filamentos en vez de manchas.
    warp = np.stack([fbm(rng, d * 2.2, 4) for _ in range(3)]) - 0.5
    q = d * 2.6 + warp * 2.6
    clouds = fbm(rng, q, 7, 0.55).reshape(h, w)
    fine = fbm(rng, q * 2.4 + warp * 1.5, 6, 0.58).reshape(h, w)
    ridge = 1 - np.abs(fbm(rng, q * 1.5 + 9, 6, 0.55).reshape(h, w) * 2 - 1)
    # Vía Láctea: una banda que ondula alrededor del anillo de constelaciones.
    mid = 0.10 * np.sin(lo * 2 + 0.6) + 0.07 * np.sin(lo * 5 + 2.0)
    band = np.exp(-(((la - mid) / 0.42) ** 2))
    wide = np.exp(-(((la - mid) / 0.95) ** 2))
    c1 = np.clip((clouds - 0.40) / 0.30, 0, 1)
    c2 = np.clip((fine - 0.42) / 0.30, 0, 1)
    fil = np.clip((ridge - 0.80) / 0.20, 0, 1) ** 1.6
    dark = np.clip((fbm(rng, q * 1.1 + 5, 6, 0.6).reshape(h, w) - 0.50) / 0.14, 0, 1)
    # Color de cada constelación según su sitio en el anillo.
    a = np.zeros((h, w, 3), np.float32)
    b = np.zeros_like(a)
    tot = np.zeros((h, w), np.float32)
    n = len(PAGES_RING)
    wob = (clouds - 0.5) * 0.9
    for i, (_name, ca, cb) in enumerate(PAGES_RING):
        dl = (lo + wob - i * 2 * np.pi / n + np.pi) % (2 * np.pi) - np.pi
        k = np.exp(-((dl / 0.36) ** 2)) + 1e-4
        a += k[..., None] * np.array(ca, np.float32)
        b += k[..., None] * np.array(cb, np.float32)
        tot += k
    a /= tot[..., None]
    b /= tot[..., None]
    base_top = np.array([0.010, 0.014, 0.050], np.float32)
    base_mid = np.array([0.030, 0.034, 0.115], np.float32)
    img = base_top + (base_mid - base_top) * wide[..., None]
    img = img + b * ((c1 * 0.30 + c1 * c2 * 0.32) * (0.25 + 0.75 * wide))[..., None]
    img = img + a * ((c1 ** 2 * c2 * 0.72 + fil * c1 * 0.38) * (0.12 + 0.88 * band))[..., None]
    core = c1 ** 2 * c2 ** 2 * band
    img = img + np.array([1.0, 0.92, 0.86], np.float32) * (core * 0.2)[..., None]
    img *= (1 - 0.72 * dark * (0.35 + 0.65 * band))[..., None]
    # Polvo de estrellas muy fino (las estrellas de verdad las pone el juego).
    grain = rng.random((h, w)).astype(np.float32)
    dust = np.clip((grain - 0.9965) / 0.0035, 0, 1) ** 2 * (0.25 + 0.75 * band)
    img += dust[..., None] * np.array([0.7, 0.8, 1.0], np.float32) * 0.6
    return np.clip(1 - np.exp(-img * 1.55), 0, 1)


def save_nebula(preview: Path | None, scale: float) -> None:
    img = nebula(int(4096 * scale))
    im = Image.fromarray((img ** (1 / 1.35) * 255 + 0.5).astype(np.uint8))
    im.save(preview / "nebula.png") if preview else im.save(OUT / "nebula.webp", quality=90, method=4)
    print("nebula", im.size)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--preview", type=Path)
    ap.add_argument("--scale", type=float, default=1.0)
    args = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    if args.only in ("", "nebula"):
        save_nebula(args.preview, args.scale)
    if args.only != "nebula":
        save_figures(args.preview, "" if args.only in ("", "figures") else args.only)


if __name__ == "__main__":
    main()
