"""Builds the hero texture set used by assets/shaders/hero_skin.gdshader.

Inputs: Quaternius "Universal Base Characters" + "Modular Character Outfits -
Fantasy" (CC0, standard/source editions) unpacked in $HERO_SRC (default
/home/user/work/q).  Output: assets/textures/heroes/*.png|jpg (1024 px).

Outfit masks (RGBA): R = primary cloth, G = secondary cloth, B = metal,
A = leather.  The shader recolours each channel with the class / item palette
and keeps the painted detail via luminance.  Skin and hair textures are stored
as neutral luminance detail so any skin tone or hair colour can be applied.
"""
import os
import numpy as np
from PIL import Image, ImageFilter

SRC = os.environ.get("HERO_SRC", "/home/user/work/q") + "/"
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures", "heroes") + "/"
N = 1024


def load(p, size=N):
    return np.asarray(Image.open(SRC + p).convert("RGB").resize((size, size), Image.LANCZOS), dtype=np.float64) / 255.0


def save(a, name, q=None):
    img = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    if name.endswith(".jpg"):
        img.save(OUT + name, quality=q or 92)
    else:
        img.save(OUT + name, optimize=True)


def hsv(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mx = a.max(-1); mn = a.min(-1); d = mx - mn
    safe = np.where(d > 1e-6, d, 1)
    h = np.where(r == mx, (g - b) / safe, np.where(g == mx, 2 + (b - r) / safe, 4 + (r - g) / safe))
    h = np.where(d > 1e-6, (h / 6.0) % 1.0, 0)
    s = np.where(mx > 1e-6, d / np.where(mx > 1e-6, mx, 1), 0)
    return h, s, mx


def soft(m, r=1.2):
    return np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), dtype=np.float64) / 255.0


def outfit(name):
    a = load("outfits/T_%s_BaseColor.png" % name)
    h, s, v = hsv(a)
    if name == "Ranger":
        green = (h > 0.15) & (h < 0.5) & (s > 0.18)
        prim = green & (v > 0.28)
        sec = green & (v <= 0.28)
        metal = (s < 0.2) & (v > 0.5)
        leather = ~green & ~metal
    else:  # Peasant: linen shirt, dark vest/trousers, leather straps, metal buckles
        metal = (s < 0.16) & (v > 0.45) & ((h > 0.45) | (s < 0.08))
        prim = ~metal & (v > 0.5) & (s < 0.5)
        sec = ~metal & ~prim & (v < 0.3)
        leather = ~metal & ~prim & ~sec
    mask = np.stack([soft(prim.astype(float)), soft(sec.astype(float)), soft(metal.astype(float)), soft(leather.astype(float))], -1)
    lum = a @ np.array([0.299, 0.587, 0.114])
    refs = [float(np.median(lum[m])) if m.any() else 0.5 for m in (prim, sec, metal, leather)]
    save(a, "%s_albedo.jpg" % name.lower())
    save(mask, "%s_mask.png" % name.lower())
    save(load("outfits/T_%s_Normal.png" % name), "%s_normal.jpg" % name.lower(), 95)
    save(load("outfits/T_%s_ORM.png" % name), "%s_orm.jpg" % name.lower())
    return refs


def detail(p, size=N, gain=0.5):
    """Neutral luminance detail, 0.5 = the median tone of the source."""
    a = load(p, size)
    lum = a @ np.array([0.299, 0.587, 0.114])
    d = lum / max(float(np.median(lum)), 1e-3) * gain
    # keep a hint of the original colour variation (lips, nails, knuckles)
    tint = a / np.maximum(lum[..., None], 1e-3)
    tint = 1.0 + (tint - 1.0) * 0.35
    return np.clip(d[..., None] * tint, 0, 1)


def gauss(cx, cy, rx, ry, rot=0.0, size=N):
    y, x = np.mgrid[0:size, 0:size] / float(size)
    dx = x - cx; dy = y - cy
    c, s = np.cos(rot), np.sin(rot)
    u = (dx * c + dy * s) / rx; v = (-dx * s + dy * c) / ry
    return np.exp(-(u * u + v * v) * 2.0)


def face_masks():
    """Makeup (RGBA = lips, lash line, blush, eye shadow) and paint
    (R = war stripes, G = dark-elf runes, B = freckles) for both heads.
    Both Quaternius heads share the face UV layout."""
    ex = (0.135, 0.237); ey = 0.175
    lips = np.clip(gauss(0.186, 0.263, 0.034, 0.014) * 1.5, 0, 1)
    liner = np.zeros((N, N)); shadow = np.zeros((N, N)); blush = np.zeros((N, N))
    for x in ex:
        side = 1 if x > 0.18 else -1
        liner = np.maximum(liner, gauss(x + side * 0.004, ey - 0.006, 0.026, 0.0045, side * 0.25))
        shadow = np.maximum(shadow, gauss(x, ey - 0.004, 0.03, 0.011))
        blush = np.maximum(blush, gauss(x + side * 0.02, 0.224, 0.035, 0.022))
    makeup = np.stack([lips, np.clip(liner * 1.3, 0, 1), blush, shadow], -1)
    save(makeup, "face_makeup.png")
    stripes = np.zeros((N, N)); runes = np.zeros((N, N))
    for x in ex:
        side = 1 if x > 0.18 else -1
        for k in range(2):
            stripes = np.maximum(stripes, gauss(x + side * 0.012, 0.205 + k * 0.016, 0.03, 0.004, side * -0.35))
        for k in range(3):
            runes = np.maximum(runes, gauss(x + side * (0.03 + k * 0.006), ey - 0.03 + k * 0.022, 0.004, 0.004))
    runes = np.maximum(runes, gauss(0.186, 0.11, 0.004, 0.016))           # forehead mark
    rng = np.random.default_rng(7)
    fr = np.zeros((N, N))
    for _ in range(70):
        cx = 0.186 + rng.normal(0, 0.05); cy = 0.215 + rng.normal(0, 0.014)
        if abs(cx - 0.186) < 0.012:
            continue
        r = rng.uniform(0.0015, 0.0028)
        fr = np.maximum(fr, gauss(cx, cy, r, r) * rng.uniform(0.5, 1.0))
    paint = np.stack([np.clip(stripes * 1.4, 0, 1), np.clip(runes * 1.5, 0, 1), fr], -1)
    save(paint, "face_paint.png")


def eye():
    a = load("reg/T_Eye_Brown.png", 512)
    y, x = np.mgrid[0:512, 0:512] / 512.0
    r = np.hypot(x - 0.5, y - 0.5)
    h, s, v = hsv(a)
    iris = np.clip((0.125 - r) / 0.012, 0, 1)
    spec = (s < 0.25) & (v > 0.8) & (r < 0.13)
    iris = iris * (~spec)
    pupil = np.clip((0.045 - r) / 0.01, 0, 1)
    lum = a @ np.array([0.299, 0.587, 0.114])
    # iris detail stored as luminance, sclera / highlight kept in colour
    rgb = a.copy()
    det = np.clip(lum / max(float(np.median(lum[iris > 0.5])), 1e-3) * 0.5, 0, 1)
    rgb = rgb * (1 - iris[..., None]) + det[..., None] * iris[..., None]
    out = np.concatenate([rgb, np.clip(iris - pupil * 0.6, 0, 1)[..., None]], -1)
    save(out, "eye.png")


def hair(n):
    a = load("ubc/T_Hair_%d_BaseColor.png" % n)
    lum = a @ np.array([0.299, 0.587, 0.114])
    d = np.clip(lum / max(float(np.percentile(lum, 85)), 1e-3), 0, 1.25) * 0.8
    save(np.repeat(d[..., None], 3, -1), "hair%d_albedo.jpg" % n)
    save(load("ubc/T_Hair_%d_Normal.png" % n), "hair%d_normal.jpg" % n, 95)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    refs = {"ranger": outfit("Ranger"), "peasant": outfit("Peasant")}
    for g, G in (("f", "Female"), ("m", "Male")):
        save(detail("outfits/T_Regular_%s_Dark_BaseColor.png" % G), "body_%s_albedo.jpg" % g)
        save(load("outfits/T_Regular_%s_Normal.png" % G), "body_%s_normal.jpg" % g, 95)
        save(detail("reg/T_Regular_%s_Dark_BaseColor.png" % G, 1024), "face_%s_albedo.jpg" % g)
        save(load("reg/T_Regular_%s_Normal.png" % G, 1024), "face_%s_normal.jpg" % g, 95)
    face_masks()
    eye()
    hair(1); hair(2)
    print("REFS", {k: [round(x, 3) for x in v] for k, v in refs.items()})
