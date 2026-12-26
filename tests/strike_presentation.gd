extends SceneTree
## 用 --fixed-fps 60 观察实战中的命中和退场。逻辑伤害即时结算，表现须等到武器落点。

var gs: Node
var battle: Node
var checks := 0
var failures := 0
var _heard: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, detail: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("STRIKE_PRESENTATION_FAIL ", detail)
	return ok


func _listen() -> void:
	_heard.clear()
	# 无头模式没有音频设备，检查实际送到播放器的采样名和时刻。
	battle._effects.sound_requested.connect(func(key: String) -> void: _heard.append(key))


func _expect(keys: Array) -> void:
	_check(_heard == keys, "sound requests %s, expected %s" % [_heard, keys])
	_heard.clear()


func _run() -> void:
	gs = root.get_node("GameState")
	var scratch := "user://strike_check_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if not _check(DirAccess.make_dir_absolute(scratch) == OK, "isolated save directory"):
		root.get_node("BattleAudio").finish(1)
		return
	var previous_dir: String = gs._save_dir
	gs._save_dir = scratch
	for route: String in ["rescue", "ledger"]:
		gs.reset_new_game()
		for id: String in ["e01_letter_pickup", "e02_inn_delivery", "e04_ambush_jade"]:
			_check(gs.submit_scene_event(id).ok, id)
		gs.current_map = "qixi_bamboo"
		if not _check(gs.request_mode("TURN_BASED").ok and gs.choose_ferry_route(route).ok, route):
			break
		battle = load("res://world/qixi_bamboo.tscn").instantiate()
		root.add_child(battle)
		_listen()
		await process_frame
		await process_frame
		if _check(battle._in_battle and battle._clock.active_unit_id == "mc_shen", route + " ready"):
			if route == "rescue":
				await _rescue()
			else:
				await _ledger()
		battle.free()
	await _workshop()
	gs.reset_new_game()
	gs._save_dir = previous_dir
	for file: String in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(file))
	_check(DirAccess.remove_absolute(scratch) == OK, "temporary saves removed")
	if failures == 0:
		print("STRIKE_PRESENTATION_PASS checks=", checks)
	root.get_node("BattleAudio").finish(0 if failures == 0 else 1)


func _baseline(unit: Dictionary) -> Dictionary:
	var actor: Node = battle._unit_actors[unit.id]
	return {"unit": unit, "cell": unit.cell, "foot": battle._cell_to_world(unit.cell),
		"offset": actor.sprite.offset, "tint": actor.sprite.modulate}


func _anchored(actor: Node, rest: Dictionary) -> bool:
	return rest.unit.cell == rest.cell and actor.position.is_equal_approx(rest.foot)


func _at_rest(actor: Node, rest: Dictionary) -> bool:
	return actor.sprite.offset.is_equal_approx(rest.offset) and actor.sprite.modulate.is_equal_approx(rest.tint)


# 浅拷贝队列，保留各次出手的独立计时。按真实落点采样，不绑定到具体帧号或像素量。
func _watch(rest: Dictionary, kinds: Array, styles: Array, keys: Array, leaving: bool = false) -> float:
	var actor: Node = battle._unit_actors[rest.unit.id]
	var cues: Array = battle._effects._active.duplicate()
	var label := "%s %s" % [rest.unit.id, kinds]
	if not _check(cues.size() == kinds.size(), label + " cue count"):
		return 0.0
	var impacts: Array[float] = []
	for i: int in cues.size():
		var cue: Dictionary = cues[i]
		_check(cue.kind == kinds[i] and cue.get("style") == styles[i], label + " " + str(styles[i]))
		var contact := float(cue.get("contact", 0.0))
		_check(contact > 0.0, label + " has windup")
		var impact := contact - float(cue.age)
		_check(i == 0 or impact > impacts[i - 1], label + " distinct contacts")
		impacts.append(impact)
	var anchored := true
	var early := false
	var struck := {}
	var labels_ok := true
	var sound_in_sync := true
	for _frame: int in 120:
		var expected := 0
		for fx: Dictionary in cues:
			expected += int(fx.age > 0.0 and fx.kind != "heal")
			expected += int(fx.age >= fx.contact)
		sound_in_sync = sound_in_sync and expected == _heard.size()
		var shown: Dictionary = rest.unit
		for fx: Dictionary in cues:
			if fx.age < fx.contact:
				shown = fx.before
				break
		labels_ok = labels_ok and not shown.is_empty() and battle._effects.readout(rest.unit).hp == shown.hp
		if actor.visible and actor.name_label.visible:
			labels_ok = labels_ok and actor.name_label.text.ends_with(" " + str(shown.hp))
		anchored = anchored and _anchored(actor, rest)
		var reacted := not _at_rest(actor, rest)
		for i: int in cues.size():
			var since := float(cues[i].age) - float(cues[i].get("contact", 0.0))
			if i == 0 and since < -1.0 / 60.0 and reacted:
				early = true
			if since >= 0.0 and since < 0.1 and reacted and actor.visible:
				struck[i] = true
		if leaving and float(cues.back().age) < float(cues.back().get("contact", 0.0)) and not actor.visible:
			early = true
		await process_frame
	_check(labels_ok, label + " nameplate HP changes at contact")
	_check(sound_in_sync, label + " no early or repeated sounds")
	_expect(keys)
	_check(anchored, label + " stays centered on original cell")
	_check(not early, label + " no early flash, offset or disappearance")
	_check(struck.size() == cues.size(), label + " visible response at every contact")
	_check(battle._effects._active.is_empty(), label + " effects drained")
	if leaving:
		_check(not actor.visible and not actor.withdrawing, label + " withdrawal complete")
	else:
		_check(actor.visible and _at_rest(actor, rest), label + " offset and tint restored")
	return float(cues.back().get("contact", 0.0))


func _rescue() -> void:
	battle._toggle_auto()
	battle._toggle_auto()
	battle._toggle_mode()
	battle._toggle_mode()
	_expect(["ui_auto", "ui_manual", "ui_mode", "ui_mode"])
	var ajiu: Dictionary = battle._get_unit("npc_ajiu")
	var hook: Dictionary = battle._get_unit("enemy_hook")
	var bow: Dictionary = battle._get_unit("enemy_crossbow")
	hook.cell = ajiu.cell + Vector2i.RIGHT
	battle._refresh_battle_visuals()
	var rest := _baseline(ajiu)
	var hp: int = ajiu.hp
	battle._run_enemy_turn(hook)
	_check(ajiu.alive and ajiu.hp < hp, "hook strikes Ajiu")
	var melee := await _watch(rest, ["enemy"], ["hook"], ["hook_cast","hook_hit"])
	_check(is_equal_approx(melee,0.075), "melee cue follows 75 ms windup")
	hp = ajiu.hp
	battle._run_enemy_turn(bow)
	_check(bow.aiming and ajiu.hp == hp and battle._effects._active.is_empty(), "aim only")
	battle._run_enemy_turn(bow)
	_check(ajiu.alive and ajiu.hp < hp and not bow.aiming, "arrow damage")
	var flight := await _watch(rest, ["enemy"], ["shot"], ["bolt_loose","bolt_hit"])
	_check(flight > melee, "distant arrow takes longer than adjacent hook")
	hp = ajiu.hp
	_check(battle._heal(battle._get_unit("ally"), ajiu) and ajiu.hp > hp, "heal Ajiu")
	await _watch(rest, ["heal"], ["heal"], ["heal"])
	var perch: Vector2i = bow.cell
	bow.cell = ajiu.cell + Vector2i.UP
	battle._refresh_battle_visuals()
	battle._run_enemy_turn(bow)
	battle._run_enemy_turn(bow)
	var close := await _watch(rest, ["enemy"], ["shot"], ["bolt_loose","bolt_hit"])
	_check(close < flight, "short arrow flight lands earlier than long one")
	bow.cell = perch
	battle._refresh_battle_visuals()
	battle._canvas_ready = true
	battle._run_enemy_turn(bow)
	battle._run_enemy_turn(bow)
	await _watch(rest, ["block"], ["shot"], ["bolt_loose","canvas"])

	# 弩箭尚在空中时强制走重试信号，覆盖旧场景延时结算与旧精灵回调。
	ajiu.hp = 1
	battle._run_enemy_turn(bow)
	battle._run_enemy_turn(bow)
	var old: Node = battle._unit_actors.npc_ajiu
	_check(battle._check_battle_end() and old.withdrawing and battle._effects.is_processing(), "pending loss")
	await process_frame
	_expect(["bolt_loose"])
	battle._btn_retry.pressed.emit()
	ajiu = battle._get_unit("npc_ajiu")
	var fresh: Node = battle._unit_actors.npc_ajiu
	_check(fresh != old and battle._assist_ready and ajiu.hp == ajiu.max_hp, "retry creates fresh actors")
	rest.unit = ajiu
	var clean := true
	for _frame: int in 120:
		clean = clean and not battle._battle_over and not battle._end_modal.visible \
			and battle._effects._active.is_empty() and fresh.visible and not fresh.withdrawing \
			and _anchored(fresh, rest) and _at_rest(fresh, rest) and ajiu.hp == ajiu.max_hp
		await process_frame
	_check(clean and not is_instance_valid(old), "no late damage, cues or results after retry")
	_expect([])
	_check(battle._effects._voices.is_empty(), "no stale playback handles after retry")

	hook = battle._get_unit("enemy_hook")
	rest = _baseline(hook)
	battle._on_grid_cell_clicked(Vector2i(7, 4))
	for _frame: int in 60:
		if not battle._unit_actors.mc_shen.marching():
			break
		await process_frame
	battle._on_grid_cell_clicked(hook.cell)
	hp = hook.hp
	battle._try_assist(hook)
	_check(hook.alive and not battle._assist_ready and hook.hp == hp, "only one assist")
	var needle := await _watch(rest, ["hit", "assist"], ["blade", "needle"],
		["blade_draw_a","blade_hit_a","needle_cast","needle_hit"])
	_check(needle > melee, "three-cell needle has flight time")


func _ledger() -> void:
	var hero: Dictionary = battle._get_unit("mc_shen")
	var bearer: Dictionary = battle._get_unit("enemy_bearer")
	var ally: Dictionary = battle._get_unit("ally")
	hero.cell = bearer.cell + Vector2i.LEFT
	ally.cell = hero.cell + Vector2i.DOWN
	battle._refresh_battle_visuals()
	var rest := _baseline(bearer)
	battle._strike(hero, bearer, root.get_node("DataLoader").martial_arts.skill_koumen)
	_check(bearer.alive and bearer.posture == 30, "Koumen weakens guard")
	await _watch(rest, ["hit"], ["thrust"], ["palm_cast","palm_hit"])
	battle._execute_skill_on(hero, bearer, "attack")
	_check(battle._battle_over and bearer.posture == 0 and not battle._assist_ready, "Lu breaks guard")
	_check(battle._unit_actors.enemy_bearer.withdrawing, "retreat begins after break")
	await _watch(rest, ["hit", "break"], ["blade", "blade"],
		["blade_draw_a","blade_hit_a","blade_draw_b","guard_break"], true)
	_check(battle._end_modal.visible, "victory after withdrawal")


func _drain(keys: Array) -> void:
	for frame in 80:
		if battle._effects._active.is_empty():
			break
		await process_frame
	_check(battle._effects._active.is_empty(), "workshop contacts complete")
	_expect(keys)


func _workshop() -> void:
	gs.reset_new_game()
	if not _check(gs.enter_posthouse("ledger") and gs.request_mode("TURN_BASED").ok, "enter workshop"):
		return
	for id: String in "enter sit hall tables hall child hall kitchen hall guess egret follow coffin plan rope".split(" "):
		if not _check(gs.chapter_action(id), "chapter " + id):
			return
	battle = load("res://world/qixi_bamboo.tscn").instantiate()
	battle.chapter_battle = true
	root.add_child(battle)
	_listen()
	var hero: Dictionary = battle._get_unit("mc_shen")
	var cart: Dictionary = battle._get_unit("cart")
	var bow: Dictionary = battle._get_unit("enemy_crossbow")
	bow.aiming = true
	battle._refresh_battle_visuals()
	battle._refresh_battle_visuals()
	_expect(["bolt_aim"])
	bow.aiming = false
	battle._fire_at_cart(bow,cart)
	await _drain(["bolt_loose","bolt_wood"])
	hero.cell = battle.GUARD_CELL
	battle._refresh_battle_visuals()
	battle._fire_at_cart(bow,cart)
	await _drain(["bolt_loose","guard"])

	# 同一条绳先受轻击再被掌力震断，第二击不能改写尚在排队的第一声。
	var rope: Dictionary = battle._get_unit("rope_0")
	battle._strike(hero,rope,{"name":"试招","damage":2,"posture":1,"push":0})
	_check(rope.alive,"first strike leaves the rope intact")
	battle._strike(hero,rope,root.get_node("DataLoader").martial_arts.skill_koumen)
	_check(not rope.alive,"second strike snaps the rope")
	await _drain(["blade_draw_a","rope_hit","palm_cast","rope_cut"])
	battle._fit_wheel()
	var fx: Dictionary = battle._effects._active.front()
	_check(is_equal_approx(fx.contact,0.11) and battle._shown_pins == 0,"hammer raised for 110 ms")
	for frame in 20:
		if fx.age >= fx.contact:
			break
		_check(_heard.is_empty() and battle._shown_pins == 0,"no premature pin impact")
		await process_frame
	_check(_heard == ["wheel_pin"] and battle._shown_pins == 1,"wheel pin and sound at same contact")
	await _drain(["wheel_pin"])

	# 单独跨过两个时点，模拟一个很慢的渲染帧，只留破防声。
	var effects: Node = battle._effects
	var sprite: Sprite3D = battle._unit_actors.cart.sprite
	effects.play_hit(Vector2.ZERO,Vector2.RIGHT,"break","",sprite)
	effects._process(0.15)
	_expect(["guard_break"])
	effects.clear()
	for style: String in ["blade","blade","thrust","thrust","follow"]:
		var follow := style == "follow"
		effects.play_hit(Vector2.ZERO,Vector2.RIGHT,"assist" if follow else "hit","",sprite,0,"blade" if follow else style)
		effects._process(0.02)
		effects._process(0.9)
	_expect(["blade_draw_a","blade_hit_a","blade_draw_b","blade_hit_b",
		"thrust","thrust_hit_a","thrust","thrust_hit_b","blade_draw_a","follow_blade"])
	battle.free()
