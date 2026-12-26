extends SceneTree
## 武当钟楼独立纯规则回归。只预载战棋，用固定参数复现站位，不读写存档或依赖单例。
const Battle := preload("res://systems/wudang_battle.gd")
const POSTS := [Vector2i(2, 2), Vector2i(2, 6), Vector2i(6, 3), Vector2i(6, 5), Vector2i(12, 2), Vector2i(12, 6)]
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
	_obstacles()
	_flight()
	_manual()
	_chase_and_loss()
	_brace_and_retry()
	_auto_brace()
	_cover()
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


func _game(rescue: bool = true, hidden: bool = false, bell: String = "", learned: bool = false,
		flight: bool = true, paper: bool = false) -> Battle:
	var b := Battle.new()
	b.begin(TABLE, GEAR[0], PAIRS[0], {"rescue": rescue, "hidden": hidden, "bell": bell,
		"learned": learned, "flight": flight, "paper": paper})
	return b


func _snapshot(b: Battle) -> Array:
	return [b.hero.duplicate(true), b.foe.duplicate(true), b.arts.duplicate(true), b.wave,
		b.left, b.steps, b.result, b.chase, b.brace, b.max_hp, b.max_posture, b.max_steps,
		b.flight_ready, b.reach, b.can_fly()]


func _frozen(b: Battle) -> void:
	var old := _snapshot(b)
	_check(b.result != "", "terminal state")
	_check(b.move(b.hero.cell + Vector2i.LEFT).is_empty(), "no movement after outcome")
	_check(b.flight_cells().is_empty() and not b.fly(Vector2i(10, 4)), "no flight after outcome")
	for index: int in [-1, 0, 1, 2, 3]:
		_check(b.preview(index, b.hero.cell).is_empty() and b.act(index).is_empty(), "no post-result action")
	_check(old == _snapshot(b), "outcome cannot be overwritten")


func _walk_and_strike() -> void:
	var b := _game()
	var start := _snapshot(b)
	_check(Battle.BOARD == Rect2i(0, 0, 15, 9) and Battle.POSTS.size() == POSTS.size(), "expanded board")
	_check(b.hero.cell == Vector2i(4, 4) and b.steps == 4, "start and base stride")
	_check(b.foe.cell == Vector2i(8, 4) and b.foe.facing == Vector2i.LEFT, "first pole")
	var paths := b.walk_paths()
	_check(paths.has(b.hero.cell) and not paths.has(b.foe.cell), "hero reachable, opponent blocks")
	for cell: Vector2i in paths:
		var prev: Vector2i = b.hero.cell
		for step: Vector2i in paths[cell]:
			_check(Battle.BOARD.has_point(step) and prev.distance_squared_to(step) == 1
				and step != b.foe.cell and step not in POSTS, "contiguous walk around posts")
			prev = step
		_check(prev == cell and paths[cell].size() <= b.steps, "reachable endpoint")
	for post: Vector2i in POSTS:
		_check(post in Battle.POSTS and not paths.has(post) and b.move(post).is_empty(), "post blocks walking")
	for bad: Vector2i in [Vector2i(-1, 4), Vector2i(15, 4), Vector2i(4, 9), b.hero.cell, b.foe.cell, Vector2i(8, 3)]:
		_check(b.move(bad).is_empty(), "reject off board, occupied, same and distant cells")
	for index: int in [-2, 0, 1, 2, 3, 4]:
		_check(b.act(index).is_empty(), "reject nonadjacent, unavailable or invalid action")
	_check(start == _snapshot(b), "invalid inputs spend nothing")
	_check(b.move(Vector2i(5, 4)) == [Vector2i(5, 4)] and b.steps == 3, "one step")
	_check(b.act(-1).counter == 0 and b.steps == 4, "wait outside counter range")
	_check(b.move(Vector2i(7, 4)).size() == 2 and b.steps == 2, "partial walk")
	_check(b.move(Vector2i(8, 3)) == [Vector2i(7, 3), Vector2i(8, 3)] and b.steps == 0, "spend remaining steps")
	_check(b.move(Vector2i(9, 3)).is_empty() and b.hero.facing == Vector2i.RIGHT, "no extra step")
	var before := _snapshot(b)
	var forecast := b.preview(1, b.hero.cell)
	_check(forecast.stops and forecast.to == Vector2i(8, 5) and forecast.push == 1, "move off the line")
	_check(before == _snapshot(b), "preview spends nothing")
	var turn := b.act(1)
	_check(turn.hit == forecast and turn.advance and turn.counter == 0, "may strike after full movement")
	_check(b.wave == 1 and b.steps == b.max_steps and b.foe.guard, "fresh second wave")
	_check(b.foe.cell == Vector2i(10, 7) and b.foe.facing == Vector2i.UP, "second pole")
	_check(b.fly(Vector2i(10, 6)), "jump to front of guarded pole")
	var guard := b.preview(1, b.hero.cell)
	_check(guard.damage == 11 and guard.push == 0 and not guard.stops and b.foe.guard, "preview never spends enemy guard")
	var actual := b.act(1)
	_check(actual.hit == guard and not b.foe.guard and b.left == 1, "only frontal contact spends guard")
	_check(b.preview(1, b.hero.cell).damage == 22, "guard only once")
	_check(b.act(2).advance and b.wave == 2, "last available action beats deadline")
	_check(b.foe.cell == Vector2i(8, 1) and b.foe.facing == Vector2i.LEFT, "third pole")
	var plan := b.choose()
	_check(plan.fly and plan.index >= 0 and b.flight_cells().has(plan.cell), "fly to reach distant last wave in time")
	_check(b.fly(Vector2i(9, 1)), "new wave restores flight")
	var tether := b.preview(1, b.hero.cell)
	_check(tether.to == Vector2i(7, 1) and not tether.stops, "secondary rope survives displacement")
	b.foe.posture = 1
	var broken := b.preview(1, b.hero.cell)
	_check(broken.breaks and broken.stops and not broken.note.contains("副索未断"), "broken tether cannot say intact")


func _obstacles() -> void:
	var b := _game()
	b.hero.cell = Vector2i(5, 3)
	var detour := b.move(Vector2i(7, 3))
	_check(detour.size() == 4 and Vector2i(6, 3) not in detour, "walk around the post")
	b.foe.cell = Vector2i(6, 4)
	_check(b.preview(1, Vector2i(6, 3)).is_empty() and b.preview(1, Vector2i(6, 5)).is_empty(), "no attack from a post")
	# 第二拨从下方打向木桩，不能因击退受阻而误判已推出钟线。
	b.wave = 1
	b._spawn()
	b.foe.cell = Vector2i(12, 7)
	b.hero.cell = Vector2i(12, 8)
	var blocked := b.preview(1, b.hero.cell)
	_check(blocked.push == 1 and blocked.to == b.foe.cell and not blocked.stops, "post blocks push")
	var turn := b.act(1)
	_check(turn.hit == blocked and turn.from == turn.to and turn.after == b.foe.cell, "post blocks actual knockback")
	_check(b.hero.cell != b.foe.cell and b.foe.cell not in POSTS, "no overlap after blocked push")
	var edge := _game()
	edge.foe.cell = Vector2i(8, 0)
	edge.hero.cell = Vector2i(8, 1)
	edge.wave = 2
	_check(edge.preview(1, Vector2i(8, -1)).is_empty(), "no off-board forecast")
	var wall := edge.preview(1, edge.hero.cell)
	_check(wall.push == 1 and wall.to == edge.foe.cell and not wall.stops, "edge blocks push")


func _flight() -> void:
	for paper: bool in [false, true]:
		var b := _game(true, false, "", false, true, paper)
		var before := _snapshot(b)
		var cells := b.flight_cells()
		var count := 0
		# 独立枚举整盘，用距离平方区分圆与方框，不调用生产侧射程算法。
		for y: int in 9:
			for x: int in 15:
				var tile := Vector2i(x, y)
				var d2 := (x - 4) * (x - 4) + (y - 4) * (y - 4)
				var legal: bool = d2 > 0 and d2 <= (64 if paper else 49) and tile not in POSTS and tile != b.foe.cell
				_check(cells.has(tile) == legal, "flight area %s paper=%s" % [tile, paper])
				count += int(legal)
		_check(count == cells.size() and before == _snapshot(b), "no off-board landings or preview costs")
		for bad: Vector2i in [b.hero.cell, b.foe.cell, Vector2i(-1, 4), Vector2i(4, 9), Vector2i(12, 5)] + POSTS:
			_check(not b.fly(bad) and before == _snapshot(b), "illegal flight leaves charge intact")
		_check(b.fly(Vector2i(12, 4)) == paper, "paper grants the eighth tile across the enemy")
		if not paper:
			_check(not b.fly(Vector2i(11, 5)) and b.fly(Vector2i(11, 4)), "radius seven exact, squared fifty outside")
		_check(b.steps == 0 and b.hero.cell == Vector2i(12 if paper else 11, 4), "landing consumes all walking")
		_check(b.left == 3 and b.flight_cells().is_empty() and not b.fly(Vector2i(9, 4)), "flight is movement only")
		_check(b.move(Vector2i(10, 4)).is_empty(), "no walk after flight")
		b.act(-1)
		_check(b.steps == 4 and b.flight_cells().is_empty() and not b.fly(Vector2i(7, 4)), "no second leap this wave")

	var jump := _game()
	_check(jump.fly(Vector2i(8, 2)), "fly across post at (6,3)")
	_check(jump.hero.cell == Vector2i(8, 2) and jump.steps == 0, "land beyond post")
	var walk := _game()
	walk.move(Vector2i(5, 4))
	walk.move(Vector2i(4, 4))
	_check(walk.steps == 2 and walk.flight_cells().is_empty() and not walk.fly(Vector2i(9, 4)), "return walk still counts")
	walk.act(-1)
	_check(walk.fly(Vector2i(9, 4)), "unused leap available on next hand")
	var forecast := walk.preview(2, walk.hero.cell)
	_check(forecast.angle == "back" and walk.act(2).hit == forecast, "strike immediately after crossing opponent")
	_check(walk.flight_cells().is_empty(), "strike does not refresh flight")
	var novice := _game(true, false, "", false, false, true)
	_check(novice.flight_cells().is_empty() and not novice.fly(Vector2i(9, 4)), "paper cannot teach flight")
	var plan := novice.choose()
	_check(not plan.fly and novice.walk_paths().has(plan.cell), "auto respects unlearned flight")
	_ring(novice)
	_check(novice.flight_cells().is_empty() and not novice.fly(Vector2i(10, 4)), "no free training on pursuit")


func _manual() -> void:
	for rescue: bool in [true, false]:
		for hidden: bool in [true, false]:
			var b := _game(rescue, hidden, "quiet")
			_check(b.left == 4 and b.foe.posture == (42 if rescue else 35), "quiet buys time, ledger weakens enemy")
			for spot: Vector2i in [Vector2i(7, 4), Vector2i(10, 6), Vector2i(7, 1)]:
				var arrived := b.fly(spot) if b.wave > 0 else not b.move(spot).is_empty()
				_check(arrived and b.hero.cell == spot, "manual front approach")
				var hit := b.preview(2, spot)
				var can_disarm := not rescue and b.wave < 2
				_check(hit.disarm == can_disarm and hit.stops == can_disarm and hit.angle == "front", "no instant full stance disarm")
				var turn := b.act(2)
				_check(turn.hit == hit and turn.advance == can_disarm and not turn.bell, "preview agrees with action")
				if not can_disarm:
					_check(not b.foe.guard and b.act(0).advance, "second strike after guard drops")
			_check(b.result == "held" and not b.chase and b.hero.hp < b.max_hp, "third pole demands a follow up")
			_frozen(b)
	for remain: int in [8, 9]:
		var boundary := _game()
		boundary.foe.posture = remain + 30
		boundary.move(Vector2i(7, 4))
		_check(boundary.preview(2, boundary.hero.cell).disarm == (remain <= 8), "disarm threshold inclusive")
	var guard := _game(true, true, "", true)
	guard.wave = 2
	guard._spawn()
	_check(guard.fly(Vector2i(7, 1)), "guard from a flight landing")
	var echo := guard.act(3)
	_check(echo.counter == 12 and guard.foe.posture == 18 and not echo.advance and guard.act(0).advance, "brace cannot bypass tether")
	# 正好站在下一波默认入场格时，后来的敌人应向旁边错开一格。
	var occupied := _game()
	occupied.hero.cell = Vector2i(10, 7)
	occupied.foe.cell = Vector2i(11, 7)
	occupied.foe.posture = 1
	_check(occupied.act(0).advance and occupied.foe.cell == Vector2i(9, 7), "new spawn avoids hero")
	var counter := _game()
	counter.move(Vector2i(6, 4))
	counter.hero.posture = 22
	var stagger := counter.act(-1)
	_check(stagger.stagger and counter.steps == 2 and counter.hero.posture == counter.max_posture, "posture exactly exhausted")
	_check(counter.hero.hp == counter.max_hp - 23 and counter.left == 2, "counter fully resolves before next hand")
	_check(counter.fly(Vector2i(9, 4)), "stagger reduces steps but does not count as a walk")


func _ring(b: Battle) -> void:
	# 走开并等到最后一手，真实触发撞钟，避免直接伪造追击状态。
	var trained := bool(b.perks.get("flight", true))
	if trained:
		_check(b.fly(Vector2i(0, 4)), "spend flight before bell")
	else:
		_check(b.move(Vector2i(0, 4)).size() == 4, "walk out of reach")
	var limit := b.left
	for n: int in limit:
		var wait := b.act(-1)
		_check(wait.get("bell", false) == (n == limit - 1), "ring exactly on deadline")
		_check(wait.get("counter", -1) == 0, "distant waiting avoids counter")
	_check(b.chase and b.result == "" and b.wave == 0, "ring enters chase, not loss")
	_check(b.hero.cell == Vector2i(6, 4) and b.foe.cell == Vector2i(11, 4), "pursuit starts on slope")
	_check(b.flight_cells().has(Vector2i(12, 4)) == trained, "refresh learned flight on pursuit")
	_check(b.left == (4 if b.perks.bell == "rung" else 3) and not b.foe.guard, "rung buys chase turn")


func _chase_and_loss() -> void:
	var b := _game(true, false, "rung", true)
	_ring(b)
	b.move(Vector2i(10, 4))
	var old := _snapshot(b)
	_check(b.act(3).is_empty() and _snapshot(b) == old, "no brace against messenger")
	var hit := b.preview(2, b.hero.cell)
	_check(not hit.disarm and not hit.stops and hit.posture == 6, "unarmed messenger cannot be disarmed")
	var palm := b.act(2)
	_check(palm.hit == hit and palm.counter == 0 and palm.chase, "messenger runs, does not retaliate")
	_check(palm.to == Vector2i(11, 4) and palm.after == Vector2i(12, 4) and palm.after == b.foe.cell,
		"strike cell and final messenger cell")
	b.move(Vector2i(11, 4))
	var caught := b.act(0)
	_check(caught.advance and caught.hit.breaks and b.result == "chased", "finish with basic hit")
	_frozen(b)

	var ledger := _game(false)
	_ring(ledger)
	ledger.move(Vector2i(10, 4))
	var short := ledger.act(2)
	_check(short.hit.breaks and not short.hit.disarm and ledger.result == "chased", "ledger reduces messenger posture to 29")

	var pushed := _game()
	_ring(pushed)
	pushed.move(Vector2i(10, 4))
	var push := pushed.act(1)
	_check(push.from == Vector2i(11, 4) and push.to == Vector2i(12, 4) and push.after == Vector2i(13, 4),
		"push then flight are separate steps")
	var escape := pushed.act(-1)
	_check(escape.after == Vector2i(14, 4) and pushed.left > 0 and pushed.result == "lost", "cage beats remaining time")
	_frozen(pushed)

	var blocked := _game(true, true, "rung")
	_ring(blocked)
	blocked.move(Vector2i(10, 4))
	blocked.act(-1)
	_check(blocked.fly(Vector2i(14, 4)), "leap over the courier to block the cage")
	blocked.act(-1)
	_check(blocked.foe.cell == Vector2i(13, 4) and blocked.left == 2, "messenger nearing cage")
	var stay := blocked.act(-1)
	_check(stay.after == stay.from and blocked.foe.cell == Vector2i(13, 4) and blocked.left == 1, "block flight")
	_check(blocked.result == "", "blocking buys one action")
	blocked.act(-1)
	_check(blocked.result == "lost" and blocked.left == 0 and blocked.foe.cell.x == 13, "cannot stall forever")

	var final_hit := _game()
	_ring(final_hit)
	final_hit.act(-1)
	final_hit.act(-1)
	_check(final_hit.left == 1 and final_hit.foe.cell.x == 13, "last chance")
	_check(final_hit.fly(Vector2i(12, 4)), "cross six tiles on the final hand")
	final_hit.foe.hp = 25
	_check(final_hit.act(0).advance and final_hit.result == "chased", "exact lethal before cage")


func _brace_and_retry() -> void:
	var b := _game(true, true, "", true)
	var old := _snapshot(b)
	_check(b.act(3).is_empty() and _snapshot(b) == old, "no remote brace")
	_check(b.move(Vector2i(7, 3)).size() == 4, "stand diagonally before bracing")
	old = _snapshot(b)
	_check(b.act(3).is_empty() and _snapshot(b) == old, "diagonal not adjacent, no charge spent")
	b.move(Vector2i(8, 3))
	var turn := b.act(3)
	_check(turn.event == "guard" and turn.counter == 12 and turn.advance, "adjacent guard redirects one wave")
	_check(not b.brace and b.wave == 1 and b.hero.hp == b.max_hp - 12, "one charge consumed")
	_check(b.hero.posture == b.max_posture - 22, "brace halves hp loss only")
	_check(b.move(Vector2i(10, 6)).size() == 5, "reach second pole before testing spent brace")
	old = _snapshot(b)
	_check(b.act(3).is_empty() and _snapshot(b) == old, "cannot brace twice")
	var novice := _game()
	novice.move(Vector2i(7, 4))
	_check(novice.act(3).is_empty(), "not learned yet")

	var last := _game(false, true, "", true)
	last.move(Vector2i(7, 4))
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
	_check(retry.fly(Vector2i(7, 4)), "default flight renewed after defeat")
	_check(retry.act(2).advance and retry.wave == 1, "new attempt playable")
	retry.begin(TABLE, GEAR[0], PAIRS[0], history)
	_check(_snapshot(retry) == _snapshot(_game(false, true, "rung")), "begin resets advanced wave")


func _replay(learned: bool = true) -> Battle:
	# 救人线，叩门一阶余架 12，归帆背击 48，满血满架时两招都不能直接拦下。
	var b := Battle.new()
	b.begin(TABLE, GEAR[0], PAIRS[2], {"rescue": true, "hidden": false, "bell": "", "learned": learned})
	return b


func _auto_brace() -> void:
	var b := _replay()
	b.act(-1)
	_check(b.left == 2 and b.choose().index != 3, "save brace before deadline")
	b.act(-1)
	var before := _snapshot(b)
	var plan := b.choose()
	_check(before == _snapshot(b) and b.choose() == plan, "planning brace is deterministic and free")
	_check(plan.index == 3 and not plan.fly and plan.cell == Vector2i(7, 4), "walk to emergency brace")
	_check(b.move(plan.cell).size() == 3, "shortest approach before brace")
	_check(b.choose() == plan, "already adjacent, stay in place")
	var saved := b.act(plan.index)
	_check(saved.event == "guard" and saved.counter == 12 and saved.advance and not saved.bell, "save before the bell")
	_check(b.wave == 1 and not b.chase and not b.brace, "one emergency charge spent")
	b.act(-1)
	_check(b.left == 1 and b.choose().index != 3, "no second emergency charge")

	var far := _replay()
	far.wave = 1
	far._spawn()
	far.act(-1)
	plan = far.choose()
	_check(plan.index == 3 and plan.fly and plan.cell == Vector2i(9, 7), "fly only when walking cannot reach")
	_check(far.fly(plan.cell) and far.steps == 0, "execute emergency leap")
	far.hero.hp = 12
	_check(far.choose().index != 3, "do not brace into a lethal counter")
	far.hero.hp = 13
	_check(far.choose().index == 3 and not far.choose().fly, "survive by one after landing")
	var echo := far.act(plan.index)
	_check(echo.advance and far.hero.hp == 1 and far.wave == 2 and not far.brace, "brace after flight")

	var ordinary := _game(true, false, "", true)
	ordinary.left = 1
	plan = ordinary.choose()
	_check(plan.index == 1 and plan.fly and ordinary.preview(plan.index, plan.cell).stops,
		"ordinary stop by flying beats a walkable brace")
	_check(ordinary.fly(plan.cell) and ordinary.act(plan.index).advance and ordinary.brace, "keep charge after normal stop")
	var novice := _replay(false)
	novice.left = 1
	_check(novice.choose().index != 3, "not learned")
	var stranded := _replay()
	stranded.left = 1
	_check(stranded.fly(Vector2i(0, 4)) and stranded.choose().index == -1, "no emergency from out of range")
	var courier := _game(true, false, "", true)
	_ring(courier)
	courier.act(-1)
	courier.act(-1)
	_check(courier.left == 1 and courier.brace and courier.choose().index != 3, "no brace during pursuit")

	var rope := _replay()
	rope.wave = 2
	rope._spawn()
	rope.left = 1
	rope.foe.posture = 31
	_check(rope.choose().index != 3, "brace cannot stop an intact tether")
	rope.foe.posture = 24
	plan = rope.choose()
	_check(plan.index != 3 and rope.preview(plan.index, plan.cell).breaks, "ordinary break beats brace on final wave")
	# 正式双招必有一式至少削架 24。仅留拨雨，独立压测反震 24 的严格边界。
	rope.arts.remove_at(1)
	rope.arts[1] = BO.duplicate()
	rope.foe.posture = 25
	_check(rope.choose().index != 3, "one posture too much for brace")
	rope.foe.posture = 24
	plan = rope.choose()
	_check(plan.index == 3 and plan.fly and rope.fly(plan.cell), "brace can break exactly 24 posture")
	_check(rope.act(plan.index).advance and rope.result == "held", "auto brace can finish the final wave")
	_frozen(rope)


func _cover() -> void:
	var b := _game()
	b.wave = 2
	b._spawn()
	var front := b.preview(0, Vector2i(7, 1))
	_check(not front.covered and front.damage == 13 and front.posture_loss == 18, "first frontal hit only halves damage")
	_check(b.fly(Vector2i(8, 2)), "land below final pole")
	var first := b.act(2)
	_check(not first.hit.covered and first.hit.angle == "flank" and not first.advance, "first flank is unmodified")
	_check(b.left == 1 and b.foe.guard and b.foe.facing == Vector2i.DOWN and b.foe.posture == 12, "turn back under guard")
	var old := _snapshot(b)
	var plain := b.preview(0, b.hero.cell)
	_check(plain.covered and plain.damage == 13 and plain.posture_loss == 9 and plain.posture == 3,
		"halve raw posture before clipping to the twelve remaining")
	_check(not plain.stops and not plain.breaks and plain.note == "回身护索 · 换侧或叩门", "show counterplay on failed stop")
	var push := b.preview(1, b.hero.cell)
	_check(push.covered and push.posture_loss == 8 and push.push == 0, "odd posture rounds up and guard blocks push")
	var palm := b.preview(2, b.hero.cell)
	_check(not palm.covered and palm.breaks and palm.stops and palm.note == "叩门 · 破架", "palm bypasses cover")
	var side := b.preview(0, Vector2i(9, 1))
	_check(not side.covered and side.breaks and side.stops and side.posture_loss == 12, "switching side restores break")
	var plan := b.choose()
	_check(b.preview(plan.index, plan.cell).stops and old == _snapshot(b), "auto finds clean stop without spending it")
	var turn := b.act(0)
	_check(turn.hit == plain and turn.bell and b.chase, "repeating basic at the deadline rings the bell")
	_check(not b.preview(0, Vector2i(10, 4)).covered, "no cover during pursuit after third wave")

	var edge := _game()
	edge.wave = 2
	edge._spawn()
	edge.foe.hp = 43
	edge.foe.posture = 9
	var at := Vector2i(7, 1)
	var broken := edge.preview(0, at)
	_check(broken.covered and broken.breaks and broken.stops and broken.note == "平斩 · 破架", "exact break keeps note")
	edge.foe.hp = 13
	edge.foe.posture = 10
	var lethal := edge.preview(0, at)
	_check(lethal.covered and lethal.hp == 0 and lethal.stops and not lethal.breaks and lethal.note == front.note,
		"exact lethal preserves normal hit note")
	edge.foe.guard = false
	_check(not edge.preview(0, at).covered, "no protection after guard was spent")
	edge.wave = 1
	edge._spawn()
	edge.foe.hp = 43
	var second := edge.preview(0, Vector2i(10, 6))
	_check(not second.covered and second.posture_loss == 18, "second wave never protects the tether")

	var geared := Battle.new()
	geared.begin(TABLE, GEAR[2], PAIRS[2], {"rescue": true, "hidden": false, "bell": "", "learned": false})
	geared.wave = 2
	geared._spawn()
	geared.foe.hp = 52
	_check(geared.fly(at), "reach wounded guard")
	var sword := geared.preview(2, at)
	_check(sword.covered and sword.posture_loss == 18 and geared.arts[2].posture == 35, "include gear once, round 35 to 18")
	_check(geared.act(2).hit == sword and not geared.foe.guard, "actual covered hit consumes guard")
	_check(not geared.preview(2, at).covered and geared.arts[2].posture == 35, "no repeated cover or loadout mutation")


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
							_check(b.max_steps == 4 + int(gear.move) + int(hidden), "mobility " + label)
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
		if not _check(choice.get("fly") is bool and index >= -1 and index < b.arts.size(), "legal plan " + label):
			return
		var forecast := b.preview(index, pos)
		var old_steps := b.steps
		if choice.fly:
			if not _check(b.flight_cells().has(pos) and b.fly(pos) and b.steps == 0, "planned leap " + label):
				return
		else:
			if not _check(b.walk_paths().has(pos), "planned walk reachable " + label):
				return
			var path := b.move(pos)
			if not _check(b.steps == old_steps - path.size(), "planned walk cost " + label):
				return
		if not _check(b.hero.cell == pos and pos not in POSTS, "execute at chosen cell " + label):
			return
		var turn := b.act(index)
		if not _check(not turn.is_empty(), "live auto action " + label):
			return
		_check(turn.hit == forecast, "plan and impact identical " + label)
		_check(Battle.BOARD.has_point(b.hero.cell) and Battle.BOARD.has_point(b.foe.cell) and b.hero.cell != b.foe.cell
			and b.hero.cell not in POSTS and b.foe.cell not in POSTS, "board bounds and distinct cells")
		_check(b.hero.hp >= 0 and b.foe.hp >= 0 and b.foe.posture >= 0, "nonnegative readouts")
	_check(not b.result.is_empty(), "bounded turn count " + label)
