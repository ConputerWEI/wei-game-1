extends Control
## 沿途三处实景共用一个舞台。只把已完成的见闻写进角色，握绳、摆槌和试手都留在现场。
signal learned(id: String)

const People := preload("res://world/road_people.gd")
const Art := preload("res://world/road_scenes.png")
const Props := preload("res://world/river_props.png")
const Actors := preload("res://world/travellers.png")
const Lines := preload("res://world/road_lines.gd")
const Bell := preload("res://world/bronze_bell.gd")
const Trial := preload("res://systems/bell_trial.gd")
const Ink := preload("res://ui/ink.gd")
const PROP_AT := [Vector2(94,79),Vector2(688,83),Vector2(85,683),Vector2(670,703)]
const NAMES := {"reed":"芦花汀　·　一寸绳","wick":"留灯祠　·　背风灯","bell":"听钟岭　·　半声钟"}
const PAPER := Color("#ffeecd")
const WARM := Color("#f8ca79")
const BLACK := Color("#171415")
const GREEN := Color("#baebce")
const FRAME := Rect2(0,0,1920,1080)
var _place := ""
var _phase := ""
var _time := 0.0
var _age := 0.0
var _hint := ""
var _speech: Array = []
var _pick_index := 0
var _grip := 0.0
var _mistakes := 0
var _voice := -1
var _new_memory := false
var _heading := WuxiaTheme.title_font()
var _font := WuxiaTheme.serif_font()
var _do := Button.new()
var _retry := Button.new()
var _cancel := Button.new()
var _subtitle := Label.new()
var _button_row: Array[Button] = []


func _ready() -> void:
	hide()
	set_process(false)
	set_process_input(false)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = FRAME.size
	_btn(_cancel,Rect2(1622,42,230,55),"返回舆图  Esc",_leave)
	_btn(_do,Rect2(1436,936,404,68),"",_act)
	_btn(_retry,Rect2(1436,849,404,62),"R　再试一回",_again)
	for i: int in 3:
		var b := Button.new()
		_btn(b,Rect2(569+274*i,625,222,57),str(i+1)+"　留灯",_pick.bind(i))
		_button_row.append(b)
	add_child(_subtitle)
	_subtitle.position = Vector2(205,885)
	_subtitle.size = Vector2(1155,135)
	_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.add_theme_color_override("font_color",PAPER)
	_subtitle.add_theme_font_size_override("font_size",33)
	_subtitle.add_theme_font_override("font",_font)
	_subtitle.add_theme_constant_override("line_spacing",10)


func _btn(b: Button, r: Rect2, caption: String, fn: Callable) -> void:
	add_child(b)
	b.position = r.position
	b.size = r.size
	Ink.action(b,r.size.x,r.size.y,26)
	b.text = caption
	b.pressed.connect(fn)


func active() -> bool:
	return visible


func begin(id: String) -> void:
	if visible or not NAMES.has(id) or GameState.current_map != "world_map_mini":
		return
	if id == "wick" and not GameState.flags.get("bamboo_unlocked",false):
		return
	if id == "bell" and not GameState.chapter.get("finished",false):
		return
	_place = id
	_new_memory = false
	_age = 0.0
	_grip = 0.0
	_pick_index = 0
	_mistakes = 0
	var known: String = GameState.road_memories.get(id,"")
	show()
	set_process(true)
	set_process_input(true)
	BattleAudio.reading(true)
	if known.is_empty():
		_page(id+"_in")
	else:
		_page((known if id == "bell" else id)+"_back")


func _page(id: String) -> void:
	_phase = id
	_hint = ""
	_time = 0
	_speech = Lines.line(id,GameState.ferry_choice,GameState.chapter.get("identity",""))
	_do.visible = id != "wick_in"
	_retry.visible = id in ["struck","caught"]
	for b: Button in _button_row:
		b.visible = id == "wick_in"
	_do.text = "E　回到官道"
	match id:
		"reed_in":
			_do.text = "E　收绳打结"
			_hint = "等绳结滑进金圈，按 E 收绳"
		"wick_in":
			_hint = "留心青烟，挑一盏不迎风的灯　　1 / 2 / 3"
		"bell_in":
			_do.text = "E　往山道看"
		"bell_trade":
			_do.text = "E　看钟槌"
		"bell_warn":
			_do.text = "E　准备接槌"
			_hint = "槌到金印时按 E，或让它撞钟。落定前可以重试。"
		"swing":
			_speech = ["沈清尘","收腕，往回一带。"]
			_do.text = "E　绵掌托槌"
		"struck":
			_speech = ["灰衣道人","山道空了。樵夫背着他娘，正往下跑。"]
			_do.text = "E　目送他们下山"
			_hint = "钟声已起　·　山路通了"
		"caught":
			_speech = ["灰衣道人","好一手。看江心那点灯，就要靠岸了。"]
			_do.text = "E　目送小船过渡"
			_hint = "托住了　·　水路通了"
		"reed_done": _hint = "记下活结的手法　·　听钟岭可提前接槌"
		"wick_done": _hint = "记住灯火的风向　·　听钟岭的灯会提早示警"
		"quiet","rung":
			_do.text = "E　回到官道"
	_subtitle.text = _balanced(_speech[1])
	_do.queue_redraw()
	queue_redraw()


## 长句在靠近中间的句读处换行，避免把末字或句号单留一行。
static func _balanced(line: String) -> String:
	if line.length() <= 32:
		return line
	var best := -1
	var score := 100
	for j in range(8,line.length()-8):
		if line[j] not in "。！？，":
			continue
		var cost := absi((j+1)*2-line.length()) + (9 if line[j] == "，" else 0)
		if cost < score:
			best = j+1
			score = cost
	return line.insert(best,"\n") if best > 0 else line


func _leave() -> void:
	if not visible:
		return
	BattleAudio.stop_cue(_voice)
	_voice = -1
	BattleAudio.reading(false)
	hide()
	set_process_input(false)
	set_process(false)
	if _new_memory:
		_new_memory = false
		if _place == "bell" and not GameState.save_slot(GameState.AUTO_ROAD_SLOT).ok:
			EventBus.toast_requested.emit("归途自动档写入失败。请另存到手动档。")
		learned.emit(_place)


func _again() -> void:
	if _phase in ["struck","caught"]:
		BattleAudio.stop_cue(_voice)
		_grip = 0.0
		_page("bell_warn")


func _pick(i: int) -> void:
	if _phase != "wick_in" or i < 0 or i >= 3:
		return
	_pick_index = i
	if i == 2:
		_new_memory = GameState.remember_road("wick","kept")
		_page("wick_done")
		_voice = BattleAudio.cue(preload("res://audio/heal.wav"),1.3,-17)
	else:
		_mistakes += 1
		_hint = "风把火吹偏了。再看一遍。" if _mistakes < 2 else "右边有柱子挡风，试试第三盏。"
		_time = 0


func _reed() -> float:
	return sin((_time-1.35)*PI/2.7)


func _sample() -> Dictionary:
	return Trial.sample(_time,GameState.road_memories.has("reed"),GameState.road_memories.has("wick"))


func _ring() -> void:
	_grip = 0
	_page("struck")
	_voice = BattleAudio.cue(preload("res://audio/prologue/bell.wav"),1,-8)


func _act() -> void:
	if _time < 0.12:
		return
	match _phase:
		"reed_in":
			if absf(_reed()) <= minf(1.0,0.43+_mistakes*0.2):
				_new_memory = GameState.remember_road("reed","kept")
				_page("reed_done")
				_voice = BattleAudio.cue(preload("res://audio/prologue/catch.wav"),1,-9)
			else:
				_mistakes += 1
				_hint = "松手，等绳头再回掌心。"
		"wick_in": _pick(_pick_index)
		"bell_in": _page("bell_trade")
		"bell_trade": _page("bell_warn")
		"bell_warn": _page("swing")
		"swing":
			var result := Trial.resolve(_time,GameState.road_memories.has("reed"),GameState.road_memories.has("wick"))
			match result:
				"early": _hint = "还够不着，再等一息！"
				"quiet":
					_grip = _sample().gap
					_page("caught")
					_voice = BattleAudio.cue(preload("res://audio/prologue/catch.wav"),1,-7)
				"rung": _ring()
		"struck","caught":
			if _time < 0.5:
				return
			var result := "quiet" if _phase == "caught" else "rung"
			_new_memory = GameState.remember_road("bell",result)
			if _new_memory:
				_page(result)
		_: _leave()


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey:
		return
	var key: int = event.keycode if event.keycode else event.physical_keycode
	if key in [KEY_F11,KEY_M]:
		return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo:
		return
	if key == KEY_F5:
		_hint = "回到官道后再按 F5，可存入手动档一。"
	elif key in [KEY_ESCAPE,KEY_G]:
		_leave()
	elif key == KEY_R:
		_again()
	elif key in [KEY_E,KEY_ENTER,KEY_SPACE,KEY_KP_ENTER]:
		_act()
	elif _phase == "wick_in":
		if key >= KEY_1 and key <= KEY_3:
			_pick(key-KEY_1)
		elif key in [KEY_LEFT,KEY_RIGHT]:
			_pick_index = posmod(_pick_index+(1 if key == KEY_RIGHT else -1),3)


func _gui_input(event: InputEvent) -> void:
	if _phase == "wick_in" and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i: int in 3:
			if Rect2(568+274*i,360,220,260).has_point(event.position):
				accept_event()
				_pick(i)
				return


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		_leave()
		return
	if not get_window().has_focus() and DisplayServer.get_name() != "headless" and "--fixed-fps" not in OS.get_cmdline_args():
		return
	_time += delta
	_age += delta
	if _phase == "swing":
		var state := _sample()
		if state.expired:
			_ring()
		elif state.ideal:
			_hint = "此刻可托，收腕保住水路。若任它撞钟，山道就能通行。"
	queue_redraw()


func _words(p: Vector2, width: float, line: String, size_px: int, tint: Color) -> void:
	draw_string_outline(_heading,p,line,HORIZONTAL_ALIGNMENT_CENTER,width,size_px,6,Color("#130f12c9"))
	draw_string(_heading,p,line,HORIZONTAL_ALIGNMENT_CENTER,width,size_px,tint)


func _treasure(i: int, pos: Vector2, span: float) -> void:
	draw_texture_rect_region(Props,Rect2(pos-Vector2.ONE*span/2,Vector2.ONE*span),Rect2(PROP_AT[i],Vector2(504,504)))


func _person(p: Vector2, frame: int, zoom: float, mirror: bool = false, tint: Color = Color.WHITE) -> void:
	draw_set_transform(p,0,Vector2(1,0.22))
	draw_circle(Vector2.ZERO,23*zoom,Color("#14131c81"))
	draw_set_transform(p.round(),0,Vector2(-zoom if mirror else zoom,zoom))
	draw_texture_rect_region(Actors,Rect2(-64,-76,128,80),Rect2((frame%8)*128,floori(frame/8.0)*80,128,80),tint)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	var dawn := _phase in ["quiet","rung","quiet_back","rung_back"]
	var tile: int = 3 if dawn else ["reed","wick","bell"].find(_place)
	draw_texture_rect_region(Art,FRAME,Rect2(2+836*(tile%2),2+470*(tile/2),831,465))
	var stride := smoothstep(0,0.92,_age)
	var pose := 2 if stride == 1.0 else 20+int(_age*8)%6
	match tile:
		0: _jetty(stride,pose)
		1: _lamps(stride,pose)
		2: _pavilion(stride,pose)
		3:
			if _phase.begins_with("quiet"):
				draw_set_transform(Vector2(965+440*smoothstep(0.0,6.0,_time),651+3*sin(_time*2)),0,Vector2.ONE*0.39)
				preload("res://world/night_boat.gd").draw_boat(self,Vector2.ZERO,_age)
				draw_set_transform(Vector2.ZERO)
	_dialogue()


func _jetty(stride: float,pose: int) -> void:
	People.elder(self,Vector2(418,739),false)
	_person(Vector2(653+185*stride,772),pose,3.12)
	if _phase != "reed_in":
		draw_set_transform(Vector2(1002,753),0,Vector2(1,0.2))
		draw_circle(Vector2.ZERO,58,Color("#271a17a7"))
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(969,627,66,126),Color("#25151a"))
		draw_rect(Rect2(972,632,60,118),Color("#6c3721"))
		draw_rect(Rect2(977,634,15,114),Color("#a15c32"))
		draw_rect(Rect2(996,646,8,78),Color("#4b241c"))
		draw_circle(Vector2(1002,629),7,Color("#573722"))
		for j: int in 10:
			draw_rect(Rect2(974+(j*23)%51,638+(j*33)%86,2,9+j%4*4),Color("#4d2319") if j%2 else Color("#b46b39"))
		draw_set_transform(Vector2(1002,626),0,Vector2(1,0.30))
		for radius: int in [34,31,23,20,13,10]:
			draw_circle(Vector2.ZERO,radius,Color("#492317") if radius==34 else Color("#ab6034") if radius%2 else Color("#cd874c"))
		draw_set_transform(Vector2.ZERO)
		for k: int in 3:
			var y := 671+k*9
			draw_line(Vector2(964,y+2),Vector2(1036,y),Color("#391d19"),10)
			draw_line(Vector2(964,y),Vector2(1036,y-2),Color("#e8ac59"),5)
		draw_line(Vector2(1022,684),Vector2(1920,745),Color("#38201b"),13)
		draw_line(Vector2(1022,682),Vector2(1920,743),Color("#e9af61"),6)
		_treasure(0,Vector2(1031,664),99)
		return
	var x := _reed()
	var spot := Vector2(960,681)
	var travel := spot + Vector2(x*273,11*sin(_time*5))
	var reach := 273.0*minf(1.0,0.43+_mistakes*0.2)
	draw_line(Vector2(422,643),Vector2(1919,758),Color("#432916"),13)
	draw_line(Vector2(422,640),Vector2(1919,755),Color("#d59b58"),6)
	var ready := absf(x)*273 <= reach
	draw_set_transform(spot,0.077,Vector2(1.0,75.0/reach))
	draw_circle(Vector2.ZERO,reach,Color("#ffe88626"))
	draw_arc(Vector2.ZERO,reach,0,TAU,64,Color("#26120edc"),9)
	draw_arc(Vector2.ZERO,reach,0,TAU,64,GREEN if ready else WARM,4)
	draw_set_transform(Vector2.ZERO)
	_treasure(0,travel,106)
	Ink.wash(self,Rect2(826,440,268,68),Color("#29190cdd"))
	_words(Vector2(822,484),276,"收绳  E" if ready else "等绳头靠近",30,GREEN if ready else WARM)



func _lamps(stride: float,pose: int) -> void:
	_person(Vector2(212+182*stride,760),pose,3.06)
	_person(Vector2(1500,739),19,2.31,true)
	# 三盏供灯都安在木案上。看烟线和火光辨风，不让灯座跟着摇动。
	draw_set_transform(Vector2(960,713),0,Vector2(1,0.056))
	draw_circle(Vector2.ZERO,461,Color("#26171d63"))
	draw_set_transform(Vector2.ZERO)
	for x: int in [553,1326]:
		draw_rect(Rect2(x,579,41,142),Color("#241417"))
		draw_rect(Rect2(x+4,613,30,101),Color("#653022"))
		draw_rect(Rect2(x+5,614,6,99),Color("#ad6031"))
		draw_rect(Rect2(x-4,697,49,14),Color("#351c18"))
		for j: int in 4:
			draw_rect(Rect2(x-4,617+5*j,48-j*3,4),Color("#381c1b") if j%2 else Color("#8f4b28"))
		draw_rect(Rect2(x,699,42,4),Color("#965131"))
	draw_rect(Rect2(537,562,846,55),Color("#241217"))
	draw_rect(Rect2(539,575,842,33),Color("#5f251d"))
	draw_rect(Rect2(539,576,842,5),Color("#b56937"))
	draw_rect(Rect2(531,559,858,15),Color("#27181a"))
	draw_rect(Rect2(533,558,854,9),Color("#c88648"))
	for j: int in 37:
		var x := 541 + (j * 119) % 764
		draw_rect(Rect2(x,583+(j*11)%22,12+j%4*17,2), Color("#783724") if j%3 else Color("#44191b"))
	for x: int in [568,790,1130,1352]:
		draw_rect(Rect2(x-7,582,14,17),Color("#32191b"))
		draw_rect(Rect2(x-5,584,10,11),Color("#98532c"))
		draw_rect(Rect2(x-4,585,6,4),Color("#edbc61"))
	for i: int in 3:
		var calm := i == 2
		var lit := _phase != "wick_in" and calm
		var lamp := Vector2(681+i*274,519)
		var fire := lamp+Vector2(-27,-19)
		var gust := 0.5+0.5*sin(_age*5.3+i*1.3)
		var alpha := 0.20 if calm else 0.04+0.13*gust
		for j: int in 4:
			draw_circle(fire, (93 if lit else 63)-j*11, Color(1,0.59,0.12,alpha*0.56))
		_treasure(1,lamp,103)
		if _pick_index == i and _phase == "wick_in":
			Ink.diamond(self,lamp+Vector2(0,71),12,Ink.CINNABAR,WARM,2)
		if not lit:
			var start := lamp+Vector2(-26,-31)
			var drift := 4.0 if calm else 55+19*gust
			for j: int in 9:
				var t := j/9.0
				var smoke := start+Vector2(drift*t+3*sin(t*6+_age*4)*t,-t*(67 if calm else 18))
				draw_rect(Rect2(smoke,Vector2(7,7)),Color(1,0.93,0.78,0.78-0.60*t))



func _pavilion(stride: float,pose: int) -> void:
	var sample := _sample()
	var live := _phase == "swing"
	var result := _phase in ["caught","struck"]
	var age := _time if result else -1.0
	var gap: float = _grip if result else (sample.gap if live else 240+60*cos(_age*2))
	var ahead := smoothstep(0.0,1.35,_time) if live else 0.0
	People.elder(self,Vector2(1615,738),true)
	Bell.draw(self,gap,age,_phase == "struck")
	if _phase == "caught":
		Bell.brace(self,Actors,gap,smoothstep(0.0,0.12,_time))
	else:
		var x := 275+229*stride
		if live:
			x = lerpf(x,973-gap,ahead)
			pose = 20+int(_time*8)%6
		elif result:
			x = 973-72*smoothstep(0,0.47,_time)
			pose = 39 if _time < 0.50 else 2
		_person(Vector2(x,760),pose,3.57,false,Color("#c3d4ee"))
	if _phase in ["swing","bell_warn"]:
		var cue: float = sample.cue if live else 0.0
		Ink.wash(self,Rect2(749,210,432,138),Color("#141522cd"))
		var start := Vector2(810,257)
		var end := Vector2(1110,257)
		draw_line(start,end,Color("#1a1922"),15)
		draw_line(end-Vector2(sample.high,0),end,WARM,9)
		draw_circle(end-Vector2(gap,0),12,GREEN if live and sample.ideal else PAPER)
		draw_line(Vector2(1110-gap,352),Vector2(1110-gap,373),Color("#f4ddb490"),2)
		if GameState.road_memories.has("wick") or GameState.road_memories.has("reed"):
			Ink.wash(self,Rect2(54,127,252,110),Color("#1a1714e8"))
		if GameState.road_memories.has("wick"):
			draw_circle(Vector2(116,182),32+16*cue,Color(1,0.59,0.16,0.09+0.14*cue))
			_treasure(1,Vector2(116,182),94)
		if GameState.road_memories.has("reed"):
			_treasure(0,Vector2(226 if GameState.road_memories.has("wick") else 173,182),92)
		if live:
			_words(Vector2(765,326),391,"可 托　E" if sample.ideal else "候 槌",39,GREEN if sample.ideal else WARM)


func _dialogue() -> void:
	Ink.wash(self,Rect2(32,39,421,79),Color("#151722d6"))
	_words(Vector2(36,92),414,NAMES[_place],33,PAPER)
	Ink.wash(self,Rect2(0,795,1920,300),Color("#151513f7"))
	Ink.rule(self,Vector2(92,807),1736)
	if _phase in ["quiet","rung","quiet_back","rung_back"]:
		_treasure(3 if GameState.ferry_choice == "rescue" else 2,Vector2(114,947),109)
	Ink.wash(self,Rect2(110,810,276,66),Ink.CINNABAR)
	_words(Vector2(112,858),270,_speech[0],34,PAPER)
	if not _hint.is_empty():
		_words(Vector2(389,857),989,_hint,25,WARM)
	if _age < 0.38:
		draw_rect(FRAME,Color(BLACK,0.83*(1.0-_age/0.38)))
