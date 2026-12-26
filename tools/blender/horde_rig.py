"""El esqueleto de los de la horda: huesos, pesos, poses y montaje del .glb.

Cada especie devuelve un `Beast`: la piel esculpida, sus piezas, sus huesos y sus animaciones. Aquí se
funde todo en una sola malla con huesos (ojos y párpados incluidos: en el juego es un solo dibujo por
bicho) y sale con las animaciones dentro.

Todos los huesos descansan sin girar, así que en una pose los giros van en los ejes del juego:
x > 0 echa hacia delante lo que cuelga (piernas, brazos) y hacia atrás lo que se yergue (cuello);
y > 0 gira hacia su izquierda; z > 0 inclina hacia su izquierda.

Atributos que lee `defense/foe_toon.gdshader`: UV.x vaivén, UV.y brillo (2 = luz propia, 3 = ojo),
alfa del color = dibujo de la piel (`PAT`), y UV2 + UV3.x = la posición en reposo, para que el dibujo
vaya pegado a la piel y no resbale al doblarse.
"""

import math

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

import critters as C
from kit import (
    Geo, anchor, ball, bake_object, bvh, dark, join, light, mix, new_scene, on_skin, preview, rgb, shade, sstep,
    to_blender,
)

FPS = 30
GLOW, EYE = 2.0, 3.0
# Dibujos de la piel (alfa del color x 10).
PAT = {"liso": 0.0, "escamas": 0.1, "pelo": 0.2, "piedra": 0.3, "veta": 0.4, "poros": 0.5, "metal": 0.6, "gel": 0.7}
SCLERA = rgb("#efe4cc")


def pat(g: Geo, name) -> Geo:
    g.pat = np.full(len(g.v), PAT[name])
    return g


def glowing(g: Geo) -> Geo:
    g.gloss = np.full(len(g.v), GLOW)
    return g


# --- Giros -----------------------------------------------------------------------------------


def euler(x=0.0, y=0.0, z=0.0):
    """Giro en grados; primero z, luego x y al final y (como el Euler YXZ de Godot)."""
    x, y, z = (math.radians(a) for a in (x, y, z))
    cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
    rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return ry @ rx @ rz


def _frame(d, pole):
    y = d / np.linalg.norm(d)
    x = np.cross(y, pole)
    x /= max(np.linalg.norm(x), 1e-9)
    return np.column_stack([x, y, np.cross(x, y)])


# --- Huesos ----------------------------------------------------------------------------------


class Skel:
    """Huesos con su cápsula (de la cabeza a la punta, con radio): de ahí salen los pesos."""

    def __init__(self):
        self.at, self.tip, self.r, self.parent = {}, {}, {}, {}

    def bone(self, name, parent, at, tip=None, r=0.0):
        """`r` = 0: no tira de la piel (ojos, piezas sueltas)."""
        self.at[name] = np.asarray(at, float)
        self.tip[name] = np.asarray(at if tip is None else tip, float)
        self.r[name], self.parent[name] = r, parent
        return self

    def pair(self, name, parent, at, tip=None, r=0.0):
        """La derecha (+X) y su reflejo. `parent` con «*» = el del mismo lado."""
        for s, side in ((1, "R"), (-1, "L")):
            f = np.array([s, 1, 1])
            self.bone(name + side, parent.replace("*", side), np.asarray(at, float) * f,
                      None if tip is None else np.asarray(tip, float) * f, r)
        return self

    def limb(self, names, parent, pts, radii):
        """Cadena por pares: un hueso por tramo de `pts`."""
        for i, n in enumerate(names):
            self.pair(n, parent if i == 0 else names[i - 1] + "*", pts[i], pts[i + 1], radii[i])
        return self

    @property
    def names(self):
        return list(self.at)

    def weights(self, v, only=None, sharp=4.0):
        """Pesos suaves por cercanía a cada cápsula; cuatro huesos por vértice como mucho."""
        names = self.names
        w = np.zeros((len(v), len(names)))
        for i, n in enumerate(names):
            if self.r[n] <= 0 or (only and n not in only):
                continue
            a, d = self.at[n], self.tip[n] - self.at[n]
            t = np.clip((v - a) @ d / max(d @ d, 1e-9), 0, 1)
            dist = np.linalg.norm(v - (a + t[:, None] * d), axis=1) / self.r[n]
            w[:, i] = 1.0 / (0.02 + dist**sharp)
        order = np.argsort(w, axis=1)[:, :-4]
        np.put_along_axis(w, order, 0.0, axis=1)
        w /= w.sum(axis=1, keepdims=True)
        w[w < 0.04] = 0.0
        return w / w.sum(axis=1, keepdims=True)

    def solid(self, n, bone):
        w = np.zeros((n, len(self.at)))
        w[:, self.names.index(bone)] = 1.0
        return w


# --- Poses -----------------------------------------------------------------------------------


class Pose:
    """Una pose: giros y desplazamientos respecto al reposo, con piernas que saben pisar."""

    def __init__(self, skel: Skel):
        self.s = skel
        self.rot = {n: np.eye(3) for n in skel.at}
        self.loc = {n: np.zeros(3) for n in skel.at}
        self.scl = {n: np.ones(3) for n in skel.at}

    def turn(self, name, x=0.0, y=0.0, z=0.0):
        self.rot[name] = self.rot[name] @ euler(x, y, z)
        return self

    def both(self, name, x=0.0, y=0.0, z=0.0):
        """Los dos lados en espejo: y, z > 0 abren hacia fuera en ambos."""
        self.turn(name + "R", x, -y, z)
        return self.turn(name + "L", x, y, -z)

    def move(self, name, x=0.0, y=0.0, z=0.0):
        self.loc[name] = self.loc[name] + (x, y, z)
        return self

    def grow(self, name, x=1.0, y=None, z=None):
        self.scl[name] = self.scl[name] * (x, x if y is None else y, x if z is None else z)
        return self

    def both_grow(self, name, k):
        return self.grow(name + "R", k).grow(name + "L", k)

    def world(self, name):
        p = self.s.parent[name]
        if p is None:
            return self.rot[name], self.s.at[name] + self.loc[name]
        r, o = self.world(p)
        return r @ self.rot[name], o + r @ (self.s.at[name] - self.s.at[p] + self.loc[name])

    def reach(self, names, target, foot=None, pole=(0, 0, -1)):
        """Dos huesos (`names`) llevan el tercero a `target` doblando hacia `pole`; `foot` es el giro
        del tercero en el mundo."""
        a, b, c = names
        s, pole = self.s, np.asarray(pole, float)
        pr, _ = self.world(s.parent[a])
        h = self.world(a)[1]
        d1, d2 = s.at[b] - s.at[a], s.at[c] - s.at[b]
        l1, l2 = np.linalg.norm(d1), np.linalg.norm(d2)
        t = np.asarray(target, float) - h
        ln = np.clip(np.linalg.norm(t), abs(l1 - l2) * 1.02 + 1e-4, (l1 + l2) * 0.998)
        t = t / max(np.linalg.norm(t), 1e-9)
        side = pole - t * (pole @ t)
        side /= max(np.linalg.norm(side), 1e-9)
        k = (l1**2 + ln**2 - l2**2) / (2 * ln)
        knee = h + t * k + side * math.sqrt(max(l1**2 - k**2, 0.0))
        end = h + t * ln
        ra = _frame(knee - h, pole) @ _frame(d1, pole).T
        rb = _frame(end - knee, pole) @ _frame(d2, pole).T
        self.rot[a], self.rot[b] = pr.T @ ra, ra.T @ rb
        self.rot[c] = rb.T @ (np.eye(3) if foot is None else foot)
        return self


# --- El bicho --------------------------------------------------------------------------------


class Beast(C.Model):
    """Lo que devuelve cada especie, además de lo de `critters.Model`:

    `extras`: piezas sueltas. Una `Geo` a secas sigue rígida al trozo de piel que toca; (Geo, "hueso")
    va con ese hueso; (Geo, "soft") se dobla con la piel; (Geo, {hueso: pesos}), a medida."""

    def __init__(self):
        super().__init__()
        self.skel = Skel()
        self.clips = {}  # nombre: (segundos, en bucle, función(pose, t 0..1))
        self.stride = 1.0  # lo que avanza en una vuelta de «walk» (en su tamaño)
        self.jaw = None  # función(pose) con la boca abierta del todo; None: boca dibujada
        self.pupil = (1.0, 1.0)  # ancho y alto del hueco de la pupila (rendija, barra)
        self.eye_on = "head"
        self.armor = []  # como `extras`: se cae al romperse
        self.inside = []  # lengua, paladar: sólo se ven con la boca abierta
        self.weigh = None  # función(vértices, pesos) que los retoca, si la cápsula más cercana no basta
        self.sling = None  # de dónde sale lo que lanza: (hueso, punto)


def _pupil_geo(r, ratio, iris, shape) -> Geo:
    """Pupila e iris: casquete pegado al ojo, mirando a -Z, con sus dos brillos."""
    pr = min(r * ratio * 1.12, r * 0.93)
    radii = [0.0, 0.35, 0.62, 0.66, 0.8, 0.93, 1.0]
    sides, top = 18, r * 1.035
    v, c = [], []
    for k, q in enumerate(radii):
        for j in range(sides):
            a = math.tau * j / sides
            m = 1.0 - sstep(0.5, 1.0, q)
            x = math.cos(a) * q * (1 + (shape[0] - 1) * m) * pr
            y = math.sin(a) * q * (1 + (shape[1] - 1) * m) * pr
            v.append([x, y, -math.sqrt(max(top**2 - x * x - y * y, 0.0))])
            if k <= 2:
                col = rgb("#120e1a")
            elif k < 5:
                col = mix(iris, light(iris, 0.5), 0.5 - 0.5 * math.sin(a))
                col = dark(col, 0.18) if j % 3 == 0 else col
            else:
                col = dark(iris, 0.65)
            c.append(np.asarray(col).reshape(3))
    f = [(k * sides + j, k * sides + (j + 1) % sides, (k + 1) * sides + (j + 1) % sides, (k + 1) * sides + j)
         for k in range(len(radii) - 1) for j in range(sides)]
    g = Geo(v, f)
    g.c = np.array(c)
    g.n = g.v / np.linalg.norm(g.v, axis=1)[:, None]
    parts = [g]
    for x, y, s in ((-0.32, 0.4, 0.27), (0.3, -0.34, 0.13)):
        o = np.array([x * pr, y * pr, 0])
        o[2] = -math.sqrt(top**2 - o @ o) * 1.012
        b = ball(o, (pr * s, pr * s, r * 0.03), 4, 8, None)
        parts.append(b.paint((1, 1, 1)))
    g = join(parts)
    g.gloss = np.full(len(g.v), EYE)
    return g


def _lid(color, open_deg, tilt) -> Geo:
    """El párpado, ya abierto como en reposo (el hueso lo cierra)."""
    g = C.lid_geo(color)
    r = euler(90.0 + open_deg, 0, tilt)
    g.v, g.n = g.v @ r.T, g.n @ r.T
    return g


def _bind(skel, tree, faces_w, item):
    """Pesos de una pieza: los de la piel que toca, un hueso, o punto a punto."""
    g, how = item if isinstance(item, tuple) else (item, None)
    if isinstance(how, dict):
        w = np.zeros((len(g.v), len(skel.at)))
        for b, k in how.items():
            w[:, skel.names.index(b)] = k
        return g, w
    if how and how != "soft":
        return g, skel.solid(len(g.v), how)
    near = [tree.find_nearest(Vector(p)) for p in g.v]
    if how == "soft":
        return g, np.array([faces_w[q[2]] for q in near])
    k = min(range(len(near)), key=lambda i: near[i][3])
    return g, np.repeat(faces_w[near[k][2]][None], len(g.v), axis=0)


def build(name, args, species, data, out):
    d = C.read_tres(data / f"{name}.tres")
    size, eye_r = d["size"], d["eye_radius"] / d["size"]
    root = new_scene()
    m: Beast = species[name](d, eye_r)
    sk = m.skel
    tree = bvh(m.skin)
    if m.cheeks:
        C.cheeks(m.skin, d, *m.cheeks)
    skin_w = sk.weights(m.skin.v)
    if m.weigh:
        skin_w = m.weigh(m.skin.v, skin_w)
    face_w = [skin_w[list(f)].mean(axis=0) for f in m.skin.f]
    parts, weights = [m.skin], [skin_w]

    def add(items):
        for e in items:
            if e is None or (isinstance(e, tuple) and e[0] is None):
                continue
            g, w = _bind(sk, tree, face_w, e)
            parts.append(g)
            weights.append(w)

    add(m.extras)
    n_body = sum(len(p.v) for p in parts)
    # La boca dibujada: al abrirse, el labio de abajo baja con la mandíbula.
    drop = 0.0
    if m.mouth:
        base, _ = on_skin(tree, 0.0, m.mouth["y"])
        shut, opened = C.mouth_geo(tree, **m.mouth, base=base)
        # Lo que se sale de la cara al abrirla no cuenta: el labio baja, no se va detrás.
        fall = np.clip(shut.v[:, 1] - opened[:, 1], 0.0, m.mouth["h"] * 1.9)
        drop = float(fall.max())
        w = sk.solid(len(shut.v), m.eye_on if m.eye_on in sk.at else "head") * (1 - fall / drop)[:, None]
        w[:, sk.names.index("jaw")] += fall / drop
        parts.append(shut.moved(base))
        weights.append(w)
        mouth_at = base
    else:
        mouth_at = sk.tip["jaw"]
    add([(t, "head") if not isinstance(t, tuple) else t for t in m.teeth] + m.inside)
    balls = []
    for i, (p, k) in enumerate(m.eyes):
        r = eye_r * k
        side = 1 if i == 0 else -1
        e = ball(p, r, 12, 18).paint(SCLERA, EYE)
        balls.append(e)
        lid = _lid(m.lid, d["lid_open_deg"], d["lid_tilt_deg"] * side)
        lid.v = lid.v * r
        for g, b in ((e, f"eye{i}"), (_pupil_geo(r, d["pupil_ratio"], d["iris_color"], m.pupil).moved(p), f"pupil{i}"),
                     (lid.moved(p), f"lid{i}")):
            parts.append(g)
            weights.append(sk.solid(len(g.v), b))
    body = join(parts)
    w = np.vstack(weights)
    shade(body, [join(parts[:1] + [p for p in parts[1:] if len(p.v)])], 0.3, m.ao, rays=28)
    armor = armor_w = None
    if m.armor:
        got = [_bind(sk, tree, face_w, e) for e in m.armor]
        armor = shade(join([g for g, _ in got]), [g for g, _ in got], 0.15, 0.45, rays=28)
        armor_w = np.vstack([q for _, q in got])
    top = body.v[:n_body, 1].max()

    rig = _armature(sk, size, root)
    _skinned("Body", body, w, sk, rig, size)
    if armor is not None:
        _skinned("Armor", armor, armor_w, sk, rig, size)
    xr = C.xray_geo(m, size, 0.45, top)
    xr.v = xr.v * size
    xray = bake_object("Xray", xr, root)
    xray["skip"] = 1
    c, r = m.hit
    anchor("Hit", root, np.asarray(c) * size, r * size)
    for i, (p, k) in enumerate(m.eyes):
        anchor(f"Eye{i}", root, np.asarray(p) * size, d["eye_radius"] * k)
    anchor("MouthAt", root, mouth_at * size)
    anchor("Top", root, (0, top * size, 0))
    anchor("Stride", root, (0, 0, m.stride * size))
    if m.sling:
        anchor("Sling_" + m.sling[0], root, np.asarray(m.sling[1]) * size)
    clips = dict(m.clips)
    opened = m.jaw or (lambda q: q.move("jaw", 0, -drop, 0))
    clips["mouth"] = (1.0, False, lambda q, t: opened(q) if t > 0.5 else None)
    _bake(rig, sk, clips, size)
    _export(out / f"{name}.glb", args.blend)
    if args.preview:
        args.preview.mkdir(parents=True, exist_ok=True)
        (getattr(args, "shoot", None) or preview)(args.preview / f"{name}.png", [], size)
    return m


def _armature(sk, size, root):
    data = bpy.data.armatures.new("Esqueleto")
    rig = bpy.data.objects.new("Rig", data)
    bpy.context.scene.collection.objects.link(rig)
    rig.parent = root
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for n in sk.names:
        b = data.edit_bones.new(n)
        b.head = to_blender(sk.at[n][None] * size)[0]
        b.tail = b.head + Vector((0, 0, 0.05 * size))
        b.roll = 0.0
        if sk.parent[n]:
            b.parent = data.edit_bones[sk.parent[n]]
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return rig


def _skinned(tag, g, w, sk, rig, size):
    rest = g.v.copy()
    g = g.copy()
    g.v = g.v * size
    ob = bake_object(tag, g, rig)
    me = ob.data
    # El dibujo, en el alfa, y la posición en reposo, en dos capas más de UV.
    col = me.color_attributes["Color"]
    col.data.foreach_set("color", np.column_stack([np.clip(g.c, 0, 1), g.pat]).ravel())
    idx = np.empty(len(me.loops), dtype=np.int32)
    me.loops.foreach_get("vertex_index", idx)
    for layer, pair in (("Rest0", (0, 1)), ("Rest1", (2, 2))):
        uv = me.uv_layers.new(name=layer)
        q = rest[:, pair].copy()
        q[:, 1] = 1.0 - q[:, 1]
        uv.data.foreach_set("uv", q[idx].ravel())
    for i, n in enumerate(sk.names):
        on = np.nonzero(w[:, i] > 0)[0]
        if len(on) == 0:
            continue
        grp = ob.vertex_groups.new(name=n)
        vals = np.round(w[on, i], 3)
        for val in np.unique(vals):
            grp.add(on[vals == val].tolist(), float(val), "REPLACE")
    mod = ob.modifiers.new("Rig", "ARMATURE")
    mod.object = rig
    return ob


def _bake(rig, sk, clips, size):
    """Una acción por animación, en su propia pista; sólo se apuntan los huesos que se mueven."""
    data = rig.animation_data_create()
    for name, (sec, _loop, fn) in clips.items():
        n = max(2, round(sec * FPS)) if name != "mouth" else 2
        poses = []
        for i in range(n + 1):
            p = Pose(sk)
            fn(p, i / n)
            poses.append(p)
        action = bpy.data.actions.new(name)
        data.action = action
        for b in sk.names:
            pb = rig.pose.bones[b]
            r = [Quaternion(Matrix(p.rot[b].tolist()).to_quaternion()) for p in poses]
            for k in range(1, len(r)):
                if r[k].dot(r[k - 1]) < 0:
                    r[k].negate()
            if any(abs(q.w) < 0.99999 for q in r):
                for i, q in enumerate(r):
                    pb.rotation_quaternion = q
                    pb.keyframe_insert("rotation_quaternion", frame=i)
            if any(np.abs(p.loc[b]).max() > 1e-5 for p in poses):
                for i, p in enumerate(poses):
                    pb.location = Vector(p.loc[b] * size)
                    pb.keyframe_insert("location", frame=i)
            if any(np.abs(p.scl[b] - 1).max() > 1e-4 for p in poses):
                for i, p in enumerate(poses):
                    pb.scale = Vector(p.scl[b])
                    pb.keyframe_insert("scale", frame=i)
            pb.matrix_basis = Matrix.Identity(4)
        data.action = None
        track = data.nla_tracks.new()
        track.name = name
        track.strips.new(name, 0, action)
        track.mute = True


def _export(path, blend_dir):
    sc = bpy.context.scene
    sc.render.fps = FPS
    tracks = bpy.data.objects["Rig"].animation_data.nla_tracks
    path.parent.mkdir(parents=True, exist_ok=True)
    if blend_dir:
        blend_dir.mkdir(parents=True, exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=str(blend_dir / (path.stem + ".blend")), compress=True)
    for t in tracks:
        t.mute = False
    bpy.ops.export_scene.gltf(
        filepath=str(path), export_format="GLB", export_materials="NONE", export_vertex_color="ACTIVE",
        export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True,
        export_animation_mode="NLA_TRACKS", export_frame_range=False, export_force_sampling=True,
        export_optimize_animation_size=True, export_optimize_animation_keep_anim_armature=False,
        export_yup=True, export_apply=False, export_tangents=False, export_def_bones=False,
        export_morph=False, export_influence_nb=4)
    for t in tracks:
        t.mute = True
    bpy.data.objects["Rig"].data.pose_position = "REST"
    tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" and not o.get("skip") for p in o.data.polygons)
    print(f"{path.name}: {tris} triángulos, {len(bpy.data.objects['Rig'].data.bones)} huesos, {path.stat().st_size // 1024} KB")
