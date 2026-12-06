"""Builds the reference mage heroine in Blender.

  LD_LIBRARY_PATH=/home/user/tools/xstubs python3 tools/art/mage_ref/build.py

Stages: base body (CC0 Quaternius body/head/hair already used by the game,
v3 face style) -> new garments modelled here (open robe with folds, shoulder
mantle with a stand collar, sash belt with buckle, pouches and a vial, silver
bracers, circlet, necklace, long hair extension, ornate staff) -> UVs into one
outfit atlas -> skin weights -> PBR materials -> .blend + GLB LOD0/1/2.
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *  # noqa: E402,F401,F403
import common as C  # noqa: E402

KEEP = {"Face", "Eyes", "Brow_0", "Hair_Long", "P_Arms", "P_Body", "P_Legs", "R_Feet"}


# ------------------------------------------------------------------ base
# v5: head + updo hair grafted from "Lady Seraphine" (CC-BY-4.0, see
# graft_head.py / README). Without the file the procedural v4 head is built.
HEAD_BLEND = os.path.join(OUT, "src", "head_seraphine.blend")
GRAFT = os.path.exists(HEAD_BLEND) and os.environ.get("MAGE_HEAD", "graft") == "graft"


def head_obj(body):
    return body.get("SerHead") or body["Face"]


def load_graft_head(arm, body):
    with bpy.data.libraries.load(HEAD_BLEND, link=False) as (src, dst):
        dst.objects = ["SerHead"]
    h = dst.objects[0]
    link(h)
    h.data.materials.clear()
    # skin weights from the base head (neck_01 / Head blend on the neck)
    transfer_weights(h, body["Face"], smooth=3)
    bind(h, arm)
    return h


def load_base():
    reset()
    objs = imp(SRC_GLB)
    arm = next(o for o in objs if o.type == "ARMATURE")
    for o in objs:
        if o.type == "MESH" and o.name.split(".")[0] not in KEEP:
            bpy.data.objects.remove(o, do_unlink=True)
    for o in list(bpy.data.objects):
        if o.type == "EMPTY":
            bpy.data.objects.remove(o, do_unlink=True)
    body = {o.name: o for o in bpy.data.objects if o.type == "MESH"}
    return arm, body


def slice_extents(pts, z, band=0.012):
    b = [p for p in pts if abs(p.z - z) < band]
    if not b:
        return None
    return (max(abs(p.x) for p in b), min(p.y for p in b), max(p.y for p in b))


# ------------------------------------------------------------------ robe skirt
SKIRT_TOP = 1.075
NU_SKIRT, NV_SKIRT = 96, 34


def skirt_hem_z(th):
    front = max(0.0, -math.sin(th))
    back = max(0.0, math.sin(th))
    return 0.30 + 0.085 * front ** 2 - 0.03 * back


def make_skirt(arm, body):
    pts = world_points(body["P_Body"]) + world_points(body["P_Legs"])
    tree = bvh_of([body["P_Body"], body["P_Legs"]])
    hip = None
    for z in [0.86 + 0.01 * k for k in range(10)]:
        e = slice_extents(pts, z)
        if e and (hip is None or e[0] > hip[0]):
            hip = e
    grid = []
    for j in range(NV_SKIRT):
        v = j / (NV_SKIRT - 1)
        gap = math.radians(5 + 24 * v ** 1.25)
        row = []
        for i in range(NU_SKIRT):
            u = i / (NU_SKIRT - 1)
            th = -math.pi / 2 + gap + (2 * math.pi - 2 * gap) * u
            z = SKIRT_TOP + (skirt_hem_z(th) - SKIRT_TOP) * v
            e = slice_extents(pts, z) if z > 0.88 else None
            if e is None:
                e = hip
            if z < 0.95:   # never narrower than the hips below them: A-line
                e = (max(e[0], hip[0]), min(e[1], hip[1]), max(e[2], hip[2]))
            ax, y0, y1 = e
            cy = (y0 + y1) * 0.5
            by = (y1 - y0) * 0.5
            t = max(0.0, (0.95 - z) / 0.65)
            flare = 0.012 + 0.16 * t ** 1.15
            a = ax + flare + 0.008
            b = by + flare * 0.85 + 0.008
            p = Vector((math.cos(th) * a, cy + math.sin(th) * b, z))
            # folds: outward only, deeper towards the hem, a little irregular
            k = 13
            ph = k * th + 0.7 * math.sin(3 * th + 1.3) + 0.4 * math.sin(7 * th)
            amp = 0.0015 + 0.03 * v ** 1.35
            fold = amp * (0.55 + 0.45 * math.sin(ph)) + amp * 0.25 * math.sin(2.3 * ph + 0.5)
            radial = Vector((math.cos(th), math.sin(th), 0))
            p += radial * fold
            p.z += 0.012 * v ** 3 * math.sin(ph + 0.8)
            p, _ = push_out(tree, p, 0.010, 0.1)
            row.append(p)
        grid.append(row)
    ob = grid_mesh("Robe_Skirt", grid, uv_fn=lambda u, v: reg_uv("skirt", u, v))
    _orient_outward(ob)
    _solidify_lined(ob, 0.0045, "skirt", "skirt_in")
    # weights: pelvis at the waist, legs further down (front/back blend)
    W = []
    mw = ob.matrix_world
    for vtx in ob.data.vertices:
        p = mw @ vtx.co
        t = min(1.0, max(0.0, (SKIRT_TOP - p.z) / (SKIRT_TOP - 0.3)))
        L = min(0.92, t ** 0.9 * 1.25)
        sl = smoothstep(-0.11, 0.11, p.x)
        calf = smoothstep(0.55, 1.0, t) * 0.25
        w = {"pelvis": 1 - L,
             "thigh_l": L * sl * (1 - calf), "thigh_r": L * (1 - sl) * (1 - calf),
             "calf_l": L * sl * calf, "calf_r": L * (1 - sl) * calf}
        if t < 0.12:
            w["spine_01"] = (0.12 - t) * 2.5
        W.append(w)
    set_weights(ob, W)
    bind(ob, arm)
    clean_weights(ob, smooth=2, factor=0.4)
    return ob


def _orient_outward(ob, center_fn=None):
    """Flips faces whose normal points towards the body axis."""
    import bmesh
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bm.normal_update()
    inward = 0
    for f in bm.faces:
        c = f.calc_center_median()
        axis = center_fn(c) if center_fn else Vector((0, c.y * 0.3, c.z))
        if f.normal.dot(c - axis) < 0:
            inward += 1
    if inward > len(bm.faces) / 2:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(ob.data); bm.free()


def _solidify_lined(ob, thick, outer_reg, inner_reg, rim_reg="silver"):
    """Gives cloth thickness inward; the inner shell gets the lining region of
    the atlas and the rim the trim colour."""
    m = ob.modifiers.new("Solid", "SOLIDIFY")
    m.thickness = thick
    m.offset = -1.0
    m.use_rim = True
    m.use_even_offset = False      # even offset explodes on folded corners
    m.thickness_clamp = 0.5
    m.shell_vertex_group = "shell"
    m.rim_vertex_group = "rim"
    apply_mod(ob, m)
    me = ob.data
    uvl = me.uv_layers["UVMap"]
    shell = ob.vertex_groups.get("shell")
    rim = ob.vertex_groups.get("rim")
    in_shell = set(); in_rim = set()
    for v in me.vertices:
        for g in v.groups:
            if shell and g.group == shell.index:
                in_shell.add(v.index)
            if rim and g.group == rim.index:
                in_rim.add(v.index)
    for p in me.polygons:
        vs = set(p.vertices)
        if vs <= in_rim or (vs & in_rim and vs - in_shell and vs & in_shell):
            for li in p.loop_indices:
                uvl.data[li].uv = reg_center(rim_reg)
        elif vs <= in_shell:
            for li in p.loop_indices:
                U, V = uvl.data[li].uv
                u, v = uv_to_reg(outer_reg, U, V)
                uvl.data[li].uv = reg_uv(inner_reg, min(1, max(0, u)), min(1, max(0, v)))
    for g in (shell, rim):
        if g:
            ob.vertex_groups.remove(g)


# ------------------------------------------------------------------ mantle + collar
NECK_Z = 1.468


def neck_ring(tree, th, z=NECK_Z, gap=0.012):
    c = Vector((0, 0.028, z))
    d = Vector((math.cos(th), math.sin(th), 0))
    hit = tree.ray_cast(c + d * 0.4, -d, 0.5)
    p = hit[0] + d * gap if hit[0] else c + d * 0.08
    return p


A_POSE_DEG = 52.0


def set_a_pose(arm, deg):
    from mathutils import Quaternion
    for name, sgn in (("upperarm_l", 1), ("upperarm_r", -1)):
        pb = arm.pose.bones[name]
        pb.rotation_mode = "QUATERNION"
        R = Quaternion(Vector((0, 1, 0)), math.radians(deg) * sgn).to_matrix()
        M = pb.bone.matrix_local.to_3x3()
        pb.rotation_quaternion = (M.inverted() @ R @ M).to_quaternion()
    bpy.context.view_layer.update()


def clear_pose(arm):
    for pb in arm.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()


def posed_copy(ob, name):
    c = ob.copy(); c.data = ob.data.copy(); c.name = name
    link(c)
    for m in list(c.modifiers):
        if m.type == "ARMATURE":
            apply_mod(c, m)
        else:
            c.modifiers.remove(m)
    c.parent = None
    c.matrix_world = ob.matrix_world.copy()
    return c


def unpose(ob, arm):
    """Moves vertices modelled in the current pose back to the rig rest pose
    through their own skin weights (inverse linear blend skinning)."""
    bpy.context.view_layer.update()
    mats = {}
    for pb in arm.pose.bones:
        mats[pb.name] = arm.matrix_world @ pb.matrix @ pb.bone.matrix_local.inverted() @ arm.matrix_world.inverted()
    names = {g.index: g.name for g in ob.vertex_groups}
    mw = ob.matrix_world; mwi = mw.inverted()
    for v in ob.data.vertices:
        M = Matrix(((0, 0, 0, 0), (0, 0, 0, 0), (0, 0, 0, 0), (0, 0, 0, 0)))
        tot = 0.0
        for g in v.groups:
            if g.weight <= 0 or names[g.group] not in mats:
                continue
            M = M + mats[names[g.group]] * g.weight
            tot += g.weight
        if tot <= 0:
            continue
        M = M * (1.0 / tot)
        v.co = mwi @ (M.inverted() @ (mw @ v.co))
    ob.data.update()


def make_mantle(arm, body):
    set_a_pose(arm, A_POSE_DEG)
    pb_ = posed_copy(body["P_Body"], "TMP_Body"); pa_ = posed_copy(body["P_Arms"], "TMP_Arms"); pf_ = posed_copy(head_obj(body), "TMP_Face")
    tree = bvh_of([pb_, pa_, pf_])
    NT, NS = 96, 22
    GAP0 = math.radians(14)
    def theta(u):
        return -math.pi / 2 + GAP0 + (2 * math.pi - 2 * GAP0) * u
    paths = []
    for i in range(NT):
        u = i / (NT - 1)
        th = theta(u)
        side = abs(math.cos(th)); front = max(0.0, -math.sin(th)); back = max(0.0, math.sin(th))
        length = 0.19 + 0.08 * back + 0.02 * front + 0.07 * side ** 2 - (0.075 * front ** 2 if GRAFT else 0.0)   # v5: shorter in front, shows the bust
        p = neck_ring(tree, th)
        dirv = Vector((math.cos(th), math.sin(th), -0.2)).normalized()
        step = length / (NS - 1)
        path = [p]
        for s in range(1, NS):
            q = p + dirv * step
            q, hitb = push_out(tree, q, 0.012, 0.14)
            nd = (q - p).normalized()
            dirv = (nd + Vector((0, 0, -0.2))).normalized()
            p = q
            path.append(p)
        paths.append(path)
    for _ in range(4):
        new = [list(pp) for pp in paths]
        for i in range(NT):
            for s in range(1, NS):
                a = paths[max(0, i - 1)][s]; b = paths[min(NT - 1, i + 1)][s]
                new[i][s] = (a + paths[i][s] * 2 + b) * 0.25
        paths = new
        for i in range(NT):
            for s in range(1, NS):
                paths[i][s], _ = push_out(tree, paths[i][s], 0.012, 0.14)
    # soft folds that grow towards the hem; the front edges hang straight
    for i in range(NT):
        th = theta(i / (NT - 1))
        edge = smoothstep(0.0, 0.06, min(i, NT - 1 - i) / (NT - 1))
        for s in range(NS):
            sv = s / (NS - 1)
            radial = Vector((math.cos(th), math.sin(th), 0))
            amp = 0.016 * sv ** 2 * edge
            paths[i][s] = paths[i][s] + radial * amp * (0.5 + 0.5 * math.sin(19 * th + 0.6 * math.sin(5 * th)))
            paths[i][s].z += 0.006 * sv ** 3 * math.sin(19 * th)
    grid = [[paths[i][s] for i in range(NT)] for s in range(NS)]
    ob = grid_mesh("Mantle", grid, uv_fn=lambda u, v: reg_uv("mantle", u, v))
    _orient_outward(ob, lambda c: Vector((0, 0.03, c.z + 0.25)))
    _solidify_lined(ob, 0.004, "mantle", "mantle_in")
    src = join([pb_, pa_], "TMP_WSRC")
    transfer_weights(ob, src, smooth=4, smooth_factor=0.5)
    # the cape part rides on the shoulders: soften the arm influence
    W = read_weights(ob)
    for w in W:
        for side in ("l", "r"):
            ua = w.pop("upperarm_" + side, 0.0) + w.pop("lowerarm_" + side, 0.0) * 0.5
            if ua:
                w["upperarm_" + side] = ua * 0.75
                w["clavicle_" + side] = w.get("clavicle_" + side, 0.0) + ua * 0.25
        for k in [k for k in w if k.startswith(("hand", "index", "thumb", "middle", "ring", "pinky"))]:
            w.pop(k)
    write_weights(ob, W)
    clean_weights(ob, smooth=2, factor=0.5)
    unpose(ob, arm)
    for o in (src, pf_):
        bpy.data.objects.remove(o, do_unlink=True)
    clear_pose(arm)
    bind(ob, arm)
    tree = bvh_of([body["P_Body"], body["P_Arms"], head_obj(body)])
    # collar
    rows = []
    NC = 6
    for k in range(NC):
        h = k / (NC - 1)
        row = []
        for i in range(NT):
            u = i / (NT - 1)
            gap = math.radians(26 + 10 * h)
            th = -math.pi / 2 + gap + (2 * math.pi - 2 * gap) * u
            p = neck_ring(tree, th, NECK_Z + 0.004, 0.014)
            radial = Vector((math.cos(th), math.sin(th), 0))
            back = max(0.0, math.sin(th))
            hh = 0.055 + 0.03 * back
            p = p + Vector((0, 0, hh * h)) + radial * (0.022 * h ** 1.6)
            row.append(p)
        rows.append(row)
    col = grid_mesh("Collar", rows, uv_fn=lambda u, v: reg_uv("collar", u, 1 - v))
    _orient_outward(col, lambda c: Vector((0, 0.03, c.z)))
    _solidify_lined(col, 0.0035, "collar", "mantle_in")
    W = []
    for vtx in col.data.vertices:
        h = min(1.0, max(0.0, (vtx.co.z - NECK_Z) / 0.08))
        W.append({"spine_03": 1 - 0.55 * h, "neck_01": 0.55 * h})
    set_weights(col, W)
    bind(col, arm)
    clean_weights(col)
    return ob, col


_wsrc = {}


def _weight_source(body, names):
    key = tuple(names)
    if key in _wsrc:
        return _wsrc[key]
    objs = []
    for n in names:
        c = body[n].copy(); c.data = body[n].data.copy()
        link(c)
        for m in list(c.modifiers):
            c.modifiers.remove(m)
        objs.append(c)
    src = join(objs, "WSRC_" + "_".join(names)) if len(objs) > 1 else objs[0]
    src.name = "WSRC_" + "_".join(names)
    src.hide_render = True
    _wsrc[key] = src
    return src


# ------------------------------------------------------------------ belt
def make_belt(arm, body, skirt):
    tree = bvh_of([body["P_Body"], skirt])
    NT, NZ = 96, 6
    rows = []
    for k in range(NZ):
        h = k / (NZ - 1)
        row = []
        for i in range(NT):
            th = 2 * math.pi * i / NT - math.pi / 2
            front = max(0.0, -math.sin(th))
            zc = 1.04 - 0.028 * front ** 2
            z = zc + 0.034 - 0.068 * h
            c = Vector((0, 0.01, z))
            d = Vector((math.cos(th), math.sin(th), 0))
            hit = tree.ray_cast(c + d * 0.5, -d, 0.6)
            p = hit[0] + d * 0.006 if hit[0] else c + d * 0.16
            row.append(p)
        rows.append(row)
    # even out the radius along the height (a stiff band, no wobble)
    for i in range(NT):
        r = max(Vector((rows[k][i].x, rows[k][i].y - 0.01, 0)).length for k in range(NZ))
        for k in range(NZ):
            d = Vector((rows[k][i].x, rows[k][i].y - 0.01, 0)).normalized()
            rows[k][i] = Vector((0, 0.01, rows[k][i].z)) + d * r
    ob = grid_mesh("Belt", rows, closed_u=True, uv_fn=lambda u, v: reg_uv("belt", u, v))
    _orient_outward(ob, lambda c: Vector((0, 0.01, c.z)))
    m = ob.modifiers.new("Solid", "SOLIDIFY"); m.thickness = 0.006; m.offset = -1; m.use_even_offset = True
    apply_mod(ob, m)
    rigid(ob, "pelvis", 0.6); rigid(ob, "spine_01", 0.4)
    bind(ob, arm); clean_weights(ob)
    return ob, rows


# ------------------------------------------------------------------ gems & ornaments
def brilliant(name, center, radius, normal, sides=8, reg="gem", height=0.6):
    """A cut gem: table, crown, girdle and pavilion, faceted (flat shaded)."""
    n = normal.normalized()
    t = n.orthogonal().normalized(); b = n.cross(t)
    verts = []; faces = []
    def ring(r, h, rot=0.0):
        start = len(verts)
        for s in range(sides):
            a = 2 * math.pi * (s + rot) / sides
            verts.append(center + (t * math.cos(a) + b * math.sin(a)) * r + n * h)
        return start
    table = ring(radius * 0.55, radius * height * 0.55)
    crown = ring(radius, radius * height * 0.12, 0.5)
    girdle = ring(radius, -radius * height * 0.05, 0.5)
    tip = len(verts); verts.append(center - n * radius * height * 0.9)
    faces.append([table + s for s in range(sides)])
    for s in range(sides):
        s2 = (s + 1) % sides
        faces.append([table + s, crown + s, table + s2])
        faces.append([table + s2, crown + s, crown + s2])
        faces.append([crown + s, girdle + s, girdle + s2, crown + s2])
        faces.append([girdle + s, tip, girdle + s2])
    cu, cv = reg_uv(reg, 0.5, 0.5)
    uvs = []
    for f in faces:
        fu = []
        for vi in f:
            d = verts[vi] - center
            fu.append(reg_uv(reg, 0.5 + 0.45 * d.dot(t) / radius, 0.5 + 0.45 * d.dot(b) / radius))
        uvs.append(fu)
    ob = new_mesh(name, verts, faces, uvs, smooth=False)
    recalc_outside(ob)
    return ob


def bezel(name, center, radius, normal, depth=0.004, sides=16, reg="silver"):
    """Silver setting ring around a gem."""
    n = normal.normalized(); t = n.orthogonal().normalized(); b = n.cross(t)
    prof = [(radius * 1.32, -depth), (radius * 1.38, 0.0), (radius * 1.25, depth * 0.6), (radius * 1.02, depth * 0.35), (radius * 0.96, -depth * 0.2)]
    grid = []
    for r, h in prof:
        grid.append([center + (t * math.cos(2 * math.pi * s / sides) + b * math.sin(2 * math.pi * s / sides)) * r + n * h for s in range(sides)])
    ob = grid_mesh(name, grid, closed_u=True, uv_fn=lambda u, v: reg_uv(reg, u, v))
    recalc_outside(ob)
    return ob


def lozenge_plate(name, center, w, h, thick, normal, up, reg="silver_orn", round_k=0.35):
    """Rounded-diamond buckle plate with a raised rim (beveled slab)."""
    n = normal.normalized(); upv = up.normalized(); side = upv.cross(n).normalized()
    N = 32
    outline = []
    for s in range(N):
        a = 2 * math.pi * s / N
        cx, cy = math.cos(a), math.sin(a)
        # superellipse between diamond (p=1) and ellipse (p=2)
        p = 1.0 + round_k
        r = 1.0 / ((abs(cx) ** p + abs(cy) ** p) ** (1 / p))
        outline.append((cx * r * w * 0.5, cy * r * h * 0.5))
    layers = [(1.0, -thick * 0.5), (1.0, thick * 0.3), (0.9, thick * 0.5), (0.78, thick * 0.35), (0.7, thick * 0.55), (0.0, thick * 0.62)]
    grid = []
    for sc, dz in layers:
        grid.append([center + side * (x * max(sc, 0.02)) + upv * (y * max(sc, 0.02)) + n * dz for x, y in outline])
    ob = grid_mesh(name, grid, closed_u=True, uv_fn=lambda u, v: reg_uv(reg, u, v))
    cap_ends(ob)
    recalc_outside(ob)
    return ob


# ------------------------------------------------------------------ pouches, vial
def rounded_box(name, center, size, rot_z, reg="leather", bevel=0.35):
    bpy.ops.mesh.primitive_cube_add(size=1.0)
    ob = bpy.context.active_object; ob.name = name
    ob.scale = size
    bpy.ops.object.transform_apply(scale=True)
    m = ob.modifiers.new("Bev", "BEVEL"); m.width = min(size) * bevel * 0.5; m.segments = 3
    apply_mod(ob, m)
    m = ob.modifiers.new("Sub", "SUBSURF"); m.levels = 1
    apply_mod(ob, m)
    ob.rotation_euler = (0, 0, rot_z)
    ob.location = center
    bpy.ops.object.transform_apply(location=True, rotation=True)
    me = ob.data
    uvl = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    # box projection into the leather patch
    for poly in me.polygons:
        nrm = poly.normal
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co - Vector(center)
            if abs(nrm.z) > 0.6:
                a, b = co.x, co.y
            elif abs(nrm.x) > abs(nrm.y):
                a, b = co.y, co.z
            else:
                a, b = co.x, co.z
            uvl.data[li].uv = reg_uv(reg, 0.5 + a * 6, 0.5 - b * 6)
    for p in me.polygons:
        p.use_smooth = True
    return ob


def make_belt_gear(arm, belt_rows):
    parts = []
    NT = len(belt_rows[0])
    def belt_point(th, k=2):
        i = int(round(((th + math.pi / 2) % (2 * math.pi)) / (2 * math.pi) * NT)) % NT
        return belt_rows[k][i]
    # buckle at the front
    fp = belt_point(-math.pi / 2, 2)
    fwd = Vector((0, -1, 0))
    c = fp + fwd * 0.006
    parts.append(lozenge_plate("Buckle", c, 0.075, 0.062, 0.009, fwd, Vector((0, 0, 1))))
    parts.append(bezel("Buckle_Bezel", c + fwd * 0.0055, 0.0115, fwd))
    parts.append(brilliant("Buckle_Gem", c + fwd * 0.0065, 0.0115, fwd))
    # small studs around the belt
    for k in range(10):
        th = -math.pi / 2 + (k + 1) * 2 * math.pi / 11
        p = belt_point(th, 2)
        d = Vector((p.x, p.y - 0.01, 0)).normalized()
        parts.append(bezel("Stud_%d" % k, p + d * 0.003, 0.004, d, 0.002, 10, "silver"))
        parts.append(brilliant("StudGem_%d" % k, p + d * 0.004, 0.0042, d, 6))
    for o in parts:
        rigid(o, "pelvis", 0.6); rigid(o, "spine_01", 0.4)
    belt_gear = join(parts, "Belt_Ornaments")
    bind(belt_gear, arm); clean_weights(belt_gear)
    # pouches on the right hip (character right = -X)
    hang = []
    for k, (th, sz) in enumerate([(math.radians(205), (0.075, 0.045, 0.085)), (math.radians(232), (0.06, 0.04, 0.07))]):
        p = belt_point(th, 3)
        d = Vector((p.x, p.y - 0.01, 0)).normalized()
        c = p + d * (sz[1] * 0.5 + 0.004) + Vector((0, 0, -sz[2] * 0.42))
        rot = math.atan2(d.y, d.x) - math.pi / 2
        box = rounded_box("Pouch_%d" % k, c, sz, rot)
        flap = rounded_box("PouchFlap_%d" % k, c + d * (sz[1] * 0.5) + Vector((0, 0, sz[2] * 0.22)), (sz[0] * 1.04, 0.008, sz[2] * 0.5), rot)
        knob = brilliant("PouchGem_%d" % k, c + d * (sz[1] * 0.5 + 0.006) + Vector((0, 0, sz[2] * 0.02)), 0.006, d, 6)
        hang += [box, flap, knob]
    # crystal vial on the left hip
    th = math.radians(-25)
    p = belt_point(th, 4)
    d = Vector((p.x, p.y - 0.01, 0)).normalized()
    base = p + d * 0.022 + Vector((0, 0, -0.045))
    glass = lathe("Vial_Glass", [(0.0, -0.035), (0.010, -0.034), (0.014, -0.025), (0.0145, 0.005), (0.009, 0.018), (0.006, 0.024), (0.0062, 0.032)], 12,
                  lambda u, v: reg_uv("glass", u, v), base)
    liquid = lathe("Vial_Liquid", [(0.0, -0.033), (0.0115, -0.026), (0.0125, -0.002), (0.0, -0.002)], 12, lambda u, v: reg_uv("liquid", u, v), base)
    cap = lathe("Vial_Cap", [(0.0072, 0.03), (0.0082, 0.031), (0.0082, 0.04), (0.005, 0.044), (0.0, 0.047)], 12, lambda u, v: reg_uv("silver", u, v), base)
    strap = tube("Vial_Strap", [p + d * 0.004, p + d * 0.016 + Vector((0, 0, -0.01)), base + Vector((0, 0, 0.045))], 0.0022, 6, lambda u, v: reg_uv("leather", u, v))
    hang += [glass, liquid, cap, strap]
    for o in hang:
        if o.name.startswith("Vial"):
            w = {"pelvis": 0.5, "thigh_l": 0.5}
        else:
            w = {"pelvis": 0.55, "thigh_r": 0.45}
        set_weights(o, [w] * len(o.data.vertices))
    hanging = join(hang, "Belt_Pouches")
    bind(hanging, arm); clean_weights(hanging)
    return belt_gear, hanging


# ------------------------------------------------------------------ bracers
def make_bracers(arm, body):
    pts = world_points(body["P_Arms"])
    parts = []
    for side in (1, -1):
        x0, x1 = 0.455, 0.615
        rings = []
        NR, NA = 10, 36
        for j in range(NR):
            v = j / (NR - 1)
            x = x0 + (x1 - x0) * v
            sl = [p for p in pts if abs(p.x - side * x) < 0.01]
            cy = (min(p.y for p in sl) + max(p.y for p in sl)) * 0.5
            cz = (min(p.z for p in sl) + max(p.z for p in sl)) * 0.5
            ry = (max(p.y for p in sl) - min(p.y for p in sl)) * 0.5
            rz = (max(p.z for p in sl) - min(p.z for p in sl)) * 0.5
            flare = 0.006 * smoothstep(0.6, 1.0, v) + 0.004 * smoothstep(0.25, 0.0, v)
            row = []
            for i in range(NA):
                a = 2 * math.pi * i / NA
                top = max(0.0, math.sin(a))
                xx = x - side * 0.035 * top ** 3 * (1 - v)     # pointed cuff towards the elbow
                row.append(Vector((side * xx, cy + math.cos(a) * (ry + 0.009 + flare), cz + math.sin(a) * (rz + 0.009 + flare))))
            rings.append(row)
        ob = grid_mesh("Bracer_%s" % ("L" if side > 0 else "R"), rings, closed_u=True, uv_fn=lambda u, v: reg_uv("silver_orn", u * 2 % 1.0001, v))
        _orient_outward(ob, lambda c: Vector((c.x, 0.055, 1.418)))
        m = ob.modifiers.new("Solid", "SOLIDIFY"); m.thickness = 0.0035; m.offset = -1; m.use_even_offset = True; m.use_rim = True
        apply_mod(ob, m)
        bone = "lowerarm_l" if side > 0 else "lowerarm_r"
        rigid(ob, bone)
        mid = rings[NR // 2][NA // 4]
        n = Vector((0, 0, 1))
        g1 = bezel("BracerBezel_%d" % side, mid + n * 0.003, 0.0085, n, 0.003)
        g2 = brilliant("BracerGem_%d" % side, mid + n * 0.004, 0.0085, n, 8)
        for g in (g1, g2):
            rigid(g, bone)
        parts += [ob, g1, g2]
    ob = join(parts, "Bracers")
    bind(ob, arm); clean_weights(ob)
    return ob


# ------------------------------------------------------------------ circlet & necklace
def make_jewelry(arm, body):
    head_tree = bvh_of([body["SerHead"]] if "SerHead" in body else [body["Face"], body["Hair_Long"]])
    eyes = world_points(body["Eyes"])
    ez = sum(p.z for p in eyes) / len(eyes)
    path = []
    N = 72
    for i in range(N):
        th = 2 * math.pi * i / N - math.pi / 2       # starts at the front
        front = max(0.0, -math.sin(th))
        z = ez + 0.072 + 0.035 * (1 - front)
        c = Vector((0, 0.012, z))
        d = Vector((math.cos(th), math.sin(th), 0))
        hit = head_tree.ray_cast(c + d * 0.3, -d, 0.4)
        path.append(hit[0] + d * 0.0035 if hit[0] else c + d * 0.1)
    # band: flat ribbon (wide along Z)
    band = tube("Circlet", path, 0.0038, 6, lambda u, v: reg_uv("silver", u, v), closed=True, flat=0.45,
                up=lambda k: Vector((path[k].x, path[k].y - 0.012, 0)).normalized())
    front = path[0]
    fwd = Vector((0, -1, 0))
    jewel_c = front + fwd * 0.004 + Vector((0, 0, -0.006))
    parts = [band,
             lozenge_plate("Circlet_Plate", jewel_c, 0.026, 0.03, 0.004, fwd, Vector((0, 0, 1)), "silver", 0.15),
             bezel("Circlet_Bezel", jewel_c + fwd * 0.0022, 0.0068, fwd, 0.0025),
             brilliant("Circlet_Gem", jewel_c + fwd * 0.003, 0.0068, fwd, 8)]
    drop_c = jewel_c + Vector((0, -0.002, -0.022))
    parts.append(brilliant("Circlet_Drop", drop_c, 0.0042, fwd, 6, height=1.1))
    parts.append(tube("Circlet_DropChain", [jewel_c + Vector((0, -0.002, -0.013)), drop_c + Vector((0, 0, 0.004))], 0.0008, 4, lambda u, v: reg_uv("silver", u, v)))
    for o in parts:
        rigid(o, "Head")
    circ = join(parts, "Circlet")
    bind(circ, arm); clean_weights(circ)
    # necklace: V chain from the neck to a pendant over the sternum
    tree = bvh_of([body["P_Body"], head_obj(body)])
    chain = []
    NN = 48
    for i in range(NN):
        th = 2 * math.pi * i / NN - math.pi / 2
        front = max(0.0, -math.sin(th))
        z = 1.468 - 0.075 * front ** 3
        c = Vector((0, 0.03, z))
        d = Vector((math.cos(th), math.sin(th), 0))
        hit = tree.ray_cast(c + d * 0.3, -d, 0.4)
        chain.append(hit[0] + d * 0.0025 if hit[0] else c + d * 0.08)
    neck = tube("Necklace", chain, 0.0013, 5, lambda u, v: reg_uv("silver", u, v), closed=True)
    pc = chain[0] + Vector((0, -0.004, -0.018))
    pend = [neck,
            lozenge_plate("Pendant", pc, 0.02, 0.03, 0.004, fwd, Vector((0, 0, 1)), "silver", 0.25),
            bezel("Pendant_Bezel", pc + fwd * 0.0022, 0.0065, fwd, 0.0025),
            brilliant("Pendant_Gem", pc + fwd * 0.003, 0.0065, fwd, 8)]
    neck_src = _weight_source(body, ["P_Body"])
    nk = join(pend, "Necklace")
    transfer_weights(nk, neck_src, smooth=2)
    bind(nk, arm)
    return circ, nk


# ------------------------------------------------------------------ long hair
def _hair_uv(slot):
    """Strand region of the hair atlas (right half): one of 6 vertical strips."""
    u0 = 0.5 + 0.5 * (slot % 6) / 6.0
    return lambda u, v: (u0 + u * (0.5 / 6.0) * 0.95, 1.0 - v * 0.98)


class _MultiTree:
    """ray_cast returns the outermost hit of several BVH trees (garments in
    more than one pose), so the hair rests outside all of them."""
    def __init__(self, trees):
        self.trees = trees

    def ray_cast(self, o, d, dist):
        best = (None, None, None, None)
        for t in self.trees:
            h = t.ray_cast(o, d, dist)
            if h[0] is not None and (best[0] is None or h[3] < best[3]):
                best = h
        return best


CARD_U = [(0.75 + 0.0625 * k + 0.002, 0.75 + 0.0625 * (k + 1) - 0.002) for k in range(4)]   # alpha clump strips
SHEET_U = (0.505, 0.745)                                                                 # opaque strand sheet


def _hair_sheet(name, cols, clump, tree, gap, thick, u_span=SHEET_U, cards=False, seed=0):
    """cols: list of (start point, outward dir, length). Builds ONE continuous
    draped hair curtain; locks of `clump` columns are suggested by volume
    ridges, grooves and V-shaped tips (no gaps, so it never looks like strips)."""
    NV = 24
    n = len(cols)
    AX = Vector((0, 0.03, 0))

    def r_hit(radial, z):
        o = Vector((AX.x, AX.y, z)) + radial * 0.6
        hit = tree.ray_cast(o, -radial, 0.6)
        if hit[0] is None:
            return 0.0
        return (Vector((hit[0].x, hit[0].y, 0)) - Vector((AX.x, AX.y, 0))).length

    paths = []
    for start, radial, length in cols:
        # gravity drape in cylindrical coordinates: the lock rests on the
        # outermost surface (shell, collar, mantle, pauldrons) and, below it,
        # can only fall back towards the body slowly.
        z = start.z; z_root = z
        r = (Vector((start.x, start.y, 0)) - Vector((AX.x, AX.y, 0))).length
        raw = [Vector((AX.x, AX.y, z)) + radial * r]
        acc = 0.0; dz = 0.006
        while acc < length and z > 0.6:
            z -= dz
            g_eff = 0.003 + (gap - 0.003) * smoothstep(z_root, z_root - 0.11, z)   # hug the cap at the roots
            r = max(r_hit(radial, z) + g_eff, r - 0.22 * dz)
            p = Vector((AX.x, AX.y, z)) + radial * r
            acc += (p - raw[-1]).length
            raw.append(p)
        # resample to NV points evenly along the arc
        L = [0.0]
        for k in range(1, len(raw)):
            L.append(L[-1] + (raw[k] - raw[k - 1]).length)
        path = []; j = 0
        for s_ in range(NV):
            t = L[-1] * s_ / (NV - 1)
            while j < len(L) - 2 and L[j + 1] < t:
                j += 1
            f = (t - L[j]) / max(1e-9, L[j + 1] - L[j])
            path.append(raw[j].lerp(raw[j + 1], min(1.0, f)))
        paths.append(path)
    for _ in range(3):
        new = [list(pp) for pp in paths]
        for i in range(n):
            for s_ in range(1, NV):
                a = paths[max(0, i - 1)][s_]; b = paths[min(n - 1, i + 1)][s_]
                up = paths[i][s_ - 1]; dn = paths[i][min(NV - 1, s_ + 1)]
                new[i][s_] = (a + b + paths[i][s_] * 4 + up * 0.5 + dn * 0.5) / 7.0
        paths = new
        for i in range(n):
            radial = cols[i][1]
            for s_ in range(1, NV):
                q = paths[i][s_]
                rr = (Vector((q.x, q.y, 0)) - Vector((AX.x, AX.y, 0))).length
                zr = cols[i][0].z
                need = r_hit(radial, q.z) + 0.9 * (0.003 + (gap - 0.003) * smoothstep(zr, zr - 0.11, q.z))
                if rr < need:
                    paths[i][s_] = Vector((AX.x, AX.y, q.z)) + radial * need
    # volume: each lock bulges, grooves between locks deepen towards the tips
    for i in range(n):
        k = (i % clump) / (clump - 1)
        prof = math.sin(math.pi * k)
        radial = cols[i][1]
        for s_ in range(1, NV):
            sv = s_ / (NV - 1)
            paths[i][s_] = paths[i][s_] + radial * (0.007 * prof - 0.0025) * min(1.0, sv * 4)
    if cards:
        # alpha-scissor clump cards: overlapping lock-wide strips along the
        # draped curtain, each with its own clump texture and a tiny lift
        import random
        rnd = random.Random(seed)
        verts = []; faces = []; uvs = []
        step = max(2, clump - 2)
        for ci, st in enumerate(range(0, n - 2, step)):
            idx = list(range(st, min(st + clump, n)))
            if len(idx) < 3:
                continue
            su0, su1 = CARD_U[rnd.randrange(4)]
            if rnd.random() < 0.5:
                su0, su1 = su1, su0
            lift = 0.0015 * (ci % 3)
            base = len(verts)
            for li, i in enumerate(idx):
                radial = cols[i][1]
                for s_ in range(NV):
                    verts.append(paths[i][s_] + radial * lift * min(1.0, s_ / 4))
            m = len(idx)
            for li in range(m - 1):
                for s_ in range(NV - 1):
                    a = base + li * NV + s_; b = base + (li + 1) * NV + s_
                    faces.append([a, a + 1, b + 1, b])
                    f = lambda ii, ss: (su0 + (su1 - su0) * ii / (m - 1), 0.995 - 0.99 * ss / (NV - 1))
                    uvs.append([f(li, s_), f(li, s_ + 1), f(li + 1, s_ + 1), f(li + 1, s_)])
        ob = new_mesh(name, verts, faces, uvs)
        _orient_outward(ob, lambda c: Vector((0, 0.0, c.z)))
        return ob
    verts = []; faces = []; uvs = []
    for i in range(n):
        for s_ in range(NV):
            verts.append(paths[i][s_])
    u0, u1 = u_span
    for i in range(n - 1):
        for s_ in range(NV - 1):
            a = i * NV + s_; b = (i + 1) * NV + s_
            faces.append([a, a + 1, b + 1, b])
            f = lambda ii, ss: (u0 + (u1 - u0) * ii / (n - 1), 0.995 - 0.99 * ss / (NV - 1))
            uvs.append([f(i, s_), f(i, s_ + 1), f(i + 1, s_ + 1), f(i + 1, s_)])
    ob = new_mesh(name, verts, faces, uvs)
    _orient_outward(ob, lambda c: Vector((0, 0.0, c.z)))
    m = ob.modifiers.new("Solid", "SOLIDIFY"); m.thickness = thick; m.offset = -1; m.use_even_offset = False; m.use_rim = True
    m.thickness_clamp = 0.5
    apply_mod(ob, m)
    return ob


def make_long_hair(arm, body, extras):
    import random
    rnd = random.Random(5)
    hair = body["Hair_Long"]
    hp = world_points(hair)
    # drape against the garments as they sit in the idle A-pose (the mantle
    # and pauldrons move with the arms; the hair only follows the spine)
    trees = []
    for mode in ("apose", "idle"):
        if mode == "apose":
            set_a_pose(arm, A_POSE_DEG)
        else:
            act = bpy.data.actions.get("Idle")
            ad = arm.animation_data or arm.animation_data_create()
            ad.action = act
            if act.slots:
                ad.action_slot = act.slots[0]
            bpy.context.scene.frame_set(1)
            bpy.context.view_layer.update()
        posed = [posed_copy(o, "TMP_HX_%d" % k) for k, o in enumerate(extras + [body["P_Body"]])]
        trees.append(bvh_of([body["Face"], hair] + posed))
        for o in posed:
            bpy.data.objects.remove(o, do_unlink=True)
        if mode == "idle":
            arm.animation_data.action = None
        clear_pose(arm)
    tree = _MultiTree(trees)

    def shell_bottom(th, width=0.1):
        best = None
        for p in hp:
            a = math.atan2(p.y - 0.02, p.x)
            if abs((a - th + math.pi) % (2 * math.pi) - math.pi) < width and (best is None or p.z < best.z):
                best = p
        return best

    sheets = []
    # back curtain (reference pass v4, card-based like production MMO hair):
    #   layer 0: outer alpha clump cards, layer 1: opaque strand sheet with
    #   ragged tips (the solid base), layer 2: middle cards, shifted half a lock
    for layer, (inset, gap, lscale, nlocks, kind) in enumerate(((0.014, 0.018, 1.04, 12, "cards"),
                                                                (0.024, 0.008, 0.90, 10, "sheet"),
                                                                (0.018, 0.013, 0.98, 11, "cards"))):
        clump = 5 if kind == "sheet" else 7
        cols = []
        ncol = nlocks * clump
        tip_len = [rnd.uniform(0.84, 1.1) for _ in range(nlocks)]
        for c in range(ncol):
            u = c / (ncol - 1)
            th = math.radians(40 + 100 * u) if kind == "sheet" else math.radians(50 + 80 * u)
            b = shell_bottom(th)
            radial = Vector((math.cos(th), math.sin(th), 0))
            zs = b.z + 0.125
            hit = tree.ray_cast(Vector((0, 0.03, zs)) + radial * 0.6, -radial, 0.6)
            start = (hit[0] if hit[0] else b) - radial * inset
            k = (c % clump) / (clump - 1)
            length = (0.36 + 0.2 * math.sin(th) ** 1.5) * lscale * tip_len[c // clump] * (1.0 - 0.22 * (2 * k - 1) ** 2)
            cols.append((start, radial, length))
        if kind == "sheet":
            sheets.append(_hair_sheet("HairSheet_%d" % layer, cols, clump, tree, gap, 0.007))
        else:
            sheets.append(_hair_sheet("HairCard_%d" % layer, cols, clump, tree, gap, 0.0, cards=True, seed=layer))
    # crown cards: from the crown over the scalp shell, down the sides and the
    # back into the curtain - break the solid "helmet" read of the shell
    for layer, (gap, z0, ncol, th0, th1) in enumerate(((0.0035, 1.742, 76, -38, 218), (0.006, 1.732, 60, -10, 190))):
        cols = []
        for c in range(ncol):
            th = math.radians(th0 + (th1 - th0) * c / (ncol - 1))
            radial = Vector((math.cos(th), math.sin(th), 0))
            hit = tree.ray_cast(Vector((0, 0.03, z0)) + radial * 0.6, -radial, 0.6)
            if hit[0] is None:
                continue
            b = shell_bottom(th)
            back = max(0.0, math.sin(th))
            length = (z0 - b.z) * 1.05 + 0.05 + 0.52 * back ** 1.5 * rnd.uniform(0.85, 1.08) + rnd.uniform(-0.015, 0.025)
            cols.append((hit[0] - radial * 0.002, radial, length))
        sheets.append(_hair_sheet("HairCrown_%d" % layer, cols, 6, tree, gap, 0.0, cards=True, seed=10 + layer))
    # front locks over the shoulders (disabled: the base hair already frames the face)
    for side, th0 in ():
        cols = []
        for c in range(8):
            th = math.radians(th0 + side * (c - 3.5) * 4.0 + side * 10)
            b = shell_bottom(th, 0.14)
            radial = Vector((math.cos(th), math.sin(th), 0))
            start = b + Vector((0, 0, 0.04)) - radial * 0.012
            cols.append((start, radial, 0.26 + 0.03 * (c // 4)))
        sheets.append(_hair_sheet("HairFront_%d" % side, cols, 4, tree, 0.016, 0.006))
    for ob in sheets:
        front = ob.name.startswith("HairFront")
        W = []
        for vtx in ob.data.vertices:
            z = vtx.co.z
            if z > 1.57:
                w = {"Head": 1.0}
            elif z > 1.46:
                t = (1.57 - z) / 0.11
                w = {"Head": 1 - t, "neck_01": t * 0.7, "spine_03": t * 0.3}
            elif z > 1.25:
                t = (1.46 - z) / 0.21
                w = {"neck_01": 0.7 * (1 - t), "spine_03": 0.3 + 0.5 * t, "spine_02": 0.2 * t}
            else:
                w = {"spine_03": 0.6, "spine_02": 0.4}
            if front and z < 1.45:
                w["clavicle_l" if vtx.co.x > 0 else "clavicle_r"] = 0.3
            W.append(w)
        set_weights(ob, W)
    lh = join(sheets, "Hair_Locks")
    bind(lh, arm); clean_weights(lh, smooth=1, factor=0.3)
    transform_uv(hair, lambda u, v: (u * 0.5, v))
    return lh


# ------------------------------------------------------------------ staff
def make_staff():
    parts = []
    U = lambda name: (lambda u, v: reg_uv(name, u, v))
    parts.append(lathe("Staff_Shaft", [(0.0114, -0.75), (0.0122, -0.6), (0.0126, -0.3), (0.0124, 0.0), (0.012, 0.35), (0.0116, 0.70)], 14, U("wood")))
    parts.append(lathe("Staff_Ferrule", [(0.0, -0.845), (0.004, -0.835), (0.009, -0.80), (0.0135, -0.765), (0.0142, -0.745), (0.0125, -0.735)], 14, U("silver")))
    for z in (-0.5, 0.2, 0.45):
        parts.append(lathe("Staff_Band", [(0.0118, z - 0.012), (0.0148, z - 0.008), (0.0152, z), (0.0148, z + 0.008), (0.0118, z + 0.012)], 14, U("silver_orn")))
    parts.append(lathe("Staff_Grip", [(0.0124, -0.135), (0.0148, -0.13), (0.0152, 0.0), (0.0148, 0.13), (0.0124, 0.135)], 14, U("leather")))
    for z in (-0.14, 0.14):
        parts.append(lathe("Staff_GripRing", [(0.0122, z - 0.006), (0.0158, z - 0.003), (0.0158, z + 0.003), (0.0122, z + 0.006)], 14, U("silver")))
    helix = [Vector((math.cos(t * 7 * math.pi) * 0.0132, math.sin(t * 7 * math.pi) * 0.0132, 0.24 + 0.44 * t)) for t in [i / 90 for i in range(91)]]
    parts.append(tube("Staff_Wire", helix, 0.0019, 6, U("silver")))
    parts.append(lathe("Staff_Cup", [(0.0116, 0.69), (0.0165, 0.705), (0.014, 0.72), (0.019, 0.745), (0.028, 0.775), (0.032, 0.79), (0.027, 0.798), (0.012, 0.79)], 18, U("silver_orn")))
    C0 = Vector((0, 0, 0.885)); R = 0.077
    for side in (1, -1):
        arc = [C0 + Vector((math.sin(math.radians(f)) * R * side, 0, -math.cos(math.radians(f)) * R)) for f in range(22, 164, 4)]
        parts.append(tube("Staff_Crescent", arc, 0.0072, 10, U("silver_orn"), taper=lambda t: 1.0 - 0.6 * t, flat=0.42, up=lambda k: Vector((0, 1, 0))))
        inner = [C0 + Vector((math.sin(math.radians(f)) * 0.056 * side, 0, -math.cos(math.radians(f)) * 0.056 - 0.006)) for f in range(40, 128, 6)]
        parts.append(tube("Staff_Curl", inner, 0.0019, 6, U("silver")))
        tip = arc[-1]
        n = (tip - C0).normalized()
        parts.append(brilliant("Staff_TipGem", tip + n * 0.006, 0.0065, n, 8))
        # small hanging charm
        a0 = Vector((0.028 * side, 0, 0.785))
        a1 = a0 + Vector((0.004 * side, 0, -0.045))
        parts.append(tube("Staff_Chain", [a0, (a0 + a1) * 0.5 + Vector((0.002 * side, 0, 0)), a1], 0.0011, 4, U("silver")))
        parts.append(brilliant("Staff_Charm", a1 + Vector((0, 0, -0.005)), 0.005, Vector((0, -1, 0)), 6, height=1.2))
    # the crystal: elongated hexagonal bipyramid with a short prism, faceted
    verts = [Vector((0, 0, 0.958)), Vector((0, 0, 0.808))]
    faces = []
    sides = 6
    for ring, (z, r, rot) in enumerate(((0.905, 0.023, 0.0), (0.865, 0.024, 0.5))):
        for s in range(sides):
            a = 2 * math.pi * (s + rot) / sides
            verts.append(Vector((math.cos(a) * r, math.sin(a) * r, z)))
    for s in range(sides):
        s2 = (s + 1) % sides
        faces.append([0, 2 + s, 2 + s2])
        faces.append([2 + s, 8 + s, 2 + s2])
        faces.append([2 + s2, 8 + s, 8 + s2])
        faces.append([1, 8 + s2, 8 + s])
    uvs = [[reg_uv("crystal", 0.5 + verts[i].x * 18, 0.5 + (0.885 - verts[i].z) * 6) for i in f] for f in faces]
    cr = new_mesh("Staff_Crystal", verts, faces, uvs, smooth=False)
    recalc_outside(cr)
    parts.append(cr)
    for o in parts:
        if o.name.startswith(("Staff_Shaft", "Staff_Ferrule", "Staff_Band", "Staff_Grip", "Staff_Cup")):
            cap_ends(o)
            recalc_outside(o)
    staff = join(parts, "Staff")
    return staff


def attach_staff(staff, arm, clip="Idle", frame=1):
    """Presentation only: the staff rides on hand_r, placed in the idle grip."""
    act = bpy.data.actions.get(clip)
    arm.animation_data_create()
    arm.animation_data.action = act
    if hasattr(arm.animation_data, "action_slot") and act.slots:
        arm.animation_data.action_slot = act.slots[0]
    bpy.context.scene.frame_set(frame)
    bpy.context.view_layer.update()
    def bh(n):
        return arm.matrix_world @ arm.pose.bones[n].head
    grip = (bh("middle_01_r") * 0.45 + bh("middle_02_r") * 0.25 + bh("thumb_02_r") * 0.3)
    hand_dir = (bh("middle_01_r") - bh("hand_r")).normalized()
    up = Vector((0, -0.12, 1)).normalized()
    side = up.cross(hand_dir).normalized()
    fwd = side.cross(up).normalized()
    M = Matrix((side, fwd, up)).transposed().to_4x4()
    M.translation = grip
    staff.parent = arm
    staff.parent_type = "BONE"
    staff.parent_bone = "hand_r"
    bpy.context.view_layer.update()
    staff.matrix_world = M
    bpy.context.view_layer.update()
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.matrix_basis.identity()


# ------------------------------------------------------------------ UV moves for the reused parts
HEAD_MOVES = {
    "face": ((0.0, 0.0, 0.372, 0.36), (0.0, 0.0, 0.744, 0.72)),
    "ears": ((0.245, 0.262, 0.475, 0.495), (0.75, 0.0, 0.98, 0.233)),
    "inner": ((0.07, 0.585, 0.225, 0.70), (0.76, 0.25, 0.915, 0.365)),
    "neck": ((0.695, 0.115, 1.0, 0.255), (0.0, 0.73, 0.61, 1.0)),
}
EYE_BOX = (0.62, 0.745, 0.87, 0.995)
BROW_BOX = (0.885, 0.745, 0.985, 0.845)
LASH_BOX = (0.89, 0.87, 0.98, 0.97)


def _islands(me, uvl):
    """Face islands joined across edges whose two loops share UVs."""
    parent = list(range(len(me.polygons)))
    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]; a = parent[a]
        return a
    edge_faces = {}
    for p in me.polygons:
        for li in p.loop_indices:
            lp = me.loops[li]
            e = me.edges[lp.edge_index].key
            uv = tuple(round(x, 5) for x in uvl.data[li].uv)
            edge_faces.setdefault(e, []).append((p.index, lp.vertex_index, uv))
    for e, lst in edge_faces.items():
        if len(lst) < 2:
            continue
        (f1, v1, uv1), others = lst[0], lst[1:]
        uvs1 = {v: uv for f, v, uv in lst if f == f1}
        for f2, v2, uv2 in others:
            if f2 == f1:
                continue
            uvs2 = {v: uv for f, v, uv in lst if f == f2}
            if all(uvs1.get(v) == uvs2.get(v) for v in uvs2 if v in uvs1):
                parent[find(f2)] = find(f1)
    groups = {}
    for p in me.polygons:
        groups.setdefault(find(p.index), []).append(p.index)
    return list(groups.values())


def _keep_first_uv(me):
    names = [l.name for l in me.uv_layers][1:]
    for nm in names:
        me.uv_layers.remove(me.uv_layers[nm])
    me.uv_layers.active_index = 0
    me.uv_layers[0].active_render = True


def remap_head_uvs(body):
    face = body["Face"]; me = face.data
    _keep_first_uv(me)
    uvl = me.uv_layers[0]
    for isl in _islands(me, uvl):
        pts = [tuple(uvl.data[li].uv) for f in isl for li in me.polygons[f].loop_indices]
        cx = sum(p[0] for p in pts) / len(pts); cy = 1 - sum(p[1] for p in pts) / len(pts)
        key = None
        for k, (sb, db) in HEAD_MOVES.items():
            if sb[0] <= cx <= sb[2] and sb[1] <= cy <= sb[3]:
                key = k; break
        if key is None:
            print("UNMAPPED island", cx, cy, len(isl)); continue
        sb, db = HEAD_MOVES[key]
        for f in isl:
            for li in me.polygons[f].loop_indices:
                u, v = uvl.data[li].uv
                y = 1 - v
                nx = db[0] + (u - sb[0]) / (sb[2] - sb[0]) * (db[2] - db[0])
                ny = db[1] + (y - sb[1]) / (sb[3] - sb[1]) * (db[3] - db[1])
                uvl.data[li].uv = (nx, 1 - ny)
    eyes = body["Eyes"].data
    _keep_first_uv(eyes)
    for d in eyes.uv_layers[0].data:
        u, v = d.uv
        d.uv = (EYE_BOX[0] + u * (EYE_BOX[2] - EYE_BOX[0]), 1 - (EYE_BOX[1] + (1 - v) * (EYE_BOX[3] - EYE_BOX[1])))
    brow = body["Brow_0"]
    if not brow.data.uv_layers:
        brow.data.uv_layers.new(name="UVMap")
    for d in brow.data.uv_layers[0].data:
        d.uv = ((BROW_BOX[0] + BROW_BOX[2]) / 2, 1 - (BROW_BOX[1] + BROW_BOX[3]) / 2)


def remap_outfit_uvs(body):
    for name, region in (("P_Arms", "peasant"), ("P_Body", "peasant"), ("P_Legs", "peasant"), ("R_Feet", "ranger")):
        x0, y0, x1, y1 = REG[region]
        me = body[name].data
        for l in list(me.uv_layers)[1:]:
            me.uv_layers.remove(l)
        for d in me.uv_layers[0].data:
            u, v = d.uv
            d.uv = ((x0 + u * (x1 - x0)) / ATLAS, 1 - (y0 + (1 - v) * (y1 - y0)) / ATLAS)


# ------------------------------------------------------------------ materials
def _gltf_output_group():
    g = bpy.data.node_groups.get("glTF Material Output")
    if g:
        return g
    g = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
    g.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    return g


def make_material(name, prefix, emissive=None, emit_strength=1.0, tex_dir=None):
    tex_dir = tex_dir or TEX_OUT
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    def img(fname, color=True):
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = bpy.data.images.load(os.path.join(tex_dir, fname), check_existing=True)
        if not color:
            n.image.colorspace_settings.name = "Non-Color"
        return n
    base = img(prefix + "_BaseColor.png")
    nt.links.new(base.outputs["Color"], bsdf.inputs["Base Color"])
    orm = img(prefix + "_ORM.png", False)
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(orm.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    grp = nt.nodes.new("ShaderNodeGroup"); grp.node_tree = _gltf_output_group()
    nt.links.new(sep.outputs["Red"], grp.inputs["Occlusion"])
    nm = img(prefix + "_Normal.png", False)
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(nm.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    if emissive:
        em = img(emissive)
        nt.links.new(em.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    return m


# ------------------------------------------------------------------ animations
SHOW_CLIPS = ["Idle", "Walking_A", "Running_A", "Jump_Full_Short", "Spellcast_Shoot", "Spellcast_Raise",
              "2H_Melee_Attack_Chop", "Hit_A", "Death_A", "Dodge_Forward", "Spellcasting", "Cheer"]


def load_actions(arm):
    before = set(bpy.data.actions)
    objs = imp(ANIMS_GLB)
    acts = [a for a in bpy.data.actions if a not in before]
    for o in objs:
        bpy.data.objects.remove(o, do_unlink=True)
    keep = {}
    for a in acts:
        base = a.name.split("|")[-1]
        for c in SHOW_CLIPS:
            if base == c or base.startswith(c + "_") and base[len(c) + 1:].isdigit() or base == c + ".001":
                keep[c] = a
    for a in acts:
        if a not in keep.values():
            bpy.data.actions.remove(a)
    for c, a in keep.items():
        a.name = c
        a.use_fake_user = True
    print("ACTIONS", sorted(keep))
    return keep


# ------------------------------------------------------------------ main
# module (equipment slot) -> parts; LOD ratios per part (LOD1, LOD2; 0 = dropped)
# ------------------------------------------------------------------ gloves (split hands + cuffs)
def _split_faces(ob, keep_fn, name):
    """Copy of `ob` that only keeps faces whose centre passes keep_fn."""
    import bmesh
    c = ob.copy(); c.data = ob.data.copy(); c.name = name; c.data.name = name
    link(c)
    bm = bmesh.new(); bm.from_mesh(c.data)
    mw = ob.matrix_world
    dead = [f for f in bm.faces if not keep_fn(mw @ f.calc_center_median())]
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    bm.to_mesh(c.data); bm.free()
    return c


def make_gloves(arm, body):
    """Gloves become their own swappable module: the hands of the base arms
    mesh are split off (with a 1.5 cm overlap so no hole ever opens at the
    wrist), inflated a little and finished with flared, silver-piped cuffs."""
    src = body["P_Arms"]
    WR = 0.632
    hands = _split_faces(src, lambda c: abs(c.x) > WR - 0.012, "Gloves_Hands")
    arms = _split_faces(src, lambda c: abs(c.x) < WR + 0.004, "P_Arms_cut")
    me = hands.data
    for v in me.vertices:
        v.co = v.co + v.normal * 0.0009
    # replace the arms mesh in place (keeps weights + UVs)
    old = src.data
    src.data = arms.data
    bpy.data.objects.remove(arms, do_unlink=True)
    bpy.data.meshes.remove(old)
    pts = world_points(hands)
    parts = [hands]
    for side in (1, -1):
        NR, NA = 7, 32
        rings = []
        x0, x1 = 0.612, 0.652
        for j in range(NR):
            v = j / (NR - 1)
            x = x0 + (x1 - x0) * v
            sl = [p for p in world_points(src) + pts if abs(p.x - side * min(x, 0.645)) < 0.008]
            cy = (min(p.y for p in sl) + max(p.y for p in sl)) * 0.5
            cz = (min(p.z for p in sl) + max(p.z for p in sl)) * 0.5
            ry = (max(p.y for p in sl) - min(p.y for p in sl)) * 0.5
            rz = (max(p.z for p in sl) - min(p.z for p in sl)) * 0.5
            grow = 0.0035 + 0.007 * (1 - v) ** 1.5
            row = []
            for i in range(NA):
                a = 2 * math.pi * i / NA
                top = max(0.0, math.sin(a))
                xx = x - 0.012 * top ** 2 * (1 - v)          # cuff points up the forearm on the back of the hand
                row.append(Vector((side * xx, cy + math.cos(a) * (ry + grow), cz + math.sin(a) * (rz + grow))))
            rings.append(row)
        cuff = grid_mesh("GloveCuff_%d" % side, rings, closed_u=True, uv_fn=lambda u, v: reg_uv("belt", u * 3 % 1.0001, v))
        _orient_outward(cuff, lambda c: Vector((c.x, 0.055, 1.418)))
        m = cuff.modifiers.new("Solid", "SOLIDIFY"); m.thickness = 0.0025; m.offset = -1; m.use_rim = True
        apply_mod(cuff, m)
        pipe = tube("GlovePipe_%d" % side, rings[0], 0.0014, 6, lambda u, v: reg_uv("silver", u, v), closed=True)
        top = rings[NR // 2][NA // 4]
        n = Vector((0, 0, 1))
        gem = brilliant("GloveGem_%d" % side, top + n * 0.0025, 0.0045, n, 6)
        bz = bezel("GloveBezel_%d" % side, top + n * 0.0015, 0.0045, n, 0.002, 12)
        lo, hb = ("lowerarm_l", "hand_l") if side > 0 else ("lowerarm_r", "hand_r")
        for o in (cuff, pipe, gem, bz):
            W = []
            for vtx in o.data.vertices:
                t = smoothstep(0.622, 0.648, abs(vtx.co.x))
                W.append({lo: 1 - t, hb: t} if t < 0.999 else {hb: 1.0})
            set_weights(o, W)
        parts += [cuff, pipe, gem, bz]
    g = join(parts, "Gloves")
    bind(g, arm); clean_weights(g)
    return g


# ------------------------------------------------------------------ pauldrons (A-pose, unposed like the mantle)
def make_pauldrons(arm, body, mantle):
    set_a_pose(arm, A_POSE_DEG)
    pm = posed_copy(mantle, "TMP_PMantle"); pa = posed_copy(body["P_Arms"], "TMP_PArms"); pbd = posed_copy(body["P_Body"], "TMP_PBody")
    tree = bvh_of([pm, pa, pbd])
    parts = []
    LAMES = [  # alpha from the arm axis (deg): start, end; azimuth half span; gap above the surface
        (104, 58, 78, 0.017),
        (64, 42, 72, 0.012),
        (48, 27, 66, 0.008),
    ]
    for side in (1, -1):
        pb = arm.pose.bones["upperarm_l" if side > 0 else "upperarm_r"]
        head = arm.matrix_world @ pb.head; tail = arm.matrix_world @ pb.tail
        out = (tail - head).normalized()
        up = (Vector((0, 0, 1)) - out * out.z).normalized()
        fwd = out.cross(up).normalized()
        if fwd.y > 0:
            fwd = -fwd
        C = head + up * 0.005 - out * 0.01
        for k, (a0, a1, bmax, gap) in enumerate(LAMES):
            NA, NB = 7, 29
            grid = []
            for j in range(NA):
                row = []
                for i in range(NB):
                    bt = (i / (NB - 1)) * 2 - 1
                    beta = math.radians(bmax) * bt
                    tip = 1 - bt * bt
                    a_end = a1 - 7 * tip          # shield-like pointed lower edge
                    a_beg = a0 - 4 * (1 - tip)
                    alpha = math.radians(a_beg + (a_end - a_beg) * j / (NA - 1))
                    d = (out * math.cos(alpha) + (up * math.cos(beta) + fwd * math.sin(beta)) * math.sin(alpha)).normalized()
                    hit = tree.ray_cast(C + d * 0.4, -d, 0.45)
                    p = hit[0] + d * gap if hit[0] else C + d * 0.12
                    row.append(p)
                grid.append(row)
            # smooth into a clean stiff shell
            for _ in range(6):
                new = [list(r) for r in grid]
                for j in range(NA):
                    for i in range(NB):
                        acc = grid[j][i] * 4; n = 4
                        for dj, di in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                            jj, ii = j + dj, i + di
                            if 0 <= jj < NA and 0 <= ii < NB:
                                acc += grid[jj][ii]; n += 1
                        new[j][i] = acc / n
                grid = new
                for j in range(NA):
                    for i in range(NB):
                        q = grid[j][i]
                        hit = tree.find_nearest(q)
                        if hit[0] is not None and (q - hit[0]).length < gap * 0.85:
                            grid[j][i] = hit[0] + (q - hit[0]).normalized() * gap * 0.85 if (q - hit[0]).length > 1e-6 else q
            # slight outward roll of the lower rim
            for i in range(NB):
                grid[-1][i] = grid[-1][i] + (grid[-1][i] - C).normalized() * 0.003
            ob = grid_mesh("Pauldron_%d_%d" % (side, k), grid,
                           uv_fn=lambda u, v, k=k: reg_uv("silver_orn", u, min(1.0, 0.15 + 0.7 * v)))
            _orient_outward(ob, lambda c, C=C: C)
            _solidify_lined(ob, 0.003, "silver_orn", "silver_dark", "silver")
            parts.append(ob)
            # silver piping along the lower edge
            parts.append(tube("PauldronPipe_%d_%d" % (side, k), grid[-1], 0.0016, 6, lambda u, v: reg_uv("silver", u, v)))
            if k == 0:
                c = grid[NA // 2][NB // 2]
                n = (c - C).normalized()
                parts.append(bezel("PauldronBezel_%d" % side, c + n * 0.0035, 0.0095, n, 0.0035))
                parts.append(brilliant("PauldronGem_%d" % side, c + n * 0.0045, 0.0095, n, 8))
                for s2 in (-1, 1):
                    c2 = grid[NA // 2 + 1][NB // 2 + s2 * 6]
                    n2 = (c2 - C).normalized()
                    parts.append(brilliant("PauldronStud_%d_%d" % (side, s2), c2 + n2 * 0.003, 0.0042, n2, 6))
    src = join([pm, pa], "TMP_PWSRC")
    obs = []
    for o in parts:
        transfer_weights(o, src, smooth=0)
        obs.append(o)
    ob = join(obs, "Pauldrons")
    # stiff plates: average the weights of each connected piece
    W = read_weights(ob)
    import bmesh
    bm = bmesh.new(); bm.from_mesh(ob.data); bm.verts.ensure_lookup_table()
    seen = set()
    for v in bm.verts:
        if v.index in seen:
            continue
        stack = [v]; isl = []
        seen.add(v.index)
        while stack:
            x = stack.pop(); isl.append(x.index)
            for e in x.link_edges:
                o2 = e.other_vert(x)
                if o2.index not in seen:
                    seen.add(o2.index); stack.append(o2)
        avg = {}
        for i in isl:
            for b, w in W[i].items():
                avg[b] = avg.get(b, 0.0) + w / len(isl)
        for b in [b for b in avg if b.startswith(("hand", "index", "thumb", "middle", "ring", "pinky", "lowerarm"))]:
            avg.pop(b)
        # keep 35 % of the per-vertex variation so the plates flex a little with the deltoid
        for i in isl:
            w = {b: avg.get(b, 0.0) * 0.65 + W[i].get(b, 0.0) * 0.35 for b in set(avg) | set(W[i])}
            W[i] = {b: x for b, x in w.items() if x > 0.01 and not b.startswith(("hand", "index", "thumb", "middle", "ring", "pinky"))}
    bm.free()
    write_weights(ob, W)
    clean_weights(ob)
    unpose(ob, arm)
    for o in (src, pbd):
        bpy.data.objects.remove(o, do_unlink=True)
    clear_pose(arm)
    bind(ob, arm)
    return ob


# ------------------------------------------------------------------ chest armour: fitted bodice (corselet)
def make_bodice(arm, body):
    tree = bvh_of([body["P_Body"]])
    NT, NZ = 120, 12
    rows = []
    def z_bot(th):
        front = max(0.0, -math.sin(th))
        return 1.077 - 0.028 * front ** 2
    def z_top(th):
        s = math.sin(th)
        front = max(0.0, -s); back = max(0.0, s)
        dth = (th + math.pi / 2 + math.pi) % (2 * math.pi) - math.pi      # 0 at the front centre
        bust = math.exp(-((abs(dth) - 0.42) / 0.26) ** 2)
        return 1.255 + 0.04 * front * bust + 0.015 * front - 0.035 * back
    for k in range(NZ):
        h = k / (NZ - 1)
        row = []
        for i in range(NT):
            th = 2 * math.pi * i / NT - math.pi / 2
            z = z_bot(th) + (z_top(th) - z_bot(th)) * h
            c = Vector((0, 0.02, z))
            d = Vector((math.cos(th), math.sin(th), 0))
            hit = tree.ray_cast(c + d * 0.5, -d, 0.6)
            row.append(hit[0] + d * 0.0045 if hit[0] else c + d * 0.13)
        rows.append(row)
    # stiff panels: relax vertically, keep the fit
    for _ in range(3):
        new = [list(r) for r in rows]
        for k in range(1, NZ - 1):
            for i in range(NT):
                new[k][i] = (rows[k - 1][i] + rows[k][i] * 2 + rows[k + 1][i]) * 0.25
        rows = new
        for k in range(NZ):
            for i in range(NT):
                rows[k][i], _ = push_out(tree, rows[k][i], 0.0045, 0.05)
    ob = grid_mesh("Bodice", rows, closed_u=True, uv_fn=lambda u, v: reg_uv("mantle", (u * 2) % 1.0001, 0.62 + 0.33 * (1 - v)))
    _orient_outward(ob, lambda c: Vector((0, 0.02, c.z)))
    _solidify_lined(ob, 0.0028, "mantle", "mantle_in", "silver")
    parts = [ob]
    for k in (0, NZ - 1):
        parts.append(tube("BodicePipe_%d" % k, rows[k], 0.0017, 6, lambda u, v: reg_uv("silver", u, v), closed=True))
    # vertical silver boning ribs at the front and sides
    for th_deg in (-90, -125, -55, -165, -15):
        i = int(round(((math.radians(th_deg) + math.pi / 2) % (2 * math.pi)) / (2 * math.pi) * NT)) % NT
        d = Vector((math.cos(math.radians(th_deg)), math.sin(math.radians(th_deg)), 0))
        path = [rows[k][i] + d * 0.0012 for k in range(NZ)]
        parts.append(tube("BodiceRib_%d" % th_deg, path, 0.0014, 5, lambda u, v: reg_uv("silver", u, v), flat=0.5,
                          up=lambda kk, d=d: d))
    # front jewel at the neckline dip
    i = 0
    fc = rows[NZ - 1][i] + Vector((0, -0.003, -0.016))
    fwd = Vector((0, -1, 0))
    parts.append(lozenge_plate("BodiceJewelPlate", fc, 0.022, 0.028, 0.004, fwd, Vector((0, 0, 1)), "silver_orn", 0.3))
    parts.append(bezel("BodiceBezel", fc + fwd * 0.0022, 0.0062, fwd, 0.0025))
    parts.append(brilliant("BodiceGem", fc + fwd * 0.003, 0.0062, fwd, 8))
    src = _weight_source(body, ["P_Body"])
    g = join(parts, "Bodice")
    transfer_weights(g, src, smooth=2)
    bind(g, arm); clean_weights(g)
    return g


# ------------------------------------------------------------------ boots: knee cuffs with silver poleyn
def make_boot_cuffs(arm, body):
    pts = world_points(body["R_Feet"])
    zt = max(p.z for p in pts)
    parts = []
    for side in (1, -1):
        sp = [p for p in pts if p.x * side > 0]
        NR, NA = 6, 36
        rings = []
        for j in range(NR):
            v = j / (NR - 1)
            z = zt - 0.045 + 0.075 * v
            sl = [p for p in sp if abs(p.z - min(z, zt - 0.006)) < 0.01]
            cx = (min(p.x for p in sl) + max(p.x for p in sl)) * 0.5
            cy = (min(p.y for p in sl) + max(p.y for p in sl)) * 0.5
            rx = (max(p.x for p in sl) - min(p.x for p in sl)) * 0.5
            ry = (max(p.y for p in sl) - min(p.y for p in sl)) * 0.5
            flare = 0.004 + 0.016 * v ** 1.6
            row = []
            for i in range(NA):
                a = 2 * math.pi * i / NA - math.pi / 2         # front first
                front = max(0.0, -math.sin(a))
                zz = z + 0.03 * front ** 4 * v                 # pointed front over the knee
                row.append(Vector((cx + math.cos(a) * (rx + flare), cy + math.sin(a) * (ry + flare), zz)))
            rings.append(row)
        cuff = grid_mesh("BootCuff_%d" % side, rings, closed_u=True, uv_fn=lambda u, v: reg_uv("belt", (u * 3) % 1.0001, 1 - v))
        _orient_outward(cuff, lambda c, cx=cx, cy=cy: Vector((cx, cy, c.z)))
        _solidify_lined(cuff, 0.003, "belt", "mantle_in", "silver")
        pipe = tube("BootPipe_%d" % side, rings[-1], 0.0018, 6, lambda u, v: reg_uv("silver", u, v), closed=True)
        fr = rings[NR - 2][0]
        n = Vector((0, -1, 0.25)).normalized()
        plate = lozenge_plate("BootPlate_%d" % side, fr + n * 0.003, 0.03, 0.036, 0.004, n, Vector((0, 0.25, 1)), "silver_orn", 0.2)
        gem = brilliant("BootGem_%d" % side, fr + n * 0.0065, 0.0055, n, 8)
        th, ca = ("thigh_l", "calf_l") if side > 0 else ("thigh_r", "calf_r")
        for o in (cuff, pipe, plate, gem):
            rigid(o, ca)
        parts += [cuff, pipe, plate, gem]
    g = join(parts, "Boot_Cuffs")
    bind(g, arm); clean_weights(g)
    return g


MODULES = {
    "Head": ["Face", "Eyes", "Brow_0", "Lashes"],
    "Hair": ["Hair_Long", "Hair_Locks"],
    "Torso": ["P_Body"],
    "Arms": ["P_Arms"],
    "Legs": ["P_Legs"],
    "Gloves": ["Gloves"],
    "Boots": ["R_Feet", "Boot_Cuffs"],
    "Robe": ["Robe_Skirt"],
    "Mantle": ["Mantle", "Collar"],
    "Belt": ["Belt", "Belt_Ornaments", "Belt_Pouches"],
    "Bracers": ["Bracers"],
    "Pauldrons": ["Pauldrons"],
    "Chest": ["Bodice"],
    "Jewelry": ["Circlet", "Necklace"],
}
LOD_RATIO = {   # PC: (LOD1 medium distance, LOD2 far) relative to the base mesh; 0 = dropped
    "Face": (1.0, 0.45), "Eyes": (1.0, 0.5), "Brow_0": (1.0, 1.0), "Lashes": (1.0, 0.0), "Hair_Long": (0.8, 0.3), "Hair_Locks": (0.7, 0.25),
    "P_Body": (0.8, 0.35), "P_Arms": (0.6, 0.25), "P_Legs": (0.7, 0.3), "R_Feet": (0.5, 0.15),
    "Robe_Skirt": (0.7, 0.25), "Mantle": (0.7, 0.25), "Collar": (1.0, 0.4), "Belt": (0.7, 0.3),
    "Belt_Ornaments": (0.7, 0.25), "Belt_Pouches": (0.7, 0.25), "Bracers": (0.7, 0.3), "Circlet": (0.8, 0.3), "Necklace": (0.8, 0.3),
    "Gloves": (0.7, 0.25), "Boot_Cuffs": (0.7, 0.3), "Pauldrons": (0.7, 0.3), "Bodice": (0.7, 0.25),
}
# LOD0 (PC close-up) gets one Catmull-Clark level on the organic / cloth parts
SUBDIV = {"Face", "Hair_Long", "Hair_Locks", "P_Arms", "R_Feet", "Robe_Skirt", "Mantle", "Collar",
          "Gloves", "Bodice", "Boot_Cuffs", "Bracers"}


def subdivide(ob, levels=1):
    m = ob.modifiers.new("Sub", "SUBSURF")
    m.levels = levels; m.render_levels = levels; m.quality = 3
    m.uv_smooth = "PRESERVE_BOUNDARIES"; m.boundary_smooth = "ALL"
    activate(ob)
    while ob.modifiers.find(m.name) > 0:
        bpy.ops.object.modifier_move_up(modifier=m.name)
    bpy.ops.object.modifier_apply(modifier=m.name)
MAT_OF = {"Head": "Head", "Hair": "Hair"}
if GRAFT:
    MODULES["Head"] = ["SerHead"]
    MODULES.pop("Hair")
    LOD_RATIO["SerHead"] = (0.40, 0.15)


def sculpt_face(body):
    """Soft proportional edits of the base head (femininity pass): slimmer
    jaw, smaller chin, finer nose, fuller lips, a touch of cheekbone."""
    f = body["Face"]; mw = f.matrix_world; mwi = mw.inverted()
    g = lambda d: math.exp(-d * d)
    for v in f.data.vertices:
        p = mw @ v.co
        x, y, z = p.x, p.y, p.z
        ax = abs(x)
        # jaw: narrow towards the chin, mostly at the front of the face
        wz = smoothstep(1.628, 1.565, z) * smoothstep(1.505, 1.545, z)
        wf = smoothstep(0.045, -0.035, y)
        k = 0.1 * wz * wf * smoothstep(0.012, 0.05, ax)
        p.x = x * (1 - k)
        # chin: a little smaller and softer
        wc = g((z - 1.552) / 0.014) * g(ax / 0.03) * smoothstep(-0.05, -0.08, y)
        p.y += 0.003 * wc
        p.z += 0.0015 * wc
        # nose: shorter tip, narrower wings and bridge
        wn = g((z - 1.617) / 0.02) * g(ax / 0.024) * smoothstep(-0.08, -0.106, y)
        p.y += 0.0042 * wn
        p.x *= 1 - 0.12 * g((z - 1.612) / 0.016) * g(ax / 0.026) * smoothstep(-0.075, -0.1, y)
        wb = g((z - 1.645) / 0.014) * g(ax / 0.014) * smoothstep(-0.08, -0.1, y)
        p.x *= 1 - 0.1 * wb
        # lips: fuller, slightly forward
        wl = g((z - 1.585) / 0.009) * g(ax / 0.024) * smoothstep(-0.065, -0.088, y)
        p.y -= 0.0032 * wl
        p.z = 1.585 + (p.z - 1.585) * (1 + 0.16 * wl)     # fuller lips (v5)
        # cheekbones
        wk = g((z - 1.632) / 0.016) * g((ax - 0.062) / 0.018) * smoothstep(0.0, -0.06, y)
        p.x += math.copysign(0.0016 * wk, x)
        # reference pass (v4): softer V-shaped lower face, slightly shorter chin
        wj = smoothstep(1.615, 1.56, p.z) * smoothstep(1.50, 1.54, p.z) * smoothstep(0.04, -0.03, p.y)
        p.x *= 1 - 0.06 * wj * smoothstep(0.015, 0.055, abs(p.x))
        wch = smoothstep(1.60, 1.548, p.z) * smoothstep(1.505, 1.54, p.z) * smoothstep(0.02, -0.05, p.y)
        p.z += 0.0035 * wch
        # shorter lower face: nose tip, mouth and chin move up a little
        wf2 = smoothstep(0.03, -0.04, p.y) * smoothstep(1.50, 1.535, p.z)
        p.z += wf2 * (0.0012 * smoothstep(1.632, 1.612, p.z) + 0.0016 * smoothstep(1.60, 1.575, p.z))
        # slimmer neck (hidden by the collar below 1.47)
        wn2 = smoothstep(1.47, 1.505, p.z) * smoothstep(1.555, 1.53, p.z)
        p.x *= 1 - 0.07 * wn2
        p = _eye_scale(p)
        v.co = mwi @ p
    f.data.update()
    e = body["Eyes"]; mw = e.matrix_world; mwi = mw.inverted()
    for v in e.data.vertices:
        v.co = mwi @ _eye_scale(mw @ v.co, eyeball=True)
    e.data.update()
    b = body["Brow_0"]; mw = b.matrix_world; mwi = mw.inverted()
    bp = [mw @ v.co for v in b.data.vertices]
    def zc(x):      # brow centre line
        s_ = [q.z for q in bp if abs(abs(q.x) - x) < 0.004]
        return sum(s_) / len(s_) if s_ else None
    for v, p in zip(b.data.vertices, bp):
        ax = abs(p.x)
        c_ = zc(ax)
        if c_ is not None:
            # fuller brows: thicker at the head, tapering to a fine tail
            p.z = c_ + (p.z - c_) * (1.0 + 0.9 * smoothstep(0.066, 0.015, ax))
        p.z += 0.0012 * smoothstep(0.012, 0.04, ax)   # arched tails
        p = _eye_scale(p)
        p.y -= 0.0006
        v.co = mwi @ p
    b.data.update()


EYE_C = Vector((0.0345, -0.0637, 1.6559))
EYE_SCALE = 1.24        # bigger eyes (reference heroines: large, expressive)
EYE_OPEN = 1.06         # extra vertical opening of the lids


def _eye_scale(p, eyeball=False):
    """Bigger, more open eyes (v5: reference heroines have eyes ~35 % larger
    relative to the face). Scales around each eye centre in X/Z (depth only a
    quarter as much, so the lids do not bulge); the eyeball gets exactly the
    centre value, the face blends out by r = 4.4 cm and never crosses the
    midline (nose bridge)."""
    c = Vector((math.copysign(EYE_C.x, p.x), EYE_C.y, EYE_C.z))
    d = p - c
    if eyeball:
        w = 1.0; wo = 0.0
    else:
        if p.y > c.y + 0.03:
            return p
        r = Vector((d.x, d.z)).length
        w = smoothstep(0.044, 0.018, r) * smoothstep(0.0, 0.014, abs(p.x))
        wo = smoothstep(0.026, 0.014, r)
    k = 1 + (EYE_SCALE - 1) * w
    ky = 1 + (EYE_SCALE - 1) * 0.25 * w
    q = Vector((c.x + d.x * k, c.y + d.y * ky, c.z + d.z * k))
    q.z = c.z + (q.z - c.z) * (1 + (EYE_OPEN - 1) * wo)
    return q


def make_lashes(arm, body):
    """Upper eyelashes: a fan of tapered, curled strands rooted on the upper
    lid margin. The margin is found by ray casting from the front: the lowest
    point above the eye centre where the face covers the eyeball."""
    tf = bvh_of([body["Face"]]); te = bvh_of([body["Eyes"]])
    ep = world_points(body["Eyes"])
    x0, y0, x1, y1 = LASH_BOX
    uvc = ((x0 + x1) * 0.5, 1 - (y0 + y1) * 0.5)
    fwd = Vector((0, 1, 0))
    def eye_visible(x, z, cy):
        o = Vector((x, cy - 0.3, z))
        hf = tf.ray_cast(o, fwd, 0.6); he = te.ray_cast(o, fwd, 0.6)
        return he[0] is not None and (hf[0] is None or he[3] < hf[3] - 0.0002), hf
    parts = []
    for side in (1, -1):
        e = [p for p in ep if p.x * side > 0]
        c = sum(e, Vector()) / len(e)
        r = max((p - c).length for p in e)
        xs = [c.x + r * (-1 + 2 * k / 80) for k in range(81)]
        vis = [x for x in xs if eye_visible(x, c.z + 0.001, c.y)[0]]
        if len(vis) < 4:
            continue
        xa, xb = min(vis), max(vis)
        N = 44
        for k in range(N):
            t = k / (N - 1)
            x = xa + (xb - xa) * (0.04 + 0.92 * t)
            z = c.z
            root = None
            while z < c.z + r:
                ok, hf = eye_visible(x, z, c.y)
                if not ok:
                    if hf[0] is not None:
                        root = hf[0]
                    break
                z += 0.00025
            if root is None:
                continue
            outer = t if side > 0 else 1 - t          # 1 = temple side
            out = Vector((root.x - c.x, root.y - c.y, 0)).normalized() * 0.35 + Vector((0, -1, 0))
            out = out.normalized()
            length = 0.0055 + 0.005 * smoothstep(0.15, 0.9, outer)
            sweep = (out * 0.7 + Vector((0, 0, 1)) * 0.3 + Vector((math.copysign(1, root.x - c.x), 0, 0)) * 0.25 * (outer - 0.4)).normalized()
            path = []
            for j in range(6):
                f = j / 5
                path.append(root + sweep * length * f + Vector((0, 0, 1)) * (0.0022 * f * f) + Vector((0, -1, 0)) * 0.0003)
            parts.append(tube("Lash_%d_%d" % (side, k), path, 0.00034, 4, lambda u, v: uvc,
                              taper=lambda f: 1.0 - 0.85 * f))
    ob = join(parts, "Lashes")
    rigid(ob, "Head")
    bind(ob, arm)
    return ob


# ------------------------------------------------------------------ figure (v5)
LEG_K = 1.075           # longer legs (ankle -> hip stretched 7.5 %)
LEG_Z0, LEG_Z1 = 0.13, 0.93
BUST = 0.040            # forward fullness of the bust (m)
WAIST = 0.11            # waist narrowing (fraction)


def figure_warp(p):
    """One smooth space warp applied to every mesh AND the rest skeleton after
    the outfit is built, so all layers (body, bodice, robe, mantle, belt,
    hair) move together and keep their gaps: fuller bust, narrower waist,
    longer legs (slimmer, taller silhouette)."""
    x, y, z = p.x, p.y, p.z
    ax = abs(x)
    # bust: forward/up bulge of the front of the chest, two lobes
    cy = -0.005
    front = smoothstep(cy + 0.02, cy - 0.07, y)
    lobe = math.exp(-((ax - 0.072) / 0.052) ** 2 - ((z - 1.322) / 0.062) ** 2)
    mid = math.exp(-(x / 0.07) ** 2 - ((z - 1.31) / 0.07) ** 2) * 0.35
    b = BUST * max(lobe, mid) * front * smoothstep(0.2, 0.14, ax)
    y -= b
    z += 0.25 * b
    x += math.copysign(0.18 * b, x) if ax > 1e-6 else 0.0
    # waist: pull towards the torso axis
    wz = math.exp(-((z - 1.115) / 0.075) ** 2)
    r = math.hypot(x, y - cy)
    wr = smoothstep(0.26, 0.18, r)
    k = 1 - WAIST * wz * wr
    x *= k
    y = cy + (y - cy) * (1 - 0.6 * WAIST * wz * wr)
    # legs: stretch between the ankles and the hips, lift everything above
    if z > LEG_Z1:
        z += (LEG_Z1 - LEG_Z0) * (LEG_K - 1)
    elif z > LEG_Z0:
        z = LEG_Z0 + (z - LEG_Z0) * LEG_K
    return Vector((x, y, z))


def reshape_figure(arm, objs):
    for ob in objs:
        if ob.type != "MESH":
            continue
        mw = ob.matrix_world; mwi = mw.inverted()
        me = ob.data
        if me.shape_keys:
            for kb in me.shape_keys.key_blocks:
                for d in kb.data:
                    d.co = mwi @ figure_warp(mw @ d.co)
        else:
            for v in me.vertices:
                v.co = mwi @ figure_warp(mw @ v.co)
        me.update()
    activate(arm)
    bpy.ops.object.mode_set(mode="EDIT")
    mw = arm.matrix_world; mwi = mw.inverted()
    for eb in arm.data.edit_bones:
        roll = eb.roll
        eb.head = mwi @ figure_warp(mw @ eb.head)
        eb.tail = mwi @ figure_warp(mw @ eb.tail)
        eb.roll = roll
    bpy.ops.object.mode_set(mode="OBJECT")


def build_all():
    arm, body = load_base()
    if GRAFT:
        body["SerHead"] = load_graft_head(arm, body)
    else:
        sculpt_face(body)
        make_lashes(arm, body)
    skirt = make_skirt(arm, body)
    mantle, collar = make_mantle(arm, body)
    belt, rows = make_belt(arm, body, skirt)
    orn, pouches = make_belt_gear(arm, rows)
    bracers = make_bracers(arm, body)
    remap_outfit_uvs(body)
    gloves = make_gloves(arm, body)
    paul = make_pauldrons(arm, body, mantle)
    bodice = make_bodice(arm, body)
    cuffs = make_boot_cuffs(arm, body)
    circ, neck = make_jewelry(arm, body)
    load_actions(arm)
    if GRAFT:
        for n in ("Face", "Eyes", "Brow_0", "Hair_Long"):
            bpy.data.objects.remove(body.pop(n), do_unlink=True)
    else:
        make_long_hair(arm, body, [mantle, collar, paul])
        remap_head_uvs(body)
    staff = make_staff()
    for o in list(bpy.data.objects):
        if o.name.startswith(("WSRC_", "TMP_")):
            bpy.data.objects.remove(o, do_unlink=True)
    parts = {o.name: o for o in bpy.data.objects if o.type == "MESH" and o.name != "Staff"}
    reshape_figure(arm, list(parts.values()))
    return arm, parts, staff


def lod_textures(size):
    from PIL import Image
    d = os.path.join(TEX_OUT, "%d" % size)
    os.makedirs(d, exist_ok=True)
    for f in os.listdir(TEX_OUT):
        if not f.endswith(".png"):
            continue
        im = Image.open(os.path.join(TEX_OUT, f))
        w, h = im.size
        sc = size / max(w, h) if "Emissive" not in f else size / max(w, h) * 0.5
        if sc < 1.0:
            sz = (max(4, int(w * sc)), max(4, int(h * sc)))
            # per band: PIL premultiplies RGBA on resize (dark fringes on the hair cards)
            im = Image.merge(im.mode, [b.resize(sz, Image.LANCZOS) for b in im.split()])
        im.save(os.path.join(d, f), optimize=True)
    return d


def materials(suffix="", tex_dir=None, simple=False):
    mats = {}
    sets = [("Outfit", "T_Mage_Outfit", "T_Mage_Outfit_Emissive.png", 3.0),
            ("Head", "T_Mage_Head", "T_Mage_Head_Emissive.png", 1.5),
            ("Hair", "T_Mage_Hair", None, 1.0)]
    if GRAFT:
        sets = [sets[0], ("Head", "T_Mage_Face", None, 1.0)]
    for key, prefix, em, es in sets:
        m = make_material("M_Mage_%s%s" % (key, suffix), prefix, em, es, tex_dir)
        if simple:   # LOD2: base colour + emission only
            nt = m.node_tree
            for n in list(nt.nodes):
                if n.type in ("NORMAL_MAP", "SEPARATE_COLOR", "GROUP") or (n.type == "TEX_IMAGE" and ("_Normal" in n.image.name or "_ORM" in n.image.name)):
                    nt.nodes.remove(n)
            b = nt.nodes["Principled BSDF"]
            b.inputs["Roughness"].default_value = 0.6 if key != "Hair" else 0.45
        if key == "Hair":
            # strand cards: alpha scissor (glTF alphaMode MASK, cutoff 0.5 ->
            # Godot alpha scissor: no sorting, casts correct shadows), two-sided
            nt = m.node_tree
            base = next(n for n in nt.nodes if n.type == "TEX_IMAGE" and "_BaseColor" in n.image.name)
            rnd_ = nt.nodes.new("ShaderNodeMath"); rnd_.operation = "ROUND"
            nt.links.new(base.outputs["Alpha"], rnd_.inputs[0])
            nt.links.new(rnd_.outputs[0], nt.nodes["Principled BSDF"].inputs["Alpha"])
            m.use_backface_culling = False
            if hasattr(m, "surface_render_method"):
                m.surface_render_method = "DITHERED"
            else:
                m.blend_method = "CLIP"
        if key == "Head":
            b = m.node_tree.nodes["Principled BSDF"]
            b.inputs["Subsurface Weight"].default_value = 0.12
            b.inputs["Subsurface Radius"].default_value = (0.9, 0.35, 0.25)
            b.inputs["Subsurface Scale"].default_value = 0.01
        mats[key] = m
    return mats


def assign(ob, mat):
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    for p in ob.data.polygons:
        p.material_index = 0


def copy_obj(o, name):
    c = o.copy(); c.data = o.data.copy(); c.name = name; c.data.name = name
    link(c)
    return c


def decimate(ob, ratio):
    if ratio >= 0.999:
        return
    m = ob.modifiers.new("Dec", "DECIMATE")
    m.decimate_type = "COLLAPSE"
    m.ratio = ratio
    m.delimit = {"UV"}
    m.use_collapse_triangulate = True
    activate(ob)
    while ob.modifiers.find(m.name) > 0:
        bpy.ops.object.modifier_move_up(modifier=m.name)
    bpy.ops.object.modifier_apply(modifier=m.name)


def triangulate(ob):
    m = ob.modifiers.new("Tri", "TRIANGULATE")
    m.quad_method = "BEAUTY"; m.ngon_method = "BEAUTY"; m.keep_custom_normals = True
    activate(ob)
    while ob.modifiers.find(m.name) > 0:
        bpy.ops.object.modifier_move_up(modifier=m.name)
    bpy.ops.object.modifier_apply(modifier=m.name)


def collection(name):
    c = bpy.data.collections.get(name) or bpy.data.collections.new(name)
    if c.name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(c)
    return c


def move_to(ob, col):
    for c in list(ob.users_collection):
        c.objects.unlink(ob)
    col.objects.link(ob)


def make_lods(arm, parts):
    out = {0: [], 1: [], 2: []}
    m0 = materials()
    m1 = materials("_LOD1", lod_textures(2048))
    m2 = materials("_LOD2", lod_textures(1024))
    cols = {k: collection("LOD%d" % k) for k in range(3)}
    # LOD0: modular, one mesh per equipment slot
    for mod, names in MODULES.items():
        objs = [copy_obj(parts[n], n + "_c0") for n in names]
        for o, n in zip(objs, names):
            if n in SUBDIV:
                subdivide(o)
        mat = m0[MAT_OF.get(mod, "Outfit")]
        for o in objs:
            assign(o, mat)
        ob = join(objs, "Mage_%s_LOD0" % mod) if len(objs) > 1 else objs[0]
        ob.name = ob.data.name = "Mage_%s_LOD0" % mod
        move_to(ob, cols[0]); out[0].append(ob)
    # LOD1 / LOD2: merged per material (3 meshes, 3 draw calls)
    for lod, mats in ((1, m1), (2, m2)):
        groups = {k: [] for k in mats}
        for mod, names in MODULES.items():
            key = MAT_OF.get(mod, "Outfit")
            for n in names:
                r = LOD_RATIO[n][lod - 1]
                if r <= 0:
                    continue
                c = copy_obj(parts[n], "%s_c%d" % (n, lod))
                decimate(c, r)
                assign(c, mats[key])
                groups[key].append(c)
        for key, objs in groups.items():
            ob = join(objs, "Mage_%s_LOD%d" % (key, lod))
            ob.name = ob.data.name = "Mage_%s_LOD%d" % (key, lod)
            move_to(ob, cols[lod]); out[lod].append(ob)
    for n, o in parts.items():
        bpy.data.objects.remove(o, do_unlink=True)
    for lod in (0, 1, 2):
        for o in out[lod]:
            triangulate(o)
            bind(o, arm)
            clean_weights(o)
    return out, (m0, m1, m2)


def staff_lods(staff, mats):
    col = collection("Staff")
    res = []
    for lod, r in ((0, 1.0), (1, 0.5), (2, 0.22)):
        c = copy_obj(staff, "Mage_Staff_LOD%d" % lod)
        decimate(c, r)
        triangulate(c)
        assign(c, mats[lod]["Outfit"])
        move_to(c, col)
        res.append(c)
    bpy.data.objects.remove(staff, do_unlink=True)
    return res


def gltf_export(path, objs, anims):
    props = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    kw = dict(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_skins=True,
              export_animations=anims, export_image_format="AUTO", export_materials="EXPORT",
              export_extras=False, export_tangents=True)
    if "export_image_quality" in props:
        kw["export_image_quality"] = 100
    if anims and "export_animation_mode" in props:
        kw["export_animation_mode"] = "NLA_TRACKS"
    if "export_def_bones" in props:
        kw["export_def_bones"] = False
    for k in list(kw):
        if k not in props and k != "filepath":
            kw.pop(k)
    activate(objs[0])
    for o in objs:
        o.hide_set(False)
        o.select_set(True)
    bpy.ops.export_scene.gltf(**kw)
    print("EXPORTED", path, round(os.path.getsize(path) / 1e6, 2), "MB")


def nla_tracks(arm):
    """Blender 5 slotted actions imported from another rig are not picked up by
    the exporter's ACTIONS mode, so every clip gets its own NLA track (the glTF
    exporter names each animation after its track)."""
    ad = arm.animation_data or arm.animation_data_create()
    ad.action = None
    for t in list(ad.nla_tracks):
        ad.nla_tracks.remove(t)
    tracks = []
    for act in sorted(bpy.data.actions, key=lambda a: a.name):
        t = ad.nla_tracks.new()
        t.name = act.name
        st = t.strips.new(act.name, int(act.frame_range[0]), act)
        if hasattr(st, "action_slot") and act.slots:
            st.action_slot = act.slots[0]
        tracks.append(t)
    return tracks


def report(lods, staffs, arm):
    lines = []
    for lod, objs in lods.items():
        tris = sum(tri_count(o) for o in objs)
        verts = sum(len(o.data.vertices) for o in objs)
        mats = {m.name for o in objs for m in o.data.materials}
        lines.append("LOD%d: %d meshes, %d tris, %d verts, %d materials (%s)" % (lod, len(objs), tris, verts, len(mats), ", ".join(sorted(mats))))
        for o in objs:
            lines.append("    %-22s %6d tris  %5d verts  %2d bones" % (o.name, tri_count(o), len(o.data.vertices), len(o.vertex_groups)))
    for s in staffs:
        lines.append("%s: %d tris" % (s.name, tri_count(s)))
    lines.append("Skeleton: %d bones (%s ... )" % (len(arm.data.bones), ", ".join(b.name for b in list(arm.data.bones)[:8])))
    lines.append("Animations: %s" % ", ".join(sorted(a.name for a in bpy.data.actions)))
    txt = "\n".join(lines)
    print(txt)
    open(os.path.join(OUT, "stats_blender.txt"), "w").write(txt + "\n")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    arm, parts, staff = build_all()
    lods, mats = make_lods(arm, parts)
    staffs = staff_lods(staff, mats)
    arm.name = "Armature"
    report(lods, staffs, arm)
    gx = os.path.join(OUT, "glb")
    os.makedirs(gx, exist_ok=True)
    tracks = nla_tracks(arm)
    for lod in (0, 1, 2):
        gltf_export(os.path.join(gx, "mage_female_LOD%d.glb" % lod), [arm] + lods[lod], True)
        # staff at the origin (grip), Z-up in Blender -> Y-up in glTF
        gltf_export(os.path.join(gx, "mage_staff_LOD%d.glb" % lod), [staffs[lod]], False)
    for t in tracks:
        t.mute = True       # keep the clips in the .blend, but do not blend them in the viewport
    # presentation: staff in the right hand, LOD1/2 hidden from renders
    for lod in (1, 2):
        for o in lods[lod] + [staffs[lod]]:
            o.hide_render = True
            o.hide_set(True)
    attach_staff(staffs[0], arm)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "mage_female.blend"), compress=True)
    bpy.ops.file.make_paths_relative()
    bpy.ops.wm.save_mainfile(compress=True)
    print("SAVED", os.path.join(OUT, "mage_female.blend"))
