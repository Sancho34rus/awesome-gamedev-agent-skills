import bpy, sys, math, os
from mathutils import Vector
glb, out, items = sys.argv[-3], sys.argv[-2], sys.argv[-1].split(",")
RES=os.environ.get("RES","600x900").split("x"); SAMPLES=int(os.environ.get("SAMPLES","12"))
bpy.ops.wm.read_factory_settings(use_empty=True)
if glb.endswith(".blend"):
    bpy.ops.wm.open_mainfile(filepath=glb)
    for o in list(bpy.context.scene.objects):
        if o.type in ("CAMERA","LIGHT"): bpy.data.objects.remove(o)
else:
    bpy.ops.import_scene.gltf(filepath=glb)
sc=bpy.context.scene
arm=next((o for o in sc.objects if o.type=="ARMATURE"),None)
if arm is None:
    from mathutils import Matrix
    R=Matrix.Rotation(math.radians(-45),4,"Z")
    ms=[o for o in sc.objects if o.type=="MESH"]
    pts=[R@o.matrix_world@v.co for o in ms for v in o.data.vertices]
    z0=min(p.z for p in pts); z1=max(p.z for p in pts); s_=1.8/(z1-z0)
    T=Matrix.Diagonal((s_,s_,s_,1))@Matrix.Translation((0,0.02,-z0))@R
    for o in sc.objects:
        if o.parent is None: o.matrix_world=T@o.matrix_world
if os.environ.get("FLAT"):
    gm=bpy.data.materials.new("flat"); gm.use_nodes=True; gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(0.8,0.7,0.65,1)
    for o in sc.objects:
        if o.type=="MESH":
            for i in range(len(o.data.materials)): o.data.materials[i]=gm
if os.environ.get("NONORMAL"):
    for m in bpy.data.materials:
        if m.use_nodes:
            for l in list(m.node_tree.links):
                if l.to_socket.name=="Normal" and l.to_node.type=="BSDF_PRINCIPLED": m.node_tree.links.remove(l)
if os.environ.get("EMIT"):
    for m in bpy.data.materials:
        if not m.use_nodes: continue
        nt=m.node_tree; b=next((n for n in nt.nodes if n.type=="BSDF_PRINCIPLED"),None); mo=next((n for n in nt.nodes if n.type=="OUTPUT_MATERIAL"),None)
        if b is None or mo is None: continue
        src=b.inputs["Base Color"].links[0].from_socket if b.inputs["Base Color"].links else None
        if src is None: continue
        em=nt.nodes.new("ShaderNodeEmission"); nt.links.new(src,em.inputs["Color"]); nt.links.new(em.outputs[0],mo.inputs["Surface"])
acts={a.name.replace(".001",""):a for a in bpy.data.actions}
sc.render.engine="CYCLES"; sc.cycles.samples=SAMPLES; sc.cycles.device="CPU"; sc.cycles.use_denoising=True
sc.render.resolution_x,sc.render.resolution_y=int(RES[0]),int(RES[1])
w=bpy.data.worlds.new("W"); sc.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(0.32,0.33,0.37,1); w.node_tree.nodes["Background"].inputs[1].default_value=0.9
def light(name,loc,e,size=3):
    l=bpy.data.objects.new(name,bpy.data.lights.new(name,"AREA")); l.data.energy=e; l.data.size=size; sc.collection.objects.link(l)
    l.location=loc; l.rotation_euler=(Vector((0,0,1.0))-Vector(loc)).to_track_quat("-Z","Y").to_euler()
light("key",(2.0,-3.0,3.2),900); light("fill",(-3,-2,1.5),350); light("rim",(0,3.5,3),500)
# floor
bpy.ops.mesh.primitive_plane_add(size=20); fl=sc.objects[-1] if False else bpy.context.active_object
m=bpy.data.materials.new("floor"); m.use_nodes=True; m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(0.18,0.18,0.2,1); fl.data.materials.append(m)
cam=bpy.data.objects.new("cam",bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera=cam; cam.data.lens=60
views={"face":0,"front":0,"threeq":35,"side":90,"back":180,"lthreeq":-35}
for it in items:
    clip,rest=it.split("@"); fr,view=rest.split(":")
    if arm is None: clip="orig"
    ad=(arm.animation_data or arm.animation_data_create()) if arm else None
    for t in (ad.nla_tracks if ad else []): t.mute=True
    if clip=="orig": pass
    elif clip=="rest":
        ad.action=None
        for pb in arm.pose.bones: pb.matrix_basis.identity()
    else:
        ad.action=acts[clip]
        if hasattr(ad,"action_slot") and acts[clip].slots: ad.action_slot=acts[clip].slots[0]
    sc.frame_set(int(fr))
    a=math.radians(views[view]); d=float(os.environ.get("DIST","4.6"))
    tgt=Vector((float(os.environ.get("TX","0")),float(os.environ.get("TY","0")),float(os.environ.get("TZ","0.92"))))
    cam.location=tgt+Vector((math.sin(a)*d,-math.cos(a)*d,0.25))
    cam.rotation_euler=(tgt-cam.location).to_track_quat("-Z","Y").to_euler()
    sc.render.filepath="%s_%s_%s_%s.png"%(out,clip,fr,view)
    bpy.ops.render.render(write_still=True)
    print("R",sc.render.filepath)
