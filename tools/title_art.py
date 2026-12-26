#!/usr/bin/env python3
"""Arte del inicio en pixel art: fondo del título por capas, logotipo, icono y arranque.

    python3 tools/blender/title_scene.py   # dibuja las capas en art_source/title/ (~15 s)
    python3 tools/title_art.py [--preview RUTA.png]

Salida:
  game/title/title_sky.png     cielo del anochecer, con las nubes y las estrellas del juego.
  game/title/title_world.png   montañas, castillo, Cristal Madre y bosque.
  game/title/title_front.png   la loma con el aprendiz.
  game/title/title_logo.png    las piezas del logotipo; dónde va cada una, en title_logo_pieces.gd.
  game/title/title_button.png  botón del menú: normal, elegido y pulsado, en vertical (`TitleScreen`).
  game/branding/               icon.png (256 px), icon.ico (16 a 256 px) y splash.png (1280x720).

Las capas miden 656x376: 8 px de margen por lado para moverse con el ratón. El logotipo son letras
talladas (Skranji Bold, OFL) con la luz arriba a la izquierda. Requiere numpy, scipy y Pillow.
"""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as ndi

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art_source" / "title"
SKY = ROOT / "game" / "world" / "sky"
TITLE = ROOT / "game" / "title"
BRANDING = ROOT / "game" / "branding"
FONT = SRC / "Skranji-Bold.ttf"
PAD = 8
W, H = 640 + PAD * 2, 360 + PAD * 2
SS = 8  # el logotipo se talla a 8x y se reduce
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 - 0.47


def rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i : i + 2], 16) for i in (0, 2, 4)], float) / 255


def ramp(stops, t):
    """Color entre paradas (posición, color)."""
    ps = [p for p, _ in stops]
    cs = np.array([rgb(c) for _, c in stops])
    return np.stack([np.interp(t, ps, cs[:, k]) for k in range(3)], -1)


def over(dst, src, a):
    return dst * (1 - a[..., None]) + src * a[..., None]


def screen(dst, col, a):
    return 1 - (1 - dst) * (1 - np.asarray(col) * a[..., None])


def halve(path):
    """Capa de Blender a la mitad, con el alfa ya decidido (0 o 1)."""
    im = np.asarray(Image.open(path), float) / 255
    h, w = im.shape[0] // 2, im.shape[1] // 2
    pre = np.dstack([im[..., :3] * im[..., 3:], im[..., 3]]).reshape(h, 2, w, 2, 4).mean((1, 3))
    a = pre[..., 3]
    return pre[..., :3] / np.maximum(a, 1e-4)[..., None], a > 0.5


def quantize(img, colors, dither=0.035):
    """Paleta limitada con un tramado ordenado suave."""
    h, w = img.shape[:2]
    d = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w, None] * dither
    u8 = lambda x: Image.fromarray((np.clip(x, 0, 1) * 255).astype(np.uint8))
    pal = u8(img).quantize(colors, method=Image.Quantize.MEDIANCUT, kmeans=3)
    return np.asarray(u8(img + d).quantize(palette=pal, dither=0).convert("RGB"), float) / 255


def save(path, col, alpha=None):
    a = (np.clip(col, 0, 1) * 255).round().astype(np.uint8)
    if alpha is not None:
        a = np.dstack([a * (alpha[..., None] > 0), (alpha * 255).astype(np.uint8)])
    Image.fromarray(a).save(path)


# --- Fondo -----------------------------------------------------------------------------------

CRYSTAL = (486, 150)  # centro del resplandor, en la capa


def paint_sky():
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    t = yy / 235.0
    col = ramp([(0, "#17164a"), (0.28, "#33308a"), (0.55, "#7446a8"), (0.78, "#d0689e"),
                (0.95, "#ffa27c"), (1.05, "#ffd08a")], t)
    # Estrellas y nebulosa del propio juego, sólo arriba.
    night = np.asarray(Image.open(SKY / "night_sky.webp").convert("RGB").crop((300, 250, 300 + W, 250 + H)),
                       float) / 255
    col = screen(col, night * 1.1, np.clip(1 - t * 1.25, 0, 1))
    rng = np.random.default_rng(5)
    for _ in range(170):
        x, y = rng.integers(0, W), int(rng.random() ** 1.6 * 170)
        k = rng.uniform(0.35, 1.0) * (1 - y / 190)
        col[y, x] = col[y, x] * (1 - k) + k
    # El resplandor del cristal detrás de las nubes.
    d = np.hypot((xx - CRYSTAL[0]) / 1.15, yy - CRYSTAL[1])
    col = screen(col, rgb("#69c8ff"), 0.75 * np.exp(-((d / 125) ** 2)))
    # Nubes esculpidas del juego: luz cálida desde la izquierda y abajo, fría desde el cristal.
    a = np.asarray(Image.open(SKY / "clouds_a.webp"), float) / 255
    b = np.asarray(Image.open(SKY / "clouds_b.webp").convert("RGB"), float) / 255
    for x0, y0, cw, ch, top, height, strength in [
        (200, 0, 1800, 512, 118, 118, 0.85), (2300, 512, 1900, 1024, 6, 215, 0.95),
    ]:
        box = (x0, y0, min(x0 + cw, 4096), y0 + ch)
        fit = lambda m: np.asarray(
            Image.fromarray((m * 255).astype(np.uint8)).crop(box).resize((W, height), Image.BOX), float) / 255
        la, lb = fit(a), fit(b)
        s = slice(top, top + height)
        ty = t[s]
        near = np.exp(-((d[s] / 170) ** 2))[..., None]
        shade = ramp([(0, "#2c2a78"), (0.5, "#5a3a98"), (0.9, "#a8568f")], ty)
        lit = ramp([(0, "#8f6fd0"), (0.45, "#f08fb4"), (0.9, "#ffc48c")], ty)
        c = shade + (lit - shade) * np.clip(la[..., 2:3] * 0.9 + lb[..., 2:3] * 0.5, 0, 1)
        side = np.where(xx[s] < CRYSTAL[0], la[..., 0], la[..., 2])[..., None]
        c = c + (rgb("#bff2ff") - c) * near * np.clip(side * 0.9 + lb[..., 1:2] * 0.3, 0, 1)
        col[s] = over(col[s], c, np.clip((la[..., 3] - 0.25) * 2.2, 0, 1) * strength)
    # Rayos que salen del cristal.
    ang = np.arctan2(yy - CRYSTAL[1], xx - CRYSTAL[0])
    rays = np.clip(np.sin(ang * 11 + 0.6) + 0.6 * np.sin(ang * 23 + 2.0), 0, None)
    col = screen(col, rgb("#a8ecff"), 0.16 * rays * np.exp(-((d / 230) ** 2)))
    return quantize(col, 80, 0.036)


def paint_world():
    col, solid = halve(SRC / "world.png")
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    # Bruma en el valle y luz del cristal sobre lo que lo rodea.
    lum = col @ np.array([0.3, 0.59, 0.11])
    haze = np.exp(-(((yy - 250) / 17) ** 2)) * (0.34 + 0.1 * np.sin(xx * 0.045 + 1.0))
    col = over(col, np.broadcast_to(rgb("#b79af0"), col.shape), np.clip(haze, 0, 1))
    d = np.hypot((xx - CRYSTAL[0]) / 1.6, (yy - 262) / 0.7)
    col = screen(col, rgb("#c07aff"), 0.3 * np.exp(-((d / 62) ** 2)))
    d = np.hypot((xx - CRYSTAL[0]), (yy - 160))
    col = screen(col, rgb("#5fc4ff"), 0.22 * np.exp(-((d / 130) ** 2)) * (lum < 0.75))
    # Ventanas encendidas en la aldea y en el castillo.
    rng = np.random.default_rng(3)
    red = (col[..., 0] > col[..., 1] * 1.45) & (col[..., 0] > 0.3) & (yy > 262) & (yy < 300) & solid
    ys, xs = np.nonzero(ndi.binary_erosion(red, iterations=1))
    for i in rng.permutation(len(ys))[:15]:
        y, x = ys[i] + 3, xs[i]
        if solid[y, x]:
            col[y : y + 2, x] = rgb("#ffd36a")
    for x, y in [(321, 168), (328, 176), (327, 160), (312, 178), (341, 177), (331, 183)]:
        col[y : y + 2, x] = rgb("#ffd36a")
    return quantize(np.where(solid[..., None], col, 0), 96), solid


def paint_front():
    col, solid = halve(SRC / "front.png")
    yy, _ = np.mgrid[0:H, 0:W].astype(float)
    col = col * (1 - 0.45 * np.clip((yy - 322) / 50, 0, 1))[..., None]
    col = quantize(np.where(solid[..., None], col, 0), 80)
    # Contorno oscuro de 1 px donde la loma tapa el valle.
    rim = solid & ~ndi.binary_erosion(solid, border_value=1)
    col[rim] = col[rim] * 0.35 + rgb("#1a1440") * 0.65
    return col, solid


# --- Logotipo --------------------------------------------------------------------------------

GOLD = [(0, "#7a2f2a"), (0.22, "#b8562c"), (0.42, "#e8902f"), (0.62, "#ffc046"), (0.8, "#ffe184"),
        (1, "#fff8d8")]
ICE = [(0, "#2b2f86"), (0.25, "#3a6cc0"), (0.45, "#58a9dc"), (0.65, "#96def0"), (0.83, "#d3f8ff"),
       (1, "#ffffff")]
INK = "#170f38"


def glyph(ch, size):
    f = ImageFont.truetype(str(FONT), size * SS)
    x0, y0, x1, y1 = f.getbbox(ch)
    m = Image.new("L", (x1 - x0 + 8 * SS, f.getmetrics()[0] + 12 * SS))
    ImageDraw.Draw(m).text((4 * SS - x0, 4 * SS), ch, font=f, fill=255)
    return np.asarray(m) > 127, f.getlength(ch) / SS


def cracks(mask, rng, n):
    """Grietas quebradas que entran desde el borde de la letra."""
    im = Image.new("L", mask.shape[::-1])
    d = ImageDraw.Draw(im)
    ys, xs = np.nonzero(mask & ~ndi.binary_erosion(mask, iterations=3))
    cy, cx = ndi.center_of_mass(mask)
    for _ in range(n):
        i = rng.integers(len(ys))
        p = np.array([xs[i], ys[i]], float)
        a = np.arctan2(cy - p[1], cx - p[0]) + rng.uniform(-0.5, 0.5)
        for k in range(5):
            a += rng.uniform(-0.8, 0.8)
            q = p + np.array([np.cos(a), np.sin(a)]) * SS * rng.uniform(2, 4.5)
            d.line([*p, *q], fill=255, width=max(2, int(SS * (1.5 - 0.2 * k))))
            p = q
    return np.asarray(im) > 0


def carve(mask, stops, bevel, extrude, rng=None, n_cracks=0, facets=False):
    """Letra tallada: caras en bisel con luz de arriba a la izquierda, canto, contorno y grietas."""
    pad = (extrude + 3) * SS
    mask = np.pad(mask, pad)
    dist = ndi.distance_transform_edt(mask) / SS
    h = ndi.gaussian_filter(np.minimum(dist, bevel), 0.18 * SS)
    gy, gx = np.gradient(h, 1 / SS)
    flat = np.clip(1 - np.hypot(gx, gy), 0, 1)
    ys = np.nonzero(mask.any(1))[0]
    v = np.clip((np.arange(mask.shape[0])[:, None] - ys[0]) / (ys[-1] - ys[0]), 0, 1)
    v = np.broadcast_to(v, mask.shape)
    tone = 0.66 - 0.2 * v + 0.27 * (gx * 0.55 + gy * 0.85) * (1 - flat)
    # El centro de la letra: más claro arriba y un corte de luz a media altura.
    tone += flat * np.where(v < 0.47, 0.17, -0.03)
    if facets:
        yy, xx = np.mgrid[0 : mask.shape[0], 0 : mask.shape[1]] / SS
        tone += 0.13 * np.sign(np.sin(xx * 0.55 + yy * 0.23)) * flat - 0.07 * flat
    col = ramp(stops, np.clip(tone, 0, 1))
    if n_cracks:
        c = cracks(mask, rng, n_cracks) & mask
        lip = np.roll(c, (int(SS * 0.9), int(SS * 0.9)), (0, 1)) & mask
        col[lip] = ramp(stops, np.array([0.97]))[0]
        col[c] = rgb("#4a1a3a")
    body = mask.copy()
    side = np.zeros_like(mask)
    for k in range(1, extrude * SS + 1):
        side |= np.roll(mask, k, 0)
    side &= ~mask
    col[side] = ramp(stops, np.array([0.02]))[0] * 0.8
    solid = body | side

    def down(x):
        hh, ww = x.shape[0] // SS, x.shape[1] // SS
        x = x[: hh * SS, : ww * SS]
        return x.reshape(hh, SS, ww, SS, *x.shape[2:]).mean((1, 3))

    a = down(solid.astype(float))
    c = down(col * solid[..., None]) / np.maximum(a, 1e-4)[..., None]
    on = a > 0.45
    # Colores enteros de la rampa: caras limpias, sin degradado sucio.
    pal = np.vstack([ramp(stops, np.linspace(0, 1, 11)), ramp(stops, np.array([0.02])) * 0.8, rgb("#4a1a3a")])
    c = pal[((c[:, :, None] - pal) ** 2).sum(-1).argmin(-1)]
    ring = ndi.binary_dilation(on, structure=np.ones((3, 3))) & ~on
    ring |= np.roll(ring | on, 1, 0) & ~on & ~ring
    out = np.zeros((*on.shape, 4))
    out[on] = np.column_stack([c[on], np.ones(on.sum())])
    out[ring] = [*rgb(INK), 1]
    return out


def shards_behind(w, h):
    """Astillas de cristal que asoman por detrás de las letras."""
    im = Image.new("RGBA", (w * SS, h * SS))
    d = ImageDraw.Draw(im)
    rng = np.random.default_rng(12)
    c = np.array([w * 0.5, h * 0.62])
    spots = [(-0.93, 40), (-0.8, 28), (-0.55, 22), (-0.3, 30), (-0.1, 24), (0.18, 32), (0.42, 25), (0.66, 36),
             (0.85, 30), (-0.7, 26), (0.0, 30), (0.55, 24)]
    for k, (u, ln) in enumerate(spots):
        up = -1 if k < 9 else 1
        base = c + np.array([u * w * 0.44, 0])
        a = np.arctan2(up * 1.0, u * 1.1 + rng.uniform(-0.12, 0.12))
        ax = np.array([np.cos(a), np.sin(a)])
        nx = np.array([-ax[1], ax[0]])
        if nx[0] > 0:
            nx = -nx
        r = rng.uniform(5, 7.5)
        tip = base + ax * (ln + 12)
        sh = base + ax * (ln + 12 - r * 1.8)
        pt = lambda *ps: [tuple(p * SS) for p in ps]
        d.polygon(pt(base + nx * r, sh + nx * r, tip, sh - nx * r, base - nx * r), fill="#4d8fd8")
        d.polygon(pt(base + nx * r, sh + nx * r, tip, sh + nx * r * 0.1, base + nx * r * 0.1), fill="#a6e6f5")
        d.polygon(pt(sh + nx * r, tip, sh + nx * r * 0.1), fill="#ecfdff")
        d.polygon(pt(sh - nx * r, tip, sh + nx * r * 0.1), fill="#7cc6ec")
    a = np.asarray(im.resize((w, h), Image.BOX), float) / 255
    on = a[..., 3] > 0.5
    c = a[..., :3] / np.maximum(a[..., 3:], 1e-3)
    pal = np.array([rgb(x) for x in ("#4d8fd8", "#a6e6f5", "#ecfdff", "#7cc6ec")])
    c = pal[((c[:, :, None] - pal) ** 2).sum(-1).argmin(-1)]
    ring = ndi.binary_dilation(on, structure=np.ones((3, 3))) & ~on
    out = np.zeros((h, w, 4))
    out[on] = np.column_stack([c[on], np.ones(on.sum())])
    out[ring] = [*rgb(INK), 1]
    return out


def crop(im):
    ys, xs = np.nonzero(im[..., 3] > 0)
    return im[ys.min() : ys.max() + 1, xs.min() : xs.max() + 1], (xs.min(), ys.min())


def make_logo():
    """Piezas [(nombre, imagen, posición)] del logotipo, con el origen arriba a la izquierda."""
    rng = np.random.default_rng(8)
    pieces = []

    def word(text, size, x, y, stops, bevel, extrude, name, tilt, n_cracks=0):
        for i, ch in enumerate(text):
            if ch == " ":
                x += size * 0.36
                continue
            m, adv = glyph(ch, size)
            im = carve(m, stops, bevel, extrude, rng, n_cracks)
            im, off = crop(im)
            pieces.append((name, im, (round(x + off[0]), round(y + off[1] + tilt[i % len(tilt)]))))
            x += adv + 0.6
        return x

    word("CAN YOU", 24, 5, 0, ICE, 2.9, 2, "small", [0, 1, 0, 0, 1, 0, 1])
    end = word("DESTROY IT", 46, 0, 17, GOLD, 5.2, 3, "big", [0, 2, -1, 1, 0, 2, 0, 0, 1, 0], 2)
    for ch, stops in (("?", ICE), ("!", GOLD)):
        m, _ = glyph(ch, 81)
        im, off = crop(carve(m, stops, 8.0, 4, facets=ch == "?"))
        pieces.append((ch, im, (round(end + 2), 0)))
    x1 = max(p[2][0] + p[1].shape[1] for p in pieces)
    back, off = crop(shards_behind(round(end) + 12, 92))
    pieces.insert(0, ("back", back, (off[0] + 2, off[1] + 2)))
    dx = min(p[2][0] for p in pieces)
    dy = min(p[2][1] for p in pieces)
    pieces = [(n, im, (x - dx, y - dy)) for n, im, (x, y) in pieces]
    print("logotipo:", x1 - dx, "x", max(p[2][1] + p[1].shape[0] for p in pieces))
    return pieces


def paste(dst, im, at):
    x, y = at
    h, w = im.shape[:2]
    a = im[..., 3:]
    dst[y : y + h, x : x + w, :3] = dst[y : y + h, x : x + w, :3] * (1 - a) + im[..., :3] * a
    if dst.shape[2] == 4:
        dst[y : y + h, x : x + w, 3:] = np.maximum(dst[y : y + h, x : x + w, 3:], a)


def write_logo(pieces):
    """Hoja con todas las piezas y su tabla para `TitleLogo`."""
    width = 320
    x = y = row = 0
    slots = []
    for _, im, _ in pieces:
        h, w = im.shape[:2]
        if x + w > width:
            x, y, row = 0, y + row + 1, 0
        slots.append((x, y, w, h))
        x, row = x + w + 1, max(row, h)
    sheet = np.zeros((y + row, width, 4))
    for (_, im, _), (sx, sy, _, _) in zip(pieces, slots):
        paste(sheet, im, (sx, sy))
    save(TITLE / "title_logo.png", sheet[..., :3], sheet[..., 3])
    size = [max(p[2][k] + p[1].shape[1 - k] for p in pieces) for k in (0, 1)]
    lines = ["class_name TitleLogoPieces", "extends RefCounted",
             "## Piezas de `title_logo.png`: la escribe `tools/title_art.py`, no tocar a mano.", "",
             'const SHEET: Texture2D = preload("res://title/title_logo.png")',
             f"const SIZE := Vector2i({size[0]}, {size[1]})"]
    names = {"back": "BACK", "small": "SMALL", "big": "BIG", "?": "QUESTION", "!": "BANG"}
    for key, const in names.items():
        rows = [(s, p[2]) for p, s in zip(pieces, slots) if p[0] == key]
        lines.append(f"## Recorte en la hoja y sitio en el logotipo.\nconst {const}: Array[Array] = [")
        for s, at in rows:
            lines.append(f"\t[Rect2i({s[0]}, {s[1]}, {s[2]}, {s[3]}), Vector2i({at[0]}, {at[1]})],")
        lines.append("]")
    (TITLE / "title_logo_pieces.gd").write_text("\n".join(lines) + "\n", encoding="utf-8")


def draw_logo(dst, pieces, at):
    for name, im, (x, y) in pieces:
        if name != "!":
            paste(dst, im, (at[0] + x, at[1] + y))


def write_buttons():
    """Placa de los botones (28x20 cada estado, márgenes de 8): esquinas cortadas y filete."""
    w, h = 28, 20
    states = [  # borde, arriba, abajo, brillo, remaches, alfa del fondo
        ("#6a55b8", "#3a2b7c", "#241a56", "#5a48a4", "#8f7bdc", 0.86),
        ("#ffcf6e", "#7a4fd0", "#47309a", "#b48cff", "#fff2c4", 1.0),
        ("#fff2c4", "#d8902f", "#a85a26", "#ffd884", "#ffffff", 1.0),
    ]
    sheet = np.zeros((h * 3, w, 4))
    yy, xx = np.mgrid[0:h, 0:w]
    ex, ey = np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy)
    for k, (edge, top, low, shine, stud, alpha) in enumerate(states):
        t = sheet[h * k : h * (k + 1)]
        inside = ex + ey >= 3
        t[inside] = [*rgb(INK), 1]
        body = inside & (ex >= 1) & (ey >= 1) & (ex + ey >= 4)
        t[body] = [*rgb(edge), 1]
        core = body & (ex >= 2) & (ey >= 2) & (ex + ey >= 6)
        t[core & (yy < h // 2)] = [*rgb(top), alpha]
        t[core & (yy >= h // 2)] = [*rgb(low), alpha]
        t[core & (yy == 2)] = [*rgb(shine), 1]
        t[(ex == 3) & (np.abs(yy - 9.5) < 1)] = [*rgb(stud), 1]
    a = (sheet * 255).round().astype(np.uint8)
    Image.fromarray(a).save(TITLE / "title_button.png")


# --- Icono y arranque ------------------------------------------------------------------------


def make_icon(n):
    """El icono dibujado para `n` px (cada tamaño, a su medida: no se reduce el grande)."""
    big = 512
    yy, xx = np.mgrid[0:big, 0:big] / big
    col = ramp([(0, "#1b1a5c"), (0.35, "#4a35a0"), (0.65, "#b0509f"), (0.9, "#ff9a7a"), (1, "#ffc48a")], yy)
    d = np.hypot(xx - 0.5, yy - 0.45)
    col = screen(col, rgb("#6fd0ff"), 0.95 * np.exp(-((d / 0.33) ** 2)))
    ang = np.arctan2(yy - 0.5, xx - 0.5)
    col = screen(col, rgb("#c8f4ff"), 0.3 * (np.sin(ang * 12) > 0.3) * np.exp(-((d / 0.42) ** 2)))
    if n >= 32:
        for x, y, s in [(0.14, 0.2, 6), (0.85, 0.15, 5), (0.27, 0.1, 4), (0.9, 0.38, 4), (0.72, 0.09, 4)]:
            col[(np.abs(xx - x) + np.abs(yy - y)) * big < s * 1.6] = 1
    cr = Image.open(SRC / "icon.png")
    k = 1.0 if n >= 32 else 1.16  # en pequeño, el cristal llena más
    s = round(big * k)
    cr = cr.resize((s, s), Image.LANCZOS)
    o = (s - big) // 2
    cr = np.asarray(cr.crop((o, o, o + big, o + big)), float) / 255
    a = cr[..., 3]
    out_w = max(3, round(big / n * (1.0 if n >= 32 else 0.8)))
    halo = ndi.binary_dilation(a > 0.5, iterations=out_w)
    col[halo] = rgb("#1a1550")
    body = cr[..., :3]
    # Corazón violeta que late dentro.
    heart = np.exp(-(((xx - 0.5) / 0.13) ** 2 + ((yy - 0.72) / 0.15) ** 2))
    body = over(body, np.broadcast_to(rgb("#ff7ad9"), body.shape), 0.75 * heart * (a > 0.5))
    body = screen(body, np.ones(3), 0.9 * np.clip(heart - 0.72, 0, 1) / 0.28)
    col = over(col, body, a)
    # Loma oscura al pie.
    ground = yy > 0.885 + 0.05 * (xx - 0.5) ** 2 * 4
    col[ground] = rgb("#2a1a5c")
    # La chispita: el golpe que lo agrieta, abajo a la izquierda.
    cx, cy = 0.3, 0.6
    if n >= 24:
        im = Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8))
        dr = ImageDraw.Draw(im)
        for pts in ([(0.33, 0.58), (0.42, 0.53), (0.46, 0.44), (0.55, 0.4), (0.57, 0.32)],
                    [(0.42, 0.53), (0.5, 0.57), (0.57, 0.53)], [(0.33, 0.62), (0.4, 0.68), (0.41, 0.76)]):
            dr.line([(x * big, y * big) for x, y in pts], fill="#2a2a86", width=max(8, 300 // n), joint="curve")
        col = np.asarray(im, float) / 255
    dx, dy = np.abs(xx - cx), np.abs(yy - cy)
    star = np.minimum(dx, dy) * 3.4 + np.maximum(dx, dy) * 0.9
    col = screen(col, rgb("#ff8a2a"), 0.9 * np.exp(-((np.hypot(dx, dy) / 0.13) ** 2)))
    for r, c in ((0.185, "#ff7a1f"), (0.135, "#ffc63f"), (0.085, "#fffbe0")):
        col[star < r] = rgb(c)
    # Baldosa: esquinas redondas y marco de oro.
    rad, edge = 0.2, max(1.0, round(n / 32)) / n
    q = np.maximum(np.maximum(np.abs(xx - 0.5), np.abs(yy - 0.5)) - (0.5 - rad), 0)
    qx, qy = np.maximum(np.abs(xx - 0.5) - 0.5 + rad, 0), np.maximum(np.abs(yy - 0.5) - 0.5 + rad, 0)
    rr = np.where((qx > 0) & (qy > 0), np.hypot(qx, qy), q)
    if n >= 24:
        col[rr > rad - edge * 2] = rgb("#5a2a3a")
        lit = (xx + yy) < 1.0
        col[(rr > rad - edge) & lit] = rgb("#ffd884")
        col[(rr > rad - edge) & ~lit] = rgb("#d8902f")
    im = Image.fromarray((np.dstack([np.clip(col, 0, 1), rr <= rad]) * 255).astype(np.uint8))
    m = np.asarray(im.resize((n, n), Image.BOX), float) / 255
    on = m[..., 3] > 0.5
    c = quantize(np.where(on[..., None], np.clip(m[..., :3] / np.maximum(m[..., 3:], 1e-3), 0, 1), 0), 48, 0.03)
    return Image.fromarray((np.dstack([c, on]) * 255).astype(np.uint8))


def make_branding(layers, pieces):
    x8 = lambda im, k: im.resize((im.width * k, im.height * k), Image.NEAREST)
    base = make_icon(64)
    x8(base, 4).save(BRANDING / "icon.png")
    sizes = {256: x8(base, 4), 128: x8(base, 2), 64: base, **{n: make_icon(n) for n in (48, 32, 24, 16)}}
    sizes[256].save(BRANDING / "icon.ico", sizes=[(s, s) for s in sizes],
                    append_images=[im for s, im in sizes.items() if s != 256])
    # Arranque: la misma ilustración en penumbra y el logotipo en el centro.
    img = flat(layers)[PAD:-PAD, PAD:-PAD] * np.array([0.42, 0.42, 0.6])
    w = max(p[2][0] + p[1].shape[1] for p in pieces)
    h = max(p[2][1] + p[1].shape[0] for p in pieces)
    draw_logo(img, pieces, ((640 - w) // 2, (360 - h) // 2 - 30))
    x8(Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)), 2).save(BRANDING / "splash.png")
    return sizes


def flat(layers):
    img = layers[0].copy()
    for col, solid in layers[1:]:
        img[solid] = col[solid]
    return img


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", type=Path)
    args = ap.parse_args()
    layers = [paint_sky(), paint_world(), paint_front()]
    save(TITLE / "title_sky.png", layers[0])
    save(TITLE / "title_world.png", *layers[1])
    save(TITLE / "title_front.png", *layers[2])
    pieces = make_logo()
    write_logo(pieces)
    write_buttons()
    sizes = make_branding(layers, pieces)
    if args.preview:
        img = flat(layers)[PAD:-PAD, PAD:-PAD]
        draw_logo(img, pieces, (18, 12))
        out = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).resize((1280, 720), Image.NEAREST)
        out.save(args.preview)
        strip = Image.new("RGB", (560, 260), "#808890")
        x = 0
        for s, im in sizes.items():
            if s in (256, 64, 48, 32, 24, 16):
                strip.paste(im, (x, 0), im)
                x += s + 8
        strip.resize((1120, 520), Image.NEAREST).save(args.preview.with_name("icons.png"))


if __name__ == "__main__":
    main()
