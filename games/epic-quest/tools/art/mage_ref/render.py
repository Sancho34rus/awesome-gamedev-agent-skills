"""Control renders of the reference mage (Cycles CPU).

  LD_LIBRARY_PATH=/home/user/tools/xstubs python3 tools/art/mage_ref/render.py <file.blend> <out_dir> <view,view,...>

views: front back side face detail_belt detail_staff pose_<clip>[@frame] lod
"""
import math
import os
import sys

import bpy
from mathutils import Vector

BLEND, OUTDIR, VIEWS = sys.argv[1], sys.argv[2], sys.argv[3].split(",")
SAMPLES = int(os.environ.get("SAMPLES", "32"))
RES = os.environ.get("RES", "900x1200")
os.makedirs(OUTDIR, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=BLEND)
scene = bpy.context.scene
arm = next(o for o in scene.objects if o.type == "ARMATURE")

# preview colours for untextured stages
if os.environ.get("CLAY"):
    pal = {"Robe": (0.2, 0.06, 0.3), "Mantle": (0.06, 0.08, 0.22), "Collar": (0.2, 0.06, 0.3), "Belt": (0.05, 0.05, 0.12),
           "Bracers": (0.8, 0.8, 0.85), "Circlet": (0.8, 0.8, 0.85), "Necklace": (0.8, 0.8, 0.85), "Belt_O": (0.8, 0.8, 0.85),
           "Belt_P": (0.15, 0.08, 0.06), "Staff": (0.3, 0.2, 0.12)}
    for o in scene.objects:
        if o.type != "MESH":
            continue
        for k, c in pal.items():
            if o.name.startswith(k):
                m = bpy.data.materials.new("clay_" + o.name)
                m.use_nodes = True
                b = m.node_tree.nodes["Principled BSDF"]
                b.inputs["Base Color"].default_value = (*c, 1)
                b.inputs["Metallic"].default_value = 1.0 if c[0] > 0.7 else 0.0
                b.inputs["Roughness"].default_value = 0.3 if c[0] > 0.7 else 0.7
                o.data.materials.clear(); o.data.materials.append(m)

# LOD=1/2 shows the merged mobile / far meshes instead of LOD0 (staff hidden)
LOD = os.environ.get("LOD")
if LOD:
    for o in scene.objects:
        if o.type == "MESH" and "_LOD" in o.name:
            show = o.name.endswith("_LOD" + LOD) and not o.name.startswith("Mage_Staff")
            o.hide_render = not show
            o.hide_set(not show)

for o in list(scene.objects):
    if o.type in ("CAMERA", "LIGHT"):
        bpy.data.objects.remove(o, do_unlink=True)

world = bpy.data.worlds.get("W") or bpy.data.worlds.new("W")
scene.world = world
world.use_nodes = True
nt = world.node_tree
bg = nt.nodes["Background"]
for n in list(nt.nodes):
    if n.type == "TEX_GRADIENT" or n.type == "VALTORGB" or n.type == "TEX_COORD" or n.type == "MAPPING":
        nt.nodes.remove(n)
bg.inputs["Color"].default_value = (0.035, 0.03, 0.06, 1)
bg.inputs["Strength"].default_value = 1.0


def light(kind, name, energy, color, loc, target, size=1.0):
    li = bpy.data.lights.new(name, kind)
    li.energy = energy; li.color = color
    if kind == "AREA":
        li.size = size
    ob = bpy.data.objects.new(name, li)
    scene.collection.objects.link(ob)
    ob.location = loc
    d = Vector(target) - Vector(loc)
    ob.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    return ob


# backdrop: curved floor/wall with a soft gradient
if "Backdrop" not in bpy.data.objects:
    bpy.ops.mesh.primitive_plane_add(size=12, location=(0, 0, 0))
    floor = bpy.context.active_object; floor.name = "Backdrop"
    m = bpy.data.materials.new("Backdrop")
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (0.09, 0.08, 0.12, 1)
    b.inputs["Roughness"].default_value = 0.85
    floor.data.materials.append(m)
    bpy.ops.mesh.primitive_plane_add(size=12, location=(0, 7.5, 6), rotation=(math.radians(90), 0, 0))
    wall = bpy.context.active_object; wall.name = "BackdropWall"
    wall.data.materials.append(m)

light("AREA", "Key", 260, (1.0, 0.94, 0.88), (-1.6, -2.6, 2.6), (0, 0, 1.2), 1.6)
light("AREA", "Fill", 70, (0.75, 0.82, 1.0), (2.2, -2.0, 1.4), (0, 0, 1.0), 2.5)
light("AREA", "Rim", 320, (0.6, 0.7, 1.0), (1.2, 2.4, 2.4), (0, 0, 1.3), 1.2)
light("AREA", "Rim2", 220, (0.85, 0.6, 1.0), (-1.4, 2.2, 1.8), (0, 0, 1.1), 1.2)

cam_data = bpy.data.cameras.new("Cam")
cam = bpy.data.objects.new("Cam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam

scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = SAMPLES
scene.cycles.use_denoising = True
scene.cycles.max_bounces = 6
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - Medium High Contrast"
w, h = (int(x) for x in RES.split("x"))
scene.render.resolution_x = w; scene.render.resolution_y = h
scene.render.image_settings.file_format = "JPEG"
scene.render.image_settings.quality = 92


def aim(loc, target, lens=50):
    cam.location = loc
    d = Vector(target) - Vector(loc)
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    cam_data.lens = lens


def set_pose(clip, frame):
    if not clip:
        arm.animation_data_clear() if arm.animation_data else None
        for pb in arm.pose.bones:
            pb.matrix_basis.identity()
        return
    act = bpy.data.actions.get(clip)
    if act is None:
        print("NO ACTION", clip); return
    arm.animation_data_create()
    arm.animation_data.action = act
    if hasattr(arm.animation_data, "action_slot") and act.slots:
        arm.animation_data.action_slot = act.slots[0]
    scene.frame_set(frame)


REST = os.environ.get("REST_CLIP", "Idle")
for view in VIEWS:
    clip, frame = REST if REST in bpy.data.actions else None, 1
    if view == "front":
        aim((0, -4.6, 1.0), (0, 0, 0.92), 50)
    elif view == "back":
        aim((0, 4.6, 1.0), (0, 0, 0.92), 50)
    elif view == "side":
        aim((4.6, -0.3, 1.0), (0, 0, 0.92), 50)
    elif view.startswith("cam_"):        # cam_<x>_<y>_<z>_<tx>_<ty>_<tz>_<lens>
        v = [float(t) for t in view[4:].split("_")]
        aim(tuple(v[0:3]), tuple(v[3:6]), v[6])
    elif view == "threeq":
        aim((-2.6, -3.7, 1.25), (0, 0, 0.92), 50)
    elif view == "face":
        aim((-0.18, -0.95, 1.66), (0, 0, 1.62), 85)
    elif view == "detail_belt":
        aim((-0.35, -0.85, 1.05), (0, 0, 0.98), 70)
    elif view == "detail_top":
        aim((0.3, -0.9, 1.4), (0, 0, 1.36), 60)
    elif view == "eyes":
        aim((-0.07, -0.55, 1.67), (0, 0, 1.645), 110)
    elif view == "detail_back":
        aim((0.35, 1.15, 1.5), (0, 0.06, 1.33), 60)
    elif view == "detail_shoulder":
        aim((0.95, -0.55, 1.5), (0.17, 0.04, 1.33), 60)
    elif view == "detail_boots":
        aim((-0.45, -1.1, 0.45), (0, 0, 0.3), 55)
    elif view == "detail_hand":
        aim((0.75, -0.75, 1.05), (0.24, 0.02, 0.92), 70)
    elif view.startswith("pose_"):
        spec = view[5:]
        clip, frame = (spec.split("@") + ["10"])[:2]
        frame = int(frame)
        aim((-2.4, -3.9, 1.1), (0, 0, 0.9), 50)
    set_pose(clip, frame)
    # BEND="prefix:axis:deg[;prefix:axis:deg...]" swings matching bones (checks the skinning)
    if os.environ.get("BEND"):
        import math
        for spec in os.environ["BEND"].split(";"):
            pre, ax, deg = spec.split(":")
            for pb in arm.pose.bones:
                if pb.name.startswith(pre):
                    pb.rotation_mode = "XYZ"
                    pb.rotation_euler["XYZ".index(ax)] = math.radians(float(deg))
        bpy.context.view_layer.update()
    scene.render.filepath = os.path.join(OUTDIR, view.replace("@", "_") + ".jpg")
    bpy.ops.render.render(write_still=True)
    print("RENDERED", scene.render.filepath)
