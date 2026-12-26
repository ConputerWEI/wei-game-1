extends Node
## Explicit -- --perf-probe run only. Measure real intervals between rendered game
## iterations, including CPU work and pacing. These are not GPU execution times.

var _main: Node
var _step := -1
var _direction := ""
var _eastmost := -INF


func _ready() -> void:
	_main = get_parent()
	_run.call_deferred()


func _input(_event: InputEvent) -> void:
	# Keep real clicks and quick-save hotkeys out of the scripted run.
	get_viewport().set_input_as_handled()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		_fail("requires a window")
		return
	print("PERF_PROBE_START os=%s window=%s renderer=%s vsync=%d max_fps=%d" % [
		OS.get_name(), get_window().size, RenderingServer.get_current_rendering_method(),
		DisplayServer.window_get_vsync_mode(), Engine.max_fps])
	var start: Button
	for button: Button in _main._title_overlay.find_children("*", "Button", true, false):
		if button.text == "踏入青溪镇":
			start = button
			break
	if start == null:
		_fail("missing start button")
		return
	# Warm up fonts, materials and the window before measuring. Discard these frames.
	print("PERF_WORLD scale=%.3f" % get_window().scaling_3d_scale)
	var warm_until := Time.get_ticks_usec() + 1_500_000
	while Time.get_ticks_usec() < warm_until:
		await get_tree().process_frame
	await _sample("night_opening", 10000, func(_ms: int) -> void: start.pressed.emit(), true)
	await _sample("title_to_town", 3000, func(_ms: int) -> void: pass, true)
	if _main._intro.visible or _main._title_overlay.visible or GameState.current_map != "qixi_town":
		_fail("town did not open")
		return
	_main._current_scene._trigger_interaction({"id": "npc_ajiu"})
	warm_until = Time.get_ticks_usec() + 700_000
	while Time.get_ticks_usec() < warm_until:
		await get_tree().process_frame
	_main._close_dialogue()
	await _sample("town_walk", 8000, _walk)
	_release_movement()
	if _eastmost < 0.0:
		_fail("hero did not cross town")
		return
	await _sample("inn_dialogue", 5900, _dialogue)
	if GameState.quest_stage != "inn_delivered" or _main._dlg_index < 1:
		_fail("inn dialogue did not advance")
		return
	_main._close_dialogue()
	await _sample("town_to_ferry", 1500, _enter_ferry, true)
	if GameState.current_map != "qixi_bamboo" or not _main._current_scene._in_battle:
		_fail("battle did not open")
		return
	await _sample("ferry_battle", 9000, _battle)
	if GameState.quest_stage != "battle_won" or _main._current_scene._clock.gong_count != 4 or not _main._current_scene._end_modal.visible:
		_fail("did not finish all four gongs")
		return
	await _sample("reset_to_ledger", 1000, _enter_ledger, true)
	await _sample("ledger_combo", 6500, _combo)
	var battle: Node = _main._current_scene
	if not battle._battle_over or battle._assist_ready or battle._get_unit("enemy_bearer").posture != 0:
		_fail("combined attack did not break the guard")
		return
	print("PERF_PROBE_PASS")
	BattleAudio.finish()


func _sample(label: String, duration_ms: int, act: Callable, transition: bool = false) -> void:
	var times := PackedInt64Array()
	_step = -1
	# Start on a fresh frame, excluding printing and sorting the previous segment.
	await get_tree().process_frame
	var start := Time.get_ticks_usec()
	var last := start
	var worst := 0
	var worst_at := 0
	var worst_action := 0
	while last - start < duration_ms * 1000:
		if not transition or times.is_empty():
			act.call(floori((last - start) / 1000.0))
		worst_action = maxi(worst_action, Time.get_ticks_usec() - last)
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		if now - last > worst:
			worst = now - last
			worst_at = last - start
		times.append(now - last)
		last = now
	var first := times[0]
	var n := times.size()
	var over_16 := 0
	var over_33 := 0
	for us: int in times:
		if us > 16_670:
			over_16 += 1
		if us > 33_330:
			over_33 += 1
	times.sort()
	var total_ms := (last - start) / 1000.0
	print(("PERF_SEGMENT name=%s kind=%s frames=%d duration_ms=%.2f avg_ms=%.3f fps=%.2f " +
		"p95_ms=%.3f p99_ms=%.3f over_16_67ms=%d over_33_33ms=%d first_ms=%.3f max_ms=%.3f max_at_ms=%.1f worst_action_ms=%.2f") % [
		label, "transition" if transition else "gameplay", n, total_ms, total_ms / n, n * 1000.0 / total_ms,
		times[ceili(n * 0.95) - 1] / 1000.0, times[ceili(n * 0.99) - 1] / 1000.0,
		over_16, over_33, first / 1000.0, times[n - 1] / 1000.0, worst_at / 1000.0, worst_action / 1000.0])


func _walk(ms: int) -> void:
	_eastmost = maxf(_eastmost, _main._current_scene.player_body.position.x)
	var action := "move_left" if ms >= 3250 and ms < 6500 else "move_right"
	if action != _direction:
		_release_movement()
		_direction = action
		Input.action_press(action)


func _release_movement() -> void:
	if not _direction.is_empty():
		Input.action_release(_direction)
		_direction = ""


func _dialogue(ms: int) -> void:
	var line := floori(ms / 700.0)
	if line <= _step:
		return
	_step = line
	if line == 0:
		_main._current_scene._trigger_interaction({"id": "npc_tao"})
	elif _main._dlg_panel.visible and _main._dlg_index + 1 < _main._dlg_lines.size():
		_main._advance_dialogue()


func _enter_ferry(_ms: int) -> void:
	# The normal route picker writes auto_pre_ferry. Seed only the in-memory
	# battle entry state and let the actual scene perform its normal setup.
	GameState.submit_scene_event("e04_ambush_jade")
	GameState.ferry_choice = "rescue"
	GameState.quest_stage = "ferry_chosen"
	_main._switch_scene("qixi_bamboo", "")


func _battle(ms: int) -> void:
	var scene: Node = _main._current_scene
	if scene._battle_over or ms < 300 + (_step + 1) * 1000:
		return
	_step += 1
	var active: Dictionary = scene._get_unit(scene._clock.active_unit_id)
	if active.get("id") == "mc_shen":
		scene._on_grid_cell_clicked(Vector2i(5 if active.cell.x == 4 else 4, 4))
		scene._finish_active_turn(active)
	elif active.get("id") == "ally":
		scene._selected_skill = "heal"
		scene._on_grid_cell_clicked(Vector2i(2, 4))


func _enter_ledger(_ms: int) -> void:
	GameState.reset_new_game()
	for id: String in ["e01_letter_pickup", "e02_inn_delivery", "e04_ambush_jade"]:
		GameState.submit_scene_event(id)
	GameState.ferry_choice = "ledger"
	GameState.quest_stage = "ferry_chosen"
	_main._switch_scene("qixi_bamboo", "")


func _combo(ms: int) -> void:
	if ms < 300 + (_step + 1) * 500:
		return
	_step += 1
	var b: Node = _main._current_scene
	match _step:
		0: b._on_grid_cell_clicked(Vector2i(7, 4))
		1, 3, 8: b._finish_active_turn(b._get_unit(b._clock.active_unit_id))
		2: b._on_grid_cell_clicked(Vector2i(6, 6))
		4: b._on_grid_cell_clicked(Vector2i(8, 4))
		5: b._skill_buttons.koumen.pressed.emit()
		6, 10: b._on_grid_cell_clicked(Vector2i(9, 4))
		7: b._on_grid_cell_clicked(Vector2i(8, 5))


func _fail(reason: String) -> void:
	_release_movement()
	printerr("PERF_PROBE_FAIL " + reason)
	BattleAudio.finish(1)
