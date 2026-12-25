extends Control

## 序章四处入口，选择三汊驿继续第一章。

var _status_label: Label
var _btn_bamboo: Button
var _btn_departure: Button
var _ending_panel: PanelContainer
var _ending_body: Label


func _ready() -> void:
	theme = WuxiaTheme.create_theme()
	_build_ui()
	EventBus.state_changed.connect(refresh_from_state)
	refresh_from_state()


func refresh_from_state() -> void:
	var bamboo_ok: bool = bool(GameState.flags.get("bamboo_unlocked", false))
	var dep_ok: bool = bool(GameState.flags.get("departure_unlocked", false))
	_btn_bamboo.disabled = not bamboo_ok
	_btn_bamboo.text = "青溪竹林 · 雁回渡" if bamboo_ok else "青溪竹林（需先完成驿站剧情）"
	_btn_departure.disabled = not dep_ok
	_btn_departure.text = "远行（序章结语）" if dep_ok else "远行（需先完成渡口并回镇交差）"

	var clue_txt: String = "暂未获得渡口线索"
	if GameState.clue_unlocked == "wudang_cipher":
		clue_txt = "武当接头暗号（守渡线）"
	elif GameState.clue_unlocked == "luoyang_rubbing":
		clue_txt = "洛阳票号拓印（截账线）"
	_status_label.text = "%s　·　%s" % [GameState.player_name, clue_txt]


# 舆图底色。按视口一次绘制，窗口尺寸变化后重画，不在每帧更新。
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#7c6246"))
	var moon := Vector2(size.x * 0.80, size.y * 0.235)
	draw_circle(moon, 68.0, Color("#fcdea2"))
	for i in range(6):
		draw_line(moon + Vector2(-126+i*16, 11+8*i), moon+Vector2(165-i*12,11+8*i), Color("#b9967488"), 3.0+i)
	var inks := [Color("#68553e"), Color("#4e4234"), Color("#373128"), Color("#221c18")]
	for i in range(inks.size()):
		var ridge := PackedVector2Array([Vector2(0.0, size.y)])
		for x in range(0, ceili(size.x)+9, 8):
			var t := x*0.0103 + i*2.55
			var h := 54.0*sin(t) + 25.0*cos(t*2.3) + 11.0*sin(t*6.7) + 4.0*cos(t*13.7)
			ridge.append(Vector2(x, size.y*(0.34 + i*0.155) + h))
		ridge.append(Vector2(ceilf(size.x)+8, size.y))
		draw_colored_polygon(ridge, inks[i])
	var garden := preload("res://world/garden.png")
	var props := preload("res://world/qixi_street.gd")
	draw_texture_rect_region(garden, Rect2(-124,size.y-760,682,692), props.GARDEN_RECTS[props.BAMBOO], Color("#819290"))
	draw_texture_rect_region(garden, Rect2(size.x-454,size.y-523,612,560), props.GARDEN_RECTS[props.MAPLE], Color("#966f56"))
	for edge: int in [0, 1]:
		var x := (size.x-558.0)*edge
		draw_texture_rect_region(garden, Rect2(x-72,size.y-315,696,434), props.GARDEN_RECTS[props.ROCK], Color("#636a62"))
	draw_line(Vector2(60,size.y-74),Vector2(size.x-60,size.y-74),Color("#ab8755"),2.0)


func _build_ui() -> void:
	resized.connect(queue_redraw)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(980, 520)
	center.add_child(card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 22)
	card.add_child(vbox)

	var title: Label = Label.new()
	title.text = "山河舆图　·　青溪"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", WuxiaTheme.GOLD_BRIGHT)
	vbox.add_child(title)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_color_override("font_color", WuxiaTheme.MUTED_TEXT)
	vbox.add_child(_status_label)

	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 30)
	vbox.add_child(row)

	var btn_town: Button = Button.new()
	btn_town.text = "青溪镇"
	btn_town.custom_minimum_size = Vector2(240, 110)
	btn_town.pressed.connect(func() -> void: EventBus.scene_change_requested.emit("qixi_town", "east_gate"))
	row.add_child(btn_town)

	_btn_bamboo = Button.new()
	_btn_bamboo.custom_minimum_size = Vector2(280, 110)
	_btn_bamboo.pressed.connect(func() -> void: EventBus.scene_change_requested.emit("qixi_bamboo", "entry"))
	row.add_child(_btn_bamboo)

	_btn_departure = Button.new()
	_btn_departure.custom_minimum_size = Vector2(260, 110)
	_btn_departure.pressed.connect(_show_ending)
	row.add_child(_btn_departure)
	var post := Button.new()
	post.text = "第一章 · 三汊驿" if GameState.chapter.is_empty() else "回到三汊驿"
	post.custom_minimum_size = Vector2(235,110)
	post.disabled = GameState.quest_stage != "reported"
	if not post.disabled:
		post.add_theme_stylebox_override("normal",WuxiaTheme.create_button_style(Color("#9c3824"),WuxiaTheme.GOLD_BRIGHT))
	post.pressed.connect(func() -> void: GameState.enter_posthouse())
	row.add_child(post)

	_ending_panel = PanelContainer.new()
	_ending_panel.visible = false
	vbox.add_child(_ending_panel)

	var ev: VBoxContainer = VBoxContainer.new()
	ev.add_theme_constant_override("separation", 12)
	_ending_panel.add_child(ev)

	_ending_body = Label.new()
	_ending_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ev.add_child(_ending_body)

	var ebtns: HBoxContainer = HBoxContainer.new()
	ebtns.alignment = BoxContainer.ALIGNMENT_END
	ebtns.add_theme_constant_override("separation", 16)
	ev.add_child(ebtns)

	var btn_reload_auto: Button = Button.new()
	btn_reload_auto.text = "读取渡前自动档 · 体验另一条路线"
	btn_reload_auto.visible = GameState.chapter.is_empty()
	btn_reload_auto.pressed.connect(_on_reload_auto_pre_ferry)
	ebtns.add_child(btn_reload_auto)

	var btn_back: Button = Button.new()
	btn_back.text = "返回青溪镇"
	btn_back.pressed.connect(func() -> void: EventBus.scene_change_requested.emit("qixi_town", "inn"))
	ebtns.add_child(btn_back)


func _show_ending() -> void:
	_ending_panel.visible = true
	_status_label.text = "一舟载客，江湖路远"
	if GameState.clue_unlocked == "wudang_cipher":
		_ending_body.text = "【序章 · 雁回渡 · 守渡线完】\n%s把白碗搁在讣帖上。碗沿那道豁口，正对着“尘”字断开的末横。\n他收起碗。去武当之前，还得在三汊驿换马。等挑灯的人来了，得问问他，这盏灯是替谁留的。" % GameState.player_name
	else:
		_ending_body.text = "【序章 · 雁回渡 · 截账线完】\n%s将拓印和讣帖并在灯下。两个“尘”字，末横都断在同一处。\n洛阳票号认印。去洛阳前，先到三汊驿打听，上月初七伸手领钱的是谁？" % GameState.player_name


func _on_reload_auto_pre_ferry() -> void:
	if not GameState.chapter.is_empty():
		return
	var res: Dictionary = GameState.load_slot(GameState.AUTO_PRE_FERRY_SLOT)
	if bool(res.get("ok", false)):
		EventBus.toast_requested.emit("已回到选船前的渡口自动档。")
		EventBus.scene_change_requested.emit("qixi_bamboo", "entry")
	else:
		EventBus.toast_requested.emit("未找到渡前自动档。")
