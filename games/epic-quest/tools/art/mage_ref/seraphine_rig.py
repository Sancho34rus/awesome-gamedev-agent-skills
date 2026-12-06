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

from common import ANIMS_GLB, OUT, activate, imp, reset  # noqa: E402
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
    W = sw.smooth(W, Fi, Psrc, iters=4, factor=0.5)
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
                q = Hb.col[1].xyz.normalized().rotation_difference(U0[n].col[1].xyz.normalized())
                Rn = D @ q.to_matrix() @ R0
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


def source_texture_bytes(size):
    """the three original images (baseColor, metallicRoughness, normal); downscaled when size is set."""
    from PIL import Image
    Image.MAX_IMAGE_PIXELS = None
    j, _ = read_glb(SER_GLB)
    raws = read_glb_images(SER_GLB)
    res = []
    for im, raw in zip(j["images"], raws):
        if size is None:
            res.append((raw, im["mimeType"]))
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
    J = {kk: list(F @ Vector(v)) for kk, v in J_src.items()}
    ob = join_meshes(meshes, objs, F)
    print("SERAPHINE verts", len(ob.data.vertices), "tris", tris(ob), "scale %.4f" % s)
    arm = build_armature(ual, J)
    skin(ob, arm, J_src, F, o, s)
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
