extends SceneTree
## 从独立场次表开始，走正式的路径、预判、出手与轮转。不依赖存档或场景。
const Battle := preload("res://systems/plain_battle.gd")
const KINDS := ["ferry", "cart", "tower", "sect", "ally_lu", "ally_su"]
const SWORD := {"id":"sword", "name":"基础剑法", "kind":"sword", "power":25, "reach":2, "area":0, "heal":0, "note":""}
const FIST := {"id":"fist", "name":"基础长拳", "kind":"palm", "power":32, "reach":1, "area":0, "heal":0, "note":""}
const WIDE := {"id":"wide", "name":"试招", "kind":"finger", "power":45, "reach":5, "area":1, "heal":8, "note":"溅射回气"}
const BUILDS := [[SWORD, FIST], [SWORD], [FIST], [WIDE, FIST]]

var checks := 0
var failures := 0
var victories := 0
var shortest := 99
var longest := 0


func _initialize() -> void:
	_setups()
	_movement()
	_splash()
	_change_up()
	_turns()
	_automatic()
	if failures == 0:
		print("PLAIN_BATTLE_PASS checks=", checks, " auto_wins=", victories, " rounds=", shortest, "-", longest)
	else:
		printerr("PLAIN_BATTLE_FAIL failures=", failures)
	quit(0 if failures == 0 else 1)


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 16:
			printerr("PLAIN_BATTLE_FAIL ", label)
	return ok


func _kit(arts: Array = BUILDS[0], hp: int = 100, steps: int = 4) -> Dictionary:
	return {"hp": hp, "steps": steps, "arts": arts.duplicate(true)}


func _snapshot(b: Battle) -> Array:
	return [b.units.duplicate(true), b.paths.duplicate(true), b.current, b.round_no, b.moved, b.result]


func _setups() -> void:
	var b := Battle.new()
	for kind: String in KINDS:
		var kit := _kit()
		b.begin(kind, kit, "ally_su")
		var count := 2 if kind.begins_with("ally_") else (3 if kind == "tower" else 5)
		if not _check(b.result == "" and b.units.size() == count, kind + " party size"):
			continue
		var hero := b.units[0]
		_check(hero.id == "mc_shen" and hero.hp == 100 and hero.steps == 4, "hero gear")
		_check(b.round_no == 1 and b.current == 0 and not b.moved and b.paths.has(hero.cell), "fresh start")
		if kind in ["ferry", "cart"]:
			_check(b.units[1].id == "ally_su", "companion")
		if kind == "sect":
			_check(b.units[1].id == "host", "host")
		if kind.begins_with("ally_"):
			_check(b.units[1].id == kind, "teacher")
		var ids := {}
		for i in b.units.size():
			var unit := b.units[i]
			_check(not ids.has(unit.id) and unit.name != "", "distinct fighters")
			ids[unit.id] = true
			_check(unit.side == int(i >= (2 if count == 5 else 1)), "side")
			_check(unit.max_hp == unit.hp and unit.hp > 0 and unit.steps > 0, "vitals")
			_check(Battle.BOARD.has_point(unit.cell) and b.at(unit.cell) == i, "legal spawn")
			_check(not unit.arts.is_empty(), "fighter can strike")
			for art: Dictionary in unit.arts:
				_check(art.id != "" and art.name != "" and art.note is String, "art label")
				_check(art.kind in ["sword", "palm", "finger"] and art.area in [0, 1], "shape")
				_check(art.power > 0 and art.reach >= 1 and art.reach <= 5 and art.heal >= 0, "art stats")
		kit.arts[0].power = 1
		_check(hero.arts[0].power == 25, "battle owns a snapshot")
		b.move(Vector2i(5, 4))
		b.act(-1, -1)


func _movement() -> void:
	var b := Battle.new()
	b.begin("ferry", _kit())
	_check(b.units[1].id == "ally_lu", "default companion")
	var initial := _snapshot(b)
	for cell: Vector2i in b.paths:
		var last: Vector2i = b.units[0].cell
		var route: Array = b.paths[cell]
		for step: Vector2i in route:
			_check(Battle.BOARD.has_point(step) and b.at(step) == -1 and Battle.distance(last, step) == 1, "walkable step")
			last = step
		_check(last == cell and route.size() <= 4, "within budget")
	for invalid: Vector2i in [Vector2i(-1, 4), Vector2i(4, 4), Vector2i(4, 6), Vector2i(4, 7), Vector2i(8, 4)]:
		_check(b.move(invalid).is_empty(), "no overlap or passing through companion")
	for request: Array in [[0, 0], [1, 1], [1, 2], [0, -1], [-1, 2], [9, 2], [0, 99]]:
		_check(b.preview(request[0], request[1]).is_empty() and b.act(request[0], request[1]).is_empty(), "illegal strike")
	_check(_snapshot(b) == initial, "bad commands cost nothing")
	var landing := Vector2i(6, 4)
	_check(b.move(landing) == [Vector2i(5, 4), landing], "two steps")
	_check(b.moved and b.paths == {landing: []} and b.move(Vector2i(7, 4)).is_empty(), "one move")
	_check(b.preview(1, 2).is_empty(), "palm out of reach")
	var before := _snapshot(b)
	var plan := b.choose()
	var hit := b.preview(0, 2)
	_check(plan == {"cell":landing, "index":0, "target":2}, "take over after manual walk")
	_check(hit == {"hits":[{"index":2, "damage":25}], "heal":0}, "sword forecast")
	_check(_snapshot(b) == before and b.act(0, 2) == hit, "preview is pure and exact")
	_check(b.current == 1 and not b.moved and b.units[2].hp == 17, "next turn")
	b.begin("tower", _kit([FIST], 100, 1))
	_check(b.choose() == {"cell":Vector2i(5, 4), "index":-1, "target":-1}, "close the gap when out of range")


func _splash() -> void:
	var b := Battle.new()
	b.begin("cart", _kit([WIDE]))
	b.units[0].hp = 97
	b.units[2].hp = 13
	var expected := {"hits":[{"index":2, "damage":13}, {"index":3, "damage":23}], "heal":3}
	_check(b.preview(0, 2) == expected and b.act(0, 2) == expected, "overkill, half rounded up, capped heal")
	_check(b.at(Vector2i(9, 4)) == -1 and b.units[0].hp == 100, "defeated vacates square")
	_check(b.units[3].hp == 39 and b.units[4].hp == 38, "only adjacent enemies")
	_check(b.act(-1, -1) == {"hits":[], "heal":0} and b.current == 3, "skip fallen")
	b.begin("sect", _kit([WIDE], 100, 7))
	b.units[0].hp = 50
	b.move(Vector2i(8, 4))
	var hit := b.act(0, 2)
	_check(hit.hits.size() == 2 and hit.heal == 8 and b.units[0].hp == 58, "no friendly fire, heal once per art")
	b.begin("cart", _kit())
	b.move(Vector2i(0, 4))
	var wait := b.choose()
	_check(wait.cell == Vector2i(0, 4) and wait.index == -1 and wait.target == -1, "stranded after moving")


func _change_up() -> void:
	var b := Battle.new()
	b.begin("ally_lu", _kit([SWORD, FIST]))
	b.move(Vector2i(8,4))
	_check(b.change_bonus(1)==0 and b.act(0,1).hits[0].damage==25,"no opener bonus")
	_check(b.change_bonus(0)==0, "no teacher bonus")
	b.act(-1,-1)
	var preview := b.preview(1,1)
	_check(preview.hits[0].damage==35 and b.preview(0,1).hits[0].damage==25, "switch preview vs repeat")
	_check(b.act(1,0).is_empty() and b.preview(1,1)==preview and b.choose().index==1, "bad target does not spend bonus")
	_check(b.act(1,1)==preview,"awards exactly once")
	b.act(-1,-1)
	_check(b.change_bonus(0)==3 and b.change_bonus(1)==0, "opposite art next")
	b.act(-1,-1)
	b.act(-1,-1)
	_check(b.change_bonus(0)==0,"waiting clears change")
	b.act(0,1)
	b.begin("cart",_kit([SWORD,WIDE]))
	_check(b.last_move==-1, "replay clears change")
	b.move(Vector2i(7,4))
	b.act(0,2)
	while b.current != 0:
		b.act(-1,-1)
	var turn := b.preview(1,2)
	_check(turn.hits[1].damage==24 and turn==b.act(1,2), "splash halves adjusted power")


func _turns() -> void:
	var b := Battle.new()
	b.begin("ally_su", _kit([SWORD, FIST], 100, 3))
	b.move(Vector2i(7, 4))
	b.act(0, 1)
	var reply := b.choose()
	_check(reply.cell == Vector2i(11, 4) and reply.target == 0 and reply.index == 0, "Su opens four tiles")
	_check(b.move(reply.cell).size() == 2 and b.choose() == reply, "no second walk after retreat")
	_check(b.act(reply.index, reply.target).heal == 5, "retreat still permits needle and healing")
	_check(b.paths.has(Vector2i(10, 4)), "a three-step fighter can catch up")
	b.move(Vector2i(10, 4))
	b.act(1, 1)
	_check(b.choose().cell == Vector2i(14, 4), "second retreat stays on the board")
	b.begin("ally_lu", _kit([FIST], 1))
	for i in 24:
		b.act(-1, -1)
	_check(b.round_no == 13 and b.result == "", "no round limit")
	b.act(-1, -1)
	var plan := b.choose()
	b.move(plan.cell)
	_check(b.act(plan.index, plan.target).hits[0].damage == 1 and b.result == "loss", "defeat on last fighter")
	var terminal := _snapshot(b)
	_check(b.choose().is_empty() and b.paths.is_empty() and b.preview(0, 0).is_empty(), "terminal read")
	_check(b.move(Vector2i(5, 4)).is_empty() and b.act(-1, -1).is_empty() and _snapshot(b) == terminal, "terminal freeze")
	b.begin("ferry", _kit([FIST], 1))
	b.act(-1, -1)
	b.act(-1, -1)
	b.move(Vector2i(5, 4))
	b.act(0, 0)
	_check(b.units[0].hp == 0 and b.result == "" and b.current == 3, "ally fights on")
	b.act(-1, -1)
	b.act(-1, -1)
	_check(b.round_no == 2 and b.current == 1 and b.paths.has(Vector2i(4, 4)), "skip fallen hero and reuse tile")


func _automatic() -> void:
	var b := Battle.new()
	for kit: Array in BUILDS:
		for kind: String in KINDS:
			for ally: String in ["ally_lu", "ally_su"]:
				for hp: int in [100, 150]:
					for steps in range(3, 8):
						b.begin(kind, _kit(kit, hp, steps), ally)
						_play(b, kind)
	_check(victories == 480, "six encounters, two companions, four builds, two hp levels, five step budgets")


func _play(b: Battle, kind: String) -> void:
	for turn in 40:
		if b.result != "":
			break
		var plan := b.choose()
		if not _check(plan == b.choose() and b.paths.has(plan.cell), kind + " stable reachable plan"):
			return
		if b.units[b.current].cell != plan.cell:
			_check(not b.move(plan.cell).is_empty(), kind + " walk")
		var expected := b.preview(plan.index, plan.target) if plan.index >= 0 else {"hits":[], "heal":0}
		if not _check(not expected.is_empty() and b.act(plan.index, plan.target) == expected, kind + " valid command"):
			return
	if _check(b.result == "win" and b.round_no >= 2 and b.round_no <= 5, kind + " auto victory"):
		victories += 1
		shortest = mini(shortest, b.round_no)
		longest = maxi(longest, b.round_no)
