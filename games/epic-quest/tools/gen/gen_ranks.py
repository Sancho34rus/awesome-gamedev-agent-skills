#!/usr/bin/env python3
"""Generates gear ranks II-X from 30 base items (`gen_ranks.py 7 8` = only those ranks) (run from games/epic-quest).
Each rank copies the base item's look (model / skinned parts) and slot, with a
rank tint, a higher item level, stronger base stats and a fitting name."""
import re, os

RANKS = {  # rank: (item level, adjectives m/f/n/pl, tint, source text, description)
    2: (18, ("Закалённый", "Закалённая", "Закалённое", "Закалённые"), (0.78, 0.84, 0.95), "Пустыня Солнца, подземелья VI–VII",
        "Ранг II. Сталь, закалённая в жаре пустыни."),
    3: (32, ("Рунный", "Рунная", "Рунное", "Рунные"), (0.58, 0.52, 1.0), "Ледяные горы, подземелья VIII–IX",
        "Ранг III. Руны северных кузнецов светятся в темноте."),
    4: (46, ("Драконий", "Драконья", "Драконье", "Драконьи"), (1.0, 0.36, 0.26), "Пылающий Ад, подземелья X–XI",
        "Ранг IV. Выкован в драконьем пламени, хранит его жар."),
    5: (62, ("Небесный", "Небесная", "Небесное", "Небесные"), (0.5, 0.88, 1.0), "Небесное королевство, подземелье XII",
        "Ранг V. Металл с парящих островов, лёгкий как облако."),
    6: (80, ("Божественный", "Божественная", "Божественное", "Божественные"), (1.0, 0.84, 0.36), "Бездна Хаоса, подземелье XIII, боссы",
        "Ранг VI. Оружие богов Этерии."),
    7: (110, ("Древний", "Древняя", "Древнее", "Древние"), (0.35, 1.0, 0.72), "Сумрачные топи, подземелья XVI–XVII",
        "Ранг VII. Сплав из затонувших кузниц первых королей."),
    8: (150, ("Астральный", "Астральная", "Астральное", "Астральные"), (0.74, 0.46, 1.0), "Хрустальные пики и Некрополь, подземелье XVIII",
        "Ранг VIII. Звёздный металл, который помнит рождение мира."),
    9: (200, ("Первородный", "Первородная", "Первородное", "Первородные"), (1.0, 0.28, 0.36), "Астральные пустоши, подземелье XIX",
        "Ранг IX. Выкован из сердца первого дракона."),
    10: (260, ("Вечный", "Вечная", "Вечное", "Вечные"), (0.96, 0.96, 1.0), "Престол Вечности, подземелье XX",
        "Ранг X. Оружие вне времени. Сильнее не бывает."),
}
G = {"m": 0, "f": 1, "n": 2, "pl": 3}
# base id, noun (with qualifiers), gender
BASES = [
    ("iron_sword", "меч", "m"), ("steel_greatsword", "двуручник", "m"), ("woodcutter_axe", "топор", "m"),
    ("ravager_axe", "секира", "f"), ("rogue_dagger", "кинжал", "m"), ("offhand_dagger", "парный кинжал", "m"),
    ("hunting_bow", "лук", "m"), ("heavy_crossbow", "арбалет", "m"), ("storm_staff", "посох", "m"),
    ("moon_wand", "жезл", "m"), ("spiked_shield", "щит", "m"), ("grimoire", "гримуар", "m"),
    ("grove_totem", "тотем", "m"), ("ancient_oak_staff", "посох рощи", "m"), ("bark_shield", "щит из коры", "m"),
    ("knight_helmet", "шлем", "m"), ("wizard_hat", "шляпа", "f"), ("ranger_hood", "капюшон", "m"),
    ("plate_chest", "нагрудник", "m"), ("sorcerer_robe", "мантия", "f"), ("leather_jerkin", "куртка", "f"),
    ("plate_gauntlets", "рукавицы", "pl"), ("leather_bracers", "наручи", "pl"), ("plate_greaves", "поножи", "pl"),
    ("tracker_pants", "штаны", "pl"), ("iron_boots", "сапоги", "pl"), ("knight_cloak", "плащ", "m"),
    ("arcane_mantle", "наплечье", "n"), ("sage_ring", "кольцо", "n"), ("meadow_amulet", "амулет", "m"),
]
PCT = {"crit_chance", "crit_damage", "attack_speed", "move_speed", "dodge", "lifesteal", "cooldown_reduction",
       "fire_res", "ice_res", "lightning_res", "poison_res", "gold_find", "magic_find"}


def find(bid):
    for d in ("resources/weapons", "resources/armor"):
        p = f"{d}/{bid}.tres"
        if os.path.exists(p):
            return d, open(p, encoding="utf-8").read()
    raise SystemExit("missing " + bid)


def setline(s, key, value):
    pat = re.compile(r"^" + key + r" = .*$", re.M)
    if pat.search(s):
        return pat.sub(lambda m: f"{key} = {value}", s, count=1)
    return s.rstrip("\n") + f"\n{key} = {value}\n"


def main():
    import sys
    only = {int(a) for a in sys.argv[1:]}
    n = 0
    for bid, noun, g in BASES:
        folder, src = find(bid)
        m = re.search(r"^item_level = (\d+)$", src, re.M)
        src_lvl = int(m.group(1)) if m else 1
        stats_m = re.search(r"^base_stats = \{\n(.*?)\n\}", src, re.M | re.S)
        stats = re.findall(r'&"(\w+)": Vector2\(([-\d.]+), ([-\d.]+)\)', stats_m.group(1)) if stats_m else []
        price = int(re.search(r"^base_price = (\d+)$", src, re.M).group(1))
        for rank, (lvl, adj, tint, source, desc) in RANKS.items():
            if only and rank not in only:
                continue
            f_lvl = (1.0 + 0.11 * (lvl - src_lvl)) * (1.0 + 0.1 * (rank - 1))
            f_pct = 1.0 + 0.15 * (rank - 1)
            lines = []
            for k, a, b in stats:
                a, b = float(a), float(b)
                if k in PCT:
                    lines.append(f'&"{k}": Vector2({round(a * f_pct, 3)}, {round(b * f_pct, 3)})')
                else:
                    lines.append(f'&"{k}": Vector2({round(a * f_lvl)}, {round(b * f_lvl)})')
            s = src
            nid = f"{bid}_r{rank}"
            name = f"{adj[G[g]]} {noun}"
            s = setline(s, "id", f'&"{nid}"')
            s = setline(s, "display_name", f'"{name}"')
            s = setline(s, "description", f'"{desc}"')
            s = setline(s, "item_level", str(lvl))
            s = setline(s, "required_level", str(lvl - 2))
            if stats_m:
                s = s.replace(stats_m.group(0), "base_stats = {\n" + ",\n".join(lines) + "\n}")
            s = setline(s, "tint", "Color(%s, %s, %s, 1)" % tint)
            s = setline(s, "tint_strength", "0.62")
            s = setline(s, "base_price", str(int(price * (1 + 0.9 * (rank - 1)))))
            s = setline(s, "source_text", f'"{source}"')
            s = setline(s, "rank", str(rank))
            if rank >= 5:
                s = setline(s, "min_rarity", "1")
            s = re.sub(r'^set_id = .*\n', '', s, flags=re.M)
            s = re.sub(r'(\[ext_resource [^\n]*id=")[^"]+(")', r'\g<1>1_rk\g<2>', s)
            s = re.sub(r'ExtResource\("[^"]+"\)', 'ExtResource("1_rk")', s)
            s = re.sub(r' uid="[^"]+"', '', s, count=1)
            open(f"{folder}/{nid}.tres", "w", encoding="utf-8").write(s)
            n += 1
    print("wrote", n, "items")


main()
