"""Vampire Hunter Lisa - second heroine model (CC-BY-4.0, UFRE Studio).

Source: https://sketchfab.com/3d-models/vampire-hunter-lisa-7ce4957035d04fd9a67273a90ee43918
(downloaded from the project Google Drive).  The source is a single
watertight mesh (after welding the UV-seam copies) with one 2048 colour
texture, standing in an A-pose, no rig.

This script keeps her look (mesh, UVs, texture) and only
  * moves her into our character frame (faces -Y, Z up, feet on z=0, 1.80 m),
  * builds the 65-bone UAL skeleton on her joints (lisa_joints.json),
  * skins her with Blender's bone-heat weights + a few rules (hair rides on the
    head, the tabard / cape follow the pelvis more than the legs),
  * lowers the arms from the A-pose to the sides (baked as the new rest pose),
  * retargets the shared UAL clips 1:1 (absolute bone orientations) and adds
    Look_Around,
  * exports LOD0/1/2 (decimated copies, 2048/1024/512 textures).

Run (from games/epic-quest):
  LD_LIBRARY_PATH=/home/user/tools/xstubs python3 tools/art/mage_ref/lisa_rig.py > /tmp/l.log 2>&1
env: ALL_CLIPS=1 (retarget all 62 hero clips, for the game), GLB_OUT=<dir>, LISA_BLEND=<out .blend>
"""
import io
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

from common import ANIMS_GLB, GAME, activate, imp, reset  # noqa: E402
import seraphine_rig as sr  # noqa: E402
import seraphine_weights as sw  # noqa: E402

LISA_GLB = os.environ.get("LISA_GLB", "/home/user/work/refs/vampire_hunter_lisa.glb")
JOINTS = os.path.join(HERE, "lisa_joints.json")
OUT = os.path.join(GAME, "art_src", "characters", "hunter_female")
GLB_OUT = os.environ.get("GLB_OUT", os.path.join(OUT, "glb"))
TARGET_H = 1.80
LODS = [(0, 1.0, 2048), (1, 0.45, 1024), (2, 0.18, 512)]
CLIPS = ["Idle", "Walking_A", "Running_A", "Jump_Full_Short", "Dodge_Forward", "Spellcasting", "Spellcast_Raise",
         "Spellcast_Shoot", "2H_Melee_Attack_Chop", "Hit_A", "Death_A", "Cheer"]
DEFORM = ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head"] + \
    [b + s for s in "lr" for b in ("clavicle_", "upperarm_", "lowerarm_", "hand_", "thigh_", "calf_", "foot_", "ball_")]
# arms down: target bone directions in the rest pose (her left = +X; mirrored for the right)
ARM_DIR = {"upperarm_": (0.30, 0.04, -1.0), "lowerarm_": (0.16, -0.10, -1.0), "hand_": (0.08, -0.12, -1.0)}

TEX_RAW = None
# the source colour map has its lighting painted in and is very light (made for an unlit viewer);
# under the game's real lights it washes out, so the mid-tones are deepened a little and the
# saturation is raised (hue, painted detail and the face are otherwise unchanged)
TEX_GAMMA = float(os.environ.get("TEX_GAMMA", "1.4"))
TEX_SAT = float(os.environ.get("TEX_SAT", "1.2"))


def grade(raw):
    from PIL import Image
    a = np.asarray(Image.open(io.BytesIO(raw)).convert("RGB")).astype(np.float32) / 255.0
    a = a ** TEX_GAMMA
    lum = (a * np.array([0.2126, 0.7152, 0.0722], np.float32)).sum(2, keepdims=True)
    a = np.clip(lum + (a - lum) * TEX_SAT, 0, 1)
    bio = io.BytesIO()
    Image.fromarray((a * 255 + 0.5).astype(np.uint8)).save(bio, "PNG")
    return bio.getvalue()


def load_lisa():
    global TEX_RAW
    objs = imp(LISA_GLB)
    ob = next(o for o in objs if o.type == "MESH")
    ob.data.transform(ob.matrix_world)
    ob.parent = None
    ob.matrix_world = Matrix.Identity(4)
    for o in objs:
        if o is not ob:
            bpy.data.objects.remove(o, do_unlink=True)
    P = np.array([v.co[:] for v in ob.data.vertices])
    z0, z1 = P[:, 2].min(), P[:, 2].max()
    s = TARGET_H / (z1 - z0)
    cx, cy = np.median(P[:, 0]), np.median(P[:, 1])
    ob.data.transform(Matrix.Diagonal((s, s, s, 1)) @ Matrix.Translation((-cx, -cy, -z0)))
    ob.name = ob.data.name = "Lisa"
    import bmesh
    bm = bmesh.new(); bm.from_mesh(ob.data)
    nv = len(bm.verts)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    print("WELD", nv, "->", len(bm.verts))
    bm.to_mesh(ob.data); bm.free()
    for p in ob.data.polygons:
        p.use_smooth = True
    # the source texture, byte for byte, and a plain lit material instead of KHR_materials_unlit
    TEX_RAW = grade(sr.read_glb_images(LISA_GLB)[0])
    img = next(nd.image for m in ob.data.materials for nd in m.node_tree.nodes if nd.type == "TEX_IMAGE")
    mat = bpy.data.materials.new("M_Lisa")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tx = nt.nodes.new("ShaderNodeTexImage"); tx.image = img
    nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.8
    bsdf.inputs["Metallic"].default_value = 0.0
    # the colour map already carries painted light: keep the extra specular sheen low
    bsdf.inputs["Specular IOR Level"].default_value = 0.15
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    print("LISA verts", len(ob.data.vertices), "tris", sr.tris(ob), "scale %.4f" % s)
    return ob


def vertex_colours(ob):
    from PIL import Image
    im = Image.open(io.BytesIO(TEX_RAW)).convert("RGB")
    A = np.asarray(im).astype(np.float32) / 255.0
    H, W = A.shape[:2]
    me = ob.data
    n = len(me.vertices)
    luv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers[0].data.foreach_get("uv", luv)
    lv = np.empty(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", lv)
    uv = np.zeros((n, 2), np.float32); uv[lv] = luv.reshape(-1, 2)
    u = np.clip((uv[:, 0] % 1) * W, 0, W - 1).astype(int)
    v = np.clip((1 - uv[:, 1] % 1) * H, 0, H - 1).astype(int)
    return A[v, u]


def group_matrix(ob, names):
    W = np.zeros((len(ob.data.vertices), len(names)))
    idx = {g.index: names.index(g.name) for g in ob.vertex_groups if g.name in names}
    for v in ob.data.vertices:
        for g in v.groups:
            if g.group in idx:
                W[v.index, idx[g.group]] = g.weight
    return W


def seg_dist(P, a, b):
    a = np.asarray(a); b = np.asarray(b); ab = b - a
    t = np.clip(((P - a) @ ab) / max(ab @ ab, 1e-9), 0, 1)
    return np.linalg.norm(P - (a + t[:, None] * ab), axis=1), t


def skin(ob, arm, J):
    for b in arm.data.bones:
        b.use_deform = b.name in DEFORM
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    activate(arm)
    ob.select_set(True)
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    names = DEFORM
    W = group_matrix(ob, names)
    P, F = sr.mesh_arrays(ob)
    C = vertex_colours(ob)
    col = {n: i for i, n in enumerate(names)}
    empty = W.sum(1) < 1e-4
    print("SKIN bone-heat unweighted verts", int(empty.sum()))
    # fallback for anything the heat solver missed: nearest bone segment
    if empty.any():
        D = np.stack([seg_dist(P[empty], arm.data.bones[n].head_local, arm.data.bones[n].tail_local)[0] for n in names], 1)
        Wf = np.exp(-(D - D.min(1, keepdims=True)) / 0.02)
        W[empty] = Wf / Wf.sum(1, keepdims=True)
    # hair: blond, above the shoulders and behind / beside the head -> head + neck only
    r, g, b = C[:, 0], C[:, 1], C[:, 2]
    blond = (r > 0.45) & (g > 0.32) & (b < 0.75 * r) & (r - b > 0.18)
    head = np.array(J["Head"])
    hair = blond & (P[:, 2] > J["neck_01"][2] - 0.02) & (np.linalg.norm(P[:, :2] - head[:2], axis=1) < 0.25)
    hw = np.clip((P[hair, 2] - (J["neck_01"][2] - 0.02)) / 0.10, 0, 1)
    Wh = np.zeros((hair.sum(), len(names)))
    Wh[:, col["Head"]] = 0.35 + 0.65 * hw
    Wh[:, col["neck_01"]] = 0.65 * (1 - hw)
    Wh[:, col["spine_03"]] = 0.0
    W[hair] = Wh
    print("SKIN hair verts", int(hair.sum()))
    # tabard (front panel) and cape: the leg share is pulled towards the pelvis so the
    # cloth does not tear between the legs; it fades in below the hips
    legs = [col[b + s] for s in "lr" for b in ("thigh_", "calf_", "foot_", "ball_")]
    pel = col["pelvis"]
    dl = np.minimum.reduce([seg_dist(P, J["thigh_" + s], J["calf_" + s])[0] for s in "lr"] +
                           [seg_dist(P, J["calf_" + s], J["foot_" + s])[0] for s in "lr"])
    cloth = (dl > 0.085) & (P[:, 2] < J["pelvis"][2] + 0.05) & (P[:, 2] > 0.2)
    share = np.clip((dl[cloth] - 0.085) / 0.05, 0, 1) * 0.75
    lw = W[np.ix_(cloth, legs)].sum(1)
    Wc = W[cloth].copy()
    Wc[:, legs] *= (1 - share)[:, None]
    Wc[:, pel] += lw * share
    W[cloth] = Wc
    print("SKIN cloth verts", int(cloth.sum()))
    W = sw.smooth(W, F, P, iters=3, factor=0.5)
    W[hair] = Wh
    W = sw.limit(W, 4)
    sr.write_groups(ob, names, W)
    return W


def straighten_arms(arm, ob):
    """arms from the A-pose down to the sides; baked into the mesh and the rest pose."""
    H0 = sr.rest_mats(arm)
    world = {}
    for b in arm.data.bones:
        n = b.name
        p = b.parent.name if b.parent else None
        if p is None:
            world[n] = H0[n].copy()
            continue
        head = world[p] @ (H0[p].inverted() @ H0[n]).translation
        R = world[p].to_3x3() @ H0[p].to_3x3().inverted() @ H0[n].to_3x3()
        for pre, d in ARM_DIR.items():
            if n in (pre + "l", pre + "r"):
                dv = Vector(d) if n.endswith("_l") else Vector((-d[0], d[1], d[2]))
                q = R.col[1].normalized().rotation_difference(dv.normalized())
                R = q.to_matrix() @ R
        M = R.to_quaternion().to_matrix().to_4x4()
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
    activate(ob)
    mod = next(m for m in ob.modifiers if m.type == "ARMATURE")
    bpy.ops.object.modifier_apply(modifier=mod.name)
    activate(arm)
    bpy.ops.object.mode_set(mode="POSE")
    bpy.ops.pose.select_all(action="SELECT")
    bpy.ops.pose.armature_apply(selected=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    m = ob.modifiers.new("Armature", "ARMATURE")
    m.object = arm
    print("STRAIGHTEN arms down")


def retarget(arm, ual, acts):
    for b in arm.data.bones:
        sr.MODE[b.name] = "abs" if b.name in DEFORM else None
    H0 = sr.rest_mats(arm)
    U0 = sr.rest_mats(ual)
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
    # ALL_CLIPS=1: every clip of the hero animation set (the game uses ~40 of them), not only the showcase list
    names = sorted(acts) if os.environ.get("ALL_CLIPS") else CLIPS
    for name in names:
        a = acts[name]
        f0, f1 = int(a.frame_range[0]), int(a.frame_range[1])
        act = sr.new_action(arm, name)
        for f in range(f0, f1 + 1):
            U = sr.ual_pose(ual, a, f)
            world = sr.solve_pose(arm, H0, U0, U, U0, False, params)
            sr.key_pose(arm, H0, world, f - f0)
        made.append(act)
        print("CLIP", name, f1 - f0 + 1)
    # Look_Around on top of the UAL idle's first frame instead of the bare rest pose
    made.append(sr.look_around(arm, H0))
    arm.animation_data.action = None
    return made


def texture_bytes(size):
    from PIL import Image
    im = Image.open(io.BytesIO(TEX_RAW)).convert("RGB")
    if im.size[0] != size:
        im = im.resize((size, size), Image.LANCZOS)
    bio = io.BytesIO()
    im.save(bio, "JPEG", quality=92, subsampling=0)
    return bio.getvalue()


def swap_texture(path, size):
    """replace the image Blender wrote (JPEG q60) with a clean JPEG of the source texture."""
    import struct
    j, b = sr.read_glb(path)
    data_new = texture_bytes(size)
    img_views = {im["bufferView"] for im in j["images"]}
    new = bytearray()
    for vi, bv in enumerate(j["bufferViews"]):
        o = bv.get("byteOffset", 0)
        data = b[o:o + bv["byteLength"]]
        if vi in img_views:
            data = data_new
        while len(new) % 4:
            new.append(0)
        bv["byteOffset"] = len(new)
        bv["byteLength"] = len(data)
        new += data
    for im in j["images"]:
        im["mimeType"] = "image/jpeg"
        im.pop("name", None)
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


def main():
    reset()
    J = {k: v for k, v in json.load(open(JOINTS)).items() if not k.startswith("_")}
    before = set(bpy.data.actions)
    uobjs = imp(ANIMS_GLB)
    ual = next(o for o in uobjs if o.type == "ARMATURE")
    ual.name = "UAL"
    for o in uobjs:
        if o.type == "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    acts = {}
    for a in bpy.data.actions:
        if a not in before:
            acts[a.name.split("|")[-1]] = a
    for nm, a in acts.items():
        a.name = "UAL_" + nm
    ob = load_lisa()
    arm = sr.build_armature(ual, J)
    skin(ob, arm, J)
    sr.compute_href(arm, ual)
    if not os.environ.get("KEEP_APOSE"):
        straighten_arms(arm, ob)
    if os.environ.get("RIG_ONLY"):
        bpy.data.objects.remove(ual, do_unlink=True)
        bpy.ops.wm.save_as_mainfile(filepath=os.environ["RIG_ONLY"], compress=False)
        return
    clips = retarget(arm, ual, acts)
    sr.nla_tracks(arm, clips)
    bpy.data.objects.remove(ual, do_unlink=True)
    os.makedirs(GLB_OUT, exist_ok=True)
    lod_objs = {0: ob}
    for lod, ratio, size in LODS[1:]:
        c = sr.lod_copy(ob, arm, ratio, lod)
        c.name = c.data.name = "Lisa_LOD%d" % lod
        lod_objs[lod] = c
    stats = []
    for lod, ratio, size in LODS:
        c = lod_objs[lod]
        for x in lod_objs.values():
            x.hide_set(x is not c)
        path = os.path.join(GLB_OUT, "hunter_female_LOD%d.glb" % lod)
        sr.gltf_export(path, [c, arm])
        swap_texture(path, size)
        stats.append((lod, sr.tris(c), round(os.path.getsize(path) / 1e6, 2)))
    for x in lod_objs.values():
        x.hide_set(False)
    bpy.ops.wm.save_as_mainfile(filepath=os.environ.get("LISA_BLEND", "/home/user/work/ser/v9/lisa/lisa_rig.blend"),
                                compress=True)
    for lod, t, mb in stats:
        print("LOD%d tris %d  %.2f MB" % (lod, t, mb))


if __name__ == "__main__":
    main()
