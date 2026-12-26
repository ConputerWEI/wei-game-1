extends RefCounted
## 先走再打。每一手将棋盘和演出所需的落点一起返回，预判、手动、托管使用相同规则。
const Hit := preload("res://systems/wudang_hit.gd")
const BOARD := Rect2i(0,0,7,4)
const LANES := [1,3,0]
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
	hero = {"cell":Vector2i(2,1),"hp":max_hp,"posture":max_posture,"facing":Vector2i.RIGHT}
	max_steps = 3 + int(bonus.move) + int(history.hidden)
	arts = [BASIC.duplicate()]
	for slot: Dictionary in slots:
		arts.append(slot.duplicate())
	for art in arts:
		art.posture = int(art.posture) + int(bonus.posture)
	brace = history.learned
	_spawn()


func _spawn() -> void:
	var at := Vector2i(4,LANES[wave])
	if chase:
		at = Vector2i(3,2)
		hero.cell = Vector2i(1,2)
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
			if not BOARD.has_point(next) or next == foe.cell or paths.has(next):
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
	steps -= path.size()
	return path


func preview(index: int, at: Vector2i) -> Dictionary:
	if index < 0 or index >= arts.size() or result != "" or not BOARD.has_point(at) or at.distance_squared_to(foe.cell) != 1:
		return {}
	var actor := hero.duplicate()
	actor.cell = at
	var art := arts[index]
	var hit := Hit.resolve(actor,foe,art,art.get("rank",1),foe.guard)
	var target: Vector2i = foe.cell + (foe.cell - at) * int(hit.push)
	if not BOARD.has_point(target):
		target = foe.cell
	hit.to = target
	# 最后一拨系了副索。拨离直线不足以断索，必须破架、缴杆或击倒。
	if hit.disarm and (chase or wave == 2 or hit.posture > 8):
		hit.disarm = false
		hit.note = "叩门 · 破架" if hit.breaks else ("叩门 · 破守削架" if foe.guard else "叩门 · 削架")
	hit.stops = hit.hp == 0 or hit.breaks or hit.disarm or (not chase and wave < 2 and target.y != LANES[wave])
	if not chase and wave < 2 and not hit.stops and hit.angle == "front" and art.id == "skill_koumen":
		hit.note = "叩门 · 余架 %d，压至 8 才能缴杆" % hit.posture
	if hit.stops and hit.breaks and not hit.disarm:
		hit.note = art.name + " · 破架"
	elif hit.push and target == foe.cell:
		hit.note = "抵墙 · 无法击退"
	elif hit.push and wave == 2 and not chase and not hit.stops:
		hit.note = "副索未断 · 须破架或击倒"
	return hit


func choose() -> Dictionary:
	var best := -10000
	var decision := {"cell":hero.cell,"index":-1}
	for tile: Vector2i in walk_paths():
		var measure := -roundi(tile.distance_to(foe.cell)*10)
		if measure > best:
			best = measure
			decision = {"cell":tile,"index":-1}
		for i in arts.size():
			var hit := preview(i,tile)
			if hit.is_empty():
				continue
			var score := int(hit.stops)*400 + int(hit.damage) + int(hit.posture_loss) - roundi(tile.distance_to(hero.cell)*3)
			if score > best:
				best = score
				decision = {"cell":tile,"index":i}
	return decision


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
					foe.posture = maxi(0,foe.posture-24)
					turn.note = "半响钟 · 副索牵住杆头，反震削架 24"
				if wave < 2 or foe.posture == 0:
					return _repel(turn)
		if left == 0:
			chase = true
			turn.bell = true
			_spawn()
	else:
		# 挡在前面可延缓信使，但笼边还有接应，不能无限拖延。
		var next: Vector2i = foe.cell + Vector2i.RIGHT
		if next != hero.cell and BOARD.has_point(next):
			foe.cell = next
			turn.after = next
		if left <= 0 or foe.cell.x == 6:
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
