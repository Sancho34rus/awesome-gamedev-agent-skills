extends UiWindow
## "Что нового": patch notes of the current update. Opened from the main menu
## (the button carries a red dot until the notes were read once) and from
## the pause menu.

const VERSION := "1.8"
const TITLE := "Обновление 1.8 — «Новые лица»"
const NOTES := [
	["Новые герои всех классов", "Все шесть классов, женщины и мужчины, получили новые модели в стиле «Лесной сказки» и «Тёмной эльфийки»: живые лица с тонкими бровями домиком, глаза с бликом, ровная осанка без «горба» в беге, ходьбе и бою. 62 новых анимации, удары совпадают с моментом попадания."],
	["Редактор внешности", "Четыре вкладки — Облик, Лицо, Волосы, Наряд. Расы в один клик: человек, лесной эльф, тёмный эльф. 6 причёсок для каждого пола, 10 цветов волос и глаз, светящиеся глаза, макияж и цвет губ, брови, уши, борода и усы, боевая раскраска, руны и веснушки, рост, телосложение, цвета снаряжения и украшения: венок, диадема, обруч, серьги. При работе с лицом и волосами камера сама подъезжает крупным планом."],
	["Отменить и показать приёмы", "Кнопка «Отменить» возвращает до 30 прошлых шагов — удачная случайная внешность больше не теряется. «Показать приёмы» по очереди показывает все умения класса с названиями."],
	["Шлем можно скрыть", "В окне персонажа появилась кнопка «Шлем»: скрыть надетый шлем и показать причёску, не теряя его характеристик. То же — в редакторе."],
	["Жители городов", "Все торговцы, кузнецы, жрицы и другие жители теперь на новых моделях: мужчины и женщины, эльфы и люди, у каждого своё лицо, причёска, борода и наряд."],
	["Портреты и арт", "Новые портреты в HUD и на карточках классов, новый арт героев в окнах персонажа и навыков — это рендеры самих игровых моделей."],
	["Уклонение", "Перекат вбок разворачивает героя по направлению броска, назад — отскок. Анимация полностью укладывается во время рывка."],
	["Оружие", "Посохи и двуручное оружие держатся под углом и отведены от лица; рогатая шапка берсерка больше не закрывает глаза."],
	["Старые сохранения", "Сохранения прошлых версий загружаются: причёска, борода и украшения подбираются максимально похожими на прежние."],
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
