#!/usr/bin/env python3
"""Generates recolour masks for the KayKit hero textures.

R channel = skin, G channel = hair (incl. beard), B channel = eyes.
The hero shader (assets/shaders/hero_part.gdshader) uses them so the character
creator can change skin, hair and eye colour without separate textures.
Run from games/epic-quest:  python3 tools/generate_masks.py
"""
import io, json, os, struct
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
CH = os.path.join(ROOT, "assets", "models", "characters")
OUT = os.path.join(ROOT, "assets", "textures", "characters")
SKIN_REF = np.array([246, 192, 156], dtype=float)


def load(p):
    b = open(p, "rb").read(); off = 12; j = None; binc = None
    while off < len(b):
        ln, t = struct.unpack("<II", b[off:off + 8]); d = b[off + 8:off + 8 + ln]
        if t == 0x4E4F534A: j = json.loads(d)
        else: binc = d
        off += 8 + ln
    return j, binc


def acc(j, b, i):
    a = j["accessors"][i]; bv = j["bufferViews"][a["bufferView"]]
    n = {"VEC2": 2, "VEC3": 3, "VEC4": 4, "SCALAR": 1}[a["type"]]
    dt = {5126: np.float32, 5123: np.uint16, 5125: np.uint32, 5121: np.uint8}[a["componentType"]]
    return np.frombuffer(b, dtype=dt, count=a["count"] * n, offset=bv.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, n)


def is_skin(c):
    return np.abs(c - SKIN_REF).max() < 24 and c[0] > 225


def main():
    os.makedirs(OUT, exist_ok=True)
    for ch in ["Knight", "Barbarian", "Mage", "Rogue", "Rogue_Hooded"]:
        j, b = load(os.path.join(CH, ch + ".glb"))
        img = j["images"][0]; bv = j["bufferViews"][img["bufferView"]]
        tex = np.asarray(Image.open(io.BytesIO(b[bv["byteOffset"]:bv["byteOffset"] + bv["byteLength"]])).convert("RGB")).astype(float)
        H, W = tex.shape[:2]
        mask = Image.new("RGB", (W, H), (0, 0, 0))
        draw = ImageDraw.Draw(mask)
        for n in j["nodes"]:
            if "mesh" not in n:
                continue
            name = n["name"]
            head = "_Head" in name
            for p in j["meshes"][n["mesh"]]["primitives"]:
                P = acc(j, b, p["attributes"]["POSITION"]).astype(float)
                N = acc(j, b, p["attributes"]["NORMAL"]).astype(float)
                uv = acc(j, b, p["attributes"]["TEXCOORD_0"]).astype(float)
                idx = acc(j, b, p["indices"]).astype(int).reshape(-1, 3)
                lo, hi = P.min(0), P.max(0)
                for t in idx:
                    cu = uv[t].mean(0)
                    x = int(np.clip((cu[0] % 1) * W, 0, W - 1)); y = int(np.clip((cu[1] % 1) * H, 0, H - 1))
                    c = tex[y, x]
                    v = c.max() / 255.0
                    s = 0 if c.max() == 0 else (c.max() - c.min()) / c.max()
                    col = None
                    cen = P[t].mean(0); nz = N[t].mean(0)[2]
                    rel_y = (cen[1] - lo[1]) / max(hi[1] - lo[1], 1e-5)
                    rel_x = abs(cen[0] - (lo[0] + hi[0]) / 2) / max(hi[0] - lo[0], 1e-5)
                    # Knight's blond hair is close to the skin tone: decide by position instead
                    blond_hair = ch == "Knight" and head and (rel_y > 0.64 or (nz < -0.25 and rel_y > 0.35))
                    if is_skin(c) and not blond_hair:
                        col = (255, 0, 0)
                    elif head:
                        if v < 0.22 and nz > 0.5 and 0.25 < rel_y < 0.62 and rel_x < 0.32:
                            col = (0, 0, 255)          # pupils
                        elif v > 0.85 and s < 0.12:
                            col = None                 # eye highlights / teeth stay untouched
                        elif "Hooded" in ch and rel_y > 0.45:
                            col = None                 # hood fabric is not hair
                        else:
                            col = (0, 255, 0)
                    if col:
                        pts = [(float((uv[k][0] % 1) * W), float((uv[k][1] % 1) * H)) for k in t]
                        draw.polygon(pts, fill=col, outline=col)
        mask = mask.resize((256, 256), Image.NEAREST)
        mask.save(os.path.join(OUT, f"{ch.lower()}_mask.png"), optimize=True)
        print("mask", ch)


if __name__ == "__main__":
    main()
