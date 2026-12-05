"""Tiny offline painter for the item / skill icons (see icons.py).

Each icon is a stack of shapes (polygons, strokes, circles). Every shape gets
a height field from its distance to the edge (round pillow, sharp ridge or a
flat plate with a bevelled rim), procedural surface detail (wood grain,
brushed steel, leather, weave...), and is lit by one key light from the top
left with diffuse, specular and - for metals - a sky/ground environment
reflection. Shapes cast a soft shadow on what is below them, get a dark
outline, and the whole icon a drop shadow. Rendered at 4x and downsampled.

Shapes flagged `tint=True` are painted in neutral grey into a separate layer
which the game multiplies by the item's colour, so one icon serves every
item of that type (a red cloak and a blue cloak). The layers are written as
<id>.png (under), <id>_t.png (tint) and <id>_o.png (over), all optional
except the first.
"""
import math
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

SS = 4
OUT = 128
S = OUT * SS
OUTLINE = (0.06, 0.045, 0.07)
LIGHT = np.array([-0.55, -0.75, 0.95])
LIGHT = LIGHT / np.linalg.norm(LIGHT)
HALF = LIGHT + np.array([0.0, 0.0, 1.0])
HALF = HALF / np.linalg.norm(HALF)

_rng = np.random.default_rng(7)
_noise_cache = {}


def noise(cells, seed=0, sx=1.0, sy=1.0, angle=0.0):
    """Smooth value noise in 0..1 over the canvas; `cells` = features across."""
    key = (cells, seed, sx, sy, round(angle, 3))
    if key in _noise_cache:
        return _noise_cache[key]
    rng = np.random.default_rng(1000 + seed)
    n = max(2, int(cells * 2))
    g = rng.random((n * 2 + 4, n * 2 + 4)).astype(np.float32)
    img = Image.fromarray((g * 255).astype(np.uint8)).resize((S * 2, S * 2), Image.BICUBIC)
    a = np.asarray(img, dtype=np.float32) / 255.0
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    ca, sa = math.cos(angle), math.sin(angle)
    u = ((xx - S / 2) * ca - (yy - S / 2) * sa) / sx + S
    v = ((xx - S / 2) * sa + (yy - S / 2) * ca) / sy + S
    u = np.clip(u, 0, S * 2 - 1).astype(np.int32)
    v = np.clip(v, 0, S * 2 - 1).astype(np.int32)
    out = a[v, u]
    _noise_cache[key] = out
    return out


def fbm(cells, seed=0, sx=1.0, sy=1.0, angle=0.0):
    return (noise(cells, seed, sx, sy, angle) * 0.55 + noise(cells * 2, seed + 1, sx, sy, angle) * 0.28
            + noise(cells * 4, seed + 2, sx, sy, angle) * 0.17)


# ------------------------------------------------------------------ geometry
def _px(p):
    return (p[0] * S, p[1] * S)


def mask_poly(pts):
    im = Image.new("L", (S, S), 0)
    ImageDraw.Draw(im).polygon([_px(p) for p in pts], fill=255)
    return np.asarray(im, dtype=np.float32) / 255.0


def mask_stroke(pts, w):
    im = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(im)
    wp = w * S
    pp = [_px(p) for p in pts]
    d.line(pp, fill=255, width=max(1, int(wp)), joint="curve")
    for p in (pp[0], pp[-1]):
        d.ellipse([p[0] - wp / 2, p[1] - wp / 2, p[0] + wp / 2, p[1] + wp / 2], fill=255)
    return np.asarray(im, dtype=np.float32) / 255.0


def mask_circle(c, r):
    im = Image.new("L", (S, S), 0)
    ImageDraw.Draw(im).ellipse([(c[0] - r) * S, (c[1] - r) * S, (c[0] + r) * S, (c[1] + r) * S], fill=255)
    return np.asarray(im, dtype=np.float32) / 255.0


def mask_ellipse(c, rx, ry):
    im = Image.new("L", (S, S), 0)
    ImageDraw.Draw(im).ellipse([(c[0] - rx) * S, (c[1] - ry) * S, (c[0] + rx) * S, (c[1] + ry) * S], fill=255)
    return np.asarray(im, dtype=np.float32) / 255.0


def mask_ring(c, r, w):
    return np.clip(mask_circle(c, r + w / 2) - mask_circle(c, r - w / 2), 0, 1)


def arc_pts(c, r, a0, a1, n=40):
    return [(c[0] + math.cos(a0 + (a1 - a0) * i / n) * r, c[1] + math.sin(a0 + (a1 - a0) * i / n) * r) for i in range(n + 1)]


def mask_arc(c, r, a0, a1, w):
    return mask_stroke(arc_pts(c, r, a0, a1), w)


# ------------------------------------------------------------------ materials
MATS = {
    #           albedo                metal  rough-ish: (ks, shininess)   env
    "steel":   ((0.62, 0.66, 0.73), True, (0.9, 70.0), 1.0),
    "dsteel":  ((0.30, 0.32, 0.37), True, (0.8, 60.0), 0.8),
    "gold":    ((1.00, 0.74, 0.28), True, (1.0, 80.0), 1.0),
    "silver":  ((0.85, 0.87, 0.92), True, (1.0, 90.0), 1.0),
    "bronze":  ((0.78, 0.48, 0.24), True, (0.8, 50.0), 0.8),
    "wood":    ((0.50, 0.31, 0.16), False, (0.18, 12.0), 0.0),
    "dwood":   ((0.30, 0.18, 0.10), False, (0.2, 12.0), 0.0),
    "leather": ((0.44, 0.26, 0.14), False, (0.3, 18.0), 0.0),
    "cloth":   ((0.80, 0.80, 0.80), False, (0.06, 6.0), 0.0),
    "gem":     ((0.80, 0.80, 0.80), False, (1.3, 140.0), 0.0),
    "glass":   ((0.85, 0.92, 1.00), False, (1.4, 160.0), 0.0),
    "liquid":  ((0.80, 0.80, 0.80), False, (1.0, 90.0), 0.0),
    "bone":    ((0.92, 0.87, 0.74), False, (0.35, 24.0), 0.0),
    "stone":   ((0.44, 0.42, 0.47), False, (0.15, 10.0), 0.0),
    "paper":   ((0.94, 0.88, 0.74), False, (0.08, 8.0), 0.0),
    "plain":   ((0.80, 0.80, 0.80), False, (0.35, 24.0), 0.0),
    "flesh":   ((0.80, 0.80, 0.80), False, (0.5, 30.0), 0.0),
    "fur":     ((0.80, 0.80, 0.80), False, (0.05, 6.0), 0.0),
}


def env_color(ry, base):
    """Sky above, a dark horizon band, warm ground below - the classic
    painted-metal reflection. ry: reflected vector y (image down = +)."""
    sky = np.array([1.0, 1.0, 1.05])
    hor = np.array([0.12, 0.12, 0.16])
    gnd = np.array([0.55, 0.45, 0.38])
    t = ry[..., None]
    up = np.clip(-t, 0, 1)
    dn = np.clip(t, 0, 1)
    c = hor * (1 - up - dn) + sky * up + gnd * dn
    band = np.exp(-((t - 0.05) ** 2) / 0.004)
    c = c * (1 - band * 0.6)
    return c * np.array(base)


class Shape:
    def __init__(self, mask, mat="plain", color=None, tint=False, bevel=0.035, profile="round", height=1.0,
                 outline=0.012, shadow=True, grain_angle=0.0, alpha=1.0, emissive=0.0, detail=1.0, seed=0, glow=False):
        self.mask = mask
        self.mat = mat
        self.color = color
        self.tint = tint
        self.bevel = bevel
        self.profile = profile
        self.height = height
        self.outline = outline
        self.shadow = shadow
        self.grain_angle = grain_angle
        self.alpha = alpha
        self.emissive = emissive
        self.detail = detail
        self.seed = seed
        self.glow = glow


def _shade(sh: Shape):
    m = sh.mask
    inside = m > 0.5
    d = ndimage.distance_transform_edt(inside).astype(np.float32)
    bw = max(1.0, sh.bevel * S)
    t = np.clip(d / bw, 0, 1)
    if sh.profile == "round":
        h = np.sqrt(np.clip(1 - (1 - t) ** 2, 0, 1))
    elif sh.profile == "ridge":
        h = t
    elif sh.profile == "dome":
        h = np.sqrt(np.clip(1 - (1 - t) ** 2, 0, 1)) ** 0.7
    else:  # plate: thin bevel then flat
        h = np.clip(t * 3.0, 0, 1)
        h = h * h * (3 - 2 * h)
    h = h * bw * sh.height
    mat = MATS[sh.mat]
    albedo = np.array(sh.color if sh.color is not None else mat[0], dtype=np.float32)
    if sh.tint:
        albedo = np.array((0.86, 0.86, 0.86), dtype=np.float32)
    k = sh.detail
    a = sh.grain_angle
    tex = np.ones((S, S), np.float32)
    if sh.mat in ("wood", "dwood"):
        g = noise(3, sh.seed + 3, sx=14.0, sy=1.0, angle=a)
        rings = 0.5 + 0.5 * np.sin(g * 40.0)
        tex = 0.78 + 0.3 * rings * k
        h = h + (rings * 1.2 + fbm(20, sh.seed + 9, 1.0, 1.0) * 0.8) * k
    elif sh.mat in ("steel", "dsteel", "silver"):
        b = noise(4, sh.seed + 5, sx=40.0, sy=0.5, angle=a)
        tex = 0.9 + 0.16 * b * k
        h = h + b * 0.5 * k
    elif sh.mat in ("gold", "bronze"):
        tex = 0.92 + 0.12 * fbm(10, sh.seed + 4) * k
    elif sh.mat == "leather":
        f = fbm(30, sh.seed + 7)
        tex = 0.82 + 0.28 * f * k
        h = h + f * 2.0 * k
    elif sh.mat in ("cloth", "fur"):
        yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
        weave = (np.sin(xx * 0.9) * np.sin(yy * 0.9)) * 0.5 + 0.5
        f = fbm(8, sh.seed + 11)
        tex = (0.86 + 0.1 * weave * k) * (0.85 + 0.25 * f * k)
        h = h + weave * 0.8 * k
    elif sh.mat == "stone":
        f = fbm(10, sh.seed + 13)
        tex = 0.7 + 0.45 * f * k
        h = h + f * 6.0 * k
    elif sh.mat == "bone":
        f = fbm(12, sh.seed + 15)
        tex = 0.85 + 0.18 * f * k
        h = h + f * 1.5 * k
    elif sh.mat == "paper":
        tex = 0.9 + 0.12 * fbm(16, sh.seed + 17) * k
    hy, hx = np.gradient(ndimage.gaussian_filter(h, 1.2))
    n = np.dstack([-hx, -hy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    diff = np.clip(n @ LIGHT, 0, 1)
    spec = np.clip(n @ HALF, 0, 1) ** mat[2][1] * mat[2][0]
    rgb = albedo[None, None, :] * tex[..., None]
    # top-to-bottom value gradient over the shape's own bounds
    ys = np.where(inside.any(axis=1))[0]
    if ys.size:
        y0, y1 = ys[0], ys[-1] + 1
        yy = np.arange(S, dtype=np.float32)[:, None]
        grad = 1.12 - 0.3 * np.clip((yy - y0) / max(1, y1 - y0), 0, 1)
    else:
        grad = 1.0
    if mat[1]:
        ry = 2 * n[..., 2] * n[..., 1]  # reflect(view) y
        env = env_color(ry, albedo * tex[..., None] * 0.0 + albedo) * tex[..., None]
        col = rgb * (0.18 + 0.35 * diff[..., None]) + env * 0.75 * mat[3]
    else:
        col = rgb * (0.42 + 0.72 * diff[..., None])
    col = col * grad if np.isscalar(grad) else col * grad[..., None]
    if sh.mat == "gem":
        # inner light: brighter towards the middle, deep colour at the rim
        core = np.clip(t, 0, 1) ** 0.8
        col = col * (0.55 + 0.8 * core[..., None]) + albedo * 0.25 * core[..., None]
    if sh.mat == "liquid":
        core = np.clip(t, 0, 1)
        col = col * (0.6 + 0.6 * core[..., None])
    if sh.emissive > 0:
        col = col + albedo * sh.emissive
    alpha = m * sh.alpha
    if sh.mat == "glass":
        rim = 1 - np.clip(t * 2.2, 0, 1)
        alpha = m * np.clip(0.28 + rim * 0.55, 0, 1) * sh.alpha
    spec = spec * m
    return np.clip(col, 0, 1.4), alpha, spec


def _over(dst, rgb, a):
    a = a[..., None]
    dst[..., :3] = rgb * a + dst[..., :3] * (1 - a)
    dst[..., 3:] = a + dst[..., 3:] * (1 - a)


def _glow(dst, mask, color, strength=1.0):
    blur = ndimage.gaussian_filter(mask, S * 0.05)
    a = np.clip(blur * strength * 0.7, 0, 0.8) ** 1.3
    _over(dst, np.array(color, np.float32)[None, None, :] * np.ones((S, S, 1), np.float32), a)


class Icon:
    def __init__(self):
        self.shapes = []

    def add(self, mask, **kw):
        self.shapes.append(Shape(mask, **kw))
        return self

    # convenience wrappers
    def poly(self, pts, **kw):
        return self.add(mask_poly(pts), **kw)

    def stroke(self, pts, w, **kw):
        return self.add(mask_stroke(pts, w), **kw)

    def circle(self, c, r, **kw):
        return self.add(mask_circle(c, r), **kw)

    def ellipse(self, c, rx, ry, **kw):
        return self.add(mask_ellipse(c, rx, ry), **kw)

    def ring(self, c, r, w, **kw):
        return self.add(mask_ring(c, r, w), **kw)

    def arc(self, c, r, a0, a1, w, **kw):
        return self.add(mask_arc(c, r, a0, a1, w), **kw)

    def glow(self, mask, color, strength=1.0, tint=False):
        self.shapes.append(Shape(mask, color=color, tint=tint, glow=True, alpha=strength, outline=0, shadow=False))
        return self

    def render(self):
        layers = {"under": np.zeros((S, S, 4), np.float32), "tint": np.zeros((S, S, 4), np.float32),
                  "over": np.zeros((S, S, 4), np.float32)}
        phase = "under"
        total = np.zeros((S, S), np.float32)
        for sh in self.shapes:
            if not sh.glow:
                total = np.maximum(total, sh.mask)
        # drop shadow of the whole icon
        ds = ndimage.shift(ndimage.gaussian_filter(total, S * 0.018), (S * 0.022, S * 0.014), order=1)
        _over(layers["under"], np.zeros((S, S, 3), np.float32), ds * 0.55)
        for sh in self.shapes:
            if sh.tint:
                phase = "tint"
            elif phase == "tint":
                phase = "over"
            dst = layers[phase]
            if sh.glow:
                _glow(dst, sh.mask, (0.86, 0.86, 0.86) if sh.tint else sh.color, sh.alpha)
                continue
            # what lies underneath (for the cast shadow) lives in all layers so far
            base_layer = layers["under"] if phase == "tint" else dst
            if sh.shadow:
                cs = ndimage.shift(ndimage.gaussian_filter(sh.mask, S * 0.012), (S * 0.016, S * 0.01), order=1)
                cs = cs * (1 - sh.mask) * 0.45
                if phase == "over":
                    cover = np.clip(layers["under"][..., 3] + layers["tint"][..., 3] + dst[..., 3], 0, 1)
                    _over(dst, np.zeros((S, S, 3), np.float32), cs * cover)
                else:
                    base_layer[..., :3] *= (1 - cs)[..., None]
            if sh.outline > 0:
                dout = ndimage.distance_transform_edt(sh.mask < 0.5).astype(np.float32)
                ol = np.clip((sh.outline * S - dout) / 2.0 + 0.5, 0, 1) * (1 - sh.mask)
                ol = np.maximum(ol, 0)
                _over(base_layer, np.array(OUTLINE, np.float32)[None, None, :] * np.ones((S, S, 1), np.float32), ol * 0.95 * sh.alpha)
            col, a, spec = _shade(sh)
            _over(dst, col, a)
            if sh.tint:
                _over(layers["over"], np.ones((S, S, 3), np.float32), np.clip(spec, 0, 1) * 0.85)
            else:
                dst[..., :3] += (spec[..., None] * a[..., None]) * np.array([1.0, 0.98, 0.94])
        return layers


def to_image(layer):
    rgb = np.clip(layer[..., :3], 0, 1)
    a = np.clip(layer[..., 3], 0, 1)
    pre = np.dstack([rgb, a])  # rgb already premultiplied by construction
    im = Image.fromarray((pre * 255 + 0.5).astype(np.uint8), "RGBA")
    im = im.resize((OUT, OUT), Image.LANCZOS)
    arr = np.asarray(im, dtype=np.float32) / 255.0
    al = arr[..., 3:]
    straight = np.where(al > 0.003, arr[..., :3] / np.maximum(al, 1e-4), 0)
    out = np.dstack([np.clip(straight, 0, 1), al])
    return Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA")


def is_empty(layer):
    return float(layer[..., 3].max()) < 0.004
