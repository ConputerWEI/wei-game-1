extends SceneTree
## --fixed-fps 60 --quit-after 9400。窗口加 -- --out=绝对目录 可截取多张片头实景。
var main: Node
var gs: Node
var scratch := ""
var out := ""
var checks := 0
var failed := false
var starts := 0


func _initialize() -> void:
	_run.call_deferred()


# 固定时间线的演示与回归也走真实按下、松开，不直接调用演出结束回调。
static func skip(scene: Node) -> void:
	if scene._intro.visible:
		_tap(KEY_F)


static func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


static func _tap(code: Key) -> void:
	_key(code,true)
	_key(code,false)


func _check(ok: bool, detail: String) -> bool:
	checks += 1
	if not ok:
		failed = true
		printerr("NIGHT_OPENING_FAIL frame=",Engine.get_process_frames()," ",detail)
	return ok


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _shot(label: String) -> void:
	if out.is_empty():
		return
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	_check(image != null and not image.is_empty() and image.save_png(out.path_join(label+".png")) == OK,
			"capture "+label)


func _title() -> void:
	if is_instance_valid(main):
		main.free()
	gs.reset_new_game()
	main = load("res://world/main.tscn").instantiate()
	root.add_child(main)
	starts = 0
	main._intro.visibility_changed.connect(func() -> void:
		if main._intro.is_visible_in_tree():
			starts += 1)
	await _frames(3)
	_check(main._title_overlay.visible and not main._intro.visible,"title before opening")


func _choose(index: int) -> void:
	var button: Button = main._title_overlay._buttons[index]
	if _check(button.is_visible_in_tree() and not button.disabled,"title choice "+button.text):
		button.pressed.emit()


func _new_game() -> void:
	_choose(0)
	_check(starts == 1 and main._intro.is_visible_in_tree() and not main._title_overlay.visible,
			"new game plays exactly one opening")


func _isolated(town: Node, gate: Vector3) -> void:
	_check(main._current_scene == town and town._input_locked and town.player_body.position == gate
			and not town._actors.npc_ajiu.marching(),"street stays still behind opening")
	_check(main._intro.visible and not main._hud_bar.visible and not main._place_title.visible
			and not main._dlg_panel.visible and not main._save_modal.visible and not main._hero_panel.visible
			and not main._arts_panel.visible and not main._party_modal.visible,"no menus or dialogue behind opening")
	_check(gs.current_map == "qixi_town" and gs.quest_stage == "start","no quest progress or quick-load")


func _entered(town: Node) -> void:
	_check(starts == 1 and not main._intro.visible and main._current_scene == town
			and not town._input_locked and town._actors.npc_ajiu.marching(),"enter the original street with Ajiu")
	_check(gs.quest_stage == "start" and main._hud_bar.visible and not main._save_modal.visible
			and not main._dlg_panel.visible,"return control without forwarding the final key")


func _play(pause_once: bool) -> float:
	await _title()
	gs.auto_read = not pause_once
	var town: Node = main._current_scene
	var gate: Vector3 = town.player_body.position
	_new_game()
	_isolated(town,gate)
	var elapsed := 0.0
	var paused_once := false
	var shots := [1.6,5.55,10.5,17.4,20.6,25.1,30.8,33.51,36.9,40.5,42.85,44.05,45.23,47.64,49.85,51.6,55.5,58.13,61.65]
	var next := 0
	for frame in 4250:
		if not main._intro.visible or elapsed > 66.0:
			break
		if pause_once and not paused_once and elapsed >= 1.0:
			paused_once = true
			_tap(KEY_C)
			_key(KEY_D,true)
			for code: Key in [KEY_E,KEY_SPACE,KEY_J,KEY_G,KEY_P,KEY_I,KEY_K,KEY_F5,KEY_F9]:
				_tap(code)
			await _frames(180)
			_key(KEY_D,false)
			_isolated(town,gate)
			_check(not gs.auto_read,"C pauses only the opening")
			_tap(KEY_C)
		if not pause_once and next < shots.size() and elapsed >= shots[next]:
			_isolated(town,gate)
			_shot("night_%02d" % (next+1))
			next += 1
		await process_frame
		elapsed += main.get_process_delta_time()
	_entered(town)
	_check(gs.auto_read == (not pause_once),"preserve dialogue preference")
	_check(paused_once if pause_once else next == shots.size(),"opening reached all milestones")
	return elapsed


func _skip_and_talk(code: Key) -> void:
	await _title()
	gs.auto_read = true
	var town: Node = main._current_scene
	_new_game()
	if code == KEY_ESCAPE:
		await _frames(12)
		_tap(KEY_C)
	_tap(code)
	_entered(town)
	await _frames(45)
	_tap(KEY_E)
	_check(main._dlg_panel.visible and main._dlg_index == 0 and gs.quest_stage == "letter_received"
			and main._expressions[0].key == "e01_letter_pickup","E still opens Ajiu's first line")
	_tap(KEY_F)
	_check(not main._dlg_panel.visible and not town._input_locked and gs.quest_stage == "letter_received",
			"next F ends dialogue normally")


func _bypass() -> void:
	await _title()
	_choose(1)
	var read := main._save_body.find_child("read_slot_1",true,false) as Button
	if _check(read != null and read.is_visible_in_tree() and not read.disabled,"read test slot"):
		read.pressed.emit()
		# 读档时不得调用镇口入场。下一次物理帧在客栈落脚，阿九会照常跑去窗边。
		_check(not main._current_scene._actors.npc_ajiu.marching(),"no gate entrance on load")
		await _frames(4)
		_check(starts == 0 and not main._intro.visible,"loading skips night opening")
		_check(gs.quest_stage == "letter_received" and main._hud_bar.visible
				and not main._current_scene._input_locked,"loading restores playable letter quest")
	for route: String in ["rescue","ledger"]:
		await _title()
		_choose(4)
		_choose(2 if route == "rescue" else 3)
		await _frames(4)
		_check(starts == 0 and not main._intro.visible and gs.current_map == "posthouse"
				and gs.chapter.get("route") == route,"direct chapter "+route)


func _run() -> void:
	gs = root.get_node("GameState")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			out = arg.trim_prefix("--out=")
			if not _check(out.is_absolute_path() and DirAccess.make_dir_recursive_absolute(out) == OK,"output path"):
				root.get_node("BattleAudio").finish(1)
				return
	scratch = "user://night_opening_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	if not _check(DirAccess.make_dir_absolute(scratch) == OK,"isolated saves"):
		root.get_node("BattleAudio").finish(1)
		return
	var previous: String = gs._save_dir
	var preference: bool = gs.auto_read
	gs._save_dir = scratch
	gs.reset_new_game()
	_check(gs.submit_scene_event("e01_letter_pickup").ok and gs.save_slot("slot_1").ok,"seed read slot")
	var slot := scratch.path_join("slot_1.json")
	var before := FileAccess.get_file_as_bytes(slot)
	var duration := await _play(false)
	var resumed := await _play(true)
	_check(duration >= 63.8 and duration < 66.0 and absf(duration-resumed) < 0.3,
			"C holds timeline for three seconds, active durations %.2f / %.2f" % [duration,resumed])
	_check(before == FileAccess.get_file_as_bytes(slot),"F5 did not overwrite the test slot")
	await _skip_and_talk(KEY_F)
	await _skip_and_talk(KEY_ESCAPE)
	await _bypass()
	main.free()
	gs._save_dir = previous
	gs.auto_read = preference
	for file: String in DirAccess.get_files_at(scratch):
		_check(DirAccess.remove_absolute(scratch.path_join(file)) == OK,"clean "+file)
	_check(DirAccess.remove_absolute(scratch) == OK,"clean test directory")
	if not failed:
		print("NIGHT_OPENING_PASS checks=%d seconds=%.2f resumed=%.2f" % [checks,duration,resumed])
	root.get_node("BattleAudio").finish(1 if failed else 0)
