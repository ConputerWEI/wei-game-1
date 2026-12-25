extends Control
## 青溪舆图。景物、道路和题签按同一组地标定位，图与题签均可点击。
const Street := preload("res://world/qixi_street.gd")
const Scroll := preload("res://ui/scroll.gd")
const DESIGN := Vector2(1920,1080)
enum Site { TOWN, INN, FERRY, POST, ROAD }
const BASES := [Vector2(529,587), Vector2(890,389), Vector2(1081,683),
	Vector2(1511,307), Vector2(1580,746)]
const WIDTHS := [328,332,466,380,502]
const INK := Color("#35271f")
const FADED := Color("#6d6255")

var tracked := "main"
var _sheet := Control.new()
var _sites: Array[Button] = []
var _status_label: Label
var _btn_bamboo: Button
var _btn_departure: Button
var _ending_panel: PanelContainer
var _ending_body: Label
var _reload: Button
var _back: Button
var _goal: Label
var _suggested := Site.TOWN
var _locked := false
var _brush := WuxiaTheme.title_font()


func _ready() -> void:
	theme = WuxiaTheme.create_theme()
	_sheet.size = DESIGN
	add_child(_sheet)
	_sheet.draw.connect(_paint)
	resized.connect(_fit)
	_fit()
	_build_ui()
	EventBus.state_changed.connect(refresh_from_state)
	refresh_from_state()


func _fit() -> void:
	_sheet.scale = Vector2.ONE * minf(size.x / DESIGN.x,size.y / DESIGN.y)
	_sheet.position = ((size - DESIGN * _sheet.scale)*0.5).round()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Scroll.WOOD)


func set_input_locked(locked: bool) -> void:
	_locked = locked
	_sheet.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if locked else Control.MOUSE_BEHAVIOR_INHERITED
	_sheet.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if locked else Control.FOCUS_BEHAVIOR_INHERITED


func _unhandled_input(event: InputEvent) -> void:
	if not _locked and event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		_return_town()


func _return_town() -> void:
	EventBus.scene_change_requested.emit("qixi_town","inn")


func _visit(id: int) -> void:
	if _locked or _sites[id].disabled:
		return
	match id:
		Site.TOWN: EventBus.scene_change_requested.emit("qixi_town","gate" if GameState.quest_stage == "start" else "east_gate")
		Site.INN: _return_town()
		Site.FERRY: EventBus.scene_change_requested.emit("qixi_bamboo","entry")
		Site.POST: GameState.enter_posthouse()
		Site.ROAD: _show_ending()


func refresh_from_state() -> void:
	var bamboo_ok := bool(GameState.flags.get("bamboo_unlocked", false))
	var dep_ok := bool(GameState.flags.get("departure_unlocked", false))
	_sites[Site.TOWN].text = "青溪镇口" if GameState.quest_stage == "start" else "青溪镇东口"
	_btn_bamboo.disabled = not bamboo_ok
	_btn_bamboo.text = "青溪竹林 · 雁回渡" if bamboo_ok else "青溪竹林（需先完成驿站剧情）"
	_btn_departure.disabled = not dep_ok
	_btn_departure.text = "远行（序章结语）" if dep_ok else "远行（需先完成渡口并回镇交差）"
	var post := _sites[Site.POST]
	post.text = "第一章 · 三汊驿" if GameState.chapter.is_empty() else "回到三汊驿"
	post.disabled = GameState.quest_stage != "reported"
	post.tooltip_text = "渡口战后回青溪镇找陶掌柜交差" if post.disabled else ""
	_reload.visible = GameState.chapter.is_empty()
	match GameState.quest_stage:
		"letter_received", "battle_won": _suggested = Site.INN
		"ambush_done": _suggested = Site.FERRY
		"reported": _suggested = Site.POST
		_: _suggested = Site.TOWN
	var objective := GameState.get_quest_objective()
	if tracked != "main" and GameState.current_map == "world_map_mini":
		for entry: Dictionary in preload("res://ui/quest_guide.gd").entries():
			if entry.id != tracked:
				continue
			match entry.target:
				"town_exit_east": _suggested = Site.FERRY
				"npc_ajiu","npc_chen": _suggested = Site.TOWN
				_: _suggested = Site.INN
			objective = entry.title+"  ·  "+entry.goal
	for i: int in _sites.size():
		var b := _sites[i]
		b.add_theme_font_size_override("font_size",24 if b.disabled else 32)
		b.add_theme_color_override("font_color",Scroll.SEAL if i == _suggested else INK)
		b.mouse_default_cursor_shape = Control.CURSOR_ARROW if b.disabled else Control.CURSOR_POINTING_HAND
	var clue_txt := "暂未获得渡口线索"
	if GameState.clue_unlocked == "wudang_cipher":
		clue_txt = "武当接头暗号（守渡线）"
	elif GameState.clue_unlocked == "luoyang_rubbing":
		clue_txt = "洛阳票号拓印（截账线）"
	_status_label.text = "%s　·　%s" % [GameState.player_name, clue_txt]
	_goal.text = objective
	_sheet.queue_redraw()


func _build_ui() -> void:
	for i: int in BASES.size():
		var b := Button.new()
		var w: int = WIDTHS[i]
		b.position = BASES[i] - Vector2(w*0.5,173)
		b.size = Vector2(w,233)
		b.text = ["青溪镇东口","镇内 · 陶记客栈","","",""][i]
		var clear := StyleBoxEmpty.new()
		clear.content_margin_top = 173
		for state: String in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
			b.add_theme_stylebox_override(state,clear)
		b.add_theme_font_override("font",_brush)
		b.add_theme_color_override("font_disabled_color",FADED)
		for state: String in ["font_hover_color","font_focus_color","font_pressed_color"]:
			b.add_theme_color_override(state,Scroll.SEAL)
		b.pressed.connect(_visit.bind(i))
		b.mouse_entered.connect(_sheet.queue_redraw)
		b.mouse_exited.connect(_sheet.queue_redraw)
		b.focus_entered.connect(_sheet.queue_redraw)
		b.focus_exited.connect(_sheet.queue_redraw)
		_sites.append(b)
		_sheet.add_child(b)
	_btn_bamboo = _sites[Site.FERRY]
	_btn_departure = _sites[Site.ROAD]
	_status_label = Scroll.caption("",25,Scroll.UMBER)
	_status_label.position = Vector2(564,145)
	_sheet.add_child(_status_label)
	_goal = Scroll.caption("",31,INK)
	_goal.position = Vector2(553,907)
	_sheet.add_child(_goal)
	_back = Scroll.action("返回青溪镇   Esc",_return_town,250)
	_back.position = Vector2(1565,933)
	_back.size = Vector2(250,66)
	_sheet.add_child(_back)
	_build_ending()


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
	_ending_body = Scroll.caption("",26,INK)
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


func _paint() -> void:
	var r := Rect2(Vector2.ZERO,DESIGN)
	_sheet.draw_texture_rect(Scroll.PAPER,r,false)
	# 在纸卷右侧淡印倒向山石，中央留给路网。
	var mist := PackedVector2Array([Vector2(1440,0),Vector2(1920,0),Vector2(1920,1020),Vector2(1440,1020)])
	var faded := Color("#ffffff00")
	var tone := Color("#98a39796")
	_sheet.draw_polygon(mist,PackedColorArray([faded,tone,tone,faded]),
		PackedVector2Array([Vector2(0.27,0),Vector2(0,0),Vector2(0,0.95),Vector2(0.27,0.95)]),Scroll.PAPER)
	_river()
	_road([BASES[Site.TOWN],Vector2(655,504),Vector2(781,488),BASES[Site.INN]],true)
	_road([BASES[Site.INN],Vector2(1032,407),Vector2(1114,495),Vector2(996,566),BASES[Site.FERRY]],not _btn_bamboo.disabled)
	_road([BASES[Site.FERRY],Vector2(1303,585),Vector2(1368,458),Vector2(1515,396),BASES[Site.POST]],not _sites[Site.POST].disabled)
	_road([Vector2(1303,585),Vector2(1467,558),Vector2(1565,625),BASES[Site.ROAD]],not _btn_departure.disabled)
	for i: int in _sites.size():
		_landmark(i)
	_sheet.draw_rect(r.grow(-24),Color("#614934b0"),false,2)
	_sheet.draw_rect(r.grow(-31),Scroll.RULE,false,1.5)
	_sheet.draw_string(_brush,Vector2(558,117),"山河舆图",HORIZONTAL_ALIGNMENT_LEFT,-1,74,INK)
	_stamp(Vector2(876,62),"青溪")
	var north := Vector2(1771,134)
	_sheet.draw_arc(north,39,-1.18,PI*1.38,32,Scroll.UMBER,1.8,true)
	_sheet.draw_string(_brush,north+Vector2(-18,-46),"北",HORIZONTAL_ALIGNMENT_CENTER,36,26,INK)
	_sheet.draw_colored_polygon(PackedVector2Array([north+Vector2.UP*35,north+Vector2(11,5),
		north+Vector2.DOWN*31,north+Vector2(-11,5)]),INK)
	_sheet.draw_colored_polygon(PackedVector2Array([north+Vector2.UP*35,north+Vector2(11,5),
		north+Vector2(-11,5)]),Scroll.SEAL)
	if not _ending_panel.visible:
		_sheet.draw_line(Vector2(451,888),Vector2(1815,888),Scroll.RULE,2)
		_sheet.draw_string(_brush,Vector2(450,943),"此行",HORIZONTAL_ALIGNMENT_LEFT,-1,37,Scroll.SEAL)
		_sheet.draw_string(WuxiaTheme.create_cjk_font(),Vector2(452,996),"朱旗指引行程　　点选地标前往　　封印处暂未开放",HORIZONTAL_ALIGNMENT_LEFT,-1,24,Scroll.UMBER)


func _stamp(pos: Vector2, word: String) -> void:
	var r := Rect2(pos,Vector2(35,66))
	_sheet.draw_rect(r,Scroll.SEAL)
	_sheet.draw_rect(r.grow(-3),Scroll.CREAM,false,1.2)
	for i: int in 2:
		_sheet.draw_string(_brush,pos+Vector2(0,27+28*i),word[i],HORIZONTAL_ALIGNMENT_CENTER,35,24,Scroll.CREAM)


func _curve(points: Array[Vector2]) -> PackedVector2Array:
	var path := PackedVector2Array()
	for i: int in range(points.size()-1):
		for step: int in 12:
			path.append(points[i].cubic_interpolate(points[i+1],points[maxi(0,i-1)],points[mini(points.size()-1,i+2)],step/12.0))
	path.append(points.back())
	return path


func _river() -> void:
	var river := _curve([Vector2(1260,32),Vector2(1202,144),Vector2(1336,267),
		Vector2(1241,381),Vector2(1282,522),Vector2(1123,670),Vector2(919,789),
		Vector2(624,793),Vector2(369,935)])
	_sheet.draw_polyline(river,Color("#435e5435"),79,true)
	_sheet.draw_polyline(river,Color("#ffefc4bc"),75,true)
	_sheet.draw_polyline(river,Color("#48868672"),65,true)
	for offset: int in [-22,-13,0,19]:
		var flow := PackedVector2Array()
		for i: int in river.size():
			var side := (river[mini(i+1,river.size()-1)] - river[maxi(0,i-1)]).normalized().orthogonal()
			flow.append(river[i]+side*(offset+3*sin(i*0.5+offset)))
		_sheet.draw_polyline(flow,Color("#fff4d465"),2.4,true)


func _road(points: Array[Vector2], opened: bool) -> void:
	var road := _curve(points)
	_sheet.draw_polyline(road,Color("#ffefc8b0"),11,true)
	var ink := Color("#864827d9") if opened else Color("#66554570")
	for i: int in range(0,road.size()-1,2):
		_sheet.draw_line(road[i],road[i+1],ink,5 if opened else 3,true)


func _landmark(id: int) -> void:
	var b := _sites[id]
	var chosen := id == _suggested
	var lit := not b.disabled and (b.is_hovered() or b.has_focus())
	var tint := Color("#8b81717e") if b.disabled else (Color.WHITE if lit else Color("#f2dfc5"))
	_sheet.draw_set_transform(BASES[id])
	for i: int in 3:
		_sheet.draw_line(Vector2(-117+9*i,-10+6*i),Vector2(116-17*i,-13+9*i),Color("#47382545"),7-i,true)
	match id:
		Site.TOWN:
			_symbol(Street.WILLOW,-76,-37,135,tint)
			_symbol(Street.MAPLE,79,-31,130,tint)
			_symbol(2,39,-45,162,tint,true)
			_symbol(1,-42,-24,161,tint,true)
			_symbol(Street.GATE,38,-3,119,tint)
		Site.INN:
			_symbol(Street.MAPLE,-71,-22,137,tint)
			_symbol(0,0,-7,223,tint,true)
			_symbol(Street.ROCK,88,-3,75,tint)
		Site.FERRY:
			_symbol(Street.BAMBOO,-66,-35,153,tint)
			_symbol(Street.BAMBOO,13,-53,105,tint)
			_symbol(Street.STALL,-56,-22,111,tint)
			_boat(tint)
		Site.POST:
			_symbol(Street.WILLOW,76,-23,146,tint)
			_symbol(1,-19,-9,203,tint,true)
			_symbol(Street.CART,77,-2,97,tint)
		Site.ROAD:
			_symbol(Street.ROCK,56,-21,135,tint)
			_symbol(Street.BAMBOO,69,-30,102,tint)
			_symbol(Street.GATE,-20,-10,180,tint)
			_symbol(Street.CART,-94,-3,82,tint)
	if chosen:
		_flag()
	if b.disabled:
		var stamp := Rect2(74,-144,48,48)
		_sheet.draw_rect(stamp,Scroll.CREAM)
		_sheet.draw_rect(stamp,FADED,false,2.5)
		_sheet.draw_rect(stamp.grow(-5),FADED,false,1)
		_sheet.draw_string(_brush,Vector2(74,-108),"封",HORIZONTAL_ALIGNMENT_CENTER,48,31,FADED)
	# 淡纸题签。保留真实按钮文字与焦点，景物和纸签共享点击范围。
	var points := b.get_theme_font_size("font_size")
	var span := _brush.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x*0.5+22
	var strip := PackedVector2Array([Vector2(-span-14,10),Vector2(-span+8,7),Vector2(span-28,4),
		Vector2(span+13,11),Vector2(span+8,25),Vector2(span+16,49),
		Vector2(span-18,56),Vector2(-span,56),Vector2(-span-9,44),Vector2(-span-4,30)])
	_sheet.draw_colored_polygon(strip,Color("#ffefcfed"))
	_sheet.draw_line(Vector2(-span+7,57),Vector2(span-7,54),Scroll.SEAL if lit or chosen else Scroll.RULE,3 if lit else 2,true)
	if lit:
		for side: int in [-1,1]:
			_sheet.draw_circle(Vector2(side*span,30),5,Scroll.SEAL,true,-1,true)
	_sheet.draw_set_transform(Vector2.ZERO)


func _symbol(id: int, x: float, foot: float, width: float, tint: Color, house: bool = false) -> void:
	var src: Rect2 = Street.SHOP_RECTS[id] if house else Street.GARDEN_RECTS[id]
	var h := width * src.size.y / src.size.x
	_sheet.draw_texture_rect_region(Street.SHOPS if house else Street.GARDEN,
		Rect2(x-width*0.5,foot-h,width,h),src,tint)


func _boat(tint: Color) -> void:
	var edge := PackedVector2Array([Vector2(-33,-31),Vector2(36,-24),Vector2(142,-36),
		Vector2(117,-10),Vector2(-9,-7)])
	_sheet.draw_colored_polygon(edge,Color("#4a3121")*tint)
	_sheet.draw_line(Vector2(-17,-23),Vector2(128,-27),Color("#dda25c")*tint,3,true)
	_sheet.draw_arc(Vector2(49,-26),27,PI,TAU,18,Color("#493a26")*tint,8,true)
	for i: int in 8:
		_sheet.draw_arc(Vector2(53+i*4,-26),27,PI,TAU,18,Color("#aa7e45")*tint,5,true)
	_sheet.draw_line(Vector2(-22,-68),Vector2(8,-4),INK*tint,4,true)


func _flag() -> void:
	_sheet.draw_line(Vector2(-102,-49),Vector2(-112,-187),INK,4,true)
	_sheet.draw_circle(Vector2(-112,-187),6,Scroll.SEAL)
	var silk := PackedVector2Array([Vector2(-111,-182),Vector2(-73,-188),Vector2(-21,-178),
		Vector2(-48,-155),Vector2(-24,-132),Vector2(-76,-138),Vector2(-108,-128)])
	_sheet.draw_colored_polygon(silk,Scroll.SEAL)
	_sheet.draw_string(_brush,Vector2(-107,-146),"行",HORIZONTAL_ALIGNMENT_CENTER,55,32,Scroll.CREAM)


func _show_ending() -> void:
	_ending_panel.visible = true
	_goal.hide()
	_back.hide()
	_sheet.queue_redraw()
	_status_label.text = "一舟载客，江湖路远"
	if GameState.clue_unlocked == "wudang_cipher":
		_ending_body.text = "【序章 · 雁回渡 · 守渡线完】\n%s把白碗搁在讣帖上。碗沿那道豁口，正对着“尘”字断开的末横。\n他收起碗。去武当之前，还得在三汊驿换马。等挑灯的人来了，得问问他，这盏灯是替谁留的。" % GameState.player_name
	else:
		_ending_body.text = "【序章 · 雁回渡 · 截账线完】\n%s将拓印和讣帖并在灯下。两个“尘”字，末横都断在同一处。\n洛阳票号认印。去洛阳前，先到三汊驿打听，上月初七伸手领钱的是谁？" % GameState.player_name


func _on_reload_auto_pre_ferry() -> void:
	if not GameState.chapter.is_empty():
		return
	var res: Dictionary = GameState.load_slot(GameState.AUTO_PRE_FERRY_SLOT)
	if bool(res.get("ok", false)):
		EventBus.toast_requested.emit("已回到选船前的渡口自动档。")
		EventBus.scene_change_requested.emit("qixi_bamboo", "entry")
	else:
		EventBus.toast_requested.emit("未找到渡前自动档。")
