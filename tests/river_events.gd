extends SceneTree
## --fixed-fps 60 --quit-after 4200。窗口加 --disable-render-loop 和 -- --out=绝对目录 实拍。

const Road := preload("res://world/road_walk.gd")
const REED := 3
const WICK := 4
const BELL := 5
const CHAPTER := "enter sit hall tables hall child hall kitchen hall guess egret follow coffin plan whistle won hidden board trace finish"
var gs: Node
var main: Node
var atlas: Control
var events: Control
var scratch := ""
var out := ""
var checks := 0
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failed = true
		printerr("RIVER_EVENTS_FAIL frame=", Engine.get_process_frames(), " ", label)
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


func _shot(label: String) -> void:
	if out.is_empty():
		return
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	_check(image != null and not image.is_empty() and image.save_png(out.path_join("river_"+label+".png")) == OK, label)


func _title() -> void:
	if is_instance_valid(main):
		main.free()
	gs.reset_new_game()
	main = load("res://world/main.tscn").instantiate()
	root.add_child(main)
	atlas = main._atlas
	events = atlas._events
	await _frames(4)


func _read(slot: String) -> bool:
	await _title()
	main._title_overlay._buttons[1].pressed.emit()
	if slot == "auto_road":
		await _frames(3)
		_shot("13_saves")
	var button := main._save_body.find_child("read_"+slot, true, false) as Button
	if not _check(button != null and button.is_visible_in_tree() and not button.disabled, "read "+slot):
		return false
	button.pressed.emit()
	await _frames(6)
	return _check(not main._title_overlay.visible and not main._save_modal.visible, "loaded "+slot)


func _on_map() -> bool:
	return main._current_scene == atlas and atlas.is_visible_in_tree() and gs.current_map == "world_map_mini"


func _open() -> bool:
	_tap(KEY_G)
	await _frames(6)
	return _check(_on_map() and not events.active() and not main._hud_bar.visible, "G opens the road")


# 地名按钮只负责选路。走到标记后用 E 查访，锁住的地点也应能走近并读到原因。
func _approach(id: int, shot: String = "") -> bool:
	var signpost: Button = atlas._signs[id]
	if not _check(signpost.is_visible_in_tree() and not signpost.disabled, "travel to "+signpost.text):
		return false
	var from: Vector2 = atlas._walk.feet
	var point := signpost.get_global_transform_with_canvas() * (signpost.size * 0.5)
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = point
		click.global_position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		click.pressed = down
		root.push_input(click, true)
	await _frames(8)
	if not _check(atlas._walk.feet != from and not atlas._walk.route.is_empty() and not events.active(), "walk begins "+signpost.text):
		return false
	if not shot.is_empty():
		_shot(shot)
	for i in 500:
		if atlas._walk.route.is_empty():
			break
		await process_frame
	await _frames(3)
	return _check(_on_map() and atlas._near == id and atlas._walk.feet.is_equal_approx(Road.stop(id))
		and not events.active(), "wait for E at "+signpost.text)


func _phase(expected: String) -> bool:
	return _check(_on_map() and events.active() and events._phase == expected,
		"expected "+expected+", got "+str(events._phase))


func _advance(expected: String, code: Key = KEY_E) -> bool:
	_tap(code)
	await _frames(16)
	return _phase(expected)


func _close(code: Key = KEY_ESCAPE) -> void:
	var feet: Vector2 = atlas._walk.feet
	_tap(code)
	await _frames(16)
	_check(_on_map() and not events.active() and atlas._walk.feet == feet, "return to the same road marker")


func _at(seconds: float, phase: String) -> bool:
	for i in 200:
		if events._phase != phase or events._time >= seconds:
			break
		await process_frame
	return _phase(phase) and _check(absf(events._time - seconds) < 0.035, "timing "+phase)


func _locked(id: int, name: String) -> void:
	var before: Dictionary = gs.road_memories.duplicate()
	if not (await _approach(id)):
		return
	_tap(KEY_E)
	await _frames(16)
	_check(not events.active() and not atlas._notice.is_empty() and _on_map()
		and gs.road_memories == before, "locked "+name)
	events.begin("wick" if id == WICK else "bell")
	_check(not events.active(), "direct entry also checks "+name)


func _riverside() -> void:
	await _title()
	main._title_overlay._buttons[0].pressed.emit()
	_tap(KEY_F)
	await _frames(5)
	var town: Node = main._current_scene
	var gate: Vector3 = town.player_body.position
	if not (await _open()):
		return
	_shot("01_map")
	await _locked(WICK, "wick before Chen")
	if failed or not (await _approach(REED)):
		return
	if not (await _advance("reed_in")):
		return
	_tap(KEY_E)
	_check(events._phase == "reed_in" and not gs.road_memories.has("reed"), "too early for the knot")
	if not (await _at(1.35, "reed_in")):
		return
	_shot("02_reed")
	if not (await _advance("reed_done")):
		return
	_shot("03_knot")
	await _close()
	_check(gs.road_memories == {"reed": "kept"} and atlas._insight.visible and gs.cultivation_points == 1, "reed kept at any stage")
	if not (await _advance("reed_back")):
		return
	await _close()
	_check(not atlas._insight.visible and gs.cultivation_points == 1, "no double rewards")
	_tap(KEY_G)
	await _frames(3)
	_check(main._current_scene == town and town.player_body.position == gate, "street did not advance under the map")
	for id: String in ["e01_letter_pickup","e02_inn_delivery","e04_ambush_jade"]:
		_check(gs.submit_scene_event(id).ok, id)
	if not (await _open()) or not (await _approach(WICK)) or not (await _advance("wick_in")):
		return
	await _frames(46)
	_shot("04_lamps")
	for code: Key in [KEY_1, KEY_2]:
		_tap(code)
		await _frames(42)
		_check(events.active() and not gs.road_memories.has("wick"), "windward lamp allows a retry")
	if not (await _advance("wick_done", KEY_3)):
		return
	_shot("05_lit")
	await _close()
	if not (await _advance("wick_back")):
		return
	await _close()
	_check(not atlas._insight.visible and gs.cultivation_points == 2, "both roadside lessons credited once")
	await _locked(BELL, "bell before closing the case")
	_check(gs.road_memories == {"reed": "kept", "wick": "kept"} and DirAccess.get_files_at(scratch).is_empty(),
		"two memories, no implicit disk writes")


func _after_chapter() -> bool:
	# 单独准备章末档，沿用刚在地图取得的两处见闻。战斗过程另由实战测试覆盖。
	main.free()
	gs.current_map = "qixi_bamboo"
	if not _check(gs.choose_ferry_route("ledger").ok and gs.complete_ferry_battle("ledger", true).ok
			and gs.request_turn_in().ok and gs.invite_companion("ally_lu").ok and gs.enter_posthouse(), "chapter setup"):
		return false
	for action: String in CHAPTER.split(" "):
		if not _check(gs.chapter_action(action), action):
			return false
	if not _check(gs.chapter.finished and gs.save_slot("slot_1").ok, "finished chapter slot"):
		return false
	if not (await _read("slot_1")) or not (await _open()):
		return false
	_check(gs.road_memories.size() == 2 and gs.party.has("ally_lu"), "earlier visits survive the chapter")
	if not (await _approach(BELL, "06_trail")):
		return false
	return _check(gs.save_slot("before_bell").ok, "save at bell before deciding")


func _swing(catch_it: bool, capture: bool) -> void:
	if not (await _advance("swing")):
		return
	_tap(KEY_E)
	_check(events._phase == "swing" and not gs.road_memories.has("bell"), "too early to intercept")
	if not (await _at(2.20, "swing")):
		return
	if catch_it:
		if capture:
			_shot("07_swing")
		_tap(KEY_E)
	else:
		await _frames(50)
	var result := "caught" if catch_it else "struck"
	await _frames(14)
	if not _phase(result):
		return
	if capture:
		_shot("08_caught" if catch_it else "10_struck")
	_tap(KEY_E)
	_check(events._phase == result and not gs.road_memories.has("bell"), "a rapid E cannot accept "+result)
	await _frames(25)


func _bell(quiet: bool, slot: String) -> void:
	var reserve: int = gs.cultivation_points
	var outcome := "quiet" if quiet else "rung"
	for page: String in ["bell_in","bell_trade","bell_warn"]:
		if not (await _advance(page)):
			return
	# 两种结果都允许反悔。先试另一种，再按 R 回到放槌之前。
	await _swing(not quiet, false)
	if failed or not (await _advance("bell_warn", KEY_R)):
		return
	_check(not gs.road_memories.has("bell"), "R never commits a result")
	await _swing(quiet, true)
	if failed or not (await _advance(outcome)):
		return
	await _frames(44)
	_shot("09_quiet" if quiet else "11_rung")
	_check(gs.road_memories.get("bell") == outcome and gs.cultivation_points == reserve+2, "confirm "+outcome)
	if quiet:
		var target := scratch.path_join(slot+".json")
		var before := FileAccess.get_file_as_string(target)
		_tap(KEY_F5)
		_check(events.active() and not before.is_empty() and FileAccess.get_file_as_string(target) == before,
			"before returning to the road, keep the original slot")
		await _close(KEY_E)
		_check(atlas._insight.visible and FileAccess.get_file_as_string(target) == before, "road autosave leaves manual saves alone")
		_shot("12_insight")
		_tap(KEY_F5)
		await _frames(3)
		_check(FileAccess.get_file_as_string(target) != before, "F5 saves the outcome on the road")
	else:
		await _close(KEY_ESCAPE)
		_check(gs.save_slot(slot).ok, "save "+outcome)


func _revisit(slot: String, outcome: String) -> void:
	if not (await _read(slot)) or not _check(_on_map() and not events.active(), "load atlas from title"):
		return
	events.begin("bell")
	await _frames(18)
	if not _phase(outcome+"_back"):
		return
	await _close()
	_check(gs.road_memories == {"reed": "kept", "wick": "kept", "bell": outcome}
		and gs.chapter.finished and gs.chapter.identity == "hidden", "revisit preserves "+outcome)


func _run() -> void:
	gs = root.get_node("GameState")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			out = arg.trim_prefix("--out=")
			if not _check(out.is_absolute_path() and DirAccess.make_dir_recursive_absolute(out) == OK, "output directory"):
				root.get_node("BattleAudio").finish(1)
				return
	scratch = "user://river_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if not _check(DirAccess.make_dir_absolute(scratch) == OK, "isolated saves"):
		root.get_node("BattleAudio").finish(1)
		return
	var previous: String = gs._save_dir
	gs._save_dir = scratch
	await _riverside()
	if not failed and (await _after_chapter()):
		await _bell(true, "slot_1")
		if not failed and _check(gs.load_slot("before_bell").ok and not gs.road_memories.has("bell"), "rollback before decision"):
			await _bell(false, "slot_2")
		if not failed:
			_check("留渡" in gs.list_save_summary("slot_1") and "开路" in gs.list_save_summary("auto_road"),
				"distinguish the two roads in the save menu")
			await _revisit("slot_1", "quiet")
			await _revisit("slot_2", "rung")
			await _revisit("auto_road", "rung")
	if is_instance_valid(main):
		main.free()
	gs.reset_new_game()
	gs._save_dir = previous
	for file: String in DirAccess.get_files_at(scratch):
		_check(DirAccess.remove_absolute(scratch.path_join(file)) == OK, "remove "+file)
	_check(DirAccess.remove_absolute(scratch) == OK, "remove scratch directory")
	if not failed:
		print("RIVER_EVENTS_PASS checks=", checks, " frames=", Engine.get_process_frames())
	root.get_node("BattleAudio").finish(1 if failed else 0)
