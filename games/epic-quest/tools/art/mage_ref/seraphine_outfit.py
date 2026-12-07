"""Seraphine outfit pass (numpy + PIL, testable outside Blender).

Turns the red-and-gold evening dress into the game's mage robe colours and paints the
procedural textures of the added gear (boots, bracers, belt, cape).  Face, hair, skin and
the bust geometry are never touched: the recolour is limited to dress texels that belong
to faces outside the protected regions (head, neck/necklace, hands, feet).
"""
import io

import numpy as np

# robe palette (linear-ish sRGB 0..1)
ROBE_DARK = np.array([0.020, 0.030, 0.105])
ROBE_LIGHT = np.array([0.160, 0.230, 0.620])
TRIM = np.array([0.93, 0.78, 0.42])          # gold brocade stays gold, a bit paler


def _rgb_to_hsv(c):
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    mx = c.max(-1); mn = c.min(-1); d = mx - mn + 1e-6
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) / 6
    s = np.where(mx > 1e-6, (mx - mn) / np.maximum(mx, 1e-6), 0)
    return h, s, mx


def dress_weight(c):
    """soft 0..1 'is dress' for texels (red silk + gold brocade)."""
    h, s, v = _rgb_to_hsv(c)
    hd = np.minimum(np.abs(h - 0.0), np.abs(h - 1.0))          # distance to red hue
    red = np.clip((0.07 - hd) / 0.04, 0, 1) * np.clip((s - 0.55) / 0.15, 0, 1)
    gold = np.clip((0.04 - np.abs(h - 0.105)) / 0.03, 0, 1) * np.clip((s - 0.5) / 0.12, 0, 1) * np.clip((v - 0.3) / 0.1, 0, 1)
    return np.clip(red + gold, 0, 1), red, gold


def recolor_block(c):
    """c: (...,3) float 0..1 sRGB -> recoloured block + dress weight."""
    w, red, gold = dress_weight(c)
    h, s, v = _rgb_to_hsv(c)
    lum = c @ np.array([0.30, 0.59, 0.11])
    # silk: keep the folds' shading (value) but in blue/indigo
    t = np.clip(v / 0.75, 0, 1)[..., None]
    silk = ROBE_DARK + (ROBE_LIGHT - ROBE_DARK) * t ** 1.2
    # brocade: gold motif, shading from luminance
    br = TRIM * np.clip(lum / 0.55, 0, 1.15)[..., None]
    gm = np.clip(gold / np.maximum(red + gold, 1e-4), 0, 1)[..., None]
    new = silk * (1 - gm) + br * gm
    wm = w[..., None]
    return c * (1 - wm) + new * wm, w


def rasterize_mask(size, uv_tris):
    """uv_tris: (n,3,2) in glTF/Blender uv (v up) -> uint8 mask (size,size) in image rows."""
    from PIL import Image, ImageDraw
    im = Image.new("L", (size, size), 0)
    dr = ImageDraw.Draw(im)
    P = uv_tris.copy()
    P[..., 0] *= size
    P[..., 1] = (1 - P[..., 1]) * size
    for t in P:
        dr.polygon([tuple(t[0]), tuple(t[1]), tuple(t[2])], fill=255)
    return im


# eyes in the 8K source base-colour texture (Lady Seraphine scan): the painted iris
# (centre, radius) looks sideways; it is erased and a new iris is painted in the middle
# of the eye opening (tucked a little under the upper lid) so she looks straight ahead.
# "up": texture direction towards the upper lid.
EYES = [
    {"old": (6286, 5660, 22), "r": 27, "up": (0.93, -0.36), "nudge": (0, 0)},
    # the pink inner corner of this eye is not caught by the sclera mask -> nudge inwards
    {"old": (7272, 5891, 25), "r": 27, "up": (0.62, -0.78), "nudge": (13, 15)},
]
IRIS = np.array([0.40, 0.18, 0.80])          # amethyst
IRIS_COVER = 0.22                            # part of the radius hidden by the upper lid


def _eye_opening(C, old_c, old_r):
    """mask of the visible eyeball (sclera + iris) around the old iris, crop coordinates."""
    from scipy import ndimage
    yy, xx = np.mgrid[:C.shape[0], :C.shape[1]].astype(np.float32)
    mx = C.max(-1)
    sclera = (C[..., 2] / np.maximum(C[..., 0], 1e-3) > 0.72) & (mx > 0.35)
    iris = np.hypot(xx - old_c[0], yy - old_c[1]) < old_r
    m = ndimage.binary_closing(sclera | iris, np.ones((5, 5)), iterations=1)
    lab, n = ndimage.label(m)
    m = lab == lab[int(old_c[1]), int(old_c[0])]
    m = ndimage.binary_opening(ndimage.binary_fill_holes(m), np.ones((3, 3)))
    return m


def eye_centre(M, up, rad):
    """centre of the new iris: middle of the opening along its long axis, the top of the
    iris IRIS_COVER*rad under the upper lid."""
    ys, xs = np.nonzero(M)
    P = np.stack([xs, ys], 1).astype(np.float64)
    mu = P.mean(0)
    _, _, Vt = np.linalg.svd(P - mu, full_matrices=False)
    ax, pp = Vt[0], Vt[1]
    if pp @ np.array(up) < 0:
        pp = -pp
    t = (P - mu) @ ax
    tm = (t.min() + t.max()) / 2
    band = np.abs(t - tm) < 3
    top = ((P[band] - mu) @ pp).max()
    return mu + ax * tm + pp * (top - rad * (1 - IRIS_COVER))


def paint_eyes(out, size_src=8192):
    """erase the sideways iris (sclera fill) and paint a centred amethyst iris + pupil,
    clipped by the lids. Works on the full-size base colour (any size, scaled from 8K)."""
    from PIL import Image
    from scipy import ndimage
    W = out.size[0]; k = W / size_src
    rng = np.random.default_rng(7)
    for e in EYES:
        ox, oy, orad = (v * k for v in e["old"])
        rad = e["r"] * k
        R = int(110 * k) + 2
        box = (int(ox) - R, int(oy) - R, int(ox) + R, int(oy) + R)
        C = np.asarray(out.crop(box), np.float32) / 255
        yy, xx = np.mgrid[:2 * R, :2 * R].astype(np.float32)
        oc = (ox - box[0], oy - box[1])
        M = _eye_opening(C, oc, orad)
        nc = eye_centre(M, e["up"], rad) + np.array(e.get("nudge", (0, 0))) * k
        e["new_px"] = (nc[0] + box[0], nc[1] + box[1])
        din = ndimage.distance_transform_edt(M)
        shade = 0.60 + 0.40 * np.clip(din / (5.0 * k + 1e-6), 0, 1)
        Ms = ndimage.gaussian_filter(M.astype(np.float32), max(0.7 * k, 0.4))
        # 1) sclera fill where the old iris was
        do = np.hypot(xx - oc[0], yy - oc[1])
        ref = M & (do > orad * 1.4) & (din > 3 * k)
        scl = np.median(C[ref], 0) if ref.sum() > 20 else np.array([0.80, 0.77, 0.76])
        scl = np.clip(scl * np.array([0.97, 1.0, 1.05]) * 1.06, 0, 1)
        noise = ndimage.gaussian_filter(rng.standard_normal(M.shape).astype(np.float32), 1.5 * k + 0.3) * 0.06
        fill = scl[None, None, :] * (shade + noise)[..., None]
        rep = np.clip((orad * 1.5 - do) / (orad * 0.3), 0, 1) * Ms
        res = C * (1 - rep[..., None]) + fill * rep[..., None]
        # 2) new iris: fibres, darker limbal ring, collarette, pupil
        d = np.hypot(xx - nc[0], yy - nc[1])
        th = np.arctan2(yy - nc[1], xx - nc[0])
        rr = d / rad
        fib = ndimage.gaussian_filter(rng.standard_normal((64, 720)).astype(np.float32), (6, 1.2))
        fib = fib / (fib.std() + 1e-6)
        ti = ((th + np.pi) / (2 * np.pi) * 719).astype(int) % 720
        ri = np.clip(rr * 63, 0, 63).astype(int)
        f = fib[ri, ti]
        lum = 0.40 + 0.10 * f + 0.10 * np.clip((rr - 0.45) / 0.3, 0, 1)
        col = IRIS[None, None, :] * lum[..., None]
        grey = col.mean(-1, keepdims=True)
        col = col * 0.72 + grey * 0.28
        coll = np.exp(-((rr - 0.52) / 0.07) ** 2)[..., None]
        col = col * (1 - 0.30 * coll) + np.array([0.62, 0.42, 0.72]) * 0.30 * coll
        limbal = np.clip((rr - 0.74) / 0.26, 0, 1)[..., None] ** 1.3
        col = col * (1 - 0.72 * limbal)
        pupil = np.clip((0.37 - rr) / 0.06, 0, 1)[..., None]
        col = col * (1 - pupil) + np.array([0.03, 0.025, 0.04]) * pupil
        col = col * shade[..., None]
        a = np.clip((rad - d) / max(1.6 * k, 0.6) + 0.5, 0, 1) * Ms
        res = res * (1 - a[..., None]) + col * a[..., None]
        # soft catch-light on the upper-outer part of the iris
        up = np.array(e["up"], np.float32)
        hx, hy = nc + rad * (0.38 * up + 0.22 * np.array([up[1], -up[0]]))
        hl = np.exp(-((xx - hx) ** 2 + (yy - hy) ** 2) / (2 * (0.11 * rad) ** 2)) * Ms * 0.75
        res = res * (1 - hl[..., None]) + np.array([0.97, 0.96, 1.0]) * hl[..., None]
        out.paste(Image.fromarray(np.clip(res * 255 + 0.5, 0, 255).astype(np.uint8)), box[:2])
    return out


def recolor_texture(raw, prot_mask, leg_mask=None, block=1024, quality=92):
    """raw: source base-colour image bytes; prot_mask: PIL L image (any size) of texels
    that must stay as they are (everything else - incl. the gutters - is recoloured by colour).
    Returns JPEG bytes of the same size."""
    from PIL import Image, ImageFilter, ImageOps
    Image.MAX_IMAGE_PIXELS = None
    im = Image.open(io.BytesIO(raw)).convert("RGB")
    W, H = im.size
    pm = prot_mask.filter(ImageFilter.MaxFilter(9)).resize((W, H), Image.BILINEAR)
    m = ImageOps.invert(pm).filter(ImageFilter.GaussianBlur(1))
    lm = None
    if leg_mask is not None:
        lm = leg_mask.filter(ImageFilter.MaxFilter(3)).resize((W, H), Image.BILINEAR)
    out = Image.new("RGB", (W, H))
    for y0 in range(0, H, block):
        box = (0, y0, W, min(H, y0 + block))
        c = np.asarray(im.crop(box), np.float32) / 255.0
        a = np.asarray(m.crop(box), np.float32)[..., None] / 255.0
        new, dw = recolor_block(c)
        res = c * (1 - a) + new * a
        if lm is not None:
            # bare legs -> dark leggings (keep the shading of the skin)
            la = np.asarray(lm.crop(box), np.float32)[..., None] / 255.0 * (1 - dw[..., None])
            lum = c @ np.array([0.30, 0.59, 0.11], np.float32)
            leg = LEGGINGS * np.clip(lum / 0.6, 0.3, 1.5)[..., None] ** 1.3
            res = res * (1 - la) + leg * la
        out.paste(Image.fromarray(np.clip(res * 255 + 0.5, 0, 255).astype(np.uint8)), box[:2])
    paint_eyes(out, 8192)
    bio = io.BytesIO()
    out.save(bio, "JPEG", quality=quality, subsampling=0)
    return bio.getvalue()


def protected_faces(P, F, W, names):
    """faces whose texels are never recoloured: head/neck/necklace, hands, feet."""
    def w(n):
        return W[:, names.index(n)] if n in names else np.zeros(len(P))
    prot = ((w("Head") + w("neck_01") > 0.3) & (P[:, 2] > 1.47)) | (w("hand_l") + w("hand_r") > 0.3) | \
        (w("foot_l") + w("foot_r") + w("ball_l") + w("ball_r") > 0.3)
    # necklace + pendant on the chest
    prot |= (P[:, 2] > 1.37) & (np.abs(P[:, 0]) < 0.065) & (P[:, 1] < 0.0)
    return prot[F].any(1)


# ----------------------------------------------------------------------------------------
# gear atlas (2048): cape (bottom half), boots, bracers, belt
# rects are (u0, v0, w, h) in uv space (v up)
RECT_CAPE = (0.0, 0.0, 1.0, 0.5)
RECT_BOOT = (0.0, 0.5, 0.5, 0.5)
RECT_BRACER = (0.5, 0.75, 0.5, 0.25)
RECT_BELT = (0.5, 0.5, 0.5, 0.25)
LEATHER = np.array([0.36, 0.20, 0.10])
LEATHER_DK = np.array([0.17, 0.09, 0.05])
GOLD = np.array([0.85, 0.66, 0.28])
CAPE = np.array([0.13, 0.035, 0.25])
CAPE_DK = np.array([0.045, 0.015, 0.09])
LEGGINGS = np.array([0.022, 0.018, 0.045])


def _noise(h, w, seed, octaves=5, period_x=None):
    """value noise, tileable horizontally with period w (so two copies sit seamlessly)."""
    rng = np.random.default_rng(seed)
    out = np.zeros((h, w))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        gy, gx = 4 * 2 ** o, 4 * 2 ** o
        g = rng.random((gy + 1, gx))
        g = np.concatenate([g, g[:, :1]], 1)          # wrap in x
        ys = np.linspace(0, gy, h, endpoint=False); xs = np.linspace(0, gx, w, endpoint=False)
        y0 = ys.astype(int); x0 = xs.astype(int); fy = (ys - y0)[:, None]; fx = (xs - x0)[None, :]
        fy = fy * fy * (3 - 2 * fy); fx = fx * fx * (3 - 2 * fx)
        a = g[y0][:, x0]; b = g[y0][:, x0 + 1]; c = g[y0 + 1][:, x0]; d = g[y0 + 1][:, x0 + 1]
        out += amp * ((a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy)
        tot += amp; amp *= 0.5
    return out / tot


def _bands(v, centers, half):
    m = np.zeros_like(v)
    for c in centers:
        m = np.maximum(m, np.clip((half - np.abs(v - c)) / (half * 0.25), 0, 1))
    return m


def paint_atlas(size=2048):
    S = size
    img = np.zeros((S, S, 3))

    def put(rect, arr):
        u0, v0, w, h = rect
        x0 = int(u0 * S); x1 = int((u0 + w) * S)
        y1 = int((1 - v0) * S); y0 = int((1 - v0 - h) * S)
        img[y0:y1, x0:x1] = arr

    # ---- leather pieces: tile of half width repeated twice (seam trick, see gear_uv)
    def leather(rect, seed, straps, buckle_u, cuff=None, sole=None, stitches=True):
        u0, v0, w, h = rect
        W = int(w * S); H = int(h * S); hw = W // 2
        v = np.linspace(1, 0, H)[:, None] * np.ones((1, hw))
        u = np.linspace(0, 1, hw, endpoint=False)[None, :] * np.ones((H, 1))
        n = _noise(H, hw, seed); n2 = _noise(H, hw, seed + 7, octaves=3)
        base = LEATHER * (0.75 + 0.5 * n)[..., None] * (0.9 + 0.2 * n2)[..., None]
        sm = _bands(v, straps, 0.045) if straps else np.zeros_like(v)
        strap = LEATHER_DK * (0.8 + 0.4 * n)[..., None]
        col = base * (1 - sm[..., None]) + strap * sm[..., None]
        if stitches and straps:
            st = _bands(v, [c + 0.036 for c in straps] + [c - 0.036 for c in straps], 0.004)
            st *= (np.sin(u * 2 * np.pi * 60) > 0)
            col = col * (1 - 0.6 * st[..., None]) + GOLD * 0.6 * st[..., None]
        if buckle_u is not None and straps:
            for c in straps:
                bm = (np.abs(v - c) < 0.05) & (np.abs(u - buckle_u) < 0.035)
                inner = (np.abs(v - c) < 0.028) & (np.abs(u - buckle_u) < 0.018)
                col[bm & ~inner] = GOLD * (0.8 + 0.3 * n[bm & ~inner])[:, None]
        if cuff is not None:
            cm = np.clip((v - cuff) / 0.01, 0, 1)[..., None]
            col = col * (1 - cm) + (LEATHER * 1.25 * (0.8 + 0.3 * n)[..., None]) * cm
            ln = np.abs(v - cuff) < 0.006
            col[ln] = LEATHER_DK * 0.7
        if sole is not None:
            sm2 = np.clip((sole - v) / 0.01, 0, 1)[..., None]
            col = col * (1 - sm2) + LEATHER_DK * 0.45 * sm2
        tile = np.concatenate([col, col], 1)
        if tile.shape[1] < W:
            tile = np.concatenate([tile, tile[:, :W - tile.shape[1]]], 1)
        put(rect, tile)

    leather(RECT_BOOT, 1, [0.50, 0.66, 0.80], 0.25, cuff=0.90, sole=0.05)
    leather(RECT_BRACER, 2, [0.22, 0.50, 0.78], 0.25)
    # belt: dark leather, gold edge stitches, big buckle at the front (u = .25)
    u0, v0, w, h = RECT_BELT
    W = int(w * S); H = int(h * S); hw = W // 2
    v = np.linspace(1, 0, H)[:, None] * np.ones((1, hw)); u = np.linspace(0, 1, hw, endpoint=False)[None, :] * np.ones((H, 1))
    n = _noise(H, hw, 3)
    col = LEATHER_DK * 1.4 * (0.75 + 0.5 * n)[..., None]
    edge = (np.abs(v - 0.12) < 0.02) | (np.abs(v - 0.88) < 0.02)
    col[edge & (np.sin(u * 2 * np.pi * 90) > 0)] = GOLD * 0.8
    bk = (np.abs(v - 0.5) < 0.42) & (np.abs(u - 0.25) < 0.05)
    bi = (np.abs(v - 0.5) < 0.22) & (np.abs(u - 0.25) < 0.025)
    col[bk & ~bi] = GOLD * (0.85 + 0.3 * n[bk & ~bi])[:, None]
    gem = ((v - 0.5) / 0.16) ** 2 + ((u - 0.25) / 0.016) ** 2 < 1
    col[gem] = np.array([0.25, 0.35, 0.95])
    put(RECT_BELT, np.concatenate([col, col], 1))
    # cape: violet wool, dark folds, gold border along the sides and the hem
    u0, v0, w, h = RECT_CAPE
    W = int(w * S); H = int(h * S)
    v = np.linspace(1, 0, H)[:, None] * np.ones((1, W)); u = np.linspace(0, 1, W)[None, :] * np.ones((H, 1))
    n = _noise(H, W, 4); folds = 0.5 + 0.5 * np.sin(u * 2 * np.pi * 7 + 2 * _noise(H, W, 5, 3))
    col = CAPE_DK + (CAPE - CAPE_DK) * (0.55 + 0.45 * folds * (0.7 + 0.6 * n))[..., None] ** 1.0
    bd = (u < 0.02) | (u > 0.98) | (v < 0.035) | (v > 0.975)
    col[bd] = GOLD * (0.75 + 0.35 * n[bd])[:, None]
    ln = ((np.abs(u - 0.03) < 0.002) | (np.abs(u - 0.97) < 0.002) | (np.abs(v - 0.048) < 0.003)) & ~bd
    col[ln] = GOLD * 0.7
    # rune row above the hem
    rr = (np.abs(v - 0.085) < 0.012) & (np.sin(u * 2 * np.pi * 40) > 0.6) & (u > 0.06) & (u < 0.94)
    col[rr] = GOLD * 0.8
    put(RECT_CAPE, col)
    return np.clip(img, 0, 1)


def ring_uv(P, axis_a, axis_b, front, rect, vrange):
    """cylindrical uv around the axis a->b: u = angle/2pi*0.5 (seam at the back),
    v = position along the axis normalised to vrange."""
    a = np.asarray(axis_a, float); b = np.asarray(axis_b, float)
    ax = b - a; L = np.linalg.norm(ax); ax /= L
    t = (P - a) @ ax
    q = P - a - t[:, None] * ax
    f = np.asarray(front, float); f -= (f @ ax) * ax; f /= np.linalg.norm(f)
    s = np.cross(ax, f)
    ang = np.arctan2(q @ s, q @ f)               # 0 at the front
    uu = (ang / (2 * np.pi) + 0.25) % 1.0          # front -> .25, back seam at 0 / 1
    vv = np.clip((t - vrange[0]) / (vrange[1] - vrange[0]), 0, 1)
    return uu, vv


def to_rect(uu, vv, rect):
    u0, v0, w, h = rect
    return np.c_[u0 + w * 0.5 * uu, v0 + h * vv]


# ----------------------------------------------------------------------------------------
# Blender side
ROBE_BASE = None      # (protected uv triangles, leg uv triangles) set by outfit()


def robe_mr_bytes(raw, base_raw):
    """metal-roughness map with matte leggings (the skin's sheen made them look like latex)."""
    if ROBE_BASE is None:
        return None
    from PIL import Image, ImageFilter
    Image.MAX_IMAGE_PIXELS = None
    im = Image.open(io.BytesIO(raw)).convert("RGB")
    lm = rasterize_mask(4096, ROBE_BASE[1]).filter(ImageFilter.MaxFilter(3)).resize(im.size, Image.BILINEAR)
    a = np.asarray(lm, np.float32)[..., None] / 255.0
    base = Image.open(io.BytesIO(base_raw)).convert("RGB").resize(im.size, Image.BILINEAR)
    dw, _, _ = dress_weight(np.asarray(base, np.float32) / 255.0)
    a = a * (1 - dw[..., None])
    c = np.asarray(im, np.float32)
    tgt = np.array([c[..., 0].mean(), 205.0, 0.0], np.float32)
    out = c * (1 - a) + tgt * a
    bio = io.BytesIO()
    Image.fromarray(np.clip(out + 0.5, 0, 255).astype(np.uint8)).save(bio, "PNG", optimize=True)
    return bio.getvalue()


def robe_base_bytes(raw):
    """recoloured base-colour JPEG for the source image bytes (None if outfit() did not run)."""
    if ROBE_BASE is None:
        return None
    pm = rasterize_mask(4096, ROBE_BASE[0])
    lm = rasterize_mask(4096, ROBE_BASE[1])
    return recolor_texture(raw, pm, lm)
def _vgroup_matrix(ob):
    names = [g.name for g in ob.vertex_groups]
    W = np.zeros((len(ob.data.vertices), len(names)))
    for v in ob.data.vertices:
        for g in v.groups:
            W[v.index, g.group] = g.weight
    return names, W


def _gear_material(atlas_path):
    import bpy
    m = bpy.data.materials.new("M_Seraphine_Gear")
    m.use_nodes = True
    m.use_backface_culling = False
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(atlas_path)
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.72
    bsdf.inputs["Metallic"].default_value = 0.0
    return m


def _shell(ob, fmask, offset, thick, smooth, name):
    """duplicate the selected faces of ob as a separate, slightly inflated and solidified
    object (keeps the vertex groups -> follows the skin exactly)."""
    import bpy
    import bmesh
    c = ob.copy(); c.data = ob.data.copy(); c.name = c.data.name = name
    bpy.context.scene.collection.objects.link(c)
    for md in list(c.modifiers):
        c.modifiers.remove(md)
    bm = bmesh.new(); bm.from_mesh(c.data)
    bm.faces.ensure_lookup_table()
    kill = [f for f in bm.faces if not fmask[f.index]]
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    # keep only big pieces (no specks)
    bm.faces.ensure_lookup_table()
    seen = set(); comps = []
    for f in bm.faces:
        if f.index in seen:
            continue
        st = [f]; cp = []; seen.add(f.index)
        while st:
            g = st.pop(); cp.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen:
                        seen.add(h.index); st.append(h)
        comps.append(cp)
    small = [g for cp in comps if len(cp) < 200 for g in cp]
    bmesh.ops.delete(bm, geom=small, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    for _ in range(smooth):
        bmesh.ops.smooth_vert(bm, verts=[v for v in bm.verts if not v.is_boundary], factor=0.5,
                              use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * offset
    bm.to_mesh(c.data); bm.free()
    sd = c.modifiers.new("Sol", "SOLIDIFY")
    sd.thickness = thick; sd.offset = -1.0; sd.use_rim = True
    bpy.context.view_layer.objects.active = c
    bpy.ops.object.select_all(action="DESELECT"); c.select_set(True)
    bpy.ops.object.modifier_apply(modifier=sd.name)
    for p in c.data.polygons:
        p.use_smooth = True
    return c


def _set_uv(c, fn):
    me = c.data
    n = len(me.vertices)
    P = np.empty(n * 3); me.vertices.foreach_get("co", P); P = P.reshape(-1, 3)
    lv = np.empty(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", lv)
    uu, vv, rect = fn(P)
    # seam: faces whose loops straddle the back seam get u + 1 (second copy of the tile)
    lu = uu[lv].copy(); lvv = vv[lv]
    for p in me.polygons:
        s, e = p.loop_start, p.loop_start + p.loop_total
        seg = lu[s:e]
        if seg.max() - seg.min() > 0.5:
            seg[seg < 0.5] += 1.0
            lu[s:e] = seg
    UV = to_rect(lu, lvv, rect)
    me.uv_layers[0].data.foreach_set("uv", UV.ravel())


def outfit(ob, arm, work="/home/user/work/ser/outfit"):
    """add boots, bracers, belt and cape; returns the gear objects (already joined into ob)."""
    import os
    import bpy
    from PIL import Image
    os.makedirs(work, exist_ok=True)
    atlas = paint_atlas(2048)
    ap = os.path.join(work, "seraphine_gear.png")
    Image.fromarray((atlas * 255 + 0.5).astype(np.uint8)).save(ap)
    gm = _gear_material(ap)
    names, W = _vgroup_matrix(ob)
    me = ob.data
    n = len(me.vertices)
    P = np.empty(n * 3); me.vertices.foreach_get("co", P); P = P.reshape(-1, 3)
    F = [list(p.vertices) for p in me.polygons]

    def w(*bs):
        return sum(W[:, names.index(b)] for b in bs if b in names)
    # ---- robe colours + leggings in the base texture
    me.calc_loop_triangles()
    nt = len(me.loop_triangles)
    TV = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get("vertices", TV); TV = TV.reshape(-1, 3)
    TL = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get("loops", TL); TL = TL.reshape(-1, 3)
    LUV = np.empty(len(me.loops) * 2); me.uv_layers[0].data.foreach_get("uv", LUV); LUV = LUV.reshape(-1, 2)
    prot = protected_faces(P, TV, W, names)
    legv = (w("thigh_l", "calf_l", "thigh_r", "calf_r") > 0.6) & (P[:, 2] < 1.0)
    legf = legv[TV].all(1) & ~prot
    global ROBE_BASE
    ROBE_BASE = (LUV[TL[prot]], LUV[TL[legf]])
    bones = {b.name: (np.array(b.head_local), np.array(b.tail_local)) for b in arm.data.bones}
    legw = w("calf_l", "foot_l", "ball_l", "calf_r", "foot_r", "ball_r")
    armw = w("upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r")
    pz = np.array([P[f, 2].max() for f in F]); pmin = np.array([P[f, 2].min() for f in F])
    fleg = np.array([legw[f].min() for f in F])
    gear = []
    # ---- boots: lower legs + feet up to below the knee
    BOOT_TOP = 0.43
    sel = (fleg > 0.6) & (pz < BOOT_TOP)
    boots = _shell(ob, sel, 0.0045, 0.003, 4, "Ser_Boots")

    def boot_uv(Q):
        uu = np.zeros(len(Q)); vv = np.clip(Q[:, 2] / 0.48, 0, 1)
        for sd in "lr":
            a = bones["calf_" + sd][0]; b = bones["foot_" + sd][0]
            m = (Q[:, 0] > 0) if sd == "l" else (Q[:, 0] <= 0)
            u_, _ = ring_uv(Q[m], b, a, (0, -1, 0), RECT_BOOT, (0, 1))
            uu[m] = u_
        return uu, vv, RECT_BOOT
    _set_uv(boots, boot_uv); gear.append(boots)
    # ---- bracers: wrist to 60 % of the forearm
    fsel = np.zeros(len(F), bool)
    for sd in "lr":
        e, wr = bones["lowerarm_" + sd]
        ax = wr - e; L = np.linalg.norm(ax); axn = ax / L
        t = (P - e) @ axn / L                       # 0 elbow .. 1 wrist
        r = np.linalg.norm(P - e - np.outer(t * L, axn), axis=1)
        vm = (t > 0.40) & (t < 0.98) & (r < 0.06) & (w("lowerarm_" + sd, "hand_" + sd) > 0.6)
        fsel |= np.array([vm[f].all() for f in F])
    bracers = _shell(ob, fsel, 0.004, 0.003, 3, "Ser_Bracers")

    def br_uv(Q):
        uu = np.zeros(len(Q)); vv = np.zeros(len(Q))
        for sd in "lr":
            e, wr = bones["lowerarm_" + sd]
            m = (Q[:, 0] > 0) if sd == "l" else (Q[:, 0] <= 0)
            L = np.linalg.norm(wr - e)
            u_, v_ = ring_uv(Q[m], e, wr, (0, -1, 0), RECT_BRACER, (0.40 * L, 0.98 * L))
            uu[m] = u_; vv[m] = v_
        return uu, vv, RECT_BRACER
    _set_uv(bracers, br_uv); gear.append(bracers)
    # ---- belt on the corset waist
    B0, B1 = 1.195, 1.245
    vm = (P[:, 2] > B0 - 0.003) & (P[:, 2] < B1 + 0.003) & (armw < 0.05) & (np.hypot(P[:, 0], P[:, 1] - 0.01) < 0.13)
    bsel = np.array([vm[f].all() for f in F])
    belt = _shell(ob, bsel, 0.005, 0.004, 2, "Ser_Belt")

    def belt_uv(Q):
        uu, _ = ring_uv(Q, (0, 0.01, B0), (0, 0.01, B1), (0, -1, 0), RECT_BELT, (0, 1))
        vv = np.clip((Q[:, 2] - B0) / (B1 - B0), 0, 1)
        return uu, vv, RECT_BELT
    _set_uv(belt, belt_uv); gear.append(belt)
    # ---- cape
    cape = make_cape(P, armw, names, W, gm)
    gear.append(cape)
    for g in gear:
        g.data.materials.clear()
        g.data.materials.append(gm)
    # join into the body mesh (material 1 = gear)
    if gm.name not in [m.name for m in ob.data.materials if m]:
        ob.data.materials.append(gm)
    bpy.ops.object.select_all(action="DESELECT")
    for g in gear:
        g.select_set(True)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.join()
    print("OUTFIT gear joined; verts", len(ob.data.vertices), "polys", len(ob.data.polygons))
    return gm


def make_cape(P, armw, names, W, gm, rows=30, cols=34):
    """cape hanging from the shoulders behind the back; weights copied from the nearest
    body vertex so it follows the dress/back exactly."""
    import bpy
    from mathutils import kdtree
    body = np.nonzero(armw < 0.05)[0]
    Pb = P[body]
    TOP, BOT = 1.50, 1.13
    grid = np.zeros((rows, cols, 3))
    # body back profile: per (x, z) bin the max y (back is +y)
    for i in range(rows):
        v = i / (rows - 1)
        half = 0.145 + 0.080 * v ** 0.7
        for j in range(cols):
            u = j / (cols - 1)
            x = (u - 0.5) * 2 * half
            bot = BOT - 0.10 * (1 - abs(2 * u - 1)) ** 1.5      # pointed hem
            grid[i, j, 0] = x; grid[i, j, 2] = TOP + (bot - TOP) * v
    # y: hang from the most protruding point above (gravity) + clearance + folds
    zb = np.round(Pb[:, 2] / 0.02).astype(int)
    for j in range(cols):
        prev = -1.0
        for i in range(rows):
            x, z = grid[i, j, 0], grid[i, j, 2]
            m = (np.abs(Pb[:, 0] - x) < 0.035) & (np.abs(Pb[:, 2] - z) < 0.03)
            yb = Pb[m, 1].max() if m.any() else prev
            if i == 0:
                # top edge wraps over the shoulders: a bit forward at the sides
                yb = yb
            dz = (TOP - BOT) / (rows - 1)
            prev = max(yb, prev - 0.22 * dz) if i > 0 else yb
            grid[i, j, 1] = prev + 0.009 + 0.012 * (i / (rows - 1)) ** 1.5
    u = np.linspace(0, 1, cols)
    for i in range(rows):
        v = i / (rows - 1)
        grid[i, :, 1] += 0.010 * v ** 1.2 * np.sin(u * 2 * np.pi * 3.5) ** 2
    # light smoothing along columns
    for _ in range(3):
        grid[1:-1, :, 1] = (grid[:-2, :, 1] + 2 * grid[1:-1, :, 1] + grid[2:, :, 1]) / 4
        grid[:, 1:-1, 1] = (grid[:, :-2, 1] + 2 * grid[:, 1:-1, 1] + grid[:, 2:, 1]) / 4
    V = grid.reshape(-1, 3)
    Fq = []
    for i in range(rows - 1):
        for j in range(cols - 1):
            a = i * cols + j
            Fq.append((a, a + cols, a + cols + 1, a + 1))
    me = bpy.data.meshes.new("Ser_Cape")
    me.from_pydata(V.tolist(), [], Fq)
    me.update()
    uvl = me.uv_layers.new(name="UVMap")
    UV = []
    for p in me.polygons:
        for li in p.loop_indices:
            k = me.loops[li].vertex_index
            i, j = divmod(k, cols)
            UV.append((RECT_CAPE[0] + RECT_CAPE[2] * j / (cols - 1), RECT_CAPE[1] + RECT_CAPE[3] * (1 - i / (rows - 1))))
    uvl.data.foreach_set("uv", np.array(UV).ravel())
    ob = bpy.data.objects.new("Ser_Cape", me)
    bpy.context.scene.collection.objects.link(ob)
    for p in me.polygons:
        p.use_smooth = True
    # weights from the nearest body vertices (inverse-distance over 8)
    kd = kdtree.KDTree(len(body))
    for k, idx in enumerate(body):
        kd.insert(P[idx], k)
    kd.balance()
    groups = [ob.vertex_groups.new(name=nm) for nm in names]
    Wc = np.zeros((len(V), len(names)))
    for k, co in enumerate(V):
        hits = kd.find_n(co, 8)
        ws = np.array([1.0 / max(h[2], 1e-3) for h in hits])
        for (cv, ci, d), wt in zip(hits, ws):
            Wc[k] += W[body[ci]] * wt
        Wc[k] /= ws.sum()
    # top rows ride on the chest/shoulders only
    for k in range(cols * 3):
        tot = Wc[k].sum()
        keep = [names.index(b) for b in ("spine_03", "clavicle_l", "clavicle_r") if b in names]
        nw = np.zeros(len(names)); nw[keep] = Wc[k][keep]
        if nw.sum() < 1e-6:
            nw[names.index("spine_03")] = 1
        Wc[k] = nw / nw.sum() * tot
    Wc /= np.maximum(Wc.sum(1, keepdims=True), 1e-9)
    for gi, g in enumerate(groups):
        idx = np.nonzero(Wc[:, gi] > 1e-4)[0]
        for k in idx:
            g.add([int(k)], float(Wc[k, gi]), "REPLACE")
    sd = ob.modifiers.new("Sol", "SOLIDIFY")
    sd.thickness = 0.004; sd.offset = 0.0
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True)
    bpy.ops.object.modifier_apply(modifier=sd.name)
    return ob
