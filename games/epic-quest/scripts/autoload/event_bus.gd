extends Node
## Global signal hub so systems stay decoupled.

signal notify(text: String, color: Color)
signal damage_number(world_pos: Vector3, amount: int, is_crit: bool, damage_type: StringName, is_player: bool)
signal enemy_killed(monster_id: StringName, family: StringName, world_pos: Vector3, level: int, tier: int)
signal item_looted(item: ItemInstance)
signal gold_changed(total: int)
signal xp_changed(xp: int, needed: int)
signal level_up(level: int)
signal stats_changed
signal inventory_changed
signal equipment_changed
signal player_hp_changed(hp: float, max_hp: float)
signal player_mp_changed(mp: float, max_mp: float)
signal player_died
signal player_respawned
signal target_changed(target: Node)
signal boss_engaged(boss: Node)
signal boss_phase(boss: Node, phase: int)
signal boss_defeated(boss_id: StringName, rewards: Array)
signal quest_updated(quest_id: StringName)
signal quest_completed(quest_id: StringName)
signal area_discovered(area_id: StringName, area_name: String)
signal npc_rescued(npc_id: StringName)
signal dungeon_cleared(dungeon_id: StringName)
signal open_ui(ui_name: StringName, context: Variant)
signal close_ui
signal interact_prompt(text: String, available: bool)
signal skill_used(skill_id: StringName, cooldown: float)
signal auto_hunt_changed(on: bool)
signal time_of_day(hour: float)
signal weather_changed(weather: StringName)
