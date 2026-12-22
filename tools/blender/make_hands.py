"""Manos del mago hechas en Blender: modelo, huesos, animaciones y sprites del juego.

    python3 -m venv /tmp/bl && /tmp/bl/bin/pip install bpy==5.2.6 scikit-image OpenEXR Pillow numpy
    /tmp/bl/bin/python tools/blender/make_hands.py            # todo (un par de minutos en 4 núcleos)
    /tmp/bl/bin/python tools/blender/make_hands.py --poses P.png   # sólo las poses clave, para retocar

Escribe `game/player/hands/hand_l_blender.png` (color), `hand_l_blender_n.png` (normales),
`hand_l_blender.tres` (clips y punto de la llama por cuadro) y
`art_source/blender/wizard_hand.blend` (el modelo con el esqueleto y la animación, para editar).
Pide Python 3.13 (el de `bpy` 5.2).
"""

import argparse
import math
import subprocess
import sys
import tempfile
from pathlib import Path

import bpy
import numpy as np
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector
from PIL import Image

import hand_model
import hand_pixels
import hand_poses
from hand_clips import timeline

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "game/player/hands"
BLEND = ROOT / "art_source/blender/wizard_hand.blend"
FRAME = hand_pixels.FRAME
SS = hand_pixels.SS
COLUMNS = 10
WORKERS = 4
PX_PER_MM = 0.56
DIST = 1100.0
# Píxel del cuadro donde cae la muñeca.
WRIST = (88, 111)
# Dónde flota la llama, en ejes de la mano en reposo (mm): entre el pulgar y el índice con la palma
# a la vista, delante de la palma con la mano de perfil y sobre los dedos si enseña el dorso.
FLAME_OPEN = Vector((-56.0, -44.0, 104.0))
FLAME_TURNED = Vector((2.0, -44.0, 74.0))
FLAME_BACK = Vector((-6.0, 0.0, 212.0))


def setup():
    rig, ch = hand_model.build_scene()
    sc = bpy.context.scene
    cam = bpy.data.cameras.new("Camara")
    cam.sensor_width = 36
    cam.lens = 36 * DIST * PX_PER_MM / FRAME
    cam.clip_end = 5000
    co = bpy.data.objects.new("Camara", cam)
    co.rotation_euler = (math.pi / 2, 0, 0)
    co.location = ((FRAME / 2 - WRIST[0]) / PX_PER_MM, -DIST, (WRIST[1] - FRAME / 2) / PX_PER_MM)
    sc.collection.objects.link(co)
    sc.camera = co
    # Luz de arriba a la izquierda, como el resto del arte.
    sun = bpy.data.lights.new("Sol", "SUN")
    sun.energy = 2.7
    sun.angle = 0.05
    so = bpy.data.objects.new("Sol", sun)
    so.rotation_euler = (math.radians(48), 0, math.radians(-32))
    sc.collection.objects.link(so)
    world = bpy.data.worlds.new("Mundo")
    sc.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (1, 1, 1, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.22
    r = sc.render
    r.engine = "CYCLES"
    r.resolution_x = r.resolution_y = FRAME * SS
    r.film_transparent = True
    r.use_persistent_data = True
    sc.cycles.samples = 12
    sc.cycles.use_denoising = False
    sc.cycles.use_adaptive_sampling = False
    sc.cycles.max_bounces = 0
    # Sin mezclar píxeles vecinos: los códigos de material tienen que salir exactos.
    sc.cycles.pixel_filter_type = "BOX"
    sc.cycles.filter_width = 0.01
    sc.view_settings.view_transform = "Raw"
    vl = bpy.context.view_layer
    vl.use_pass_normal = True
    vl.use_pass_z = True
    for name in ("ids", "paint"):
        a = vl.aovs.add()
        a.name = name
        a.type = "COLOR"
    s = r.image_settings
    s.media_type = "MULTI_LAYER_IMAGE"
    s.file_format = "OPEN_EXR_MULTILAYER"
    s.color_depth = "32"
    return rig, ch


def render(rig, ch, p, folder):
    """Dibuja la pose `p`: (RGBA, normales)."""
    exr = Path(folder) / "f.exr"
    hand_poses.apply(rig, p, ch)
    bpy.context.scene.render.filepath = str(exr)
    bpy.ops.render.render(write_still=True)
    return hand_pixels.pixelize(hand_pixels.load(exr))


def flame_pixel(rig, p):
    bpy.context.view_layer.update()
    sc = bpy.context.scene
    turned = min(max((p[0] - 24.0) / 66.0, 0.0), 1.0)
    back = min(max((p[0] - 134.0) / 40.0, 0.0), 1.0)
    point = FLAME_OPEN.lerp(FLAME_TURNED, turned).lerp(FLAME_BACK, back)
    uv = world_to_camera_view(sc, sc.camera, rig.matrix_world @ flame_matrix(rig) @ point)
    return round(uv.x * FRAME, 1), round((1 - uv.y) * FRAME, 1)


def flame_matrix(rig):
    pb = rig.pose.bones["hand"]
    return pb.matrix @ pb.bone.matrix_local.inverted()


def worker(k, folder):
    """Dibuja uno de cada `WORKERS` cuadros."""
    bpy.context.preferences.system.use_online_access = False
    rig, ch = setup()
    sc = bpy.context.scene
    sc.render.threads_mode = "FIXED"
    sc.render.threads = 1
    frames, _ = timeline()
    with tempfile.TemporaryDirectory() as tmp:
        for i in range(k, len(frames), WORKERS):
            color, normal = render(rig, ch, frames[i], tmp)
            np.savez(Path(folder) / f"{i:03d}.npz", color=color, normal=normal,
                     flame=flame_pixel(rig, frames[i]))


def save_blend(frames, index):
    rig, ch = setup()
    sc = bpy.context.scene
    for i, p in enumerate(frames):
        hand_poses.apply(rig, p, ch)
        for pb in rig.pose.bones:
            pb.keyframe_insert("rotation_quaternion", frame=i + 1)
    for name, (first, _n, _fps) in index.items():
        sc.timeline_markers.new(name, frame=first + 1)
    sc.frame_start, sc.frame_end = 1, len(frames)
    sc.render.fps = 24
    sc.frame_set(1)
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND), compress=True)


def write_tres(index, flames, rows):
    clips = ",\n".join(f'&"{k}": Vector3i({a}, {n}, {fps})' for k, (a, n, fps) in index.items())
    pts = ", ".join(f"{x:g}, {y:g}" for x, y in flames)
    (OUT / "hand_l_blender.tres").write_text(f'''[gd_resource type="Resource" script_class="HandAnimSet" format=3]

[ext_resource type="Script" path="res://player/hands/hand_anim_set.gd" id="1"]
[ext_resource type="Texture2D" path="res://player/hands/hand_l_blender.png" id="2"]
[ext_resource type="Texture2D" path="res://player/hands/hand_l_blender_n.png" id="3"]

[resource]
script = ExtResource("1")
texture = ExtResource("2")
normal_map = ExtResource("3")
columns = {COLUMNS}
rows = {rows}
clips = Dictionary[StringName, Vector3i]({{
{clips}
}})
flame = PackedVector2Array({pts})
''')


def build():
    frames, index = timeline()
    with tempfile.TemporaryDirectory() as tmp:
        jobs = [subprocess.Popen([sys.executable, __file__, "--worker", str(k), tmp],
                                 stdout=subprocess.DEVNULL) for k in range(WORKERS)]
        if any([j.wait() for j in jobs]):
            sys.exit("Falló un proceso de render")
        rows = math.ceil(len(frames) / COLUMNS)
        color = Image.new("RGBA", (COLUMNS * FRAME, rows * FRAME))
        normal = Image.new("RGB", color.size, (128, 128, 255))
        flames = []
        for i in range(len(frames)):
            d = np.load(Path(tmp) / f"{i:03d}.npz")
            at = (i % COLUMNS * FRAME, i // COLUMNS * FRAME)
            color.paste(Image.fromarray(d["color"]), at)
            normal.paste(Image.fromarray(d["normal"]), at)
            flames.append(d["flame"])
    color.save(OUT / "hand_l_blender.png")
    normal.save(OUT / "hand_l_blender_n.png")
    write_tres(index, flames, rows)
    save_blend(frames, index)
    print(f"{len(frames)} cuadros, {color.size}")


def preview(path):
    rig, ch = setup()
    sheet = Image.new("RGB", (FRAME * len(hand_poses.POSES), FRAME), (60, 90, 60))
    with tempfile.TemporaryDirectory() as tmp:
        for i, p in enumerate(hand_poses.POSES.values()):
            im = Image.fromarray(render(rig, ch, p, tmp)[0])
            sheet.paste(im, (i * FRAME, 0), im)
    sheet.resize((sheet.width * 3, sheet.height * 3), 0).save(path)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--poses")
    ap.add_argument("--worker", nargs=2)
    args = ap.parse_args()
    if args.worker:
        worker(int(args.worker[0]), args.worker[1])
    elif args.poses:
        preview(args.poses)
    else:
        build()
