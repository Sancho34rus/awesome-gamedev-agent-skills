"""Head graft: turns the head of "Lady Seraphine - Elegant Aristocrat"
(Sketchfab, CC-BY-4.0, by XRProfXR / pinckneyb) into a game-ready head for
the mage heroine.

  LD_LIBRARY_PATH=/home/user/tools/xstubs python3 tools/art/mage_ref/graft_head.py <seraphine.glb>

The source is a 380k-triangle scan-like model with a single 8K atlas, and
everything is fused into one shell. Steps:
  1. measure our base head (eyes, mouth, neck cross-sections),
  2. cut her head + updo hair above the necklace, fit it to our head with a
     similarity transform (eyes + mouth landmarks),
  3. decimate it to a game budget and give it new UVs. The face front gets a
     planar island (top-left quadrant) and the rest goes into three angular
     sectors,
  4. bake base colour / roughness / normal from the full-resolution source,
  5. repaint the eyes (eye_paint.py): the source has dull irises glancing
     to the side; they get a centred sapphire iris,
  6. extend the short neck stub down into our collar along our own neck shape.
     Its UVs repeat the skin just above the cut,
  7. save the mesh (src/head_seraphine.blend) and T_Mage_Face_* textures.
build.py picks the head up automatically and does the skinning there.
"""
import math
import os
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *  # noqa: E402,F401,F403

SRC = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "/home/user/work/refs/lady_seraphine_elegant_aristocrat.glb"
HEAD_BLEND = os.path.join(OUT, "src", "head_seraphine.blend")
TEX = 4096                  # base colour
TEX_AUX = 2048              # normal / ORM
TARGET_TRIS = 42000
# landmarks in the source model (Blender world space after the glTF import)
SER_EYES = [(-0.0700, 0.7925), (0.0035, 0.7925)]   # (x, z) eye opening centres
SER_MOUTH = (-0.0240, 0.7225)
CUT_HI, CUT_LO = 0.676, 0.684                       # above the necklace
# face planar island (our space): x in [-FW/2, FW/2], z in [FZ0, FZ0 + FW]
FW, FZ0 = 0.17, 1.545
NECK_BOTTOM = 1.415
HEAD_SCALE_CLAMP = (0.86, 1.0)


def ray_front(tree, x, z):
    hit = tree.ray_cast(Vector((x, -1.0, z)), Vector((0, 1, 0)), 3.0)
    assert hit[0] is not None, (x, z)
    return hit[0]


# ------------------------------------------------------------------ 1. our head
def measure_ours():
    reset()
    objs = imp(SRC_GLB)
    face = next(o for o in objs if o.name.startswith("Face"))
    eyes = next(o for o in objs if o.name.startswith("Eyes"))
    body = next(o for o in objs if o.name.startswith("P_Body"))
    t_face = bvh_of([face, eyes])
    ours = [ray_front(t_face, -0.0345, 1.6559), ray_front(t_face, 0.0345, 1.6559), ray_front(t_face, 0.0, 1.585)]
    # neck cross-sections (radius per angle around the neck axis)
    t_neck = bvh_of([face, body])
    prof = {}
    for z in np.linspace(NECK_BOTTOM, 1.56, 12):
        pts = [p for p in world_points(face) + world_points(body) if abs(p.z - z) < 0.006 and abs(p.x) < 0.09]
        cy = 0.5 * (min(p.y for p in pts) + max(p.y for p in pts)) if pts else 0.0
        rs = []
        for k in range(48):
            th = 2 * math.pi * k / 48
            d = Vector((math.sin(th), -math.cos(th), 0))
            c = Vector((0, cy, z))
            hit = t_neck.ray_cast(c + d * 0.25, -d, 0.25)
            rs.append((hit[0] - c).length if hit[0] else 0.06)
        prof[float(z)] = (cy, rs)
    return ours, prof


# ------------------------------------------------------------------ 2. source head
def load_source():
    reset()
    objs = [o for o in imp(SRC) if o.type == "MESH"]
    hi = join(objs, "SerHigh") if len(objs) > 1 else objs[0]
    activate(hi)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    hi.parent = None
    bm = bmesh.new(); bm.from_mesh(hi.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bm.to_mesh(hi.data); bm.free()
    return hi


def cut_below(ob, zc):
    bm = bmesh.new(); bm.from_mesh(ob.data)
    kill = [f for f in bm.faces if min(v.co.z for v in f.verts) < zc]
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(ob.data); bm.free()


def drop_small_parts(ob, min_faces=60):
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bm.faces.ensure_lookup_table()
    seen = set(); kill = []
    for f in bm.faces:
        if f.index in seen:
            continue
        comp = []; st = [f]; seen.add(f.index)
        while st:
            g = st.pop(); comp.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen:
                        seen.add(h.index); st.append(h)
        if len(comp) < min_faces:
            kill += comp
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    bm.to_mesh(ob.data); bm.free()
    return len(kill)


def similarity(src, dst):
    """Umeyama: dst ~ s R src + t."""
    A = np.array([list(p) for p in src]); B = np.array([list(p) for p in dst])
    ma, mb = A.mean(0), B.mean(0)
    A0, B0 = A - ma, B - mb
    U, S, Vt = np.linalg.svd(B0.T @ A0)
    D = np.eye(3)
    if np.linalg.det(U @ Vt) < 0:
        D[2, 2] = -1
    R = U @ D @ Vt
    s = np.trace(np.diag(S) @ D) / (A0 ** 2).sum()
    return s, R, ma, mb


# ------------------------------------------------------------------ 3. uv
def _sub_object(ob, polys, name):
    """Copy of `ob` with only `polys`; returns (copy, original polygon index per face)."""
    t = ob.copy(); t.data = ob.data.copy(); t.name = t.data.name = name; link(t)
    me = t.data
    attr = me.attributes.new("orig", "INT", "FACE")
    attr.data.foreach_set("value", list(range(len(me.polygons))))
    keep = set(polys)
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.index not in keep], context="FACES")
    bm.to_mesh(me); bm.free()
    orig = [0] * len(me.polygons)
    me.attributes["orig"].data.foreach_get("value", orig)
    return t, orig


def uv_layout(ob):
    """New atlas: top-left quadrant = planar projection of the face front (so
    the irises can be retouched in 2D), bottom-left = the rest of the skin
    (sides of the face, ears, jaw, neck), right half = hair. The non-face
    groups reuse the source's own UV islands (large and clean, unlike a fresh
    unwrap of a scan), repacked into their boxes."""
    me = ob.data
    names = [l.name for l in me.uv_layers]
    for nm in names[1:]:
        me.uv_layers.remove(me.uv_layers[nm])
    hy = sum(v.co.y for v in me.vertices) / len(me.vertices)
    groups = {"face": [], "skin": [], "hair": []}
    for p in me.polygons:
        c = p.center; n = p.normal
        if abs(c.x) < FW * 0.42 and FZ0 + 0.004 < c.z < FZ0 + FW * 0.82 and n.y < -0.55 and c.y < hy - 0.03:
            groups["face"].append(p.index)
        elif (c.z < FZ0 + 0.03) or (c.y < hy - 0.015 and abs(c.x) < 0.085 and c.z < FZ0 + FW * 0.75):
            groups["skin"].append(p.index)
        else:
            groups["hair"].append(p.index)
    boxes = {"face": (0.0, 0.5, 0.5, 1.0), "skin": (0.0, 0.0, 0.5, 0.5), "hair": (0.5, 0.0, 1.0, 1.0)}
    uvl = me.uv_layers[0]
    for key, polys in groups.items():
        t, orig = _sub_object(ob, polys, "UVTMP")
        tl = t.data.uv_layers[0]
        x0, y0, x1, y1 = boxes[key]
        m = 0.004
        if key == "face":
            for p in t.data.polygons:
                for li in p.loop_indices:
                    co = t.data.vertices[t.data.loops[li].vertex_index].co
                    tl.data[li].uv = (x0 + (co.x + FW / 2) / FW * 0.5, y0 + (co.z - FZ0) / FW * 0.5)
        else:
            us = [d.uv[0] for d in tl.data]; vs = [d.uv[1] for d in tl.data]
            u0, u1, v0, v1 = min(us), max(us), min(vs), max(vs)
            for d in tl.data:
                d.uv = (x0 + m + (d.uv[0] - u0) / (u1 - u0) * (x1 - x0 - 2 * m), y0 + m + (d.uv[1] - v0) / (v1 - v0) * (y1 - y0 - 2 * m))
            activate(t)
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_all(action="SELECT")
            bpy.ops.uv.select_all(action="SELECT")
            bpy.ops.uv.pack_islands(udim_source="ORIGINAL_AABB", rotate=True, margin=0.0025)
            bpy.ops.object.mode_set(mode="OBJECT")
        for p in t.data.polygons:
            op = me.polygons[orig[p.index]]
            for la, lb in zip(p.loop_indices, op.loop_indices):
                uvl.data[lb].uv = tl.data[la].uv
        bpy.data.meshes.remove(t.data)
    print("UV groups", {k: len(v) for k, v in groups.items()})


# ------------------------------------------------------------------ 4. bake
def bake(lo, hi, kind, size, path, extra=None):
    img = bpy.data.images.new("bake_" + kind, size, size, alpha=False, float_buffer=(kind == "NORMAL"))
    if kind != "DIFFUSE":
        img.colorspace_settings.name = "Non-Color"
    m = lo.data.materials[0]
    nt = m.node_tree
    for n in list(nt.nodes):
        if n.type == "TEX_IMAGE":
            nt.nodes.remove(n)
    tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = img
    nt.nodes.active = tn; tn.select = True
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 1
    bk = sc.render.bake
    bk.use_selected_to_active = True
    bk.cage_extrusion = 0.004
    bk.max_ray_distance = 0.012
    bk.margin = 12
    bk.use_clear = True
    for o in bpy.context.scene.objects:
        o.select_set(False)
    hi.select_set(True); lo.select_set(True)
    bpy.context.view_layer.objects.active = lo
    if kind == "DIFFUSE":
        bk.use_pass_direct = False; bk.use_pass_indirect = False; bk.use_pass_color = True
        bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"})
    elif kind == "ROUGHNESS":
        bpy.ops.object.bake(type="ROUGHNESS")
    else:
        bk.normal_space = "TANGENT"
        bpy.ops.object.bake(type="NORMAL")
    a = np.empty(size * size * 4, np.float32)
    img.pixels.foreach_get(a)
    a = a.reshape(size, size, 4)[::-1]        # top row first
    bpy.data.images.remove(img)
    return a


QUADS = ((0.0, 0.5), (0.5, 0.5), (0.0, 0.0), (0.5, 0.0))


def bake_tiled(lo, hi, kind, size):
    """Bakes the 4 UV quadrants one at a time into size/2 images (a single
    4K selected-to-active bake from the 8K source runs out of RAM here)."""
    half = size // 2
    out = np.zeros((size, size, 4), np.float32)
    for ou, ov in QUADS:
        t = lo.copy(); t.data = lo.data.copy(); t.name = "BakeTile"; link(t)
        me = t.data; uvl = me.uv_layers[0]
        bm = bmesh.new(); bm.from_mesh(me)
        ul = bm.loops.layers.uv[0]
        kill = []
        for f in bm.faces:
            us = [l[ul].uv.x for l in f.loops]; vs = [l[ul].uv.y for l in f.loops]
            e = 0.01
            if max(us) < ou - e or min(us) > ou + 0.5 + e or max(vs) < ov - e or min(vs) > ov + 0.5 + e:
                kill.append(f)
            else:
                for l in f.loops:
                    l[ul].uv = ((l[ul].uv.x - ou) * 2, (l[ul].uv.y - ov) * 2)
        bmesh.ops.delete(bm, geom=kill, context="FACES")
        bm.to_mesh(me); bm.free()
        a = bake(t, hi, kind, half, None)
        bpy.data.objects.remove(t, do_unlink=True)
        r0 = int((1 - ov - 0.5) * size); c0 = int(ou * size)
        out[r0:r0 + half, c0:c0 + half] = a
        import gc; gc.collect()
    return out


def to_srgb(lin):
    lin = np.clip(lin, 0, 1)
    return np.where(lin <= 0.0031308, lin * 12.92, 1.055 * np.power(lin, 1 / 2.4) - 0.055)


# ------------------------------------------------------------------ 5. irises
def face_px(x, z, size):
    """our-space (x, z) on the planar face island -> pixel (col, row)."""
    u = (x + FW / 2) / FW * 0.5
    v = 0.5 + (z - FZ0) / FW * 0.5
    return u * size, (1 - v) * size


def eye_boxes(eyes, size):
    out = []
    for ex, ez in sorted(eyes):
        cx, cy = face_px(ex, ez, size)
        hw = int(0.021 / FW * 0.5 * size); hh = int(0.0135 / FW * 0.5 * size)
        out.append((int(cx - hw), int(cy - hh), int(cx + hw), int(cy + hh)))
    return out


# ------------------------------------------------------------------ 6. neck
def boundary_loops(bm):
    edges = [e for e in bm.edges if e.is_boundary]
    left = set(edges); loops = []
    while left:
        e = left.pop()
        loop = [e.verts[0], e.verts[1]]
        while True:
            v = loop[-1]
            nxt = [f for f in v.link_edges if f in left]
            if not nxt:
                break
            f = nxt[0]; left.discard(f)
            w = f.other_vert(v)
            if w is loop[0]:
                break
            loop.append(w)
        loops.append(loop)
    return loops


def extend_neck(ob, prof, maps):
    me = ob.data
    bm = bmesh.new(); bm.from_mesh(me)
    uvl = bm.loops.layers.uv[0]
    loops = boundary_loops(bm)
    ring = max(loops, key=lambda L: sum((L[i].co - L[i - 1].co).length for i in range(len(L))) - 3 * abs(sum(v.co.z for v in L) / len(L) - 1.53))
    zr = sum(v.co.z for v in ring) / len(ring)
    print("NECK ring", len(ring), "z", round(zr, 4), "loops", len(loops))
    # resample ring by angle (sorted, one vertex per angle)
    cy0 = sum(v.co.y for v in ring) / len(ring)
    ang = lambda v: math.atan2(v.co.x, -(v.co.y - cy0)) % (2 * math.pi)
    # orientation: make sure the ring runs with increasing angle
    if (ang(ring[1]) - ang(ring[0])) % (2 * math.pi) > math.pi:
        ring.reverse()
    zs = sorted(prof)

    def our_r(z, th):
        z = min(max(z, zs[0]), zs[-1])
        i = max(0, min(len(zs) - 2, sum(1 for q in zs if q <= z) - 1))
        a, b = zs[i], zs[i + 1]
        t = (z - a) / (b - a)
        k = th / (2 * math.pi) * 48
        j = int(k) % 48; f = k - int(k)
        def r_at(zz):
            rs = prof[zz][1]
            return rs[j] * (1 - f) + rs[(j + 1) % 48] * f
        cy = prof[a][0] * (1 - t) + prof[b][0] * t
        return cy, r_at(a) * (1 - t) + r_at(b) * t

    # UVs: every extension column repeats the texels of the boundary face just
    # above it (taken from that single face, pulled towards its centre, so the
    # coordinates never fall between two UV islands)
    col_uv = []
    n0 = len(ring)
    for i in range(n0):
        a_, b_ = ring[i], ring[(i + 1) % n0]
        e = next((e for e in a_.link_edges if e.other_vert(a_) is b_), None)
        if e is None or not e.link_faces:
            col_uv.append(None); continue
        f = e.link_faces[0]
        cen = sum((l[uvl].uv for l in f.loops), Vector((0, 0))) / len(f.loops)
        ua = next(l[uvl].uv for l in f.loops if l.vert is a_).copy()
        ub = next(l[uvl].uv for l in f.loops if l.vert is b_).copy()
        col_uv.append((ua.lerp(cen, 0.4), ub.lerp(cen, 0.4)))
    # clean skin patch in the free top-left corner of the face quadrant: one
    # pixel column per ring segment. The top row matches the face above it,
    # then it fades to the mean neck colour, slightly shaded into the collar.
    rgb, nrm, orm = maps
    S = rgb.shape[0]; sa = nrm.shape[0] / S
    P0, PH = 8, 120
    def sample(uv):
        x = int(uv.x * S); y = int((1 - uv.y) * S)
        return rgb[max(0, y - 2):y + 3, max(0, x - 2):x + 3].reshape(-1, 3).mean(0)
    tops = []
    for i in range(n0):
        cu = col_uv[i] or col_uv[i - 1] or col_uv[0]
        tops.append(sample((cu[0] + cu[1]) * 0.5))
    tops = np.array(tops)
    # stray hair strands / jaw shadow at the cut: pull dark samples to the median
    med = np.median(tops, 0); lum = tops.mean(1); ml = med.mean()
    dark = np.clip((0.92 * ml - lum) / (0.25 * ml), 0, 1)[:, None]
    tops = tops * (1 - dark) + med[None, :] * dark
    # light horizontal smoothing (circular)
    tops = (np.roll(tops, 1, 0) + 2 * tops + np.roll(tops, -1, 0)) / 4
    mean = np.median(tops, 0)
    rows_t = np.linspace(0, 1, PH)[:, None, None]
    fade = np.clip(rows_t / 0.35, 0, 1) ** 0.8
    patch = tops[None, :, :] * (1 - fade) + mean[None, None, :] * fade
    patch *= (1 - 0.10 * np.clip((rows_t - 0.5) / 0.5, 0, 1))
    patch = np.concatenate([patch, patch[:, :1]], 1)          # wrap column
    patch = np.pad(patch, ((4, 4), (4, 4), (0, 0)), mode="edge")       # mip padding
    rgb[P0 - 4:P0 + PH + 4, P0 - 4:P0 + n0 + 5] = patch
    a0, a1 = int(P0 * sa) - 1, int((P0 + PH) * sa) + 2
    b0, b1 = int(P0 * sa) - 1, int((P0 + n0 + 1) * sa) + 2
    nrm[a0:a1, b0:b1, :3] = (0.5, 0.5, 1.0)
    orm[a0:a1, b0:b1] = (1.0, 0.5, 0.0)
    def puv(i, k):     # pixel centres of the patch
        return Vector(((P0 + i + 0.5) / S, 1 - (P0 + 0.5 + (PH - 1) * k / N) / S))
    N = 6
    rows = [ring]
    for k in range(1, N + 1):
        t = k / N
        z = zr + (NECK_BOTTOM - zr) * t
        rrs, cys, ds = [], [], []
        for v in ring:
            th = ang(v)
            cy, r = our_r(z, th)
            r = min(r, our_r(1.465, th)[1] * 1.08)      # no flare into the shoulders
            r_her = Vector((v.co.x, v.co.y - cy0, 0)).length
            blend = smoothstep(0.0, 0.55, t)
            rrs.append(r_her * (1 - blend) + (r * 1.04 + 0.0015) * blend)
            cys.append(cy0 * (1 - blend) + cy * blend)
            ds.append(Vector((v.co.x, v.co.y - cy0, 0)).normalized())
        # circular smoothing of the radius (the decimated cut ring is jagged)
        rr = np.array(rrs)
        for _ in range(3 + 2 * k):
            rr = (np.roll(rr, 1) + 2 * rr + np.roll(rr, -1)) / 4
        row = [bm.verts.new(Vector((d.x * r_, c_ + d.y * r_, z))) for d, r_, c_ in zip(ds, rr, cys)]
        rows.append(row)
    n = len(ring)
    for k in range(N):
        for i in range(n):
            a, b = rows[k][i], rows[k][(i + 1) % n]
            c, d = rows[k + 1][(i + 1) % n], rows[k + 1][i]
            try:
                f = bm.faces.new((a, d, c, b))
            except ValueError:
                continue
            f.smooth = True
            for l in f.loops:
                ii = i if l.vert in (a, d) else i + 1
                kk = k if l.vert in (a, b) else k + 1
                l[uvl].uv = puv(ii, kk)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    me.update()


# ------------------------------------------------------------------ main
def main():
    from PIL import Image
    ours, prof = measure_ours()
    print("OURS", [tuple(round(c, 4) for c in p) for p in ours])
    hi = load_source()
    t = BVHTree.FromObject(hi, bpy.context.evaluated_depsgraph_get())
    hers = [ray_front(t, x, z) for x, z in SER_EYES] + [ray_front(t, *SER_MOUTH)]
    print("HERS", [tuple(round(c, 4) for c in p) for p in hers])
    s, R, ma, mb = similarity(hers, ours)
    print("SIM scale", round(s, 4))
    s = min(max(s, HEAD_SCALE_CLAMP[0]), HEAD_SCALE_CLAMP[1])
    cut_below(hi, CUT_HI)
    lo = hi.copy(); lo.data = hi.data.copy(); lo.name = lo.data.name = "SerHead"; link(lo)
    cut_below(lo, CUT_LO)
    print("dropped", drop_small_parts(lo))
    # transform both into our space
    M3 = Matrix([list(r) for r in (s * R)])
    M = Matrix.Translation(Vector(mb)) @ M3.to_4x4() @ Matrix.Translation(-Vector(ma))
    for o in (hi, lo):
        o.data.transform(M); o.data.update()
    # decimate the game mesh
    nt0 = sum(len(p.vertices) - 2 for p in lo.data.polygons)
    for nm in [l.name for l in lo.data.uv_layers][1:]:
        lo.data.uv_layers.remove(lo.data.uv_layers[nm])
    m = lo.modifiers.new("Dec", "DECIMATE"); m.ratio = TARGET_TRIS / nt0; m.use_collapse_triangulate = True
    m.delimit = {"UV"}
    activate(lo); bpy.ops.object.modifier_apply(modifier=m.name)
    print("tris", nt0, "->", sum(len(p.vertices) - 2 for p in lo.data.polygons))
    lo.data.materials.clear()
    mat = bpy.data.materials.new("SerBake"); mat.use_nodes = True; lo.data.materials.append(mat)
    for p in lo.data.polygons:
        p.use_smooth = True
    uv_layout(lo)
    os.makedirs(TEX_OUT, exist_ok=True)
    col = bake_tiled(lo, hi, "DIFFUSE", TEX)
    rough = bake_tiled(lo, hi, "ROUGHNESS", TEX_AUX)
    nrm = bake_tiled(lo, hi, "NORMAL", TEX_AUX)
    rgb = col[..., :3].copy()        # byte sRGB image: pixels are already display-encoded
    eyes_ours = [(ours[0].x, ours[0].z), (ours[1].x, ours[1].z)]
    raw = os.environ.get("GRAFT_RAW")
    if raw:     # scratch copy of the un-retouched bake (for tuning the iris fix)
        Image.fromarray((np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8)).save(raw)
    import eye_paint
    # opening detection was tuned on a brightened copy (gamma 1/2.2 on top)
    print("EYES", eye_paint.paint_eyes(rgb, eye_boxes(eyes_ours, TEX), detect=to_srgb(rgb)))
    orm = np.stack([np.ones_like(rough[..., 0]), np.clip(rough[..., 0] * 0.9 + 0.05, 0.25, 1.0), np.zeros_like(rough[..., 0])], -1)
    extend_neck(lo, prof, (rgb, nrm, orm))
    Image.fromarray((np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(TEX_OUT, "T_Mage_Face_BaseColor.png"), optimize=True)
    Image.fromarray((orm * 255 + 0.5).astype(np.uint8)).save(os.path.join(TEX_OUT, "T_Mage_Face_ORM.png"), optimize=True)
    Image.fromarray((np.clip(nrm[..., :3], 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(TEX_OUT, "T_Mage_Face_Normal.png"), optimize=True)
    bpy.data.objects.remove(hi, do_unlink=True)
    lo.data.materials.clear()
    os.makedirs(os.path.dirname(HEAD_BLEND), exist_ok=True)
    bpy.data.libraries.write(HEAD_BLEND, {lo}, compress=True)
    print("SAVED", HEAD_BLEND, len(lo.data.polygons), "faces")


if __name__ == "__main__":
    main()
