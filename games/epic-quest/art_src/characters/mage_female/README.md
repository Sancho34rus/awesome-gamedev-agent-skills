# Mage (female) — reference character, work in progress

Built procedurally in Blender 5.0 by `tools/art/mage_ref/` (`textures.py 2048` → `build.py` → `render.py`).

## Target: PC (high quality)
- LOD0 = close-up / hero: Catmull-Clark subdivided cloth, face, hair, gloves, boots; 4K PBR textures (lossless PNG inside the GLB).
- LOD1 = normal gameplay distance: base meshes, 2K textures, 3 meshes / 3 draw calls.
- LOD2 = far: decimated, 1K textures, full PBR.

## Files
- `mage_female.blend` — source scene (LOD0/LOD1/LOD2 collections, armature with 12 clips as NLA tracks, staff parented to `hand_r`).
- `glb/mage_female_LOD0.glb` (81 MB), `glb/mage_female_LOD1.glb` (23 MB), `glb/mage_female_LOD2.glb` (8 MB).
- `glb/mage_staff_LOD{0,1,2}.glb` — staff, origin at the grip (attach to `hand_r` via BoneAttachment3D).
- `textures/` — 4K PBR set (Outfit 4096², Head 4096², Hair 4096×2048: BaseColor / Normal / ORM, + Emissive), `2048/`, `1024/`.

## Modules (LOD0 meshes, one per equipment slot, all skinned to the same 65-bone skeleton)
| Slot | Mesh | Tris |
|---|---|---|
| Head | Mage_Head_LOD0 (face, eyes, brows, 88 eyelashes) | 24 088 |
| Hair | Mage_Hair_LOD0 (cap + draped long curtain) | 59 644 |
| Body | Mage_Torso_LOD0 / Mage_Arms_LOD0 | 2 188 / 23 196 |
| Upper clothing | Mage_Mantle_LOD0 (capelet + collar), Mage_Robe_LOD0 (open robe) | 42 976 / 52 208 |
| Pants | Mage_Legs_LOD0 | 1 944 |
| Gloves | Mage_Gloves_LOD0 (hands + flared cuffs, gems) | 29 956 |
| Boots | Mage_Boots_LOD0 (boots + knee cuffs with silver poleyns) | 68 664 |
| Belt | Mage_Belt_LOD0 (belt, buckle, studs, pouches, vial) | 7 474 |
| Bracers | Mage_Bracers_LOD0 | 12 992 |
| Pauldrons | Mage_Pauldrons_LOD0 (3 silver lames per shoulder) | 7 348 |
| Chest armour | Mage_Chest_LOD0 (fitted bodice, silver boning, jewel) | 38 904 |
| Jewelry | Mage_Jewelry_LOD0 (circlet, necklace) | 2 494 |

## Counts
| LOD | meshes | tris | materials / draw calls | textures |
|---|---|---|---|---|
| LOD0 | 14 | 374 076 | 3 materials, 14 draw calls | 4K |
| LOD1 | 3 | 72 734 | 3 | 2K |
| LOD2 | 3 | 26 291 | 3 | 1K |
| Staff | 1 | 4404 / 2201 / 968 | shares Outfit | |

Skeleton: 65 bones (root → pelvis → spine_01..03 → neck_01 → Head, clavicles, arms, 5 fingers × 3, thighs, calves, feet, balls).
Clips: Idle, Walking_A, Running_A, Jump_Full_Short, Dodge_Forward, 2H_Melee_Attack_Chop, Spellcasting, Spellcast_Raise, Spellcast_Shoot, Hit_A, Death_A, Cheer.
No alpha-blended materials (all opaque). Texture VRAM (Godot VRAM-compressed, with mips): LOD0 ≈ 120 MB, LOD1 ≈ 30 MB, LOD2 ≈ 8 MB.

## Godot 4.7.2 import check
All three LOD GLBs import without errors: `Skeleton3D` with 65 bones, every mesh skinned, `AnimationPlayer` with 12 clips, materials M_Mage_Outfit / Head / Hair (+ _LOD1/_LOD2), 11 PNG textures each.
50 animated instances: ≈ 0.76 ms CPU per frame for every LOD (animation + scene, headless; GPU cost not measurable without a GPU).
