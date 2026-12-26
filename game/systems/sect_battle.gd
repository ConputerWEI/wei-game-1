extends RefCounted
## 山门会武。只取玩家入场时的配招与前情，切磋不改案卷或正式胜场。
const Tower := preload("res://systems/wudang_battle.gd")
const Moves := preload("res://systems/sect_moves.gd")
const Flow := Tower.Flight
const ORDER := ["沈清尘","武当知客","少林来使","左棍僧","右棍僧"]
const START := [Vector2i(4,4),Vector2i(5,6),Vector2i(8,4),Vector2i(9,2),Vector2i(9,6)]
const PASS := -1
const WARD := 3
var units: Array[Dictionary] = []
var arts: Array[Dictionary] = []
var rules: Dictionary
var current := 0
var round_no := 1
var steps := 0
var result := ""
var jumped := false
var moved := false
var reach := 0
var paths: Dictionary
var flights: Dictionary


func begin(cfg: Dictionary, tower: Tower) -> void:
	rules = cfg
	arts = tower.arts.duplicate(true)
	result = ""
	current = 0
	round_no = 1
	units.clear()
	jumped = not tower.flight_ready
	reach = tower.reach
	for i in ORDER.size():
		var hp: int = [tower.max_hp,cfg.host_hp,cfg.monk_hp,cfg.student_hp,cfg.student_hp][i]
		var points: int = tower.max_posture if i == 0 else cfg.guard
		var stride: int = tower.max_steps if i == 0 else (5 if i == 1 else 3)
		units.append({"name":ORDER[i],"hp":hp,"max_hp":hp,"cell":START[i],"stride":stride,
			"ward":false,"posture":points,"max_posture":points,"facing":Vector2i.RIGHT if i < 2 else Vector2i.LEFT})
	_start()


func _start() -> void:
	steps = 0 if current >= 2 and units[current].posture == 0 else units[current].stride
	moved = false
	_refresh()


func at(cell: Vector2i) -> int:
	for i in units.size():
		if units[i].hp > 0 and units[i].cell == cell:
			return i
	return -1


func _refresh() -> void:
	var blocked := {}
	for post: Vector2i in Tower.POSTS:
		blocked[post] = true
	for body in units:
		if body.hp > 0:
			blocked[body.cell] = true
	var origin: Vector2i = units[current].cell
	paths = {origin:[]}
	var queue: Array[Vector2i] = [origin]
	for tile in queue:
		if paths[tile].size() >= steps:
			continue
		for dir: Vector2i in Tower.AHEAD:
			var dest := tile+dir
			if Tower.BOARD.has_point(dest) and not blocked.has(dest) and not paths.has(dest):
				paths[dest] = paths[tile]+[dest]
				queue.append(dest)
	flights = Flow.cells(Tower.BOARD,origin,reach,blocked) if current == 0 and not jumped and not moved else {}


func move(dest: Vector2i, fly := false) -> Array:
	if result != "" or not (flights if fly else paths).has(dest) or units[current].cell == dest:
		return []
	var path: Array = [dest] if fly else paths[dest]
	var dir: Vector2i = dest-(units[current].cell if path.size() == 1 else path[-2])
	units[current].facing = Vector2i(signi(dir.x),0) if absi(dir.x) >= absi(dir.y) else Vector2i(0,signi(dir.y))
	units[current].cell = dest
	moved = true
	if fly:
		jumped = true
	steps = 0 if fly else steps-path.size()
	_refresh()
	return path


func actions() -> Array[Dictionary]:
	if current == 0:
		return arts
	if current == 1:
		return [{"name":"穿云掌","id":"palm","damage":rules.host_damage,"posture":rules.host_break}]
	return [{"name":"伏虎横扫","id":"sweep","damage":rules.monk_damage if current == 2 else rules.student_damage,"posture":0}]


func _opponents() -> Array:
	return [2,3,4] if current < 2 else [0,1]


func _adjacent(a: Vector2i,b: Vector2i) -> bool:
	return a.distance_squared_to(b) == 1


func preview(index: int, victim: int, origin: Vector2i) -> Dictionary:
	if result != "" or (current >= 2 and units[current].posture == 0) or not (paths.has(origin) or flights.has(origin)) or victim not in _opponents():
		return {}
	var target := units[victim]
	if target.hp <= 0 or not _adjacent(origin,target.cell):
		return {}
	var choices := actions()
	if index < 0 or index >= choices.size():
		return {}
	var art := choices[index]
	var cells: Array = [target.cell]
	if current >= 2:
		cells = Moves.sweep(origin,target.cell)
	var impacts := []
	var kind: String = art.id
	var reflected := 0
	for i: int in _opponents():
		var foe := units[i]
		if foe.hp <= 0 or foe.cell not in cells:
			continue
		var hit := {"angle":"front","damage":art.damage,"posture":foe.posture,"breaks":false,"push":0}
		var link := false
		if current < 2:
			var ally := units[1-current]
			link = ally.hp > 0 and ally.cell == foe.cell*2-origin
			hit = Tower.Hit.resolve({"cell":origin},foe,art,art.get("rank",1),false)
			if link:
				kind = "join"
		var change := Moves.resolve(foe.hp,hit.damage,foe.ward,link)
		reflected += int(change.reflected)
		var to: Vector2i = foe.cell
		if hit.push == 1 and change.hp > 0:
			var next: Vector2i = foe.cell*2-origin
			if Tower.BOARD.has_point(next) and next not in Tower.POSTS and at(next) == -1:
				to = next
		impacts.append({"id":i,"to":to,"hp":change.hp,"damage":change.taken,"reflected":change.reflected,
			"posture":hit.posture,"broken":hit.breaks,"angle":hit.angle,"ward":foe.ward})
	return {"actor":current,"target":victim,"kind":kind,"hits":impacts,"reflect":mini(units[current].hp,reflected),"name":art.name}


func act(index: int, victim := -1) -> Dictionary:
	if result != "":
		return {}
	var actor := units[current]
	var turn := {"actor":current,"target":current,"kind":"pass","hits":[],"reflect":0,"name":"收式"}
	if current >= 2 and actor.posture == 0:
		actor.posture = actor.max_posture
		turn.kind = "stun"
		turn.name = "破架 · 歇一手"
	elif index == WARD and current < 2:
		turn.kind = "ward"
		turn.name = "半响钟" if current == 0 else "揽雀尾"
		actor.ward = true
		var partner := units[1-current]
		if current == 1 and partner.hp > 0 and actor.cell.distance_squared_to(partner.cell) <= 4:
			partner.ward = true
			turn.target = 0
	elif index != PASS:
		turn = preview(index,victim,actor.cell)
		if turn.is_empty():
			return {}
		actor.facing = units[victim].cell-actor.cell
		for hit: Dictionary in turn.hits:
			var foe := units[hit.id]
			foe.hp = hit.hp
			foe.posture = hit.posture
			foe.ward = false
			foe.cell = hit.to
			if current < 2:
				foe.facing = -actor.facing
		actor.hp -= turn.reflect
	_advance()
	return turn


func _advance() -> void:
	if units[0].hp <= 0 and units[1].hp <= 0:
		result = "loss"
	elif units[2].hp <= 0 and units[3].hp <= 0 and units[4].hp <= 0:
		result = "win"
	if result == "":
		for count in units.size():
			current = (current+1)%units.size()
			if current == 0:
				round_no += 1
				for i in 2:
					units[i].ward = false
				if round_no > rules.rounds:
					result = "loss"
					break
			if units[current].hp > 0:
				_start()
				return
	paths.clear()
	flights.clear()


## 只评估目标的四个相邻落点。敌人偏好横扫两人，友军偏好击退或让对手失去一手。
func choose() -> Dictionary:
	if result != "":
		return {}
	var body := units[current]
	var plan := {"to":body.cell,"fly":false,"index":PASS,"victim":-1}
	if current >= 2 and body.posture == 0:
		return plan
	var best := -10000
	var choices := actions()
	for i: int in _opponents():
		var victim := units[i]
		if victim.hp <= 0:
			continue
		for d: Vector2i in Tower.AHEAD:
			var spot: Vector2i = victim.cell + d
			var fly := not paths.has(spot)
			if fly and not flights.has(spot):
				continue
			for index in choices.size():
				var prediction := preview(index,i,spot)
				var score := 0
				for h: Dictionary in prediction.hits:
					score += int(h.damage) + 60*int(h.hp == 0) + 17*int(h.broken)
				score -= int(prediction.reflect)+int(fly)*5
				if score > best:
					best = score
					plan = {"to":spot,"fly":fly,"index":index,"victim":i}
	if best > -10000:
		return plan
	# 本手无法近身则向最近的对手靠拢。
	var distance := 9999
	for cell: Vector2i in paths:
		for i: int in _opponents():
			if units[i].hp <= 0:
				continue
			var dist := cell.distance_squared_to(units[i].cell)
			if dist < distance:
				distance = dist
				plan.to = cell
	if current < 2:
		plan.index = WARD
	return plan
