"""Bakes the face make-up mask in the SOURCE head UV space (before
remap_head_uvs), from the sculpted 3D face:

  LD_LIBRARY_PATH=/home/user/tools/xstubs python3 tools/art/mage_ref/face_mask.py

R = upper eyeliner with a small wing, G = eyelid shadow (crease), B = blush,
A = soft lower lash line. The lid margins are found by ray casting from the
front (the face mesh has no eye-hole boundary), so the paint follows the real
lid shape after sculpt_face(). Output: textures/src/face_paint.png, consumed by
textures.py (run this first whenever the face sculpt changes).
"""
import math
import os
import sys

import bpy  # noqa: F401  (provides mathutils)
import numpy as np
from PIL import Image, ImageFilter
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *  # noqa: E402,F401,F403
import build  # noqa: E402

N = 2048


def lid_margins(body):
    tf = bvh_of([body["Face"]]); te = bvh_of([body["Eyes"]])
    ep = [p for p in world_points(body["Eyes"]) if p.x > 0]
    c = sum(ep, Vector()) / len(ep)
    r = max((p - c).length for p in ep)
    fwd = Vector((0, 1, 0))

    def visible(x, z):
        o = Vector((x, c.y - 0.3, z))
        hf = tf.ray_cast(o, fwd, 0.6); he = te.ray_cast(o, fwd, 0.6)
        return he[0] is not None and (hf[0] is None or he[3] < hf[3] - 0.0002)
    xs, up, lo = [], [], []
    for k in range(161):
        x = c.x + r * (-1 + 2 * k / 160)
        if not visible(x, c.z + 0.0005):
            continue
        z = c.z + 0.0005
        while z < c.z + r and visible(x, z):
            z += 0.0002
        zu = z
        z = c.z + 0.0005
        while z > c.z - r and visible(x, z):
            z -= 0.0002
        xs.append(x); up.append(zu); lo.append(z)
    return c, np.array(xs), np.array(up), np.array(lo)


def raster_positions(face):
    me = face.data
    me.calc_loop_triangles()
    uvl = me.uv_layers[0].data
    mw = face.matrix_world
    P = np.zeros((N, N, 3), np.float32); M = np.zeros((N, N), bool)
    for t in me.loop_triangles:
        uv = np.array([tuple(uvl[li].uv) for li in t.loops], np.float64)
        pw = np.array([tuple(mw @ me.vertices[vi].co) for vi in t.vertices], np.float64)
        px = uv[:, 0] * N; py = (1 - uv[:, 1]) * N
        x0, x1 = int(max(0, math.floor(px.min()))), int(min(N - 1, math.ceil(px.max())))
        y0, y1 = int(max(0, math.floor(py.min()))), int(min(N - 1, math.ceil(py.max())))
        if x1 < x0 or y1 < y0:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        d = (py[1] - py[2]) * (px[0] - px[2]) + (px[2] - px[1]) * (py[0] - py[2])
        if abs(d) < 1e-12:
            continue
        a = ((py[1] - py[2]) * (gx - px[2]) + (px[2] - px[1]) * (gy - py[2])) / d
        b = ((py[2] - py[0]) * (gx - px[2]) + (px[0] - px[2]) * (gy - py[2])) / d
        cc = 1 - a - b
        ins = (a >= -0.02) & (b >= -0.02) & (cc >= -0.02)
        if not ins.any():
            continue
        pos = a[..., None] * pw[0] + b[..., None] * pw[1] + cc[..., None] * pw[2]
        sub = P[y0:y1 + 1, x0:x1 + 1]; sm = M[y0:y1 + 1, x0:x1 + 1]
        sub[ins] = pos[ins]; sm[ins] = True
    return P, M


def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def main():
    arm, body = build.load_base()
    build.sculpt_face(body)
    c, xs, up, lo = lid_margins(body)
    print("eye centre", tuple(round(v, 4) for v in c), "lid x range", round(xs.min(), 4), round(xs.max(), 4),
          "open", round(float((up - lo).max()), 4))
    P, M = raster_positions(body["Face"])
    ax = np.abs(P[..., 0]); z = P[..., 2]; y = P[..., 1]
    xa, xb = xs.min(), xs.max()
    zu = np.interp(ax, xs, up); zl = np.interp(ax, xs, lo)
    u = (ax - xa) / (xb - xa)                     # 0 inner corner -> 1 outer corner
    front = M & (y < c.y + 0.012)
    er = 0.0208 * 1.08
    cx_ = np.where(P[..., 0] >= 0, c.x, -c.x)
    outside_ball = np.sqrt((P[..., 0] - cx_) ** 2 + (y - c.y) ** 2 + (z - c.z) ** 2) > er * 0.97
    DIST = np.sqrt((P[..., 0] - cx_) ** 2 + (y - c.y) ** 2 + (z - c.z) ** 2) / er
    inside = (u >= -0.05) & (u <= 1.0)
    # upper liner: thin at the inner corner, thicker outwards, then a short wing
    d = z - zu
    th = 0.0006 + 0.0009 * np.clip(u, 0, 1)
    liner = inside * sstep(-0.0004, 0.0, d) * (1 - sstep(th, th + 0.0005, d))
    wx = ax - xb
    zw = up[np.argmax(xs)] + 0.42 * wx                                       # wing rises outwards
    wth = 0.0013 * (1 - sstep(0.0, 0.0065, wx))
    wing = (wx > -0.0005) * (wx < 0.0065) * sstep(-0.0003, 0.0003, z - (zw - wth * 0.5)) * \
        (1 - sstep(0.0, 0.0004, z - (zw + wth * 0.5)))
    liner = np.maximum(liner, wing)
    # lid shadow: crease band above the lid, stronger at the outer side
    sh = inside * sstep(-0.0002, 0.0015, d) * (1 - sstep(0.004, 0.0095, d)) * (0.55 + 0.45 * np.clip(u, 0, 1))
    sh = np.maximum(sh, (wx > 0) * (1 - sstep(0.0, 0.009, wx)) * sstep(-0.002, 0.002, z - zw + 0.002) *
                    (1 - sstep(0.004, 0.009, z - zw)) * 0.7)
    # soft lower lash line on the outer two thirds
    dl = zl - z
    lower = inside * sstep(0.3, 0.7, u) * sstep(-0.0003, 0.0, dl) * (1 - sstep(0.0005, 0.0011, dl))
    # blush on the cheekbones
    blush = np.exp(-(((ax - 0.046) / 0.017) ** 2) - (((z - 1.622) / 0.012) ** 2)) * (y < -0.03)
    for nm_, mk_ in (('liner', liner), ('lower', lower), ('shadow', sh)):
        sel = (mk_ > 0.5) & M
        if sel.any():
            print(nm_, 'dist pct', np.percentile(DIST[sel], [5, 25, 50, 75, 95]).round(3), 'ypct', np.percentile(y[sel], [5, 50, 95]).round(4))
    # keep only paint that is visible from the front (not the socket surface
    # hidden behind the eyeball)
    tall = bvh_of([body["Face"], body["Eyes"]])
    cand = np.argwhere(front & (np.maximum(np.maximum(liner, sh), lower) > 0.003) & (np.abs(z - c.z) < 0.03))
    vis = np.zeros_like(front)
    for (iy, ix) in cand:
        q = P[iy, ix]
        h = tall.ray_cast(Vector((q[0], q[1] - 0.2, q[2])), Vector((0, 1, 0)), 0.4)
        if h[0] is not None and abs(h[0].y - q[1]) < 0.0012:
            vis[iy, ix] = True
    print("visible paint px", int(vis.sum()), "of", len(cand))
    liner = liner * vis; sh = sh * vis; lower = lower * vis
    out = np.stack([liner, sh, blush, lower], -1) * front[..., None]
    img = Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8), "RGBA")
    # bleed over UV seams
    chans = [ch.filter(ImageFilter.MaxFilter(5)) for ch in img.split()]
    img = Image.merge("RGBA", chans).filter(ImageFilter.GaussianBlur(0.8))
    d_ = os.path.join(TEX_OUT, "src"); os.makedirs(d_, exist_ok=True)
    img.save(os.path.join(d_, "face_paint.png"), optimize=True)
    print("SAVED", os.path.join(d_, "face_paint.png"))


main()
