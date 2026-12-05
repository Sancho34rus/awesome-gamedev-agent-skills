src = open(__file__.replace('loot2.py', 'loot.py'), encoding='utf-8').read()
exec(src[:src.index("table('desert'")])
table('sky', (1, 3), [
    {"item": "@equipment", "weight": 4.2}, {"item": "arcane_essence", "min": 1, "max": 3, "weight": 1.6},
    {"item": "iron_ore", "min": 3, "max": 6, "weight": 2.0}, {"item": "dragon_scale", "min": 1, "max": 1, "weight": 0.7},
    {"item": "potion_health", "weight": 1.4}, {"item": "potion_mana_small", "weight": 1.0}, {"item": "elixir_power", "weight": 0.3},
    {"item": "@nothing", "weight": 1.6}], gold_mult=2.1, rarity_bonus=0.9)
table('chaos', (2, 3), [
    {"item": "@equipment", "weight": 4.5}, {"item": "arcane_essence", "min": 2, "max": 3, "weight": 1.8},
    {"item": "iron_ore", "min": 3, "max": 7, "weight": 2.0}, {"item": "dragon_scale", "min": 1, "max": 2, "weight": 0.9},
    {"item": "potion_health", "weight": 1.5}, {"item": "potion_mana_small", "weight": 1.0}, {"item": "elixir_power", "weight": 0.35},
    {"item": "@nothing", "weight": 1.4}], gold_mult=2.4, rarity_bonus=1.2)
boss_g = [{"item": "@equipment"}, {"item": "@equipment"}, {"item": "@equipment"}, {"item": "@equipment"}]
table('fallen_god', (4, 5), [
    {"item": "@equipment", "weight": 4.0}, {"item": "@set:dragonslayer", "weight": 1.5}, {"item": "arcane_essence", "min": 3, "max": 6, "weight": 2.0},
    {"item": "elixir_power", "weight": 1.2}], guaranteed=boss_g + [{"item": "arcane_essence", "min": 4, "max": 6}], gold_mult=9.0, rarity_bonus=3.2, min_rarity=3)
table('world_eater', (5, 6), [
    {"item": "@equipment", "weight": 4.0}, {"item": "dragon_scale", "min": 3, "max": 5, "weight": 2.0},
    {"item": "elixir_power", "weight": 1.5}], guaranteed=boss_g + [{"item": "@equipment"}, {"item": "dragon_scale", "min": 4, "max": 6}], gold_mult=10.0, rarity_bonus=3.6, min_rarity=3)
