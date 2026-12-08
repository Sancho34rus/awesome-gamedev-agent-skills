# Epic Quest — Путь героя

A 3D fantasy action-RPG made with **Godot 4.7** with the skills in this repository.
The UI is in Russian. It has twelve regions from level 1 to 300 joined by a
waystone teleport network: **Emerald Meadows** (levels 1–6) with the town of
**Dubrava** (Дубрава), the **Enchanted Forest** (Зачарованный лес, 5–12), the
**Desert of the Sun** (Пустыня Солнца, 12–25), the **Ice Mountains** (Ледяные
горы, 25–38), the **Burning Hell** (Пылающий Ад, 38–50), the **Sky Kingdom**
(Небесное королевство, 50–60), the **Chaos Abyss** (Бездна Хаоса, 60–70), the
**Twilight Marsh** (Сумрачные топи, 70–100), the **Crystal Peaks** (Хрустальные
пики, 100–140), the **Great Necropolis** (Великий Некрополь, 140–190), the
**Astral Wastes** (Астральные пустоши, 190–240) and the **Throne of Eternity**
(Престол Вечности, 240–300). The hero levels up to **300**. It contains 6
classes with seven skills each, 44 quests, 76 monsters, twelve bosses, 350
items in ten gear ranks, loot with rarities and sets, crafting, a stash, a
four-branch talent tree, twenty farm dungeons (up to level 300), hour-long
blessings, and saving.

## Heroes (1.8)

Heroes and townsfolk use the same skinned adult model per gender
(`assets/models/heroes/hero_{female,male}.glb`, 62 clips in
`hero_anims_*.glb`), drawn by `assets/shaders/hero_skin.gdshader` and
assembled by `scripts/player/hero_model.gd`: outfit set and colours per class,
equipped armour tints, KayKit helmets, hats and weapons fitted to the adult
head and hands. The character creator has four tabs (look, face, hair, outfit),
three race presets, 6 hairstyles per gender, eye / hair / skin / lip colours,
glowing eyes, make-up, brows, ears, beards, face paint, height, body,
accessories, a helmet toggle, undo (30 steps) and a close-up camera.

The art pipeline lives in `tools/art/` (Blender `bpy` in Python, no GPU):

| Script | Does |
|---|---|
| `hero_textures.py` | Paints skin, face, make-up, eye and outfit mask textures |
| `build_heroes.py models\|anims` | Builds the hero GLBs from the CC0 Quaternius outfits and retargets UAL clips with a posture fix |
| `hero_export.tscn -- --out=DIR --set=…` | Dumps posed heroes from the game (`lineup`, `lineup_f`, `lineup_m`, `faces`, `helmets`) |
| `render_heroes.py DIR OUT VIEW [i]` | Cycles render: `lineup`, `portrait`, `bust` (UI portraits), `art` (class art), `game`, `single` |

### Lisa, the mage heroine (1.9)

Female mages use Lisa (`assets/models/heroes/lisa/lisa_mage_<fire|nature|frost|arcane>.glb`,
picked by the creator's outfit palette) instead of the modular hero; `appearance["lisa"] = false`
(toggle on the outfit tab) switches back. Her rig rests in an A-pose, so all 62 hero clips are
re-retargeted onto her own skeleton (`lisa_anims.glb`, `tools/art/mage_ref/lisa_rig.py ALL_CLIPS=1`
then `lisa_mage.py GAME_OUT=…`). Hand / head slots use `HeroModel.LISA_REST_EQ` (T-pose equivalent
rest bases, measured constant over every clip) so props sit exactly like on the T-posed rig. Staves,
wand and grimoire come from `assets/models/weapons/mage/` (element = item damage type, else her outfit).
Her overskirt is cloth-like: each of the two tails carries 4 spring-bone chains (`lisa_mage.py SKIRT_BONES=1`)
simulated by `scripts/player/skirt_physics.gd` (`SpringBoneSimulator3D`, inertia relative to the skeleton,
capsules on thighs / shins and a hip sphere), so the tails swing, trail and are pushed aside by the legs. Her cape is tucked under the
tails: below the waist it is skinned to the same chains as the tail cloth over it (`cape_follow`), so it moves
with them and never pokes through.
`tools/skirt_probe.tscn` reports leg clearance / swing per clip and dumps CPU-skinned OBJ frames.

### Valkyrie, the knight heroine (1.11)

Female knights use the Valkyrie ("Crimson Herald", CC-BY junaid41; `assets/models/heroes/valkyrie/valkyrie.glb`
+ `valkyrie_anims.glb`, 63 clips). `HeroModel.HEROINE_CLASSES` maps classes to heroines (`mage → lisa`,
`knight → valk`); the same `appearance["lisa"]` toggle switches any heroine off, and `HeroModel.heroine_of()`
decides per look / class. The source mesh is unrigged: `tools/art/mage_ref/valk_rig.py` fits the UAL
skeleton to `valk_joints.json`, skins it with a heat-diffusion solve on a voxel proxy (Blender's bone heat
fails on this mesh; face / eyes rigid on the head, small islands rigid, skirt share moved to the pelvis),
retargets all hero clips and exports. Her cloak hangs on 6 spring chains (`skirt_{L,R}{0..2}_{0..3}`,
parented to `spine_02`, `CAPE_BONES=1`); `SkirtPhysics` detects a cape (chains not parented to the pelvis),
uses softer settings and adds seat / lower-back / shoulder-blade spheres. The rest bases are identical to
Lisa's, so props reuse `LISA_REST_EQ` (`tools/rest_eq_probe.gd` measures them). `tools/cape_probe.gd`
prints chain-tip swing and spine clearance for a clip while the hero runs forward.

### Demon Queen, the assassin heroine (1.12)

Female assassins use the Demon Queen ("Dark Fantasy Demon Queen", CC-BY ItsKrish7;
`assets/models/heroes/demon/demon.glb` + `demon_anims.glb`), kept at the full source detail (~846k
triangles, one 2K texture; Godot's import LODs handle distance). The source is a single fused shell
(body, overskirt, wings, tail and horns welded together), so `tools/art/mage_ref/demon_rig.py` fits the
UAL skeleton plus wing / tail / overskirt chains (`demon_joints.json`), solves heat weights on a voxel
proxy and then enforces geometric regions (overskirt by a smoothed colour mask outside the legs, tail tube,
arm and leg reaches, rigid head, hip hand-over to the pelvis). Thin "web" triangles that only joined
separately moving parts (hands to hips, overskirt to thighs, wing to tail; ~1.6 % of faces) are removed so
they cannot stretch into sheets. The overskirt's 8 chains (`skirt_{L,R}{0..3}`, parented to the pelvis) run
in `SkirtPhysics`; `scripts/player/wing_flap.gd` (`WingFlap`, a `SkeletonModifier3D`) beats the rigid
wings — slow breathing at rest, faster while the hips move — and sways the 9-bone tail.
Preview: `previews/demon/demon_queen_v1.jpg` (front, three-quarter, back, running).

### Spell visuals (1.10)

`scripts/combat/spell_fx.gd` (`SpellFx`) builds element-specific spell effects on top of `Vfx`:
fire orbs (`assets/shaders/fx_fire.gdshader`, scrolling 3D fbm flame shells + flickering light) with
flame / smoke / ember trails, explosions that swell and burn away and leave a scorch mark, meteors
(rock + fire shell + long tail, debris and crater on impact — also used by boss meteors), the frost nova as
rings of glassy crystals (`fx_ice.gdshader`) with cold mist, branching re-striking lightning with light
flashes, a blink implosion → streak → arrival burst, arcane rune orbs and nature thorn bolts.
`Projectile` asks `SpellFx.build_projectile` / `projectile_impact` first; world-space trails detach and
fade out when a projectile dies. Lisa's basic / heavy bolts follow her staff's element (else her outfit):
`HeroModel.spell_element()` → `SpellFx.element_visual(&"arcane_bolt", "frost") == &"bolt_frost"`.
Lights are skipped on the lowest preset and particle counts follow `Settings.particle_density`.
Worlds with water get low height fog over it (`fog_height = water_level + 1.3`).
`systems_test.gd -- --only=spells` checks bodies, spawning, clean-up and every mage skill.

## World

**1.9:** the meadows grew from 340 to 460 m with a frontier ring (troll ford, bone barrow, storm pass,
nomad camp, plague hollow, crystal ridge; levels 6–8, named elites, golden chests, 4 waystones); every
wild region is 25 % wider (`WildRegion.WILD_GROWTH`) with stronger packs in the new outer ring.
Terrain uses tiling detail sets (`assets/textures/terrain/`, generated by `tools/art/terrain_textures.py`:
albedo + packed normal / height / cavity, two-scale anti-tiling, triplanar cliffs, height-aware blends).
**Rifts** (`scripts/world/rift_event.gd`): every 3–5 minutes a tear opens near a monster pack (beacon +
map marker); three empowered waves and a rare guardian, then rare / epic loot, gold and XP.

- **Emerald Meadows**: the village, the orc camp, the crypt, the arena of the
  Dragon Lord, the wolf thicket, the bandit ford of Чёрный Клык, the misty
  swamp, the old graveyard and the northern outpost. About 35 monster packs.
- **Enchanted Forest**: a dark blue-green forest with the rangers' camp
  (quests from Лесничая Велена, a trader, a druid who blesses, a stash), the
  glowing mushroom glade, the overgrown elven ruins, the smugglers' hideout,
  the wolf rocks and the poisoned marsh where **Мрачнокрыл** nests.
- **Desert of the Sun** (12–25): the oasis camp, jackal dunes, the nomad camp,
  the caravan graveyard, the pharaoh's tomb, the sun obelisks and the temple of
  the **Песчаный Колосс**. Jackals, mummies, tomb priests, nomads and dune
  slimes.
- **Ice Mountains** (25–38): the Северный Клык outpost, the wolf pass, the
  frozen lake, the warlocks' abbey, the barrow of the dead, the troll lair and
  the throne of the **Ледяной Великан**.
- **Burning Hell** (38–50): the Последний оплот camp, the ash wastes, lava
  lakes, titan bones, the executioners' citadel, the ash altars and the flame
  throne of the **Владыка Пепла**.
- **Sky Kingdom** (50–60): the Небесная гавань camp above the clouds, storm
  cliffs, the cloud lake, golden ruins, the guardians' bastion, the star
  observatory and the Star Temple of the **Падший бог Этерии**. Cloud wolves,
  storm wisps, sky guardians, star mages and fallen seraphs.
- **Chaos Abyss** (60–70): the rift camp, the void wastes, poison pools, the
  broken spire, the void fortress, the chaos altars and the Heart of the Abyss
  where the **Пожиратель Миров** wakes. Void hounds, chaos slimes, void
  knights, chaos warlocks and abyss brutes.
- **Update 1.7 regions** (generated by `tools/gen/regions8.py`, same proven
  layout as the abyss, with zone levels mapped onto each region's range):
  - **Twilight Marsh** (70–100): Деревня на сваях, rot bog, misty pools, the
    sunken temple, the troll lair, the witch circle and the Heart of the Marsh
    of the **Праматерь гидр**.
  - **Crystal Peaks** (100–140): Застава искателей, shard fields, the mirror
    lake, prism ruins, the golem forge, the singing spires and the Dragon's
    Crown of the **Хрустальный дракон**.
  - **Great Necropolis** (140–190): Последняя часовня, bone fields, plague
    pools, the mausoleum row, the death citadel, the lich obelisks and the
    Throne of Bones of the **Дракон-лич**.
  - **Astral Wastes** (190–240): Звёздный приют, comet craters, the nebula lake,
    the stargazers' ruins, the titan vault, the astral gates and the
    Leviathan's Reach of the **Звёздный левиафан**.
  - **Throne of Eternity** (240–300): Врата Вечности, the golden steppe, the
    pools of time, the hall of ages, the titan sanctum, the time spires and the
    summit of the **Дракон Вечности**.
  Each has five monsters of its own (a pack beast, a slime, a knight, a brute
  and a caster) and 20 packs. Zones rise in level from the camp to the boss;
  the map and the zone banner show the levels («ур. 140–150»).
- Each new region has a camp with five NPCs (quest giver, gear trader,
  smith, alchemist, priest with blessings), a stash, the dungeon gate, seven
  waystones, 18–20 monster packs and a chain of three quests ending with its boss.
- **Bosses** have 80% more health and hit 45% harder than ordinary monsters of
  their level; their guards and summons are ordinary monsters.
- **Waystones** (◆ on the map): walking up to one attunes it. Using it, or the
  "Телепорт" button on the world map, opens the travel window: any attuned
  stone in any open region. The hub stone of every open region is always
  available. Travel is blocked in combat. A region opens at its minimum level
  or after the previous region's boss is defeated.
- **Farm dungeons** (Подземелья): the gates by the south road of Dubrava, or
  the "Подземелья для прокачки…" button in the teleport window, list twenty
  tiers: I Затопленные катакомбы (from level 1), II Склеп костей (3),
  III Волчьи норы (5), IV Казармы налётчиков (7), V Чертог теней (10),
  VI Бездна (14), VII Песчаные гробницы (20), VIII Ледяные копи (25),
  IX Чертоги троллей (31), X Огненные недра (37), XI Бездна Пепла (44),
  XII Небесная цитадель (50), XIII Разлом Хаоса (60), XIV Чертог вечности (70)
  XV Престол богов (85), XVI Гнилые затоны (100), XVII Хрустальные копи (130),
  XVIII Склепы Некрополя (165), XIX Звёздная бездна (205) and XX Сердце
  Вечности (250, monsters up to level 300). Gates stand in Dubrava
  and in every region camp. Each tier is a closed round hall. Monsters of the tier's
  levels walk out of four gates straight to the hero and come back 2.5–3 s
  after they die, so you can stand in the middle with auto-battle on and level
  up. In the hall, auto-battle holds its spot: it fights what comes within 7 m
  (or what shoots at you) instead of running to the gates. The exit portal
  shows kills and XP for the visit. The save always keeps the spot outside, so
  loading starts by the gates. Falling in a dungeon brings you back outside.
- **Talents** (Пассивные tab): each class has three branches of five rows.
  Rows 1–3 come from the class data; row 4, the branch master (5 ranks),
  needs 9 points in the branch, and row 5, the branch peak (3 ranks, usually
  boosting the class ultimate), needs 12. The fourth branch, **Мастерство**,
  is shared by all classes and opens at level 40: power, toughness, life and
  fortune, 15 ranks each. 117 ranks in total for the 99 points a level-100
  hero earns, so a point always has a place to go.
- **Gear ranks**: thirty base items (weapons for every class, shields, tomes,
  armour, rings, amulets) also come in ranks II Закалённый (item level 18),
  III Рунный (32), IV Драконий (46), V Небесный (62) and VI Божественный (80),
  with stronger stats, their own colour and the rank in the tooltip. Drops
  favour gear near the monster's level; the workshop shows ranks up to ten
  levels ahead and crafts them from their required level.
- **Two hands**: bows, crossbows and greatweapons take both hands. Mages and
  druids hold a staff in one hand, so a tome, totem or shield fits the other.
- **Blessings**: the priestess Агния in Dubrava and the druid Ольха in the
  forest sell five buffs that last one hour (power, protection, speed, wisdom,
  fortune). All five together cost 20% less. The time left is saved.

## Run

```sh
godot --path games/epic-quest            # play (desktop)
godot --path games/epic-quest --editor   # open in the editor
```

On a fresh checkout, import the assets once with `godot --headless --path . --import`.
All models, sounds and fonts are committed, so no download is needed.
`tools/fetch_assets.py` re-creates them from the original CC0 sources.

## Controls

| Action | Keyboard / mouse | Gamepad (Xbox layout) | Touch |
|---|---|---|---|
| Move | WASD or left click on the ground | left stick | left joystick |
| Camera | hold RMB and drag, wheel to zoom | right stick | drag |
| Attack a monster | left click on it, or J | X | buttons |
| Heavy attack | K | Y | button |
| Talk, pick up, open | left click on the NPC / loot / object, or E | D-pad up | button / tap |
| Skills 1–4, ultimate | 1–4, R | LB, RB, LT, RT, right stick click | skill buttons |
| Dodge, jump | Shift, Space | B, A | buttons |
| Next target | Tab | D-pad right | button |
| Potions HP / MP | Q / F | D-pad down / D-pad left | buttons |
| Auto-battle on/off | H | left stick click | tap the big attack button (hold = attack) |
| Inventory, skills, quests, map, hero | I, N, L, M, C | Back (inventory) | top bar |
| Menu / close window | Esc | Start / B | ☰ / Back |

Windows (bag, hero, skills, map, shops, menu) do not pause the game: the hero
keeps fighting behind them. Auto-battle goes on hunting, a clicked attack
order goes on, and without either the hero keeps hitting the target he was
fighting while it is in reach. Dying closes the window. Settings →
Дополнительно → "Пауза при открытом окне" brings back the pause. On phones
the game always pauses when the app goes to the background.

**Mouse controls work like Lineage 2** (the default on PC): the cursor stays
free. A left click on the ground walks the hero there and shows a green ring.
A left click on a monster targets it, runs up and keeps attacking until it
dies. A left click on an NPC, a loot bag, a chest or a waystone walks up and
uses it. The cursor turns into a hand over things you can click. Holding the
right button turns the camera. A key press or a dodge cancels the order.
Settings → Управление → "Режим управления" switches to the action scheme:
the mouse is captured, LMB attacks and RMB does the heavy attack.

Every keyboard key above can be rebound in Settings → "Клавиши". If the new key
is already taken, the two actions swap keys. Esc, Alt (frees the cursor in the
action scheme) and the mouse buttons are fixed. Windows are operated with the mouse or touch; the
gamepad covers combat, pause and closing windows.

## Auto-hunt, auto-loot and trading

- **Auto-battle** (H, L3, a tap on the big attack button, also in the skills window): the hero
  looks for monsters near the place where it was turned on, walks to them,
  fights, drinks potions when low and comes back when the area is clear.
  Moving with the stick or keys takes over at once, and the hunting spot moves
  with you. It turns off when the hero dies and is off after loading a save.
- **Per-skill "Авто" switches** in the skills window choose which skills
  auto-battle may cast. By default every skill and buff is on and they are used
  in turn; the ultimate is used on bosses, elites or groups of 3+. The choice is saved.
- **Auto-loot** (Settings → "Автоподбор предметов"): drops within 25 m fly into
  the bag after a kill. With a full bag, items stay on the ground with a
  warning. Items you dropped yourself are not picked up again.
  "Подбирать снаряжение" sets the lowest gear quality to pick up: all (grey),
  green, blue or purple. Gold, materials and potions are always picked up, and
  lower gear can still be taken by hand.
- **Bag** holds 120 items and the storage 160.
- **Workshop** ("Мастерская" button in the bag, or "Разобрать" on a selected
  item) has three tabs:
  - *Разбор*: tick several items and dismantle them into materials.
  - *Создание*: choose the item and its quality, then craft it at the hero's
    level. The list can show only the hero's class.
  - *Профессии*: learn Оружейник (weapons), Бронник (armour and shields) and
    Ювелир (rings, amulets, tomes, totems) for 50 gold each.

  Crafting and dismantling give profession XP, up to level 10. The level sets
  the best quality you can craft: green from level 1, blue from 3, purple from
  5, orange from 8. Each level adds 2% to crafted stats and gives more
  materials when dismantling. Rules: `scripts/inventory/crafting.gd`.
- **Every gear tooltip** says which classes can use it ("Для классов"), with
  your class highlighted and a red warning if you cannot wear it.
- **Town signposts** mark the forge, the shop, the alchemist and the storage.
  They also show on the minimap and the world map.
- **Merchants** sell single items, "Продать хлам" (all grey gear) and
  "Продать ненужное": gear worse than what is worn or unusable by the class.
  Legendary, set and upgraded items are always kept. Sold items can be bought back.
  In the Sell tab and in the forge's salvage tab, tap items to tick several
  and sell or salvage them at once.
- **Loot** favours gear the hero's class can use (55% of equipment drops).
  40% of those drops are a weapon for the class. If 5 equipment drops in a row
  bring none, the next one is guaranteed to be a weapon. Before this, druids
  found staves and wands in only about 15% of drops: their two weapon types
  were outnumbered by armour pieces about five to one. Now it is about 35%.
  There are also three druid-only weapons (Жезл шипов рощи, Посох древнего
  дуба, Посох лунной рощи), a druid totem and a druid shield (Щит из коры
  древня). Druids wear shields and totems with a wand; staves take both hands.
  Every weapon's tooltip says which classes can use it.
- **Exported builds keep text resources as text**
  (`editor/export/convert_text_resources_to_binary=false`). The Godot 4.7
  binary conversion dropped every PackedStringArray in exports: classes lost
  their weapon lists (tooltips said "Для классов: никому", nobody could equip
  new weapons, druids never got weapon drops), their starting items, talent
  branch names and attack combos, and gear lost its class locks and looks. The
  editor and the tests never saw it. Now `EpicQuest --headless -- --self-check`
  runs `DataCheck` on the loaded data and exits with code 1 on any problem; CI
  runs it on the exported Linux build.
- **Monsters** have 30% more health and deal 20% more damage than their data
  says, and give 15% more experience.
- **Update 1.7.**
  - **Level 300 and ranks VII–X**: Древний (110), Астральный (150),
    Первородный (200), Вечный (260), each with its own finish on the hero
    (light flowing along the runes, an astral haze, a breathing rim,
    colour-shifting runes). Rank
    items keep growing on the straight line of their base item
    (`LootGenerator.level_scale`), so a newer rank always beats an older one
    dropped at the same level. Monsters past level 70 get
    `Enemy.high_level_mult` / `high_level_dmg_mult` more HP and even more damage (HP ×1.92, damage ×3.76 at 300) so fights stay short but dangerous.
  - **Two more skills per class** (keys 5 and 6; on phones an outer row above
    the skill arc), one of them a buff of percentage stats so it stays useful
    at any level. The druid gets «Дух дикой природы».
  - **Auto-battle on the big attack button**: a short tap or click toggles it,
    holding attacks.
  - **Auto-loot by rarity**: everything, green, blue, purple, gold or red only.
  - **Graphics**: living grass (`GrassField`: MultiMesh tufts in 12 m patches
    around the hero, only on meadow ground, wind, parting around the hero,
    shrinking out with distance), butterflies, fireflies and light motes
    (`AmbientLife`), drifting cloud shadows and glittering sand, snow and
    crystal in the terrain shader, and a soft vignette under the HUD.
  - **Readable loot piles and calm gear finish**: `LootDrop.rank_all` shares
    a budget among the drops every 0.25 s — name plates for the 6 most
    valuable drops within 10 m, thin light pillars (blue and up, kept under
    the bloom threshold) for 6, lamps for 3. Equipment the auto-pickup filter
    skips does not glow and fades out after 60 s; the pile is capped at 60.
    Floating numbers are capped at 12 (`Vfx.MAX_NUMBERS`), repeated pickups
    merge into one «×N» feed row. The rank finish in `hero_part.gdshader`
    uses smooth anti-aliased rune bands, a soft rank-coloured rim and low
    emission instead of per-cell sparks; fine surface noise on heroes and
    monsters fades out before it gets smaller than a pixel.
- **Painted icons (update 1.6).** All 69 item, skill, talent and bestiary
  icons are painted by `tools/gen/icons.py` into `assets/icons/items/`. Each
  shape gets a height field (round, ridge or plate bevel), surface detail
  (wood grain, brushed steel, leather, weave, stone), one key light with
  specular, a sky/ground reflection on metal, an outline and cast shadows.
  It renders at 4× and downsamples. Parts flagged as tinted go to a grey
  `<id>_t.png` layer that the game multiplies by the item colour: a red cloak
  and a blue cloak share one icon. The slot backdrop is a radial glow in the
  rarity colour. Legendary items get corner sparks. Rank II–VI gear shows a
  rank gem with its numeral. Any id without a PNG falls back to the vector
  `IconPainter`.
- **Baked ambient occlusion.** The import scripts (`tools/import/`) bake AO
  into the vertex colours of heroes, monsters and weapons: 14 rays per vertex
  through a 64³ voxel grid of the model. Body parts occlude everything.
  Accessories the game may hide (hats, weapons, mugs) only shade themselves.
- **Creature materials.** Monsters use `assets/shaders/creature.gdshader`,
  which picks a material per surface:
  - fur for wolves (strands, dark tips, light belly);
  - scales for dragons (cells, glossy plates, pale belly, grazing sheen);
  - glossy gel for slimes (inner glow, drifting bubbles);
  - mottled hide for orcs;
  - cracked bone for skeletons;
  - brushed steel, gold, wood and leather for their gear.

  Elite and boss eyes glow in the tier colour. On the Low preset the
  procedural detail is switched off.
- **Rank finish on the hero.** Rank II gear is engraved. Rank III has glowing
  runes, IV ember veins, V twinkling sparks and VI gold filigree with a slow
  sheen. The finish shows on armour, on the weapon in hand and on rank gear
  lying on the ground.
- **Bestiary.** Open it from Меню → «Бестиарий». Every kill is counted per
  monster. Kills of one family give lore ranks: Охотник at 20, Следопыт at 75,
  Истребитель at 250 and Гроза рода at 800. Each rank gives +3% damage
  against that family, −3% damage taken from it, and a one-time gold reward.
  Undefeated monsters show as "???". Kills are saved. Rules:
  `scripts/progression/bestiary.gd`.
- **Что нового.** The main menu and the pause menu open the notes for the
  current update. The main menu button has a red dot until you read them.
- **HUD** follows `docs/ui_reference/hud.png`: a round portrait with the level
  badge and HP/MP pills top left, the quest card under it, round menu buttons
  (Умения, Инвентарь, Персонаж, Настройки) left of the round minimap with the
  location name, Задания / Карта / Меню and gold under the map. Settings →
  "Здоровье и мана" moves the HP/MP panel to the top centre or to the right.
  Blessings and other buffs are small round icons with the minutes left under
  the HP bar (the name is in the tooltip). On PC the action wheel has only the
  attack button and skills 1–4; the potions (Q, F) sit in a row at the bottom,
  and auto-battle (H), target (Tab), jump, dodge, the ultimate (R) and the
  heavy attack (RMB) are on keys. Phones keep every button.
- **Bag.** Compact cells (about 84 px, 92 px on phones). Potions and other
  consumables stack up to 9999, so all health potions share one cell; old
  saves merge their split stacks. Selecting a piece of gear shows "Если надеть:"
  with the stat change; equipping shows what was taken off and put on and the
  +/− for each stat next to the character.
- **Menus** follow the reference screens in `docs/ui_reference/`: violet glass
  windows with a navigation column (Персонаж, Инвентарь, Умения, Задания,
  Карта, Настройки). The character screen shows the painted hero (or the live
  3D model) on a rune circle between the gear slots, with key stats, filters
  and a large bag grid. Умения has Активные (skill tree with details:
  damage, radius, cooldown, cost), Пассивные (talent tree with "Изучить") and
  Особые (auto-battle switches). Настройки has categories, sliders with
  percentages, difficulty, autosave and vibration options.

## Layout

| Path | Contents |
|---|---|
| `scripts/autoload/` | EventBus, Settings, GameDB, GameState, Quests, SaveManager, Audio, SceneRouter |
| `scripts/data/` | Resource classes: items, classes, skills, talents, monsters, quests, regions, recipes |
| `resources/` | 384 generated `.tres` data files (`tools/generate_data.gd`, `tools/generate_classes.gd`, the Python generators in `tools/gen/`: rank gear, monsters, loot tables, quests) |
| `scripts/data/talent_extra.gd` | Talent rows 4–5 of every class branch and the shared Мастерство branch, added when GameDB loads |
| `tools/import/` | Import scripts: smooth hero and monster models (Loop subdivision), bake vertex AO into them and into weapons |
| `tools/gen/icons.py`, `tools/gen/icon_engine.py` | Offline painter for the item / skill icons (numpy, pillow, scipy) |
| `scripts/player/`, `scripts/combat/` | Hero controller, modular hero model, camera, skills, VFX, projectiles |
| `scripts/enemies/` | Enemy AI and the multi-phase boss |
| `scripts/world/` | Procedural terrain, vegetation, the Emerald Meadows layout, NPCs, chests, spawners |
| `scripts/ui/` | Theme, HUD, minimap, touch controls, all windows (`windows/`) |
| `scripts/main/` | Main menu with a 3D backdrop, character creator |
| `assets/` | CC0 models, sounds, OFL fonts, shaders, rendered class portraits and art (see `CREDITS.md`) |
| `tools/art/` | Hero texture, model, animation and render pipeline |

## Tests

```sh
godot --headless --path . --import                                   # once, on a fresh checkout
godot --headless --path . --script res://tools/smoke_test.gd         # desktop playthrough
godot --headless --path . --script res://tools/smoke_test.gd -- --mobile-ui   # phone UI (20:9, touch)
godot --headless --path . --script res://tools/systems_test.gd       # every class, item, quest, recipe (~2.5 min)
godot --headless --path . --script res://tools/systems_test.gd -- --only=soak   # one section
godot --headless --path . --script res://tools/perf_probe.gd -- 1    # scene cost at a quality preset (0-3)
```

`smoke_test.gd` plays the whole slice through the real scenes and buttons, like
a player would. It runs 183 checks on desktop and 188 on mobile:

- **Main menu.** The menu without a save. Every setting, which must apply live
  and persist. The "About" screen with its licenses.
- **Character creator.** All six classes, each of which must look different, plus
  the appearance options.
- **World.** Movement and jumping with real key presses. Every window, which must
  fit on screen even at 125% UI scale.
- **Economy.** Quests through dialogue, buying, and upgrading at the forge.
- **Equipment.** Equipping armour, which must change the 3D model; two-handed
  weapons; and stats.
- **Combat.** Kills, XP, loot, levelling, skills, cooldowns and potions.
- **Boss.** The dragon's three phases, the victory window and "Take all".
- **Touch and death.** Touch controls, death and respawn.
- **Save loop.** Pause, main menu, the overwrite prompt, Continue, and the
  save/load round-trip (position, boss state).

It uses its own save and settings files, so it never touches a player's real save.
`--mobile-ui` makes a desktop build behave like a phone: touch HUD from the
start, the Android back button, pause when the app goes to the background, no
"Quit" button, and a larger UI scale.

`systems_test.gd` goes wide where the smoke test goes deep. It runs 757 checks,
and **any engine or script error logged during the run is a failure**:

- **Fonts and icons.** Every non-ASCII character in the scripts, data and credits
  must exist in the bundled fonts, so no "tofu" boxes appear on devices without
  system fonts. Every icon id must be drawn by `IconPainter` and have a
  painted texture.
- **Items.** Every item at every rarity needs a name, a tooltip, a price and a 3D
  model, and must fit on the hero model.
- **Classes.** Each of the six classes casts all seven skills twice next to real
  monsters, then attacks with real key presses.
- **Quests.** The whole meadow chain (q01–q11), through the NPC dialogue buttons.
- **Farm dungeons.** Tier data, the gates in Dubrava, level locks, a closed
  hall, monsters that walk to a standing hero, auto-battle that holds its spot
  while kills, XP and fast respawns pile up, the save made inside, the map, the
  exit, the teleport button, tier VI levels and falling in a dungeon.
- **Regions 12–300.** Region data and level ranges, every monster's model, loot
  and summons, boss multipliers against ordinary monsters, dungeon tiers up to
  level 300, then travel to the desert, the ice mountains, hell, the sky
  kingdom, the chaos abyss and the five regions of update 1.7: arrival, waystones,
  camp NPCs and services, the dungeon gate, monster packs and levels, the boss
  arena, the map, and each region's three quests through the dialogues.
- **This round's UI.** Hidden PC buttons (keys still work), potions in a row
  at the bottom, buff icons, potion stacks and old-save merging, the equip
  preview and the taken off / put on card, compact bag cells.
- **Travel.** Waystone placement, attuning, the teleport window, travel to the
  forest and back, the forest's NPCs, monsters, blessings and quests q12–q14,
  and the region in the save.
- **Talents.** Every talent is ranked, then reset for gold. Every class has
  four branches and at least 299 ranks; the branch peak waits for 12 points,
  mastery for level 40, and a level-100 hero spends all 99 points.
- **Graphics round.** A druid wears a staff and a shield together, a
  greatsword still blocks the off-hand, rank gear and its tooltip, the
  smoothed wolf and hero meshes (skin weights kept), contact shadows and the
  rim-lit monster material, a dropped sword showing as a sword with a rarity
  outline and a camera-facing ray, and MSAA with fine LOD on the phone preset.
- **Art update.** Baked AO in hero, monster and weapon vertex colours, with
  materials that use it. The creature and hero shaders compile. Each surface
  gets the right material: fur, scales, gel, hide, steel, gold, bone. Monsters
  in the world wear the creature material with a per-mesh pattern scale.
  Elite eyes glow. The Low preset is flat. A rank III sword carries runes in
  the hero's hand and on the ground, while a rank I one stays plain. Bestiary checks: ranks, gold rewards, the damage bonus,
  the save round trip, a real kill recorded, the window from the pause menu
  with family pages and cards, and «Что нового».
- **Trade and crafting.** Sell, buy back, "sell all junk", buy, salvage, every
  forge and alchemy recipe, and the stash.
- **World.** All three chests, including the locked one, and every area.
- **Soak.** A 25-second fight against live monster AI at the orc camp.
- **Presets.** The collision layout of the playable world must be identical on
  the Low and Ultra presets.
- **Keys.** Rebinding with real key presses, Esc to cancel, reserved keys, key
  swaps, HUD hints, saving, the new key working in game, reset; gamepad skills,
  Start and B.
- **Workshop and professions.** Bag and storage size, class lines in tooltips,
  druid weapon share and the guarantee, dismantling from the bag and in the
  workshop, learning all three professions, crafting a staff and an armour
  piece, quality caps by level, professions in the save, the pickup filter
  in play and in the settings.
- **Mouse controls.** A real click on the ground walks the hero there, a key
  press cancels it, a click on a monster attacks it, a click on the merchant
  opens his window, a right-button drag turns the camera, and the action
  scheme gets the mouse attack back.
- **Saves.** Truncated, empty, non-JSON, wrongly typed, unknown-class and
  future-version saves must load safely or be rejected, and the main menu must
  still open.

Both tests end by leaving the world and checking that **no orphan nodes** are
left behind.

`--only=` takes one or more (comma-separated) of: fonts, items, classes,
quests, talents, trade, chests, soak, presets, keys, saves, auto, detour,
travel, regions, round, farm, craft, mouse, gfx, art.

## Export

`export_presets.cfg` has presets for Linux, Windows (both with the `.pck`
embedded) and Android (arm64). With the 4.7 export templates installed:

```sh
godot --headless --path . --export-release "Linux" build/linux/EpicQuest.x86_64
godot --headless --path . --export-release "Windows" build/windows/EpicQuest.exe
godot --headless --path . --export-release "Android" build/android/EpicQuest.apk   # needs the Android SDK
```

The `Epic Quest builds` GitHub Actions workflow
(`.github/workflows/epic-quest-build.yml`) does all of this on every push that
touches the game. It runs the smoke test, exports Linux, Windows and a
debug-signed Android APK with the official templates, and publishes them as the
`epic-quest-latest` pre-release. `packaging/` holds the launch notes (in Russian)
that go into each archive.

`tools/` and `packaging/` are excluded from every export. Static caches (models, meshes, shaders)
are released when the game quits, so the exported build exits cleanly.

## Settings

The settings screen offers quality presets (Low/Medium for phones, High, and
Ultra for PC), render scale, shadows, vegetation density, particles, view
distance, post-effects, FPS limit, a FPS counter, fullscreen and VSync (PC),
UI scale, menu text size (120% by default on phones), three volume sliders, camera sensitivity, invert Y, camera shake,
damage numbers, auto-pickup, and key rebinding (PC). Settings are saved to
`user://settings.cfg`.

Saves are written to a temporary file, verified, and only then replace the old
save; the previous save is kept as a backup. A truncated or hand-edited save
falls back to the backup, and invalid values (unknown items, classes, wrong
types) are dropped instead of crashing the game.

Graphics: procedural terrain with bump-mapped grass, roads with pebbles, rock
strata, sand ripples and wet shores; water with depth colour, shore foam and
refraction; layered wind and per-plant colour on foliage; a sky with lit
clouds and sun glow; character materials (skin, hair, cloth, metal) with fine
detail and rim light.

Hero and monster models are **smoothed at import**: `tools/import/smooth_models.gd`
(set as the import script of every character and monster `.glb`) runs one
level of Loop subdivision on each mesh, welded by position so UV seams do not
tear, with blended skin weights and smooth normals. The low-poly facets
disappear (see `docs/smooth_models_before_after.png`). The original triangles
stay as the far LOD. Monsters get a rim-lit material with soft specular and
back-light, and every character stands on a soft contact shadow.

Ground loot is the item's own 3D model, about a metre tall and slightly
tilted, with a thin outline in the rarity colour. Uncommon and better items
add a narrow light ray that turns to the camera, so it never reads as a
coloured ring from above. Rare and better items also give off sparks.

Medium (the phone default) uses MSAA 2× and FSR upscaling. High adds SSAO,
SSIL, volumetric fog, 4-split shadows and MSAA 4×. Ultra adds screen-space
reflections and soft shadows. Shadow maps are 4096 px on PC and 2048 px on
phones.

On weak presets, the decorative border forest is thinned. Tree shadows are
turned off, and meshes switch to their simplified LODs a little earlier. The playable
area stays identical on every preset.
