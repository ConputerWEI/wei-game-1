extends Control
## 棋盘是规则状态的投影，所有招式从同一个接触时刻发声。只在表现结束后交出操作权。
signal finished(outcome: String)
const Props := preload("res://world/tower_props.gd")
const Battle := preload("res://systems/wudang_battle.gd")
const Paint := preload("res://world/wudang_paint.gd")
const Ink := Paint.Ink
const GOLD := Paint.GOLD
const SILK := Paint.SILK
const JADE := Paint.JADE
const RED := Paint.RED
const GUIDE := Rect2(930,37,164,57)
const SIZE := Vector2(215,142)
const START := Vector2(207,333)
const SOUNDS := {
	"palm":[preload("res://audio/combat/palm_hit.wav"),-7.0],
	"blade":[preload("res://audio/combat/blade_hit_a.wav"),-8.0],
	"guard":[preload("res://audio/wudang32/sleeve.wav"),-9.0],
	"pole":[preload("res://audio/wudang32/pole.wav"),-5.5],
	"bird":[preload("res://audio/wudang32/wings.wav"),-7.0],
	"bell":[preload("res://audio/prologue/bell.wav"),-8.0],
	"break":[preload("res://audio/combat/guard_break.wav"),-8.0]}
var model: Battle
var clock := 0.0
var ring := -1.0
var reading := false
var _inspect_next := false
var _strip: Control
var _strip_key := -1
var auto := false
var delay := 0.0
var elapsed := 0.0
var duration := 0.0
var turn := {}
var path := []
var selected := 0
var paths: Dictionary
var cursor: Vector2i
var _voices: Array[int] = []
var _during := -2
var _hint := ""
var _ttl := 0.0
var _old_foe := {}
var _old_wave := 0
var _old_left := 0
var _old_hero := {}
var _flight := -1.0
var _moved := false


func _cue(key: String) -> void:
	if _voices.size() == 8:
		_voices.pop_front()
	_voices.append(BattleAudio.cue(SOUNDS[key][0],1.0,SOUNDS[key][1]))


func _stop() -> void:
	for voice in _voices:
		BattleAudio.stop_cue(voice)
	_voices.clear()


func _exit_tree() -> void:
	_stop()


func begin() -> void:
	_stop()
	if not _strip:
		_strip = Control.new()
		_strip.size = size
		_strip.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_strip)
		_strip.draw.connect(_bar)
	_strip.show()
	_strip_key = -1
	_inspect_next = false
	reading = false
	auto = false
	ring = -1
	_flight = -1
	_moved = false
	delay = 0.4
	duration = 0
	path = []
	turn = {}
	_during = -2
	_ttl = 0
	model = Battle.new()
	var equipped := []
	for id: String in GameState.equipped_arts:
		var art: Dictionary = DataLoader.martial_arts[id].duplicate()
		art.rank = GameState.study_rank(id)
		equipped.append(art)
	model.begin(DataLoader.wudang.battle,GameState.combat_bonuses(),equipped,{
		"escort":GameState.wudang.verdict == "publish",
		"rescue":GameState.ferry_choice == "rescue","hidden":GameState.chapter.identity == "hidden",
		"bell":GameState.road_memories.get("bell",""),"learned":"skill_banxiangzhong" in GameState.learned_skills})
	_refresh()


func _refresh() -> void:
	paths = model.walk_paths()
	cursor = model.hero.cell
	selected = 0


func _process(dt: float) -> void:
	_update_strip()
	if reading:
		queue_redraw()
		return
	clock += dt
	_ttl -= dt
	if _flight >= 0:
		_flight += dt
	if ring >= 0:
		ring += dt
	queue_redraw()
	if duration > 0:
		var before := elapsed
		elapsed += dt
		if not turn.is_empty():
			if before < 0.19 and elapsed >= 0.19 and not turn.hit.is_empty():
				_cue("break" if turn.hit.breaks else ("palm" if turn.event == "skill_koumen" else "blade"))
			if before < 0.43 and elapsed >= 0.43:
				if turn.event == "guard":
					_cue("guard")
				elif turn.advance and not turn.chase:
					_cue("pole")
				elif turn.counter > 0:
					_cue("palm")
			if before < 0.65 and elapsed >= 0.65:
				if turn.bell:
					ring = 0.0
					_cue("bell")
				elif model.chase and model.result == "lost":
					_flight = 0.0
					_cue("bird")
		if elapsed < duration:
			return
		var walked := not path.is_empty()
		duration = 0
		path = []
		turn = {}
		if not walked:
			_moved = false
			_refresh()
		if _during != -2:
			var move := _during
			_during = -2
			_strike(move)
			return
		delay = 0.36
		if _inspect_next and model.result == "":
			reading = true
			_inspect_next = false
			return
	if not auto or model.result != "":
		return
	delay -= dt
	if delay <= 0:
		var choice := model.choose()
		_play(choice.cell,choice.index)


func _walk(tile: Vector2i) -> bool:
	var start: Vector2i = model.hero.cell
	var route := model.move(tile)
	if route.is_empty():
		return false
	_moved = true
	path = [start] + route
	duration = route.size()*0.135
	elapsed = 0
	paths = model.walk_paths()
	cursor = tile
	return true


func _play(tile: Vector2i, index: int) -> void:
	if tile != model.hero.cell and _walk(tile):
		_during = index
	else:
		_strike(index)


func _strike(index: int) -> void:
	_old_foe = model.foe.duplicate()
	_old_wave = model.wave
	_old_left = model.left
	_old_hero = model.hero.duplicate()
	turn = model.act(index)
	if turn.is_empty():
		_hint = "走到相邻格出招，步数不足可空格待机"
		if index == 3:
			_hint = "半响钟只可贴身挡杆，每战一次" if model.perks.learned else "守钟之后，可向顾守拙习得半响钟"
		_ttl = 1.8
		return
	_ttl = 0
	duration = 1.55 if turn.bell or (turn.chase and model.result == "lost") else (1.04 if turn.advance else 0.89)
	elapsed = 0


func _attack() -> void:
	var at: Vector2i = model.hero.cell if _moved else cursor
	if not _moved and model.preview(selected,at).is_empty():
		var best := -1
		for tile: Vector2i in paths:
			var hit := model.preview(selected,tile)
			if hit.is_empty():
				continue
			var score: int = int(hit.stops)*200 + int(hit.damage) - paths[tile].size()*3
			if score > best:
				at = tile
				best = score
	_play(at if not model.preview(selected,at).is_empty() else model.hero.cell,selected)


func _slot(i: int) -> Rect2:
	return Rect2(80+i*251,946,239,82)


func _point(tile: Vector2i) -> Vector2:
	return START + (Vector2(tile)+Vector2(0.5,0.78))*SIZE


func _tile(pos: Vector2) -> Vector2i:
	return Vector2i(((pos-START)/SIZE).floor())


func handle(code: int, click: bool, pos: Vector2) -> void:
	# 只在一手动作结束后翻页。查看时停住托管倒计时，收页的点击不落到棋盘上。
	if model.result == "" and (code == KEY_F1 or (click and GUIDE.has_point(pos))):
		if duration > 0:
			_inspect_next = not _inspect_next
		else:
			reading = not reading
		return
	if reading:
		if code == KEY_ESCAPE or click:
			reading = false
		return
	if code == KEY_R or (click and _slot(6).has_point(pos)):
		auto = not auto
		if not auto:
			_during = -2
		return
	if duration > 0:
		return
	if model.result != "":
		var lose := model.result == "lost"
		if lose and (code == KEY_ESCAPE or (click and Rect2(974,589,312,76).has_point(pos))):
			finished.emit("cancel")
		elif code in [KEY_E,KEY_ENTER,KEY_SPACE] or (click and Rect2(632 if lose else 804,589,312,76).has_point(pos)):
			if lose:
				begin()
			else:
				finished.emit(model.result)
		return
	if auto:
		return
	if click:
		for i in 6:
			if _slot(i).has_point(pos):
				code = [KEY_1,KEY_2,KEY_3,KEY_4,KEY_E,KEY_SPACE][i]
				break
		var tile := _tile(pos)
		if tile == model.foe.cell:
			_attack()
			return
		if tile in paths:
			_walk(tile)
			return
	match code:
		KEY_1,KEY_2,KEY_3: selected = code-KEY_1
		KEY_4: _strike(3)
		KEY_E,KEY_ENTER: _attack()
		KEY_SPACE: _strike(-1)
		KEY_A,KEY_LEFT: _walk(model.hero.cell+Vector2i.LEFT)
		KEY_D,KEY_RIGHT: _walk(model.hero.cell+Vector2i.RIGHT)
		KEY_W,KEY_UP: _walk(model.hero.cell+Vector2i.UP)
		KEY_S,KEY_DOWN: _walk(model.hero.cell+Vector2i.DOWN)


func _draw() -> void:
	if not model:
		return
	Paint.night(self,0.0 if ring >= 0 else 85.0*model.left,ring)
	var wave := model.wave if turn.is_empty() else _old_wave
	var enemy: Dictionary = _old_foe if not turn.is_empty() else model.foe
	var pursuit: bool = turn.chase if not turn.is_empty() else model.chase
	var mouse := _tile(get_local_mouse_position())
	cursor = mouse if mouse in paths and duration == 0 else model.hero.cell
	for y in 4:
		for x in 7:
			var tile := Vector2i(x,y)
			var r := Rect2(START+Vector2(tile)*SIZE,SIZE).grow(-4)
			var lane: bool = y == enemy.cell.y and x >= enemy.cell.x
			draw_rect(r,Color("#be482a70") if lane else (Color("#46878160") if tile in paths else Color("#14111c55")))
			draw_rect(r,GOLD if tile == cursor else Color("#f2d59965"),false,3 if tile == cursor else 1.5)
			if lane and x > enemy.cell.x and x < 6:
				var mid := r.get_center()
				draw_polyline(PackedVector2Array([mid+Vector2(-19,-15),mid+Vector2(10,0),mid+Vector2(-19,15)]),RED,4,true)
	var base := _point(Vector2i(6,enemy.cell.y))
	Props.objective(self,base,_flight if _flight >= 0 else clock,pursuit,wave == 2,_flight >= 0)
	var h := _point(model.hero.cell)
	var e := _point(enemy.cell)
	var pose := "idle"
	var enemy_pose := "block" if enemy.guard else "idle"
	if not path.is_empty():
		var step := minf(path.size()-1.001,(path.size()-1)*elapsed/duration)
		h = _point(path[int(step)]).lerp(_point(path[int(step)+1]),fmod(step,1))
		pose = "walk"
	elif not turn.is_empty():
		h = _point(turn.hero)
		if turn.event == "guard":
			pose = "block"
		elif not turn.hit.is_empty() and elapsed < 0.40:
			h += h.direction_to(e)*sin(elapsed*PI/0.4)*66
			match turn.event:
				"skill_koumen": pose = "palm" if elapsed > 0.09 else "block"
				"skill_guifan": pose = "slash" if elapsed < 0.18 else "cut"
				_: pose = "slash" if elapsed > 0.21 else "attack"
		if elapsed >= 0.19:
			e = e.lerp(_point(turn.to),smoothstep(0.19,0.4,elapsed))
			if not turn.hit.is_empty() and elapsed < 0.43:
				enemy_pose = "hurt"
				e += h.direction_to(e)*19*sin((elapsed-0.19)*13)
			if turn.advance and elapsed > 0.44:
				enemy_pose = "hurt"
				e += Vector2(145,23)*smoothstep(0.44,0.8,elapsed)
				if not pursuit:
					enemy_pose = "disarmed"
					Props.falling_pole(self,_point(turn.to),smoothstep(0.44,0.90,elapsed))
			elif turn.counter and elapsed > 0.36 and elapsed < 0.65:
				enemy_pose = "attack"
				e += e.direction_to(h)*sin((elapsed-0.36)*PI/0.29)*68
				if turn.event != "guard":
					pose = "hurt"
			elif pursuit and not turn.advance and elapsed > 0.46:
				enemy_pose = "walk"
				e = e.lerp(_point(model.foe.cell),smoothstep(0.46,0.84,elapsed))
	var backward := h.x > e.x
	if not path.is_empty():
		var a := mini(path.size()-2,int(elapsed/0.135))
		var dir: Vector2i = path[a+1]-path[a]
		backward = dir.x < 0
		if dir.y != 0:
			pose = "climb" if dir.y < 0 else "descend"
	Paint.actor(self,"hero",h,clock,backward,pose,2.65)
	Paint.actor(self,"courier" if pursuit else "pole",e,clock,e.x > h.x,enemy_pose,2.58)
	if not turn.is_empty():
		_contact(e,h)
		if turn.advance and not pursuit and elapsed >= 0.59 and model.result == "":
			var start := _point(model.foe.cell)+Vector2(373,0)*(1.0-smoothstep(0.59,1.04,elapsed))
			Paint.actor(self,"pole",start,clock,true,"walk",2.58)
		if turn.bell:
			draw_rect(Rect2(0,0,1920,1080),Color("#090d14",smoothstep(0.96,1.55,elapsed)))

	elif not pursuit:
		var front := e+Vector2(enemy.facing)*Vector2(85,62)-Vector2(0,15)
		Ink.diamond(self,front,10,RED,GOLD)
		Ink.write(self,front-Vector2(24,16),"正",21,SILK,48,true,5)
	_header(enemy,pursuit)
	if duration == 0 and model.result != "":
		_strip.hide()
		_verdict()


func _contact(e: Vector2, h: Vector2) -> void:
	var t := elapsed-0.19
	if t >= 0 and not turn.hit.is_empty():
		var center := e-Vector2(0,79)
		if t < 0.28:
			var k := t/0.28
			for i in 10:
				var ray := Vector2.RIGHT.rotated(i*TAU/10+0.1)
				draw_line(center+ray*(18+k*80),center+ray*(64+k*49),Color(GOLD,1-k),5*(1-k))
			draw_arc(center,45+60*k,-1.4,2.2,22,Color(SILK,1-k),7,true)
		Ink.write(self,center-Vector2(86,94+48*t),"−%d" % turn.hit.damage,43,RED,172,false,6)
	if turn.counter and elapsed > 0.43:
		Ink.write(self,h-Vector2(80,119+43*elapsed),"−%d" % turn.counter,38,JADE if turn.event == "guard" else RED,160,false,6)


func _header(enemy: Dictionary, pursuit: bool) -> void:
	var current := model.wave if turn.is_empty() else _old_wave
	var hands := model.left if turn.is_empty() else _old_left
	var foe_hp := int(enemy.hp)
	var foe_po := int(enemy.posture)
	var hero := model.hero if turn.is_empty() or elapsed >= 0.43 else _old_hero
	if not turn.is_empty() and not turn.hit.is_empty() and elapsed >= 0.19:
		foe_hp = turn.hit.hp
		foe_po = turn.hit.posture
	Ink.wash(self,Rect2(15,15,1180,253),Paint.DARK)
	Ink.write(self,Vector2(73,80),"截住放鸽人" if pursuit else "武 当   ·   守 钟    %d / 3" % (current+1),40,GOLD)
	Ink.write(self,Vector2(617,77),"余 %d 手     可走 %d 格" % [hands,model.steps],31,SILK)
	if model.result == "":
		Paint.guide_tab(self,GUIDE,reading,"稍候" if _inspect_next else "拆招")
	if reading:
		_guide(current,pursuit)
		return
	var hint: String = "信使正奔向鸽笼" if pursuit else [
		"直杆   ·   逼离红线或缴杆",
		"卸力   ·   持杆人正面有守势" if enemy.guard else "守势已破   ·   趁势缴杆",
		"双索   ·   破架或击倒"][current]
	Ink.write(self,Vector2(74,137),hint,27,SILK,-1,true)
	var status := "沈清尘   气血 %d    架 %d" % [hero.hp,hero.posture]
	Ink.write(self,Vector2(74,207),status,28,JADE)
	Ink.write(self,Vector2(570,207),"%s   气血 %d    架 %d" % ["信使" if pursuit else "持杆人",foe_hp,foe_po],28,RED)
	_meter(73,hero.hp,model.max_hp,hero.posture,model.max_posture,JADE)
	_meter(570,foe_hp,42 if pursuit else model.rules.hp,foe_po,(36 if pursuit else int(model.rules.posture)) - (0 if model.perks.rescue else 7),RED)
	var info := ""
	if auto:
		info = "自动迎敌中"
	var hit := model.preview(selected,cursor)
	if not hit.is_empty() and not auto and duration == 0:
		var outcome := "可截住" if hit.stops else "余架 %d" % hit.posture
		if not pursuit and current == 2:
			outcome = "可断索" if hit.stops else "余架 %d · 未断索" % hit.posture
		var note: String = hit.note
		if note.begins_with("副索未断"):
			note = "拨雨"
		elif note.contains("压至 8"):
			note = "叩门 · 缴杆须余架不超 8"
		elif note == "":
			note = model.arts[selected].name
		info = "%s     损血 %d    削架 %d    %s" % [note,hit.damage,hit.posture_loss,outcome]
	if _ttl > 0:
		info = _hint
	if not turn.is_empty():
		info = "钟响了！追上放鸽人" if turn.bell and elapsed >= 0.65 else turn.note + ("   ·   架势破，少走两格" if turn.stagger else "")
	if info != "":
		Ink.write(self,Vector2(80,303),info,28,GOLD,-1,true,5)


func _tactic(current: int, pursuit: bool) -> String:
	if pursuit:
		return "堵住去鸽笼的路，趁信使停步时破架或击倒。"
	var equipped := [model.arts[1].id,model.arts[2].id]
	if current == 2:
		var solution := "用叩门削架。" if "skill_koumen" in equipped else "绕到侧背用归帆追伤。"
		return "有副索牵着，推开也没用。"+solution+"破架或击倒才能断索。"
	var first := "从上下方用拨雨推开杆头。" if "skill_boyu" in equipped else "从侧背用归帆追伤。"
	if model.foe.guard and "skill_boyu" in equipped:
		first = "避开正面卸力，拨雨推离红线。"
	if "skill_koumen" in equipped:
		return first+"正面叩门后余架不超 8 可缴杆。"
	return first+"也可侧背使归帆，破架或击倒。"


func _guide(current: int, pursuit: bool) -> void:
	var tactic := _tactic(current,pursuit)
	var foot := "红菱标正面。空格待机也耗一手，守不住钟还能追信使。"
	if pursuit:
		foot = "点信使出招。若飞鸽出山，按 E 重试，Esc 退回山门。"
	elif model.brace:
		foot = "半响钟每战一次，贴身按 4 卸力。遇副索时反震削架 24。"
	Ink.write(self,Vector2(74,132),tactic,28,GOLD,-1,true)
	Ink.write(self,Vector2(74,181),"点格或按方向键走位，1 至 3 选招，E 出手。未走时会自动贴近。",26,SILK,-1,true)
	Ink.write(self,Vector2(74,228),foot,26,SILK,-1,true)


func _meter(x: float, hp: int, full: int, po: int, total: int, tint: Color) -> void:
	for y: int in [215,226]:
		var fraction := float(hp)/full if y == 215 else float(po)/total
		draw_rect(Rect2(x,y,371,6),Color("#75583d"))
		draw_rect(Rect2(x,y,371*clampf(fraction,0,1),6),tint if y == 215 else GOLD)


# 招印、边框和题字只在配装、选中、贴身或悬停状态变化时重画。
func _update_strip() -> void:
	var hover := -1
	var pos := get_local_mouse_position()
	for i in 7:
		if _slot(i).has_point(pos):
			hover = i
			break
	var state := (hover+1)*128 + selected*32 + int(auto)*16 + int(model.brace)*8 + int(model.chase)*4
	state += int(model.hero.cell.distance_squared_to(model.foe.cell) == 1)*2 + int(_moved)
	if state != _strip_key:
		_strip_key = state
		_strip.queue_redraw()


func _bar() -> void:
	for i in 7:
		var label: String
		var seal: String
		var dim := auto and i < 6
		if i < 3:
			var art := model.arts[i]
			seal = art.id
			label = "%d  %s%s" % [i+1,art.name,[""," · 初"," · 得"," · 熟"][art.get("rank",0)]]
		else:
			seal = ["skill_banxiangzhong","move","wait","auto"][i-3]
			var guard := "已卸力" if model.perks.learned else "守式待传"
			if model.brace:
				guard = "4  半响钟"
			if i == 3 and (not model.brace or model.chase or model.hero.cell.distance_squared_to(model.foe.cell) != 1):
				dim = true
			var close: bool = model.hero.cell.distance_squared_to(model.foe.cell) == 1
			if i == 4 and (close or _moved):
				seal = "confirm"
				dim = auto or not close
			label = [guard,"E  出招" if close or _moved else "E  近身出招","空格  待机","R  接管" if auto else "R  自动"][i-3]
		Paint.action(_strip,_slot(i),label,i == selected or (i == 6 and auto),26,seal,dim)


func _verdict() -> void:
	draw_rect(Rect2(0,0,1920,1080),Color("#0c101ca0"))
	Ink.wash(self,Rect2(428,355,1064,375),Paint.DARK)
	var loss := model.result == "lost"
	var words: String = {"lost":"守钟失手","held":"山下无钟声","chased":"钟响，信未出山"}[model.result]
	Ink.write(self,Vector2(440,465),words,48,GOLD,1040)
	var caption := "试着绕去侧后方，先破架，别只顾着追着人打。" if loss else "顾守拙从钟槌上卸下一圈铜箍，招手唤你近前。"
	Ink.write(self,Vector2(440,535),caption,28,SILK,1040,true)
	Paint.action(self,Rect2(632 if loss else 804,589,312,76),"E   再守一次" if loss else "E   收招",true)
	if loss:
		Paint.action(self,Rect2(974,589,312,76),"Esc   回山门")
