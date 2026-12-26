extends Control
signal practice_requested
## 三汊驿。静景与行走独立绘制。只以真实剧情页驱动演出，不把中间帧存进章节。
const Street := preload("res://world/qixi_street.gd")
const Actor := preload("res://world/hd2d_actor.gd")
const Relic := preload("res://world/board_relic.gd")
const Parts := preload("res://world/workshop_props.gd")
const Scroll := preload("res://ui/scroll.gd")
const CAST := preload("res://world/travellers.png")
const INN_CAST := preload("res://world/inn_cast.png")
const GUEST_X := [64,580,1116,1663]
const DESIGN := Vector2(1920, 1080)
const GOLD := Color("#ebc47d")
const PAPER := Color("#fff2d5")
const INK := Color("#39281c")
const SHADE := Color("#16202f93")
const Stable := preload("res://world/stable_scene.gd")
const GOODS := preload("res://world/inn_street_props.png")
var _lane := preload("res://world/paper_lane.gd").new()
const ROOMS := preload("res://world/inn_rooms.png")
const ROOM_AT := {"棺材铺":Vector2(26,26), "后厨":Vector2(862,26),
	"纸扎铺":Vector2(26,497), "车马棚":Vector2(862,497)}
const PEOPLE := {
	"礼房先生": 7, "老船工": -5, "账房": -6, "端菜的孩子": 9,
	"厨娘": -1, "桑禾": -2, "燕师傅": -4, "赶车姑娘": -3, "老镖师": 44
}
const HOSTS := {"驿馆":"礼房先生","后厨":"厨娘","车马棚":"老镖师","棺材铺":"桑禾","纸扎铺":"燕师傅"}
const DECK := Vector2(852,657)
const HOST := Vector2(1090,605)
const BOATMAN := Vector2(338,622)
const CHILD := Vector2(1466,591)
const BOWL_SEAT := Vector2(715,633)
const REAR_TABLES := [311,650,1270,1609]
const FRONT_TABLES := [Vector3(510,688,1.09),Vector3(1327,683,1.05),Vector3(1640,712,1.02)]
const TRAIL := [Vector2(540,702),Vector2(692,724),Vector2(838,732),Vector2(985,683),Vector2(1111,610),Vector2(1261,547),Vector2(1465,556),Vector2(1662,564),Vector2(1780,493),Vector2(1802,396)]
const REGISTER_PAGES := ["sign","hidden","guarantor"]
const Ink := preload("res://ui/ink.gd")
# 物件、落脚处与交互半径分开，站在桌边或台阶下便可交互。
const FIELD_PAGES := ["hall","sides","end","guess","review","wrong","egret","shavings","follow","s01","s02","s03","hoof","cart_one","cart_two","cart_three"]
const SPOTS := {
	"tables": ["桌牌与碗",Vector2(508,510),Vector2(575,716),160],
	"child": ["端菜的孩子",Vector2(1466,428),Vector2(1466,682),164],
	"kitchen": ["后厨",Vector2(1694,324),Vector2(1680,639),173],
	"sides": ["驿中闲事",Vector2(250,319),Vector2(237,584),165],
	"guess": ["请孩子带路",Vector2(1466,428),Vector2(1466,682),164],
	"review": ["核对证词",Vector2(1097,362),Vector2(1088,632),135],
	"goose": ["灰雁席",Vector2(1327,510),Vector2(1302,714),156],
	"egret": ["白鹭席",Vector2(508,510),Vector2(575,716),160],
	"cormorant": ["青鸬席",Vector2(1640,535),Vector2(1640,723),159],
	"plan": ["角门",Vector2(1796,307),Vector2(1694,658),177],
	"shavings": ["角门",Vector2(1796,420),Vector2(1694,658),177],
	"follow": ["角门 · 棺材铺",Vector2(1796,307),Vector2(1694,658),177],
	"registry": ["礼房先生",Vector2(1145,355),Vector2(1090,635),150],
	"coffin": ["棺盖",Vector2(588,426),Vector2(795,628),130],
	"s01": ["礼房",Vector2(1084,359),Vector2(1090,628),146],
	"s02": ["纸扎铺",Vector2(1694,324),Vector2(1680,639),173],
	"s03": ["车马棚",Vector2(250,319),Vector2(237,584),165],
	"compare": ["礼簿",Vector2(1097,362),Vector2(1090,628),146],
	"hoof": ["马蹄",Vector2(573,560),Vector2(729,633),155],
	"back": ["回驿馆",Vector2(915,320),Vector2(894,518),116],
	"hall": ["回堂里",Vector2(915,320),Vector2(894,518),116]
}

var _stage := Node2D.new()
var _diners := Node2D.new()
var _walker := Node2D.new()
var _feet := DECK
var _stride := 0.0
var _frame := 2
var _flip := false
var _field := false
var _read_fields := {}
var _has_walked := false
var _nearest := -1
var _hint := Label.new()
var _world_font := WuxiaTheme.create_cjk_font()
var _breeze := Node2D.new()
var _serif := WuxiaTheme.serif_font()
var _story := preload("res://world/story_panel.gd").new()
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
var _practice := Button.new()
var _next := Button.new()
var _skip := Button.new()
var _pause := Button.new()
var _page := ""
var _automatic := false
var _moving := false
var _elapsed := 0.0
var _duration := 0.0
var _read_time := 0.0
var _from := DECK
var _to := DECK
var _lead := ""
var _guest := HOST
var _guest_start := HOST
var _guest_end := HOST
var _pending := ""
var _arrival := false
var _returning := ""
var _return_from := Vector2.ZERO


func _ready() -> void:
	theme = WuxiaTheme.create_theme()
	add_child(_stage)
	_stage.draw.connect(_paint)
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stage.add_child(_diners)
	_diners.draw.connect(_draw_diners)
	_stage.add_child(_walker)
	_walker.draw.connect(_draw_walker)
	resized.connect(_fit)
	_fit()
	_build_panel()
	_stage.add_child(_breeze)
	_breeze.draw.connect(_wind)
	refresh_from_state()


func _fit() -> void:
	_stage.scale = Vector2.ONE * minf(size.x / DESIGN.x, size.y / DESIGN.y)
	_stage.position = ((size - DESIGN * _stage.scale) * 0.5).round()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#1e3536"))


func _link(button: Button, rect: Rect2, action: Callable) -> void:
	button.position = rect.position
	button.size = rect.size
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Ink.action(button, rect.size.x, rect.size.y, 25)
	button.pressed.connect(action)
	_stage.add_child(button)


func _build_panel() -> void:
	_stage.add_child(_story)
	_story.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_story.position = Vector2(0,740)
	_story.size = Vector2(1920,340)
	_story.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_story.buttons.hide()
	_speaker = _story.speaker
	_body = _story.words
	_stage.add_child(_hint)
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_font_override("font",_world_font)
	_hint.add_theme_font_size_override("font_size",26)
	_hint.add_theme_color_override("font_color",Ink.SILK)
	var brush := Control.new()
	brush.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brush.show_behind_parent = true
	_hint.add_child(brush)
	brush.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	brush.draw.connect(func() -> void:
		Ink.wash(brush,Rect2(Vector2.ZERO,brush.size),Color("#141717e8"))
		Ink.rule(brush,Vector2(20,3),brush.size.x-40)
		Ink.rule(brush,Vector2(brush.size.x-20,brush.size.y-4),40-brush.size.x)
	)
	_hint.gui_input.connect(func(event: InputEvent) -> void:
		var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
		if (click or (event is InputEventScreenTouch and event.pressed)) and _nearest >= 0:
			_hint.accept_event()
			_choose(_nearest)
	)
	_body.add_theme_constant_override("line_spacing", 4)
	# 选项绢底与按钮分层，切换焦点不重绘整个驿馆。
	_link(_practice,Rect2(1393,655,423,62),_ask_practice)
	_practice.text = "T　随桑禾试招　·　可略过"
	_link(_next, Rect2(1490,985,330,62), _advance.bind(false))
	_link(_pause, Rect2(905,985,246,62), _toggle_pause)
	_link(_skip, Rect2(1170,985,300,62), _advance.bind(true))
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
		Ink.bare(mark)
		mark.pressed.connect(_choose.bind(i))
		mark.gui_input.connect(_touch_spot.bind(i))
		mark.draw.connect(_draw_marker.bind(i))
		_stage.add_child(mark)
		_markers.append(mark)


func _touch_spot(event: InputEvent, i: int) -> void:
	if event is InputEventScreenTouch and event.pressed and not Input.emulate_mouse_from_touch:
		_markers[i].accept_event()
		_choose(i)


func _draw_marker(i: int) -> void:
	var mark := _markers[i]
	if not mark.visible or i >= _actions.size():
		return
	var lit := _nearest == i or mark.is_hovered()
	var id: String = _actions[i].id
	var p := Vector2(mark.size.x*0.5,54)
	if id in ["child","guess"]:
		p.y = 16
	elif id == "coffin":
		p.y = 105
	elif id == "tables" or (_page == "wrong" and id == "review"):
		p.y = 90
	if _page == "guess" and id in ["egret","goose","cormorant"]:
		# 席卡落在各桌后沿，不盖住杯碗。鼠标和触屏都可点整张桌子。
		var base := p+Vector2(38,29)
		mark.draw_rect(Rect2(base+Vector2(-34,-3),Vector2(73,6)),Color("#27180ebb"))
		mark.draw_colored_polygon(PackedVector2Array([base+Vector2(-28,-39),
				base+Vector2(28,-39),base+Vector2(32,0),base+Vector2(-32,0)]),
				Color("#ffe5aa") if lit else Color("#dec7a2"))
		mark.draw_line(base+Vector2(-28,-38),base+Vector2(28,-38),INK,2)
		mark.draw_line(base+Vector2(-31,-3),base+Vector2(31,-3),Scroll.SEAL,3)
		mark.draw_string(_serif,base+Vector2(-31,-10),_actions[i].label,
				HORIZONTAL_ALIGNMENT_CENTER,62,24,INK)
		return
	# 金箔菱记附在物件旁，靠近时才露出动作。留出整张桌子的点击面积。
	var corners := PackedVector2Array([Vector2(0,-1),Vector2(0.82,0),Vector2(0,1),Vector2(-0.82,0)])
	var size_px := 18.0 if lit else 14.0
	for layer: int in 3:
		var shape := PackedVector2Array()
		for tip: Vector2 in corners:
			shape.append(p+tip*(size_px-4*layer))
		var ink := [Color("#23160de8"),Color("#fff1b9") if lit else GOLD,Scroll.SEAL if lit else INK]
		mark.draw_colored_polygon(shape,ink[layer])
	if lit:
		mark.draw_circle(p,4,PAPER)


func _spot(id: String) -> Array:
	if _page == "s02":
		return _lane.station(id)
	if _page == "hoof":
		if id == "lure":
			return ["湿草",Stable.GRASS-Vector2(0,100),Vector2(1232,655),119]
		return ["马缰",Stable.REINS-Vector2(0,97),Vector2(870,640),117]
	if _page in Stable.CHASE:
		return Stable.station(id)
	if id == "sides" and _page in ["s01","s03"]:
		return ["回街口",Vector2(915,320),Vector2(894,518),116]
	if id == "guess" and _page == "hall" and (_lead == "端菜的孩子" or "child" not in GameState.chapter.clues):
		return ["借空碗",Vector2(HOST.x,411),Vector2(1088,632),135]
	if id == "guess" and _page == "wrong":
		var rejected: Array = GameState.chapter.get("ruled_out",[])
		var x := 1480.0 if not rejected.is_empty() and rejected.back() == "cormorant" else 1190.0
		return ["换一桌",Vector2(x,451),Vector2(x,709),145]
	if id == "review" and _page == "wrong":
		return ["核对证词",Vector2(508,510),Vector2(575,716),160]
	return SPOTS[id]


func _sense(force: bool = false) -> void:
	if not _field or _moving:
		return
	var closest := -1
	var best := INF
	for i: int in _actions.size():
		var spot := _spot(_actions[i].id)
		var distance := _feet.distance_to(spot[2])
		if distance <= float(spot[3]) and distance < best:
			best = distance
			closest = i
	if closest == _nearest and not force:
		return
	_nearest = closest
	for mark in _markers:
		mark.queue_redraw()
	_hint.visible = closest >= 0 or not _has_walked
	if not _hint.visible:
		return
	if closest >= 0:
		var name_on_site: String = _spot(_actions[closest].id)[0]
		var action: String = _actions[closest].label
		if action in name_on_site:
			action = name_on_site
		elif name_on_site not in action and action.length() <= 8:
			action = name_on_site + " · " + action
		_hint.text = "E / 空格　" + action
	else:
		_hint.text = "WASD / 方向键　行走　·　点选人物或物件"
	var width := _world_font.get_string_size(_hint.text,HORIZONTAL_ALIGNMENT_LEFT,-1,26).x+100
	_hint.size = Vector2(width,64)
	_hint.position = Vector2((DESIGN.x-width)*0.5,951)
	_hint.mouse_filter = Control.MOUSE_FILTER_STOP if closest >= 0 else Control.MOUSE_FILTER_IGNORE
	_hint.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func refresh_from_state() -> void:
	var view: Dictionary = GameState.chapter_view()
	var page: String = GameState.chapter.get("stage","")
	# 主 HUD 会在装备、读档、刷新任务时重复通知，不能把同一段戏从头放。
	if page.is_empty() or page == _page:
		return
	var arrival: bool = _scene != view.get("place","驿馆") or _page.is_empty()
	_page = page
	_nearest = -1
	_scene = view.get("place", "驿馆")
	_voice = view.get("speaker", "旁白")
	_story.present_posthouse(_voice, view.get("body", ""))
	_actions = view.get("actions", [])
	_field = _page in FIELD_PAGES
	if _scene == "纸扎铺":
		# 第二段在对岸开局，须先确定过巷进度再摆四处物件和触区。
		_duration = _lane.begin(_page,GameState.chapter.moves)
	var count := mini(_actions.size(), _buttons.size())
	var width := minf(611, (1320.0 - (count - 1) * 16.0) / maxi(1, count))
	for i: int in range(_buttons.size()):
		var choice := _buttons[i]
		var mark := _markers[i]
		choice.visible = false
		mark.visible = false
		if i >= count:
			continue
		var action: Dictionary = _actions[i]
		if _field:
			var spot := _spot(action.id)
			# 触区覆盖实物及原引导位置。门与礼房相邻，不能挡住另一处入口。
			var table: bool = action.id in ["tables","goose","egret","cormorant"] or (_page == "wrong" and action.id == "review")
			mark.size = Vector2(238,226) if table else Vector2(158,232)
			if _page == "s02":
				mark.size = Vector2(139,112)
			if _page in Stable.CHASE:
				mark.size = Vector2(246,178)
			if action.id == "coffin":
				mark.size = Vector2(470,278)
			mark.position = spot[1]-Vector2(mark.size.x*0.5,26)
			if OS.is_debug_build():
				for earlier: int in i:
					assert(mark.get_rect().get_center().distance_to(_markers[earlier].get_rect().get_center()) > 40.0, "overlapping marks at "+_page)
			continue
		choice.text = action.label
		var points := 28
		var font := choice.get_theme_font("font")
		while points > 20 and font.get_string_size(choice.text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x > width - 105:
			points -= 1
		choice.add_theme_font_size_override("font_size", points)
		choice.size = Vector2(width, 67)
		choice.position = Vector2(1822 - width - (count - i - 1) * (width + 16), 981)
	_focus_choice(0)
	# 首次到场先留出阅读时间。再回到同一段堂中说明时可直接行动。
	_automatic = not _read_fields.has(_body.text) if _field else count == 1
	_read_time = maxf(3.4, 1.25 + _body.text.length()/8.2)
	_stage_positions(arrival)
	_diners.visible = _scene == "驿馆"
	_diners.queue_redraw()
	_stage.queue_redraw()
	_walker.queue_redraw()
	_breeze.queue_redraw()


func set_input_locked(locked: bool) -> void:
	_locked = locked
	set_process(not locked)
	for control: Button in [_next,_skip,_pause,_practice]:
		control.disabled = locked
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
		var ink := PAPER if i == index else Color("#ecd5b0")
		button.add_theme_color_override("font_color", ink)
		for style: String in ["font_hover_color","font_pressed_color","font_hover_pressed_color"]:
			button.add_theme_color_override(style, PAPER)
		(button.get_child(0) as Label).add_theme_color_override("font_color", PAPER if i == index else GOLD)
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
		var edge := Color("#ffd38a") if active else Color("#ae895e")
		var frame := PackedVector2Array([Vector2(0,11),Vector2(11,0),Vector2(w-11,0),
			Vector2(w,11),Vector2(w,h-11),Vector2(w-11,h),Vector2(11,h),Vector2(0,h-11)])
		_silk.draw_colored_polygon(frame,Color("#822f20f9") if active else Color("#1c1813f2"))
		var uv := PackedVector2Array()
		for v: Vector2 in frame:
			uv.append(Vector2(0.03+i*0.16+v.x/1480.0,0.48+v.y/860.0))
		_silk.draw_colored_polygon(frame,Color("#b5875021"),uv,Scroll.PAPER)
		frame.append(frame[0])
		_silk.draw_polyline(frame,edge,3 if active else 1.6,true)
		for y: float in [6.0,h-6.0]:
			_silk.draw_line(Vector2(14,y),Vector2(w-14,y),Color("#ab804766"),1.5)
		var seal := Rect2(15,15,36,37)
		_silk.draw_rect(seal,Color("#ac422e") if active else edge,active,-1.0 if active else 2.0)
		_silk.draw_rect(seal.grow(-3),GOLD if active else Color("#82603b"),false,1.2)
		var tip := Vector2(w-24,h*0.5)
		_silk.draw_colored_polygon(PackedVector2Array([tip+Vector2.LEFT*8,tip+Vector2.UP*5,
			tip+Vector2.RIGHT*8,tip+Vector2.DOWN*5]),edge)
	_silk.draw_set_transform(Vector2.ZERO)


# 每次只保留一段行程。离开驿馆、读档时，节点移除即取消，绝不延时派发旧选项。
func _stage_positions(arrival: bool) -> void:
	var old := _lead
	_arrival = arrival
	_lead = _voice if _voice in PEOPLE else HOSTS[_scene]
	_returning = old if not arrival and old != _lead else ""
	_return_from = _guest
	_guest_start = _guest if old == _lead and not arrival else Vector2(986,499)
	_guest_end = HOST
	_from = Vector2(918,523) if arrival else _feet
	_to = DECK
	if _scene != "纸扎铺":
		_duration = 0.72
	match _page:
		"door":
			_from = Vector2(708,719)
			_duration = 0.78
		"welcome":
			_to = Vector2(844,618) if GameState.chapter.route == "rescue" else Vector2(941,624)
			_guest_end = Vector2(1070,558)
			_duration = 1.58
		"seat":
			if _scene == "驿馆":
				_guest_start = BOWL_SEAT
				_guest_end = BOWL_SEAT
				_to = Vector2(832,643)
		"tables","egret","review":
			_to = Vector2(700,646)
			_guest_end = Vector2(1060,553)
			_duration = 1.08 if _page == "egret" else 1.42
		"child","guess","wrong":
			if old != _lead:
				_guest_start = CHILD
			_guest_end = Vector2(1128,594)
			_to = Vector2(995,652)
			_duration = 1.16
			if _page == "wrong":
				var excluded: Array = GameState.chapter.get("ruled_out",[])
				_guest_end = Vector2(1480,637) if not excluded.is_empty() and excluded.back() == "cormorant" else Vector2(1190,634)
		"shavings":
			_guest_start = CHILD
			_guest_end = Vector2(1748,522)
			_to = Vector2(1596,568)
			_duration = 2.06
		"kitchen":
			_to = Vector2(945,652)
			_duration = 1.39
		"follow":
			_lead = ""
			_to = Vector2(1076,656)
			_duration = 1.48
		"coffin":
			_guest_start = Vector2(615,687)
			_guest_end = Vector2(825,636)
			_to = Vector2(976,648)
			_duration = 2.24
		"plan":
			_guest_start = Vector2(825,636)
			_guest_end = Vector2(1174,621)
			_to = Vector2(894,664)
			_duration = 1.98
		"sign":
			_from = Vector2(702,716)
			_guest_start = Vector2(1282,667)
			_guest_end = Vector2(1098,630)
			_to = Vector2(840,638)
			_duration = 1.78
		"hidden","guarantor":
			_from = Vector2(840,638)
			_to = Vector2(848,636)
			_guest_start = Vector2(1098,630)
			_guest_end = Vector2(969,415) if _page == "hidden" else Vector2(1080,634)
			_duration = 2.51
		"board":
			_from = Vector2(848,649)
			_guest_start = Vector2(1132,614)
			_to = Vector2(819,628)
			_guest_end = Vector2(953,601)
			_duration = 1.96
		"trace":
			_to = Vector2(861,549)
			_guest_end = Vector2(735,166)
			_duration = 3.05
			_read_time += 1.27
		"registry":
			_guest_start = Vector2(1145,582)
			_guest_end = Vector2(1090,605)
			_to = Vector2(946,641)
			_duration = 1.05
		"end":
			var revisit := _read_fields.has(_body.text) and not arrival
			_duration = 0.51 if revisit else 2.0
			_to = _from if revisit else Vector2(842,641)
			_guest_end = Vector2(1145,582)
		"hall","sides":
			if not arrival:
				_to = _from
			_duration = 1.24 if _returning in ["老船工","端菜的孩子"] else 0.62
		"compare":
			_to = Vector2(796,605)
			_duration = 1.75
		"chase":
			_duration = 2.15
		"hoof":
			_to = Vector2(717,640)
			_duration = 1.88
		"cart_one","cart_two","cart_three":
			_to = _from
			_duration = 1.78
			_guest_start = Vector2(1420,539) if _page != "cart_two" else Vector2(388,545)
			_guest_end = Vector2(1001,500) if _page != "cart_two" else Vector2(823,505)
		"lure":
			_to = Vector2(1176,626)
			_guest_end = Vector2(830,596)
			_duration = 3.0
		"horses","saddle","pass":
			_to = Vector2(958,681)
			_guest_end = Vector2(1136,628)
			_duration = 1.39
	if _lead == "厨娘":
		_guest_start = _guest_end
	if not _field:
		_from.y = minf(_from.y,721)
	elif not arrival and _page in ["s01","review","wrong","guess"]:
		_to = _from
	if _field:
		# 新的说话人可能迎向玩家，留出可迈出下一步的落脚点。
		_guest = _guest_end
		if not _room_walkable(_to):
			for place: Vector2 in [_to+Vector2(0,102),_to+Vector2(-104,0),_to+Vector2(104,0),DECK]:
				if _room_walkable(place):
					_to = place
					break
	if _scene == "纸扎铺":
		_from = _lane.feet(0.0)
		_to = _lane.feet(1.0)
	_begin_motion()


func _begin_motion() -> void:
	_moving = true
	_elapsed = 0.0
	_sample_motion()
	_controls()


func _controls() -> void:
	var offer := not _moving and not _automatic
	_story.visible = not _field or _automatic
	_speaker.visible = _story.visible
	_body.visible = _speaker.visible
	for i: int in _buttons.size():
		_buttons[i].visible = offer and not _field and i < _actions.size()
		_markers[i].visible = offer and _field and i < _actions.size()
	_hint.visible = offer and _field
	if _hint.visible:
		_sense(true)
	_silk.queue_redraw()
	_practice.visible = offer and _page == "plan"
	_next.visible = _automatic
	_pause.visible = _automatic
	_skip.visible = _automatic or (_moving and not _field)
	if _automatic:
		_next.text = "E / 空格　开始走动" if _field else "E / 空格　下一句　›"
	_pause.text = "C　暂停自动" if GameState.auto_read else "C　自动播放"
	_skip.text = "F　略过此段" if _automatic else "F　略过动作"


func _close_narration() -> void:
	if _page in ["hall","guess","end"] or (_page == "sides" and _actions.size() > 1):
		_read_fields[_body.text] = true
	_automatic = false
	_next_press = Time.get_ticks_msec()+300
	_controls()
	_stage.queue_redraw()
	_walker.queue_redraw()
	_breeze.queue_redraw()


func _toggle_pause() -> void:
	if not _locked and _automatic:
		GameState.auto_read = not GameState.auto_read
		_controls()


func _dispatch(id: String) -> bool:
	_busy = true
	_next_press = Time.get_ticks_msec() + 260
	var ok := GameState.chapter_action(id)
	_busy = false
	return ok


func _choose(index: int) -> void:
	if _locked or _moving or _automatic or _busy or index < 0 or index >= _actions.size() or Time.get_ticks_msec() < _next_press:
		return
	var id: String = _actions[index].id
	if _field:
		_has_walked = true # 直接点选也算掌握操作，后续回到堂中不再重复提示。
	if id in ["rope","whistle"]:
		# 交给状态层前先收好队形。若战前档写入失败，停留在原来的战术页。
		_pending = id
		_from = _feet
		_to = Vector2(808,627) if id == "rope" else Vector2(980,637)
		_guest_start = _guest
		_guest_end = Vector2(1256,636)
		_duration = 1.34
		_arrival = false
		_next_press = Time.get_ticks_msec() + 180
		_begin_motion()
		return
	if _scene == "纸扎铺":
		_lane.choose(id,_feet)
	_dispatch(id)


func _finish_motion() -> void:
	_elapsed = _duration
	_sample_motion()
	_moving = false
	if not _pending.is_empty():
		var tactic := _pending
		_pending = ""
		if _dispatch(tactic):
			return
		_frame = 2
	if not _automatic:
		_next_press = Time.get_ticks_msec() + 300
	_controls()
	_walker.queue_redraw()


func _advance(fast: bool) -> void:
	if _locked or _busy or Time.get_ticks_msec() < _next_press:
		return
	# 只过没有分歧的页。即使数据意外成环，也不会阻塞主线程。
	for step: int in 8:
		if _moving:
			_finish_motion()
		if not is_inside_tree() or not _automatic:
			return
		if _field:
			_close_narration()
			return
		if not _dispatch(_actions[0].id) or not fast:
			return


func _ask_practice() -> void:
	if _practice.is_visible_in_tree() and not _locked and not _busy and _pending.is_empty():
		practice_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if _locked or _actions.is_empty() or not event is InputEventKey or not event.pressed or event.echo:
		return
	var count := mini(_actions.size(), _buttons.size())
	var key: int = event.keycode if event.keycode else event.physical_keycode
	if key == KEY_T and _practice.visible:
		get_viewport().set_input_as_handled()
		_ask_practice()
		return
	if key == KEY_C:
		get_viewport().set_input_as_handled()
		_toggle_pause()
		return
	if _automatic or _moving:
		if key in [KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_SPACE, KEY_F]:
			get_viewport().set_input_as_handled()
			_advance(key == KEY_F)
		return
	if _field:
		if key in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE]:
			get_viewport().set_input_as_handled()
			if _nearest >= 0:
				_choose(_nearest)
		return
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
	if not _moving and _automatic and not get_window().has_focus() and DisplayServer.get_name() != "headless":
		return
	var last_seat := int(_time*8)
	_time += delta
	if _diners.visible and int(_time*8) != last_seat:
		_diners.queue_redraw()
	_breeze.queue_redraw()
	if _moving or (_automatic and GameState.auto_read):
		var last := _elapsed
		_elapsed += delta
		if _moving:
			_sound_cues(last)
			if _elapsed >= _duration:
				_finish_motion()
				return
			_sample_motion()
		elif _elapsed >= _read_time:
			if _field:
				_close_narration()
			else:
				_dispatch(_actions[0].id)
	elif not _automatic:
		_walk_room(delta)


func _sound_cues(last: float) -> void:
	if (_page == "welcome" and GameState.chapter.route == "rescue") or _page == "follow":
		for beat: float in [0.51,0.88]:
			if last < beat and _elapsed >= beat:
				BattleAudio.cue(preload("res://audio/block.wav"),1.35 if _page == "welcome" else 0.72,-15)
	elif _page in Stable.CHASE:
		if last < 1.33 and _elapsed >= 1.33:
			BattleAudio.cue(preload("res://audio/block.wav"),0.68,-12)
	elif _page == "swallow" and last < _duration*0.65 and _elapsed >= _duration*0.65:
		BattleAudio.cue(preload("res://audio/block.wav"),0.81,-12)
	elif _page == "hidden" and last < 1.47 and _elapsed >= 1.47:
		BattleAudio.cue(preload("res://audio/break.wav"),1.18,-18)
	elif _page == "end" and GameState.chapter.identity == "hidden":
		for beat: float in [0.63,1.07,1.32]:
			if last < beat and _elapsed >= beat:
				BattleAudio.cue(preload("res://audio/block.wav"),1.28 if beat > 1.2 else 0.9,-16)
	elif _pending != "":
		if last < 0.46 and _elapsed >= 0.46:
			BattleAudio.cue(preload("res://audio/swing.wav"),0.85,-12)
	elif _page == "coffin" and last < 0.49 and _elapsed >= 0.49:
		BattleAudio.cue(preload("res://audio/swing.wav"),0.70,-15)
	elif _page in ["hidden","guarantor"] and last < 0.79 and _elapsed >= 0.79:
		BattleAudio.cue(preload("res://audio/block.wav"),0.82,-17)


func _sample_motion() -> void:
	var t := clampf(_elapsed / _duration,0.0,1.0)
	# 先揭纸，给玩家一拍时间认出脚印，再听桑禾开口。
	_story.modulate.a = smoothstep(0.34,0.44,t) if _page == "trace" else 1.0
	var walk := smoothstep(0.0,0.75,t)
	var guest_walk := smoothstep(0.0,0.89,t)
	if not _pending.is_empty():
		walk = smoothstep(0.0,0.32,t)
		guest_walk = smoothstep(0.0,0.50,t)
	elif _page == "plan":
		guest_walk = smoothstep(0.01,0.59,t)
	elif _page == "shavings":
		guest_walk = smoothstep(0.0,0.68,t)
		walk = smoothstep(0.20,0.80,t)
	elif _page == "sign":
		guest_walk = smoothstep(0.08,0.67,t)
		walk = smoothstep(0.03,0.62,t)
	elif _page in ["hidden","guarantor","trace"]:
		guest_walk = smoothstep(0.69,0.99,t) if _page == "hidden" else smoothstep(0.1,0.32,t)
		walk = smoothstep(0.45,0.95,t) if _page == "trace" else smoothstep(0.0,0.15,t)
	elif _page in ["tables","egret","review","kitchen"]:
		walk = smoothstep(0.0,0.43,t)
	_guest = _guest_start.lerp(_guest_end,guest_walk)
	_feet = _from.lerp(_to,walk)
	var direction := _to - _from
	# 开盖前先收脚，等人坐起才让开。分段取样，快进和读档不用补跑补间。
	if _page == "coffin":
		var edge := Vector2(854,643)
		walk = smoothstep(0.0,0.14,t) if t < 0.32 else smoothstep(0.32,0.62,t)
		_feet = _from.lerp(edge,walk) if t < 0.32 else edge.lerp(_to,walk)
		direction = edge-_from if t < 0.32 else _to-edge
		var climb := smoothstep(0.30,0.58,t)
		var land := smoothstep(0.58,0.92,t)
		_guest = _guest_start.lerp(Vector2(641,563),climb).lerp(_guest_end,land)
		_guest.y -= 113*sin(land*PI)
	elif _page == "trace":
		var perch := smoothstep(0.46,0.68,t)
		var leap := smoothstep(0.70,0.99,t)
		_guest = _guest_start.lerp(Vector2(745,541),perch).lerp(_guest_end,leap)
		_guest.y -= 95*sin(perch*PI)+28*sin(leap*PI)
	elif _page in ["child","guess","wrong"] or (_page == "plan" and _pending.is_empty()):
		_guest.y -= (103 if _page == "plan" else 36)*sin(guest_walk*PI)
	elif _page == "shavings":
		_guest.y += 23*sin(guest_walk*PI)+29*sin(PI*smoothstep(0.52,0.82,t))
	elif _page == "hidden":
		_guest.x += 48*sin(guest_walk*PI)
	if walk < 1.0 and walk > 0.0 and direction.length() > 5:
		_flip = direction.x < 0
		var row := 20 if absf(direction.x) >= absf(direction.y) else (26 if direction.y < 0 else 32)
		_frame = row + int(_feet.distance_to(_from)/25.0)%6
	else:
		_flip = _guest.x < _feet.x or _page in ["tables","egret","review","follow","board","coffin"] or _pending == "rope"
		_frame = 2
		if not _pending.is_empty():
			_frame = Actor.DRAW if t < 0.67 else Actor.GUARD
		elif _page == "coffin" and t < 0.32:
			_frame = Actor.GIVE
		elif _page in ["welcome","child","kitchen","tables","egret","board","hidden","guarantor"] and t < 0.91:
			_frame = 3
		elif _page == "trace":
			_frame = 38
	if _scene == "纸扎铺":
		_feet = _lane.feet(t)
	_walker.queue_redraw()


func _wind() -> void:
	# 换门时保留卷轴，只在院中压一道门帘阴影。与走步共用时钟，菜单暂停和快进一致。
	if _arrival and _elapsed < 0.34:
		var shade := 0.88*(1.0-smoothstep(0.0,0.34,_elapsed))
		_breeze.draw_rect(Rect2(0,0,DESIGN.x,843 if _field else 733),Color(0.055,0.067,0.091,shade))
	if _scene == "后厨":
		for i: int in 9:
			var age := fmod(_time*0.49+i*0.32,1.0)
			var steam := Vector2(469+107*(i%2)+19*(i%3)+sin(age*7+i)*8,415+26*(i%2)-age*86)
			_breeze.draw_circle(steam,4+10*age,Color(1,0.96,0.87,0.28*sin(PI*age)))
		for i: int in 9:
			var age := fmod(_time*0.42+i*0.43,1.0)
			var start := Vector2(287,209) if i%2 else Vector2(471,267)
			var steam := start + Vector2(21*(i%3-1)+sin(6*age+i)*12,-age*89)
			_breeze.draw_circle(steam,7+12*age,Color(1.0,0.95,0.87,0.19*sin(PI*age)))
	if _automatic and GameState.auto_read:
		_breeze.draw_line(Vector2(514,1061),Vector2(514+1307*minf(_elapsed/_read_time,1),1061),GOLD,2)
	for i: int in range(14):
		var t := fmod(_time * 0.10 + 0.37 * i, 1.0)
		var p := Vector2(fmod(i * 267 + t * 362 + 31 * sin(9 * t + i), 1920), 94 + 630 * t)
		var d := Vector2(6 * cos(t * 21 + i), 3)
		_breeze.draw_line(p - d, p + d, Color("#ffefc1bb") if i % 3 else Color("#d6984c99"), 3)


func _paint() -> void:
	_backdrop()
	match _scene:
		"后厨":
			_kitchen()
		"棺材铺":
			_workshop()
		"纸扎铺":
			_lane.paint(_stage)
		"车马棚":
			_yard()
		_:
			_banquet()
			if _page in ["egret","shavings"]:
				_wood_trail(7 if _page == "shavings" else 1)
			elif _page == "hall" and _actions.any(func(act: Dictionary) -> bool: return act.id == "shavings"):
				_wood_trail(8)
			if _page in ["wrong","review","guess","hall"]:
				for id: String in GameState.chapter.get("ruled_out",[]):
					_fish_bones(Vector2(1327,603) if id == "goose" else Vector2(1640,635))
	# 廊下遮阴，街心受光，边角与中景之间用半透明的色阶衔接。
	for edge: int in [0,1]:
		var x := 1920.0*edge
		var inner := x + (594 if edge == 0 else -594)
		_stage.draw_polygon(PackedVector2Array([Vector2(x,0),Vector2(inner,0),
				Vector2(inner,742),Vector2(x,742)]),PackedColorArray([
				Color("#0f1021bd"),Color("#1e233300"),Color("#10182a00"),Color("#0c142684")]))
	_wash(Rect2(0,0,1920,269),Color("#0e192766"),Color("#191f2300"))
	_wash(Rect2(0,576,1920,504 if _field else 174),Color("#1a172100"),Color("#14121f7a"))
	_prop(Street.BAMBOO, -47, 923, 487, Color("#4e696c"))
	_prop(Street.WILLOW, 2017, 986, 509, Color("#505963"))


func _prop(id: int, x: float, base: float, w: float, tint: Color = Color.WHITE) -> void:
	var r: Rect2 = Street.GARDEN_RECTS[id]
	var height := w * r.size.y / r.size.x
	_stage.draw_texture_rect_region(Street.GARDEN, Rect2(x - w/2, base - height, w, height), r, tint)


func _shop(id: int, x: float, base: float, w: float, tint: Color) -> void:
	var r: Rect2 = Street.SHOP_RECTS[id]
	var height := w * r.size.y / r.size.x
	_shadow(Vector2(x, base - 12), w * 0.53, 47)
	_stage.draw_texture_rect_region(Street.SHOPS, Rect2(x - w/2, base - height, w, height), r, tint)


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
	if ROOM_AT.has(_scene):
		# 四间屋子同用一张图集。中景以地脚为基线，人物、证物和遮挡留在动作层。
		_stage.draw_texture_rect_region(ROOMS,Rect2(Vector2.ZERO,DESIGN),Rect2(ROOM_AT[_scene],Vector2(784,441)))
		_wash(Rect2(0,0,1920,218),Color("#0a121ac2"),Color("#111b2400"))
		_wash(Rect2(0,441,1920,455),Color("#161c2800"),Color("#0a132071"))
		return
	_wash(Rect2(0, 0, 1920, 495), Color("#496776"), Color("#c5ae82"))
	_paving()
	_wash(Rect2(0, 362, 1920, 390), Color("#1629339b"), Color("#d4a57522"))
	for i: int in range(8):
		_prop(Street.BAMBOO if i % 2 else Street.WILLOW, i * 284, 363, 496, Color("#6a777a"))
	for i: int in range(6):
		_prop(Street.WALL, i * 385, 397, 391, Color("#96969b"))
	_prop(Street.MAPLE, 532, 410, 486, Color("#c89373"))
	_prop(Street.BAMBOO, 1400, 413, 481, Color("#8c9e9c"))
	_wing(0,false)
	_wing(2,true)
	_terrace()
	_shop(1,960,461,802,Color("#f2dfca"))
	_prop(Street.GATE, 1788,407,274,Color("#baa995"))
	_prop(Street.ROCK, 128, 591, 270, Color("#bcc4b9"))
	_prop(Street.FENCE, 1790, 659, 309, Color("#aab8b0"))
	# 檐下两盏纸灯。地点名由 HUD 在抵达时短暂显示。
	var eave := 214
	for x: int in [701, 1219]:
		_lantern(Vector2(x, eave + 105))
	_wash(Rect2(0, 0, 1920, 212), Color("#0c222ce8"), Color("#14282e00"))
	_wash(Rect2(0, 630, 1920, 450 if _field else 190), Color("#071d2800"), Color("#081f28c6"))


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
	# 战后撤下右前两桌给木车和账案让道，抄簿人留在后门廊下。
	for x: int in REAR_TABLES:
		_shadow(Vector2(x+5,521),84,22)
	for table: Vector3 in FRONT_TABLES:
		_feast(Vector2(table.x,table.y),table.z,table.x == 510)
		if _page in REGISTER_PAGES:
			break
	if _page in REGISTER_PAGES:
		_shadow(Vector2(964,642),106,19)
		for x: int in [891,1029]:
			_box(x,576,14,67,Color("#3a211a"))
			_box(x+3,605,6,34,Color("#945833"))
		_box(878,574,176,33,Color("#48281d"))
		_box(881,585,170,8,Color("#8f5735"))
		_box(881,585,170,2,Color("#ce9854"))
		_face(Rect2(6,11,118,28),Vector2(896,512),Vector2(1034,512),
			Vector2(1056,584),Vector2(874,584),Color("#aa856a"),Relic.grain())
		_box(874,581,182,4,Color("#e6b06f"))
		_oval(Vector2(1026,561),14,10,Color("#251f23"))
		_oval(Vector2(1026,558),11,7,Color("#080f1b"))
	# 一张门口讣帖。
	_box(770, 304, 58, 115, Color("#e1d4b9"))
	_stage.draw_rect(Rect2(775, 309, 48, 105), Color("#675546"), false, 2)
	var identity: String = GameState.chapter.get("identity","")
	var posted := "沈清尘" if identity == "guarantor" else "桑禾" if identity == "hidden" else "讣帖"
	for i: int in posted.length():
		var y := 337+31*i if posted.length() == 3 else 350+38*i
		_stage.draw_string(_serif, Vector2(778,y),posted[i],HORIZONTAL_ALIGNMENT_CENTER,42,28,INK)
	if identity == "hidden":
		_stage.draw_polyline(PackedVector2Array([Vector2(776,369),Vector2(793,394),Vector2(824,324)]),Color("#281811ef"),6,true)
	elif identity == "guarantor":
		_stage.draw_line(Vector2(785,399),Vector2(815,398),Scroll.SEAL,3,true)
		_box(813,400,8,8,Scroll.SEAL)


# 七桌共用两张小图。第一次摆席时绘制一次，换页、走动与飘纸均不重建。
static var _tables: Array[ImageTexture] = []


func _feast(p: Vector2, k: float, sawdust: bool = false, layer: Node2D = null) -> void:
	if _tables.is_empty():
		_make_tables()
	if not layer:
		layer = _stage
		_shadow(p+Vector2(6,1)*k,98*k,25*k)
	var tint := Color("#c3b6a9") if k < 1.0 else Color("#f5e7d5")
	layer.draw_texture_rect(_tables[1 if sawdust else 0],Rect2(p-Vector2(111,126)*k,Vector2(222,147)*k),false,tint)


# 后排独立低频绘制。席面盖住腰以下，桌前的走动、指引和白鹭席留在原图层。
func _draw_diners() -> void:
	var quiet: bool = _page in REGISTER_PAGES or GameState.chapter.get("finished",false)
	var pause := smoothstep(0.08,0.43,_elapsed) if _page == "welcome" else 0.0
	if not quiet:
		_seated(14,Vector2(265,435),1.39,false,Color("#bea591"),0.3,pause)
		_seated(19,Vector2(691,437),1.27,true,Color("#e1bfa7"),3.1,pause)
		_seated(54,Vector2(1266,429),1.38,true,Color("#d2b5ac"),5.3,pause)
		_seated(5,Vector2(1588,435),1.40,false,Color("#b1a496"),2.1,pause)
	_seated(10,Vector2(353,431),1.30,true,Color("#dabeb0"),4.6,pause)
	_seated(44 if GameState.chapter.s03.is_empty() else 8,Vector2(613,438),1.45,false,Color("#d2bba0"),1.9,pause)
	_seated(13,Vector2(1657,435),1.33,true,Color("#bdb4a9"),0.6,pause)
	for x: int in REAR_TABLES:
		_feast(Vector2(x,520),0.86,false,_diners)
	preload("res://world/inn_life.gd").draw(_diners,_page,_time,_elapsed,_feet,GameState.chapter)


func _seated(pose: int, seat: Vector2, zoom: float, left: bool, tint: Color,
		phase: float, pause: float) -> void:
	var side := -1.0 if left else 1.0
	var cycle := _time*(1.18+0.07*phase)+phase
	var sip := smoothstep(0.25,0.95,sin(cycle))*(1.0-pause)
	var lean := roundf(3*sip+2*pause)
	var anchor := seat+Vector2(side*lean,roundf(2*sip+sin(cycle*2)))
	_diners.draw_set_transform(anchor,0,Vector2(zoom*side,zoom))
	var crop := Rect2((pose%8)*128,(pose>>3)*80,128,56)
	_diners.draw_texture_rect_region(CAST,Rect2(-64,-56,128,56),crop,tint)
	_diners.draw_set_transform(Vector2.ZERO)
	# 进门答话时搁筷。对坐者有的举盏，有的只微微探身听。
	if pose in [19,54]:
		return
	var hand := seat+Vector2(side*(19-5*sip),-18-15*sip+6*pause)
	if pose in [14,44,13]:
		_diners.draw_line(hand,hand+Vector2(6*side,5),Color("#59331e"),10)
		_diners.draw_line(hand,hand+Vector2(6*side,4),Color("#ce9264"),6)
		for offset: int in [0,4]:
			var end := hand+Vector2(side*17,13+offset-18*sip+4*pause)
			_diners.draw_line(hand+Vector2(-7*side,-8+offset),end,Color("#4c271d"),3)
			_diners.draw_line(hand+Vector2(-7*side,-9+offset),end-Vector2(0,1),Color("#d7a759"),1.5)
	else:
		_diners.draw_rect(Rect2(hand-Vector2(8,6),Vector2(16,11)),Color("#262b36"))
		_diners.draw_rect(Rect2(hand-Vector2(6,5),Vector2(12,8)),Color("#95a9ad"))
		_diners.draw_line(hand-Vector2(9,6),hand+Vector2(9,-6),Color("#f7e1be"),3)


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


static func prepare_tables() -> void:
	if _tables.is_empty():
		_make_tables()
	Relic.grain()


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


# 厨娘系靛蓝包巾，手上有一条擦案布。独立色板，不借用青溪镇掌柜的头像。
static var _cook: ImageTexture


static func _kitchen_host() -> ImageTexture:
	if _cook:
		return _cook
	var palette := {
		"#":"211822","x":"332637","p":"574453","o":"995438","s":"db8f55",
		"f":"ffca88","l":"ffe5ab","w":"fff1cf","t":"d3bf9c","m":"a68773",
		"b":"293c55","a":"395e73","d":"619396","r":"7c3030","R":"b54a30",
		"u":"e88244","k":"5b352e"
	}
	var rows: Array[String] = [
		"                  #####",
		"                 #xpppx#",
		"             ######xxpx#",
		"           ##badddaab##",
		"          #badddddaaab###",
		"         #baaaaaaaabbbaa#",
		"        #bbbxxxxxbbbb#bb#",
		"        #x#pppxxxxxxx#aab#",
		"        ##xxx##xxpxxx#bba#",
		"        #x#ossso#xxxxx#bb#",
		"        ##sffllfs#x#xx#b#",
		"         #fllflffo#ss#x##",
		"         #kkofoooo#sf#x#",
		"         #f#flf##ffso#x#",
		"        #sf#fff#fffs#x##",
		"        #ffllffffss#xx#",
		"         #sfsoffsso###",
		"          #sfffssok#w##",
		"           ##ookkt#wwr##",
		"          #Rt#os#wt#ruuR#",
		"         #uRwt#twtt#RuuuR#",
		"        #uRrtwwwwwt#RuuRR#",
		"      ##Rr#wtwllwtt#uRrRr#",
		"   ###twRr#twllwttm#RrRRr#",
		"  #fs#wt#rr#twwwtm#RuuRr#",
		" #flfs#tm##mtwwtm#wwtRr#",
		" #sffo### #bbba##twtt##",
		"  ###    #daab#fs#tm#b#",
		"        #Raadt#ffs##ba#",
		"        #rrbwwtt##w#rb#",
		"       #rr#twwwwwtt#Rra#",
		"       #Rr#wwwwtwtm#Rr#b#",
		"       #R#twtwwtwtm#Rr###",
		"      #Rr#twtwwtwtm#RRr#",
		"      #rr#wwtwwwttm#RRr#",
		"     #RR#twwtwwwttm#Rrr#",
		"     #Rr#twtwwwwtmt#RRrr#",
		"     #r#twwtwwwwtmt#RRrr#",
		"    #rr#ttmmmmmmmmt#RrRrr#",
		"    #rr#ttttttttttt#rrRrr#",
		"     ##bbbbbaabbbbbbbb###",
		"      #baabbaaabbbbbbb#",
		"      #bbbbbbbbbbbbbb#",
		"       ##xxxx####xxx#",
		"      #mpxxx#  #mpxx#",
		"     #ppxxxx# #ppxxx#",
		"     ######## #######"
	]
	var sheet := Image.create_empty(32,48,false,Image.FORMAT_RGBA8)
	for y: int in rows.size():
		var line := rows[y]
		for x: int in line.length():
			if line[x] != " ":
				sheet.set_pixel(x,y,Color(palette[line[x]]))
	_cook = ImageTexture.create_from_image(sheet)
	return _cook


func _kitchen() -> void:
	# 取走六份鱼菜后，案板和热笼留在后院，未用的木签在厨娘手里。
	_feast(Vector2(1372,594),1.27)
	_shadow(Vector2(586,658),207,35)
	for x: int in [426,714]:
		_box(x,519,34,149,INK)
		_box(x+5,528,22,133,Color("#82432a"))
		_box(x+6,531,5,122,Color("#b5713b"))
		_box(x-2,646,38,19,Color("#584135"))
	_box(412,563,346,31,INK)
	_box(416,567,337,7,Color("#b26b39"))
	_box(378,486,411,80,INK)
	for i: int in 4:
		_box(383,489+16*i,401,15,Color("#ae6835") if i%2 else Color("#975329"))
		_box(384,489+16*i,398,2,Color("#d99852"))
	_box(381,554,405,7,Color("#713c25"))
	for i: int in 2:
		var x := 487+107*i
		var top := 501-26*(3-i)
		_oval(Vector2(x,503),57,18,SHADE)
		for j: int in 3-i:
			var base := 499-j*26
			_oval(Vector2(x,base),52,17,INK)
			_oval(Vector2(x,base-4),51,17,Color("#925024"))
			_box(x-51,base-25,102,22,Color("#a6652d"))
			for dx: int in range(-48,48,9):
				_box(x+dx,base-20,4,23,Color("#d59a4c") if dx < 12 else Color("#8d4a21"))
			_oval(Vector2(x,base-26),54,16,Color("#4f2b19"))
			_oval(Vector2(x,base-27),51,14,Color("#efb967"))
		_oval(Vector2(x,top),45,12,Color("#704322"))
		for d: int in [-26,0,26]:
			var bun := Vector2(x+d,top-1 if d else top+3)
			_oval(bun,15,9,Color("#d2a46a"))
			_oval(bun-Vector2(1,3),14,8,Color("#fff2c0"))
			_oval(bun-Vector2(1,9),4,4,Color("#edc68d"))
	_oval(Vector2(705,520),55,17,Color("#5e3522"))
	_oval(Vector2(705,514),54,17,Color("#de9e56"))
	for i: int in 6:
		var p := Vector2(675+10*i,501+i%2*4)
		_stage.draw_line(p,p+Vector2(10,24),INK,4)
		_stage.draw_line(p,p+Vector2(10,24),Color("#92512d"),2)


func _workshop() -> void:
	# 后架吊两口，地上另放薄板一口。绳头都绕到架右的木栓。
	for x: int in [154,650]:
		_shadow(Vector2(x,492),47,13)
		_box(x-11,216,23,278,Color("#2a1b18"))
		_box(x-7,216,12,276,Color("#7b4628"))
		_box(x-5,225,3,267,Color("#ad6b3b"))
		_stage.draw_line(Vector2(x,306),Vector2(x+signf(450-x)*68,223),Color("#47291b"),12)
	_box(125,216,555,24,Color("#2a1b18"))
	_box(128,218,549,14,Color("#7f492a"))
	_box(130,218,544,3,Color("#c28447"))
	_shadow(Vector2(585,623),198,21)
	_box(396,529,371,94,Color("#311c17"))
	_box(400,547,362,68,Color("#84442c"))
	_stage.draw_texture_rect_region(Relic.grain(),Rect2(401,552,360,59),Rect2(6,12,118,29),Color("#c49279"))
	_wash(Rect2(400,547,362,66),Color("#40172d55"),Color("#391a11aa"))
	for y: int in [556,573,594,606]:
		_box(409,y,343,2,Color("#421b19"))
		_box(409,y+2,343,2,Color("#bf88545c"))
	_box(391,501,378,47,Color("#ad7541"))
	_stage.draw_texture_rect_region(Relic.grain(),Rect2(392,502,376,41),Rect2(5,11,118,24),Color("#d79e6f"))
	_box(405,508,350,31,Color("#1c1516"))
	_box(391,537,378,5,Color("#da9957"))
	_box(391,544,378,6,Color("#472315"))
	for x: int in [432,711]:
		_box(x,540,16,81,Color("#372225"))
		_box(x+3,540,8,78,Color("#875734"))
		for y: int in [546,607]:
			_oval(Vector2(x+6,y),3,3,GOLD)
	for i: int in range(22):
		_box(453 + (i*41)%270, 647 + (i*13)%36, 13, 4, Color("#cdad75"))


func _yard() -> void:
	if _page in Stable.CHASE or _page == "lure":
		# 夜色从山外压到桥面。石栏留在桥的两侧，桥下是滩水和芦花。
		_wash(Rect2(0,0,1920,1080),Color("#07112bec"),Color("#0e203f45"))
		_wash(Rect2(0,364,1920,152),Color("#182b41bb"),Color("#29526999"))
		for i: int in 46:
			var p := Vector2(30+(i*243)%1890,390+(i*17)%102)
			_stage.draw_line(p,p+Vector2(12+(i%7)*4,0),Color("#9bb9b765"),2)
		for edge: int in [165,1640]:
			for i: int in 19:
				var p := Vector2(edge+i*9,500+13*sin(i))
				var tip := p+Vector2(-21+13*cos(i),-65-32*sin(i))
				_stage.draw_line(p,tip,Color("#746f45"),3)
				_stage.draw_line(tip,tip-Vector2(7,16),Color("#e0d7b5"),6)
		_prop(Street.FENCE,450,533,321,Color("#aba297"))
		_prop(Street.FENCE,1425,533,321,Color("#aba297"))
	else:
		_prop(Street.CART,225,598,279,Color("#b7ae98"))
		if _page not in ["saddle","pass"]:
			_prop(Street.CART,1611,571,347,Color("#c7b8a0"))
		_prop(Street.FENCE,266,733,301)
		_prop(Street.FENCE,1687,741,292)


func _fish_bones(bone: Vector2) -> void:
	_oval(bone,37,16,Color("#463023"))
	_oval(bone,34,14,Color("#735b42"))
	_stage.draw_line(bone-Vector2(29,0),bone+Vector2(23,0),PAPER,3,true)
	for x: int in range(-24,18,8):
		for side: int in [-1,1]:
			_stage.draw_line(bone+Vector2(x,0),bone+Vector2(x+6,side*9),PAPER,2,true)
	_oval(bone+Vector2(23,0),7,6,PAPER)
	_oval(bone+Vector2(24,-1),2,2,INK)


func _wood_trail(first: int = 1) -> void:
	# 足下的刨花从白鹭席绕到东侧角门，门里就是巷尾。
	for i: int in range(first,TRAIL.size()):
		var a: Vector2 = TRAIL[i-1]
		var b: Vector2 = TRAIL[i]
		for j: int in 9:
			var p := a.lerp(b,j/9.0)+Vector2(15*sin(i+j*11),11*cos(i*3+j))
			var d := Vector2(5+2*sin(i+j),0).rotated(j*2.7+i)
			_stage.draw_line(p-d+Vector2.DOWN*2,p+d+Vector2.DOWN*2,Color("#46250d"),5,true)
			_stage.draw_line(p-d,p+d,Color("#ffc66f") if j%3 else Color("#ffedb5"),4,true)
			_stage.draw_line(p+d,p+d+Vector2(2,-4),Color("#cf8644"),2,true)


# 调查提示由脚底位置决定。移动和换向只重画人物，席面与卷轴不跟着重绘。
func _room_walkable(p: Vector2) -> bool:
	if _page == "s02":
		return _lane.walkable(p)
	if not Rect2(180,516,1560,303 if _field else 213).has_point(p):
		return false
	if _lead != "" and p.distance_to(_guest) < 77.0:
		return false
	if _scene == "驿馆":
		for table: Vector3 in FRONT_TABLES:
			var obstacle := Vector2(table.x,table.y-20)
			if ((p-obstacle) * Vector2(0.52,1.0)).length() < 86.0:
				return false
		for x: int in [311,650,1270,1609]:
			if abs(p.x-x) < 126 and p.y < 550:
				return false
		if (_lead != "老船工" and p.distance_to(BOATMAN) < 72) or (_lead != "端菜的孩子" and p.distance_to(CHILD) < 72):
			return false
	elif _scene == "棺材铺":
		return p.x >= 797 and p.x <= 1275
	elif _scene == "后厨":
		return p.x >= 789 and p.x <= 1196
	elif _page in Stable.CHASE:
		var at: Vector2 = Stable.FEET[Stable.CHASE.find(_page)]
		return p.x >= 340 and p.x <= 1560 and not Rect2(at-Vector2(103,112),Vector2(206,126)).has_point(p)
	elif _scene == "车马棚":
		return p.x >= 657 and p.x <= 1375
	else:
		return p.x >= 748 and p.x <= 1290
	return true


func _walk_room(delta: float) -> void:
	var axis := Input.get_vector("move_left","move_right","move_up","move_down") if _field else Vector2.ZERO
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
	if not _has_walked and _feet != old:
		_has_walked = true
		if _nearest < 0:
			_hint.hide()
	_stride = fmod(_stride + _feet.distance_to(old), 152.0)
	var row := 20 if axis.x else 26 if axis.y<0 else 32
	_flip = axis.x < 0
	_frame = row + int(_stride / 152.0 * 6.0)
	_sense()
	_walker.queue_redraw()


# 脚步按位移选帧，停下恢复原站姿。与街上共用已缓存的腿部和衣摆。
static var _short_steps: Texture2D


func _person(index: int, foot: Vector2, zoom: float, flip: bool, stride: Vector2 = Vector2.ZERO,
		tag: String = "", clip: float = INF, grounded: bool = true, opacity: float = 1.0) -> void:
	var pos := foot.round()
	# 穿行前后两排桌案之间时，按桌面的椭圆后沿遮住鞋尖。
	if _scene == "驿馆" and pos.y < 635:
		for table: Vector3 in FRONT_TABLES:
			if _page in REGISTER_PAGES and table.x != 510:
				break
			var across := (pos.x-table.x)/(104*table.z)
			if absf(across) < 1.0:
				clip = minf(clip,table.y-(76.5+39*sqrt(1.0-across*across))*table.z)
				grounded = grounded and clip > pos.y+6
	if opacity <= 0 or clip <= pos.y-76*zoom:
		return
	var tint := Color(Color("#fff1dc"),opacity)
	if grounded:
		_walker.draw_set_transform(pos,0,Vector2(1,0.23))
		_walker.draw_circle(Vector2.ZERO,26*zoom,Color(0.06,0.09,0.15,0.51*opacity))
	_walker.draw_set_transform(pos,0,Vector2(-zoom if flip else zoom,zoom))
	if index == PEOPLE["桑禾"]:
		var pose := Actor.Shipwright.step(stride.length()/97.0) if stride.length_squared() > 1 else 0
		if not grounded and _page in ["trace","coffin"]:
			pose = 1
		var height := minf(80,76+(clip-pos.y)/zoom)
		_walker.draw_texture_rect_region(Actor.Shipwright.sheet(),Rect2(-64,-76,128,height),
			Rect2(pose*128,0,128,height),tint)
	elif index == PEOPLE["厨娘"]:
		_walker.draw_texture_rect(_kitchen_host(),Rect2(-24,-72,48,72),false,tint)
	elif index <= -3:
		# 当桌沿挡住脚时同步裁去贴图下端。落脚只跟随真实位移，站定后不再换步。
		var moving := stride.length_squared() > 1.0
		var step := posmod(floori(stride.length()/15.5),6)
		var lift := float([0,2,1,0,2,1][step]) if moving else 0.0
		var base := 704.0*0.096+lift
		var height := minf(720.0*0.096,base+(clip-pos.y)/zoom)
		if moving and height > base-10:
			if not _short_steps:
				_short_steps = ImageTexture.create_from_image(Actor._boot_strip())
			var boots := minf(15.0, height-base+11)
			_walker.draw_texture_rect_region(_short_steps,Rect2(-16,-11,32,boots),Rect2(step*128+48,65,32,boots),tint)
			height = minf(height,base-8-lift)
		if height > 0:
			_walker.draw_texture_rect_region(INN_CAST,Rect2(-23,-base,46,height),
					Rect2(GUEST_X[-3-index],0,480,height/0.096),tint)
	else:
		var texture: Texture2D = CAST
		var region := Rect2((index%8)*128,(index>>3)*80,128,minf(80,76+(clip-pos.y)/zoom))
		if stride.length_squared() > 1:
			var step := int(stride.length()/(zoom*10.0))%Actor.STEPS
			var row := 80 if absf(stride.y) > absf(stride.x) else 0
			var gait: Texture2D = Actor._gait(index) if Actor.HEMS.has(index) else null
			if gait:
				texture = gait
				region.position = Vector2(step*128,row)
			elif index in [7,9]:
				# 礼房和孩子的衣摆各异，保留原画衣襟，只补原图下十像素。
				if not _short_steps:
					_short_steps = ImageTexture.create_from_image(Actor._boot_strip())
				var mid := 62 if index == 9 else 64
				var boots := region.size.y-62
				if boots > 0:
					_walker.draw_texture_rect_region(_short_steps,Rect2(mid-80,-14,32,boots),
						Rect2(step*128+48,row+62,32,boots),tint)
				region.position.y += step%3
				region.size.y = minf(region.size.y,68-step%3)
		_walker.draw_texture_rect_region(texture,Rect2(Vector2(-64,-76),region.size),region,tint)
	_walker.draw_set_transform(Vector2.ZERO)
	if not tag.is_empty():
		var label := pos-Vector2(160,83*zoom)
		_walker.draw_string_outline(_world_font,label,tag,HORIZONTAL_ALIGNMENT_CENTER,320,23,5,Color("#142021"))
		_walker.draw_string(_world_font,label,tag,HORIZONTAL_ALIGNMENT_CENTER,320,23,Color("#fff0ca"))


func _bystanders(t: float) -> void:
	if _lead != "老船工":
		var approach := 0.0
		if _page == "welcome" and GameState.ferry_choice == "rescue":
			approach = smoothstep(0.24,0.87,t)
		elif _returning == "老船工":
			approach = 1.0-smoothstep(0.0,0.95,t)
		var old := BOATMAN.lerp(BOWL_SEAT,approach)
		old.y += 92*sin(approach*PI)
		var step := old-BOATMAN if approach > 0 and approach < 1 else Vector2.ZERO
		_person(PEOPLE["老船工"],old,1.58,_returning == "老船工" and approach > 0,step)
	if _lead != "端菜的孩子" and _page not in REGISTER_PAGES:
		var home := smoothstep(0.0,0.88,t) if _returning == "端菜的孩子" else 1.0
		var child := _return_from.lerp(CHILD,home)
		child.y -= 36*sin(home*PI)
		_person(9,child,1.62,home < 1,child-_return_from if home < 1 else Vector2.ZERO)
	if _page == "guarantor":
		# 后门廊下停笔，从窄道带走副本，脚底不穿过后排桌面。
		var leave := smoothstep(0.67,0.97,t)
		var here := Vector2(1111,442).lerp(Vector2(963,402),leave)
		var alpha := 1.0-smoothstep(0.85,0.98,t)
		_person(17,here,1.38,true,Vector2(-150,-40)*leave,"",INF,true,alpha)
		if alpha > 0:
			var copy := here+Vector2(-33,-51)
			_document(copy,-0.12,false,alpha)
			if t < 0.67:
				var nib := copy+Vector2(4,-18+31*smoothstep(0.32,0.64,t))
				_walker.draw_line(nib,nib+Vector2(25,-24),GOLD,3)
	if _page == "welcome" and t < 0.60:
		var reply := Vector2(_feet.x-130,_feet.y-171)
		var answer: String = DataLoader.first_chapter.door.actions[0].label
		_walker.draw_string_outline(_serif,reply,answer,HORIZONTAL_ALIGNMENT_CENTER,260,31,6,INK)
		_walker.draw_string(_serif,reply,answer,HORIZONTAL_ALIGNMENT_CENTER,260,31,Color("#fff0ca"))


func _draw_guest(t: float) -> void:
	var stride := _guest-_guest_start if _moving and _guest.distance_squared_to(_guest_end) > 1 else Vector2.ZERO
	var tag := _lead
	var clip := INF
	var grounded := true
	var alpha := 1.0
	if _page == "coffin" or _page == "trace":
		stride = Vector2.ZERO
		if _page == "coffin":
			clip = 538 if t < 0.69 else INF
			grounded = t >= 0.91
			if t < 0.47:
				tag = ""
		else:
			grounded = t < 0.46 or t > 0.98
			if t > 0.46:
				tag = ""
	elif _page == "hidden" and t > 0.7:
		tag = ""
		alpha = 1.0-smoothstep(0.9,0.99,t)
	var left := false if _page == "shavings" else stride.x < 0 if absf(stride.x) > 4 else _feet.x < _guest.x
	var flip := not left if _lead in ["厨娘","端菜的孩子"] else left
	_person(PEOPLE[_lead],_guest,1.62 if _lead == "端菜的孩子" else 2.0,
		flip,stride,tag,clip,grounded,alpha)


func _draw_walker() -> void:
	var t := clampf(_elapsed/_duration,0.0,1.0)
	if _scene == "纸扎铺":
		_lane.draw(_walker,t,_person)
		if _page == "s02":
			_person(_frame,_feet,2,_flip)
			_lane.carry(_walker,_feet)
		return
	if _scene == "驿馆":
		_bystanders(t)
		if _page in REGISTER_PAGES:
			_cart(t)
	elif _scene == "棺材铺":
		_hanging(t)
		_cart(t)
		_lid(t)
	elif _scene == "车马棚":
		Stable.draw(_walker,_page,t,_person)
		if _page not in Stable.CHASE and _page != "lure":
			var elder := _lead != "老镖师"
			_person(PEOPLE["老镖师"] if elder else PEOPLE["赶车姑娘"],Vector2(1424,593) if _page == "hoof" else Vector2(1291,578),1.75,elder)
	var hero_first := _feet.y < _guest.y
	if hero_first:
		_person(_frame,_feet,2,_flip)
	if _lead != "" and _page != "cart_three":
		_draw_guest(t)
	if not hero_first:
		_person(_frame,_feet,2,_flip)
	_draw_evidence(t)


func _draw_evidence(t: float) -> void:
	match _page:
		"chase","recipe":
			preload("res://world/inn_life.gd").kitchen(_walker,_page,t,_guest)
		"welcome":
			if GameState.ferry_choice == "rescue":
				var pass_bowl := smoothstep(0.62,0.95,t)
				var p := (_feet+Vector2(65,-82)).lerp(BOWL_SEAT+Vector2(38,-60),pass_bowl)
				_bowl(p-Vector2(0,18*sin(pass_bowl*PI)),t)
			else:
				_document(_feet+Vector2(73,-71),-0.15,true)
		"seat":
			if _scene == "驿馆":
				_bowl(BOWL_SEAT+Vector2(38,-60),1)
		"tables","review","egret","kitchen":
			_clue(t)
		"shavings":
			var scoop := smoothstep(0.61,0.76,t)-smoothstep(0.78,1.0,t)
			# 孩子原画已端着一只青边碗。只在碗沿挑出刨花，不再另画一只盘子。
			if t > 0.54:
				var curl := Vector2(1792,504).lerp(_guest+Vector2(32,-67),smoothstep(0.54,0.78,t))
				curl.y -= 9.0*scoop
				_walker.draw_arc(curl,6,-1,3.6,12,Color("#864425"),5)
				_walker.draw_arc(curl-Vector2(0,2),5,-1,3.6,12,Color("#ffdf9b"),3)
		"follow","coffin":
			_nail(t)
		"plan":
			_manifest(t)
		"sign","hidden","guarantor":
			_register(t)
		"board","trace":
			_rubbings(t)
		"end":
			_farewell(t)


func _farewell(t: float) -> void:
	if not _automatic:
		return
	var lift := smoothstep(0.05,0.29,t) - smoothstep(0.77,1.0,t)
	if lift <= 0:
		return
	var hand := _feet + Vector2(34+28*lift,-46-47*lift)
	if GameState.chapter.identity == "hidden":
		var knock := 0.0
		for beat: float in [0.315,0.535,0.66]:
			knock += maxf(0.0,1.0-absf(t-beat)*17.0)
		Relic.draw_half(_walker,hand+Vector2(6,9)*knock,0.16+knock*0.3,-1)
	else:
		var slant := smoothstep(0.25,0.65,t)
		_walker.draw_set_transform(hand,0.34-slant*0.53,Vector2(1,0.72+0.28*slant))
		_walker.draw_rect(Rect2(-23,-40,46,80),INK)
		_walker.draw_rect(Rect2(-21,-38,42,76),PAPER)
		for i: int in 3:
			_walker.draw_string(_serif,Vector2(-18,-16+i*23),"沈清尘"[i],HORIZONTAL_ALIGNMENT_CENTER,36,21,Color(INK,slant*0.73))
		_walker.draw_set_transform(Vector2.ZERO)


func _bowl(p: Vector2, t: float) -> void:
	_walker.draw_set_transform(p)
	_walker.draw_colored_polygon(PackedVector2Array([Vector2(-25,-3),Vector2(25,-3),
		Vector2(10,16),Vector2(-10,16)]),Color("#d3e1df"))
	_walker.draw_line(Vector2(-24,-3),Vector2(24,-3),Color("#fffce9"),6)
	_walker.draw_line(Vector2(-19,5),Vector2(19,5),Color("#385774"),3)
	_walker.draw_set_transform(Vector2.ZERO)
	var pulse := fmod(t*4.25,1.0)
	if t > 0.25 and t < 0.72:
		_walker.draw_arc(p,29+pulse*24,PI*1.2,PI*1.8,22,Color(PAPER,1-pulse),3,true)


func _document(p: Vector2, angle: float, stamp: bool, alpha: float = 1.0, zoom: float = 1.0) -> void:
	_walker.draw_set_transform(p,angle,Vector2.ONE*zoom)
	_walker.draw_rect(Rect2(-21,-26,42,54),Color(INK,alpha))
	_walker.draw_rect(Rect2(-19,-24,38,50),Color(PAPER,alpha))
	for i: int in 3:
		_walker.draw_line(Vector2(i*8-7,-18),Vector2(i*8-7,5),Color(Scroll.UMBER,alpha),2)
	if stamp:
		_walker.draw_rect(Rect2(0,6,14,14),Color(Scroll.SEAL,alpha))
	_walker.draw_set_transform(Vector2.ZERO)


# 碗底、灶间木签和桌下的刻痕用同一笔。嘴直、腿一长一短。
func _egret_mark(p: Vector2, k: float) -> void:
	_walker.draw_set_transform(p,0,Vector2.ONE*k)
	_walker.draw_polyline(PackedVector2Array([Vector2(-16,2),Vector2(-7,7),Vector2(4,3),
		Vector2(3,-8),Vector2(6,-13),Vector2(20,-13)]),INK,3,true)
	_walker.draw_line(Vector2(-9,5),Vector2(-9,16),INK,2.5)
	_walker.draw_line(Vector2(-3,6),Vector2(-3,12),INK,2.5)
	_walker.draw_set_transform(Vector2.ZERO)


func _tally(pos: Vector2, turn: float, gate: bool = false) -> void:
	_walker.draw_set_transform(pos,-0.12,Vector2(maxf(0.07,absf(cos(turn*PI))),1))
	_walker.draw_rect(Rect2(-19,-36,38,72),INK)
	_walker.draw_rect(Rect2(-17,-34,34,68),Color("#edbd75"))
	_walker.draw_rect(Rect2(-14,-31,28,62),Color("#905432"),false,2)
	_walker.draw_circle(Vector2(0,-24),3,INK)
	if turn > 0.5:
		if gate:
			for x: int in [-8,0,8]:
				_walker.draw_line(Vector2(x,-10),Vector2(x,16),INK,3)
			for y: int in [-12,7,13]:
				_walker.draw_line(Vector2(-11,y),Vector2(11,y),INK,3)
		else:
			for i: int in 7:
				var pen := Vector2(5 if i < 4 else -5,-16+i%4*10)
				_walker.draw_line(pen,pen+Vector2(-3,6),INK,3)
	_walker.draw_set_transform(Vector2.ZERO)
	if turn < 0.18 and not gate:
		_egret_mark(pos+Vector2(0,4),0.67)


func _clue(t: float) -> void:
	if _page == "kitchen":
		var fan := smoothstep(0.2,0.56,t)
		for i: int in 6:
			var tip := Vector2(1034+(i-2)*10*fan,545)
			_walker.draw_line(tip,tip+Vector2(-8,43),INK,8)
			_walker.draw_line(tip,tip+Vector2(-8,43),Color("#ab7952"),5)
		_tally(Vector2(1028,562).lerp(Vector2(986,503),smoothstep(0.47,0.82,t)),0)
	elif _page == "egret":
		# 两摞七只空碗从桌下露出。木签翻面后放回桌边，走动时不跟着玩家。
		for i: int in 7:
			var bowl := Vector2(489+44*(i%2),685-9*floori(i/2.0))
			_walker.draw_set_transform(bowl,0,Vector2.ONE*0.76)
			_walker.draw_circle(Vector2.ZERO,16,Color("#1e2734a0"))
			_walker.draw_colored_polygon(PackedVector2Array([Vector2(-22,-6),Vector2(22,-6),
				Vector2(12,8),Vector2(-12,8)]),Color("#b9cccb"))
			_walker.draw_line(Vector2(-20,-4),Vector2(20,-4),Color("#33516b"),4)
			_walker.draw_line(Vector2(-22,-8),Vector2(22,-8),PAPER,4)
		_walker.draw_set_transform(Vector2.ZERO)
		var raise := smoothstep(0.07,0.46,t)-smoothstep(0.78,1.0,t)
		_tally(Vector2(589,586).lerp(Vector2(622,531),raise),smoothstep(0.45,0.73,t))
		var along := smoothstep(0.50,1.0,t)*(TRAIL.size()-1)
		if along > 0 and along < TRAIL.size()-1:
			var i := floori(along)
			var start: Vector2 = TRAIL[i]
			var chip := start.lerp(TRAIL[i+1],along-i)
			for j: int in 4:
				var curl := chip+Vector2(12*j-18,sin(j+along*4)*10)
				_walker.draw_line(curl,curl+Vector2(8,-6),PAPER,4)
	else:
		var lift := smoothstep(0.31,0.68,t)
		var p := Vector2(569,588).lerp(_to-Vector2(71,95),lift)
		if _page == "review" and not _automatic:
			p = Vector2(569,588)
		_walker.draw_circle(p,29,Color("#293842"))
		_walker.draw_circle(p,26,Color("#eee5cc"))
		_walker.draw_arc(p,22,0,TAU,28,Color("#385774"),3)
		_egret_mark(p,1.0)


# 战前只晃动绳结，成败交给战棋。战后回来拆船板才看见断索那条路的悬棺落地。
func _hanging(t: float) -> void:
	var fallen: bool = _page in ["board","trace"] and GameState.chapter.tactic == "rope"
	for i: int in 2:
		var x := 285+241*i
		var sway := sin(t*TAU*2+i)*6 if _pending == "rope" else 0.0
		var y := 454 if fallen else 323+18*i
		_walker.draw_line(Vector2(x,230),Vector2(x+sway,288 if fallen else y-64),Color("#bc8b53"),5)
		if not fallen:
			_walker.draw_line(Vector2(x+sway,y-64),Vector2(x+sway-12,y-44),Scroll.SEAL,6)
			_walker.draw_line(Vector2(x+sway,y-64),Vector2(x+sway+10,y-41),Color("#d03c28"),6)
		for d: int in [-1,1]:
			var end := Vector2(x+67*d,y)
			_walker.draw_line(Vector2(x+sway,y-26 if fallen else y-66),end,Color("#d69859"),4)
		_walker.draw_texture_rect_region(GOODS,Rect2(x-110,y-32,220,66),Rect2(640,841,598,180),Color("#cbac94"))
		if _pending == "rope":
			var knot := Vector2(x+sway,y-64)
			var pulse := clampf((t-i*0.25)*1.4,0.0,1.0)
			_walker.draw_arc(knot,5+30*pulse,0,TAU,18,Color(GOLD,sin(PI*pulse)),3)


func _lid(t: float) -> void:
	var lift := smoothstep(0.2,0.51,t) if _page == "coffin" else 0.0 if _page == "follow" else 1.0
	var bounce := 0.0
	if _page == "follow":
		for beat: float in [0.51,0.88]:
			bounce += 12*maxf(0.0,1.0-absf(_elapsed-beat)*9)
	var at := Vector2(392,503).lerp(Vector2(144,473),lift)
	_walker.draw_set_transform(at-Vector2(0,bounce+38*sin(PI*lift)),-0.16*lift)
	_walker.draw_rect(Rect2(0,-6,377,49),Color("#3a231b"))
	_walker.draw_rect(Rect2(4,-3,369,34),Color("#a26a3e"))
	_walker.draw_texture_rect_region(Relic.grain(),Rect2(4,-3,369,34),Rect2(5,16,120,16),Color("#daa578"))
	for y: int in [3,15,24]:
		_walker.draw_line(Vector2(11,y),Vector2(362,y-2),Color("#60391e"),2)
	for x: int in [15,358]:
		_walker.draw_circle(Vector2(x,11),5,INK)
		_walker.draw_circle(Vector2(x,10),3,Color("#ae9671"))
	_walker.draw_set_transform(Vector2.ZERO)


func _nail(t: float) -> void:
	var tip := Vector2(809,650)
	var turn := 0.33
	if _page == "coffin":
		var pick := smoothstep(0.1,0.26,t)
		var pass_to_hand := smoothstep(0.28,0.56,t)
		tip = tip.lerp(Vector2(766,550),pick).lerp(_guest+Vector2(47,-71),pass_to_hand)
		turn -= pick*1.04
		if pass_to_hand > 0.78:
			_walker.draw_line(tip-Vector2(21,2),tip,Color("#673326"),13)
			_walker.draw_line(tip-Vector2(20,4),tip-Vector2(0,2),GOLD,7)
	_walker.draw_set_transform(tip,turn)
	_walker.draw_line(Vector2(-14,0),Vector2(20,0),INK,6)
	_walker.draw_line(Vector2(-14,-1),Vector2(20,-1),Color("#e0d4b0"),3)
	_walker.draw_line(Vector2(-13,-6),Vector2(-13,6),PAPER,4)
	_walker.draw_set_transform(Vector2.ZERO)


# 战前收件藏进车底，战后同一辆车在驿前停稳。原画轮毂的铜钉按车程滚动。
func _cart(t: float) -> void:
	var r: Rect2 = Street.GARDEN_RECTS[Street.CART]
	var w := 373.0
	var x := 1476.0
	var y := 653.0
	var roll := 0.0
	if _page in REGISTER_PAGES:
		w = 337.0
		roll = smoothstep(0.0,0.74,t) if _page == "sign" else 1.0
		x = 1602-141*roll
		y = 626+52*roll-absf(sin(roll*PI*4))*3
	elif not _pending.is_empty():
		roll = smoothstep(0.67,1.0,t)
		x += 51*roll
		y -= sin(PI*roll)*4
	var height := w*r.size.y/r.size.x
	_walker.draw_set_transform(Vector2(x-26,y-8),0,Vector2(1,0.17))
	_walker.draw_circle(Vector2.ZERO,w*0.41,SHADE)
	_walker.draw_set_transform(Vector2.ZERO)
	_walker.draw_texture_rect_region(Street.GARDEN,Rect2(x-w/2,y-height,w,height),r)
	var hub := Vector2(x-0.163*w,y-0.187*w)
	_walker.draw_circle(hub,9,INK)
	_walker.draw_line(hub,hub+Vector2(8,0).rotated(roll*(-2.49 if _page in REGISTER_PAGES else 0.81)),GOLD,5)
	if _page in REGISTER_PAGES and GameState.chapter.tactic == "whistle":
		_walker.draw_texture_rect(Parts.sprite("whistle"),Rect2(x+24,y-128,49,49),false)


func _manifest(t: float) -> void:
	var unfurl := smoothstep(0.50,0.85,t) if _pending.is_empty() else 1.0
	var gather := smoothstep(0.0,0.29,t) if not _pending.is_empty() else 0.0
	var hide := smoothstep(0.29,0.58,t) if not _pending.is_empty() else 0.0
	if unfurl > 0 and hide < 1:
		# 从车身侧面拉出暗屉，七张纸平排在同一块夹板上。
		var openness := unfurl*(1.0-hide)
		var at := Vector2(1380-72*openness,501+21*openness)
		_walker.draw_rect(Rect2(at+Vector2(-79,-14),Vector2(164,38)),Color(INK,openness))
		_walker.draw_texture_rect_region(Relic.grain(),Rect2(at-Vector2(76,16),Vector2(158,32)),
				Rect2(6,12,118,29),Color("#c2946b",openness))
		for i: int in 7:
			var slip := at+Vector2(22*(i-3)*(1.0-gather),0)
			_document(slip,0.0,true,openness,0.46)
		_walker.draw_line(at+Vector2(-78,16),at+Vector2(83,16),Color("#61311a",openness),5)
	if _pending == "whistle":
		var rush := smoothstep(0.04,0.53,t)
		var sentry := Vector2(1148,446).lerp(Vector2(1118,603),rush)
		var stride := Vector2(-30,157)*rush if rush < 1 else Vector2.ZERO
		_person(16,sentry,1.72,true,stride,"",INF,true,smoothstep(0.0,0.12,t))
		var brass := sentry-Vector2(42,57+31*smoothstep(0.48,0.61,t))
		_walker.draw_texture_rect(Parts.sprite("whistle"),Rect2(brass-Vector2(26,26),Vector2(52,52)),false)
		if t > 0.61:
			var call := smoothstep(0.61,0.96,t)
			for i: int in 2:
				_walker.draw_arc(brass,29+16*i+call*42,2.61,3.69,16,Color(PAPER,1-call),3,true)


func _register(t: float) -> void:
	var lay := smoothstep(0.52,0.84,t) if _page == "sign" else 1.0
	var p := (_guest-Vector2(59,80)).lerp(Vector2(961,547),lay)
	var turn := smoothstep(0.16,0.34,t)
	_walker.draw_set_transform(p,0.05,Vector2(0.55+lay*0.29,0.65))
	_walker.draw_rect(Rect2(-56,-45,111,91),Color("#21191692"))
	_walker.draw_rect(Rect2(-53,-44,106,88),INK)
	_walker.draw_rect(Rect2(-50,-41,100,82),PAPER)
	_walker.draw_line(Vector2(0,-40),Vector2(0,40),Scroll.RULE,2)
	for x: int in [-42,-37,-11,7,26,42]:
		_walker.draw_line(Vector2(x,-37),Vector2(x,38),Color("#aa69475c"),1.5)
	for y: int in [-32,-16,0,16,32]:
		_walker.draw_line(Vector2(-3,y),Vector2(3,y+3),INK,2)
	_walker.draw_rect(Rect2(-48,-39,96,78),Color("#ac634d90"),false,1.5)
	for i: int in 2:
		_walker.draw_string(_serif,Vector2(-49,-6+32*i),"桑禾"[i],HORIZONTAL_ALIGNMENT_CENTER,48,28,INK)
	if _page == "hidden":
		var tip := Vector2(-42,32)+Vector2(35,-65)*turn
		_walker.draw_line(Vector2(-42,32),tip,INK,5,true)
		if t < 0.41:
			_walker.draw_line(tip,tip+Vector2(-50,-20),Color("#37251a"),6)
			_walker.draw_line(tip-Vector2(11,4),tip-Vector2(50,20),GOLD,3)
	elif _page == "guarantor":
		if turn > 0:
			for i: int in 3:
				var stroke := clampf(turn*3-i,0.0,1.0)
				_walker.draw_string(_serif,Vector2(0,-17+23*i),"沈清尘"[i],HORIZONTAL_ALIGNMENT_CENTER,26,22,Color(INK,stroke))
		if t > 0.31:
			var press := 1.0+0.18*sin(smoothstep(0.31,0.44,t)*PI)
			_walker.draw_set_transform(p+Vector2(34,12),0.3,Vector2(0.55,0.8)*press)
			_walker.draw_circle(Vector2.ZERO,17,Scroll.SEAL)
			for i: int in [5,9,13]:
				_walker.draw_arc(Vector2.ZERO,i,0.15,PI*1.61,16,Color("#f9db9c80"),1,true)
	_walker.draw_set_transform(Vector2.ZERO)
	if _page == "hidden" and t > 0.32 and t < 0.90:
		var take := smoothstep(0.32,0.43,t)
		var stow := smoothstep(0.68,0.79,t)
		var tag := _guest+Vector2(-57+52*stow,-66-34*take+43*stow)
		if t < 0.58:
			_tally(tag,smoothstep(0.42,0.58,t),true)
		else:
			var split := smoothstep(0.58,0.66,t)
			var pass_left := smoothstep(0.63,0.80,t)
			var tuck := smoothstep(0.81,0.9,t)
			var left := Vector2(1041,534).lerp(_feet+Vector2(48,-87),pass_left)
			left += Vector2(-23*split,-24*sin(pass_left*PI)+tuck*37)
			Relic.draw_half(_walker,left,-0.12-0.38*split,-1)
			if t < 0.79:
				Relic.draw_half(_walker,tag+Vector2(21*split,0),-0.12+0.34*split,1)


func _rubbings(t: float) -> void:
	var press := smoothstep(0.19,0.49,t) if _page == "board" else 1.0
	var flip := smoothstep(0.48,0.76,t) if _page == "board" else 1.0
	var take := smoothstep(0.04,0.35,t) if _page == "trace" else 0.0
	var p := Vector2(619,515)
	Relic.draw_plank(_walker,p,flip,take)
	for i: int in 2:
		var reveal := press if i == 0 else smoothstep(0.66,0.82,t) if _page == "board" else 1.0
		if reveal <= 0 or take >= 1:
			continue
		var paper := Vector2(648+i*58,508)
		if i == 0:
			paper.x -= 64*flip
		var center := (_feet-Vector2(53,82)).lerp(paper,reveal*(1-take))
		_walker.draw_set_transform(center,0.09-i*0.21)
		_walker.draw_rect(Rect2(-33,-31,66,62),INK)
		_walker.draw_rect(Rect2(-31,-29,62,58),PAPER)
		if reveal > 0.77:
			_walker.draw_rect(Rect2(-12,1,24,24),Scroll.SEAL)
			_walker.draw_rect(Rect2(-9,4,18,18),PAPER,false,2)
			if i == 0:
				_walker.draw_string(_serif,Vector2(-31,-4),"沈泊川",HORIZONTAL_ALIGNMENT_CENTER,62,20,INK)
		_walker.draw_set_transform(Vector2.ZERO)
