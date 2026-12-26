extends Control
## 山河舆图。点地名可以直达，点建筑沿实景道路行走。
signal return_requested
signal wudang_requested()

const Ink := preload("res://ui/ink.gd")
const Scroll := preload("res://ui/scroll.gd")
const Road := preload("res://world/road_walk.gd")
const Street := preload("res://world/qixi_street.gd")
const SCENERY := preload("res://world/riverlands.png")
const DESIGN := Vector2(1920,1080)
enum Site { TOWN, FERRY, POST, REED, WICK, BELL, WUDANG }
const ORIGINS := {"qixi_town":Site.TOWN,"qixi_bamboo":Site.FERRY,"posthouse":Site.POST,"wudang":Site.WUDANG}
const EVENTS := ["reed","wick","bell"]
const LABELS := ["青溪镇","雁回渡","三汊驿","芦花汀","留灯祠","听钟岭","武当山"]
const SIGNS := [
	Vector2(509,793),Vector2(1399,754),Vector2(1225,136),
	Vector2(170,423),Vector2(828,350),Vector2(350,39),Vector2(743,40)
]
# 点建筑走到门口，点城名则直达。只圈院墙或屋身，给道路留出落脚点。
const LANDMARKS := [
	Rect2(345,582,339,162),Rect2(1282,562,160,84),Rect2(1088,208,264,96),
	Rect2(111,486,123,66),Rect2(788,389,86,80),Rect2(265,79,166,107),Rect2(689,77,112,105)
]
const REACH := 54.0
const GOLD := Color("#ffdb86")
const DOT_GAP := 22.0

var origin := ""
var tracked := "main"
var _terrain := Control.new()
var _sheet := Control.new()
var _waymarks := Control.new()
var _dots := PackedVector2Array()
var _first_dot := 0
var _route_start := 0.0
var _pass_open := false
var _bridge_open := false
var _travel := Control.new()
var _traveller_feet := PackedVector2Array()
var _order: Array[int] = []
var _events := preload("res://world/road_events.gd").new()
var _walk := Road.new()
var _sites: Array[Button] = []
var _signs: Array[Button] = []
var _btn_bamboo: Button
var _btn_departure: Button
var _ending_panel: PanelContainer
var _ending_body: Label
var _reload: Button
var _back: Button
var _goal: Label
var _suggested := Site.TOWN
var _locked := false
var _near := -1
var _pointer := Rect2()
var _notice := ""
var _notice_time := 0.0
var _insight := Control.new()
var _insight_text := ""
var _offer_save := false
var _insight_time := 0.0


func _ready() -> void:
	theme = WuxiaTheme.create_theme()
	_walk.reset(Site.TOWN)
	_terrain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain.size = DESIGN
	add_child(_terrain)
	_terrain.draw.connect(_paint_terrain)
	_sheet.size = DESIGN
	add_child(_sheet)
	_sheet.gui_input.connect(_point)
	_sheet.draw.connect(_paint)
	resized.connect(_fit)
	_fit()
	_build_ui()
	EventBus.state_changed.connect(_state_changed)


func _state_changed() -> void:
	if visible:
		refresh_from_state()


func unfold(from_map: String, track: String) -> void:
	origin = from_map
	tracked = track
	_ending_panel.hide()
	_insight.hide()
	_goal.show()
	_back.show()
	_back.text = "收起舆图   Esc" if origin != "" else "返回青溪镇   Esc"
	_notice_time = 0.0
	_notice = ""
	var unlocked := bool(GameState.chapter.get("finished",false))
	var bridge: bool = unlocked and GameState.wudang.get("stage","") == "end" and GameState.wudang.get("verdict","") == "conceal"
	if unlocked != _pass_open or bridge != _bridge_open:
		_pass_open = unlocked
		_bridge_open = bridge
		_terrain.queue_redraw()
	_walk.reset(ORIGINS.get(origin,Site.TOWN),_pass_open,_bridge_open)
	_waymarks.hide()
	set_input_locked(false)
	refresh_from_state()
	show()


func _fit() -> void:
	_sheet.scale = Vector2.ONE*minf(size.x/DESIGN.x,size.y/DESIGN.y)
	_sheet.position = ((size-DESIGN*_sheet.scale)*0.5).round()
	_terrain.scale = _sheet.scale
	_terrain.position = _sheet.position


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Ink.BLACK)


func set_input_locked(locked: bool) -> void:
	_locked = locked
	if locked:
		_insight.hide()
	_sheet.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if locked else Control.MOUSE_BEHAVIOR_INHERITED
	_sheet.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if locked else Control.FOCUS_BEHAVIOR_INHERITED


func _blocked() -> bool:
	return _locked or not visible or _events.active()


func _unhandled_input(event: InputEvent) -> void:
	if _blocked():
		return
	var toggle: bool = event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_G or event.physical_keycode == KEY_G)
	if event.is_action_pressed("cancel") or toggle:
		get_viewport().set_input_as_handled()
		_fold()
	elif event.is_action_pressed("interact") and not _ending_panel.visible:
		get_viewport().set_input_as_handled()
		if _near >= 0:
			_interact(_near)
		else:
			_hint("靠近路标，再按 E 查访")


func _fold() -> void:
	if not _blocked():
		return_requested.emit()


func _return_town() -> void:
	if not _blocked():
		EventBus.scene_change_requested.emit("qixi_town","gate" if GameState.quest_stage == "start" else "east_gate")


func _visit(id: int) -> void:
	if _blocked() or not _signs[id].visible or _signs[id].disabled:
		return
	if ORIGINS.get(origin,-1) == id:
		_fold()
		return
	match id:
		Site.TOWN: _return_town()
		Site.FERRY: EventBus.scene_change_requested.emit("qixi_bamboo","entry")
		Site.POST: GameState.enter_posthouse()
		Site.WUDANG: wudang_requested.emit()


func _destination(id: int) -> bool:
	return id < Site.REED or id == Site.WUDANG


func _reason(id: int) -> String:
	match id:
		Site.FERRY,Site.WICK:
			if not GameState.flags.get("bamboo_unlocked",false):
				return "竹林封路，接下镇东陈伯的托付后通行"
		Site.POST:
			if GameState.quest_stage != "reported":
				return "渡口事了，回青溪镇交差后再去"
		Site.BELL:
			if not GameState.chapter.get("finished",false):
				return "山门未开，三汊驿结案后再来"
	return ""


func _interact(id: int) -> void:
	if _blocked():
		return
	var reason := _reason(id)
	if not reason.is_empty():
		_hint(reason)
	elif _destination(id):
		_visit(id)
	else:
		_walk.cancel()
		_waymarks.hide()
		_notice_time = 0.0
		_notice = ""
		_travel.queue_redraw()
		_insight.hide()
		_events.begin(EVENTS[id-Site.REED])


func _head_for(id: int) -> void:
	if _blocked() or _ending_panel.visible:
		return
	if _near == id:
		_interact(id)
	else:
		_path_to(Road.stop(id))


func _point(event: InputEvent) -> void:
	if _blocked() or _ending_panel.visible or not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		_walk.cancel()
		_waymarks.hide()
		_travel.queue_redraw()
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if _near >= 0 and _notice.is_empty() and _pointer.has_point(event.position):
			_interact(_near)
			return
		for id: int in LANDMARKS.size():
			if _signs[id].visible and LANDMARKS[id].has_point(event.position/Road.SCALE):
				_head_for(id)
				return
		_path_to(event.position)


func _locked_sign(event: InputEvent, id: int) -> void:
	if _blocked() or not _signs[id].disabled or _ending_panel.visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_hint(LABELS[id]+"　"+_reason(id))


func _path_to(point: Vector2) -> void:
	if not _walk.walk_to(point):
		_hint("点选山间小径，或点地名直达")
		return
	_notice = ""
	_notice_time = 0.0
	_mark_route()
	_travel.queue_redraw()


func _hint(words: String) -> void:
	_notice = words
	_notice_time = 1.8
	_travel.queue_redraw()


# 首次完成离场时才提示。与脚边的交互提示分开，玩家可以立即赶路或打开武学。
func _learned(id: String) -> void:
	match id:
		"reed": _insight_text = "摸清活结的松紧　·　修为 +1"
		"wick": _insight_text = "从灯火辨出风向　·　修为 +1"
		"bell": _insight_text = "记下听钟岭见闻　·　修为 +2"
		_: return
	_offer_save = id != "bell"
	_insight_time = 2.7
	_insight.modulate.a = 1.0
	_insight.show()
	_insight.queue_redraw()


func _paint_insight() -> void:
	var c := _insight
	Ink.wash(c,Rect2(Vector2.ZERO,c.size),Color("#162420f7"))
	Ink.rule(c,Vector2(21,4),c.size.x-21,GOLD)
	Ink.diamond(c,Vector2(27,36),10,Ink.CINNABAR,GOLD)
	Ink.write(c,Vector2(51,47),_insight_text,29,GOLD)
	var keys := "K  翻阅行路心得" + ("　　 F5  快存" if _offer_save else "")
	Ink.write(c,Vector2(51,85),keys,24,Ink.SILK,-1,true)


func _arrived() -> int:
	for i: int in LABELS.size():
		if _signs[i].visible and _walk.feet.distance_squared_to(Road.stop(i)) <= REACH*REACH:
			return i
	return -1


func _process(delta: float) -> void:
	if _insight.visible:
		_insight_time -= delta
		_insight.modulate.a = smoothstep(0.0,0.55,_insight_time)
		if _insight_time <= 0:
			_insight.hide()
	if _blocked() or _ending_panel.visible:
		return
	if _notice_time > 0:
		_notice_time -= delta
		if _notice_time <= 0:
			_notice = ""
			_travel.queue_redraw()
	var axis := Input.get_vector("move_left","move_right","move_up","move_down")
	var moved := _walk.advance(axis,delta)
	if _waymarks.visible:
		_trim_route()
	if moved:
		_near = _arrived()
		_travel.queue_redraw()


# 舆图只指向区域。镇内的逐户地址、人物和前置步骤交给江湖纪事。
func _itinerary() -> String:
	_suggested = Site.TOWN
	if tracked != "main" and GameState.current_map == "world_map_mini":
		for entry: Dictionary in preload("res://ui/quest_guide.gd").entries():
			if entry.id != tracked:
				continue
			if entry.target == "town_exit_east" and not _btn_bamboo.disabled:
				_suggested = Site.FERRY
				return str(entry.title) + "　·　往青溪竹林"
			return str(entry.title) + "　·　回青溪镇"
	match GameState.quest_stage:
		"start": return "回青溪镇，问问镇口负伤的阿九"
		"letter_received": return "回青溪镇，打听今早谁来报过丧"
		"inn_delivered":
			return "回青溪镇，到镇东驿站找陈伯" if GameState.has_inn_lead() else "回青溪镇去驿站，沿途可查碗与伞摊"
		"ambush_done":
			if not _btn_bamboo.disabled:
				_suggested = Site.FERRY
				return "穿过青溪竹林，去雁回渡问船"
		"battle_won": return "回青溪镇交差"
		"reported":
			_suggested = Site.POST
			if GameState.chapter.get("finished",false):
				if GameState.wudang.get("stage","") != "end":
					_suggested = Site.WUDANG
					if not GameState.wudang.is_empty():
						return "回武当山，继续查访"
					return "过三汊驿石桥，向西北上武当山" if GameState.road_memories.has("bell") else "上武当山，或先去西北听钟岭查探"
				_suggested = Site.BELL
				if _bridge_open:
					return "顾守拙的灯一高一低，沿后山栈桥往西直抵听钟岭"
				return "顾守拙留下守门，后山已封，武当往听钟岭须绕官道"
			return "到三汊驿换马" if GameState.chapter.is_empty() else "重返三汊驿，继续调查"
	return "回青溪镇继续查访"


func refresh_from_state() -> void:
	_sites[Site.TOWN].text = "青溪镇"
	_btn_bamboo.text = "青溪竹林 · 雁回渡"
	_sites[Site.POST].text = "第一章 · 三汊驿" if GameState.chapter.is_empty() else "回到三汊驿"
	_signs[Site.WUDANG].visible = _pass_open
	_signs[Site.WUDANG].text = "第二章 · 武当山" if GameState.wudang.is_empty() else "回到武当山"
	_btn_departure.disabled = not GameState.flags.get("departure_unlocked",false)
	_btn_departure.visible = not _btn_departure.disabled and not _ending_panel.visible
	_reload.visible = GameState.chapter.is_empty()
	for i: int in _signs.size():
		var b := _signs[i]
		var reason := _reason(i)
		b.disabled = _destination(i) and not reason.is_empty()
		b.mouse_default_cursor_shape = Control.CURSOR_ARROW if b.disabled else Control.CURSOR_POINTING_HAND
		b.tooltip_text = reason if not reason.is_empty() else ("直接前往" if _destination(i) else "沿山路走近，按 E 查访")
		b.queue_redraw()
	_goal.text = _itinerary()
	_near = _arrived()
	_sheet.queue_redraw()
	_travel.queue_redraw()


func _build_ui() -> void:
	for i: int in LABELS.size():
		var b := Button.new()
		Ink.bare(b)
		b.text = LABELS[i]
		b.size = Vector2([194,348,308,163,163,163,308][i],64 if _destination(i) else 52)
		b.position = (SIGNS[i]*Road.SCALE-b.size*0.5).round()
		if _destination(i):
			b.pressed.connect(_visit.bind(i))
			b.gui_input.connect(_locked_sign.bind(i))
			if i < Site.REED:
				_sites.append(b)
			else:
				b.hide()
		else:
			b.pressed.connect(_head_for.bind(i))
		b.draw.connect(_paint_sign.bind(b,i))
		_signs.append(b)
		_sheet.add_child(b)
	_btn_bamboo = _sites[Site.FERRY]
	_waymarks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_waymarks.size = DESIGN
	_waymarks.hide()
	_sheet.add_child(_waymarks)
	_waymarks.draw.connect(_paint_route)
	_travel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_travel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_travel.size = DESIGN
	_sheet.add_child(_travel)
	_travel.draw.connect(_paint_travel)
	_goal = Scroll.caption("",30,Ink.SILK)
	_goal.add_theme_font_override("font",WuxiaTheme.create_cjk_font())
	_goal.position = Vector2(91,959)
	_goal.add_theme_color_override("font_outline_color",Color("#160f09e8"))
	_goal.add_theme_constant_override("outline_size",5)
	_goal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(_goal)
	_btn_departure = _action("远行（序章结语）",Vector2(1242,969),318,_show_ending)
	_back = _action("收起舆图   Esc",Vector2(1575,969),288,_fold)
	_build_ending()
	_insight.hide()
	_insight.position = Vector2(1420,16)
	_insight.size = Vector2(480,108)
	_insight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_insight.draw.connect(_paint_insight)
	_sheet.add_child(_insight)
	_sheet.add_child(_events)
	_events.learned.connect(_learned)


func _action(text: String, at: Vector2, width: float, fn: Callable) -> Button:
	var b := Button.new()
	Ink.action(b,width,67,29)
	b.text = text
	b.position = at
	b.size = b.custom_minimum_size
	b.pressed.connect(fn)
	_sheet.add_child(b)
	return b


func _paint_terrain() -> void:
	_terrain.draw_texture_rect(SCENERY,Rect2(Vector2.ZERO,DESIGN),false)
	if not _pass_open:
		return
	# 桥头到山脚间的一段田埂，往上衔接原画石阶。
	var path := PackedVector2Array([Road.stop(Road.ASCENT[0])])
	for i: int in range(1,10):
		path.append(Road.ASCENT[i]*Road.SCALE)
	_terrain.draw_polyline(path,Color("#a36c3c99"),16,true)
	_terrain.draw_polyline(path,Color("#ffd696de"),11,true)
	# 固定散点，石屑按明暗各画一批。和地形一同缓存，队伍走动时不重排。
	var light := PackedVector2Array()
	var shade := PackedVector2Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 748186
	for i: int in range(1,path.size()):
		var steps := ceili(path[i-1].distance_to(path[i])/6.0)
		for step: int in steps:
			var p := path[i-1].lerp(path[i],float(step)/steps).round()
			p += Vector2(-2,rng.randi_range(-7,6))
			var end := p+Vector2(rng.randi_range(2,7),0)
			light.append(p)
			light.append(end)
			shade.append(p+Vector2(1,2))
			shade.append(end+Vector2(1,2))
	_terrain.draw_multiline(shade,Color("#97663288"),2)
	_terrain.draw_multiline(light,Color("#fff3beb0"),2)
	if _bridge_open:
		_paint_bridge()
	var gate := Rect2(Vector2(689,77)*Road.SCALE,Vector2(112,108)*Road.SCALE)
	_terrain.draw_texture_rect_region(Street.GARDEN,gate,Street.GARDEN_RECTS[Street.GATE])


func _paint_bridge() -> void:
	# 贴合两岸山崖，桥面略微下垂。行人踩在木板中线，灯挑在远侧。
	var deck := PackedVector2Array([Road.stop(Site.WUDANG)])
	for i: int in range(1,Road.LANTERN_BRIDGE.size()-1):
		deck.append(Road.LANTERN_BRIDGE[i]*Road.SCALE)
	deck.append(Road.stop(Site.BELL))
	var planks := PackedVector2Array()
	var rail := PackedVector2Array()
	for i: int in deck.size():
		rail.append(deck[i]+Vector2(0,-17))
		if i == 0:
			continue
		var count := ceili(deck[i].distance_to(deck[i-1])/8.0)
		for j: int in count:
			var p := deck[i-1].lerp(deck[i],(j+0.5)/count)
			planks.append(p+Vector2(-2,-7))
			planks.append(p+Vector2(2,7))
	var wood := Color("#442619")
	_terrain.draw_polyline(deck,wood,19)
	_terrain.draw_multiline(planks,Color("#da9a58"),6)
	_terrain.draw_polyline(rail,wood,3)
	for i: int in range(1,deck.size()-1,2):
		var p := rail[i].round()
		_terrain.draw_rect(Rect2(p-Vector2(3,5),Vector2(6,16)),wood)
		# 顾守拙的暗号，一高一低两盏灯。
		if i != 3 and i != 7:
			continue
		var top := p-Vector2(0,51 if i == 3 else 25)
		_terrain.draw_line(p,top,wood,6)
		_terrain.draw_rect(Rect2(top-Vector2(5,1),Vector2(18,4)),wood)
		var lamp := top+Vector2(10,11)
		_terrain.draw_circle(lamp,21,Color("#ffb3343d"))
		_terrain.draw_rect(Rect2(lamp-Vector2(8,9),Vector2(16,18)),wood)
		_terrain.draw_rect(Rect2(lamp-Vector2(7,7),Vector2(14,14)),Ink.CINNABAR)
		_terrain.draw_rect(Rect2(lamp-Vector2(4,6),Vector2(8,12)),Color("#fff398"))
		_terrain.draw_rect(Rect2(lamp+Vector2(-1,9),Vector2(3,5)),GOLD)


func _paint() -> void:
	if _ending_panel.visible:
		return
	# 下沿只铺一道渐淡的墨色，尽可能保留稻田与水面。
	var band := PackedVector2Array([Vector2(0,877),Vector2(1920,877),Vector2(1920,981),Vector2(0,981)])
	var ink := Color("#131710fe")
	var shadow := Color(ink,0.76)
	_sheet.draw_polygon(band,PackedColorArray([Color(ink,0),Color(ink,0),shadow,shadow]))
	band = PackedVector2Array([Vector2(0,981),Vector2(1920,981),DESIGN,Vector2(0,1080)])
	_sheet.draw_polygon(band,PackedColorArray([shadow,shadow,ink,ink]))
	Ink.diamond(_sheet,Vector2(60,980),13,Ink.CINNABAR,GOLD,2.5)
	Ink.diamond(_sheet,Vector2(60,980),4,GOLD,GOLD)
	Ink.write(_sheet,Vector2(50,1044),"WASD / 方向键  行走　　 点小径或灯笼  寻路　　 E  进门查访　　 点城镇名  直达",25,Ink.SILK,-1,true,3)


func _paint_sign(b: Button, id: int) -> void:
	var large := _destination(id)
	var sealed := not _reason(id).is_empty()
	var seen := not large and GameState.road_memories.has(EVENTS[id-Site.REED])
	var lit := not sealed and (b.is_hovered() or _suggested == id)
	var tint := Ink.CINNABAR if lit else (Color("#2d2f2bf7") if sealed else Color("#172623fb"))
	var line := GOLD if lit else Color("#dac591")
	var center := b.size.y*0.5
	if large:
		Ink.wash(b,Rect2(Vector2.ZERO,b.size),tint)
		Ink.rule(b,Vector2(21,3),b.size.x-21,line)
		Ink.rule(b,Vector2(b.size.x-21,b.size.y-4),21-b.size.x,line)
	else:
		Ink.wash(b,Rect2(15,2,b.size.x-16,b.size.y-4),tint)
	var pin := Vector2(29,center) if large else Vector2(19,center)
	Ink.diamond(b,pin,20,Color("#21221d") if sealed else Scroll.SEAL,line,2)
	if sealed:
		b.draw_arc(pin-Vector2(0,2),5,PI,TAU,12,line,2.5,true)
		b.draw_rect(Rect2(pin-Vector2(7,2),Vector2(14,11)),line)
		b.draw_circle(pin+Vector2(0,3),2,Ink.BLACK)
	elif seen:
		b.draw_polyline(PackedVector2Array([pin+Vector2(-9,0),pin+Vector2(-2,6),pin+Vector2(8,-7)]),line,3,true)
	elif large:
		# 屋檐与门洞，和沿路可查访的提灯区分。
		b.draw_polyline(PackedVector2Array([pin+Vector2(-11,0),pin+Vector2(0,-9),pin+Vector2(11,0)]),line,3,true)
		b.draw_rect(Rect2(pin-Vector2(7,1),Vector2(14,9)),line)
		b.draw_rect(Rect2(pin+Vector2(-2,2),Vector2(4,6)),Scroll.SEAL)
	else:
		b.draw_circle(pin,7,line)
		b.draw_line(pin+Vector2(-5,-10),pin+Vector2(5,-10),line,2)
		b.draw_line(pin+Vector2(0,8),pin+Vector2(0,14),line,2)
	var pt := 34 if large else 28
	Ink.write(b,Vector2(pin.x+14,center+pt*0.35),b.text,pt,Ink.SILK,b.size.x-pin.x-24,false,2)


func _mark_route() -> void:
	# 路标落在地面，按选路时的全程只排一次。走过一个路标才重绘。
	_dots.clear()
	_first_dot = 0
	_route_start = _walk.distance
	if _walk.route.is_empty():
		_waymarks.hide()
		return
	var at := _walk.feet
	var gap := DOT_GAP*0.5
	for end: Vector2 in _walk.route:
		while at.distance_to(end) >= gap:
			at = at.move_toward(end,gap)
			_dots.append(at)
			gap = DOT_GAP
		gap -= at.distance_to(end)
		at = end
	_waymarks.show()
	_waymarks.queue_redraw()


func _trim_route() -> void:
	if _walk.route.is_empty():
		_waymarks.hide()
		return
	var first := floori((_walk.distance-_route_start)/DOT_GAP+0.5)
	if first != _first_dot:
		_first_dot = first
		_waymarks.queue_redraw()


func _paint_route() -> void:
	if _walk.route.is_empty():
		return
	for i: int in range(_first_dot,_dots.size()):
		_waymarks.draw_circle(_dots[i],5,Color("#402416bd"))
		_waymarks.draw_circle(_dots[i],3,GOLD)
	var at: Vector2 = _walk.route[-1]
	Ink.diamond(_waymarks,at,12,Ink.CINNABAR,Ink.SILK,2)
	Ink.diamond(_waymarks,at,4,GOLD,GOLD)


func _by_depth(a: int, b: int) -> bool:
	return a < b if _traveller_feet[a].y == _traveller_feet[b].y else _traveller_feet[a].y < _traveller_feet[b].y


func _paint_travel() -> void:
	var c := _travel
	var front := _walk.feet.round()
	if _order.size() != GameState.party.size():
		_order.clear()
		_traveller_feet.resize(GameState.party.size())
		for i: int in GameState.party.size():
			_order.append(i)
	for i: int in GameState.party.size():
		_traveller_feet[i] = _walk.follower(i)
	if _order.size() > 1:
		_order.sort_custom(_by_depth)
	for i: int in _order:
		_traveller(i)
	# 领队上方的金色路引，随脚点移动，不遮住脸。
	var tip := front-Vector2(0,98)
	c.draw_colored_polygon(PackedVector2Array([tip+Vector2(-15,0),tip+Vector2(15,0),tip+Vector2(0,17)]),Color("#322016"))
	c.draw_colored_polygon(PackedVector2Array([tip+Vector2(-11,2),tip+Vector2(11,2),tip+Vector2(0,13)]),GOLD)
	_pointer = Rect2()
	if _ending_panel.visible:
		return
	var line := _notice
	if line.is_empty() and _near >= 0 and not _walk.moving and _walk.route.is_empty():
		line = _reason(_near)
		if line.is_empty():
			line = "E  "+("进入" if _destination(_near) else "查访")+LABELS[_near]
	if not line.is_empty():
		var width := WuxiaTheme.create_cjk_font().get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x+42
		var ground := front.y
		for i: int in _order:
			ground = maxf(ground,_traveller_feet[i].y)
		_pointer = Rect2(clampf(front.x-width*0.5,9,DESIGN.x-width-9),ground+17,width,47)
		var p := _pointer.position
		c.draw_rect(_pointer,Color("#1e1b13ee"))
		Ink.rule(c,p,width,GOLD)
		Ink.rule(c,p+_pointer.size,-width,GOLD)
		Ink.write(c,p+Vector2(0,32),line,25,GOLD,width,true)


func _traveller(index: int) -> void:
	var at := _traveller_feet[index].round()
	var heading := _walk.bearing
	if index > 0:
		heading = at.direction_to(_walk.follower(index-0.3))
	var c := _travel
	var role: String = GameState.party[index]
	var side := absf(heading.x) >= absf(heading.y)
	var frame: int = Hd2dActor.FRAMES.get(role,Hd2dActor.FRAMES.mc_shen)
	if role == "ally_lu" and not GameState.flags.get("q_spear_done",false):
		frame = Hd2dActor.SABER
	var sheet: Texture2D = Hd2dActor.SHEET
	var step := posmod(floori(_walk.distance/15.0)-index*2,Hd2dActor.STEPS)
	var columns := 8
	if index == 0:
		if _walk.moving:
			frame = Hd2dActor.RUN_SIDE if side else (Hd2dActor.RUN_AWAY if heading.y < 0 else Hd2dActor.RUN_FRONT)
			frame += step
		else:
			frame = Hd2dActor.STAND_SIDE if side else (Hd2dActor.STAND_BACK if heading.y < 0 else frame)
	elif _walk.moving and Hd2dActor.HEMS.has(frame):
		var gait := Hd2dActor._gait(frame)
		if gait:
			columns = Hd2dActor.STEPS
			sheet = gait
			frame = step if side else columns+step
	c.draw_set_transform(at,0,Vector2(1.0,0.28))
	c.draw_circle(Vector2.ZERO,27,Color("#140e0c82"))
	if index == 0:
		c.draw_arc(Vector2.ZERO,28,0,TAU,36,GOLD,3,true)
	var scale_factor := 1.05 if index == 0 else 0.96
	c.draw_set_transform(at,0,Vector2(-1 if heading.x < 0 else 1,1)*scale_factor)
	var source := Rect2((frame%columns)*128,floori(float(frame)/columns)*80,128,80)
	c.draw_texture_rect_region(sheet,Rect2(-64,-76,128,80),source)
	c.draw_set_transform(Vector2.ZERO)


func _build_ending() -> void:
	# 结语展开于下沿，三汊驿和其他地标仍可点选。
	_ending_panel = PanelContainer.new()
	_ending_panel.visible = false
	_ending_panel.position = Vector2(300,846)
	_ending_panel.size = Vector2(1540,181)
	_ending_panel.add_theme_stylebox_override("panel",WuxiaTheme.create_panel_style(Color("#f6ead0f7"),Scroll.BRASS))
	_sheet.add_child(_ending_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",24)
	_ending_panel.add_child(row)
	_ending_body = Scroll.caption("",26,Scroll.INK)
	_ending_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ending_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(_ending_body)
	var actions := VBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation",12)
	row.add_child(actions)
	_reload = Scroll.action("读取渡前自动档 · 体验另一条路线",_on_reload_auto_pre_ferry,420)
	actions.add_child(_reload)
	actions.add_child(Scroll.action("返回青溪镇",_return_town))


func _show_ending() -> void:
	if _blocked() or _btn_departure.disabled:
		return
	_walk.cancel()
	_waymarks.hide()
	_ending_panel.visible = true
	_goal.hide()
	_back.hide()
	_btn_departure.hide()
	_sheet.queue_redraw()
	_travel.queue_redraw()
	if GameState.clue_unlocked == "wudang_cipher":
		_ending_body.text = "【序章 · 雁回渡 · 守渡线完】\n%s把白碗搁在讣帖上。碗沿那道豁口，正对着“尘”字断开的末横。\n他收起碗。去武当之前，还得在三汊驿换马。等挑灯的人来了，得问问他，这盏灯是替谁留的。" % GameState.player_name
	else:
		_ending_body.text = "【序章 · 雁回渡 · 截账线完】\n%s将拓印和讣帖并在灯下。两个“尘”字，末横都断在同一处。\n洛阳票号认印。去洛阳前，先到三汊驿打听，上月初七伸手领钱的是谁？" % GameState.player_name


func _on_reload_auto_pre_ferry() -> void:
	if _blocked() or not GameState.chapter.is_empty():
		return
	var res: Dictionary = GameState.load_slot(GameState.AUTO_PRE_FERRY_SLOT)
	if bool(res.get("ok", false)):
		EventBus.toast_requested.emit("已回到选船前的渡口自动档。")
		EventBus.scene_change_requested.emit("qixi_bamboo", "entry")
	else:
		EventBus.toast_requested.emit("未找到渡前自动档。")
