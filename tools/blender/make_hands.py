"""Manos del mago en 3D: modelo, esqueleto, animaciones y textura, hechos con Blender.

    python3 -m venv /tmp/bl && /tmp/bl/bin/pip install bpy==5.2.6 Pillow numpy   # Python 3.13
    /tmp/bl/bin/python tools/blender/make_hands.py

Escribe `game/player/hands/wizard_hand.glb` (lo usa `HandsView3D`), `wizard_hand_skin.png` y
`art_source/blender/wizard_hand.blend` (para abrirlo en Blender: cada animación es una pista NLA).
Las poses y los clips están en `hand_clips.py`.
"""

from pathlib import Path

import bpy

import hand_model
import hand_poses
import hand_skin
from hand_clips import CLIPS, FPS

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "game/player/hands"
BLEND = ROOT / "art_source/blender/wizard_hand.blend"


def bake(rig, j):
    """Una acción por clip, en su propia pista NLA."""
    data = rig.animation_data_create()
    for name, (frames, _loop) in CLIPS.items():
        action = bpy.data.actions.new(name)
        data.action = action
        for i, p in enumerate(frames):
            hand_poses.apply(rig, p, j)
            for pb in rig.pose.bones:
                if pb.name == "sleeve":
                    continue  # la mece el juego
                if pb.name == "root":
                    pb.keyframe_insert("location", frame=i)
                else:
                    pb.keyframe_insert("rotation_quaternion", frame=i)
        data.action = None
        track = data.nla_tracks.new()
        track.name = name
        track.strips.new(name, 0, action)
        track.mute = name != "hold"


def main():
    rig, _hand, j = hand_model.build_scene()
    sc = bpy.context.scene
    sc.render.fps = FPS
    sc.frame_start, sc.frame_end = 0, max(len(f) for f, _ in CLIPS.values()) - 1
    bake(rig, j)
    hand_skin.paint(j).save(OUT / "wizard_hand_skin.png")
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND), compress=True)
    for t in rig.animation_data.nla_tracks:
        t.mute = False
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / "wizard_hand.glb"), export_format="GLB", export_animation_mode="NLA_TRACKS",
        export_frame_range=False, export_force_sampling=True, export_optimize_animation_size=True,
        export_yup=True, export_apply=False, export_tangents=False, export_image_format="NONE",
        export_def_bones=False)
    me = bpy.data.objects["Mano"].data
    print(f"{len(me.vertices)} vértices, {len(CLIPS)} animaciones")


if __name__ == "__main__":
    main()
