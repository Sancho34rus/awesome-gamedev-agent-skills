import os
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'resources/loot_tables/')
def entry(d):
    return '{\n' + ',\n'.join('"%s": %s' % (k, ('"%s"' % v) if isinstance(v, str) else repr(v)) for k, v in sorted(d.items())) + '\n}'
def table(tid, rolls, entries, guaranteed=(), gold_mult=1.0, rarity_bonus=0.0, min_rarity=0):
    t = '[gd_resource type="Resource" script_class="LootTable" format=3]\n\n[ext_resource type="Script" path="res://scripts/data/loot_table.gd" id="1_lt"]\n\n[resource]\nscript = ExtResource("1_lt")\n'
    t += 'id = &"%s"\nrolls = Vector2i(%d, %d)\n' % (tid, rolls[0], rolls[1])
    t += 'entries = Array[Dictionary]([' + ', '.join(entry(e) for e in entries) + '])\n'
    if guaranteed:
        t += 'guaranteed = Array[Dictionary]([' + ', '.join(entry(e) for e in guaranteed) + '])\n'
    t += 'gold_mult = %s\n' % gold_mult
    if rarity_bonus: t += 'rarity_bonus = %s\n' % rarity_bonus
    if min_rarity: t += 'min_rarity = %d\n' % min_rarity
    open(R + tid + '.tres', 'w', encoding='utf-8').write(t)
    print('wrote', tid)

table('desert', (1, 2), [
    {"item": "@equipment", "weight": 3.6}, {"item": "bone_dust", "min": 1, "max": 3, "weight": 2.5},
    {"item": "iron_ore", "min": 1, "max": 3, "weight": 2.0}, {"item": "arcane_essence", "min": 1, "max": 1, "weight": 0.6},
    {"item": "potion_health", "weight": 1.2}, {"item": "potion_mana_small", "weight": 0.8}, {"item": "@nothing", "weight": 2.2}], gold_mult=1.3)
table('frost', (1, 2), [
    {"item": "@equipment", "weight": 3.8}, {"item": "wolf_pelt", "min": 1, "max": 3, "weight": 2.2},
    {"item": "iron_ore", "min": 2, "max": 4, "weight": 2.0}, {"item": "arcane_essence", "min": 1, "max": 2, "weight": 0.9},
    {"item": "potion_health", "weight": 1.3}, {"item": "potion_mana_small", "weight": 0.9}, {"item": "@nothing", "weight": 2.0}], gold_mult=1.5, rarity_bonus=0.3)
table('inferno', (1, 3), [
    {"item": "@equipment", "weight": 4.0}, {"item": "dragon_scale", "min": 1, "max": 1, "weight": 0.6},
    {"item": "iron_ore", "min": 2, "max": 5, "weight": 2.0}, {"item": "arcane_essence", "min": 1, "max": 2, "weight": 1.2},
    {"item": "potion_health", "weight": 1.4}, {"item": "potion_mana_small", "weight": 1.0}, {"item": "elixir_power", "weight": 0.25},
    {"item": "@nothing", "weight": 1.8}], gold_mult=1.8, rarity_bonus=0.6)
boss_g = [{"item": "@equipment"}, {"item": "@equipment"}, {"item": "@equipment"}]
table('sand_colossus', (3, 4), [
    {"item": "@equipment", "weight": 4.0}, {"item": "@set:dragonslayer", "weight": 1.5}, {"item": "arcane_essence", "min": 2, "max": 4, "weight": 2.0},
    {"item": "elixir_power", "weight": 1.0}], guaranteed=boss_g + [{"item": "arcane_essence", "min": 2, "max": 4}], gold_mult=6.0, rarity_bonus=2.4, min_rarity=2)
table('ice_giant', (3, 5), [
    {"item": "@equipment", "weight": 4.0}, {"item": "@set:dragonslayer", "weight": 1.5}, {"item": "arcane_essence", "min": 2, "max": 5, "weight": 2.0},
    {"item": "elixir_power", "weight": 1.0}], guaranteed=boss_g + [{"item": "arcane_essence", "min": 3, "max": 5}], gold_mult=7.0, rarity_bonus=2.7, min_rarity=2)
table('ash_lord', (4, 5), [
    {"item": "@equipment", "weight": 4.0}, {"item": "@set:dragonslayer", "weight": 2.0}, {"item": "dragon_scale", "min": 2, "max": 4, "weight": 2.0},
    {"item": "elixir_power", "weight": 1.2}], guaranteed=boss_g + [{"item": "@equipment"}, {"item": "dragon_scale", "min": 3, "max": 5}], gold_mult=8.0, rarity_bonus=3.0, min_rarity=3)
