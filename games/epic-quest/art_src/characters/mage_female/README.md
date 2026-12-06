# Mage (female) — reference character, work in progress

Built procedurally in Blender 5.0 by `tools/art/mage_ref/` (`textures.py 2048` → `build.py` → `render.py`).

## Files
- `mage_female.blend` — source scene (LOD0/LOD1/LOD2 collections, armature with 12 clips as NLA tracks, staff parented to `hand_r`).
- `glb/mage_female_LOD0.glb` — PC / close-up, 11 swappable module meshes, 3 materials.
- `glb/mage_female_LOD1.glb` — mobile, 3 meshes (merged per material), 1K textures.
- `glb/mage_female_LOD2.glb` — far, 3 meshes, 512 px textures, no normal/ORM.
- `glb/mage_staff_LOD{0,1,2}.glb` — staff, origin at the grip (attach to `hand_r` via BoneAttachment3D).
- `textures/` — 2K PBR set (BaseColor / Normal / ORM, Outfit Emissive), `1024/`, `512/`.

## Counts (from `stats_blender.txt`)
| LOD | meshes | tris | materials |
|---|---|---|---|
| LOD0 | 11 | 71174 | 3 |
| LOD1 | 3 | 32 445 | 3 |
| LOD2 | 3 | 11 424 | 3 |
| Staff | 1 | 4404 / 2201 / 968 | (shares Outfit) |

Skeleton: 65 bones (root → pelvis → spine_01..03 → neck_01 → Head, clavicles, arms, 5 fingers × 3, thighs, calves, feet, balls).
Clips: Idle, Walking_A, Running_A, Jump_Full_Short, Dodge_Forward, 2H_Melee_Attack_Chop, Spellcasting, Spellcast_Raise, Spellcast_Shoot, Hit_A, Death_A, Cheer.

## Godot 4.7.2 import check
All three LOD GLBs import without errors: `Skeleton3D` with 65 bones, every mesh skinned, `AnimationPlayer` with 12 clips, materials M_Mage_Outfit / Head / Hair. 50 animated instances cost 0.77 ms/frame of CPU (animation + scene, headless).
