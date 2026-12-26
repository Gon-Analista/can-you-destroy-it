"""La horda del modo de defensa, modelada en Blender -> game/defense/models/horde/<especie>.glb

    python tools/blender/horde.py [especie ...] [--preview CARPETA] [--blend CARPETA] [--portraits]

`--portraits` saca además las caras del marcador -> game/defense/icons/<especie>.png y _small.png

Siete papeles que se distinguen por la silueta y tres jefes. Colores, tamaño y ojos salen de
`game/data/defense/critters/<especie>.tres`. Cada uno es una sola malla con esqueleto y sus
animaciones (más Armor, que se cae al romperla). Repartido así:

- `horde_small.py` y `horde_bosses.py`: el modelo, los huesos y las animaciones de cada especie.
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
import horde_rig
import horde_small
from horde_parts import DATA, ICONS, OUT
from kit import preview

SPECIES = {**horde_small.SPECIES, **horde_bosses.SPECIES}

# --- Retratos --------------------------------------------------------------------------------


def portrait(path: Path, extra, size):
    """El bicho de tres cuartos sobre transparente, reducido a pixel art para el marcador."""
    import bpy
    from mathutils import Vector
    from PIL import Image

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
    for px, tag, head in ((72, "", 1.0), (20, "_small", 0.72)):
        # En pequeño, sólo de medio cuerpo para arriba: lo que importa es la cara.
        cut = im.crop((0, 0, im.width, int(im.height * head)))
        if tag:
            wide = min(cut.width, int(cut.height * 1.3))
            x0 = (cut.width - wide) // 2
            cut = cut.crop((x0, 0, x0 + wide, cut.height))
        k = (px - 2) / (cut.height if tag else max(cut.size))
        cut = cut.resize((max(1, round(cut.width * k)), max(1, round(cut.height * k))), Image.LANCZOS)
        a = np.asarray(cut).astype(float)
        on = a[..., 3] > 120
        out = np.zeros((a.shape[0] + 2, a.shape[1] + 2, 4), np.uint8)
        body = np.zeros(out.shape[:2], bool)
        body[1:-1, 1:-1] = on
        ring = body.copy()
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            ring |= np.roll(body, (dy, dx), (0, 1))
        out[ring] = (22, 16, 44, 255)
        col = np.clip((a[..., :3] - 128) * 1.12 + 138, 0, 255)
        col = np.round(col / 12) * 12
        out[1:-1, 1:-1][on] = np.column_stack([np.clip(col[on], 0, 255), np.full(on.sum(), 255)]).astype(np.uint8)
        ICONS.mkdir(parents=True, exist_ok=True)
        Image.fromarray(out).save(ICONS / f"{path.stem}{tag}.png")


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
