extends Control
## 三汊驿。布景与人物只在切换叙事状态时重绘，飘纸单独更新。
const Street := preload("res://world/qixi_street.gd")
const Scroll := preload("res://ui/scroll.gd")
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
var _silk := Node2D.new()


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
	_speaker = _label(Rect2(99, 771, 340, 57), 37, Scroll.SEAL, true)
	_body = _label(Rect2(99, 830, 1716, 94), 29, Color("#32251a"))
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_theme_constant_override("line_spacing", 4)
	# 选项绢底与按钮分层，切换焦点不重绘整个驿馆。
	_stage.add_child(_silk)
	_silk.draw.connect(_paint_choices)
	var clear := StyleBoxEmpty.new()
	clear.content_margin_left = 62
	clear.content_margin_right = 36
	for i: int in range(4):
		var choice := Button.new()
		choice.focus_mode = Control.FOCUS_NONE
		choice.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			choice.add_theme_stylebox_override(state, clear)
		choice.add_theme_font_override("font", WuxiaTheme.title_font())
		choice.add_theme_color_override("font_pressed_color", Scroll.SEAL)
		choice.pressed.connect(_choose.bind(i))
		choice.mouse_entered.connect(_point.bind(i))
		_stage.add_child(choice)
		_buttons.append(choice)
		var key := Label.new()
		key.position = Vector2(15, 13)
		key.size = Vector2(36, 40)
		key.text = str(i + 1)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key.add_theme_font_override("font", _serif)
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
		var points := 28
		var font := choice.get_theme_font("font")
		while points > 20 and font.get_string_size(choice.text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x > width - 105:
			points -= 1
		choice.add_theme_font_size_override("font_size", points)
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
		var button := _buttons[i]
		var ink := Scroll.SEAL if i == index else Scroll.INK
		button.add_theme_color_override("font_color", ink)
		button.add_theme_color_override("font_hover_color", ink)
		(button.get_child(0) as Label).add_theme_color_override("font_color", PAPER if i == index else Scroll.UMBER)
	_silk.queue_redraw()


func _paint_choices() -> void:
	for i: int in _buttons.size():
		var button := _buttons[i]
		if not button.visible:
			continue
		_silk.draw_set_transform(button.position)
		var w := button.size.x
		var h := button.size.y
		var active := i == _cursor
		var edge := Scroll.SEAL if active else Color("#93764d")
		var frame := PackedVector2Array([Vector2(0,11),Vector2(11,0),Vector2(w-11,0),
			Vector2(w,11),Vector2(w,h-11),Vector2(w-11,h),Vector2(11,h),Vector2(0,h-11)])
		_silk.draw_colored_polygon(frame,Color("#faeed2") if active else Color("#eedfbd"))
		var uv := PackedVector2Array()
		for v: Vector2 in frame:
			uv.append(Vector2(0.03+i*0.16+v.x/1480.0,0.48+v.y/860.0))
		_silk.draw_colored_polygon(frame,Color("#ffffff32"),uv,Scroll.PAPER)
		frame.append(frame[0])
		_silk.draw_polyline(frame,edge,3 if active else 1.6,true)
		for y: float in [6.0,h-6.0]:
			_silk.draw_line(Vector2(14,y),Vector2(w-14,y),Color("#ab804766"),1.5)
		var seal := Rect2(15,15,36,37)
		_silk.draw_rect(seal,edge,active,-1.0 if active else 2.0)
		_silk.draw_rect(seal.grow(-3),PAPER if active else Scroll.RULE,false,1.2)
		var tip := Vector2(w-24,h*0.5)
		_silk.draw_colored_polygon(PackedVector2Array([tip+Vector2.LEFT*8,tip+Vector2.UP*5,
			tip+Vector2.RIGHT*8,tip+Vector2.DOWN*5]),edge)
	_silk.draw_set_transform(Vector2.ZERO)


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
	# 廊下遮阴，街心受光，边角与中景之间用半透明的色阶衔接。
	for edge: int in [0,1]:
		var x := 1920.0*edge
		var inner := x + (594 if edge == 0 else -594)
		_stage.draw_polygon(PackedVector2Array([Vector2(x,0),Vector2(inner,0),
				Vector2(inner,742),Vector2(x,742)]),PackedColorArray([
				Color("#0f1021bd"),Color("#1e233300"),Color("#10182a00"),Color("#0c142684")]))
	_wash(Rect2(0,0,1920,269),Color("#0e192766"),Color("#191f2300"))
	_wash(Rect2(0,576,1920,174),Color("#1a172100"),Color("#14121f7a"))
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


# 瓦面、窗格、阶石复用原图集。四角依次为左上、右上、右下、左下。
func _face(src: Rect2, a: Vector2, b: Vector2, c: Vector2, d: Vector2, tint: Color, tex: Texture2D = Street.SHOPS) -> void:
	var p := src.position / tex.get_size()
	var q := src.end / tex.get_size()
	var uv := PackedVector2Array([p,Vector2(q.x,p.y),q,Vector2(p.x,q.y)])
	_stage.draw_colored_polygon(PackedVector2Array([a,b,c,d]),tint,uv,tex)


func _paving() -> void:
	# 远处收窄石板间距，分带投影避免整块梯形对角接缝。
	var far := Vector2(-20,352)
	var tile := Street.STONE.get_size()
	for i: int in range(1,9):
		var t := i/8.0
		var near := Vector2(-20-536*t,352+740*t*(0.69+0.31*t))
		var strip := Rect2(0,(i-1)*tile.y/8,tile.x,tile.y/8)
		_face(strip,far,Vector2(1920-far.x,far.y),Vector2(1920-near.x,near.y),near,Color("#d6d2c4"),Street.STONE)
		far = near


func _wing(id: int, mirror: bool) -> void:
	# 两侧厢房朝院心露出山墙，背光侧压冷色，正面保留原画。
	_stage.draw_set_transform(Vector2(1920 if mirror else 0,0),0,Vector2(-1 if mirror else 1,1))
	_stage.draw_colored_polygon(PackedVector2Array([Vector2(0,419),Vector2(558,372),
		Vector2(650,411),Vector2(380,511),Vector2(0,545)]),Color("#10243877"))
	var eave := 279.0 if id == 0 else 245.0
	var edge := 331.0 if id == 0 else 320.0
	var wall := Color("#74818b") if mirror else Color("#a69a8c")
	_face(Rect2(125,299,194,157),Vector2(edge-16,eave),Vector2(572,207),
		Vector2(572,357),Vector2(edge-16,424),wall)
	_face(Rect2(1323,964,147,20),Vector2(edge-16,424),Vector2(572,357),
		Vector2(572,378),Vector2(edge-16,458),Color("#79828a"))
	# 整片斜檐、檐下阴影和柱脚。侧立面藏在正面屋脊之后。
	_stage.draw_colored_polygon(PackedVector2Array([Vector2(edge,eave),Vector2(572,206),
		Vector2(572,247),Vector2(edge,eave+52)]),Color("#111b2c8a"))
	_face(Rect2(244,36,307,96),Vector2(239,eave-103),Vector2(476,128),
		Vector2(604,213),Vector2(edge+22,eave+11),Color("#9da4af") if mirror else Color("#d9baa0"))
	_stage.draw_line(Vector2(edge+21,eave+10),Vector2(604,212),Color("#301d18"),5)
	_face(Rect2(235,291,26,163),Vector2(edge-2,eave+17),Vector2(edge+16,eave+12),
		Vector2(edge+16,426),Vector2(edge-2,431),wall)
	_shop(id,123,457,517,Color("#b9b0a3") if mirror else Color("#c5b39d"))
	_stage.draw_set_transform(Vector2.ZERO)


func _terrace() -> void:
	_stage.draw_colored_polygon(PackedVector2Array([Vector2(556,428),Vector2(1366,428),
		Vector2(1482,502),Vector2(590,542)]),Color("#11223361"))
	_face(Rect2(98,277,790,136),Vector2(602,410),Vector2(1318,410),
		Vector2(1390,477),Vector2(530,477),Color("#c8b9a1"),Street.STONE)
	_face(Rect2(257,462,270,36),Vector2(530,477),Vector2(1390,477),
		Vector2(1408,502),Vector2(512,502),Color("#b1a99f"))
	_stage.draw_line(Vector2(530,477),Vector2(1390,477),Color("#f9ce9366"),3)
	_stage.draw_line(Vector2(511,505),Vector2(1409,505),Color("#0f171e7f"),6)
	for x: float in [700.0,1219.0]:
		_oval(Vector2(x,458),90,24,Color("#fdb66023"))


func _backdrop() -> void:
	var shops: Array = PLACES.get(_scene, PLACES["驿馆"])
	_wash(Rect2(0, 0, 1920, 495), Color("#496776"), Color("#c5ae82"))
	_paving()
	_wash(Rect2(0, 362, 1920, 390), Color("#1629339b"), Color("#d4a57522"))
	for i: int in range(8):
		_prop(Street.BAMBOO if i % 2 else Street.WILLOW, i * 284, 363, 496, Color("#6a777a"))
	for i: int in range(6):
		_prop(Street.WALL, i * 385, 397, 391, Color("#96969b"))
	_prop(Street.MAPLE, 532, 410, 486, Color("#c89373"))
	_prop(Street.BAMBOO, 1400, 413, 481, Color("#8c9e9c"))
	_wing(shops[1], false)
	_wing(shops[2], true)
	_terrace()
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
	# 同向的微风把素帛下沿掀起。明暗分片避开中央字迹。
	var drift := 6.0 if x < 960 else 9.0
	_shadow(Vector2(x+3,503),29,6)
	_box(x-6,229,12,274,Color("#311e17"))
	_box(x-4,229,5,273,Color("#89542a"))
	_box(x-4,231,2,269,Color("#d39556"))
	_box(x-14,492,28,12,Color("#302926"))
	_box(x-12,491,24,5,Color("#866641"))
	_box(x-9,491,13,2,Color("#e4bb76"))
	for i: int in 3:
		var left := x-35.0+i*24+drift
		var tip := 439.0 + (17 if i != 1 else 0) + i*3
		_face(Rect2(856,197,40,104),Vector2(left,403),Vector2(left+22,403),
			Vector2(left+32,tip),Vector2(left+12,tip-5),Color("#c8c8bf"),Scroll.PAPER)
		_face(Rect2(933,190,31,105),Vector2(left+4,403),Vector2(left+18,403),
			Vector2(left+26,tip-2),Vector2(left+13,tip-5),Color("#edece2"),Scroll.PAPER)
	var folds := [0,5,11,17,52,60,66,72]
	var cloth := [Color("#b2b0a8"),Color("#e6e6dc"),Color("#f4f2ec"),Color("#fffdf7"),
		Color("#e8e8dd"),Color("#faf8f5"),Color("#b3afa6")]
	for i: int in cloth.size():
		var l: float = folds[i]
		var r: float = folds[i+1]
		var u := x-36.0
		_face(Rect2(902+l,155,r-l,223),Vector2(u+l,247),Vector2(u+r,247),
			Vector2(u+r+drift,410),Vector2(u+l+drift,410),cloth[i],Scroll.PAPER)
	_stage.draw_line(Vector2(x-31,255),Vector2(x+31,255),Color("#775f454a"),2)
	_stage.draw_line(Vector2(x-31+drift,401),Vector2(x+31+drift,401),Color("#775f454a"),2)
	# 上轴、麻绳和薄薄一道檐影。
	_wash(Rect2(x-36,246,72,23),Color("#38241c87"),Color("#66533c00"))
	_box(x-49,237,98,11,Color("#332018"))
	_box(x-48,238,96,6,Color("#905e33"))
	_box(x-47,238,94,2,Color("#d79b57"))
	for side: int in [-1,1]:
		_box(x+side*47-3,235,6,14,Color("#b08041"))
		_box(x+side*47-2,236,2,11,Color("#f0ca80"))
		_box(x+side*25-4,236,8,15,Color("#bab195"))
		_box(x+side*25-2,236,3,14,Color("#f4ebd7"))
	for i: int in 3:
		var pos := Vector2(x-26+drift*(0.28+i*0.23),301+39*i)
		_stage.draw_string(_serif,pos,"奠故人"[i],HORIZONTAL_ALIGNMENT_CENTER,52,31,Color("#4b3b30"))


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


# 七桌共用两张小图。第一次摆席时绘制一次，换页、走动与飘纸均不重建。
static var _tables: Array[ImageTexture] = []


func _feast(p: Vector2, k: float, sawdust: bool = false) -> void:
	if _tables.is_empty():
		_make_tables()
	_shadow(p+Vector2(6,1)*k,98*k,25*k)
	var tint := Color("#d7c9bb") if k < 1.0 else Color("#f5e7d5")
	_stage.draw_texture_rect(_tables[1 if sawdust else 0],Rect2(p-Vector2(111,126)*k,Vector2(222,147)*k),false,tint)


# 椭圆截面由上到下压暗。瓷口与桌沿保留一行高光。
static func _dish(img: Image, x: int, y: int, rx: int, ry: int, color: Color) -> void:
	for dy: int in range(-ry,ry+1):
		var span := roundi(rx*sqrt(maxf(0.0,1.0-float(dy*dy)/(ry*ry))))
		var t := float(dy+ry)/(2*ry)
		img.fill_rect(Rect2i(x-span,y+dy,2*span+1,1),color.darkened(t*0.27))


static func _table_base(img: Image) -> void:
	var dark := Color("#291918")
	# 后脚与穿枨先入阴影，前脚留榫肩、收腰、包铜足。
	for x: int in [43,105]:
		img.fill_rect(Rect2i(x-5,39,10,38),dark)
		img.fill_rect(Rect2i(x-4,43,3,32),Color("#543027"))
	img.fill_rect(Rect2i(30,73,88,6),dark)
	img.fill_rect(Rect2i(30,74,88,2),Color("#78402a"))
	for x: int in [32,116]:
		_dish(img,x+3,92,12,3,Color("#140f16bc"))
		img.fill_rect(Rect2i(x-6,44,13,47),dark)
		img.fill_rect(Rect2i(x-5,52,9,38),Color("#663121"))
		img.fill_rect(Rect2i(x-4,55,3,33),Color("#a65d35"))
		img.fill_rect(Rect2i(x,67,1,16),Color("#431e17"))
		for y: int in [62,86]:
			img.fill_rect(Rect2i(x-8,y,17,7),dark)
			img.fill_rect(Rect2i(x-7,y+1,14,3),Color("#96512f"))
			img.fill_rect(Rect2i(x-5,y+1,6,1),Color("#d7a258"))
			img.fill_rect(Rect2i(x-6,y+5,13,1),Color("#5b3928"))
		img.fill_rect(Rect2i(x-2,75,2,2),Color("#c19459"))
	# 牙板、束腰和厚实的木缘，在侧面留两道窄金线。
	_dish(img,74,49,60,22,dark)
	_dish(img,74,47,59,22,Color("#78341e"))
	_dish(img,74,46,59,21,Color("#43201c"))
	for x: int in [50,62,74,86,98]:
		img.fill_rect(Rect2i(x-1,64,3,2),Color("#a05a32"))
	_dish(img,74,43,68,25,dark)
	_dish(img,74,41,68,25,Color("#a5592b"))
	_dish(img,74,39,68,25,Color("#69351f"))
	_dish(img,74,35,69,26,Color("#3a1e19"))
	_dish(img,74,33,69,26,Color("#da9050"))
	_dish(img,74,33,66,24,Color("#71391f"))
	_dish(img,74,33,64,23,Color("#ad6535"))
	# 拼板缝和不等长木纹，均截在桌缘以内。
	for dy: int in range(-21,22):
		var half := floori(63*sqrt(1.0-float(dy*dy)/529.0))
		if dy in [-15,-6,5,15]:
			img.fill_rect(Rect2i(74-half,33+dy,half*2,1),Color("#663019"))
			img.fill_rect(Rect2i(77-half,34+dy,half*2-7,1),Color("#bd7340"))
		else:
			var run := 4+absi(dy*13)%17
			var start := 74-half+posmod(dy*37,half*2-run)
			img.fill_rect(Rect2i(start,33+dy,run,1),Color("#ce8646") if dy%3 == 0 else Color("#8e4724"))


static func _set_table(img: Image) -> void:
	# 碗足、碗腹、釉口和茶汤分四层。落影都向右下方。
	var bowls := [Vector2i(38,21),Vector2i(79,15),Vector2i(119,29),Vector2i(102,47),Vector2i(37,42)]
	for i: int in bowls.size():
		var q: Vector2i = bowls[i]
		_dish(img,q.x+3,q.y+6,11,4,Color("#5b2b19"))
		_dish(img,q.x,q.y+5,6,3,Color("#243036"))
		_dish(img,q.x,q.y+3,9,4,Color("#67858b"))
		_dish(img,q.x,q.y,10,4,Color("#fff1cc"))
		_dish(img,q.x,q.y,7,3,Color("#545556"))
		_dish(img,q.x,q.y+1,6,2,Color("#ce863e") if i%2 else Color("#f9db93"))
		img.fill_rect(Rect2i(q.x-6,q.y+4,3,1),Color("#d9e2c8"))
		img.fill_rect(Rect2i(q.x-4,q.y-1,4,1),Color("#fff6cd"))
	for y: int in [49,51]:
		img.fill_rect(Rect2i(50,y+1,31,1),Color("#46201a"))
		img.fill_rect(Rect2i(50,y,29,1),Color("#edbc71"))
	# 酒壶缩在盘后，瓶颈背光，左侧留一笔反光。
	_dish(img,60,20,8,3,Color("#632e1a"))
	_dish(img,57,15,6,7,Color("#47625e"))
	_dish(img,56,14,4,5,Color("#8caa86"))
	img.fill_rect(Rect2i(54,5,6,9),Color("#55736a"))
	img.fill_rect(Rect2i(55,6,2,9),Color("#d1d29d"))
	img.fill_rect(Rect2i(53,4,8,3),Color("#46231d"))
	img.fill_rect(Rect2i(53,4,7,2),Color("#bd4426"))
	_dish(img,78,38,25,10,Color("#5e291b"))
	_dish(img,74,36,24,9,Color("#35505a"))
	_dish(img,74,33,24,10,Color("#edead1"))
	_dish(img,74,33,22,9,Color("#426473"))
	_dish(img,74,33,20,8,Color("#c4d4be"))
	_dish(img,74,34,18,6,Color("#846039"))


static func _make_tables() -> void:
	var img := Image.create(148,98,false,Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	_table_base(img)
	_set_table(img)
	var chips := img.duplicate() as Image
	# 六桌同摆全鱼。另一桌只有交叠的木刨花，留作辨席线索。
	for i: int in 7:
		img.fill_rect(Rect2i(83+i,33-i,1,2*i+1),Color("#da8542"))
	_dish(img,71,33,14,6,Color("#3c3625"))
	_dish(img,71,32,13,5,Color("#e7a35b"))
	img.fill_rect(Rect2i(60,30,16,1),Color("#ffe5a0"))
	img.fill_rect(Rect2i(61,31,2,2),Color("#201b18"))
	for x: int in [68,73,78]:
		img.fill_rect(Rect2i(x,30,2,4),Color("#95532c"))
		img.fill_rect(Rect2i(x+1,34,2,2),Color("#a0562e"))
		img.fill_rect(Rect2i(x-4,37,3,2),Color("#53612b"))
	_tables.append(ImageTexture.create_from_image(img))
	_dish(chips,74,33,18,6,Color("#5a402a"))
	for i: int in 20:
		var x := 60+(i*11)%24
		var y := 29+(i*5)%9
		var c := Color("#ffe0a1") if i%3 == 0 else Color("#d3984d")
		chips.fill_rect(Rect2i(x,y,5,2),c)
		chips.fill_rect(Rect2i(x+4,y-1,3,1),c)
	_tables.append(ImageTexture.create_from_image(chips))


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
	# 地点、目标与进度统一由主场景显示，横卷只保留叙事和选项。
	_box(42, 757, 1842, 291, Color("#0c1b22a0"))
	var page := Rect2(42, 745, 1836, 292)
	_wash(page, Color("#f7edcf"), Color("#e3d1a9"))
	_stage.draw_texture_rect_region(Scroll.PAPER,page,Rect2(0,364,1672,266),Color("#ffffff24"))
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
