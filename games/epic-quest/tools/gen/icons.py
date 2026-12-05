"""Paints the item, skill and talent icons into assets/icons/items/.

    python3 tools/gen/icons.py            # all icons
    python3 tools/gen/icons.py sword bow  # only these
    python3 tools/gen/icons.py --preview  # also writes docs/icons_preview.png

Requires numpy, pillow and scipy. After adding new icons run the Godot
import, then this script once more so their .import files get mipmaps. The game falls back to the vector
IconPainter for any id without a PNG, so new icon ids keep working.
"""
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from icon_engine import (Icon, arc_pts, mask_circle, mask_poly, mask_stroke, mask_ellipse, mask_ring, mask_arc,
                         to_image, is_empty, S)

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT, "assets", "icons", "items")

V = lambda x, y: (x, y)


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def norm(v):
    l = math.hypot(v[0], v[1]) or 1.0
    return (v[0] / l, v[1] / l)


def add(a, b, k=1.0):
    return (a[0] + b[0] * k, a[1] + b[1] * k)


def star_pts(c, outer, inner, n, rot=0.0):
    pts = []
    for i in range(n * 2):
        a = rot + math.pi * i / n - math.pi / 2
        r = outer if i % 2 == 0 else inner
        pts.append((c[0] + math.cos(a) * r, c[1] + math.sin(a) * r))
    return pts


# ====================================================================== parts
def blade(ic, tip, base, w, mat="steel", fuller=True):
    d = norm((tip[0] - base[0], tip[1] - base[1]))
    n = (-d[1], d[0])
    L = math.hypot(tip[0] - base[0], tip[1] - base[1])
    shoulder = add(base, d, L * 0.82)
    pts = [tip, add(shoulder, n, w), add(base, n, w), add(base, n, -w), add(shoulder, n, -w)]
    ic.poly(pts, mat=mat, profile="ridge", bevel=w * 1.05, height=0.55, grain_angle=math.atan2(d[1], d[0]) + math.pi / 2)
    if fuller:
        ic.stroke([add(base, d, L * 0.06), add(base, d, L * 0.62)], w * 0.32, mat="dsteel", bevel=w * 0.2, outline=0, shadow=False,
                  height=-0.6)


def guard(ic, at, d, half, mat="gold", tint=False):
    n = (-d[1], d[0])
    a, b = add(at, n, half), add(at, n, -half)
    ic.poly([add(a, d, 0.025), add(a, d, -0.03), add(at, d, -0.045), add(b, d, -0.03), add(b, d, 0.025), add(at, d, 0.04)],
            mat=mat, tint=tint, bevel=0.025)


def grip(ic, start, d, length, w=0.05, mat="leather", tint=False):
    end = add(start, d, length)
    ic.stroke([start, end], w, mat=mat, tint=tint, bevel=w * 0.5, grain_angle=math.atan2(d[1], d[0]))
    return end


def sword(ic, tip, gd, width, guard_half, grip_len, gem=True):
    d = norm((tip[0] - gd[0], tip[1] - gd[1]))
    back = (-d[0], -d[1])
    blade(ic, tip, gd, width)
    end = grip(ic, add(gd, back, 0.02), back, grip_len, w=width * 0.85, tint=True)
    guard(ic, gd, d, guard_half)
    ic.circle(add(end, back, 0.035), width * 0.75, mat="gold", bevel=width * 0.7, profile="dome")
    if gem:
        ic.circle(gd, width * 0.45, mat="gem", tint=True, bevel=width * 0.45, profile="ridge", outline=0.006)


# ====================================================================== icons
def i_sword():
    ic = Icon()
    sword(ic, (0.84, 0.16), (0.36, 0.64), 0.06, 0.13, 0.17)
    return ic


def i_greatsword():
    ic = Icon()
    sword(ic, (0.88, 0.1), (0.33, 0.65), 0.08, 0.17, 0.2)
    return ic


def i_dagger():
    ic = Icon()
    sword(ic, (0.76, 0.22), (0.42, 0.58), 0.055, 0.1, 0.14)
    return ic


def i_knives():
    ic = Icon()
    for tip, gd in [((0.5, 0.1), (0.3, 0.44)), ((0.86, 0.42), (0.52, 0.64)), ((0.72, 0.18), (0.44, 0.52))]:
        sword(ic, tip, gd, 0.042, 0.08, 0.1, gem=False)
    return ic


def axe_head(ic, top, d, s, double=False):
    """Axe blade(s) at `top` of a handle running along unit vector `d` (towards the head)."""
    n = (-d[1], d[0])
    if n[0] < 0:
        n = (-n[0], -n[1])

    def P(u, v):  # u across the handle (blade side), v along it
        return (top[0] + n[0] * u + d[0] * v, top[1] + n[1] * u + d[1] * v)

    def wing(sign):
        pts = [P(sign * 0.03, 0.09 * s), P(sign * 0.17 * s, 0.17 * s), P(sign * 0.3 * s, 0.25 * s), P(sign * 0.36 * s, 0.0),
               P(sign * 0.3 * s, -0.25 * s), P(sign * 0.17 * s, -0.17 * s), P(sign * 0.03, -0.09 * s)]
        ic.poly(pts, mat="steel", profile="ridge", bevel=0.075 * s, height=0.5, grain_angle=math.atan2(d[1], d[0]))
        edge = [P(sign * 0.3 * s, 0.23 * s), P(sign * 0.345 * s, 0.0), P(sign * 0.3 * s, -0.23 * s)]
        ic.stroke(edge, 0.018, mat="silver", outline=0, shadow=False, bevel=0.009)
    wing(1)
    if double:
        wing(-1)
    else:
        ic.poly([P(-0.03, 0.06 * s), P(-0.12 * s, 0.03), P(-0.12 * s, -0.03), P(-0.03, -0.06 * s)], mat="dsteel", bevel=0.03)
    ic.circle(top, 0.045 * s + 0.02, mat="dsteel", bevel=0.03, profile="dome")
    ic.circle(top, 0.02, mat="gem", tint=True, bevel=0.02, profile="ridge", outline=0.004)


def i_axe():
    ic = Icon()
    a, b = (0.28, 0.9), (0.52, 0.16)
    ic.stroke([a, b], 0.065, mat="wood", grain_angle=math.atan2(b[1] - a[1], b[0] - a[0]))
    ic.stroke([lerp(a, b, 0.06), lerp(a, b, 0.24)], 0.075, mat="leather")
    axe_head(ic, lerp(a, b, 0.86), norm((b[0] - a[0], b[1] - a[1])), 1.0)
    return ic


def i_greataxe():
    ic = Icon()
    a, b = (0.3, 0.94), (0.56, 0.08)
    ic.stroke([a, b], 0.07, mat="dwood", grain_angle=math.atan2(b[1] - a[1], b[0] - a[0]))
    ic.stroke([lerp(a, b, 0.05), lerp(a, b, 0.24)], 0.08, mat="leather")
    axe_head(ic, lerp(a, b, 0.8), norm((b[0] - a[0], b[1] - a[1])), 1.12, double=True)
    return ic


def i_bow():
    ic = Icon()
    c = (0.3, 0.5)
    a0, a1 = -1.15, 1.15
    top = (c[0] + math.cos(a0) * 0.42, c[1] + math.sin(a0) * 0.42)
    bot = (c[0] + math.cos(a1) * 0.42, c[1] + math.sin(a1) * 0.42)
    ic.stroke([top, (0.36, 0.5), bot], 0.012, mat="paper", outline=0.004, shadow=False, bevel=0.006)
    ic.arc(c, 0.42, a0, a1, 0.07, mat="wood", grain_angle=0.0)
    ic.stroke(arc_pts(c, 0.42, -0.22, 0.22, 8), 0.085, mat="leather", tint=True)
    # arrow
    ic.stroke([(0.36, 0.5), (0.84, 0.5)], 0.026, mat="wood", bevel=0.012)
    ic.poly([(0.36, 0.5), (0.3, 0.44), (0.42, 0.44), (0.46, 0.5), (0.42, 0.56), (0.3, 0.56)], mat="cloth", color=(0.9, 0.25, 0.2), bevel=0.02)
    ic.poly([(0.94, 0.5), (0.82, 0.44), (0.85, 0.5), (0.82, 0.56)], mat="steel", profile="ridge", bevel=0.03)
    return ic


def i_crossbow():
    ic = Icon()
    ic.arc((0.5, 0.62), 0.36, -2.65, -0.49, 0.06, mat="dsteel", grain_angle=0)
    l = (0.5 + math.cos(-2.65) * 0.36, 0.62 + math.sin(-2.65) * 0.36)
    r = (0.5 + math.cos(-0.49) * 0.36, 0.62 + math.sin(-0.49) * 0.36)
    ic.stroke([l, (0.5, 0.46), r], 0.012, mat="paper", outline=0.004, shadow=False, bevel=0.006)
    ic.poly([(0.45, 0.24), (0.55, 0.24), (0.57, 0.62), (0.6, 0.9), (0.4, 0.9), (0.43, 0.62)], mat="wood", grain_angle=math.pi / 2, bevel=0.04)
    ic.poly([(0.44, 0.66), (0.56, 0.66), (0.57, 0.76), (0.43, 0.76)], mat="leather", tint=True, bevel=0.02)
    ic.stroke([(0.5, 0.5), (0.5, 0.16)], 0.025, mat="wood", bevel=0.01)
    ic.poly([(0.5, 0.07), (0.45, 0.18), (0.55, 0.18)], mat="steel", profile="ridge", bevel=0.03)
    ic.circle((0.5, 0.44), 0.035, mat="gold", profile="dome", bevel=0.03)
    return ic


def i_staff():
    ic = Icon()
    ic.stroke([(0.26, 0.92), (0.4, 0.66), (0.6, 0.34)], 0.06, mat="dwood", grain_angle=-1.0)
    ic.ring((0.67, 0.24), 0.115, 0.04, mat="gold", bevel=0.02)
    for a in (0.6, 2.2, 3.8, 5.3):
        p = (0.67 + math.cos(a) * 0.14, 0.24 + math.sin(a) * 0.14)
        ic.poly([add(p, (0.0, -0.03)), add(p, (0.025, 0.0)), add(p, (0.0, 0.03)), add(p, (-0.025, 0.0))], mat="gold", bevel=0.015, profile="ridge")
    ic.stroke([(0.37, 0.71), (0.43, 0.6)], 0.075, mat="leather", bevel=0.03)
    ic.glow(mask_circle((0.67, 0.24), 0.17), None, 0.9, tint=True)
    ic.circle((0.67, 0.24), 0.075, mat="gem", tint=True, profile="ridge", bevel=0.07, outline=0.008)
    return ic


def i_wand():
    ic = Icon()
    ic.stroke([(0.28, 0.84), (0.66, 0.34)], 0.045, mat="wood", grain_angle=-0.92)
    ic.stroke([(0.3, 0.81), (0.38, 0.7)], 0.055, mat="gold", bevel=0.02)
    ic.glow(mask_circle((0.7, 0.28), 0.18), None, 1.0, tint=True)
    ic.poly(star_pts((0.7, 0.28), 0.12, 0.045, 4), mat="gem", tint=True, profile="ridge", bevel=0.05)
    return ic


def i_shield():
    ic = Icon()
    outer = [(0.5, 0.08), (0.84, 0.19), (0.8, 0.56), (0.5, 0.92), (0.2, 0.56), (0.16, 0.19)]
    inner = [(0.5, 0.17), (0.74, 0.25), (0.71, 0.53), (0.5, 0.8), (0.29, 0.53), (0.26, 0.25)]
    ic.poly(outer, mat="steel", bevel=0.05, profile="plate", height=1.2, grain_angle=0.3)
    ic.poly(inner, mat="cloth", tint=True, bevel=0.03, profile="round", height=0.6)
    ic.poly([(0.47, 0.2), (0.53, 0.2), (0.53, 0.4), (0.69, 0.4), (0.69, 0.46), (0.53, 0.46), (0.53, 0.76), (0.47, 0.76),
             (0.47, 0.46), (0.31, 0.46), (0.31, 0.4), (0.47, 0.4)], mat="gold", bevel=0.02, outline=0.008)
    ic.circle((0.5, 0.43), 0.055, mat="gold", profile="dome", bevel=0.05)
    for p in [(0.5, 0.12), (0.79, 0.21), (0.21, 0.21), (0.76, 0.54), (0.24, 0.54), (0.5, 0.86)]:
        ic.circle(p, 0.018, mat="silver", profile="dome", bevel=0.018, outline=0.004)
    return ic


def i_tome():
    ic = Icon()
    ic.poly([(0.24, 0.84), (0.78, 0.78), (0.8, 0.88), (0.26, 0.93)], mat="paper", bevel=0.015)
    ic.poly([(0.2, 0.16), (0.74, 0.11), (0.79, 0.81), (0.25, 0.87)], mat="leather", tint=True, bevel=0.04, profile="plate")
    ic.stroke([(0.24, 0.17), (0.29, 0.86)], 0.05, mat="dsteel", outline=0.006, bevel=0.02)
    for p in [(0.24, 0.17), (0.75, 0.12), (0.79, 0.8), (0.26, 0.86)]:
        ic.poly([add(p, (-0.04, -0.04)), add(p, (0.04, -0.04)), add(p, (0.04, 0.04)), add(p, (-0.04, 0.04))], mat="gold", bevel=0.02)
    ic.ring((0.52, 0.48), 0.15, 0.025, mat="gold", bevel=0.012)
    ic.poly(star_pts((0.52, 0.48), 0.12, 0.05, 5), mat="gold", bevel=0.03, profile="ridge")
    ic.circle((0.52, 0.48), 0.035, mat="gem", color=(0.3, 0.8, 1.0), profile="ridge", bevel=0.03, outline=0.005)
    return ic


def i_helmet():
    ic = Icon()
    shell = [(0.18, 0.64), (0.2, 0.38), (0.32, 0.2), (0.5, 0.14), (0.68, 0.2), (0.8, 0.38), (0.82, 0.64), (0.74, 0.88), (0.6, 0.88),
             (0.6, 0.58), (0.4, 0.58), (0.4, 0.88), (0.26, 0.88)]
    ic.poly(shell, mat="steel", bevel=0.09, profile="round", height=0.9)
    ic.poly([(0.22, 0.48), (0.78, 0.48), (0.78, 0.56), (0.22, 0.56)], mat="dsteel", bevel=0.02, outline=0.006)
    ic.stroke([(0.5, 0.12), (0.5, 0.46)], 0.06, mat="gold", bevel=0.025)
    ic.poly([(0.47, 0.15), (0.34, 0.05), (0.5, 0.03), (0.66, 0.06), (0.53, 0.15)], mat="cloth", tint=True, bevel=0.025, outline=0.008)
    return ic


def i_hood():
    ic = Icon()
    ic.poly([(0.5, 0.08), (0.74, 0.24), (0.84, 0.6), (0.9, 0.9), (0.1, 0.9), (0.16, 0.6), (0.26, 0.24)], mat="cloth", tint=True, bevel=0.1, height=0.8)
    ic.poly([(0.5, 0.32), (0.66, 0.46), (0.64, 0.8), (0.36, 0.8), (0.34, 0.46)], mat="plain", color=(0.05, 0.04, 0.07), bevel=0.06, outline=0.0, shadow=False, height=-0.6)
    ic.circle((0.44, 0.56), 0.02, mat="plain", color=(1.0, 0.85, 0.4), emissive=0.8, outline=0)
    ic.circle((0.56, 0.56), 0.02, mat="plain", color=(1.0, 0.85, 0.4), emissive=0.8, outline=0)
    return ic


def i_hat():
    ic = Icon()
    ic.ellipse((0.5, 0.78), 0.42, 0.1, mat="cloth", tint=True, bevel=0.05)
    ic.poly([(0.28, 0.78), (0.4, 0.42), (0.47, 0.12), (0.66, 0.26), (0.6, 0.32), (0.64, 0.5), (0.72, 0.78)], mat="cloth", tint=True, bevel=0.07)
    ic.poly([(0.29, 0.66), (0.71, 0.66), (0.72, 0.74), (0.28, 0.74)], mat="leather", bevel=0.015)
    ic.poly([(0.46, 0.66), (0.54, 0.66), (0.54, 0.74), (0.46, 0.74)], mat="gold", bevel=0.015)
    ic.poly(star_pts((0.53, 0.46), 0.06, 0.025, 5), mat="gold", bevel=0.02, profile="ridge")
    return ic


def i_chest():
    ic = Icon()
    body = [(0.3, 0.14), (0.42, 0.2), (0.58, 0.2), (0.7, 0.14), (0.87, 0.28), (0.78, 0.46), (0.74, 0.88), (0.26, 0.88), (0.22, 0.46), (0.13, 0.28)]
    ic.poly(body, mat="cloth", tint=True, bevel=0.06)
    ic.poly([(0.3, 0.2), (0.7, 0.2), (0.72, 0.56), (0.5, 0.64), (0.28, 0.56)], mat="steel", bevel=0.07, height=0.9)
    ic.poly([(0.12, 0.28), (0.3, 0.13), (0.36, 0.3), (0.2, 0.42)], mat="steel", bevel=0.04)
    ic.poly([(0.88, 0.28), (0.7, 0.13), (0.64, 0.3), (0.8, 0.42)], mat="steel", bevel=0.04)
    ic.stroke([(0.3, 0.7), (0.7, 0.7)], 0.05, mat="leather", bevel=0.02)
    ic.poly([(0.45, 0.66), (0.55, 0.66), (0.55, 0.74), (0.45, 0.74)], mat="gold", bevel=0.015)
    ic.stroke([(0.5, 0.24), (0.5, 0.58)], 0.02, mat="gold", outline=0.004, bevel=0.01)
    return ic


def i_robe():
    ic = Icon()
    ic.poly([(0.36, 0.12), (0.64, 0.12), (0.86, 0.32), (0.72, 0.42), (0.86, 0.92), (0.14, 0.92), (0.28, 0.42), (0.14, 0.32)], mat="cloth", tint=True, bevel=0.07)
    ic.poly([(0.44, 0.13), (0.56, 0.13), (0.58, 0.92), (0.42, 0.92)], mat="cloth", color=(0.92, 0.86, 0.7), bevel=0.02)
    ic.stroke([(0.29, 0.46), (0.71, 0.46)], 0.04, mat="gold", bevel=0.015)
    for y in (0.6, 0.72, 0.84):
        ic.circle((0.5, y), 0.02, mat="gold", profile="dome", bevel=0.02, outline=0.004)
    return ic


def i_cape():
    ic = Icon()
    ic.poly([(0.32, 0.14), (0.68, 0.14), (0.88, 0.92), (0.68, 0.84), (0.5, 0.93), (0.32, 0.84), (0.12, 0.92)], mat="cloth", tint=True, bevel=0.08)
    for x in (0.38, 0.5, 0.62):
        ic.stroke([(x, 0.22), (x + (x - 0.5) * 0.6, 0.82)], 0.012, mat="plain", color=(0.0, 0.0, 0.0), alpha=0.25, outline=0, shadow=False)
    ic.stroke([(0.3, 0.16), (0.7, 0.16)], 0.04, mat="gold", bevel=0.015)
    ic.circle((0.5, 0.17), 0.055, mat="gold", profile="dome", bevel=0.05)
    ic.circle((0.5, 0.17), 0.03, mat="gem", color=(0.9, 0.15, 0.2), profile="ridge", bevel=0.03, outline=0.004)
    return ic


def i_gloves():
    ic = Icon()
    hand = [(0.3, 0.86), (0.3, 0.46), (0.2, 0.36), (0.28, 0.29), (0.38, 0.38), (0.4, 0.14), (0.48, 0.13), (0.5, 0.3), (0.53, 0.11),
            (0.62, 0.11), (0.62, 0.3), (0.68, 0.17), (0.76, 0.19), (0.72, 0.5), (0.7, 0.86)]
    ic.poly(hand, mat="leather", tint=True, bevel=0.05)
    ic.poly([(0.27, 0.66), (0.73, 0.66), (0.75, 0.9), (0.25, 0.9)], mat="steel", bevel=0.04)
    for x in (0.4, 0.5, 0.6):
        ic.circle((x, 0.78), 0.018, mat="gold", profile="dome", bevel=0.018, outline=0.004)
    return ic


def i_legs():
    ic = Icon()
    ic.poly([(0.25, 0.12), (0.75, 0.12), (0.79, 0.9), (0.56, 0.9), (0.5, 0.4), (0.44, 0.9), (0.21, 0.9)], mat="cloth", tint=True, bevel=0.06)
    ic.poly([(0.27, 0.46), (0.45, 0.46), (0.44, 0.62), (0.27, 0.62)], mat="steel", bevel=0.04)
    ic.poly([(0.73, 0.46), (0.55, 0.46), (0.56, 0.62), (0.73, 0.62)], mat="steel", bevel=0.04)
    ic.stroke([(0.25, 0.17), (0.75, 0.17)], 0.06, mat="leather", bevel=0.02)
    ic.poly([(0.45, 0.13), (0.55, 0.13), (0.55, 0.21), (0.45, 0.21)], mat="gold", bevel=0.015)
    return ic


def i_boots():
    ic = Icon()
    ic.poly([(0.3, 0.1), (0.58, 0.1), (0.58, 0.6), (0.84, 0.7), (0.88, 0.88), (0.26, 0.88)], mat="leather", tint=True, bevel=0.06)
    ic.poly([(0.26, 0.82), (0.88, 0.82), (0.88, 0.9), (0.26, 0.9)], mat="dwood", bevel=0.015)
    ic.poly([(0.27, 0.1), (0.61, 0.1), (0.61, 0.24), (0.27, 0.24)], mat="leather", bevel=0.03)
    ic.stroke([(0.3, 0.42), (0.58, 0.42)], 0.03, mat="steel", bevel=0.01)
    ic.circle((0.44, 0.42), 0.025, mat="gold", profile="dome", bevel=0.02, outline=0.004)
    return ic


def i_amulet():
    ic = Icon()
    ic.arc((0.5, 0.28), 0.26, 0.15, math.pi - 0.15, 0.025, mat="gold", bevel=0.012)
    ic.poly([(0.5, 0.48), (0.68, 0.66), (0.5, 0.9), (0.32, 0.66)], mat="gold", bevel=0.04, profile="ridge")
    ic.glow(mask_circle((0.5, 0.67), 0.13), None, 0.6, tint=True)
    ic.poly([(0.5, 0.54), (0.62, 0.66), (0.5, 0.82), (0.38, 0.66)], mat="gem", tint=True, bevel=0.07, profile="ridge", outline=0.006)
    return ic


def i_ring():
    ic = Icon()
    ic.ring((0.5, 0.6), 0.22, 0.075, mat="gold", bevel=0.035)
    ic.poly([(0.38, 0.38), (0.62, 0.38), (0.58, 0.46), (0.42, 0.46)], mat="gold", bevel=0.02)
    ic.glow(mask_circle((0.5, 0.29), 0.14), None, 0.5, tint=True)
    ic.poly([(0.5, 0.16), (0.63, 0.28), (0.5, 0.42), (0.37, 0.28)], mat="gem", tint=True, bevel=0.07, profile="ridge", outline=0.007)
    return ic


def potion(liquid_color, glow=False):
    ic = Icon()
    flask = [(0.42, 0.16), (0.58, 0.16), (0.58, 0.34), (0.77, 0.5), (0.8, 0.7), (0.66, 0.89), (0.34, 0.89), (0.2, 0.7), (0.23, 0.5), (0.42, 0.34)]
    ic.poly(flask, mat="plain", color=(0.1, 0.12, 0.16), bevel=0.03, alpha=0.55, shadow=False)
    ic.poly([(0.25, 0.55), (0.75, 0.55), (0.77, 0.7), (0.64, 0.86), (0.36, 0.86), (0.23, 0.7)], mat="liquid", color=liquid_color, bevel=0.12,
            outline=0, shadow=False, emissive=0.25 if glow else 0.08)
    for p, r in [((0.42, 0.7), 0.022), ((0.56, 0.64), 0.014), ((0.6, 0.76), 0.018)]:
        ic.circle(p, r, mat="glass", outline=0, shadow=False, bevel=0.012)
    ic.poly(flask, mat="glass", bevel=0.06, outline=0.012, shadow=False)
    ic.stroke([(0.31, 0.56), (0.29, 0.72)], 0.03, mat="plain", color=(1, 1, 1), alpha=0.6, outline=0, shadow=False)
    ic.poly([(0.39, 0.07), (0.61, 0.07), (0.6, 0.18), (0.4, 0.18)], mat="wood", bevel=0.03, grain_angle=0.0)
    ic.stroke([(0.4, 0.2), (0.6, 0.2)], 0.03, mat="gold", bevel=0.01)
    return ic


def i_potion_red():
    return potion((0.92, 0.1, 0.14))


def i_potion_blue():
    return potion((0.15, 0.42, 1.0))


def i_potion_gold():
    ic = potion((1.0, 0.72, 0.12), glow=True)
    return ic


def i_essence():
    ic = Icon()
    ic.glow(mask_circle((0.5, 0.5), 0.34), None, 1.0, tint=True)
    ic.poly(star_pts((0.5, 0.5), 0.3, 0.1, 4, math.pi / 4), mat="gem", tint=True, profile="ridge", bevel=0.1, outline=0.008)
    ic.poly(star_pts((0.5, 0.5), 0.2, 0.06, 4), mat="gem", tint=True, profile="ridge", bevel=0.06, outline=0.006)
    return ic


def i_dust():
    ic = Icon()
    ic.ellipse((0.5, 0.74), 0.3, 0.12, mat="plain", color=(0.86, 0.84, 0.78), bevel=0.06)
    for p in [(0.34, 0.6, 0.11), (0.6, 0.62, 0.12), (0.48, 0.46, 0.1), (0.7, 0.44, 0.06), (0.3, 0.4, 0.05)]:
        ic.circle((p[0], p[1]), p[2], mat="stone", color=(0.9, 0.88, 0.82), bevel=p[2], profile="dome")
    for p in [(0.24, 0.26), (0.62, 0.24), (0.78, 0.3), (0.42, 0.22)]:
        ic.poly(star_pts(p, 0.03, 0.01, 4), mat="plain", color=(1, 1, 0.9), emissive=0.6, outline=0, shadow=False)
    return ic


def i_scale():
    ic = Icon()
    ic.poly([(0.5, 0.1), (0.8, 0.34), (0.74, 0.72), (0.5, 0.92), (0.26, 0.72), (0.2, 0.34)], mat="gem", tint=True, profile="dome", bevel=0.22)
    ic.stroke(arc_pts((0.5, 0.0), 0.62, 1.2, 1.94, 16), 0.02, mat="plain", color=(0, 0, 0), alpha=0.35, outline=0, shadow=False)
    ic.stroke(arc_pts((0.5, -0.2), 0.62, 1.25, 1.89, 16), 0.015, mat="plain", color=(1, 1, 1), alpha=0.4, outline=0, shadow=False)
    return ic


def i_ore():
    ic = Icon()
    ic.poly([(0.16, 0.68), (0.28, 0.34), (0.54, 0.2), (0.82, 0.38), (0.86, 0.7), (0.58, 0.86)], mat="stone", bevel=0.12, profile="ridge")
    for p, r in [((0.4, 0.52), 0.07), ((0.64, 0.42), 0.06), ((0.6, 0.68), 0.05)]:
        ic.poly([add(p, (0, -r)), add(p, (r, 0)), add(p, (0, r)), add(p, (-r, 0))], mat="gem", tint=True, profile="ridge", bevel=r, outline=0.005)
    return ic


def i_tusk():
    ic = Icon()
    ic.poly([(0.2, 0.88), (0.36, 0.8), (0.58, 0.56), (0.73, 0.3), (0.82, 0.1), (0.62, 0.28), (0.4, 0.5), (0.22, 0.66)], mat="bone", bevel=0.07)
    ic.poly([(0.16, 0.82), (0.3, 0.68), (0.36, 0.78), (0.24, 0.92)], mat="leather", tint=True, bevel=0.03)
    return ic


def i_gel():
    ic = Icon()
    ic.poly([(0.5, 0.16), (0.7, 0.46), (0.8, 0.72), (0.66, 0.88), (0.34, 0.88), (0.2, 0.72), (0.3, 0.46)], mat="liquid", tint=True, bevel=0.2, profile="dome")
    ic.circle((0.4, 0.58), 0.05, mat="plain", color=(1, 1, 1), alpha=0.7, outline=0, shadow=False)
    ic.circle((0.6, 0.72), 0.025, mat="plain", color=(1, 1, 1), alpha=0.5, outline=0, shadow=False)
    return ic


def leaf(ic, c, size, angle, color, tint=False):
    d = (math.cos(angle), math.sin(angle))
    n = (-d[1], d[0])
    pts = [add(c, d, -size), add(add(c, d, -size * 0.3), n, size * 0.45), add(add(c, d, size * 0.4), n, size * 0.32), add(c, d, size),
           add(add(c, d, size * 0.4), n, -size * 0.32), add(add(c, d, -size * 0.3), n, -size * 0.45)]
    ic.poly(pts, mat="plain", color=color, tint=tint, bevel=size * 0.35, profile="ridge")


def i_herb():
    ic = Icon()
    ic.stroke([(0.5, 0.92), (0.5, 0.6)], 0.035, mat="plain", color=(0.3, 0.55, 0.2))
    leaf(ic, (0.5, 0.4), 0.27, -math.pi / 2 + 0.3, (0.35, 0.75, 0.3))
    leaf(ic, (0.33, 0.6), 0.2, -math.pi / 2 - 0.9, (0.3, 0.65, 0.25))
    leaf(ic, (0.67, 0.62), 0.2, -math.pi / 2 + 1.1, (0.42, 0.8, 0.35))
    ic.circle((0.56, 0.3), 0.05, mat="gem", tint=True, profile="dome", bevel=0.05, outline=0.006)
    return ic


def i_key():
    ic = Icon()
    ic.ring((0.32, 0.34), 0.13, 0.065, mat="gold", bevel=0.03)
    ic.stroke([(0.42, 0.44), (0.82, 0.86)], 0.065, mat="gold", bevel=0.03)
    ic.stroke([(0.68, 0.72), (0.6, 0.8)], 0.055, mat="gold", bevel=0.025)
    ic.stroke([(0.77, 0.81), (0.69, 0.89)], 0.055, mat="gold", bevel=0.025)
    ic.circle((0.32, 0.34), 0.045, mat="gem", tint=True, profile="ridge", bevel=0.04, outline=0.006)
    return ic


# ----------------------------------------------------------------- skills
def flame_pts(c, h):
    return [add(c, (0, -h)), add(c, (h * 0.2, -h * 0.62)), add(c, (h * 0.42, -h * 0.32)), add(c, (h * 0.46, h * 0.1)), add(c, (h * 0.24, h * 0.42)),
            add(c, (-h * 0.24, h * 0.42)), add(c, (-h * 0.46, h * 0.1)), add(c, (-h * 0.36, -h * 0.3)), add(c, (-h * 0.16, -h * 0.2)), add(c, (-h * 0.12, -h * 0.55))]


def i_fire():
    ic = Icon()
    ic.glow(mask_circle((0.5, 0.56), 0.36), (1.0, 0.45, 0.1), 1.0)
    ic.poly(flame_pts((0.5, 0.58), 0.44), mat="plain", color=(0.95, 0.3, 0.06), emissive=0.35, bevel=0.1)
    ic.poly(flame_pts((0.5, 0.66), 0.3), mat="plain", color=(1.0, 0.62, 0.12), emissive=0.5, bevel=0.06, outline=0, shadow=False)
    ic.poly(flame_pts((0.5, 0.74), 0.16), mat="plain", color=(1.0, 0.95, 0.6), emissive=0.8, bevel=0.04, outline=0, shadow=False)
    return ic


def i_meteor():
    ic = Icon()
    for i in range(3):
        ic.stroke([(0.14 + i * 0.1, 0.1), (0.54 + i * 0.04, 0.58)], 0.07 - i * 0.015, mat="plain", color=(1.0, 0.55 + i * 0.1, 0.2), alpha=0.55 - i * 0.12,
                  outline=0, shadow=False, emissive=0.6)
    ic.glow(mask_circle((0.62, 0.66), 0.26), (1.0, 0.45, 0.1), 1.0)
    ic.circle((0.62, 0.66), 0.16, mat="stone", color=(0.45, 0.25, 0.15), bevel=0.14, profile="dome")
    for p in [(0.56, 0.6), (0.68, 0.72), (0.66, 0.58)]:
        ic.circle(p, 0.035, mat="plain", color=(1.0, 0.7, 0.2), emissive=0.9, outline=0, shadow=False)
    return ic


def i_ice():
    ic = Icon()
    ic.glow(mask_circle((0.5, 0.5), 0.36), (0.5, 0.8, 1.0), 0.6)
    for i in range(6):
        a = math.pi * i / 3 - math.pi / 2
        tip = (0.5 + math.cos(a) * 0.4, 0.5 + math.sin(a) * 0.4)
        n = (-math.sin(a), math.cos(a))
        ic.poly([tip, add((0.5, 0.5), n, 0.06), add((0.5, 0.5), n, -0.06)], mat="glass", color=(0.75, 0.92, 1.0), bevel=0.05, profile="ridge", alpha=1.6)
        ic.poly([tip, add((0.5, 0.5), n, 0.05), add((0.5, 0.5), n, -0.05)], mat="gem", color=(0.7, 0.9, 1.0), bevel=0.05, profile="ridge", outline=0.006)
    ic.poly(star_pts((0.5, 0.5), 0.12, 0.05, 6), mat="gem", color=(0.9, 0.97, 1.0), profile="ridge", bevel=0.06)
    return ic


def bolt_pts(a, s):
    pts = [(0.05, -0.38), (-0.16, 0.04), (0.0, 0.04), (-0.09, 0.4), (0.18, -0.07), (0.02, -0.07), (0.15, -0.38)]
    return [(a[0] + p[0] * s, a[1] + p[1] * s) for p in pts]


def i_lightning():
    ic = Icon()
    ic.glow(mask_circle((0.5, 0.5), 0.36), (0.45, 0.65, 1.0), 1.0)
    ic.poly(bolt_pts((0.5, 0.5), 1.15), mat="plain", color=(0.85, 0.92, 1.0), emissive=0.6, bevel=0.06, profile="ridge")
    return ic


def i_arcane(n=4):
    ic = Icon()
    ic.glow(mask_circle((0.5, 0.5), 0.38), (0.7, 0.4, 1.0), 1.0)
    ic.ring((0.5, 0.5), 0.3, 0.03, mat="plain", color=(0.85, 0.6, 1.0), emissive=0.5, bevel=0.015)
    ic.ring((0.5, 0.5), 0.22, 0.015, mat="plain", color=(0.85, 0.6, 1.0), emissive=0.5, bevel=0.01, outline=0.006)
    ic.poly(star_pts((0.5, 0.5), 0.22, 0.07, n, math.pi / 4), mat="gem", color=(0.85, 0.65, 1.0), emissive=0.3, profile="ridge", bevel=0.08)
    return ic


def i_blink():
    return i_arcane(6)


def i_holy():
    ic = Icon()
    ic.glow(mask_circle((0.5, 0.5), 0.4), (1.0, 0.9, 0.5), 1.0)
    for i in range(8):
        a = math.tau * i / 8
        ic.stroke([(0.5 + math.cos(a) * 0.2, 0.5 + math.sin(a) * 0.2), (0.5 + math.cos(a) * 0.42, 0.5 + math.sin(a) * 0.42)], 0.03,
                  mat="gold", outline=0.004, bevel=0.012, emissive=0.3)
    ic.poly([(0.46, 0.2), (0.54, 0.2), (0.54, 0.4), (0.68, 0.4), (0.68, 0.48), (0.54, 0.48), (0.54, 0.82), (0.46, 0.82), (0.46, 0.48),
             (0.32, 0.48), (0.32, 0.4), (0.46, 0.4)], mat="gold", color=(1.0, 0.9, 0.6), emissive=0.25, bevel=0.035)
    return ic


def heart(ic, col, emit=0.1):
    m = np.maximum(np.maximum(mask_circle((0.37, 0.4), 0.15), mask_circle((0.63, 0.4), 0.15)),
                   mask_poly([(0.24, 0.46), (0.76, 0.46), (0.5, 0.84)]))
    ic.add(m, mat="gem", color=col, bevel=0.14, profile="dome", emissive=emit)


def i_heart():
    ic = Icon()
    ic.glow(mask_circle((0.5, 0.52), 0.36), (1.0, 0.3, 0.35), 0.8)
    heart(ic, (0.92, 0.16, 0.24))
    return ic


def i_heal():
    ic = Icon()
    ic.glow(mask_circle((0.5, 0.52), 0.36), (0.4, 1.0, 0.5), 0.8)
    heart(ic, (0.35, 0.88, 0.45), 0.15)
    ic.poly([(0.46, 0.34), (0.54, 0.34), (0.54, 0.45), (0.65, 0.45), (0.65, 0.53), (0.54, 0.53), (0.54, 0.64), (0.46, 0.64), (0.46, 0.53),
             (0.35, 0.53), (0.35, 0.45), (0.46, 0.45)], mat="plain", color=(1, 1, 1), emissive=0.4, bevel=0.02)
    return ic


def i_charge():
    ic = Icon()
    for i in range(3):
        ic.stroke([(0.1, 0.38 + i * 0.12), (0.4, 0.38 + i * 0.12)], 0.03, mat="plain", color=(1, 1, 1), alpha=0.6, outline=0, shadow=False)
    ic.poly([(0.38, 0.28), (0.62, 0.28), (0.9, 0.5), (0.62, 0.72), (0.38, 0.72), (0.55, 0.5)], mat="steel", tint=True, bevel=0.07, profile="ridge")
    return ic


def i_whirl():
    ic = Icon()
    for i in range(3):
        ic.arc((0.5, 0.5), 0.14 + i * 0.12, i * 2.0, i * 2.0 + 3.6, 0.04, mat="steel", tint=i == 2, bevel=0.02)
    sword(ic, (0.8, 0.24), (0.5, 0.54), 0.04, 0.08, 0.09, gem=False)
    return ic


def arrow(ic, a, b, fletch=(0.9, 0.3, 0.25)):
    d = norm((b[0] - a[0], b[1] - a[1]))
    n = (-d[1], d[0])
    ic.stroke([a, add(b, d, -0.06)], 0.028, mat="wood", bevel=0.012, grain_angle=math.atan2(d[1], d[0]))
    ic.poly([add(b, d, 0.04), add(add(b, d, -0.08), n, 0.05), add(b, d, -0.05), add(add(b, d, -0.08), n, -0.05)], mat="steel", bevel=0.03, profile="ridge")
    ic.poly([a, add(add(a, n, 0.05), d, 0.02), add(add(a, n, 0.045), d, 0.12), add(a, d, 0.1), add(add(a, n, -0.045), d, 0.12), add(add(a, n, -0.05), d, 0.02)],
            mat="cloth", color=fletch, bevel=0.02)


def i_arrow():
    ic = Icon()
    arrow(ic, (0.14, 0.84), (0.84, 0.16))
    return ic


def i_volley():
    ic = Icon()
    for o in (-0.17, 0.0, 0.17):
        arrow(ic, (0.14 + o, 0.84 - o * 0.0 + abs(o) * 0.3), (0.84 + o * 0.5, 0.16 + o))
    return ic


def i_rain():
    ic = Icon()
    for i in range(5):
        x = 0.18 + i * 0.16
        y = (i % 2) * 0.1
        arrow(ic, (x, 0.08 + y), (x, 0.8 + y * 0.5))
    return ic


def i_trap():
    ic = Icon()
    ic.ellipse((0.5, 0.72), 0.36, 0.1, mat="dsteel", bevel=0.04)
    for i in range(7):
        x = 0.22 + i * 0.094
        ic.poly([(x - 0.04, 0.7), (x, 0.42 + (i % 2) * 0.08), (x + 0.04, 0.7)], mat="steel", bevel=0.03, profile="ridge")
    ic.ring((0.5, 0.72), 0.06, 0.03, mat="steel", bevel=0.015)
    return ic


def i_roll():
    ic = Icon()
    ic.arc((0.5, 0.56), 0.3, math.pi * 1.05, math.pi * 1.95, 0.06, mat="plain", color=(0.95, 0.95, 1.0), bevel=0.03)
    ic.poly([(0.78, 0.46), (0.88, 0.7), (0.66, 0.62)], mat="plain", color=(0.95, 0.95, 1.0), bevel=0.03)
    ic.circle((0.5, 0.62), 0.11, mat="cloth", tint=True, bevel=0.1, profile="dome")
    return ic


def i_leap():
    ic = Icon()
    ic.stroke([(0.14, 0.88), (0.86, 0.88)], 0.06, mat="stone", color=(0.6, 0.45, 0.3))
    ic.arc((0.5, 0.62), 0.32, math.pi * 1.05, math.pi * 1.95, 0.05, mat="plain", color=(0.95, 0.95, 1.0), bevel=0.03)
    ic.poly([(0.8, 0.52), (0.88, 0.74), (0.68, 0.66)], mat="plain", color=(0.95, 0.95, 1.0), bevel=0.03)
    ic.circle((0.5, 0.26), 0.11, mat="cloth", tint=True, bevel=0.1, profile="dome")
    return ic


def i_shadow():
    ic = Icon()
    ic.glow(mask_circle((0.5, 0.5), 0.4), (0.45, 0.2, 0.7), 1.0)
    ic.poly([(0.5, 0.12), (0.72, 0.34), (0.7, 0.88), (0.3, 0.88), (0.28, 0.34)], mat="cloth", color=(0.14, 0.1, 0.2), bevel=0.08)
    ic.poly([(0.5, 0.26), (0.62, 0.38), (0.6, 0.56), (0.4, 0.56), (0.38, 0.38)], mat="plain", color=(0.02, 0.01, 0.04), outline=0, shadow=False)
    for x in (0.44, 0.56):
        ic.circle((x, 0.42), 0.025, mat="plain", color=(0.85, 0.5, 1.0), emissive=1.0, outline=0, shadow=False)
    return ic


def i_poison():
    ic = Icon()
    ic.poly([(0.5, 0.1), (0.72, 0.46), (0.76, 0.66), (0.62, 0.82), (0.38, 0.82), (0.24, 0.66), (0.28, 0.46)], mat="liquid", color=(0.42, 0.85, 0.2), bevel=0.18, profile="dome")
    ic.circle((0.42, 0.56), 0.05, mat="plain", color=(0.9, 1, 0.8), alpha=0.8, outline=0, shadow=False)
    ic.circle((0.74, 0.86), 0.05, mat="liquid", color=(0.42, 0.85, 0.2), bevel=0.05, profile="dome")
    # skull hint
    ic.circle((0.5, 0.66), 0.08, mat="bone", bevel=0.05, outline=0.006)
    for x in (0.47, 0.53):
        ic.circle((x, 0.65), 0.015, mat="plain", color=(0.05, 0.05, 0.05), outline=0, shadow=False)
    return ic


def i_smoke():
    ic = Icon()
    for p in [(0.34, 0.64, 0.17), (0.62, 0.62, 0.19), (0.48, 0.42, 0.19), (0.7, 0.36, 0.12), (0.28, 0.38, 0.11)]:
        ic.circle((p[0], p[1]), p[2], mat="cloth", color=(0.62, 0.6, 0.7), bevel=p[2], profile="dome")
    return ic


def i_rage():
    ic = Icon()
    ic.glow(mask_circle((0.5, 0.5), 0.4), (1.0, 0.15, 0.1), 1.0)
    ic.circle((0.5, 0.52), 0.3, mat="flesh", color=(0.75, 0.15, 0.1), bevel=0.25, profile="dome")
    ic.poly([(0.24, 0.36), (0.46, 0.46), (0.28, 0.5)], mat="plain", color=(1, 0.85, 0.3), emissive=0.8, bevel=0.02)
    ic.poly([(0.76, 0.36), (0.54, 0.46), (0.72, 0.5)], mat="plain", color=(1, 0.85, 0.3), emissive=0.8, bevel=0.02)
    ic.poly([(0.32, 0.64), (0.68, 0.64), (0.62, 0.74), (0.38, 0.74)], mat="plain", color=(0.1, 0.02, 0.02), bevel=0.02)
    for x in (0.4, 0.5, 0.6):
        ic.poly([(x - 0.03, 0.64), (x + 0.03, 0.64), (x, 0.7)], mat="bone", bevel=0.01, outline=0.003)
    return ic


def i_blood():
    ic = Icon()
    ic.glow(mask_circle((0.5, 0.5), 0.4), (1.0, 0.15, 0.1), 0.9)
    ic.poly([(0.5, 0.12), (0.72, 0.5), (0.72, 0.7), (0.5, 0.88), (0.28, 0.7), (0.28, 0.5)], mat="liquid", color=(0.78, 0.04, 0.08), bevel=0.2, profile="dome")
    ic.circle((0.42, 0.6), 0.045, mat="plain", color=(1, 0.8, 0.8), alpha=0.75, outline=0, shadow=False)
    return ic


def i_roar():
    ic = Icon()
    for i in range(3):
        ic.arc((0.3, 0.5), 0.2 + i * 0.14, -0.75, 0.75, 0.05, mat="plain", color=(1, 0.75 - i * 0.1, 0.3), emissive=0.3, alpha=1.0 - i * 0.2, bevel=0.02)
    ic.circle((0.24, 0.5), 0.12, mat="flesh", tint=True, bevel=0.1, profile="dome")
    return ic


def i_quake():
    ic = Icon()
    ic.poly([(0.06, 0.58), (0.94, 0.58), (0.94, 0.8), (0.06, 0.8)], mat="stone", color=(0.55, 0.4, 0.28), bevel=0.04)
    ic.poly([(0.5, 0.56), (0.42, 0.68), (0.54, 0.74), (0.44, 0.92), (0.62, 0.72), (0.52, 0.66), (0.58, 0.56)], mat="plain", color=(1, 0.6, 0.2), emissive=0.8, bevel=0.02)
    for i in range(3):
        ic.poly([(0.2 + i * 0.27, 0.58), (0.28 + i * 0.27, 0.24 + (i % 2) * 0.1), (0.36 + i * 0.27, 0.58)], mat="stone", color=(0.6, 0.5, 0.42), bevel=0.06, profile="ridge")
    return ic


def i_roots():
    ic = Icon()
    for i in range(4):
        x = 0.2 + i * 0.2
        ic.arc((x + 0.1, 0.94), 0.3 + (i % 2) * 0.1, math.pi * 1.25, math.pi * 1.62, 0.055, mat="wood", bevel=0.025)
    leaf(ic, (0.42, 0.26), 0.12, -0.6, (0.4, 0.8, 0.35))
    leaf(ic, (0.68, 0.34), 0.1, 0.4, (0.4, 0.8, 0.35))
    return ic


def i_firefly():
    ic = Icon()
    for p in [(0.3, 0.3, 0.07), (0.62, 0.24, 0.06), (0.5, 0.52, 0.09), (0.74, 0.6, 0.06), (0.3, 0.7, 0.07)]:
        ic.glow(mask_circle((p[0], p[1]), p[2] * 1.6), (0.8, 1.0, 0.4), 1.0)
        ic.circle((p[0], p[1]), p[2] * 0.5, mat="plain", color=(1, 1, 0.75), emissive=1.0, outline=0, shadow=False)
    return ic


def i_bloom():
    ic = Icon()
    for i in range(6):
        a = math.tau * i / 6
        leaf(ic, (0.5 + math.cos(a) * 0.2, 0.5 + math.sin(a) * 0.2), 0.16, a, (1.0, 0.6, 0.8))
    ic.circle((0.5, 0.5), 0.09, mat="gold", profile="dome", bevel=0.08)
    return ic


def i_crit():
    ic = Icon()
    ic.ring((0.5, 0.5), 0.3, 0.045, mat="plain", color=(1, 0.3, 0.25), bevel=0.02, emissive=0.2)
    ic.ring((0.5, 0.5), 0.14, 0.04, mat="plain", color=(1, 0.3, 0.25), bevel=0.02, emissive=0.2)
    for i in range(4):
        a = math.tau * i / 4
        ic.stroke([(0.5 + math.cos(a) * 0.18, 0.5 + math.sin(a) * 0.18), (0.5 + math.cos(a) * 0.44, 0.5 + math.sin(a) * 0.44)], 0.04, mat="silver", bevel=0.02)
    ic.circle((0.5, 0.5), 0.04, mat="gem", color=(1, 0.2, 0.2), profile="ridge", bevel=0.04)
    return ic


def i_leaf():
    return i_herb()


# ----------------------------------------------------------- bestiary families
def i_fam_wolf():
    ic = Icon()
    head = [(0.2, 0.3), (0.3, 0.08), (0.4, 0.26), (0.6, 0.26), (0.7, 0.08), (0.8, 0.3), (0.84, 0.5), (0.72, 0.68), (0.6, 0.9), (0.5, 0.94),
            (0.4, 0.9), (0.28, 0.68), (0.16, 0.5)]
    ic.poly(head, mat="fur", color=(0.55, 0.55, 0.6), bevel=0.14)
    ic.poly([(0.38, 0.6), (0.62, 0.6), (0.58, 0.88), (0.5, 0.92), (0.42, 0.88)], mat="fur", color=(0.85, 0.83, 0.8), bevel=0.06, outline=0.006)
    for x0 in (0.3, 0.7):
        ic.poly([(x0 - 0.04, 0.24), (x0, 0.13), (x0 + 0.04, 0.24)], mat="flesh", color=(0.75, 0.45, 0.45), bevel=0.02, outline=0)
    for sx in (-1, 1):
        ic.poly([(0.5 + sx * 0.08, 0.46), (0.5 + sx * 0.2, 0.4), (0.5 + sx * 0.18, 0.5)], mat="plain", color=(1.0, 0.82, 0.2), emissive=0.7, bevel=0.015, outline=0.008)
    ic.ellipse((0.5, 0.82), 0.06, 0.04, mat="plain", color=(0.08, 0.06, 0.06), bevel=0.03, outline=0)
    return ic


def i_fam_orc():
    ic = Icon()
    ic.poly([(0.22, 0.4), (0.06, 0.3), (0.2, 0.52)], mat="flesh", color=(0.42, 0.6, 0.22), bevel=0.04)
    ic.poly([(0.78, 0.4), (0.94, 0.3), (0.8, 0.52)], mat="flesh", color=(0.42, 0.6, 0.22), bevel=0.04)
    ic.ellipse((0.5, 0.52), 0.3, 0.36, mat="flesh", color=(0.45, 0.66, 0.25), bevel=0.22, profile="dome")
    ic.poly([(0.26, 0.38), (0.46, 0.44), (0.44, 0.48), (0.26, 0.43)], mat="flesh", color=(0.25, 0.38, 0.12), bevel=0.02)
    ic.poly([(0.74, 0.38), (0.54, 0.44), (0.56, 0.48), (0.74, 0.43)], mat="flesh", color=(0.25, 0.38, 0.12), bevel=0.02)
    for x in (0.37, 0.63):
        ic.circle((x, 0.52), 0.035, mat="plain", color=(1.0, 0.3, 0.15), emissive=0.8, outline=0.008)
    ic.ellipse((0.5, 0.74), 0.16, 0.07, mat="plain", color=(0.15, 0.05, 0.05), bevel=0.03)
    for x in (0.4, 0.6):
        ic.poly([(x - 0.035, 0.76), (x + 0.035, 0.76), (x, 0.58)], mat="bone", bevel=0.03, profile="ridge", outline=0.006)
    ic.stroke([(0.28, 0.2), (0.72, 0.2)], 0.05, mat="leather", bevel=0.02)
    return ic


def i_fam_slime():
    ic = Icon()
    blob = [(0.5, 0.16), (0.62, 0.3), (0.8, 0.5), (0.88, 0.76), (0.8, 0.88), (0.2, 0.88), (0.12, 0.76), (0.2, 0.5), (0.38, 0.3)]
    ic.poly(blob, mat="liquid", color=(0.35, 0.85, 0.35), bevel=0.25, profile="dome", emissive=0.08)
    for x in (0.38, 0.62):
        ic.ellipse((x, 0.6), 0.07, 0.09, mat="glass", color=(1, 1, 1), bevel=0.05, alpha=2.0)
        ic.circle((x + 0.01, 0.62), 0.04, mat="plain", color=(0.05, 0.05, 0.08), outline=0, shadow=False)
    ic.circle((0.36, 0.38), 0.05, mat="plain", color=(1, 1, 1), alpha=0.7, outline=0, shadow=False)
    return ic


def i_fam_skeleton():
    ic = Icon()
    ic.ellipse((0.5, 0.42), 0.3, 0.3, mat="bone", bevel=0.2, profile="dome")
    ic.poly([(0.32, 0.6), (0.68, 0.6), (0.64, 0.86), (0.36, 0.86)], mat="bone", bevel=0.06)
    for x in (0.38, 0.62):
        ic.ellipse((x, 0.46), 0.08, 0.09, mat="plain", color=(0.05, 0.03, 0.06), bevel=0.04, outline=0, shadow=False)
        ic.circle((x, 0.47), 0.025, mat="plain", color=(0.4, 0.9, 1.0), emissive=1.0, outline=0, shadow=False)
    ic.poly([(0.5, 0.56), (0.46, 0.64), (0.54, 0.64)], mat="plain", color=(0.08, 0.05, 0.06), outline=0, shadow=False)
    for i in range(5):
        x = 0.39 + i * 0.055
        ic.stroke([(x, 0.7), (x, 0.82)], 0.012, mat="plain", color=(0.25, 0.2, 0.15), outline=0, shadow=False)
    ic.stroke([(0.36, 0.2), (0.46, 0.34), (0.42, 0.42)], 0.012, mat="plain", color=(0.3, 0.25, 0.2), outline=0, shadow=False)
    return ic


def i_fam_dragon():
    ic = Icon()
    ic.poly([(0.36, 0.3), (0.22, 0.04), (0.44, 0.24)], mat="bone", bevel=0.04, profile="ridge")
    ic.poly([(0.62, 0.3), (0.82, 0.06), (0.7, 0.32)], mat="bone", bevel=0.04, profile="ridge")
    head = [(0.3, 0.3), (0.7, 0.28), (0.84, 0.44), (0.82, 0.62), (0.66, 0.9), (0.5, 0.94), (0.34, 0.9), (0.18, 0.62), (0.16, 0.44)]
    ic.poly(head, mat="gem", color=(0.85, 0.35, 0.12), bevel=0.2, profile="dome")
    ic.poly([(0.36, 0.64), (0.64, 0.64), (0.6, 0.9), (0.5, 0.93), (0.4, 0.9)], mat="bone", color=(0.95, 0.8, 0.5), bevel=0.06, outline=0.006)
    for sx in (-1, 1):
        ic.poly([(0.5 + sx * 0.06, 0.5), (0.5 + sx * 0.24, 0.42), (0.5 + sx * 0.2, 0.54)], mat="plain", color=(1.0, 0.9, 0.2), emissive=0.8, bevel=0.015, outline=0.008)
        ic.stroke([(0.5 + sx * 0.15, 0.44), (0.5 + sx * 0.15, 0.53)], 0.012, mat="plain", color=(0.1, 0.05, 0.0), outline=0, shadow=False)
    for x in (0.44, 0.56):
        ic.circle((x, 0.8), 0.018, mat="plain", color=(0.15, 0.05, 0.02), outline=0, shadow=False)
    return ic


def i_fam_bandit():
    ic = Icon()
    for a, b in [((0.12, 0.88), (0.8, 0.16)), ((0.88, 0.88), (0.2, 0.16))]:
        sword(ic, b, lerp(a, b, 0.3), 0.04, 0.07, 0.1, gem=False)
    ic.poly([(0.5, 0.12), (0.74, 0.3), (0.78, 0.66), (0.5, 0.76), (0.22, 0.66), (0.26, 0.3)], mat="cloth", color=(0.25, 0.22, 0.28), bevel=0.1)
    ic.poly([(0.32, 0.4), (0.68, 0.4), (0.66, 0.52), (0.34, 0.52)], mat="cloth", color=(0.7, 0.15, 0.15), bevel=0.03)
    for x in (0.42, 0.58):
        ic.circle((x, 0.46), 0.022, mat="plain", color=(1.0, 0.9, 0.6), emissive=0.7, outline=0, shadow=False)
    return ic


ICONS = {name[2:]: fn for name, fn in globals().items() if name.startswith("i_") and callable(fn)}


def _mipmaps(png):
    """Icons are drawn smaller than 128 px: make sure Godot builds mipmaps."""
    imp = png + ".import"
    if os.path.exists(imp):
        txt = open(imp, encoding="utf-8").read()
        if "mipmaps/generate=false" in txt:
            open(imp, "w", encoding="utf-8").write(txt.replace("mipmaps/generate=false", "mipmaps/generate=true"))


def write(name, ic):
    layers = ic.render()
    os.makedirs(OUT_DIR, exist_ok=True)
    to_image(layers["under"]).save(os.path.join(OUT_DIR, f"{name}.png"), optimize=True)
    for key, suffix in (("tint", "_t"), ("over", "_o")):
        path = os.path.join(OUT_DIR, f"{name}{suffix}.png")
        if is_empty(layers[key]):
            if os.path.exists(path):
                os.remove(path)
        else:
            to_image(layers[key]).save(path, optimize=True)
    for suffix in ("", "_t", "_o"):
        _mipmaps(os.path.join(OUT_DIR, f"{name}{suffix}.png"))


PREVIEW_TINTS = {"shield": (0.75, 0.2, 0.2), "cape": (0.25, 0.4, 0.9), "robe": (0.5, 0.25, 0.8), "hood": (0.25, 0.45, 0.3),
                 "staff": (0.4, 0.8, 1.0), "wand": (1.0, 0.5, 0.9), "essence": (0.7, 0.4, 1.0), "gel": (0.4, 0.95, 0.4),
                 "scale": (0.9, 0.4, 0.2), "ore": (0.4, 0.8, 1.0)}
RARITY = [(0.75, 0.75, 0.75), (0.35, 0.85, 0.35), (0.3, 0.55, 1.0), (0.7, 0.35, 1.0), (1.0, 0.6, 0.15)]


def preview(names, path):
    cell = 128
    cols = 10
    rows = (len(names) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cell, rows * cell), (22, 20, 28, 255))
    for i, n in enumerate(names):
        x, y = (i % cols) * cell, (i // cols) * cell
        rar = RARITY[i % len(RARITY)]
        bg = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
        arr = np.zeros((cell, cell, 4), np.float32)
        yy, xx = np.mgrid[0:cell, 0:cell]
        r = np.hypot(xx - cell / 2, yy - cell / 2) / (cell / 2)
        arr[..., :3] = np.array(rar) * 0.45
        arr[..., 3] = np.clip(0.6 - r * 0.45, 0, 1)
        bg = Image.fromarray((arr * 255).astype(np.uint8), "RGBA")
        sheet.alpha_composite(bg, (x, y))
        base = Image.open(os.path.join(OUT_DIR, f"{n}.png"))
        sheet.alpha_composite(base, (x, y))
        tp = os.path.join(OUT_DIR, f"{n}_t.png")
        if os.path.exists(tp):
            t = np.asarray(Image.open(tp), dtype=np.float32) / 255.0
            tc = PREVIEW_TINTS.get(n, (0.85, 0.3, 0.3) if i % 2 else (0.3, 0.6, 0.95))
            t[..., :3] *= np.array(tc)
            sheet.alpha_composite(Image.fromarray((t * 255).astype(np.uint8), "RGBA"), (x, y))
        op = os.path.join(OUT_DIR, f"{n}_o.png")
        if os.path.exists(op):
            sheet.alpha_composite(Image.open(op), (x, y))
    sheet.save(path)


def main(argv):
    want_preview = "--preview" in argv
    names = [a for a in argv if not a.startswith("--")] or sorted(ICONS)
    for n in names:
        if n not in ICONS:
            print("unknown icon", n)
            continue
        write(n, ICONS[n]())
        print("icon", n)
    if want_preview:
        preview(names, os.path.join(ROOT, "docs", "icons_preview.png") if len(names) == len(ICONS) else "/tmp/icons_preview.png")


if __name__ == "__main__":
    main(sys.argv[1:])
