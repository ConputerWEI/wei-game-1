extends Control
## 棋盘是规则状态的投影，所有招式从同一个接触时刻发声。只在表现结束后交出操作权。
signal finished(outcome: String)
const Floor := preload("res://world/tower_floor.gd")
const Props := preload("res://world/tower_props.gd")
const Battle := preload("res://systems/wudang_battle.gd")
const Paint := preload("res://world/wudang_paint.gd")
const Ink := Paint.Ink
const GOLD := Paint.GOLD
const SILK := Paint.SILK
const JADE := Paint.JADE
const RED := Paint.RED
const GUIDE := Rect2(930,37,164,57)
const LEAP_TIME := 0.28
const STEP_TIME := 0.104
const ACTOR_SCALE := 1.54
const CHEST := Vector2(0,46)
const Blade := preload("res://world/sword_ink.gd")
const Staff := preload("res://world/counter_ink.gd")
const SOUNDS := {
	"draw":[preload("res://audio/combat/blade_draw_b.wav"),-10.0],
	"rain":[preload("res://audio/combat/blade_draw_a.wav"),-9.5],
	"wind":[preload("res://audio/combat/palm_cast.wav"),-9.0],
	"thrust":[preload("res://audio/combat/thrust.wav"),-9.5],
	"return":[preload("res://audio/combat/thrust_hit_b.wav"),-6.5],
	"staff":[preload("res://audio/flight33/staff_whoosh.wav"),-7.5],
	"lift":[preload("res://audio/flight33/lift.wav"),-10.5],
	"land":[preload("res://audio/flight33/land.wav"),-9.5],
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
var _air: AudioStreamPlayer
var _breeze: Tween
var _readout: Control
var _last_panel: Array = []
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
var _flight := -1.0  # 鸽笼开门后的时间
var _floor: Floor
var aiming := false
var landings: Dictionary
var takeoff: Vector2i
var landing: Vector2i
var _flying := false
var _mouse_anchor: Vector2
var _moved := false
var _call_left := 0.0


func _cue(key: String) -> void:
	if _voices.size() == 8:
		_voices.pop_front()
	_voices.append(BattleAudio.cue(SOUNDS[key][0],1.0,SOUNDS[key][1]))


func _quiet() -> void:
	if _breeze:
		_breeze.kill()
	if _air:
		_air.stop()


func _stop() -> void:
	_quiet()
	for voice in _voices:
		BattleAudio.stop_cue(voice)
	_voices.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quiet()


func _exit_tree() -> void:
	_stop()


func begin() -> void:
	_stop()
	if not _strip:
		_floor = Floor.new()
		_floor.show_behind_parent = true
		_floor.size = size
		_floor.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_floor)
		_readout = Control.new()
		_readout.size = size
		_readout.mouse_filter = MOUSE_FILTER_IGNORE
		_readout.show_behind_parent = true
		add_child(_readout)
		_readout.draw.connect(_header)
		_strip = Control.new()
		_strip.size = size
		_strip.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_strip)
		_strip.draw.connect(_bar)
	_last_panel.clear()
	if DisplayServer.get_name() != "headless":
		if not _air:
			_air = AudioStreamPlayer.new()
			_air.stream = preload("res://audio/flight33/tower_air.wav")
			add_child(_air)
		_air.volume_db = -68
		_air.play()
		_breeze = create_tween()
		_breeze.tween_property(_air,"volume_db",-20.0,0.30)
	_strip.show()
	_strip_key = -1
	_inspect_next = false
	reading = false
	auto = false
	ring = -1
	_flight = -1
	_flying = false
	aiming = false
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
		"flight":Battle.Flight.ZHEYAN in GameState.learned_skills,
		"paper":Battle.Flight.ZHIYAN in GameState.learned_skills,
		"escort":GameState.wudang.verdict == "publish",
		"rescue":GameState.ferry_choice == "rescue","hidden":GameState.chapter.identity == "hidden",
		"bell":GameState.road_memories.get("bell",""),"learned":"skill_banxiangzhong" in GameState.learned_skills})
	selected = 0
	_call_left = 1.8
	_reach()


func _reach() -> void:
	aiming = false
	paths = model.walk_paths()
	landings = model.flight_cells()
	cursor = model.hero.cell
	_floor.layout(paths,model.foe.cell,false)


func _targeting(on: bool) -> void:
	_ttl = 0
	if on and landings.is_empty():
		_hint = "折檐步要在走动前用" if model.flight_ready else "这拨已用过折檐步"
		if not model.perks.flight:
			_hint = "尚未习得折檐步"
		_ttl = 1.5
		return
	aiming = on
	if aiming:
		_mouse_anchor = get_local_mouse_position()
		# 默认瞄向背后。过远则选最近的有效攻击格或朝敌人方向的落点。
		var best := INF
		for cell: Vector2i in landings:
			var distance := cell.distance_to(model.foe.cell)
			var score := distance*12 + cell.distance_to(model.hero.cell)
			if cell == model.foe.cell-model.foe.facing:
				score = -1.0
			if model.arts[selected].id == "skill_boyu" and not model.chase and model.wave < 2 and distance == 1.0:
				# 拨雨的好落点在侧面，必须真的能把人推离杆线。
				var hit := model.preview(selected,cell)
				if not hit.is_empty() and hit.to.y != model.foe.cell.y:
					score = -3.0
			if score < best:
				landing = cell
				best = score
	_floor.layout(landings if aiming else paths,model.foe.cell,aiming)


func _leap(tile: Vector2i) -> bool:
	takeoff = model.hero.cell
	if not model.fly(tile):
		_hint = "木桩上不能落脚" if tile in Battle.POSTS else "选青色范围内的空地"
		_ttl = 1.3
		return false
	_ttl = 0
	_flying = true
	_moved = true
	landing = tile
	duration = LEAP_TIME
	elapsed = 0
	_cue("lift")
	_reach()
	return true


# 先结算这一帧，再同步光标、命中读数和招式。静止时不重排字形或重做伤害预判。
func _process(dt: float) -> void:
	_tick(dt)
	_update_strip()
	var mouse := _tile(get_local_mouse_position())
	if aiming and not reading:
		if _mouse_anchor != get_local_mouse_position():
			_mouse_anchor = get_local_mouse_position()
			if mouse in landings:
				landing = mouse
	cursor = mouse if mouse in paths and duration == 0 and not auto else model.hero.cell
	if aiming:
		cursor = landing
	var beats := 0 if turn.is_empty() else 1+int(elapsed>=0.19)+int(elapsed>=0.43)+int(elapsed>=0.65)
	var state := [beats,model.wave,model.left,model.steps,model.result,model.chase,model.brace,
		model.hero.cell,model.foe.cell,selected,cursor,aiming,_flying,duration>0,auto,reading,
		_inspect_next,GUIDE.has_point(get_local_mouse_position()),_hint if _ttl > 0 else ""]
	if state != _last_panel:
		_last_panel = state
		_readout.queue_redraw()


func _tick(dt: float) -> void:
	if reading:
		return
	clock += dt
	_ttl -= dt
	_call_left -= dt
	if _flight >= 0:
		_flight += dt
	if ring >= 0:
		ring += dt
	queue_redraw()
	if duration > 0:
		var before := elapsed
		elapsed += dt
		if _flying and before < 0.21 and elapsed >= 0.21:
			_cue("land")
		if not turn.is_empty():
			if not turn.hit.is_empty():
				var windup := 0.11 if turn.event in ["skill_boyu","skill_guifan"] else 0.10
				if before < windup and elapsed >= windup and elapsed < 0.19:
					_cue({"skill_koumen":"wind","skill_boyu":"rain","skill_guifan":"thrust"}.get(turn.event,"draw"))
				if before < 0.19 and elapsed >= 0.19:
					_cue("break" if turn.hit.breaks else {"skill_koumen":"palm","skill_guifan":"return"}.get(turn.event,"blade"))
			if before < 0.31 and elapsed >= 0.31 and elapsed < 0.43 and turn.counter > 0:
				_cue("staff")
			if before < 0.43 and elapsed >= 0.43:
				if turn.event == "guard":
					_cue("guard")
				elif turn.advance and not turn.chase:
					_cue("pole")
				elif turn.counter > 0:
					_cue("palm")
			if before < 0.65 and elapsed >= 0.65:
				if turn.bell:
					_quiet()
					ring = 0.0
					_cue("bell")
				elif model.chase and model.result == "lost":
					_flight = 0.0
					_cue("bird")
		if elapsed < duration:
			return
		var walked := _flying or not path.is_empty()
		_flying = false
		duration = 0
		path = []
		if not turn.is_empty() and (turn.advance or turn.bell) and model.result == "":
			_call_left = 1.8
		turn = {}
		if model.result != "":
			_quiet()
		if not walked:
			_moved = false
			_reach()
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
		_play(choice.cell,choice.index,choice.fly)


func _walk(tile: Vector2i) -> bool:
	var start: Vector2i = model.hero.cell
	var route := model.move(tile)
	if route.is_empty():
		return false
	_moved = true
	path = [start] + route
	duration = route.size()*STEP_TIME
	elapsed = 0
	_ttl = 0
	_reach()
	return true


func _play(tile: Vector2i, index: int, leap := false) -> void:
	if leap:
		if _leap(tile):
			_during = index
	elif tile != model.hero.cell and _walk(tile):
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
	_call_left = 0.0
	duration = 1.55 if turn.bell or (turn.chase and model.result == "lost") else (1.04 if turn.advance else 0.89)
	elapsed = 0


func _attack() -> void:
	var at: Vector2i = model.hero.cell if _moved else cursor
	if not _moved and model.preview(selected,at).is_empty():
		var best := -10000
		for tile: Vector2i in paths:
			var hit := model.preview(selected,tile)
			if hit.is_empty():
				continue
			var score: int = int(hit.stops)*200 + int(hit.damage) - paths[tile].size()*3
			if score > best:
				at = tile
				best = score
	if not _moved and model.preview(selected,at).is_empty() and not landings.is_empty():
		_targeting(true)
		_hint = "步程不够。选落点使折檐步，或按 Q 取消"
		_ttl = 1.6
		return
	_play(at if not model.preview(selected,at).is_empty() else model.hero.cell,selected)


func _slot(i: int) -> Rect2:
	return Rect2(64+i*225,951,217,86)


func _point(tile: Vector2i) -> Vector2:
	return Floor.point(tile)


func _tile(pos: Vector2) -> Vector2i:
	return Floor.tile(pos)


func handle(code: int, click: bool, pos: Vector2) -> void:
	# 只在一手动作结束后翻页。查看时停住托管倒计时，收页的点击不落到棋盘上。
	if model.result == "" and (code == KEY_F1 or (click and GUIDE.has_point(pos))):
		if duration > 0:
			_inspect_next = not _inspect_next
		else:
			reading = not reading
			queue_redraw()
		return
	if reading:
		if code == KEY_ESCAPE or click:
			reading = false
			queue_redraw()
		return
	if model.result == "" and (code == KEY_R or (click and _slot(7).has_point(pos))):
		if aiming:
			_targeting(false)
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
		elif code in [KEY_E,KEY_ENTER,KEY_KP_ENTER] or (click and Rect2(632 if lose else 804,589,312,76).has_point(pos)):
			if lose:
				begin()
			else:
				finished.emit(model.result)
		return
	if auto:
		return
	if click:
		for i in 7:
			if _slot(i).has_point(pos):
				code = [KEY_1,KEY_2,KEY_3,KEY_4,KEY_Q,KEY_E,KEY_SPACE][i]
				break
	if code == KEY_Q or (aiming and code == KEY_ESCAPE):
		_targeting(not aiming)
		return
	if code in [KEY_1,KEY_2,KEY_3]:
		selected = code - KEY_1
		return
	if aiming:
		if click and code == 0:
			_leap(_tile(pos))
		elif code in [KEY_E,KEY_ENTER,KEY_KP_ENTER]:
			_leap(landing)
		else:
			var dir := Vector2i.ZERO
			match code:
				KEY_A,KEY_LEFT: dir = Vector2i.LEFT
				KEY_D,KEY_RIGHT: dir = Vector2i.RIGHT
				KEY_W,KEY_UP: dir = Vector2i.UP
				KEY_S,KEY_DOWN: dir = Vector2i.DOWN
			if dir != Vector2i.ZERO:
				var aim := landing+dir
				while Battle.BOARD.has_point(aim) and aim not in landings:
					aim += dir
				if aim in landings:
					landing = aim
					_mouse_anchor = get_local_mouse_position()
		return
	if click and code == 0:
		var tile := _tile(pos)
		var body := Rect2(_point(model.foe.cell)-Vector2(27,100),Vector2(54,100))
		if tile == model.foe.cell or (body.has_point(pos) and tile not in paths):
			_attack()
		elif tile in paths:
			_walk(tile)
		elif tile in landings:
			# 远处空地第一次点选只瞄准。再次点击才付出轻功，避免误触。
			_targeting(true)
			landing = tile
		return
	match code:
		KEY_4: _strike(3)
		KEY_E,KEY_ENTER,KEY_KP_ENTER: _attack()
		KEY_SPACE: _strike(-1)
		KEY_A,KEY_LEFT: _walk(model.hero.cell+Vector2i.LEFT)
		KEY_D,KEY_RIGHT: _walk(model.hero.cell+Vector2i.RIGHT)
		KEY_W,KEY_UP: _walk(model.hero.cell+Vector2i.UP)
		KEY_S,KEY_DOWN: _walk(model.hero.cell+Vector2i.DOWN)


func _draw() -> void:
	if not model:
		return
	draw_set_transform(Vector2(828,-47),0,Vector2.ONE*0.56)
	Paint.Bell.draw(self,0.0 if ring >= 0 else 85.0*model.left,ring,ring>=0)
	draw_set_transform(Vector2.ZERO)
	var wave := model.wave if turn.is_empty() else _old_wave
	var enemy: Dictionary = _old_foe if not turn.is_empty() else model.foe
	var pursuit: bool = turn.chase if not turn.is_empty() else model.chase
	var mouse := _tile(get_local_mouse_position())
	if duration == 0 and model.result == "":
		draw_rect(Floor.box(cursor),Floor.GREEN if aiming else GOLD,false,3)
	var base := _point(Vector2i(Battle.GOAL_X,enemy.cell.y))
	Props.objective(self,base,_flight if _flight >= 0 else clock,pursuit,wave == 2,_flight >= 0)
	var h := _point(model.hero.cell)
	var e := _point(enemy.cell)
	var pose := "guard"
	var enemy_pose := "block" if enemy.guard else "idle"
	if aiming:
		Floor.trace(self,h,_point(landing),clock)
		if landing.distance_squared_to(enemy.cell) == 1:
			var d: Vector2i = landing-enemy.cell
			var angle := "正面" if d == enemy.facing else ("背击" if d == -enemy.facing else "侧击")
			var badge := _point(landing)-Vector2(0,20)
			if d.y != 0:
				badge.x += 87 if landing.x < 12 else -87
			draw_rect(Rect2(badge-Vector2(35,19),Vector2(70,38)),Paint.DARK)
			Ink.write(self,badge+Vector2(-34,9),angle,23,Floor.GREEN,68,true,2)
	elif duration == 0 and not reading and not auto and model.result == "" and mouse in paths:
		# 带路的脚点与真正走过的拐角来自同一份寻路结果。
		for step: Vector2i in paths[mouse]:
			var p := _point(step)-Vector2(0,19)
			Ink.diamond(self,p,5.0,GOLD,Ink.BLACK)
	if _flying:
		h = _airborne(elapsed/duration)
		pose = "fly" if elapsed < 0.21 else "block"
	elif not path.is_empty():
		var step := minf(path.size()-1.001,(path.size()-1)*elapsed/duration)
		h = _point(path[int(step)]).lerp(_point(path[int(step)+1]),fmod(step,1))
		pose = "walk"
	elif not turn.is_empty():
		h = _point(turn.hero)
		if turn.event == "guard":
			pose = "block"
		elif not turn.hit.is_empty() and elapsed < 0.44:
			# 以脚下距离定前踏幅度。同列错开半个身位，避免前排完全挡住对手。
			var drive := smoothstep(0.075,0.19,elapsed) - smoothstep(0.236,0.44,elapsed)
			var pull := sin(PI*minf(elapsed/0.115,1.0))
			var forward := h.direction_to(e)
			var length := 17.0 if absf(forward.y)>0.9 else (50.0 if turn.event == "skill_koumen" else 38.0)
			h += forward*(drive*length-7*pull)
			h.x += forward.y*26*drive
			if elapsed < 0.113:
				pose = "block"
			elif elapsed < 0.26:
				pose = "palm" if turn.event == "skill_koumen" else "attack"
			else:
				pose = "cut"
		if elapsed >= 0.19:
			e = e.lerp(_point(turn.to),smoothstep(0.19,0.4,elapsed))
			if not turn.hit.is_empty() and elapsed < 0.43:
				enemy_pose = "hurt"
				e += h.direction_to(e)*19*sin((elapsed-0.19)*13)
			if turn.advance and elapsed > 0.44:
				enemy_pose = "hurt"
				var retreat := _point(turn.hero).direction_to(_point(turn.from))
				e += (retreat*Vector2(90,35)+Vector2(0,10))*smoothstep(0.44,0.8,elapsed)
				if not pursuit:
					enemy_pose = "disarmed"
					Props.falling_pole(self,_point(turn.to),smoothstep(0.44,0.90,elapsed))
			elif turn.counter and elapsed > 0.31 and elapsed < 0.65:
				enemy_pose = "attack"
				var jab := smoothstep(0.31,0.43,elapsed) - smoothstep(0.45,0.65,elapsed)
				var dir := e.direction_to(h)
				e += dir*Vector2(41,12)*jab
				e.x -= dir.y*20*jab
				if turn.event != "guard" and elapsed >= 0.43:
					pose = "hurt"
					h += dir*15*sin(PI*(elapsed-0.43)/0.22)
			elif pursuit and not turn.advance and elapsed > 0.46:
				enemy_pose = "walk"
				e = e.lerp(_point(model.foe.cell),smoothstep(0.46,0.84,elapsed))
	var backward := h.x > e.x
	if not path.is_empty():
		var a := mini(path.size()-2,int(elapsed/STEP_TIME))
		var dir: Vector2i = path[a+1]-path[a]
		backward = dir.x < 0
		if dir.y != 0:
			pose = "climb" if dir.y < 0 else "descend"
	if _flying:
		backward = takeoff.x > landing.x
	# 同列对打时按脚点排序，避免后排脚底盖住前排的脸。
	var rival := "courier" if pursuit else "pole"
	# 绕背时背面应可见。对方只在反击时回身，不能跟随跳跃提前转向。
	var rival_left: bool = enemy.facing.x < 0 if enemy.facing.x != 0 else e.x >= h.x
	if not turn.is_empty() and (turn.counter and elapsed >= 0.31 or pursuit and elapsed > 0.46):
		rival_left = e.x > h.x if not pursuit else false
	var closer := _flying or h.y >= e.y
	if closer:
		Paint.actor(self,rival,e,clock,rival_left,enemy_pose,ACTOR_SCALE)
	Paint.actor(self,"hero",h,clock,backward,pose,ACTOR_SCALE)
	if not closer:
		Paint.actor(self,rival,e,clock,rival_left,enemy_pose,ACTOR_SCALE)
	if not turn.is_empty():
		_contact(e,h)
		if turn.advance and not pursuit and elapsed >= 0.59 and model.result == "":
			var start := _point(model.foe.cell)+Vector2(265,0)*(1.0-smoothstep(0.59,1.04,elapsed))
			Paint.actor(self,"pole",start,clock,true,"walk",ACTOR_SCALE)
		if turn.bell:
			draw_rect(Rect2(0,0,1920,1080),Color("#090d14",smoothstep(0.96,1.55,elapsed)))

	elif not pursuit:
		var front := e+Vector2(enemy.facing)*Vector2(53,31)-Vector2(0,14)
		if enemy.facing.x == 0:
			front.x += 39
		Ink.diamond(self,front,10,RED,GOLD)
		Ink.write(self,front-Vector2(24,16),"正",21,SILK,48,true,5)
	if _call_left > 0 and duration == 0 and not reading and not aiming and not _moved:
		var key: String = "chase" if pursuit else ["first","second","last"][wave]
		var note: String = DataLoader.wudang.calls[key]
		var opacity := smoothstep(0,0.32,_call_left)
		var above := e+Vector2(60,-112)
		Ink.write(self,above,note,25,Color(SILK,opacity),-1,true,4 if opacity>0.4 else 0)
	if duration == 0 and model.result != "":
		_strip.hide()
		_verdict()


func _arc(a: Vector2, b: Vector2, t: float) -> Vector2:
	var k := smoothstep(0.0,0.81,t)
	return a.lerp(b,k)-Vector2(0,sin(k*PI)*minf(83.0,a.distance_to(b)*0.27))


func _airborne(t: float) -> Vector2:
	var a := _point(takeoff)
	var b := _point(landing)
	if t < 0.75:
		var ground := a.lerp(b,smoothstep(0,0.81,t))
		draw_set_transform(ground,0,Vector2(1,0.19))
		draw_circle(Vector2.ZERO,30.0-10*sin(PI*t/0.75),Color("#0b111a70"))
		draw_set_transform(Vector2.ZERO)
	Floor.Wind.wake(self,a,b,t)
	var view := Vector2(-ACTOR_SCALE if a.x > b.x else ACTOR_SCALE,ACTOR_SCALE)
	for i in [3,2,1]:
		var at: float = t-i*0.09
		if at < 0 or at >= 0.80:
			continue
		var origin := _arc(a,b,at)
		var tint := Color("#a3ffeb",0.14*(4-i)*(1.0-smoothstep(0.68,1.0,t)))
		draw_set_transform(origin,0,view)
		draw_texture_rect_region(Paint.HERO,Rect2(-64,-76,128,80),Rect2(6*128,2*80,128,80),tint)
		draw_set_transform(Vector2.ZERO)
		draw_line(origin-Vector2(0,38),_arc(a,b,minf(t,at+0.095))-Vector2(0,38),tint,3,true)
	return _arc(a,b,t)


func _contact(e: Vector2, h: Vector2) -> void:
	var t := elapsed-0.19
	var origin := _point(turn.hero)-CHEST
	if not turn.hit.is_empty():
		Blade.cut(self,turn.event,origin,_point(turn.from)-CHEST,t,turn.hit.breaks)
		if t >= 0 and t < 0.58:
			var damage_at := Vector2(e.x-74,maxf(318,e.y-116-56*t))
			Ink.write(self,damage_at,"−%d" % turn.hit.damage,36,RED,148,false,5)
	if turn.counter:
		var guarded: bool = turn.event == "guard"
		Staff.jab(self,_point(turn.to)-CHEST,origin,elapsed-0.43,guarded)
		if elapsed >= 0.43 and elapsed < 0.88:
			var impact := Vector2(h.x-70,maxf(318,h.y-110-52*(elapsed-0.43)))
			Ink.write(self,impact,"−%d" % turn.counter,32,JADE if guarded else RED,140,false,5)


func _header() -> void:
	var enemy: Dictionary = _old_foe if not turn.is_empty() else model.foe
	var pursuit: bool = turn.chase if not turn.is_empty() else model.chase
	var current := model.wave if turn.is_empty() else _old_wave
	var hands := model.left if turn.is_empty() else _old_left
	var foe_hp := int(enemy.hp)
	var foe_po := int(enemy.posture)
	var hero := model.hero if turn.is_empty() or elapsed >= 0.43 else _old_hero
	if not turn.is_empty() and not turn.hit.is_empty() and elapsed >= 0.19:
		foe_hp = turn.hit.hp
		foe_po = turn.hit.posture
	Ink.wash(_readout,Rect2(15,15,1180,253),Paint.DARK)
	Ink.write(_readout,Vector2(73,80),"截住放鸽人" if pursuit else "武 当   ·   守 钟    %d / 3" % (current+1),40,GOLD)
	var action := "可走 %d 格" % model.steps
	if aiming:
		action = "择地落脚"
	elif model.steps == 0:
		action = "已落脚" if not _flying else "飞掠中"
	Ink.write(_readout,Vector2(617,77),"余 %d 手    %s" % [hands,action],31,SILK)
	if model.result == "":
		Paint.guide_tab(_readout,GUIDE,reading,"稍候" if _inspect_next else "拆招")
	if reading:
		_guide(current,pursuit)
		return
	var hint: String = "信使正奔向鸽笼" if pursuit else [
		"直杆   ·   逼离红线或缴杆",
		"卸力   ·   持杆人正面有守势" if enemy.guard else "守势已破   ·   趁势缴杆",
		"双索   ·   破架或击倒"][current]
	if current == 2 and not pursuit and enemy.guard and enemy.hp < model.rules.hp:
		hint = "回身护索   ·   侧击可破" + ("，或用叩门" if model.arts.any(func(a: Dictionary) -> bool: return a.id == "skill_koumen") else "")
	Ink.write(_readout,Vector2(74,137),hint,27,SILK,-1,true)
	var status := "沈清尘   气血 %d    架 %d" % [hero.hp,hero.posture]
	Ink.write(_readout,Vector2(74,207),status,28,JADE)
	Ink.write(_readout,Vector2(570,207),"%s   气血 %d    架 %d" % ["信使" if pursuit else "持杆人",foe_hp,foe_po],28,RED)
	_meter(73,hero.hp,model.max_hp,hero.posture,model.max_posture,JADE)
	_meter(570,foe_hp,42 if pursuit else model.rules.hp,foe_po,(36 if pursuit else int(model.rules.posture)) - (0 if model.perks.rescue else 7),RED)
	var info := ""
	if aiming:
		info = "折檐步  ·  " + ("点空格落脚，或方向键选位、E 确认" if model.preview(selected,cursor).is_empty() else "可落地出招")
	elif auto:
		info = "自动迎敌中"
	var hit := model.preview(selected,cursor)
	if not hit.is_empty() and not auto and duration == 0:
		var outcome := "可截住" if hit.stops else "余架 %d" % hit.posture
		if not pursuit and current == 2:
			outcome = "可断索" if hit.stops else "余架 %d · 未断索" % hit.posture
		var note: String = hit.note
		if hit.get("covered",false) and not hit.stops:
			note = "护索 · 削架减半"
		elif note.begins_with("副索未断"):
			note = "拨雨"
		elif note.contains("压至 8"):
			note = "叩门 · 缴杆须余架不超 8"
		elif note == "":
			note = model.arts[selected].name
		var angle: String = {"front":"正面","flank":"侧击","back":"背击"}.get(hit.angle,"")
		info = "%s    %s    损血 %d    削架 %d    %s" % [angle,note,hit.damage,hit.posture_loss,outcome]
	if aiming and not hit.is_empty():
		info = "落脚后可出招  ·  " + info
	if _flying:
		info = "折檐步"
	if _ttl > 0:
		info = _hint
	if not turn.is_empty():
		info = "钟响了！追上放鸽人" if turn.bell and elapsed >= 0.65 else turn.note + ("   ·   架势破，少走两格" if turn.stagger else "")
		if turn.note.begins_with("回身护索") and model.arts.all(func(a: Dictionary) -> bool: return a.id != "skill_koumen"):
			info = info.replace("换侧或叩门","换侧出招")
	if info != "":
		var width := clampf(25.0*info.length()+88,390,1150)
		Ink.wash(_readout,Rect2(45,250,width,60),Color("#141a20f9"))
		Ink.write(_readout,Vector2(80,289),info,25,GOLD,-1,true,3)


func _tactic(current: int, pursuit: bool) -> String:
	if pursuit:
		return "堵住去鸽笼的路，趁信使停步时破架或击倒。"
	var equipped := [model.arts[1].id,model.arts[2].id]
	if current == 2:
		var solution := "用叩门削架。" if "skill_koumen" in equipped else "绕到侧背用归帆追伤。"
		return "回身护索时正面削架减半。"+solution+"破架或击倒才能断索。"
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
	Ink.write(_readout,Vector2(74,132),tactic,28,GOLD,-1,true)
	var move := "移动前按 Q 选空格，越人越桩 %d 格。每拨一次，落地可出招。" % model.reach
	if not model.perks.flight:
		move = "点格或按方向键走位，1 至 3 选招，E 出手。"
	Ink.write(_readout,Vector2(74,181),move,26,SILK,-1,true)
	Ink.write(_readout,Vector2(74,228),foot,26,SILK,-1,true)


func _meter(x: float, hp: int, full: int, po: int, total: int, tint: Color) -> void:
	for y: int in [215,226]:
		var fraction := float(hp)/full if y == 215 else float(po)/total
		_readout.draw_rect(Rect2(x,y,371,6),Color("#75583d"))
		_readout.draw_rect(Rect2(x,y,371*clampf(fraction,0,1),6),tint if y == 215 else GOLD)


# 招印、边框和题字只在配装、选中、贴身或悬停状态变化时重画。
func _update_strip() -> void:
	var hover := -1
	var pos := get_local_mouse_position()
	for i in 8:
		if _slot(i).has_point(pos):
			hover = i
			break
	var state := (hover+1)*128 + selected*32 + int(auto)*16 + int(model.brace)*8 + int(model.chase)*4
	state += int(model.hero.cell.distance_squared_to(model.foe.cell) == 1)*2 + int(_moved)
	state = state*8 + int(aiming)*4 + int(model.can_fly())*2 + int(model.flight_ready)
	if state != _strip_key:
		_strip_key = state
		_strip.queue_redraw()


func _bar() -> void:
	var close: bool = model.hero.cell.distance_squared_to(model.foe.cell) == 1
	for i in 8:
		var label: String
		var seal: String
		var dim := auto and i < 7
		if i < 3:
			var art := model.arts[i]
			seal = art.id
			label = "%d  %s%s" % [i+1,art.name,[""," · 初"," · 得"," · 熟"][art.get("rank",0)]]
		else:
			var guard := "已卸力" if model.perks.learned else "守式待传"
			if model.brace:
				guard = "4  半响钟"
			var light := "Q  折檐步" if model.can_fly() else ("已走位" if model.flight_ready else "已掠步")
			if not model.perks.flight:
				light = "尚未习得"
			var attack := "E  出招" if close or _moved else "E  近身出招"
			if aiming:
				light = "Q  取消"
				attack = "E  落脚"
			seal = ["skill_banxiangzhong","flight","confirm" if (close or _moved) and not aiming else "move","wait","auto"][i-3]
			if i == 3 and (not model.brace or model.chase or not close or aiming):
				dim = true
			if (i == 4 and not model.can_fly()) or (i == 5 and _moved and not close) or (i == 6 and aiming):
				dim = true
			label = [guard,light,attack,"空格  待机","R  接管" if auto else "R  自动"][i-3]
		var lit := i == selected or (i == 4 and aiming) or (i == 7 and auto)
		Paint.action(_strip,_slot(i),label,lit,24,seal,dim)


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
