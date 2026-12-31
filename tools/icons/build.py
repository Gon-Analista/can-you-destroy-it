#!/usr/bin/env python3
"""Monta los iconos de los dos juegos a partir de las hojas pintadas con SpriteCook (`hojas/*.webp`, 3 x 3).

    pip install numpy scipy pillow
    python3 tools/icons/build.py                        # todos -> game/ui/icons/art/*.png
    python3 tools/icons/build.py bag tower              # sólo esos
    python3 tools/icons/build.py --sheet /tmp/hoja.png  # además, una hoja para mirarlos (grandes y en pequeño)
    python3 tools/icons/build.py --wizard ../are-u-a-wizard/game/ui/icons   # los de Are u a wizard?

Cada icono sale de una casilla ("hoja/0" a "hoja/8") o de juntar varias. Todos pasan por el mismo repaso para que
se lean a 20 px: los oscuros se aclaran, un poco más de color y un filo de tinta alrededor.
Cómo se generó cada hoja: `docs/spritecook.md`.
"""
import argparse
from functools import cache
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

HERE = Path(__file__).resolve().parent
OUT = HERE.parents[1] / "game/ui/icons/art"
PX = 192
INK = np.array([20, 13, 38], np.float32)

ELEMENTS = {"spark": "basico/0", "frost": "basico/1", "bolt": "hechizos/0", "wind": "basico/3", "earth": "basico/4", "arcane": "basico/5"}
RUNES = {"multishot": 1, "bounce": 2, "pierce": 3, "echo": 4, "harvest": 5, "seal": 6}

ART = {
    "mana": "basico/6", "lock": "basico/7", "check": "basico/8", "flame": "basico/0", "snow": "basico/1",
    "wall": "nucleo/8", "clock": "hechizos/6", "star": "magos/7", "staff": "equipo/1", "page_mage": "equipo/2", "free_flight": "equipo/8",
    "art_solar_forge": "artes/0", "art_frost_dragon": "artes/1", "art_constellation": "artes/2", "art_dimensional_cut": "artes/3",
    "art_stone_titan": "artes/4", "art_hurricane_eye": "artes/5", "doom": "artes/6", "grand_convergence": "artes/7",
    "comet": "artes/8", "legacy_star": "artes/8",
    "autocast": "mago/0", "fireball_power": "mago/1", "facet_break": "mago/2", "crystal_impulse": "mago/3", "resonance": "mago/4",
    "reserve": "mago/5", "reserve_flow": "mago/6", "channeling": "mago/7", "thermal_power": "mago/8",
    "swift_step": "equipo/6", "double_jump": "buho/0", "levitation": "buho/1", "familiar": "buho/2", "page_owl": "buho/2",
    "familiar_caster": "buho/3", "familiar_wings": "buho/4", "bag": "buho/5", "glutton": "buho/6",
    "telekinesis": "buho/7", "legacy_telekinesis": "buho/7", "direct_send": "buho/8",
    "stone": "castillo/0", "shard": "castillo/1", "tear": "castillo/2", "page_core": "castillo/2", "purity": "castillo/3",
    "pylon": "castillo/4", "pylon_resonance": "castillo/5", "tower": "castillo/6", "skull": "castillo/7", "thorn": "castillo/8",
    "core_eye": "nucleo/0", "heart_fracture": "nucleo/1", "heart_seer": "nucleo/2", "book": "nucleo/3", "sanctum": "nucleo/3",
    "legacy_memory": "nucleo/4", "legacy_interest": "nucleo/5", "legacy_fury": "nucleo/6", "vortex": "nucleo/7",
    "staff_power": "runas/7", "staff_focus": "runas/8", "hands": "rangos/6", "gears": "rangos/7",
    "mouse_idle": "botones/0", "mouse_left": "botones/1", "mouse_right": "botones/2", "mouse_both": "botones/3",
    "mic": "botones/4", "mic_off": "botones/5", "no_reserve": "botones/6", "heart": "botones/7", "moon": "botones/8",
    "legacy_mana": "magos/6",
}  # fmt: skip
ART |= {f"element_{k}": v for k, v in ELEMENTS.items()}
ART |= {f"rank_{i}": f"rangos/{i}" for i in range(6)}
ART |= {f"wizard_{i}": f"magos/{i}" for i in range(6)}

# Are u a wizard?: los nombres de `Glyph`.
WIZARD = {
    "fire": "basico/0", "ice": "basico/1", "bolt": "hechizos/0", "wind": "basico/3", "earth": "basico/4", "arcane": "basico/5",
    "light": "hechizos/8", "attack": "hechizos/2", "defense": "hechizos/1", "control": "hechizos/3", "summon": "hechizos/4",
    "cast": "hechizos/5", "wait": "hechizos/6", "life": "hechizos/7", "mouth": "equipo/0", "weapon": "equipo/1", "hat": "equipo/2",
    "robe": "equipo/3", "boots": "equipo/4", "relic": "equipo/5", "move": "equipo/6", "spring": "equipo/7", "fly": "equipo/8",
    "area": "efectos/0", "lava": "efectos/1", "strike": "efectos/2", "slow": "efectos/3", "leech": "efectos/4", "regen": "efectos/5",
    "thrift": "efectos/6", "loud": "efectos/7", "phoenix": "efectos/8", "mods": "rangos/8", "lock": "basico/7", "check": "basico/8",
    "party": "fiesta/0", "death": "mejoras_4/3", "curse": "mejoras_4/4",
}  # fmt: skip
# Los hechizos y mejoras (`spell_*`) y los modificadores (`mod_*`), por su id en `data/spells.json`.
SPELLS = {
    "haste": "ingredientes/0",
    "fireball": "sortilegios_1/0", "ice_lance": "sortilegios_1/1", "missiles": "sortilegios_1/3", "meteor": "sortilegios_1/4", "storm":
    "sortilegios_1/5", "gust": "sortilegios_1/7", "dark_blast": "sortilegios_1/8",
    "frost_ray": "sortilegios_2/1", "black_hole": "sortilegios_2/2", "gravity": "sortilegios_2/3", "vines": "sortilegios_2/4", "hook":
    "sortilegios_2/5", "swap": "sortilegios_2/6", "counter": "sortilegios_2/8",
    "chicken": "sortilegios_3/1", "dance": "sortilegios_3/2", "golem": "sortilegios_3/3", "wolves": "sortilegios_3/4", "decoy":
    "sortilegios_3/5", "heal": "sortilegios_3/6", "revive": "sortilegios_3/7", "shield": "sortilegios_3/8",
    "reflect": "sortilegios_4/0", "ice_wall": "sortilegios_4/1", "portal": "sortilegios_4/3", "trampoline": "sortilegios_4/4", "rewind":
    "sortilegios_4/5", "levitate": "sortilegios_4/6", "invisible": "sortilegios_4/7", "light": "sortilegios_4/8",
    "cruel_sun": "sortilegios_5/0", "kadabra": "sortilegios_5/1", "supernova": "sortilegios_5/2",
    "ragnaros": "mejoras_1/0", "volcanic": "mejoras_1/1", "zeus": "mejoras_1/2", "eternal": "mejoras_1/3", "rainbow": "mejoras_1/4",
    "apocalypse": "mejoras_1/5", "void_blast": "mejoras_1/6", "prism": "mejoras_1/7", "storm_ice": "mejoras_1/8",
    "storm_fire": "mejoras_2/0", "volcanic_quake": "mejoras_2/1", "gale": "mejoras_2/2", "abyss": "mejoras_2/3", "zero": "mejoras_2/4", "venom":
    "mejoras_2/5", "lava_golem": "mejoras_2/6", "ghost_wolves": "mejoras_2/7",
    "divine": "mejoras_3/0", "thorns": "mejoras_3/1", "glacier": "mejoras_3/2", "hush": "mejoras_3/3", "egg": "mejoras_3/4", "party":
    "mejoras_3/5", "mirror": "mejoras_3/6", "shadow": "mejoras_3/7",
    "dust_to_dust": "mejoras_4/2",
    "quake": "retoques/0", "sun_ray": "retoques/1", "bolt": "retoques/2", "party_decoy": "retoques/5", "silence": "retoques/6", "blink":
    "retoques/7", "blind": "retoques/8",
    "dimensional_cut": "artes/3", "frost_dragon": "artes/1", "stone_titan": "artes/4", "hurricane": "artes/5",
}  # fmt: skip
MODS = {
    "double": "retoques/3", "triple": "retoques/4", "fast": "sortilegios_5/4", "giant": "sortilegios_5/5", "seeker": "sortilegios_5/6",
    "echo": "sortilegios_5/7", "long": "mejoras_3/8", "slow": "mejoras_4/6",
}  # fmt: skip
# El equipo (`gear_*`), por su sitio en `Items.GEAR` o su nombre en `Items.LEGENDS`, y lo que va en la bolsa (`bag_*`).
GEAR = {f"weapon_{i}": f"equipo_{1 + i // 9}/{i % 9}" for i in range(16)}
GEAR |= {"hat_0": "equipo_2/7", "hat_1": "equipo_2/8", "hat_2": "equipo_3/0"}
GEAR |= {f"robe_{i}": f"equipo_3/{1 + i}" for i in range(3)} | {f"boots_{i}": f"equipo_3/{4 + i}" for i in range(5)}
GEAR |= {f"relic_{i}": f"equipo_4/{i}" for i in range(5)}
GEAR |= {
    "sulfuras": "equipo_4/5", "elder": "equipo_4/6", "screamer": "equipo_4/7", "icarus": "equipo_4/8", "archmage": "equipo_5/0",
    "phoenix": "equipo_5/1", "megaphone": "equipo_5/2", "sun_crown": "equipo_5/3", "finger": "equipo_5/4",
}  # fmt: skip
BAG = {k: f"ingredientes/{i}" for i, k in enumerate(["dust", "ember", "frost", "feather", "heart", "potion"], 1)}
WIZARD |= {f"gear_{k}": v for k, v in GEAR.items()} | {f"bag_{k}": v for k, v in BAG.items()}
WIZARD |= {f"spell_{k}": v for k, v in SPELLS.items()} | {f"mod_{k}": v for k, v in MODS.items()}


@cache
def cells(sheet):
    """Las nueve piezas de una hoja: lo dibujado va a la casilla de su centro aunque se salga un poco."""
    a = np.asarray(Image.open(HERE / "hojas" / f"{sheet}.webp").convert("RGBA")).astype(np.float32)
    solid = a[..., 3] > 40
    lab, n = nd.label(nd.binary_dilation(solid, iterations=3))
    h, w = solid.shape
    cell = np.full(n + 1, -1)
    for i, (y, x) in enumerate(nd.center_of_mass(solid, lab, range(1, n + 1)), 1):
        cell[i] = int(y * 3 / h) * 3 + int(x * 3 / w)
    own, out = cell[lab], []
    for k in range(9):
        ys, xs = np.where((own == k) & solid)
        box = np.s_[ys.min() : ys.max() + 1, xs.min() : xs.max() + 1]
        p = a[box].copy()
        p[..., 3] *= own[box] == k
        out.append(p)
    return out


def resize(a, w, h):
    """Con el color ya multiplicado por su alfa, para que el borde no arrastre el fondo."""
    im = Image.fromarray(a.clip(0, 255).astype(np.uint8)).convert("RGBa").resize((w, h), Image.LANCZOS)
    return np.asarray(im.convert("RGBA")).astype(np.float32)


def piece(ref, side, box=PX, at=(0.5, 0.5)):
    """La casilla `ref` con `side` px de lado mayor, en un cuadro de `box` y con el centro en `at` (0 a 1)."""
    sheet, k = ref.split("/")
    p = cells(sheet)[int(k)]
    z = side / max(p.shape[:2])
    p = resize(p, max(1, round(p.shape[1] * z)), max(1, round(p.shape[0] * z)))
    out = np.zeros((box, box, 4), np.float32)
    y, x = round(at[1] * box - p.shape[0] / 2), round(at[0] * box - p.shape[1] / 2)
    y, x = min(max(y, 0), box - p.shape[0]), min(max(x, 0), box - p.shape[1])
    out[y : y + p.shape[0], x : x + p.shape[1]] = p
    return out


def over(low, top):
    a, b = top[..., 3:] / 255, low[..., 3:] / 255
    al = a + b * (1 - a)
    rgb = (top[..., :3] * a + low[..., :3] * b * (1 - a)) / np.maximum(al, 1e-4)
    return np.concatenate([rgb, al * 255], -1)


def polish(a, light=0.5):
    """Aclara lo oscuro, sube el color y pone un filo de tinta."""
    rgb, al = a[..., :3] / 255, a[..., 3] / 255
    lum = rgb @ np.array([0.3, 0.59, 0.11], np.float32)
    mean = float((lum * al).sum() / max(al.sum(), 1))
    rgb = rgb ** float(np.clip(np.log(light) / np.log(max(mean, 0.05)), 0.62, 1.0))
    gray = (rgb @ np.array([0.3, 0.59, 0.11], np.float32))[..., None]
    a = np.concatenate([(gray + (rgb - gray) * 1.15).clip(0, 1) * 255, a[..., 3:]], -1)
    edge = nd.gaussian_filter(nd.grey_dilation((al > 0.5).astype(np.float32), footprint=disk(4)), 1.0)
    ink = np.concatenate([np.broadcast_to(INK, a[..., :3].shape), edge[..., None] * 235], -1)
    return over(ink, a)


def disk(r):
    y, x = np.ogrid[-r : r + 1, -r : r + 1]
    return x * x + y * y <= r * r


def tint(a, hue):
    """Lleva el dibujo al tono `hue` (0 a 1) sin tocar luces ni sombras."""
    im = np.asarray(Image.fromarray(a[..., :3].clip(0, 255).astype(np.uint8)).convert("HSV")).copy()
    im[..., 0] = round(hue * 255)
    return np.concatenate([np.asarray(Image.fromarray(im, "HSV").convert("RGB")).astype(np.float32), a[..., 3:]], -1)


def simple(ref):
    return polish(piece(ref, PX - 14))


def badge(ref, sign, side=88, main=160):
    """Un dibujo con otro pequeño en la esquina de abajo a la derecha."""
    return over(polish(piece(ref, main, at=(0.44, 0.44))), polish(piece(sign, side, at=(1.0, 1.0))))


def framed(ref):
    """Tamaño: el dibujo entre cuatro esquinas de oro."""
    corner = polish(piece("magos/8", 62, at=(0.0, 0.0)))
    out = polish(piece(ref, 128))
    for turn in range(4):
        out = over(out, np.rot90(corner, turn))
    return out


def rune(sign):
    stone = polish(piece("runas/0", PX - 10), 0.36)
    return over(stone, piece(f"runas/{sign}", 122))


def make(name):
    if name in ART:
        return simple(ART[name])
    if name == "rune":
        return over(polish(piece("runas/0", PX - 10), 0.36), polish(piece("runas/7", 118)))
    if name == "legacy_owl":
        return badge("buho/2", "hechizos/7", 78, 168)
    if name == "wizard":
        raise KeyError(name)
    kind, what = name.rsplit("_", 1)
    if kind == "rune":
        return rune(RUNES[what])
    if what == "sign":
        return simple(f"runas/{RUNES[kind.removeprefix('rune_')]}")
    base = {"fireball": "mago/1", "thermal": "mago/8"}.get(kind) or ELEMENTS[kind]
    return framed(base) if what == "size" else badge(base, "rangos/8")


NAMES = [*ART, "rune", "legacy_owl"]
NAMES += [f"rune_{k}{s}" for k in RUNES for s in ("", "_sign")]
NAMES += [f"{k}_power" for k in ELEMENTS] + ["spark_size", "frost_size", "fireball_size", "thermal_size"]


def wizard(name):
    if name == "mana":  # Allí el maná es azul.
        return polish(tint(piece("basico/6", PX - 14), 0.58))
    return simple(WIZARD[name])


def sheet(images, path, cols=8):
    cell = PX + 62
    rows = -(-len(images) // cols)
    out = Image.new("RGBA", (cols * cell, rows * (PX + 22)), (29, 21, 69, 255))
    pen = ImageDraw.Draw(out)
    for i, (name, im) in enumerate(images.items()):
        x, y = i % cols * cell, i // cols * (PX + 22)
        big = im.resize((PX, PX))
        out.alpha_composite(big, (x + 2, y + 2))
        for px, dy in ((48, 2), (24, 56), (16, 88)):
            out.alpha_composite(big.convert("RGBa").resize((px, px), Image.LANCZOS).convert("RGBA"), (x + PX + 6, y + dy))
        pen.text((x + 4, y + PX + 5), name, fill=(200, 200, 230))
    out.convert("RGB").save(path)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("names", nargs="*")
    ap.add_argument("--sheet", type=Path)
    ap.add_argument("--wizard", type=Path, help="carpeta donde dejar los de Are u a wizard?, a 128 px")
    ap.add_argument("--dry", action="store_true", help="sin guardar en el juego")
    args = ap.parse_args()
    draw, px, where = (wizard, 128, args.wizard) if args.wizard else (make, PX, OUT)
    done = {}
    for n in args.names or ([*WIZARD, "mana"] if args.wizard else NAMES):
        a = draw(n)
        done[n] = Image.fromarray((a if px == PX else resize(a, px, px)).clip(0, 255).astype(np.uint8))
    if not args.dry:
        where.mkdir(parents=True, exist_ok=True)
        for n, im in done.items():
            # En Can you destroy it se importan como `Image`: `GameIcons` los reduce al tamaño justo de pantalla.
            conf = where / f"{n}.png.import"
            if not args.wizard and not conf.exists():
                conf.write_text('[remap]\n\nimporter="image"\ntype="Image"\n')
            im.save(where / f"{n}.png")
    if args.sheet:
        sheet(done, args.sheet)
