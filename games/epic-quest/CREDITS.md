# EPIC QUEST — ПУТЬ ГЕРОЯ

Фэнтезийная Action-RPG на Godot 4.7. Вертикальный срез: Изумрудные луга и город Дубрава.

## Код, данные, шейдеры, звуковой синтез
Написаны специально для этого проекта (GDScript, Godot Shading Language, Python).

## 3D-модели и анимации (CC0 1.0, общественное достояние)
- KayKit Character Pack: Adventurers и Skeletons — Kay Lousberg (kaylousberg.com). Герои, модульная броня, оружие, скелеты, общая библиотека анимаций.
- KayKit Medieval Hexagon Pack — Kay Lousberg. Здания и деревенские декорации.
- KayKit Dungeon Remastered — Kay Lousberg. Сундуки, факелы, детали склепа и арены.
- Quaternius Ultimate Monsters — Quaternius (quaternius.com). Слаймы, орки, дракон.
- Quaternius Stylized Nature MegaKit — Quaternius. Деревья, кусты, трава, цветы, камни.
- Существа OpenGameArt (CC0) — авторы с OpenGameArt.org.
- Quaternius Modular Character Outfits — Fantasy (CC0, выпуск до 28.08.2026; через Mesh2Motion/mesh2motion-assets). Тела героев, наряды «Следопыт» и «Крестьянин», головы, причёски, борода, уши, плащ.
- Quaternius Universal Animation Library 1 и 2 — Standard (CC0). Основа 62 анимаций героев (перенесены на скелет героев с исправленной осанкой скриптом tools/art/build_heroes.py).

## Героини (CC BY 4.0, creativecommons.org/licenses/by/4.0)
- «Vampire Hunter Lisa» — UFRE Studio (sketchfab.com/ufrestudio). Модель Лизы, героини-мага; наряды стихий, риг и перенос анимаций выполнены для игры.
- «Valkyrie: Crimson Herald - PBR Game Character» — 3d Models (sketchfab.com/junaid41). Модель Валькирии, героини-рыцаря; риг, веса, цепочки плаща и перенос анимаций выполнены для игры (tools/art/mage_ref/valk_rig.py).
- «Dark Fantasy Demon Queen» — ItsKrish7 (sketchfab.com/ItsKrish7, sketchfab.com/3d-models/dark-fantasy-demon-queen-cf6d025aa12249c48eb6bd5058f8cfe7). Модель Королевы демонов, героини-ассасина; скелет, веса, кости крыльев, хвоста и юбки и перенос анимаций выполнены для игры (tools/art/mage_ref/demon_rig.py).

## Портреты и арт классов

`assets/portraits/*.jpg` и `assets/art/heroes/*.jpg` — рендеры самих игровых
моделей героев (Blender Cycles, скрипты tools/art/hero_export.gd и
tools/art/render_heroes.py). Текстуры кожи, лица, макияжа и нарядов нарисованы
процедурно скриптом tools/art/hero_textures.py.

## Звуки
- Kenney RPG Audio и Interface Sounds — Kenney (kenney.nl), CC0 1.0.
- Остальные эффекты (удары, заклинания, рёв дракона, музыкальные петли) синтезированы скриптом tools/synth_sounds.py.

## Шрифты (SIL Open Font License 1.1)
- Philosopher — Jovanny Lemonad.
- PT Sans — ParaType.
- Ruslan Display — Denis Masharov.
- DejaVu Sans (символы: стрелки, звёзды, значки; свободная лицензия Bitstream Vera / DejaVu) — DejaVu fonts team.
Тексты лицензий лежат в assets/fonts/.

## Движок
Godot Engine 4.7 — лицензия MIT, © Juan Linietsky, Ariel Manzur и участники Godot Engine.

Спасибо, что играете!
