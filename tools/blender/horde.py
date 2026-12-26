"""La horda del modo de defensa, modelada en Blender -> game/defense/models/horde/<especie>.glb

    python tools/blender/horde.py [especie ...] [--preview CARPETA] [--blend CARPETA] [--portraits]

`--portraits` saca además las caras del marcador -> game/defense/icons/<especie>.png y _small.png

Trece papeles que se distinguen por la silueta y tres jefes. Colores, tamaño y ojos salen de
`game/data/defense/critters/<especie>.tres`. Cada uno es una sola malla con esqueleto y sus
animaciones (más Armor, que se cae al romperla). Repartido así:

- `horde_small.py`, `horde_elite.py` y `horde_bosses.py`: el modelo, los huesos y las animaciones de cada especie.
- `horde_parts.py`: piezas que comparten (cuernos, colmillos, orejas, rocas) y colores.
- `horde_rig.py`: esqueleto, pesos, poses y el .glb. `horde_clips.py`: pasos y curvas de animación.

Los mueve en el juego `defense/foe_body.gd`.
"""

import argparse
import math
from pathlib import Path

import bpy  # noqa: F401  (antes que los demás: trae mathutils)
import numpy as np

import horde_bosses
import horde_elite
import horde_rig
import horde_small
from horde_parts import DATA, ICONS, OUT
from kit import preview

SPECIES = {**horde_small.SPECIES, **horde_elite.SPECIES, **horde_bosses.SPECIES}

# --- Retratos --------------------------------------------------------------------------------


def portrait(path: Path, extra, size):
    """El bicho de tres cuartos sobre transparente: entero (el aviso) y su cara (el marcador)."""
    import bpy
    from mathutils import Vector
    from PIL import Image
    from scipy import ndimage as ndi

    sc = bpy.context.scene
    turn = bpy.data.objects.new("turn", None)
    sc.collection.objects.link(turn)
    raw = path.with_name(path.stem + "_raw.png")
    sc.render.film_transparent = True
    preview(raw, extra, size, turns=(24,))
    cam = sc.camera
    pts = [c.matrix_world @ Vector(q) for c in sc.objects if c.name.startswith("c") and c.type == "MESH" for q in c.bound_box]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    mid = (lo + hi) / 2
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = max(hi.x - lo.x, hi.z - lo.z) * 1.12
    cam.location = (mid.x, mid.y - 20 * size, mid.z + 20 * size * math.tan(math.radians(12)))
    cam.data.clip_end = 200
    sc.render.resolution_x = sc.render.resolution_y = 512
    sc.cycles.samples = 24
    sc.render.filepath = str(raw)
    bpy.ops.render.render(write_still=True)
    im = Image.open(raw).convert("RGBA")
    im = im.crop(im.getbbox())
    raw.unlink()
    for px, tag, head in ((256, "", 1.0), (128, "_small", 0.72)):
        # En pequeño, sólo de medio cuerpo para arriba: lo que importa es la cara. El juego los reduce al
        # tamaño justo de pantalla (`GameIcons.fit`).
        cut = im.crop((0, 0, im.width, int(im.height * head)))
        if tag:
            wide = min(cut.width, int(cut.height * 1.3))
            x0 = (cut.width - wide) // 2
            cut = cut.crop((x0, 0, x0 + wide, cut.height))
        ink = max(2, round(px * 0.028))
        k = (px - 2 * ink) / max(cut.size)
        cut = cut.resize((max(1, round(cut.width * k)), max(1, round(cut.height * k))), Image.LANCZOS)
        a = np.pad(np.asarray(cut).astype(float), ((ink, ink), (ink, ink), (0, 0)))
        body = a[..., 3:] / 255
        # Borde oscuro como el de los iconos (`tools/icons`): la silueta engordada.
        ring = np.clip(ink + 0.5 - ndi.distance_transform_edt(a[..., 3] < 128), 0, 1)[..., None]
        col = np.clip((a[..., :3] - 128) * 1.12 + 138, 0, 255)
        out = np.concatenate([col * body + np.array([20, 14, 42]) * (1 - body), np.maximum(body, ring) * 255], -1)
        ICONS.mkdir(parents=True, exist_ok=True)
        Image.fromarray((out + 0.5).astype(np.uint8)).save(ICONS / f"{path.stem}{tag}.png")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("species", nargs="*", default=[])
    ap.add_argument("--preview", type=Path)
    ap.add_argument("--blend", type=Path)
    ap.add_argument("--portraits", action="store_true")
    args = ap.parse_args()
    if args.portraits:
        import tempfile

        args.preview, args.shoot = Path(tempfile.mkdtemp()), portrait
    for sp in args.species or list(SPECIES):
        horde_rig.build(sp, args, SPECIES, DATA, OUT)
