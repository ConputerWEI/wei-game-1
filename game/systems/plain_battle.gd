extends RefCounted
## 六场共用一张正交棋盘。单位下标终局前后不变，气血为零即让出格子。
const CHANGE_BONUS := 3
const BOARD := Rect2i(0, 0, 15, 9)
const DIRECTIONS := [Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT]
const TABLE_PATH := "res://generated/data/battles.json"
static var _table: Dictionary = {}

var units: Array[Dictionary] = []
var current := 0
var round_no := 1
var result := ""
var paths: Dictionary = {}
var moved := false
var last_move := -1


func begin(kind: String, loadout: Dictionary, companion: String = "ally_lu") -> void:
	units.clear()
	last_move = -1
	paths.clear()
	current = 0
	round_no = 1
	moved = false
	result = ""
	if _table.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(TABLE_PATH))
		if data is Dictionary:
			_table = data
	if not _table.get("encounters", {}).has(kind) or loadout.get("arts", []).is_empty():
		result = "loss"
		return
	var hero: Dictionary = _table.hero
	_add(hero, hero.cell, 0, loadout.hp, loadout.steps, loadout.arts)
	for entry: Dictionary in _table.encounters[kind]:
		var key: String = entry.unit
		if key == "companion":
			key = "ally_su" if companion == "ally_su" else "ally_lu"
		var body: Dictionary = _table.fighters[key]
		_add(body, entry.cell, int(entry.side), int(body.hp), int(body.steps), [body.art])
	_start()


func _add(body: Dictionary, point: Array, side: int, hp: int, steps: int, slots: Array) -> void:
	# 数表读回的数值可能为浮点，复制后统一整型；不改表或玩家的装备。
	var arts: Array[Dictionary] = []
	for slot: Dictionary in slots:
		var art := slot.duplicate(true)
		for key: String in ["power", "reach", "area", "heal"]:
			art[key] = int(art.get(key, 0))
		arts.append(art)
	units.append({"id": body.id, "name": body.name, "hp": hp, "max_hp": hp,
		"cell": Vector2i(int(point[0]), int(point[1])), "side": side, "steps": steps, "arts": arts})


func at(tile: Vector2i) -> int:
	for i in units.size():
		if units[i].hp > 0 and units[i].cell == tile:
			return i
	return -1


static func distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


func _start() -> void:
	moved = false
	var actor := units[current]
	var origin: Vector2i = actor.cell
	paths = {origin: []}
	var blocked := {}
	for unit in units:
		if unit.hp > 0:
			blocked[unit.cell] = true
	# 广度优先，路径只存实际走过的格子，不含起点。
	var queue: Array[Vector2i] = [origin]
	for cell in queue:
		if paths[cell].size() >= actor.steps:
			continue
		for direction: Vector2i in DIRECTIONS:
			var dest := cell + direction
			if BOARD.has_point(dest) and not blocked.has(dest) and not paths.has(dest):
				paths[dest] = paths[cell] + [dest]
				queue.append(dest)


func move(tile: Vector2i) -> Array:
	if result != "" or moved or not paths.has(tile) or units[current].cell == tile:
		return []
	var route: Array = paths[tile]
	units[current].cell = tile
	moved = true
	paths = {tile: []}
	return route


func preview(index: int, target: int) -> Dictionary:
	if result != "" or target < 0 or target >= units.size():
		return {}
	var actor := units[current]
	var foe := units[target]
	if index < 0 or index >= actor.arts.size() or foe.hp <= 0 or actor.side == foe.side:
		return {}
	var art: Dictionary = actor.arts[index]
	if distance(actor.cell, foe.cell) > art.reach:
		return {}
	return _impact(index, target)


func change_bonus(index: int) -> int:
	if current != 0 or index < 0 or last_move < 0 or last_move == index:
		return 0
	return CHANGE_BONUS if index < units[0].arts.size() else 0


# 主目标排首位。邻敌承受变招后威力的一半，向上取整。无友伤，回复每招只算一次。
func _impact(index: int, target: int) -> Dictionary:
	var actor := units[current]
	var art: Dictionary = actor.arts[index]
	var power: int = art.power + change_bonus(index)
	var foe := units[target]
	var hits: Array[Dictionary] = [{"index": target, "damage": mini(power, foe.hp)}]
	if art.area > 0:
		var splash := ceili(power * 0.5)
		for i in units.size():
			var other := units[i]
			if other.hp > 0 and other.side != actor.side and distance(foe.cell, other.cell) == 1:
				hits.append({"index": i, "damage": mini(splash, other.hp)})
	return {"hits": hits, "heal": mini(art.heal, actor.max_hp - actor.hp)}


func act(index: int, target: int) -> Dictionary:
	if result != "":
		return {}
	var turn := {"hits": [], "heal": 0}
	if index != -1 or target != -1:
		turn = preview(index, target)
		if turn.is_empty():
			return {}
		for hit: Dictionary in turn.hits:
			units[hit.index].hp -= hit.damage
		units[current].hp += turn.heal
	# 只记主角实际完成的一手。待机中断连招，悬停、非法出招、同伴行动均不改。
	if current == 0:
		last_move = index
	_advance()
	return turn


func _advance() -> void:
	var side: int = units[current].side
	var foes_left := false
	for unit in units:
		if unit.side != side and unit.hp > 0:
			foes_left = true
			break
	if not foes_left:
		result = "win" if side == 0 else "loss"
		paths.clear()
		return
	while true:
		current = (current + 1) % units.size()
		if current == 0:
			round_no += 1
		if units[current].hp > 0:
			_start()
			return


# 先看真正扣掉的气血、能否击退对手和实际回复量；同效取最短路径。
# 只给计划，动画走完后仍须由调用方执行 move 与 act。
func choose() -> Dictionary:
	if result != "" or units.is_empty():
		return {}
	var actor := units[current]
	var plan := {"cell": actor.cell, "index": -1, "target": -1}
	var best := -1
	var closest := BOARD.size.x + BOARD.size.y
	for i in units.size():
		var foe := units[i]
		if foe.hp <= 0 or foe.side == actor.side:
			continue
		for index in actor.arts.size():
			var art: Dictionary = actor.arts[index]
			for tile: Vector2i in paths:
				var gap := distance(tile, foe.cell)
				if best < 0 and gap < closest:
					closest = gap
					plan.cell = tile
				if gap > art.reach:
					continue
				var strike := _impact(index, i)
				var score: int = strike.heal
				for hit: Dictionary in strike.hits:
					score += hit.damage
					if hit.damage == units[hit.index].hp:
						score += 30
				if score > best or (score == best and paths[tile].size() < paths[plan.cell].size()):
					best = score
					plan = {"cell": tile, "index": index, "target": i}
				# paths 按步数递增。同一目标与招式换落点不会改变伤害。
				break
	# 苏晚晴在请教场用金针保持距离。只在合法步数内退到射程边缘，
	# 同样远取最短路径，保留队友苏晚晴的跟队走法。
	if actor.side == 1 and actor.id == "ally_su" and plan.index >= 0:
		var aim: Vector2i = units[plan.target].cell
		var reach: int = actor.arts[plan.index].reach
		var farthest := distance(plan.cell, aim)
		for tile: Vector2i in paths:
			var gap := distance(tile, aim)
			if gap > farthest and gap <= reach:
				farthest = gap
				plan.cell = tile
				if gap == reach:
					break
	return plan
