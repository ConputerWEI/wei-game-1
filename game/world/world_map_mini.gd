extends Control
## 山河舆图。远方山城为地理注记，只有可游历的三处景物创建按钮。
const Street := preload("res://world/qixi_street.gd")
const Scroll := preload("res://ui/scroll.gd")
const DESIGN := Vector2(1920,1080)
enum Site { TOWN, FERRY, POST }
const BASES := [Vector2(818,699),Vector2(1379,705),Vector2(1392,374)]
const WIDTHS := [350,450,377]
const INK := Color("#35271f")
const FADED := Color("#6d6255")

signal return_requested

var origin := ""
var tracked := "main"
var _terrain := Control.new()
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
	# 山势、水脉和远景只绘制一次。鼠标悬停和追踪更新时只刷新行程图层。
	_terrain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain.size = DESIGN
	add_child(_terrain)
	_terrain.draw.connect(_paint_terrain)
	_sheet.size = DESIGN
	add_child(_sheet)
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
	_back.text = "收起舆图   Esc" if origin != "" else "返回青溪镇   Esc"
	set_input_locked(false)
	refresh_from_state()
	show()


func _fit() -> void:
	_sheet.scale = Vector2.ONE * minf(size.x / DESIGN.x,size.y / DESIGN.y)
	_sheet.position = ((size - DESIGN * _sheet.scale)*0.5).round()
	_terrain.scale = _sheet.scale
	_terrain.position = _sheet.position


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Scroll.WOOD)


func set_input_locked(locked: bool) -> void:
	_locked = locked
	_sheet.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if locked else Control.MOUSE_BEHAVIOR_INHERITED
	_sheet.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if locked else Control.FOCUS_BEHAVIOR_INHERITED


func _unhandled_input(event: InputEvent) -> void:
	var toggle: bool = event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_G or event.physical_keycode == KEY_G)
	if not _locked and (event.is_action_pressed("cancel") or toggle):
		get_viewport().set_input_as_handled()
		_fold()


func _fold() -> void:
	if not _locked:
		return_requested.emit()


func _return_town() -> void:
	if not _locked:
		EventBus.scene_change_requested.emit("qixi_town","gate" if GameState.quest_stage == "start" else "east_gate")


func _visit(id: int) -> void:
	if _locked or _sites[id].disabled:
		return
	if origin == ["qixi_town","qixi_bamboo","posthouse"][id]:
		_fold()
		return
	match id:
		Site.TOWN: _return_town()
		Site.FERRY: EventBus.scene_change_requested.emit("qixi_bamboo","entry")
		Site.POST: GameState.enter_posthouse()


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
				return "第一章已完，可回三汊驿了却余事"
			return "到三汊驿换马" if GameState.chapter.is_empty() else "重返三汊驿，继续调查"
	return "回青溪镇继续查访"


func refresh_from_state() -> void:
	var bamboo_ok := bool(GameState.flags.get("bamboo_unlocked", false))
	var dep_ok := bool(GameState.flags.get("departure_unlocked", false))
	_sites[Site.TOWN].text = "青溪镇"
	_btn_bamboo.disabled = not bamboo_ok
	_btn_bamboo.text = "青溪竹林 · 雁回渡"
	_btn_bamboo.tooltip_text = "" if bamboo_ok else "完成镇东驿站的托付后开放"
	_btn_departure.disabled = not dep_ok
	_btn_departure.text = "远行（序章结语）" if dep_ok else "远行（回镇交差后开放）"
	var post := _sites[Site.POST]
	post.text = "第一章 · 三汊驿" if GameState.chapter.is_empty() else "回到三汊驿"
	post.disabled = GameState.quest_stage != "reported"
	post.tooltip_text = "渡口战后回青溪镇交差" if post.disabled else ""
	_reload.visible = GameState.chapter.is_empty()
	var objective := _itinerary()
	for i: int in _sites.size():
		var b := _sites[i]
		b.add_theme_font_size_override("font_size",30 if b.disabled else 35)
		b.add_theme_color_override("font_color",Scroll.SEAL if i == _suggested else INK)
		b.mouse_default_cursor_shape = Control.CURSOR_ARROW if b.disabled else Control.CURSOR_POINTING_HAND
	var clue_txt := "青溪镇口"
	match GameState.quest_stage:
		"letter_received": clue_txt = "一纸讣闻"
		"inn_delivered": clue_txt = "碎碗与空伞"
		"ambush_done": clue_txt = "半枚玉珏"
		"battle_won": clue_txt = "渡口归来"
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
	_btn_departure = Scroll.action("",_show_ending,345)
	_btn_departure.position = Vector2(1152,922)
	_btn_departure.size = Vector2(345,68)
	_sheet.add_child(_btn_departure)
	_status_label = Scroll.caption("",25,Scroll.UMBER)
	_status_label.position = Vector2(219,149)
	_sheet.add_child(_status_label)
	_goal = Scroll.caption("",31,INK)
	_goal.position = Vector2(257,915)
	_sheet.add_child(_goal)
	_back = Scroll.action("收起舆图   Esc",_fold,250)
	_back.position = Vector2(1554,922)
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
	var fork := Vector2(1060,610)
	_road([BASES[Site.TOWN],Vector2(961,665),fork,Vector2(1188,670),BASES[Site.FERRY]],not _btn_bamboo.disabled)
	_road([fork,Vector2(1135,553),Vector2(1160,479),Vector2(1278,426),BASES[Site.POST]],not _sites[Site.POST].disabled)
	for i: int in _sites.size():
		_landmark(i)
	var r := Rect2(Vector2.ZERO,DESIGN)
	_sheet.draw_rect(r.grow(-24),Color("#614934b0"),false,2)
	_sheet.draw_rect(r.grow(-31),Scroll.RULE,false,1.5)
	_sheet.draw_string(_brush,Vector2(212,122),"山河舆图",HORIZONTAL_ALIGNMENT_LEFT,-1,72,INK)
	_stamp(Vector2(529,68),"江湖")
	var north := Vector2(1771,134)
	_sheet.draw_arc(north,39,-1.18,PI*1.38,32,Scroll.UMBER,1.8,true)
	_sheet.draw_string(_brush,north+Vector2(-18,-46),"北",HORIZONTAL_ALIGNMENT_CENTER,36,26,INK)
	_sheet.draw_colored_polygon(PackedVector2Array([north+Vector2.UP*35,north+Vector2(11,5),
		north+Vector2.DOWN*31,north+Vector2(-11,5)]),INK)
	_sheet.draw_colored_polygon(PackedVector2Array([north+Vector2.UP*35,north+Vector2(11,5),
		north+Vector2(-11,5)]),Scroll.SEAL)
	if not _ending_panel.visible:
		_sheet.draw_line(Vector2(142,885),Vector2(1808,885),Scroll.RULE,2)
		_sheet.draw_string(_brush,Vector2(145,950),"此行",HORIZONTAL_ALIGNMENT_LEFT,-1,37,Scroll.SEAL)
		_sheet.draw_string(WuxiaTheme.create_cjk_font(),Vector2(147,1003),"循朱旗前往　　封印处尚未通行　　远山淡墨为地名，暂不可抵达",HORIZONTAL_ALIGNMENT_LEFT,-1,25,Scroll.UMBER)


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


func _paint_terrain() -> void:
	_terrain.draw_texture_rect(Scroll.PAPER,Rect2(Vector2.ZERO,DESIGN),false)
	# 远山压在北岸，西南重峦隔开村落，东南的河汊收进芦荡。
	_range_at(Vector2(1181,235),1100,213,0.30,1)
	_range_at(Vector2(1715,423),616,283,0.36,4)
	_range_at(Vector2(768,320),582,229,0.57,6)
	_range_at(Vector2(1104,320),367,131,0.29,3)
	_range_at(Vector2(1264,350),490,130,0.31,5)
	_range_at(Vector2(559,510),432,208,0.52,2)
	_range_at(Vector2(889,505),343,121,0.37,1)
	_range_at(Vector2(524,738),413,193,0.54,4)
	_range_at(Vector2(1708,700),500,187,0.37,2)
	_range_at(Vector2(853,673),458,148,0.31,3)
	_hillside(Vector2(1075,177),Vector2(1681,182))
	_rivers()
	# 城池和寺观只是远景，避免画成可选的行路题签。
	_walled_city(Vector2(1029,253),0.92)
	_walled_city(Vector2(904,440),0.81)
	_temple(Vector2(611,383),0.82)
	_temple(Vector2(722,211),0.53)
	_hamlet(Vector2(525,704))
	_hamlet(Vector2(1635,546))
	_grove(Vector2(817,236),82,16,0.75)
	_grove(Vector2(485,428),112,19,1.0)
	_grove(Vector2(709,450),80,16,0.9)
	_grove(Vector2(573,750),118,16,0.95)
	_grove(Vector2(995,539),116,19,0.89)
	_grove(Vector2(1537,384),122,22,0.99)
	_grove(Vector2(1695,340),120,16,1.15)
	_grove(Vector2(1682,702),113,20,1.1)
	_grove(Vector2(717,774),76,14,0.82)
	_place_name(Vector2(635,209),"华山")
	_place_name(Vector2(1142,193),"洛阳")
	_place_name(Vector2(522,338),"武当山")
	_place_name(Vector2(786,358),"襄阳")
	_place_name(Vector2(401,562),"大理无量山")
	_place_name(Vector2(1790,419),"江南芦花荡")
	# 水线向卷底渐淡，左下角的行程文字始终落在浅纸上。
	var wash := Color("#f8eacc")
	var foot := PackedVector2Array([Vector2(0,807),Vector2(1920,807),Vector2(1920,1080),Vector2(0,1080)])
	_terrain.draw_polygon(foot,PackedColorArray([Color(wash,0),Color(wash,0),wash,wash]))
	_terrain.draw_rect(Rect2(32,882,1856,166),Color("#f9ebcead"))


# 依次叠加远脊、山体背阴和山脚雾。行笔由地形参数决定，反复开图轮廓不变。
func _range_at(base: Vector2, width: float, height: float, density: float, seed_id: int) -> void:
	var line := PackedVector2Array()
	var shades := PackedColorArray()
	var tex := PackedVector2Array()
	var side := -1.0 if seed_id%2 else 1.0
	var count := ceili(width/6.0)
	for i: int in range(count+1):
		var t := float(i)/count
		var phase := t*TAU+seed_id
		var spine := sin(t*PI)*(0.68+0.16*sin(phase*3.0)+0.097*cos(phase*7.0)+0.046*sin(phase*16.0))
		var jag := 0.023*sin(35.0*i+phase)+0.015*sin(23.1*i)
		var point := base+Vector2((t-0.5)*width,-height*maxf(0.018,spine+jag))
		line.append(point)
		var rock := Color("#777971").lerp(Color("#273b3b"),clampf(0.48+0.5*sin(phase*4),0,1))
		shades.append(Color(rock,density))
		tex.append(Vector2(0.073+side*0.072*(2*t-1),0.27-0.21*spine))
	var body := line.duplicate()
	body.append(base+Vector2(width*0.5,13))
	body.append(base+Vector2(-width*0.5,13))
	for x: float in [0.14,0.0]:
		shades.append(Color("#abc0bc00"))
		tex.append(Vector2(x,0.34))
	_terrain.draw_polygon(body,shades,tex,Scroll.PAPER)
	_terrain.draw_polyline(line,Color(Color("#263735"),density*0.55),1.8,true)
	# 山脊两侧的皴线随坡度伸展，南坡让纸纹透出。
	for i: int in range(3,count-3,3):
		var start := line[i]
		var length := (base.y-start.y)*(0.26+0.29*absf(cos(i*1.81)))
		var slope := signf(line[i+2].y-line[i-1].y)
		var toe := start + Vector2(slope*length*0.33,length)
		var bend := start.lerp(toe,0.58)+Vector2(6*sin(i*1.35),0)
		var shade := Color("#233a3c") if slope > 0 else Color("#ffe7bf")
		var color := Color(shade,density*(0.2+0.3*absf(cos(i))))
		_terrain.draw_polyline(PackedVector2Array([start,bend,toe]),color,1.0+absf(cos(i))*2.2,true)


# 北方关墙依山势起伏，亭台和城楼共用檐角笔法。
func _hillside(start: Vector2, finish: Vector2) -> void:
	var path := PackedVector2Array()
	for i: int in 73:
		var p := start.lerp(finish,i/72.0)
		p.y -= 49*sin(i*0.044)+18*sin(i*0.24)+4*sin(i*0.64)
		path.append(p)
	_terrain.draw_polyline(path,Color("#6260539a"),10,true)
	_terrain.draw_polyline(path,Color("#e5d2aa"),5,true)
	for i: int in range(0,path.size(),2):
		_terrain.draw_rect(Rect2(path[i]-Vector2(2,7),Vector2(5,4)),Color("#514b3e99"))
	for index: int in [5,19,32,46,68]:
		_turret(path[index]+Vector2.DOWN*4,0.5 if index != 32 else 0.76)


func _roof(p: Vector2, w: float, h: float) -> void:
	var ends := PackedVector2Array([p+Vector2(-w,-h*0.38),p+Vector2(-w*0.58,-h*0.50),
		p+Vector2(-w*0.21,-h),p+Vector2(w*0.21,-h),p+Vector2(w*0.58,-h*0.50),
		p+Vector2(w,-h*0.38),p+Vector2(w*0.78,0),p+Vector2(-w*0.78,0)])
	_terrain.draw_colored_polygon(ends,Color("#3c4641db"))
	_terrain.draw_line(ends[2],ends[3],Color("#766141"),2,true)
	_terrain.draw_line(ends[6],ends[7],Color("#ac8357"),2,true)


func _turret(p: Vector2, k: float) -> void:
	_terrain.draw_rect(Rect2(p-Vector2(21,27)*k,Vector2(42,27)*k),Color("#605647"))
	_terrain.draw_rect(Rect2(p-Vector2(16,39)*k,Vector2(32,17)*k),Color("#945e3e"))
	_terrain.draw_rect(Rect2(p-Vector2(6,15)*k,Vector2(12,15)*k),Color("#342e25"))
	for x: int in [-12,0,12]:
		_terrain.draw_rect(Rect2(p+Vector2(x-2,-36)*k,Vector2(4,9)*k),Color("#e2c487"))
	_roof(p-Vector2(0,39)*k,31*k,15*k)


func _walled_city(p: Vector2, k: float) -> void:
	for i: int in 8:
		var x := -77+21*i
		var y := -24-absf(sin(i*6.9))*17
		_terrain.draw_rect(Rect2(p+Vector2(x-12,y)*k,Vector2(25,24)*k),Color("#ab8968"))
		_roof(p+Vector2(x,y)*k,20*k,11*k)
	_terrain.draw_rect(Rect2(p-Vector2(91,17)*k,Vector2(182,16)*k),Color("#736854"))
	_terrain.draw_line(p-Vector2(94,18)*k,p+Vector2(94,-18)*k,Color("#d5b784"),4)
	for i: int in range(-88,89,8):
		_terrain.draw_rect(Rect2(p+Vector2(i,-23)*k,Vector2(5,5)*k),Color("#736854"))
	for x: int in [-84,84,0]:
		_turret(p+Vector2(x,1)*k,k if x else k*1.43)
	for i: int in 4:
		_terrain.draw_line(p+Vector2(-95+9*i,3+i*3),p+Vector2(113-21*i,2+i*3),Color("#75614157"),1.4)


func _temple(p: Vector2, k: float) -> void:
	for i: int in 4:
		var w := (35-i*5)*k
		var floor_pos := p-Vector2(0,18*i+12)*k
		_terrain.draw_rect(Rect2(floor_pos-Vector2(w*0.57,0),Vector2(w*1.14,14*k)),Color("#9e7859"))
		_terrain.draw_rect(Rect2(floor_pos-Vector2(4*k,0),Vector2(8*k,13*k)),Color("#4a382b"))
		_roof(floor_pos,w,12*k)
	_terrain.draw_line(p-Vector2(0,73)*k,p-Vector2(0,90)*k,INK,1.6,true)


func _hamlet(p: Vector2) -> void:
	for i: int in 7:
		var pt := p+Vector2(-66+18*i+(i%3)*9,(i%3)*12)
		_terrain.draw_rect(Rect2(pt,Vector2(26,14)),Color("#dfcda9"))
		_terrain.draw_rect(Rect2(pt+Vector2(8,4),Vector2(7,10)),Color("#765437"))
		_roof(pt+Vector2(13,0),20,11)


func _grove(p: Vector2, w: float, count: int, k: float) -> void:
	for i: int in count:
		var foot := p+Vector2(w*sin(i*9.1),i*1.8-13)
		var h := k*(15+24*absf(sin(foot.x)))
		var c := Color("#354a3aba") if i%3 else Color("#75603fb3")
		_terrain.draw_line(foot,foot-Vector2(0,h),c,1.8,true)
		for j: int in [1,2,3]:
			var tip := foot-Vector2(0,h*(1.21-j*0.21))
			_terrain.draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(-0.10*j,0.33)*h,
				tip+Vector2(0.01,0.27)*h,tip+Vector2(0.10*j,0.29)*h]),c)


func _place_name(at: Vector2, title: String) -> void:
	# 一层薄雾压住山石和水纹，淡墨题字仍能与可走的横签区分开。
	for i: int in title.length():
		var center := at+Vector2(19,i*34-10)
		for j: int in 4:
			_terrain.draw_circle(center,31-j*3,Color("#ffefcc2b"),true,-1,true)
	for i: int in title.length():
		var p := at+Vector2(0,i*34)
		_terrain.draw_string_outline(_brush,p,title[i],HORIZONTAL_ALIGNMENT_CENTER,38,31,7,Color("#fff0d2ed"))
		_terrain.draw_string(_brush,p,title[i],HORIZONTAL_ALIGNMENT_CENTER,38,31,Color("#303e37"))


# 水脉按横向河程铺开，河床宽窄随势起伏。远处支流用淡墨收笔。
func _rivers() -> void:
	_watercourse([Vector2(552,259),Vector2(704,281),Vector2(879,241),
		Vector2(1015,275),Vector2(1153,257),Vector2(1296,218),
		Vector2(1539,230),Vector2(1678,280),Vector2(1841,308)],15)
	_watercourse([Vector2(491,406),Vector2(606,460),Vector2(747,493),
		Vector2(932,467),Vector2(1029,509),Vector2(1131,679),Vector2(1192,764)],23)
	_watercourse([Vector2(1453,609),Vector2(1545,583),Vector2(1606,497),
		Vector2(1693,456),Vector2(1869,515)],19)
	_watercourse([Vector2(327,805),Vector2(491,812),Vector2(666,780),
		Vector2(906,823),Vector2(1111,790),Vector2(1267,762),Vector2(1430,673),
		Vector2(1598,610),Vector2(1712,641),Vector2(1897,661)],71)
	# 芦苇、沙洲和远处的帆船。
	for p: Vector2 in [Vector2(547,796),Vector2(1010,802),Vector2(1669,621),Vector2(1776,666)]:
		var land := PackedVector2Array([p-Vector2(57,0),p-Vector2(16,9),p+Vector2(24,-5),
			p+Vector2(54,0),p+Vector2(5,3)])
		_terrain.draw_colored_polygon(land,Color("#d5bd8e"))
		for i: int in 12:
			var stalk := p+Vector2(-25+i*4,-4)
			var tip := stalk+Vector2(2+6*cos(i*1.8),-11-6*sin(i*5.2))
			_terrain.draw_line(stalk,tip,Color("#707553"),1.2,true)
			_terrain.draw_line(tip,tip+Vector2(3,-6),Color("#b4884b"),2.5,true)
	for p: Vector2 in [Vector2(785,809),Vector2(1503,636)]:
		_terrain.draw_colored_polygon(PackedVector2Array([p+Vector2(-31,-4),p+Vector2(34,-5),
			p+Vector2(20,4),p+Vector2(-20,4)]),Color("#514434"))
		_terrain.draw_line(p,p+Vector2(0,-44),INK,2,true)
		_terrain.draw_colored_polygon(PackedVector2Array([p+Vector2(-3,-41),p+Vector2(-3,-10),
			p+Vector2(-22,-9)]),Color("#fff1ca"))
		_terrain.draw_line(p-Vector2(35,-8),p+Vector2(27,8),Color("#fff2ce"),1.5,true)


func _watercourse(points: Array[Vector2], width: float) -> void:
	var center := _curve(points)
	var north := PackedVector2Array()
	var south := PackedVector2Array()
	var wash := PackedColorArray()
	var length := center.size()
	for i: int in length:
		var t := i/float(length-1)
		var r := width*(0.48+0.089*sin(i*0.23)+0.067*sin(i*0.68))
		# 收束首尾，避免山泉在留白处突然截断。
		r *= clampf(7*minf(t,1.0-t),0.08,1.0)
		north.append(center[i]-Vector2(0,r*1.12))
		south.append(center[i]+Vector2(0,r*(1.0+0.11*cos(i))))
		wash.append(Color("#6385808c"))
	_terrain.draw_polyline(north,Color("#45583f70"),2,true)
	_terrain.draw_polyline(south,Color("#82775575"),1.5,true)
	var river := north.duplicate()
	for i: int in range(length-1,-1,-1):
		river.append(south[i])
		wash.append(Color("#769e9b38"))
	_terrain.draw_polygon(river,wash)
	for i: int in range(2,length-2,2):
		var at := north[i].lerp(south[i],0.48+0.41*sin(i*3.7))
		_terrain.draw_line(at,at+Vector2(4+16*absf(cos(i)),0),Color("#fff3d49e"),1.7,true)


func _road(points: Array[Vector2], opened: bool) -> void:
	var road := _curve(points)
	_sheet.draw_polyline(road,Color("#c8985b5a") if opened else Color("#decdaa77"),13,true)
	_sheet.draw_polyline(road,Color("#ffefc8c4"),8,true)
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
		Site.FERRY:
			_symbol(Street.BAMBOO,-66,-35,153,tint)
			_symbol(Street.BAMBOO,13,-53,105,tint)
			_symbol(Street.STALL,-56,-22,111,tint)
			_boat(tint)
		Site.POST:
			_symbol(Street.WILLOW,76,-23,146,tint)
			_symbol(1,-19,-9,203,tint,true)
			_symbol(Street.CART,77,-2,97,tint)
	if chosen:
		_flag()
	if b.disabled:
		var stamp := Rect2(92,-169,54,54)
		_sheet.draw_rect(stamp.grow(2),Scroll.CREAM)
		_sheet.draw_rect(stamp,Color("#534939"))
		_sheet.draw_rect(stamp.grow(-4),Scroll.CREAM,false,1.6)
		_sheet.draw_string(_brush,stamp.position+Vector2(0,38),"封",HORIZONTAL_ALIGNMENT_CENTER,54,37,Scroll.CREAM)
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
	_btn_departure.hide()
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
