"""Renders heroes exported by tools/art/hero_export.gd with Blender (Cycles CPU).

The in-game shader (assets/shaders/hero_skin.gdshader) is reproduced per texel
with numpy: every exported surface gets a baked albedo texture computed from the
same textures and parameters the game uses, so the previews show the real
class palettes, skin / hair / eye colours, makeup and face paint.

  LD_LIBRARY_PATH=/home/user/tools/xstubs python3 tools/art/render_heroes.py \
      <export_dir> <out.jpg> [lineup|portrait|game|single] [hero index]
"""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from PIL import Image

EXP = sys.argv[1]
OUT = sys.argv[2]
VIEW = sys.argv[3] if len(sys.argv) > 3 else "lineup"
ONLY = int(sys.argv[4]) if len(sys.argv) > 4 else -1
BAKE = os.path.join(EXP, "baked")
os.makedirs(BAKE, exist_ok=True)

data = json.load(open(os.path.join(EXP, "heroes.json")))
heroes = data["heroes"]
if ONLY >= 0:
    heroes = [heroes[ONLY]]

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# ------------------------------------------------------------------ texel maths
_img_cache = {}


def load_img(path, size=None):
    key = (path, size)
    if key not in _img_cache:
        im = Image.open(path)
        im = im.convert("RGBA")
        if size and im.size != size:
            im = im.resize(size, Image.BILINEAR)
        _img_cache[key] = np.asarray(im).astype(np.float32) / 255.0
    return _img_cache[key]


def s2l(c):
    c = np.asarray(c, dtype=np.float32)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def l2s(c):
    c = np.clip(c, 0.0, 1.0)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)


def to_srgb(v):
    return np.power(np.maximum(v, 0.0), 1 / 2.2)


def lin(v):
    return np.power(np.maximum(v, 0.0), 2.2)


def col(p, key, default=(1, 1, 1, 0)):
    v = p.get(key, default)
    return np.array(v[:3], dtype=np.float32), float(v[3]) if len(v) > 3 else 1.0


def bake_outfit(p):
    a = load_img(p["albedo_tex"])
    size = (a.shape[1], a.shape[0])
    m = load_img(p["mask_tex"], size)
    c = s2l(a[..., :3])
    lum = to_srgb(c @ np.array([0.299, 0.587, 0.114], dtype=np.float32))[..., None]
    refs = p.get("mask_refs", [0.27, 0.1, 0.58, 0.26])
    for key, ch, ref in (("col_primary", 0, refs[0]), ("col_secondary", 1, refs[1]), ("col_leather", 3, refs[3]), ("col_metal", 2, refs[2])):
        rgb, strength = col(p, key)
        target = s2l(rgb) * lin(np.clip(lum / max(ref, 0.02), 0.35, 1.75))
        k = np.clip(m[..., ch:ch + 1] * strength, 0, 1)
        c = c * (1 - k) + target * k
    metal = m[..., 2] * float(p.get("metallic_amount", 0.75))
    rough = np.full(m.shape[:2], 0.6, np.float32)
    if p.get("use_orm") and p.get("orm_tex"):
        orm = load_img(p["orm_tex"], size)
        c = c * (0.55 + 0.45 * orm[..., 0:1])
        rough = orm[..., 1] * (1 - m[..., 2] * 0.6) + 0.3 * m[..., 2] * 0.6
        metal = np.maximum(metal, orm[..., 2] * 0.8)
    return c, rough, metal


def bake_skin(p, face=False):
    st = s2l(load_img(p["albedo_tex"])[..., :3])
    dl = np.maximum(st[..., 0:1], 0.002)
    d = to_srgb(dl)
    tinted = st / dl
    skin = s2l(np.array(p["skin_color"][:3]))
    c = skin * lin(np.clip(d * 2.0, 0.55, 1.35)) * (0.5 + 0.5 * tinted)
    rough = np.full(st.shape[:2], 0.55, np.float32)
    if face:
        size = (st.shape[1], st.shape[0])
        mk = load_img(p["makeup_tex"], size)
        sh_rgb, sh_a = col(p, "shadow_color")
        k = mk[..., 3:4] * sh_a
        c = c * (1 - k) + c * s2l(sh_rgb) * 2.2 * k
        k = mk[..., 1:2] * float(p.get("liner_strength", 0))
        c = c * (1 - k) + np.array([0.04, 0.025, 0.03]) * k
        k = mk[..., 2:3] * float(p.get("blush_strength", 0))
        c = c * (1 - k) + c * np.array([1.18, 0.82, 0.84]) * k
        lip_rgb, lip_a = col(p, "lip_color")
        k = mk[..., 0:1] * lip_a
        c = c * (1 - k) + s2l(lip_rgb) * lin(0.55 + d * 0.9) * k
        rough = rough * (1 - k[..., 0]) + 0.32 * k[..., 0]
        mode = int(p.get("paint_mode", 0))
        if mode > 0:
            pt = load_img(p["paint_tex"], size)
            pm = pt[..., {1: 0, 2: 1, 3: 2}[mode]:{1: 0, 2: 1, 3: 2}[mode] + 1]
            pc_rgb, _ = col(p, "paint_color")
            pc = c * np.array([0.72, 0.5, 0.36]) if mode == 3 else s2l(pc_rgb)
            k = pm * (0.7 if mode == 3 else 0.9)
            c = c * (1 - k) + pc * k
    return c, rough, None


def bake_hair(p):
    t = load_img(p["albedo_tex"])
    d = t[..., 0:1]    # sRGB value == to_srgb(linear sample)
    c = s2l(np.array(p["hair_color"][:3])) * lin(np.clip(d * 1.35, 0.3, 1.45))
    return c, np.full(t.shape[:2], 0.42, np.float32), None


def bake_eyes(p):
    e = load_img(p["albedo_tex"])
    a = e[..., 3:4]
    iris = s2l(np.array(p["eye_color"][:3])) * lin(np.clip(e[..., 0:1] * 1.6, 0.5, 1.5))
    c = s2l(e[..., :3]) * (1 - a) + iris * a
    return c, np.full(e.shape[:2], 0.08, np.float32), None


def bake_cape(p):
    n = 256
    v, u = np.mgrid[0:n, 0:n].astype(np.float32) / (n - 1)
    v = 1.0 - v     # same flip as the shader: hem at the bottom
    rng = np.random.default_rng(3)
    weave = 0.9 + rng.random((n, n), dtype=np.float32) * 0.08 + 0.06 * np.sin(u * 90) * np.sin(v * 90)
    prim, _ = col(p, "col_primary")
    metal_c, _ = col(p, "col_metal")
    c = s2l(prim) * weave[..., None]
    trim = np.clip((v - 0.86) / 0.04, 0, 1) * (1 - np.clip((v - 0.96) / 0.025, 0, 1))
    trim = np.maximum(trim, np.clip(1 - np.minimum(u, 1 - u) / 0.035, 0, 1) * 0.8)[..., None]
    c = c * (1 - trim) + s2l(metal_c) * trim
    return c, (0.82 - 0.47 * trim[..., 0]), trim[..., 0] * 0.6


def save(arr, name, srgb=True):
    if arr.ndim == 2:
        arr = arr[..., None].repeat(3, 2)
    arr = l2s(arr) if srgb else np.clip(arr, 0, 1)
    path = os.path.join(BAKE, name + ".png")
    Image.fromarray((arr * 255 + 0.5).astype(np.uint8)).save(path)
    return path


_mat_cache = {}


def make_material(p, tag):
    key = json.dumps(p, sort_keys=True)
    if key in _mat_cache:
        return _mat_cache[key]
    mat = bpy.data.materials.new(tag)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    shader = p.get("shader", "")
    if shader == "hero_skin.gdshader":
        part = int(p.get("part", 0))
        flat = None
        if part == 0:
            c, rough, metal = bake_outfit(p)
        elif part in (1, 2):
            c, rough, metal = bake_skin(p, part == 2)
            bsdf.inputs["Subsurface Weight"].default_value = 0.12
            bsdf.inputs["Subsurface Radius"].default_value = (0.9, 0.35, 0.25)
            bsdf.inputs["Subsurface Scale"].default_value = 0.01
        elif part == 3:
            c, rough, metal = bake_hair(p)
        elif part == 4:
            c, rough, metal = bake_eyes(p)
            glow = float(p.get("eye_glow", 0))
            if glow > 0:
                e = load_img(p["albedo_tex"])
                em = s2l(np.array(p["eye_color"][:3])) * e[..., 3:4]
                et = nt.nodes.new("ShaderNodeTexImage")
                et.image = bpy.data.images.load(save(em, tag + "_e"))
                nt.links.new(et.outputs["Color"], bsdf.inputs["Emission Color"])
                bsdf.inputs["Emission Strength"].default_value = glow * 1.5
        elif part == 5:
            hc = s2l(np.array(p["hair_color"][:3]))
            flat = (hc * 0.45 + np.array([0.035, 0.022, 0.018]) * 0.55) * 0.8
            rough = 0.7
        elif part == 6:
            flat = s2l(np.array(p["skin_color"][:3]))
            rough = 0.55
            bsdf.inputs["Subsurface Weight"].default_value = 0.12
        elif part == 7:
            c, rough, metal = bake_cape(p)
        if flat is not None:
            bsdf.inputs["Base Color"].default_value = (*flat, 1)
            bsdf.inputs["Roughness"].default_value = rough
        else:
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = bpy.data.images.load(save(c, tag))
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
            rt = nt.nodes.new("ShaderNodeTexImage")
            rt.image = bpy.data.images.load(save(rough, tag + "_r", False))
            rt.image.colorspace_settings.name = "Non-Color"
            nt.links.new(rt.outputs["Color"], bsdf.inputs["Roughness"])
            if metal is not None:
                mt = nt.nodes.new("ShaderNodeTexImage")
                mt.image = bpy.data.images.load(save(metal, tag + "_m", False))
                mt.image.colorspace_settings.name = "Non-Color"
                nt.links.new(mt.outputs["Color"], bsdf.inputs["Metallic"])
            if p.get("use_normal") and p.get("normal_tex"):
                nm = nt.nodes.new("ShaderNodeTexImage")
                nm.image = bpy.data.images.load(p["normal_tex"], check_existing=True)
                nm.image.colorspace_settings.name = "Non-Color"
                nmap = nt.nodes.new("ShaderNodeNormalMap")
                nmap.inputs["Strength"].default_value = 0.8
                nt.links.new(nm.outputs["Color"], nmap.inputs["Color"])
                nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
        if part in (0, 7) and float(p.get("glow_strength", 0)) > 0:
            g = p.get("glow_color", [1, 1, 1, 1])
            bsdf.inputs["Emission Color"].default_value = (*s2l(np.array(g[:3])), 1)
            bsdf.inputs["Emission Strength"].default_value = float(p["glow_strength"]) * 0.6
    elif shader == "hero_part.gdshader":
        tint = p.get("tint", [1, 1, 1, 1])
        ts = float(p.get("tint_strength", 0.0))
        if p.get("albedo_tex"):
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = bpy.data.images.load(p["albedo_tex"], check_existing=True)
            tex.interpolation = "Closest"
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs[0].default_value = ts * 0.8
            mix.inputs[7].default_value = (*s2l(np.array(tint[:3])) * 1.6, 1)
            nt.links.new(tex.outputs["Color"], mix.inputs[6])
            nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
        else:
            bsdf.inputs["Base Color"].default_value = (*s2l(np.array(tint[:3])), 1)
        bsdf.inputs["Metallic"].default_value = float(p.get("metallic_amount", 0.3))
        bsdf.inputs["Roughness"].default_value = 0.45
        if float(p.get("glow_strength", 0)) > 0:
            g = p.get("glow_color", [1, 1, 1, 1])
            bsdf.inputs["Emission Color"].default_value = (*s2l(np.array(g[:3])), 1)
            bsdf.inputs["Emission Strength"].default_value = float(p["glow_strength"]) * 2
    elif shader == "standard":
        c = p.get("albedo_color", [1, 1, 1, 1])
        bsdf.inputs["Base Color"].default_value = (*s2l(np.array(c[:3])), 1)
        bsdf.inputs["Metallic"].default_value = float(p.get("metallic", 0))
        bsdf.inputs["Roughness"].default_value = float(p.get("roughness", 0.5))
        if p.get("emission"):
            e = p["emission"]
            bsdf.inputs["Emission Color"].default_value = (*s2l(np.array(e[:3])), 1)
            bsdf.inputs["Emission Strength"].default_value = 1.5
    _mat_cache[key] = mat
    return mat


# ------------------------------------------------------------------ scene
G2B = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))   # Godot Y-up -> Blender Z-up
_actions = {}


def imp(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.data.objects if o not in before]


def action_for(anims_path, name):
    if anims_path not in _actions:
        before = set(bpy.data.actions)
        objs = imp(anims_path)
        _actions[anims_path] = {a.name: a for a in bpy.data.actions if a not in before}
        for o in objs:
            bpy.data.objects.remove(o, do_unlink=True)
    acts = _actions[anims_path]
    for k, a in acts.items():
        if k == name or k.startswith(name + "_") or k.split("|")[-1] == name:
            return a
    print("ACTION MISSING", name, list(acts)[:8])
    return None


spacing = 1.15 if VIEW == "lineup" else 1.0
rows = {}
for h in heroes:
    rows.setdefault(h["gender"], []).append(h)
placed = []
for ri, (g, row) in enumerate(rows.items()):
    for i, h in enumerate(row):
        x = (i - (len(row) - 1) / 2) * spacing
        y = ri * 1.6
        objs = imp(h["model"])
        arm = next(o for o in objs if o.type == "ARMATURE")
        root = arm
        while root.parent:
            root = root.parent
        root.location = (x, y, 0)
        s = 1.0
        root.scale = (s, s, s)
        for o in objs:
            if o.type != "MESH":
                continue
            base = o.name.split(".")[0]
            if base not in h["parts"]:
                bpy.data.objects.remove(o, do_unlink=True)
                continue
            surfs = h["parts"][base]
            for si, slot in enumerate(o.material_slots):
                p = surfs[min(si, len(surfs) - 1)]
                slot.material = make_material(p, "%s_%s_%d" % (h["name"], base, si))
            for poly in o.data.polygons:
                poly.use_smooth = True
        act = action_for(h["anims"], h["anim"])
        bpy.context.view_layer.update()
        arm.data.pose_position = "REST"
        bpy.context.view_layer.update()
        for ai, a in enumerate(h["attach"]):
            surfs = json.load(open(a["mesh"]))
            for si, srf in enumerate(surfs):
                v = srf["v"]
                verts = [(v[k], v[k + 1], v[k + 2]) for k in range(0, len(v), 3)]
                ids = srf["i"]
                faces = [(ids[k], ids[k + 2], ids[k + 1]) for k in range(0, len(ids) - 2, 3)]
                me = bpy.data.meshes.new("att")
                me.from_pydata(verts, [], faces)
                if srf["uv"]:
                    uvl = me.uv_layers.new()
                    uv = srf["uv"]
                    for poly in me.polygons:
                        for li in poly.loop_indices:
                            vi = me.loops[li].vertex_index
                            uvl.data[li].uv = (uv[vi * 2], 1 - uv[vi * 2 + 1])
                for poly in me.polygons:
                    poly.use_smooth = True
                ob = bpy.data.objects.new("att_%d_%d" % (ai, si), me)
                scene.collection.objects.link(ob)
                mp = a["mats"][min(si, len(a["mats"]) - 1)] if a["mats"] else {}
                ob.data.materials.append(make_material(mp, "%s_att%d_%d" % (h["name"], ai, si)))
                xf = a["xf"]
                mg = Matrix(((xf[0], xf[3], xf[6], xf[9]), (xf[1], xf[4], xf[7], xf[10]), (xf[2], xf[5], xf[8], xf[11]), (0, 0, 0, 1)))
                world = arm.matrix_world @ G2B @ mg
                ob.parent = arm
                ob.parent_type = "BONE"
                ob.parent_bone = a["bone"]
                bpy.context.view_layer.update()
                ob.matrix_world = world
        bpy.context.view_layer.update()
        arm.data.pose_position = "POSE"
        placed.append((arm, act, float(h.get("time", 0.0))))

# every hero has its own clip time: one NLA strip per armature, offset so that
# the shared render frame lands on that hero's time
fps = scene.render.fps
FRAME = 200
for arm, act, t in placed:
    if not act:
        continue
    ad = arm.animation_data_create()
    start = act.frame_range[0]
    track = ad.nla_tracks.new()
    strip = track.strips.new(act.name, int(FRAME - t * fps - start), act)
    strip.frame_start = FRAME - t * fps
    try:
        if act.slots:
            strip.action_slot = act.slots[0]
    except AttributeError:
        pass
    strip.extrapolation = "HOLD"
scene.frame_set(FRAME)

# ------------------------------------------------------------------ stage
bpy.ops.mesh.primitive_circle_add(vertices=96, radius=14, fill_type="NGON")
ground = bpy.context.object
gm = bpy.data.materials.new("Ground")
gm.use_nodes = True
nt = gm.node_tree
b = nt.nodes["Principled BSDF"]
noise = nt.nodes.new("ShaderNodeTexNoise")
noise.inputs["Scale"].default_value = 2.5
noise.inputs["Detail"].default_value = 8
ramp = nt.nodes.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].color = (0.05, 0.1, 0.035, 1)
ramp.color_ramp.elements[1].color = (0.17, 0.27, 0.08, 1)
nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
nt.links.new(ramp.outputs["Color"], b.inputs["Base Color"])
b.inputs["Roughness"].default_value = 0.9
ground.data.materials.append(gm)

world = bpy.data.worlds.new("W")
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes["Background"]
bg.inputs["Color"].default_value = (0.3, 0.38, 0.33, 1)
bg.inputs["Strength"].default_value = 0.65


def add_light(kind, name, energy, color, loc, rot, size=1.0):
    li = bpy.data.lights.new(name, kind)
    li.energy = energy
    li.color = color
    if kind == "AREA":
        li.size = size
    o = bpy.data.objects.new(name, li)
    scene.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = rot
    return o


width = max(len(r) for r in rows.values()) * spacing
add_light("SUN", "Sun", 2.2, (1.0, 0.93, 0.8), (0, 0, 6), (math.radians(48), 0, math.radians(28)))
add_light("AREA", "Key", 45 * max(1.0, width / 2.0), (1.0, 0.95, 0.9), (0.8, -3.0, 2.6), (math.radians(62), 0, math.radians(12)), max(2.0, width))
add_light("AREA", "Rim", 180 * max(1.0, width / 3.0), (0.75, 0.9, 1.0), (-1.0, 4.0, 2.6), (math.radians(-62), 0, math.radians(180)), max(2.0, width))

cam = bpy.data.cameras.new("Cam")
co = bpy.data.objects.new("Cam", cam)
scene.collection.objects.link(co)
scene.camera = co
nrows = len(rows)
if VIEW == "lineup":
    cam.lens = 50
    dist = max(4.6, width * 1.45)
    co.location = Vector((0.0, -dist, 1.35 + 0.4 * (nrows - 1)))
    target = Vector((0, 0.8 * (nrows - 1), 0.95))
    scene.render.resolution_x, scene.render.resolution_y = (1800, 1000) if nrows == 1 else (1800, 1250)
elif VIEW == "portrait":
    cam.lens = 85
    co.location = Vector((0.12, -1.55, 1.62))
    target = Vector((-0.01, 0.0, 1.58 if heroes[0]["gender"] == "female" else 1.63))
    scene.render.resolution_x, scene.render.resolution_y = 900, 1100
elif VIEW == "art":
    # class key art for the UI (1408x768, hero centred, head near the top)
    cam.lens = 50
    co.location = Vector((0.0, -5.5, 1.0))
    target = Vector((0, 0, 0.9))
    scene.render.resolution_x, scene.render.resolution_y = 1408, 768
    scene.render.film_transparent = True
    ground.is_shadow_catcher = True
    bg.inputs["Color"].default_value = (0.05, 0.04, 0.09, 1)
    bg.inputs["Strength"].default_value = 1.0
    ramp.color_ramp.elements[0].color = (0.025, 0.022, 0.04, 1)
    ramp.color_ramp.elements[1].color = (0.07, 0.06, 0.1, 1)
    add_light("AREA", "Halo", 220, (0.55, 0.45, 1.0), (0.0, 1.6, 1.2), (math.radians(-80), 0, 0), 2.5)
elif VIEW == "bust":
    # round UI portrait: head and shoulders, three-quarter, on the art backdrop
    cam.lens = 85
    hz = 1.5 if heroes[0]["gender"] == "female" else 1.55
    co.location = Vector((0.45, -1.6, hz + 0.16))
    target = Vector((0.02, 0.0, hz + 0.12))
    ground.hide_render = True
    scene.render.resolution_x, scene.render.resolution_y = 512, 512
    scene.render.film_transparent = True
    bg.inputs["Color"].default_value = (0.05, 0.04, 0.09, 1)
    add_light("AREA", "Halo", 120, (0.55, 0.45, 1.0), (-0.4, 1.2, 1.9), (math.radians(-70), 0, 0), 1.5)
elif VIEW == "single":
    cam.lens = 50
    co.location = Vector((1.3, -4.0, 1.4))
    target = Vector((0, 0, 0.95))
    scene.render.resolution_x, scene.render.resolution_y = 900, 1200
else:   # the game's camera
    cam.lens = 40
    co.location = Vector((0.0, -5.6, 5.2))
    target = Vector((0, 0, 0.8))
    scene.render.resolution_x, scene.render.resolution_y = 1280, 720
d = target - co.location
co.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()

scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = int(os.environ.get("SAMPLES", "48"))
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - Medium High Contrast"
if VIEW in ("art", "bust"):
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.filepath = OUT + ".png"
    bpy.ops.render.render(write_still=True)
    fg = Image.open(OUT + ".png").convert("RGBA")
    w, h = fg.size
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    r = np.sqrt(((xx - w * 0.5) / (w * 0.55)) ** 2 + ((yy - h * 0.45) / (h * 0.75)) ** 2)
    t = np.clip(r, 0, 1)[..., None]
    inner = np.array([0.24, 0.2, 0.42])
    outer = np.array([0.05, 0.04, 0.1])
    bgimg = inner * (1 - t) ** 1.5 + outer * (1 - (1 - t) ** 1.5)
    rng = np.random.default_rng(1)
    stars = (rng.random((h, w)) > 0.9993)[..., None] * np.array([0.8, 0.75, 1.0]) * (0.4 + 0.6 * rng.random((h, w, 1)))
    bgimg = np.clip(bgimg + stars * 0.6, 0, 1)
    back = Image.fromarray((bgimg * 255).astype(np.uint8)).convert("RGBA")
    Image.alpha_composite(back, fg).convert("RGB").save(OUT, quality=90)
    os.remove(OUT + ".png")
else:
    scene.render.image_settings.file_format = "JPEG"
    scene.render.image_settings.quality = 90
    scene.render.filepath = OUT
    bpy.ops.render.render(write_still=True)
print("RENDERED", OUT)
