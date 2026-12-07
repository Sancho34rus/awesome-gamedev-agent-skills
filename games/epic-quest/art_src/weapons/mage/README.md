# Mage weapons and off-hand items

Procedural models from `tools/art/mage_ref/mage_weapons.py` (Blender 5, < 1 s), made for the mage heroine
(Lisa mage outfits, `art_src/characters/hunter_female/mage/`), usable by any hero.

**Convention** (same as the KayKit hand items the game already uses): origin = grip point in the palm,
the shaft along **+Y** (glTF up), metres, real size.  Flat PBR materials (gold / silver / wood / leather) and
emissive crystals / runes; no textures.  In Godot attach them like the existing weapons
(`hero_model.gd` → `_hand_slot()` on `hand_r` / `hand_l`); the staves are 1.6–1.75 m long, so the in-game
`weapon_scale("staff")` (0.72, made for the chunky KayKit staff) should be 1.0 for these files.

| File | Name | Length | tris | Look |
|---|---|---|---|---|
| `staff_arcane.glb` | Посох арканы | 1.75 m | 5 884 | dark wood, violet grip, gold crescent cradling a floating amethyst, two satellite shards, star |
| `staff_fire.glb` | Посох пламени | 1.70 m | 5 304 | blackened iron with gold bands and a spike collar, four flame prongs around a glowing ember orb |
| `staff_frost.glb` | Посох инея | 1.80 m | 6 104 | silver shaft with a spiral ridge, blue grip, silver claw cup with a cluster of glowing ice crystals, ice tip |
| `staff_nature.glb` | Посох друида | 1.65 m | 5 148 | gnarled branch with a vine and leaves, three twigs caging a glowing emerald |
| `wand_star.glb` | Звёздная палочка | 0.45 m | 600 | pale wood, gold bands, glowing golden star with sparkles |
| `orb_arcane.glb` | Сфера арканы | 0.27 m | 2 556 | off-hand: violet orb in a three-claw gold holder with an orbit ring |
| `grimoire.glb` | Гримуар | 0.23 m | 940 | off-hand: violet leather spellbook, gold corners and clasp, glowing rune circle |

Suggested sets: arcane = staff_arcane + orb_arcane (or wand_star in the casting hand + grimoire),
fire = staff_fire, frost = staff_frost (+ orb), nature = staff_nature.
The shared UAL spell clips raise her **left** hand: an orb or wand there reads best when casting.
