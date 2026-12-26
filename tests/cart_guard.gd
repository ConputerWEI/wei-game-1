extends SceneTree
## godot --headless --fixed-fps 60 --path game --script "$PWD/tests/cart_guard.gd"
## 从三汊驿预设入场。走位、梆声、敌我行动和轮销全部由实战脚本处理。

const GUARD := Vector2i(5, 4)
const TO_PLAN := "enter sit hall tables hall child hall kitchen hall guess egret follow coffin plan"

var gs: Node
var battle: Node
var checks := 0
var failures := 0
var context := ""
var out := ""


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, detail: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("CART_GUARD_FAIL ", context, " ", detail)
	return ok


func _shot(name: String, delay: int) -> void:
	if out.is_empty():
		return
	for i: int in delay:
		await process_frame
	RenderingServer.force_draw(false)
	_check(root.get_texture().get_image().save_png(out.path_join(name+".png")) == OK, "capture "+name)


func _run() -> void:
	for opt: String in OS.get_cmdline_user_args():
		if opt.begins_with("--out="):
			out = opt.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(out)
	gs = root.get_node("GameState")
	var scratch := "user://cart_guard_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if not _check(DirAccess.make_dir_absolute(scratch) == OK, "isolated save directory"):
		root.get_node("BattleAudio").finish(1)
		return
	var previous: String = gs._save_dir
	gs._save_dir = scratch
	if _spawn("rescue", "rope", "TURN_BASED"):
		await _unprotected()
		for blocker: String in ["mc_shen", "ally", "auto"]:
			await _early_clear(blocker)
		await _guard_and_heal()
		await _disarm()
	for route: String in ["rescue", "ledger"]:
		for tactic: String in ["rope", "whistle"]:
			if _spawn(route, tactic, "REAL_TIME"):
				await _companion(tactic)
	if is_instance_valid(battle):
		battle.free()
	gs.reset_new_game()
	gs._save_dir = previous
	for file: String in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(file))
	_check(DirAccess.remove_absolute(scratch) == OK, "removed temporary saves")
	if failures == 0:
		print("CART_GUARD_PASS checks=", checks)
	root.get_node("BattleAudio").finish(0 if failures == 0 else 1)


func _spawn(route: String, tactic: String, mode: String) -> bool:
	context = mode + " " + route + " " + tactic
	if is_instance_valid(battle):
		battle.free()
	gs.reset_new_game()
	if not _check(gs.enter_posthouse(route) and gs.request_mode(mode).ok, "enter posthouse"):
		return false
	for action: String in (TO_PLAN + " " + tactic).split(" "):
		if not _check(gs.chapter_action(action), action):
			return false
	battle = load("res://world/qixi_bamboo.tscn").instantiate()
	battle.chapter_battle = true
	root.add_child(battle)
	return _check(battle._in_battle and not battle._auto_enabled and battle._clock.active_unit_id == "mc_shen"
		and _unit("ally").sprite_role == ("ally_su" if route == "rescue" else "ally_lu"), "manual control")


func _unit(id: String) -> Dictionary:
	return battle._get_unit(id)


func _tap(code: Key = KEY_SPACE) -> void:
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		root.push_input(key)
		Input.flush_buffered_events()


func _move(cell: Vector2i) -> void:
	var actor: String = battle._clock.active_unit_id
	if not _check(cell in battle._reachable_cells, "%s can reach %s" % [actor, cell]):
		return
	battle._on_grid_cell_clicked(cell)
	for frame in 120:
		if not battle._unit_actors[actor].marching():
			break
		await process_frame
	_check(_unit(actor).cell == cell and battle._turn_moved and not battle._unit_actors[actor].marching(),
		"%s reached %s" % [actor, cell])


func _restart() -> void:
	battle.start_ferry_battle(battle._battle_route)
	await process_frame
	_check(not battle._guarded and not battle._guard_hint.is_visible_in_tree()
		and not battle._telegraph_line.visible and not _unit("enemy_crossbow").aiming
		and _unit("cart").hp == 68 and battle._clock.gong_count == 0, "fresh attempt")


func _warning() -> void:
	_check(battle._clock.gong_count == 1 and battle._clock.active_unit_id == "mc_shen"
		and _unit("enemy_crossbow").aiming and battle._telegraph_line.visible, "one full turn to react")
	_check(battle._guard_hint.is_visible_in_tree() and not battle._guard_hint.text.strip_edges().is_empty()
		and not battle._guarded and _unit("cart").hp == 68, "visible warning precedes damage")


func _unprotected() -> void:
	context = "hold starting tiles"
	_tap()
	_tap()
	_warning()
	await _restart() # 正在瞄准时重开，上一局不能留下预警。
	for action in 4:
		_tap()
	_check(_unit("mc_shen").cell == Vector2i(4, 4) and _unit("mc_shen").hp == _unit("mc_shen").max_hp
		and not battle._guarded and _unit("cart").hp == 43, "unprotected cart loses 25")
	_check(not battle._guard_hint.is_visible_in_tree() and not battle._telegraph_line.visible, "shot clears warning")


func _early_clear(blocker: String) -> void:
	context = "both ropes cut, " + blocker
	await _restart()
	await _move(Vector2i(6, 4))
	battle._on_grid_cell_clicked(_unit("rope_0").cell)
	await _move(Vector2i(7, 5))
	battle._on_grid_cell_clicked(_unit("rope_1").cell)
	_check(battle._objective_done() and not battle._battle_over, "both ropes down before first pin")
	_warning()
	if blocker == "mc_shen":
		await _shot("01_warn",65)
	_tap(KEY_R)
	_check(battle._auto_enabled and battle._guard_hint.is_visible_in_tree(), "autoplay still shows threat")
	if blocker != "auto":
		_tap(KEY_R)
		_check(not battle._auto_enabled and battle._clock.active_unit_id == "mc_shen", "take over at warning")
		for id: String in ["mc_shen", "ally"]:
			if blocker == id:
				await _move(GUARD)
				if blocker == "mc_shen":
					await _shot("02_moved",4)
			_tap()
		_check(battle._guarded and _unit(blocker).hp == _unit(blocker).max_hp - 16
			and _unit("cart").hp == 68, "only the interceptor takes the shot")
		if blocker == "mc_shen":
			await _shot("03_hit",22)
		_tap()
		_tap()
	for frame in 420:
		if battle._battle_over and battle._end_modal.is_visible_in_tree():
			break
		await process_frame
	_check(battle._battle_over and battle._btn_return_town.is_visible_in_tree() and battle._shown_pins == 3,
		"three pins and victory")
	_check(_unit("cart").hp == (43 if blocker == "auto" else 68) and battle._guarded == (blocker != "auto"),
		"exactly one shot despite early clear")
	_check(not battle._guard_hint.is_visible_in_tree() and not battle._telegraph_line.visible, "no stale warning")
	if blocker == "mc_shen":
		await _shot("04_win",4)


func _guard_and_heal() -> void:
	context = "Su heals while standing guard"
	await _restart()
	await _move(Vector2i(7, 4))
	_tap()
	_tap()
	_warning()
	var hero := _unit("mc_shen")
	var hurt: int = hero.hp
	await _move(Vector2i(6, 4))
	_tap()
	await _move(GUARD)
	battle._skill_buttons.heal.pressed.emit()
	battle._on_grid_cell_clicked(hero.cell)
	_check(hero.hp > hurt and battle._guarded and _unit("ally").hp == _unit("ally").max_hp - 16
		and _unit("cart").hp == 68, "interception uses position, not F")


func _disarm() -> void:
	context = "break crossbow before release"
	await _restart()
	await _move(Vector2i(7, 4))
	_tap()
	_tap()
	_warning()
	await _move(Vector2i(9, 3))
	battle._skill_buttons.koumen.pressed.emit()
	battle._on_grid_cell_clicked(_unit("enemy_crossbow").cell)
	_check(not _unit("enemy_crossbow").alive, "equipped sword and Koumen break 33 posture")
	for action in 3:
		_tap()
	_check(battle._clock.gong_count == 3 and _unit("cart").hp == 68 and not battle._guarded
		and not battle._guard_hint.is_visible_in_tree() and not battle._telegraph_line.visible, "no ghost shot or re-aim")


func _companion(tactic: String) -> void:
	# 不开 R，主角只待机。即时队友必须独自找对战术目标。
	for gong in range(1, 3):
		_tap()
		for frame in 300:
			if battle._clock.active_unit_id == "mc_shen" and battle._clock.gong_count == gong:
				break
			await process_frame
		if not _check(battle._clock.gong_count == gong and not battle._auto_enabled
				and battle._clock.active_unit_id == "mc_shen", "real-time companion returned control"):
			return
	if tactic == "rope":
		_check(not _unit("rope_0").alive or not _unit("rope_1").alive, "companion cuts a rope")
	else:
		var captain := _unit("enemy_bearer")
		_check(captain.posture < captain.max_posture, "companion attacks the whistle carrier")
