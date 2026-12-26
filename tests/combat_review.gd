extends SceneTree
## AA (T1-28) 手动战斗体验回归测试。用例 2B 在开战后布置边界站位，再用按键、鼠标悬停和点击验证。
## 覆盖：
##   1. 回合 / 即时切换（T）连续性：不重置位移、集气、梆数与当前行动者；
##   2. 快捷键（1/2/3/F）高亮同步与无效点击容错（界外、不可行河格、射程外空地/敌人不误耗行动）；
##   3. 悬停预判与实际出手一致性：拨雨击退推出追击范围 + 背面破防追刀（过江刀）组合结算。
## 推荐运行命令：
##   godot --headless --fixed-fps 60 --path game --script "$PWD/tests/combat_review.gd"
## 成功标记：COMBAT_REVIEW_PASS checks=<n>

const Combat = preload("res://combat/combat_math.gd")

var gs: Node
var data_loader: Node
var battle: Node
var checks: int = 0
var failures: int = 0
var context: String = ""


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, detail: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("COMBAT_REVIEW_FAIL ", context, " ", detail)
	return ok


func _ensure_toggle_action() -> void:
	if not InputMap.has_action("toggle_combat_mode"):
		InputMap.add_action("toggle_combat_mode")
	if InputMap.action_get_events("toggle_combat_mode").is_empty():
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_T
		ev.keycode = KEY_T
		InputMap.action_add_event("toggle_combat_mode", ev)


func _run() -> void:
	_ensure_toggle_action()
	gs = root.get_node("GameState")
	data_loader = root.get_node("DataLoader")
	var scratch: String = "user://combat_review_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if not _check(DirAccess.make_dir_absolute(scratch) == OK, "isolated save directory"):
		root.get_node("BattleAudio").finish(1)
		return
	var previous_dir: String = gs._save_dir
	gs._save_dir = scratch

	await _mode_switch_continuity()
	await _hotkeys_and_invalid_clicks()
	await _first_controls()
	await _preview_execution_consistency()

	gs.reset_new_game()
	gs._save_dir = previous_dir
	for file_name: String in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(file_name))
	_check(DirAccess.remove_absolute(scratch) == OK, "temporary saves removed")

	if failures == 0:
		print("COMBAT_REVIEW_PASS checks=", checks)
	root.get_node("BattleAudio").finish(0 if failures == 0 else 1)


func _physical(key: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = down
		root.push_input(event)


func _first_controls() -> void:
	context = "first_battle_inputs"
	if not await _setup_ledger_ferry():
		return
	var hero: Dictionary = battle._get_unit("mc_shen")
	_physical(KEY_F)
	_check(battle._clock.active_unit_id == "mc_shen","skip does not spend turn")
	_physical(KEY_D)
	_check(battle._last_hover == Vector2i(5,4),"physical movement")
	_physical(KEY_E)
	_check(hero.cell == Vector2i(5,4),"confirm move")
	_physical(KEY_3)
	_physical(KEY_TAB)
	_check(battle._get_unit_at_cell(battle._last_hover).get("team") == "enemy" and gs.combat_mode == "TURN_BASED","target without mode switch")
	_physical(KEY_F1)
	_physical(KEY_SPACE)
	_physical(KEY_R)
	_physical(KEY_4)
	_check(not battle._auto_enabled and battle._clock.active_unit_id == "mc_shen" and battle._help.visible,"no action through guide")
	_physical(KEY_F1)
	_physical(KEY_4)
	_check(hero.get("guarding",false) and battle._clock.active_unit_id == "ally","brace ends the turn")
	_check(battle._incoming(hero, 20) == 7 and battle._incoming(hero, 20) == 20,"brace catches only the next blow")
	_physical(KEY_SPACE)
	_check(battle._clock.active_unit_id == "mc_shen" and battle._selected_skill == "koumen","remember each actor's move")
	_teardown_battle()


func _setup_ledger_ferry() -> bool:
	gs.reset_new_game()
	for event_id: String in ["e01_letter_pickup", "e02_inn_delivery", "e04_ambush_jade"]:
		if not _check(gs.submit_scene_event(event_id).ok, "event " + event_id):
			return false
	gs.current_map = "qixi_bamboo"
	if not _check(gs.request_mode("TURN_BASED").ok and gs.choose_ferry_route("ledger").ok, "choose ledger"):
		return false
	battle = load("res://world/qixi_bamboo.tscn").instantiate()
	root.add_child(battle)
	await process_frame
	await process_frame
	return _check(
		battle._in_battle and not battle._auto_enabled and battle._clock.active_unit_id == "mc_shen",
		"ferry battle ready in manual turn-based mode"
	)


func _teardown_battle() -> void:
	if is_instance_valid(battle):
		battle.free()
	battle = null


func _tap_key(code: Key) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = down
		root.push_input(ev)
		Input.flush_buffered_events()


func _hover(point: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = point
	ev.global_position = point
	root.push_input(ev, true)


func _click(point: Vector2) -> void:
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = point
		ev.global_position = point
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		ev.pressed = down
		root.push_input(ev, true)


func _screen_of(cell: Vector2i) -> Vector2:
	var world_pos: Vector3 = battle._cell_to_world(cell)
	return battle.camera.unproject_position(world_pos)


func _wait_march_done(actor: Node3D, max_frames: int = 180) -> bool:
	for _i: int in max_frames:
		if not actor.marching():
			return true
		await process_frame
	return not actor.marching()


func _max_atb(units: Array) -> int:
	var top: int = 0
	for u: Variant in units:
		var d: Dictionary = u as Dictionary
		if bool(d.get("alive", false)):
			top = maxi(top, int(d.get("atb", 0)))
	return top


## 用例 1：T 切换回合/即时模式连续性（保留位移、集气、梆数与当前行动者）
func _mode_switch_continuity() -> void:
	context = "case1_tab_continuity"
	if not await _setup_ledger_ferry():
		_teardown_battle()
		return

	var hero: Dictionary = battle._get_unit("mc_shen")
	var actor: Node3D = battle._unit_actors.mc_shen
	var move_goal := Vector2i(6, 4)
	_click(_screen_of(move_goal))
	var landed: bool = await _wait_march_done(actor)
	_check(landed and hero.cell == move_goal and battle._turn_moved, "hero walked to bridge (6,4)")

	var snap_before: Dictionary = battle._clock.snapshot(battle._units)
	var before_atb: Dictionary = snap_before.atb.duplicate()

	# 切到即时模式：GameState 模式立即翻转，但当前行动者、已移动标记、集气与梆数均不得重置
	_tap_key(KEY_T)
	await process_frame
	var snap_rt: Dictionary = battle._clock.snapshot(battle._units)
	_check(gs.combat_mode == "REAL_TIME" and snap_rt.mode == gs.combat_mode, "T switches GameState to REAL_TIME")
	_check(battle._clock.active_unit_id == "mc_shen" and battle._turn_moved, "T preserves active unit and moved state")
	_check(snap_rt.gong_count == snap_before.gong_count and snap_rt.atb == before_atb, "T preserves gong and ATB")
	_check("即时模式" in str(battle._hud_log.text), "HUD log reflects REAL_TIME switch")

	# 切回回合模式：同样完整保留
	_tap_key(KEY_T)
	await process_frame
	var snap_tb: Dictionary = battle._clock.snapshot(battle._units)
	_check(gs.combat_mode == "TURN_BASED" and snap_tb.mode == gs.combat_mode, "second T switches back to TURN_BASED")
	_check(battle._clock.active_unit_id == "mc_shen" and battle._turn_moved, "return T preserves active unit and moved state")
	_check(snap_tb.gong_count == snap_before.gong_count and snap_tb.atb == before_atb, "return T preserves gong and ATB")

	# 切即时并待机，让时钟推进一段集气（>0 且 <1000），再切回回合核对集气不回退且能继续到下一手动回合
	_tap_key(KEY_T)
	await process_frame
	_tap_key(KEY_SPACE)
	var partial_atb: Dictionary = {}
	var advanced_partially: bool = false
	for _i: int in 240: # 给同伴、敌人出招留出时间，只认真实的中段集气。
		await process_frame
		var top_now: int = _max_atb(battle._units)
		if top_now > 0 and top_now < 1000 and str(battle._clock.active_unit_id).is_empty():
			partial_atb = battle._clock.snapshot(battle._units).atb.duplicate()
			advanced_partially = true
			break
	_check(advanced_partially and "行气" in battle._hud_stats.text, "REAL_TIME shows partial ATB between turns")

	_tap_key(KEY_T)
	await process_frame
	var resumed_snap: Dictionary = battle._clock.snapshot(battle._units)
	var no_rollback: bool = true
	for uid: Variant in partial_atb.keys():
		if int(resumed_snap.atb.get(uid, 0)) < int(partial_atb[uid]):
			no_rollback = false
			break
	_check(gs.combat_mode == "TURN_BASED" and no_rollback, "switching back during ATB charge does not roll back ATB")

	var reached_next_turn: bool = false
	for _i: int in 120:
		if battle._battle_over:
			break
		if not str(battle._clock.active_unit_id).is_empty():
			reached_next_turn = true
			break
		await process_frame
	_check(reached_next_turn, "TURN_BASED cleanly resumes to next manual turn after mid-charge switch")
	_teardown_battle()


## 用例 2A：1/2/3 快捷键高亮同步、无效点击容错与 空格待机收招
func _hotkeys_and_invalid_clicks() -> void:
	context = "case2a_hotkeys_invalid_clicks"
	if not await _setup_ledger_ferry():
		_teardown_battle()
		return

	var hero: Dictionary = battle._get_unit("mc_shen")
	var start_cell: Vector2i = hero.cell
	var crossbow: Dictionary = battle._get_unit("enemy_crossbow")
	var crossbow_hp: int = crossbow.hp
	var snap_before: Dictionary = battle._clock.snapshot(battle._units)

	# 1 / 2 / 3 快捷键与底栏按钮选中态同步（ledger 开局顺序：attack / boyu / koumen / heal）
	_tap_key(KEY_2)
	await process_frame
	_check(battle._selected_skill == "boyu" and battle._skill_buttons["boyu"].button_pressed and not battle._skill_buttons["attack"].button_pressed, "KEY_2 selects boyu and highlights button")

	_tap_key(KEY_3)
	await process_frame
	_check(battle._selected_skill == "koumen" and battle._skill_buttons["koumen"].button_pressed and not battle._skill_buttons["boyu"].button_pressed, "KEY_3 selects koumen and highlights button")

	_tap_key(KEY_1)
	await process_frame
	_check(battle._selected_skill == "attack" and battle._skill_buttons["attack"].button_pressed and not battle._skill_buttons["koumen"].button_pressed, "KEY_1 restores attack and highlights button")

	# 四类无效/误触点击：界外角落、不可通行河格、射程外空地、射程外敌人
	_click(Vector2(18.0, 18.0))
	await process_frame
	_click(_screen_of(Vector2i(6, 1)))
	await process_frame
	_click(_screen_of(Vector2i(1, 1)))
	await process_frame
	_click(_screen_of(crossbow.cell))
	await process_frame

	var snap_after_clicks: Dictionary = battle._clock.snapshot(battle._units)
	_check(hero.cell == start_cell and not battle._turn_moved, "invalid clicks do not move hero or spend move")
	_check(crossbow.hp == crossbow_hp, "out-of-range enemy click deals no damage")
	_check(battle._clock.active_unit_id == "mc_shen" and snap_after_clicks == snap_before, "invalid clicks do not spend turn or advance clock")

	# 按空格应立即结束沈清尘回合
	_tap_key(KEY_SPACE)
	await process_frame
	_check(battle._clock.active_unit_id != "mc_shen" or int(hero.atb) == 0, "KEY_SPACE ends hero turn cleanly")
	_teardown_battle()


## 用例 2B：悬停预判与实际出手一致性（击退推出追击范围 + 背击合力破防）
func _preview_execution_consistency() -> void:
	# 2B-1：拨雨将钩手击退至 (7,6)，使距陆铮 (5,5) 从 2 格变为 3 格（超出陆铮未过河 2 格追刀范围）
	context = "case2b_knockback_drops_assist"
	if not await _setup_ledger_ferry():
		_teardown_battle()
		return

	var hero: Dictionary = battle._get_unit("mc_shen")
	var ally: Dictionary = battle._get_unit("ally")
	var hook: Dictionary = battle._get_unit("enemy_hook")
	hero.cell = Vector2i(7, 4)
	hero.facing = Vector2i.DOWN
	ally.cell = Vector2i(5, 5)
	hook.cell = Vector2i(7, 5)
	hook.facing = Vector2i.LEFT
	battle._turn_moved = true
	battle._reachable_cells.clear()
	battle._refresh_battle_visuals()
	await process_frame

	var boyu_skill: Dictionary = data_loader.martial_arts["skill_boyu"]
	var expected_boyu: Dictionary = Combat.strike(hero, hook, boyu_skill)
	var hp_before: int = hook.hp
	var posture_before: int = hook.posture

	_tap_key(KEY_2)
	await process_frame
	_hover(_screen_of(hook.cell))
	await process_frame
	var preview_push: String = str(battle._hud_stats.text)
	_check("基础剑法 · 可出手" in preview_push, "boyu preview shows castable: " + preview_push)
	_check(("预计伤害 %d，削架 %d" % [expected_boyu.damage, expected_boyu.posture_loss]) in preview_push, "boyu preview matches Combat.strike: " + preview_push)
	_check("击退后超出追击范围" in preview_push and "＋过江刀" not in preview_push, "boyu preview warns knockback leaves Lu assist range: " + preview_push)

	_click(_screen_of(hook.cell))
	await process_frame
	_check(hook.cell == Vector2i(7, 6), "boyu actually knocks hook to (7,6)")
	_check(hook.hp == hp_before - expected_boyu.damage and hook.posture == posture_before - expected_boyu.posture_loss, "boyu actual HP/posture match preview")
	_check(battle._assist_ready, "Lu assist is NOT spent after knockback pushes target out of range")
	_teardown_battle()

	# 2B-2：背击押匣人 + 陆铮过河后 3 格内追刀合力破防
	context = "case2b_backstab_assist_break"
	if not await _setup_ledger_ferry():
		_teardown_battle()
		return

	hero = battle._get_unit("mc_shen")
	ally = battle._get_unit("ally")
	var bearer: Dictionary = battle._get_unit("enemy_bearer")
	bearer.cell = Vector2i(9, 4)
	bearer.facing = Vector2i.LEFT
	bearer.posture = 30
	hero.cell = Vector2i(10, 4)
	hero.facing = Vector2i.LEFT
	ally.cell = Vector2i(8, 5)
	battle._turn_moved = true
	battle._reachable_cells.clear()
	battle._refresh_battle_visuals()
	await process_frame

	var attack_skill: Dictionary = {"name": "普攻", "damage": 24, "posture": 20, "range": 1}
	var expected_atk: Dictionary = Combat.strike(hero, bearer, attack_skill)

	_tap_key(KEY_1)
	await process_frame
	_hover(_screen_of(bearer.cell))
	await process_frame
	var preview_atk: String = str(battle._hud_stats.text)
	_check(expected_atk.angle == "back", "setup produces backstab angle")
	_check("普攻 · 可出手" in preview_atk, "attack preview shows castable: " + preview_atk)
	_check(("预计伤害 %d，削架 %d" % [expected_atk.damage, expected_atk.posture_loss]) in preview_atk, "attack preview matches backstab Combat.strike: " + preview_atk)
	_check("＋过江刀" in preview_atk and "◆ 可破防" in preview_atk, "attack preview includes Lu follow-up and combined guard break: " + preview_atk)

	_click(_screen_of(bearer.cell))
	await process_frame
	_check(bearer.posture == 0 and not bearer.alive, "bearer actually broken by backstab + assist")
	_check(not battle._assist_ready, "Lu assist is consumed when follow-up fires")
	_check(battle._battle_over, "breaking bearer ends ledger ferry battle")
	_teardown_battle()
