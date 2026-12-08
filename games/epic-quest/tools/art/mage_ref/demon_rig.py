"""Demon Queen, the assassin heroine (1.12): "Dark Fantasy Demon Queen" by ItsKrish7
on Sketchfab, CC-BY-4.0.

Source: https://sketchfab.com/3d-models/dark-fantasy-demon-queen-cf6d025aa12249c48eb6bd5058f8cfe7
One fused 860k-triangle shell (body, armour, open overskirt, bat wings, tail, horns,
hair) with a single 2048 colour map, standing in a catwalk pose, no rig.

The full-resolution mesh and map are kept as they are (nothing is decimated in the
game copy). The script
  * moves her into our character frame (faces -Y, Z up, feet on z=0, crown at 1.80 m),
  * builds the 65-bone UAL skeleton on her joints (demon_joints.json),
  * skins her with bone-heat weights solved on a decimated copy (weights only) with
    extra segments for the wings, the tail and the overskirt, then rules: the white
    overskirt (found by its colour) never follows the arms or legs, the wings and the
    tail never follow the limbs, the head is rigid,
  * lowers the arms to the standard rest, retargets the shared UAL clips,
  * adds the extra bones after the clips: wing_l / wing_r (rigid wings, flapped in the
    game by scripts/player/wing_flap.gd), tail_0..tail_8 and the overskirt chains
    skirt_<L|R><0..3>_<0..3> (spring bones in scripts/player/skirt_physics.gd),
  * writes demon.glb (mesh + skeleton) and demon_anims.glb (skeleton + clips).

Run (from games/epic-quest):
  LD_LIBRARY_PATH=/home/user/tools/xstubs ALL_CLIPS=1 python3 tools/art/mage_ref/demon_rig.py > /tmp/d.log 2>&1
env: DEMON_GLB=<source .glb>, ALL_CLIPS=1, GAME_OUT=<dir> (default assets/models/heroes/demon),
     RIG_ONLY=<file.blend> (stop after skinning), DEMON_BLEND=<out .blend>, PROXY_RATIO (0.15)
"""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import bpy  # noqa: E402
import bmesh  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

from common import ANIMS_GLB, GAME, activate, imp, reset  # noqa: E402
import seraphine_rig as sr  # noqa: E402
import seraphine_weights as sw  # noqa: E402
import lisa_rig as lr  # noqa: E402
import valk_rig as vr  # noqa: E402

DEMON_GLB = os.environ.get("DEMON_GLB", "/home/user/work/refs/dark_fantasy_demon_queen.glb")
JOINTS = os.path.join(HERE, "demon_joints.json")
GAME_OUT = os.environ.get("GAME_OUT", os.path.join(GAME, "assets", "models", "heroes", "demon"))
CROWN_H = 1.80
DEFORM = lr.DEFORM
ARMS = [b + s for s in "lr" for b in ("upperarm_", "lowerarm_", "hand_")]
LEGS = [b + s for s in "lr" for b in ("thigh_", "calf_", "foot_", "ball_")]
TAIL_N = 8


def load_demon():
    objs = imp(DEMON_GLB)
    bpy.context.view_layer.update()
    meshes = [o for o in objs if o.type == "MESH"]
    for o in meshes:
        o.data.transform(o.matrix_world)
        o.parent = None
        o.matrix_world = Matrix.Identity(4)
    for o in objs:
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.join()
    ob = bpy.context.active_object
    ob.name = ob.data.name = "DemonQueen"
    # weld the 65k-vertex primitive splits
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bm.to_mesh(ob.data); bm.free()
    P = mesh_co(ob)
    z0, z1 = P[:, 2].min(), P[:, 2].max()
    s = 1.0 / (z1 - z0)
    cx = (np.percentile(P[:, 0], 1) + np.percentile(P[:, 0], 99)) / 2
    cy = np.median(P[:, 1])
    M = Matrix.Diagonal((s, s, s, 1)) @ Matrix.Translation((-cx, -cy, -z0))
    ob.data.transform(M)
    P = mesh_co(ob)
    crown = P[np.abs(P[:, 0]) < 0.012][:, 2].max()       # top of the hair on the centre line (no horns)
    ob.data.transform(Matrix.Diagonal((CROWN_H / crown,) * 3 + (1,)))
    for p in ob.data.polygons:
        p.use_smooth = True
    print("DEMON verts", len(ob.data.vertices), "tris", sr.tris(ob), "materials", len(ob.data.materials))
    return ob


def mesh_co(ob):
    n = len(ob.data.vertices)
    P = np.empty(n * 3)
    ob.data.vertices.foreach_get("co", P)
    return P.reshape(-1, 3)


def cloth_mask(ob):
    """the white overskirt: light, unsaturated texels below the belt."""
    me = ob.data
    img = next(i for i in bpy.data.images if i.size[0] > 0)
    w, h = img.size
    A = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(A)
    A = A.reshape(h, w, 4)[:, :, :3]
    n = len(me.vertices)
    luv = np.empty(len(me.loops) * 2, np.float32)
    me.uv_layers[0].data.foreach_get("uv", luv)
    lv = np.empty(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", lv)
    uv = np.zeros((n, 2), np.float32)
    uv[lv] = luv.reshape(-1, 2)
    u = np.clip((uv[:, 0] % 1) * w, 0, w - 1).astype(int)
    v = np.clip((uv[:, 1] % 1) * h, 0, h - 1).astype(int)
    C = A[v, u]
    mx, mn = C.max(1), C.min(1)
    sat = (mx - mn) / np.maximum(mx, 1e-4)
    P = mesh_co(ob)
    return (mx > 0.45) & (sat < 0.22) & (P[:, 2] < 1.10) & (P[:, 2] > 0.10)


def poly_dist(X, L):
    L = np.asarray(L, float)
    d = np.full(len(X), 9.0)
    for a, b in zip(L[:-1], L[1:]):
        d = np.minimum(d, lr.seg_dist(X, a, b)[0])
    return d


def segments(arm, X):
    """(head, tail) segments for the heat solve and the vertex group each one feeds."""
    segs, groups = [], []
    for n in DEFORM:
        b = arm.data.bones[n]
        segs.append((np.array(b.head_local), np.array(b.tail_local)))
        groups.append(n)
    for s in "lr":
        for pl in X["wing_" + s].values():
            for a, b in zip(pl[:-1], pl[1:]):
                segs.append((np.array(a), np.array(b)))
                groups.append("wing_" + s)
    T = X["tail"]
    for i in range(TAIL_N):
        segs.append((np.array(T[i]), np.array(T[i + 1])))
        groups.append("tail_%d" % i)
    for k in sorted(X):
        if k.startswith("skirt_"):
            pl = X[k]
            for j in range(4):
                segs.append((np.array(pl[j]), np.array(pl[j + 1])))
                groups.append("%s_%d" % (k, min(j, 2)))      # the hem below the last joint rides on _2
    return segs, groups


def proxy_heat(ob, segs):
    """bone heat on a decimated copy (weights only), carried to every vertex."""
    from scipy.spatial import cKDTree
    px = ob.copy()
    px.data = ob.data.copy()
    px.name = px.data.name = "Proxy"
    bpy.context.scene.collection.objects.link(px)
    px.vertex_groups.clear()
    for m in list(px.modifiers):
        px.modifiers.remove(m)
    dm = px.modifiers.new("Dec", "DECIMATE")
    dm.ratio = float(os.environ.get("PROXY_RATIO", "0.15"))
    activate(px)
    bpy.ops.object.modifier_apply(modifier=dm.name)
    Q, Fq = sr.mesh_arrays(px)
    print("PROXY verts", len(Q), "tris", len(Fq))
    Wp = vr.heat_weights(Q, Fq, segs).astype(np.float32)
    bpy.data.objects.remove(px, do_unlink=True)
    ok = Wp.sum(1) > 1e-4
    print("PROXY unweighted", int((~ok).sum()))
    Q, Wp = Q[ok], Wp[ok]
    P = mesh_co(ob)
    kd = cKDTree(Q)
    W = np.zeros((len(P), Wp.shape[1]), np.float32)
    for c0 in range(0, len(P), 50000):
        d, idx = kd.query(P[c0:c0 + 50000], k=6)
        w = 1.0 / (d + 0.004)
        w /= w.sum(1, keepdims=True)
        W[c0:c0 + 50000] = np.einsum("nk,nkb->nb", w.astype(np.float32), Wp[idx])
    return W


def skin(ob, arm, J, X):
    for b in arm.data.bones:
        b.use_deform = b.name in DEFORM
    segs, sgroups = segments(arm, X)
    names = list(dict.fromkeys(sgroups))
    col = {n: i for i, n in enumerate(names)}
    cache = os.environ.get("HEAT_CACHE")         # dev: reuse the heat solve between rule tweaks
    if cache and os.path.exists(cache):
        Ws = np.load(cache)
    else:
        Ws = proxy_heat(ob, segs)
        if cache:
            np.save(cache, Ws)
    W = np.zeros((Ws.shape[0], len(names)), np.float32)
    for si, g in enumerate(sgroups):
        W[:, col[g]] += Ws[:, si]
    del Ws
    P, F = sr.mesh_arrays(ob)
    z = P[:, 2]
    W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
    G = lambda pred: np.array([col[n] for n in names if pred(n)], int)
    i_arm = {s: G(lambda n, s=s: n in ARMS and n.endswith("_" + s)) for s in "lr"}
    i_leg = {s: G(lambda n, s=s: n in LEGS and n.endswith("_" + s)) for s in "lr"}
    i_wing = {s: np.array([col["wing_" + s]]) for s in "lr"}
    i_tail, i_skirt = G(lambda n: n.startswith("tail_")), G(lambda n: n.startswith("skirt_"))
    i_core = G(lambda n: n in DEFORM and n not in ARMS and n not in LEGS)

    # --- where each part may pull (the heat alone bleeds through the touching parts of the shell)
    fade = lambda d, r: np.clip((r - d) / 0.025, 0, 1).astype(np.float32)
    legd = {s: poly_dist(P, [J["thigh_" + s], J["calf_" + s], J["foot_" + s], J["ball_" + s]]) for s in "lr"}
    leg_r = np.interp(z, [0.0, 0.33, 0.48, 0.62, 0.85, 1.2], [0.058, 0.058, 0.085, 0.08, 0.10, 0.105])
    leg_in = {s: legd[s] < leg_r for s in "lr"}
    tail_d = poly_dist(P, X["tail"])
    # the overskirt: smoothed colour mask, outside the legs (pale knee plates are leg, painted stains cloth)
    cl = sw.smooth(cloth_mask(ob).astype(np.float32)[:, None], F, P, iters=6, factor=0.6)[:, 0]
    cloth = (cl > 0.4) & ~leg_in["l"] & ~leg_in["r"] & (tail_d > 0.05) & (z < 1.10) & (z > 0.10)
    up_d = {s: lr.seg_dist(P, J["upperarm_" + s], J["lowerarm_" + s])[0] for s in "lr"}
    lo_d = {s: np.minimum(lr.seg_dist(P, J["lowerarm_" + s], J["hand_" + s])[0],
                          lr.seg_dist(P, J["hand_" + s], J["hand_tip_" + s])[0]) for s in "lr"}
    arm_ok = {s: np.maximum.reduce([fade(up_d[s], 0.062), (z > J["upperarm_" + s][2] - 0.02) * fade(up_d[s], 0.11),
                                    fade(lo_d[s], 0.055)]) * ~cloth for s in "lr"}
    tail_ok = fade(tail_d, 0.06) * ~cloth
    any_arm = np.maximum(arm_ok["l"], arm_ok["r"])
    leg_ok = {s: (legd[s] < leg_r + 0.06) & ~cloth & (tail_ok < 0.5) for s in "lr"}
    wing_ok = {s: (~cloth & (tail_ok == 0) & (any_arm == 0) & ~leg_in["l"] & ~leg_in["r"] &
                   (P[:, 0] * (1 if s == "l" else -1) > 0.02) & (P[:, 1] > -0.12)).astype(np.float32) for s in "lr"}
    allow = np.ones_like(W)
    allow[:, i_skirt] = cloth[:, None]
    allow[:, i_tail] = tail_ok[:, None]
    for s in "lr":
        allow[:, i_arm[s]] = arm_ok[s][:, None]
        allow[:, i_leg[s]] = leg_ok[s][:, None]
        allow[:, i_wing[s]] = wing_ok[s][:, None]
    # inside the arm below the shoulder only that arm pulls (forearms hang by the waist)
    for s in "lr":
        core_arm = ((up_d[s] < 0.045) | (lo_d[s] < 0.045)) & (z < J["upperarm_" + s][2] - 0.08) & ~cloth
        keep_cols = np.zeros(W.shape[1], bool); keep_cols[i_arm[s]] = True
        allow[np.ix_(core_arm, ~keep_cols)] = 0
    # the overskirt, the tail and the wings never follow a limb
    for m, out in ((cloth, [i_arm["l"], i_arm["r"], i_leg["l"], i_leg["r"], i_wing["l"], i_wing["r"], i_tail]),
                   (tail_ok > 0.5, [i_arm["l"], i_arm["r"], i_leg["l"], i_leg["r"], i_wing["l"], i_wing["r"], i_skirt])):
        allow[np.ix_(m, np.concatenate(out))] = 0
    print("SKIN regions cloth", int(cloth.sum()), "tail", int((tail_ok > 0).sum()), "arm", int((any_arm > 0).sum()),
          "wing-ok", int((wing_ok["l"] + wing_ok["r"] > 0).sum()))
    seg_ab = [(np.asarray(a, float), np.asarray(b, float)) for a, b in segs]

    def nearest(rows):
        """soft nearest allowed segment for the given vertices."""
        D = np.stack([lr.seg_dist(P[rows], a, b)[0] for a, b in seg_ab], 1)
        D += (allow[np.ix_(rows, [col[g] for g in sgroups])] < 0.5) * 10.0
        Wf = np.exp(-(D - D.min(1, keepdims=True)) / 0.02)
        out = np.zeros((len(rows), len(names)), np.float32)
        for si, g in enumerate(sgroups):
            out[:, col[g]] += Wf[:, si]
        return out / out.sum(1, keepdims=True)

    def enforce(W):
        before = W.sum(1)
        W = W * allow
        lost = np.flatnonzero(W.sum(1) < 0.5 * before)
        if len(lost):
            for c0 in range(0, len(lost), 40000):
                r = lost[c0:c0 + 40000]
                W[r] = W[r] * 0.2 + nearest(r) * 0.8
        return W / np.maximum(W.sum(1, keepdims=True), 1e-9), len(lost)
    W, nl = enforce(W)
    print("SKIN re-assigned", nl)
    # tail: chain weights by the distance along the tail, the root blends into the pelvis
    tl = np.flatnonzero(tail_ok > 0)
    T = np.array(X["tail"])
    Dt = np.stack([lr.seg_dist(P[tl], T[i], T[i + 1])[0] for i in range(TAIL_N)], 1)
    Wt = np.exp(-(Dt - Dt.min(1, keepdims=True)) / 0.015)
    Wt /= Wt.sum(1, keepdims=True)
    Wn = np.zeros((len(tl), len(names)), np.float32)
    for i in range(TAIL_N):
        Wn[:, col["tail_%d" % i]] = Wt[:, i]
    r0 = np.clip(np.linalg.norm(P[tl] - T[0], axis=1) / 0.08, 0, 1)
    Wn *= r0[:, None]
    Wn[:, col["pelvis"]] += 1 - r0
    a_ = tail_ok[tl][:, None]
    W[tl] = W[tl] * (1 - a_) + Wn * a_
    # hips: above the hip joints the legs hand over to the pelvis (belly / lower back stay put)
    tz = (J["thigh_l"][2] + J["thigh_r"][2]) / 2
    keep = np.clip((tz + 0.09 - z) / 0.09, 0, 1)
    i_legs = np.concatenate([i_leg["l"], i_leg["r"]])
    lw = W[:, i_legs].sum(1)
    W[:, i_legs] *= keep[:, None]
    W[:, col["pelvis"]] += lw * (1 - keep)
    # head: rigid above the jaw, neck blend below (wing claws keep their own weights)
    hz = J["Head"][2]
    wingish = (W[:, i_wing["l"][0]] + W[:, i_wing["r"][0]]) > 0.5
    hd = np.flatnonzero((z > hz - 0.06) & (np.abs(P[:, 0]) < 0.2) & ~wingish & (any_arm == 0) &
                        (np.linalg.norm(P - np.array([0, J["Head"][1], hz + 0.08]), axis=1) < 0.24))
    hw = np.clip((z[hd] - (hz - 0.06)) / 0.08, 0, 1)
    W[hd] = 0
    W[hd, col["Head"]] = hw + (1 - hw) * 0.35
    W[hd, col["neck_01"]] = (1 - hw) * 0.65
    # wings: one rigid piece per side, blended into the back at the root only
    for s in "lr":
        g = col["wing_" + s]
        side = np.flatnonzero(W[:, g] > 0.5)
        root = np.array(X["wing_" + s]["spar"][0])
        t = np.clip((np.linalg.norm(P[side] - root, axis=1) - 0.05) / 0.10, 0, 1)
        Wm = W[side]
        rest = Wm.copy(); rest[:, g] = 0
        rest /= np.maximum(rest.sum(1, keepdims=True), 1e-9)
        wv = np.maximum(Wm[:, g], t)
        W[side] = rest * (1 - wv)[:, None]
        W[side, g] = wv
    # the source is one fused shell: thin "web" triangles join parts that only touch (overskirt and
    # thighs, hands and hips, inner arms and ribs, wing and tail). Parts that move on their own must not
    # share faces, or the webs stretch into sheets: those faces go and the weights are not smoothed
    # across them. Real joins: arm-chest at the shoulder, wing-back at the root, leg-hips at the hip,
    # tail-hips at the root, overskirt-hips at the belt.
    labs = ["hips", "upper", "arm_l", "arm_r", "leg_l", "leg_r", "skirt", "tail", "wing_l", "wing_r"]
    gof = {"hips": [col["pelvis"], col["spine_01"]], "upper": [i for i in i_core if names[i] not in ("pelvis", "spine_01")],
           "arm_l": i_arm["l"], "arm_r": i_arm["r"], "leg_l": i_leg["l"], "leg_r": i_leg["r"],
           "skirt": i_skirt, "tail": i_tail, "wing_l": i_wing["l"], "wing_r": i_wing["r"]}
    lab = np.stack([W[:, gof[k]].sum(1) for k in labs], 1).argmax(1)
    L = {n: i for i, n in enumerate(labs)}
    fc = P[F].mean(1)
    fz = fc[:, 2]
    joins = [("hips", "upper", np.ones(len(F), bool)),
             ("hips", "leg_l", fz > tz - 0.05), ("hips", "leg_r", fz > tz - 0.05),
             ("hips", "skirt", fz > 0.98),
             ("hips", "tail", np.linalg.norm(fc - T[0], axis=1) < 0.12),
             ("upper", "arm_l", fz > J["upperarm_l"][2] - 0.08), ("upper", "arm_r", fz > J["upperarm_r"][2] - 0.08)]
    for s in "lr":
        joins.append(("upper", "wing_" + s, np.linalg.norm(fc - np.array(X["wing_" + s]["spar"][0]), axis=1) < 0.18))
    web = np.zeros(len(F), bool)
    for k in range(3):
        a_, b_ = lab[F[:, k]], lab[F[:, (k + 1) % 3]]
        bad = a_ != b_
        for x, y, where in joins:
            pair = ((a_ == L[x]) & (b_ == L[y])) | ((a_ == L[y]) & (b_ == L[x]))
            bad &= ~(pair & where)
        web |= bad
    print("SKIN web faces", int(web.sum()), "of", len(F))
    W = sw.smooth(W, F[~web], P, iters=2, factor=0.5).astype(np.float32)
    W, _ = enforce(W)
    W = sw.limit(W, 4)
    print("SKIN groups", len(names))
    bpy.ops.object.select_all(action="DESELECT")
    activate(arm)
    ob.select_set(True)
    bpy.ops.object.parent_set(type="ARMATURE_NAME")
    sr.write_groups(ob, names, W)
    drop_faces(ob, F[web])
    return names


def drop_faces(ob, tris):
    """remove the web triangles (and vertices left without a face); groups stay on their vertices."""
    if not len(tris):
        return
    key = set(map(tuple, np.sort(tris, 1).tolist()))
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.faces.ensure_lookup_table()
    gone = [f for f in bm.faces if len(f.verts) == 3 and tuple(sorted(v.index for v in f.verts)) in key]
    bmesh.ops.delete(bm, geom=gone, context="FACES_ONLY")
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(ob.data)
    bm.free()
    print("WEB removed faces", len(gone), "loose verts", len(loose))


def extra_bones(arm, X):
    """wings, tail and overskirt chains (after the clips: the clips never key them)."""
    activate(arm)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    made = []
    for s in "lr":
        sp = X["wing_" + s]["spar"]
        b = eb.new("wing_" + s)
        b.head, b.tail = Vector(sp[0]), Vector(sp[-1])
        b.roll = 0.0
        b.parent = eb["spine_03"]
        made.append(b.name)
    T = [Vector(p) for p in X["tail"]]
    T.append(T[-1] + (T[-1] - T[-2]).normalized() * 0.06)
    parent = eb["pelvis"]
    for i in range(TAIL_N + 1):
        b = eb.new("tail_%d" % i)
        b.head, b.tail = T[i], T[i + 1]
        b.roll = 0.0
        b.parent = parent
        b.use_connect = i > 0
        parent = b
        made.append(b.name)
    for k in sorted(X):
        if not k.startswith("skirt_"):
            continue
        pl = [Vector(p) for p in X[k]]
        parent = eb["pelvis"]
        for j in range(4):
            b = eb.new("%s_%d" % (k, j))
            b.head, b.tail = pl[j], pl[j + 1]
            b.roll = 0.0
            b.parent = parent
            b.use_connect = j > 0
            parent = b
            made.append(b.name)
    bpy.ops.object.mode_set(mode="OBJECT")
    for n in made:
        arm.data.bones[n].use_deform = not (n == "tail_%d" % TAIL_N or n.endswith("_3") and n.startswith("skirt_"))
    print("EXTRA bones", len(made))


def main():
    reset()
    raw = json.load(open(JOINTS))
    J = {k: v for k, v in raw.items() if not k.startswith("_")}
    X = raw["_chains"]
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
    ob = load_demon()
    arm = sr.build_armature(ual, J)
    skin(ob, arm, J, X)
    sr.compute_href(arm, ual)
    lr.straighten_arms(arm, ob)
    if os.environ.get("RIG_ONLY"):
        extra_bones(arm, X)
        bpy.data.objects.remove(ual, do_unlink=True)
        bpy.ops.wm.save_as_mainfile(filepath=os.environ["RIG_ONLY"], compress=True)
        return
    clips = lr.retarget(arm, ual, acts)
    sr.nla_tracks(arm, clips)
    os.makedirs(GAME_OUT, exist_ok=True)
    ap = os.path.join(GAME_OUT, "demon_anims.glb")
    vr.export(ap, [arm], anims=True)
    arm.animation_data.action = None
    extra_bones(arm, X)
    bpy.data.objects.remove(ual, do_unlink=True)
    mp = os.path.join(GAME_OUT, "demon.glb")
    vr.export(mp, [ob, arm], anims=False)
    print("WROTE", mp, round(os.path.getsize(mp) / 1e6, 2), "MB;", ap, round(os.path.getsize(ap) / 1e6, 2), "MB; tris", sr.tris(ob))
    if os.environ.get("DEMON_BLEND"):
        bpy.ops.wm.save_as_mainfile(filepath=os.environ["DEMON_BLEND"], compress=True)


if __name__ == "__main__":
    main()
