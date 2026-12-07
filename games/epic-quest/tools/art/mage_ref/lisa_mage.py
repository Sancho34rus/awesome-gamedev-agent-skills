"""Lisa as a mage: four outfits on the rigged Vampire Hunter Lisa (hunter_female).

Every outfit keeps her body, face, hair, rig and the 13 clips and adds
  * a recoloured copy of her colour map (cape, tabard, leather, metal),
    face and hair texels protected,
  * a skinned, panelled mage robe (front / left / right panels, the cape stays
    on the back) with its own painted texture and glowing runes (emission),
  * headgear rigidly on the Head bone (wizard hat, flame circlet, ice tiara,
    leaf crown).

Outfits: arcane (violet / gold), fire (crimson / black / gold), frost (ice blue /
silver), nature (green / bronze).  Output:
  art_src/characters/hunter_female/mage/<outfit>/lisa_mage_<outfit>_LOD0..2.glb

Run (from games/epic-quest, after lisa_rig.py has written its .blend):
  LD_LIBRARY_PATH=/home/user/tools/xstubs python3 tools/art/mage_ref/lisa_mage.py > /tmp/lm.log 2>&1
env: OUTFITS=arcane,fire  (default all), LISA_BLEND=<lisa_rig.blend>, NO_LOD=1 (LOD0 only),
     GAME_OUT=<dir>: also write the game copies (LOD0, no clips, 2048 maps) + lisa_anims.glb (all clips of the blend)
     SKIRT_BONES=1: spring-bone chains in the overskirt tails + cape reskinned to them (game copies; art_src keeps thigh skinning)
     GAME_ONLY=1: only the game copies, NO_ANIMS=1: keep the existing lisa_anims.glb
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

from common import GAME, activate  # noqa: E402
import seraphine_rig as sr  # noqa: E402
import seraphine_weights as sw  # noqa: E402

LISA_BLEND = os.environ.get("LISA_BLEND", "/home/user/work/ser/v9/lisa/lisa_rig.blend")
BASE_GLB = os.path.join(GAME, "art_src", "characters", "hunter_female", "glb", "hunter_female_LOD0.glb")
OUT = os.path.join(GAME, "art_src", "characters", "hunter_female", "mage")
LODS = [(0, 1.0, 2048), (1, 0.45, 1024), (2, 0.18, 512)]

OUTFITS = {
    "arcane": dict(ru="Архимаг арканы", primary=(0.30, 0.13, 0.58), dark=(0.09, 0.05, 0.20), leather=(0.16, 0.10, 0.26),
                   metal=(1.00, 0.80, 0.45), trim=(0.98, 0.78, 0.36), glow=(0.78, 0.42, 1.00), sash=(0.55, 0.12, 0.42),
                   head="wizard_hat"),
    "fire": dict(ru="Пиромант", primary=(0.60, 0.07, 0.04), dark=(0.07, 0.04, 0.04), leather=(0.12, 0.07, 0.06),
                 metal=(1.00, 0.66, 0.30), trim=(1.00, 0.68, 0.22), glow=(1.00, 0.55, 0.00), sash=(0.10, 0.05, 0.04), glow_strength=0.65, glow_base=(0.16, 0.05, 0.0),
                 head=None),
    "frost": dict(ru="Ледяная чародейка", primary=(0.62, 0.80, 0.98), dark=(0.12, 0.20, 0.36), leather=(0.20, 0.28, 0.42),
                  metal=(0.86, 0.93, 1.00), trim=(0.92, 0.96, 1.00), glow=(0.35, 0.88, 1.00), sash=(0.16, 0.30, 0.55),
                  head=None),
    "nature": dict(ru="Друид", primary=(0.17, 0.42, 0.18), dark=(0.10, 0.08, 0.05), leather=(0.22, 0.15, 0.08),
                   metal=(0.85, 0.62, 0.34), trim=(0.88, 0.70, 0.34), glow=(0.55, 1.00, 0.30), sash=(0.38, 0.24, 0.10),
                   head=None),
}

Z_TOP = 1.0


# ------------------------------------------------------------------ helpers
def rgb_to_hsv(a):
    mx = a.max(-1); mn = a.min(-1); d = np.maximum(mx - mn, 1e-6)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    s = np.where(mx > 1e-6, (mx - mn) / np.maximum(mx, 1e-6), 0)
    return h, s, mx


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mat_flat(name, col, metal=0.0, rough=0.6, emit=None, strength=1.0):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    col = tuple(c ** 2.2 for c in col)          # palette is sRGB, factors are linear
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if emit is not None:
        b.inputs["Emission Color"].default_value = (*(c ** 2.2 for c in emit), 1)
        b.inputs["Emission Strength"].default_value = strength
    return m


def weights(ob):
    names = [g.name for g in ob.vertex_groups]
    W = np.zeros((len(ob.data.vertices), len(names)))
    for v in ob.data.vertices:
        for g in v.groups:
            W[v.index, g.group] = g.weight
    return names, W


def new_mesh_obj(name, verts, faces, uvs=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], [tuple(f) for f in faces])
    me.validate(verbose=False)
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    if uvs is not None:
        ul = me.uv_layers.new(name="UVMap")
        for li, l in enumerate(me.loops):
            ul.data[li].uv = uvs[l.vertex_index]
    for p in me.polygons:
        p.use_smooth = True
    return ob


def apply_mods(ob):
    activate(ob)
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


# ------------------------------------------------------------------ texture recolour
def protect_mask(ob, size):
    """texels of faces that ride on the head (face + hair): never recoloured."""
    from PIL import Image, ImageDraw, ImageFilter
    names, W = weights(ob)
    hw = W[:, names.index("Head")] + W[:, names.index("neck_01")] * 0.0
    P = np.array([v.co[:] for v in ob.data.vertices])
    me = ob.data
    uv = me.uv_layers.active.data
    im = Image.new("L", (size, size), 0)
    dr = ImageDraw.Draw(im)
    for p in me.polygons:
        vi = list(p.vertices)
        if hw[vi].mean() < 0.6 or P[vi, 2].mean() < 1.5:
            continue
        pts = [(uv[li].uv[0] * size, (1 - uv[li].uv[1]) * size) for li in p.loop_indices]
        dr.polygon(pts, fill=255)
    im = im.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.5))
    return np.asarray(im).astype(np.float32) / 255.0


def recolour(base, prot, o):
    a = base.astype(np.float32) / 255.0
    h, s, v = rgb_to_hsv(a)
    lum = (a * np.array([0.2126, 0.7152, 0.0722], np.float32)).sum(-1)
    P, D, L, M = (np.array(o[k], np.float32) for k in ("primary", "dark", "leather", "metal"))
    # class weights (soft)
    red = smooth(s, 0.38, 0.55) * np.maximum(smooth(-np.minimum(h, 360 - h), -22, -10), 0) * smooth(v, 0.10, 0.2)
    skin = smooth(s, 0.2, 0.28) * (1 - smooth(s, 0.6, 0.7)) * smooth(h, 6, 12) * (1 - smooth(h, 32, 38)) * smooth(v, 0.4, 0.5)
    gold = smooth(h, 34, 40) * (1 - smooth(h, 58, 64)) * smooth(s, 0.4, 0.5) * smooth(v, 0.45, 0.55)
    metal = (1 - smooth(s, 0.22, 0.34)) * smooth(v, 0.34, 0.46) * (1 - skin)
    keep = np.clip(skin + gold, 0, 1)
    rest = np.clip(1 - red - metal - keep, 0, 1)
    out = a.copy()
    # red cloth -> primary colour, the painted value structure kept
    shade = np.clip(v / 0.55, 0, 1.8)[..., None]
    c_red = np.clip(P * shade, 0, 1)
    # metal -> tinted metal
    c_met = np.clip(M * (0.25 + lum[..., None] * 1.05), 0, 1)
    # dark cloth / leather / browns -> robe dark + leather
    tone = np.clip(lum / 0.18, 0, 2.2)[..., None]
    c_dark = np.clip(D * tone * (1 - smooth(s, 0.35, 0.7))[..., None] + L * tone * smooth(s, 0.35, 0.7)[..., None], 0, 1)
    c_dark = c_dark * 0.75 + a * 0.25
    out = out * keep[..., None] + c_red * red[..., None] + c_met * metal[..., None] + c_dark * rest[..., None]
    out = out / np.maximum(keep + red + metal + rest, 1e-4)[..., None]
    pr = prot[..., None]
    out = a * pr + out * (1 - pr)
    return (np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8)


def robe_textures(o, size=2048, seed=1):
    """painted overskirt colour + emission + tangent-space normal maps.
    u runs around the wrap (0 = front-left edge, 0.5 = centre back, 1 = front-right edge),
    v from the waistband (0) to the hem (1)."""
    from PIL import Image, ImageDraw, ImageFilter
    rng = np.random.default_rng(seed)
    u = np.linspace(0, 1, size)[None, :].repeat(size, 0)
    v = np.linspace(0, 1, size)[:, None].repeat(size, 1)
    P = np.array(o["primary"]); T = np.array(o["trim"]); D = np.array(o["dark"]); G = np.array(o["glow"])
    # soft cloth: slight vertical streaks + darker towards the hem and the inner edges
    f = np.zeros_like(u)
    for k in range(4):
        fr = rng.uniform(18, 40); ph = rng.uniform(0, 6.28)
        f += np.sin(u * fr * 6.28 + ph) * rng.uniform(0.2, 0.6)
    f /= 2.5
    shade = 0.92 + 0.05 * f - 0.18 * v ** 1.6
    col = P[None, None, :] * shade[..., None] * 0.86
    # lining band above the hem in the dark colour, framed by thin gold piping
    band = smooth(v, 0.905, 0.91) * (1 - smooth(v, 0.968, 0.972))
    col = col * (1 - band[..., None]) + (D * 1.25 + P * 0.25)[None, None, :] * band[..., None]
    pipe = (smooth(v, 0.897, 0.901) * (1 - smooth(v, 0.906, 0.91))) + smooth(v, 0.976, 0.98)
    edge = np.minimum(u, 1 - u)
    pipe = np.clip(pipe + (1 - smooth(edge, 0.006, 0.009)), 0, 1)
    col = col * (1 - pipe[..., None]) + T[None, None, :] * 0.95 * pipe[..., None]
    # waistband
    wb = 1 - smooth(v, 0.045, 0.05)
    col = col * (1 - wb[..., None]) + (D * 1.4)[None, None, :] * wb[..., None]
    wl = smooth(v, 0.05, 0.053) * (1 - smooth(v, 0.06, 0.063))
    col = col * (1 - wl[..., None]) + T[None, None, :] * wl[..., None]
    img = Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8))
    emi = Image.new("RGB", (size, size), (0, 0, 0))
    dc = ImageDraw.Draw(img); de = ImageDraw.Draw(emi)
    gl = tuple(int(c * 255) for c in G)
    em = tuple(int(c * 255) for c in np.clip(T * 0.9, 0, 1))
    # a thin running vine / wave embroidered inside the dark band, glowing faintly
    y0, y1 = 0.912 * size, 0.966 * size
    cy, amp = (y0 + y1) / 2, (y1 - y0) * 0.30
    pts = [(x, cy + amp * math.sin(x / size * 2 * math.pi * 26)) for x in range(0, size + 1, 2)]
    k2 = size / 1024.0
    dc.line(pts, fill=em, width=int(3 * k2)); de.line(pts, fill=gl, width=int(2 * k2))
    for i in range(52):
        x = (i + 0.25) / 52 * size
        yy = cy + amp * math.sin(x / size * 2 * math.pi * 26)
        d = -1 if i % 2 else 1
        rr = 3 * k2
        for dr, w, wd in ((dc, em, int(2 * k2)), (de, gl, int(1 * k2))):
            dr.ellipse([x - rr, yy + d * amp * 0.9 - rr, x + rr, yy + d * amp * 0.9 + rr], outline=w, width=wd)
    # one small faint sigil low on each tail, near the back slit
    cx, cyy, R = int(0.80 * size), int(0.72 * size), int(0.075 * size)
    for d, w, wd in ((dc, tuple(int(c * 255 * 0.62) for c in P), int(4 * k2)), (de, tuple(int(c * 150) for c in G), int(2 * k2))):
        d.ellipse([cx - R, cyy - R, cx + R, cyy + R], outline=w, width=wd)
        for rot in (0, math.pi / 4):
            sq = [(cx + R * 0.72 * math.cos(q + rot), cyy + R * 0.72 * math.sin(q + rot)) for q in np.linspace(0, 2 * math.pi, 5)]
            d.line(sq, fill=w, width=wd)
    img = img.filter(ImageFilter.SMOOTH)
    emi = emi.filter(ImageFilter.GaussianBlur(1.0 * k2))
    # normal map: fine twill weave + the streaks + raised piping / embroidery
    weave = 0.5 * np.sin(u * size * 0.9 + v * size * 0.9) * np.sin(u * size * 0.9 - v * size * 0.9)
    emb = np.asarray(emi.convert("L"), np.float32) / 255.0
    h = 0.35 * weave + 1.4 * f + 6.0 * pipe + 3.0 * band * 0.3 + 4.0 * emb
    h = np.asarray(Image.fromarray(np.clip(h * 20 + 128, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8 * k2)), np.float32) / 20.0
    gy, gx = np.gradient(h)
    st = 0.9
    n = np.dstack([-gx * st, gy * st, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    nrm = Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8))
    return img, emi, nrm


# ------------------------------------------------------------------ robe
def robe_profile(P, W, names):
    hand = sum(W[:, names.index(b)] for b in ("hand_l", "hand_r", "lowerarm_l", "lowerarm_r", "upperarm_l", "upperarm_r"))
    head = W[:, names.index("Head")]
    body = (hand < 0.25) & (head < 0.5) & (P[:, 2] < Z_TOP + 0.08)
    Q = P[body]
    A = np.degrees(np.arctan2(Q[:, 1], Q[:, 0]))
    R = np.hypot(Q[:, 0], Q[:, 1])
    return Q, A, R


# open overskirt: angle 0 = her left (+X), -90 = front (-Y), 90 = back.  Two tails: each wraps from a front hip
# towards the centre back; a split runs down the back from the waist and widens to the hem, so the dark
# tip of her cape hangs between the two tails.  The front stays open and the opening widens towards the hem.
WRAP_TOP = (-64.0, 244.0)
WRAP_HEM = (-30.0, 210.0)
SLIT_TOP, SLIT_HALF = 6.0, 30.0     # half opening of the back split at the waist and at the hem (degrees)


def hem_z(ang):
    c = math.cos(math.radians(ang - 90.0))         # 1 at the back, -1 at the front
    return 0.15 + 0.36 * ((1.0 - c) / 2.0) ** 1.6   # ankles at the back, above the knee at the front edges


# Spring-bone tails (game copies): every tail carries SKIRT_CHAINS bone chains running from the waist to the
# hem along constant-u grid lines, parented to the pelvis.  The game simulates them (SpringBoneSimulator3D with
# capsule colliders on the legs, scripts/player/skirt_physics.gd), so the tails swing and get pushed by the legs
# instead of being glued to the thighs.  Chain c of side S: skirt_<S><c>_0.._2 carry the cloth, _3 is an unweighted
# tip that only gives the simulator the end point.
SKIRT_BONES = bool(os.environ.get("SKIRT_BONES"))
SKIRT_CHAINS = 4
SKIRT_ROWS = (0, 10, 19, 29)          # grid rows of the joints (nz = 30)


def skirt_chains(arm, names, verts, na, nz):
    V = np.array(verts)
    per_side = (na + 1) * nz
    cols = [int(round(x)) for x in np.linspace(2, na - 2, SKIRT_CHAINS)]
    activate(arm)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    pelvis = eb["pelvis"]
    new = []
    for si, side in enumerate("LR"):
        for c, ci in enumerate(cols):
            pts = [Vector(V[si * per_side + ci * nz + r]) for r in SKIRT_ROWS]
            pts.append(pts[-1] + (pts[-1] - pts[-2]).normalized() * 0.06)
            parent = pelvis
            for j in range(4):
                b = eb.new("skirt_%s%d_%d" % (side, c, j))
                b.head, b.tail = pts[j], pts[j + 1]
                b.roll = 0.0
                b.parent = parent
                b.use_connect = j > 0
                b.use_deform = j < 3
                parent = b
                new.append(b.name)
    bpy.ops.object.mode_set(mode="OBJECT")
    bones = list(names) + new
    W = np.zeros((len(verts), len(bones)))
    rows = np.array(SKIRT_ROWS, float)
    for si, side in enumerate("LR"):
        for i in range(na + 1):
            # across the tail: linear between the two nearest chains
            if i <= cols[0]:
                ca, cb, b = 0, 0, 0.0
            elif i >= cols[-1]:
                ca, cb, b = SKIRT_CHAINS - 1, SKIRT_CHAINS - 1, 0.0
            else:
                ca = max(c for c in range(SKIRT_CHAINS) if cols[c] <= i)
                cb = min(ca + 1, SKIRT_CHAINS - 1)
                b = (i - cols[ca]) / max(1, cols[cb] - cols[ca])
            for k in range(nz):
                # down the tail: hat functions centred on the three segments
                s = np.interp(k, rows, [0, 1, 2, 3])
                j = int(np.clip(math.floor(s - 0.5), 0, 1))
                f = float(np.clip(s - 0.5 - j, 0.0, 1.0))
                vi = si * per_side + i * nz + k
                for cc, wa in ((ca, 1 - b), (cb, b)):
                    for jj, wb in ((j, 1 - f), (j + 1, f)):
                        if wa * wb > 0:
                            W[vi, bones.index("skirt_%s%d_%d" % (side, cc, jj))] += wa * wb
    return bones, W


# Her cape (UV islands of the original mesh: back, inner side and the side panels) hangs under the overskirt
# tails.  With SKIRT_BONES its lower part is skinned to the same spring chains as the tail cloth right over it
# (inverse-distance blend of the nearest robe grid vertices in angle / height), so it swings with the tails,
# never pokes through them, and the tip in the back slit blends between the left and right tails.
CAPE_ISLANDS = {40: 399, 41: 860, 48: 484, 54: 433, 55: 382, 128: 408, 129: 361, 267: 266}   # island -> vertex count
CAPE_TOP, CAPE_FULL = 1.02, 0.90      # original skinning above CAPE_TOP, fully on the chains below CAPE_FULL


def uv_islands(ob):
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.faces.ensure_lookup_table()
    uv = bm.loops.layers.uv.active

    def key(lp):
        return (round(lp[uv].uv.x, 5), round(lp[uv].uv.y, 5))
    comp = -np.ones(len(bm.faces), int)
    c = 0
    for f0 in bm.faces:
        if comp[f0.index] >= 0:
            continue
        st = [f0]
        comp[f0.index] = c
        while st:
            f = st.pop()
            for lp in f.loops:
                for lf in lp.edge.link_loops:
                    g = lf.face
                    if comp[g.index] >= 0:
                        continue
                    a1, a2, b1, b2 = key(lp), key(lp.link_loop_next), key(lf), key(lf.link_loop_next)
                    if (a1 == b2 and a2 == b1) or (a1 == b1 and a2 == b2):
                        comp[g.index] = c
                        st.append(g)
        c += 1
    isl = {}
    for f in bm.faces:
        isl.setdefault(int(comp[f.index]), set()).update(v.index for v in f.verts)
    bm.free()
    return isl


def cape_follow(lisa, names, W, bones, verts, Wr):
    isl = uv_islands(lisa)
    cape = set()
    for k, n in CAPE_ISLANDS.items():
        assert len(isl.get(k, ())) == n, "cape island %d changed (%d verts)" % (k, len(isl.get(k, ())))
        cape |= isl[k]
    P = np.array([v.co[:] for v in lisa.data.vertices])
    idx = np.array(sorted(i for i in cape if P[i, 2] < CAPE_TOP))
    G = np.array(verts)
    ga, gz = np.arctan2(G[:, 1], G[:, 0]), G[:, 2]
    ca, cz = np.arctan2(P[idx, 1], P[idx, 0]), P[idx, 2]
    da = np.abs(((ca[:, None] - ga[None, :]) + np.pi) % (2 * np.pi) - np.pi) * 0.2
    d2 = da ** 2 + (cz[:, None] - gz[None, :]) ** 2
    near = np.argsort(d2, axis=1)[:, :8]
    wn = 1.0 / (np.take_along_axis(d2, near, 1) + 1e-5)
    wn /= wn.sum(1, keepdims=True)
    Wc = np.einsum("nk,nkb->nb", wn, Wr[near])
    Wl = np.zeros((len(P), len(bones)))
    Wl[:, :len(names)] = W
    f = np.array([smooth(CAPE_TOP - z, 0.0, CAPE_TOP - CAPE_FULL) for z in cz])[:, None]
    Wl[idx] = (1 - f) * Wl[idx] + f * Wc
    Wl[idx] = sw.limit(Wl[idx], 4)
    sr.write_groups(lisa, bones, Wl)
    print("CAPE %d verts follow the skirt chains" % len(idx), flush=True)


def build_robe(lisa, arm, o):
    names, W = weights(lisa)
    P = np.array([v.co[:] for v in lisa.data.vertices])
    Q, A, R = robe_profile(P, W, names)
    na, nz = 52, 30
    verts, faces, uvs, info = [], [], [], []
    for side in ("L", "R"):
        AN = np.zeros((na + 1, nz)); ZS = np.zeros((na + 1, nz)); grid = np.zeros((na + 1, nz))
        T = np.zeros((na + 1, nz))
        for k in range(nz):
            t = k / (nz - 1)
            e = smooth(t, 0.0, 1.0) ** 1.2
            g = SLIT_TOP + (SLIT_HALF - SLIT_TOP) * t ** 0.9
            if side == "L":
                lo = WRAP_TOP[0] + (WRAP_HEM[0] - WRAP_TOP[0]) * e; hi = 90.0 - g
            else:
                hi = WRAP_TOP[1] + (WRAP_HEM[1] - WRAP_TOP[1]) * e; lo = 90.0 + g
            AN[:, k] = np.linspace(lo, hi, na + 1) if side == "L" else np.linspace(hi, lo, na + 1)
            T[:, k] = t
        for i in range(na + 1):
            for k in range(nz):
                t = k / (nz - 1)
                ang = AN[i, k]
                ZS[i, k] = Z_TOP + (hem_z(ang) - Z_TOP) * t
                m = (np.abs(((A - ang + 180) % 360) - 180) < 8) & (np.abs(Q[:, 2] - ZS[i, k]) < 0.035)
                grid[i, k] = R[m].max() if m.any() else 0.0
        grid = np.maximum.accumulate(grid, axis=1)
        for _ in range(4):
            grid[1:-1] = (grid[:-2] + grid[1:-1] * 2 + grid[2:]) / 4
        # snug at the hips, flaring towards the hem
        grid = grid + 0.012 + 0.075 * T ** 1.4 + (0.004 if side == "R" else 0.0)
        fold = np.sin(np.radians(AN) * 13.0) * 0.6 + np.sin(np.radians(AN) * 7.0 + 1.3) * 0.4
        grid = grid * (1 + 0.09 * smooth(T, 0.12, 1.0) ** 1.3 * fold)
        ZS = ZS + 0.012 * T ** 2 * np.sin(np.radians(AN) * 13.0 + 0.8)
        grid[:, 0] = np.maximum(grid[:, 0] - 0.006, 0.1)
        base = len(verts)
        for i in range(na + 1):
            for k in range(nz):
                r = grid[i, k]; ang = AN[i, k]
                verts.append((r * math.cos(math.radians(ang)), r * math.sin(math.radians(ang)), ZS[i, k]))
                uvs.append((i / na, 1 - k / (nz - 1)))      # u = 0 at the front edge, 1 at the back slit
                info.append((side, ang, k / (nz - 1)))
        for i in range(na):
            for k in range(nz - 1):
                a_ = base + i * nz + k
                b_ = base + (i + 1) * nz + k
                faces.append((a_, a_ + 1, b_ + 1, b_) if side == "L" else (a_, b_, b_ + 1, a_ + 1))
    ob = new_mesh_obj("Robe", verts, faces, uvs)
    if SKIRT_BONES:
        bones, Wr = skirt_chains(arm, names, verts, na, nz)
        cape_follow(lisa, names, W, bones, verts, Wr)
    else:
        # skin: the waistband rides on the pelvis, lower down each tail follows its own thigh
        bones = names
        Wr = np.zeros((len(verts), len(bones)))
        ip, il, ir = bones.index("pelvis"), bones.index("thigh_l"), bones.index("thigh_r")
        for vi, (side, ang, t) in enumerate(info):
            k = 0.66 * smooth(t, 0.04, 0.85)
            Wr[vi, ip] = 1 - k
            Wr[vi, il if side == "L" else ir] = k
    sr.write_groups(ob, bones, Wr)
    sol = ob.modifiers.new("Sol", "SOLIDIFY")
    sol.thickness = 0.007
    sol.offset = -1
    sol.use_rim = True
    apply_mods(ob)
    col, emi, nrm = robe_textures(o)
    return ob, col, emi, nrm


# ------------------------------------------------------------------ headgear
def head_profile(lisa):
    names, W = weights(lisa)
    P = np.array([v.co[:] for v in lisa.data.vertices])
    m = W[:, names.index("Head")] > 0.5
    return P[m]


def ring_radius(H, z, ang, tol=0.02):
    A = np.degrees(np.arctan2(H[:, 1], H[:, 0]))
    m = (np.abs(((A - ang + 180) % 360) - 180) < 12) & (np.abs(H[:, 2] - z) < tol)
    return np.hypot(H[m, 0], H[m, 1]).max() if m.any() else 0.08


def tube(path, radii, segs=10, close_ends=True):
    """verts/faces for a tube along `path` (N x 3) with radius per point (parallel-transport frames)."""
    path = np.asarray(path, float)
    V, F = [], []
    n = len(path)
    a = None
    for i in range(n):
        t = path[min(i + 1, n - 1)] - path[max(i - 1, 0)]
        t /= np.linalg.norm(t) + 1e-9
        if a is None:
            up = np.array([0, 0, 1.0]) if abs(t[2]) < 0.9 else np.array([1.0, 0, 0])
            a = np.cross(t, up)
        else:
            a = a - t * np.dot(a, t)
        a /= np.linalg.norm(a) + 1e-12
        b = np.cross(t, a)
        for s in range(segs):
            th = 2 * math.pi * s / segs
            V.append(path[i] + radii[i] * (math.cos(th) * a + math.sin(th) * b))
    for i in range(n - 1):
        for s in range(segs):
            F.append((i * segs + s, i * segs + (s + 1) % segs, (i + 1) * segs + (s + 1) % segs, (i + 1) * segs + s))
    if close_ends:
        c0 = len(V); V.append(path[0]); c1 = len(V); V.append(path[-1])
        for s in range(segs):
            F.append((c0, (s + 1) % segs, s))
            F.append((c1, (n - 1) * segs + s, (n - 1) * segs + (s + 1) % segs))
    return V, F


class Builder:
    """collects parts (verts, faces, material) into one object."""

    def __init__(self, name):
        self.name = name
        self.parts = []

    def add(self, V, F, mat, flat=False):
        self.parts.append((np.asarray(V, float), F, mat, flat))

    def build(self):
        V, F, mats, fm, fl = [], [], [], [], []
        for pv, pf, m, flat in self.parts:
            if m not in mats:
                mats.append(m)
            off = len(V)
            V.extend(pv.tolist())
            for f in pf:
                F.append(tuple(i + off for i in f))
                fm.append(mats.index(m))
                fl.append(flat)
        ob = new_mesh_obj(self.name, V, F)
        for m in mats:
            ob.data.materials.append(m)
        for p, mi, flat in zip(ob.data.polygons, fm, fl):
            p.material_index = mi
            p.use_smooth = not flat
        ob.data.uv_layers.new(name="UVMap")
        return ob


def crystal(c, axis, length, r, sides=6, tip2=0.35):
    """elongated bipyramid crystal from c along axis."""
    axis = np.asarray(axis, float); axis /= np.linalg.norm(axis)
    up = np.array([0, 0, 1.0]) if abs(axis[2]) < 0.9 else np.array([1.0, 0, 0])
    a = np.cross(axis, up); a /= np.linalg.norm(a); b = np.cross(axis, a)
    c = np.asarray(c, float)
    V = [c - axis * length * tip2 * 0.5]
    for k, hh in enumerate((0.0, 0.62)):
        for s in range(sides):
            th = 2 * math.pi * s / sides + k * 0.0
            V.append(c + axis * length * hh + r * (math.cos(th) * a + math.sin(th) * b) * (1 - 0.12 * k))
    V.append(c + axis * length)
    F = []
    for s in range(sides):
        s1 = (s + 1) % sides
        F.append((0, 1 + s1, 1 + s))
        F.append((1 + s, 1 + s1, 1 + sides + s1, 1 + sides + s))
        F.append((1 + sides + s, 1 + sides + s1, 2 * sides + 1))
    return V, F


def leaf(c, d, length, width):
    d = np.asarray(d, float); d /= np.linalg.norm(d)
    side = np.cross(d, [0, 0, 1.0])
    if np.linalg.norm(side) < 1e-3:
        side = np.array([1.0, 0, 0])
    side /= np.linalg.norm(side)
    nrm = np.cross(side, d)
    c = np.asarray(c, float)
    V = [c]
    for t in (0.25, 0.5, 0.75):
        w = width * math.sin(math.pi * t) * (1.1 - t * 0.3)
        bend = nrm * 0.25 * width * t * t
        V.append(c + d * length * t + side * w + bend)
        V.append(c + d * length * t - side * w + bend)
    V.append(c + d * length + nrm * 0.3 * width)
    F = [(0, 1, 2), (1, 3, 4, 2), (3, 5, 6, 4), (5, 7, 6)]
    # double sided: a back copy of the vertices, nudged along the normal
    n = len(V)
    V += [v - nrm * 0.0015 for v in V]
    F += [tuple(i + n for i in reversed(f)) for f in F]
    return V, F


def headgear(lisa, o, key):
    H = head_profile(lisa)
    top = H[:, 2].max()
    T = mat_flat("M_%s_trim" % key, o["trim"], metal=0.55, rough=0.35)
    G = mat_flat("M_%s_glow" % key, o.get("glow_base", tuple(c * 0.7 for c in o["glow"])), rough=0.2, emit=o["glow"],
                 strength=o.get("glow_strength", 1.5))
    kind = o["head"]
    if kind is None:
        return None
    B = Builder("Headgear_" + key)
    if kind == "wizard_hat":
        C = mat_flat("M_%s_hat" % key, tuple(c * 0.85 for c in o["primary"]), rough=0.75)
        # base height: the cone must clear the hair everywhere above the brim
        zb = top - 0.12
        rb = max(ring_radius(H, zb, a, 0.025) for a in range(-180, 180, 20)) + 0.012
        h = 0.46
        nring, segs = 22, 28
        ring_pts = []
        for i in range(nring + 1):
            t = i / nring
            r = rb * (1 - t) ** 1.05 + 0.004
            off_y = 0.20 * t ** 2.6           # tip bends back
            off_z = h * t - 0.06 * t ** 3
            ring_pts.append((r, off_y, zb + off_z))
        for r, oy, z in ring_pts:
            pass
        V, F = [], []
        for i, (r, oy, z) in enumerate(ring_pts):
            for s in range(segs):
                th = 2 * math.pi * s / segs
                wob = 1 + 0.03 * math.sin(th * 3 + i * 0.7)
                V.append((r * wob * math.cos(th), oy + r * wob * math.sin(th), z))
        for i in range(nring):
            for s in range(segs):
                F.append((i * segs + s, i * segs + (s + 1) % segs, (i + 1) * segs + (s + 1) % segs, (i + 1) * segs + s))
        B.add(V, F, C)
        # brim (a wavy, slightly drooping ring, 2-sided via a thin wall)
        V, F = [], []
        rin, rout = rb - 0.005, rb + 0.17
        rings = [(rin, 0.0), (rin + 0.05, -0.006), (rin + 0.11, -0.018), (rout, -0.04)]
        for j, (r, dzz) in enumerate(rings):
            for s in range(segs * 2):
                th = 2 * math.pi * s / (segs * 2)
                wave = 0.012 * math.sin(th * 5) * (j / 3)
                front = -math.sin(th)       # 1 at the front (-Y)
                V.append((r * math.cos(th), r * math.sin(th), zb + dzz + wave + 0.02 * front * (j / 3)))
        n2 = segs * 2
        top_n = len(V)
        for j, (r, dzz) in enumerate(rings):
            for s in range(n2):
                x, y, z = V[j * n2 + s]
                V.append((x, y, z - 0.012))
        for j in range(len(rings) - 1):
            for s in range(n2):
                a, b = j * n2 + s, j * n2 + (s + 1) % n2
                F.append((a, b, b + n2, a + n2))
                F.append((top_n + a + n2, top_n + b + n2, top_n + b, top_n + a))
        jo = (len(rings) - 1) * n2
        for s in range(n2):
            a, b = jo + s, jo + (s + 1) % n2
            F.append((a + top_n, b + top_n, b, a))
        B.add(V, F, C)
        # gold band + glowing star buckle at the front
        path = [(rb * 1.02 * math.cos(th), rb * 1.02 * math.sin(th), zb + 0.025) for th in np.linspace(0, 2 * math.pi, 41)]
        V, F = tube(path, [0.016] * len(path), 8, False)
        B.add(V, F, T)
        V, F = star((0, -rb * 1.04 - 0.01, zb + 0.03), 0.035, 0.015, 5, (0, -1, 0))
        B.add(V, F, G)
        # small glowing crescent hanging on the tip
        tip = np.array([0, ring_pts[-1][1], ring_pts[-1][2]])
        V, F = crystal(tip + np.array([0, 0.005, -0.06]), (0, 0, -1), 0.06, 0.012)
        B.add(V, F, G, True)
    else:
        zc = top - 0.115          # forehead / crown height
        tilt = 0.035              # lower at the front
        segs = 48
        path = []
        for s in range(segs + 1):
            th = 2 * math.pi * s / segs
            ang = math.degrees(th)
            back = math.sin(th)        # +1 at the back
            z = zc + tilt * back
            r = ring_radius(H, z, ang, 0.018) + 0.006
            path.append((r * math.cos(th), r * math.sin(th), z))
        path = np.array(path)
        # smooth the ring
        for _ in range(4):
            path[1:-1] = (path[:-2] + 2 * path[1:-1] + path[2:]) / 4
        path[-1] = path[0]
        V, F = tube(path, [0.009] * len(path), 8, False)
        B.add(V, F, T)
        V, F = tube(path + np.array([0, 0, 0.018]), [0.006] * len(path), 6, False)
        B.add(V, F, T)
        front = path[int(segs * 0.75)]       # th = 270deg -> -Y
        fdir = front / np.linalg.norm(front)
        if kind == "flame_circlet":
            V, F = tube([front + fdir * 0.004, front + fdir * 0.03], [0.026, 0.024], 12)
            B.add(V, F, T)
            gem = front + fdir * 0.032
            V, F = crystal(gem - np.array([0, 0, 0.02]), (0, 0, 1), 0.045, 0.016, 8, 0.6)
            B.add(V, F, G)
            for k, (da, hgt) in enumerate([(-34, 0.06), (-17, 0.085), (17, 0.085), (34, 0.06), (0, 0.11)]):
                i = int((270 + da) / 360 * segs) % segs
                p0 = path[i]
                d0 = p0 / np.linalg.norm(p0)
                pts = [p0 + np.array([0, 0, 0.012]) + d0 * 0.003 * j + np.array([0, 0, hgt * j / 6]) +
                       d0 * (0.012 * math.sin(j / 6 * math.pi)) - np.array([0, 0, 0]) for j in range(7)]
                if da == 0:
                    pts = [p + np.array([0, 0, 0.03]) for p in pts]
                rad = [0.011 * (1 - j / 6) ** 0.8 + 0.001 for j in range(7)]
                V, F = tube(pts, rad, 8)
                B.add(V, F, T if k % 2 else G)
        elif kind == "ice_tiara":
            gem = front + fdir * 0.012
            V, F = crystal(gem - np.array([0, 0, 0.01]), (0, 0, 1), 0.06, 0.016, 6, 0.5)
            B.add(V, F, G)
            for k, (da, hgt, lean) in enumerate([(-40, 0.045, -0.5), (-26, 0.07, -0.35), (-13, 0.1, -0.15),
                                                  (13, 0.1, 0.15), (26, 0.07, 0.35), (40, 0.045, 0.5), (0, 0.15, 0)]):
                i = int((270 + da) / 360 * segs) % segs
                p0 = path[i] + np.array([0, 0, 0.012])
                d0 = path[i] / np.linalg.norm(path[i])
                ax = np.array([0, 0, 1.0]) + d0 * 0.25 + np.array([lean * 0.5, 0, 0])
                if da == 0:
                    p0 = p0 + np.array([0, 0, 0.035])
                V, F = crystal(p0, ax, hgt, 0.009 + hgt * 0.08, 6, 0.2)
                B.add(V, F, G, True)
        elif kind == "leaf_crown":
            L1 = mat_flat("M_%s_leaf" % key, (0.22, 0.55, 0.16), rough=0.6)
            L2 = mat_flat("M_%s_leaf2" % key, (0.40, 0.68, 0.18), rough=0.6)
            W = mat_flat("M_%s_wood" % key, (0.30, 0.19, 0.09), rough=0.8)
            for k in range(22):
                th = 2 * math.pi * k / 22
                i = int(k / 22 * segs)
                p0 = path[i]
                d0 = p0 / np.linalg.norm(p0)
                tang = np.array([-math.sin(th), math.cos(th), 0])
                dirv = tang * 0.8 + np.array([0, 0, 0.45]) + d0 * 0.25
                V, F = leaf(p0 + d0 * 0.004, dirv, 0.05 + 0.012 * (k % 3), 0.017)
                B.add(V, F, L1 if k % 2 else L2)
            # two little antler branches above the temples
            for side in (-1, 1):
                i = int((270 + side * 55) / 360 * segs) % segs
                p0 = path[i]
                d0 = p0 / np.linalg.norm(p0)
                pts = [p0 + d0 * 0.01 * j + np.array([0, 0, 0.03 * j]) + np.array([side * 0.006 * j, 0.006 * j, 0])
                       for j in range(6)]
                V, F = tube(pts, [0.009 * (1 - j / 6) + 0.002 for j in range(6)], 8)
                B.add(V, F, W)
                mid = pts[3]
                pts2 = [mid + np.array([side * 0.012 * j, -0.006 * j, 0.014 * j]) for j in range(4)]
                V, F = tube(pts2, [0.005 * (1 - j / 4) + 0.0015 for j in range(4)], 6)
                B.add(V, F, W)
            V, F = crystal(front + fdir * 0.012 - np.array([0, 0, 0.012]), (0, 0, 1), 0.04, 0.014, 6, 0.6)
            B.add(V, F, G)
    ob = B.build()
    names = [g.name for g in lisa.vertex_groups]
    Wh = np.zeros((len(ob.data.vertices), len(names)))
    Wh[:, names.index("Head")] = 1.0
    sr.write_groups(ob, names, Wh)
    return ob


def star(c, r_out, depth, n, normal):
    c = np.asarray(c, float)
    nrm = np.asarray(normal, float); nrm /= np.linalg.norm(nrm)
    up = np.array([0, 0, 1.0]) if abs(nrm[2]) < 0.9 else np.array([1.0, 0, 0])
    a = np.cross(nrm, up); a /= np.linalg.norm(a); b = np.cross(nrm, a)
    V = [c + nrm * depth * 0.5, c - nrm * depth * 0.5]
    for k in range(2 * n):
        r = r_out if k % 2 == 0 else r_out * 0.45
        th = math.pi * k / n + math.pi / 2
        V.append(c + r * (math.cos(th) * b + math.sin(th) * a))
    F = []
    for k in range(2 * n):
        i, j = 2 + k, 2 + (k + 1) % (2 * n)
        F.append((0, i, j))
        F.append((1, j, i))
    return V, F


# ------------------------------------------------------------------ export
def jpeg_bytes(im, size, quality=92):
    from PIL import Image
    if im.size[0] != size:
        im = im.resize((size, size), Image.LANCZOS)
    bio = io.BytesIO()
    im.convert("RGB").save(bio, "JPEG", quality=quality, subsampling=0)
    return bio.getvalue()


def swap_images(path, by_name):
    """replace the images Blender wrote with our JPEGs (matched by image name)."""
    j, b = sr.read_glb(path)
    imgs = {im["bufferView"]: im.get("name", "") for im in j["images"]}
    new = bytearray()
    for vi, bv in enumerate(j["bufferViews"]):
        o = bv.get("byteOffset", 0)
        data = b[o:o + bv["byteLength"]]
        if vi in imgs:
            nm = imgs[vi]
            key = next((k for k in sorted(by_name, key=len, reverse=True) if nm.startswith(k)), None)
            if key:
                data = by_name[key]
        while len(new) % 4:
            new.append(0)
        bv["byteOffset"] = len(new)
        bv["byteLength"] = len(data)
        new += data
    for im in j["images"]:
        im["mimeType"] = "image/jpeg"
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


def image_from_pil(name, im):
    from PIL import Image
    path = "/tmp/%s.png" % name
    im.convert("RGB").save(path)
    img = bpy.data.images.load(path)
    img.name = name
    img.pack()
    return img


_ANIMS_DONE = []
SHOWCASE = {"Idle", "Walking_A", "Running_A", "Jump_Full_Short", "Dodge_Forward", "Spellcasting", "Spellcast_Raise",
            "Spellcast_Shoot", "2H_Melee_Attack_Chop", "Hit_A", "Death_A", "Cheer", "Look_Around"}


def build_outfit(key, base_tex, prot):
    from PIL import Image
    o = OUTFITS[key]
    bpy.ops.wm.open_mainfile(filepath=LISA_BLEND)
    for n in ("Lisa_LOD1", "Lisa_LOD2"):
        if n in bpy.data.objects:
            bpy.data.objects.remove(bpy.data.objects[n], do_unlink=True)
    lisa = bpy.data.objects["Lisa"]
    arm = next(x for x in bpy.data.objects if x.type == "ARMATURE")
    # body texture
    body_im = Image.fromarray(recolour(base_tex, prot, o))
    if not os.environ.get("NO_SHARPEN"):
        from PIL import ImageFilter
        sharp = np.asarray(body_im.filter(ImageFilter.UnsharpMask(radius=1.6, percent=55, threshold=2)), np.float32)
        pr = prot[..., None]
        body_im = Image.fromarray((np.asarray(body_im, np.float32) * pr + sharp * (1 - pr) + 0.5).astype(np.uint8))
    T_body = "T_LisaMage_%s_body" % key
    mat = lisa.data.materials[0]
    mat.name = "M_LisaMage_%s" % key
    tx = next(nd for nd in mat.node_tree.nodes if nd.type == "TEX_IMAGE")
    tx.image = image_from_pil(T_body, body_im)
    # robe
    robe, rcol, remi, rnrm = build_robe(lisa, arm, o)
    T_rc, T_re, T_rn = "T_LisaMage_%s_robe" % key, "T_LisaMage_%s_robe_emit" % key, "T_LisaMage_%s_robe_nrm" % key
    rm = bpy.data.materials.new("M_LisaMage_%s_robe" % key)
    rm.use_nodes = True
    nt = rm.node_tree
    bs = nt.nodes["Principled BSDF"]
    t1 = nt.nodes.new("ShaderNodeTexImage"); t1.image = image_from_pil(T_rc, rcol)
    t2 = nt.nodes.new("ShaderNodeTexImage"); t2.image = image_from_pil(T_re, remi)
    nt.links.new(t1.outputs["Color"], bs.inputs["Base Color"])
    nt.links.new(t2.outputs["Color"], bs.inputs["Emission Color"])
    t3 = nt.nodes.new("ShaderNodeTexImage"); t3.image = image_from_pil(T_rn, rnrm)
    t3.image.colorspace_settings.name = "Non-Color"
    nm = nt.nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = 1.0
    nt.links.new(t3.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bs.inputs["Normal"])
    bs.inputs["Emission Strength"].default_value = 2.0
    bs.inputs["Roughness"].default_value = 0.72
    bs.inputs["Specular IOR Level"].default_value = 0.25
    robe.data.materials.append(rm)
    hg = headgear(lisa, o, key)
    # one skinned mesh
    bpy.ops.object.select_all(action="DESELECT")
    for x in (robe, hg):
        if x is not None:
            x.select_set(True)
    lisa.select_set(True)
    bpy.context.view_layer.objects.active = lisa
    bpy.ops.object.join()
    lisa.name = lisa.data.name = "LisaMage_%s" % key
    out_dir = os.path.join(OUT, key)
    os.makedirs(out_dir, exist_ok=True)
    game_dir = os.environ.get("GAME_OUT")
    if game_dir:
        os.makedirs(game_dir, exist_ok=True)
        gp = os.path.join(game_dir, "lisa_mage_%s.glb" % key)
        sr.gltf_export(gp, [lisa, arm], anims=False)
        swap_images(gp, {T_re: jpeg_bytes(remi, 1024, 90), T_rc: jpeg_bytes(rcol, 2048), T_rn: jpeg_bytes(rnrm, 1024, 92),
                         T_body: jpeg_bytes(body_im, 2048)})
        ap = os.path.join(game_dir, "lisa_anims.glb")
        if not _ANIMS_DONE and not os.environ.get("NO_ANIMS"):
            sr.gltf_export(ap, [arm], anims=True)
            _ANIMS_DONE.append(ap)
        print("GAME %s %.2f MB" % (gp, os.path.getsize(gp) / 1e6), flush=True)
        if os.environ.get("GAME_ONLY"):
            return []
    # the art_src copies carry only the showcase clips
    ad = arm.animation_data
    if ad:
        for t in list(ad.nla_tracks):
            if t.name not in SHOWCASE:
                ad.nla_tracks.remove(t)
    lods = LODS[:1] if os.environ.get("NO_LOD") else LODS
    objs = {0: lisa}
    for lod, ratio, size in lods[1:]:
        c = sr.lod_copy(lisa, arm, ratio, lod)
        c.name = c.data.name = "LisaMage_%s_LOD%d" % (key, lod)
        objs[lod] = c
    stats = []
    for lod, ratio, size in lods:
        c = objs[lod]
        for x in objs.values():
            x.hide_set(x is not c)
        path = os.path.join(out_dir, "lisa_mage_%s_LOD%d.glb" % (key, lod))
        sr.gltf_export(path, [c, arm])
        rs = max(256, size // 2)
        swap_images(path, {T_re: jpeg_bytes(remi, rs, 90), T_rc: jpeg_bytes(rcol, rs), T_rn: jpeg_bytes(rnrm, rs, 92),
                           T_body: jpeg_bytes(body_im, size)})
        stats.append((lod, sr.tris(c), round(os.path.getsize(path) / 1e6, 2)))
    for x in objs.values():
        x.hide_set(False)
    bpy.ops.wm.save_as_mainfile(filepath="/home/user/work/lmage/lisa_mage_%s.blend" % key, compress=True)
    body_im.resize((1024, 1024)).save("/home/user/work/lmage/tex_%s_body.jpg" % key, quality=88)
    rcol.save("/home/user/work/lmage/tex_%s_robe.jpg" % key, quality=88)
    remi.save("/home/user/work/lmage/tex_%s_robe_emit.jpg" % key, quality=88)
    for lod, t, mb in stats:
        print("OUTFIT %s LOD%d tris %d  %.2f MB" % (key, lod, t, mb), flush=True)
    return stats


def main():
    from PIL import Image
    j, b = sr.read_glb(BASE_GLB)
    bv = j["bufferViews"][j["images"][0]["bufferView"]]
    o = bv.get("byteOffset", 0)
    base = np.asarray(Image.open(io.BytesIO(b[o:o + bv["byteLength"]])).convert("RGB"))
    bpy.ops.wm.open_mainfile(filepath=LISA_BLEND)
    prot = protect_mask(bpy.data.objects["Lisa"], base.shape[0])
    Image.fromarray((prot * 255).astype(np.uint8)).resize((1024, 1024)).save("/home/user/work/lmage/protect.jpg")
    keys = os.environ.get("OUTFITS", ",".join(OUTFITS)).split(",")
    allst = {}
    for k in keys:
        allst[k] = build_outfit(k, base, prot)
    with open("/home/user/work/lmage/stats_%s.json" % "_".join(keys), "w") as f:
        json.dump(allst, f)


if __name__ == "__main__":
    main()
