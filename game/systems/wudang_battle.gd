extends RefCounted
## 先走再打。每一手将棋盘和演出所需的落点一起返回，预判、手动、托管使用相同规则。
const Hit := preload("res://systems/wudang_hit.gd")
const Flight := preload("res://systems/footwork.gd")
const BOARD := Rect2i(0,0,15,9)
const POSTS := [Vector2i(2,2),Vector2i(2,6),Vector2i(6,3),Vector2i(6,5),Vector2i(12,2),Vector2i(12,6)]
const START := Vector2i(4,4)
const POLES := [Vector2i(8,4),Vector2i(10,7),Vector2i(8,1)]
const COURIER := Vector2i(11,4)
const PURSUER := Vector2i(6,4)
const GOAL_X := BOARD.end.x - 1
const BRACE_POSTURE := 24
const AHEAD := [Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT]
const BASIC := {"name":"平斩","id":"basic","damage":25,"posture":18}
var rules: Dictionary
var hero: Dictionary
var foe: Dictionary
var arts: Array[Dictionary] = []
var perks: Dictionary
var wave := 0
var left := 0
var steps := 0
var max_steps := 0
var chase := false
var result := ""
var brace := false
var flight_ready := false
var reach := 0
var _stepped := false
var max_hp := 0
var max_posture := 0


func begin(table: Dictionary, bonus: Dictionary, slots: Array, history: Dictionary) -> void:
	wave = 0
	chase = false
	result = ""
	rules = table
	perks = history
	max_hp = int(table.hero_hp) + int(bonus.hp) + (16 if history.rescue else 0)
	max_posture = int(table.hero_posture) + (15 if not history.hidden else 0) + int(history.get("escort",false))*12
	hero = {"cell":START,"hp":max_hp,"posture":max_posture,"facing":Vector2i.RIGHT}
	max_steps = 4 + int(bonus.move) + int(history.hidden)
	arts = [BASIC.duplicate()]
	for slot: Dictionary in slots:
		arts.append(slot.duplicate())
	for art in arts:
		art.posture = int(art.posture) + int(bonus.posture)
	brace = history.learned
	_spawn()


func _spawn() -> void:
	flight_ready = perks.get("flight",true)
	reach = Flight.radius(perks.get("paper",false))
	_stepped = false
	var at: Vector2i = POLES[wave]
	if chase:
		at = COURIER
		hero.cell = PURSUER
	# 新人从空着的一侧入场，不能覆盖已经站在杆位上的主角。
	if hero.cell == at:
		at.x -= 1
	var guard := wave > 0 and not chase
	foe = {"cell":at,"hp":42 if chase else int(rules.hp),
		"posture":(36 if chase else int(rules.posture)) - (0 if perks.rescue else 7),
		"facing":Vector2i.UP if wave == 1 and not chase else Vector2i.LEFT,
		"guard":guard}
	left = int(rules.limit) - int(wave > 0 and not chase) + int(perks.bell == ("rung" if chase else "quiet"))
	steps = max_steps


func walk_paths() -> Dictionary:
	var paths := {hero.cell:[]}
	var queue: Array[Vector2i] = [hero.cell]
	for tile in queue:
		var path: Array = paths[tile]
		if path.size() >= steps:
			continue
		for direction: Vector2i in AHEAD:
			var next := tile + direction
			if not BOARD.has_point(next) or next in POSTS or next == foe.cell or paths.has(next):
				continue
			paths[next] = path + [next]
			queue.append(next)
	return paths


func move(to: Vector2i) -> Array:
	var path: Array = walk_paths().get(to,[])
	if path.is_empty() or result != "":
		return []
	hero.facing = to - (path[-2] if path.size() > 1 else hero.cell)
	hero.cell = to
	_stepped = true
	steps -= path.size()
	return path


func can_fly() -> bool:
	return flight_ready and not _stepped and result == "" and steps > 0


func _occupied() -> Dictionary:
	var occupied := {}
	for tile: Vector2i in POSTS:
		occupied[tile] = true
	occupied[foe.cell] = true
	return occupied


func flight_cells() -> Dictionary:
	if not can_fly():
		return {}
	return Flight.cells(BOARD,hero.cell,reach,_occupied())


func fly(tile: Vector2i) -> bool:
	if not can_fly() or not Flight.legal(BOARD,hero.cell,tile,reach,_occupied()):
		return false
	var delta: Vector2i = tile - hero.cell
	hero.facing = Vector2i(signi(delta.x),0) if absi(delta.x) >= absi(delta.y) else Vector2i(0,signi(delta.y))
	hero.cell = tile
	_stepped = true
	flight_ready = false
	steps = 0
	return true


func preview(index: int, at: Vector2i) -> Dictionary:
	if index < 0 or index >= arts.size() or result != "" or not BOARD.has_point(at) or at in POSTS or at.distance_squared_to(foe.cell) != 1:
		return {}
	var actor := hero.duplicate()
	actor.cell = at
	var art := arts[index]
	# 末拨吃过侧背一击，仍留着守势。回身后的正面接招才护索，叩门照常破守。
	var covered: bool = (wave == 2 and not chase and foe.guard and foe.hp < rules.hp
		and at - foe.cell == foe.facing and art.id != "skill_koumen")
	if covered:
		# 按带配装的削架量向上取半，再由命中规则按余架截断。
		art = art.duplicate()
		art.posture = ceili(float(art.posture) * 0.5)
	var hit := Hit.resolve(actor,foe,art,art.get("rank",1),foe.guard)
	hit.covered = covered
	var target: Vector2i = foe.cell + (foe.cell - at) * int(hit.push)
	var blocked_by_post := target in POSTS
	if not BOARD.has_point(target) or blocked_by_post:
		target = foe.cell
	hit.to = target
	# 最后一拨系了副索。拨离直线不足以断索，必须破架、缴杆或击倒。
	if hit.disarm and (chase or wave == 2 or hit.posture > 8):
		hit.disarm = false
		hit.note = "叩门 · 破架" if hit.breaks else ("叩门 · 破守削架" if foe.guard else "叩门 · 削架")
	hit.stops = hit.hp == 0 or hit.breaks or hit.disarm or (not chase and wave < 2 and target.y != POLES[wave].y)
	if not chase and wave < 2 and not hit.stops and hit.angle == "front" and art.id == "skill_koumen":
		hit.note = "叩门 · 余架 %d，压至 8 才能缴杆" % hit.posture
	if hit.stops and hit.breaks and not hit.disarm:
		hit.note = art.name + " · 破架"
	elif hit.covered and not hit.stops:
		hit.note = "回身护索 · 换侧或叩门"
	elif hit.push and target == foe.cell:
		hit.note = "木桩挡住去路" if blocked_by_post else "抵墙 · 无法击退"
	elif hit.push and wave == 2 and not chase and not hit.stops:
		hit.note = "副索未断 · 须破架或击倒"
	return hit


func choose() -> Dictionary:
	var best := -10000
	var decision := {"cell":hero.cell,"index":-1,"fly":false}
	var paths := walk_paths()
	for tile: Vector2i in paths:
		var measure := -roundi(tile.distance_to(foe.cell)*10)
		if measure > best:
			best = measure
			decision = {"cell":tile,"index":-1,"fly":false}
	# 近战只有四个候选出手位。走得到就省下轻功，不为每个空格重复演算。
	var landings := flight_cells()
	# 半响钟每战仅一次。最后一手能扛住反击、能拦下这拨且没有普通解时才用。
	var urgent: bool = result == "" and brace and not chase and left == 1 \
		and hero.hp > ceili(float(rules.power) * 0.5) and (wave < 2 or foe.posture <= BRACE_POSTURE)
	var fallback: Dictionary = {}
	var nearest := INF
	for direction: Vector2i in AHEAD:
		var tile: Vector2i = foe.cell + direction
		var leap := not paths.has(tile)
		if leap and not landings.has(tile):
			continue
		if urgent:
			# 先留在原位或找最短步行路，走不到才飞到最近的相邻格。
			var distance := max_steps + tile.distance_to(hero.cell) if leap else float(paths[tile].size())
			if distance < nearest:
				nearest = distance
				fallback = {"cell":tile,"index":3,"fly":leap}
		for i in arts.size():
			var hit := preview(i,tile)
			if hit.is_empty():
				continue
			if hit.stops:
				urgent = false
			var cost := 12 if leap else int(paths[tile].size())*2
			var score := int(hit.stops)*400 + int(hit.damage) + int(hit.posture_loss) - cost
			if score > best:
				best = score
				decision = {"cell":tile,"index":i,"fly":leap}
	return fallback if urgent and not fallback.is_empty() else decision


func act(index: int) -> Dictionary:
	if result != "" or index < -1 or index > 3 or (index == 3 and (not brace or chase or hero.cell.distance_squared_to(foe.cell) != 1)):
		return {}
	var turn := {"after":foe.cell,"from":foe.cell,"to":foe.cell,"counter":0,"note":"静候","event":"wait","hero":hero.cell,
		"advance":false,"bell":false,"hit":{},"stagger":false,"chase":chase}
	var guarding := index == 3
	if index >= 0 and not guarding:
		var hit := preview(index,hero.cell)
		if hit.is_empty():
			return {}
		turn.hit = hit
		turn.event = arts[index].id
		turn.note = hit.note if hit.note != "" else arts[index].name
		hero.facing = foe.cell - hero.cell
		if hit.angle == "front":
			foe.guard = false
		foe.cell = hit.to
		turn.to = foe.cell
		turn.after = foe.cell
		foe.hp = hit.hp
		foe.posture = hit.posture
		if hit.stops:
			return _repel(turn)
	elif guarding:
		brace = false
		turn.event = "guard"
		turn.note = "半响钟 · 卸劲回震"
	# 持杆人反击后会转向。守式在下次正面冲击时卸力，并把杆头反送回去。
	left -= 1
	_stepped = false
	steps = max_steps
	if not chase:
		var delta: Vector2i = hero.cell - foe.cell
		foe.facing = Vector2i(signi(delta.x),0) if absi(delta.x) >= absi(delta.y) else Vector2i(0,signi(delta.y))
		if guarding:
			hero.facing = -foe.facing
		if guarding or delta.length_squared() <= 4:
			var counter := Hit.resolve(foe,hero,{"damage":rules.power,"posture":22},1,guarding)
			hero.hp = counter.hp
			hero.posture = counter.posture
			turn.counter = counter.damage
			if hero.hp == 0:
				result = "lost"
				return turn
			if hero.posture == 0:
				steps = maxi(1,steps-2)
				hero.posture = max_posture
				turn.stagger = true
			if guarding:
				if wave == 2:
					foe.posture = maxi(0,foe.posture-BRACE_POSTURE)
					turn.note = "半响钟 · 副索牵住杆头，反震削架 %d" % BRACE_POSTURE
				if wave < 2 or foe.posture == 0:
					return _repel(turn)
		if left == 0:
			chase = true
			turn.bell = true
			_spawn()
	else:
		# 挡在前面可延缓信使，但笼边还有接应，不能无限拖延。
		var next: Vector2i = foe.cell + Vector2i.RIGHT
		if next != hero.cell and next not in POSTS and BOARD.has_point(next):
			foe.cell = next
			turn.after = next
		if left <= 0 or foe.cell.x == GOAL_X:
			result = "lost"
	return turn


func _repel(turn: Dictionary) -> Dictionary:
	turn.advance = true
	if chase:
		result = "chased"
	elif wave+1 >= rules.waves:
		result = "held"
	else:
		wave += 1
		_spawn()
	return turn
