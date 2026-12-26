extends Control
## 城镇与驿馆共用。环境只移动小地图上的人、目标与场景指路标。
const Ink := preload("res://ui/ink.gd")
const Scroll := preload("res://ui/scroll.gd")
const Guide := preload("res://ui/quest_guide.gd")
const Chapter := preload("res://systems/first_chapter.gd")
const ART := preload("res://ui/travel.svg")
const Shops := preload("res://world/qixi_street.gd")
const NAMES := ["侠客","武学","经脉","任务","舆图","存/读档"]
const HINTS := ["装备与同行","招式装配","修习经脉","切换追踪","选择去处","存档与读档"]
const KEYS := ["I","K","P","J","G","Esc"]
signal shortcut(index: int)
signal book_opened(open: bool)
var track := "main"
var _town: Node
var _target: Node3D
var _entries: Array[Dictionary]
var _row: Dictionary
var _cursor := 0
var _place := ""
var _bar := HBoxContainer.new()
var _tracker := Button.new()
var _map := Button.new()
var _route := Control.new()
var _pin := Control.new()
var _map_fade: Tween
var _last := Vector3.INF
var _view := Transform3D.IDENTITY
var _facing := Vector2.UP
var _arrow := Vector2.ZERO
var _dots: Array[Vector2] = []
var _page := Control.new()
var _log := PanelContainer.new()
var _lines := VBoxContainer.new()
var _heading: Label
var _entry_buttons: Array[Button] = []
var _notes_title: Label
var _notes: Array[Label] = []
var _help: Label
var _keys: Label
var _book_state: Array = []
var _goal_width := 510.0
var coach := Button.new()
var _home := false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_tracker)
	Ink.bare(_tracker)
	_tracker.size = Vector2(446,129)
	_tracker.position = Vector2(0,25)
	_tracker.pressed.connect(shortcut.emit.bind(3))
	_tracker.draw.connect(_draw_tracker)
	add_child(_map)
	Ink.bare(_map)
	_map.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	_map.position = Vector2(size.x-341,size.y-213)
	_map.size = Vector2(312,168)
	_map.pressed.connect(shortcut.emit.bind(4))
	_map.draw.connect(_draw_map)
	_map.add_child(_route)
	_route.mouse_filter = MOUSE_FILTER_IGNORE
	_route.draw.connect(_draw_route)
	add_child(_pin)
	_pin.mouse_filter = MOUSE_FILTER_IGNORE
	_pin.draw.connect(_draw_pin)
	add_child(_bar)
	_bar.add_theme_constant_override("separation",10)
	_bar.mouse_filter = MOUSE_FILTER_IGNORE
	for i in NAMES.size():
		var b := Button.new()
		Ink.bare(b)
		b.text = NAMES[i]
		b.custom_minimum_size = Vector2(82,110)
		b.draw.connect(_draw_medal.bind(b,i))
		b.pressed.connect(shortcut.emit.bind(i))
		_bar.add_child(b)
	add_child(coach)
	Ink.action(coach,226,54,25)
	add_child(_page)
	_page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_page.hide()
	_page.draw.connect(func() -> void: _page.draw_rect(Rect2(Vector2.ZERO,_page.size),Color("#16120ecc")))
	_page.add_child(_log)
	Scroll.dialog(_log,1190,756)
	_log.add_child(_lines)
	_lines.add_theme_constant_override("separation",17)
	_build_book()
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	_last = Vector3.INF
	_bar.position = Vector2(size.x-568,18.0)
	_map.position = Vector2(size.x-341,size.y-213)
	coach.position = Vector2(size.x-265,139)
	_tracker.size.y = 158 if GameState.current_map in ["posthouse","wudang","luoyang"] else 129
	_tracker.queue_redraw()


func refresh(scene: Node) -> void:
	var previous := _row
	var old_place := _place
	_home = GameState.current_map == "qixi_town"
	_town = scene if _home and is_instance_valid(scene) and "_interactables" in scene and "player_body" in scene else null
	_place = "青溪镇" if _home else "雁回渡"
	if GameState.current_map == "posthouse" and not GameState.in_combat():
		_place = "三汊驿  ·  " + str(GameState.chapter_view().get("place","驿馆"))
	elif GameState.current_map == "wudang":
		_place = Guide.wudang_place()
	elif GameState.current_map == "luoyang":
		_place = "洛阳票号"
	_map.visible = _home
	coach.visible = "item_road" in GameState.inventory and GameState.current_map in ["qixi_town","posthouse"]
	coach.text = "快行 · 三汊驿" if _home else "快行 · 青溪"
	if GameState.in_combat() or GameState.current_map == "world_map_mini":
		return
	_entries = Guide.entries()
	_row = _entries[0]
	for row in _entries:
		if row.id == track:
			_row = row
	track = _row.id
	if previous.get("goal") != _row.goal:
		_goal_width = maxf(510.0,190.0+WuxiaTheme.create_cjk_font().get_string_size(_row.goal,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x)
	_target = null
	if is_instance_valid(_town):
		for entry: Dictionary in _town._interactables:
			if entry.id == _row.target:
				_target = entry.node
	_pin.visible = is_instance_valid(_target)
	if previous != _row or old_place != _place:
		_tracker.size.y = 158 if GameState.current_map in ["posthouse","wudang","luoyang"] else 129
		_tracker.queue_redraw()
	if _home:
		_last = Vector3.INF
		_pin.queue_redraw()
	if reading():
		_cursor = clampi(_cursor,0,_entries.size()-1)
	_fill()


func _process(_delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(_town) or reading():
		return
	var p: Vector3 = _town.player_body.position
	var cam: Camera3D = _town.camera
	if p == _last and cam.global_transform == _view:
		return
	_view = cam.global_transform
	if p != _last and _last.is_finite() and p.distance_squared_to(_last) < 1.0:
		_facing = Vector2(p.x-_last.x,p.z-_last.z).normalized()
	_last = p
	_dots.clear()
	for actor: Node3D in _town._actors.values():
		if actor.visible and actor != _target:
			_dots.append(_coord(actor.position))
	_route.queue_redraw()
	# 右下有角色进入时收淡地图，把人物和点选权交还给街景。
	var blocking := false
	for actor: Node3D in _town._actors.values():
		if actor.visible and Rect2(_map.position-Vector2(48,58),Vector2(400,309)).has_point(cam.unproject_position(actor.global_position+Vector3.UP)):
			blocking = true
			break
	if blocking != (_map.mouse_filter == MOUSE_FILTER_IGNORE):
		_map.mouse_filter = MOUSE_FILTER_IGNORE if blocking else MOUSE_FILTER_STOP
		if _map_fade:
			_map_fade.kill()
		_map_fade = create_tween()
		_map_fade.tween_property(_map,"modulate:a",0.0 if blocking else 1.0,0.14)
	if not is_instance_valid(_target) or not _target.visible:
		_pin.hide()
		return
	_pin.show()
	var spot := cam.unproject_position(_target.global_position+Vector3.UP*2.91)
	var dest := spot.clamp(Vector2(48,58),size-Vector2(48,163))
	if dest.x < 430 and dest.y < 172:
		dest.y = 172
	if dest.x > size.x-565 and dest.y < 164:
		dest.y = 164
	if dest.x > size.x-368 and dest.y > size.y-254:
		dest.y = size.y-254
	var off := (spot-dest).length_squared() > 16
	_pin.position = dest.round()
	var dir := (spot-dest).normalized() if off else Vector2.ZERO
	if _arrow != dir:
		_arrow = dir
		_pin.queue_redraw()


func _draw_tracker() -> void:
	if _row.is_empty():
		return
	var b := _tracker
	var main: bool = _row.id == "main"
	var gold := Ink.GOLD if main else Color("#a9e6ce")
	Ink.wash(b,Rect2(-28,0,_goal_width,126),Color("#181914e4"),true)
	var p := Vector2(59,49)
	b.draw_line(p-Vector2(0,35),p+Vector2(0,57),gold,2)
	Ink.diamond(b,p,32,Ink.BLACK,gold)
	Ink.diamond(b,p,27,Ink.CINNABAR if main else Scroll.PINE,gold,1)
	Ink.write(b,p+Vector2(-22,9),"主" if main else "支",26,Ink.SILK,44)
	Ink.diamond(b,p+Vector2(0,45),5,gold,gold)
	Ink.write(b,Vector2(104,56),_row.title,36,gold,-1,false,4)
	var text_end: float = 112+36*_row.title.length()
	Ink.rule(b,Vector2(99,68),285,Color("#f3d69799"))
	Ink.write(b,Vector2(text_end+7,52),"〔J〕",19,Color.WHITE if b.is_hovered() else Color("#cfbc97"),-1,true,3)
	Ink.write(b,Vector2(101,103),_row.goal,25,Color("#fff6e1"),-1,true,4)
	if GameState.current_map in ["posthouse","wudang","luoyang"]:
		Ink.wash(b,Rect2(-15,113,376,44),Color("#1a1712b6"),true)
		Ink.write(b,Vector2(50,142),_row.note if _row.progress.is_empty() else _row.progress,22,Ink.GOLD,-1,true,3)


func _draw_medal(b: Button, i: int) -> void:
	var on := b.is_hovered() or b.is_pressed()
	var p := Vector2(41,40 if not on else 35)
	b.draw_circle(p,39,Color("#1b1009ce"),true,-1,true)
	b.draw_circle(p,35,Ink.CINNABAR if on else Color("#22221de9"),true,-1,true)
	b.draw_arc(p,31,PI*1.1,PI*1.92,40,Color("#efe2c435"),5.5,true)
	b.draw_arc(p,36,0,TAU,72,Ink.GOLD if on else Color("#dcba76"),2.2,true)
	b.draw_arc(p,32.5,0,TAU,72,Color("#e5bf7766"),1.2,true)
	for side in [-1,1]:
		Ink.diamond(b,p+Vector2(36*side,0),4.5,Scroll.SEAL,Ink.GOLD)
	b.draw_texture_rect_region(ART,Rect2(p-Vector2(26,26),Vector2(52,52)),Rect2(i*128,0,128,128))
	Ink.wash(b,Rect2(-1,75,84,35),Color("#201b15db"))
	Ink.write(b,Vector2(0,101),NAMES[i] if i != 5 else "存档",24,Ink.GOLD if on else Ink.SILK,82,true,2)
	if on:
		var x := -136 if i == 5 else -72
		Ink.wash(b,Rect2(x,115,232,51),Color("#211a14ed"))
		Ink.write(b,Vector2(x,149),HINTS[i]+"  "+KEYS[i],23,Ink.GOLD,230,true,2)

func _coord(at: Vector3) -> Vector2:
	return Vector2(156+at.x*9,62+at.z*8)


func _draw_map() -> void:
	var m := _map
	var rect := Rect2(0,0,312,157)
	m.draw_rect(rect.grow(7),Color("#15140fc9"))
	m.draw_rect(rect.grow(3),Scroll.BRASS,false,2)
	m.draw_texture_rect(Scroll.PAPER,rect,false,Color("#dfcaa8e6"))
	m.draw_rect(rect,Color("#ffe5ab42"))
	for i in 2:
		var y := 41 + i*83
		m.draw_line(Vector2(5,y),Vector2(307,y),Color("#54371866"),2)
	for point: Vector3 in [Vector3(149,20,0),Vector3(235,22,1),Vector3(266,132,2),Vector3(52,132,3)]:
		var index := int(point.z)
		m.draw_texture_rect_region(Shops.SHOPS,Rect2(point.x-34,point.y-15,68,33),Shops.SHOP_RECTS[index],Color("#86755d"))
	m.draw_texture_rect_region(Shops.GARDEN,Rect2(26,8,54,40),Shops.GARDEN_RECTS[Shops.GATE],Color("#8d7357"))
	m.draw_texture_rect_region(Shops.GARDEN,Rect2(272,10,32,44),Shops.GARDEN_RECTS[Shops.BAMBOO],Color("#727a68"))
	m.draw_texture_rect_region(Shops.GARDEN,Rect2(2,102,39,48),Shops.GARDEN_RECTS[Shops.MAPLE],Color("#a87553"))
	for at: Vector2 in [Vector2.ZERO, Vector2(312,0),Vector2(0,157),Vector2(312,157)]:
		Ink.diamond(m,at,7,Scroll.WOOD,Ink.GOLD)


func _draw_route() -> void:
	if not _last.is_finite():
		return
	for dot in _dots:
		_route.draw_circle(dot,4.8,Color("#503b29"),true,-1,true)
		_route.draw_circle(dot,3,Color("#f9f0d6"),true,-1,true)
	if is_instance_valid(_target) and _target.visible:
		var q := _coord(_target.position)
		Ink.diamond(_route,q,11,Scroll.WOOD,Scroll.INK)
		Ink.diamond(_route,q,9,Ink.CINNABAR,Color("#fff1a8"),2.5)
	var p := _coord(_last)
	var n := _facing
	var side := n.orthogonal()
	var path := PackedVector2Array([p+n*12,p-n*8+side*8,p-n*5,p-n*8-side*8,p+n*12])
	_route.draw_colored_polygon(path,Color("#125660"))
	_route.draw_polyline(path,Color("#ffffdd"),2,true)


func _draw_pin() -> void:
	var gold := Color("#ffdc77") if _row.get("id") == "main" else Color("#afe9d2")
	var p := Vector2.ZERO
	if not _arrow.is_zero_approx():
		_pin.draw_set_transform(p,_arrow.angle()-PI/2)
	_pin.draw_colored_polygon(PackedVector2Array([Vector2(-15,19),Vector2(0,36),Vector2(15,19),Vector2(0,25)]),Color("#47290f"))
	_pin.draw_colored_polygon(PackedVector2Array([Vector2(-14,16),Vector2(0,32),Vector2(14,16),Vector2(0,22)]),gold)
	_pin.draw_set_transform(p)
	Ink.diamond(_pin,p,23,Ink.BLACK,Color("#35210e"),3)
	Ink.diamond(_pin,p,20,Ink.CINNABAR,gold,2.5)
	Ink.write(_pin,Vector2(-22,10),"!",31,Ink.SILK,44,true,1)


func reading() -> bool:
	return _page.visible


func open_book() -> void:
	var previous := _cursor
	_cursor = _entries.find(_row)
	_fill()
	if previous != _cursor and _cursor >= 0:
		_entry_buttons[previous].queue_redraw()
		_entry_buttons[_cursor].queue_redraw()
	_page.show()
	book_opened.emit(true)


func close_book() -> void:
	_page.hide()
	book_opened.emit(false)


func _build_book() -> void:
	var head := HBoxContainer.new()
	_lines.add_child(head)
	_heading = Scroll.caption("",40,Scroll.SEAL)
	head.add_child(_heading)
	head.add_child(Scroll.action("合卷  Esc",close_book))
	_notes_title = Scroll.caption("随手记",32,Scroll.SEAL)
	_lines.add_child(_notes_title)
	_help = Scroll.caption("点选一项追踪    ·    ↑ ↓ 选择    E 确定    J 合卷",23,Scroll.UMBER)
	_lines.add_child(_help)
	_keys = Scroll.caption("WASD 行走    E / 空格 交谈    F5 快存    F9 快读    F8 景深    M 配乐    F11 全屏",22,Scroll.UMBER)
	_lines.add_child(_keys)
	_reserve(3,Chapter.CLUES.size()+2)


# 保留标题、按钮和笔记行。回调只持有索引，切地图或读档后永远读新条目。
func _reserve(entries: int, notes: int) -> void:
	while _entry_buttons.size() < entries:
		var i := _entry_buttons.size()
		var b := Button.new()
		Ink.bare(b)
		b.custom_minimum_size.y = 140
		b.draw.connect(_draw_entry.bind(b,i))
		b.pressed.connect(_select.bind(i))
		b.hide()
		_entry_buttons.append(b)
		_lines.add_child(b)
		_lines.move_child(b,_notes_title.get_index())
	while _notes.size() < notes:
		var label := Scroll.caption("",25,Scroll.INK)
		label.hide()
		_notes.append(label)
		_lines.add_child(label)
		_lines.move_child(label,_help.get_index())


func _fill() -> void:
	var notes := PackedStringArray()
	if GameState.current_map == "posthouse":
		notes = Chapter.journal(GameState.chapter,DataLoader.first_chapter)
	elif GameState.current_map == "wudang":
		notes = Guide.wudang_notes()
	var state := [_place,GameState.current_map,track,_entries,notes]
	if state == _book_state:
		return
	var previous: Array = _book_state[3] if not _book_state.is_empty() else []
	var old_track: String = _book_state[2] if not _book_state.is_empty() else ""
	_book_state = state
	_reserve(_entries.size(),notes.size())
	_heading.text = "江 湖 纪 事     ·     "+_place
	for i in _entry_buttons.size():
		var b := _entry_buttons[i]
		b.visible = i < _entries.size()
		b.text = _entries[i].title if b.visible else ""
		if b.visible and (i >= previous.size() or previous[i] != _entries[i] or (track != old_track and _entries[i].id in [track,old_track])):
			b.queue_redraw()
	_notes_title.visible = not notes.is_empty()
	for i in _notes.size():
		var line := _notes[i]
		line.visible = i < notes.size()
		line.text = notes[i] if line.visible else ""
	_help.visible = notes.is_empty() or GameState.current_map == "wudang"
	_keys.visible = notes.is_empty() and GameState.current_map != "wudang"


func prime_pages(c: Control) -> void:
	# 在标题已有的预热画布画同字号字形，不打开纪事，也不占用焦点。
	for label: Label in [_heading,_notes_title,_help,_keys]:
		c.draw_string(label.get_theme_font("font"),Vector2(0,149),label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size"))
	Ink.write(c,Vector2.ZERO,"合卷 Esc 追踪中",26)
	Ink.write(c,Vector2.ZERO,"主支",28)
	Ink.write(c,Vector2.ZERO,"武当山门 三汊驿 青溪镇 雁回渡 洛阳票号",40)
	for entry in _entries:
		Ink.write(c,Vector2.ZERO,entry.title,33)
		Ink.write(c,Vector2.ZERO,entry.goal,27,Ink.GOLD,-1,true)
		Ink.write(c,Vector2.ZERO,entry.note,23,Ink.GOLD,-1,true)
	Ink.write(c,Vector2.ZERO,"上钟楼时 点青格走位 选好武功后点对手出招 轻功已算入步数 0123456789 。 ，",25,Ink.GOLD,-1,true)


func _draw_entry(b: Button, index: int) -> void:
	if index >= _entries.size():
		return
	var data := _entries[index]
	var color := Scroll.SEAL if data.id == "main" else Scroll.PINE
	if index == _cursor or b.is_hovered():
		Ink.wash(b,Rect2(Vector2.ZERO,b.size),Color("#93562620"))
	Ink.diamond(b,Vector2(52,67),32,color,Scroll.BRASS,3)
	Ink.write(b,Vector2(28,76),"主" if data.id == "main" else "支",28,Ink.SILK,48)
	Ink.write(b,Vector2(106,50),data.title,33,color)
	Ink.write(b,Vector2(338,50),data.goal,27,Scroll.INK,-1,true)
	Ink.write(b,Vector2(106,101),data.note,23,Scroll.UMBER,-1,true)
	Ink.rule(b,Vector2(10,134),1070,Scroll.BRASS)
	if data.id == track:
		Ink.wash(b,Rect2(907,42,140,54),color)
		Ink.write(b,Vector2(905,78),"追踪中",26,Ink.SILK,140)


func _select(i: int) -> void:
	track = _entries[i].id
	close_book()
	refresh(_town)


func navigate(key: int) -> void:
	if key in [KEY_J,KEY_ESCAPE]:
		close_book()
	elif key in [KEY_UP,KEY_DOWN]:
		var old := _cursor
		_cursor = posmod(_cursor+(-1 if key == KEY_UP else 1),_entries.size())
		if old != _cursor:
			_entry_buttons[old].queue_redraw()
			_entry_buttons[_cursor].queue_redraw()
	elif key in [KEY_E,KEY_ENTER,KEY_SPACE]:
		_select(_cursor)
