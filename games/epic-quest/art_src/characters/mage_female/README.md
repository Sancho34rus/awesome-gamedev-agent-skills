# Mage (female) — reference character, work in progress

Built procedurally in Blender 5.0 by `tools/art/mage_ref/` (`textures.py 2048` → `build.py` → `render.py`).

## Files
- `mage_female.blend` — source scene (LOD0/LOD1/LOD2 collections, armature with 12 clips as NLA tracks, staff parented to `hand_r`).
- `glb/mage_female_LOD0.glb` — PC / close-up, 14 swappable module meshes, 3 materials.
- `glb/mage_female_LOD1.glb` — mobile, 3 meshes (merged per material), 1K textures.
- `glb/mage_female_LOD2.glb` — far, 3 meshes, 512 px textures, no normal/ORM.
- `glb/mage_staff_LOD{0,1,2}.glb` — staff, origin at the grip (attach to `hand_r` via BoneAttachment3D).
- `textures/` — 2K PBR set (BaseColor / Normal / ORM, Outfit Emissive), `1024/`, `512/`.

## Modules (LOD0 meshes, one per equipment slot, all skinned to the same 65-bone skeleton)
| Slot | Mesh | Tris |
|---|---|---|
| Head | Mage_Head_LOD0 (face, eyes, brows) | 4148 |
| Hair | Mage_Hair_LOD0 (cap + draped long curtain) | 13458 |
| Body | Mage_Torso_LOD0 / Mage_Arms_LOD0 | 2188 / 3866 |
| Upper clothing | Mage_Mantle_LOD0 (capelet + collar), Mage_Robe_LOD0 (open robe skirt) | 10744 / 13052 |
| Pants | Mage_Legs_LOD0 | 1944 |
| Gloves | Mage_Gloves_LOD0 (hands + flared cuffs, gems) | 5922 |
| Boots | Mage_Boots_LOD0 (boots + knee cuffs with silver poleyns) | 12616 |
| Belt | Mage_Belt_LOD0 (belt, buckle, studs, pouches, vial) | 7474 |
| Bracers | Mage_Bracers_LOD0 | 3228 |
| Pauldrons | Mage_Pauldrons_LOD0 (3 silver lames per shoulder) | 7348 |
| Chest armour | Mage_Chest_LOD0 (fitted bodice, silver boning, jewel) | 9744 |
| Jewelry | Mage_Jewelry_LOD0 (circlet, necklace) | 2494 |

## Counts
| LOD | meshes | tris | materials / draw calls |
|---|---|---|---|
| LOD0 | 14 | 98 226 | 3 materials, 14 draw calls |
| LOD1 | 3 | 32 357 | 3 |
| LOD2 | 3 | 11 430 | 3 |
| Staff | 1 | 4404 / 2201 / 968 | shares Outfit |

Skeleton: 65 bones (root → pelvis → spine_01..03 → neck_01 → Head, clavicles, arms, 5 fingers × 3, thighs, calves, feet, balls).
Clips: Idle, Walking_A, Running_A, Jump_Full_Short, Dodge_Forward, 2H_Melee_Attack_Chop, Spellcasting, Spellcast_Raise, Spellcast_Shoot, Hit_A, Death_A, Cheer.

Texture VRAM (VRAM-compressed, with mips): LOD0 ≈ 30 MB, LOD1 ≈ 8 MB, LOD2 ≈ 2 MB. No alpha-blended materials (all opaque).

## Godot 4.7.2 import check
All three LOD GLBs import without errors: `Skeleton3D` with 65 bones, every mesh skinned, `AnimationPlayer` with 12 clips (Idle 2.5 s, 56 tracks), materials M_Mage_Outfit / Head / Hair (+ _LOD1/_LOD2).
50 animated instances: 0.86 ms (LOD0) / 0.76 ms (LOD1) / 0.80 ms (LOD2) CPU per frame (animation + scene, headless; GPU skinning not measurable without a GPU).
