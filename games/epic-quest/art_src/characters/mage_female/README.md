# Mage (female) — Lady Seraphine as the game's mage (v9)

**v9 fixes (on request):**
- **eyes look straight ahead** — the iris + pupil discs are repainted centred in each eye (`EYES` in
  `seraphine_outfit.py`); lids, lashes, skin and the face geometry are untouched;
- **the crooked necklace is removed** (`seraphine_fix.py → remove_necklace`): the chain / pendant vertices
  are pulled back onto the neck surface, the necklace texels in the base colour, metallic-roughness and normal maps
  are filled with the surrounding skin (tiled inpaint, source formats kept);
- **open, relaxed hands instead of the scan's fused fists** (`seraphine_fix.py → apply_graft_hands`): the fists are cut at
  the wrist and replaced by the open hands of the game's own UAL heroine (`hero_female.glb → P_Arms`), scaled to her
  wrists, fingers slightly curled, thumb tucked, one subdivision level, skin-matched material `M_Seraphine_Hands`; the
  hand and finger vertices are skinned to the hand / finger bones, so the fingers now move in the clips.
  `KEEP_NECKLACE=1` / `KEEP_FISTS=1` build without these fixes.


**v8: re-posed and dressed in the game's mage style.** Head facing forward, arms down at her sides,
a straight stance (hips squared, both feet side by side and flat on their heels). **Face shape and bust are not modified**
(same geometry and skin texture; the head is only rotated as a rigid piece; only the iris colour was changed on request).

**Mage outfit** (`tools/art/mage_ref/seraphine_outfit.py`):
- the red-and-gold evening dress recoloured into a royal-blue robe with gold brocade (folds and print kept;
  face, hair, neck/necklace, hands and feet are masked out and never recoloured);
- bare legs -> matte dark leggings (base colour + roughness);
- amethyst (violet) irises instead of the grey ones (only the iris discs are repainted; pupils, highlights, lids and the rest of the face are untouched);
- added gear in one extra material (`M_Seraphine_Gear`, 2048 atlas): knee-high leather boots with straps and gold buckles,
  leather bracers, a wide belt with a gold buckle and a sapphire, a violet shoulder cape with a gold border and a pointed hem;
- boots, bracers and belt are inflated + solidified copies of the body surface, so they keep its skin weights and follow
  every clip; the cape copies the weights of the nearest back vertices.

Model: **"Lady Seraphine, elegant aristocrat"** by **XRProfXR** (https://sketchfab.com/pinckneyb),
https://sketchfab.com/3d-models/lady-seraphine-elegant-aristocrat-d168b630f4c2417d8b392ee37383cae3 ,
licensed **CC-BY-4.0** (http://creativecommons.org/licenses/by/4.0/).

**Changes made**:
- moved into the game character frame: rotated to face −Y, uniformly scaled ×0.948, feet on the floor;
- the four identical TEXCOORD sets merged into one; the four 65k-vertex glTF primitives joined into one mesh;
- 65-bone skeleton (bone names / hierarchy of the shared UAL hero rig) fitted to her scan pose, procedural skin weights
  (dress-aware; hard weights for the head, arms, hands and bare legs because the legs cross at the knees in the scan);
- **re-posed into a game rest pose** (`straighten()` in `seraphine_rig.py`, settings in `seraphine_joints.json → straighten`):
  - head turned from her over-the-shoulder look to the front (yaw 58°, roll 5.5°, 40 % on the neck);
  - arms brought from behind her back down to her sides; legs straightened, feet turned forward and both on the floor
    (her left leg is 5 % longer in bone length so both soles touch the ground once straight);
  - the scan was one fused surface, so the arms were glued to the back and dress: the skin "webs" between arms and back,
    the stretched triangles and loose shards are removed (≈13.4k faces) and the 208 resulting holes are closed with
    patches textured from the same material (skin on the arms, dress on the dress); the mesh is watertight again
    (0 boundary edges);
- square hips: the scan stands with the pelvis turned 20° (right hip forward); the pelvis is turned back and untwisted over spine_01/02, so the chest keeps its pose;
- both feet pitched the same way (they stood differently in the heels);
- 13 animation clips retargeted from the shared hero clips (arms now move);
- LOD1 / LOD2: decimated copies with downscaled copies of the original textures.
UVs, material and the 4K normal map are the original ones; the 8K base colour and the 4K metallic-roughness map are the
original files with only the robe / leggings texels changed. `NO_OUTFIT=1` builds the undressed v7 model.

Built by `tools/art/mage_ref/seraphine_rig.py` (Blender 5.0, ~4.5 min):
`LD_LIBRARY_PATH=… SERAPHINE_GLB=<lady_seraphine_elegant_aristocrat.glb> python3 tools/art/mage_ref/seraphine_rig.py`
(`STRAIGHT_ONLY=<out.blend>` stops after the re-pose for inspection).
Joint positions and pose settings: `seraphine_joints.json`; weights: `seraphine_weights.py` (numpy, testable outside Blender).

## Rig
- Skeleton: 65 bones (root → pelvis → spine_01..03 → neck_01 → Head, clavicles, arms, 5 fingers × 3, thighs, calves, feet, balls),
  rest pose = the straightened game pose.
- Clips: Idle, Walking_A, Running_A, Jump_Full_Short, Dodge_Forward, Spellcasting, Spellcast_Raise, Spellcast_Shoot,
  2H_Melee_Attack_Chop, Hit_A, Death_A, Cheer, Look_Around.
- Known limits: the scan never showed the inner arms, armpits and the back behind her clasped hands, so those areas
  are reconstructed patches — up close there are small texture seams in the armpits and a blurrier dress print on the
  upper back (original scan texture); the dress stretches on big leg motions (no cloth simulation); the grafted hands
  use a flat skin colour (no skin texture detail), the wrist seam is hidden under the bracers.

## Files
- `glb/mage_female_LOD0.glb` (58 MB), `glb/mage_female_LOD1.glb` (29 MB), `glb/mage_female_LOD2.glb` (11 MB).
- `glb/mage_staff_LOD{0,1,2}.glb` — the procedural staff from the earlier mage (built by `build.py`), unchanged.
- `textures/` — the staff/outfit textures of the procedural mage (`build.py`); not used by Seraphine.

## Counts
| LOD | mesh | tris | verts | material / draw calls | textures |
|---|---|---|---|---|---|
| LOD0 | Seraphine | 456 758 | 251 437 | material_0 + M_Seraphine_Gear + M_Seraphine_Hands, 3 | 8K / 4K / 4K + 2K gear atlas |
| LOD1 | Seraphine_LOD1 | 91 348 | 58 299 | 3 | 4K + 2K |
| LOD2 | Seraphine_LOD2 | 32 883 | 24 130 | 3 | 2K + 2K |

Texture VRAM (Godot VRAM-compressed, with mips), approx.: LOD0 ≈ 77 MB, LOD1 ≈ 43 MB, LOD2 ≈ 11 MB. Material is opaque, double-sided (as in the source).

## Godot 4.7.2 import check
All three LODs import without errors: `Skeleton3D` 65 bones, mesh skinned, `AnimationPlayer` with 13 clips, materials `material_0` (albedo/normal/metal-roughness), `M_Seraphine_Gear` and `M_Seraphine_Hands` (re-checked for v9).
50 animated instances: 6.87 / 6.86 / 6.86 ms CPU per frame (LOD0/1/2) vs 6.89 ms for the empty scene in the same headless run, i.e. the animation cost is within noise (GPU cost not measurable without a GPU).

## History (procedural mage v1–v5, replaced)
`build.py` still builds the procedural mage (outfit, staff, v5 head graft with `graft_head.py`, or `MAGE_HEAD=procedural`), but its body GLBs are no longer the delivered character.

### Reference pass (v4) — production references from the art director's samples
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

### v5 — head graft (rejected by the art director)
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
