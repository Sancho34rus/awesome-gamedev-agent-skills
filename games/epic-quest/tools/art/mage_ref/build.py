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
    m.use_even_offset = True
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
    pb_ = posed_copy(body["P_Body"], "TMP_Body"); pa_ = posed_copy(body["P_Arms"], "TMP_Arms"); pf_ = posed_copy(body["Face"], "TMP_Face")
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
        length = 0.19 + 0.08 * back + 0.02 * front + 0.07 * side ** 2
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
    tree = bvh_of([body["P_Body"], body["P_Arms"], body["Face"]])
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
    head_tree = bvh_of([body["Face"], body["Hair_Long"]])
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
    tree = bvh_of([body["P_Body"], body["Face"]])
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


def _hair_sheet(name, cols, clump, tree, gap, thick):
    """cols: list of (start point, outward dir, length). Builds a draped hair
    curtain; every `clump` columns form one lock with a pointed tip and its own
    strip of the strand texture."""
    NV = 22
    paths = []
    for start, radial, length in cols:
        p = start; d = (Vector((0, 0, -1)) + radial * 0.2).normalized()
        step = length / (NV - 1)
        path = [p]
        for s in range(1, NV):
            q = p + d * step
            q, _ = push_out(tree, q, gap, 0.12)
            d = ((q - p).normalized() + Vector((0, 0, -0.4))).normalized()
            p = q; path.append(p)
        paths.append(path)
    n = len(paths)
    for _ in range(3):
        new = [list(pp) for pp in paths]
        for i in range(n):
            for s in range(1, NV):
                a = paths[max(0, i - 1)][s]; b = paths[min(n - 1, i + 1)][s]
                new[i][s] = (a + paths[i][s] * 2 + b) * 0.25
        paths = new
        for i in range(n):
            for s in range(1, NV):
                paths[i][s], _ = push_out(tree, paths[i][s], gap, 0.12)
    # lock shaping: ridges, converging pointed tips
    for i in range(n):
        k = i % clump
        lc = (k / (clump - 1)) - 0.5 if clump > 1 else 0.0
        ci0 = i - k; ci1 = min(n - 1, ci0 + clump - 1)
        for s in range(NV):
            sv = s / (NV - 1)
            radial = cols[i][1]
            ridge = 0.005 * (1 - (2 * lc) ** 2) * min(1.0, sv * 3)
            p = paths[i][s] + radial * ridge
            conv = smoothstep(0.55, 1.0, sv) * 0.55
            centre = (paths[ci0][s] + paths[ci1][s]) * 0.5
            paths[i][s] = p.lerp(centre + radial * ridge, conv)
    verts = []; faces = []; uvs = []
    for i in range(n):
        for s in range(NV):
            verts.append(paths[i][s])
    for i in range(n - 1):
        if (i + 1) % clump == 0:
            continue          # gap between locks: separate strips
        k = i % clump
        lock = i // clump
        u0 = 0.5 + 0.5 * (lock % 6) / 6.0
        for s in range(NV - 1):
            a = i * NV + s; b = (i + 1) * NV + s
            faces.append([a, a + 1, b + 1, b])
            f = lambda kk, ss: (u0 + (kk / (clump - 1)) * (0.5 / 6.0) * 0.95, 1.0 - ss / (NV - 1) * 0.98)
            uvs.append([f(k, s), f(k, s + 1), f(k + 1, s + 1), f(k + 1, s)])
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
    tree = bvh_of([body["Face"], body["P_Body"]] + extras)

    def shell_bottom(th, width=0.1):
        best = None
        for p in hp:
            a = math.atan2(p.y - 0.02, p.x)
            if abs((a - th + math.pi) % (2 * math.pi) - math.pi) < width and (best is None or p.z < best.z):
                best = p
        return best

    sheets = []
    # back curtain: 9 locks x 5 columns, two layers (the inner one shorter)
    for layer, (inset, gap, lscale, nlocks) in enumerate(((0.016, 0.02, 1.0, 9), (0.024, 0.011, 0.82, 7))):
        clump = 5
        cols = []
        ncol = nlocks * clump
        tip_len = [rnd.uniform(0.9, 1.08) for _ in range(nlocks)]
        for c in range(ncol):
            u = c / (ncol - 1)
            th = math.radians(14 + 152 * u)
            b = shell_bottom(th)
            radial = Vector((math.cos(th), math.sin(th), 0))
            start = b + Vector((0, 0, 0.065)) - radial * inset
            k = (c % clump) / (clump - 1)
            length = (0.34 + 0.18 * math.sin(th) ** 1.5) * lscale * tip_len[c // clump] * (1.0 - 0.1 * abs(k - 0.5) * 2)
            cols.append((start, radial, length))
        sheets.append(_hair_sheet("HairSheet_%d" % layer, cols, clump, tree, gap, 0.007))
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
MODULES = {
    "Head": ["Face", "Eyes", "Brow_0"],
    "Hair": ["Hair_Long", "Hair_Locks"],
    "Torso": ["P_Body"],
    "Arms": ["P_Arms"],
    "Legs": ["P_Legs"],
    "Boots": ["R_Feet"],
    "Robe": ["Robe_Skirt"],
    "Mantle": ["Mantle", "Collar"],
    "Belt": ["Belt", "Belt_Ornaments", "Belt_Pouches"],
    "Bracers": ["Bracers"],
    "Jewelry": ["Circlet", "Necklace"],
}
LOD_RATIO = {
    "Face": (0.7, 0.3), "Eyes": (0.5, 0.25), "Brow_0": (1.0, 1.0), "Hair_Long": (0.5, 0.2), "Hair_Locks": (0.45, 0.18),
    "P_Body": (0.6, 0.25), "P_Arms": (0.35, 0.12), "P_Legs": (0.5, 0.2), "R_Feet": (0.3, 0.08),
    "Robe_Skirt": (0.45, 0.15), "Mantle": (0.45, 0.15), "Collar": (0.6, 0.3), "Belt": (0.5, 0.25),
    "Belt_Ornaments": (0.5, 0.0), "Belt_Pouches": (0.5, 0.2), "Bracers": (0.5, 0.2), "Circlet": (0.5, 0.0), "Necklace": (0.5, 0.0),
}
MAT_OF = {"Head": "Head", "Hair": "Hair"}


def build_all():
    arm, body = load_base()
    skirt = make_skirt(arm, body)
    mantle, collar = make_mantle(arm, body)
    belt, rows = make_belt(arm, body, skirt)
    orn, pouches = make_belt_gear(arm, rows)
    bracers = make_bracers(arm, body)
    circ, neck = make_jewelry(arm, body)
    locks = make_long_hair(arm, body, [mantle, collar])
    remap_head_uvs(body)
    remap_outfit_uvs(body)
    staff = make_staff()
    load_actions(arm)
    for o in list(bpy.data.objects):
        if o.name.startswith(("WSRC_", "TMP_")):
            bpy.data.objects.remove(o, do_unlink=True)
    parts = {o.name: o for o in bpy.data.objects if o.type == "MESH" and o.name != "Staff"}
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
            im = im.resize((max(4, int(w * sc)), max(4, int(h * sc))), Image.LANCZOS)
        im.save(os.path.join(d, f), optimize=True)
    return d


def materials(suffix="", tex_dir=None, simple=False):
    mats = {}
    for key, prefix, em, es in (("Outfit", "T_Mage_Outfit", "T_Mage_Outfit_Emissive.png", 3.0),
                                ("Head", "T_Mage_Head", "T_Mage_Head_Emissive.png", 1.5),
                                ("Hair", "T_Mage_Hair", None, 1.0)):
        m = make_material("M_Mage_%s%s" % (key, suffix), prefix, em, es, tex_dir)
        if simple:   # LOD2: base colour + emission only
            nt = m.node_tree
            for n in list(nt.nodes):
                if n.type in ("NORMAL_MAP", "SEPARATE_COLOR", "GROUP") or (n.type == "TEX_IMAGE" and ("_Normal" in n.image.name or "_ORM" in n.image.name)):
                    nt.nodes.remove(n)
            b = nt.nodes["Principled BSDF"]
            b.inputs["Roughness"].default_value = 0.6 if key != "Hair" else 0.45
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
    m1 = materials("_LOD1", lod_textures(1024))
    m2 = materials("_LOD2", lod_textures(512), simple=True)
    cols = {k: collection("LOD%d" % k) for k in range(3)}
    # LOD0: modular, one mesh per equipment slot
    for mod, names in MODULES.items():
        objs = [copy_obj(parts[n], n + "_c0") for n in names]
        mat = m0[MAT_OF.get(mod, "Outfit")]
        for o in objs:
            assign(o, mat)
        ob = join(objs, "Mage_%s_LOD0" % mod) if len(objs) > 1 else objs[0]
        ob.name = ob.data.name = "Mage_%s_LOD0" % mod
        move_to(ob, cols[0]); out[0].append(ob)
    # LOD1 / LOD2: merged per material (3 meshes, 3 draw calls)
    for lod, mats in ((1, m1), (2, m2)):
        groups = {"Outfit": [], "Head": [], "Hair": []}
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
              export_animations=anims, export_image_format="JPEG", export_materials="EXPORT",
              export_extras=False, export_tangents=True)
    if "export_image_quality" in props:
        kw["export_image_quality"] = 92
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
    gltf_export(os.path.join(gx, "mage_female.glb"), [arm] + lods[0] + lods[1] + lods[2], True)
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
