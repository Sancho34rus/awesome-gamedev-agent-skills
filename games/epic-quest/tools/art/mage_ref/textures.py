"""PBR texture sets for the reference mage (numpy, no Blender needed).

  python3 tools/art/mage_ref/textures.py [RES]      (RES = 2048 default)

Writes art_src/characters/mage_female/textures/:
  T_Mage_Outfit_{BaseColor,Normal,ORM,Emissive}.png  - one atlas for all clothes,
      armour, jewellery and the staff (regions in common.REG)
  T_Mage_Head_{BaseColor,Normal,ORM}.png             - face (re-packed 2x),
      neck, eyes and brows in one atlas
  T_Mage_Hair_{BaseColor,Normal,ORM}.png             - base hair + strand locks
ORM = R ambient occlusion, G roughness, B metallic (glTF convention).
"""
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
# common imports bpy; keep the layout constants without it
_src = open(os.path.join(HERE, "common.py")).read()
_ns = {}
exec(_src[_src.index("ATLAS = 4096"):_src.index("def reg_uv")], _ns)
REG, ATLAS = _ns["REG"], _ns["ATLAS"]
GAME = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(GAME, "art_src", "characters", "mage_female", "textures")
GAME_TEX = os.path.join(GAME, "assets", "textures", "heroes")
QSRC = os.environ.get("HERO_SRC", "/home/user/work/q")
RES = int(sys.argv[1]) if len(sys.argv) > 1 else 2048
K = RES / ATLAS
rng = np.random.default_rng(11)

# ------------------------------------------------------------------ palette (sRGB)
SKIN = (0.93, 0.70, 0.60)
HAIR = (0.72, 0.70, 0.83)        # moon-silver with a lavender cast
EYE = (0.22, 0.48, 0.96)        # deep sapphire (was a pale glowing cyan)
BOOT_LEATHER = (0.17, 0.10, 0.24)
LIPS = (0.72, 0.17, 0.27, 1.0)
SHADOW = (0.50, 0.30, 0.68, 0.55)
PRIMARY = (0.10, 0.12, 0.30)     # navy blouse / sleeves
SECONDARY = (0.22, 0.08, 0.32)   # deep violet bodice
LEATHER = (0.13, 0.10, 0.18)
METAL = (0.84, 0.86, 0.92)
VIOLET = np.array([0.20, 0.06, 0.31])
VIOLET_LIGHT = np.array([0.34, 0.14, 0.50])
NAVY = np.array([0.045, 0.06, 0.17])
NAVY_LIGHT = np.array([0.09, 0.12, 0.30])
SILVER = np.array([0.80, 0.82, 0.88])
SILVER_DARK = np.array([0.38, 0.40, 0.47])
MAGIC = np.array([0.35, 0.75, 1.0])


def s2l(c):
    c = np.asarray(c, dtype=np.float32)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def l2s(c):
    c = np.clip(c, 0.0, 1.0)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)


def load(path, size=None, mode="RGBA"):
    im = Image.open(path).convert(mode)
    if size and im.size != size:
        # per band: PIL premultiplies RGBA when resizing, which would wipe
        # the data stored in the colour channels of masks with low alpha
        im = Image.merge(mode, [b.resize(size, Image.LANCZOS) for b in im.split()])
    return np.asarray(im).astype(np.float32) / 255.0


def save(arr, name, srgb=False):
    """arr in [0,1]; srgb=True converts from linear first."""
    os.makedirs(OUT, exist_ok=True)
    if srgb and arr.ndim == 3 and arr.shape[2] == 4:
        a = np.concatenate([l2s(arr[..., :3]), np.clip(arr[..., 3:], 0, 1)], -1)
    else:
        a = l2s(arr) if srgb else np.clip(arr, 0, 1)
    if a.ndim == 2:
        a = a[..., None].repeat(3, 2)
    Image.fromarray((a * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name), optimize=True)
    print("saved", name, a.shape[1], "x", a.shape[0])


def blur(a, r):
    if a.ndim == 2:
        im = Image.fromarray((np.clip(a, 0, 1) * 65535).astype(np.uint16).astype(np.int32), mode="I")
        im = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r))
        return np.asarray(im).astype(np.float32) / 255.0
    return np.stack([blur(a[..., k], r) for k in range(a.shape[-1])], -1)


def noise(h, w, scale, octaves=4, seed=0):
    """Value noise (bilinear upsampled random grids), roughly in [0, 1]."""
    r = np.random.default_rng(seed)
    out = np.zeros((h, w), np.float32); amp = 1.0; tot = 0.0
    for o in range(octaves):
        gh = max(2, int(h / scale * 2 ** o)); gw = max(2, int(w / scale * 2 ** o))
        g = r.random((gh, gw)).astype(np.float32)
        im = Image.fromarray((g * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
        out += np.asarray(im).astype(np.float32) / 255.0 * amp
        tot += amp; amp *= 0.5
    return out / tot


def height_to_normal(h, strength):
    dy, dx = np.gradient(h)
    nx = -dx * strength; ny = dy * strength   # OpenGL (+Y up) tangent space
    nz = np.ones_like(h)
    n = np.stack([nx, ny, nz], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def line(d, width):
    """Anti-aliased band where |d| < width (d in pixels)."""
    return np.clip(1.0 - (np.abs(d) - width) / 1.2, 0, 1)


# ------------------------------------------------------------------ outfit atlas
class Atlas:
    def __init__(self, n):
        self.n = n
        self.col = np.zeros((n, n, 3), np.float32)
        self.h = np.full((n, n), 0.5, np.float32)
        self.ao = np.ones((n, n), np.float32)
        self.rough = np.full((n, n), 0.7, np.float32)
        self.metal = np.zeros((n, n), np.float32)
        self.emit = np.zeros((n, n, 3), np.float32)
        self.nrm = None   # pre-made normals (peasant/ranger) pasted later

    def box(self, name):
        x0, y0, x1, y1 = (int(round(v * K)) for v in REG[name])
        return slice(y0, y1), slice(x0, x1), (y1 - y0, x1 - x0)

    def uv(self, name, inset=6):
        """u, v grids (0..1) of the region, matching common.reg_uv (inset)."""
        ys, xs, (h, w) = self.box(name)
        ins = inset * K
        x = (np.arange(w) + 0.5 - ins) / (w - 2 * ins)
        y = (np.arange(h) + 0.5 - ins) / (h - 2 * ins)
        return np.meshgrid(x, y)


def recolor_outfit(kind, size):
    """Same maths as the game shader / render_heroes.bake_outfit."""
    src = os.path.join(QSRC, "outfits", "T_%s_BaseColor.png" % kind.capitalize())
    a = load(src if os.path.exists(src) else os.path.join(GAME_TEX, kind + "_albedo.jpg"), (size, size))
    m = load(os.path.join(GAME_TEX, kind + "_mask.png"), (size, size))
    c = s2l(a[..., :3])
    lum = np.power(np.maximum(c @ np.array([0.299, 0.587, 0.114], np.float32), 0), 1 / 2.2)[..., None]
    refs = {"peasant": [0.53, 0.106, 0.669, 0.266], "ranger": [0.27, 0.1, 0.58, 0.26]}[kind]
    leather = BOOT_LEATHER if kind == "ranger" else LEATHER
    for rgb, ch, ref, strength in ((PRIMARY, 0, refs[0], 0.95), (SECONDARY, 1, refs[1], 0.95), (leather, 3, refs[3], 0.95), (METAL, 2, refs[2], 0.9)):
        target = s2l(rgb) * np.power(np.clip(lum / max(ref, 0.02), 0.45, 1.3), 2.2)
        k = np.clip(m[..., ch:ch + 1] * strength, 0, 1)
        c = c * (1 - k) + target * k
    nsrc = os.path.join(QSRC, "outfits", "T_%s_Normal.png" % kind.capitalize())
    osrc = os.path.join(QSRC, "outfits", "T_%s_ORM.png" % kind.capitalize())
    n = load(nsrc if os.path.exists(nsrc) else os.path.join(GAME_TEX, kind + "_normal.jpg"), (size, size), "RGB")
    orm = load(osrc if os.path.exists(osrc) else os.path.join(GAME_TEX, kind + "_orm.jpg"), (size, size), "RGB")
    metal = np.maximum(m[..., 2] * 0.9, orm[..., 2] * 0.8)
    rough = orm[..., 1] * (1 - m[..., 2] * 0.6) + 0.28 * m[..., 2] * 0.6
    return c, n, orm[..., 0], rough, metal


def filigree(u, v, px_u, px_v, period):
    """Silver scroll-work band: returns (mask, height). u, v in 0..1 of the band,
    px_* = band size in pixels (for line widths), period = repeats along u."""
    t = u * period
    ph = (t % 1.0)
    # main wave
    wave = 0.5 + 0.22 * np.sin(2 * np.pi * t)
    d_main = (v - wave) * px_v
    m = line(d_main, max(0.7, px_v * 0.018))
    # curls: circles hanging off the wave, alternating up / down
    up = (np.floor(t) % 2 == 0)
    cx = (np.floor(t) + 0.5)
    cy = np.where(up, 0.34, 0.66)
    du = (t - cx) / period * px_u
    dv = (v - cy) * px_v
    r = np.sqrt(du ** 2 + dv ** 2)
    rad = px_v * 0.12
    ang = np.arctan2(dv, du)
    spiral = r - rad * (0.55 + 0.45 * ((ang / (2 * np.pi)) % 1.0))
    m = np.maximum(m, line(spiral, max(0.6, px_v * 0.014)) * (r < rad * 1.05) * (r > rad * 0.18))
    # leaves along the wave
    leaf_c = ph - 0.25
    leaf = np.exp(-((leaf_c * px_u / period) ** 2 / (px_v * 0.06) ** 2 + ((v - wave - 0.1 * np.where(up, -1, 1)) * px_v) ** 2 / (px_v * 0.022) ** 2))
    m = np.maximum(m, np.clip(leaf * 1.3, 0, 1) * 0.9)
    # dot seeds
    dot = np.exp(-(((ph - 0.75) * px_u / period) ** 2 + ((v - 0.5) * px_v) ** 2) / (px_v * 0.028) ** 2)
    m = np.maximum(m, np.clip(dot * 2, 0, 1))
    # border lines
    for yb in (0.06, 0.94):
        m = np.maximum(m, line((v - yb) * px_v, max(0.8, px_v * 0.02)))
    return np.clip(m, 0, 1), dot


def fabric(h, w, base, light, seed, damask_period=(24, 14), sheen=0.35):
    u = np.linspace(0, 1, w)[None, :].repeat(h, 0); v = np.linspace(0, 1, h)[:, None].repeat(w, 1)
    pu, pv = damask_period
    a = np.cos(2 * np.pi * u * pu) * np.cos(2 * np.pi * v * pv)
    b = np.cos(2 * np.pi * (u * pu + v * pv)) * 0.5 + np.cos(2 * np.pi * (u * pu - v * pv)) * 0.5
    lattice = np.abs(np.sin(np.pi * (u * pu + v * pv))) * np.abs(np.sin(np.pi * (u * pu - v * pv)))
    dam = np.clip((a * 0.35 + b * 0.25 + (1 - lattice) * 0.6 - 0.62) * 4, 0, 1)
    dam = np.maximum(dam, line((lattice - 0.04) * 60, 0.6) * 0.6)
    weave = (np.sin(np.arange(w)[None, :] * 2.1) * np.sin(np.arange(h)[:, None] * 2.1)) * 0.5 + 0.5
    nz = noise(h, w, 64, 4, seed)
    col = base[None, None, :] * (0.85 + 0.3 * nz[..., None]) * (0.94 + 0.06 * weave[..., None])
    col = col * (1 - dam[..., None] * sheen) + light[None, None, :] * dam[..., None] * sheen
    height = 0.5 + 0.08 * weave + 0.15 * dam + 0.1 * (nz - 0.5)
    rough = 0.78 - 0.22 * dam
    return col, height, rough


def build_outfit():
    n = RES
    A = Atlas(n)
    for kind in ("peasant", "ranger"):
        ys, xs, (h, w) = A.box(kind)
        c, nm, ao, rough, metal = recolor_outfit(kind, w)
        A.col[ys, xs] = c; A.ao[ys, xs] = ao; A.rough[ys, xs] = rough; A.metal[ys, xs] = metal
        if A.nrm is None:
            A.nrm = np.zeros((n, n, 3), np.float32)
            A.nrm[...] = (0.5, 0.5, 1.0)
        A.nrm[ys, xs] = nm
        A.h[ys, xs] = np.nan       # keep the authored normals here
    # ---- robe skirt: violet damask silk, silver embroidered hem and front edges
    ys, xs, (h, w) = A.box("skirt")
    col, hh, rough = fabric(h, w, s2l(VIOLET * 1.0) * 1.0, s2l(VIOLET_LIGHT), 3, (28, 16), 0.14)
    u, v = A.uv("skirt")
    metal = np.zeros((h, w), np.float32); emit = np.zeros((h, w, 3), np.float32)
    band_v = (v - 0.855) / 0.115
    m_hem, dots = filigree(u, np.clip(band_v, 0, 1), w, h * 0.115, 22)
    m_hem *= (band_v > 0) & (band_v < 1)
    edge_w = 0.035
    for side in (0, 1):
        du = (u if side == 0 else 1 - u) / edge_w
        m_e, _ = filigree(v * 1.0, np.clip(du, 0, 1), h, w * edge_w, 26)
        m_hem = np.maximum(m_hem, m_e * ((du > 0) & (du < 1)) * (v < 0.86))
    piping = line((v - 0.985) * h, h * 0.006) + line((u - 0.004) * w, 2) + line((u - 0.996) * w, 2)
    trim = np.clip(np.maximum(m_hem, piping), 0, 1)
    runes = dots * ((band_v > 0) & (band_v < 1))
    col = col * (1 - trim[..., None]) + s2l(SILVER)[None, None, :] * trim[..., None]
    hh = hh + trim * 0.45
    rough = rough * (1 - trim) + 0.3 * trim
    metal = trim * 0.95
    emit += s2l(MAGIC)[None, None, :] * np.clip(runes * 1.5, 0, 1)[..., None] * 0.9
    # subtle darkening towards the waist (gathered fabric)
    A.ao[ys, xs] = 0.75 + 0.25 * np.clip(v * 3, 0, 1)
    A.col[ys, xs] = col; A.h[ys, xs] = hh; A.rough[ys, xs] = rough; A.metal[ys, xs] = metal; A.emit[ys, xs] = emit
    # ---- linings (satin)
    for name, base in (("skirt_in", NAVY), ("mantle_in", VIOLET * 0.8)):
        ys, xs, (h, w) = A.box(name)
        nz = noise(h, w, 40, 3, 5)
        A.col[ys, xs] = s2l(base)[None, None, :] * (0.9 + 0.2 * nz[..., None])
        A.rough[ys, xs] = 0.38; A.h[ys, xs] = 0.5 + 0.05 * nz
    # ---- mantle: navy velvet, silver trim, a rune circle on the back
    ys, xs, (h, w) = A.box("mantle")
    col, hh, rough = fabric(h, w, s2l(NAVY_LIGHT * 0.75), s2l(NAVY_LIGHT * 1.5), 7, (34, 10), 0.18)
    u, v = A.uv("mantle")
    band_v = (v - 0.82) / 0.15
    m_hem, dots = filigree(u, np.clip(band_v, 0, 1), w, h * 0.15, 40)
    m_hem *= (band_v > 0) & (band_v < 1)
    for side in (0, 1):
        du = (u if side == 0 else 1 - u) / 0.03
        m_e, _ = filigree(v * 2.0, np.clip(du, 0, 1), h, w * 0.03, 6)
        m_hem = np.maximum(m_hem, m_e * ((du > 0) & (du < 1)))
    m_hem = np.maximum(m_hem, line((v - 0.02) * h, 2.0))
    # rune circle centred on the back (u = 0.5)
    du = (u - 0.5) * w; dv = (v - 0.48) * h
    r = np.sqrt(du ** 2 + dv ** 2); R = h * 0.26
    ang = np.arctan2(dv, du)
    circ = line(r - R, 1.6) + line(r - R * 0.86, 1.2) + line(r - R * 0.45, 1.2)
    star = np.zeros_like(r)
    for k in range(6):
        a0 = k * np.pi / 3
        d = np.abs(np.sin(ang - a0)) * r
        star = np.maximum(star, line(d, 1.1) * (r < R * 0.86) * (r > R * 0.45))
    glyph = (np.sin(ang * 24) > 0.6) * (r > R * 0.87) * (r < R * 0.99)
    emblem = np.clip(circ + star + glyph * 0.9, 0, 1)
    trim = np.clip(np.maximum(m_hem, emblem), 0, 1)
    col = col * (1 - trim[..., None]) + s2l(SILVER)[None, None, :] * trim[..., None]
    emit = s2l(MAGIC)[None, None, :] * (np.clip(dots * ((band_v > 0) & (band_v < 1)) * 1.5, 0, 1) * 0.9 + glyph * 0.35 + star * 0.25)[..., None]
    A.col[ys, xs] = col; A.h[ys, xs] = hh + trim * 0.45; A.rough[ys, xs] = rough * (1 - trim) + 0.3 * trim
    A.metal[ys, xs] = trim * 0.95; A.emit[ys, xs] = emit
    A.ao[ys, xs] = 0.8 + 0.2 * np.clip(v * 4, 0, 1)
    # ---- collar: violet with silver top edge
    ys, xs, (h, w) = A.box("collar")
    col, hh, rough = fabric(h, w, s2l(VIOLET), s2l(VIOLET_LIGHT), 9, (40, 3), 0.25)
    u, v = A.uv("collar")
    m_c, dots = filigree(u, np.clip(v / 0.45, 0, 1), w, h * 0.45, 36)
    m_c *= v < 0.45
    m_c = np.maximum(m_c, line((v - 0.03) * h, 2.2))
    col = col * (1 - m_c[..., None]) + s2l(SILVER)[None, None, :] * m_c[..., None]
    A.col[ys, xs] = col; A.h[ys, xs] = hh + m_c * 0.45; A.rough[ys, xs] = rough * (1 - m_c) + 0.3 * m_c; A.metal[ys, xs] = m_c * 0.95
    # ---- belt: navy leather, silver stitched edges, embossed diamonds
    ys, xs, (h, w) = A.box("belt")
    u, v = A.uv("belt")
    nz = noise(h, w, 12, 4, 13)
    col = s2l(NAVY * 1.1)[None, None, :] * (0.75 + 0.5 * nz[..., None])
    stitch = (line((v - 0.13) * h, 1.0) + line((v - 0.87) * h, 1.0)) * ((u * 300) % 1.0 < 0.6)
    edge = line((v - 0.04) * h, 2.0) + line((v - 0.96) * h, 2.0)
    dia = np.abs(((u * 60) % 1.0) - 0.5) * 2 * 0.6 + np.abs(v - 0.5) * 2
    emb = line((dia - 0.55) * h * 0.5, 1.2)
    met = np.clip(stitch + edge, 0, 1)
    col = col * (1 - met[..., None]) + s2l(SILVER)[None, None, :] * met[..., None]
    col *= (1 - emb[..., None] * 0.35)
    A.col[ys, xs] = col; A.h[ys, xs] = 0.5 + 0.2 * nz - emb * 0.2 + met * 0.3
    A.rough[ys, xs] = 0.55 - 0.25 * met; A.metal[ys, xs] = met
    # ---- engraved silver
    ys, xs, (h, w) = A.box("silver_orn")
    u, v = A.uv("silver_orn")
    m_o, dots = filigree(u, v, w, h, 12)
    br = noise(h, w, 6, 2, 17)
    col = s2l(SILVER)[None, None, :] * (0.85 + 0.15 * br[..., None])
    col = col * (1 - m_o[..., None] * 0.55)
    A.col[ys, xs] = col; A.h[ys, xs] = 0.6 - m_o * 0.35; A.rough[ys, xs] = 0.22 + 0.25 * m_o; A.metal[ys, xs] = 1.0
    A.emit[ys, xs] = s2l(MAGIC)[None, None, :] * (dots * 0.5)[..., None]
    # ---- staff wood: dark rosewood, grain along the shaft (v)
    ys, xs, (h, w) = A.box("wood")
    u, v = A.uv("wood")
    warp = noise(h, w, 20, 3, 19)
    grain = np.sin((v * 3 + warp * 0.6) * 90) * 0.5 + 0.5
    col = s2l(np.array([0.20, 0.09, 0.10]))[None, None, :] * (0.65 + 0.5 * grain[..., None])
    A.col[ys, xs] = col; A.h[ys, xs] = 0.5 + 0.12 * grain; A.rough[ys, xs] = 0.5 - 0.1 * grain
    # ---- solid patches
    def patch(name, rgb, rough, metal, emit=0.0, h_noise=0.05, ns=8):
        ys, xs, (h, w) = A.box(name)
        nz = noise(h, w, ns, 3, hash(name) % 1000)
        A.col[ys, xs] = s2l(np.array(rgb))[None, None, :] * (0.9 + 0.2 * nz[..., None])
        A.rough[ys, xs] = rough; A.metal[ys, xs] = metal
        A.h[ys, xs] = 0.5 + h_noise * nz
        if emit:
            A.emit[ys, xs] = s2l(np.array(rgb))[None, None, :] * emit
    patch("leather", (0.20, 0.12, 0.13), 0.62, 0.0, 0.25, 4)
    patch("silver", SILVER, 0.2, 1.0, 0, 0.02, 3)
    patch("silver_dark", SILVER_DARK, 0.35, 1.0)
    patch("trim", SILVER * 0.9, 0.3, 1.0)
    patch("glass", (0.55, 0.78, 0.95), 0.05, 0.0, 0.25)
    patch("liquid", (0.25, 0.65, 1.0), 0.1, 0.0, 2.2)
    patch("sash", VIOLET, 0.7, 0.0)
    # gems: radial facets, inner glow
    for name, base, glow in (("gem", (0.10, 0.32, 0.95), 0.9), ("crystal", (0.45, 0.85, 1.0), 2.4)):
        ys, xs, (h, w) = A.box(name)
        u, v = A.uv(name)
        du, dv = u - 0.5, v - 0.5
        r = np.sqrt(du ** 2 + dv ** 2) * 2
        ang = np.arctan2(dv, du)
        facet = (np.cos(ang * 8) * 0.5 + 0.5) * 0.35 + (1 - np.clip(r, 0, 1)) * 0.65
        c = s2l(np.array(base))[None, None, :] * (0.5 + 0.8 * facet[..., None])
        A.col[ys, xs] = c; A.rough[ys, xs] = 0.06; A.metal[ys, xs] = 0.0; A.h[ys, xs] = 0.5
        A.emit[ys, xs] = c * glow * (0.4 + 0.6 * facet[..., None])
    # ---- maps
    hfill = np.where(np.isnan(A.h), 0.5, A.h)
    nrm = height_to_normal(blur(hfill, 0.6), 2.5 * RES / 2048)
    keep = np.isnan(A.h)[..., None]
    nrm = np.where(keep, A.nrm, nrm)
    save(A.col, "T_Mage_Outfit_BaseColor.png", srgb=True)
    save(nrm, "T_Mage_Outfit_Normal.png")
    save(np.stack([A.ao, A.rough, A.metal], -1), "T_Mage_Outfit_ORM.png")
    em = A.emit
    em_small = np.asarray(Image.fromarray((l2s(em) * 255).astype(np.uint8)).resize((RES // 2, RES // 2), Image.LANCZOS))
    Image.fromarray(em_small).save(os.path.join(OUT, "T_Mage_Outfit_Emissive.png"), optimize=True)
    print("saved T_Mage_Outfit_Emissive.png", RES // 2)


# ------------------------------------------------------------------ head atlas
# island moves (source UV box in image space, x0, y0, x1, y1) -> destination
HEAD_MOVES = {
    "face": ((0.0, 0.0, 0.372, 0.36), (0.0, 0.0, 0.744, 0.72)),
    "ears": ((0.245, 0.262, 0.475, 0.495), (0.75, 0.0, 0.98, 0.233)),
    "inner": ((0.07, 0.585, 0.225, 0.70), (0.76, 0.25, 0.915, 0.365)),
    "neck": ((0.695, 0.115, 1.0, 0.255), (0.0, 0.73, 0.61, 1.0)),
}
EYE_BOX = (0.62, 0.745, 0.87, 0.995)
BROW_BOX = (0.885, 0.745, 0.985, 0.845)
LASH_BOX = (0.89, 0.87, 0.98, 0.97)


def detail(a):
    lum = a @ np.array([0.299, 0.587, 0.114], np.float32)
    d = lum / max(float(np.median(lum[lum > 0.05])), 1e-3) * 0.5
    tint = a / np.maximum(lum[..., None], 1e-3)
    tint = 1.0 + (tint - 1.0) * 0.35
    return np.clip(d[..., None] * tint, 0, 1)


def gauss(cx, cy, rx, ry, rot, n):
    y, x = np.mgrid[0:n, 0:n] / float(n)
    dx = x - cx; dy = y - cy
    c, s = np.cos(rot), np.sin(rot)
    uu = (dx * c + dy * s) / rx; vv = (-dx * s + dy * c) / ry
    return np.exp(-(uu * uu + vv * vv) * 2.0)


def remap(dst, src, sbox, dbox):
    n = dst.shape[0]; sn = src.shape[0]
    sx0, sy0, sx1, sy1 = (int(round(v * sn)) for v in sbox)
    dx0, dy0, dx1, dy1 = (int(round(v * n)) for v in dbox)
    crop = src[sy0:sy1, sx0:sx1]
    mode = "RGB" if crop.ndim == 3 else "L"
    im = Image.fromarray((np.clip(crop, 0, 1) * 255).astype(np.uint8), mode)
    im = im.resize((dx1 - dx0, dy1 - dy0), Image.LANCZOS)
    dst[dy0:dy1, dx0:dx1] = np.asarray(im).astype(np.float32) / 255.0


def build_head():
    n = RES
    sn = 2048
    src_alb = os.path.join(QSRC, "outfits", "T_Regular_Female_Dark_BaseColor.png")
    src_nrm = os.path.join(QSRC, "outfits", "T_Regular_Female_Normal.png")
    src_rgh = os.path.join(QSRC, "outfits", "T_Regular_Female_Roughness.png")
    if os.path.exists(src_alb):
        st = detail(load(src_alb, (sn, sn), "RGB"))
        sn_n = load(src_nrm, (sn, sn), "RGB")
    else:
        st = load(os.path.join(GAME_TEX, "face_f_albedo.jpg"), (sn, sn), "RGB")
        sn_n = load(os.path.join(GAME_TEX, "face_f_normal.jpg"), (sn, sn), "RGB")
    # game skin maths (hero_skin.gdshader / render_heroes.bake_skin)
    stl = s2l(st)
    dl = np.maximum(stl[..., 0:1], 0.002)
    d = np.power(dl, 1 / 2.2)
    tinted = stl / dl
    # softer skin: compress the baked shading of the source texture (v5)
    dm = float(np.median(d))
    d = dm + (d - dm) * 0.6
    c = s2l(np.array(SKIN)) * np.power(np.clip(d * 2.0, 0.55, 1.35), 2.2) * (0.5 + 0.5 * tinted)
    mk = load(os.path.join(GAME_TEX, "face_makeup.png"), (sn, sn))
    k = mk[..., 3:4] * SHADOW[3]
    c = c * (1 - k) + c * s2l(np.array(SHADOW[:3])) * 2.2 * k
    k = mk[..., 1:2] * 0.75
    c = c * (1 - k) + np.array([0.035, 0.022, 0.03]) * k
    k = mk[..., 2:3] * 0.4
    c = c * (1 - k) + c * np.array([1.18, 0.82, 0.84]) * k
    k = mk[..., 0:1] * LIPS[3]
    c = c * (1 - k) + s2l(np.array(LIPS[:3])) * np.power(0.55 + d * 0.9, 2.2) * k
    rough = 0.52 - 0.2 * k[..., 0]
    # v4 make-up from the sculpt-aware mask (face_mask.py): crease shadow,
    # eyeliner with a small wing, lower lash line, blush
    fp = os.path.join(OUT, "src", "face_paint.png")
    if os.path.exists(fp):
        pm = load(fp, (sn, sn))
        k = pm[..., 1:2] * 0.85
        c = c * (1 - k) + c * np.array([0.44, 0.27, 0.56]) * k
        k = pm[..., 2:3] * 0.32
        c = c * (1 - k) + c * np.array([1.10, 0.84, 0.88]) * k
        k = np.maximum(pm[..., 0:1] * 1.0, pm[..., 3:4] * 0.7)
        c = c * (1 - k) + np.array([0.022, 0.012, 0.028]) * k
        rough = rough - 0.08 * pm[..., 0]
    # a tiny pore / micro detail layer in the normal map (face region only)
    out_c = np.zeros((n, n, 3), np.float32); out_n = np.zeros((n, n, 3), np.float32); out_n[...] = (0.5, 0.5, 1.0)
    out_r = np.full((n, n), 0.5, np.float32)
    for key, (sbox, dbox) in HEAD_MOVES.items():
        remap(out_c, l2s(c), sbox, dbox)
        remap(out_n, sn_n, sbox, dbox)
        remap(out_r, rough, sbox, dbox)
    out_c = s2l(out_c)
    pores = noise(n, n, 3, 2, 23)
    pn = height_to_normal(pores * 0.5, 0.6)
    out_n = out_n + (pn - 0.5) * 0.35
    # eyes (game eye texture, iris tinted) and brows
    e = load(os.path.join(GAME_TEX, "eye.png"))
    a = e[..., 3:4]
    iris = s2l(np.array(EYE)) * np.power(np.clip(e[..., 0:1] * 1.6, 0.5, 1.5), 2.2)
    ec = s2l(e[..., :3]) * (1 - a) + iris * a
    tmp = np.zeros((n, n, 3), np.float32)
    remap(tmp, l2s(ec), (0, 0, 1, 1), EYE_BOX)
    x0, y0, x1, y1 = (int(round(v * n)) for v in EYE_BOX)
    out_c[y0:y1, x0:x1] = s2l(tmp[y0:y1, x0:x1])
    out_r[y0:y1, x0:x1] = 0.06
    out_n[y0:y1, x0:x1] = (0.5, 0.5, 1.0)
    em = np.zeros((n, n, 3), np.float32)
    ea = np.zeros((n, n), np.float32)
    remap(ea, a[..., 0], (0, 0, 1, 1), EYE_BOX)
    em[...] = s2l(np.array(EYE)) * ea[..., None] * 0.12
    x0, y0, x1, y1 = (int(round(v * n)) for v in BROW_BOX)
    hc = s2l(np.array(HAIR))
    brow = (hc * 0.12 + np.array([0.035, 0.022, 0.045]) * 0.88) * 0.7
    strands = noise(y1 - y0, x1 - x0, 2, 2, 29)
    out_c[y0:y1, x0:x1] = brow * (0.8 + 0.4 * strands[..., None])
    out_r[y0:y1, x0:x1] = 0.7
    x0, y0, x1, y1 = (int(round(v * n)) for v in LASH_BOX)
    out_c[y0:y1, x0:x1] = np.array([0.018, 0.012, 0.022])
    out_r[y0:y1, x0:x1] = 0.45
    save(out_c, "T_Mage_Head_BaseColor.png", srgb=True)
    out_n[..., :2] = np.clip(out_n[..., :2], 0, 1)
    save(out_n, "T_Mage_Head_Normal.png")
    save(np.stack([np.ones((n, n)), out_r, np.zeros((n, n))], -1), "T_Mage_Head_ORM.png")
    em_small = np.asarray(Image.fromarray((l2s(em) * 255).astype(np.uint8)).resize((n // 4, n // 4), Image.LANCZOS))
    Image.fromarray(em_small).save(os.path.join(OUT, "T_Mage_Head_Emissive.png"), optimize=True)


# ------------------------------------------------------------------ hair atlas
HAIR_LOW = (0.20, 0.17, 0.30)     # lavender-slate lowlights (roots, depth)
HAIR_MID = (0.54, 0.51, 0.67)
HAIR_HIGH = (0.84, 0.84, 0.92)    # moon-silver highlights


def hair_ramp(t):
    """t in [0,1] -> linear colour along low/mid/high (sRGB-authored)."""
    t = np.clip(t, 0, 1)[..., None]
    lo, mi, hi = (s2l(np.array(c)) for c in (HAIR_LOW, HAIR_MID, HAIR_HIGH))
    a = np.clip(t * 2, 0, 1); b = np.clip(t * 2 - 1, 0, 1)
    return lo * (1 - a) + mi * a + (hi - mi) * b


def draw_strands(w, h, n, seed, clump, tip_spread, ss=2):
    """Strand layer for a hair card / sheet (v: root at the top, tip at the
    bottom). Returns (alpha, lum, height) in [0,1].
    clump: how much the strands converge to the centre towards the tip
    tip_spread: random length range (0 = all reach the bottom)."""
    from PIL import ImageDraw
    W, H = w * ss, h * ss
    A = Image.new("L", (W, H), 0); L = Image.new("L", (W, H), 0)
    da = ImageDraw.Draw(A); dl = ImageDraw.Draw(L)
    r = np.random.default_rng(seed)
    for k in range(n):
        x0 = r.random()
        fly = r.random() < 0.06
        length = 1.0 - r.random() * tip_spread
        if fly:
            length *= r.uniform(0.5, 0.9)
        width = r.uniform(0.8, 2.4) * ss * (w / 256) ** 0.25
        lum = r.uniform(0.25, 1.0) ** 0.7
        ph = r.random() * 6.3; fr = r.uniform(2, 6); amp = r.uniform(0.004, 0.02)
        pts = []
        for i in range(41):
            t = i / 40 * length
            cx = 0.5 + (x0 - 0.5) * (1 - clump * t ** 1.4)
            if fly:
                cx += (x0 - 0.5) * 0.5 * t ** 2
            cx += amp * np.sin(t * fr + ph)
            pts.append((cx * W, t * H))
        da.line(pts, fill=255, width=max(1, int(width)))
        # taper: re-draw the last 25 % thinner on a mask
        dl.line(pts, fill=int(lum * 255), width=max(1, int(width)))
    A = A.resize((w, h), Image.LANCZOS); L = L.resize((w, h), Image.LANCZOS)
    a = np.asarray(A).astype(np.float32) / 255.0
    l = np.asarray(L).astype(np.float32) / 255.0
    l = np.where(a > 0.02, l / np.maximum(a, 0.02), 0.0)
    return np.clip(a, 0, 1), np.clip(l, 0, 1)


def build_hair():
    """Hair atlas (RGBA, alpha = strand coverage for alpha-scissor cards).
    Left half: the scalp shell (game hair texture re-coloured with a value
    ramp). Right half: u .50-.75 opaque strand sheet with ragged tips (inner
    curtain), u .75-1.0 four alpha clump cards (outer locks, crown cards)."""
    n = RES
    h, w = n // 2, n
    t = load(os.path.join(GAME_TEX, "hair2_albedo.jpg"), (h, h), "RGB")
    tn = load(os.path.join(GAME_TEX, "hair2_normal.jpg"), (h, h), "RGB")
    col = np.zeros((h, w, 3), np.float32); nrm = np.zeros((h, w, 3), np.float32)
    alpha = np.ones((h, w), np.float32); rough = np.full((h, w), 0.42, np.float32)
    d = t[..., 0]
    d = (d - np.percentile(d, 3)) / max(1e-3, np.percentile(d, 97) - np.percentile(d, 3))
    col[:, :h] = hair_ramp(0.06 + 0.64 * d)
    nrm[:, :h] = tn
    # opaque strand sheet: dense strands over a darker base, ragged tips
    sw = h // 2
    a1, l1 = draw_strands(sw, h, int(900 * (sw / 1024) ** 0.5), 41, 0.0, 0.0)
    a2, l2 = draw_strands(sw, h, int(500 * (sw / 1024) ** 0.5), 42, 0.05, 0.25)
    y = np.arange(h)[:, None] / h
    lum = np.maximum(l1 * a1 * 0.85, l2 * a2)
    root = 0.45 + 0.55 * np.clip(y * 3, 0, 1)
    band = 1.0 + 0.22 * np.exp(-((y - 0.3) ** 2) / 0.003)
    sheet_col = hair_ramp((0.04 + 0.66 * lum) * root * band)
    # ragged tips: column-wise random length (clustered), soft strand edges
    rr = np.random.default_rng(43)
    cl = np.convolve(rr.random(sw), np.ones(9) / 9, "same")
    tipv = 0.86 + 0.13 * (cl - cl.min()) / max(1e-6, cl.max() - cl.min())
    sheet_a = np.clip((tipv[None, :] - y) / 0.03, 0, 1)
    sheet_a = np.maximum(sheet_a * np.clip(0.55 + a1 + a2, 0, 1), np.clip(a2 * 1.4, 0, 1) * (y < 0.995))
    sheet_a = np.where(y < 0.8, 1.0, sheet_a)
    col[:, h:h + sw] = sheet_col; alpha[:, h:h + sw] = sheet_a
    nrm[:, h:h + sw] = height_to_normal(blur(lum, 0.6) * 0.7, 3.0)
    rough[:, h:h + sw] = 0.40 - 0.10 * lum
    # alpha clump cards
    cw = (w - h - sw) // 4
    for k in range(4):
        x0 = h + sw + k * cw
        ca, cl_ = draw_strands(cw, h, int(420 * (cw / 256) ** 0.5), 50 + k, 0.35 + 0.1 * k, 0.35)
        cb, cl2 = draw_strands(cw, h, int(90 * (cw / 256) ** 0.5), 60 + k, 0.1, 0.55)
        a = np.clip(ca + cb, 0, 1)
        rootcut = np.convolve(np.random.default_rng(70 + k).random(cw), np.ones(5) / 5, "same") * 0.07
        a = a * np.clip((y - rootcut[None, :]) / 0.03, 0, 1)        # ragged, faded roots
        lum = np.maximum(cl_ * ca, cl2 * cb * 0.9)
        root = 0.45 + 0.55 * np.clip(y * 3, 0, 1)
        band = 1.0 + 0.22 * np.exp(-((y - 0.3) ** 2) / 0.003)
        col[:, x0:x0 + cw] = hair_ramp((0.06 + 0.70 * lum / np.maximum(a, 0.05)) * root * band)
        alpha[:, x0:x0 + cw] = a
        nrm[:, x0:x0 + cw] = height_to_normal(blur(a, 0.6) * 0.6, 3.0)
        rough[:, x0:x0 + cw] = 0.40 - 0.10 * a
    # bleed colour under transparent texels (no dark fringes at the cut-off)
    m = alpha > 0.3
    if (~m).any():
        avg = col[m].mean(0)
        col = np.where(m[..., None], col, col * 0.4 + avg * 0.6)
    save(np.concatenate([col, alpha[..., None]], -1), "T_Mage_Hair_BaseColor.png", srgb=True)
    save(nrm, "T_Mage_Hair_Normal.png")
    save(np.stack([np.ones((h, w)) * (0.8 + 0.2 * (np.arange(w)[None, :] < h)), rough, np.zeros((h, w))], -1), "T_Mage_Hair_ORM.png")


if __name__ == "__main__":
    only = sys.argv[2:] or ["outfit", "head", "hair"]
    if "outfit" in only:
        build_outfit()
    if "head" in only:
        build_head()
    if "hair" in only:
        build_hair()
