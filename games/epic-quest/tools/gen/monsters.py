import re, os
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'resources/monsters/')

def fmt(v):
    if isinstance(v, bool): return 'true' if v else 'false'
    if isinstance(v, str): return '"%s"' % v
    if isinstance(v, tuple): return 'Color(%s, %s, %s, 1)' % v
    return repr(v)

def attacks_block(lst):
    parts = []
    for a in lst:
        parts.append('{\n' + ',\n'.join('"%s": %s' % (k, fmt(a[k])) for k in sorted(a)) + '\n}')
    return 'attacks = Array[Dictionary]([' + ', '.join(parts) + '])'

def setkey(txt, key, val):
    line = '%s = %s' % (key, val)
    pat = re.compile(r'^%s = .*$' % re.escape(key), re.M)
    if pat.search(txt):
        return pat.sub(lambda m: line, txt, count=1)
    # insert before base_hp (or at end)
    i = txt.find('\nbase_hp = ')
    if key in ('tint', 'tint_strength'):
        i = txt.find('\nhide_meshes')
        if i < 0: i = txt.find('\nanims')
    if i < 0:
        return txt.rstrip('\n') + '\n' + line + '\n'
    return txt[:i] + '\n' + line + txt[i:]

def make(tpl, mid, name, **kw):
    txt = open(R + tpl + '.tres', encoding='utf-8').read()
    txt = setkey(txt, 'id', '&"%s"' % mid)
    txt = setkey(txt, 'display_name', '"%s"' % name)
    if 'attacks' in kw:
        a = kw.pop('attacks')
        txt = re.sub(r'^attacks = Array\[Dictionary\]\(\[.*?\}\]\)$', lambda m: attacks_block(a), txt, count=1, flags=re.M | re.S)
    if 'summon' in kw:
        txt = re.sub(r'"summon": "[a-z_]+"', '"summon": "%s"' % kw.pop('summon'), txt)
    if 'resist' in kw:
        res = kw.pop('resist')
        body = 'resistances = {\n' + ',\n'.join('&"%s": %s' % (k, v) for k, v in res.items()) + '\n}'
        if re.search(r'^resistances = \{.*?^\}$', txt, re.M | re.S):
            txt = re.sub(r'^resistances = \{.*?^\}$', lambda m: body, txt, count=1, flags=re.M | re.S)
        else:
            i = txt.find('\nmove_speed')
            txt = txt[:i] + '\n' + body + txt[i:]
    for k, v in kw.items():
        if k == 'tint': v = fmt(v)
        elif k in ('loot_table', 'damage_type', 'family', 'hit_sound'): v = '&"%s"' % v
        elif k == 'gold': v = 'Vector2i(%d, %d)' % v
        elif isinstance(v, bool): v = fmt(v)
        elif isinstance(v, float): v = repr(v)
        txt = setkey(txt, k, v)
    open(R + mid + '.tres', 'w', encoding='utf-8').write(txt)
    print('wrote', mid)

# ---------------------------------------------------------------- desert (12–25)
make('wolf', 'desert_jackal', 'Пустынный шакал', tint=(0.86, 0.66, 0.36), tint_strength=0.6, model_scale=0.46,
     base_hp=120.0, hp_per_level=22.0, base_damage=14.0, damage_per_level=2.7, armor=10.0, xp=46, gold=(4, 10), loot_table='desert',
     resist={'fire': 0.2, 'ice': -0.2})
make('skeleton_warrior', 'sand_mummy', 'Мумия', tint=(0.86, 0.76, 0.55), tint_strength=0.6,
     base_hp=170.0, hp_per_level=26.0, base_damage=15.0, damage_per_level=2.8, armor=16.0, xp=54, gold=(5, 12), loot_table='desert',
     resist={'fire': -0.3, 'poison': 0.5})
make('skeleton_mage', 'tomb_priest', 'Жрец гробниц', tint=(0.95, 0.78, 0.3), tint_strength=0.45,
     base_hp=130.0, hp_per_level=20.0, base_damage=17.0, damage_per_level=3.0, armor=10.0, xp=58, gold=(6, 14), loot_table='desert')
make('bandit_rogue', 'nomad_raider', 'Кочевник-налётчик', tint=(0.85, 0.6, 0.38), tint_strength=0.4,
     base_hp=150.0, hp_per_level=24.0, base_damage=16.0, damage_per_level=2.9, armor=12.0, xp=52, gold=(8, 16), loot_table='desert')
make('spiky_slime', 'dune_slime', 'Барханный слизень', tint=(0.95, 0.62, 0.25), tint_strength=0.65,
     base_hp=160.0, hp_per_level=25.0, base_damage=14.0, damage_per_level=2.6, armor=14.0, xp=50, gold=(4, 10), loot_table='desert')
make('orc_warlord', 'sand_colossus', 'Песчаный Колосс', tint=(0.88, 0.72, 0.42), tint_strength=0.7, model_scale=2.0,
     base_hp=3000.0, hp_per_level=330.0, base_damage=24.0, damage_per_level=4.0, armor=40.0, xp=2200, gold=(260, 420),
     loot_table='sand_colossus', is_boss=True, hit_sound='hit_heavy', health_bar_height=6.2, collision_radius=1.5, collision_height=5.0,
     aggro_range=20.0, leash_range=60.0, move_speed=2.2, run_speed=5.0, resist={'fire': 0.4, 'poison': 0.6, 'ice': -0.2},
     attacks=[
        {"anim": "Weapon", "cooldown": 2.4, "kind": "melee", "mult": 1.4, "name": "Удар каменного кулака", "phase": 1, "radius": 3.8, "range": 4.6, "telegraph": True, "windup": 0.7},
        {"anim": "Punch", "cooldown": 1.6, "kind": "melee", "mult": 1.0, "name": "Тычок", "phase": 1, "radius": 3.0, "range": 4.0, "windup": 0.35},
        {"anim": "Jump", "cooldown": 9.0, "kind": "leap", "mult": 1.8, "name": "Прыжок колосса", "phase": 1, "radius": 5.0, "range": 12.0, "status": "stun", "telegraph": True, "windup": 0.9},
        {"anim": "Yes", "color": (0.95, 0.75, 0.35), "cooldown": 10.0, "count": 6, "kind": "meteor", "mult": 1.2, "name": "Песчаная буря", "phase": 2, "radius": 3.0, "range": 18.0, "status": "slow", "telegraph": True, "windup": 1.4},
        {"anim": "Wave", "cooldown": 22.0, "count": 3, "kind": "summon", "mult": 0.0, "name": "Зов мумий", "phase": 2, "radius": 0.0, "range": 25.0, "summon": "sand_mummy", "windup": 1.0},
        {"anim": "Jump", "color": (0.95, 0.75, 0.35), "cooldown": 12.0, "kind": "nova", "mult": 2.0, "name": "Сотрясение пустыни", "phase": 3, "radius": 8.0, "range": 8.0, "status": "stun", "telegraph": True, "windup": 1.6},
     ])

# ---------------------------------------------------------------- ice (25–38)
make('wolf', 'frost_wolf', 'Снежный волк', tint=(0.86, 0.93, 1.0), tint_strength=0.65, model_scale=0.5,
     base_hp=220.0, hp_per_level=28.0, base_damage=20.0, damage_per_level=3.2, armor=18.0, xp=70, gold=(8, 16), loot_table='frost',
     damage_type='ice', resist={'ice': 0.6, 'fire': -0.3})
make('emerald_slime', 'ice_slime', 'Ледяной слизень', tint=(0.55, 0.82, 1.0), tint_strength=0.7, model_scale=1.0,
     base_hp=240.0, hp_per_level=30.0, base_damage=18.0, damage_per_level=3.0, armor=20.0, xp=66, gold=(6, 14), loot_table='frost',
     damage_type='ice', resist={'ice': 0.7, 'fire': -0.4})
make('skeleton_warrior', 'frost_dead', 'Ледяной мертвец', tint=(0.6, 0.8, 1.0), tint_strength=0.55,
     base_hp=260.0, hp_per_level=32.0, base_damage=21.0, damage_per_level=3.3, armor=26.0, xp=76, gold=(9, 18), loot_table='frost',
     resist={'ice': 0.5, 'fire': -0.3, 'poison': 0.5})
make('skeleton_mage', 'frost_witch', 'Морозный колдун', tint=(0.45, 0.85, 1.0), tint_strength=0.55,
     base_hp=200.0, hp_per_level=26.0, base_damage=24.0, damage_per_level=3.6, armor=16.0, xp=80, gold=(10, 20), loot_table='frost',
     damage_type='ice', resist={'ice': 0.6, 'fire': -0.2})
make('orc_raider', 'snow_troll', 'Снежный тролль', tint=(0.82, 0.9, 1.0), tint_strength=0.6, model_scale=0.95,
     base_hp=320.0, hp_per_level=36.0, base_damage=24.0, damage_per_level=3.6, armor=28.0, xp=88, gold=(10, 22), loot_table='frost',
     collision_radius=0.7, collision_height=2.3, health_bar_height=3.0, resist={'ice': 0.5, 'fire': -0.3})
make('orc_warlord', 'ice_giant', 'Ледяной Великан', tint=(0.66, 0.85, 1.0), tint_strength=0.75, model_scale=2.2,
     base_hp=3600.0, hp_per_level=380.0, base_damage=28.0, damage_per_level=4.4, armor=55.0, xp=3600, gold=(380, 600),
     loot_table='ice_giant', is_boss=True, hit_sound='hit_heavy', health_bar_height=6.8, collision_radius=1.7, collision_height=5.5,
     damage_type='ice', aggro_range=20.0, leash_range=60.0, move_speed=2.0, run_speed=4.8, resist={'ice': 0.75, 'fire': -0.3, 'poison': 0.3},
     attacks=[
        {"anim": "Weapon", "cooldown": 2.4, "kind": "melee", "mult": 1.5, "name": "Ледяной молот", "phase": 1, "radius": 4.0, "range": 4.8, "status": "slow", "telegraph": True, "windup": 0.75},
        {"anim": "Punch", "cooldown": 1.6, "kind": "melee", "mult": 1.0, "name": "Удар кулаком", "phase": 1, "radius": 3.0, "range": 4.2, "windup": 0.35},
        {"anim": "Jump", "cooldown": 9.0, "kind": "leap", "mult": 1.9, "name": "Лавина", "phase": 1, "radius": 5.0, "range": 12.0, "status": "freeze", "telegraph": True, "windup": 0.9},
        {"anim": "Yes", "color": (0.55, 0.85, 1.0), "cooldown": 9.0, "count": 7, "kind": "meteor", "mult": 1.25, "name": "Град сосулек", "phase": 2, "radius": 3.0, "range": 18.0, "status": "slow", "telegraph": True, "windup": 1.4},
        {"anim": "Wave", "cooldown": 22.0, "count": 3, "kind": "summon", "mult": 0.0, "name": "Зов стаи", "phase": 2, "radius": 0.0, "range": 25.0, "summon": "frost_wolf", "windup": 1.0},
        {"anim": "Jump", "color": (0.55, 0.85, 1.0), "cooldown": 12.0, "kind": "nova", "mult": 2.1, "name": "Ледяной взрыв", "phase": 3, "radius": 8.5, "range": 8.5, "status": "freeze", "telegraph": True, "windup": 1.7},
     ])

# ---------------------------------------------------------------- hell (38–50)
make('wolf', 'hellhound', 'Адская гончая', tint=(0.45, 0.1, 0.06), tint_strength=0.7, model_scale=0.56,
     base_hp=320.0, hp_per_level=34.0, base_damage=26.0, damage_per_level=3.8, armor=26.0, xp=96, gold=(12, 24), loot_table='inferno',
     damage_type='fire', resist={'fire': 0.7, 'ice': -0.3})
make('spiky_slime', 'magma_slime', 'Магмовый слизень', tint=(1.0, 0.35, 0.08), tint_strength=0.7, model_scale=1.2,
     base_hp=360.0, hp_per_level=38.0, base_damage=24.0, damage_per_level=3.6, armor=30.0, xp=92, gold=(10, 22), loot_table='inferno',
     damage_type='fire', resist={'fire': 0.8, 'ice': -0.4})
make('orc_warlord', 'demon_brute', 'Демон-палач', tint=(0.55, 0.08, 0.06), tint_strength=0.65, model_scale=1.0,
     base_hp=420.0, hp_per_level=42.0, base_damage=30.0, damage_per_level=4.0, armor=36.0, xp=110, gold=(14, 30), loot_table='inferno',
     resist={'fire': 0.6, 'ice': -0.2})
make('skeleton_warrior', 'infernal_knight', 'Адский рыцарь', tint=(0.6, 0.16, 0.08), tint_strength=0.6,
     base_hp=380.0, hp_per_level=40.0, base_damage=27.0, damage_per_level=3.8, armor=38.0, xp=100, gold=(12, 26), loot_table='inferno',
     resist={'fire': 0.6, 'poison': 0.5})
make('skeleton_mage', 'ash_warlock', 'Пепельный чернокнижник', tint=(0.95, 0.42, 0.12), tint_strength=0.55,
     base_hp=300.0, hp_per_level=32.0, base_damage=30.0, damage_per_level=4.2, armor=22.0, xp=104, gold=(14, 28), loot_table='inferno',
     damage_type='fire', resist={'fire': 0.7, 'ice': -0.3})
make('dragon_lord', 'ash_lord', 'Владыка Пепла', tint=(0.35, 0.08, 0.06), tint_strength=0.55, model_scale=2.0,
     base_hp=4200.0, hp_per_level=430.0, base_damage=32.0, damage_per_level=4.8, armor=60.0, xp=5200, gold=(500, 800),
     loot_table='ash_lord', summon='hellhound', collision_radius=1.9, collision_height=4.2, health_bar_height=7.2)
