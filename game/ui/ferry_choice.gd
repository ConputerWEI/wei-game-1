extends PanelContainer
## 船在眼前，两种去向留在画面下沿。确认后由主场景保存，离岸后才进入战斗。
signal picked(route: String)

const Ink := preload("res://ui/ink.gd")
const ROUTES := ["rescue","ledger"]
var _choices: Array[Button] = []
var _selected := -1
var _opened := 0
var _page := Control.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	add_child(_page)
	_page.draw.connect(_paint)
	for i in 2:
		var button := Button.new()
		Ink.bare(button)
		button.text = "选择守渡" if i == 0 else "选择截账"
		button.size = Vector2(553,124)
		button.draw.connect(_paint_route.bind(button,i))
		button.mouse_entered.connect(_select.bind(i))
		button.pressed.connect(_choose.bind(i))
		_page.add_child(button)
		_choices.append(button)
	visibility_changed.connect(_on_visibility_changed)
	_page.resized.connect(_layout)
	_on_visibility_changed()


func _layout() -> void:
	for i in _choices.size():
		_choices[i].position = Vector2(_page.size.x*0.5-568+583*i,_page.size.y-204)


func _on_visibility_changed() -> void:
	set_process_input(is_visible_in_tree())
	if is_visible_in_tree():
		_opened = Time.get_ticks_msec()
		_select(-1)
		_layout()
		_page.queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		_select(0 if event.is_action_pressed("ui_left") else 1)
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		# 对话连按不会替玩家决定。须先用方向键或鼠标选定一岸。
		if _selected >= 0 and Time.get_ticks_msec()-_opened >= 300:
			_choose(_selected)
	else:
		return
	get_viewport().set_input_as_handled()


func _choose(index: int) -> void:
	if is_visible_in_tree():
		picked.emit(ROUTES[index])


func _select(index: int) -> void:
	_selected = index
	for b in _choices:
		b.queue_redraw()


func _paint() -> void:
	var w := _page.size.x
	var h := _page.size.y
	var low := Color("#12100cfa")
	var high := Color(low,0)
	_page.draw_polygon(PackedVector2Array([Vector2(0,h-420),Vector2(w,h-420),Vector2(w,h),Vector2(0,h)]),PackedColorArray([high,high,low,low]))
	Ink.write(_page,Vector2(0,h-244),"船头朝哪边？",44,Ink.SILK,w,false,6)
	Ink.write(_page,Vector2(0,h-35),"←  →  选定去向      E / 空格  定夺      ·      渡前自动留档",23,Ink.GOLD,w,true,3)


func _paint_route(b: Button,i: int) -> void:
	var on := _selected == i
	var line := Ink.GOLD if on else Color("#c9ac78")
	Ink.wash(b,Rect2(Vector2.ZERO,b.size),Ink.CINNABAR if on else Color("#17150ff2"))
	Ink.rule(b,Vector2(15,5),516,line)
	Ink.rule(b,Vector2(535,117),-518,line)
	Ink.diamond(b,Vector2(38,62),14,Ink.BLACK,line)
	if on:
		Ink.diamond(b,Vector2(38,62),7,Ink.GOLD,Ink.SILK)
	Ink.write(b,Vector2(27,53),"逆流守渡  ·  护阿九上船" if i == 0 else "顺流截账  ·  追上黑篷船",34,Ink.SILK,504)
	var clue: bool = GameState.flags.umbrella_clue
	var detail := "与苏晚晴护住阿九，撑过四声梆响" if i == 0 else "与陆铮合击，四声梆响前破敌架势"
	if clue:
		detail = "苏晚晴随行，秦婆挑篷挡下首箭" if i == 0 else "陆铮随行，秦婆勾绳牵制押匣人"
	Ink.write(b,Vector2(28,93),detail,24,Ink.GOLD,505,true)
