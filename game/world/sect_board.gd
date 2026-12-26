extends Control
## 山门会武。寻路与预判来自同一盘棋，演出期间只保留上一手的显示副本。
signal finished(outcome: String)

const Battle := preload("res://systems/sect_battle.gd")
const Tower := Battle.Tower
const Floor := preload("res://world/tower_floor.gd")
const Paint := preload("res://world/wudang_paint.gd")
const Blade := preload("res://world/sword_ink.gd")
const Moves := preload("res://world/sect_ink.gd")
const Ink := Paint.Ink
const GOLD := Paint.GOLD
const JADE := Paint.JADE
const RED := Paint.RED
const SILK := Paint.SILK
const CAST := ["hero","host","chief_monk","staff_monk","staff_monk"]
const CHEST := Vector2(0,46)
const GUIDE := Rect2(1644,24,174,56)
const EXIT := Rect2(1442,24,168,56)
const CONFIRM := Rect2(790,595,340,76)
const FINISH := Rect2(1280,76,330,76)
const IMPACT := 0.21
const STEP := 0.102
const SOUND := {
	"sweep":[preload("res://audio/team/sweep.wav"),-5.5],
	"join":[preload("res://audio/team/join.wav"),-6.0],
	"ward":[preload("res://audio/team/ward.wav"),-8.0],
	"lift":[preload("res://audio/flight33/lift.wav"),-10.5],
	"land":[preload("res://audio/flight33/land.wav"),-9.5],
	"palm":[preload("res://audio/combat/palm_hit.wav"),-7.0],
	"blade":[preload("res://audio/combat/blade_hit_a.wav"),-8.0],
	"return":[preload("res://audio/combat/thrust_hit_b.wav"),-6.5],
	"break":[preload("res://audio/combat/guard_break.wav"),-8.0]}

var model: Battle
var auto := false
var aiming := false
var reading := false
var selected := 0
var cursor: Vector2i
var landing: Vector2i
var target := 2
var clock := 0.0
var delay := 0.0
var duration := 0.0
var elapsed := 0.0
var turn: Dictionary = {}
var path: Array = []
var _floor: Floor
var _hud: Control
var _voices: Array[int] = []
var _before: Array[Dictionary] = []
var _offsets: Array[float] = []
var _old_offsets: Array[float] = []
var _round := 1
var _flying := false
var _leaving := false
var _queued: Dictionary = {}
var _hint := ""
var _ttl := 0.0
var _anchor: Vector2
var _forecast: Dictionary = {}
var _actions: Array[Dictionary] = []
var _hover := -1
var _hand := 0


func begin() -> void:
	_stop()
	if not _floor:
		_floor = Floor.new()
		_floor.size = size
		_floor.show_behind_parent = true
		_floor.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_floor)
		_hud = Control.new()
		_hud.size = size
		_hud.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_hud)
		_hud.draw.connect(_panel)
	var equipped := []
	for id: String in GameState.equipped_arts:
		var art: Dictionary = DataLoader.martial_arts[id].duplicate()
		art.rank = GameState.study_rank(id)
		equipped.append(art)
	var tower := Tower.new()
	tower.begin(DataLoader.wudang.battle,GameState.combat_bonuses(),equipped,{
		"flight":Tower.Flight.ZHEYAN in GameState.learned_skills,
		"paper":Tower.Flight.ZHIYAN in GameState.learned_skills,
		"escort":GameState.wudang.verdict == "publish",
		"rescue":GameState.ferry_choice == "rescue","hidden":GameState.chapter.identity == "hidden",
		"bell":GameState.road_memories.get("bell",""),"learned":"skill_banxiangzhong" in GameState.learned_skills})
	model = Battle.new()
	model.begin(DataLoader.wudang.practice,tower)
	_space_figures()
	reading = false
	_leaving = false
	auto = false
	_flying = false
	duration = 0
	elapsed = 0
	clock = 0
	_queued = {}
	path = []
	turn = {}
	_new_hand()


func _cue(key: String) -> void:
	if _voices.size() >= 8:
		_voices.pop_front()
	_voices.append(BattleAudio.cue(SOUND[key][0],1.0,SOUND[key][1]))


func _stop() -> void:
	for id in _voices:
		BattleAudio.stop_cue(id)
	_voices.clear()


func _exit_tree() -> void:
	_stop()


func _new_hand() -> void:
	_hand = model.current
	_actions = model.actions()
	_round = model.round_no
	aiming = false
	selected = 0
	delay = 0.26
	_ttl = 0.0
	if model.result == "" and _hand < 2:
		target = _nearest(_origin())
	_refresh()


func _origin() -> Vector2i:
	return model.units[_hand].cell


# 同列邻格错开半肩，三人以上也能交替露出脸。只在实际换位、退场时重新排布。
func _space_figures() -> void:
	_old_offsets = _offsets
	_offsets = []
	for unit in model.units:
		var p: Vector2i = unit.cell
		var stacked := model.at(p+Vector2i.DOWN) >= 0 or model.at(p+Vector2i.UP) >= 0
		_offsets.append((-17.0 if p.y%2 == 0 else 17.0) if stacked and unit.hp > 0 else 0.0)


func _manual() -> bool:
	return _hand < 2 and not auto and duration == 0 and model.result == ""


func _refresh() -> void:
	_anchor = get_local_mouse_position()
	var cells := model.flights if aiming else model.paths
	_floor.layout(cells if _manual() else {},Vector2i(Tower.BOARD.end.x,0),aiming)
	_forecast = {}
	if _manual():
		_focus(landing if aiming else _approach(target,false))
	_hud.queue_redraw()


func _nearest(from: Vector2i) -> int:
	var best := -1
	var distance := INF
	for i in range(2,5):
		if model.units[i].hp > 0 and from.distance_squared_to(model.units[i].cell) < distance:
			best = i
			distance = from.distance_squared_to(model.units[i].cell)
	return best


# 点敌或按 E 取可达的近身点。已贴身就原位出手，不擅自改位或花掉轻功。
func _approach(victim: int, fly: bool) -> Vector2i:
	var pool := model.flights if fly else model.paths
	var to := _origin()
	var best := -INF
	for d: Vector2i in Tower.AHEAD:
		var tile: Vector2i = model.units[victim].cell+d
		if not pool.has(tile):
			continue
		if tile == _origin():
			return tile
		var hit := model.preview(selected,victim,tile)
		if hit.is_empty():
			continue
		var distance := _origin().distance_to(tile) if fly else float(pool[tile].size())
		var score := float(hit.hits[0].damage) + 18*int(hit.kind=="join") - distance*(0.5 if fly else 2.0)
		if score > best:
			to = tile
			best = score
	if fly and to == _origin():
		for tile: Vector2i in pool:
			var distance := tile.distance_to(model.units[victim].cell)
			if -distance > best:
				best = -distance
				to = tile
	return to


func _focus(tile: Vector2i, nearby := false) -> void:
	cursor = tile
	_forecast = model.preview(selected,target,tile)
	if _forecast.is_empty() and (nearby or aiming):
		var other := _nearest(tile)
		_forecast = model.preview(selected,other,tile)
	_hud.queue_redraw()


func _message(words: String) -> void:
	_hint = words
	_ttl = 1.6
	_hud.queue_redraw()


func _aim(on: bool) -> void:
	if on and model.flights.is_empty():
		_message("仅清尘可使折檐步" if _hand == 1 else ("本场已用折檐步" if model.jumped else "走动前方可起跳"))
		return
	_ttl = 0
	aiming = on
	if on:
		landing = _approach(target,true)
	_refresh()


func _move(to: Vector2i, fly: bool, follow: Dictionary = {}) -> void:
	var start := _origin()
	var steps := model.move(to,fly)
	if steps.is_empty():
		_message("请择青色范围内的空地落脚" if fly else "此处走不到")
		return
	_space_figures()
	path = [start] + steps
	_flying = fly
	aiming = false
	elapsed = 0
	duration = 0.28 if fly else steps.size()*STEP
	_queued = follow
	_ttl = 0
	if fly:
		_cue("lift")
	_refresh()


func _act(index: int, victim: int = -1) -> void:
	_before = model.units.duplicate(true)
	turn = model.act(index,victim)
	if turn.is_empty():
		_message("须与对手正邻才能出招")
		return
	_space_figures()
	_ttl = 0
	elapsed = 0
	duration = 0.46 if turn.kind in ["pass","stun"] else 0.72
	_refresh()


func _play(choice: Dictionary) -> void:
	if choice.to == _origin():
		_act(choice.index,choice.victim)
	else:
		_move(choice.to,choice.fly,choice)


func _attack(victim: int = -1) -> void:
	if victim < 0 and not _forecast.is_empty():
		_play({"to":cursor,"fly":false,"index":selected,"victim":_forecast.target})
		return
	if victim >= 0:
		target = victim
	var spot := _approach(target,false)
	if model.preview(selected,target,spot).is_empty():
		if not model.flights.is_empty():
			_aim(true)
			_message("步程不足，选落脚处或按 Q 取消")
		else:
			_message("本手无法贴近，可换目标或护身")
		return
	_play({"to":spot,"fly":false,"index":selected,"victim":target})


func _contact_sound() -> void:
	if turn.kind in ["join","sweep","ward"]:
		_cue(turn.kind)
	elif not turn.hits.is_empty():
		var key: String = {"skill_koumen":"palm","palm":"palm","skill_guifan":"return"}.get(turn.kind,"blade")
		_cue("break" if turn.hits[0].broken else key)


func _process(dt: float) -> void:
	if not model:
		return
	var mouse := get_local_mouse_position()
	var hover := _button(mouse)
	if hover != _hover:
		_hover = hover
		_hud.queue_redraw()
	if reading or _leaving:
		return
	clock += dt
	queue_redraw()
	if _ttl > 0:
		_ttl -= dt
		if _ttl <= 0:
			_hud.queue_redraw()
	if duration > 0:
		var old := elapsed
		elapsed += dt
		if old < IMPACT and elapsed >= IMPACT:
			if _flying:
				_cue("land")
			elif not turn.is_empty():
				_contact_sound()
				_hud.queue_redraw()
		if elapsed >= duration:
			_finish_animation()
		return
	if model.result != "":
		return
	if _manual():
		if mouse != _anchor:
			var changed := Floor.tile(mouse) != Floor.tile(_anchor)
			_anchor = mouse
			if changed:
				_point_at(mouse)
		return
	delay -= dt
	if delay <= 0:
		_play(model.choose())


func _finish_animation() -> void:
	duration = 0.0
	_flying = false
	path = []
	if not turn.is_empty():
		turn = {}
		_new_hand()
	elif not _queued.is_empty():
		var action := _queued
		_queued = {}
		_act(action.index,action.victim)
	else:
		target = _nearest(_origin())
		_refresh()


func _point_at(pos: Vector2) -> void:
	var tile := Floor.tile(pos)
	if aiming:
		if tile in model.flights and tile != landing:
			landing = tile
			_focus(tile)
		return
	if tile in model.paths:
		if tile != cursor:
			_focus(tile,true)
		return
	var foe := model.at(tile)
	if foe >= 2:
		target = foe
	var to := _approach(target,false)
	if cursor != to or foe >= 2:
		_focus(to)


func _slot(i: int) -> Rect2:
	if _hand == 1:
		if i == 0:
			return Rect2(64,951,667,86)
		if i == 3:
			return Rect2(739,951,442,86)
		if i in [1,2,4]:
			return Rect2()
	return Rect2(64+i*225,951,217,86)


func _button(pos: Vector2) -> int:
	if GUIDE.has_point(pos):
		return 8
	if EXIT.has_point(pos):
		return 9
	if (_leaving and CONFIRM.has_point(pos)) or (model.result != "" and FINISH.has_point(pos)):
		return 10
	for i in 8:
		if _slot(i).has_point(pos):
			return i
	return -1


func handle(code: int, click: bool, pos: Vector2) -> void:
	if not model:
		return
	var button := _button(pos) if click else -1
	var confirm := code in [KEY_ENTER,KEY_E,KEY_KP_ENTER] or button == 10
	if reading:
		if click or code in [KEY_ESCAPE,KEY_F1]:
			reading = false
			_hud.queue_redraw()
		return
	if _leaving:
		if confirm:
			finished.emit("cancel")
		elif click or code == KEY_ESCAPE:
			_leaving = false
			_hud.queue_redraw()
		return
	if model.result != "":
		if duration == 0 and (confirm or code == KEY_ESCAPE):
			finished.emit(model.result)
		return
	if code == KEY_F1 or button == 8:
		reading = true
		_hud.queue_redraw()
		return
	if code == KEY_ESCAPE or button == 9:
		if aiming:
			_aim(false)
		else:
			_leaving = true
			_hud.queue_redraw()
		return
	if code == KEY_R or button == 7:
		auto = not auto
		aiming = false
		_ttl = 0
		if not auto and _hand < 2:
			_queued = {}
		_refresh()
		return
	if not _manual():
		return
	if button >= 0 and button < 7:
		code = [KEY_1,KEY_2,KEY_3,KEY_4,KEY_Q,KEY_E,KEY_SPACE][button]
	if code in [KEY_1,KEY_2,KEY_3]:
		if code-KEY_1 < _actions.size():
			selected = code-KEY_1
			_ttl = 0
			_focus(cursor,not _forecast.is_empty())
		return
	if code == KEY_TAB:
		for i in 3:
			target = 2+(target-1)%3
			if model.units[target].hp > 0:
				break
		_ttl = 0
		if aiming:
			landing = _approach(target,true)
		_refresh()
		return
	if code == KEY_Q:
		_aim(not aiming)
		return
	if click and code == 0:
		var tile := Floor.tile(pos)
		if not Tower.BOARD.has_point(tile):
			return
		if aiming:
			_move(tile,true)
		elif model.at(tile) >= 2:
			_attack(model.at(tile))
		elif tile in model.paths and tile != _origin():
			_move(tile,false)
		elif tile in model.flights:
			_aim(true)
			landing = tile
			_focus(tile)
		return
	if code in [KEY_E,KEY_ENTER,KEY_KP_ENTER]:
		if aiming:
			_move(landing,true)
		else:
			_attack()
		return
	if not aiming and code in [KEY_4,KEY_SPACE]:
		_act(Battle.WARD if code == KEY_4 else Battle.PASS)
		return
	var dir := Vector2i.ZERO
	match code:
		KEY_A,KEY_LEFT: dir = Vector2i.LEFT
		KEY_D,KEY_RIGHT: dir = Vector2i.RIGHT
		KEY_W,KEY_UP: dir = Vector2i.UP
		KEY_S,KEY_DOWN: dir = Vector2i.DOWN
	if dir == Vector2i.ZERO:
		return
	if not aiming:
		_move(_origin()+dir,false)
		return
	var aim := landing + dir
	while Tower.BOARD.has_point(aim) and aim not in model.flights:
		aim += dir
	if aim in model.flights:
		_anchor = get_local_mouse_position()
		landing = aim
		_focus(aim)


func _draw() -> void:
	if not model:
		return
	var bodies := model.units if turn.is_empty() else _before
	if _manual():
		var foe := target if _forecast.is_empty() else int(_forecast.target)
		draw_rect(Floor.box(bodies[foe].cell),RED,false,3)
		draw_rect(Floor.box(cursor),Floor.GREEN if aiming else GOLD,false,3)
		if aiming:
			Floor.trace(self,Floor.point(_origin()),Floor.point(cursor),clock)
		else:
			for step: Vector2i in model.paths.get(cursor,[]):
				Ink.diamond(self,Floor.point(step)-Vector2(0,20),5,GOLD,Ink.BLACK)
		if _forecast.get("kind","") == "join":
			draw_rect(Floor.box(bodies[1-_hand].cell),JADE,false,3)
	if turn.get("kind","") == "sweep" and elapsed < IMPACT+0.10:
		for cell: Vector2i in Battle.Moves.sweep(bodies[_hand].cell,bodies[turn.target].cell):
			if Tower.BOARD.has_point(cell):
				draw_rect(Floor.box(cell),Color("#c3483244"))
				draw_rect(Floor.box(cell),RED,false,2)
	var figures: Array[Dictionary] = []
	for i in bodies.size():
		if bodies[i].hp <= 0 or (not turn.is_empty() and elapsed > 0.56 and model.units[i].hp <= 0):
			continue
		var fig := _figure(i,bodies[i])
		if i == _hand and model.result == "":
			var p: Vector2 = fig.foot
			draw_set_transform(p,0,Vector2(1,0.23))
			draw_circle(Vector2.ZERO,41,Color("#141e27a7"))
			draw_arc(Vector2.ZERO,41,0,TAU,32,GOLD,6,true)
			draw_set_transform(Vector2.ZERO)
		figures.append(fig)
	figures.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.depth < b.depth)
	for fig in figures:
		Paint.actor(self,CAST[fig.id],fig.foot,clock,fig.left,fig.pose,1.54)
	if not turn.is_empty():
		_effect()
	elif duration == 0 and model.result == "":
		for fig in figures:
			var body: Dictionary = bodies[fig.id]
			var p: Vector2 = fig.foot
			if fig.id >= 2:
				var front := p+Vector2(body.facing)*Vector2(48,28)-Vector2(0,15)
				Ink.diamond(self,front,7,RED,Ink.BLACK)
			if body.ward or body.posture == 0:
				Ink.write(self,p+Vector2(25,-19),"护" if body.ward else "破",24,JADE if body.ward else RED,32,true,4)


func _figure(i: int, unit: Dictionary) -> Dictionary:
	var foot := Floor.point(unit.cell)
	var pose := "block" if unit.ward else ("guard" if i == 0 else "idle")
	var left: bool = unit.facing.x < 0 if unit.facing.x != 0 else i >= 2
	var above := false
	if i == _hand and not path.is_empty():
		var step := minf(path.size()-1.001,elapsed/duration*(path.size()-1))
		var a := Floor.point(path[int(step)])
		var b := Floor.point(path[int(step)+1])
		left = a.x > b.x if a.x != b.x else i >= 2
		foot = a.lerp(b,fmod(step,1.0))
		pose = "walk"
		if a.x == b.x and i == 0:
			pose = "climb" if b.y < a.y else "descend"
		if _flying:
			var jump := smoothstep(0,IMPACT,elapsed)
			above = true
			foot = a.lerp(b,jump) - Vector2(0,sin(jump*PI)*minf(84,a.distance_to(b)*0.27))
			pose = "fly" if elapsed < IMPACT else "block"
			Floor.Wind.wake(self,a,b,elapsed/duration)
	elif not turn.is_empty():
		var t := elapsed-IMPACT
		var source := Floor.point(_before[_hand].cell)
		var dest := Floor.point(_before[turn.target].cell)
		if turn.kind == "ward" and i in [_hand,turn.target]:
			pose = "block"
			foot.y += 5*sin(PI*minf(1,elapsed/0.46))
		elif turn.kind == "stun" and i == _hand:
			pose = "hurt"
		elif not turn.hits.is_empty() and (i == _hand or (turn.kind == "join" and i == 1-_hand)):
			var drive := smoothstep(-0.15,0,t)-smoothstep(0.042,0.26,t)
			var dir := foot.direction_to(dest)
			foot += (dir*Vector2(36,14)+Vector2(dir.y*26,0))*drive
			if dir.x != 0:
				left = dir.x < 0
			if t < 0.22:
				pose = "attack" if i != 0 or turn.kind != "skill_koumen" else "palm"
				if t < -0.11:
					pose = "block"
			if turn.reflect > 0 and t > 0.08 and t < 0.4:
				pose = "hurt"
				foot -= dir*17*sin((t-0.08)*PI/0.32)
		for hit: Dictionary in turn.hits:
			if i != hit.id or t < 0:
				continue
			var away := source.direction_to(foot)
			foot = foot.lerp(Floor.point(hit.to),smoothstep(0,0.25,t))
			foot += away*(10 if hit.ward else 18)*sin(minf(1,t/0.25)*PI)
			if t < 0.27:
				pose = "block" if hit.ward else "hurt"
			if hit.hp == 0:
				pose = "hurt"
				foot += away*21*smoothstep(0.1,0.38,t)
	if not path.is_empty():
		var k := smoothstep(0.0,duration,elapsed)
		foot.x += lerpf(_old_offsets[i],_offsets[i],k)
	elif not turn.is_empty():
		var spread := lerpf(_old_offsets[i],_offsets[i],smoothstep(IMPACT,IMPACT+0.28,elapsed))
		# 贴身交锋先回到原胸点，收势时再让肩。其余人物保持站姿。
		if not turn.hits.is_empty() and (i == _hand or i == turn.target or (turn.kind == "join" and i == 1-_hand)):
			spread *= 1.0-smoothstep(0,IMPACT,elapsed)+smoothstep(IMPACT+0.08,IMPACT+0.30,elapsed)
		foot.x += spread
	else:
		foot.x += _offsets[i]
	return {"id":i,"foot":foot,"left":left,"pose":pose,"depth":2000.0 if above else foot.y}


func _effect() -> void:
	var a := Floor.point(_before[_hand].cell)-CHEST
	var b := Floor.point(_before[turn.target].cell)-CHEST
	var t := elapsed-IMPACT
	if turn.kind in ["sweep","join","ward"]:
		Moves.cast(self,turn.kind,a,b,t)
		if turn.kind == "ward" and _hand != turn.target:
			Moves.cast(self,"ward",a,a,t)
	elif not turn.hits.is_empty():
		Blade.cut(self,"skill_koumen" if turn.kind == "palm" else turn.kind,a,b,t,turn.hits[0].broken)
	for hit: Dictionary in turn.hits:
		var p := Floor.point(_before[hit.id].cell)-CHEST
		if hit.ward:
			Moves.cast(self,"ward",a,p,t)
		if t >= 0 and t < 0.49:
			p = p.lerp(Floor.point(hit.to)-CHEST,smoothstep(0,0.25,t))
			var at := Vector2(p.x-67,maxf(275,p.y-68-54*t))
			Ink.write(self,at,"−%d" % hit.damage,34,JADE if hit.ward else RED,134,false,5)
	if turn.reflect > 0 and t >= 0.08 and t < 0.50:
		Ink.write(self,Vector2(a.x-90,maxf(275,a.y-68-55*t)),"反震 −%d" % turn.reflect,28,GOLD,180,true,4)


func _panel() -> void:
	if model.result != "" and duration == 0:
		_dialog(false)
		return
	var bodies := _before if not turn.is_empty() and elapsed < IMPACT else model.units
	Ink.wash(_hud,Rect2(12,6,1896,240),Paint.DARK)
	Ink.write(_hud,Vector2(88,66),"武 当   ·   山 门 会 武",38,GOLD)
	Ink.write(_hud,Vector2(523,63),"第 %d / %d 回合" % [_round,model.rules.rounds],29,SILK)
	var state: String = bodies[_hand].name + ("   ·   托管" if auto and _hand < 2 else "   ·   行动")
	if _manual():
		state = bodies[_hand].name + ("   ·   择地落脚" if aiming else "   ·   可走 %d 格" % model.steps)
	Ink.write(_hud,Vector2(877,63),state,29,JADE if _hand < 2 else RED)
	Paint.guide_tab(_hud,GUIDE,reading,"拆招")
	Ink.write(_hud,EXIT.position+Vector2(0,38),"Esc   离场" if not aiming else "Esc   取消",23,SILK if _hover == 9 else GOLD,EXIT.size.x,true)
	for i in bodies.size():
		_roster(i,bodies[i])
	Ink.write(_hud,Vector2(91,216),_note(),26,GOLD,-1,true)
	_bar()
	if reading:
		_guide()
	elif _leaving:
		_dialog(true)


func _roster(i: int, unit: Dictionary) -> void:
	var x := 99.0+i*347.0
	var faded := Color("#998e7e")
	var tint := JADE if i < 2 else RED
	if unit.hp <= 0:
		tint = faded
	if i == _hand:
		Ink.diamond(_hud,Vector2(x-17,116),9,GOLD,Ink.BLACK)
	Ink.write(_hud,Vector2(x,124),unit.name,26,tint)
	var status := "血 %d" % unit.hp
	if unit.hp == 0:
		status = "退场"
	elif unit.ward:
		status += "   护"
	elif i >= 2:
		status += "   架 %d" % unit.posture if unit.posture > 0 else "   破架"
	Ink.write(_hud,Vector2(x+127,122),status,23,SILK if unit.hp > 0 else faded,-1,true)
	_hud.draw_rect(Rect2(x,141,297,7),Color("#543f37"))
	_hud.draw_rect(Rect2(x,141,297.0*unit.hp/unit.max_hp,7),tint)
	if i >= 2 and unit.hp > 0:
		_hud.draw_rect(Rect2(x,154,297,4),Color("#543f37"))
		_hud.draw_rect(Rect2(x,154,297.0*unit.posture/unit.max_posture,4),GOLD)


func _note() -> String:
	if not turn.is_empty():
		var words: String = turn.name
		if turn.kind == "join":
			words += "   ·   两面合击"
		if turn.kind == "ward":
			words += "   ·   双人护身" if turn.target != _hand else "   ·   护身"
		if elapsed >= IMPACT:
			for hit: Dictionary in turn.hits:
				words += "     %s  −%d" % [Battle.ORDER[hit.id],hit.damage]
				if hit.hp == 0:
					words += "  退场"
				elif hit.broken:
					words += "  破架"
			if turn.reflect > 0:
				words += "     反震  −%d" % turn.reflect
		return words
	if _ttl > 0:
		return _hint
	if duration > 0:
		return "折檐步" if _flying else "移步"
	if _hand >= 2:
		return "少林棍阵"
	if auto:
		return "自动迎敌"
	if _forecast.is_empty():
		return "折檐步    ·    方向键选位，E 落脚" if aiming else "点格走位    ·    Tab 换目标    ·    E 近身出招"
	var hit: Dictionary = _forecast.hits[0]
	var angle: String = {"front":"正面","flank":"侧击","back":"背击"}[hit.angle]
	var start := "落脚后   " if aiming else ""
	if _forecast.kind == "join":
		start += "合击   ·   "
	var end := "余架 %d" % hit.posture
	if hit.hp == 0:
		end = "击倒"
	elif hit.broken:
		end = "破架，歇一手"
	if hit.to != model.units[hit.id].cell:
		end += "   ·   推一格"
	return "%s%s    %s    %s    损血 %d    %s" % [start,_forecast.name,Battle.ORDER[hit.id],angle,hit.damage,end]


func _bar() -> void:
	if _hand >= 2:
		Ink.wash(_hud,Rect2(42,945,1556,96),Paint.DARK)
		Ink.write(_hud,Vector2(101,1006),Battle.ORDER[_hand],32,RED)
		Ink.write(_hud,Vector2(342,1006),"破架" if _before_stunned() else _actions[0].name,29,SILK)
		Ink.write(_hud,Vector2(1088,1004),"十回合内击倒少林三人",25,GOLD,-1,true)
		Paint.action(_hud,_slot(7),"R  接管" if auto else "R  自动",auto,24,"auto")
		return
	for i in 8:
		var dim := i != 7 and not _manual()
		var lit := i == 7 and auto
		var label: String
		var seal: String
		if i < 3:
			if i >= _actions.size():
				continue
			var art: Dictionary = _actions[i]
			label = "%d  %s" % [i+1,art.name]
			seal = "skill_koumen" if _hand == 1 else art.id
			lit = i == selected
		else:
			var guard := "半响钟" if _hand == 0 else "揽雀尾"
			var light := "Q  取消" if aiming else "Q  折檐步"
			if _hand == 0 and model.jumped and not aiming:
				light = "已掠步"
			if i == 4 and _hand != 0:
				continue
			if (i == 4 and model.flights.is_empty()) or (aiming and i in [3,6]):
				dim = true
			label = ["4  "+guard,light,"E  落脚" if aiming else "E  出招","空格  待机","R  接管" if auto else "R  自动"][i-3]
			seal = ["skill_banxiangzhong","flight","confirm","wait","auto"][i-3]
			lit = lit or (i == 4 and aiming)
		Paint.action(_hud,_slot(i),label,lit,24,seal,dim)


func _before_stunned() -> bool:
	return turn.get("kind","") == "stun" or model.units[_hand].posture == 0


func _guide() -> void:
	_hud.draw_rect(Rect2(0,0,1920,1080),Color("#090f1a87"))
	Ink.wash(_hud,Rect2(322,191,1276,697),Paint.DARK)
	Ink.write(_hud,Vector2(444,300),"山门会武   ·   拆招",43,GOLD)
	Ink.rule(_hud,Vector2(445,329),930)
	var notes: Array = DataLoader.wudang.tactics
	for i in notes.size():
		Ink.diamond(_hud,Vector2(459,383+i*61),6,JADE,GOLD)
		Ink.write(_hud,Vector2(493,392+i*61),notes[i],28,SILK,-1,true)
	Ink.write(_hud,Vector2(455,813),"点格走位    ·    Tab 换目标    ·    E 出手    ·    F1 收起",26,GOLD,-1,true)


func _dialog(cancel: bool) -> void:
	if not cancel:
		# 交手结果只占上栏，按收招后回到山门行礼。
		var victory := model.result == "win"
		var line := "少林三人收棍，回山门答礼。" if victory else ("回合已尽" if model.round_no > model.rules.rounds else "两人皆已退场")
		Ink.wash(_hud,Rect2(224,26,1472,170),Paint.DARK)
		Ink.write(_hud,Vector2(327,132),"会武得胜" if victory else "惜败一阵",48,GOLD)
		Ink.write(_hud,Vector2(645,127),line,30,SILK,-1,true)
		Paint.action(_hud,FINISH,"E   收招",true)
		return
	_hud.draw_rect(Rect2(0,0,1920,1080),Color("#0c101ca0"))
	Ink.wash(_hud,Rect2(428,355,1064,375),Paint.DARK)
	Ink.write(_hud,Vector2(440,465),"暂别擂台？",48,GOLD,1040)
	Ink.write(_hud,Vector2(440,535),"本场不计胜负。按 Esc 继续会武。",28,SILK,1040,true)
	Paint.action(_hud,CONFIRM,"E   回山门",true)
