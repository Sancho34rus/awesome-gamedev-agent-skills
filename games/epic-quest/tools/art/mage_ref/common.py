"""Shared helpers for the reference mage character pipeline (Blender / bpy).

Coordinates: Blender Z-up, the character faces -Y, her left side is +X
(bone suffix _l), T-pose rest, 1 unit = 1 m.
"""
import math
import os

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(GAME, "art_src", "characters", "mage_female")
TEX_OUT = os.path.join(OUT, "textures")
SRC_GLB = os.path.join(GAME, "assets", "models", "heroes", "hero_female.glb")
ANIMS_GLB = os.path.join(GAME, "assets", "models", "heroes", "hero_anims_female.glb")
GAME_TEX = os.path.join(GAME, "assets", "textures", "heroes")
QSRC = os.environ.get("HERO_SRC", "/home/user/work/q")

# ------------------------------------------------------------------ atlas layout
# Master gear/outfit atlas is authored at 4096 px; regions in master pixels,
# (x0, y0, x1, y1) with y going down the image.
ATLAS = 4096
REG = {
    "peasant": (0, 0, 2048, 2048),
    "ranger": (2048, 0, 4096, 2048),
    "skirt": (0, 2048, 1700, 4096),
    "skirt_in": (1700, 2048, 1800, 4096),
    "mantle": (1800, 2048, 3000, 2848),
    "collar": (1800, 2848, 3000, 3048),
    "mantle_in": (3000, 2048, 3100, 3048),
    "belt": (1800, 3048, 3100, 3248),
    "silver_orn": (1800, 3248, 3100, 3448),
    "wood": (1800, 3448, 3100, 3576),
    "leather": (1800, 3576, 2400, 3832),
    "silver": (2400, 3576, 2700, 3832),
    "gem": (2700, 3576, 2956, 3832),
    "crystal": (2956, 3576, 3212, 3832),
    "glass": (1800, 3832, 2056, 4096),
    "liquid": (2056, 3832, 2312, 4096),
    "silver_dark": (2312, 3832, 2568, 4096),
    "trim": (2568, 3832, 3100, 4096),
    "sash": (3100, 2048, 4096, 4096),
}


def reg_uv(name, u, v, inset=6):
    """Region-normalised (u right, v down) -> Blender UV (v up)."""
    x0, y0, x1, y1 = REG[name]
    x0 += inset; y0 += inset; x1 -= inset; y1 -= inset
    x = x0 + (x1 - x0) * u
    y = y0 + (y1 - y0) * v
    return (x / ATLAS, 1.0 - y / ATLAS)


def reg_center(name):
    return reg_uv(name, 0.5, 0.5)


def uv_to_reg(name, U, V, inset=6):
    x0, y0, x1, y1 = REG[name]
    x0 += inset; y0 += inset; x1 -= inset; y1 -= inset
    return ((U * ATLAS - x0) / (x1 - x0), ((1.0 - V) * ATLAS - y0) / (y1 - y0))


# ------------------------------------------------------------------ scene helpers
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def imp(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.data.objects if o not in before]


def link(ob):
    bpy.context.scene.collection.objects.link(ob)
    return ob


def activate(ob):
    for o in bpy.context.scene.objects:
        if o is not None and o.select_get():
            o.select_set(False)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)


def apply_mod(ob, mod):
    activate(ob)
    bpy.ops.object.modifier_apply(modifier=mod.name)


def world_points(ob):
    mw = ob.matrix_world
    return [mw @ v.co for v in ob.data.vertices]


def bvh_of(objs):
    bm = bmesh.new()
    for o in objs:
        me = o.data.copy()
        me.transform(o.matrix_world)
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    tree = BVHTree.FromBMesh(bm)
    bm.free()
    return tree


def push_out(tree, p, gap, reach=0.08):
    loc, nrm, _i, d = tree.find_nearest(p, reach)
    if loc is None:
        return p, False
    off = (p - loc).dot(nrm)
    if off < gap:
        return loc + nrm * gap + (p - loc - nrm * off) * 0.0, True
    return p, False


def smoothstep(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def new_mesh(name, verts, faces, uvs=None, smooth=True):
    """uvs: per-face list of per-corner (u, v) tuples (same order as faces)."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], [tuple(f) for f in faces])
    me.validate(clean_customdata=False)
    if uvs is not None:
        uvl = me.uv_layers.new(name="UVMap")
        for poly, fuv in zip(me.polygons, uvs):
            for k, li in enumerate(poly.loop_indices):
                uvl.data[li].uv = fuv[k]
    for p in me.polygons:
        p.use_smooth = smooth
    ob = bpy.data.objects.new(name, me)
    link(ob)
    return ob


def grid_mesh(name, grid, closed_u=False, uv_fn=None, flip=False):
    """grid[j][i] -> Vector (j rows along v, i columns along u). Faces share
    vertices across the closed seam; UVs wrap to u = 1 per loop."""
    nv = len(grid); nu = len(grid[0])
    verts = [p for row in grid for p in row]
    faces = []; uvs = []
    cols = nu if closed_u else nu - 1
    for j in range(nv - 1):
        for i in range(cols):
            i2 = (i + 1) % nu
            a, b = j * nu + i, j * nu + i2
            c, d = (j + 1) * nu + i2, (j + 1) * nu + i
            f = [a, d, c, b] if not flip else [a, b, c, d]
            faces.append(f)
            if uv_fn:
                uu = {a: i / (nu if closed_u else nu - 1), d: i / (nu if closed_u else nu - 1),
                      b: (i + 1) / (nu if closed_u else nu - 1), c: (i + 1) / (nu if closed_u else nu - 1)}
                vv = {a: j / (nv - 1), b: j / (nv - 1), c: (j + 1) / (nv - 1), d: (j + 1) / (nv - 1)}
                uvs.append([uv_fn(uu[k], vv[k]) for k in f])
    return new_mesh(name, verts, faces, uvs if uv_fn else None)


def tube(name, path, radius, sides=8, uv_fn=None, closed=False, taper=None, flat=1.0, up=None):
    """Sweeps a circle (or ellipse with `flat` ratio) along a polyline."""
    n = len(path)
    rings = []
    prev_side = None
    for k, p in enumerate(path):
        if closed:
            t = (path[(k + 1) % n] - path[(k - 1) % n])
        else:
            t = (path[min(k + 1, n - 1)] - path[max(k - 1, 0)])
        t = t.normalized()
        ref = up(k) if up else (prev_side.cross(t) if prev_side is not None else Vector((0, 0, 1)))
        if abs(ref.normalized().dot(t)) > 0.95:
            ref = Vector((1, 0, 0)) if abs(t.x) < 0.9 else Vector((0, 1, 0))
        side = ref.cross(t).normalized()
        nrm = t.cross(side).normalized()
        prev_side = side
        r = radius * (taper(k / max(1, n - 1)) if taper else 1.0)
        ring = []
        for s in range(sides):
            a = 2 * math.pi * s / sides
            ring.append(p + side * (math.cos(a) * r) + nrm * (math.sin(a) * r * flat))
        rings.append(ring)
    grid = [[rings[k][s] for s in range(sides)] for k in range(n)]
    if closed:
        grid.append(grid[0])
    ob = grid_mesh(name, grid, closed_u=True, uv_fn=uv_fn, flip=True)
    return ob


def lathe(name, profile, sides=16, uv_fn=None, center=Vector((0, 0, 0))):
    """profile: list of (radius, z). Revolves around local Z."""
    grid = []
    for r, z in profile:
        grid.append([center + Vector((math.cos(2 * math.pi * s / sides) * r, math.sin(2 * math.pi * s / sides) * r, z)) for s in range(sides)])
    return grid_mesh(name, grid, closed_u=True, uv_fn=uv_fn, flip=True)


def cap_ends(ob):
    bm = bmesh.new(); bm.from_mesh(ob.data)
    edges = [e for e in bm.edges if e.is_boundary]
    bmesh.ops.holes_fill(bm, edges=edges, sides=64)
    bm.to_mesh(ob.data); bm.free()


def join(objs, name):
    activate(objs[0])
    for o in objs[1:]:
        o.select_set(True)
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name; ob.data.name = name
    return ob


def recalc_outside(ob):
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data); bm.free()


def set_uv_all(ob, uv):
    uvl = ob.data.uv_layers.get("UVMap") or ob.data.uv_layers.new(name="UVMap")
    for d in uvl.data:
        d.uv = uv


def transform_uv(ob, fn):
    uvl = ob.data.uv_layers["UVMap"]
    for d in uvl.data:
        d.uv = fn(d.uv[0], d.uv[1])


# ------------------------------------------------------------------ skinning
def bind(ob, arm):
    ob.parent = arm
    ob.matrix_parent_inverse.identity()
    if not any(m.type == "ARMATURE" for m in ob.modifiers):
        m = ob.modifiers.new("Armature", "ARMATURE")
        m.object = arm


def set_weights(ob, weights):
    """weights: list (per vertex) of dict bone -> weight."""
    groups = {}
    for i, w in enumerate(weights):
        tot = sum(w.values()) or 1.0
        for b, x in w.items():
            if x <= 1e-4:
                continue
            g = groups.get(b) or ob.vertex_groups.get(b) or ob.vertex_groups.new(name=b)
            groups[b] = g
            g.add([i], x / tot, "REPLACE")


def rigid(ob, bone, w=1.0):
    g = ob.vertex_groups.get(bone) or ob.vertex_groups.new(name=bone)
    g.add(list(range(len(ob.data.vertices))), w, "REPLACE")


def transfer_weights(ob, src, smooth=0, smooth_factor=0.5):
    for g in list(ob.vertex_groups):
        ob.vertex_groups.remove(g)
    for g in src.vertex_groups:
        ob.vertex_groups.new(name=g.name)
    m = ob.modifiers.new("WT", "DATA_TRANSFER")
    m.object = src
    m.use_vert_data = True
    m.data_types_verts = {"VGROUP_WEIGHTS"}
    m.vert_mapping = "POLYINTERP_NEAREST"
    m.layers_vgroup_select_src = "ALL"
    m.layers_vgroup_select_dst = "NAME"
    # move it before the armature modifier so the rest pose is sampled
    activate(ob)
    while ob.modifiers.find(m.name) > 0:
        bpy.ops.object.modifier_move_up(modifier=m.name)
    bpy.ops.object.modifier_apply(modifier=m.name)
    clean_weights(ob, smooth, smooth_factor)


def read_weights(ob):
    names = {g.index: g.name for g in ob.vertex_groups}
    W = []
    for v in ob.data.vertices:
        W.append({names[g.group]: g.weight for g in v.groups if g.weight > 0})
    return W


def write_weights(ob, W):
    for g in list(ob.vertex_groups):
        ob.vertex_groups.remove(g)
    groups = {}
    for i, w in enumerate(W):
        for b, x in w.items():
            g = groups.get(b) or ob.vertex_groups.new(name=b)
            groups[b] = g
            g.add([i], x, "REPLACE")


def clean_weights(ob, smooth=0, factor=0.5, limit=4):
    """Laplacian smoothing over mesh edges, max `limit` influences, normalised."""
    W = read_weights(ob)
    if smooth:
        nb = [[] for _ in W]
        for e in ob.data.edges:
            a, b = e.vertices
            nb[a].append(b); nb[b].append(a)
        for _ in range(smooth):
            new = []
            for i, w in enumerate(W):
                if not nb[i]:
                    new.append(w); continue
                acc = {}
                for j in nb[i]:
                    for k, x in W[j].items():
                        acc[k] = acc.get(k, 0.0) + x / len(nb[i])
                keys = set(w) | set(acc)
                new.append({k: w.get(k, 0.0) * (1 - factor) + acc.get(k, 0.0) * factor for k in keys})
            W = new
    out = []
    for w in W:
        items = sorted(((x, k) for k, x in w.items() if x > 0.002), reverse=True)[:limit]
        tot = sum(x for x, _ in items) or 1.0
        out.append({k: x / tot for x, k in items})
    write_weights(ob, out)


def tri_count(ob):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg)
    me = ev.to_mesh()
    n = sum(len(p.vertices) - 2 for p in me.polygons)
    ev.to_mesh_clear()
    return n
