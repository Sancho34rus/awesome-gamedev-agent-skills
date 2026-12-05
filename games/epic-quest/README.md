# Epic Quest — Путь героя

A 3D fantasy action-RPG made with **Godot 4.7** with the skills in this repository.
The UI is in Russian. This is the vertical slice: the **Emerald Meadows** region
and the town of **Dubrava** (Дубрава). It contains 6 classes, 8 quests, 3 monster
families, a three-phase dragon boss, loot with rarities and sets, crafting,
a stash, a talent tree, and saving.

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
| Move / camera | WASD / mouse | left / right stick | left joystick / drag |
| Attack / heavy attack | LMB or J / RMB or K | X / Y | buttons |
| Skills 1–4, ultimate | 1–4, R | LB, RB, LT, RT, right stick click | skill buttons |
| Dodge, jump | Shift, Space | B, A | buttons |
| Interact, next target | E, Tab | D-pad up, D-pad right | button / tap |
| Potions HP / MP | Q / F | D-pad down / D-pad left | buttons |
| Auto-hunt on/off | H | left stick click | "АВТО" button |
| Inventory, skills, quests, map, hero | I, N, L, M, C | Back (inventory) | top bar |
| Pause / close window | Esc | Start / B | ☰ / Back |

Every keyboard key above can be rebound in Settings → "Клавиши". If the new key
is already taken, the two actions swap keys. Esc, Alt (frees the cursor) and the
mouse buttons are fixed. Windows are operated with the mouse or touch; the
gamepad covers combat, pause and closing windows.

## Auto-hunt, auto-loot and trading

- **Auto-hunt** (H, L3 or the "АВТО" button, also in the skills window): the hero
  looks for monsters near the place where it was turned on, walks to them,
  fights, drinks potions when low and comes back when the area is clear.
  Moving with the stick or keys takes over at once, and the hunting spot moves
  with you. It turns off when the hero dies and is off after loading a save.
- **Per-skill "Авто" switches** in the skills window choose which skills
  auto-hunt may cast. By default all regular skills are on and the ultimate is
  off. The ultimate is used on bosses, elites or groups of 3+. The choice is saved.
- **Auto-loot** (Settings → "Автоподбор предметов"): drops within 25 m fly into
  the bag after a kill. With a full bag, items stay on the ground with a
  warning. Items you dropped yourself are not picked up again.
- **Town signposts** mark the forge, the shop, the alchemist and the storage.
  They also show on the minimap and the world map.
- **Merchants** sell single items, "Продать хлам" (all grey gear) and
  "Продать ненужное": gear worse than what is worn or unusable by the class.
  Legendary, set and upgraded items are always kept. Sold items can be bought back.

## Layout

| Path | Contents |
|---|---|
| `scripts/autoload/` | EventBus, Settings, GameDB, GameState, Quests, SaveManager, Audio, SceneRouter |
| `scripts/data/` | Resource classes: items, classes, skills, talents, monsters, quests, regions, recipes |
| `resources/` | 146 generated `.tres` data files (`tools/generate_data.gd`, `tools/generate_classes.gd`) |
| `scripts/player/`, `scripts/combat/` | Hero controller, modular hero model, camera, skills, VFX, projectiles |
| `scripts/enemies/` | Enemy AI and the multi-phase boss |
| `scripts/world/` | Procedural terrain, vegetation, the Emerald Meadows layout, NPCs, chests, spawners |
| `scripts/ui/` | Theme, HUD, minimap, touch controls, all windows (`windows/`) |
| `scripts/main/` | Main menu with a 3D backdrop, character creator |
| `assets/` | CC0 models, sounds, OFL fonts, shaders, painted class portraits (see `CREDITS.md`) |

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
a player would. It runs 161 checks on desktop and 166 on mobile:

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

`systems_test.gd` goes wide where the smoke test goes deep. It runs 181 checks,
and **any engine or script error logged during the run is a failure**:

- **Fonts and icons.** Every non-ASCII character in the scripts, data and credits
  must exist in the bundled fonts, so no "tofu" boxes appear on devices without
  system fonts. Every icon id must be drawn by `IconPainter`.
- **Items.** Every item at every rarity needs a name, a tooltip, a price and a 3D
  model, and must fit on the hero model.
- **Classes.** Each of the six classes casts all five skills twice next to real
  monsters, then attacks with real key presses.
- **Quests.** The whole chain from q01 to q08, through the NPC dialogue buttons.
- **Talents.** Every talent is ranked, then reset for gold.
- **Trade and crafting.** Sell, buy back, "sell all junk", buy, salvage, every
  forge and alchemy recipe, and the stash.
- **World.** All three chests, including the locked one, and every area.
- **Soak.** A 25-second fight against live monster AI at the orc camp.
- **Presets.** The collision layout of the playable world must be identical on
  the Low and Ultra presets.
- **Keys.** Rebinding with real key presses, Esc to cancel, reserved keys, key
  swaps, HUD hints, saving, the new key working in game, reset; gamepad skills,
  Start and B.
- **Saves.** Truncated, empty, non-JSON, wrongly typed, unknown-class and
  future-version saves must load safely or be rejected, and the main menu must
  still open.

Both tests end by leaving the world and checking that **no orphan nodes** are
left behind.

`--only=` takes one of: fonts, items, classes, quests, talents, trade, chests,
soak, presets, keys, saves.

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

On weak presets, the decorative border forest is thinned. Tree shadows are
turned off, and meshes switch to their simplified LODs earlier. The playable
area stays identical on every preset.
