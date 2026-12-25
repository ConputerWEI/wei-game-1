extends Control

## 简化大地图（三节点：青溪镇 / 青溪竹林 · 雁回渡 / 远行试玩结语）。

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
	_btn_departure.text = "远行（试玩结语）" if dep_ok else "远行（需先完成渡口并回镇交差）"

	var clue_txt: String = "暂未获得渡口线索"
	if GameState.clue_unlocked == "wudang_cipher":
		clue_txt = "武当接头暗号（守渡线）"
	elif GameState.clue_unlocked == "luoyang_rubbing":
		clue_txt = "洛阳票号拓印（截账线）"
	_status_label.text = "主角：%s  |  当前阶段：%s  |  线索：%s" % [GameState.player_name, GameState.get_quest_objective(), clue_txt]


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.11, 0.13, 0.12, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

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
	title.text = "山河舆图 · 序章区域（青溪一带）"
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
	btn_reload_auto.pressed.connect(_on_reload_auto_pre_ferry)
	ebtns.add_child(btn_reload_auto)

	var btn_back: Button = Button.new()
	btn_back.text = "返回青溪镇"
	btn_back.pressed.connect(func() -> void: EventBus.scene_change_requested.emit("qixi_town", "inn"))
	ebtns.add_child(btn_back)


func _show_ending() -> void:
	_ending_panel.visible = true
	if GameState.clue_unlocked == "wudang_cipher":
		_ending_body.text = "【序章 · 雁回渡 · 守渡线完】\n%s 带着缺口白碗与武当接头暗号踏上北行山路。第二幕开启时，武当山门自有人替你作保；至于那本沉入芦花荡的渡账，终会在江湖深处再现。" % GameState.player_name
	else:
		_ending_body.text = "【序章 · 雁回渡 · 截账线完】\n%s 收好洛阳票号的暗章拓印，顺着父亲留下的半个手印西行。第二幕开启时，洛阳旧库的大门将为你打开；而被转送外地疗伤的阿九，来日或有重逢之期。" % GameState.player_name


func _on_reload_auto_pre_ferry() -> void:
	var res: Dictionary = GameState.load_slot(GameState.AUTO_PRE_FERRY_SLOT)
	if bool(res.get("ok", false)):
		EventBus.toast_requested.emit("已回到选船前的渡口自动档。")
		EventBus.scene_change_requested.emit("qixi_bamboo", "entry")
	else:
		EventBus.toast_requested.emit("未找到渡前自动档。")
