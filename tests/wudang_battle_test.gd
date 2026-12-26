extends SceneTree
## 武当钟楼独立纯规则回归。只预载战棋，用固定参数复现站位，不读写存档或依赖单例。
const Battle := preload("res://systems/wudang_battle.gd")
const TABLE := {"waves": 3, "hp": 64, "posture": 42, "limit": 3, "power": 23, "hero_hp": 96, "hero_posture": 65}
const BO := {"name": "拨雨", "id": "skill_boyu", "damage": 22, "posture": 15}
const KOU := {"name": "叩门", "id": "skill_koumen", "damage": 18, "posture": 30}
const GUI := {"name": "归帆", "id": "skill_guifan", "damage": 34, "posture": 24}
const GEAR := [{"hp": 0, "move": 0, "posture": 0}, {"hp": 12, "move": 1, "posture": 4},
	{"hp": 30, "move": 2, "posture": 11}]
const PAIRS := [[BO, KOU], [KOU, BO], [KOU, GUI], [GUI, KOU], [BO, GUI], [GUI, BO]]

var checks := 0
var failures := 0
var held := 0
var chased := 0


func _initialize() -> void:
	_walk_and_strike()
	_manual()
	_chase_and_loss()
	_brace_and_retry()
	_matrix()
	if failures == 0:
		print("WUDANG_BATTLE_PASS checks=", checks, " auto_held=", held, " auto_chased=", chased)
	else:
		print("WUDANG_BATTLE_FAIL failures=", failures)
	quit(0 if failures == 0 else 1)


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 14:
			printerr("WUDANG_BATTLE_FAIL ", label)
	return ok


func _game(rescue: bool = true, hidden: bool = false, bell: String = "", learned: bool = false) -> Battle:
	var b := Battle.new()
	b.begin(TABLE, GEAR[0], PAIRS[0], {"rescue": rescue, "hidden": hidden, "bell": bell, "learned": learned})
	return b


func _snapshot(b: Battle) -> Array:
	return [b.hero.duplicate(true), b.foe.duplicate(true), b.arts.duplicate(true), b.wave,
		b.left, b.steps, b.result, b.chase, b.brace, b.max_hp, b.max_posture, b.max_steps]


func _frozen(b: Battle) -> void:
	var old := _snapshot(b)
	_check(b.result != "", "terminal state")
	_check(b.move(Vector2i(2, 2)).is_empty(), "no movement after outcome")
	for index: int in [-1, 0, 1, 2, 3]:
		_check(b.preview(index, b.hero.cell).is_empty() and b.act(index).is_empty(), "no post-result action")
	_check(old == _snapshot(b), "outcome cannot be overwritten")


func _walk_and_strike() -> void:
	var b := _game()
	var start := _snapshot(b)
	var paths := b.walk_paths()
	_check(paths.has(b.hero.cell) and not paths.has(b.foe.cell), "hero reachable, opponent blocks")
	for cell: Vector2i in paths:
		var prev: Vector2i = b.hero.cell
		for step: Vector2i in paths[cell]:
			_check(Battle.BOARD.has_point(step) and prev.distance_squared_to(step) == 1 and step != b.foe.cell,
				"contiguous walk")
			prev = step
		_check(prev == cell and paths[cell].size() <= b.steps, "reachable endpoint")
	for bad: Vector2i in [Vector2i(-1, 1), Vector2i(7, 1), Vector2i(2, 4), Vector2i(2, 1), Vector2i(4, 1), Vector2i(6, 1)]:
		_check(b.move(bad).is_empty(), "reject off board, occupied, same and distant cells")
	for index: int in [-2, 0, 1, 2, 3, 4]:
		_check(b.act(index).is_empty(), "reject nonadjacent, unavailable or invalid action")
	_check(start == _snapshot(b), "invalid inputs spend nothing")
	_check(b.move(Vector2i(3, 1)) == [Vector2i(3, 1)] and b.steps == 2, "one step")
	_check(b.move(Vector2i(4, 0)) == [Vector2i(3, 0), Vector2i(4, 0)] and b.steps == 0, "spend remaining steps")
	_check(b.move(Vector2i(5, 0)).is_empty() and b.hero.facing == Vector2i.RIGHT, "no extra step")
	var before := _snapshot(b)
	var forecast := b.preview(1, b.hero.cell)
	_check(forecast.stops and forecast.to == Vector2i(4, 2) and forecast.push == 1, "move off the line")
	_check(before == _snapshot(b), "preview spends nothing")
	var turn := b.act(1)
	_check(turn.hit == forecast and turn.advance and turn.counter == 0, "may strike after full movement")
	_check(b.wave == 1 and b.steps == b.max_steps and b.foe.guard, "fresh second wave")
	_check(b.move(Vector2i(4, 2)).size() == 2, "step to front of guarded pole")
	var guard := b.preview(1, b.hero.cell)
	_check(guard.damage == 11 and guard.push == 0 and not guard.stops and b.foe.guard, "preview never spends enemy guard")
	var actual := b.act(1)
	_check(actual.hit == guard and not b.foe.guard and b.left == 1, "only frontal contact spends guard")
	_check(b.preview(1, b.hero.cell).damage == 22, "guard only once")
	_check(b.act(2).advance and b.wave == 2, "last available action beats deadline")
	_check(b.move(Vector2i(4, 1)).size() == 1, "stand below top edge")
	var wall := b.preview(1, b.hero.cell)
	_check(wall.to == b.foe.cell and not wall.stops, "edge blocks push")
	_check(b.move(Vector2i(5, 0)).size() == 2, "behind third pole")
	var tether := b.preview(1, b.hero.cell)
	_check(tether.to == Vector2i(3, 0) and not tether.stops, "secondary rope survives displacement")
	b.foe.posture = 1
	var broken := b.preview(1, b.hero.cell)
	_check(broken.breaks and broken.stops and not broken.note.contains("副索未断"), "broken tether cannot say intact")


func _manual() -> void:
	for rescue: bool in [true, false]:
		for hidden: bool in [true, false]:
			var b := _game(rescue, hidden, "quiet")
			_check(b.left == 4 and b.foe.posture == (42 if rescue else 35), "quiet buys time, ledger weakens enemy")
			for spot: Vector2i in [Vector2i(3, 1), Vector2i(4, 2), Vector2i(3, 0)]:
				_check(not b.move(spot).is_empty(), "manual front approach")
				var hit := b.preview(2, spot)
				var can_disarm := not rescue and b.wave < 2
				_check(hit.disarm == can_disarm and hit.stops == can_disarm and hit.angle == "front", "no instant full stance disarm")
				var turn := b.act(2)
				_check(turn.hit == hit and turn.advance == can_disarm and not turn.bell, "preview agrees with action")
				if not can_disarm:
					_check(not b.foe.guard and b.act(0).advance,"second strike after guard drops")
			_check(b.result == "held" and not b.chase and b.hero.hp < b.max_hp, "third pole demands a follow up")
			_frozen(b)
	for remain in [8,9]:
		var boundary := _game()
		boundary.foe.posture = remain+30
		boundary.move(Vector2i(3,1))
		_check(boundary.preview(2,boundary.hero.cell).disarm == (remain <= 8),"disarm threshold inclusive")
	var guard := _game(true,true,"",true)
	guard.wave = 2
	guard._spawn()
	guard.move(Vector2i(3,0))
	var echo := guard.act(3)
	_check(echo.counter == 12 and guard.foe.posture == 18 and not echo.advance and guard.act(0).advance,"brace cannot bypass tether")
	# 正好站在下一波默认入场格时，后来的敌人应向旁边错开一格。
	var occupied := _game()
	occupied.hero.cell = Vector2i(4, 3)
	occupied.foe.cell = Vector2i(5, 3)
	occupied.foe.posture = 1
	_check(occupied.act(0).advance and occupied.foe.cell == Vector2i(3, 3), "new spawn avoids hero")
	var counter := _game()
	counter.hero.posture = 22
	var stagger := counter.act(-1)
	_check(stagger.stagger and counter.steps == 1 and counter.hero.posture == counter.max_posture, "posture exactly exhausted")
	_check(counter.hero.hp == counter.max_hp - 23 and counter.left == 2, "counter fully resolves before next hand")


func _ring(b: Battle) -> void:
	# 走开并等到最后一手，真实触发撞钟，避免直接伪造追击状态。
	b.move(Vector2i(0, 0))
	var limit := b.left
	for n: int in limit:
		var wait := b.act(-1)
		_check(wait.get("bell", false) == (n == limit - 1), "ring exactly on deadline")
		_check(wait.get("counter", -1) == 0, "distant waiting avoids counter")
	_check(b.chase and b.result == "" and b.wave == 0, "ring enters chase, not loss")
	_check(b.hero.cell == Vector2i(1, 2) and b.foe.cell == Vector2i(3, 2), "pursuit starts on slope")
	_check(b.left == (4 if b.perks.bell == "rung" else 3) and not b.foe.guard, "rung buys chase turn")


func _chase_and_loss() -> void:
	var b := _game(true, false, "rung", true)
	_ring(b)
	b.move(Vector2i(2, 2))
	var old := _snapshot(b)
	_check(b.act(3).is_empty() and _snapshot(b) == old, "no brace against messenger")
	var hit := b.preview(2, b.hero.cell)
	_check(not hit.disarm and not hit.stops and hit.posture == 6, "unarmed messenger cannot be disarmed")
	var palm := b.act(2)
	_check(palm.hit == hit and palm.counter == 0 and palm.chase, "messenger runs, does not retaliate")
	_check(palm.to == Vector2i(3, 2) and palm.after == Vector2i(4, 2) and palm.after == b.foe.cell,
		"strike cell and final messenger cell")
	b.move(Vector2i(3, 2))
	var caught := b.act(0)
	_check(caught.advance and caught.hit.breaks and b.result == "chased", "finish with basic hit")
	_frozen(b)

	var ledger := _game(false)
	_ring(ledger)
	ledger.move(Vector2i(2, 2))
	var short := ledger.act(2)
	_check(short.hit.breaks and not short.hit.disarm and ledger.result == "chased", "ledger reduces messenger posture to 29")

	var pushed := _game()
	_ring(pushed)
	pushed.move(Vector2i(2, 2))
	var push := pushed.act(1)
	_check(push.from == Vector2i(3, 2) and push.to == Vector2i(4, 2) and push.after == Vector2i(5, 2),
		"push then flight are separate steps")
	var escape := pushed.act(-1)
	_check(escape.after == Vector2i(6, 2) and pushed.left > 0 and pushed.result == "lost", "cage beats remaining time")
	_frozen(pushed)

	var blocked := _game(true, true, "rung")
	_ring(blocked)
	blocked.act(-1)
	blocked.act(-1)
	_check(blocked.foe.cell == Vector2i(5, 2) and blocked.left == 2, "messenger nearing cage")
	# 第一手后退至笼边的特设站位，信使不能穿过主角，时间仍照常减少。
	blocked.hero.cell = Vector2i(6, 2)
	var stay := blocked.act(-1)
	_check(stay.after == stay.from and blocked.foe.cell == Vector2i(5, 2) and blocked.left == 1, "block flight")
	_check(blocked.result == "", "blocking buys one action")
	blocked.act(-1)
	_check(blocked.result == "lost" and blocked.left == 0 and blocked.foe.cell.x == 5, "cannot stall forever")

	var final_hit := _game()
	_ring(final_hit)
	final_hit.act(-1)
	final_hit.act(-1)
	_check(final_hit.left == 1 and final_hit.foe.cell.x == 5, "last chance")
	final_hit.move(Vector2i(4, 2))
	final_hit.foe.hp = 25
	_check(final_hit.act(0).advance and final_hit.result == "chased", "exact lethal before cage")


func _brace_and_retry() -> void:
	var b := _game(true, false, "", true)
	var old := _snapshot(b)
	_check(b.act(3).is_empty() and _snapshot(b) == old, "no remote brace")
	b.move(Vector2i(3, 0))
	old = _snapshot(b)
	_check(b.act(3).is_empty() and _snapshot(b) == old, "diagonal not adjacent, no charge spent")
	b.move(Vector2i(4, 0))
	var turn := b.act(3)
	_check(turn.event == "guard" and turn.counter == 12 and turn.advance, "adjacent guard redirects one wave")
	_check(not b.brace and b.wave == 1 and b.hero.hp == b.max_hp - 12, "one charge consumed")
	_check(b.hero.posture == b.max_posture - 22, "brace halves hp loss only")
	b.move(Vector2i(4, 2))
	old = _snapshot(b)
	_check(b.act(3).is_empty() and _snapshot(b) == old, "cannot brace twice")
	var novice := _game()
	novice.move(Vector2i(3, 1))
	_check(novice.act(3).is_empty(), "not learned yet")

	var last := _game(false, true, "", true)
	last.move(Vector2i(3, 1))
	last.hero.hp = 12
	last.left = 1
	var fallen := last.act(3)
	_check(last.result == "lost" and last.hero.hp == 0 and not fallen.advance and not fallen.bell,
		"lethal counter takes precedence over guard and bell")
	_frozen(last)
	var retry := _game(true, false, "quiet", true)
	_ring(retry)
	for n: int in 3:
		retry.act(-1)
	_check(retry.result == "lost", "messenger escaped")
	var history := {"rescue": false, "hidden": true, "bell": "rung", "learned": false}
	retry.begin(TABLE, GEAR[0], PAIRS[0], history)
	_check(_snapshot(retry) == _snapshot(_game(false, true, "rung")), "begin after lost chase")
	retry.move(Vector2i(3, 1))
	_check(retry.act(2).advance and retry.wave == 1, "new attempt playable")
	retry.begin(TABLE, GEAR[0], PAIRS[0], history)
	_check(_snapshot(retry) == _snapshot(_game(false, true, "rung")), "begin resets advanced wave")


func _matrix() -> void:
	for pair: Array in PAIRS:
		for rescue: bool in [true, false]:
			for hidden: bool in [true, false]:
				for bell: String in ["", "quiet", "rung"]:
					for gear_index: int in GEAR.size():
						var slots := pair.duplicate(true)
						for art: Dictionary in slots:
							art.rank = 1 + gear_index
						var perks := {"rescue": rescue, "hidden": hidden, "bell": bell, "learned": false}
						var gear: Dictionary = GEAR[gear_index]
						var before: Array = [slots.duplicate(true), perks.duplicate(), gear.duplicate()]
						var label := "%s/%s R%d %s %s %s" % [slots[0].name, slots[1].name, gear_index + 1, rescue, hidden, bell]
						for force_chase: bool in [false, true]:
							var b := Battle.new()
							b.begin(TABLE, gear, slots, perks)
							_check(b.max_hp == 96 + int(gear.hp) + (16 if rescue else 0), "hp " + label)
							_check(b.max_posture == (65 if hidden else 80), "posture " + label)
							_check(b.max_steps == 3 + int(gear.move) + int(hidden), "mobility " + label)
							_check(b.arts[0].posture == 18 + gear.posture and b.arts[1].posture == slots[0].posture + gear.posture,
								"bonus applied once " + label)
							if force_chase:
								_ring(b)
							_run_auto(b, label)
							_check(before == [slots, perks, gear], "no mutation of loadout " + label)
							if force_chase:
								_check(b.result == "chased", "automated interception " + label)
								chased += int(b.result == "chased")
							else:
								_check(b.result == "held", "automated defense " + label)
								held += int(b.result == "held")
	_check(held == 216 and chased == 216, "full matrix of 432 encounters")


func _run_auto(b: Battle, label: String) -> void:
	for n: int in 16:
		if b.result != "":
			return
		var before := _snapshot(b)
		var choice := b.choose()
		_check(_snapshot(b) == before, "planning is read-only")
		var pos: Vector2i = choice.cell
		var index := int(choice.index)
		if not _check(b.walk_paths().has(pos) and index >= -1 and index < b.arts.size(), "legal plan " + label):
			return
		var forecast := b.preview(index, pos)
		var old_steps := b.steps
		var path := b.move(pos)
		if not _check(b.hero.cell == pos and b.steps == old_steps - path.size(), "planned walk " + label):
			return
		var turn := b.act(index)
		if not _check(not turn.is_empty(), "live auto action " + label):
			return
		_check(turn.hit == forecast, "plan and impact identical " + label)
		_check(Battle.BOARD.has_point(b.hero.cell) and Battle.BOARD.has_point(b.foe.cell) and b.hero.cell != b.foe.cell,
			"board bounds and distinct cells")
		_check(b.hero.hp >= 0 and b.foe.hp >= 0 and b.foe.posture >= 0, "nonnegative readouts")
	_check(not b.result.is_empty(), "bounded turn count " + label)
