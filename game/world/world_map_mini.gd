extends Control
## 山河舆图。点地名可以直达，点建筑沿实景道路行走。
signal return_requested
signal wudang_requested()

const Ink := preload("res://ui/ink.gd")
const Scroll := preload("res://ui/scroll.gd")
const Road := preload("res://world/road_walk.gd")
const Boat := preload("res://world/night_boat.gd")
const Street := preload("res://world/qixi_street.gd")
const SCENERY := preload("res://world/riverlands.png")
const DESIGN := Vector2(1920,1080)
enum Site { TOWN, FERRY, POST, REED, WICK, BELL, WUDANG, LUOYANG }
const ORIGINS := {"qixi_town":Site.TOWN,"qixi_bamboo":Site.FERRY,"posthouse":Site.POST,
	"wudang":Site.WUDANG,"luoyang":Site.LUOYANG}
const EVENTS := ["reed","wick","bell"]
const LABELS := ["青溪镇","雁回渡","三汊驿","芦花汀","留灯祠","听钟岭","武当山","洛阳"]
const SIGNS := [
	Vector2(509,793),Vector2(1399,754),Vector2(1225,136),
	Vector2(170,423),Vector2(828,350),Vector2(350,39),Vector2(743,40),Vector2(1524,146)
]
# 点建筑走到门口，点城名则直达。只圈院墙或屋身，给道路留出落脚点。
const LANDMARKS := [
	Rect2(345,582,339,162),Rect2(1282,562,160,84),Rect2(1088,208,264,96),
	Rect2(111,486,123,66),Rect2(788,389,86,80),Rect2(265,79,166,107),Rect2(689,77,112,105),
	Rect2(1433,193,224,158)
]
const REACH := 54.0
const GOLD := Color("#ffdb86")
const DOT_GAP := 22.0
const AIR_STEP := 1.0/12.0

var origin := ""
var tracked := "main"
var _terrain := Control.new()
var _air := Control.new()
var _air_time := 0.0
var _air_left := 0.0
var _shade := GradientTexture2D.new()
var _sheet := Control.new()
var _waymarks := Control.new()
var _dots := PackedVector2Array()
var _first_dot := 0
var _route_start := 0.0
var _pass_open := false
var _bridge_open := false
var _river_open := false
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
	# 河面用底图原像素对齐。独立的动景层不触碰地形、题字和寻路点。
	_air.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_air.size = SCENERY.get_size()
	_air.scale = Road.SCALE
	_air.draw.connect(_paint_air)
	_terrain.add_child(_air)
	var falloff := Gradient.new()
	falloff.offsets = PackedFloat32Array([0.0,0.48,0.73,1.0])
	falloff.colors = PackedColorArray([Color.WHITE,Color("#ffffffde"),Color("#ffffff84"),Color("#ffffff00")])
	_shade.width = 192
	_shade.height = 80
	_shade.fill = GradientTexture2D.FILL_RADIAL
	_shade.fill_from = Vector2(0.5,0.5)
	_shade.fill_to = Vector2(1,0.5)
	_shade.gradient = falloff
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
	var river: bool = unlocked and GameState.wudang.get("stage","") == "end"
	var bridge: bool = river and GameState.wudang.get("verdict","") == "conceal"
	if unlocked != _pass_open or bridge != _bridge_open or river != _river_open:
		_pass_open = unlocked
		_bridge_open = bridge
		_river_open = river
		_terrain.queue_redraw()
	_walk.reset(ORIGINS.get(origin,Site.TOWN),_pass_open,_bridge_open,_river_open)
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
		Site.LUOYANG:
			if not GameState.enter_luoyang():
				_hint("暂时无法进入洛阳票号")


func _destination(id: int) -> bool:
	return id < Site.REED or id in [Site.WUDANG,Site.LUOYANG]


func _reason(id: int) -> String:
	match id:
		Site.FERRY,Site.WICK:
			if not GameState.flags.get("bamboo_unlocked",false):
				return "竹林封路，接下镇东陈伯的托付后通行"
		Site.POST:
			if GameState.quest_stage != "reported":
				return "渡口事了，回青溪镇交差后再去"
		Site.BELL,Site.WUDANG:
			if not GameState.chapter.get("finished",false):
				return "山门未开，三汊驿结案后再来"
		Site.LUOYANG:
			if not _river_open:
				return "武当结案后，雁回渡有船去洛阳"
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
	var keys := "K  查看武学" + ("　　 F5  快存" if _offer_save else "")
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
	_air_time = fposmod(_air_time+delta,18.0)
	_air_left -= delta
	if _air_left <= 0:
		_air_left = AIR_STEP + fmod(_air_left,AIR_STEP)
		_air.queue_redraw()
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
		var next := _arrived()
		if next != _near:
			if _near >= 0:
				_signs[_near].queue_redraw()
			_near = next
			if _near >= 0:
				_signs[_near].queue_redraw()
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
				if GameState.luoyang.get("stage") != "end":
					_suggested = Site.LUOYANG
					var goal := "从雁回渡乘船东行，去洛阳票号" if GameState.luoyang.is_empty() else "回洛阳票号，续查领条"
					if origin == "wudang":
						goal += "　·　西边一高一低两盏灯通听钟岭" if _bridge_open else "　·　武当后山已封"
					return goal
				if GameState.road_memories.has("bell"):
					_suggested = Site.TOWN
					return "洛阳案已结，可回青溪访友，或重游各地"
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
	_signs[Site.LUOYANG].visible = _river_open
	_signs[Site.LUOYANG].text = "第三章 · 洛阳" if GameState.luoyang.is_empty() else "回到洛阳"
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
		b.size = Vector2([194,348,308,163,163,163,308,260][i],64 if _destination(i) else 52)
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
	if _river_open:
		_paint_bank()
	var gate := Rect2(Vector2(689,77)*Road.SCALE,Vector2(112,108)*Road.SCALE)
	_terrain.draw_texture_rect_region(Street.GARDEN,gate,Street.GARDEN_RECTS[Street.GATE])


func _paint_bank() -> void:
	# 东岸票号和栈埠。用原画坐标排屋檐、两侧货栈和下船的石阶。
	var c := _terrain
	c.draw_set_transform(Vector2.ZERO,0,Road.SCALE)
	var rim := PackedVector2Array([Vector2(1435,339),Vector2(1548,371),Vector2(1632,371),Vector2(1658,339)])
	c.draw_polyline(rim,Color("#0c403d95"),19,true)
	c.draw_multiline(PackedVector2Array([Vector2(1464,350),Vector2(1493,353),
			Vector2(1509,365),Vector2(1552,368),Vector2(1546,375),Vector2(1577,375),
			Vector2(1572,370),Vector2(1626,370),Vector2(1611,381),Vector2(1632,381)]),Color("#abecd9"),2)
	c.draw_texture_rect_region(Street.GARDEN,Rect2(1418,260,138,98),Street.GARDEN_RECTS[Street.ROCK])
	c.draw_colored_polygon(PackedVector2Array([Vector2(1432,279),Vector2(1658,279),
			Vector2(1658,344),Vector2(1630,364),Vector2(1547,364),Vector2(1432,337)]),Color("#534136"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(1432,279),Vector2(1658,279),
			Vector2(1658,331),Vector2(1625,352),Vector2(1547,352),Vector2(1432,325)]),Color("#ebce98"))
	# 台面错缝石砖，边角让岩石和水草盖住。
	for row in 7:
		var y := 300+row*7
		for x in range(1472+row*12,1618,18):
			var light := (x+row*3)%5
			c.draw_rect(Rect2(x,y,17,6),Color("#e1b785") if light < 3 else Color("#fee1b7"))
			c.draw_line(Vector2(x,y),Vector2(x+16,y),Color("#b4896b"),1)
	for i in 7:
		var x := 1445+i*15
		var y := 329+i*3
		c.draw_line(Vector2(x,y),Vector2(x,y+8),Color("#ab8266"),12)
		c.draw_line(Vector2(x-6,y-1),Vector2(x+6,y+2),Color("#ffecbd"),2)
	for i in 5:
		var y := 346+i*5
		c.draw_rect(Rect2(1548-i,y,76+i*2,4),Color("#b79373"))
		c.draw_rect(Rect2(1548-i,y,76+i*2,2),Color("#fae6be"))
		c.draw_line(Vector2(1567+i%2*19,y),Vector2(1567+i%2*19,y+4),Color("#725548"),1)
	c.draw_texture_rect_region(Street.GARDEN,Rect2(1478,324,67,42),Street.GARDEN_RECTS[Street.ROCK])
	c.draw_texture_rect_region(Street.GARDEN,Rect2(1626,321,49,43),Street.GARDEN_RECTS[Street.ROCK])
	c.draw_texture_rect_region(Street.GARDEN,Rect2(1545,200,115,108),Street.GARDEN_RECTS[Street.WILLOW])
	c.draw_texture_rect_region(Street.SHOPS,Rect2(1452,186,168,115),Street.SHOP_RECTS[0])
	c.draw_texture_rect_region(Street.SHOPS,Rect2(1423,253,122,67),Street.SHOP_RECTS[1])
	c.draw_texture_rect_region(Street.SHOPS,Rect2(1553,261,110,61),Street.SHOP_RECTS[1])
	c.draw_texture_rect_region(Street.GARDEN,Rect2(1447,300,54,39),Street.GARDEN_RECTS[Street.CART])
	c.draw_texture_rect_region(Street.GARDEN,Rect2(1596,310,56,37),Street.GARDEN_RECTS[Street.FENCE])
	c.draw_set_transform(Vector2.ZERO)


func _paint_bridge() -> void:
	# 贴合两岸山崖，桥面略微下垂。行人踩在木板中线，灯挑在远侧。
	var deck := PackedVector2Array([Road.stop(Site.WUDANG)])
	for i: int in range(1,Road.LANTERN_BRIDGE.size()-1):
		deck.append(Road.LANTERN_BRIDGE[i]*Road.SCALE)
	deck.append(Road.stop(Site.BELL))
	var planks := PackedVector2Array()
	var grain := PackedVector2Array()
	var rail := PackedVector2Array()
	var edge := PackedVector2Array()
	for i: int in deck.size():
		rail.append(deck[i]+Vector2(0,-17))
		edge.append(deck[i]+Vector2(0,9))
		if i == 0:
			continue
		var count := ceili(deck[i].distance_to(deck[i-1])/8.0)
		for j: int in count:
			var p := deck[i-1].lerp(deck[i],(j+0.5)/count)
			planks.append(p+Vector2(-2,-7))
			planks.append(p+Vector2(2,7))
			if (i+j)%3 != 0:
				grain.append(p+Vector2(-3,-7))
				grain.append(p+Vector2(0,3))
	var wood := Color("#442619")
	_terrain.draw_polyline(edge,Color("#222125ba"),12)
	_terrain.draw_polyline(deck,wood,20)
	_terrain.draw_multiline(planks,Color("#bd8449"),6)
	_terrain.draw_multiline(grain,Color("#edc57e"),2)
	_terrain.draw_polyline(edge,Color("#845333"),3)
	_terrain.draw_polyline(rail,wood,3)
	_terrain.draw_polyline(Transform2D(0,Vector2(0,-2))*rail,Color("#e1bf81"),1.5)
	for i: int in range(1,deck.size()-1,2):
		var p := rail[i].round()
		_terrain.draw_rect(Rect2(p-Vector2(3,5),Vector2(6,16)),wood)
		_terrain.draw_line(p-Vector2(3,2),p+Vector2(3,2),Color("#e3b97e"),3)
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


func _paint_air() -> void:
	# 舟已系岸，只让水纹从船头先后散开。岸边、竹林和船篷均保留底图。
	for i: int in 4:
		var near_boat := i < 2
		var p := Vector2(1484,722) if near_boat else Vector2(1523,706)
		var u := fposmod(_air_time/(3.0 if near_boat else 2.25)+i*0.39,1.0)
		var r := 8 + 36*u
		p += Vector2(u*7,2+7*u)
		var wave := PackedVector2Array([p+Vector2(-r,-1),p+Vector2(-r*0.46,2),p+Vector2(r*0.38,2),
				p+Vector2(r,0),p+Vector2(r*1.23,-3)])
		_air.draw_polyline(wave,Color(0.86,1,0.88,0.83*sin(PI*u)),1.8,true)
		_air.draw_line(p+Vector2(7,4),p+Vector2(r,3),Color(0.04,0.26,0.23,0.46*sin(PI*u)),2)
	# 远处瀑口几线飞白，三只山鸟从水雾前掠过，振翅后收翼滑翔。
	for i: int in 5:
		var u := fposmod(2*_air_time+0.34*i,1.0)
		var p := Vector2(1504+i*6,93+49*u)
		_air.draw_line(p,p+Vector2(-1,11),Color(1,1,1,0.66*sin(PI*u)),2.0)
	for i: int in 3:
		var u := fposmod(_air_time+2.1-0.61*i,18.0)/8.5
		if u >= 1:
			continue
		var fade := smoothstep(0,0.14,u)*(1-smoothstep(0.81,1,u))
		var p := Vector2(1525-322*u,126-80*u-22*sin(PI*u)+sin(3.2*i+0.4)*9+i*6)
		var age := 8.5*u
		var beat := 0.5+0.5*cos(3.8*age+i)
		var lift := (4+sin(12.8*age+1.4*i)*7*beat)*(1-0.08*i)
		var wing := 12-i*2
		var shape := PackedVector2Array([p+Vector2(-wing,-lift),p+Vector2(-4,-3),p,
				p+Vector2(4,-4),p+Vector2(wing,-lift-1)])
		_air.draw_polyline(shape,Color(0.07,0.14,0.17,0.86*fade),2.8,true)
		_air.draw_line(p+Vector2(-3,0),p+Vector2(4,0),Color(1,0.96,0.8,fade),1.6,true)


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
	# 热区仍取原题签。地名压在渐退的墨晕上，章次和归程只作小字。
	var large := _destination(id)
	var sealed := not _reason(id).is_empty()
	var seen := not large and GameState.road_memories.has(EVENTS[id-Site.REED])
	var guide := not sealed and _suggested == id
	var focus := not sealed and (b.is_hovered() or _near == id)
	var place: String = LABELS[id]
	var detail := b.text.trim_suffix(place).strip_edges()
	var font := WuxiaTheme.title_font()
	var size_pt := 37 if large else 30
	var main_width := font.get_string_size(place,HORIZONTAL_ALIGNMENT_LEFT,-1,size_pt).x
	var small_width := 0.0 if detail.is_empty() else font.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x+7
	var gap := 42.0 if large else 31.0
	var width := gap+small_width+main_width
	var half := b.size*0.5
	var x := roundf(half.x-width*0.5)
	var ink_size := Vector2(width*1.38+10,83 if large else 70)
	b.draw_texture_rect(_shade,Rect2(half-ink_size*0.5,ink_size),false,Color("#121c19e6"))
	var symbol := Vector2(x+gap*0.41,half.y)
	var metal := Color("#d6cfb6") if sealed else GOLD
	if sealed:
		b.draw_arc(symbol-Vector2(0,3),7,PI,TAU,12,Ink.BLACK,7,true)
		b.draw_arc(symbol-Vector2(0,3),7,PI,TAU,12,metal,3,true)
		b.draw_rect(Rect2(symbol-Vector2(12,5),Vector2(24,18)),Ink.BLACK)
		b.draw_rect(Rect2(symbol-Vector2(10,3),Vector2(20,14)),metal)
		b.draw_circle(symbol+Vector2(0,3),2.8,Ink.BLACK)
	elif large:
		_site_seal(b,symbol,id,guide or focus)
	else:
		_lantern(b,symbol,seen,guide or focus)
	x += gap
	if not detail.is_empty():
		Ink.write(b,Vector2(x,half.y+8),detail,24,metal,-1,false,4)
		x += small_width
	var tint := metal if sealed or guide else Ink.SILK
	if focus:
		tint = Color("#ffefad")
	Ink.write(b,Vector2(x,half.y+roundf(size_pt*0.34)),place,size_pt,tint,-1,false,5)
	if guide or focus:
		# 朱笔只点所往。靠近或悬停时用细金线托住三个地名字。
		var start := Vector2(x,half.y+size_pt*0.59)
		var mark := Ink.CINNABAR if guide else Color("#3c271e")
		b.draw_line(start,start+Vector2(main_width,-1),mark,5,true)
		Ink.rule(b,start-Vector2(0,2),main_width,GOLD)
		if guide:
			Ink.diamond(b,start+Vector2(main_width+3,-1),6,Ink.CINNABAR,GOLD,1.8)


func _site_seal(c: Control, at: Vector2, id: int, warm: bool) -> void:
	# 镇门、渡船、驿舍和重峰共用方寸印面。
	c.draw_set_transform(at,-0.052)
	var paper := Color("#fff1bd") if warm else Color("#edd193")
	c.draw_rect(Rect2(-17,-17,34,34),Color("#231710"))
	c.draw_rect(Rect2(-15,-15,30,30),Color("#ac341c") if warm else Color("#532f24"))
	c.draw_rect(Rect2(-15,-15,30,30),paper,false,1.7)
	match id:
		Site.FERRY:
			c.draw_polyline(PackedVector2Array([Vector2(-11,2),Vector2(-6,7),Vector2(5,7),Vector2(11,2)]),paper,3)
			c.draw_arc(Vector2(0,2),7,PI,TAU,10,paper,3,true)
			c.draw_line(Vector2(-10,2),Vector2(10,2),paper,2)
		Site.WUDANG:
			c.draw_polyline(PackedVector2Array([Vector2(-11,6),Vector2(-4,-7),Vector2(3,6)]),paper,3)
			c.draw_polyline(PackedVector2Array([Vector2(0,0),Vector2(5,-7),Vector2(11,6)]),paper,3)
			c.draw_line(Vector2(-9,8),Vector2(10,8),paper,2)
		Site.LUOYANG:
			c.draw_arc(Vector2.ZERO,10,0,TAU,22,paper,2.5,true)
			c.draw_rect(Rect2(-4,-4,8,8),paper,false,2)
		_:
			c.draw_polyline(PackedVector2Array([Vector2(-11,-2),Vector2(0,-9),Vector2(11,-2)]),paper,3)
			c.draw_line(Vector2(-10,0),Vector2(10,0),paper,2)
			c.draw_multiline(PackedVector2Array([Vector2(-7,0),Vector2(-7,9),Vector2(7,0),Vector2(7,9)]),paper,3)
			if id == Site.POST:
				c.draw_line(Vector2(0,0),Vector2(0,8),paper,2)
	c.draw_set_transform(Vector2.ZERO)


func _lantern(c: Control, at: Vector2, seen: bool, lit: bool) -> void:
	c.draw_texture_rect(_shade,Rect2(at-Vector2(27,29),Vector2(54,58)),false,
			Color("#ffbc597d") if lit else Color("#24130cbe"))
	c.draw_line(at-Vector2(0,18),at+Vector2(0,17),Ink.BLACK,5)
	c.draw_line(at+Vector2(0,10),at+Vector2(0,18),GOLD,3)
	c.draw_circle(at,13,Color("#27140c"))
	c.draw_circle(at,11,Color("#23413b") if seen else Color("#b64619"))
	c.draw_multiline(PackedVector2Array([at+Vector2(-7,-12),at+Vector2(7,-12),
			at+Vector2(-7,11),at+Vector2(7,11)]),GOLD,3)
	if seen:
		c.draw_polyline(PackedVector2Array([at+Vector2(-7,0),at+Vector2(-2,5),at+Vector2(7,-6)]),Ink.SILK,3,true)
	else:
		c.draw_circle(at,7,Color("#ffcc62"))
		c.draw_line(at-Vector2(0,5),at+Vector2(0,5),Color("#fff6c2"),5)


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
	var aboard := _walk.afloat(_walk.feet)
	if _order.size() != GameState.party.size():
		_order.clear()
		_traveller_feet.resize(GameState.party.size())
		for i: int in GameState.party.size():
			_order.append(i)
	var facing := -1 if _walk.bearing.x < 0.0 else 1
	if aboard:
		c.draw_set_transform(front+Vector2(0,12),0,Vector2(facing*0.23,0.23))
		Boat.draw_boat(c,Vector2.ZERO,_air_time)
		c.draw_set_transform(Vector2.ZERO)
	for i: int in GameState.party.size():
		var foot := _walk.follower(i)
		if aboard:
			foot = front + Vector2(facing*(39-33*i),-3-i*3)
		elif _walk.afloat(foot):
			# 靠岸后一同下船，不让还在跟随旧脚印的同伴踩进水里。
			foot = Road.stop(Site.LUOYANG) - Vector2(i*53,i*3) if front.y < 500 else Vector2(1379+i*15,662+i*5)*Road.SCALE
		_traveller_feet[i] = foot
	if _order.size() > 1:
		_order.sort_custom(_by_depth)
	for i: int in _order:
		_traveller(i,aboard)
	# 金色路引只占头顶一小角，组队时仍能认清领队。
	var tip := front+Vector2(facing*39,-69) if aboard else front-Vector2(0,96)
	c.draw_colored_polygon(PackedVector2Array([tip+Vector2(-13,-3),tip,tip+Vector2(13,-3),tip+Vector2(0,15)]),Ink.BLACK)
	c.draw_colored_polygon(PackedVector2Array([tip+Vector2(-9,0),tip+Vector2(0,2),tip+Vector2(9,0),tip+Vector2(0,11)]),GOLD)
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
		c.draw_texture_rect(_shade,_pointer.grow_individual(24,10,24,10),false,Color("#171a14f5"))
		Ink.rule(c,p+Vector2(12,44),width-24,GOLD)
		Ink.write(c,p+Vector2(0,32),line,25,Ink.SILK,width,true,4)


func _traveller(index: int, aboard: bool) -> void:
	var at := _traveller_feet[index].round()
	var heading := _walk.bearing
	if aboard:
		heading = Vector2.LEFT if heading.x < 0.0 else Vector2.RIGHT
	elif index > 0:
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
		if _walk.moving and not aboard:
			frame = Hd2dActor.RUN_SIDE if side else (Hd2dActor.RUN_AWAY if heading.y < 0 else Hd2dActor.RUN_FRONT)
			frame += step
		else:
			frame = Hd2dActor.STAND_SIDE if side else (Hd2dActor.STAND_BACK if heading.y < 0 else frame)
	elif _walk.moving and not aboard and Hd2dActor.HEMS.has(frame):
		var gait := Hd2dActor._gait(frame)
		if gait:
			columns = Hd2dActor.STEPS
			sheet = gait
			frame = step if side else columns+step
	if not aboard:
		c.draw_set_transform(at,0,Vector2(1.0,0.28))
		c.draw_circle(Vector2.ZERO,27,Color("#140e0c82"))
		if index == 0:
			c.draw_arc(Vector2.ZERO,28,0,TAU,36,GOLD,3,true)
	var scale_factor := 1.05 if index == 0 else 0.96
	if aboard:
		scale_factor *= 0.68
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
