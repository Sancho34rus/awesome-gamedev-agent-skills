"""Seraphine v9 fixes (numpy / scipy; the Blender glue lives in apply_* helpers).

* remove_necklace: the scan has the crooked gold necklace fused onto the neck and chest.
  Its vertices are found by colour (gold / dark jewels, not skin) inside the neck-chest
  region; the geometry is relaxed back onto a smooth skin surface (bi-harmonic fill with
  the surrounding skin as boundary) and the texels of those faces are repainted with a
  skin colour interpolated over the mesh from the surrounding skin (works across the
  fragmented scan UV atlas); normal map texels there become flat, MR becomes skin-like.
"""
import io

import numpy as np

NECK_REGION = dict(zmin=1.355, zmax=1.585, xmax=0.115, ymax=0.075)
DBG = {}
NECK = None          # (uv triangles (n,3,2), per-corner colours (n,3,3), skin MR (3,)) after remove_necklace


# ----------------------------------------------------------------------------------------
# mesh helpers
def weld(P, eps=1e-6):
    """unique positions -> (map vertex->welded index, welded positions)."""
    key = np.round(P / eps).astype(np.int64)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    return inv.ravel(), P[first]


def adjacency(E, n):
    from scipy import sparse
    E = E[E[:, 0] != E[:, 1]]
    A = sparse.coo_matrix((np.ones(len(E) * 2), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), shape=(n, n)).tocsr()
    A.data[:] = 1.0
    return A


def grow(A, m, k=1):
    m = m.copy()
    for _ in range(k):
        m = m | (A @ m.astype(np.float32) > 0)
    return m


def harmonic(A, X, free, order=2):
    """solve L^order X = 0 on the free vertices, others fixed (uniform graph Laplacian)."""
    from scipy import sparse
    from scipy.sparse.linalg import spsolve
    deg = np.asarray(A.sum(1)).ravel()
    L = sparse.diags(deg) - A
    L = sparse.diags(1.0 / np.maximum(deg, 1)) @ L
    if order == 2:
        L = L @ L
    L = L.tocsr()
    fi = np.nonzero(free)[0]; bi = np.nonzero(~free)[0]
    Lff = L[fi][:, fi].tocsc(); Lfb = L[fi][:, bi]
    Y = X.copy()
    rhs = -(Lfb @ X[bi])
    sol = spsolve(Lff, rhs)
    Y[fi] = sol.reshape(len(fi), -1) if X.ndim > 1 else sol
    return Y


def sample(img, uv, r=2):
    """img uint8 (S,S,3); uv (n,2) glTF/Blender (v up) -> mean colour over a (2r+1)^2 window."""
    S = img.shape[0]
    x = np.clip((uv[:, 0] * S).astype(int), r, S - 1 - r)
    y = np.clip(((1 - uv[:, 1]) * S).astype(int), r, S - 1 - r)
    acc = np.zeros((len(uv), 3), np.float32)
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            acc += img[y + dy, x + dx]
    return acc / ((2 * r + 1) ** 2 * 255.0)


def hsv(c):
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    mx = c.max(-1); mn = c.min(-1); d = mx - mn + 1e-6
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) / 6
    s = np.where(mx > 1e-6, (mx - mn) / np.maximum(mx, 1e-6), 0)
    return h, s, mx


# ----------------------------------------------------------------------------------------
# necklace
def necklace_mask(Pw, Cw, Hw, A):
    """welded positions / colours / head weight -> bool mask of necklace vertices."""
    R = NECK_REGION
    reg = (Pw[:, 2] > R["zmin"]) & (Pw[:, 2] < R["zmax"]) & (np.abs(Pw[:, 0]) < R["xmax"]) & \
        (Pw[:, 1] < R["ymax"]) & (Hw < 0.97)
    h, s, v = hsv(Cw)
    red = ((h > 0.93) | (h < 0.035)) & (s > 0.6)                   # the dress' red silk
    skin = (s > 0.22) & (s < 0.56) & (v > 0.55) & (h > 0.03) & (h < 0.11)
    m = reg & ~skin & ~red
    # clean up: drop specks, close small skin holes inside the jewellery
    m = m & (A @ m.astype(np.float32) >= 2)
    m = grow(A, m, 2)
    inner = ~m & reg
    for _ in range(3):        # skin islands fully surrounded by necklace
        nb = A @ m.astype(np.float32); deg = np.asarray(A.sum(1)).ravel()
        add = inner & (nb >= 0.75 * deg)
        m = m | add; inner = inner & ~add
    m = m & reg
    # keep the jewellery components (necklace, pendant, chain); drop dress straps / cups
    from scipy.sparse.csgraph import connected_components
    idx = np.nonzero(m)[0]
    nc, lab = connected_components(A[idx][:, idx], directed=False)
    keep = np.zeros(len(m), bool)
    for c in range(nc):
        q = Pw[idx[lab == c]]
        ctr = q.mean(0)
        if len(q) >= 4 and abs(ctr[0]) < 0.09 and ctr[1] > -0.12 and ctr[2] > 1.44:
            keep[idx[lab == c]] = True
    return keep


def remove_necklace(P, E, LV, LUV, TV, TL, Hv, tex):
    """P (n,3) positions, E (e,2) edges, LV loop->vertex, LUV loop uvs, TV/TL triangles
    (vertex / loop indices), Hv head weight per vertex, tex uint8 base colour (S,S,3).
    Returns new positions + paint data (uv tris, per-corner colours)."""
    n = len(P)
    wi, Pw = weld(P)
    nw = len(Pw)
    A = adjacency(wi[E], nw)
    # one uv per vertex (any loop), colours per welded vertex (mean over its duplicates)
    vuv = np.zeros((n, 2)); vuv[LV] = LUV
    Cv = sample(tex, vuv)
    cnt = np.bincount(wi, minlength=nw).astype(np.float32)
    Cw = np.stack([np.bincount(wi, Cv[:, k], minlength=nw) for k in range(3)], 1) / cnt[:, None]
    Hw = np.bincount(wi, Hv, minlength=nw) / cnt
    m = necklace_mask(Pw, Cw, Hw, A)
    # loose jewellery pieces (separate shells) are deleted instead of relaxed
    from scipy.sparse.csgraph import connected_components
    nc, lab = connected_components(A, directed=False)
    size = np.bincount(lab)
    hit = np.bincount(lab, m.astype(np.float64))
    loose = (size < 0.02 * nw) & (hit > 0.3 * size)
    dele = loose[lab]
    m = m & ~dele
    # geometry: bi-harmonic membrane over the necklace (+1 ring), two fixed rings around it
    free = grow(A, m, 2)
    act = grow(A, free, 3)                            # solve on a local patch only
    idx = np.nonzero(act)[0]
    sub = A[idx][:, idx]
    Pn = Pw.copy()
    Pn[idx] = harmonic(sub, Pw[idx], free[idx], order=2)
    # colours: harmonic skin colour over the necklace (+2 rings), boundary = skin around it
    cfree = grow(A, m, 4)
    # plus the whole front of the neck / upper chest (chain remnants, clasp, scan cracks)
    zone = (((np.abs(Pw[:, 0]) < 0.075) & (Pw[:, 2] > 1.44) & (Pw[:, 2] < 1.55)) |
            ((np.abs(Pw[:, 0]) < 0.022) & (Pw[:, 2] > 1.40) & (Pw[:, 2] <= 1.44))) & \
        (Pw[:, 1] < 0.0) & (Hw < 0.97)
    cfree = cfree | zone
    # the colour boundary must be skin: swallow non-skin boundary vertices (jewellery bits)
    h, s_, v = hsv(Cw)
    skin = (s_ > 0.22) & (s_ < 0.56) & (v > 0.55) & (h > 0.03) & (h < 0.11)
    R = NECK_REGION
    box = (Pw[:, 2] > 1.40) & (Pw[:, 2] < R["zmax"]) & (np.abs(Pw[:, 0]) < 0.12) & (Pw[:, 1] < R["ymax"]) & (Hw < 0.97)
    for _ in range(8):
        bnd = grow(A, cfree, 1) & ~cfree
        bad = bnd & ~skin & box
        if not bad.any():
            break
        cfree = cfree | bad
    cact = grow(A, cfree, 2)
    cidx = np.nonzero(cact)[0]
    Cn = Cw.copy()
    Cn[cidx] = np.clip(harmonic(A[cidx][:, cidx], Cw[cidx], cfree[cidx], order=1), 0, 1)
    # triangles to repaint: any corner in the colour-free set
    tri = cfree[wi[TV]].any(1)
    # triangles with collapsed uvs (hole patches from the repair pass) cannot be repainted
    # reliably: point their uvs at the middle of the biggest repainted (skin) triangle
    U = LUV[TL]
    area = np.abs(np.cross(U[:, 1] - U[:, 0], U[:, 2] - U[:, 0])) * 0.5 * 8192 ** 2
    tiny = tri & (area < 6.0)
    big = np.nonzero(tri & ~tiny & ~m[wi[TV]].any(1))[0]
    ref = big[np.argmax(area[big])] if len(big) else None
    LUV = LUV.copy()
    if ref is not None and tiny.any():
        LUV[TL[tiny].ravel()] = U[ref].mean(0)
    uv_tris = LUV[TL[tri]]
    cols = Cn[wi[TV[tri]]]
    ntri = grow(A, m, 7)[wi[TV]].any(1)          # the normal map embosses the jewellery wider
    nuv_tris = LUV[TL[ntri]]
    # skin MR reference is sampled later from the MR map at boundary skin
    ring = grow(A, cfree, 2) & ~cfree
    disp = np.linalg.norm(Pn - Pw, axis=1)
    info = dict(uv_fixed_tris=int(tiny.sum()), deleted_verts=int(dele.sum()), necklace_verts=int(m.sum()), moved=int((disp > 1e-5).sum()), max_move=float(disp.max()),
                repaint_tris=int(tri.sum()))
    DBG.update(cfree=cfree[wi], Cn=Cn[wi], m=m[wi], Cw=Cw[wi], tri=tri)
    return Pn[wi], (uv_tris, nuv_tris), cols, ring[wi], dele[wi], LUV, info


def _raster_tris(size, uv_tris, cols=None, grow_px=2):
    """rasterise triangles into (mask, colour) images at `size` (PIL, flat colour per triangle)."""
    from PIL import Image, ImageDraw
    m = Image.new("L", (size, size), 0)
    dm = ImageDraw.Draw(m)
    c = Image.new("RGB", (size, size), 0) if cols is not None else None
    dc = ImageDraw.Draw(c) if c is not None else None
    Q = uv_tris.copy()
    Q[..., 0] *= size
    Q[..., 1] = (1 - Q[..., 1]) * size
    for i, t in enumerate(Q):
        pts = [tuple(t[0]), tuple(t[1]), tuple(t[2])]
        dm.polygon(pts, fill=255, outline=255, width=grow_px)
        if dc is not None:
            col = tuple(int(x * 255 + 0.5) for x in cols[i].mean(0))
            dc.polygon(pts, fill=col, outline=col, width=grow_px)
    return m, c


def paint_necklace(raw, kind, quality=92, tile=1024):
    """repaint the necklace texels in the base colour ('base'), metal-rough ('mr') or
    normal ('normal') image bytes; returns (bytes, mime). Tiled (8K images, 3 GB RAM)."""
    from PIL import Image
    from scipy import ndimage
    Image.MAX_IMAGE_PIXELS = None
    (uv_tris, nuv_tris), cols, mr_skin = NECK
    if kind == "normal":
        uv_tris = nuv_tris
    im = Image.open(io.BytesIO(raw))
    fmt = im.format
    im = im.convert("RGB")
    S = im.size[0]
    gp = max(2, S // 2048)
    m, c = _raster_tris(S, uv_tris, cols if kind == "base" else None, grow_px=gp)
    arr = np.array(im); del im
    M = np.asarray(m); C = np.asarray(c) if c is not None else None
    rad = max(1.5, S / 2048); fr = max(1.0, S / 4096)
    pad = int(4 * rad) + 4
    rng = np.random.default_rng(3)
    tgt = np.array([128, 128, 255], np.float32) if kind == "normal" else np.asarray(mr_skin, np.float32)
    for y0 in range(0, S, tile):
        a0, a1 = max(0, y0 - pad), min(S, y0 + tile + pad)
        mt = M[a0:a1].astype(np.float32) / 255
        if mt.max() == 0:
            continue
        a = np.maximum(mt, ndimage.gaussian_filter(mt, fr))[..., None]   # full inside, feathered outside
        base = arr[a0:a1].astype(np.float32)
        if kind == "base":
            ct = C[a0:a1].astype(np.float32)
            bm = ndimage.gaussian_filter(mt, rad)
            bc = np.stack([ndimage.gaussian_filter(ct[..., k] * mt, rad) for k in range(3)], -1)
            fill = bc / np.maximum(bm[..., None], 1e-3)
            fill = np.where(bm[..., None] > 0.02, fill, base)
            fill *= 1 + rng.standard_normal(mt.shape).astype(np.float32)[..., None] * 0.010
            out = base * (1 - a) + fill * a
        else:
            out = base * (1 - a) + tgt * a
        r0 = y0 - a0
        arr[y0:min(S, y0 + tile)] = np.clip(out[r0:r0 + min(tile, S - y0)] + 0.5, 0, 255).astype(np.uint8)
    img = Image.fromarray(arr)
    bio = io.BytesIO()
    if fmt == "JPEG":          # keep the source format (the GLB mime types follow it)
        img.save(bio, "JPEG", quality=quality, subsampling=0)
        return bio.getvalue(), "image/jpeg"
    img.save(bio, "PNG", optimize=True)
    return bio.getvalue(), "image/png"


def mr_skin_value(mr_raw, LUV_ring):
    """median MR texel at the skin ring around the necklace."""
    from PIL import Image
    Image.MAX_IMAGE_PIXELS = None
    im = np.asarray(Image.open(io.BytesIO(mr_raw)).convert("RGB"))
    c = sample(im, LUV_ring, r=1) * 255
    return np.median(c, 0)


# ----------------------------------------------------------------------------------------
# Blender glue
def mesh_arrays(me):
    n = len(me.vertices)
    P = np.empty(n * 3); me.vertices.foreach_get("co", P); P = P.reshape(-1, 3)
    E = np.empty(len(me.edges) * 2, np.int64); me.edges.foreach_get("vertices", E); E = E.reshape(-1, 2)
    LV = np.empty(len(me.loops), np.int64); me.loops.foreach_get("vertex_index", LV)
    LUV = np.empty(len(me.loops) * 2); me.uv_layers[0].data.foreach_get("uv", LUV); LUV = LUV.reshape(-1, 2)
    me.calc_loop_triangles()
    nt = len(me.loop_triangles)
    TV = np.empty(nt * 3, np.int64); me.loop_triangles.foreach_get("vertices", TV); TV = TV.reshape(-1, 3)
    TL = np.empty(nt * 3, np.int64); me.loop_triangles.foreach_get("loops", TL); TL = TL.reshape(-1, 3)
    TM = np.empty(nt, np.int64); me.loop_triangles.foreach_get("material_index", TM)
    return P, E, LV, LUV, TV, TL, TM


def apply_remove_necklace(ob, base_raw, mr_raw):
    """runs on the body mesh (material 0 only); stores the paint data in NECK."""
    global NECK
    from PIL import Image
    Image.MAX_IMAGE_PIXELS = None
    me = ob.data
    P, E, LV, LUV, TV, TL, TM = mesh_arrays(me)
    body = TM == 0
    names = [g.name for g in ob.vertex_groups]
    hi = names.index("Head") if "Head" in names else -1
    Hv = np.zeros(len(P))
    if hi >= 0:
        for v in me.vertices:
            for g in v.groups:
                if g.group == hi:
                    Hv[v.index] = g.weight
    tex = np.asarray(Image.open(io.BytesIO(base_raw)).convert("RGB"))
    Pn, uv_tris, cols, ring_v, dele, LUVn, info = remove_necklace(P, E, LV, LUV, TV[body], TL[body], Hv, tex)
    del tex
    me.vertices.foreach_set("co", Pn.ravel())
    me.uv_layers[0].data.foreach_set("uv", LUVn.ravel())
    me.update()
    vuv = np.zeros((len(P), 2)); vuv[LV] = LUV
    ring_uv = vuv[ring_v]
    if dele.any():
        import bmesh
        bm = bmesh.new(); bm.from_mesh(me)
        bm.verts.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.nonzero(dele)[0]], context="VERTS")
        bm.to_mesh(me); bm.free(); me.update()
    mr = mr_skin_value(mr_raw, ring_uv)
    NECK = (uv_tris, cols, mr)
    print("NECKLACE", info, "mr skin", mr.round(1))
    return info


# ----------------------------------------------------------------------------------------
# hands: the scan has fused fists. They are cut off at the wrist (under the bracers) and
# replaced by open, relaxed hands from the game's own CC0 modular female (Quaternius,
# same 65-bone UAL skeleton, so the donor weights / finger bones carry over unchanged).
HAND_DONOR = "assets/models/heroes/hero_female.glb"
HAND_DONOR_MESH = "P_Arms"
HAND_SCALE = 0.90          # donor hand -> her hand (forearms are the same length)
HAND_OVERLAP = 0.032       # metres of donor forearm kept inside the bracer
FINGER_CURL = {"index": 10, "middle": 14, "ring": 17, "pinky": 20}   # degrees per joint (relaxed)
THUMB_CURL = 8
THUMB_BASE = tuple(float(x) for x in __import__("os").environ.get("THUMB_BASE", "10,0,-28").split(","))   # thumb_01 euler (deg)
FINGERS = ("index", "middle", "ring", "pinky", "thumb")


def _srgb_to_linear(c):
    c = np.asarray(c, np.float64)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def hand_skin_colour(ob, arm, base_raw):
    """median sRGB colour of her fist texels (lit + shaded mix), 0..1."""
    from PIL import Image
    Image.MAX_IMAGE_PIXELS = None
    me = ob.data
    P, E, LV, LUV, TV, TL, TM = mesh_arrays(me)
    names = [g.name for g in ob.vertex_groups]
    hw = np.zeros(len(P))
    hid = {names.index("hand_l"), names.index("hand_r")}
    for v in me.vertices:
        for g in v.groups:
            if g.group in hid:
                hw[v.index] += g.weight
    vuv = np.zeros((len(P), 2)); vuv[LV] = LUV
    tex = np.asarray(Image.open(io.BytesIO(base_raw)).convert("RGB"))
    c = sample(tex, vuv[hw > 0.8], r=1)
    h, s, v = hsv(c)
    skin = (s > 0.2) & (s < 0.6) & (v > 0.45) & (h > 0.02) & (h < 0.12)
    return np.median(c[skin], 0)


def _cut_fists(ob, arm):
    import bmesh
    me = ob.data
    names = [g.name for g in ob.vertex_groups]
    n = len(me.vertices)
    P = np.empty(n * 3); me.vertices.foreach_get("co", P); P = P.reshape(-1, 3)
    W = np.zeros((n, len(names)))
    for v in me.vertices:
        for g in v.groups:
            W[v.index, g.group] = g.weight
    dele = np.zeros(n, bool)
    for s in "lr":
        e = np.array(arm.data.bones["lowerarm_" + s].head_local)
        wr = np.array(arm.data.bones["hand_" + s].head_local)
        ax = (wr - e) / np.linalg.norm(wr - e)
        t = (P - wr) @ ax
        r = np.linalg.norm(P - wr - np.outer(t, ax), axis=1)
        armw = sum(W[:, names.index(b + s)] for b in ("upperarm_", "lowerarm_", "hand_"))
        dele |= (t > 0.002) & (t < 0.16) & (r < 0.07) & (armw > 0.5)
    bm = bmesh.new(); bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.nonzero(dele)[0]], context="VERTS")
    # drop tiny islands left behind by the cut (fist fragments fused to the dress edge)
    bm.to_mesh(me); bm.free(); me.update()
    return int(dele.sum())


def apply_graft_hands(ob, arm, game_dir, base_raw, mr_rough=0.55):
    """cut the fists and join donor hands (own material M_Seraphine_Hands) into ob."""
    import os
    import bpy
    import bmesh
    from mathutils import Matrix, Euler
    skin = hand_skin_colour(ob, arm, base_raw)
    cut = _cut_fists(ob, arm)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(game_dir, HAND_DONOR))
    new = [o for o in bpy.data.objects if o not in before]
    darm = next(o for o in new if o.type == "ARMATURE")
    donor = next(o for o in new if o.type == "MESH" and o.name.startswith(HAND_DONOR_MESH))
    # relaxed finger curl on the donor rig (rest pose is a flat T-pose hand)
    bpy.context.view_layer.update()
    for s in "lr":
        for f, deg in FINGER_CURL.items():
            for j in ("01", "02", "03"):
                pb = darm.pose.bones.get("%s_%s_%s" % (f, j, s))
                if pb is not None:
                    pb.rotation_mode = "XYZ"
                    pb.rotation_euler = Euler((math_rad(deg * (0.6 if j == "01" else 1.0)), 0, 0))
        pb = darm.pose.bones.get("thumb_01_" + s)
        if pb is not None:
            pb.rotation_mode = "XYZ"
            sg = 1 if s == "l" else -1
            pb.rotation_euler = Euler((math_rad(THUMB_BASE[0]), math_rad(THUMB_BASE[1] * sg), math_rad(THUMB_BASE[2] * sg)))
        for j in ("02", "03"):
            pb = darm.pose.bones.get("thumb_%s_%s" % (j, s))
            if pb is not None:
                pb.rotation_mode = "XYZ"
                pb.rotation_euler = Euler((math_rad(THUMB_CURL), 0, 0))
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    ev = donor.evaluated_get(dg)
    me_ev = bpy.data.meshes.new_from_object(ev, preserve_all_data_layers=True, depsgraph=dg)
    dnames = [g.name for g in donor.vertex_groups]
    mat = bpy.data.materials.new("M_Seraphine_Hands")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*_srgb_to_linear(skin), 1.0)
    bsdf.inputs["Roughness"].default_value = mr_rough
    bsdf.inputs["Metallic"].default_value = 0.0
    parts = []
    for s in "lr":
        hb = darm.data.bones["hand_" + s]
        Hu = darm.matrix_world @ hb.matrix_local
        Hs = arm.matrix_world @ arm.data.bones["hand_" + s].matrix_local
        M = Hs @ Matrix.Diagonal((HAND_SCALE, HAND_SCALE, HAND_SCALE, 1.0)) @ Hu.inverted()
        me = me_ev.copy()
        ob_h = bpy.data.objects.new("Ser_Hand_" + s, me)
        bpy.context.scene.collection.objects.link(ob_h)
        for nm in dnames:
            ob_h.vertex_groups.new(name=nm)
        # vertex weights from the donor (new_from_object keeps the deform layer)
        P = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", P); P = P.reshape(-1, 3)
        P = (np.array(donor.matrix_world) @ np.c_[P, np.ones(len(P))].T).T[:, :3]
        wr = np.array(Hu.translation); ax = np.array(Hu.col[1][:3]); ax /= np.linalg.norm(ax)
        t = (P - wr) @ ax
        hand_ids = {i for i, nm in enumerate(dnames) if nm.endswith("_" + s) and nm.split("_")[0] in ("hand",) + FINGERS}
        keep = np.zeros(len(P), bool)
        for v in me.vertices:
            hw = sum(g.weight for g in v.groups if g.group in hand_ids)
            keep[v.index] = hw > 0.5 or (t[v.index] > -HAND_OVERLAP and any(dnames[g.group] == "lowerarm_" + s for g in v.groups) and abs(P[v.index, 1] - wr[1]) < 0.08)
        keep &= t > -HAND_OVERLAP
        bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.nonzero(~keep)[0]], context="VERTS")
        bm.to_mesh(me); bm.free()
        me.transform(np.array(M) @ np.array(donor.matrix_world) if False else (M @ donor.matrix_world))
        me.materials.clear(); me.materials.append(mat)
        # smoother hands: one Catmull-Clark level
        bpy.context.view_layer.objects.active = ob_h
        mod = ob_h.modifiers.new("sub", "SUBSURF"); mod.levels = 1; mod.render_levels = 1
        with bpy.context.temp_override(object=ob_h, active_object=ob_h):
            bpy.ops.object.modifier_apply(modifier=mod.name)
        parts.append(ob_h)
    for o in new:
        bpy.data.objects.remove(o, do_unlink=True)
    if mat.name not in [m.name for m in ob.data.materials if m]:
        ob.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.join()
    print("HANDS cut", cut, "verts; joined donor hands; skin", np.round(skin, 3))
    return cut


def math_rad(d):
    import math
    return math.radians(d)
