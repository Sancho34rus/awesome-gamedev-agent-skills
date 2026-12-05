# Monsters of the Sky Kingdom (50-60) and the Chaos Abyss (60-70).
src = open(__file__.replace('monsters2.py', 'monsters.py'), encoding='utf-8').read()
exec(src[:src.index('# ---------------------------------------------------------------- desert')])

# ---------------------------------------------------------------- sky (50–60)
make('wolf', 'cloud_wolf', 'Облачный волк', tint=(0.92, 0.95, 1.0), tint_strength=0.7, model_scale=0.58,
     base_hp=480.0, hp_per_level=46.0, base_damage=34.0, damage_per_level=4.6, armor=40.0, xp=130, gold=(16, 32), loot_table='sky',
     damage_type='lightning', resist={'lightning': 0.6, 'poison': -0.2})
make('emerald_slime', 'storm_wisp', 'Грозовой дух', tint=(0.55, 0.75, 1.0), tint_strength=0.75, model_scale=1.1,
     base_hp=460.0, hp_per_level=44.0, base_damage=36.0, damage_per_level=4.8, armor=34.0, xp=128, gold=(14, 30), loot_table='sky',
     damage_type='lightning', resist={'lightning': 0.8, 'ice': -0.3})
make('skeleton_warrior', 'sky_guardian', 'Небесный страж', tint=(1.0, 0.9, 0.55), tint_strength=0.55,
     base_hp=560.0, hp_per_level=52.0, base_damage=36.0, damage_per_level=4.8, armor=52.0, xp=140, gold=(18, 36), loot_table='sky',
     resist={'lightning': 0.4, 'fire': 0.3, 'poison': 0.5})
make('skeleton_mage', 'star_mage', 'Звёздный маг', tint=(0.75, 0.7, 1.0), tint_strength=0.55,
     base_hp=440.0, hp_per_level=42.0, base_damage=40.0, damage_per_level=5.2, armor=30.0, xp=146, gold=(20, 38), loot_table='sky',
     damage_type='arcane', resist={'lightning': 0.5})
make('orc_raider', 'fallen_seraph', 'Падший серафим', tint=(0.95, 0.95, 0.88), tint_strength=0.6, model_scale=1.0,
     base_hp=600.0, hp_per_level=54.0, base_damage=38.0, damage_per_level=5.0, armor=46.0, xp=152, gold=(20, 40), loot_table='sky',
     collision_radius=0.7, collision_height=2.3, health_bar_height=3.0, resist={'fire': 0.4, 'lightning': 0.4})
make('gloomwing', 'fallen_god', 'Падший бог Этерии', tint=(1.0, 0.86, 0.45), tint_strength=0.6, model_scale=2.3,
     base_hp=5200.0, hp_per_level=500.0, base_damage=38.0, damage_per_level=5.4, armor=72.0, xp=8000, gold=(700, 1100),
     loot_table='fallen_god', summon='sky_guardian', damage_type='lightning', resist={'lightning': 0.7, 'fire': 0.4, 'poison': 0.4})

# ---------------------------------------------------------------- chaos (60–70)
make('wolf', 'void_hound', 'Гончая пустоты', tint=(0.3, 0.12, 0.45), tint_strength=0.75, model_scale=0.6,
     base_hp=660.0, hp_per_level=58.0, base_damage=42.0, damage_per_level=5.4, armor=52.0, xp=180, gold=(22, 44), loot_table='chaos',
     damage_type='arcane', resist={'arcane': 0.5, 'holy': -0.3})
make('spiky_slime', 'chaos_slime', 'Слизень хаоса', tint=(0.62, 0.12, 0.85), tint_strength=0.75, model_scale=1.3,
     base_hp=700.0, hp_per_level=60.0, base_damage=40.0, damage_per_level=5.2, armor=56.0, xp=176, gold=(20, 40), loot_table='chaos',
     damage_type='poison', resist={'poison': 0.8, 'fire': -0.2})
make('skeleton_warrior', 'void_knight', 'Рыцарь пустоты', tint=(0.25, 0.1, 0.4), tint_strength=0.65,
     base_hp=760.0, hp_per_level=64.0, base_damage=44.0, damage_per_level=5.6, armor=70.0, xp=196, gold=(24, 48), loot_table='chaos',
     resist={'arcane': 0.4, 'poison': 0.5, 'holy': -0.3})
make('skeleton_mage', 'chaos_warlock', 'Чернокнижник хаоса', tint=(0.85, 0.25, 0.95), tint_strength=0.55,
     base_hp=600.0, hp_per_level=52.0, base_damage=48.0, damage_per_level=6.0, armor=40.0, xp=204, gold=(26, 50), loot_table='chaos',
     damage_type='arcane', resist={'arcane': 0.6})
make('orc_warlord', 'abyss_brute', 'Исчадие бездны', tint=(0.4, 0.1, 0.5), tint_strength=0.65, model_scale=1.05,
     base_hp=820.0, hp_per_level=68.0, base_damage=46.0, damage_per_level=5.8, armor=64.0, xp=214, gold=(28, 54), loot_table='chaos',
     resist={'fire': 0.4, 'arcane': 0.4})
make('dragon_lord', 'world_eater', 'Пожиратель Миров', tint=(0.4, 0.1, 0.55), tint_strength=0.6, model_scale=2.2,
     base_hp=6400.0, hp_per_level=600.0, base_damage=44.0, damage_per_level=6.0, armor=84.0, xp=12000, gold=(1000, 1600),
     loot_table='world_eater', summon='void_hound', collision_radius=2.0, collision_height=4.4, health_bar_height=7.6,
     resist={'arcane': 0.6, 'fire': 0.4, 'poison': 0.5})
