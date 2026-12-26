extends SceneTree
## --fixed-fps 60 --quit-after 2400。真实窗口加 --disable-render-loop 与 -- --out=绝对目录 截图。

const PLAN := "enter sit hall tables hall child hall kitchen hall guess egret follow coffin plan"
const IDS := ["skill_boyu", "skill_koumen", "skill_guifan"]
var main: Node
var gs: Node
var arts: Control
var trial: Control
var scratch := ""
var out := ""
var checks := 0
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, why: String) -> bool:
	checks += 1
	if not ok:
		failed = true
		printerr("LESSON_BOOK_FAIL frame=", Engine.get_process_frames(), " ", why)
	return ok


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _tap(code: Key) -> void:
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		Input.parse_input_event(key)
		Input.flush_buffered_events()


func _click(point: Vector2) -> void:
	for down: bool in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = point
		mouse.global_position = point
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		mouse.pressed = down
		root.push_input(mouse,true)


func _press(button: Button) -> bool:
	if not _check(button != null and button.is_visible_in_tree() and not button.disabled, "button unavailable: "+str(button)):
		return false
	button.pressed.emit()
	return true


func _shot(label: String) -> void:
	if out.is_empty():
		return
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	_check(image != null and not image.is_empty() and image.save_png(out.path_join("lesson_"+label+".png")) == OK, label)


func _snapshot() -> Dictionary:
	var data: Dictionary = gs.serialize_state()
	data.erase("saved_at")
	return data


func _title() -> void:
	if is_instance_valid(main):
		main.free()
	gs.reset_new_game()
	main = load("res://world/main.tscn").instantiate()
	root.add_child(main)
	arts = main._arts_panel
	trial = arts._lesson
	await _frames(4)
	_check(main._title_overlay.visible and not arts.visible, "starts at title")


func _old_profile() -> void:
	# v3 青溪镇未去驿站。通过标题读档，试图触发禁用按钮也不应提前习得归帆。
	gs.reset_new_game()
	gs.submit_scene_event("e01_letter_pickup")
	var old: Dictionary = gs.serialize_state()
	old.schema_version = 3
	old.erase("victory_notes")
	old.erase("road_memories")
	var path := scratch.path_join("slot_1.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not _check(file != null, "create legacy slot"):
		return
	file.store_string(JSON.stringify(old))
	file.close()
	var bytes := FileAccess.get_file_as_bytes(path)
	await _title()
	_press(main._title_overlay._buttons[1])
	if not _press(main._save_body.find_child("read_slot_1", true, false) as Button):
		return
	await _frames(5)
	var before := _snapshot()
	_tap(KEY_K)
	_check(arts._page.is_visible_in_tree() and arts._art_buttons[2].disabled and gs.study_rank(IDS[2]) == 0, "locked in K")
	_check(not arts._road.visible and "胜后记功" in arts._art_buttons[0].get_node("Stats").text, "no travel history on legacy slot")
	_tap(KEY_T)
	if not _check(trial.is_visible_in_tree() and trial._attacks[2].disabled and "陈伯" in trial._status.text, "locked in T"):
		return
	trial._attacks[2].pressed.emit()
	_tap(KEY_F5)
	await _frames(26)
	_check(trial._outcome.is_empty() and not trial._flying.visible, "locked technique cannot strike")
	_tap(KEY_ESCAPE)
	_check(not arts.visible and not main._current_scene._input_locked and main._hud_bar.visible, "Esc restores town")
	_check(before == _snapshot() and FileAccess.get_file_as_bytes(path) == bytes, "old character and slot unchanged")


func _strike(index: int, expected_goal: int, shot: String = "") -> void:
	var goal: int = trial._goal
	var previous: String = trial._caption.text
	if not _press(trial._attacks[index]):
		return
	await _frames(9)
	trial._attacks[(index+1)%3].pressed.emit()
	_check(trial._goal == goal and not trial._flying.visible and trial._stage._skill == IDS[index], "no early contact or double tap")
	_check(trial._caption.text == previous, "coaching waits for contact")
	await _frames(16)
	var hit: Dictionary = trial._outcome
	_check(trial._goal == expected_goal and trial._flying.is_visible_in_tree() and trial._index == index, "one impact "+IDS[index])
	_check(["移位","破架","收腕"][index] in trial._caption.text, "coaching matches "+IDS[index])
	_check(trial._attacks[index].has_focus(), "selected technique matches the coaching")
	_check(hit.hp == [26,30,14][index] and hit.posture == [15,0,6][index]
		and hit.pushed == (index == 0) and hit.breaks == (index == 1), "unmodified front hit "+IDS[index])
	if not shot.is_empty():
		_shot(shot)
	await _frames(12)
	var stage: Control = trial._stage
	var expected_x: float = stage.TARGET_X + (stage.CELL if index == 0 else 0.0)
	_check(absf(stage._sled.position.x - expected_x) <= 2.0
		and (stage._body.rotation > 0.25) == (index == 1), "wooden dummy reaction "+IDS[index])
	await _frames(34)
	_check(not trial._flying.visible and not trial.is_processing() and stage._sled.position.x == stage.TARGET_X,
		"dummy resets without another input")


func _free_practice() -> void:
	await _title()
	_press(main._title_overlay._buttons[4])
	_press(main._title_overlay._buttons[3])
	await _frames(4)
	if not _check(gs.current_map == "posthouse" and gs.chapter.route == "ledger" and gs.chapter.stage == "door", "chapter preset"):
		return
	var room: Node = main._current_scene
	var feet: Vector2 = room._feet
	var before := _snapshot()
	_tap(KEY_K)
	_tap(KEY_T)
	if not _check(trial.is_visible_in_tree() and not trial._lesson and room._locked and not arts._page.visible, "K to free practice"):
		return
	for index in 3:
		await _strike(index, 0, "01_palm" if index == 1 else "")
	_tap(KEY_K)
	_check(arts._page.is_visible_in_tree() and not trial.visible and room._locked, "K returns to the book")
	_check(before == _snapshot() and room._feet == feet, "practice freezes the scene and never equips or earns credit")
	_press(arts._slot_buttons[0])
	_press(arts._art_buttons[2])
	await _frames(4)
	_check(gs.equipped_arts == [IDS[2], IDS[1]] and "归帆" in arts._slot_buttons[0].text, "equip Guifan in slot 2")
	_shot("02_arts")
	_tap(KEY_ESCAPE)
	_check(not room._locked and not arts.visible and room._feet == feet, "close K without advancing entrance")


func _yard() -> void:
	# 只快进剧情准备，实际等桑禾走到位再按 T。战前两项选择仍由真实按键提交。
	var room: Node = main._current_scene
	for action: String in PLAN.split(" "):
		if not _check(gs.chapter_action(action), action):
			return
	await _frames(128)
	if not _check(room._practice.is_visible_in_tree() and room._page == "plan" and not room._moving, "practice offered beside tactics"):
		return
	var feet: Vector2 = room._feet
	var guest: Vector2 = room._guest
	var before := _snapshot()
	_shot("03_plan")
	_tap(KEY_T)
	if not _check(trial.is_visible_in_tree() and trial._lesson and room._locked and not main._hud_bar.visible, "T opens Sang's lesson"):
		return
	_press(trial._attacks[1])
	await _frames(8)
	_tap(KEY_ESCAPE)
	_check(not arts.visible and not room._locked and room._practice.visible and room._buttons[1].visible
		and not room._buttons[1].disabled and main._hud_bar.visible, "Esc immediately restores tactics")
	_tap(KEY_T)
	await _frames(26)
	_check(trial._goal == 0 and trial._outcome.is_empty() and not trial._flying.visible, "interrupted palm cannot land on re-entry")
	await _strike(0, 0)
	_check("叩门" in trial._result.text, "wrong move gives a hint")
	await _strike(1, 1, "04_break")
	await _strike(0, 2)
	await _strike(2, 3, "05_solved")
	_check("三式" in trial._result.text, "all three prompts solved")
	_tap(KEY_ESCAPE)
	_press(room._practice)
	_check(trial.visible and trial._goal == 0, "repeat from the beginning")
	await _strike(1, 1)
	_tap(KEY_ESCAPE)
	_check(before == _snapshot() and room._feet == feet and room._guest == guest
		and room._pending.is_empty() and not room._locked and not main._save_modal.visible, "repeat preserves position, tactics, gear and notes")
	# 防连按使用墙钟。固定帧测试可能跑得更快，等锁自行解除。
	var remaining: int = room._next_press - Time.get_ticks_msec()
	if remaining > 0 and remaining <= 310:
		OS.delay_msec(remaining+1)
	_tap(KEY_2)
	_check(room._pending == "whistle", "choose whistle after practice")
	await _frames(95)


func _help(b: Node, captain: Dictionary) -> void:
	var clock: Dictionary = b._clock.snapshot(b._units)
	var posture: int = captain.posture
	var tab: Rect2 = b._btn_help.get_global_rect()
	_check(not b._help.visible and b._btn_help.is_visible_in_tree()
		and not tab.intersects(b._hud_stats.get_global_rect()), "guide starts folded beside preview")
	_tap(KEY_F1)
	if not _check(b._help.is_visible_in_tree(), "F1 opens the guide"):
		return
	_tap(KEY_R)
	_tap(KEY_SPACE)
	_tap(KEY_T)
	_tap(KEY_3)
	await _frames(3)
	_check(not b._auto_enabled and b._selected_skill == "guifan" and b._turn_moved
		and b._clock.snapshot(b._units) == clock, "guide blocks commands and mode changes")
	_check(not b._help.get_global_rect().intersects(b._skill_bar.get_global_rect()), "commands remain visible")
	_shot("06b_help")
	_tap(KEY_ESCAPE)
	_check(not b._help.visible and not main._save_modal.visible, "Esc closes only the guide")
	_click(tab.get_center())
	if not _check(b._help.visible, "clicking the tab opens the guide"):
		return
	_click(b.camera.unproject_position(b._cell_to_world(captain.cell)))
	_check(not b._help.visible and captain.posture == posture and b._clock.snapshot(b._units) == clock,
		"dismissing over the captain does not attack")
	_tap(KEY_R)
	_tap(KEY_F1)
	var delay: float = b._auto_delay
	await _frames(36)
	_check(b._auto_enabled and b._help.visible and b._auto_delay == delay and b._clock.snapshot(b._units) == clock,
		"reading freezes autoplay and combat clock")
	_tap(KEY_F1)
	_tap(KEY_R)
	_check(not b._help.visible and not b._auto_enabled and b._selected_skill == "guifan"
		and b._turn_moved and captain.posture == posture, "F1 returns to the same action")


func _battle() -> void:
	if not _check(gs.in_combat() and gs.chapter.tactic == "whistle", "enter workshop battle"):
		return
	var b: Node = main._current_scene
	var captain: Dictionary = b._get_unit("enemy_bearer")
	_check(b._hotkeys == ["attack","guifan","koumen","heal"] and b._skill_bar.is_visible_in_tree(), "battle slots follow K")
	_tap(KEY_K)
	_tap(KEY_T)
	_check(not arts.visible and not trial.visible and gs.combat_mode == "REAL_TIME", "T switches clock, never opens training")
	_tap(KEY_T)
	_check(gs.combat_mode == "TURN_BASED", "restore manual clock")
	b._on_grid_cell_clicked(Vector2i(7,4))
	await _frames(40)
	var previous: int = captain.posture
	_tap(KEY_2)
	_check(b._selected_skill == "guifan", "2 selects Guifan")
	b._preview_cell(captain.cell)
	await _frames(3)
	_shot("06_battle")
	await _help(b,captain)
	b._on_grid_cell_clicked(captain.cell)
	_check(captain.posture == previous - 24 - b._bonuses.posture and b._clock.active_unit_id == "ally", "2 applies Guifan")
	_tap(KEY_SPACE)
	await _frames(42)
	previous = captain.posture
	_tap(KEY_3)
	_check(b._selected_skill == "koumen", "3 selects Koumen")
	b._on_grid_cell_clicked(captain.cell)
	_check(captain.posture == previous - 30 - b._bonuses.posture and gs.last_study().is_empty(), "3 applies Koumen, no credit before win")
	_tap(KEY_F1)
	_check(b._help.visible, "guide reopens during battle")
	b.start_ferry_battle(b._battle_route)
	_check(not b._help.visible and not b._btn_help.button_pressed and b._effects.can_process(),
		"retry clears the guide and resumes presentation")


func _road_notes() -> void:
	main.free()
	gs.reset_new_game()
	arts = load("res://world/arts_panel.gd").new()
	root.add_child(arts)
	for choice: String in ["quiet","rung"]:
		if not _check(gs.enter_posthouse("ledger"), "prepare road notes"):
			break
		for action: String in (PLAN + " whistle won hidden board trace finish").split(" "):
			if not _check(gs.chapter_action(action), "road notes "+action):
				arts.free()
				return
		gs.current_map = "world_map_mini"
		_check(gs.remember_road("reed","kept") and gs.remember_road("wick","kept")
			and gs.remember_road("bell",choice), "collect travel memories")
		var before := _snapshot()
		arts.open()
		var lines: Array = arts._other_rows
		var saved: String = lines[0].get_node("Title").text
		arts._road.grab_focus()
		_tap(KEY_ENTER)
		await _frames(3)
		_check(arts._section.text == "行路心得" and "观绳" in lines[0].get_node("Usage").text
			and "察风" in lines[1].get_node("Usage").text, "travel page from keyboard")
		var last: String = lines[2].get_node("Usage").text
		_check(("接生婆" in last) == (choice == "quiet") and ("樵夫" in last) == (choice == "rung")
			and lines[2].get_node("State").text == "修为 +2", "only the chosen ending is shown")
		_shot("07_road_"+choice)
		_tap(KEY_ENTER)
		_check(lines[0].get_node("Title").text == saved and before == _snapshot(), "return without re-awarding points")
		arts.close()
	arts.free()


func _run() -> void:
	gs = root.get_node("GameState")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			out = arg.trim_prefix("--out=")
			if not _check(out.is_absolute_path() and DirAccess.make_dir_recursive_absolute(out) == OK, "output directory"):
				root.get_node("BattleAudio").finish(1)
				return
	scratch = "user://lesson_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if not _check(DirAccess.make_dir_absolute(scratch) == OK, "isolated saves"):
		root.get_node("BattleAudio").finish(1)
		return
	var old_dir: String = gs._save_dir
	gs._save_dir = scratch
	await _old_profile()
	if not failed:
		await _free_practice()
	if not failed:
		await _yard()
	if not failed:
		await _battle()
	if not failed:
		await _road_notes()
	if is_instance_valid(main):
		main.free()
	gs.reset_new_game()
	gs._save_dir = old_dir
	for file: String in DirAccess.get_files_at(scratch):
		_check(DirAccess.remove_absolute(scratch.path_join(file)) == OK, "remove "+file)
	_check(DirAccess.remove_absolute(scratch) == OK, "remove test directory")
	if not failed:
		print("LESSON_BOOK_PASS checks=", checks, " frames=", Engine.get_process_frames())
	root.get_node("BattleAudio").finish(1 if failed else 0)
