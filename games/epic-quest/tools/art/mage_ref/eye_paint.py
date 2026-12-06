"""Repaints the eyes of the grafted head on the baked face texture.

The source scan has dull grey irises glancing to the side, with a studio
highlight baked in. Each eye opening is detected in the planar face island,
then repainted: clean sclera with lid shading, and a new centred iris
(limbal ring, radial fibres, pupil, catch-light). Pure numpy + PIL.

  python3 eye_paint.py <in.png> <out.png> x0,y0,x1,y1 x0,y0,x1,y1   (offline test)
"""
import math
import sys

import numpy as np
from PIL import Image, ImageFilter

IRIS = np.array([0.14, 0.28, 0.56])        # sRGB, sapphire blue
IRIS_IN = np.array([0.36, 0.52, 0.76])
LIMBAL = np.array([0.07, 0.10, 0.20])


def _blur(m, r):
    im = Image.fromarray((np.clip(m, 0, 1) * 255).astype(np.uint8))
    return np.asarray(im.filter(ImageFilter.GaussianBlur(float(r))), np.float32) / 255.0


def _largest(mask):
    from scipy import ndimage
    lab, n = ndimage.label(mask)
    if n == 0:
        return mask
    sizes = ndimage.sum(mask, lab, range(1, n + 1))
    k = int(np.argmax(sizes)) + 1
    return ndimage.binary_fill_holes(lab == k)


def opening_mask(crop):
    r, g, b = crop[..., 0], crop[..., 1], crop[..., 2]
    warm = r - b
    lum = crop.mean(2)
    # eye white / iris: much less red than the skin around it
    m = (warm < 0.11) & (lum > 0.18) | (lum < 0.33) & (warm < 0.14)
    from scipy import ndimage
    m = ndimage.binary_opening(m, iterations=2)
    m = _largest(m)
    m = ndimage.binary_closing(m, iterations=3)
    m = ndimage.binary_fill_holes(m)
    # clean almond: smooth polynomial upper / lower lid curves
    ys, xs = np.nonzero(m)
    if len(xs) < 200:
        return m
    ox0, ox1 = np.percentile(xs, 0.5), np.percentile(xs, 99.5)
    cols = np.arange(int(ox0), int(ox1) + 1)
    tops, bots, cw = [], [], []
    for c in cols:
        yy = np.nonzero(m[:, c])[0]
        if len(yy):
            tops.append(yy.min()); bots.append(yy.max()); cw.append(c)
    cw = np.array(cw, np.float32); u = (cw - ox0) / (ox1 - ox0) * 2 - 1
    tops = np.array(tops, np.float32); bots = np.array(bots, np.float32)
    mid = (tops + bots) / 2
    k = max(3, len(u) // 12)
    yl, yr = float(mid[:k].mean()), float(mid[-k:].mean())      # corner heights
    line = lambda uu: yl + (yr - yl) * (uu + 1) / 2
    # lids meet at the corners: y = line(u) -/+ (a (1 - u^2) + b u (1 - u^2)) ** shaped
    def fit(vals, sign):
        d = (np.asarray(vals) - line(u)) * sign
        A = np.stack([(1 - u ** 2) ** 0.7, u * (1 - u ** 2) ** 0.7], 1)
        coef, *_ = np.linalg.lstsq(A, d, rcond=None)
        return coef
    ct, cb = fit(tops, -1), fit(bots, 1)
    hh, ww = m.shape
    X = np.arange(ww, dtype=np.float32); U = np.clip((X - ox0) / (ox1 - ox0) * 2 - 1, -1, 1)
    ins = (X >= ox0) & (X <= ox1)
    B = np.stack([(1 - U ** 2) ** 0.7, U * (1 - U ** 2) ** 0.7], 1)
    yt = line(U) - B @ ct; yb = line(U) + B @ cb
    Y = np.arange(hh, dtype=np.float32)[:, None]
    return (Y >= yt[None, :]) & (Y <= yb[None, :]) & ins[None, :] & (yb > yt)[None, :]


def paint_eye(img, box, nasal_right, seed=0, R=None, detect=None):
    """img: HxWx3 sRGB float (modified in place). box: x0, y0, x1, y1 px.
    nasal_right: True if the nose is to the right of this eye in the image."""
    x0, y0, x1, y1 = box
    crop = img[y0:y1, x0:x1].copy()
    m = opening_mask((img if detect is None else detect)[y0:y1, x0:x1])
    ys, xs = np.nonzero(m)
    if len(xs) < 200:
        return None
    ox0, ox1 = np.percentile(xs, 1), np.percentile(xs, 99)
    W = ox1 - ox0
    cx = ox0 + W * (0.53 if nasal_right else 0.47)
    col = m[:, int(cx)]
    cys = np.nonzero(col)[0]
    top, bot = cys.min(), cys.max()
    H = bot - top
    # the scan's eyes are opened very wide (staring look): paint the upper lid
    # lower by LID of the opening height, then tuck the iris under it
    LID = 0.20
    hh_, ww_ = m.shape
    Yg = np.arange(hh_)[:, None]
    tops_c = np.array([np.nonzero(m[:, c])[0].min() if m[:, c].any() else hh_ for c in range(ww_)])
    bots_c = np.array([np.nonzero(m[:, c])[0].max() if m[:, c].any() else -1 for c in range(ww_)])
    span = np.clip(bots_c - tops_c, 0, None)
    new_top = tops_c + LID * span
    lid_m = m & (Yg < new_top[None, :])
    m = m & ~lid_m
    top = top + LID * H; H = H * (1 - LID)
    R = R or W * 0.27
    cy = top + R * 0.86
    hh, ww = m.shape
    Y, X = np.mgrid[0:hh, 0:ww].astype(np.float32)
    # --- sclera: soft off-white, darker towards the corners and under the upper lid
    scl = np.array([0.94, 0.92, 0.92])
    dxn = np.abs(X - (ox0 + ox1) / 2) / (W / 2)
    soft = _blur(m.astype(np.float32), 3.0)
    shade = 1 - 0.20 * np.clip(dxn, 0, 1) ** 2.2
    edge = 1 - _blur(m.astype(np.float32), H * 0.18)       # near the lids
    shade *= 1 - 0.22 * np.clip(edge * 1.6, 0, 1)
    # upper-lid shadow
    shade *= 1 - 0.22 * np.clip(1 - (Y - top) / (H * 0.45), 0, 1)
    sclera = scl[None, None, :] * shade[..., None]
    sclera = sclera * np.array([1.0, 0.97, 0.96])[None, None, :] ** (1 + 2 * np.clip(dxn, 0, 1)[..., None])  # a touch of pink at the corners
    # --- iris
    rr = np.hypot(X - cx, Y - cy) / R
    th = np.arctan2(Y - cy, X - cx)
    rng = np.random.default_rng(seed)
    nf = 96
    ph = rng.uniform(0, 2 * np.pi, 4)
    noise = rng.normal(0, 1, (64, 720)).astype(np.float32)
    noise = np.asarray(Image.fromarray(noise).resize((720, 64), Image.BILINEAR))
    ri = np.clip((np.clip(rr, 0, 0.999) * 63).astype(int), 0, 63)
    ti = ((th + np.pi) / (2 * np.pi) * 719).astype(int)
    streak = noise[ri // 8 * 0 + (ri // 16), ti]       # radial streaks (slow along r)
    fib = (0.5 + 0.12 * np.sin(th * nf + ph[0]) + 0.08 * np.sin(th * 37 + 3 * rr + ph[1])
           + 0.16 * streak)
    t = np.clip(rr, 0, 1)
    iris = IRIS_IN[None, None, :] * (1 - t[..., None]) ** 1.5 + IRIS[None, None, :] * (1 - (1 - t[..., None]) ** 1.5)
    iris = iris * (0.70 + 0.50 * fib[..., None])
    # warm ring around the pupil (heterochromia-free, just depth)
    warm = np.exp(-((rr - 0.40) / 0.08) ** 2)[..., None] * 0.35
    iris = iris * (1 - warm) + np.array([0.55, 0.50, 0.42]) * iris.mean(-1, keepdims=True) * 1.4 * warm
    # collarette ring + limbal ring
    iris *= (1 - 0.18 * np.exp(-((rr - 0.52) / 0.06) ** 2))[..., None]
    lim = np.clip((rr - 0.80) / 0.20, 0, 1) ** 1.4
    iris = iris * (1 - lim[..., None]) + LIMBAL[None, None, :] * lim[..., None]
    # pupil
    pup = np.clip((0.27 - rr) / 0.03, 0, 1)
    iris = iris * (1 - pup[..., None]) + np.array([0.02, 0.02, 0.03]) * pup[..., None]
    # upper lid shadow on the iris
    iris *= (1 - 0.45 * np.clip(1 - (Y - (cy - R)) / (R * 0.9), 0, 1))[..., None]
    a_iris = np.clip((1.0 - rr) / 0.035, 0, 1)
    eye = sclera * (1 - a_iris[..., None]) + iris * a_iris[..., None]
    # catch-light (upper left of the pupil) + faint lower reflection
    hl = np.exp(-(((X - (cx - 0.32 * R)) ** 2 + (Y - (cy - 0.36 * R)) ** 2) / (2 * (0.11 * R) ** 2)))
    hl2 = np.exp(-(((X - (cx + 0.30 * R)) ** 2 + (Y - (cy + 0.42 * R)) ** 2) / (2 * (0.07 * R) ** 2))) * 0.35
    eye = eye + (1 - eye) * np.clip(hl + hl2, 0, 1)[..., None]
    # composite inside the opening (feathered, keeps the lash line of the source)
    a = _blur(m.astype(np.float32) * 1.0, 1.6)
    a = np.clip((a - 0.25) / 0.6, 0, 1)
    eye = np.stack([_blur(eye[..., k], 0.8) for k in range(3)], -1)
    # lower the upper lid: warp the lid/lash rows down by LID * span per column
    warped = crop.copy()
    for c in range(ww_):
        if span[c] <= 0:
            continue
        t0 = tops_c[c]; D = LID * span[c]
        L = min(1.6 * span[c], t0 - 2)
        if L <= D + 2:
            continue
        ys_ = np.arange(int(t0 - L), int(min(hh_ - 1, t0 + D)) + 1)
        # destination y <- source y: y = s + D * smoothstep(t0 - L, t0, s) (monotonic)
        src = np.linspace(t0 - L, t0, 400)
        k_ = np.clip((src - (t0 - L)) / L, 0, 1); dst = src + D * k_ * k_ * (3 - 2 * k_)
        sy = np.interp(ys_, dst, src)
        y0_ = np.floor(sy).astype(int); f_ = (sy - y0_)[:, None]
        warped[ys_, c] = crop[y0_, c] * (1 - f_) + crop[np.minimum(y0_ + 1, hh_ - 1), c] * f_
    out = warped * (1 - a[..., None]) + eye * a[..., None]
    # soft contact shadow under the lash line
    sh = np.zeros(m.shape, np.float32)
    for c in range(ww_):
        if m[:, c].any():
            yt_ = int(np.nonzero(m[:, c])[0].min())
            sh[yt_:yt_ + 6, c] = 1.0
    sh = _blur(sh, 2.0) * m
    out = out * (1 - 0.35 * sh[..., None])
    img[y0:y1, x0:x1] = out
    return dict(open=(int(ox0), int(ox1), int(top), int(bot)), centre=(round(float(cx)), round(float(cy))), R=round(float(R)))


def opening_width(img, box):
    x0, y0, x1, y1 = box
    m = opening_mask(img[y0:y1, x0:x1])
    xs = np.nonzero(m)[1]
    return float(np.percentile(xs, 99) - np.percentile(xs, 1)) if len(xs) > 200 else None


def paint_eyes(img, boxes, detect=None):
    """boxes: [image-left eye, image-right eye]; one shared iris size.
    detect: optional image used only to find the eye openings."""
    det = img if detect is None else detect
    ws = [w for w in (opening_width(det, b) for b in boxes) if w]
    R = 0.295 * (sum(ws) / len(ws)) if ws else None
    return [paint_eye(img, b, nasal_right=(i == 0), seed=i, R=R, detect=det) for i, b in enumerate(boxes)]


if __name__ == "__main__":
    im = np.asarray(Image.open(sys.argv[1]).convert("RGB"), np.float32) / 255.0
    im = im.copy()
    boxes = [tuple(int(v) for v in b.split(",")) for b in sys.argv[3:5]]
    print(paint_eyes(im, boxes))
    Image.fromarray((np.clip(im, 0, 1) * 255 + 0.5).astype(np.uint8)).save(sys.argv[2])
