extends Control
## 不许鸣的钟。院中走访、灯谜、战棋和裁决共用一份案卷。
const Lineage := preload("res://systems/lineage.gd")
const STUDY_BUTTON := Rect2(425,960,374,65)
var _accepted := PackedStringArray()
const Case := preload("res://systems/wudang_case.gd")
const Paint := preload("res://world/wudang_paint.gd")
const Board := preload("res://world/plain_board.gd")
const Spar := Board
const Film := preload("res://world/bridge_film.gd")
const River := preload("res://world/wudang_river.gd")
const Cast := Paint.Cast
const Ink := Paint.Ink
const GATE := preload("res://world/wudang_gate.png")
const SOUNDS := {
	"salute":[preload("res://audio/team/salute.wav"),-10.5],
	"wick":[preload("res://audio/wudang32/wick.wav"),-10.0],
	"judge":[preload("res://audio/wudang32/judge.wav"),-7.0],
	"oar":[preload("res://audio/prologue/oar_stroke.wav"),-10.0],
	"sword":[preload("res://audio/prologue/sheathe.wav"),-9.0]}
const POINTS := {"monk":Vector2(1260,597),"assembly":Vector2(1006,604),"bridge":Vector2(835,892),"sleeve":Vector2(591,642),"oil":Vector2(1006,604),"rope":Vector2(1658,604),
	"noodle":Vector2(261,614),"scholar":Vector2(1371,778),"west":Vector2(261,614),
	"east":Vector2(1371,778),"return_sword":Vector2(591,642),"tower":Vector2(1658,604),"gu":Vector2(591,642)}
const TITLES := {"monk":"少林来使","assembly":"山门会武","bridge":"下山 · 石桥","sleeve":"顾守拙","oil":"知客 · 油账","rope":"西壁暗绳","noodle":"灶台","scholar":"落第书生",
	"west":"送走西巷人家","east":"送走东巷人家","return_sword":"解剑亭 · 交剑","tower":"登钟楼","gu":"顾守拙"}
const SPEAKERS := {"顾守拙":"gu","武当知客":"host","沈清尘":"hero","挑灯老汉":"elder",
	"少林来使":"monk","掌勺师兄":"cook","落第书生":"scholar"}
const DESIGN := Vector2(1920,1080)
const AREA := Rect2(97,593,1737,339)
const GUIDE := Rect2(1710,980,177,61)
var reading := false
var board: Board
var spar: Spar
var film: Film
var _calm := 0.0
var locked := false
var hero := Vector2(803,781)
var target := hero
var left := false
var walking := false
var elapsed := 0.0
var age := 0.0
var pending := ""
var line := ""
var lines := []
var after := ""
var decision := ""
var choice := 0
var _scene: Control
var _voice := -1
var _spots: Array = []
var _nearest := ""
var _bad := 0.0
var _read := 0.0
var _prepare := 0
const GUESTS := ["cook","scholar","pole","courier","gu_plain"]


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_scene = Control.new()
	_scene.size = DESIGN
	_scene.mouse_filter = MOUSE_FILTER_IGNORE
	_scene.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_scene)
	_scene.draw.connect(_paint)
	resized.connect(_fit)
	_fit()
	_update_spots()
	match GameState.wudang.stage:
		"entry":
			_talk([GameState.ferry_choice,GameState.chapter.identity,GameState.road_memories.get("bell","unknown"),"accuse","gu","empty"],"arrive")
		"choice": _talk([GameState.wudang.result,"dilemma","cost"],"decide")
		"ending": _ending()
		"lights": _talk(["lights"])
		"ready": hero = Vector2(1508,695)
	target = hero


func _fit() -> void:
	_scene.scale = Vector2.ONE * minf(size.x/DESIGN.x,size.y/DESIGN.y)
	_scene.position = (size-DESIGN*_scene.scale)*0.5


func set_input_locked(value: bool) -> void:
	locked = value
	if locked:
		reading = false
		target = hero
		pending = ""
		walking = false


func speaking() -> bool:
	return line != "" or decision != "" or film != null


func _exit_tree() -> void:
	BattleAudio.stop_cue(_voice)
	BattleAudio.reading(false)


func _sound(key: String) -> void:
	BattleAudio.stop_cue(_voice)
	_voice = BattleAudio.cue(SOUNDS[key][0],1.0,SOUNDS[key][1])


func _talk(ids: Array, next := "") -> void:
	target = hero
	pending = ""
	walking = false
	lines = ids.duplicate()
	after = next
	BattleAudio.reading(true)
	_next()
	EventBus.state_changed.emit()


func _words() -> Array:
	if line == "accepted":
		return Array(_accepted)
	if line.begins_with("team_"):
		return DataLoader.wudang.assembly[line.trim_prefix("team_")]
	return DataLoader.wudang.lines[line]


func _next() -> void:
	age = 0
	if not lines.is_empty():
		line = lines.pop_front()
		_read = 1.3 + str(_words()[1]).length()*0.096
		match line:
			"reveal":
				_read = 4.6
				_sound("oar")
			"accuse","publish": _sound("judge")
			"conceal": _sound("sword")
		return
	line = ""
	BattleAudio.reading(false)
	var effect := after
	after = ""
	match effect:
		"arrive","close": GameState.wudang_step(effect)
		"decide","scholar":
			decision = effect
			choice = 0
		"lights": _talk(["lights"])
		"assembly": _begin_spar()
		"close_side": EventBus.toast_requested.emit("第七碗素面　·　修为 +1")
	_update_spots()
	EventBus.state_changed.emit()


func _ending() -> void:
	var reward := "public_reward" if GameState.wudang.verdict == "publish" else "secret_reward"
	_talk([GameState.wudang.verdict,reward,"seal","teach","hook"],"close")


func _choose(i: int) -> void:
	if decision == "decide":
		GameState.wudang_step("publish" if i == 0 else "conceal")
		decision = ""
		if i == 1:
			_talk(["oath"])
		_update_spots()
		EventBus.state_changed.emit()
	elif decision == "scholar":
		var action := "truth" if i == 0 else "copy"
		decision = ""
		if GameState.wudang_step(action):
			_talk([action],"close_side")


func _update_spots() -> void:
	var state := GameState.wudang
	_spots = []
	match state.stage:
		"court":
			for key: String in Case.CLUES:
				if key not in state.clues:
					_spots.append(key)
		"move":
			for key: String in Case.HOMES:
				if key not in state.houses:
					_spots.append(key)
		"sword": _spots.append("return_sword")
		"ready": _spots.append("tower")
		"end":
			_spots = ["gu","tower","assembly","bridge"]
			if GameState.record_book.get("sect",{}).get("wins",0)>0:
				_spots.append("monk")
	if state.stage in ["court","ready","end"]:
		if state.noodle == "":
			_spots.append("noodle")
		elif state.noodle == "trace":
			_spots.append("scholar")


func _visit(key: String) -> void:
	pending = ""
	if key not in _spots:
		return
	left = POINTS[key].x < hero.x
	if key == "assembly":
		_talk(["team_"+str(GameState.wudang.verdict),"team_rule"],"assembly")
	elif key == "bridge":
		target = hero
		walking = false
		film = Film.new()
		film.size = DESIGN
		film.mouse_filter = MOUSE_FILTER_IGNORE
		_scene.add_child(film)
		film.finished.connect(_finish_film)
		film.begin()
		_scene.queue_redraw()
		EventBus.state_changed.emit()
	elif key == "tower":
		_begin_battle()
	elif key == "gu":
		var farewell := "stay" if GameState.wudang.verdict == "publish" else "leave"
		_talk(["gu_return" if Lineage.WUDANG in GameState.lineage.learned else farewell])
	elif key == "monk":
		_talk(["monk_return" if Lineage.SHAOLIN in GameState.lineage.learned else "monk_offer"])
	elif key == "scholar":
		_talk(["scholar"],"scholar")
	elif GameState.wudang_step(key):
		_update_spots()
		if GameState.wudang.stage == "ending":
			_ending()
		elif key in Case.HOMES:
			_talk(["escort_"+key])
		else:
			_talk([key],"lights" if GameState.wudang.stage == "lights" else "")


func _finish_film() -> void:
	film.queue_free()
	film = null
	_scene.queue_redraw()
	EventBus.state_changed.emit()


# 拜师只认当面点选或数字键。自动翻页、跳过和普通交谈不会替玩家学功。
func _offer() -> String:
	if GameState.wudang.stage != "end":
		return ""
	if line in ["stay","leave"] and Lineage.WUDANG not in GameState.lineage.learned:
		return Lineage.WUDANG
	if line=="monk_offer" and Lineage.SHAOLIN not in GameState.lineage.learned:
		return Lineage.SHAOLIN
	return ""


func _apprentice(id: String) -> void:
	var reply := GameState.study_art(id)
	if reply.is_empty():
		return
	_accepted = reply.split("　",true,1)
	_talk(["accepted"])


func _begin_spar() -> void:
	GameState.tower_active = true
	spar = Spar.new()
	spar.size = DESIGN
	spar.mouse_filter = MOUSE_FILTER_IGNORE
	_scene.add_child(spar)
	spar.finished.connect(_finish_spar)
	spar.begin("sect")
	BattleAudio.fighting(true)
	_scene.queue_redraw()


func _finish_spar(outcome: String) -> void:
	spar.hide()
	spar.queue_free()
	spar = null
	GameState.tower_active = false
	BattleAudio.fighting(false)
	if outcome in ["win","loss"]:
		_talk(["team_"+outcome,"team_send"])
	_scene.queue_redraw()
	EventBus.state_changed.emit()


func _begin_battle() -> void:
	if GameState.wudang.stage == "ready" and not GameState.save_slot("auto_tower").ok:
		EventBus.toast_requested.emit("战前存档失败，请检查磁盘后再试。")
		return
	target = hero
	walking = false
	GameState.tower_active = true
	board = Board.new()
	board.size = DESIGN
	board.mouse_filter = MOUSE_FILTER_IGNORE
	_scene.add_child(board)
	board.finished.connect(_finish_battle)
	board.begin("tower")
	BattleAudio.fighting(true)
	EventBus.state_changed.emit()
	_scene.queue_redraw()


func _finish_battle(outcome: String) -> void:
	if outcome == "win":
		outcome = "held" if board.battle.round_no <= 4 else "chased"
	else:
		outcome = "cancel"
	board.hide()
	board.queue_free()
	board = null
	BattleAudio.fighting(false)
	if outcome == "cancel" or GameState.wudang.stage == "end":
		GameState.tower_active = false
	else:
		GameState.wudang_step(outcome)
		_talk([outcome,"dilemma","cost"],"decide")
	_update_spots()
	EventBus.state_changed.emit()


func _lamp(index: int) -> void:
	var id := str(index+1)
	if not GameState.wudang_step(id):
		return
	if id not in Case.CROSSWIND:
		_bad = 2
		return
	_bad = 0
	_sound("wick")
	if GameState.wudang.stage == "ready":
		_update_spots()
		_talk(["reveal","raid"],"prepare")


func _process(dt: float) -> void:
	if locked or board or spar or film:
		return
	# 在入门交谈时逐帧备好后续人物，避免上楼、搬家和追信当帧才合成图集。
	if _prepare < GUESTS.size():
		Cast.prepare(GUESTS[_prepare])
		_prepare += 1
	elapsed += dt
	if line == "team_win" and age < 0.54 and age+dt >= 0.54:
		_sound("salute")
	age += dt
	_bad -= dt
	_calm += dt
	# 停步后的呼吸每秒更新三十次。走动、灯焰、转场与对白动作仍跟随显示帧。
	if walking or hero != target or speaking() or GameState.wudang.stage == "lights" or _calm >= 1.0/30.0:
		_calm = 0.0
		_scene.queue_redraw()
	if speaking():
		if line != "" and GameState.auto_read and (get_window().has_focus() or DisplayServer.get_name() == "headless"):
			_read -= dt
			if _read <= 0:
				_next()
		return
	if reading or GameState.wudang.stage == "lights":
		return
	var motion := Input.get_vector("move_left","move_right","move_up","move_down")
	if motion != Vector2.ZERO:
		pending = ""
		target = (hero+motion*470*dt).clamp(AREA.position,AREA.end)
	var before := hero
	hero = hero.move_toward(target,470*dt)
	walking = hero != before
	if before.x != hero.x:
		left = hero.x < before.x
	if pending != "" and hero.is_equal_approx(target):
		_visit(pending)
	_nearest = ""
	var best := 166.0
	for key: String in _spots:
		var distance := hero.distance_to(POINTS[key])
		if distance < best:
			best = distance
			_nearest = key


func _lamp_base(i: int) -> Vector2:
	return Vector2(364+i*298,636)


func _answer(i: int) -> Rect2:
	return Rect2(409+560*i,857,542,93)


func _unhandled_input(event: InputEvent) -> void:
	if locked or not event.is_pressed() or event.is_echo():
		return
	if spar or board:
		return
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if not click and not event is InputEventKey:
		return
	var code: int = 0 if click else (event.keycode if event.keycode else event.physical_keycode)
	if code in [KEY_M,KEY_F11]:
		return
	var pos: Vector2 = _scene.get_global_transform_with_canvas().affine_inverse()*event.position if click else Vector2.ZERO
	if film:
		film.handle(code,click,pos)
	elif decision != "":
		if click:
			for i in 2:
				if _answer(i).has_point(pos):
					_choose(i)
					break
		elif code in [KEY_1,KEY_2]:
			_choose(code-KEY_1)
		elif code in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]:
			choice = 1-choice
		elif code in [KEY_ENTER,KEY_E,KEY_SPACE]:
			_choose(choice)
	elif line != "":
		var offer := _offer()
		if not offer.is_empty() and (code==KEY_1 or (click and STUDY_BUTTON.has_point(pos))):
			_apprentice(offer)
		elif code == KEY_C:
			GameState.auto_read = not GameState.auto_read
		elif click or code in [KEY_ENTER,KEY_E,KEY_SPACE,KEY_F]:
			_next()
	elif code == KEY_F1 or (click and GUIDE.has_point(pos)):
		reading = not reading
		if reading:
			walking = false
			target = hero
			pending = ""
	elif reading:
		if code == KEY_ESCAPE or click:
			reading = false
	elif GameState.wudang.stage == "lights":
		if code >= KEY_1 and code <= KEY_5:
			_lamp(code-KEY_1)
		elif click:
			for i in 5:
				if Rect2(_lamp_base(i)-Vector2(120,285),Vector2(240,380)).has_point(pos):
					_lamp(i)
					break
		else:
			return
	elif click:
		pending = ""
		target = pos.clamp(AREA.position,AREA.end)
		for key: String in _spots:
			var p: Vector2 = POINTS[key]
			if Rect2(p-Vector2(117,234),Vector2(234,277)).has_point(pos):
				if hero.distance_to(p) <= 166:
					_visit(key)
				else:
					pending = key
					target = p+Vector2(-108 if hero.x < p.x else 108,43)
				break
	elif code in [KEY_E,KEY_ENTER,KEY_SPACE]:
		if _nearest != "":
			_visit(_nearest)
		else:
			EventBus.toast_requested.emit("可点选院内金色菱记，或走近按 E。")
	else:
		return
	get_viewport().set_input_as_handled()


func _paint() -> void:
	if board or spar or film:
		return
	if line.begins_with("team_"):
		_meeting()
	elif line == "reveal":
		River.draw(_scene,age)
	elif line in ["raid","lights","held","chased"] or (GameState.wudang.stage == "lights" and line == ""):
		_lamps()
	else:
		_court()
	if line != "":
		_dialogue()
	elif decision != "":
		Ink.wash(_scene,Rect2(211,703,1498,317),Paint.DARK)
		var trial := decision == "decide"
		Ink.write(_scene,Vector2(240,804),"账一开，山下的名字便都见了光。" if trial else "那封报喜的信，写还是不写？",35,Ink.SILK,1440)
		var options := ["迁户亮账，顾道长留山，封后山","守密交剑，顾道长下山，留暗道"] if trial else ["陪他回家，说句实话","一同抄经，凑足路费"]
		for i in 2:
			Paint.action(_scene,_answer(i),str(i+1)+"   "+options[i],choice == i)
	else:
		_guide()


func _guide() -> void:
	Paint.guide_tab(_scene,GUIDE,reading,"指引")
	if not reading:
		return
	var s := GameState.wudang
	var tips := ["点菱记走访，或用 WASD 行走、E 交谈。","J 查案卷和线索，K 看武学，G 开舆图。"]
	match s.stage:
		"court":
			tips[1] = "三份物证不分先后，查过的线索可按 J 回看。"
		"lights":
			tips = ["看灯焰和穗子，找出与风向相反的两盏。","点灯或按 1 至 5 熄灯，选错会重新点亮。"]
		"ready":
			tips = ["K 选两式上阵，四回合内取胜，钟就不会响。","点东边石阶登楼。钟若响了，还有机会截信。"]
		"move":
			tips[1] = "去灶台和东巷送走两户人家，再开油账。"
		"sword":
			tips[1] = "去解剑亭还剑。"
		"end":
			tips = ["与知客会武，或沿石桥下山。","按 G 开舆图，沿雁回渡往东去洛阳。" if s.verdict == "publish" else "按 G 开舆图，循后山双灯往西去听钟岭。"]
	Ink.wash(_scene,Rect2(1156,820,742,146),Paint.DARK)
	for i in tips.size():
		Ink.write(_scene,Vector2(1201,881+i*50),tips[i],26,Ink.SILK,-1,true)


func _meeting() -> void:
	_scene.draw_texture_rect(GATE,Rect2(Vector2.ZERO,DESIGN),false)
	var k := smoothstep(0.04,1.08,age)
	var opening := line in ["team_publish","team_conceal"]
	var loss := line == "team_loss"
	var bow := line == "team_win"
	var leave := line == "team_send"
	var h := Vector2(729,719)
	var host := Vector2(526+115*k if opening else 641,628)
	if loss:
		host = host.lerp(Vector2(1469,633),k)-Vector2(0,67*sin(k*PI))
	Paint.actor(_scene,"host",host,elapsed,loss and k>0.61,"walk" if (loss or opening) and k < 1 else "block",2.5)
	if not leave:
		var rise := 9*sin(PI*smoothstep(0.5,1.5,age)) if bow else 0.0
		for i in 3:
			var foot := [Vector2(1360,600),Vector2(1204,681),Vector2(1032,738)][i] as Vector2
			foot.y += rise
			if bow and age < 0.54:
				foot.y -= (1.0-smoothstep(0.34,0.54,age))*10
			var swing := line=="team_rule" and i==2 and age>0.3 and age<0.96
			Paint.actor(_scene,"chief_monk" if i==1 else "staff_monk",foot,elapsed,true,"attack" if swing else "block",2.38)
	else:
		h.x += 87*k
		_scene.draw_rect(Rect2(h+Vector2(8,-107+22*k),Vector2(28,31-26*k)),Ink.SILK)
	Paint.actor(_scene,"hero",h,elapsed,false,"walk" if leave and k < 1 else "block",2.53)


func _gu() -> String:
	return "gu_plain" if GameState.wudang.verdict == "conceal" and GameState.wudang.stage in ["ending","end"] else "gu"


func _court() -> void:
	_scene.draw_texture_rect(GATE,Rect2(Vector2.ZERO,DESIGN),false)
	var t := elapsed
	var s := GameState.wudang
	var beat := smoothstep(0,0.85,age)
	var guest := line in ["rescue","ledger","hidden","guarantor","quiet","rung","unknown"]
	var audience: bool = s.stage == "entry"
	var student: bool = s.noodle == "trace" or line in ["copy","truth"]
	var cook: bool = "west" not in s.houses or line == "escort_west"
	var departure := smoothstep(1.3,3.3,age)
	if cook:
		var leaving := line == "escort_west"
		var chef: Vector2 = POINTS.noodle + Vector2(-350*departure if leaving else 0,0)
		Paint.actor(_scene,"elder" if guest else "cook",chef,t,leaving,"walk" if leaving and age>1.3 else ("block" if guest else "idle"))
	var offset := 130*(1-beat) if line == "accuse" else 0.0
	var host: Vector2 = POINTS.oil + Vector2(offset,0)
	var standing: bool = line in ["public_reward","seal","teach","hook"] and s.verdict == "publish"
	var cover := smoothstep(0.12,1.24,age) if line == "public_reward" else 1.0
	if standing:
		host = host.lerp(hero+Vector2(-133 if hero.x > 900 else 133,-69),cover)
	var moving: bool = offset > 0 or (standing and cover < 1.0)
	Paint.actor(_scene,"host",host,t,not standing or host.x < hero.x,"walk" if moving else ("attack" if line == "accuse" else "idle"))
	if "monk" in _spots:
		Paint.actor(_scene,"chief_monk",POINTS.monk,t,hero.x<POINTS.monk.x,"block" if line in ["monk_return","monk_offer"] or (line=="accepted" and _accepted[0]=="少林来使") else "idle",2.38)
	if audience or line in ["dilemma","seal"]:
		var travel := 278*(1-beat) if line == "empty" else (0.0 if line == "seal" else 278.0)
		Paint.actor(_scene,"monk",Vector2(1221+travel,633),t,true,"walk" if line == "empty" and travel > 0 else "block")
	if not cook and (s.noodle == "" or line == "noodle"):
		# 掌勺人临走留了字条，迁户线仍能在灶边接起支线。
		_scene.draw_rect(Rect2(231,438,46,67),Ink.SILK)
		for x in [240,250,260]:
			_scene.draw_dashed_line(Vector2(x,446),Vector2(x,488),Ink.BLACK,3,6)
		_scene.draw_rect(Rect2(238,481,12,12),Ink.CINNABAR)
	if "rope" in _spots:
		_scene.draw_line(Vector2(1660,365),Vector2(1650,577),Color("#513422"),8)
		_scene.draw_line(Vector2(1660,365),Vector2(1650,577),Color("#cea36a"),3)
		_scene.draw_circle(Vector2(1650,578),10,Color("#8c4931"))
	var gu := POINTS.sleeve as Vector2
	if line in ["teach","hook","leave"] and s.stage != "end":
		gu = gu.lerp(Vector2(764,631),beat if line == "teach" else 1.0)
	var showing := line in ["sleeve","gu","teach","leave","gu_return"] or (line=="accepted" and _accepted[0]=="顾守拙")
	Paint.actor(_scene,_gu(),gu,t,false,"block" if showing else "idle")
	if (student and s.stage != "move") or (s.stage == "move" and "east" not in s.houses) or line == "escort_east":
		var leaving := line == "escort_east"
		var at: Vector2 = POINTS.scholar+Vector2(670,-100)*departure if leaving else POINTS.scholar
		Paint.actor(_scene,"scholar",at,t,not leaving,"walk" if leaving and age>1.3 else ("block" if student else "idle"))
	var p := hero
	var pose := "walk" if walking else "idle"
	if walking and absf(target.y-hero.y) > absf(target.x-hero.x):
		pose = "climb" if target.y < hero.y else "descend"
	if audience:
		var a := Vector2(374,755) if GameState.ferry_choice == "rescue" else Vector2(1512,785)
		var b := Vector2(710,759) if GameState.ferry_choice == "rescue" else Vector2(1133,750)
		if line in ["rescue","ledger","hidden","guarantor"]:
			p = a.lerp(b,beat) if line == GameState.ferry_choice else b.lerp(hero,beat)
			pose = "walk" if beat < 1 else "idle"
	elif line == "accepted":
		pose = "block"
		p.y += 8.0*sin(PI*beat)
	elif line in ["teach","conceal","rope","oil"]:
		pose = "block"
	Paint.actor(_scene,"hero",p,t,(p.x > 950 if audience else left) if speaking() else left,pose,2.53)
	if line == "conceal" or (s.verdict == "conceal" and s.stage in ["ending","end"]):
		var progress := smoothstep(0.08,0.93,age) if line == "conceal" else 1.0
		var grip := (hero+Vector2(-41,-73)).lerp(Vector2(489,423),progress)
		_scene.draw_set_transform(grip,lerpf(-0.49,0.0,progress))
		_scene.draw_line(Vector2.ZERO,Vector2(138,0),Ink.BLACK,10)
		_scene.draw_line(Vector2.ZERO,Vector2(138,0),Color("#783024"),5)
		_scene.draw_line(Vector2(30,-13),Vector2(30,13),Ink.GOLD,6)
		_scene.draw_line(Vector2(129,0),Vector2(136,0),Ink.GOLD,6)
		_scene.draw_set_transform(Vector2.ZERO)
	if line == "secret_reward" or (s.verdict == "conceal" and s.stage == "end"):
		Cast.lamp(_scene,Vector2(1550,578),t,false,line == "secret_reward" and age < 0.25,0.79)
		Cast.lamp(_scene,Vector2(1761,505),t,false,line == "secret_reward" and age < 1.05,0.79)
	if speaking():
		return
	for key: String in _spots:
		var at: Vector2 = POINTS[key]
		var focus := key == _nearest or _scene.get_local_mouse_position().distance_to(at-Vector2(0,99)) < 113
		var pulse := sin(t*2.7)*3.5
		Ink.diamond(_scene,at-Vector2(0,167+pulse),11 if focus else 8,Ink.CINNABAR,Ink.GOLD,2.5)
		var label: String = TITLES[key]
		if key == "noodle" and not cook:
			label = "灶边留书"
		if key == "tower" and s.stage == "end":
			label = "钟楼试招"
		Ink.write(_scene,at-Vector2(140,193),("E   " if key == _nearest else "")+label,27 if focus else 24,Ink.GOLD if focus else Ink.SILK,280,true,6)
	if walking and pending != "":
		Ink.diamond(_scene,target,10,Ink.CINNABAR,Ink.GOLD)


func _lamps() -> void:
	Paint.night(_scene)
	var finding := line == ""
	var show_attack := line == "raid"
	var t := elapsed
	if finding:
		Ink.wash(_scene,Rect2(730,229,460,77),Color("#0e1623cb"))
		Ink.write(_scene,Vector2(760,278),"东风过栏",26,Ink.GOLD,164)
		for i in 3:
			var drift := fposmod(t*0.8+i/3.0,1.0)
			var point := Vector2(1095-160*drift,268)
			var shade := Color(Ink.GOLD,sin(PI*drift))
			_scene.draw_line(point,point+Vector2(41,0),shade,3)
			_scene.draw_polyline(PackedVector2Array([point+Vector2(13,-9),point,point+Vector2(13,9)]),shade,3,true)
	for i in 5:
		var base := _lamp_base(i)
		var id := str(i+1)
		var dark: bool = id in GameState.wudang.out
		Cast.lamp(_scene,base,t+i*0.42,id in Case.CROSSWIND,dark,1.9)
		if finding:
			Ink.diamond(_scene,base+Vector2(0,61),31,Ink.BLACK if dark else Ink.CINNABAR,Ink.GOLD)
			Ink.write(_scene,base+Vector2(-42,70),"灭" if dark else id,25,Ink.SILK,84)
	if show_attack:
		Paint.actor(_scene,"pole",Vector2(1954-448*smoothstep(0,1.0,age),738),t,true,"walk" if age<1.0 else "attack",2.8)
	Paint.actor(_scene,"hero",Vector2(807,810),t,false,"block" if show_attack else "idle",2.6)
	Paint.actor(_scene,"gu",Vector2(1111,810),t,not show_attack,"block",2.6)
	if finding and _bad > 0:
		Ink.write(_scene,Vector2(530,908),"顺风灯又亮了。",27,Ink.GOLD,860,true,5)


func _dialogue() -> void:
	var words := _words()
	var id: String = SPEAKERS[words[0]]
	var speaker: String = "掌勺师兄的留书" if line == "noodle" and "west" in GameState.wudang.houses else words[0]
	if id == "gu":
		id = _gu()
	var y := 812.0+11*(1-smoothstep(0,0.17,age))
	Ink.wash(_scene,Rect2(67,y-20,1786,259),Paint.DARK)
	Ink.rule(_scene,Vector2(182,y+5),1435)
	Paint.actor(_scene,id,Vector2(271,y+205),elapsed,false,"block" if line in ["teach","sleeve"] else "idle",3.65)
	Ink.write(_scene,Vector2(424,y+64),speaker,37,Ink.GOLD)
	Ink.write(_scene,Vector2(424,y+128),words[1],34,Ink.SILK,-1,true)
	var offer := _offer()
	if not offer.is_empty():
		Paint.action(_scene,STUDY_BUTTON,"1　拜师 · "+("太极拳" if offer==Lineage.WUDANG else "罗汉拳"),true,27)
	elif line=="accepted":
		Ink.write(_scene,Vector2(425,y+192),"习得"+("太极拳" if id in ["gu","gu_plain"] else "罗汉拳")+"　·　可在武学页装入",25,Ink.GOLD,-1,true)
	var command := "C  停止连读" if GameState.auto_read else "C  连读"
	Ink.write(_scene,Vector2(1258,y+193),command+"      E  继续     ◆",24,Ink.GOLD,465,true)
