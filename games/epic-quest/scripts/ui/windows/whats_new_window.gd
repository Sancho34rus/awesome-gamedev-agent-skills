extends UiWindow
## "Что нового": patch notes of the current update. Opened from the main menu
## (the button carries a red dot until the notes were read once) and from
## the pause menu.

const VERSION := "1.6"
const TITLE := "Обновление 1.6 — «Живые краски»"
const NOTES := [
	["Новые иконки предметов", "Все 69 иконок предметов, умений и талантов перерисованы: объёмный металл с бликами, дерево с волокнами, кожа, ткань, светящиеся камни, стеклянные зелья. Цвет предмета окрашивает его камни и ткань, у вещей II–VI ранга — самоцвет ранга в углу, у легендарных — искры по углам."],
	["Монстры стали живыми", "Волки получили шерсть с подпалинами и светлым брюхом, драконы — чешую с перламутровым отливом, слизни — блестящий полупрозрачный гель с пузырьками и внутренним свечением, орки — пятнистую кожу, скелеты — потрескавшуюся кость. У элитных монстров и боссов горят глаза."],
	["Объём и тени на моделях", "Героям, монстрам и оружию запечено фоновое затенение: складки одежды, швы доспехов, подмышки и низ крыльев теперь в мягкой тени, модели выглядят как расписанные миниатюры."],
	["Снаряжение рангов на герое", "Ранг II — гравировка, III — светящиеся руны, IV — огненные прожилки, V — мерцающие звёзды, VI — золотая филигрань и божественный отблеск. Видно на доспехах, на оружии в руках и на добыче, лежащей на земле."],
	["Бестиарий", "Новое окно в меню паузы: все роды монстров, число побед, сопротивления и тип урона. За 20/75/250/800 побед над родом — ранг знатока: +3% урона по роду и −3% получаемого от него урона за ранг, плюс награда золотом."],
	["Прочее", "Окно «Что нового», обновлённая версия в главном меню, иконки рисуются с мип-уровнями (чёткие на телефоне и 4K)."],
]


func _init() -> void:
	super._init()
	window_title = "Что нового"
	panel_size = Vector2(1000, 720)
	show_gold = false


func _build(_ctx: Variant) -> void:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	var v := UiTheme.vbox(12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	var t := UiTheme.label(TITLE, 26, UiTheme.GOLD, &"title")
	t.name = "UpdateTitle"
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	for n: Array in NOTES:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UiTheme.box(Color(0.08, 0.07, 0.16, 0.88), Color(0.7, 0.58, 1.0, 0.5), 2, 12, 0, 12))
		v.add_child(p)
		var r := UiTheme.rich()
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.text = "[font_size=%d][b][color=#ffd36a]%s[/color][/b][/font_size]\n%s" % [UiTheme.fs(21), n[0], n[1]]
		p.add_child(r)
	if Settings.seen_update != VERSION:
		Settings.seen_update = VERSION
		Settings.save_settings()


static func is_unread() -> bool:
	return Settings.seen_update != VERSION
