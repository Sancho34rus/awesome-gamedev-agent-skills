"""Mage weapons and off-hand items for the mage heroine (procedural, Blender).

Convention (same as the KayKit hand items): origin = grip point in the palm,
the shaft along +Y (glTF up; +Z in Blender), metres.  Flat PBR materials with
emissive crystals / runes, no textures.

  staff_arcane   - dark wood, gold crescent cradling a floating amethyst
  staff_fire     - blackened iron, four flame prongs around an ember orb
  staff_frost    - silver shaft with a spiral ridge, cluster of ice crystals
  staff_nature   - gnarled branch, three twigs caging an emerald, leaves, vine
  wand_star      - pale wood wand with a golden glowing star
  grimoire       - off-hand spellbook (leather, gold corners, glowing rune)
  orb_arcane     - off-hand orb in a three-claw golden holder

Output: art_src/weapons/mage/<name>.glb
Run (from games/epic-quest):
  LD_LIBRARY_PATH=/home/user/tools/xstubs python3 tools/art/mage_ref/mage_weapons.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import bpy  # noqa: E402
import numpy as np  # noqa: E402

from common import GAME, reset  # noqa: E402
import seraphine_rig as sr  # noqa: E402
from lisa_mage import Builder, crystal, leaf, mat_flat, star, tube  # noqa: E402

OUT = os.path.join(GAME, "art_src", "weapons", "mage")

INFO = {
    "staff_arcane": "Посох арканы",
    "staff_fire": "Посох пламени",
    "staff_frost": "Посох инея",
    "staff_nature": "Посох друида",
    "wand_star": "Звёздная палочка",
    "grimoire": "Гримуар",
    "orb_arcane": "Сфера арканы",
}


def M():
    return dict(
        gold=mat_flat("M_W_gold", (0.95, 0.74, 0.34), metal=0.65, rough=0.32),
        silver=mat_flat("M_W_silver", (0.85, 0.90, 0.96), metal=0.7, rough=0.28),
        iron=mat_flat("M_W_iron", (0.16, 0.15, 0.16), metal=0.6, rough=0.45),
        wood=mat_flat("M_W_wood", (0.30, 0.18, 0.10), rough=0.75),
        wood_light=mat_flat("M_W_wood_light", (0.80, 0.68, 0.50), rough=0.6),
        bark=mat_flat("M_W_bark", (0.33, 0.22, 0.12), rough=0.85),
        leather_v=mat_flat("M_W_leather_violet", (0.30, 0.12, 0.40), rough=0.7),
        leather_r=mat_flat("M_W_leather_red", (0.42, 0.08, 0.06), rough=0.7),
        leather_b=mat_flat("M_W_leather_blue", (0.16, 0.26, 0.45), rough=0.7),
        leather_g=mat_flat("M_W_leather_green", (0.20, 0.32, 0.12), rough=0.7),
        page=mat_flat("M_W_pages", (0.92, 0.86, 0.70), rough=0.9),
        leaf=mat_flat("M_W_leaf", (0.24, 0.56, 0.16), rough=0.6),
        leaf2=mat_flat("M_W_leaf2", (0.42, 0.70, 0.18), rough=0.6),
        amethyst=mat_flat("M_W_amethyst", (0.42, 0.16, 0.75), rough=0.15, emit=(0.62, 0.25, 1.0), strength=1.2),
        ember=mat_flat("M_W_ember", (0.16, 0.05, 0.0), rough=0.45, emit=(1.0, 0.55, 0.0), strength=0.65),
        flame=mat_flat("M_W_flame", (0.20, 0.05, 0.0), rough=0.4, emit=(1.0, 0.40, 0.0), strength=0.7),
        ice=mat_flat("M_W_ice", (0.45, 0.78, 1.0), rough=0.08, emit=(0.25, 0.72, 1.0), strength=0.8),
        emerald=mat_flat("M_W_emerald", (0.18, 0.75, 0.25), rough=0.12, emit=(0.30, 0.95, 0.20), strength=1.2),
        starglow=mat_flat("M_W_star", (1.0, 0.78, 0.25), rough=0.2, emit=(1.0, 0.75, 0.20), strength=1.5),
    )


def lathe(profile, segs=16, z0=0.0):
    """revolve [(r, z), ...] around Z."""
    V, F = [], []
    for r, z in profile:
        for s in range(segs):
            th = 2 * math.pi * s / segs
            V.append((r * math.cos(th), r * math.sin(th), z + z0))
    n = len(profile)
    for i in range(n - 1):
        for s in range(segs):
            F.append((i * segs + s, i * segs + (s + 1) % segs, (i + 1) * segs + (s + 1) % segs, (i + 1) * segs + s))
    c0 = len(V); V.append((0, 0, profile[0][1] + z0)); c1 = len(V); V.append((0, 0, profile[-1][1] + z0))
    for s in range(segs):
        F.append((c0, (s + 1) % segs, s))
        F.append((c1, (n - 1) * segs + s, (n - 1) * segs + (s + 1) % segs))
    return V, F


def sphere(c, r, segs=16, rings=10):
    V, F = [], []
    c = np.asarray(c, float)
    for i in range(1, rings):
        ph = math.pi * i / rings
        for s in range(segs):
            th = 2 * math.pi * s / segs
            V.append(c + r * np.array([math.sin(ph) * math.cos(th), math.sin(ph) * math.sin(th), math.cos(ph)]))
    top = len(V); V.append(c + [0, 0, r]); bot = len(V); V.append(c - [0, 0, r])
    for i in range(rings - 2):
        for s in range(segs):
            a, b = i * segs + s, i * segs + (s + 1) % segs
            F.append((a, b, b + segs, a + segs))
    for s in range(segs):
        F.append((top, (s + 1) % segs, s))
        o = (rings - 2) * segs
        F.append((bot, o + s, o + (s + 1) % segs))
    return V, F


def box(c, size, bevel=0.0):
    c = np.asarray(c, float); hx, hy, hz = np.asarray(size, float) / 2
    V = [c + [sx * hx, sy * hy, sz * hz] for sz in (-1, 1) for sy in (-1, 1) for sx in (-1, 1)]
    F = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
    return V, F


def shaft(B, mat, z0, z1, r0, r1, segs=12, wobble=0.0, seed=0, bulge=0.0, nb=0):
    rng = np.random.default_rng(seed)
    n = 40
    zs = np.linspace(z0, z1, n)
    ph = rng.uniform(0, 6.28, 4)
    path = [(wobble * (math.sin(z * 7 + ph[0]) + 0.5 * math.sin(z * 17 + ph[1])),
             wobble * (math.sin(z * 6 + ph[2]) + 0.5 * math.sin(z * 15 + ph[3])), z) for z in zs]
    rad = [r0 + (r1 - r0) * (i / (n - 1)) + bulge * max(0, math.sin(i / (n - 1) * math.pi * nb)) ** 8 for i in range(n)]
    V, F = tube(path, rad, segs)
    B.add(V, F, mat)
    return path


def ring_band(B, mat, z, r, h=0.02, segs=16):
    V, F = lathe([(r * 0.98, z - h / 2), (r, z - h / 2 + 0.003), (r, z + h / 2 - 0.003), (r * 0.98, z + h / 2)], segs)
    B.add(V, F, mat)


def grip_wrap(B, mat, z0, z1, r):
    """leather sleeve + tight spiral strap (turns touch each other)."""
    V, F = lathe([(r - 0.001, z0), (r + 0.0015, z0 + 0.004), (r + 0.0015, z1 - 0.004), (r - 0.001, z1)], 14)
    B.add(V, F, mat)
    turns = max(4, int((z1 - z0) / 0.012))
    n = turns * 10
    path = [(r * math.cos(t * 2 * math.pi * turns), r * math.sin(t * 2 * math.pi * turns), z0 + (z1 - z0) * t)
            for t in np.linspace(0, 1, n)]
    V, F = tube(path, [0.0055] * n, 6)
    B.add(V, F, mat)


def staff_arcane(m):
    B = Builder("staff_arcane")
    top = 0.95
    shaft(B, m["wood"], -0.62, top, 0.016, 0.019, 12, 0.002, 1, 0.006, 5)
    V, F = lathe([(0.0, -0.70), (0.012, -0.66), (0.02, -0.62), (0.021, -0.58), (0.017, -0.56)], 14)
    B.add(V, F, m["gold"])
    grip_wrap(B, m["leather_v"], -0.12, 0.12, 0.0185)
    for z in (-0.13, 0.13, top - 0.02):
        ring_band(B, m["gold"], z, 0.023, 0.025)
    # socket + crescent
    V, F = lathe([(0.018, top - 0.01), (0.03, top + 0.03), (0.034, top + 0.06), (0.02, top + 0.085)], 16)
    B.add(V, F, m["gold"])
    c = np.array([0, 0, top + 0.19])
    R = 0.115
    angs = np.linspace(math.radians(118), math.radians(422), 60)
    path = [c + R * np.array([math.cos(a), 0, math.sin(a)]) for a in angs]
    rad = [0.006 + 0.014 * math.sin(i / 59 * math.pi) ** 0.7 for i in range(60)]
    V, F = tube(path, rad, 10)
    B.add(V, F, m["gold"])
    # inner thin ring and spikes
    path = [c + R * 0.8 * np.array([math.cos(a), 0, math.sin(a)]) for a in np.linspace(math.radians(150), math.radians(390), 40)]
    V, F = tube(path, [0.004] * 40, 6)
    B.add(V, F, m["gold"])
    V, F = crystal(c - [0, 0, 0.085], (0, 0, 1), 0.17, 0.034, 6, 0.55)
    B.add(V, F, m["amethyst"], True)
    for sx in (-1, 1):
        V, F = crystal(c + [sx * 0.155, 0, -0.04], (sx * 0.3, 0, 1), 0.05, 0.011, 5, 0.6)
        B.add(V, F, m["amethyst"], True)
    V, F = star(c + [0, 0, R + 0.03], 0.025, 0.01, 4, (0, -1, 0))
    B.add(V, F, m["gold"], True)
    return B.build()


def staff_fire(m):
    B = Builder("staff_fire")
    top = 0.93
    shaft(B, m["iron"], -0.62, top, 0.017, 0.019, 10)
    V, F = lathe([(0.0, -0.70), (0.016, -0.64), (0.022, -0.60), (0.018, -0.57)], 10)
    B.add(V, F, m["gold"])
    grip_wrap(B, m["leather_r"], -0.12, 0.12, 0.019)
    for z in (-0.13, 0.13, 0.42, top - 0.02):
        ring_band(B, m["gold"], z, 0.024, 0.024, 10)
    # spike collar
    for k in range(6):
        a = 2 * math.pi * k / 6
        d = np.array([math.cos(a), math.sin(a), 0.0])
        V, F = crystal(np.array([0, 0, 0.42]) + d * 0.018, d + [0, 0, -0.4], 0.05, 0.007, 4, 0.2)
        B.add(V, F, m["gold"], True)
    V, F = lathe([(0.018, top - 0.01), (0.034, top + 0.02), (0.04, top + 0.05), (0.03, top + 0.07)], 12)
    B.add(V, F, m["gold"])
    c = np.array([0, 0, top + 0.15])
    V, F = sphere(c, 0.052, 18, 12)
    B.add(V, F, m["ember"])
    V, F = crystal(c - [0, 0, 0.02], (0, 0, 1), 0.12, 0.022, 7, 0.4)
    B.add(V, F, m["flame"], True)
    for k in range(4):
        a = 2 * math.pi * k / 4 + math.pi / 4
        d = np.array([math.cos(a), math.sin(a), 0.0])
        pts, rad = [], []
        for j in range(14):
            t = j / 13
            out = 0.035 + 0.06 * math.sin(t * math.pi * 0.9) - 0.01 * t
            pts.append(np.array([0, 0, top + 0.05 + 0.2 * t]) + d * out + np.cross(d, [0, 0, 1]) * 0.018 * math.sin(t * 9))
            rad.append(0.013 * (1 - t) ** 0.8 + 0.0015)
        V, F = tube(pts, rad, 8)
        B.add(V, F, m["gold"])
        # little flame tongues
        V, F = crystal(pts[9], d * 0.5 + [0, 0, 1], 0.06, 0.009, 5, 0.3)
        B.add(V, F, m["flame"], True)
    return B.build()


def staff_frost(m):
    B = Builder("staff_frost")
    top = 0.92
    shaft(B, m["silver"], -0.62, top, 0.015, 0.017, 12)
    n = 120
    path = [(0.018 * math.cos(t * 2 * math.pi * 9), 0.018 * math.sin(t * 2 * math.pi * 9), -0.55 + (top + 0.52) * t)
            for t in np.linspace(0, 1, n)]
    V, F = tube(path, [0.0035] * n, 6)
    B.add(V, F, m["silver"])
    grip_wrap(B, m["leather_b"], -0.12, 0.12, 0.018)
    V, F = crystal((0, 0, -0.62), (0, 0, -1), 0.09, 0.016, 6, 0.1)
    B.add(V, F, m["ice"], True)
    for z in (-0.13, 0.13, top - 0.02):
        ring_band(B, m["silver"], z, 0.022, 0.022)
    # claw cup
    V, F = lathe([(0.017, top - 0.01), (0.03, top + 0.02), (0.05, top + 0.06), (0.055, top + 0.075)], 14)
    B.add(V, F, m["silver"])
    for k in range(5):
        a = 2 * math.pi * k / 5
        d = np.array([math.cos(a), math.sin(a), 0.0])
        pts = [np.array([0, 0, top + 0.07 + 0.02 * j]) + d * (0.05 + 0.006 * j - 0.0018 * j * j) for j in range(8)]
        V, F = tube(pts, [0.006 * (1 - j / 8) + 0.0015 for j in range(8)], 6)
        B.add(V, F, m["silver"])
    rng = np.random.default_rng(3)
    c = np.array([0, 0, top + 0.08])
    V, F = crystal(c, (0, 0, 1), 0.26, 0.03, 6, 0.15)
    B.add(V, F, m["ice"], True)
    for k in range(7):
        a = 2 * math.pi * k / 7 + rng.uniform(-0.2, 0.2)
        d = np.array([math.cos(a), math.sin(a), 0.0])
        ax = d * rng.uniform(0.35, 0.7) + [0, 0, 1]
        V, F = crystal(c + d * 0.02, ax, rng.uniform(0.09, 0.17), rng.uniform(0.014, 0.022), 6, 0.15)
        B.add(V, F, m["ice"], True)
    return B.build()


def staff_nature(m):
    B = Builder("staff_nature")
    top = 0.88
    path = shaft(B, m["bark"], -0.64, top, 0.024, 0.02, 9, 0.008, 7, 0.008, 6)
    grip_wrap(B, m["leather_g"], -0.12, 0.12, 0.024)
    tip = np.array(path[-1])
    c = tip + [0, 0, 0.14]
    V, F = sphere(c, 0.04, 8, 6)        # low-poly gem (faceted)
    B.add(V, F, m["emerald"], True)
    for k in range(3):
        a = 2 * math.pi * k / 3
        d = np.array([math.cos(a), math.sin(a), 0.0])
        pts = []
        for j in range(12):
            t = j / 11
            out = 0.075 * math.sin(t * math.pi) + 0.01
            pts.append(tip + [0, 0, 0.3 * t] + d * out + np.cross(d, [0, 0, 1]) * 0.03 * t * t)
        V, F = tube(pts, [0.016 * (1 - t) + 0.003 for t in np.linspace(0, 1, 12)], 8)
        B.add(V, F, m["bark"])
        for j in (4, 7, 10):
            V, F = leaf(pts[j], d * 0.9 + [0, 0, 0.5] + np.cross(d, [0, 0, 1]) * 0.4, 0.07, 0.025)
            B.add(V, F, m["leaf"] if j % 2 else m["leaf2"])
    # vine
    n = 90
    vpath = [(0.026 * math.cos(t * 2 * math.pi * 4), 0.026 * math.sin(t * 2 * math.pi * 4), 0.2 + 0.6 * t) for t in np.linspace(0, 1, n)]
    V, F = tube(vpath, [0.004] * n, 6)
    B.add(V, F, m["leaf"])
    for j in range(8, n, 14):
        p = np.array(vpath[j])
        d = p * [1, 1, 0]
        d = d / (np.linalg.norm(d) + 1e-9)
        V, F = leaf(p, d + [0, 0, 0.6], 0.045, 0.018)
        B.add(V, F, m["leaf2"])
    return B.build()


def wand_star(m):
    B = Builder("wand_star")
    V, F = lathe([(0.0, -0.13), (0.012, -0.125), (0.015, -0.1), (0.014, 0.05), (0.009, 0.2), (0.006, 0.25)], 12)
    B.add(V, F, m["wood_light"])
    for z in (-0.105, 0.06, 0.245):
        ring_band(B, m["gold"], z, 0.016 if z < 0.2 else 0.009, 0.014, 12)
    V, F = sphere((0, 0, -0.135), 0.016, 10, 6)
    B.add(V, F, m["gold"])
    V, F = star((0, 0, 0.30), 0.05, 0.016, 5, (0, -1, 0))
    B.add(V, F, m["starglow"], True)
    for k, (dx, dz, r) in enumerate([(0.05, 0.25, 0.012), (-0.045, 0.34, 0.009), (0.035, 0.37, 0.007)]):
        V, F = star((dx, 0, dz), r, 0.005, 4, (0, -1, 0))
        B.add(V, F, m["starglow"], True)
    return B.build()


def grimoire(m):
    """held at the spine: origin in the palm, the book hangs along -Z of the hand frame."""
    B = Builder("grimoire")
    w, h, t = 0.17, 0.23, 0.065     # x: width (away from spine), z: height, y: thickness
    cz = 0.0
    # pages
    V, F = box((w / 2 + 0.006, 0, cz), (w - 0.006, t - 0.012, h - 0.014))
    B.add(V, F, m["page"], True)
    # covers + spine
    for sy in (-1, 1):
        V, F = box((w / 2, sy * (t / 2 - 0.004), cz), (w + 0.008, 0.008, h + 0.008))
        B.add(V, F, m["leather_v"], True)
    V, F = box((-0.002, 0, cz), (0.012, t, h + 0.008))
    B.add(V, F, m["leather_v"], True)
    for z in (-0.07, 0.0, 0.07):
        V, F = box((-0.006, 0, cz + z), (0.008, t + 0.004, 0.012))
        B.add(V, F, m["gold"], True)
    # gold corners + clasp
    for sx in (w - 0.012,):
        for sz in (-1, 1):
            for sy in (-1, 1):
                V, F = box((sx, sy * (t / 2 - 0.002), cz + sz * (h / 2 - 0.012)), (0.03, 0.006, 0.03))
                B.add(V, F, m["gold"], True)
    V, F = box((w + 0.006, 0, cz), (0.008, t + 0.006, 0.04))
    B.add(V, F, m["gold"], True)
    # glowing rune on the front cover (-Y)
    c = np.array([w / 2, -t / 2 - 0.0015, cz])
    n = 40
    for rr in (0.05, 0.036):
        path = [c + rr * np.array([math.cos(a), 0, math.sin(a)]) for a in np.linspace(0, 2 * math.pi, n)]
        V, F = tube(path, [0.0028] * n, 5, False)
        B.add(V, F, m["amethyst"])
    V, F = star(c + [0, -0.002, 0], 0.03, 0.003, 4, (0, -1, 0))
    B.add(V, F, m["amethyst"], True)
    return B.build()


def orb_arcane(m):
    B = Builder("orb_arcane")
    V, F = lathe([(0.0, -0.09), (0.014, -0.085), (0.017, -0.05), (0.015, 0.0), (0.02, 0.03), (0.032, 0.05)], 14)
    B.add(V, F, m["gold"])
    grip_wrap(B, m["leather_v"], -0.08, 0.0, 0.017)
    c = np.array([0, 0, 0.11])
    V, F = sphere(c, 0.06, 20, 14)
    B.add(V, F, m["amethyst"])
    for k in range(3):
        a = 2 * math.pi * k / 3
        d = np.array([math.cos(a), math.sin(a), 0.0])
        pts = [c + 0.066 * (math.cos(ph) * d + math.sin(ph) * np.array([0, 0, 1])) for ph in np.linspace(-1.2, 0.9, 12)]
        pts = [np.array([0, 0, 0.045]) + d * 0.02] + pts
        V, F = tube(pts, [0.008 * (1 - j / 13) + 0.002 for j in range(13)], 7)
        B.add(V, F, m["gold"])
    # orbiting ring
    path = [c + 0.09 * np.array([math.cos(a), math.sin(a) * 0.35, math.sin(a) * 0.5]) for a in np.linspace(0, 2 * math.pi, 50)]
    V, F = tube(path, [0.003] * 50, 5, False)
    B.add(V, F, m["gold"])
    return B.build()


def main():
    reset()
    os.makedirs(OUT, exist_ok=True)
    m = M()
    for name, fn in [("staff_arcane", staff_arcane), ("staff_fire", staff_fire), ("staff_frost", staff_frost),
                     ("staff_nature", staff_nature), ("wand_star", wand_star), ("grimoire", grimoire),
                     ("orb_arcane", orb_arcane)]:
        ob = fn(m)
        path = os.path.join(OUT, name + ".glb")
        sr.gltf_export(path, [ob], anims=False)
        print("WEAPON %s tris %d %.1f KB" % (name, sr.tris(ob), os.path.getsize(path) / 1e3), flush=True)


if __name__ == "__main__":
    main()
