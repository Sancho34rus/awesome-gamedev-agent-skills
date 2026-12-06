#!/usr/bin/env python3
"""Update 1.7: two more skills for every class (run from games/epic-quest).

Each class gets an attack skill at level 12 and a buff at level 22. Buffs use
percentage stats only (attack speed, crits, cooldowns, lifesteal...), so they
stay useful at level 300. The skills are appended to the class files; the
hero's bar shows them in slots 5 and 6 (keys 5 and 6)."""
import os
import re

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
SK = os.path.join(ROOT, "resources", "skills")
CL = os.path.join(ROOT, "resources", "classes")
KIND = {"MELEE_ARC": 0, "AOE_SELF": 1, "AOE_TARGET": 2, "PROJECTILE": 3, "MULTI_PROJECTILE": 4, "CHAIN": 5,
        "DASH": 6, "BUFF": 7, "HEAL": 8, "SUMMON": 9, "TRAP": 10, "LEAP": 11}

SKILLS = {
    "knight": [
        dict(id="righteous_strike", display_name="Карающий удар", icon="holy", color=(1.0, 0.86, 0.45), unlock_level=12,
             kind="MELEE_ARC", cooldown=9.0, cost=18.0, damage_mult=2.8, damage_type="holy", reach=3.6, angle_deg=110.0,
             status="stun", status_chance=0.6, status_duration=1.2, knockback=3.0, camera_shake=0.25,
             animation="1H_Melee_Attack_Jump_Chop", impact_delay=0.4, vfx="slash_heavy", sound="swing_heavy",
             description="Святой удар мечом перед собой: {dmg} урона светом, оглушает и отбрасывает врагов."),
        dict(id="valor_aura", display_name="Аура доблести", icon="shield", color=(1.0, 0.8, 0.3), unlock_level=22,
             kind="BUFF", cooldown=32.0, cost=25.0, damage_mult=0.0, duration=12.0, heal_percent=0.1,
             buff_stats={"attack_speed": 0.2, "crit_chance": 0.1, "dodge": 0.08},
             animation="Cheer", impact_delay=0.2, vfx="holy", sound="buff",
             description="Золотая аура на {dur} с: +20% скорости атаки, +10% шанса крита, +8% уклонения и {pct}% здоровья сразу."),
    ],
    "mage": [
        dict(id="arcane_orb_skill", display_name="Чародейская сфера", icon="arcane", color=(0.75, 0.5, 1.0), unlock_level=12,
             kind="PROJECTILE", cooldown=8.0, cost=24.0, damage_mult=2.4, uses_spell_power=True, damage_type="arcane",
             projectile_speed=13.0, reach=24.0, count=8, status="slow", status_chance=0.5, status_duration=2.0,
             animation="Spellcast_Long", impact_delay=0.35, vfx="arcane_orb", sound="cast_heavy",
             description="Медленная сфера пробивает до {cnt} врагов: {dmg} урона каждому и замедление."),
        dict(id="arcane_focus", display_name="Чародейское сосредоточение", icon="essence", color=(0.55, 0.75, 1.0), unlock_level=22,
             kind="BUFF", cooldown=34.0, cost=20.0, damage_mult=0.0, duration=10.0,
             buff_stats={"cooldown_reduction": 0.2, "crit_chance": 0.12, "crit_damage": 0.3},
             animation="Spellcast_Raise", impact_delay=0.25, vfx="holy", sound="buff",
             description="Полная концентрация на {dur} с: −20% перезарядки, +12% шанса крита, +30% крит. урона."),
    ],
    "archer": [
        dict(id="piercing_shot", display_name="Пронзающая стрела", icon="arrow", color=(0.6, 1.0, 0.75), unlock_level=12,
             kind="PROJECTILE", cooldown=7.0, cost=16.0, damage_mult=3.0, projectile_speed=42.0, reach=32.0, count=8,
             animation="2H_Ranged_Shoot", impact_delay=0.35, vfx="arrow_pierce", sound="bow_heavy",
             description="Тяжёлая стрела летит насквозь через {cnt} врагов: {dmg} урона каждому."),
        dict(id="eagle_eye", display_name="Орлиный глаз", icon="crit", color=(0.95, 0.85, 0.4), unlock_level=22,
             kind="BUFF", cooldown=30.0, cost=18.0, damage_mult=0.0, duration=10.0,
             buff_stats={"crit_chance": 0.15, "attack_speed": 0.25, "move_speed": 0.1},
             animation="Cheer", impact_delay=0.2, vfx="holy", sound="buff",
             description="Острое зрение на {dur} с: +15% шанса крита, +25% скорости атаки, +10% скорости бега."),
    ],
    "berserker": [
        dict(id="blood_harvest", display_name="Кровавая жатва", icon="blood", color=(1.0, 0.25, 0.2), unlock_level=12,
             kind="AOE_SELF", cooldown=10.0, cost=0.0, damage_mult=2.5, radius=5.0, heal_percent=0.08,
             knockback=2.5, camera_shake=0.3,
             animation="2H_Melee_Attack_Spin", impact_delay=0.35, vfx="shockwave", sound="slam",
             description="Круговой удар секирой: {dmg} урона всем вокруг, враги отлетают, герой восстанавливает {pct}% здоровья."),
        dict(id="battle_trance", display_name="Боевой транс", icon="rage", color=(1.0, 0.5, 0.15), unlock_level=22,
             kind="BUFF", cooldown=30.0, cost=0.0, damage_mult=0.0, duration=10.0,
             buff_stats={"attack_speed": 0.3, "lifesteal": 0.08, "move_speed": 0.15},
             animation="Taunt", impact_delay=0.3, vfx="rage", sound="roar",
             description="Транс на {dur} с: +30% скорости атаки, +8% вампиризма, +15% скорости бега."),
    ],
    "assassin": [
        dict(id="heart_strike", display_name="Удар в сердце", icon="dagger", color=(0.85, 0.3, 0.9), unlock_level=12,
             kind="MELEE_ARC", cooldown=8.0, cost=18.0, damage_mult=3.6, reach=3.0, angle_deg=80.0,
             status="poison", status_chance=1.0, status_duration=4.0, status_power=0.5,
             animation="Dualwield_Melee_Attack_Stab", impact_delay=0.25, vfx="poison_slash", sound="stab",
             description="Точный удар в уязвимое место: {dmg} урона и сильный яд."),
        dict(id="assassin_shadow", display_name="Тень убийцы", icon="shadow", color=(0.55, 0.4, 0.85), unlock_level=22,
             kind="BUFF", cooldown=30.0, cost=20.0, damage_mult=0.0, duration=9.0,
             buff_stats={"crit_damage": 0.5, "dodge": 0.15, "move_speed": 0.2},
             animation="Throw", impact_delay=0.2, vfx="shadow", sound="smoke",
             description="Сливается с тенью на {dur} с: +50% крит. урона, +15% уклонения, +20% скорости бега."),
    ],
    "druid": [
        dict(id="thorn_storm", display_name="Терновый вихрь", icon="leaf", color=(0.45, 0.95, 0.4), unlock_level=12,
             kind="AOE_SELF", cooldown=12.0, cost=26.0, damage_mult=0.55, uses_spell_power=True, damage_type="nature",
             radius=4.8, duration=5.0, tick_interval=0.5, status="slow", status_chance=0.3, status_duration=1.5,
             animation="Spellcast_Raise", impact_delay=0.3, vfx="bloom", sound="cast",
             description="Вихрь шипов кружит вокруг друида {dur} с: {dmg} урона природой каждые полсекунды."),
        dict(id="wild_spirit", display_name="Дух дикой природы", icon="bloom", color=(0.4, 1.0, 0.65), unlock_level=22,
             kind="BUFF", cooldown=32.0, cost=24.0, damage_mult=0.0, duration=12.0, heal_percent=0.15,
             buff_stats={"attack_speed": 0.2, "cooldown_reduction": 0.12, "move_speed": 0.15, "lifesteal": 0.05},
             animation="Spellcast_Summon", impact_delay=0.3, vfx="heal", sound="heal",
             description="Дух леса наполняет друида на {dur} с: +20% скорости атаки, −12% перезарядки, +15% скорости бега, +5% вампиризма и {pct}% здоровья сразу."),
    ],
}

ORDER = ["id", "display_name", "description", "icon", "color", "unlock_level", "kind", "cooldown", "cost",
         "damage_mult", "uses_spell_power", "damage_type", "radius", "reach", "angle_deg", "projectile_speed", "count",
         "duration", "tick_interval", "knockback", "status", "status_chance", "status_duration", "status_power",
         "buff_stats", "heal_percent", "animation", "impact_delay", "vfx", "sound", "camera_shake"]


def value(k, v):
    if k in ("id", "icon", "damage_type", "status", "animation", "vfx", "sound"):
        return '&"%s"' % v
    if k == "kind":
        return str(KIND[v])
    if k == "color":
        return "Color(%s, %s, %s, 1)" % v
    if k == "buff_stats":
        return "{\n" + ",\n".join('&"%s": %s' % (a, b) for a, b in v.items()) + "\n}"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, str):
        return '"%s"' % v
    return repr(v)


def write_skill(d):
    lines = ['[gd_resource type="Resource" script_class="SkillData" format=3]', "",
             '[ext_resource type="Script" path="res://scripts/data/skill_data.gd" id="1_sk"]', "", "[resource]",
             'script = ExtResource("1_sk")']
    for k in ORDER:
        if k in d:
            lines.append("%s = %s" % (k, value(k, d[k])))
    open(os.path.join(SK, d["id"] + ".tres"), "w", encoding="utf-8").write("\n".join(lines) + "\n")


def add_to_class(cid, skills):
    p = os.path.join(CL, cid + ".tres")
    s = open(p, encoding="utf-8").read()
    m = re.search(r'^skills = Array\[ExtResource\("([^"]+)"\)\]\(\[(.*)\]\)$', s, re.M)
    assert m, cid
    refs = m.group(2)
    for d in skills:
        rid = "sk3_" + d["id"]
        if rid in s:
            continue
        ext = '[ext_resource type="Resource" path="res://resources/skills/%s.tres" id="%s"]' % (d["id"], rid)
        last = list(re.finditer(r"^\[ext_resource .*\]$", s, re.M))[-1]
        s = s[:last.end()] + "\n" + ext + s[last.end():]
        refs = refs + ', ExtResource("%s")' % rid
    s = re.sub(r'^(skills = Array\[ExtResource\("[^"]+"\)\]\(\[).*(\]\))$', lambda mm: mm.group(1) + refs + mm.group(2), s, count=1, flags=re.M)
    s = re.sub(r"load_steps=\d+ ", "", s, count=1)
    open(p, "w", encoding="utf-8").write(s)


for cid, lst in SKILLS.items():
    for d in lst:
        write_skill(d)
    add_to_class(cid, lst)
    print(cid, [d["id"] for d in lst])
