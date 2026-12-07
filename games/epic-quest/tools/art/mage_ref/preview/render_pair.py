"""two rigged GLBs in one scene, side by side, same clip/frame, same camera and lights."""
import bpy, sys, math, os
from mathutils import Vector, Matrix
ga, gb, out, items = sys.argv[-4], sys.argv[-3], sys.argv[-2], sys.argv[-1].split(",")
RES = os.environ.get("RES", "1400x1100").split("x"); SAMPLES = int(os.environ.get("SAMPLES", "14"))
SEP = float(os.environ.get("SEP", "0.55"))
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
chars = []
for k, (g, x) in enumerate(((ga, -SEP), (gb, SEP))):
    before_o = set(sc.objects); before_a = set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=g)
    objs = [o for o in sc.objects if o not in before_o]
    acts = {}
    for a in bpy.data.actions:
        if a not in before_a:
            acts[a.name.split(".")[0]] = a
    arm = next(o for o in objs if o.type == "ARMATURE")
    for o in objs:
        if o.parent is None:
            o.matrix_world = Matrix.Translation((x, 0, 0)) @ o.matrix_world
    chars.append((arm, acts))
sc.render.engine = "CYCLES"; sc.cycles.samples = SAMPLES; sc.cycles.device = "CPU"; sc.cycles.use_denoising = True
sc.render.resolution_x, sc.render.resolution_y = int(RES[0]), int(RES[1])
w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.32, 0.33, 0.37, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
def light(name, loc, e, size=3):
    l = bpy.data.objects.new(name, bpy.data.lights.new(name, "AREA")); l.data.energy = e; l.data.size = size; sc.collection.objects.link(l)
    l.location = loc; l.rotation_euler = (Vector((0, 0, 1.0)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
light("key", (2.0, -3.0, 3.2), 1000); light("fill", (-3, -2, 1.5), 400); light("rim", (0, 3.5, 3), 550)
bpy.ops.mesh.primitive_plane_add(size=30); fl = bpy.context.active_object
m = bpy.data.materials.new("floor"); m.use_nodes = True; m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.18, 0.18, 0.2, 1); fl.data.materials.append(m)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 50
views = {"front": 0, "threeq": 30, "side": 90, "back": 180, "lthreeq": -30}
for it in items:
    clip, rest = it.split("@"); fr, view = rest.split(":")
    for arm, acts in chars:
        ad = arm.animation_data or arm.animation_data_create()
        for t in ad.nla_tracks: t.mute = True
        if clip == "rest":
            ad.action = None
            for pb in arm.pose.bones: pb.matrix_basis.identity()
        else:
            ad.action = acts[clip]
            if hasattr(ad, "action_slot") and acts[clip].slots: ad.action_slot = acts[clip].slots[0]
    sc.frame_set(int(fr))
    a = math.radians(views[view]); d = float(os.environ.get("DIST", "5.2"))
    tgt = Vector((0, 0, float(os.environ.get("TZ", "0.92"))))
    cam.location = tgt + Vector((math.sin(a) * d, -math.cos(a) * d, 0.3))
    cam.rotation_euler = (tgt - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = "%s_%s_%s_%s.png" % (out, clip, fr, view)
    bpy.ops.render.render(write_still=True)
    print("R", sc.render.filepath, flush=True)
