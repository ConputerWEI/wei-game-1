extends Control
## 三汊驿。静景与行走独立绘制。只以真实剧情页驱动演出，不把中间帧存进章节。
const Street := preload("res://world/qixi_street.gd")
const Scroll := preload("res://ui/scroll.gd")
const CAST := preload("res://world/travellers.png")
const DESIGN := Vector2(1920, 1080)
const GOLD := Color("#ebc47d")
const PAPER := Color("#fff2d5")
const INK := Color("#39281c")
const SHADE := Color("#16202f93")
const PLACES := {
	"驿馆": [1, 0, 2], "后厨": [2, 1, 0], "棺材铺": [3, 2, 1],
	"纸扎铺": [2, 1, 0], "车马棚": [1, 3, 2]
}
const PEOPLE := {
	"礼房先生": 7, "老船工": 47, "账房": 5, "端菜的孩子": 9,
	"厨娘": -1, "桑禾": 15, "燕师傅": 44, "赶车姑娘": 19, "老镖师": 44
}
const HOSTS := {"驿馆":"礼房先生","后厨":"厨娘","车马棚":"老镖师","棺材铺":"桑禾","纸扎铺":"燕师傅"}
const DECK := Vector2(852,657)
const HOST := Vector2(1090,605)
const BOATMAN := Vector2(338,622)
const CHILD := Vector2(1466,591)
const Ink := preload("res://ui/ink.gd")
# 题签、落脚处与交互半径分开，站在桌边或台阶下便可交互。
const FIELD_PAGES := ["hall","sides","end","guess","review","wrong","egret","follow","s01","s03"]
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
	"follow": ["巷尾 · 棺材铺",Vector2(954,329),Vector2(957,502),106],
	"coffin": ["棺盖",Vector2(588,426),Vector2(795,628),130],
	"s01": ["礼房",Vector2(1084,359),Vector2(1090,628),146],
	"s02": ["纸扎铺",Vector2(1694,324),Vector2(1680,639),173],
	"s03": ["车马棚",Vector2(250,319),Vector2(237,584),165],
	"compare": ["礼簿",Vector2(1097,362),Vector2(1090,628),146],
	"hoof": ["马蹄",Vector2(505,396),Vector2(752,632),142],
	"back": ["回驿馆",Vector2(915,320),Vector2(894,518),116],
	"hall": ["回堂里",Vector2(915,320),Vector2(894,518),116]
}

var _stage := Node2D.new()
var _walker := Node2D.new()
var _feet := DECK
var _stride := 0.0
var _frame := 2
var _flip := false
var _field := false
var _read_fields := {}
var _has_walked := false
var _fish_table := ""
var _nearest := -1
var _hint := Label.new()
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


func _link(button: Button, rect: Rect2, action: Callable) -> void:
	button.position = rect.position
	button.size = rect.size
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Scroll.mark(button, true)
	button.add_theme_font_size_override("font_size", 27)
	button.pressed.connect(action)
	_stage.add_child(button)


func _build_panel() -> void:
	_speaker = _label(Rect2(99, 771, 340, 57), 37, Scroll.SEAL, true)
	_body = _label(Rect2(99, 830, 1716, 94), 29, Color("#32251a"))
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _nearest >= 0:
			_hint.accept_event()
			_choose(_nearest)
	)
	_body.add_theme_constant_override("line_spacing", 4)
	# 选项绢底与按钮分层，切换焦点不重绘整个驿馆。
	_link(_next, Rect2(98,940,363,65), _advance.bind(false))
	_link(_pause, Rect2(1230,940,233,65), _toggle_pause)
	_link(_skip, Rect2(1490,940,326,65), _advance.bind(true))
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
		Ink.bare(mark)
		mark.pressed.connect(_choose.bind(i))
		mark.draw.connect(_draw_marker.bind(i))
		_stage.add_child(mark)
		_markers.append(mark)


func _draw_marker(i: int) -> void:
	var mark := _markers[i]
	if not mark.visible or i >= _actions.size():
		return
	var lit := _nearest == i or mark.is_hovered()
	var w := mark.size.x
	Ink.wash(mark,Rect2(0,0,w,46),Ink.CINNABAR if lit else Color("#171b18ec"))
	Ink.write(mark,Vector2(0,32),mark.text,26,Ink.GOLD if lit else Ink.SILK,w,true,2)
	Ink.rule(mark,Vector2(w*0.5-7,44),-w*0.38)
	Ink.rule(mark,Vector2(w*0.5+7,44),w*0.38)
	Ink.diamond(mark,Vector2(w*0.5,47),8,Ink.CINNABAR,Ink.GOLD)


func _spot(id: String) -> Array:
	if id == "sides" and _page in ["s01","s03"]:
		return ["回街口",Vector2(915,320),Vector2(894,518),116]
	if id == "guess" and _page == "wrong":
		return ["换一桌",Vector2(1097,362),Vector2(1088,632),135]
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
	_hint.text = "E / 空格　" + str(_actions[closest].label) if closest >= 0 else "WASD / 方向键　行走　·　点选场中标记"
	var width := _world_font.get_string_size(_hint.text,HORIZONTAL_ALIGNMENT_LEFT,-1,26).x+100
	_hint.size = Vector2(width,64)
	_hint.position = Vector2((DESIGN.x-width)*0.5,951)
	_hint.mouse_filter = Control.MOUSE_FILTER_STOP if closest >= 0 else Control.MOUSE_FILTER_IGNORE
	_hint.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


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
	var page: String = GameState.chapter.get("stage","")
	# 主 HUD 会在装备、读档、刷新任务时重复通知，不能把同一段戏从头放。
	if page.is_empty() or page == _page:
		return
	var arrival: bool = _scene != view.get("place","驿馆") or _page.is_empty()
	_page = page
	_nearest = -1
	_scene = view.get("place", "驿馆")
	_voice = view.get("speaker", "旁白")
	_speaker.text = _voice
	_body.text = view.get("body", "")
	_actions = view.get("actions", [])
	_field = _page in FIELD_PAGES
	_speaker.position.y = 857 if _field else 771
	_body.position.y = 913 if _field else 830
	var count := mini(_actions.size(), _buttons.size())
	var width := minf(611, (1724.0 - (count - 1) * 16.0) / maxi(1, count))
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
			mark.text = spot[0]
			mark.size = Vector2(53+mark.text.length()*26,59)
			mark.position = spot[1]-mark.size*0.5
			mark.tooltip_text = action.label
			continue
		choice.text = action.label
		var points := 28
		var font := choice.get_theme_font("font")
		while points > 20 and font.get_string_size(choice.text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x > width - 105:
			points -= 1
		choice.add_theme_font_size_override("font_size", points)
		choice.size = Vector2(width, 67)
		choice.position = Vector2(1822 - width - (count - i - 1) * (width + 16), 941)
	_focus_choice(0)
	# 首次到场先留出阅读时间。再回到同一段堂中说明时可直接行动。
	_automatic = not _read_fields.has(_body.text) if _field else count == 1
	_read_time = maxf(3.4, 1.25 + _body.text.length()/8.2)
	_stage_positions(arrival)
	_stage.queue_redraw()
	_walker.queue_redraw()
	_breeze.queue_redraw()


func set_input_locked(locked: bool) -> void:
	_locked = locked
	set_process(not locked)
	for control: Button in [_next,_skip,_pause]:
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


# 每次只保留一段行程。离开驿馆、读档时，节点移除即取消，绝不延时派发旧选项。
func _stage_positions(arrival: bool) -> void:
	var old := _lead
	_lead = _voice if _voice in PEOPLE else HOSTS[_scene]
	_guest_start = _guest if old == _lead and not arrival else Vector2(986,499)
	_guest_end = HOST
	_from = Vector2(918,523) if arrival else _feet
	_to = DECK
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
				_guest_start = Vector2(673,576)
				_guest_end = Vector2(682,597)
				_to = Vector2(832,643)
		"tables","egret","review":
			_to = Vector2(700,646)
			_guest_end = Vector2(1060,553)
			_duration = 0.95
		"child","guess","wrong":
			if old != _lead:
				_guest_start = CHILD
			_guest_end = Vector2(1140,594)
			_to = Vector2(995,652)
			_duration = 0.89
		"kitchen":
			_guest_start = Vector2(1193,574)
			_to = Vector2(945,652)
		"follow":
			_lead = ""
			_to = Vector2(1076,656)
			_duration = 1.48
		"coffin":
			_guest_start = Vector2(617,536)
			_guest_end = Vector2(830,583)
			_to = Vector2(969,652)
			_duration = 1.42
		"plan":
			_to = Vector2(871,667)
			_duration = 0.86
		"sign":
			_from = Vector2(702,716)
			_guest_start = Vector2(1163,555)
			_to = Vector2(866,633)
			_duration = 0.95
		"hidden","guarantor":
			_to = Vector2(901,628)
			_guest_end = Vector2(1040,480) if _page == "hidden" else Vector2(1050,610)
			_duration = 1.96
		"board":
			_to = Vector2(819,628)
			_guest_end = Vector2(953,601)
		"trace":
			_to = Vector2(861,549)
			_guest_end = Vector2(690,226)
			_duration = 2.15
		"hall","sides","end":
			if not arrival:
				_to = _from
			_duration = 0.53
		"compare","hoof","pole","wall","cart_two":
			_to = Vector2(796,605)
		"lure","umbrella","cart_three","debt":
			_to = Vector2(959,609)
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
	_begin_motion()


func _begin_motion() -> void:
	_moving = true
	_elapsed = 0.0
	_sample_motion()
	_controls()


func _controls() -> void:
	var offer := not _moving and not _automatic
	_speaker.visible = not _field or _automatic
	_body.visible = _speaker.visible
	for i: int in _buttons.size():
		_buttons[i].visible = offer and not _field and i < _actions.size()
		_markers[i].visible = offer and _field and i < _actions.size()
	_hint.visible = offer and _field
	if _hint.visible:
		_sense(true)
	_silk.queue_redraw()
	_next.visible = _automatic
	_pause.visible = _automatic
	_skip.visible = _automatic or (_moving and not _field)
	_next.position = Vector2(816,850) if _field else Vector2(98,940)
	_pause.position.y = 850 if _field else 940
	_skip.position.y = _pause.position.y
	if _automatic:
		_next.text = "E / 空格　收卷行走" if _field else "E / 空格　下一句　›"
	_pause.text = "C　暂停自动" if GameState.auto_read else "C　自动播放"
	_skip.text = "F　略过此段" if _field else ("F　快进到选择" if _automatic else "F　略过动作")


func _close_narration() -> void:
	if _page in ["hall","guess"] or (_page == "sides" and _actions.size() > 1):
		_read_fields[_body.text] = true
	_automatic = false
	_next_press = Time.get_ticks_msec()+300
	_controls()
	_stage.queue_redraw()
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
	if _page == "guess":
		_fish_table = id
	if id in ["rope","whistle"]:
		# 交给状态层前先收好队形。若战前档写入失败，停留在原来的战术页。
		_pending = id
		_from = _feet
		_to = Vector2(808,627) if id == "rope" else Vector2(989,637)
		_guest_start = _guest
		_guest_end = Vector2(1195,598)
		_duration = 0.84
		_next_press = Time.get_ticks_msec() + 180
		_begin_motion()
		return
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


func _unhandled_input(event: InputEvent) -> void:
	if _locked or _actions.is_empty() or not event is InputEventKey or not event.pressed or event.echo:
		return
	var count := mini(_actions.size(), _buttons.size())
	var key: int = event.keycode if event.keycode else event.physical_keycode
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
	_time += delta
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
	elif last < 0.38 and _elapsed >= 0.38:
		if _page in ["hidden","guarantor"]:
			BattleAudio.cue(preload("res://audio/block.wav"),0.82,-17)
		elif _page == "coffin" or _pending != "":
			BattleAudio.cue(preload("res://audio/swing.wav"),0.85,-12)


func _sample_motion() -> void:
	var t := clampf(_elapsed / _duration,0.0,1.0)
	var walk := smoothstep(0.0,0.75,t)
	var guest_walk := smoothstep(0.0,0.89,t)
	if _page in ["hidden","guarantor","trace"]:
		guest_walk = smoothstep(0.43,0.96,t)
		walk = smoothstep(0.45,0.95,t) if _page == "trace" else smoothstep(0.0,0.24,t)
	_guest = _guest_start.lerp(_guest_end,guest_walk)
	_feet = _from.lerp(_to,walk)
	var direction := _to - _from
	if walk < 1.0 and walk > 0.0 and direction.length() > 5:
		_flip = direction.x < 0
		var row := 20 if absf(direction.x) >= absf(direction.y) else (26 if direction.y < 0 else 32)
		_frame = row + int(_feet.distance_to(_from)/25.0)%6
	else:
		_flip = _guest.x < _feet.x or _page in ["tables","egret","review","follow","board"] or _pending == "rope"
		_frame = 2
		if _pending != "":
			_frame = 39 if t < 0.55 else 42
		elif _page in ["welcome","child","kitchen","tables","board","hidden","guarantor"] and t < 0.91:
			_frame = 3
		elif _page == "trace":
			_frame = 38
	_walker.queue_redraw()


func _wind() -> void:
	if _scene == "后厨":
		for i: int in 9:
			var age := fmod(_time*0.49+i*0.32,1.0)
			var steam := Vector2(469+107*(i%2)+19*(i%3)+sin(age*7+i)*8,415+26*(i%2)-age*86)
			_breeze.draw_circle(steam,4+10*age,Color(1,0.96,0.87,0.28*sin(PI*age)))
	if _automatic and GameState.auto_read:
		_breeze.draw_line(Vector2(98,1012),Vector2(98+1718*minf(_elapsed/_read_time,1),1012),Scroll.SEAL,2)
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
			_paper_shop()
		"车马棚":
			_yard()
		_:
			_banquet()
			if _page == "egret":
				_wood_trail()
			elif _page == "wrong" and _fish_table in ["goose","cormorant"]:
				# 鱼骨只留在刚才查过的那只碟子里。
				var bone := Vector2(1327,603) if _fish_table == "goose" else Vector2(1640,635)
				_oval(bone,34,14,Color("#594a3a"))
				_stage.draw_line(bone-Vector2(29,0),bone+Vector2(23,0),PAPER,3,true)
				for x: int in range(-24,18,8):
					for side: int in [-1,1]:
						_stage.draw_line(bone+Vector2(x,0),bone+Vector2(x+6,side*9),PAPER,2,true)
				_oval(bone+Vector2(23,0),7,6,PAPER)
				_oval(bone+Vector2(24,-1),2,2,INK)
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
	# 四桌在后，三桌在前。白鹭席只留下木屑。
	for x: int in [311, 650, 1270, 1609]:
		_feast(Vector2(x, 520), 0.86)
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
	_prop(Street.CART, 274, 592, 267)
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


func _wood_trail() -> void:
	# 足下的刨花从白鹭席一直延伸到后门门槛，门里就是巷尾。
	var trail := [Vector2(540,702),Vector2(692,724),Vector2(803,693),Vector2(903,607),Vector2(951,527),Vector2(965,434)]
	for i: int in range(1,trail.size()):
		var a: Vector2 = trail[i-1]
		var b: Vector2 = trail[i]
		for j: int in 9:
			var p := a.lerp(b,j/9.0)+Vector2(15*sin(i+j*11),11*cos(i*3+j))
			var d := Vector2(5+2*sin(i+j),0).rotated(j*2.7+i)
			_stage.draw_line(p-d+Vector2.DOWN*2,p+d+Vector2.DOWN*2,Color("#46250d"),5,true)
			_stage.draw_line(p-d,p+d,Color("#ffc66f") if j%3 else Color("#ffedb5"),4,true)
			_stage.draw_line(p+d,p+d+Vector2(2,-4),Color("#cf8644"),2,true)


func _folio() -> void:
	# 地点、目标与进度统一由主场景显示，横卷只保留叙事和选项。
	if _field:
		if not _automatic:
			return
		var sheet := Rect2(42,843,1836,191)
		_wash(sheet,Color("#f7edcf"),Color("#e3d1a9"))
		_stage.draw_texture_rect_region(Scroll.PAPER,sheet,Rect2(0,364,1672,196),Color("#ffffff24"))
		_stage.draw_rect(sheet,Color("#65402d"),false,3)
		_stage.draw_rect(sheet.grow(-9),Color("#a37d48"),false,2)
		_box(101,912,1717,2,Color("#8e704768"))
		_box(75,870,8,36,Scroll.SEAL)
		return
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
	if not Rect2(180,516,1560,303 if _field else 213).has_point(p):
		return false
	if _lead != "" and p.distance_to(_guest) < 77.0:
		return false
	if _scene == "驿馆":
		for obstacle: Vector2 in [Vector2(510,668), Vector2(1327,664), Vector2(1640,687)]:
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


# 非主角只有单帧原画，路上用落足节奏抬肩，影子始终留在地面。主角复用六帧步态。
func _person(index: int, foot: Vector2, zoom: float, flip: bool, rise: float = 0, tag: String = "") -> void:
	var pos := foot.round()
	_walker.draw_set_transform(pos,0,Vector2(1,0.23))
	if rise < 20:
		_walker.draw_circle(Vector2.ZERO,26*zoom,Color("#10182782"))
	var head := pos - Vector2(0,roundf(rise))
	_walker.draw_set_transform(head,0,Vector2(-zoom if flip else zoom,zoom))
	if index == PEOPLE["厨娘"]:
		_walker.draw_texture_rect(_kitchen_host(),Rect2(-24,-72,48,72),false,Color("#fff1dc"))
	else:
		var region := Rect2((index%8)*128,(index>>3)*80,128,80)
		_walker.draw_texture_rect_region(CAST,Rect2(-64,-76,128,80),region,Color("#fff1dc"))
	_walker.draw_set_transform(Vector2.ZERO)
	if not tag.is_empty():
		var label := head-Vector2(160,83*zoom)
		_walker.draw_string_outline(_world_font,label,tag,HORIZONTAL_ALIGNMENT_CENTER,320,23,5,Color("#142021"))
		_walker.draw_string(_world_font,label,tag,HORIZONTAL_ALIGNMENT_CENTER,320,23,Color("#fff0ca"))


func _draw_walker() -> void:
	var t := clampf(_elapsed/_duration,0.0,1.0)
	if _scene == "驿馆":
		if _lead != "老船工":
			var approach := smoothstep(0.41,0.97,t) if _page == "welcome" and GameState.ferry_choice == "rescue" else 0.0
			_person(47,BOATMAN.lerp(Vector2(673,576),approach),1.58,false,absf(sin(approach*PI*7))*5)
		if _lead != "端菜的孩子":
			_person(9,CHILD,1.53,false)
		if _page == "guarantor":
			# 具保后，窥簿的人在廊下停笔，随即往右侧厢房退走。
			var retreat := smoothstep(0.68,1,t)
			_person(17,Vector2(1230,469).lerp(Vector2(1634,468),retreat),1.39,true,absf(sin(retreat*PI*9))*4)
		if _page == "welcome" and t < 0.60:
			var reply := Vector2(_feet.x-130,_feet.y-171)
			var answer: String = DataLoader.first_chapter.door.actions[0].label
			_walker.draw_string_outline(_serif,reply,answer,HORIZONTAL_ALIGNMENT_CENTER,260,31,6,INK)
			_walker.draw_string(_serif,reply,answer,HORIZONTAL_ALIGNMENT_CENTER,260,31,Color("#fff0ca"))
	if _scene == "车马棚":
		var elder := _lead != "老镖师"
		_person(44 if elder else 19,Vector2(1202,568),1.75,elder)
	var hero_first := _feet.y < _guest.y
	if hero_first:
		_person(_frame,_feet,2,_flip)
	if _lead != "":
		var travel := _guest_start.distance_to(_guest)
		var rise := 5*absf(sin(travel*PI/46)) if _moving and _guest != _guest_end else 0.0
		var face_left := _feet.x < _guest.x
		if _page == "coffin":
			rise += sin(smoothstep(0.10,0.82,t)*PI)*68
		elif _page == "trace":
			rise += sin(smoothstep(0.43,0.96,t)*PI)*152
		var show_name := _page != "trace" or t < 0.48
		if _page != "coffin" or t >= 0.1:
			_person(PEOPLE[_lead],_guest,1.76 if _lead == "端菜的孩子" else 2.0,
				not face_left if _lead in ["厨娘","端菜的孩子"] else face_left,rise,_lead if show_name else "")
	if not hero_first:
		_person(_frame,_feet,2,_flip)
	_draw_evidence(t)


func _draw_evidence(t: float) -> void:
	match _page:
		"welcome":
			if GameState.ferry_choice == "rescue":
				_bowl(_feet+Vector2(69,-71),t)
			else:
				_document(_feet+Vector2(73,-71),-0.15, true)
		"tables","review","egret":
			_bowl(Vector2(606,580),t)
		"kitchen":
			for i: int in 7:
				var tip := Vector2(1000+9*i,534-13*smoothstep(0.18,0.85,t)*int(i == 6))
				_walker.draw_line(tip,tip+Vector2(-8,43),INK,8)
				_walker.draw_line(tip,tip+Vector2(-8,43),GOLD if i == 6 else Color("#ab7952"),5)
		"follow","coffin":
			var lift := smoothstep(0,0.42,t) if _page == "coffin" else 0.0
			var jump := 8.0*maxf(0,1.0-absf(_elapsed-0.51)*10)+6.0*maxf(0,1.0-absf(_elapsed-0.88)*10)
			_walker.draw_set_transform(Vector2(395,510-jump),-0.94*lift)
			_walker.draw_rect(Rect2(0,-6,369,42),Color("#452519"))
			_walker.draw_rect(Rect2(5,-3,359,31),Color("#a97547"))
			for y: int in [4,16,24]:
				_walker.draw_line(Vector2(14,y),Vector2(348,y-2),Color("#7f482e"),2)
			_walker.draw_set_transform(Vector2.ZERO)
		"plan":
			if _pending == "whistle":
				_person(16,Vector2(1340,560).lerp(Vector2(1120,542),t),1.7,true)
			elif _pending == "rope":
				for x: int in [457,707]:
					_walker.draw_line(Vector2(x,268),Vector2(x,500),Color("#ffdb8b"),6)
			else:
				for i: int in 7:
					_document(_guest+Vector2(-86+i*8,-68),-0.52+i*0.15,false)
		"sign","hidden","guarantor":
			_register(t)
		"board","trace":
			for i: int in 2:
				_document(Vector2(660+i*57,506),0.12-i*0.22,true)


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


func _document(p: Vector2, angle: float, stamp: bool) -> void:
	_walker.draw_set_transform(p,angle)
	_walker.draw_rect(Rect2(-21,-26,42,54),INK)
	_walker.draw_rect(Rect2(-19,-24,38,50),PAPER)
	for i: int in 3:
		_walker.draw_line(Vector2(i*8-7,-18),Vector2(i*8-7,5),Scroll.UMBER,2)
	if stamp:
		_walker.draw_rect(Rect2(0,6,14,14),Scroll.SEAL)
	_walker.draw_set_transform(Vector2.ZERO)


func _register(t: float) -> void:
	var p := Vector2(965,542)
	_walker.draw_set_transform(p,0.08)
	_walker.draw_rect(Rect2(-53,-44,106,88),INK)
	_walker.draw_rect(Rect2(-50,-41,100,82),PAPER)
	_walker.draw_line(Vector2(0,-40),Vector2(0,40),Scroll.RULE,2)
	for i: int in 2:
		_walker.draw_string(_serif,Vector2(-49,-6+32*i),"桑禾"[i],HORIZONTAL_ALIGNMENT_CENTER,48,28,INK)
	if _page == "hidden":
		var stroke := smoothstep(0.14,0.35,t)
		_walker.draw_line(Vector2(-42,32),Vector2(-42,32)+Vector2(35,-65)*stroke,INK,5,true)
	elif _page == "guarantor" and t > 0.19:
		_walker.draw_set_transform(p+Vector2(27,6),0.3,Vector2(0.72,1))
		_walker.draw_circle(Vector2.ZERO,17,Scroll.SEAL)
		for i: int in [5,9,13]:
			_walker.draw_arc(Vector2.ZERO,i,0.15,PI*1.61,16,Color("#f9db9c80"),1,true)
	_walker.draw_set_transform(Vector2.ZERO)
	if _page == "guarantor":
		_document(Vector2(1190,414)+Vector2(404,0)*smoothstep(0.68,1,t),0.1,false)
	elif _page == "hidden" and t > 0.34:
		_walker.draw_rect(Rect2(_guest-Vector2(67,97),Vector2(31,51)),Color("#bd8251"))
		_walker.draw_rect(Rect2(_guest-Vector2(63,92),Vector2(23,42)),INK,false,2)
