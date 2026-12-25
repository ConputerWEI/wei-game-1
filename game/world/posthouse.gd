extends Control
## 三汊驿。布景与人物只在切换叙事状态时重绘，飘纸单独更新。
const Street := preload("res://world/qixi_street.gd")
const CAST := preload("res://world/travellers.png")
const DESIGN := Vector2(1920, 1080)
const GOLD := Color("#ebc47d")
const PAPER := Color("#fff2d5")
const INK := Color("#39281c")
const SHADE := Color("#16202f93")
const PLACES := {
	"驿馆": [1, 0, 2], "后厨": [3, 1, 0], "棺材铺": [3, 2, 1],
	"纸扎铺": [2, 1, 0], "车马棚": [1, 3, 2]
}
const PEOPLE := {
	"礼房先生": 7, "老船工": 47, "账房": 5, "端菜的孩子": 9,
	"厨娘": 6, "桑禾": 15, "燕师傅": 44, "赶车姑娘": 19, "老镖师": 44
}
const HOSTS := {"驿馆": 7, "后厨": 6, "棺材铺": 15, "车马棚": 44, "纸扎铺": 44}
const SPOTS := {
	"tables": Vector2(509, 527), "child": Vector2(1466, 437),
	"kitchen": Vector2(1560, 298), "sides": Vector2(258, 346),
	"s01": Vector2(550, 368), "s02": Vector2(1482, 360), "s03": Vector2(240, 425),
	"coffin": Vector2(607, 418), "enter": Vector2(956, 358)
}

var _stage := Node2D.new()
var _walker := Node2D.new()
var _feet := Vector2(852,657)
var _stride := 0.0
var _frame := 2
var _flip := false
var _nearest := -1
var _world_font := WuxiaTheme.create_cjk_font()
var _breeze := Node2D.new()
var _serif := WuxiaTheme.serif_font()
var _title: Label
var _goal: Label
var _place: Label
var _speaker: Label
var _body: Label
var _buttons: Array[Button] = []
var _markers: Array[Button] = []
var _actions: Array = []
var _locked := false
var _busy := false
var _next_press: int = 0
var _cursor: int = 0
var _time := 0.0
var _scene := "驿馆"
var _voice := ""
var _normal := WuxiaTheme.create_button_style(INK, Color("#a88554"))
var _focus := WuxiaTheme.create_button_style(Color("#91432f"), GOLD)


func _ready() -> void:
	theme = WuxiaTheme.create_theme()
	add_child(_stage)
	_stage.draw.connect(_paint)
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stage.add_child(_walker)
	_walker.draw.connect(_draw_walker)
	_stage.add_child(_breeze)
	_breeze.draw.connect(_wind)
	resized.connect(_fit)
	_fit()
	_build_panel()
	refresh_from_state()


func _fit() -> void:
	_stage.scale = Vector2.ONE * minf(size.x / DESIGN.x, size.y / DESIGN.y)
	_stage.position = ((size - DESIGN * _stage.scale) * 0.5).round()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#1e3536"))


func _build_panel() -> void:
	_title = _label(Rect2(72, 118, 475, 55), 33, PAPER, true)
	_place = _label(Rect2(1368, 120, 456, 52), 31, GOLD, true)
	_place.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_speaker = _label(Rect2(99, 771, 340, 57), 37, INK, true)
	_goal = _label(Rect2(823, 779, 993, 44), 25, Color("#875030"))
	_goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_body = _label(Rect2(99, 830, 1716, 94), 29, Color("#32251a"))
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_theme_constant_override("line_spacing", 4)
	_normal.content_margin_left = 54
	_focus.content_margin_left = 54
	for i: int in range(4):
		var choice := Button.new()
		choice.focus_mode = Control.FOCUS_NONE
		choice.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		choice.add_theme_stylebox_override("hover", _focus)
		choice.add_theme_stylebox_override("pressed", _focus)
		choice.add_theme_color_override("font_hover_color", PAPER)
		choice.add_theme_color_override("font_color", PAPER)
		choice.pressed.connect(_choose.bind(i))
		choice.mouse_entered.connect(_point.bind(i))
		_stage.add_child(choice)
		_buttons.append(choice)
		var key := Label.new()
		key.position = Vector2(16, 13)
		key.size = Vector2(36, 40)
		key.text = str(i + 1)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key.add_theme_color_override("font_color", GOLD)
		key.add_theme_font_size_override("font_size", 23)
		choice.add_child(key)
		var mark := Button.new()
		mark.focus_mode = Control.FOCUS_NONE
		mark.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mark.text = key.text
		mark.add_theme_font_size_override("font_size", 23)
		for state: String in ["normal", "hover", "pressed"]:
			var style := WuxiaTheme.create_button_style(INK if state == "normal" else Color("#91432f"), GOLD)
			style.set_corner_radius_all(24)
			style.set_border_width_all(2)
			style.set_content_margin_all(0)
			mark.add_theme_stylebox_override(state, style)
		mark.size = Vector2(46, 46)
		mark.pressed.connect(_choose.bind(i))
		mark.mouse_entered.connect(_point.bind(i))
		_stage.add_child(mark)
		_markers.append(mark)


func _label(rect: Rect2, font_size: int, tint: Color, serif: bool = false) -> Label:
	var label := Label.new()
	_stage.add_child(label)
	label.position = rect.position
	label.size = rect.size
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	if serif:
		label.add_theme_font_override("font", _serif)
	return label


func refresh_from_state() -> void:
	var view: Dictionary = GameState.chapter_view()
	if _scene != view.get("place", "驿馆"):
		_feet = Vector2(852,657)
		_frame = 2
		_flip = false
	_nearest = -1
	_scene = view.get("place", "驿馆")
	_voice = view.get("speaker", "旁白")
	_title.text = view.get("title", "活人的丧席")
	_goal.text = view.get("goal", "")
	_place.text = "三汊驿　·　" + _scene
	_speaker.text = _voice
	_body.text = view.get("body", "")
	_actions = view.get("actions", [])
	var count := mini(_actions.size(), _buttons.size())
	var width := minf(611, (1724.0 - (count - 1) * 16.0) / maxi(1, count))
	for i: int in range(_buttons.size()):
		var choice := _buttons[i]
		var mark := _markers[i]
		choice.visible = i < count
		mark.visible = false
		if not choice.visible:
			continue
		var action: Dictionary = _actions[i]
		choice.text = action.label
		choice.add_theme_font_size_override("font_size", 21 if count == 4 and choice.text.length() > 13 else 25)
		choice.size = Vector2(width, 67)
		choice.position = Vector2(1822 - width - (count - i - 1) * (width + 16), 941)
		if SPOTS.has(action.id):
			mark.visible = true
			mark.position = SPOTS[action.id] - mark.size * 0.5
			mark.tooltip_text = action.label
	_focus_choice(0)
	_stage.queue_redraw()
	_walker.queue_redraw()
	_breeze.queue_redraw()


func set_input_locked(locked: bool) -> void:
	_locked = locked
	set_process(not locked)
	for i: int in range(_buttons.size()):
		_buttons[i].disabled = locked
		_markers[i].disabled = locked


func _point(i: int) -> void:
	if not _locked:
		_focus_choice(i)


func _focus_choice(index: int) -> void:
	_cursor = index
	for i: int in range(_buttons.size()):
		_buttons[i].add_theme_stylebox_override("normal", _focus if i == index else _normal)


func _choose(index: int) -> void:
	if _locked or _busy or index < 0 or index >= _actions.size() or Time.get_ticks_msec() < _next_press:
		return
	# chapter_action 会同步刷新剧情或切走场景，派发前先锁住本次输入。
	_busy = true
	_next_press = Time.get_ticks_msec() + 180
	GameState.chapter_action(_actions[index].id)
	_busy = false


func _unhandled_input(event: InputEvent) -> void:
	if _locked or _actions.is_empty() or not event is InputEventKey or not event.pressed or event.echo:
		return
	var count := mini(_actions.size(), _buttons.size())
	var key: int = event.keycode
	if key in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		get_viewport().set_input_as_handled()
		_focus_choice(posmod(_cursor + (-1 if key in [KEY_LEFT, KEY_UP] else 1), count))
	elif key >= KEY_1 and key < KEY_1 + count:
		get_viewport().set_input_as_handled()
		_choose(key - KEY_1)
	elif key in [KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_SPACE]:
		get_viewport().set_input_as_handled()
		_choose(_cursor)


func _process(delta: float) -> void:
	_walk_room(delta)
	_time += delta
	_breeze.queue_redraw()


func _wind() -> void:
	for i: int in range(14):
		var t := fmod(_time * 0.10 + 0.37 * i, 1.0)
		var p := Vector2(fmod(i * 267 + t * 362 + 31 * sin(9 * t + i), 1920), 94 + 630 * t)
		var d := Vector2(6 * cos(t * 21 + i), 3)
		_breeze.draw_line(p - d, p + d, Color("#ffefc1bb") if i % 3 else Color("#d6984c99"), 3)


func _paint() -> void:
	_backdrop()
	match _scene:
		"后厨":
			_feast(Vector2(586, 620), 1.25)
			_feast(Vector2(1368, 577), 1.18)
			_prop(Street.CART, 345, 661, 249)
			_prop(Street.STALL, 1662, 600, 358)
		"棺材铺":
			_workshop()
		"纸扎铺":
			_paper_shop()
		"车马棚":
			_yard()
		_:
			_banquet()
	# 人物只取原图集的独立帧，朝向与左右站位一致。
	var actor: int = PEOPLE.get(_voice, HOSTS.get(_scene, 7))
	_person(actor, 1090, 605, 2, actor in [6, 44, 47])
	var speaker_tag: String = _voice if _voice in PEOPLE else {"驿馆":"礼房先生","后厨":"厨娘","车马棚":"老镖师","棺材铺":"桑禾","纸扎铺":"燕师傅"}[_scene]
	_stage.draw_string_outline(_world_font,Vector2(920,435),speaker_tag,HORIZONTAL_ALIGNMENT_CENTER,340,22,5,Color("#142021"))
	_stage.draw_string(_world_font,Vector2(920,435),speaker_tag,HORIZONTAL_ALIGNMENT_CENTER,340,22,Color("#fff0ca"))
	_prop(Street.BAMBOO, -47, 923, 487, Color("#4e696c"))
	_prop(Street.WILLOW, 2017, 986, 509, Color("#505963"))
	_folio()


func _prop(id: int, x: float, base: float, w: float, tint: Color = Color.WHITE) -> void:
	var r: Rect2 = Street.GARDEN_RECTS[id]
	var height := w * r.size.y / r.size.x
	_stage.draw_texture_rect_region(Street.GARDEN, Rect2(x - w/2, base - height, w, height), r, tint)


func _shop(id: int, x: float, base: float, w: float, tint: Color) -> void:
	var r: Rect2 = Street.SHOP_RECTS[id]
	var height := w * r.size.y / r.size.x
	_shadow(Vector2(x, base - 12), w * 0.53, 47)
	_stage.draw_texture_rect_region(Street.SHOPS, Rect2(x - w/2, base - height, w, height), r, tint)


func _person(index: int, x: int, y: int, zoom: float, flip: bool = false) -> void:
	_shadow(Vector2(x, y), 27 * zoom, 7 * zoom)
	var r := Rect2(index % 8 * 128, (index >> 3) * 80, 128, 80)
	_stage.draw_set_transform(Vector2(x, y), 0, Vector2(-zoom if flip else zoom, zoom))
	_stage.draw_texture_rect_region(CAST, Rect2(-64, -76, 128, 80), r, Color("#fff1dc"))
	_stage.draw_set_transform(Vector2.ZERO)


func _oval(p: Vector2, rx: float, ry: float, c: Color) -> void:
	_stage.draw_set_transform(p, 0, Vector2(1, ry/rx))
	_stage.draw_circle(Vector2.ZERO, rx, c)
	_stage.draw_set_transform(Vector2.ZERO)


func _shadow(p: Vector2, rx: float, ry: float) -> void:
	_oval(p, rx * 1.11, ry * 1.22, Color("#13203238"))
	_oval(p, rx, ry, SHADE)


func _box(x: float, y: float, w: float, h: float, c: Color) -> void:
	_stage.draw_rect(Rect2(x, y, w, h), c)


func _wash(rect: Rect2, top: Color, bottom: Color) -> void:
	var p := rect.position
	var q := rect.end
	_stage.draw_polygon(PackedVector2Array([p, Vector2(q.x, p.y), q, Vector2(p.x, q.y)]), PackedColorArray([top, top, bottom, bottom]))


func _backdrop() -> void:
	var shops: Array = PLACES.get(_scene, PLACES["驿馆"])
	_wash(Rect2(0, 0, 1920, 495), Color("#496776"), Color("#c5ae82"))
	_stage.draw_texture_rect(Street.STONE, Rect2(0, 362, 1920, 723), false, Color("#d0cdc1"))
	_wash(Rect2(0, 362, 1920, 390), Color("#1629339b"), Color("#d4a57522"))
	for i: int in range(8):
		_prop(Street.BAMBOO if i % 2 else Street.WILLOW, i * 284, 363, 496, Color("#6a777a"))
	for i: int in range(6):
		_prop(Street.WALL, i * 385, 397, 391, Color("#96969b"))
	_shop(shops[1], 251, 430, 604, Color("#a7a4a1"))
	_shop(shops[2], 1669, 427, 596, Color("#b4aaa4"))
	_prop(Street.MAPLE, 513, 437, 423, Color("#d7b499"))
	_prop(Street.BAMBOO, 1367, 456, 475, Color("#a3b3b5"))
	_shop(shops[0], 960, 461, 802 if shops[0] == 1 else 675, Color("#f2dfca"))
	_prop(Street.ROCK, 128, 591, 270, Color("#bcc4b9"))
	_prop(Street.FENCE, 1790, 659, 309, Color("#aab8b0"))
	# 金匾与两盏纸灯。
	var eave := 214 if shops[0] == 1 else 166
	_box(867, eave, 186, 59, Color("#3b241b"))
	_stage.draw_rect(Rect2(872, eave + 5, 176, 49), Color("#ba9059"), false, 2)
	_stage.draw_string(_serif, Vector2(874, eave + 39), "三汊驿" if _scene == "驿馆" else _scene, HORIZONTAL_ALIGNMENT_CENTER, 172, 30, GOLD)
	for x: int in [701, 1219]:
		_lantern(Vector2(x, eave + 105))
	_wash(Rect2(0, 0, 1920, 212), Color("#0c222ce8"), Color("#14282e00"))
	_wash(Rect2(0, 630, 1920, 190), Color("#071d2800"), Color("#081f28c6"))


func _lantern(p: Vector2) -> void:
	_stage.draw_line(p - Vector2(0, 89), p + Vector2(0, 69), INK, 4)
	_oval(p, 49, 53, Color("#ffe8a72b"))
	_oval(p, 34, 42, Color("#c1afa0"))
	_oval(p, 28, 42, Color("#f6dfbc"))
	_oval(p, 18, 42, Color("#fff4d4"))
	for i: int in [-1, 1]:
		_box(p.x - 18, p.y + i * 39 - 4, 36, 8, Color("#452e20"))
		_box(p.x - 27, p.y + i * 20, 54, 2, Color("#a5855290"))
	_box(p.x - 4, p.y + 51, 8, 21, Color("#e0be79"))


func _banner(x: int) -> void:
	_box(x - 5, 229, 10, 274, Color("#503525"))
	_box(x - 49, 238, 98, 8, Color("#684534"))
	_box(x - 35, 246, 70, 164, Color("#c1b698"))
	_box(x - 29, 246, 58, 167, Color("#f3ebd4"))
	for i: int in range(3):
		_box(x - 35 + i * 25, 410, 21, 32 if i == 1 else 47, Color("#ddd8c2"))
	for i: int in range(3):
		_stage.draw_string(_serif, Vector2(x - 26, 302 + 39 * i), "奠故人"[i], HORIZONTAL_ALIGNMENT_CENTER, 52, 31, Color("#493f39"))


func _banquet() -> void:
	_banner(559)
	_banner(1361)
	# 四桌在后，三桌在前。白鹭席只留下木屑。
	for x: int in [311, 650, 1270, 1609]:
		_feast(Vector2(x, 520), 0.86)
	if _voice != "老船工":
		_person(47, 338, 622, 1.58)
	if _voice != "端菜的孩子":
		_person(9, 1466, 591, 1.53)
	_feast(Vector2(510, 688), 1.09, true)
	_feast(Vector2(1327, 683), 1.05)
	_feast(Vector2(1640, 712), 1.02)
	# 一张门口讣帖。
	_box(770, 304, 58, 115, Color("#e1d4b9"))
	_stage.draw_rect(Rect2(775, 309, 48, 105), Color("#675546"), false, 2)
	for i: int in range(2):
		_stage.draw_string(_serif, Vector2(778, 350 + 38 * i), "讣帖"[i], HORIZONTAL_ALIGNMENT_CENTER, 42, 28, INK)


func _feast(p: Vector2, k: float, sawdust: bool = false) -> void:
	_shadow(p, 99*k, 25*k)
	for side: int in [-1, 1]:
		_box(p.x + (side * 61 - 9)*k, p.y - 81*k, 18*k, 88*k, Color("#462b21"))
		_box(p.x + (side * 61 - 8)*k, p.y - 81*k, 6*k, 83*k, Color("#865735"))
	p.y -= 76*k
	_oval(p + Vector2(0, 13*k), 102*k, 39*k, Color("#47281d"))
	_oval(p, 102*k, 39*k, Color("#ba814a"))
	_oval(p, 97*k, 36*k, Color("#875031"))
	for i: int in range(5):
		var q := p + Vector2(72*cos(i*TAU/5), 24*sin(i*TAU/5))*k
		_oval(q, 14*k, 7*k, Color("#324551"))
		_oval(q - Vector2(0, 4*k), 15*k, 6*k, Color("#efe1c3"))
		_oval(q - Vector2(0, 5*k), 10*k, 3*k, Color("#9c7a4b") if i % 2 else Color("#e9cd92"))
	_oval(p, 36*k, 14*k, Color("#c5cede"))
	_oval(p, 32*k, 11*k, Color("#486063"))
	if sawdust:
		for i: int in range(18):
			_box(p.x - 20 + (i * 7) % 37, p.y - 9 + (i * 3) % 16, 7, 4, GOLD)
	else:
		_oval(p - Vector2(4, 2), 20*k, 7*k, Color("#b9bc97"))
		_stage.draw_colored_polygon(PackedVector2Array([p + Vector2(11, 0)*k, p + Vector2(26, -8)*k, p + Vector2(26, 8)*k]), Color("#d2ae76"))
		_box(p.x - 17*k, p.y - 5*k, 4, 4, INK)


func _workshop() -> void:
	_prop(Street.CART, 1476, 653, 373)
	_prop(Street.ROCK, 237, 698, 260)
	# 开盖悬棺与两条吊索。
	for x: int in [457, 707]:
		_box(x - 3, 268, 6, 311, Color("#835d3c"))
		_box(x - 2, 268, 2, 311, GOLD)
	_shadow(Vector2(588, 657), 194, 29)
	_box(398, 547, 365, 71, Color("#522b23"))
	_box(407, 557, 347, 45, Color("#874932"))
	_box(430, 604, 305, 11, Color("#b87f44"))
	_box(391, 502, 378, 58, Color("#9b6840"))
	_box(405, 512, 350, 37, Color("#38221c"))
	for x: int in [447, 699]:
		_box(x, 514, 15, 103, Color("#ac7b47"))
	for i: int in range(22):
		_box(453 + (i*41)%270, 647 + (i*13)%36, 13, 4, Color("#cdad75"))


func _paper_shop() -> void:
	_prop(Street.STALL, 406, 637, 417, Color("#cdbd9b"))
	_prop(Street.ROCK, 1498, 679, 312)
	# 纸判官悬在竹竿上，双脚不沾泥。
	_box(1220, 337, 447, 10, Color("#745535"))
	_box(1445, 345, 3, 66, GOLD)
	_box(1417, 559, 20, 50, INK)
	_box(1463, 559, 20, 50, INK)
	_stage.draw_colored_polygon(PackedVector2Array([Vector2(1396,462), Vector2(1498,462), Vector2(1536,577), Vector2(1368,577)]), Color("#aa4733"))
	_box(1372, 519, 153, 9, GOLD)
	_box(1411, 395, 74, 78, Color("#f4dab4"))
	_box(1392, 390, 112, 18, INK)
	_box(1416, 363, 64, 34, INK)
	for x: int in [1421, 1461]:
		_box(x, 426, 14, 7, INK)
	_box(1432, 451, 32, 5, Color("#ad4b31"))


func _yard() -> void:
	_prop(Street.CART, 299, 626, 370)
	_prop(Street.CART, 1608, 604, 369, Color("#ada095"))
	for i: int in range(2):
		var p := Vector2(509 + i * 900, 555 + i * 33)
		var chestnut := Color("#81462b") if i == 0 else Color("#5a3828")
		_shadow(p + Vector2(0, 91), 115, 23)
		_stage.draw_line(p - Vector2(87, 18), p + Vector2(-124, 64), INK, 19)
		for x: int in [-78,-56,45,65]:
			_box(p.x+x, p.y+15, 14, 76, chestnut)
			_box(p.x+x, p.y+83, 14, 10, INK)
		_oval(p, 100, 45, chestnut)
		_box(p.x - 38, p.y - 41, 64, 50, Color("#973e31"))
		_box(p.x - 38, p.y + 8, 64, 6, GOLD)
		_stage.draw_line(p + Vector2(46, -9), p + Vector2(68, -81), INK, 47)
		_stage.draw_line(p + Vector2(62, -5), p + Vector2(84, -86), chestnut, 54)
		_oval(p + Vector2(104, -76), 43, 23, chestnut)
		_box(p.x + 71, p.y - 117, 11, 28, chestnut)
		_box(p.x + 97, p.y - 83, 7, 7, INK)
		_box(p.x + 124, p.y - 98, 6, 45, GOLD)
	_prop(Street.FENCE, 466, 726, 275)
	_prop(Street.FENCE, 1398, 741, 287)


func _folio() -> void:
	# 两侧窄题签与下方横卷；顶部 HUD 留在独立图层。
	_wash(Rect2(44, 108, 512, 76), Color("#422918f5"), Color("#231910ec"))
	_wash(Rect2(1506, 108, 370, 76), Color("#422918f5"), Color("#231910ec"))
	_box(44, 108, 7, 76, Color("#b35536"))
	_box(1506, 181, 370, 3, GOLD)
	_box(44, 181, 512, 3, GOLD)
	_box(42, 757, 1842, 291, Color("#0c1b22a0"))
	var page := Rect2(42, 745, 1836, 292)
	_wash(page, Color("#f7edcf"), Color("#d9c49b"))
	_stage.draw_rect(page, Color("#65402d"), false, 3)
	_stage.draw_rect(page.grow(-10), Color("#a37d48"), false, 2)
	_box(101, 825, 1717, 2, Color("#8e704768"))
	_box(75, 784, 8, 36, Color("#a24630"))
	for x: int in [32, 1859]:
		_box(x, 731, 29, 319, Color("#4a2c21"))
		_box(x + 4, 756, 20, 271, Color("#a27247"))
		_box(x + 7, 758, 6, 266, Color("#c49356"))
		for y: int in [744, 1025]:
			_box(x, y, 29, 9, GOLD)
	if _actions.size() < 3:
		_stage.draw_string(WuxiaTheme.create_cjk_font(), Vector2(101, 985), "WASD 走动　·　方向键选择　·　E 确认", HORIZONTAL_ALIGNMENT_LEFT, 660, 22, Color("#765f41"))


# 调查提示由脚底位置决定。移动和换向只重画人物，席面与卷轴不跟着重绘。
func _room_walkable(p: Vector2) -> bool:
	if not Rect2(180,516,1560,213).has_point(p):
		return false
	if p.distance_to(Vector2(1090,605)) < 77.0:
		return false
	if _scene == "驿馆":
		for obstacle: Vector2 in [Vector2(510,668), Vector2(1327,664), Vector2(1640,687)]:
			if ((p-obstacle) * Vector2(0.52,1.0)).length() < 86.0:
				return false
		for x: int in [311,650,1270,1609]:
			if abs(p.x-x) < 126 and p.y < 550:
				return false
		for npc: Vector2 in [Vector2(338,622),Vector2(1466,591)]:
			if p.distance_to(npc) < 72:
				return false
	elif _scene == "棺材铺":
		return p.x >= 797 and p.x <= 1275
	elif _scene == "后厨":
		return p.x >= 789 and p.x <= 1196
	else:
		return p.x >= 748 and p.x <= 1290
	return true


func _walk_room(delta: float) -> void:
	var axis := Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
	if axis.is_zero_approx():
		if _frame >= 20 and _frame < 38:
			_frame = 2 if _frame < 26 else 38 if _frame < 32 else 4
			_walker.queue_redraw()
		return
	var v := axis.normalized()*minf(delta,0.05)*438.0
	var old := _feet
	if _room_walkable(_feet+Vector2(v.x,0)):
		_feet.x += v.x
	if _room_walkable(_feet+Vector2(0,v.y)):
		_feet.y += v.y
	_stride = fmod(_stride + _feet.distance_to(old), 152.0)
	var row := 20 if axis.x else 26 if axis.y<0 else 32
	_flip = axis.x < 0
	_frame = row + int(_stride / 152.0 * 6.0)
	var best := 195.0
	_nearest = -1
	for i in _actions.size():
		var key: String = _actions[i].id
		if SPOTS.has(key):
			var point: Vector2 = SPOTS[key]
			point.y = clampf(point.y+92,528,670)
			var dist := point.distance_to(_feet)
			if dist < best:
				best = dist
				_nearest = i
	if _nearest >= 0 and _nearest != _cursor:
		_focus_choice(_nearest)
	_walker.queue_redraw()


func _draw_walker() -> void:
	var pos := _feet.round()
	_walker.draw_set_transform(pos,0,Vector2(1.0,0.23))
	_walker.draw_circle(Vector2.ZERO,52,Color("#10182772"))
	_walker.draw_set_transform(pos,0,Vector2(-2 if _flip else 2,2))
	var region := Rect2((_frame%8)*128,(_frame>>3)*80,128,80)
	_walker.draw_texture_rect_region(CAST,Rect2(-64,-76,128,80),region,Color("#fff1dc"))
	_walker.draw_set_transform(Vector2.ZERO)
