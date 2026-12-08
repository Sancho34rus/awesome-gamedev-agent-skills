"""Valkyrie, the knight heroine (1.11): "Valkyrie Crimson Herald - PBR game character"
by 3d Models / junaid41 on Sketchfab, CC-BY-4.0.

Source: https://sketchfab.com/3d-models/valkyrie-crimson-herald-pbr-game-character
20 separate mesh parts (body, armour, feathers, cloak, hair, face, eyes) with their
own PBR maps, standing in an A-pose, no rig.

Like lisa_rig.py this keeps her look (meshes, UVs, maps, alpha-masked hair and
feathers) and only
  * moves her into our character frame (faces -Y, Z up, feet on z=0, 1.80 m),
    joins the parts into one skinned mesh (one surface per material),
  * builds the 65-bone UAL skeleton on her joints (valk_joints.json),
  * skins her with bone-heat weights + rules: face / eyes / hair ride on the head,
    the skirt and the cloak follow the pelvis and spine more than the legs, small
    hard pieces (feathers, buckles, plates) move rigidly,
  * lowers the arms from the A-pose to the sides (baked as the new rest pose),
  * retargets the shared UAL clips (ALL_CLIPS=1: all 62 hero clips),
  * writes the game copies: valkyrie.glb (mesh + skeleton) and valkyrie_anims.glb
    (skeleton + clips); opaque maps become JPEG, masked ones stay PNG.

Run (from games/epic-quest):
  LD_LIBRARY_PATH=/home/user/tools/xstubs python3 tools/art/mage_ref/valk_rig.py > /tmp/v.log 2>&1
env: VALK_GLB=<source .glb>, ALL_CLIPS=1, GAME_OUT=<dir> (default assets/models/heroes/valkyrie),
     RIG_ONLY=<file.blend> (stop after skinning + straightening), VALK_BLEND=<out .blend>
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
from mathutils import Matrix, Vector  # noqa: E402

from common import ANIMS_GLB, GAME, activate, imp, reset  # noqa: E402
import seraphine_rig as sr  # noqa: E402
import seraphine_weights as sw  # noqa: E402
import lisa_rig as lr  # noqa: E402

VALK_GLB = os.environ.get("VALK_GLB", "/home/user/work/refs/valkyrie_crimson_herald_-_pbr_game_character.glb")
JOINTS = os.path.join(HERE, "valk_joints.json")
GAME_OUT = os.environ.get("GAME_OUT", os.path.join(GAME, "assets", "models", "heroes", "valkyrie"))
TARGET_H = 1.80
DEFORM = lr.DEFORM
HEAD_PARTS = {"face", "eyeball", "eyeline", "eyelash"}
CLOAK = "cloak_mat"
HAIR = "hair"


def load_valk():
    objs = imp(VALK_GLB)
    bpy.context.view_layer.update()
    meshes = [o for o in objs if o.type == "MESH"]
    for o in meshes:
        o.data.transform(o.matrix_world)
        o.parent = None
        o.matrix_world = Matrix.Identity(4)
    for o in objs:
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    P = np.concatenate([np.array([v.co[:] for v in o.data.vertices]) for o in meshes])
    z0, z1 = P[:, 2].min(), P[:, 2].max()
    s = TARGET_H / (z1 - z0)
    cy = np.median(P[:, 1])
    import bmesh
    for o in meshes:
        o.data.transform(Matrix.Diagonal((s, s, s, 1)) @ Matrix.Translation((0.0, -cy, -z0)))
        o.name = o.data.materials[0].name
        # weld the UV-seam copies inside each part (parts stay separate)
        bm = bmesh.new(); bm.from_mesh(o.data)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bm.to_mesh(o.data); bm.free()
        # per-vertex part tag, survives the join
        a = o.data.attributes.new("part", "INT", "POINT")
        a.data.foreach_set("value", [PARTS.index(o.name)] * len(o.data.vertices))
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    body = next(o for o in meshes if o.name == "body_mat")
    activate(body)
    for o in meshes:
        o.select_set(True)
    bpy.ops.object.join()
    ob = bpy.context.active_object
    ob.name = ob.data.name = "Valkyrie"
    for p in ob.data.polygons:
        p.use_smooth = True
    print("VALK verts", len(ob.data.vertices), "tris", sr.tris(ob), "scale %.4f" % s, "materials", len(ob.data.materials))
    return ob


PARTS = ["showlder_detale", "showlder", "showlder_feather", "upper_mat", "body_mat", "foot_feather", "foot",
         "inner_down", "inner_up", "inner_foot", "lower_mat", "eyeball", "eyeline", "eyelash", "face", "hair",
         "hand_upper", "hand_feather", "hand", "cloak_mat"]


def part_ids(ob):
    a = ob.data.attributes["part"]
    v = np.zeros(len(ob.data.vertices), np.int32)
    a.data.foreach_get("value", v)
    return v


def islands(ob):
    """connected components (by edges) -> label per vertex"""
    n = len(ob.data.vertices)
    E = np.empty(len(ob.data.edges) * 2, np.int32)
    ob.data.edges.foreach_get("vertices", E)
    E = E.reshape(-1, 2)
    parent = np.arange(n)

    def find(x):
        r = x
        while parent[r] != r:
            r = parent[r]
        while parent[x] != r:
            parent[x], x = r, parent[x]
        return r
    for a, b in E:
        ra, rb = find(a), find(b)
        if ra != rb:
            parent[ra] = rb
    return np.array([find(i) for i in range(n)])


def heat_weights(P, F, segs):
    """Bone-heat skinning (Baran & Popovic 2007) solved with scipy: area-weighted
    cotangent Laplacian + H = 1/d^2 towards the nearest bone (Blender's solver gives up
    on this model). Returns per-vertex weights for each segment."""
    import scipy.sparse as sp
    import scipy.sparse.linalg as sla
    n = len(P)
    D = np.stack([lr.seg_dist(P, a, b)[0] for a, b in segs], 1)
    dmin = np.maximum(D.min(1), 0.005)
    near = D <= dmin[:, None] * 1.0001 + 1e-6
    near = near / near.sum(1, keepdims=True)
    I, J, V = [], [], []
    area = np.zeros(n)
    for k in range(3):
        i, j, l = F[:, k], F[:, (k + 1) % 3], F[:, (k + 2) % 3]
        u, v = P[i] - P[l], P[j] - P[l]
        cr = np.linalg.norm(np.cross(u, v), axis=1)
        cot = (u * v).sum(1) / np.maximum(cr, 1e-12)
        cot = np.clip(cot, -5, 5) * 0.5
        I += [i, j, i, j]; J += [j, i, i, j]; V += [-cot, -cot, cot, cot]
        np.add.at(area, F[:, k], cr / 6.0)
    L = sp.csr_matrix((np.concatenate(V), (np.concatenate(I), np.concatenate(J))), shape=(n, n))
    area = np.maximum(area, 1e-10)
    H = area / (dmin ** 2)
    A = (L + sp.diags(H)).tocsc()
    lu = sla.splu(A)
    W = np.zeros((n, len(segs)))
    for b in range(len(segs)):
        W[:, b] = lu.solve(H * near[:, b])
    W = np.clip(W, 0, None)
    W[W < 0.01] = 0
    return W / np.maximum(W.sum(1, keepdims=True), 1e-9)


def proxy_weights(ob, arm, P, pname, names):
    """Bone heat fails on the 580 loose, overlapping pieces, so it runs on a watertight
    voxel remesh of the body + armour (no cloak / hair / eyes) and the weights are
    carried over from the nearest proxy points."""
    import bmesh
    from mathutils.kdtree import KDTree
    px = ob.copy()
    px.data = ob.data.copy()
    px.name = px.data.name = "Proxy"
    bpy.context.scene.collection.objects.link(px)
    for m in list(px.modifiers):
        px.modifiers.remove(m)
    px.vertex_groups.clear()
    bm = bmesh.new(); bm.from_mesh(px.data)
    bm.verts.ensure_lookup_table()
    drop = set(np.flatnonzero(np.isin(pname, [CLOAK, HAIR, "eyeball", "eyeline", "eyelash", "foot_feather",
                                              "showlder_feather", "hand_feather"])).tolist())
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index in drop], context="VERTS")
    bm.to_mesh(px.data); bm.free()
    rm = px.modifiers.new("Remesh", "REMESH")
    rm.mode = "VOXEL"
    rm.voxel_size = float(os.environ.get("VOXEL", "0.011"))
    activate(px)
    bpy.ops.object.modifier_apply(modifier=rm.name)
    print("PROXY verts", len(px.data.vertices))
    Q, Fq = sr.mesh_arrays(px)
    Wp = heat_weights(Q, Fq, [(np.array(arm.data.bones[n].head_local), np.array(arm.data.bones[n].tail_local)) for n in names])
    ok = Wp.sum(1) > 1e-4
    print("PROXY unweighted", int((~ok).sum()))
    Wp = Wp[ok] / Wp[ok].sum(1, keepdims=True)
    Q = Q[ok]
    kd = KDTree(len(Q))
    for i, q in enumerate(Q):
        kd.insert(q, i)
    kd.balance()
    W = np.zeros((len(P), len(names)))
    for i, p in enumerate(P):
        hits = kd.find_n(p, 6)
        ws = np.array([1.0 / (h[2] + 0.004) for h in hits])
        W[i] = (ws[:, None] * Wp[[h[1] for h in hits]]).sum(0) / ws.sum()
    bpy.data.objects.remove(px, do_unlink=True)
    return W


def skin(ob, arm, J):
    for b in arm.data.bones:
        b.use_deform = b.name in DEFORM
    names = DEFORM
    col = {n: i for i, n in enumerate(names)}
    P, F = sr.mesh_arrays(ob)
    part = part_ids(ob)
    pname = np.array(PARTS)[part]
    W = proxy_weights(ob, arm, P, pname, names)
    bpy.ops.object.select_all(action="DESELECT")
    activate(arm)
    ob.select_set(True)
    bpy.ops.object.parent_set(type="ARMATURE_NAME")
    empty = W.sum(1) < 1e-4
    print("SKIN bone-heat unweighted verts", int(empty.sum()))
    if empty.any():
        D = np.stack([lr.seg_dist(P[empty], arm.data.bones[n].head_local, arm.data.bones[n].tail_local)[0] for n in names], 1)
        Wf = np.exp(-(D - D.min(1, keepdims=True)) / 0.02)
        W[empty] = Wf / Wf.sum(1, keepdims=True)
    W = W / np.maximum(W.sum(1, keepdims=True), 1e-9)
    legs = [col[b + s] for s in "lr" for b in ("thigh_", "calf_", "foot_", "ball_")]
    arms = [col[b + s] for s in "lr" for b in ("upperarm_", "lowerarm_", "hand_")]
    pel = col["pelvis"]
    # skirt / tassets: the leg share is pulled towards the pelvis so the cloth does not tear
    dl = np.minimum.reduce([lr.seg_dist(P, J["thigh_" + s], J["calf_" + s])[0] for s in "lr"] +
                           [lr.seg_dist(P, J["calf_" + s], J["foot_" + s])[0] for s in "lr"])
    cloth = (dl > 0.06) & (P[:, 2] < J["pelvis"][2] + 0.06) & (P[:, 2] > 0.55) & (pname != CLOAK)
    share = np.clip((dl[cloth] - 0.06) / 0.05, 0, 1) * 0.7
    lw = W[np.ix_(cloth, legs)].sum(1)
    Wc = W[cloth].copy()
    Wc[:, legs] *= (1 - share)[:, None]
    Wc[:, pel] += lw * share
    W[cloth] = Wc
    print("SKIN skirt verts", int(cloth.sum()))
    # cloak: shoulders keep the heat weights, below the shoulder blades it hangs from the
    # spine and the pelvis only (no arm / leg pull -> no tearing); skirt_physics adds the swing
    ck = pname == CLOAK
    z = P[:, 2]
    spine = np.zeros((len(P), len(names)))
    t_up = np.clip((z - 1.02) / 0.22, 0, 1)            # 1 at the chest .. 0 at the hips
    spine[:, col["spine_03"]] = t_up * 0.6
    spine[:, col["spine_02"]] = t_up * 0.4 + (1 - t_up) * 0.25
    spine[:, col["spine_01"]] = (1 - t_up) * 0.35
    spine[:, pel] = (1 - t_up) * 0.4
    k = np.clip((J["upperarm_l"][2] - 0.06 - z) / 0.12, 0, 1)   # 0 at the shoulders .. 1 lower down
    W[ck] = W[ck] * (1 - k[ck])[:, None] + spine[ck] * k[ck][:, None]
    print("SKIN cloak verts", int(ck.sum()))
    # face / eyes rigid on the head; hair: head, neck at the ends
    hd = np.isin(pname, list(HEAD_PARTS))
    W[hd] = 0
    W[hd, col["Head"]] = 1
    hr = pname == HAIR
    hw = np.clip((z[hr] - (J["neck_01"][2] - 0.03)) / 0.10, 0, 1)
    Wh = np.zeros((hr.sum(), len(names)))
    Wh[:, col["Head"]] = 0.4 + 0.6 * hw
    Wh[:, col["neck_01"]] = 0.6 * (1 - hw)
    W[hr] = Wh
    # heel wings ride on the feet
    ff = pname == "foot_feather"
    for s, sgn in (("l", 1), ("r", -1)):
        m = ff & (P[:, 0] * sgn > 0)
        W[m] = 0
        W[m, col["foot_" + s]] = 1
    W = sw.smooth(W, F, P, iters=2, factor=0.5)
    W[hd] = 0
    W[hd, col["Head"]] = 1
    W[hr] = Wh
    # small hard pieces (feathers, buckles, plates) move as one piece
    lab = islands(ob)
    rig = 0
    for l in np.unique(lab):
        m = lab == l
        if pname[m][0] in (CLOAK, HAIR, "body_mat") or pname[m][0] in HEAD_PARTS:
            continue
        ext = np.linalg.norm(P[m].max(0) - P[m].min(0))
        if ext < 0.11:
            W[m] = W[m].mean(0)
            rig += 1
    print("SKIN rigid islands", rig, "of", len(np.unique(lab)))
    W = sw.limit(W, 4)
    sr.write_groups(ob, names, W)
    return W


# The cloak hangs from the shoulder blades to the calves. Below the back it is skinned to
# spring-bone chains (named skirt_<L|R><c>_0.._3 so scripts/player/skirt_physics.gd drives
# them like Lisa's robe tails): 3 chains per side around the back, joints at CAPE_ROWS,
# _3 is an unweighted tip. CAPE_BONES=0 keeps it rigid on the spine.
CAPE_BONES = os.environ.get("CAPE_BONES", "1") != "0"
CAPE_ANGLES = (14.0, 42.0, 72.0)                  # degrees from straight behind, per side
CAPE_ROWS = (1.17, 0.90, 0.63, 0.37)
CAPE_TOP = 1.27                                   # above: spine / shoulder weights


def cape_chains(ob, arm, names, W):
    P = np.array([v.co[:] for v in ob.data.vertices])
    pname = np.array(PARTS)[part_ids(ob)]
    ck = np.flatnonzero(pname == CLOAK)
    C = P[ck]
    ang = np.degrees(np.arctan2(C[:, 0], C[:, 1] - 0.0))      # 0 = behind (+Y), + = her left
    activate(arm)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    root = eb["spine_02"]
    new = []
    chains = []                                                   # (side, c, signed angle)
    for side, sg in (("L", 1.0), ("R", -1.0)):
        for c, a in enumerate(CAPE_ANGLES):
            a_s = a * sg
            pts = []
            for z in CAPE_ROWS:
                m = (np.abs(ang - a_s) < 12) & (np.abs(C[:, 2] - z) < 0.05)
                if m.sum() < 2:
                    m = (np.abs(ang - a_s) < 25) & (np.abs(C[:, 2] - z) < 0.09)
                q = C[m].mean(0) if m.any() else np.array([math.sin(math.radians(a_s)) * 0.2, 0.15, z])
                # a little inside the cloth (towards the body), so the cloth sits on the chain
                d = np.array([q[0], q[1] - 0.0, 0.0])
                q = q - d / (np.linalg.norm(d) + 1e-9) * 0.015
                pts.append(Vector(q))
            pts.append(pts[-1] + (pts[-1] - pts[-2]).normalized() * 0.08)
            parent = root
            for j in range(4):
                b = eb.new("skirt_%s%d_%d" % (side, c, j))
                b.head, b.tail = pts[j], pts[j + 1]
                b.roll = 0.0
                b.parent = parent
                b.use_connect = j > 0
                b.use_deform = j < 3
                parent = b
                new.append(b.name)
            chains.append((side, c, a_s))
    bpy.ops.object.mode_set(mode="OBJECT")
    bones = list(names) + new
    Wn = np.zeros((len(P), len(bones)))
    Wn[:, :len(names)] = W
    angs = np.array([a for _, _, a in chains])
    order = np.argsort(angs)
    rows = np.array(CAPE_ROWS[::-1])
    for k, vi in enumerate(ck):
        z = P[vi, 2]
        if z >= CAPE_TOP:
            continue
        a = np.clip(ang[k], angs.min(), angs.max())
        sa = angs[order]
        i1 = int(np.clip(np.searchsorted(sa, a), 1, len(sa) - 1))
        b = (a - sa[i1 - 1]) / max(sa[i1] - sa[i1 - 1], 1e-6)
        pair = ((order[i1 - 1], 1 - b), (order[i1], b))
        s_ = float(np.interp(z, rows, [3, 2, 1, 0]))     # 0 at the top joint .. 3 at the hem
        j = int(np.clip(math.floor(s_ - 0.5), 0, 1))
        f = float(np.clip(s_ - 0.5 - j, 0.0, 1.0))
        if s_ < 0.5:                                     # above the first joint: all on segment 0
            j, f = 0, 0.0
        wc = np.zeros(len(bones))
        for ci, wa in pair:
            side, c, _ = chains[ci]
            for jj, wb in ((j, 1 - f), (j + 1, f)):
                if wa * wb > 0:
                    wc[bones.index("skirt_%s%d_%d" % (side, c, jj))] += wa * wb
        # blend in from the spine weights between CAPE_TOP and the first joint
        t = float(np.clip((CAPE_TOP - z) / (CAPE_TOP - CAPE_ROWS[0] + 1e-6), 0, 1))
        Wn[vi] = Wn[vi] * (1 - t) + wc * t
    print("CAPE chains", len(chains), "cloak verts", len(ck))
    return bones, Wn


def compress_images(path):
    """opaque PNG maps -> JPEG q90 (alpha-masked maps stay PNG)."""
    from PIL import Image
    j, b = sr.read_glb(path)
    views = {im["bufferView"]: i for i, im in enumerate(j["images"])}
    new = bytearray()
    saved = 0
    for vi, bv in enumerate(j["bufferViews"]):
        o = bv.get("byteOffset", 0)
        data = bytes(b[o:o + bv["byteLength"]])
        if vi in views:
            im = j["images"][views[vi]]
            if im.get("mimeType") == "image/png":
                pil = Image.open(io.BytesIO(data))
                has_alpha = pil.mode in ("RGBA", "LA") and np.asarray(pil.convert("RGBA"))[:, :, 3].min() < 250
                if not has_alpha:
                    bio = io.BytesIO()
                    pil.convert("RGB").save(bio, "JPEG", quality=90, subsampling=0)
                    if len(bio.getvalue()) < len(data):
                        saved += len(data) - len(bio.getvalue())
                        data = bio.getvalue()
                        im["mimeType"] = "image/jpeg"
        while len(new) % 4:
            new.append(0)
        bv["byteOffset"] = len(new)
        bv["byteLength"] = len(data)
        new += data
    while len(new) % 4:
        new.append(0)
    j["buffers"][0]["byteLength"] = len(new)
    js = json.dumps(j, separators=(",", ":")).encode()
    while len(js) % 4:
        js += b" "
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(new)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A))
        f.write(js)
        f.write(struct.pack("<II", len(new), 0x004E4942))
        f.write(new)
    print("IMAGES jpeg saved %.1f MB" % (saved / 1e6))


def export(path, objs, anims):
    props = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    kw = dict(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_skins=True,
              export_animations=anims, export_image_format="AUTO", export_materials="EXPORT",
              export_extras=False, export_tangents=True,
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
    ob = load_valk()
    arm = sr.build_armature(ual, J)
    skin(ob, arm, J)
    sr.compute_href(arm, ual)
    lr.straighten_arms(arm, ob)
    if os.environ.get("RIG_ONLY"):
        bpy.data.objects.remove(ual, do_unlink=True)
        bpy.ops.wm.save_as_mainfile(filepath=os.environ["RIG_ONLY"], compress=False)
        return
    clips = lr.retarget(arm, ual, acts)
    sr.nla_tracks(arm, clips)
    os.makedirs(GAME_OUT, exist_ok=True)
    ap = os.path.join(GAME_OUT, "valkyrie_anims.glb")
    export(ap, [arm], anims=True)        # before the cape chains: the clips do not key them
    if CAPE_BONES:
        arm.animation_data.action = None
        bones, Wn = cape_chains(ob, arm, DEFORM, lr.group_matrix(ob, DEFORM))
        Wn = sw.limit(Wn, 4)
        sr.write_groups(ob, bones, Wn)
    bpy.data.objects.remove(ual, do_unlink=True)
    mp = os.path.join(GAME_OUT, "valkyrie.glb")
    export(mp, [ob, arm], anims=False)
    compress_images(mp)
    print("WROTE", mp, round(os.path.getsize(mp) / 1e6, 2), "MB;", ap, round(os.path.getsize(ap) / 1e6, 2), "MB; tris", sr.tris(ob))
    if os.environ.get("VALK_BLEND"):
        bpy.ops.wm.save_as_mainfile(filepath=os.environ["VALK_BLEND"], compress=True)


if __name__ == "__main__":
    main()
