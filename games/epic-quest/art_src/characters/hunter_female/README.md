# Hunter (female) — Vampire Hunter Lisa (second heroine model)

A second ready-to-use heroine, picked from the project Google Drive references as the best alternative to
Lady Seraphine (stylised, game-ready poly count, one material, clean watertight mesh, open gloved hands, A-pose).

Model: **"Vampire Hunter Lisa"** by **UFRE Studio** (https://sketchfab.com/ufrestudio),
https://sketchfab.com/3d-models/vampire-hunter-lisa-7ce4957035d04fd9a67273a90ee43918 ,
licensed **CC-BY-4.0** (http://creativecommons.org/licenses/by/4.0/). Credit the author in the game credits.

**Changes made** (`tools/art/mage_ref/lisa_rig.py`, Blender 5.0, ~20 s):
- moved into the game character frame: faces −Y, Z up, feet on the floor, uniformly scaled to 1.80 m;
  the UV-seam vertex copies welded (one watertight surface, 24 274 verts);
- 65-bone skeleton with the bone names / hierarchy of the shared UAL hero rig, fitted to her joints
  (`lisa_joints.json`); skin weights by Blender bone heat + rules: the hair rides on the head / neck, the tabard
  and the cape take most of their leg share from the pelvis so they do not tear between the legs;
  max 4 influences;
- **arms lowered from the A-pose to her sides** (baked as the new rest pose);
- the source material was `KHR_materials_unlit` with painted-in lighting; it is now a normal lit material
  (`M_Lisa`, roughness 0.8, low specular) and the colour map is graded slightly (mid-tones gamma 1.4,
  saturation ×1.2) so it does not wash out under the game's lights (`TEX_GAMMA` / `TEX_SAT` env to change);
- 13 clips retargeted 1:1 from the shared UAL hero clips (absolute bone orientations) + Look_Around;
- LOD1 / LOD2: decimated copies with 1024 / 512 copies of the texture.

## Rig
- Skeleton: 65 bones (root → pelvis → spine_01..03 → neck_01 → Head, clavicles, arms, 5 fingers × 3, legs),
  rest pose = arms down. Finger bones exist (same layout as the UAL rig) but do not deform — her gloved hands are
  modelled half-open and stay that way.
- Clips: Idle, Walking_A, Running_A, Jump_Full_Short, Dodge_Forward, Spellcasting, Spellcast_Raise,
  Spellcast_Shoot, 2H_Melee_Attack_Chop, Hit_A, Death_A, Cheer, Look_Around.
- Known limits: the cape is skinned (no cloth simulation) and can clip into the legs on big strides;
  the colour map has baked lighting (as in the source).

## Files
- `glb/hunter_female_LOD0.glb` (6.0 MB), `glb/hunter_female_LOD1.glb` (4.0 MB), `glb/hunter_female_LOD2.glb` (2.9 MB).

## Counts
| LOD | tris | verts | material / draw calls | texture |
|---|---|---|---|---|
| LOD0 | 48 596 | 36 914 | M_Lisa, 1 | 2048² colour |
| LOD1 | 21 868 | 19 678 | 1 | 1024² |
| LOD2 | 8 746 | 9 661 | 1 | 512² |

## Godot 4.7.2 import check
All three LODs import without errors: `Skeleton3D` 65 bones, mesh skinned, `AnimationPlayer` with 13 clips, material `M_Lisa`.
