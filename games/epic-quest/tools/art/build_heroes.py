"""Blender (bpy 5.x) builder for the adult hero models of Epic Quest.

    LD_LIBRARY_PATH=/home/user/tools/xstubs python3 tools/art/build_heroes.py

Sources (CC0, Quaternius): Universal Base Characters (Regular heads, rigged
hair), Modular Character Outfits - Fantasy (Ranger, Peasant), Universal
Animation Library 1+2.  Unpacked in $HERO_SRC (default /home/user/work/q).

Output (assets/models/heroes/):
  hero_female.glb / hero_male.glb  skeleton + every switchable part: outfits
                                   (R_* ranger, P_* peasant), head, eyes,
                                   brow styles, elf ears, hairstyles. No images:
                                   the game assigns hero_skin.gdshader materials.
  hero_anims_female.glb / _male    the animation set, renamed to the clip names
                                   the game already uses (KayKit names), baked
                                   on that gender's rig with the posture fix
                                   (straight back, head over the shoulders).
"""
import math
import os
import sys

import bpy
from mathutils import Euler, Quaternion, Vector
from mathutils.bvhtree import BVHTree
import bmesh
from bpy_extras import anim_utils

SRC = os.environ.get("HERO_SRC", "/home/user/work/q") + "/"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "heroes") + "/"

HAIRS = {
    "female": ["reg/Hair_Long", "reg/Hair_Bob", "ubc/Hair_Buns", "ubc/Hair_SimpleParted"],
    "male": ["ubc/Hair_SimpleParted", "reg/Hair_SlickBack", "ubc/Hair_Buzzed", "reg/Hair_Long", "ubc/Hair_Beard", "reg/Hair_Moustache"],
}

# target clip -> list of (source action, first frame, last frame or None), speed
CLIPS = {
    "Idle": ([("Idle_Loop", 0, None)], 1.0),
    "Idle_B": ([("Idle_FoldArms_Loop", 0, None)], 1.0),
    "Idle_Combat": ([("Sword_Idle", 0, None)], 1.0),
    "2H_Melee_Idle": ([("Sword_Idle", 0, None)], 1.0),
    "Unarmed_Idle": ([("Idle_Loop", 0, None)], 1.0),
    "Walking_A": ([("Walk_Loop", 0, None)], 1.0),
    "Walking_B": ([("Walk_Formal_Loop", 0, None)], 1.0),
    "Walking_C": ([("Walk_Loop", 0, None)], 1.0),
    "Running_A": ([("Jog_Fwd_Loop", 0, None)], 1.0),
    "Running_B": ([("Sprint_Loop", 0, None)], 1.0),
    "Running_C": ([("Jog_Fwd_Loop", 0, None)], 1.0),
    "Jump_Start": ([("NinjaJump_Start", 0, None)], 1.0),
    "Jump_Idle": ([("NinjaJump_Idle_Loop", 0, None)], 1.0),
    "Jump_Land": ([("NinjaJump_Land", 0, None)], 1.0),
    "Jump_Full_Short": ([("NinjaJump_Start", 0, None), ("NinjaJump_Land", 0, None)], 1.15),
    "Hit_A": ([("Hit_Chest", 0, None)], 1.0),
    "Hit_B": ([("Hit_Head", 0, None)], 1.0),
    "Death_A": ([("Death01", 0, None)], 1.0),
    "Spawn_Ground": ([("LayToIdle", 0, None)], 1.0),
    "Dodge_Forward": ([("Roll", 0, None)], 1.15),
    "Dodge_Backward": ([("Hit_Knockback", 0, None)], 1.1),
    "Dodge_Left": ([("Roll", 0, None)], 1.15),
    "Dodge_Right": ([("Roll", 0, None)], 1.15),
    "Cheer": ([("Spell_Simple_Enter", 0, None), ("Yes", 0, 34), ("Spell_Simple_Exit", 0, None)], 1.0),
    "Interact": ([("Interact", 0, None)], 1.0),
    "PickUp": ([("PickUp_Table", 0, None)], 1.0),
    "Use_Item": ([("Consume", 0, None)], 1.0),
    "Taunt": ([("Idle_Shield_Break", 0, None)], 1.0),
    "Taunt_Longer": ([("Sword_Block", 0, None), ("Idle_Shield_Break", 0, None)], 1.0),
    "Throw": ([("OverhandThrow", 0, None)], 1.0),
    "Block_Attack": ([("Sword_Block", 0, None)], 1.0),
    "Blocking": ([("Idle_Shield_Loop", 0, None)], 1.0),
    "Spellcasting": ([("Spell_Simple_Idle_Loop", 0, None)], 1.0),
    "Spellcast_Shoot": ([("Spell_Simple_Enter", 0, None), ("Spell_Simple_Shoot", 0, None), ("Spell_Simple_Exit", 0, None)], 1.0),
    "Spellcast_Raise": ([("Spell_Simple_Enter", 0, None), ("Spell_Simple_Idle_Loop", 0, 14), ("Spell_Simple_Exit", 0, None)], 1.0),
    "Spellcast_Summon": ([("Spell_Simple_Enter", 0, None), ("Spell_Simple_Idle_Loop", 0, 20), ("Spell_Simple_Shoot", 0, None), ("Spell_Simple_Exit", 0, None)], 1.0),
    "Spellcast_Long": ([("Spell_Simple_Enter", 0, None), ("Spell_Simple_Idle_Loop", 0, 30), ("Spell_Simple_Shoot", 0, None), ("Spell_Simple_Exit", 0, None)], 1.0),
    "1H_Ranged_Shoot": ([("Pistol_Shoot", 0, None)], 1.0),
    "2H_Ranged_Shoot": ([("Pistol_Aim_Neutral", 0, None), ("Pistol_Shoot", 0, None)], 0.9),
    "1H_Ranged_Aiming": ([("Pistol_Idle_Loop", 0, None)], 1.0),
    "2H_Ranged_Aiming": ([("Pistol_Idle_Loop", 0, None)], 1.0),
    "1H_Melee_Attack_Chop": ([("Sword_Regular_A", 0, None), ("Sword_Regular_A_Rec", 0, None)], 1.0),
    "1H_Melee_Attack_Slice_Diagonal": ([("Sword_Regular_B", 0, None), ("Sword_Regular_B_Rec", 0, None)], 1.0),
    "1H_Melee_Attack_Slice_Horizontal": ([("Melee_Hook", 0, None), ("Melee_Hook_Rec", 0, None)], 1.0),
    "1H_Melee_Attack_Stab": ([("Punch_Jab", 0, None)], 1.0),
    "1H_Melee_Attack_Jump_Chop": ([("Sword_Regular_C", 0, None)], 1.25),
    "2H_Melee_Attack_Chop": ([("Sword_Attack", 0, None)], 1.1),
    "2H_Melee_Attack_Slice": ([("Sword_Regular_B", 0, None), ("Sword_Regular_B_Rec", 0, None)], 0.9),
    "2H_Melee_Attack_Stab": ([("Punch_Cross", 0, None)], 1.0),
    "2H_Melee_Attack_Spin": ([("Sword_Regular_C", 0, None)], 1.2),
    "2H_Melee_Attack_Spinning": ([("Sword_Regular_Combo", 0, None)], 1.3),
    "Dualwield_Melee_Attack_Chop": ([("Melee_Hook", 0, None), ("Melee_Hook_Rec", 0, None)], 1.0),
    "Dualwield_Melee_Attack_Slice": ([("Sword_Regular_A", 0, None), ("Sword_Regular_A_Rec", 0, None)], 1.0),
    "Dualwield_Melee_Attack_Stab": ([("Punch_Jab", 0, None)], 1.0),
    "Sit_Chair_Idle": ([("Sitting_Idle_Loop", 0, None)], 1.0),
    "Sit_Floor_Idle": ([("Sitting_Idle_Loop", 0, None)], 1.0),
    "Lie_Idle": ([("Death01", 56, 57)], 1.0),
    "Dance": ([("Dance_Loop", 0, None)], 1.0),
    "Talk": ([("Idle_Talking_Loop", 0, None)], 1.0),
    "Walking_Backwards": ([("Walk_Loop", 0, None)], 1.0),
    "Running_Strafe_Left": ([("Jog_Fwd_Loop", 0, None)], 1.0),
    "Running_Strafe_Right": ([("Jog_Fwd_Loop", 0, None)], 1.0),
}

# posture fix: the UAL clips hunch spine_02/03 (~+10 deg each) and push the
# head forward on these bodies.  Constant local corrections, post-multiplied.
POSTURE = {"spine_02": -8.0, "spine_03": -8.0, "neck_01": -6.0}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def imp(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=SRC + path)
    return [o for o in bpy.data.objects if o not in before]


def remove(objs):
    for o in objs:
        if o.name in bpy.data.objects:
            bpy.data.objects.remove(o, do_unlink=True)


def rebind(o, arm):
    o.parent = arm
    o.matrix_parent_inverse.identity()
    for m in o.modifiers:
        if m.type == "ARMATURE":
            m.object = arm


def canon_material(name, gender):
    n = name.split(".")[0]
    if n.startswith("MI_Ranger"):
        return "M_Ranger"
    if n.startswith("MI_Peasant"):
        return "M_Peasant"
    if n.startswith("MI_Regular"):
        return "M_Skin"
    if n.startswith("MI_Eyes"):
        return "M_Eyes"
    if n.startswith("MI_Hair_1"):
        return "M_Hair1"
    if n.startswith("MI_Hair_2"):
        return "M_Hair2"
    return n


_mats = {}


def mat(name):
    if name not in _mats:
        m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
        _mats[name] = m
    return _mats[name]


def assign_canon(o, gender, override=None):
    for slot in o.material_slots:
        if slot.material is None:
            continue
        slot.material = mat(override or canon_material(slot.material.name, gender))


# ------------------------------------------------------------------ geometry helpers
def mirror_copy(o, arm, new_name):
    c = o.copy(); c.data = o.data.copy(); c.name = new_name
    bpy.context.scene.collection.objects.link(c)
    me = c.data
    for v in me.vertices:
        v.co.x = -v.co.x
    me.flip_normals()
    for vg in c.vertex_groups:
        n = vg.name
        if n.endswith("_l"):
            vg.name = n[:-2] + "_TMP_r"
        elif n.endswith("_r"):
            vg.name = n[:-2] + "_TMP_l"
    for vg in c.vertex_groups:
        if "_TMP_" in vg.name:
            vg.name = vg.name.replace("_TMP_", "_")
    rebind(c, arm)
    return c


def skinned_object(name, verts, faces, arm, bone="Head"):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.validate()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    vg = ob.vertex_groups.new(name=bone)
    vg.add(list(range(len(verts))), 1.0, "REPLACE")
    mod = ob.modifiers.new("Armature", "ARMATURE")
    mod.object = arm
    ob.parent = arm
    for p in me.polygons:
        p.use_smooth = True
    return ob


def head_bvh(head):
    me = head.data.copy()
    me.transform(head.matrix_world)
    bm = bmesh.new(); bm.from_mesh(me)
    tree = BVHTree.FromBMesh(bm)
    bm.free(); bpy.data.meshes.remove(me)
    return tree


def fit_to_head(o, tree, gap):
    """Pushes hair vertices that sink into the scalp back out along the head
    surface normal (hair pieces authored for a smaller head)."""
    mw = o.matrix_world
    mwi = mw.inverted()
    moved = 0
    for v in o.data.vertices:
        w = mw @ v.co
        loc, nrm, _i, _d = tree.find_nearest(w)
        if loc is None:
            continue
        d = (w - loc).dot(nrm)
        if d < gap and (w - loc).length < 0.05:
            v.co = mwi @ (w + nrm * (gap - d))
            moved += 1
    return moved


def eye_centres(eyes):
    ev = [eyes.matrix_world @ v.co for v in eyes.data.vertices]
    res = {}
    for side in (-1, 1):
        pts = [p for p in ev if p.x * side > 0]
        c = sum(pts, Vector()) / len(pts)
        res[side] = (c, max(p.x for p in pts) - min(p.x for p in pts))
    return res


BROWS = {
    # peak position, arch height, inner thickness, tail thickness, inner drop
    "female": [(0.62, 0.30, 0.085, 0.012, 0.4), (0.55, 0.20, 0.07, 0.015, 0.2), (0.7, 0.14, 0.09, 0.03, 0.1)],
    "male": [(0.6, 0.18, 0.15, 0.05, 0.2), (0.55, 0.10, 0.17, 0.07, 0.0), (0.66, 0.26, 0.12, 0.03, 0.35)],
}


def make_brow(name, arm, tree, eyes_c, params, gender):
    peak, arch, th0, th1, drop = params
    verts = []; faces = []
    for side in (-1, 1):
        c, w = eyes_c[side]
        inner = c.x - side * w * 0.62
        outer = c.x + side * w * 0.95
        base = c.z + w * (0.62 if gender == "female" else 0.55)
        n = 24
        start = len(verts)
        for i in range(n + 1):
            t = i / n
            x = inner + (outer - inner) * t
            if t < peak:
                h = (t / peak) ** 0.8 * w * arch
            else:
                u = (t - peak) / (1 - peak)
                h = w * arch * (1 - u * 0.75) + u * u * w * 0.05
            z = base + h - (0.0 if t > 0.1 else (0.1 - t) * w * drop)
            thick = w * (th0 * (1 - t) ** 0.6 + th1)
            for zz in (z + thick * 0.5, z - thick * 0.5):
                hit = tree.ray_cast(Vector((x, -0.5, zz)), Vector((0, 1, 0)))
                verts.append(hit[0] + hit[1].normalized() * 0.0007 if hit[0] else Vector((x, c.y - 0.01, zz)))
        for i in range(n):
            a0 = start + i * 2
            faces.append((a0, a0 + 2, a0 + 3, a0 + 1) if side > 0 else (a0, a0 + 1, a0 + 3, a0 + 2))
    ob = skinned_object(name, verts, faces, arm)
    ob.data.materials.append(mat("M_Brow"))
    return ob


def make_ear(name, arm, head, length, gender):
    """A leaf-shaped elf ear that covers the human ear and sweeps up and back."""
    mw = head.matrix_world
    pts = [mw @ v.co for v in head.data.vertices]
    verts = []; faces = []
    for side in (-1, 1):
        band = [p for p in pts if 1.6 < p.z < 1.68 and p.x * side > 0]
        ear_x = max(abs(p.x) for p in band)
        ear_pts = [p for p in band if abs(p.x) > ear_x - 0.012]
        cen = sum(ear_pts, Vector()) / len(ear_pts)
        cen.x = side * (ear_x - 0.006)
        d = Vector((side * 0.55, 0.55, 0.62)).normalized()     # out, back, up
        across = Vector((0, -0.35, 0.94)).cross(d).normalized() if side > 0 else d.cross(Vector((0, -0.35, 0.94))).normalized()
        nrm = d.cross(across).normalized()
        nu, nv = 12, 5
        start = len(verts)
        for i in range(nu + 1):
            t = i / nu
            width = 0.024 * math.sin(math.pi * min(1.0, 0.18 + t * 0.95)) * (1 - t) ** 0.35 + 0.0015
            spine = cen + d * (length * t) - nrm * (0.004 * t * t)
            for j in range(nv + 1):
                s = j / nv * 2 - 1
                cup = (s * s) * 0.004                                   # concave front
                verts.append(spine + across * (s * width) + nrm * cup)
        for i in range(nu):
            for j in range(nv):
                a = start + i * (nv + 1) + j
                q = (a, a + 1, a + nv + 2, a + nv + 1)
                faces.append(q if side > 0 else tuple(reversed(q)))
    ob = skinned_object(name, verts, faces, arm)
    sol = ob.modifiers.new("Solidify", "SOLIDIFY"); sol.thickness = 0.003; sol.offset = 0
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.modifier_apply(modifier=sol.name)
    ob.select_set(False)
    ob.data.materials.append(mat("M_EarSkin"))
    # the armature modifier was created first; keep it as the only modifier
    return ob


def make_cape(name, arm, body, gender):
    """A shoulder cape hanging down the back (rigid on spine_03), UV v = 0 at
    the collar and 1 at the hem for the trim band in the shader."""
    mw = body.matrix_world
    pts = [mw @ v.co for v in body.data.vertices]
    def back_y(z):
        band = [p.y for p in pts if abs(p.z - z) < 0.03 and abs(p.x) < 0.08]
        return max(band) if band else 0.12
    y_top = back_y(1.40) + 0.025
    nu, nv = 10, 12
    verts = []; faces = []; uvs = []
    for j in range(nv + 1):
        v = j / nv
        z = 1.44 - v * (0.78 if gender == "female" else 0.8)
        half = 0.15 + v * 0.17
        yc = y_top + v * v * 0.2 + v * 0.05
        for i in range(nu + 1):
            u = i / nu
            x = (u * 2 - 1) * half
            y = yc - 0.07 * (x / half) ** 2 * (0.4 + v)
            if v < 0.08:                     # collar wraps over the shoulders
                y -= 0.03 * (1 - v / 0.08) * (abs(x) / half)
            verts.append(Vector((x, y, z)))
            uvs.append((u, v))
    for j in range(nv):
        for i in range(nu):
            a0 = j * (nu + 1) + i
            faces.append((a0, a0 + nu + 1, a0 + nu + 2, a0 + 1))
    ob = skinned_object(name, verts, faces, arm, "spine_03")
    uvl = ob.data.uv_layers.new(name="UVMap")
    for poly in ob.data.polygons:
        for li in poly.loop_indices:
            uvl.data[li].uv = uvs[ob.data.loops[li].vertex_index]
    ob.data.materials.append(mat("M_Cape"))
    sol = ob.modifiers.new("Solidify", "SOLIDIFY"); sol.thickness = 0.006; sol.offset = 0
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.modifier_apply(modifier=sol.name)
    ob.select_set(False)
    return ob


# ------------------------------------------------------------------ slimmer gear
PAULDRON_SCALE = 0.78
BOOT_SCALE = 0.86
BRACER_SCALE = 0.88


def _world_edit(o, fn):
    mw = o.matrix_world
    inv = mw.inverted()
    for v in o.data.vertices:
        v.co = inv @ fn(mw @ v.co)
    o.data.update()


def slim_gear(objs):
    """1.8.1: lighter silhouette - smaller pauldrons hugging the shoulder,
    slimmer boots (and the trouser legs tucked in them)."""
    by = {o.name: o for o in objs}
    for n in ("R_PauldronL", "R_PauldronR"):
        o = by.get(n)
        if o is None:
            continue
        pts = [o.matrix_world @ v.co for v in o.data.vertices]
        c = sum(pts, Vector()) / len(pts)
        top = max(p.z for p in pts)
        # scale about the top of the pad so it stays on the shoulder
        pivot = Vector((c.x, c.y, top))
        _world_edit(o, lambda w, pv=pivot: pv + (w - pv) * PAULDRON_SCALE + Vector((-0.006 if pv.x > 0 else 0.006, 0, -0.004)))
    for boots, legs in (("R_Feet", "R_Legs"), ("P_Feet", "P_Legs")):
        b = by.get(boots)
        if b is None:
            continue
        pts = [b.matrix_world @ v.co for v in b.data.vertices]
        top = max(p.z for p in pts)
        axes = {}
        for side in (1, -1):
            sp = [p for p in pts if p.x * side > 0 and p.z > top * 0.45]
            axes[side] = Vector((sum(p.x for p in sp) / len(sp), sum(p.y for p in sp) / len(sp), 0))

        def squeeze(w, axes=axes, top=top, blend=0.0):
            k = BOOT_SCALE
            if w.z > top:
                if w.z > top + blend:
                    return w
                k = BOOT_SCALE + (1.0 - BOOT_SCALE) * (w.z - top) / blend
            a = axes[1 if w.x > 0 else -1]
            return Vector((a.x + (w.x - a.x) * k, a.y + (w.y - a.y) * k, w.z))
        _world_edit(b, lambda w: squeeze(w))
        lg = by.get(legs)
        if lg is not None:
            # trousers: tucked in like the boot, easing back above the cuff
            _world_edit(lg, lambda w: squeeze(w, blend=0.06))
        print("SLIM", boots, round(top, 3))
    # bracers: thinner around the forearm (T-pose: the arm runs along x)
    br = by.get("R_Bracers")
    if br is not None:
        pts = [br.matrix_world @ v.co for v in br.data.vertices]
        info = {}
        for side in (1, -1):
            sp = [p for p in pts if p.x * side > 0]
            info[side] = (Vector((0, sum(p.y for p in sp) / len(sp), sum(p.z for p in sp) / len(sp))),
                          min(abs(p.x) for p in sp), max(abs(p.x) for p in sp))

        def thin(w, info=info, pad=0.0):
            c, x0, x1 = info[1 if w.x > 0 else -1]
            ax = abs(w.x)
            if ax < x0 - pad or ax > x1 + pad:
                return w
            k = BRACER_SCALE
            if pad > 0.0 and (ax < x0 or ax > x1):
                k = BRACER_SCALE + (1.0 - BRACER_SCALE) * min(x0 - ax if ax < x0 else ax - x1, pad) / pad
            return Vector((w.x, c.y + (w.y - c.y) * k, c.z + (w.z - c.z) * k))
        _world_edit(br, lambda w: thin(w))
        if by.get("R_Arms") is not None:
            _world_edit(by["R_Arms"], lambda w: thin(w, pad=0.04))
        print("SLIM bracers")


# ------------------------------------------------------------------ model
def build_model(gender):
    reset(); _mats.clear()
    G = gender.capitalize()
    ranger = imp("outfits/%s_Ranger.gltf" % G)
    arm = [o for o in ranger if o.type == "ARMATURE"][0]
    arm.name = "Armature"; arm.data.name = "Armature"
    keep = [arm]
    for o in ranger:
        if o.type != "MESH" or o.name.startswith("Icosphere"):
            continue
        n = o.name.replace("%s_Ranger_" % G, "")
        n = {"Arms_Bracer": "Bracers", "Feet_Boots": "Feet", "Head_Hood": "Hood", "Body_Belt_1": "Belt1", "Body_Belt_2": "Belt2"}.get(n, n)
        if n.startswith("Acc_Pauldron"):
            cx = sum((o.matrix_world @ v.co).x for v in o.data.vertices) / len(o.data.vertices)
            o.name = "R_PauldronL" if cx > 0 else "R_PauldronR"
            assign_canon(o, gender)
            m = mirror_copy(o, arm, "R_PauldronR" if cx > 0 else "R_PauldronL")
            keep += [o, m]
            continue
        o.name = "R_" + n
        assign_canon(o, gender)
        keep.append(o)
    remove([o for o in ranger if o not in keep])

    peasant = imp("outfits/%s_Peasant.gltf" % G)
    for o in peasant:
        if o.type == "MESH" and not o.name.startswith("Icosphere"):
            o.name = "P_" + o.name.replace("%s_Peasant_" % G, "")
            rebind(o, arm); assign_canon(o, gender); keep.append(o)
    remove([o for o in peasant if o not in keep])

    headp = imp("reg/Regular_%s_OnlyHead.gltf" % G)
    head = eyes = None
    for o in headp:
        if o.type != "MESH" or o.name.startswith("Icosphere") or o.name.startswith("Eyebrows"):
            continue
        if o.name.startswith("Eyes"):
            eyes = o; o.name = "Eyes"; assign_canon(o, gender)
        else:
            head = o; o.name = "Face"; assign_canon(o, gender, "M_Face")
        rebind(o, arm); keep.append(o)
    remove([o for o in headp if o not in keep])

    for hp in HAIRS[gender]:
        hobjs = imp(hp + ".gltf")
        for o in hobjs:
            if o.type == "MESH" and not o.name.startswith("Icosphere"):
                o.name = hp.split("/")[-1]
                rebind(o, arm); assign_canon(o, gender); keep.append(o)
        remove([o for o in hobjs if o not in keep])

    tree = head_bvh(head)
    for o in keep:
        if o.name.startswith("Hair_"):
            facial = o.name in ("Hair_Beard", "Hair_Moustache")
            print("FIT", gender, o.name, fit_to_head(o, tree, 0.0015 if facial else 0.004))
    slim_gear(keep)
    ec = eye_centres(eyes)
    for i, p in enumerate(BROWS[gender]):
        keep.append(make_brow("Brow_%d" % i, arm, tree, ec, p, gender))
    body = [o for o in keep if o.name == "R_Body"][0]
    keep.append(make_cape("Cape", arm, body, gender))
    keep.append(make_ear("Ear_1", arm, head, 0.07, gender))
    keep.append(make_ear("Ear_2", arm, head, 0.115, gender))

    for o in bpy.data.objects:
        if o not in keep:
            bpy.data.objects.remove(o, do_unlink=True)
    for o in keep:
        if o.type == "MESH":
            # the game skins with the glTF joints; drop unused UV/colour layers
            pass
    print("PARTS", gender, sorted(o.name for o in keep if o.type == "MESH"))
    bpy.ops.object.select_all(action="DESELECT")
    for o in keep:
        o.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=OUT + "hero_%s.glb" % gender, export_format="GLB", use_selection=True,
        export_animations=False, export_image_format="NONE", export_materials="EXPORT",
        export_yup=True, export_skins=True, export_apply=False, export_morph=False,
        export_vertex_color="NONE")


# ------------------------------------------------------------------ animations
def head_pitch(arm):
    bpy.context.view_layer.update()
    hb = arm.pose.bones["Head"]
    t = (arm.matrix_world @ hb.tail) - (arm.matrix_world @ hb.head)
    return math.degrees(math.atan2(-t.y, t.z))


def build_anims(gender):
    reset()
    G = gender.capitalize()
    rig = imp("outfits/%s_Ranger.gltf" % G)
    arm = [o for o in rig if o.type == "ARMATURE"][0]
    arm.name = "Armature"; arm.data.name = "Armature"
    remove([o for o in rig if o is not arm])
    before = set(bpy.data.actions)
    for f in ("ual/UAL1_Standard.glb", "ual/UAL2_Standard.glb"):
        objs = imp(f)
        remove(objs)
    src = {a.name.split(".")[0]: a for a in bpy.data.actions if a not in before}
    for k, a in src.items():
        a.use_fake_user = True
        a.name = "src_" + k   # free the clip names ("Interact", "Jump_Start"...)
    scene = bpy.context.scene
    arm.animation_data_create()
    bones = [pb.name for pb in arm.pose.bones]
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    fix = {b: Quaternion((1, 0, 0), math.radians(a)) for b, a in POSTURE.items()}

    def sample(action, frame):
        arm.animation_data.action = action
        if action.slots:
            arm.animation_data.action_slot = action.slots[0]
        scene.frame_set(frame)
        out = {}
        for b in bones:
            pb = arm.pose.bones[b]
            q = pb.rotation_quaternion.copy()
            if b in fix:
                q = q @ fix[b]
            out[b] = (q, pb.location.copy())
        return out

    # head correction measured on the idle pose after the spine/neck fix
    pose = sample(src["Idle_Loop"], 12)
    arm.animation_data.action = None
    for b, (q, l) in pose.items():
        arm.pose.bones[b].rotation_quaternion = q
    head_fix = 0.0
    hb = arm.pose.bones["Head"]
    base_q = hb.rotation_quaternion.copy()
    for _ in range(8):
        err = head_pitch(arm) + 1.0
        head_fix -= err
        hb.rotation_quaternion = base_q @ Quaternion((1, 0, 0), math.radians(head_fix))
    fix["Head"] = Quaternion((1, 0, 0), math.radians(head_fix))
    print("HEAD FIX", gender, round(head_fix, 2), "pitch", round(head_pitch(arm), 2))

    made = []
    for clip, (segs, speed) in CLIPS.items():
        frames = []
        for name, f0, f1 in segs:
            a = src[name]
            last = int(a.frame_range[1]) if f1 is None else f1
            for f in range(f0, last + 1):
                frames.append(sample(a, f))
        act = bpy.data.actions.new(clip)
        act.use_fake_user = True
        slot = act.slots.new(id_type="OBJECT", name="Armature")
        cb = anim_utils.action_ensure_channelbag_for_slot(act, slot)
        n = len(frames)
        times = [1 + i / speed for i in range(n)]
        for b in bones:
            dp = 'pose.bones["%s"].rotation_quaternion' % b
            prev = None
            qs = []
            for fr in frames:
                q = fr[b][0]
                if prev is not None and prev.dot(q) < 0:
                    q = -q
                qs.append(q); prev = q
            for k in range(4):
                fc = cb.fcurves.new(dp, index=k, group_name=b)
                fc.keyframe_points.add(n)
                co = []
                for i in range(n):
                    co += [times[i], qs[i][k]]
                fc.keyframe_points.foreach_set("co", co)
                fc.update()
            if b in ("root", "pelvis"):
                dpl = 'pose.bones["%s"].location' % b
                for k in range(3):
                    fc = cb.fcurves.new(dpl, index=k, group_name=b)
                    fc.keyframe_points.add(n)
                    co = []
                    for i in range(n):
                        co += [times[i], frames[i][b][1][k]]
                    fc.keyframe_points.foreach_set("co", co)
                    fc.update()
        assert act.name == clip, (act.name, clip)
        act.frame_range = (1, times[-1])
        act.use_frame_range = True
        made.append(act)
    for a in list(bpy.data.actions):
        if a not in made:
            bpy.data.actions.remove(a)
    arm.animation_data.action = made[0]
    arm.animation_data.action_slot = made[0].slots[0]
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=OUT + "hero_anims_%s.glb" % gender, export_format="GLB", use_selection=True,
        export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True,
        export_optimize_animation_size=True, export_image_format="NONE", export_materials="NONE",
        export_yup=True, export_skins=True, export_frame_range=False, export_anim_slide_to_zero=True,
        export_bake_animation=False, export_def_bones=False)
    print("ANIMS", gender, len(made))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    what = sys.argv[1:] or ["models", "anims"]
    for g in ("female", "male"):
        if "models" in what:
            build_model(g)
        if "anims" in what:
            build_anims(g)
