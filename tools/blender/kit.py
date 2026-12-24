"""Piezas comunes para modelar criaturas en Blender por código (lo usan critters.py y owls.py).

Se modela en coordenadas de Godot (Y arriba, el frente es -Z, metros); `obj()` las pasa a las de
Blender y el exportador de glTF las devuelve igual. Cada vértice lleva:
  - color sRGB tal cual (los shaders toon del juego ya lo pasan a lineal), con la oclusión pintada;
  - UV.x = cuánto se mece (hojas, pelo, antenas) y UV.y = cuánto brilla (baba, cuernos, dientes).
"""

import math
import re
from pathlib import Path

import bpy  # antes que bmesh: es quien lo trae
import bmesh  # isort: skip
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[2]
UP = np.array([0.0, 1.0, 0.0])


# --- Datos del juego -------------------------------------------------------------------------


def read_tres(path: Path) -> dict:
    """Números y colores (sRGB) de un .tres del juego: la especie se sigue ajustando ahí."""
    out = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        m = re.match(r"(\w+) = Color\(([^)]*)\)", line)
        if m:
            out[m[1]] = np.array([float(v) for v in m[2].split(",")][:3])
            continue
        m = re.match(r"(\w+) = (-?[\d.]+)$", line)
        if m:
            out[m[1]] = float(m[2])
    return out


def rgb(hexa: str) -> np.ndarray:
    h = hexa.lstrip("#")
    return np.array([int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)])


def dark(c, k):
    return np.asarray(c) * (1.0 - k)


def light(c, k):
    c = np.asarray(c)
    return c + (1.0 - c) * k


def mix(a, b, k):
    k = np.clip(np.asarray(k, dtype=float), 0.0, 1.0)
    if k.ndim:
        k = k[..., None]
    return np.asarray(a) * (1.0 - k) + np.asarray(b) * k


def sstep(a, b, x):
    t = np.clip((np.asarray(x, dtype=float) - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


# --- Mallas sueltas (vértices y caras en coordenadas de Godot) -------------------------------


class Geo:
    """Una pieza: vértices (n,3), caras y sus atributos por vértice."""

    def __init__(self, v, f):
        self.v = np.asarray(v, dtype=float)
        self.f = [tuple(int(i) for i in t) for t in f]
        self.c = np.ones((len(self.v), 3))
        self.sway = np.zeros(len(self.v))
        self.gloss = np.zeros(len(self.v))
        self.n = None  # normales a medida (el pelo las toma del cuerpo)
        self.pat = np.zeros(len(self.v))  # dibujo de world/terrain.gdshader (va en el alfa)

    def paint(self, color, gloss=0.0, sway=0.0):
        n = len(self.v)
        self.c = np.broadcast_to(np.asarray(color, dtype=float), (n, 3)).copy()
        self.gloss = np.broadcast_to(np.asarray(gloss, dtype=float), (n,)).copy()
        self.sway = np.broadcast_to(np.asarray(sway, dtype=float), (n,)).copy()
        return self

    def moved(self, offset):
        g = self.copy()
        g.v = g.v + np.asarray(offset)
        return g

    def copy(self):
        g = Geo(self.v.copy(), self.f)
        g.c, g.sway, g.gloss = self.c.copy(), self.sway.copy(), self.gloss.copy()
        g.n = None if self.n is None else self.n.copy()
        g.pat = self.pat.copy()
        return g

    def mirrored(self):
        g = self.copy()
        g.v[:, 0] *= -1.0
        g.f = [t[::-1] for t in g.f]
        if g.n is not None:
            g.n[:, 0] *= -1.0
        return g


def join(parts) -> Geo:
    parts = [p for p in parts if p is not None]
    faces, base = [], 0
    for p in parts:
        faces += [tuple(i + base for i in t) for t in p.f]
        base += len(p.v)
    g = Geo(np.vstack([p.v for p in parts]), faces)
    g.c = np.vstack([p.c for p in parts])
    g.sway = np.concatenate([p.sway for p in parts])
    g.gloss = np.concatenate([p.gloss for p in parts])
    g.pat = np.concatenate([p.pat for p in parts])
    if any(p.n is not None for p in parts):
        g.n = np.vstack([p.n if p.n is not None else normals(p) for p in parts])
    return g


def basis(axis, hint=UP):
    """Tres ejes ortonormales con el segundo a lo largo de `axis`."""
    y = np.asarray(axis, dtype=float)
    y = y / np.linalg.norm(y)
    if abs(np.dot(y, hint)) > 0.95:
        hint = np.array([0.0, 0.0, -1.0])
    x = np.cross(y, hint)
    x /= np.linalg.norm(x)
    return np.array([x, y, np.cross(x, y)])


def ball(center, radii, rings=8, sides=12, axis=None) -> Geo:
    """Elipsoide; `axis` inclina su eje Y."""
    r = np.broadcast_to(np.asarray(radii, dtype=float), (3,))
    v = [[0, -1, 0]]
    for i in range(1, rings):
        a = math.pi * i / rings
        for j in range(sides):
            b = math.tau * j / sides
            v.append([math.cos(b) * math.sin(a), -math.cos(a), math.sin(b) * math.sin(a)])
    v.append([0, 1, 0])
    v = np.array(v) * r
    if axis is not None:
        v = v @ basis(axis)
    return Geo(v + np.asarray(center), _ring_faces(rings - 1, sides))


def _ring_faces(n_rings, sides):
    f = []
    last = 1 + n_rings * sides
    for j in range(sides):
        k = (j + 1) % sides
        f.append((0, 1 + j, 1 + k))
        for i in range(n_rings - 1):
            a, b = 1 + i * sides, 1 + (i + 1) * sides
            f.append((a + j, b + j, b + k, a + k))
        f.append((last, last - sides + k, last - sides + j))
    return f


def spline(pts, n):
    """Catmull-Rom por `pts` (filas), `n` muestras."""
    p = np.asarray(pts, dtype=float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for t in np.linspace(0, len(p) - 3 - 1e-9, n):
        i = int(t)
        u = t - i
        a, b, c, d = p[i : i + 4]
        out.append(
            0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u**2)
            + 0.5 * (3 * b - a - 3 * c + d) * u**3
        )
    return np.array(out)


def tube(pts, radii, n=8, sides=8, flat=1.0, hint=UP) -> Geo:
    """Tubo que sigue `pts` con radio por punto; `flat` aplasta uno de los ejes (hojas, plumas)."""
    path = spline(np.column_stack([np.asarray(pts, float), np.asarray(radii, float)]), n)
    c, r = path[:, :3], np.maximum(path[:, 3], 1e-4)
    d = np.gradient(c, axis=0)
    v = [c[0] - d[0] / np.linalg.norm(d[0]) * r[0] * 0.6]
    for i in range(n):
        x, _, z = basis(d[i], hint)
        for j in range(sides):
            a = math.tau * j / sides
            v.append(c[i] + (x * math.cos(a) + z * math.sin(a) * flat) * r[i])
    v.append(c[-1] + d[-1] / np.linalg.norm(d[-1]) * r[-1] * 0.6)
    g = Geo(v, _ring_faces(n, sides))
    g.along = np.concatenate([[0.0], np.repeat(np.linspace(0, 1, n), sides), [1.0]])
    return g


# --- Blender ---------------------------------------------------------------------------------


def to_blender(v):
    v = np.asarray(v)
    return np.column_stack([v[:, 0], -v[:, 2], v[:, 1]])


def from_blender(v):
    return np.column_stack([v[:, 0], v[:, 2], -v[:, 1]])


def _mesh(g: Geo, name="tmp"):
    me = bpy.data.meshes.new(name)
    me.from_pydata(to_blender(g.v).tolist(), [], g.f)
    me.validate()
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    return me


def sculpt(parts, voxel, tris, smooth=6, cut_floor=None) -> Geo:
    """Funde las piezas en una sola piel (remallado por vóxeles), la alisa y la reduce a `tris`."""
    ob = bpy.data.objects.new("sculpt", _mesh(join(parts)))
    bpy.context.scene.collection.objects.link(ob)
    m = ob.modifiers.new("remesh", "REMESH")
    m.mode = "VOXEL"
    m.voxel_size = voxel
    m = ob.modifiers.new("smooth", "SMOOTH")
    m.factor = 0.5
    m.iterations = smooth
    g = _evaluated(ob)
    if cut_floor is not None:
        # Base plana y mullida: lo que baja del suelo se apoya en él.
        low = g.v[:, 1] < cut_floor
        g.v[low, 1] = cut_floor + (g.v[low, 1] - cut_floor) * 0.05
    bpy.data.objects.remove(ob)
    return decimate(g, tris)


def decimate(g: Geo, tris) -> Geo:
    ob = bpy.data.objects.new("decimate", _mesh(g))
    bpy.context.scene.collection.objects.link(ob)
    n = sum(len(f) - 2 for f in g.f)
    m = ob.modifiers.new("decimate", "DECIMATE")
    m.ratio = min(1.0, tris / n)
    out = _evaluated(ob)
    bpy.data.objects.remove(ob)
    return out


def _evaluated(ob) -> Geo:
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    me = ev.to_mesh()
    v = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", v)
    g = Geo(from_blender(v.reshape(-1, 3)), [tuple(p.vertices) for p in me.polygons])
    ev.to_mesh_clear()
    return g


def chisel(g: Geo, planes, hard=0.75, wear=0.2, seed=1) -> Geo:
    """Talla la pieza en unas `planes` caras planas, como madera o piedra trabajada a gubia: agrupa
    los triángulos por hacia dónde miran, lleva cada vértice a los planos que toca (así las aristas
    salen rectas) y aclara los cantos, gastados. `hard`: 0 = normales suaves, 1 = caras planas."""
    f = np.array([(t[0], t[i], t[i + 1]) for t in g.f for i in range(1, len(t) - 1)])
    # Todos los triángulos hacia fuera, que es como los deja `normals`.
    smooth = normals(g)
    p = g.v[f]
    nn = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    area = np.linalg.norm(nn, axis=1)
    ok = area > 1e-10
    f, p, nn, area = f[ok], p[ok], nn[ok], area[ok]
    nn = nn / area[:, None]
    nn *= np.where(np.einsum("ij,ij->i", nn, smooth[f].sum(axis=1)) < 0, -1.0, 1.0)[:, None]
    mid = p.mean(axis=1)
    reach = np.sqrt(area.sum() * 0.5 / planes)
    rng = np.random.default_rng(seed)
    pick = rng.choice(len(f), planes, replace=False, p=area / area.sum())
    cn, cp = nn[pick], mid[pick]
    for _ in range(14):
        cost = 2.2 * (1.0 - nn @ cn.T) + ((mid[:, None] - cp[None]) ** 2).sum(axis=2) / reach**2 * 0.35
        own = cost.argmin(axis=1)
        for k in range(planes):
            m = own == k
            if m.any():
                s = (nn[m] * area[m, None]).sum(axis=0)
                cn[k] = s / max(np.linalg.norm(s), 1e-9)
                cp[k] = np.average(mid[m], axis=0, weights=area[m])
    touch = [set() for _ in g.v]
    for t, k in zip(f, own):
        for i in t:
            touch[i].add(int(k))
    v = g.v.copy()
    edge = np.zeros(len(v))
    for i, ks in enumerate(touch):
        if not ks:
            continue
        ks = list(ks)
        a = cn[ks]
        lim = 0.04
        x = np.linalg.solve(a.T @ a + np.eye(3) * lim, a.T @ (a * cp[ks]).sum(axis=1) + lim * g.v[i])
        step = x - g.v[i]
        far = np.linalg.norm(step)
        # En lo fino (puntas, faldones) se tocan planos opuestos: ahí casi no se mueve.
        room = reach * (0.35 if (a @ a.T).min() > 0.0 else 0.05)
        v[i] = g.v[i] + step * min(1.0, room / max(far, 1e-9))
        if len(ks) > 1:
            out = a.mean(axis=0)
            # Sólo los cantos que sobresalen (los pliegues los oscurece `shade`).
            if ((cp[ks] - v[i]) @ out).mean() < 0:
                edge[i] = np.clip((1.0 - (a @ a.T).min()) * 2.2, 0.0, 1.0)
    slot, idx, on, faces = {}, [], [], []
    for t, k in zip(f, own):
        q = []
        for i in t:
            key = (int(i), int(k))
            if key not in slot:
                slot[key] = len(idx)
                idx.append(int(i))
                on.append(smooth[i] * (1.0 - hard) + cn[k] * hard)
            q.append(slot[key])
        faces.append(q)
    o = Geo(v[idx], faces)
    o.n = np.array(on)
    o.n /= np.linalg.norm(o.n, axis=1)[:, None]
    o.c = g.c[idx] * (1.0 + edge[idx, None] * wear) + edge[idx, None] * wear * 0.12
    o.gloss, o.sway, o.pat = g.gloss[idx], g.sway[idx], g.pat[idx]
    return o


def facet(g: Geo) -> Geo:
    """Caras planas de verdad, para piezas pequeñas (plumas, mechones, cuernos)."""
    v, f, n, idx = [], [], [], []
    ref = g.n if g.n is not None else normals(g)
    for t in g.f:
        t = list(t)
        p = g.v[t]
        nn = sum(np.cross(p[i] - p[0], p[i + 1] - p[0]) for i in range(1, len(t) - 1))
        ln = np.linalg.norm(nn)
        if ln < 1e-12:
            continue
        nn = nn / ln * (1.0 if nn @ ref[t].sum(axis=0) >= 0 else -1.0)
        f.append(range(len(v), len(v) + len(t)))
        v += list(p)
        n += [nn] * len(t)
        idx += t
    o = Geo(np.array(v), f)
    o.n = np.array(n)
    o.c, o.gloss, o.sway, o.pat = g.c[idx], g.gloss[idx], g.sway[idx], g.pat[idx]
    return o


def normals(g: Geo):
    me = _mesh(g)
    n = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("normal", n)
    bpy.data.meshes.remove(me)
    return from_blender(n.reshape(-1, 3))


def bvh(*geos) -> BVHTree:
    g = join(geos)
    return BVHTree.FromPolygons([Vector(p) for p in g.v], g.f)


def on_skin(tree, x, y, lift=0.0):
    """Punto de la cara (mirando desde el frente, -Z) en (x, y), levantado `lift` hacia fuera."""
    hit, n, _, _ = tree.ray_cast(Vector((x, y, -5.0)), Vector((0, 0, 1)))
    if hit is None:
        hit, n, _, _ = tree.find_nearest(Vector((x, y, -0.3)))
    if n.z > 0:
        n = -n
    return np.array(hit + n * lift), np.array(n)


def shade(g: Geo, blockers, reach, strength=0.6, rays=40) -> Geo:
    """Oclusión ambiental horneada en el color: pliegues, axilas y bajo los párpados, más oscuros
    y algo más fríos."""
    tree = bvh(*blockers)
    n = g.n if g.n is not None else normals(g)
    rng = np.random.default_rng(7)
    d = rng.normal(size=(rays, 3))
    d /= np.linalg.norm(d, axis=1)[:, None]
    ao = np.zeros(len(g.v))
    for i, (p, nn) in enumerate(zip(g.v, n)):
        start = Vector(p + nn * reach * 0.04)
        tot = hit = 0.0
        for r in d:
            w = float(np.dot(r, nn))
            if w < 0.0:
                r, w = -r, -w
            tot += w
            _, _, _, dist = tree.ray_cast(start, Vector(r), reach)
            if dist is not None:
                hit += w * (1.0 - dist / reach)
        ao[i] = hit / tot
    k = np.clip(ao * strength * 1.6, 0.0, strength)[:, None]
    g.c = g.c * (1.0 - k * np.array([1.0, 0.92, 0.8]))
    return g


def bake_object(name, g: Geo, parent, at=(0, 0, 0), morph=None):
    """Objeto final con color, UV (vaivén, brillo) y normales suaves; `morph` = forma «Open»."""
    if g.n is None:
        me = _mesh(g, name)
    else:
        # Con normales a medida las caras vienen sueltas: se orientan según ellas.
        faces = []
        for t in g.f:
            p = g.v[list(t)]
            nn = sum(np.cross(p[i] - p[0], p[i + 1] - p[0]) for i in range(1, len(t) - 1))
            faces.append(tuple(t) if nn @ g.n[list(t)].sum(axis=0) >= 0 else tuple(t[::-1]))
        me = bpy.data.meshes.new(name)
        me.from_pydata(to_blender(g.v).tolist(), [], faces)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.parent = parent
    ob.location = to_blender(np.array([at]))[0]
    me.shade_smooth()
    col = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    col.data.foreach_set("color", np.column_stack([np.clip(g.c, 0, 1), np.ones(len(g.v))]).ravel())
    me.color_attributes.active_color = col
    uv = me.uv_layers.new(name="UVMap")
    idx = np.empty(len(me.loops), dtype=np.int32)
    me.loops.foreach_get("vertex_index", idx)
    # El exportador da la vuelta a V.
    uv.data.foreach_set("uv", np.column_stack([g.sway, 1.0 - g.gloss])[idx].ravel())
    if g.n is not None:
        me.normals_split_custom_set_from_vertices(to_blender(g.n).tolist())
    if morph is not None:
        ob.shape_key_add(name="Basis", from_mix=False)
        key = ob.shape_key_add(name="Open", from_mix=False)
        key.data.foreach_set("co", to_blender(morph).ravel())
        key.value = 0.0
    return ob


def anchor(name, parent, at, scale=1.0):
    """Punto de anclaje para el juego (ojos, boca, caderas); su escala lleva el radio."""
    ob = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(ob)
    ob.parent = parent
    ob.location = to_blender(np.array([at]))[0]
    ob.scale = (scale,) * 3
    return ob


def new_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    root = bpy.data.objects.new("Root", None)
    bpy.context.scene.collection.objects.link(root)
    return root


def export(path: Path, blend_dir: Path | None = None):
    path.parent.mkdir(parents=True, exist_ok=True)
    tris = sum(
        len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons
    )
    bpy.ops.export_scene.gltf(
        filepath=str(path),
        export_format="GLB",
        export_materials="NONE",
        export_vertex_color="ACTIVE",
        export_all_vertex_colors=False,
        export_active_vertex_color_when_no_material=True,
        export_animations=False,
        export_morph=True,
        export_morph_normal=True,
        export_yup=True,
    )
    if blend_dir:
        blend_dir.mkdir(parents=True, exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=str(blend_dir / (path.stem + ".blend")), compress=True)
    print(f"{path.name}: {tris} triángulos")


# --- Vista previa -----------------------------------------------------------------------------


def preview(path: Path, extra, size, turns=(25, 90, 205), at_y=0.5):
    """Render rápido (Cycles) de tres giros en fila, para mirar el modelo sin abrir el juego."""
    sc = bpy.context.scene
    mat = bpy.data.materials.new("prev")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    attr = nt.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Color"
    gam = nt.nodes.new("ShaderNodeGamma")
    gam.inputs[1].default_value = 2.2
    nt.links.new(attr.outputs[0], gam.inputs[0])
    nt.links.new(gam.outputs[0], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.45
    src = [o for o in sc.objects if o.type == "MESH"] + [
        bake_object(f"x{i}", g, None) for i, g in enumerate(extra)
    ]
    for o in src:
        if not o.data.materials:
            o.data.materials.append(mat)
    copies = []
    for k, t in enumerate(turns):
        xf = Matrix.Translation(((k - (len(turns) - 1) / 2) * size * 1.5, 0, 0))
        xf @= Matrix.Rotation(math.radians(180 + t), 4, "Z")
        for o in src:
            if o.get("skip"):
                continue
            c = bpy.data.objects.new("c", o.data)
            sc.collection.objects.link(c)
            c.matrix_world = xf @ Matrix.Translation(o.location)
            copies.append(c)
    for o in src:
        o.hide_render = True
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.location = (0, -size * 5, size * (at_y + 1.1))
    cam.rotation_euler = (math.radians(78), 0, 0)
    cam.data.lens = 40
    sc.camera = cam
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.0
    sun.data.angle = 0.2
    sun.rotation_euler = (math.radians(45), math.radians(-30), 0)
    sc.collection.objects.link(sun)
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.35, 0.5, 0.6, 1)
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 12
    sc.cycles.use_denoising = False
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x, sc.render.resolution_y = 1000, 400
    sc.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
