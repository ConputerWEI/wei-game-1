extends SceneTree
## 山门会武独立回归。用战局自己的路径、预判和出手，不依赖存档与自动加载节点。
const Battle := preload("res://systems/sect_battle.gd")
const Tower := Battle.Tower
const PRACTICE := {"host_hp": 82, "host_damage": 27, "host_break": 23, "monk_hp": 84,
	"student_hp": 55, "monk_damage": 24, "student_damage": 18, "guard": 42, "rounds": 10}
const TABLE := {"waves": 3, "hp": 64, "posture": 42, "limit": 3, "power": 23, "hero_hp": 96, "hero_posture": 65}
const BO := {"name": "拨雨", "id": "skill_boyu", "damage": 22, "posture": 15}
const KOU := {"name": "叩门", "id": "skill_koumen", "damage": 18, "posture": 30}
const GUI := {"name": "归帆", "id": "skill_guifan", "damage": 34, "posture": 24}
const PAIRS := [[BO, KOU], [KOU, BO], [KOU, GUI], [GUI, KOU], [BO, GUI], [GUI, BO]]

var checks := 0
var failures := 0
var wins := 0


func _initialize() -> void:
	_movement()
	_join_and_stun()
	_sweep_and_ward()
	_fallen()
	_automatic()
	_deadline()
	if failures == 0:
		print("SECT_BATTLE_PASS checks=", checks, " auto_wins=", wins)
	else:
		printerr("SECT_BATTLE_FAIL failures=", failures)
	quit(0 if failures == 0 else 1)


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 12:
			printerr("SECT_BATTLE_FAIL ", label)
	return ok


func _tower(pair: int = 0, tier: int = 1) -> Tower:
	var tower := Tower.new()
	var slots: Array = PAIRS[pair].duplicate(true)
	var strong := tier == 2
	for skill: Dictionary in slots:
		skill.rank = 3 if strong else 1
	var gear := {"hp": 30, "move": 2, "posture": 11} if strong else {"hp": 0, "move": 0, "posture": 0}
	tower.begin(TABLE, gear, slots, {"rescue": strong, "hidden": strong, "bell": "",
		"learned": true, "flight": tier != 0, "paper": strong})
	return tower


func _game() -> Battle:
	var b := Battle.new()
	b.begin(PRACTICE, _tower())
	return b


func _snapshot(b: Battle) -> Array:
	return [b.units.duplicate(true), b.arts.duplicate(true), b.current, b.round_no, b.result, b.steps,
		b.moved, b.jumped, b.reach, b.paths.duplicate(true), b.flights.duplicate()]


func _movement() -> void:
	var b := _game()
	_check(b.current == 0 and b.round_no == 1 and b.units.size() == 5 and b.steps == 4, "opening order")
	var before := _snapshot(b)
	for tile: Vector2i in [Vector2i(6, 3), Vector2i(8, 4), Vector2i(5, 6), Vector2i(-1, 4), Vector2i(4, 4)]:
		_check(b.move(tile).is_empty() and b.move(tile, true).is_empty(), "no overlap, post or off-board landing")
	_check(b.act(2, 2).is_empty() and b.act(0, 1).is_empty() and b.act(9, 2).is_empty(), "invalid attack")
	_check(not b.preview(2, 2, Vector2i(7, 4)).is_empty(), "reachable forecast")
	_check(_snapshot(b) == before, "invalid requests and previews are free")
	var landing := Vector2i(8, 2)
	var forecast := b.preview(2, 3, landing)
	_check(not b.paths.has(landing) and b.flights.has(landing), "leap-only square past post at 6,3")
	_check(b.move(landing, true) == [landing] and b.jumped and b.steps == 0, "leap consumes movement")
	_check(b.flights.is_empty() and b.move(Vector2i(7, 2)).is_empty(), "no extra walk")
	_check(b.act(2, 3) == forecast and b.units[3].posture == 12, "strike on landing")
	for i: int in range(1, 5):
		_check(b.current == i and b.flights.is_empty(), "only hero has flight")
		b.act(Battle.PASS)
	_check(b.current == 0 and b.round_no == 2 and b.flights.is_empty(), "leap once per match")
	b.begin(PRACTICE, _tower(0, 2))
	_check(b.units.size() == 5 and b.steps == 7 and b.reach == 8 and b.flights.has(Vector2i(12, 4)), "restart with paper")
	_check(b.move(Vector2i(5, 4)).size() == 1 and b.steps == 6, "partial walk")
	_check(b.move(landing, true).is_empty() and not b.jumped, "walk excludes flight this hand")
	b.act(Battle.PASS)
	_check(b.units[1].stride == 5 and b.actions()[0].id == "palm", "host turnover")


func _join_and_stun() -> void:
	var b := _game()
	var spot := Vector2i(7, 4)
	var plain := b.preview(2, 2, spot)
	_check(plain.kind == "skill_koumen" and plain.hits[0].damage == 18 and not plain.hits[0].broken, "unlinked palm")
	b.units[1].cell = Vector2i(9, 4)
	b._start()
	var combined := b.preview(2, 2, spot)
	_check(combined.kind == "join" and combined.hits[0].damage == 26 and combined.hits[0].posture == 12,
		"opposite ally adds eight damage only")
	_check(b.preview(1, 2, spot).hits[0].to == Vector2i(8, 4), "ally blocks knockback")
	_check(b.move(spot).size() == 3 and b.act(2, 2) == combined and b.units[2].hp == 58, "join after walk")
	var reply := b.act(0, 2)
	_check(reply.kind == "join" and reply.hits[0].broken and b.units[2].posture == 0, "host breaks stance from behind")
	_check(b.current == 2 and b.units[2].hp > 0, "broken monk still present")
	var plan := b.choose()
	_check(plan.index == Battle.PASS and plan.to == b.units[2].cell and not plan.fly, "stunned AI stays put")
	var stunned := b.act(plan.index, plan.victim)
	_check(stunned.kind == "stun" and stunned.hits.is_empty() and b.units[2].posture == 42, "lose exactly one hand")
	for i: int in 4:
		b.act(Battle.PASS)
	_check(b.current == 2 and b.choose().index == 0 and b.act(0, 0).kind == "sweep", "recovered monk can attack")
	var dead := _game()
	dead.units[1].cell = Vector2i(9, 4)
	dead.units[1].hp = 0
	dead._start()
	_check(dead.preview(2, 2, spot) == plain, "fallen ally cannot join")
	_check(dead.preview(1, 2, spot).hits[0].to == Vector2i(9, 4), "fallen ally no longer blocks push")


func _pair() -> Battle:
	var b := _game()
	b.units[0].cell = Vector2i(7, 4)
	b.units[1].cell = Vector2i(7, 5)
	b._start()
	return b


func _sweep_and_ward() -> void:
	var b := _pair()
	b.act(Battle.PASS)
	b.act(Battle.PASS)
	var plan := b.choose()
	var attack := b.preview(plan.index, plan.victim, plan.to)
	_check(attack.kind == "sweep" and attack.hits.size() == 2, "AI prefers hitting both")
	_check(b.preview(0, 0, Vector2i(7, 3)).hits.size() == 1, "no second hit outside sweep line")
	var pair_hit := b.act(0, 0)
	_check(pair_hit.reflect == 0 and b.units[0].hp == 72 and b.units[1].hp == 58, "both take full damage")
	var ward := _pair()
	ward.act(Battle.PASS)
	_check(ward.act(Battle.WARD).target == 0 and ward.units[0].ward and ward.units[1].ward, "nearby host covers both")
	var old := _snapshot(ward)
	var forecast := ward.preview(0, 0, Vector2i(8, 4))
	_check(forecast.hits.size() == 2 and forecast.reflect == 24 and old == _snapshot(ward), "ward preview does not consume")
	_check(ward.act(0, 0) == forecast and ward.units[2].hp == 60, "sum both reflections")
	_check(ward.units[0].hp == 84 and ward.units[1].hp == 70 and not ward.units[0].ward and not ward.units[1].ward,
		"each ward halves one impact")
	var mixed := _pair()
	mixed.act(Battle.WARD)
	mixed.act(Battle.PASS)
	_check(mixed.act(0, 0).reflect == 12 and mixed.units[0].hp == 84 and mixed.units[1].hp == 58, "only hero guarded")
	var far := _game()
	far.act(Battle.PASS)
	_check(far.act(Battle.WARD).target == 1 and not far.units[0].ward and far.units[1].ward, "no cover past radius two")
	for i: int in 3:
		far.act(Battle.PASS)
	_check(far.round_no == 2 and not far.units[1].ward, "unused ward expires")


func _frozen(b: Battle) -> void:
	var state := _snapshot(b)
	_check(b.result != "" and b.paths.is_empty() and b.flights.is_empty() and b.choose().is_empty(), "finished board")
	_check(b.move(Vector2i(4, 4)).is_empty() and b.act(Battle.PASS).is_empty()
		and b.preview(0, 2, Vector2i(7, 4)).is_empty() and _snapshot(b) == state, "no action after result")


func _fallen() -> void:
	var b := _pair()
	b.units[0].hp = 24
	b.units[3].hp = 0
	b.act(Battle.PASS)
	b.act(Battle.PASS)
	b.act(0, 0)
	_check(b.units[0].hp == 0 and b.at(Vector2i(7, 4)) == -1 and b.current == 4, "fallen bodies skipped and tile free")
	b.act(Battle.PASS)
	_check(b.result == "" and b.round_no == 2 and b.current == 1, "host continues without hero")
	_check(b.act(Battle.WARD).target == 1 and not b.units[0].ward, "no ward for fallen partner")

	var final := _pair()
	final.units[3].hp = 0
	final.units[4].hp = 0
	final.units[2].hp = 7
	final.round_no = PRACTICE.rounds
	final.act(Battle.PASS)
	final.act(Battle.WARD)
	var counter := final.act(0, 0)
	_check(counter.reflect == 7 and final.units[2].hp == 0 and final.result == "win", "last round reflected finish capped")
	_frozen(final)

	var tie := _pair()
	for i: int in [0, 1, 2]:
		tie.units[i].hp = 12
	tie.units[3].hp = 0
	tie.units[4].hp = 0
	tie.act(Battle.PASS)
	tie.act(Battle.WARD)
	tie.act(0, 0)
	_check(tie.units[2].hp == 0 and tie.units[0].hp == 0 and tie.units[1].hp == 0 and tie.result == "loss",
		"simultaneous elimination follows friendly loss priority")
	_frozen(tie)


func _run_auto(b: Battle, label: String) -> void:
	for n: int in range(int(b.rules.rounds) * b.units.size()):
		if b.result != "":
			break
		var before := _snapshot(b)
		var choice := b.choose()
		if not _check(not choice.is_empty() and _snapshot(b) == before, "pure plan " + label):
			return
		var cell: Vector2i = choice.to
		var index: int = choice.index
		var victim: int = choice.victim
		var actor := b.current
		var strike := index != Battle.PASS and index != Battle.WARD
		var predicted := b.preview(index, victim, cell) if strike else {}
		if not _check((b.flights if choice.fly else b.paths).has(cell) and b.units[actor].hp > 0, "reachable AI " + label):
			return
		if cell != b.units[actor].cell:
			if not _check(not b.move(cell, choice.fly).is_empty(), "execute move " + label):
				return
		var turn := b.act(index, victim)
		if not _check(not turn.is_empty() and turn.actor == actor and (not strike or turn == predicted), "execute plan " + label):
			return
		var occupied := {}
		for unit: Dictionary in b.units:
			_check(unit.hp >= 0 and unit.hp <= unit.max_hp and unit.posture >= 0, "valid readouts")
			if unit.hp > 0:
				_check(Tower.BOARD.has_point(unit.cell) and unit.cell not in Tower.POSTS and not occupied.has(unit.cell), "live tile")
				occupied[unit.cell] = true
	_check(b.result != "", "bounded match " + label)


func _automatic() -> void:
	for pair: int in PAIRS.size():
		for tier: int in 3:
			var tower := _tower(pair, tier)
			var prior := tower.arts.duplicate(true)
			var b := Battle.new()
			b.begin(PRACTICE, tower)
			var label := "pair=%d tier=%d" % [pair, tier]
			_check(b.flights.is_empty() == (tier == 0), "flight history " + label)
			_run_auto(b, label)
			_check(tower.arts == prior and b.arts == prior, "immutable loadout " + label)
			if _check(b.result == "win" and b.round_no <= PRACTICE.rounds, "full auto win " + label):
				wins += 1
	_check(wins == 18, "all six pairs and three histories")
	var loss := _pair()
	loss.units[0].hp = 1
	loss.units[1].hp = 1
	loss.current = 2
	loss._start()
	_run_auto(loss, "lethal opening sweep")
	_check(loss.result == "loss" and loss.round_no == 1, "auto loss before deadline")
	_frozen(loss)


func _deadline() -> void:
	var b := _game()
	for n: int in range(int(PRACTICE.rounds) * 5):
		if not _check(b.result == "" and b.current == n % 5 and b.round_no == 1 + floori(n / 5.0), "full final round"):
			return
		b.act(Battle.PASS)
	_check(b.result == "loss" and b.units[0].hp == 96 and b.units[2].hp == 84, "timeout with both sides alive")
	_frozen(b)
	b.begin(PRACTICE, _tower())
	_check(_snapshot(b) == _snapshot(_game()), "begin resets defeat")
	var short_rules := PRACTICE.duplicate()
	short_rules.rounds = 1
	b.begin(short_rules, _tower())
	_run_auto(b, "short clock")
	_check(b.result == "loss" and (b.units[0].hp > 0 or b.units[1].hp > 0), "automatic timeout with survivors")
