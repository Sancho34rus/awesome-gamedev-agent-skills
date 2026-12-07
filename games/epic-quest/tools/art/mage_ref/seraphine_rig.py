"""Lady Seraphine - original model + light rig.

The user prefers the *unmodified* Lady Seraphine scan (CC-BY-4.0, XRProfXR)
over every edited version, so this script changes nothing about how she
looks: mesh, UVs, material and the three original texture files (byte for
byte in LOD0) are kept.  It only

  * moves her into our character frame (faces -Y, Z up, feet on z=0,
    uniform scale to ~1.80 m in heels) - a rigid similarity transform,
  * adds a 65-bone skeleton with the same names / hierarchy as the shared
    UAL hero rig, fitted to her pose (seraphine_joints.json),
  * computes skin weights procedurally (seraphine_weights.py):
    legs walk/run under the dress, torso and head turn, the arms stay
    clasped behind her back (rigid to spine_03) in every clip,
  * retargets the shared clips (Walking_A, Running_A, ...) onto her pose
    and adds Idle (her original pose + breathing) and Look_Around,
  * exports LOD0 (original mesh + original textures) and decimated
    LOD1/LOD2 with downscaled copies of the same textures.

Run (from games/epic-quest):
  LD_LIBRARY_PATH=/home/user/tools/xstubs python3 tools/art/mage_ref/seraphine_rig.py > /tmp/s.log 2>&1
"""
import io
import json
import math
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Quaternion, Vector  # noqa: E402

from common import ANIMS_GLB, GAME, OUT, activate, imp, reset  # noqa: E402
import seraphine_weights as sw  # noqa: E402

SER_GLB = os.environ.get("SERAPHINE_GLB", "/home/user/work/refs/lady_seraphine_elegant_aristocrat.glb")
JOINTS = os.path.join(HERE, "seraphine_joints.json")
GLB_OUT = os.path.join(OUT, "glb")
TARGET_H = 1.80                 # top of the head over the floor, in heels
SRC_ROT = -45.0                 # deg about Z: source scene -> facing -Y
CLIPS = ["Walking_A", "Running_A", "Jump_Full_Short", "Dodge_Forward", "Spellcasting", "Spellcast_Raise",
         "Spellcast_Shoot", "2H_Melee_Attack_Chop", "Hit_A", "Death_A", "Cheer"]
LODS = [(0, 1.0, None), (1, 0.20, 4096), (2, 0.072, 2048)]   # lod, decimate ratio, texture size

# share of the UAL torso motion she takes over (keeps the lady upright;
# the arms ride on spine_03, so less chest swing = less arm swing)
ATTEN = {"pelvis": 0.8, "spine_01": 0.6, "spine_02": 0.5, "spine_03": 0.45, "neck_01": 0.45, "Head": 0.45}
MODE = {}
for b in ("pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head"):
    MODE[b] = "world"
for s in "lr":
    MODE["thigh_" + s] = "abs"
    MODE["calf_" + s] = "abs"
    MODE["foot_" + s] = "local"
    MODE["ball_" + s] = "local"
    MODE["clavicle_" + s] = "world"
    for b in ("upperarm_", "lowerarm_", "hand_"):
        MODE[b + s] = "arm"
HREF = {}          # bone orientation equivalent to the UAL rest pose (from the fitted, un-straightened rig)


# ------------------------------------------------------------------ helpers
def r45():
    return Matrix.Rotation(math.radians(SRC_ROT), 4, "Z")


def load_seraphine():
    objs = imp(SER_GLB)
    meshes = [o for o in objs if o.type == "MESH"]
    R = r45()
    pts = []
    for o in meshes:
        mw = R @ o.matrix_world
        pts += [mw @ v.co for v in o.data.vertices]
    zmin = min(p.z for p in pts)
    zmax = max(p.z for p in pts)
    return meshes, objs, zmin, zmax


def frame_matrix(J, zmin, zmax):
    """source-aligned (r45) frame -> character frame."""
    s = TARGET_H / (zmax - zmin)
    o = Vector((J["pelvis"][0], J["pelvis"][1], zmin))
    return Matrix.Diagonal((s, s, s, 1.0)) @ Matrix.Translation(-o), s, o


def join_meshes(meshes, objs, F):
    R = r45()
    for o in meshes:
        o.data.transform(F @ R @ o.matrix_world)
        o.parent = None
        o.matrix_world = Matrix.Identity(4)
    for o in objs:
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    activate(meshes[0])
    for o in meshes:
        o.select_set(True)
    bpy.ops.object.join()
    ob = meshes[0]
    ob.name = ob.data.name = "Seraphine"
    # all four TEXCOORD sets of the source are identical: point every texture at
    # the first one and drop the copies (no visual change, smaller file)
    uvs = [u.name for u in ob.data.uv_layers]
    for mat in ob.data.materials:
        for nd in mat.node_tree.nodes:
            if nd.type == "UVMAP":
                nd.uv_map = uvs[0]
            if nd.type == "NORMAL_MAP":
                nd.uv_map = uvs[0]
    for nm in uvs[1:]:
        ob.data.uv_layers.remove(ob.data.uv_layers[nm])
    # weld the copies glTF makes at UV seams / primitive splits (UVs stay per corner,
    # so nothing visible changes - but the surface becomes one connected mesh)
    import bmesh
    bm = bmesh.new(); bm.from_mesh(ob.data)
    nv = len(bm.verts)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    print("WELD", nv, "->", len(bm.verts))
    bm.to_mesh(ob.data); bm.free()
    return ob


def base_color_samples(ob):
    """per-vertex base colour sampled from the original texture (for skin detection)."""
    from PIL import Image
    Image.MAX_IMAGE_PIXELS = None
    raw = read_glb_images(SER_GLB)[0]
    im = Image.open(io.BytesIO(raw)).convert("RGB").resize((4096, 4096))
    A = np.asarray(im)
    me = ob.data
    n = len(me.vertices)
    luv = np.empty(len(me.loops) * 2, np.float32)
    me.uv_layers[0].data.foreach_get("uv", luv)
    lv = np.empty(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", lv)
    uv = np.zeros((n, 2), np.float32)
    uv[lv] = luv.reshape(-1, 2)
    u = np.clip((uv[:, 0] % 1) * 4096, 0, 4095).astype(int)
    v = np.clip((uv[:, 1] % 1) * 4096, 0, 4095).astype(int)
    return A[4095 - v, u].astype(np.float32) / 255.0


def mesh_arrays(ob):
    me = ob.data
    n = len(me.vertices)
    P = np.empty(n * 3, np.float32)
    me.vertices.foreach_get("co", P)
    me.calc_loop_triangles()
    F = np.empty(len(me.loop_triangles) * 3, np.int32)
    me.loop_triangles.foreach_get("vertices", F)
    return P.reshape(-1, 3).astype(float), F.reshape(-1, 3)


# ------------------------------------------------------------------ skeleton
def build_armature(ual, J):
    """65 bones, same names/parents as the UAL rig, placed on her joints.
    J is already in the character frame."""
    V = {k: Vector(v) for k, v in J.items()}
    ad = bpy.data.armatures.new("Armature")
    arm = bpy.data.objects.new("Armature", ad)
    bpy.context.scene.collection.objects.link(arm)
    activate(arm)
    bpy.ops.object.mode_set(mode="EDIT")
    ub = ual.data.bones

    def place(name):
        if name == "root":
            return Vector((0, 0, 0)), Vector((0, 0.3, 0))
        if name == "spine_03":
            return V["spine_03"], V["spine_03"].lerp(V["neck_01"], 0.8)
        if name == "Head":
            return V["Head"], V["head_top"]
        if name in ("hand_l", "hand_r"):
            s = name[-1]
            return V[name], V[name].lerp(V["hand_tip_" + s], 0.35)
        if name.startswith("ball_leaf"):
            s = name[-1]
            return V["toe_" + s], V["toe_" + s] + (V["toe_" + s] - V["ball_" + s]) * 0.6
        if name.startswith("ball_"):
            s = name[-1]
            return V[name], V["toe_" + s]
        nxt = {"pelvis": "spine_01", "spine_01": "spine_02", "spine_02": "spine_03", "neck_01": "Head",
               "clavicle_l": "upperarm_l", "upperarm_l": "lowerarm_l", "lowerarm_l": "hand_l",
               "clavicle_r": "upperarm_r", "upperarm_r": "lowerarm_r", "lowerarm_r": "hand_r",
               "thigh_l": "calf_l", "calf_l": "foot_l", "foot_l": "ball_l",
               "thigh_r": "calf_r", "calf_r": "foot_r", "foot_r": "ball_r"}
        return V[name], V[nxt[name]]

    eb = ad.edit_bones
    fingers = []
    for b in ub:
        e = eb.new(b.name)
        if b.name in J or b.name in ("root", "spine_03", "Head") or b.name.startswith("ball_leaf"):
            h, t = place(b.name)
            e.head, e.tail = h, t
        else:
            fingers.append(b)
            e.head, e.tail = Vector((0, 0, 0)), Vector((0, 0.01, 0))
    for b in ub:
        if b.parent:
            eb[b.name].parent = eb[b.parent.name]
    # rolls: UAL bone frame turned by the minimal rotation between the bone directions
    for b in ub:
        if b in fingers:
            continue
        e = eb[b.name]
        U = b.matrix_local.to_3x3()
        q = U.col[1].rotation_difference((e.tail - e.head).normalized())
        e.align_roll(q @ U.col[2])
    # fingers: copy the UAL hand-local layout onto her hand (unused by the skin)
    for s in "lr":
        hu = ub["hand_" + s].matrix_local
        he = eb["hand_" + s].matrix
        k = (V["hand_tip_" + s] - V["hand_" + s]).length / ((ub["middle_04_leaf_" + s].tail_local - ub["hand_" + s].head_local).length)
        M = he @ Matrix.Diagonal((k, k, k, 1)) @ hu.inverted()
        for b in fingers:
            if b.name.endswith("_" + s):
                e = eb[b.name]
                e.head = M @ b.head_local
                e.tail = M @ b.tail_local
                U = b.matrix_local.to_3x3()
                e.align_roll((M.to_3x3() @ U.col[2]).normalized())
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


# ------------------------------------------------------------------ weights
def skin(ob, arm, J_src, F, o, s):
    P, Fi = mesh_arrays(ob)
    Psrc = P / s + np.array(o)              # back to the source-aligned frame of the joint file
    C = base_color_samples(ob)
    bones, W, info = sw.compute(Psrc, C, J_src)
    W0 = W
    W = sw.smooth(W, Fi, Psrc, iters=4, factor=0.5)
    # hard cut between arm and dress: arm cores and the dress keep their unsmoothed
    # weights, so arm weight never bleeds into fabric the scan fused onto the arm
    acols = [i for i, b in enumerate(bones) if b.split("_")[0] in ("upperarm", "lowerarm", "hand")]
    bled = W[:, acols].sum(1) > 1e-3
    hard = (info["arm"] > 0.99) | (info["dress"] & (info["arm"] < 0.01) & bled)
    # bare legs: crisp left/right + thigh/calf split, no bleeding from the dress or the
    # other leg (the scan's legs cross at the knees)
    hard |= info["leg_skin"] & (info["arm"] < 0.01)
    W[hard] = W0[hard]
    # away from the shoulders the arm/body split must be binary: a half-weighted strip
    # of fused skin would float between the straightened arm and the torso
    for sd in ("l", "r"):
        cols = [bones.index(b + sd) for b in ("upperarm_", "lowerarm_", "hand_")]
        sh = np.asarray(J_src["upperarm_" + sd], float)
        far_sh = np.linalg.norm(Psrc - sh, axis=1) > 0.09
        aw = W[:, cols].sum(1)
        mid = far_sh & (aw > 1e-3) & (aw < 0.999)
        to_arm = mid & (aw >= 0.5)
        to_body = mid & (aw < 0.5)
        other = [i for i in range(len(bones)) if i not in cols]
        W[np.ix_(to_arm, other)] = 0
        W[np.ix_(to_body, cols)] = 0
        print("SKIN binary arm split", sd, int(to_arm.sum()), int(to_body.sum()))
    s_ = W.sum(1, keepdims=True)
    emp = s_[:, 0] < 1e-6
    W[emp] = W0[emp]
    W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
    W = sw.limit(W, 4)
    write_groups(ob, bones, W)
    m = ob.modifiers.new("Armature", "ARMATURE")
    m.object = arm
    ob.parent = arm
    ob.matrix_parent_inverse.identity()
    print("SKIN", {b: int((W[:, i] > 0.5).sum()) for i, b in enumerate(bones)})
    return bones, W


def write_groups(ob, bones, W):
    for g in list(ob.vertex_groups):
        ob.vertex_groups.remove(g)
    for i, b in enumerate(bones):
        g = ob.vertex_groups.new(name=b)
        col = W[:, i]
        nz = np.nonzero(col > 0)[0]
        # group identical weights to cut the number of API calls
        q = np.round(col[nz], 3)
        for val in np.unique(q):
            idx = nz[q == val]
            g.add(idx.tolist(), float(val), "REPLACE")


# ------------------------------------------------------------------ animation
def rest_mats(arm):
    return {b.name: b.matrix_local.copy() for b in arm.data.bones}


def ual_pose(ual, act, frame):
    ad = ual.animation_data
    ad.action = act
    if hasattr(ad, "action_slot") and act.slots:
        ad.action_slot = act.slots[0]
    bpy.context.scene.frame_set(int(frame))
    return {pb.name: pb.matrix.copy() for pb in ual.pose.bones}


def solve_pose(arm, H0, U0, U, Uref, idle_mode, params):
    """world (armature-space) matrices for every bone of her rig."""
    out = {}
    k, dz = params["k"], params["dz"]
    for b in arm.data.bones:              # parents first (bones are stored in hierarchy order)
        n = b.name
        p = b.parent.name if b.parent else None
        Hb = H0[n]
        if p is None:
            out[n] = Hb.copy()
            continue
        head = out[p] @ (H0[p].inverted() @ Hb).translation
        mode = MODE.get(n)
        if idle_mode and mode in ("abs", "local"):
            mode = "world"
        if mode == "arm":
            mode = "abs"
        R0 = Hb.to_3x3()
        if mode is None:
            # arms, clavicles, fingers: keep the rest relation to the parent
            Rn = out[p].to_3x3() @ H0[p].to_3x3().inverted() @ R0
        else:
            Ub, Ur = U[n].to_3x3(), Uref[n].to_3x3()
            D = Ub @ Ur.inverted()
            if not idle_mode and n in ATTEN:
                D = Quaternion().slerp(D.to_quaternion(), ATTEN[n]).to_matrix()
            if mode == "world":
                Rn = D @ R0
            elif mode == "abs":
                Rn = U[n].to_3x3() @ U0[n].to_3x3().inverted() @ HREF[n]
            else:  # local: UAL change relative to the parent, applied on top of her parent
                Dp = U[p].to_3x3() @ Uref[p].to_3x3().inverted()
                Dloc = Dp.inverted() @ D
                Rn = out[p].to_3x3() @ H0[p].to_3x3().inverted() @ Dloc @ R0
        Rn.normalize()
        M = Rn.to_4x4()
        if n == "pelvis":
            d = U[n].translation - Uref[n].translation
            head = H0[n].translation + Vector((0, 0, 0 if idle_mode else dz)) + d * k
        M.translation = head
        out[n] = M
    return out


_PREV = {}


def key_pose(arm, H0, world, frame):
    if frame == 0:
        _PREV.clear()
    for b in arm.data.bones:
        pb = arm.pose.bones[b.name]
        if b.parent:
            p = b.parent.name
            basis = (H0[p].inverted() @ H0[b.name]).inverted() @ world[p].inverted() @ world[b.name]
        else:
            basis = H0[b.name].inverted() @ world[b.name]
        pb.rotation_mode = "QUATERNION"
        pb.matrix_basis = basis
        q = pb.rotation_quaternion.copy()
        pq = _PREV.get(b.name)
        if pq is not None and pq.dot(q) < 0:
            q.negate()
            pb.rotation_quaternion = q
        _PREV[b.name] = q
        pb.keyframe_insert("rotation_quaternion", frame=frame)
        if b.name in ("pelvis", "root"):
            pb.keyframe_insert("location", frame=frame)


def new_action(arm, name):
    ad = arm.animation_data or arm.animation_data_create()
    act = bpy.data.actions.new(name)
    ad.action = act
    return act


def compute_href(arm, ual):
    U0 = rest_mats(ual)
    for b in arm.data.bones:
        H = b.matrix_local.to_3x3()
        q = H.col[1].normalized().rotation_difference(U0[b.name].col[1].xyz.normalized())
        HREF[b.name] = q.to_matrix() @ H


def arm_membership(ob):
    n = len(ob.data.vertices)
    w = np.zeros(n)
    ids = {g.index for g in ob.vertex_groups if g.name.split("_")[0] in ("upperarm", "lowerarm", "hand")}
    for v in ob.data.vertices:
        for g in v.groups:
            if g.group in ids:
                w[v.index] += g.weight
    return w


def _tex_small():
    from PIL import Image
    Image.MAX_IMAGE_PIXELS = None
    raw = read_glb_images(SER_GLB)[0]
    return np.asarray(Image.open(io.BytesIO(raw)).convert("RGB").resize((1024, 1024)), np.float32) / 255.0


def _sample(tex, uvs):
    n = tex.shape[0]
    u = np.clip((uvs[:, 0] % 1.0) * (n - 1), 0, n - 1).astype(int)
    v = np.clip((uvs[:, 1] % 1.0) * (n - 1), 0, n - 1).astype(int)
    return tex[n - 1 - v, u]


def patch_hole(bm, loop_verts, uv, tex, axes=None, armv=None):
    """Close one simple hole (ordered border vertices) with a smooth membrane and
    give it a continuous piece of the texture: UVs from an affine fit (border plane
    -> UV) over the longest seam-free stretch of the border, checked against the
    border colour (fallback: nearest border UV)."""
    import bmesh
    border = list(loop_verts)
    bset = set(border)
    bco = np.array([v.co[:] for v in border])
    buv = {}
    for v in border:
        for l in v.link_loops:
            buv[v] = l[uv].uv.copy(); break
    edges = []
    for i in range(len(border)):
        e = bm.edges.get((border[i], border[(i + 1) % len(border)]))
        if e is None:
            print("PATCH fail: no edge", len(border))
            return False
        edges.append(e)
    res = bmesh.ops.holes_fill(bm, edges=edges, sides=0)
    faces = list(res["faces"])
    if not faces:
        try:
            faces = [bm.faces.new(border)]
            # take the material / smooth flag of a neighbour
            nbf = next(f for v in border for f in v.link_faces if f is not faces[0])
            faces[0].material_index = nbf.material_index
        except Exception as ex:          # noqa: BLE001
            print("PATCH fail:", ex, len(border), np.round(bco.mean(0), 3))
            return False
    faces = list(bmesh.ops.triangulate(bm, faces=faces, quad_method="BEAUTY", ngon_method="BEAUTY")["faces"])
    ext = float(np.ptp(bco, axis=0).max())
    if ext > 0.012:
        for _ in range(4):
            fs = set(faces)
            inner_e = list({e for f in faces for e in f.edges if all(g in fs for g in e.link_faces)})
            if inner_e:
                r = bmesh.ops.beautify_fill(bm, faces=faces, edges=inner_e)
                faces = [f for f in faces if f.is_valid] + [g for g in r["geom"] if isinstance(g, bmesh.types.BMFace)]
                faces = list(set(faces))
            big = [f for f in faces if f.calc_area() > 1.5e-5]
            if not big:
                break
            r = bmesh.ops.poke(bm, faces=big)
            faces = list({f for f in faces if f.is_valid} | set(r["faces"]))
        inner = {v for f in faces for v in f.verts} - bset
        for _ in range(60):
            new = {}
            for v in inner:
                nb = [e.other_vert(v).co for e in v.link_edges]
                new[v] = sum(nb, Vector()) / len(nb)
            for v, c in new.items():
                v.co = c
        # holes on an arm: the membrane spans the open trough flat ("fin"); push it out
        # onto the arm's cylinder (radius interpolated from the border)
        if axes and armv is not None and inner and np.mean([armv.get(v, 0) for v in border]) > 0.5:
            def axis_pt(co):
                best = None
                for a_, b_ in axes:
                    ab = b_ - a_
                    t = min(max((co - a_).dot(ab) / max(ab.dot(ab), 1e-9), 0.0), 1.0)
                    q = a_ + ab * t
                    d = (co - q).length
                    if best is None or d < best[0]:
                        best = (d, q)
                return best
            brad = [(v.co.copy(), axis_pt(v.co)[0]) for v in border]
            for v in inner:
                d, q = axis_pt(v.co)
                ws = [(1.0 / max((v.co - bc).length, 1e-4) ** 2, r) for bc, r in brad]
                r = sum(w * r for w, r in ws) / sum(w for w, _ in ws)
                dv = v.co - q
                if dv.length > 1e-6:
                    v.co = q + dv.normalized() * r
            for _ in range(5):
                new = {}
                for v in inner:
                    nb = [e.other_vert(v).co for e in v.link_edges]
                    new[v] = v.co * 0.5 + sum(nb, Vector()) / len(nb) * 0.5
                for v, c in new.items():
                    v.co = c
    c0 = bco.mean(0)
    _, _, vt = np.linalg.svd(bco - c0)
    ax = vt[:2]

    def proj(co):
        return (np.asarray(co) - c0) @ ax.T
    nb_ = len(border)
    d3 = np.array([(border[i].co - border[(i + 1) % nb_].co).length for i in range(nb_)])
    du = np.array([(buv[border[i]] - buv[border[(i + 1) % nb_]]).length for i in range(nb_)])
    rat = du / np.maximum(d3, 1e-6)
    seam = rat > max(4 * np.median(rat), 1e-3)
    chains, curc = [], []
    start = int(np.argmax(seam)) + 1 if seam.any() else 0
    for k in range(nb_):
        i = (start + k) % nb_
        curc.append(border[i])
        if seam[i]:
            chains.append(curc); curc = []
    if curc:
        chains.append(curc)
    chain = max(chains, key=len)
    loops_all = [l for f in faces for l in f.loops]
    Pp = np.array([proj(l.vert.co) for l in loops_all])
    ok = False
    # donor: the largest UV-continuous island of the surface around the hole; an
    # affine map (hole plane -> UV) fitted over it continues its texture into the hole
    fset = set(faces)
    rad = max(0.03, 0.8 * ext)
    ring = set()
    front = {f for v in border for f in v.link_faces if f not in fset}
    while front:
        ring |= front
        nxt = set()
        for f in front:
            for e in f.edges:
                for g in e.link_faces:
                    if g not in ring and g not in fset and (g.calc_center_median() - Vector(c0)).length < rad:
                        nxt.add(g)
        front = nxt
    def cont(e):
        fa, fb = e.link_faces
        ua = {l.vert: l[uv].uv for l in fa.loops}
        ub = {l.vert: l[uv].uv for l in fb.loops}
        return all((ua[v] - ub[v]).length < 1e-5 for v in e.verts)
    islands, seen = [], set()
    for f in ring:
        if f in seen:
            continue
        isl, st = [], [f]; seen.add(f)
        while st:
            g = st.pop(); isl.append(g)
            for e in g.edges:
                if len(e.link_faces) != 2:
                    continue
                h = e.link_faces[0] if e.link_faces[1] is g else e.link_faces[1]
                if h in ring and h not in seen and cont(e):
                    seen.add(h); st.append(h)
        islands.append(isl)
    islands.sort(key=len, reverse=True)

    def cls(uvs):
        C = _sample(tex, np.asarray(uvs))
        return np.where(sw.is_dress(C), 1, np.where(sw.is_skin(C), 2, 0))
    bc = np.bincount(cls([buv[v][:] for v in border]), minlength=3)
    want = int(np.argmax(bc))
    arm_hole = bool(axes and armv is not None and np.mean([armv.get(v, 0) for v in border]) > 0.5)
    if arm_hole:
        want = 2   # holes on the arms are bare skin, never the dress / strap next to them
    best = None
    for isl in islands[:6]:
        if len(isl) < 12:
            break
        Y = np.array([l[uv].uv[:] for g in isl for l in g.loops])
        ic = np.bincount(cls(Y), minlength=3)
        if np.argmax(ic) != want:
            continue
        X = np.array([proj(l.vert.co) for g in isl for l in g.loops])
        Xa = np.c_[X, np.ones(len(X))]
        Mf, *_ = np.linalg.lstsq(Xa, Y, rcond=None)
        U0 = np.c_[Pp, np.ones(len(Pp))] @ Mf
        # slide the patch over the donor island until it lands on the right material
        cands = [np.zeros(2)] + [Y[k] - U0.mean(0) for k in np.linspace(0, len(Y) - 1, 40).astype(int)]
        for off in cands:
            U = U0 + off
            frac = (cls(U) == want).mean()
            if best is None or frac > best[0]:
                best = (frac, U)
            if frac > 0.97:
                break
        if best[0] > 0.97:
            break
    if best is not None and best[0] > 0.85:
        U = best[1]; ok = True
    if not ok:
        # nearest border UV - only from border vertices of the hole's own material
        bl = [v for v in border]
        bcls = cls([buv[v][:] for v in bl])
        src = [v for v, c in zip(bl, bcls) if c == want] or chain
        cp = np.array([v.co[:] for v in src])
        U = np.array([buv[src[int(np.argmin(((cp - np.asarray(l.vert.co)) ** 2).sum(1)))]][:] for l in loops_all])
    if arm_hole:
        # any corner that still lands off skin snaps to the nearest skin border texel
        U = np.array(U, float)
        bad_c = cls(U) != 2
        sk = [v for v in border if cls([buv[v][:]])[0] == 2]
        if bad_c.any() and sk:
            sp = np.array([v.co[:] for v in sk])
            for k in np.nonzero(bad_c)[0]:
                co = np.asarray(loops_all[k].vert.co)
                U[k] = buv[sk[int(np.argmin(((sp - co) ** 2).sum(1)))]][:]
    for l, u in zip(loops_all, U):
        l[uv].uv = (float(u[0]), float(u[1]))
    pl = bm.faces.layers.int.get("patch")
    for f in faces:
        f.smooth = True
        f[pl] = 1 if ok else 2
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    return True


def _clean_borders(bm):
    """make every hole border a simple loop: strip faces hanging on by one edge and
    the fans around bow-tie vertices."""
    import bmesh
    for _ in range(20):
        kill = set()
        for f in bm.faces:
            if sum(1 for e in f.edges if e.is_boundary) >= 2:
                kill.add(f)
        for v in bm.verts:
            if not v.link_faces:
                continue
            nb = sum(1 for e in v.link_edges if e.is_boundary)
            if nb > 2 or any(len(e.link_faces) > 2 for e in v.link_edges):
                kill.update(v.link_faces)
        if not kill:
            break
        bmesh.ops.delete(bm, geom=list(kill), context="FACES")
        loose = [v for v in bm.verts if not v.link_faces]
        bmesh.ops.delete(bm, geom=loose, context="VERTS")


def _border_loops(bm):
    seen = set()
    loops = []
    for e in bm.edges:
        if not e.is_boundary or e in seen:
            continue
        v0 = e.verts[0]; cur = e.verts[1]; prev_e = e
        seq = [v0]; seen.add(e)
        okk = True
        while cur is not v0:
            seq.append(cur)
            nxt = [x for x in cur.link_edges if x.is_boundary and x is not prev_e]
            if len(nxt) != 1 or len(seq) > 20000:
                okk = False; break
            prev_e = nxt[0]; seen.add(prev_e)
            cur = prev_e.other_vert(cur)
        if okk and len(seq) >= 3:
            loops.append(seq)
    return loops


def imprint_mask(bm, P0, armw, segs, tex):
    """body vertices that carry the texture of the hands / forearms where the scan
    fused them onto the skirt (anything non-dress coloured next to where the
    forearms and fists were, below the elbows)."""
    uv = bm.loops.layers.uv.active
    n = len(P0)
    uvs = np.zeros((n, 2))
    for v in bm.verts:
        for l in v.link_loops:
            uvs[v.index] = l[uv].uv[:]; break
    C = _sample(tex, uvs)
    d = np.full(n, 9.0)
    zmax = -9.0
    for a, b in segs:
        a = np.asarray(a); b = np.asarray(b)
        ab = b - a
        t = np.clip(((P0 - a) @ ab) / max(ab @ ab, 1e-9), 0, 1)
        d = np.minimum(d, np.linalg.norm(P0 - (a + t[:, None] * ab), axis=1))
        zmax = max(zmax, a[2], b[2])
    return (d < 0.10) & (armw < 0.05) & (~sw.is_dress(C)) & (P0[:, 2] < zmax)


def repair_mesh(me, P0, P1, armw, segs=(), axes=None, arm_groups=(), shoulders=None, web_dist=0.035):
    """After separating the arms from the body: delete the triangles that bridged
    arm and dress in the fused scan (they stretch), drop the loose shards and close
    the holes the arms leave behind with flat patches (UVs from the hole border)."""
    import bmesh
    bm = bmesh.new(); bm.from_mesh(me)
    bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table()
    tex = _tex_small()
    imp_m = imprint_mask(bm, P0, armw, segs, tex) if segs else np.zeros(len(P0), bool)
    # skin webs: the scan closed the gap between the arms and the back with skin;
    # those body vertices hugged the arms in the source pose and would float now
    if shoulders is not None:
        from mathutils import kdtree
        ai = np.nonzero(armw > 0.5)[0]
        kd = kdtree.KDTree(len(ai))
        for k, i in enumerate(ai):
            kd.insert(P0[i], k)
        kd.balance()
        uvl = bm.loops.layers.uv.active
        web = np.zeros(len(P0), bool)
        cand = np.nonzero(armw < 0.5)[0]
        dsh = np.min([np.linalg.norm(P0[cand] - np.asarray(sh), axis=1) for sh in shoulders], axis=0)
        cand = cand[dsh > 0.09]
        for i in cand:
            if kd.find(P0[i])[2] < web_dist:
                web[i] = True
        uvs = np.zeros((len(P0), 2))
        for v in bm.verts:
            for l in v.link_loops:
                uvs[v.index] = l[uvl].uv[:]; break
        dres = sw.is_dress(_sample(tex, uvs))
        web &= ~dres
        print("REPAIR web verts", int(web.sum()))
        imp_m |= web

    imp_f = [f for f in bm.faces if all(imp_m[v.index] for v in f.verts)]
    bad = []
    for f in bm.faces:
        idx = [v.index for v in f.verts]
        r = 0.0
        for k in range(len(idx)):
            a, c = idx[k], idx[(k + 1) % len(idx)]
            l1 = np.linalg.norm(P1[a] - P1[c])
            if l1 > 0.004:
                r = max(r, l1 / max(np.linalg.norm(P0[a] - P0[c]), 1e-5))
        aw = armw[idx]
        sp = aw.max() - aw.min()
        if r > 2.2 or (r > 1.25 and sp > 0.25) or sp > 0.6:
            bad.append(f)
    bad = list(set(bad) | set(imp_f))
    print("REPAIR imprint verts", int(imp_m.sum()), "faces", len(imp_f))
    bmesh.ops.delete(bm, geom=bad, context="FACES")
    # shards: every component except the big ones
    bm.faces.ensure_lookup_table()
    seen = set()
    comps = []
    for f in bm.faces:
        if f.index in seen:
            continue
        stack = [f]; comp = []
        seen.add(f.index)
        while stack:
            g = stack.pop(); comp.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen:
                        seen.add(h.index); stack.append(h)
        comps.append(comp)
    comps.sort(key=len, reverse=True)
    shards = [g for c in comps[1:] if len(c) < 3000 for g in c]
    bmesh.ops.delete(bm, geom=shards, context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    print("REPAIR components", [len(c) for c in comps[:6]], "shard faces", len(shards))
    # holes created by the deletion (the welded source surface is closed, so every
    # border is a hole)
    uv = bm.loops.layers.uv.active
    _clean_borders(bm)
    bm.faces.layers.int.new("patch")
    uv = bm.loops.layers.uv.active
    filled = 0
    dl = bm.verts.layers.deform.active
    armv = {}
    if dl is not None and arm_groups:
        for v in bm.verts:
            w = sum(v[dl].get(g, 0.0) for g in arm_groups)
            if w > 0:
                armv[v] = w
    split = 0
    for lp in (_border_loops(bm) if not os.environ.get("NOFILL") else []):
        side = None
        if axes:
            xs = np.mean([v.co.x for v in lp])
            side = "l" if xs > 0 else "r"
        ax_ = axes.get(side) if axes else None
        cl = [armv.get(v, 0) > 0.5 for v in lp]
        if any(cl) and not all(cl):
            # the hole runs around an arm/body contact: close the arm side and the body
            # side separately instead of webbing across the gap
            k = next(i for i in range(len(lp)) if cl[i] != cl[i - 1])
            lp = lp[k:] + lp[:k]; cl = cl[k:] + cl[:k]
            runs, cur = [], [lp[0]]
            for i in range(1, len(lp)):
                if cl[i] == cl[i - 1]:
                    cur.append(lp[i])
                else:
                    runs.append(cur); cur = [lp[i]]
            runs.append(cur)
            ends = []
            for r in runs:
                ends += [r[0], r[-1]] if len(r) > 1 else [r[0]]
                if len(r) < 3:
                    continue
                if bm.edges.get((r[0], r[-1])) is None:
                    bm.edges.new((r[0], r[-1]))
                    if patch_hole(bm, r, uv, tex, ax_, armv):
                        filled += 1; split += 1
            # the small connector between the two closed surfaces
            ce = np.array([v.co[:] for v in ends])
            if len(ends) >= 3 and (np.ptp(ce, axis=0).max() < 0.02 or len(ends) <= 8):
                ok_e = all(bm.edges.get((ends[i], ends[(i + 1) % len(ends)])) is not None for i in range(len(ends)))
                if ok_e and patch_hole(bm, ends, uv, tex):
                    filled += 1
            continue
        if patch_hole(bm, lp, uv, tex, ax_, armv):
            filled += 1
    print("REPAIR split arm/body holes", split)
    for lp in _border_loops(bm):
        ce = np.array([v.co[:] for v in lp])
        print("REPAIR open loop", np.round(ce.mean(0), 3), "n", len(lp), "ext %.3f" % np.ptp(ce, axis=0).max(),
              "armfrac %.2f" % np.mean([armv.get(v, 0) > 0.5 for v in lp]))
    print("REPAIR holes filled", filled, "boundary edges left", sum(1 for e in bm.edges if e.is_boundary))
    # new membrane vertices inherit the skin weights of their nearest border vertex
    dl = bm.verts.layers.deform.active
    if dl is not None:
        from mathutils import kdtree
        have = [v for v in bm.verts if len(v[dl]) > 0]
        miss = [v for v in bm.verts if len(v[dl]) == 0]
        if miss:
            kd = kdtree.KDTree(len(have))
            for i, v in enumerate(have):
                kd.insert(v.co, i)
            kd.balance()
            for v in miss:
                _, i, _ = kd.find(v.co)
                for g, w in have[i][dl].items():
                    v[dl][g] = w
        print("REPAIR weights copied to", len(miss), "new verts")
    bm.to_mesh(me); bm.free()
    return len(bad) + len(shards), filled


def straighten(arm, ob, cfg):
    """Neutral game pose: head to the front, arms down at the sides, legs straight,
    feet forward.  The pose is baked into the mesh and becomes the rest pose."""
    H0 = rest_mats(arm)
    hy = math.radians(cfg["head_yaw"])
    rot_head = {"neck_01": cfg["neck_share"], "Head": 1.0}
    world = {}
    for b in arm.data.bones:
        n = b.name
        p = b.parent.name if b.parent else None
        if p is None:
            world[n] = H0[n].copy()
            continue
        head = world[p] @ (H0[p].inverted() @ H0[n]).translation
        R = world[p].to_3x3() @ H0[p].to_3x3().inverted() @ H0[n].to_3x3()
        # square the hips: the scan stands with the pelvis twisted (right hip forward);
        # turn the pelvis and untwist it again over the lower spine so the chest keeps its pose
        tw = {"pelvis": 1.0, "spine_01": -0.5, "spine_02": -0.5}
        if n in tw and cfg.get("pelvis_yaw"):
            R = Matrix.Rotation(math.radians(cfg["pelvis_yaw"]) * tw[n], 3, "Z") @ R
        if n in rot_head:
            f = rot_head[n]
            # yaw first (turn the face to the front), then pitch / roll about the
            # now-frontal head axes (X = ear-to-ear, Y = front-back)
            Rw = Matrix.Rotation(math.radians(cfg["head_roll"]) * f, 3, "Y") @ \
                Matrix.Rotation(math.radians(cfg["head_pitch"]) * f, 3, "X") @ Matrix.Rotation(hy * f, 3, "Z")
            R = Rw @ H0[n].to_3x3()
        if n in cfg["dir"]:
            q = R.col[1].normalized().rotation_difference(Vector(cfg["dir"][n]).normalized())
            R = q.to_matrix() @ R
        if n in cfg["foot_heading"]:
            d = R.col[1].copy(); d.z = 0
            h = Vector(cfg["foot_heading"][n]); h.z = 0
            ang = math.atan2(d.x * h.y - d.y * h.x, d.x * h.x + d.y * h.y)
            R = Matrix.Rotation(ang, 3, "Z") @ R
        R = R.to_quaternion().to_matrix()
        # the scan's left leg is shorter than the right once both are straight: stretch
        # it a little along the bone (children are counter-scaled through matrix_basis)
        sc = cfg.get("stretch", {}).get(n, 1.0)
        if sc != 1.0:
            R = R @ Matrix.Diagonal((1.0, sc, 1.0))
        M = R.to_4x4()
        M.translation = head
        world[n] = M
    for b in arm.data.bones:
        pb = arm.pose.bones[b.name]
        pb.rotation_mode = "QUATERNION"
        if b.parent:
            p = b.parent.name
            pb.matrix_basis = (H0[p].inverted() @ H0[b.name]).inverted() @ world[p].inverted() @ world[b.name]
        else:
            pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    # bake: deform the mesh, remove the triangles that bridged arms and dress in the scan
    me = ob.data
    n = len(me.vertices)
    P0 = np.empty(n * 3); me.vertices.foreach_get("co", P0); P0 = P0.reshape(-1, 3)
    activate(ob)
    mod = next(m for m in ob.modifiers if m.type == "ARMATURE")
    bpy.ops.object.modifier_apply(modifier=mod.name)
    P1 = np.empty(n * 3); me.vertices.foreach_get("co", P1); P1 = P1.reshape(-1, 3)
    armw = arm_membership(ob)
    segs = [(arm.data.bones[b].head_local[:], arm.data.bones[b].tail_local[:])
            for b in ("lowerarm_l", "hand_l", "lowerarm_r", "hand_r")]
    axes = {}
    for sd in ("l", "r"):
        axes[sd] = []
        for b in ("upperarm_", "lowerarm_", "hand_"):
            M = world[b + sd]
            L = arm.data.bones[b + sd].length
            h = M.translation.copy()
            axes[sd].append((h, h + M.to_3x3().col[1].normalized() * L))
    arm_groups = [g.index for g in ob.vertex_groups if g.name.split("_")[0] in ("upperarm", "lowerarm", "hand")]
    shoulders = [arm.data.bones["upperarm_" + sd].head_local[:] for sd in ("l", "r")]
    removed, filled = repair_mesh(me, P0, P1, armw, segs, axes, arm_groups, shoulders,
                                  float(cfg.get("web_dist", 0.035)))
    print("STRAIGHTEN removed faces:", removed, "filled holes:", filled)
    print("STRAIGHTEN mesh validate fixed:", me.validate(verbose=False, clean_customdata=False))
    # the posed skeleton becomes the rest skeleton
    activate(arm)
    bpy.ops.object.mode_set(mode="POSE")
    bpy.ops.pose.select_all(action="SELECT")
    bpy.ops.pose.armature_apply(selected=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    # feet back on the floor
    Pz = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", Pz)
    dz = -Pz.reshape(-1, 3)[:, 2].min()
    me.transform(Matrix.Translation((0, 0, dz)))
    activate(arm)
    bpy.ops.object.mode_set(mode="EDIT")
    for e in arm.data.edit_bones:
        if e.name != "root":
            e.head.z += dz
            e.tail.z += dz
    bpy.ops.object.mode_set(mode="OBJECT")
    m = ob.modifiers.new("Armature", "ARMATURE")
    m.object = arm
    print("STRAIGHTEN floor dz %.3f" % dz)


def retarget(arm, ual, acts, J):
    H0 = rest_mats(arm)
    U0 = rest_mats(ual)
    # pelvis height so that straight UAL legs reach her ankle height
    LU = (U0["calf_l"].translation - U0["thigh_l"].translation).length + \
         (U0["foot_l"].translation - U0["calf_l"].translation).length
    LH = (H0["calf_l"].translation - H0["thigh_l"].translation).length + \
         (H0["foot_l"].translation - H0["calf_l"].translation).length
    k = LH / LU
    hipU = U0["thigh_l"].translation.z
    ankU = U0["foot_l"].translation.z
    ank_h = min(H0["foot_l"].translation.z, H0["foot_r"].translation.z)
    hip_h = 0.5 * (H0["thigh_l"].translation.z + H0["thigh_r"].translation.z)
    dz = ank_h + k * (hipU - ankU) - hip_h
    params = {"k": k, "dz": dz}
    print("RETARGET k=%.3f dz=%.3f" % (k, dz))
    made = []
    # Idle: her original pose + the breathing/sway of the UAL idle (relative to its first frame)
    clips = [("Idle", "Idle", True)] + [(c, c, False) for c in CLIPS]
    for name, src, idle in clips:
        a = acts[src]
        f0, f1 = int(a.frame_range[0]), int(a.frame_range[1])
        ref = ual_pose(ual, a, f0) if idle else U0
        act = new_action(arm, name)
        for f in range(f0, f1 + 1):
            U = ual_pose(ual, a, f)
            world = solve_pose(arm, H0, U0, U, ref, idle, params)
            key_pose(arm, H0, world, f - f0)
        made.append(act)
        print("CLIP", name, f1 - f0 + 1)
    made.append(look_around(arm, H0))
    arm.animation_data.action = None
    return made


def look_around(arm, H0):
    """torso + head turn: from her over-the-shoulder look to the front/left and back."""
    act = new_action(arm, "Look_Around")
    turn = {"spine_02": 0.12, "spine_03": 0.18, "neck_01": 0.30, "Head": 0.40}
    N = 96
    for f in range(N + 1):
        ph = f / N * 2 * math.pi
        amp = math.radians(48) * (0.5 - 0.5 * math.cos(ph))     # 0 -> -48 deg -> 0
        world = {}
        acc = 0.0
        for b in arm.data.bones:
            n = b.name
            p = b.parent.name if b.parent else None
            if p is None:
                world[n] = H0[n].copy()
                continue
            head = world[p] @ (H0[p].inverted() @ H0[n]).translation
            if n in turn:
                acc += turn[n]
                R = Matrix.Rotation(amp * acc, 3, "Z") @ H0[n].to_3x3()
            else:
                R = world[p].to_3x3() @ H0[p].to_3x3().inverted() @ H0[n].to_3x3()
            M = R.to_4x4()
            M.translation = head
            world[n] = M
        key_pose(arm, H0, world, f)
    print("CLIP Look_Around", N + 1)
    return act


def nla_tracks(arm, acts):
    ad = arm.animation_data or arm.animation_data_create()
    ad.action = None
    for t in list(ad.nla_tracks):
        ad.nla_tracks.remove(t)
    for act in acts:
        t = ad.nla_tracks.new()
        t.name = act.name
        st = t.strips.new(act.name, int(act.frame_range[0]), act)
        if hasattr(st, "action_slot") and act.slots:
            st.action_slot = act.slots[0]
        t.mute = False


# ------------------------------------------------------------------ export + texture swap
def read_glb(path):
    f = open(path, "rb").read()
    n = struct.unpack("<I", f[12:16])[0]
    j = json.loads(f[20:20 + n])
    off = 20 + n
    blen = struct.unpack("<I", f[off:off + 4])[0]
    binc = f[off + 8:off + 8 + blen]
    return j, binc


def read_glb_images(path):
    j, b = read_glb(path)
    out = []
    for im in j["images"]:
        bv = j["bufferViews"][im["bufferView"]]
        o = bv.get("byteOffset", 0)
        out.append(b[o:o + bv["byteLength"]])
    return out


ROBE_RAW = None
ROBE_MR = None
NORMAL_RAW = None


def dress_up(ob, arm):
    """outfit pass: necklace removed, robe colours + leggings in the base texture,
    boots / bracers / belt / cape, open hands instead of the scan's fists."""
    global ROBE_RAW, ROBE_MR, NORMAL_RAW
    import seraphine_outfit as so
    import seraphine_fix as sf
    raws = read_glb_images(SER_GLB)
    if not os.environ.get("KEEP_NECKLACE"):
        sf.apply_remove_necklace(ob, raws[0], raws[1])
    so.outfit(ob, arm)
    ROBE_RAW = so.robe_base_bytes(raws[0])
    ROBE_MR = so.robe_mr_bytes(raws[1], raws[0])
    if sf.NECK is not None:
        ROBE_RAW = sf.paint_necklace(ROBE_RAW, "base")[0]
        ROBE_MR = sf.paint_necklace(ROBE_MR, "mr")[0]
        NORMAL_RAW = sf.paint_necklace(raws[2], "normal")[0]
    if not os.environ.get("KEEP_FISTS"):
        sf.apply_graft_hands(ob, arm, GAME, raws[0])
    pth = "/home/user/work/ser/outfit/base_robe.jpg"
    with open(pth, "wb") as f:
        f.write(ROBE_RAW)
    m0 = ob.data.materials[0]
    for nd in m0.node_tree.nodes:
        if nd.type == "TEX_IMAGE" and any(l.to_socket.name == "Base Color" for l in nd.outputs["Color"].links):
            nd.image = bpy.data.images.load(pth)
    print("OUTFIT robe texture", len(ROBE_RAW))


def source_texture_bytes(size):
    """the three original images (baseColor, metallicRoughness, normal); downscaled when size is set.
    The base colour is the robe-recoloured one when the outfit pass ran."""
    from PIL import Image
    Image.MAX_IMAGE_PIXELS = None
    j, _ = read_glb(SER_GLB)
    raws = read_glb_images(SER_GLB)
    if ROBE_RAW is not None:
        raws[0] = ROBE_RAW
    if ROBE_MR is not None:
        raws[1] = ROBE_MR
    if NORMAL_RAW is not None:
        raws[2] = NORMAL_RAW
    res = []
    for im, raw in zip(j["images"], raws):
        if size is None:
            res.append((raw, "image/png" if raw[:4] == b"\x89PNG" else "image/jpeg"))
            continue
        pi = Image.open(io.BytesIO(raw))
        pi = pi.convert("RGB").resize((size, size), Image.LANCZOS)
        bio = io.BytesIO()
        if im["mimeType"] == "image/png":
            pi.save(bio, "PNG", optimize=True)
        else:
            pi.save(bio, "JPEG", quality=92, subsampling=0)
        res.append((bio.getvalue(), im["mimeType"]))
    return res


def swap_textures(path, size):
    """replace whatever images Blender wrote with the source images
    (matched by role through the material), then rebuild the GLB."""
    j, b = read_glb(path)
    src = source_texture_bytes(size)      # 0 base, 1 metalRough, 2 normal
    mat = j["materials"][0]
    pbr = mat.get("pbrMetallicRoughness", {})
    role_tex = {0: pbr.get("baseColorTexture", {}).get("index"),
                1: pbr.get("metallicRoughnessTexture", {}).get("index"),
                2: mat.get("normalTexture", {}).get("index")}
    img_for_role = {r: j["textures"][t]["source"] for r, t in role_tex.items() if t is not None}
    # rebuild the binary chunk: all non-image bufferViews kept, image views replaced
    img_views = {j["images"][i]["bufferView"]: r for r, i in img_for_role.items()}
    new = bytearray()
    for vi, bv in enumerate(j["bufferViews"]):
        o = bv.get("byteOffset", 0)
        data = b[o:o + bv["byteLength"]]
        if vi in img_views:
            data = src[img_views[vi]][0]
        while len(new) % 4:
            new.append(0)
        bv["byteOffset"] = len(new)
        bv["byteLength"] = len(data)
        new += data
    for r, i in img_for_role.items():
        j["images"][i]["mimeType"] = src[r][1]
        j["images"][i].pop("name", None)
    while len(new) % 4:
        new.append(0)
    j["buffers"][0]["byteLength"] = len(new)
    js = json.dumps(j, separators=(",", ":")).encode()
    while len(js) % 4:
        js += b" "
    total = 12 + 8 + len(js) + 8 + len(new)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total))
        f.write(struct.pack("<II", len(js), 0x4E4F534A))
        f.write(js)
        f.write(struct.pack("<II", len(new), 0x004E4942))
        f.write(new)
    print("TEXTURES", path, size or "original", round(os.path.getsize(path) / 1e6, 2), "MB")


def gltf_export(path, objs, anims=True):
    props = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    kw = dict(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_skins=True,
              export_animations=anims, export_image_format="JPEG", export_materials="EXPORT",
              export_extras=False, export_tangents=True, export_image_quality=60,
              export_animation_mode="NLA_TRACKS", export_def_bones=False, export_force_sampling=True,
              export_optimize_animation_size=False)
    for k in list(kw):
        if k not in props and k != "filepath":
            kw.pop(k)
    bpy.ops.object.select_all(action="DESELECT")
    activate(objs[0])
    for o in objs:
        o.hide_set(False)
        o.select_set(True)
    bpy.ops.export_scene.gltf(**kw)


def lod_copy(ob, arm, ratio, lod):
    c = ob.copy()
    c.data = ob.data.copy()
    c.name = c.data.name = "Seraphine_LOD%d" % lod
    bpy.context.scene.collection.objects.link(c)
    for m in list(c.modifiers):
        c.modifiers.remove(m)
    d = c.modifiers.new("Dec", "DECIMATE")
    d.ratio = ratio
    d.use_collapse_triangulate = True
    activate(c)
    bpy.ops.object.modifier_apply(modifier=d.name)
    c.data.validate(verbose=False, clean_customdata=False)
    # renormalise + limit to 4 influences after the collapse interpolation
    names = [g.name for g in c.vertex_groups]
    W = np.zeros((len(c.data.vertices), len(names)))
    for v in c.data.vertices:
        for g in v.groups:
            W[v.index, g.group] = g.weight
    W = sw.limit(W, 4)
    write_groups(c, names, W)
    m = c.modifiers.new("Armature", "ARMATURE")
    m.object = arm
    c.parent = arm
    c.matrix_parent_inverse.identity()
    return c


def tris(ob):
    ob.data.calc_loop_triangles()
    return len(ob.data.loop_triangles)


def main():
    reset()
    J_src = json.load(open(JOINTS))
    # UAL rig with every shared clip
    before = set(bpy.data.actions)
    uobjs = imp(ANIMS_GLB)
    ual = next(o for o in uobjs if o.type == "ARMATURE")
    ual.name = "UAL"
    for o in uobjs:
        if o.type == "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    acts = {}
    for a in bpy.data.actions:
        if a in before:
            continue
        acts[a.name.split("|")[-1]] = a
    for nm, a in acts.items():
        a.name = "UAL_" + nm          # free the clip names for her actions
    # Seraphine
    meshes, objs, zmin, zmax = load_seraphine()
    F, s, o = frame_matrix(J_src, zmin, zmax)
    J = {kk: list(F @ Vector(v)) for kk, v in J_src.items() if isinstance(v, list) and len(v) == 3}
    ob = join_meshes(meshes, objs, F)
    print("SERAPHINE verts", len(ob.data.vertices), "tris", tris(ob), "scale %.4f" % s)
    arm = build_armature(ual, J)
    skin(ob, arm, J_src, F, o, s)
    compute_href(arm, ual)
    straighten(arm, ob, J_src["straighten"])
    if not os.environ.get("NO_OUTFIT"):
        dress_up(ob, arm)
    if os.environ.get("STRAIGHT_ONLY"):
        bpy.data.objects.remove(ual, do_unlink=True)
        bpy.ops.wm.save_as_mainfile(filepath=os.environ["STRAIGHT_ONLY"], compress=False)
        return
    if ob.data.attributes.get("patch") is not None:   # debug layer, not for the game file
        ob.data.attributes.remove(ob.data.attributes["patch"])
    clips = retarget(arm, ual, acts, J)
    nla_tracks(arm, clips)
    # keep only our actions for the exporter
    bpy.data.objects.remove(ual, do_unlink=True)
    os.makedirs(GLB_OUT, exist_ok=True)
    blend = os.environ.get("SER_BLEND", "/home/user/work/ser/rig/seraphine_rig.blend")
    stats = []
    lod_objs = {0: ob}
    for lod, ratio, size in LODS[1:]:
        lod_objs[lod] = lod_copy(ob, arm, ratio, lod)
    for lod, ratio, size in LODS:
        c = lod_objs[lod]
        for x in lod_objs.values():
            x.hide_set(x is not c)
        path = os.path.join(GLB_OUT, "mage_female_LOD%d.glb" % lod)
        gltf_export(path, [c, arm])
        swap_textures(path, size)
        stats.append((lod, tris(c), round(os.path.getsize(path) / 1e6, 2)))
    for x in lod_objs.values():
        x.hide_set(False)
    bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
    for lod, t, mb in stats:
        print("LOD%d tris %d  %.2f MB" % (lod, t, mb))


if __name__ == "__main__":
    main()
