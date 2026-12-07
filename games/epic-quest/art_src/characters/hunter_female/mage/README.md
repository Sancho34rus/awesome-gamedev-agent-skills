# Lisa — mage outfits (4 looks on the rigged Vampire Hunter Lisa)

Base model: **"Vampire Hunter Lisa"** by **UFRE Studio** (https://sketchfab.com/ufrestudio), CC-BY-4.0 —
see `../README.md` (rig, clips, credit).  The outfits are built by `tools/art/mage_ref/lisa_mage.py`
(Blender 5, ~60 s for all four with LODs) from the rigged `hunter_female` scene.

Every outfit keeps her body, face, hair, the 65-bone UAL skeleton and the 13 clips, and adds
- **recoloured body texture**: the red cloth (cape, tabard), dark leather and metal plates get the outfit palette;
  face and hair texels are masked out and stay exactly as they were;
- **mage robe**: three skinned panels (front / left / right) from the belt to the calves; the panels overlap at the
  belt and open into slits towards the hem so the legs can move; the belt rides on the pelvis, the side panels
  follow the thighs (60 %), the front panel follows both thighs (45 %); the cape stays on the back.
  Own painted texture (folds, gold / silver trims, sash, sigil) + an emission map with glowing runes;
- **headgear** rigidly on the `Head` bone, fitted to her hair volume.

| Outfit | Palette | Headgear | Signature weapon |
|---|---|---|---|
| `arcane` — Архимаг арканы | violet, dark violet, gold | wizard hat with a gold band, star buckle, glowing tip | Посох арканы + Сфера арканы |
| `fire` — Пиромант | crimson, black, gold | gold circlet with flame spikes and an ember gem | Посох пламени |
| `frost` — Ледяная чародейка | ice blue, navy, silver | silver tiara with glowing ice crystals | Посох инея |
| `nature` — Друид | green, brown, bronze | leaf crown with two little antlers and an emerald | Посох друида |

The weapons are separate GLBs in `art_src/weapons/mage/` (any outfit can take any weapon).

## Files (per outfit `<k>` = arcane / fire / frost / nature)
`<k>/lisa_mage_<k>_LOD0.glb`, `_LOD1.glb`, `_LOD2.glb` — skinned, 65 bones, 13 clips.

| LOD | tris (arcane / fire / frost / nature) | size | textures |
|---|---|---|---|
| LOD0 | 58 092 / 57 376 / 56 928 / 57 312 | 6.7–6.9 MB | body 2048², robe 1024² + emission 1024² |
| LOD1 | 26 141 / 25 818 / 25 616 / 25 790 | 4.3–4.4 MB | 1024² / 512² |
| LOD2 | 10 456 / 10 326 / 10 246 / 10 316 | 3.1 MB | 512² / 256² |

Materials (draw calls): `M_LisaMage_<k>` (body), `M_LisaMage_<k>_robe` (emission runes), headgear
`M_<k>_trim`, `M_<k>_glow` (emissive) and for the hat / crown `M_<k>_hat` or `M_<k>_leaf`, `_leaf2`, `_wood`:
4–6 surfaces per LOD.

## Known limits
- The robe is skinned, not simulated: on big strides (run, jump, dodge) the side panels swing with the thighs and
  the calves show through the slits; the cape can still clip into the robe at the back.
- Body colours come from a colour-class recolour of the painted map: small painted highlights keep their source hue.

## Godot 4.7.2 import check
Checked headless with Godot 4.7.2 (`--import`, then a script that instantiates every GLB): all 19 files
(12 outfit LODs + 7 weapons) import with **0 errors**.

| File | Skeleton | Clips | Tris (Godot) | Surfaces |
|---|---|---|---|---|
| `lisa_mage_arcane_LOD0/1/2` | 65 bones, root `root` | 13, `Idle` 2.5 s / 28 tracks | 58 092 / 26 141 / 10 456 | 5 (body, robe, hat, trim, glow) |
| `lisa_mage_fire_LOD0/1/2` | 65 | 13 | 57 376 / 25 818 / 10 326 | 4 (body, robe, trim, glow) |
| `lisa_mage_frost_LOD0/1/2` | 65 | 13 | 56 928 / 25 616 / 10 246 | 4 |
| `lisa_mage_nature_LOD0/1/2` | 65 | 13 | 57 312 / 25 790 / 10 316 | 7 (body, robe, trim, 2 leaf, wood, glow) |
| weapons (`art_src/weapons/mage/`) | static | — | 600 … 6 104 | 3–5 flat PBR |

Clips: 2H_Melee_Attack_Chop, Cheer, Death_A, Dodge_Forward, Hit_A, Idle, Jump_Full_Short, Look_Around,
Running_A, Spellcast_Raise, Spellcast_Shoot, Spellcasting, Walking_A. All meshes are skinned (`skin=true`).
