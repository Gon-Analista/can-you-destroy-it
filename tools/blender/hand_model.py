"""Modelo 3D de la mano izquierda del mago: malla, huesos, brazalete, manga y UV.

La mano parte de `generic-hand/left.glb` de WebXR Input Profiles (MIT, ver
`art_source/blender/generic_hand/`), con proporciones y pesos reales. Aquí se orienta, se suaviza,
se le cambia el esqueleto por uno con ejes limpios y se viste.
Metros. Muñeca en el origen, dedos hacia +Z, palma hacia -Y (el jugador) y pulgar hacia -X.
"""

import math
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

SOURCE = Path(__file__).resolve().parents[2] / "art_source/blender/generic_hand/left.glb"
FINGERS = ("index", "middle", "ring", "pinky")
# Zona de la textura (metros en X y Z) y su tamaño: palma a la izquierda, dorso a la derecha.
TEX_X = (-0.092, 0.068)
TEX_Z = (-0.04, 0.2)
# Dónde acaba la malla de la mano y sigue el antebrazo (lo tapa el brazalete).
CUFF = -0.021


def canonical(v):
    """De los ejes del GLB (en Blender) a los nuestros, con la muñeca en el origen."""
    d = Vector(v) - Vector((-0.037, -0.008, 0.056))
    return Vector((-d.y, -d.x, -d.z))


def joints(arm):
    """Articulaciones: 4 puntos por dedo (nudillo, media, punta, extremo) y la base del metacarpo."""
    head = {b.name: canonical(arm.matrix_world @ b.head_local) for b in arm.data.bones}
    out = {}
    for f in FINGERS:
        k = f"{f}-finger"
        out[f] = [head[f"{k}-metacarpal"], head[f"{k}-phalanx-proximal"],
                  head[f"{k}-phalanx-intermediate"], head[f"{k}-phalanx-distal"], head[f"{k}-tip"]]
    out["thumb"] = [head["thumb-metacarpal"], head["thumb-phalanx-proximal"],
                    head["thumb-phalanx-distal"], head["thumb-tip"]]
    for pts in out.values():
        pts[-1] = pts[-1] + (pts[-1] - pts[-2]).normalized() * 0.011
    return out


def bone_table(j):
    """Nombre -> (cabeza, cola, padre)."""
    t = {"root": (Vector((0, 0, -0.3)), Vector((0, 0, -0.2)), None),
         "arm": (Vector((0, 0, 0)), Vector((0, 0, -0.08)), "root"),
         "sleeve": (Vector((0, 0, -0.09)), Vector((0, 0, -0.17)), "arm"),
         "hand": (Vector((0, 0, 0)), Vector((0, 0, 0.06)), "arm")}
    for f in FINGERS:
        t[f"{f}_0"] = (j[f][0], j[f][1], "hand")
        for i in (1, 2, 3):
            t[f"{f}_{i}"] = (j[f][i], j[f][i + 1], f"{f}_{i - 1}")
    for i in (1, 2, 3):
        t[f"thumb_{i}"] = (j["thumb"][i - 1], j["thumb"][i], "hand" if i == 1 else f"thumb_{i - 1}")
    return t


def source_group(name):
    """Hueso nuevo que se queda con los pesos de cada hueso del GLB."""
    if name == "wrist":
        return "hand"
    part = {"metacarpal": 0, "proximal": 1, "intermediate": 2, "distal": 3, "tip": 3}
    finger, last = name.split("-")[0], name.split("-")[-1]
    if finger == "thumb":
        return f"thumb_{ {'metacarpal': 1, 'proximal': 2, 'distal': 3, 'tip': 3}[last]}"
    return f"{finger}_{part[last]}"


def smooth01(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def load_hand():
    """(vértices, caras, {hueso: pesos}, articulaciones) ya orientados y soldados."""
    bpy.ops.import_scene.gltf(filepath=str(SOURCE))
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    ob = next(o for o in bpy.data.objects if o.name.startswith("l_hand"))
    j = joints(arm)
    for v in ob.data.vertices:
        v.co = canonical(ob.matrix_world @ v.co)
    ob.parent = None
    ob.matrix_world = Matrix.Identity(4)
    ob.modifiers.clear()
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    # El GLB repite vértices en las costuras de UV y trae una tapa plana en la muñeca.
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-5)
    lid = [f for f in bm.faces if f.normal.z < -0.9 and f.calc_center_median().z < CUFF + 0.004]
    bmesh.ops.delete(bm, geom=lid, context="FACES")
    bmesh.ops.join_triangles(bm, faces=bm.faces, angle_face_threshold=0.7, angle_shape_threshold=0.9)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    sub = ob.modifiers.new("s", "SUBSURF")
    sub.levels = 1
    bpy.ops.object.modifier_apply(modifier="s")
    me = ob.data
    names = {g.index: source_group(g.name) for g in ob.vertex_groups}
    n = len(me.vertices)
    w = {}
    for v in me.vertices:
        for g in v.groups:
            w.setdefault(names[g.group], np.zeros(n))[v.index] += g.weight
    co = np.array([v.co for v in me.vertices])
    # Por debajo de la muñeca manda el antebrazo.
    up = smooth01((co[:, 2] + 0.016) / 0.03)
    w["arm"] = w["hand"] * (1 - up)
    w["hand"] = w["hand"] * up
    total = sum(w.values())
    w = {k: a / total for k, a in w.items()}
    # Dedos un poco más carnosos: a tamaño de juego se leen mejor.
    digits = sum(a for k, a in w.items() if k[-1] in "123")
    co += np.array([v.normal for v in me.vertices]) * (0.0011 * digits)[:, None]
    faces = [tuple(p.vertices) for p in me.polygons]
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    return co, faces, w, j


def tex_uv(x, z, back):
    """Punto de la textura para una posición (metros) de la palma o del dorso."""
    u = (x - TEX_X[0]) / (TEX_X[1] - TEX_X[0])
    v = (z - TEX_Z[0]) / (TEX_Z[1] - TEX_Z[0])
    return (min(max(u, 0.0), 1.0) + (1.0 if back else 0.0)) * 0.5, min(max(v, 0.0), 1.0)


def make_object(name, verts, faces, mat, groups=None, uv=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(map(float, v)) for v in verts], [], [tuple(map(int, f)) for f in faces])
    me.update()
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.materials.append(mat)
    layer = me.uv_layers.new(name="UVMap")
    if uv is not None:
        for p in me.polygons:
            for li in p.loop_indices:
                layer.data[li].uv = uv(me.vertices[me.loops[li].vertex_index].co, p.normal)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    for bone, val in (groups or {}).items():
        vg = ob.vertex_groups.new(name=bone)
        if np.isscalar(val):
            vg.add(list(range(len(verts))), float(val), "REPLACE")
        else:
            for i in np.nonzero(val > 0.003)[0]:
                vg.add([int(i)], float(val[i]), "REPLACE")
    return ob


def lathe(rings, n=64, fold=None):
    """Superficie de revolución elíptica: anillos (z, rx, ry). `fold(th, i)` da un radio extra."""
    th = np.linspace(0, 2 * np.pi, n, endpoint=False)
    v, f = [], []
    for i, (z, rx, ry) in enumerate(rings):
        e = fold(th, i) if fold else 0.0
        v.append(np.stack([(rx + e) * np.cos(th), (ry + e) * np.sin(th), np.full(n, z)], 1))
    for i in range(len(rings) - 1):
        for k in range(n):
            m = (k + 1) % n
            f.append((i * n + k, (i + 1) * n + k, (i + 1) * n + m, i * n + m))
    return np.concatenate(v), f


def ball(center, normal, radii, seg=16, rings=9):
    """Elipsoide apoyado en `center` con el eje corto en `normal`."""
    normal = Vector(normal).normalized()
    rot = normal.to_track_quat("Z", "Y").to_matrix()
    v, f = [], []
    for i in range(rings + 1):
        a = math.pi * i / rings
        for k in range(seg):
            b = 2 * math.pi * k / seg
            p = Vector((radii[0] * math.sin(a) * math.cos(b), radii[1] * math.sin(a) * math.sin(b),
                        radii[2] * math.cos(a)))
            v.append(Vector(center) + rot @ p)
    for i in range(rings):
        for k in range(seg):
            m = (k + 1) % seg
            f.append((i * seg + k, (i + 1) * seg + k, (i + 1) * seg + m, i * seg + m))
    return v, f


def build_skin(mat):
    co, faces, w, j = load_hand()

    def uv(p, n):
        return tex_uv(p.x, p.z, n.y > 0)

    hand = make_object("Mano", co, faces, mat, w, uv)
    # Antebrazo: sigue el borde de la mano por debajo del brazalete.
    rim = co[co[:, 2] < CUFF + 0.012]
    cx, cy = (rim[:, 0].max() + rim[:, 0].min()) / 2, (rim[:, 1].max() + rim[:, 1].min()) / 2
    rx, ry = np.ptp(rim[:, 0]) / 2, np.ptp(rim[:, 1]) / 2
    rings = [(CUFF + 0.004 - t * 0.2, rx * (0.97 + 0.35 * t), ry * (0.97 + 0.35 * t))
             for t in np.linspace(0, 1, 8)]
    v, f = lathe(rings, 40)
    v[:, 0] += cx
    v[:, 1] += cy
    fore = make_object("Antebrazo", v, f, mat, {"arm": 1.0}, lambda p, n: tex_uv(p.x, -0.035, n.y > 0))
    return hand, fore, j, (cx, cy, rx, ry)


def build_gold(mat, gem, wrist):
    """Brazalete con una gema grande en el dorso, otra en la palma y remaches."""
    cx, cy, rx, ry = wrist
    prof = [(-0.0135, -0.003), (-0.013, 0.0035), (-0.016, 0.0062), (-0.022, 0.0062), (-0.0245, 0.0036),
            (-0.042, 0.0044), (-0.0445, 0.007), (-0.0485, 0.007), (-0.0505, 0.004), (-0.0505, -0.002)]
    v, f = lathe([(z, rx + e, ry + e) for z, e in prof], 64)
    v[:, 0] += cx
    v[:, 1] += cy
    obs = [make_object("Brazalete", v, f, mat, {"arm": 1.0})]
    z = -0.0335
    for i in range(10):
        a = math.pi / 2 + i * math.pi / 5
        big = i in (0, 5)
        p = Vector((cx + (rx + 0.004) * math.cos(a), cy + (ry + 0.004) * math.sin(a), z))
        n = Vector((math.cos(a) / rx, math.sin(a) / ry, 0))
        if big:
            v, f = ball(p, n, (0.0125, 0.0125, 0.004))
            obs.append(make_object(f"Engaste{i}", v, f, mat, {"arm": 1.0}))
            v, f = ball(p, n, (0.0098, 0.0098, 0.0082))
            obs.append(make_object(f"Gema{i}", v, f, gem, {"arm": 1.0}))
        else:
            v, f = ball(p, n, (0.0036, 0.0036, 0.003), 10, 6)
            obs.append(make_object(f"Gema{i}", v, f, gem, {"arm": 1.0}))
    return obs


def build_ring(j, mat, gem):
    """Anillo en el dedo corazón, a media falange."""
    a, b = j["middle"][1], j["middle"][2]
    axis = (b - a).normalized()
    c = a.lerp(b, 0.50) + Vector((0, 0.0005, 0))
    rot = axis.to_track_quat("Z", "Y").to_matrix()
    v, f = lathe([(-0.0030, 0.0088, 0.0088), (-0.0030, 0.0114, 0.0114), (0, 0.0122, 0.0122),
                  (0.0030, 0.0114, 0.0114), (0.0030, 0.0088, 0.0088)], 28)
    v = [c + rot @ Vector(p) for p in v]
    f = [tuple(reversed(q)) for q in f]
    ring = make_object("Anillo", v, f, mat, {"middle_1": 1.0})
    v, f = ball(c + Vector((0, 0.0118, 0)), (0, 1, 0), (0.0042, 0.0050, 0.0034), 12, 7)
    return [ring, make_object("GemaAnillo", v, f, gem, {"middle_1": 1.0})]


def build_nails(j, mat, tree):
    """Uñas: cápsulas finas apoyadas en la piel, sobre cada punta."""
    obs = []
    for name, pts in j.items():
        axis = (pts[-1] - pts[-2]).normalized()
        back = Vector((-0.62, 0.78, 0.05)) if name == "thumb" else Vector((0, 1, 0))
        up = (back - axis * back.dot(axis)).normalized()
        c = pts[-1] - axis * (0.0105 if name != "thumb" else 0.0125)
        hit = tree.ray_cast(c + up * 0.03, -up)
        if hit[0] is None:
            continue
        side = axis.cross(up).normalized()
        wide = 0.0050 if name != "thumb" else 0.0064
        if name == "pinky":
            wide = 0.0042
        long = wide * 1.35
        rot = Matrix((side, axis, up)).transposed()
        v, f = [], []
        n = 9
        for a in range(n):
            for b in range(n):
                s, t = a / (n - 1) * 2 - 1, b / (n - 1) * 2 - 1
                # Cuadrado redondeado y combado.
                x, y = s * math.sqrt(1 - t * t * 0.42), t * math.sqrt(1 - s * s * 0.42)
                h = 0.0010 - 0.0030 * x * x - 0.0007 * y * y
                v.append(hit[0] + rot @ Vector((x * wide, y * long, h)))
        for a in range(n - 1):
            for b in range(n - 1):
                f.append((a * n + b, a * n + n + b, a * n + n + b + 1, a * n + b + 1))
        obs.append(make_object(f"Una_{name}", v, f, mat, {f"{name}_3": 1.0}))
    return obs


def build_sleeve(cloth, trim, wrist):
    """Manga acampanada: boca ancha con ribete dorado, pliegues de verdad y forro."""
    cx, cy, rx, _ry = wrist
    zs = np.concatenate([np.linspace(-0.066, -0.10, 8), np.linspace(-0.115, -0.46, 22)])

    def radius(z):
        t = (-0.066 - z) / 0.4
        return 0.056 - 0.012 * smooth01(t * 7) + 0.046 * max(t - 0.1, 0) ** 0.9

    def fold(th, i, gain=1.0):
        t = i / 29
        deep = 0.0050 * (1 - 0.35 * t) * gain
        return deep * (np.sin(5 * th + 0.6 + 2.0 * t) + 0.55 * np.sin(8 * th - 1.1 - 3.0 * t)
                       + 0.4 * np.sin(3 * th + 5 * t))

    rings = [(z, radius(z), radius(z) * 0.92) for z in zs]
    outer, f = lathe(rings, 96, fold)
    # Pliegues en arco que cuelgan de la boca hacia abajo.
    ang = np.arctan2(outer[:, 1], outer[:, 0])
    wave = np.sin((outer[:, 2] + 0.02 * np.cos(2 * ang + 0.7)) * 150.0) * smooth01((-0.095 - outer[:, 2]) / 0.05)
    outer[:, :2] *= (1 + 0.035 * wave)[:, None]
    inner, fi = lathe([(z + 0.0006, r * 0.95, r2 * 0.95) for z, r, r2 in rings[:9]], 96, fold)
    k = len(outer)
    v = np.concatenate([outer, inner])
    f = f + [tuple(reversed([q + k for q in face])) for face in fi]
    f += [(i, k + i, k + (i + 1) % 96, (i + 1) % 96) for i in range(96)]
    v[:, 0] += cx
    v[:, 1] += cy

    def sway(co):
        # La boca se mece con el hueso `sleeve`; hacia el codo, no.
        return smooth01((np.asarray(co)[:, 2] + 0.17) / 0.09)

    s = sway(v)
    # UV: v = altura, para que el sombreador dibuje las runas del puño y degrade la tela.
    ob = make_object("Manga", v, f, cloth, {"sleeve": s, "arm": 1 - s},
                     lambda p, n: ((math.atan2(p.y - cy, p.x - cx) / math.tau) % 1.0,
                                   (p.z + 0.46) / 0.394))
    th_ring = [(-0.0635, 0.0), (-0.0625, 0.0022), (-0.0645, 0.0040), (-0.0735, 0.0036), (-0.0755, 0.0018),
               (-0.0755, -0.001)]
    v, f = lathe([(z, radius(max(-0.066, z) if z > -0.066 else z) + e, radius(min(z, -0.066)) * 0.92 + e)
                  for z, e in th_ring], 96, lambda th, i: fold(th, 1))
    v[:, 0] += cx
    v[:, 1] += cy
    hem = make_object("Ribete", v, f, trim, {"sleeve": 1.0})
    return [ob, hem]


def build_rig(j):
    data = bpy.data.armatures.new("Esqueleto")
    rig = bpy.data.objects.new("Esqueleto", data)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (head, tail, parent) in bone_table(j).items():
        b = data.edit_bones.new(name)
        b.head, b.tail = head, tail
        if parent:
            b.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return rig


def material(name, color, rough=0.6, metal=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m


def build_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    skin = material("Piel", (0.86, 0.47, 0.32))
    gold = material("Oro", (0.85, 0.5, 0.1), 0.35, 0.6)
    gem = material("Gema", (0.05, 0.35, 0.85), 0.15)
    nail = material("Una", (0.95, 0.66, 0.55), 0.3)
    cloth = material("Tela", (0.12, 0.015, 0.1), 0.9)
    trim = material("Ribete", (0.85, 0.5, 0.1), 0.35, 0.6)
    hand, fore, j, wrist = build_skin(skin)
    from mathutils.bvhtree import BVHTree

    tree = BVHTree.FromPolygons([v.co for v in hand.data.vertices],
                                [tuple(p.vertices) for p in hand.data.polygons])
    obs = [hand, fore] + build_gold(gold, gem, wrist) + build_ring(j, gold, gem)
    obs += build_nails(j, nail, tree) + build_sleeve(cloth, trim, wrist)
    rig = build_rig(j)
    # Una sola malla: el esqueleto la mueve entera en una pasada.
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = hand
    bpy.ops.object.join()
    hand.name = "Mano"
    hand.modifiers.new("Huesos", "ARMATURE").object = rig
    hand.parent = rig
    return rig, hand, j
