# Lisa — mage outfits (4 looks on the rigged Vampire Hunter Lisa)

Base model: **"Vampire Hunter Lisa"** by **UFRE Studio** (https://sketchfab.com/ufrestudio), CC-BY-4.0 —
see `../README.md` (rig, clips, credit).  The outfits are built by `tools/art/mage_ref/lisa_mage.py`
(Blender 5, ~60 s for all four with LODs) from the rigged `hunter_female` scene.

Every outfit keeps her body, face, hair, the 65-bone UAL skeleton and the 13 clips, and adds
- **recoloured body texture**: the red cloth (cape, tabard), dark leather and metal plates get the outfit palette;
  face and hair texels are masked out and stay exactly as they were;
- **open mage overskirt** (v2, replaces the boxy three-panel robe): two skinned tails that wrap from the front
  hips around to the back.  The front stays open (her own tabard, legs and boots show) and the opening widens towards
  the hem; at the back a split runs down from the waist and widens to the hem, so the dark tip of her cape hangs
  between the tails.  High-low hem: above the knee at the front edges, ankle length at the back.  Snug at the hips,
  soft flare and folds towards the hem.  The waistband rides on the pelvis, lower down each tail follows its own
  thigh (66 %), so nothing stretches between the legs.  Painted texture: plain cloth with a dark lining band, thin
  gold / silver piping along the hem and all edges, an embroidered vine in the band and a small sigil low on each
  tail (emission);
- **headgear**: only the arcane look wears a hat (rigid on the `Head` bone); the other three show her hair —
  the v1 circlets / tiara / leaf crown were removed.

| Outfit | Palette | Headgear | Signature weapon |
|---|---|---|---|
| `arcane` — Архимаг арканы | violet, dark violet, gold | wizard hat with a gold band, star buckle, glowing tip | Посох арканы + Сфера арканы |
| `fire` — Пиромант | crimson, black, gold | — | Посох пламени |
| `frost` — Ледяная чародейка | ice blue, navy, silver | — | Посох инея |
| `nature` — Друид | green, brown, bronze | — | Посох друида |

The weapons are separate GLBs in `art_src/weapons/mage/` (any outfit can take any weapon).

## Files (per outfit `<k>` = arcane / fire / frost / nature)
`<k>/lisa_mage_<k>_LOD0.glb`, `_LOD1.glb`, `_LOD2.glb` — skinned, 65 bones, 13 clips.

| LOD | tris (arcane / fire / frost / nature) | size | textures |
|---|---|---|---|
| LOD0 | 64 008 / 61 308 / 61 308 / 61 308 | 6.7–7.1 MB | body 2048², robe 1024² + emission 1024² |
| LOD1 | 28 803 / 27 588 / 27 588 / 27 588 | 4.3–4.5 MB | 1024² / 512² |
| LOD2 | 11 521 / 11 034 / 11 034 / 11 034 | 3.1–3.2 MB | 512² / 256² |

Materials (draw calls): `M_LisaMage_<k>` (body), `M_LisaMage_<k>_robe` (emission embroidery); the arcane hat adds
`M_arcane_hat`, `M_arcane_trim`, `M_arcane_glow`: 2 surfaces per LOD (arcane 5).

## In the game (1.9)
`lisa_mage.py` with `GAME_OUT=<dir>` also writes the game copies to `assets/models/heroes/lisa/`:
`lisa_mage_<key>.glb` (LOD0 without clips, 2048 body / robe maps, robe normal map) and `lisa_anims.glb`
(armature only, **all 62 hero clips** retargeted onto Lisa's own rest pose by `lisa_rig.py` with `ALL_CLIPS=1`).
`scripts/player/hero_model.gd` uses them for female mages; see the game README.

The game copies are built with `SKIRT_BONES=1`: the tails are skinned to 8 spring-bone chains
(`skirt_<L|R><0..3>_<0..3>`, 32 extra bones, `_3` = unweighted tip) instead of the thighs, and the game simulates them.
Below the waist her cape (UV islands listed in `CAPE_ISLANDS`) is reskinned to the same chains as the tail cloth
right over it, blended from the original skinning between z 1.02 and 0.90.

## Known limits
- In these art_src LODs the overskirt is skinned to the thighs, not simulated: on big strides (run, jump, dodge) the
  tails swing rigidly with the thighs (the game copies use spring-bone chains instead);
  the cape can touch the inner edges of the back split.
- Body colours come from a colour-class recolour of the painted map: small painted highlights keep their source hue.

## Godot 4.7.2 import check
Checked headless with Godot 4.7.2 (`--import`, then a script that instantiates every GLB): all 19 files
(12 outfit LODs + 7 weapons) import with **0 errors**.

| File | Skeleton | Clips | Tris (Godot) | Surfaces |
|---|---|---|---|---|
| `lisa_mage_arcane_LOD0/1/2` | 65 bones, root `root` | 13, `Idle` 2.5 s / 28 tracks | 64 008 / 28 803 / 11 521 | 5 (body, robe, hat, trim, glow) |
| `lisa_mage_fire_LOD0/1/2` | 65 | 13 | 61 308 / 27 588 / 11 034 | 2 (body, robe) |
| `lisa_mage_frost_LOD0/1/2` | 65 | 13 | 61 308 / 27 588 / 11 034 | 2 |
| `lisa_mage_nature_LOD0/1/2` | 65 | 13 | 61 308 / 27 588 / 11 034 | 2 |
| weapons (`art_src/weapons/mage/`) | static | — | 600 … 6 104 | 3–5 flat PBR |

Clips: 2H_Melee_Attack_Chop, Cheer, Death_A, Dodge_Forward, Hit_A, Idle, Jump_Full_Short, Look_Around,
Running_A, Spellcast_Raise, Spellcast_Shoot, Spellcasting, Walking_A. All meshes are skinned (`skin=true`).
