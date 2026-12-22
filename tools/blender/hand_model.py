"""Modelo de la mano izquierda del mago en Blender: malla, huesos, pesos y materiales.

La malla sale de un campo de distancias (cápsulas y elipsoides fundidos) y se ata a un esqueleto
de 17 huesos. Medidas en milímetros: muñeca en el origen, dedos hacia +Z, palma hacia -Y (la
cámara) y pulgar hacia -X. Lo usa `make_hands.py`.
"""

import math

import bpy
import numpy as np
from mathutils import Matrix, Vector
from skimage import measure

FINGERS = ("index", "middle", "ring", "pinky")
# Nudillo, dirección (grados hacia +X), largos y radios de cada dedo.
FINGER_SHAPE = {
    "index": ((-30, 1, 80), -11.0, (43, 25, 20), (10.4, 10.3, 9.3, 7.2)),
    "middle": ((-10, 2, 84), -3.0, (48, 28, 21), (10.6, 10.5, 9.5, 7.4)),
    "ring": ((10, 1, 81), 6.0, (44, 26, 20), (10.2, 10.0, 9.0, 7.0)),
    "pinky": ((29, -2, 72), 16.0, (34, 19, 17), (9.2, 8.9, 8.0, 6.3)),
}
THUMB = (np.array((-20.0, -8, 14)), np.array((-49.0, -19, 48)), np.array((-65.0, -23, 79)),
         np.array((-71.0, -24, 102)))
THUMB_R = (14.5, 12.6, 11.2, 8.4)
STEP = 1.3
PARTS = 8.0


def unit(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


def chains():
    """Puntos de las articulaciones de cada dedo (4 por dedo)."""
    out = {"thumb": [np.array(p, float) for p in THUMB]}
    for name, (base, ang, lens, _r) in FINGER_SHAPE.items():
        d = np.array((math.sin(math.radians(ang)), 0, math.cos(math.radians(ang))))
        pts = [np.array(base, float)]
        for length in lens:
            pts.append(pts[-1] + d * length)
        out[name] = pts
    return out


def capsule(p, a, b, ra, rb):
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - t[:, None] * ab, axis=1) - (ra + (rb - ra) * t)


def ellipsoid(p, c, r):
    q = (p - np.array(c, float)) / np.array(r, float)
    k = np.linalg.norm(q, axis=1)
    return (k - 1.0) * min(r)


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def finger_sdf(p, pts, radii):
    d = None
    for i in range(3):
        seg = capsule(p, pts[i], pts[i + 1] if i < 2 else pts[3] - unit(pts[3] - pts[2]) * radii[3],
                      radii[i], radii[i + 1])
        d = seg if d is None else smin(d, seg, 2.5)
    # Nudillos un poco más anchos y yema carnosa.
    for i in (1, 2):
        d = smin(d, np.linalg.norm(p - pts[i], axis=1) - radii[i] * 1.06, 3.0)
    pad = pts[2] * 0.45 + pts[3] * 0.55 + np.array((0, -1.6, 0))
    return smin(d, np.linalg.norm(p - pad, axis=1) - radii[3] * 1.12, 4.0)


def hand_sdf(p):
    ch = chains()
    palm = capsule(p, np.array((0.0, 0, -50)), np.array((0.0, 0, 4)), 23, 22)
    # La muñeca es más ancha que gruesa.
    flat = p * np.array((1.0, 1.35, 1.0))
    palm = capsule(flat, np.array((0.0, 0, -50)), np.array((0.0, 0, 6)), 25, 24)
    carp = {"index": -13, "middle": -4, "ring": 6, "pinky": 14}
    for f in FINGERS:
        palm = smin(palm, capsule(p, np.array((carp[f], 0.0, 12)), ch[f][0], 14.5, 11.5), 9.0)
    palm = smin(palm, ellipsoid(p, (-25, -11, 36), (17, 13, 28)), 9.0)  # eminencia tenar
    palm = smin(palm, ellipsoid(p, (20, -8, 32), (13, 12, 30)), 9.0)  # hipotenar
    # Hueco de la palma y almohadillas bajo los dedos.
    palm = -smin(-palm, ellipsoid(p, (2, -27, 47), (17, 13, 26)), 9.0)
    for f in FINGERS:
        b = ch[f][0]
        palm = smin(palm, ellipsoid(p, (b[0], b[1] - 6, b[2] - 3), (9, 8, 9)), 6.0)
        palm = smin(palm, ellipsoid(p, (b[0], b[1] + 6, b[2]), (6.5, 7, 7)), 6.0)
    d = palm
    per = {}
    for f in FINGERS:
        per[f] = finger_sdf(p, ch[f], FINGER_SHAPE[f][3])
        d = np.where(per[f] < d + 40, smin(d, per[f], 4.5), d)
    per["thumb"] = finger_sdf(p, ch["thumb"], THUMB_R)
    d = smin(d, per["thumb"], 11.0)
    return d, palm, per


def polyline_dist(p, pts):
    d = np.full(len(p), 1e9)
    for a, b in zip(pts[:-1], pts[1:]):
        d = np.minimum(d, capsule(p, np.array(a, float), np.array(b, float), 0, 0))
    return d


def lines_and_nails(v, n, ch):
    """Rayas de la palma, pliegues de los dedos y uñas, pintados por vértice."""
    crease = np.zeros(len(v))
    nail = np.zeros(len(v))
    flat = v * np.array((1, 0, 1))
    palm_side = n[:, 1] < -0.15
    folds = [
        [(-33, 0, 62), (-20, 0, 64), (-8, 0, 57), (-1, 0, 42), (0, 0, 26), (-3, 0, 12)],  # de la vida
        [(-31, 0, 66), (-14, 0, 66), (4, 0, 57), (20, 0, 44)],  # de la cabeza
        [(-14, 0, 82), (-4, 0, 75), (12, 0, 70), (34, 0, 66)],  # del corazón
    ]
    for line in folds:
        d = polyline_dist(flat, line)
        crease = np.maximum(crease, np.where(palm_side, np.clip(1.7 - d, 0, 1), 0))
    # Tendones del dorso: apenas un tono más oscuro.
    for name in FINGERS[:3]:
        b = ch[name][0]
        d = polyline_dist(flat, [(b[0] * 0.92, 0, b[2] - 9), (b[0] * 0.62, 0, b[2] - 36)])
        crease = np.maximum(crease, np.where(n[:, 1] > 0.5, 0.38 * np.clip(2.2 - d, 0, 1), 0))
    for name, pts in ch.items():
        radii = THUMB_R if name == "thumb" else FINGER_SHAPE[name][3]
        back = np.array((-0.80, 0.56, -0.2)) if name == "thumb" else np.array((0.0, 1, 0))
        for i in (1, 2):
            axis = unit(pts[i + 1] - pts[i - 1])
            along = (v - pts[i]) @ axis
            near = np.linalg.norm(v - pts[i], axis=1) < radii[i] * 1.6
            facing = n @ unit(back - axis * (back @ axis))
            inner = near & (facing < -0.25)
            crease = np.maximum(crease, np.where(inner, np.clip(1.5 - np.abs(along), 0, 1), 0))
            outer = near & (facing > 0.75)
            for off in (-2.6, 2.6):
                crease = np.maximum(
                    crease, np.where(outer, 0.62 * np.clip(1.4 - np.abs(along - off), 0, 1), 0))
        axis = unit(pts[3] - pts[2])
        up = unit(back - axis * (back @ axis))
        side = np.cross(axis, up)
        r = radii[3]
        c = pts[3] - axis * r * 1.15
        q = np.stack([((v - c) @ side) / (r * 0.86), ((v - c) @ axis) / (r * 1.15)], 1)
        inside = (np.abs(q) ** 3).sum(1) ** (1 / 3)
        nail = np.maximum(nail, np.where((n @ up) > 0.3, np.clip((1.12 - inside) * 5, 0, 1), 0))
    return crease, nail


def bone_table(ch):
    """Nombre -> (cabeza, cola, padre)."""
    t = {"arm": ((0, 0, 0), (0, 0, -70), None), "hand": ((0, 0, 0), (0, 0, 70), "arm")}
    for name, pts in ch.items():
        for i in range(3):
            parent = "hand" if i == 0 else f"{name}_{i}"
            t[f"{name}_{i + 1}"] = (tuple(pts[i]), tuple(pts[i + 1]), parent)
    return t


def weights(v, palm, per, ch):
    """Peso de cada vértice en cada hueso, con mezcla corta alrededor de cada articulación."""
    names = list(bone_table(ch))
    w = {k: np.zeros(len(v)) for k in names}
    fingers = list(ch)
    d = np.stack([per[f] for f in fingers], 1)
    which = d.argmin(1)
    for i, f in enumerate(fingers):
        pts = ch[f]
        sel = which == i
        radii = THUMB_R if f == "thumb" else FINGER_SHAPE[f][3]
        soft0 = 13.0 if f == "thumb" else 8.0
        ts = []
        for j in range(3):
            prev = pts[j - 1] if j else (np.array((-6.0, -4, 0)) if f == "thumb" else pts[0] - unit(pts[1] - pts[0]) * 30)
            bis = unit(unit(pts[j + 1] - pts[j]) + unit(pts[j] - prev))
            s = soft0 if j == 0 else radii[j] * 0.75
            x = np.clip(((v - pts[j]) @ bis) / (2 * s) + 0.5, 0, 1)
            ts.append(x * x * (3 - 2 * x))
        # La base del dedo sólo manda donde la malla es ya dedo y no palma.
        own = np.clip((palm - per[f] + 9.0) / 12.0, 0, 1)
        a = ts[0] * own
        w[f"{f}_1"][sel] = (a * (1 - ts[1]))[sel]
        w[f"{f}_2"][sel] = (a * ts[1] * (1 - ts[2]))[sel]
        w[f"{f}_3"][sel] = (a * ts[1] * ts[2])[sel]
    total = sum(w.values())
    # Muñeca: por debajo manda el antebrazo.
    x = np.clip((v[:, 2] + 9) / 18, 0, 1)
    w["hand"] = (1 - total) * x
    w["arm"] = (1 - total) * (1 - x)
    return w


def aov_material(name, code, use_paint):
    """Material blanco difuso; por AOV salen el código del material y lo pintado por vértice."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    dif = nt.nodes.new("ShaderNodeBsdfDiffuse")
    dif.inputs["Color"].default_value = (1, 1, 1, 1)
    nt.links.new(dif.outputs[0], out.inputs["Surface"])
    ids = nt.nodes.new("ShaderNodeOutputAOV")
    ids.aov_name = "ids"
    val = nt.nodes.new("ShaderNodeCombineColor")
    val.inputs[0].default_value = code
    nt.links.new(val.outputs[0], ids.inputs["Color"])
    paint = nt.nodes.new("ShaderNodeOutputAOV")
    paint.aov_name = "paint"
    if use_paint:
        attr = nt.nodes.new("ShaderNodeAttribute")
        attr.attribute_name = "paint"
        nt.links.new(attr.outputs["Color"], paint.inputs["Color"])
    return m


def new_object(name, verts, faces, material, paint=None, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(map(float, q)) for q in verts], [], [tuple(map(int, f)) for f in faces])
    me.update()
    me.polygons.foreach_set("use_smooth", [smooth] * len(me.polygons))
    if paint is not None:
        a = me.attributes.new("paint", "FLOAT_COLOR", "POINT")
        a.data.foreach_set("color", np.c_[paint, np.ones(len(paint))].astype(np.float32).ravel())
    me.materials.append(material)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def lathe(rings, n=96):
    """Superficie de revolución elíptica: `rings` = (z, rx, ry[, función(theta) de radio extra])."""
    th = np.linspace(0, 2 * np.pi, n, endpoint=False)
    v, f = [], []
    for z, rx, ry, *bump in rings:
        e = bump[0](th) if bump else 0.0
        v.append(np.stack([(rx + e) * np.cos(th), (ry + e) * np.sin(th), np.full(n, float(z))], 1))
    for i in range(len(rings) - 1):
        for j in range(n):
            k = (j + 1) % n
            f.append((i * n + j, i * n + k, (i + 1) * n + k, (i + 1) * n + j))
    return np.concatenate(v), f, np.tile(th, len(rings))


def build_hand(mat):
    ax = [np.arange(a, b, STEP) for a, b in ((-92, 60), (-40, 32), (-46, 196))]
    g = np.stack(np.meshgrid(*ax, indexing="ij"), -1).reshape(-1, 3)
    d = hand_sdf(g)[0].reshape([len(a) for a in ax])
    v, f, n, _ = measure.marching_cubes(d, 0.0, spacing=(STEP,) * 3)
    v += np.array([a[0] for a in ax])
    n = -n if (n * (v - v.mean(0))).sum() < 0 else n
    ch = chains()
    _, palm, per = hand_sdf(v)
    w = weights(v, palm, per, ch)
    crease, nail = lines_and_nails(v, n, ch)
    names = list(ch)
    part = np.zeros(len(v))
    for i, name in enumerate(names):
        on = sum(w[f"{name}_{j}"] for j in (1, 2, 3)) > 0.5
        part[on] = (i + 1) / PARTS
    ob = new_object("Mano", v, f[:, ::-1], mat, np.stack([part, crease, nail], 1))
    for name, val in w.items():
        vg = ob.vertex_groups.new(name=name)
        for i in np.nonzero(val > 0.004)[0]:
            vg.add([int(i)], float(val[i]), "REPLACE")
    return ob, ch


def build_bracelet(gold, gem):
    prof = [(-37, 27, 23), (-38, 35, 31), (-37, 40, 36), (-34, 40.5, 36.5), (-31, 38, 34), (-29, 37.5, 33.5),
            (-9, 36, 32), (-7, 36.5, 32.5), (-5, 38.5, 34.5), (-2, 38, 34), (-1, 35, 31), (-2, 26, 22)]
    v, f, _ = lathe(prof)
    obs = [new_object("Brazalete", v, f, gold)]
    for i in range(8):
        a = math.pi / 2 + i * math.pi / 4
        big = i % 2 == 0
        c = Vector((36.8 * math.cos(a), 32.8 * math.sin(a), -19.5))
        r = 10.5 if big else 5.6
        for kind, rad, mat in (("Engaste", r + 2.2, gold), ("Gema", r, gem)):
            bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=1)
            ob = bpy.context.object
            ob.name = f"{kind}{i}"
            deep = rad * (0.42 if kind == "Engaste" else 0.72)
            normal = Vector((math.cos(a) / 36.8, math.sin(a) / 32.8, 0)).normalized()
            rot = normal.to_track_quat("Z", "Y").to_matrix().to_4x4()
            ob.matrix_world = Matrix.Translation(c) @ rot @ Matrix.Diagonal((rad, rad, deep, 1))
            bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
            ob.data.polygons.foreach_set("use_smooth", [True] * len(ob.data.polygons))
            ob.data.materials.append(mat)
            obs.append(ob)
    return obs


def build_sleeve(mat):
    """Manga con vuelo; los pliegues que cuelgan van pintados (raya negra que se afina)."""
    zs = np.linspace(-33, -330, 190)
    rings = []
    for z in zs:
        t = (-33 - z) / 200.0
        r = 35 + 15 * min(t, 1.0) ** 0.8 + 6 * t
        rings.append((z, r, r * 0.9, lambda th, t=t: 1.8 * min(t * 4, 1) * np.sin(5 * th + 5 * t)))
    v, f, th = lathe(rings, 160)
    t = np.repeat((-33 - zs), 160)
    paint = np.zeros((len(v), 3))
    # Pliegues en arco: cuelgan entre dos puntos y se repiten hacia abajo.
    rng = np.random.default_rng(7)
    for k in range(3):
        c = k * np.pi * 2 / 3 + 0.5
        for m in range(10):
            top = 6 + m * 31 + k * 11 + rng.uniform(-6, 6)
            half = rng.uniform(0.8, 1.35)
            dth = np.angle(np.exp(1j * (th - c - rng.uniform(-0.45, 0.45))))
            u = dth / half
            y = top + 34 * (1 - u ** 2) * min(1.0, 0.4 + m * 0.25) + 9 * u
            thick = 5.0 * np.clip(1 - np.abs(u + 0.25) ** 1.6, 0, 1) * rng.uniform(0.55, 1.15)
            on = (np.abs(u) < 1) & (np.abs(t - y) < thick)
            paint[on, 1] = 1.0
    return new_object("Manga", v, f, mat, paint)


def build_rig(ch):
    data = bpy.data.armatures.new("Esqueleto")
    rig = bpy.data.objects.new("Esqueleto", data)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (head, tail, parent) in bone_table(ch).items():
        b = data.edit_bones.new(name)
        b.head, b.tail = head, tail
        if parent:
            b.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return rig


def build_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    skin = aov_material("Piel", 0.25, True)
    gold = aov_material("Oro", 0.5, False)
    gem = aov_material("Gema", 0.75, False)
    cloth = aov_material("Tela", 1.0, True)
    hand, ch = build_hand(skin)
    worn = build_bracelet(gold, gem) + [build_sleeve(cloth)]
    rig = build_rig(ch)
    mod = hand.modifiers.new("Huesos", "ARMATURE")
    mod.object = rig
    mod.use_deform_preserve_volume = True
    smooth = hand.modifiers.new("Suavizar", "CORRECTIVE_SMOOTH")
    smooth.iterations = 8
    smooth.use_only_smooth = True
    hand.parent = rig
    for ob in worn:
        vg = ob.vertex_groups.new(name="arm")
        vg.add(list(range(len(ob.data.vertices))), 1.0, "REPLACE")
        ob.modifiers.new("Huesos", "ARMATURE").object = rig
        ob.parent = rig
    return rig, ch
