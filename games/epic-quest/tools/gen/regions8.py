#!/usr/bin/env python3
"""Update 1.7: five new regions for levels 70-300 (run from games/epic-quest).

Writes for every region: the RegionData, the scene, the region script (same
proven layout as the chaos abyss, with level-banded zones mapped onto the
region's level range), six monsters (cloned from the chaos-abyss line-up with
new names, colours and resistances), a loot table, a boss loot table and three
quests. Waystones are added to scripts/world/travel.gd by hand."""
import os
import re

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
P = lambda *a: os.path.join(ROOT, *a)

# chaos-abyss template slots: A pack beast, B slime, C knight, D brute, E caster, boss
TEMPLATE = {"A": "void_hound", "B": "chaos_slime", "C": "void_knight", "D": "abyss_brute", "E": "chaos_warlock", "boss": "world_eater"}

REGIONS = [
    dict(id="twilight_marsh", life='{"fireflies": 44, "firefly_color": Color(0.6, 1.0, 0.4), "butterflies": 4, "butterfly_colors": [Color(0.5, 0.9, 0.6)]}', grass=0.7, name="Сумрачные топи", lo=70, hi=100, order=7, seed=70801, music="music_forest",
         color=(0.45, 0.8, 0.55), cls="TwilightMarsh",
         desc="Бескрайние болота под вечными сумерками: гнилая трясина, затонувший храм, логово троллей и Сердце топей, где спит Праматерь гидр.",
         camp=("stilt_village", "Деревня на сваях", (0.55, 0.95, 0.6), 420),
         npcs=[("marsh_warden", "Смотрительница Ильва", "Страж топей", "druid", "female", 3, "4a6a3a", "f1c7a4", "60c070",
                "Топи помнят времена до Этерии. И в их сердце пробуждается древняя мать гидр."),
               ("marsh_trader", "Торговец Бруно", "male", 0, "6a4a2a", "e8b48e", "Болотное железо ржавеет, а моё — нет. Подходи."),
               ("marsh_smith", "Кузнец Гнат", "male", 2, "3a3a2a", "c48b62", "Сырость — враг металла. Но я знаю пару секретов."),
               ("marsh_alchemist", "Знахарка Мара", "female", 1, "7a8a5a", "f6d2b8", "Из болотных трав выходят лучшие зелья. Если знать, какие рвать."),
               ("marsh_priest", "Жрец Ветлы Остромир", "male", 1, "c8c0a0", "e8b48e", "Даже в сумерках есть свет. Прими благословение.")],
         places=[("rot_bog", "Гнилая трясина", "boneyard"), ("misty_pools", "Туманные заводи", "pools"),
                 ("sunken_temple", "Затонувший храм", "ruins"), ("troll_lair", "Логово троллей", "ruins"),
                 ("witch_circle", "Ведьмин круг", "obelisks"), ("marsh_heart", "Сердце топей", "rocks")],
         mobs={"A": ("bog_wolf", "Болотный волк", (0.28, 0.42, 0.26)),
               "B": ("mire_slime", "Трясинный слизень", (0.38, 0.55, 0.2)),
               "C": ("drowned_knight", "Рыцарь-утопленник", (0.22, 0.4, 0.38)),
               "D": ("swamp_troll", "Болотный тролль", (0.3, 0.5, 0.25)),
               "E": ("bog_witch", "Болотная ведьма", (0.45, 0.85, 0.35)),
               "boss": ("hydra_mother", "Праматерь гидр", (0.25, 0.55, 0.35))},
         res={"poison": 0.5, "fire": -0.3}, boss_dmg="poison",
         quests=[("q30_bog_wolves", "Волки в тумане", "Смотрительница Ильва просит отогнать болотных волков от деревни на сваях — они уже таскают людей с мостков.", "Убить болотных волков", "Деревня снова спит спокойно. Но топи глубоки."),
                 ("q31_sunken_temple", "Затонувший храм", "Из затонувшего храма выходят рыцари-утопленники. Их доспехи помнят старую присягу — и они не дают пройти к сердцу топей.", "Упокоить рыцарей-утопленников", "Рыцари обрели покой. Путь к Сердцу топей открыт."),
                 ("q32_hydra_mother", "Праматерь гидр", "В Сердце топей проснулась Праматерь гидр. Пока она жива, болота будут расти и поглощать земли.", "Победить Праматерь гидр", "Праматерь гидр повержена! Топи затихают впервые за тысячу лет.")],
         env=dict(grass_a=(0.18, 0.26, 0.16), grass_b=(0.26, 0.34, 0.2), dry_col=(0.34, 0.32, 0.2), path_col=(0.24, 0.2, 0.14),
                  rock_col=(0.3, 0.32, 0.28), sand_col=(0.28, 0.3, 0.16), flower_col=(0.6, 1.0, 0.5),
                  water=(0.2, 0.36, 0.26), deep=(0.12, 0.24, 0.18), fog=(0.36, 0.46, 0.38), fog_density=0.014, ambient=(0.65, 0.8, 0.7),
                  ambient_energy=0.95, sun=(0.95, 0.9, 0.7), sun_energy=1.0, sun_rot=(-30, 40, 0), sunset=0.5, clouds=0.9,
                  saturation=1.05, contrast=1.1, vol_fog=(0.5, 0.65, 0.5), vol_fog_density=0.026, glow=0.9, day=0.55,
                  glow_col=(0.5, 1.0, 0.55), ambient_col=(0.6, 1.0, 0.45), amb_vel=(0.2, 0.3, 0.1), amb_grav=(0.05, 0.1, 0.0)),
         flora=('{"DeadTree_1": 2.0, "TwistedTree_1": 3.0, "Pine_2": 1.0}', 0.08, '{"Mushroom_Common": 2.0, "Fern_1": 2.0, "Grass_Wispy_Tall": 3.0}', 0.2)),
    dict(id="crystal_peaks", life='{"motes": 34, "mote_color": Color(0.7, 0.9, 1.0)}', grass=0.35, glitter=1.4, name="Хрустальные пики", lo=100, hi=140, order=8, seed=81013, music="music_forest",
         color=(0.55, 0.9, 1.0), cls="CrystalPeaks",
         desc="Горы из живого хрусталя, звенящие на ветру: поля осколков, призматические руины, кузня големов и Корона дракона.",
         camp=("seekers_post", "Застава искателей", (0.6, 0.9, 1.0), 460),
         npcs=[("crystal_seer", "Провидец Кай", "Страж пиков", "mage", "male", 0, "d8e8f8", "f1c7a4", "60c0ff",
                "Хрусталь поёт о драконе, что спит в короне гор. Его сон тревожен."),
               ("crystal_trader", "Торговка Сольвейг", "female", 2, "f0e0c0", "f6d2b8", "Броня из хрустальной стали лёгкая, как лёд, и прочнее камня."),
               ("crystal_smith", "Кузнец Рагнар", "male", 2, "a05a2a", "e8b48e", "Хрусталь режется только алмазным резцом. У меня такой есть."),
               ("crystal_alchemist", "Алхимик Лин", "female", 3, "1a1a2a", "f1c7a4", "Кристаллическая пыль усиливает любое зелье."),
               ("crystal_priest", "Жрица Зари Эйра", "female", 1, "f6e7b0", "f6d2b8", "Свет зари в хрустале не гаснет. Возьми его с собой.")],
         places=[("shard_fields", "Поля осколков", "rocks"), ("mirror_lake", "Зеркальное озеро", "pools"),
                 ("prism_ruins", "Призматические руины", "ruins"), ("golem_forge", "Кузня големов", "ruins"),
                 ("singing_spires", "Поющие шпили", "obelisks"), ("dragon_crown", "Корона дракона", "rocks")],
         mobs={"A": ("crystal_wolf", "Хрустальный волк", (0.55, 0.85, 1.0)),
               "B": ("shard_slime", "Осколочный слизень", (0.65, 0.75, 1.0)),
               "C": ("crystal_sentinel", "Хрустальный страж", (0.6, 0.85, 0.95)),
               "D": ("quartz_brute", "Кварцевый громила", (0.85, 0.75, 0.95)),
               "E": ("prism_mage", "Призматический маг", (0.95, 0.6, 1.0)),
               "boss": ("crystal_dragon", "Хрустальный дракон", (0.55, 0.9, 1.0))},
         res={"ice": 0.6, "lightning": -0.3}, boss_dmg="ice",
         quests=[("q33_crystal_wolves", "Звенящая стая", "Провидец Кай слышит, как хрустальные волки окружают заставу. Проредите стаи, пока они не напали.", "Убить хрустальных волков", "Стая поредела. Хрусталь снова поёт спокойно."),
                 ("q34_sentinels", "Стражи кузни", "Хрустальные стражи из Кузни големов вышли на тропы. Кто-то снова разжёг древний горн.", "Разбить хрустальных стражей", "Стражи разбиты. Путь к Короне дракона свободен."),
                 ("q35_crystal_dragon", "Хрустальный дракон", "В Короне дракона просыпается Хрустальный дракон. Его дыхание превращает живое в стекло.", "Победить Хрустального дракона", "Хрустальный дракон рассыпался звёздной пылью. Горы спасены.")],
         env=dict(grass_a=(0.62, 0.72, 0.82), grass_b=(0.74, 0.82, 0.9), dry_col=(0.7, 0.66, 0.8), path_col=(0.84, 0.86, 0.92),
                  rock_col=(0.62, 0.7, 0.86), sand_col=(0.82, 0.74, 0.95), flower_col=(0.7, 0.9, 1.0),
                  water=(0.62, 0.86, 1.0), deep=(0.4, 0.66, 0.95), fog=(0.82, 0.9, 1.0), fog_density=0.008, ambient=(0.85, 0.9, 1.0),
                  ambient_energy=1.05, sun=(1.0, 0.96, 0.92), sun_energy=1.3, sun_rot=(-42, -30, 0), sunset=0.15, clouds=0.7,
                  saturation=1.1, contrast=1.08, vol_fog=(0.85, 0.92, 1.0), vol_fog_density=0.014, glow=1.0, day=0.95,
                  glow_col=(0.6, 0.9, 1.0), ambient_col=(0.8, 0.95, 1.0), amb_vel=(0.4, -0.2, 0.2), amb_grav=(0.3, -0.25, 0.1)),
         flora=('{"Pine_1": 3.0, "Pine_2": 2.0, "Birch_2": 1.0}', 0.07, '{"Pebble_Round_1": 3.0, "Rock_Medium_2": 0.4}', 0.12)),
    dict(id="necropolis", life='{"fireflies": 30, "firefly_color": Color(0.45, 1.0, 0.6)}', grass=0.3, name="Великий Некрополь", lo=140, hi=190, order=9, seed=91417, music="music_boss",
         color=(0.6, 0.85, 0.6), cls="Necropolis",
         desc="Город мёртвых размером с королевство: костяные поля, чумные пруды, цитадель смерти и Трон костей Дракона-лича.",
         camp=("last_chapel", "Последняя часовня", (0.85, 1.0, 0.75), 500),
         npcs=[("grave_paladin", "Паладин Вигрид", "Страж часовни", "knight", "male", 1, "e0e0e0", "d9a07a", "e0d080",
                "Некрополь растёт с каждой ночью. На Троне костей сидит то, что не должно жить."),
               ("necro_trader", "Торговец Агриппа", "male", 0, "2a2a2a", "e8b48e", "Мёртвым золото ни к чему. А живым — броня."),
               ("necro_smith", "Кузнец Борислав", "male", 2, "6a3a1a", "c48b62", "Освящённая сталь режет кость, как масло."),
               ("necro_alchemist", "Алхимичка Морена", "female", 3, "1f1a17", "f1c7a4", "Противоядие от чумы? Конечно. Пока хватит трав."),
               ("necro_priest", "Жрица Света Лаэль", "female", 1, "f6e7b0", "f6d2b8", "Свет не боится тьмы. Пусть он ведёт тебя.")],
         places=[("bone_fields", "Костяные поля", "boneyard"), ("plague_pools", "Чумные пруды", "pools"),
                 ("mausoleum_row", "Аллея мавзолеев", "ruins"), ("death_citadel", "Цитадель смерти", "ruins"),
                 ("lich_obelisks", "Обелиски лича", "obelisks"), ("bone_throne", "Трон костей", "rocks")],
         mobs={"A": ("ghoul_hound", "Трупная гончая", (0.45, 0.5, 0.38)),
               "B": ("plague_ooze", "Чумная слизь", (0.55, 0.75, 0.25)),
               "C": ("death_knight", "Рыцарь смерти", (0.2, 0.22, 0.26)),
               "D": ("bone_ogre", "Костяной огр", (0.75, 0.72, 0.62)),
               "E": ("lich_adept", "Адепт лича", (0.35, 0.95, 0.6)),
               "boss": ("lich_dragon", "Дракон-лич", (0.5, 0.85, 0.55))},
         res={"poison": 0.6, "holy": -0.4}, boss_dmg="poison",
         quests=[("q36_ghoul_hounds", "Трупные гончие", "Паладин Вигрид просит очистить подходы к часовне от трупных гончих. Они чуют живых за милю.", "Убить трупных гончих", "Подходы чисты. Часовня выстоит ещё одну ночь."),
                 ("q37_death_knights", "Рыцари смерти", "Рыцари смерти из Цитадели собирают армию. Разбейте их, пока она не двинулась на живые земли.", "Сразить рыцарей смерти", "Армия мёртвых осталась без командиров."),
                 ("q38_lich_dragon", "Дракон-лич", "На Троне костей восседает Дракон-лич — повелитель Некрополя. Пока он не уничтожен, мёртвые будут вставать.", "Победить Дракона-лича", "Дракон-лич повержен, и мёртвые наконец спят.")],
         env=dict(grass_a=(0.22, 0.24, 0.2), grass_b=(0.3, 0.32, 0.26), dry_col=(0.4, 0.38, 0.3), path_col=(0.36, 0.34, 0.3),
                  rock_col=(0.4, 0.4, 0.38), sand_col=(0.5, 0.48, 0.38), flower_col=(0.5, 1.0, 0.6),
                  water=(0.4, 0.7, 0.25), deep=(0.2, 0.45, 0.15), fog=(0.3, 0.38, 0.3), fog_density=0.014, ambient=(0.6, 0.75, 0.6),
                  ambient_energy=0.85, sun=(0.8, 0.95, 0.8), sun_energy=0.9, sun_rot=(-28, 60, 0), sunset=0.4, clouds=0.95,
                  saturation=0.95, contrast=1.15, vol_fog=(0.4, 0.6, 0.4), vol_fog_density=0.024, glow=1.0, day=0.4,
                  glow_col=(0.45, 1.0, 0.55), ambient_col=(0.5, 1.0, 0.55), amb_vel=(0.1, 0.5, 0.1), amb_grav=(0.0, 0.2, 0.0)),
         flora=('{"DeadTree_1": 4.0, "TwistedTree_1": 1.0}', 0.05, '{"Pebble_Round_1": 3.0, "Mushroom_RedCap": 1.0}', 0.12)),
    dict(id="astral_wastes", life='{"motes": 40, "mote_color": Color(0.75, 0.75, 1.0), "fireflies": 16, "firefly_color": Color(1.0, 0.85, 1.0)}', grass=0.0, glitter=0.8, name="Астральные пустоши", lo=190, hi=240, order=10, seed=10223, music="music_boss",
         color=(0.6, 0.6, 1.0), cls="AstralWastes",
         desc="Осколки мира, плывущие среди звёзд: кометные кратеры, озеро туманности, хранилище титанов и Предел Звёздного левиафана.",
         camp=("star_haven", "Звёздный приют", (0.7, 0.75, 1.0), 560),
         npcs=[("star_wanderer", "Странница Астра", "Страж звёзд", "archer", "female", 2, "c8d0ff", "f1c7a4", "8090ff",
                "Отсюда видно все миры сразу. И левиафан, что плывёт между ними, голоден."),
               ("astral_trader", "Торговец Орион", "male", 0, "3a3a6a", "e8b48e", "Звёздное серебро — лучший металл во всех мирах."),
               ("astral_smith", "Кузнец Вега", "female", 2, "e0e0ff", "c48b62", "Мой горн питает упавшая звезда."),
               ("astral_alchemist", "Алхимик Альтаир", "male", 1, "5a5aa0", "f1c7a4", "Пыль комет — редкий и сильный реагент."),
               ("astral_priest", "Жрица Звёзд Селена", "female", 3, "f0f0ff", "f6d2b8", "Звёзды хранят странников. Пусть хранят и тебя.")],
         places=[("comet_craters", "Кометные кратеры", "rocks"), ("nebula_lake", "Озеро туманности", "pools"),
                 ("observers_ruins", "Руины звездочётов", "ruins"), ("titan_vault", "Хранилище титанов", "ruins"),
                 ("astral_gates", "Астральные врата", "obelisks"), ("leviathan_reach", "Предел левиафана", "rocks")],
         mobs={"A": ("astral_stalker", "Астральный ловчий", (0.45, 0.45, 0.95)),
               "B": ("nebula_ooze", "Слизь туманности", (0.75, 0.45, 1.0)),
               "C": ("star_sentinel", "Звёздный часовой", (0.35, 0.4, 0.85)),
               "D": ("comet_titan", "Кометный титан", (0.95, 0.55, 0.35)),
               "E": ("astromancer", "Астромант", (0.6, 0.7, 1.0)),
               "boss": ("star_leviathan", "Звёздный левиафан", (0.45, 0.5, 1.0))},
         res={"arcane": 0.5, "lightning": 0.3, "holy": -0.3}, boss_dmg="arcane",
         quests=[("q39_stalkers", "Ловчие среди звёзд", "Странница Астра просит избавить приют от астральных ловчих — они охотятся на всё, что светится.", "Убить астральных ловчих", "Ловчие отступили в глубину пустошей."),
                 ("q40_sentinels", "Часовые хранилища", "Звёздные часовые охраняют Хранилище титанов и нападают на путников. Пробейтесь сквозь их строй.", "Сразить звёздных часовых", "Часовые повержены. Предел левиафана близко."),
                 ("q41_star_leviathan", "Звёздный левиафан", "Звёздный левиафан пожирает осколки миров. Если его не остановить, он доберётся до Этерии.", "Победить Звёздного левиафана", "Левиафан повержен, и звёзды снова горят ровно.")],
         env=dict(grass_a=(0.12, 0.12, 0.26), grass_b=(0.18, 0.18, 0.36), dry_col=(0.3, 0.22, 0.45), path_col=(0.22, 0.22, 0.4),
                  rock_col=(0.26, 0.26, 0.42), sand_col=(0.42, 0.3, 0.62), flower_col=(0.7, 0.7, 1.0),
                  water=(0.45, 0.4, 1.0), deep=(0.22, 0.18, 0.6), fog=(0.18, 0.16, 0.38), fog_density=0.01, ambient=(0.6, 0.6, 1.0),
                  ambient_energy=0.95, sun=(0.8, 0.8, 1.0), sun_energy=1.0, sun_rot=(-36, 10, 0), sunset=0.3, clouds=0.6,
                  saturation=1.2, contrast=1.15, vol_fog=(0.45, 0.4, 0.95), vol_fog_density=0.018, glow=1.25, day=0.35,
                  glow_col=(0.6, 0.6, 1.0), ambient_col=(0.85, 0.85, 1.0), amb_vel=(0.1, 0.6, 0.1), amb_grav=(0.0, 0.2, 0.0)),
         flora=('{"TwistedTree_1": 3.0, "DeadTree_1": 1.0}', 0.035, '{"Pebble_Round_1": 3.0, "Rock_Medium_1": 0.4}', 0.1)),
    dict(id="eternity_throne", life='{"butterflies": 14, "butterfly_colors": [Color(1, 0.95, 0.7), Color(1, 1, 1), Color(1.0, 0.8, 0.4)], "motes": 36, "mote_color": Color(1.0, 0.92, 0.6)}', grass=0.85, name="Престол Вечности", lo=240, hi=300, order=11, seed=12347, music="music_boss",
         color=(1.0, 0.85, 0.45), cls="EternityThrone",
         desc="Сияющий край мира, где останавливается время: золотая степь, озёра времени, святилище титанов и сам Престол Вечности.",
         camp=("eternity_gate", "Врата Вечности", (1.0, 0.88, 0.5), 640),
         npcs=[("eternal_herald", "Вестник Элиан", "Страж Вечности", "knight", "male", 1, "f6e7b0", "f6d2b8", "f0c040",
                "Ты дошёл до края мира. На Престоле ждёт Дракон Вечности — последнее испытание героя."),
               ("eternal_trader", "Торговка Аурелия", "female", 2, "f0d080", "f6d2b8", "Вечная сталь не тупится и не ржавеет. Никогда."),
               ("eternal_smith", "Кузнец Гефест", "male", 2, "4a2a1a", "b07a55", "Здесь время стоит, так что я не тороплюсь. Но работа будет идеальной."),
               ("eternal_alchemist", "Алхимик Тот", "male", 0, "1a1a1a", "c48b62", "Капля из озера времени — и раны затягиваются сами."),
               ("eternal_priest", "Жрица Вечности Ниамея", "female", 3, "ffffff", "f6d2b8", "Вечность благословляет смелых.")],
         places=[("golden_steppe", "Золотая степь", "rocks"), ("time_pools", "Озёра времени", "pools"),
                 ("hall_of_ages", "Зал эпох", "ruins"), ("titan_sanctum", "Святилище титанов", "ruins"),
                 ("chrono_spires", "Шпили времени", "obelisks"), ("throne_summit", "Вершина Престола", "rocks")],
         mobs={"A": ("eternal_hound", "Гончая вечности", (0.95, 0.85, 0.5)),
               "B": ("time_slime", "Слизень безвременья", (0.9, 0.95, 0.6)),
               "C": ("eternal_guard", "Вечный страж", (0.95, 0.8, 0.4)),
               "D": ("titan_of_ages", "Титан эпох", (0.85, 0.7, 0.45)),
               "E": ("chronomancer", "Хрономант", (1.0, 0.95, 0.75)),
               "boss": ("eternity_dragon", "Дракон Вечности", (1.0, 0.85, 0.4))},
         res={"holy": 0.6, "fire": 0.3, "arcane": -0.2}, boss_dmg="holy",
         quests=[("q42_eternal_hounds", "Гончие вечности", "Вестник Элиан говорит: гончие вечности не стареют и не устают. Но их можно убить.", "Убить гончих вечности", "Гончие рассеяны. Время здесь снова течёт для тебя."),
                 ("q43_eternal_guards", "Вечная стража", "Вечные стражи охраняют путь к Престолу уже десять тысяч лет. Пора смене караула.", "Сразить вечных стражей", "Стража пала. Престол открыт."),
                 ("q44_eternity_dragon", "Дракон Вечности", "На Вершине Престола ждёт Дракон Вечности — сильнейшее существо всех миров. Победи его и стань легендой.", "Победить Дракона Вечности", "Дракон Вечности повержен! Твоё имя теперь вписано в саму Вечность.")],
         env=dict(grass_a=(0.78, 0.66, 0.36), grass_b=(0.86, 0.76, 0.44), dry_col=(0.9, 0.8, 0.55), path_col=(0.96, 0.92, 0.8),
                  rock_col=(0.92, 0.88, 0.8), sand_col=(1.0, 0.92, 0.7), flower_col=(1.0, 0.95, 0.7),
                  water=(1.0, 0.95, 0.75), deep=(0.95, 0.82, 0.5), fog=(1.0, 0.94, 0.8), fog_density=0.006, ambient=(1.0, 0.95, 0.85),
                  ambient_energy=1.1, sun=(1.0, 0.92, 0.75), sun_energy=1.45, sun_rot=(-52, 20, 0), sunset=0.2, clouds=0.8,
                  saturation=1.12, contrast=1.08, vol_fog=(1.0, 0.95, 0.85), vol_fog_density=0.012, glow=1.1, day=1.0,
                  glow_col=(1.0, 0.9, 0.55), ambient_col=(1.0, 0.95, 0.7), amb_vel=(0.3, 0.4, 0.1), amb_grav=(0.1, 0.1, 0.0)),
         flora=('{"CherryBlossom_1": 3.0, "Birch_2": 2.0}', 0.06, '{"Flower_3_Group": 2.0, "Grass_Common_Short": 3.0, "Flower_1_Group": 1.0}', 0.18)),
]

PLACE_POS = [(-74, 42, 15, "danger", 2.5), (72, 46, 18, "poi", 1.0), (0, -2, 15, "danger", 2.5),
             (-64, -40, 18, "dungeon", 4.0), (68, -40, 15, "poi", 3.5), (0, -96, 24, "boss", 4.0)]
# chaos-abyss spawn layout: slots, x, z, count, radius, level min/max on the 60-70 scale, extra
SPAWNS = [("A", 42, 104, 4, 9.0, 60, 61, ""), ("B", -42, 104, 4, 9.0, 60, 61, ""),
          ("AB", -74, 42, 6, 12.0, 60, 62, '{"strong_chance": 0.2}'), ("B", 72, 46, 6, 13.0, 61, 63, ""),
          ("CA", 0, -2, 6, 11.0, 62, 65, ""), ("CDC", -64, -40, 7, 13.0, 64, 67, '{"elite_chance": 0.08}'),
          ("D", -64, -46, 1, 1.0, 67, 67, '{"fixed_tier": 2, "respawn_time": 120.0, "unique": true}'),
          ("EB", 68, -40, 6, 12.0, 65, 68, ""),
          ("E", 72, -44, 1, 1.0, 68, 68, '{"fixed_tier": 2, "respawn_time": 120.0, "unique": true}'),
          ("AD", -105, 0, 5, 10.0, 62, 64, ""), ("BE", 100, 20, 5, 10.0, 62, 64, ""),
          ("CE", -100, -90, 5, 10.0, 66, 68, ""), ("DA", 100, -90, 5, 10.0, 66, 68, ""),
          ("C", -40, -80, 4, 8.0, 67, 69, ""), ("E", 36, -76, 4, 8.0, 67, 69, ""),
          ("D", -28, -100, 3, 5.0, 68, 69, ""), ("D", 28, -100, 3, 5.0, 68, 69, ""),
          # 1.7: extra packs so every zone of the bigger level range is busy
          ("AB", -36, 30, 4, 8.0, 61, 62, ""), ("CB", 30, 20, 4, 8.0, 63, 64, ""),
          ("DE", -30, -40, 4, 8.0, 65, 66, "")]


def lv(r, x):
    """Maps a level on the chaos 60-70 scale onto the region's range."""
    return int(round(r["lo"] + (x - 60) * (r["hi"] - r["lo"]) / 10.0))


def col(c, a=None):
    return "Color(%s, %s, %s%s)" % (c[0], c[1], c[2], "" if a is None else ", %s" % a)


def v3(c):
    return "Vector3(%s, %s, %s)" % c


def place_levels(r):
    out = []
    for (x, z, rad, _k, _h) in PLACE_POS:
        lo, hi = 999, 0
        for sp in SPAWNS:
            if (sp[1] - x) ** 2 + (sp[2] - z) ** 2 <= (rad + 8) ** 2:
                lo, hi = min(lo, lv(r, sp[5])), max(hi, lv(r, sp[6]))
        out.append((lo, hi))
    out[5] = (r["hi"], r["hi"])
    return out


def region_script(r):
    e = r["env"]
    mob = lambda s: r["mobs"][s][0]
    lines = []
    lines.append("extends WildRegion")
    lines.append("## Region %d — «%s» (levels %d–%d), added in update 1.7. Generated by" % (r["order"] + 1, r["name"], r["lo"], r["hi"]))
    lines.append("## tools/gen/regions8.py: the camp in the south, zones of rising level")
    lines.append("## towards the boss arena in the north.")
    lines.append("const CAMP := Vector2(0, 72)")
    lines.append("")
    lines.append("")
    lines.append("func _init() -> void:")
    lines.append('\tregion_id = &"%s"' % r["id"])
    lines.append('\tmusic = &"%s"' % r["music"])
    lines.append("")
    lines.append("")
    lines.append("func _region_config() -> Dictionary:")
    lines.append("\treturn {")
    lines.append('\t\t"size": 320.0, "seed": %d, "grass": %s, "glitter": %s, "hill": 8.0, "border_height": 34.0,' % (r["seed"], r["grass"], r.get("glitter", 0.0)))
    lines.append('\t\t"water": true, "water_level": -0.9,')
    lines.append('\t\t"life": %s,' % r["life"])
    lines.append('\t\t"extra_flats": [{"pos": Vector2(-104, 92), "radius": 9.0, "height": -1.9, "blend": 5.0},')
    lines.append('\t\t\t{"pos": Vector2(108, -4), "radius": 8.0, "height": -1.9, "blend": 5.0},')
    lines.append('\t\t\t{"pos": Vector2(-30, -60), "radius": 6.0, "height": -1.9, "blend": 4.0}],')
    lines.append('\t\t"colors": {')
    lines.append('\t\t\t"grass_a": %s, "grass_b": %s, "dry_col": %s,' % (col(e["grass_a"]), col(e["grass_b"]), col(e["dry_col"])))
    lines.append('\t\t\t"path_col": %s, "rock_col": %s, "sand_col": %s,' % (col(e["path_col"]), col(e["rock_col"]), col(e["sand_col"])))
    lines.append('\t\t\t"flower_col": %s,' % col(e["flower_col"]))
    lines.append("\t\t},")
    mix = lambda a, b, t: tuple(round(a[i] * (1 - t) + b[i] * t, 3) for i in range(3))
    lines.append('\t\t"map_colors": {"low": %s, "high": %s, "flower": %s,' % (col(e["grass_a"]), col(e["grass_b"]), col(e["flower_col"])))
    lines.append('\t\t\t"sand": %s, "rock": %s, "path": %s,' % (col(e["sand_col"]), col(e["rock_col"]), col(e["path_col"])))
    lines.append('\t\t\t"water": %s, "deep": %s},' % (col(e["water"]), col(e["deep"])))
    lines.append('\t\t"water_colors": {"deep_color": %s, "shallow_color": %s,' % (col(e["deep"], 1.0), col(mix(e["water"], (1, 1, 1), 0.3), 1.0)))
    lines.append('\t\t\t"foam_color": %s, "wave_height": 0.06, "refraction": 0.0, "clarity": 0.2},' % col(mix(e["water"], (1, 1, 1), 0.7), 1.0))
    lines.append('\t\t"env": {"fog": %s, "fog_density": %s, "fog_sky": 0.55, "ambient": %s, "ambient_energy": %s,' % (col(e["fog"]), e["fog_density"], col(e["ambient"]), e["ambient_energy"]))
    lines.append('\t\t\t"sun": %s, "sun_energy": %s, "sun_rot": %s, "sunset": %s, "clouds": %s,' % (col(e["sun"]), e["sun_energy"], v3(e["sun_rot"]), e["sunset"], e["clouds"]))
    lines.append('\t\t\t"saturation": %s, "contrast": %s, "vol_fog": %s, "vol_fog_density": %s, "glow": %s, "day": %s},' % (e["saturation"], e["contrast"], col(e["vol_fog"]), e["vol_fog_density"], e["glow"], e["day"]))
    lines.append('\t\t"glow": %s,' % col(e["glow_col"]))
    cid, cname, cacc, cxp = r["camp"]
    lines.append('\t\t"camp": {"pos": CAMP, "name": "%s", "sub": "торговец, кузнец, жрица, склад", "accent": %s, "xp": %d},' % (cname, col(cacc), cxp))
    lines.append('\t\t"npcs": [')
    offs = [((-7, -6), 49.0, "[]"), ((8, 4), -117.0, '["shop_gear"]'), ((-10, 2), 101.0, '["forge"]'),
            ((5, -8), -32.0, '["shop_potions", "alchemy"]'), ((3, -2), -56.0, '["blessings"]')]
    roles = [None, ("Снаряжение", "archer"), ("Кузня", "berserker"), ("Зелья и травы", "mage"), ("Благословения", "druid")]
    for i, n in enumerate(r["npcs"]):
        (ox, oz), rot, sv = offs[i]
        if i == 0:
            nid, nname, ntitle, ncls, g, hs, hc, sc, ec, line = n
            look = '{"gender": "%s", "hair_style": %d, "hair_color": "%s", "skin_color": "%s", "eye_color": "%s"}' % (g, hs, hc, sc, ec)
        else:
            nid, nname, g, hs, hc, sc, line = n
            ntitle, ncls = roles[i]
            look = '{"gender": "%s", "hair_style": %d, "hair_color": "%s", "skin_color": "%s"%s}' % (g, hs, hc, sc, ', "body": "sturdy"' if i == 2 and g == "male" else "")
        lines.append('\t\t\t[&"%s", "%s", "%s", &"%s",' % (nid, nname, ntitle, ncls))
        lines.append("\t\t\t\t%s," % look)
        lines.append('\t\t\t\tVector2(%d, %d), %s, %s, "%s"],' % (ox, oz, rot, sv, line))
    lines.append("\t\t],")
    lines.append('\t\t"places": [')
    lvls = place_levels(r)
    for i, (pid, pname, style) in enumerate(r["places"]):
        x, z, rad, kind, h = PLACE_POS[i]
        extra = ""
        if i == 0:
            extra = ', "sand": true'
        elif i == 1:
            extra = ', "rock": true'
        elif i == 2:
            extra = ', "bend": -1, "chest": [&"chest_common", %d]' % lv(r, 64)
        elif i == 3:
            extra = ', "rock": true, "chest": [&"chest_crypt", %d, true]' % lv(r, 66)
        elif i == 4:
            extra = ', "sand": true, "chest": [&"chest_crypt", %d]' % lv(r, 67)
        else:
            extra = ', "rock": true'
        xp = cxp + 40 + i * 20
        lo, hi = lvls[i]
        lines.append('\t\t\t{"id": &"%s", "name": "%s", "pos": Vector2(%d, %d), "radius": %s.0, "style": "%s", "kind": &"%s", "height": %s, "xp": %d, "levels": Vector2i(%d, %d)%s},'
                     % (pid, pname, x, z, rad, style, kind, h, xp, lo, hi, extra))
    lines.append("\t\t],")
    lines.append('\t\t"spawns": [')
    for slots, x, z, cnt, rad, a, b, extra in SPAWNS:
        ids = ", ".join('"%s"' % mob(s) for s in slots)
        lines.append("\t\t\t[[%s], %d, %d, %d, %s, %d, %d%s]," % (ids, x, z, cnt, rad, lv(r, a), lv(r, b), (", " + extra) if extra else ""))
    lines.append("\t\t],")
    lines.append('\t\t"boss": {"id": &"%s", "place": &"%s", "level": %d},' % (mob("boss"), r["places"][5][0], r["hi"]))
    lines.append('\t\t"herbs": [Vector2(-30, 40), Vector2(30, 30), Vector2(-90, 60), Vector2(96, 70), Vector2(-40, -10), Vector2(40, -10),')
    lines.append('\t\t\tVector2(-96, -40), Vector2(96, -50), Vector2(-20, -60), Vector2(20, -120), Vector2(-60, 96), Vector2(60, 95)],')
    trees, dens, cover, cch = r["flora"]
    lines.append('\t\t"flora": {"trees": %s, "tree_density": %s, "edge_trees": 0.35,' % (trees, dens))
    lines.append('\t\t\t"tree_scale": Vector2(1.0, 1.4), "rocks": 0.14,')
    lines.append('\t\t\t"cover": %s, "cover_chance": %s, "cover_step": 3.0},' % (cover, cch))
    lines.append('\t\t"ambient": {"color": %s, "count": 30, "size": 0.08, "life": 5.5, "velocity": %s,' % (col(e["ambient_col"]), v3(e["amb_vel"])))
    lines.append('\t\t\t"gravity": %s, "height": 1.2},' % v3(e["amb_grav"]))
    lines.append("\t}")
    return "\n".join(lines) + "\n"


def setline(s, key, val):
    pat = re.compile(r"^%s = .*$" % re.escape(key), re.M)
    assert pat.search(s), key
    return pat.sub(lambda m: "%s = %s" % (key, val), s, count=1)


def monsters(r, idx):
    made = []
    for slot, src_id in TEMPLATE.items():
        nid, nname, tint = r["mobs"][slot]
        s = open(P("resources", "monsters", src_id + ".tres"), encoding="utf-8").read()
        s = setline(s, "id", '&"%s"' % nid)
        s = setline(s, "display_name", '"%s"' % nname)
        s = setline(s, "tint", col(tint, 1))
        bh = float(re.search(r"^base_hp = ([\d.]+)$", s, re.M).group(1))
        s = setline(s, "base_hp", "%.1f" % (bh * (1.0 + 0.12 * idx)))
        res = "{\n" + ",\n".join('&"%s": %s' % kv for kv in r["res"].items()) + "\n}"
        s = re.sub(r"^resistances = \{.*?\n\}", "resistances = " + res, s, count=1, flags=re.M | re.S)
        if slot == "boss":
            s = setline(s, "loot_table", '&"%s"' % nid)
            s = setline(s, "damage_type", '&"%s"' % r["boss_dmg"])
            s = s.replace('"summon": "void_hound"', '"summon": "%s"' % r["mobs"]["A"][0])
        else:
            s = setline(s, "loot_table", '&"%s"' % r["id"])
        s = re.sub(r"load_steps=\d+ ", "", s, count=1)
        open(P("resources", "monsters", nid + ".tres"), "w", encoding="utf-8").write(s)
        made.append(nid)
    return made


def loot(r, idx):
    lt = open(P("resources", "loot_tables", "chaos.tres"), encoding="utf-8").read()
    lt = setline(lt, "id", '&"%s"' % r["id"])
    lt = setline(lt, "gold_mult", str(round(2.4 + 0.5 * idx, 2)))
    lt = setline(lt, "rarity_bonus", str(round(1.2 + 0.25 * idx, 2)))
    open(P("resources", "loot_tables", r["id"] + ".tres"), "w", encoding="utf-8").write(lt)
    bt = open(P("resources", "loot_tables", "world_eater.tres"), encoding="utf-8").read()
    bid = r["mobs"]["boss"][0]
    bt = setline(bt, "id", '&"%s"' % bid)
    bt = setline(bt, "gold_mult", str(round(10.0 + 2.0 * idx, 1)))
    bt = setline(bt, "rarity_bonus", str(round(3.6 + 0.3 * idx, 2)))
    open(P("resources", "loot_tables", bid + ".tres"), "w", encoding="utf-8").write(bt)


def xp_to_next(level):
    return int(120.0 * level ** 1.55 + 60.0 * level)


def quests(r):
    giver = r["npcs"][0][0]
    targets = [(r["mobs"]["A"][0], "kill", 20), (r["mobs"]["C"][0], "kill", 16), (r["mobs"]["boss"][0], "boss", 1)]
    lvls = [r["lo"], lv(r, 63), lv(r, 67)]
    prev = []
    for i, (qid, title, desc, obj, done) in enumerate(r["quests"]):
        target, kind, count = targets[i]
        ml = lvls[i]
        xp = int(xp_to_next(ml) * (2.2 if i < 2 else 5.5))
        gold = int(300 * ml * (1 if i < 2 else 3))
        t = '[gd_resource type="Resource" script_class="QuestData" format=3]\n\n[ext_resource type="Script" path="res://scripts/data/quest_data.gd" id="1_q"]\n\n[resource]\nscript = ExtResource("1_q")\n'
        t += 'id = &"%s"\ntitle = "%s"\ndescription = "%s"\nobjective = "%s"\n' % (qid, title, desc, obj)
        if kind != "kill":
            t += 'kind = &"%s"\n' % kind
        t += 'target = &"%s"\n' % target
        if count > 1:
            t += "count = %d\n" % count
        t += 'giver = &"%s"\nrequires = PackedStringArray(%s)\nmin_level = %d\nxp_reward = %d\ngold_reward = %d\nitem_rewards = PackedStringArray("@equipment")\nreward_rarity = %d\ncompletion_text = "%s"\n' % (
            giver, ", ".join('"%s"' % q for q in prev), ml, xp, gold, 5 if i == 2 else 4, done)
        open(P("resources", "quests", qid + ".tres"), "w", encoding="utf-8").write(t)
        prev = [qid]


for idx, r in enumerate(REGIONS, start=1):
    open(P("scripts", "world", r["id"] + ".gd"), "w", encoding="utf-8").write(region_script(r))
    open(P("scenes", "worlds", r["id"] + ".tscn"), "w", encoding="utf-8").write(
        '[gd_scene format=3]\n\n[ext_resource type="Script" path="res://scripts/world/%s.gd" id="1_world"]\n\n[node name="%s" type="Node3D"]\nscript = ExtResource("1_world")\n' % (r["id"], r["cls"]))
    open(P("resources", "regions", r["id"] + ".tres"), "w", encoding="utf-8").write(
        '[gd_resource type="Resource" script_class="RegionData" format=3]\n\n[ext_resource type="Script" path="res://scripts/data/region_data.gd" id="1_rd"]\n\n[resource]\nscript = ExtResource("1_rd")\n'
        'id = &"%s"\ndisplay_name = "%s"\ndescription = "%s"\nmin_level = %d\nmax_level = %d\nscene_path = "res://scenes/worlds/%s.tscn"\ncolor = %s\nboss_name = "%s"\norder = %d\n'
        % (r["id"], r["name"], r["desc"], r["lo"], r["hi"], r["id"], col(r["color"], 1), r["mobs"]["boss"][1], r["order"]))
    print(r["id"], monsters(r, idx))
    loot(r, idx)
    quests(r)
