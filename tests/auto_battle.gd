extends SceneTree
## 使用真实输入和场景时钟。推荐 --headless --fixed-fps 60，战前自动档写入本次专属临时目录。

var gs: Node
var checks := 0
var failures := 0
var wins := 0
var context := ""


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("AUTO_BATTLE_FAIL ", context, " ", reason)
	return ok


func _run() -> void:
	gs = root.get_node("GameState")
	var scratch := "user://auto_check_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if not _check(DirAccess.make_dir_absolute(scratch) == OK, "isolated save directory"):
		root.get_node("BattleAudio").finish(1)
		return
	var previous_dir: String = gs._save_dir
	var speed := Engine.time_scale
	gs._save_dir = scratch
	Engine.time_scale = 1.0
	await _handover()
	await _early_attack()
	Engine.time_scale = 8.0
	for mode: String in ["TURN_BASED", "REAL_TIME"]:
		for route: String in ["rescue", "ledger"]:
			await _route(mode, route)
	Engine.time_scale = speed
	gs.reset_new_game()
	gs._save_dir = previous_dir
	for file: String in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(file))
	_check(DirAccess.remove_absolute(scratch) == OK, "temporary saves removed")
	_check(wins == 12, "won %d / 12 automatic battles" % wins)
	if failures == 0:
		print("AUTO_BATTLE_PASS checks=", checks, " wins=", wins)
	root.get_node("BattleAudio").finish(0 if failures == 0 else 1)


func _ferry(mode: String, route: String) -> bool:
	gs.reset_new_game()
	for id: String in ["e01_letter_pickup", "e02_inn_delivery", "e04_ambush_jade"]:
		if not _check(gs.submit_scene_event(id).ok, id):
			return false
	gs.current_map = "qixi_bamboo"
	return _check(gs.request_mode(mode).ok and gs.choose_ferry_route(route).ok, "choose ferry")


func _spawn(chapter: bool) -> Node:
	var b: Node = load("res://world/qixi_bamboo.tscn").instantiate()
	b.chapter_battle = chapter
	root.add_child(b)
	await process_frame
	await process_frame
	_check(b._in_battle and not b._auto_enabled and b._btn_auto.is_visible_in_tree()
		and not b._btn_auto.disabled, "fresh battle starts in manual control")
	return b


func _tap_r() -> void:
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_R
		key.keycode = KEY_R
		key.pressed = down
		root.push_input(key)


func _click(point: Vector2) -> void:
	for down: bool in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = point
		mouse.global_position = point
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		mouse.pressed = down
		root.push_input(mouse, true)


func _handover() -> void:
	context = "manual ledger"
	if not _ferry("TURN_BASED", "ledger"):
		return
	var b: Node = await _spawn(false)
	var actor: Node3D = b._unit_actors.mc_shen
	var goal := Vector2i(6, 4)
	var start := actor.global_position
	var dest: Vector3 = b._cell_to_world(goal)
	var clock: Dictionary = b._clock.snapshot(b._units)
	var guard: int = actor.sprite.frame
	_click(b.camera.unproject_position(dest))
	var frames := {}
	var midway := false
	var deadline := Time.get_ticks_msec() + 4000
	for i in 240:
		await process_frame
		if not actor.marching() or Time.get_ticks_msec() >= deadline:
			break
		frames[actor.sprite.frame] = true
		var p := actor.global_position
		if start.x < p.x and p.x < dest.x and is_equal_approx(start.z, p.z):
			midway = true
	_check(midway and frames.size() >= 2, "manual move crosses intermediate positions with walking frames")
	_check(not actor.marching() and actor.global_position.is_equal_approx(dest) and actor.sprite.frame == guard,
		"manual move lands and restores guard")
	_tap_r()
	_check(b._auto_enabled and b._turn_moved and b._clock.snapshot(b._units) == clock,
		"R hands off without resetting movement, ATB, gong or active unit")
	_click(b._btn_auto.get_global_rect().get_center())
	await process_frame
	_check(not b._auto_enabled and b._turn_moved and b._clock.snapshot(b._units) == clock,
		"button restores manual control without advancing clock")
	_click(b.camera.unproject_position(b._cell_to_world(goal + Vector2i.RIGHT)))
	await process_frame
	_check(b._get_unit("mc_shen").cell == goal and not actor.marching(), "handover cannot grant another move")
	_tap_r()
	b.start_ferry_battle("ledger")
	await process_frame
	_check(not b._auto_enabled and not b._turn_moved, "retry clears autoplay on the same scene")
	b.free()


func _early_attack() -> void:
	context = "interrupted crossing"
	if not _ferry("TURN_BASED","ledger"):
		return
	var b: Node = await _spawn(false)
	var hero: Node3D = b._unit_actors.mc_shen
	var hook: Dictionary = b._get_unit("enemy_hook")
	_tap_r()
	for i in 90:
		await process_frame
		if hero.marching():
			break
	_check(hero.marching() and b._turn_moved, "autoplay starts walking")
	_tap_r()
	_check(not b._auto_enabled and hero.marching(), "handover keeps current stride")
	_click(b.camera.unproject_position(b._cell_to_world(hook.cell)))
	await process_frame
	_check(hook.hp == hook.max_hp and hero.marching() and not b._buffered.is_empty(), "early command waits for the feet")
	for i in 45:
		await process_frame
		if hook.hp < hook.max_hp:
			break
	_check(not hero.marching() and hook.hp < hook.max_hp and b._clock.active_unit_id == "ally" and b._buffered.is_empty(), "one attack after arrival")
	# 已经提交过的指令不能在重开后再生效。
	b.start_ferry_battle("ledger")
	await process_frame
	_click(b.camera.unproject_position(b._cell_to_world(Vector2i(7,4))))
	_click(b.camera.unproject_position(b._cell_to_world(hook.cell)))
	_check(not b._buffered.is_empty(),"second pending attack %s %s %s" % [b._turn_moved,b._hud_log.text,hook.cell])
	b.start_ferry_battle("ledger")
	for i in 40:
		await process_frame
	_check(b._buffered.is_empty() and b._get_unit("enemy_hook").hp == hook.max_hp and not b._turn_moved, "restart discards queued hit")
	b.free()


func _route(mode: String, route: String) -> void:
	context = mode + " " + route
	if not _ferry(mode, route):
		return
	await _fight(mode, false)
	if not _check(gs.quest_stage == "battle_won" and gs.request_turn_in().ok and gs.enter_posthouse(), "enter chapter"):
		return
	# 由真实渡口通关进入，不走会赠送武器和护腕的章节预设。
	for id: String in "enter sit hall tables hall child hall kitchen hall guess egret follow coffin plan".split(" "):
		if not _check(gs.chapter_action(id), id):
			return
	for tactic: String in ["rope", "whistle"]:
		context = mode + " " + route + " " + tactic
		if tactic == "whistle" and not _check(gs.load_slot("auto_workshop").ok, "restore tactical choice"):
			return
		if not _check(gs.chapter_action(tactic) and gs.chapter.stage == "battle", "start workshop"):
			return
		await _fight(mode, true)


func _fight(mode: String, chapter: bool) -> void:
	var b: Node = await _spawn(chapter)
	_check(gs.equipment == {"weapon":"", "armor":"", "accessory":""} and gs.unlocked_meridians.is_empty()
		and gs.equipped_arts == ["skill_boyu", "skill_koumen"], "unmodified starting loadout")
	if chapter:
		_click(b._btn_auto.get_global_rect().get_center())
	else:
		_tap_r()
	_check(b._auto_enabled, "auto enabled")
	var deadline := Time.get_ticks_msec() + 10000
	var frames := 0
	var hammer_seen := false
	var held_count := false
	while frames < 1200 and Time.get_ticks_msec() < deadline:
		await process_frame
		frames += 1
		if chapter:
			hammer_seen = hammer_seen or b._unit_actors.sang.sprite.frame == 3
			held_count = held_count or b._shown_pins < b._fittings
		if b._battle_over and b._end_modal.is_visible_in_tree():
			break
	var detail := "%s frames=%d clock=%s log=%s" % [b._end_text.text, frames, b._clock.snapshot(b._units), b._hud_log.text]
	_check(gs.combat_mode == mode and b._clock.mode == mode, "auto preserves " + mode)
	_check(b._battle_over and not b._auto_enabled, "auto stops on settlement " + detail)
	_check(not b._telegraph_line.visible and not b._cursor.visible and b._highlighted.is_empty(), "no warnings after battle")
	_check(not b._get_unit("enemy_crossbow").get("aiming",false), "aim cleared on settlement")
	var won: bool = b._btn_return_town.is_visible_in_tree() and not b._btn_retry.visible
	if chapter:
		_check(b._unit_actors.sang.role_id == "sang" and hammer_seen,"Sang has her own hammer pose")
		_check(held_count and b._shown_pins == 3 and "3/3" in b._hud_title.text,"pins appear at impact")
		won = won and b._fittings == 3 and b._objective_done() and b._get_unit("cart").alive
	else:
		won = won and gs.quest_stage == "battle_won"
	if _check(won and b._battle_over, "win " + detail):
		wins += 1
		_tap_r()
		_check(not b._auto_enabled, "settlement ignores R")
		if chapter:
			b._btn_return_town.pressed.emit()
			_check(gs.chapter.stage == "sign", "settlement reaches signature")
	b.free()
