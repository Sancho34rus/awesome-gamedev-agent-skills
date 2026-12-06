# Mage (female) — reference character, work in progress

Built in Blender 5.0 by `tools/art/mage_ref/`: `graft_head.py <seraphine.glb>` (once, see v5 below) → `textures.py 4096 outfit` → `build.py` → `render.py`.
The outfit, staff, body shaping, rig hookup and LODs are procedural. Since v5 the head and hair come from a CC-BY-4.0 model (attribution below).
`MAGE_HEAD=procedural` builds the old v4 head instead. That path needs `face_mask.py` + `textures.py 4096 head hair` first; those textures are not committed.

## Target: PC (high quality)
- LOD0 = close-up / hero: Catmull-Clark subdivided cloth, face, hair, gloves, boots; 4K PBR textures (lossless PNG inside the GLB).
- LOD1 = normal gameplay distance: base meshes, 2K textures, 2 meshes / 2 draw calls.
- LOD2 = far: decimated, 1K textures, full PBR.

## Files
- `mage_female.blend` — source scene (LOD0/LOD1/LOD2 collections, armature with 12 clips as NLA tracks, staff parented to `hand_r`).
- `glb/mage_female_LOD0.glb` (60 MB), `glb/mage_female_LOD1.glb` (20 MB), `glb/mage_female_LOD2.glb` (7 MB).
- `glb/mage_staff_LOD{0,1,2}.glb` — staff, origin at the grip (attach to `hand_r` via BoneAttachment3D).
- `textures/` — Outfit 4096² (BaseColor / Normal / ORM / Emissive) and Face 4096² BaseColor + 2048² Normal / ORM (baked by graft_head.py), `2048/`, `1024/`.
- `src/head_seraphine.blend` — the grafted head mesh (42.5k tris, our space, new UVs; skinned in build.py). `textures/src/face_paint.png` is used only by the v4 head.

## Modules (LOD0 meshes, one per equipment slot, all skinned to the same 65-bone skeleton)
| Slot | Mesh | Tris |
|---|---|---|
| Head | Mage_Head_LOD0 (face, updo hair, loose curls, earrings — one mesh, one material) | 43 067 |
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
| LOD0 | 13 | 333 411 | 2 materials, 13 draw calls | 4K |
| LOD1 | 2 | 72 580 | 2 | 2K |
| LOD2 | 2 | 27 288 | 2 | 1K |
| Staff | 1 | 4404 / 2201 / 968 | shares Outfit | |

Skeleton: 65 bones (root → pelvis → spine_01..03 → neck_01 → Head, clavicles, arms, 5 fingers × 3, thighs, calves, feet, balls).
Clips: Idle, Walking_A, Running_A, Jump_Full_Short, Dodge_Forward, 2H_Melee_Attack_Chop, Spellcasting, Spellcast_Raise, Spellcast_Shoot, Hit_A, Death_A, Cheer.
All materials are opaque (no alpha sorting). Texture VRAM (Godot VRAM-compressed, with mips): LOD0 ≈ 80 MB, LOD1 ≈ 20 MB, LOD2 ≈ 5 MB.

## Godot 4.7.2 import check
All three LOD GLBs import without errors: `Skeleton3D` with 65 bones, every mesh skinned, `AnimationPlayer` with 12 clips, materials M_Mage_Outfit / M_Mage_Head (+ _LOD1/_LOD2).
50 animated instances: 0.83 / 0.77 / 0.79 ms CPU per frame (LOD0/1/2) (animation + scene, headless; GPU cost not measurable without a GPU).

## Reference pass (v4) — production references from the art director's samples
Studied sample characters (used only as visual references, not included): a semi-realistic knight girl
(≈487k tris, Auto-Rig Pro 159 bones incl. face, one 4K PBR set + a 4K hair-card set) and a stylised dark
sorceress. What they do better and what was adopted:
- **Hair cards instead of a solid shell.** The references use alpha-tested strand clumps (≈5k tris of cards with a 4K strand atlas).
  Now: procedural strand atlas (opaque strand sheet with ragged tips + 4 alpha clump strips, value ramp from
  lavender-slate roots to moon-silver highlights), outer and middle card layers over the opaque curtain,
  crown cards from the crown down the sides and back (breaks the "helmet" silhouette).
- **Make-up and eye readability.** Eyeliner with a small wing, violet crease shadow, lower lash line, blush — baked as a mask
  from the actual sculpted lids (`face_mask.py`, front ray casts), so the paint follows the geometry.
- **Face proportions.** Eyes 8 % larger and 6 % more open (eyeballs scaled with them), shorter lower face, softer V jaw, slimmer neck, slightly arched brows,
  deeper berry lips, darker thin brows.
- Not adopted yet (needs a decision): facial bones (the references have ~90 face joints for expressions),
  longer-leg/slimmer proportions (requires lengthening the leg bones of the shared game skeleton).

## v5 — attractive heroine (head graft + figure)
Art direction: "full bust, pretty face, slim figure"; the v4 procedural face read as scary.
- **Head and hair**: grafted from **"Lady Seraphine, elegant aristocrat"** by **XRProfXR** (https://sketchfab.com/pinckneyb),
  https://sketchfab.com/3d-models/lady-seraphine-elegant-aristocrat-d168b630f4c2417d8b392ee37383cae3 ,
  licensed **CC-BY-4.0** (http://creativecommons.org/licenses/by/4.0/). **Changes made**:
  - only the head and updo were kept, cut above the necklace;
  - fitted to our skeleton (similarity transform on eyes and mouth, scale 0.954);
  - decimated from 52.8k to 42k triangles (LOD1 17k, LOD2 6.5k);
  - new UV layout and textures re-baked from the 8K source;
  - eyes repainted (centred sapphire irises, upper lids lowered by 20 %);
  - neck extended into the collar;
  - re-skinned to the game skeleton.
  The source model itself is not in the repository (`graft_head.py` takes its path).
- **Figure** (`figure_warp` in build.py, applied to every mesh and to the rest skeleton): fuller bust (+4 cm forward), waist −11 %,
  legs +7.5 % (ankle→hip; the character's skeleton rest pose is longer, clips are unchanged). The capelet is shorter in front so the bust reads.
- Removed with the old head: procedural hair cards, sculpted face, eyelashes, make-up mask (still available via `MAGE_HEAD=procedural`).
