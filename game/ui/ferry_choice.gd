extends PanelContainer
## 两条水路共用一幅横卷。这里只发出选船意向，存档、锁定和进战仍由主场景处理。
signal picked(route: String)

const Scroll := preload("res://ui/scroll.gd")
const CAST := preload("res://world/portraits.png")
const INK_EDGE := preload("res://world/portrait.gdshader")
const PAGE := Vector2(1560, 880)
const ROUTES := ["rescue", "ledger"]
const CENTERS := [404.0, 1156.0]
const BRASS := Color("#ac7e3f")

var _page := Control.new()
var _choices: Array[Button] = []
var _selected := 0
var _opened_frame := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := StyleBoxFlat.new()
	shade.bg_color = Color("#160f0bd3")
	add_theme_stylebox_override("panel", shade)
	var center := CenterContainer.new()
	add_child(center)
	_page.custom_minimum_size = PAGE
	center.add_child(_page)
	_page.draw.connect(_paint)
	for i in 2:
		var portrait := Sprite2D.new()
		portrait.texture = CAST
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		portrait.hframes = 3
		portrait.vframes = 3
		portrait.frame = 4 + i
		portrait.flip_h = i == 1
		portrait.scale = Vector2.ONE * 0.91
		portrait.position = _face_center(i)
		var ink := ShaderMaterial.new()
		ink.shader = INK_EDGE
		portrait.material = ink
		_page.add_child(portrait)

		var button := Button.new()
		button.text = "选择守渡" if i == 0 else "选择截账"
		button.position = Vector2(CENTERS[i] - 166, 662)
		button.size = Vector2(332, 75)
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_override("font", WuxiaTheme.title_font())
		button.add_theme_font_size_override("font_size", 35)
		button.mouse_entered.connect(_select.bind(i))
		button.pressed.connect(_choose.bind(i))
		_page.add_child(button)
		_choices.append(button)
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


func _on_visibility_changed() -> void:
	set_process_input(is_visible_in_tree())
	if is_visible_in_tree():
		_opened_frame = Engine.get_process_frames()
		_select(0)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		_select(0 if event.is_action_pressed("ui_left") else 1)
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		# 忽略收起末句对白的同帧确认键及长按重复事件。
		if Engine.get_process_frames() > _opened_frame:
			_choose(_selected)


func _choose(index: int) -> void:
	if is_visible_in_tree():
		picked.emit(ROUTES[index])


func _select(index: int) -> void:
	_selected = index
	for i in _choices.size():
		var active := i == index
		var box := StyleBoxFlat.new()
		box.bg_color = Scroll.SEAL if active else Color("#f7e6c9aa")
		box.border_color = BRASS
		box.border_width_top = 2
		box.border_width_bottom = 2
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			_choices[i].add_theme_stylebox_override(state, box)
			var key := "font_color" if state == "normal" else "font_" + state + "_color"
			_choices[i].add_theme_color_override(key, Scroll.CREAM if active else Scroll.INK)
	_page.queue_redraw()


func _face_center(i: int) -> Vector2:
	return Vector2(227 if i == 0 else PAGE.x - 227, 357)


func _text(line: String, x: float, baseline: float, width: float, points: int, ink: Color, title: bool = false) -> void:
	var font := WuxiaTheme.title_font() if title else WuxiaTheme.serif_font()
	_page.draw_string(font, Vector2(x - width / 2, baseline), line, HORIZONTAL_ALIGNMENT_CENTER, width, points, ink)


func _seal(line: String, x: float, y: float) -> void:
	var rect := Rect2(x - 20, y, 40, 68)
	_page.draw_rect(rect, Scroll.SEAL)
	_page.draw_rect(rect.grow(-4), Scroll.CREAM, false, 1)
	for i in 2:
		_text(line[i], x, y + 29 + 26 * i, 35, 24, Scroll.CREAM, true)


func _diamond(at: Vector2, ink: Color) -> void:
	_page.draw_colored_polygon(PackedVector2Array([
		at + Vector2(-8, 0), at + Vector2(0, -5), at + Vector2(8, 0), at + Vector2(0, 5)
	]), ink)


func _paint() -> void:
	Scroll.frame(_page, Rect2(Vector2.ZERO, PAGE), false)
	Scroll.roll(_page, PAGE.x, 0)
	Scroll.roll(_page, PAGE.x, PAGE.y)
	_text("渡 口 一 诺", 780, 107, 480, 65, Scroll.INK, true)
	_text("“渡船只有一条。船头朝哪边？”", 780, 163, 680, 29, Scroll.UMBER)
	for i in 2:
		var center: float = CENTERS[i]
		var edge := 566.0 if i == 0 else 994.0
		_page.draw_line(Vector2(center - 175, 85), Vector2(center + 175, 85), Scroll.RULE, 1.5)
		_diamond(Vector2(edge, 85), BRASS)
		_paint_route(i, center)
	# 两岸之间留一道水纹和一只篷船。
	_page.draw_line(Vector2(780, 217), Vector2(780, 422), Scroll.RULE, 1.5)
	_page.draw_line(Vector2(780, 502), Vector2(780, 730), Scroll.RULE, 1.5)
	_page.draw_colored_polygon(PackedVector2Array([
		Vector2(747, 458), Vector2(814, 458), Vector2(800, 467), Vector2(760, 467)
	]), Scroll.WOOD)
	_page.draw_arc(Vector2(780, 458), 14, PI, TAU, 24, Scroll.WOOD, 4, true)
	_page.draw_line(Vector2(744, 475), Vector2(799, 475), BRASS, 1.5)
	_page.draw_line(Vector2(772, 481), Vector2(812, 481), BRASS)
	_page.draw_line(Vector2(164, 776), Vector2(1396, 776), Scroll.RULE, 1.5)
	_text("←  →  选择去向　　 E / 空格  定夺　　 选定时自动保存渡前进度", 780, 826, 1160, 24, Scroll.UMBER)


func _paint_route(i: int, center: float) -> void:
	var rescue := i == 0
	var accent := Scroll.PINE if rescue else Scroll.SEAL
	var portrait := _face_center(i)
	_page.draw_circle(portrait, 165, Color(accent, 0.11))
	_page.draw_arc(portrait, 174, -PI, 0.56, 80, BRASS, 1.5, true)
	_page.draw_arc(portrait, 180, -2.9, -0.43, 64, Scroll.RULE, 1, true)
	var x := 578.0 if rescue else 982.0
	_seal("上游" if rescue else "下游", x - 129, 219)
	_text("把船让给阿九" if rescue else "赶往下游夺账", x + 27, 268, 280, 41, Scroll.INK, true)
	_text("苏晚晴  ·  隔岸施针" if rescue else "陆铮  ·  近身绕侧", x, 342, 344, 30, accent, true)
	_page.draw_line(Vector2(x - 142, 371), Vector2(x + 142, 371), Scroll.RULE, 1.5)
	_text("护住阿九" if rescue else "击破押匣人的架势", x, 427, 323, 30, Scroll.INK)
	_text("撑过四声梆响" if rescue else "第四声梆响之前", x, 474, 323, 27, Scroll.INK)
	_text("武当接头暗号　·　苏晚晴好感 +40" if rescue else "洛阳票号拓印　·　陆铮好感 +40",
		center, 568, 648, 29, Scroll.PINE)
	_text("将错过下游账册与沈父手印" if rescue else "将错过阿九口述的武当暗号",
		center, 619, 648, 26, Scroll.UMBER)
	if i == _selected:
		for direction in [-1, 1]:
			_diamond(Vector2(center + direction * 192, 700), Scroll.SEAL)
