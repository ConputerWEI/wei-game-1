extends SceneTree
## --fixed-fps 60 --quit-after 2400。真实窗口加 --disable-render-loop 与 -- --out=绝对目录 截图。

const PLAN := "enter sit hall tables hall child hall kitchen hall guess egret follow coffin plan"
const Arts := preload("res://systems/plain_arts.gd")
const START := ["skill_boyu", "skill_koumen", "skill_tingchaojue", "skill_caoshangfei"]
const MANUAL := ["skill_guifan", "skill_boyu", "skill_quanzhen", "skill_caoshangfei"]
var main: Node
var gs: Node
var arts: Control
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


func _wheel(direction: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.position = arts._art_buttons[0].get_global_rect().get_center()
	event.global_position = event.position
	event.button_index = direction
	event.pressed = true
	root.push_input(event,true)


func _press(button: Button) -> bool:
	if not _check(button != null and button.is_visible_in_tree() and not button.disabled, "button unavailable: "+str(button)):
		return false
	button.pressed.emit()
	return true


func _shot(label: String) -> void:
	if out.is_empty():
		return
	# 队列重绘在帧末才提交，不能在同一输入回调里直接强制截图。
	await _frames(3)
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
	await _frames(4)
	_check(main._title_overlay.visible and not arts.visible, "starts at title")


func _old_profile() -> void:
	# 从标题读取驿站以前的 v3 旧档。两门原招故意倒序，以区别于新档随行配招。
	gs.reset_new_game()
	gs.submit_scene_event("e01_letter_pickup")
	var old: Dictionary = gs.serialize_state()
	old.schema_version = 3
	old.equipped_arts = [START[1], START[0]]
	for key: String in ["victory_notes","road_memories","wudang","luoyang","loadout","record_book","lineage"]:
		old.erase(key)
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
	_check(before.loadout == [START[1],START[0],START[2],START[3]] and before.record_book.is_empty(),
		"legacy order with two recommended passives and no invented wins")
	_tap(KEY_K)
	if not _check(arts._page.is_visible_in_tree() and not arts._rows[2].known, "locked in K"):
		return
	_press(arts._art_buttons[2])
	_check("尚未习得" in arts._feedback and "skill_guifan" not in gs.learned_skills, "locked click does not equip")
	_tap(KEY_E)
	_tap(KEY_T)
	_tap(KEY_F5)
	await _frames(3)
	_check(arts.visible and "尚未习得" in arts._feedback, "locked keyboard, no nested screen or quicksave")
	_tap(KEY_TAB)
	_check(arts._history and not arts._art_buttons[0].visible and not arts._reset.visible, "empty records")
	_tap(KEY_ESCAPE)
	_check(not arts.visible and not main._current_scene._input_locked and main._hud_bar.visible, "Esc restores town")
	_check(before == _snapshot() and FileAccess.get_file_as_bytes(path) == bytes, "old character and slot unchanged")


func _loadout() -> void:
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
	if not _check(arts._page.is_visible_in_tree() and room._locked and not main._hud_bar.visible, "K freezes room"):
		return
	_check(gs.loadout.is_empty() and arts._build.loadout == [START[0],"skill_guifan",START[2],START[3]],
		"chapter recommendation")
	_tap(KEY_1)
	_tap(KEY_DOWN)
	_check(arts._index == 1 and before == _snapshot(), "preview does not change the character")
	_tap(KEY_ENTER)
	_check(gs.loadout[0] == START[1] and gs.loadout[1] == "skill_guifan", "keyboard changes first slot")
	_tap(KEY_R)
	_check(gs.loadout.is_empty() and before == _snapshot(), "automatic restores recommendation")
	_click(arts._art_buttons[2].get_global_rect().get_center())
	if not _check(gs.loadout == ["skill_guifan",START[0],START[2],START[3]], "click swaps equipped attacks"):
		return
	_check(arts._slot_buttons[0].text == "武当绵掌" and arts._slot_buttons[1].text == "基础剑法",
		"slot titles follow swap")
	await _shot("01_outer")
	_tap(KEY_3)
	_tap(KEY_DOWN)
	var trial: Dictionary = arts._preview[arts._index]
	_check(trial.loadout == MANUAL and trial.hp == arts._build.hp+16 and trial.arts[1].power == 35,
		"inner preview stacks with sword")
	_tap(KEY_E)
	_check(gs.loadout == MANUAL and Arts.build(gs) == trial and arts._build == trial, "preview matches equip")
	await _shot("02_inner")
	_tap(KEY_RIGHT)
	_check(arts._slot == 2, "arrows never change slots on a single page")
	_tap(KEY_D)
	_check(arts._slot == 3 and arts._slot_buttons[3].text == "草上飞", "cycle to light art")
	_tap(KEY_DOWN)
	_tap(KEY_SPACE)
	_check("尚未习得" in arts._feedback and gs.loadout == MANUAL, "locked light art")
	_tap(KEY_TAB)
	_check(arts._history and not arts._art_buttons[0].visible, "history replaces list")
	_tap(KEY_R)
	_tap(KEY_E)
	_check(gs.loadout == MANUAL, "hidden equipment controls cannot mutate")
	_press(arts._records)
	_check(arts._slot == 3 and not arts._history, "history returns to same slot")
	_tap(KEY_K)
	_check(not room._locked and not arts.visible and room._feet == feet, "close K without advancing entrance")
	_check(gs.equipped_arts == before.equipped_arts and gs.learned_skills == before.learned_skills,
		"legacy fields untouched")
	if not _check(gs.save_slot("slot_2").ok, "save manual loadout"):
		return
	_tap(KEY_K)
	_press(arts._reset)
	_check(gs.loadout.is_empty(), "reset by mouse")
	if not _check(gs.load_slot("slot_2").ok, "reload slot"):
		return
	_check(gs.loadout == MANUAL and arts._build == trial, "visible sheet refreshes on read")
	_tap(KEY_I)
	_check(not room._locked and not arts.visible and not main._hero_panel.visible, "I closes only the sheet")


func _learning() -> void:
	var before := _snapshot()
	_tap(KEY_K)
	_tap(KEY_1)
	_check(arts._offset == 0 and arts._art_buttons.size() == 8 and arts._prev_button.disabled
		and not arts._next_button.disabled and arts._rows[0].grade == "入门", "eight rows on first page")
	_tap(KEY_RIGHT)
	if not _check(arts._offset == 8 and arts._index == 8 and arts._art_buttons[4].text == "全真剑法"
		and not arts._art_buttons[5].visible and arts._next_button.disabled, "second page has five entries"):
		return
	_tap(KEY_UP)
	_check(arts._index == 7 and arts._offset == 0, "up crosses page")
	_tap(KEY_DOWN)
	_check(arts._index == 8 and arts._offset == 8, "down crosses page")
	_tap(KEY_LEFT)
	_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	_check(arts._offset == 8, "mouse wheel down")
	_wheel(MOUSE_BUTTON_WHEEL_UP)
	_check(arts._offset == 0, "mouse wheel up")
	_press(arts._next_button)
	_press(arts._prev_button)
	_tap(KEY_PAGEDOWN)
	_tap(KEY_TAB)
	_check(not arts._prev_button.visible and not arts._next_button.visible, "records hide page navigation")
	_tap(KEY_TAB)
	_check(arts._offset == 8 and arts._rows[12].action == gs.art_source("skill_quanzhen_jian")
		and not arts._rows[12].action.is_empty(), "return to available manual")
	_check(arts._rows[8].action.is_empty() and not arts._rows[8].known, "still waiting for Wudang")
	_tap(KEY_E)
	_check(before == _snapshot(), "paging and locked school do not change save")
	await _shot("07_page_two")
	_click(arts._art_buttons[4].get_global_rect().get_center())
	if not _check(arts._offset == 8 and arts._index == 12 and arts._rows[12].known
		and arts._rows[12].action.is_empty() and not arts._feedback.is_empty(), "study feedback and cursor"):
		return
	_check(gs.loadout == MANUAL and gs.learned_skills == before.learned_skills and
		gs.lineage.learned == ["skill_quanzhen_jian"], "study never changes active or legacy arts")
	await _shot("08_read")
	_tap(KEY_E)
	_check(gs.loadout[0] == "skill_quanzhen_jian" and arts._offset == 8
		and arts._build.arts[0].power == 41, "separate equip with matching school and sword")
	_tap(KEY_PAGEUP)
	_press(arts._art_buttons[2])
	_check(gs.loadout == MANUAL and arts._offset == 0, "restore before cart")
	_tap(KEY_ESCAPE)


func _yard() -> void:
	# 只快进剧情准备，实际等桑禾走到位。两次合卷后，战前选择仍由真实按键提交。
	var room: Node = main._current_scene
	for action: String in PLAN.split(" "):
		if not _check(gs.chapter_action(action), action):
			return
	await _frames(128)
	if not _check(room._practice.is_visible_in_tree() and room._page == "plan" and not room._moving, "loadout offered beside tactics"):
		return
	var feet: Vector2 = room._feet
	var guest: Vector2 = room._guest
	var before := _snapshot()
	await _shot("03_plan")
	_tap(KEY_T)
	if not _check(arts._page.is_visible_in_tree() and room._locked and not main._hud_bar.visible, "T opens K sheet"):
		return
	_tap(KEY_2)
	_check(arts._slot == 1 and room._pending.is_empty(), "slot key cannot commit tactic")
	_tap(KEY_ESCAPE)
	_check(not arts.visible and not room._locked and room._practice.visible and room._buttons[1].visible
		and not room._buttons[1].disabled and main._hud_bar.visible, "Esc immediately restores tactics")
	_press(room._practice)
	_check(arts.visible and arts._slot == 0 and not arts._history, "repeat opens fresh")
	_tap(KEY_TAB)
	_tap(KEY_ESCAPE)
	_check(before == _snapshot() and room._feet == feet and room._guest == guest
		and room._pending.is_empty() and not room._locked and not main._save_modal.visible, "repeat preserves position, tactics and gear")
	var remaining: int = room._next_press - Time.get_ticks_msec()
	if remaining > 0 and remaining <= 310:
		OS.delay_msec(remaining+1)
	_tap(KEY_2)
	_check(room._pending == "whistle", "choose whistle after changing equipment")
	await _frames(95)


func _battle() -> void:
	if not _check(gs.in_combat() and gs.chapter.tactic == "whistle", "enter workshop battle"):
		return
	var board: Control = main._current_scene.board
	if not _check(board.is_visible_in_tree() and board.kind == "cart", "cart battle"):
		return
	var hero: Dictionary = board.battle.units[0]
	_check(hero.arts == Arts.build(gs).arts and hero.arts[0].name == "武当绵掌" and hero.arts[1].power == 35,
		"battle slots follow K")
	_check(gs._read_slot("auto_workshop").data.loadout == MANUAL, "tactic autosave captures K")
	_tap(KEY_K)
	_tap(KEY_T)
	_check(not arts.visible and gs.combat_mode == "TURN_BASED", "K and T cannot interrupt combat")
	_tap(KEY_2)
	_check(board.selected == 1, "second equipped attack")
	for i in 3:
		_tap(KEY_RIGHT)
	_tap(KEY_E)
	await _frames(30)
	if not _check(hero.cell == Vector2i(7,4) and board.phase == "ready" and board.selected == 1, "move then aim"):
		return
	var index: int = board.battle.at(Vector2i(9,4))
	if not _check(index > 0 and board.cursor == Vector2i(9,4), "sword picks reachable foe"):
		return
	var target: Dictionary = board.battle.units[index]
	var hp: int = target.hp
	await _shot("04_battle")
	_tap(KEY_E)
	await _frames(6)
	_tap(KEY_E)
	_check(target.hp == hp and board.phase == "attack", "no early or repeated strike")
	await _frames(12)
	_check(target.hp == hp-35 and gs.record_book.is_empty(), "one hit, no credit before win")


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
		var points: int = gs.cultivation_points
		_check(gs.remember_road("reed","kept") and gs.remember_road("wick","kept")
			and gs.remember_road("bell",choice), "collect travel memories")
		_check(gs.cultivation_points == points+4 and not gs.remember_road("bell",choice), "award points only once")
		var before := _snapshot()
		arts.open()
		_tap(KEY_4)
		_check(arts._build.light == "梯云纵" and arts._build.arts[0].name == "一阳指", "chapter unlocks")
		_check(arts._rows[5].action != "", "chapter provides manual")
		await _shot("05_light")
		_tap(KEY_TAB)
		_check(arts._history and before == _snapshot() and gs.road_memories.bell == choice,
			"viewing records does not change travel choices or re-award points")
		_tap(KEY_4)
		var active: Array = arts._build.loadout.duplicate()
		_press(arts._art_buttons[5])
		_check(arts._rows[5].known and gs.loadout.is_empty() and Arts.build(gs).loadout == active,
			"study light art without changing automatic kit")
		gs.record_match("sect",false,active)
		_tap(KEY_3)
		_check(not arts._rows[2].known and gs.lineage.wins.is_empty(), "loss does not train or unlock inner art")
		_tap(KEY_TAB)
		for id: String in Arts.record_names():
			gs.record_match(id,true,active)
		var scores: Dictionary = gs.record_book.duplicate(true)
		_check(arts._history and scores.size() == 6 and scores.sect == {"wins":1,"losses":1},
			"all records refresh without leaving the page")
		_check(arts._build.arts[0].rank == 3 and arts._build.arts[0].power == 36
			and arts._build.arts[0].heal == 2 and arts._build.hp == 150, "live rank bonus for all slots")
		await _shot("06_records_"+choice)
		_tap(KEY_TAB)
		_check(arts._slot == 2 and arts._rows[2].known, "win unlocks inner art")
		_press(arts._art_buttons[2])
		_check(arts._build.inner == "易筋经" and gs.loadout[2] == "skill_yijin", "equip awarded inner art")
		_tap(KEY_1)
		_tap(KEY_RIGHT)
		_check(arts._rows[10].action.begins_with("拜师") and arts._rows[11].action.is_empty(),
			"win permits teacher before reading disciple manual")
		_press(arts._art_buttons[2])
		_check("少林" in gs.lineage.schools and arts._rows[11].action.begins_with("研读"), "new school opens manual")
		_press(arts._art_buttons[3])
		_check(arts._rows[11].known and gs.loadout == [active[0],active[1],"skill_yijin",active[3]],
			"learning second page cannot overwrite loadout")
		_tap(KEY_3)
		var saved := _snapshot()
		if not _check(gs.save_slot("slot_2").ok, "save records and award"):
			break
		gs.reset_new_game()
		_check(arts._build.inner == "武当九阳功" and not arts._rows[2].known, "new game drops stale unlock")
		if not _check(gs.load_slot("slot_2").ok, "read records and award"):
			break
		_check(gs.record_book == scores and typeof(gs.record_book.sect.wins) == TYPE_INT,
			"integer records survive round trip")
		_check(gs.road_memories == saved.road_memories and gs.loadout == saved.loadout
			and arts._build.inner == "易筋经", "travel, selection and unlock survive round trip")
		# 好感等旧字段随 JSON 读回成浮点数。两边都按存档格式解析，再逐字段比对。
		var read_back: Dictionary = JSON.parse_string(JSON.stringify(_snapshot()))
		var written: Dictionary = JSON.parse_string(JSON.stringify(saved))
		_check(read_back.size() == written.size(), "same saved state fields")
		for key: String in written:
			_check(read_back.get(key) == written[key], "save round trip "+key)
		var bad: Dictionary = gs.serialize_state()
		_check(gs._valid_snapshot(bad), "valid record before tampering")
		bad.record_book.sect.wins = 0
		_check(not gs._valid_snapshot(bad), "cannot retain award without victory")
		arts.close()
	# 隔离档内补齐两位师父的招式与兵器，检查换兵器、两对快捷外功与战绩页输入。
	arts.open()
	var kit: Array = Arts.build(gs).loadout
	var original := _snapshot()
	_tap(KEY_X)
	_check(not arts._pairs[1].visible and _snapshot()==original,"unknown pair cannot equip")
	for id in ["skill_guifan","skill_banxiangzhong","skill_hengjianglan","skill_xudengzhen"]:
		if id not in gs.learned_skills:
			gs.learned_skills.append(id)
	for id in ["item_huilan","item_wax_spear","item_needle_set"]:
		if id not in gs.inventory:
			gs.inventory.append(id)
	gs.equipment.weapon = "item_huilan"
	arts.open()
	_check(arts._weapon.visible and arts._pairs[0].visible and arts._pairs[1].visible,"available shortcuts")
	_tap(KEY_Z)
	_check(gs.loadout.slice(0,2)==["skill_banxiangzhong","skill_guifan"], "paired sword and palm")
	_press(arts._pairs[1])
	_check(gs.loadout.slice(0,2)==["skill_hengjianglan","skill_xudengzhen"] and gs.loadout.slice(2)==kit.slice(2),"paired without changing passive slots")
	var before: Dictionary = Arts.build(gs)
	_tap(KEY_B)
	_check(gs.equipment.weapon=="item_wax_spear" and arts._build.arts[0].power==before.arts[0].power+3, "compare spear")
	_press(arts._weapon)
	_check(gs.equipment.weapon=="item_needle_set" and arts._build.arts[1].power==before.arts[1].power+3 and arts._build.arts[0]==before.arts[0],"compare needle")
	await _shot("09_pair")
	_tap(KEY_TAB)
	_tap(KEY_Z)
	_tap(KEY_B)
	_check(gs.equipment.weapon=="item_needle_set" and gs.loadout[0]=="skill_hengjianglan" and not arts._pairs[0].visible, "records read-only")
	_tap(KEY_TAB)
	_tap(KEY_Z)
	_tap(KEY_B)
	arts.close()
	await _paired_combat()
	arts.free()


func _paired_combat() -> void:
	var fight: Control = load("res://world/plain_board.gd").new()
	root.add_child(fight)
	for pair in ["sword","spear"]:
		if pair == "spear":
			arts.open()
			_tap(KEY_X)
			_tap(KEY_B)
			arts.close()
		fight.begin("sect")
		await _frames(2)
		var sword: bool = pair == "sword"
		for step in (3 if sword else 2):
			_tap(KEY_RIGHT)
		_tap(KEY_E)
		await _frames(30)
		var impact: Dictionary = fight._forecast()
		if not _check(impact.has(2) and impact.size()==(2 if sword else 1), "mark predicted recipients "+pair):
			break
		if sword:
			_check(impact.has(3) and fight.battle.preview(0,3).is_empty(),"mark off-range splash")
			await _shot("10_splash")
		_tap(KEY_E)
		await _frames(12)
		if not sword:
			await _shot("11_spear")
		for i in 800:
			await process_frame
			if fight._actor==0 and fight.phase=="ready":
				break
		_check(fight.battle.change_bonus(1)==3 and fight.battle.change_bonus(0)==0, "next art highlighted")
		_tap(KEY_2)
		await _shot("12_change_"+pair)
		_tap(KEY_E)
		await _frames(20)
		_check(fight.battle.last_move==1, "alternate skill resolves")
		_tap(KEY_ESCAPE)
		_tap(KEY_E)
		_check(not fight.visible,"exit practice")
	fight.free()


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
		await _loadout()
	if not failed:
		await _learning()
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
