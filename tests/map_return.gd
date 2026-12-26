extends SceneTree
## --fixed-fps 60。通过键盘与可见按钮打开、收起舆图，不能靠重建相同地点恢复。

var gs: Node
var main: Node
var checks := 0
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, detail: String) -> bool:
	checks += 1
	if not ok:
		failed = true
		printerr("MAP_RETURN_FAIL ", detail)
	return ok


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)


func _walk(code: Key, frames: int) -> void:
	_key(code, true)
	await _frames(frames)
	_key(code, false)
	await _frames(2)


func _click(button: Button) -> bool:
	if not _check(button != null and button.is_visible_in_tree() and not button.disabled, "usable button"):
		return false
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event, true)
	return true


func _choose(panel: Node, text: String) -> bool:
	for button: Button in panel.find_children("*", "Button", true, false):
		if text in button.text and button.is_visible_in_tree():
			return _click(button)
	return _check(false, "missing button " + text)


func _atlas() -> Node:
	# 略过独立视口里的预热副本。无需知道地图与下层场景的父子关系。
	for panel: Control in main.find_children("*", "Control", true, false):
		if panel.get_viewport() == root and panel.is_visible_in_tree() and panel.get("_back") is Button:
			return panel
	return null


func _open() -> bool:
	_tap(KEY_G)
	await _frames(3)
	return _check(_atlas() != null and not main._place_title.is_visible_in_tree(), "G opens map without place title")


func _close(how: String, scene: Node, area: String, quiet: bool) -> bool:
	match how:
		"Esc": _tap(KEY_ESCAPE)
		"G": _tap(KEY_G)
		"back":
			if not _click(_atlas()._back):
				return false
	var replayed := false
	for i in 18:
		await process_frame
		replayed = replayed or main._place_title.is_visible_in_tree()
	var tag := area + " " + how
	if quiet:
		_check(not replayed, tag + " no repeated place title")
	return _check(_atlas() == null and gs.current_map == area and is_instance_valid(scene)
		and main._current_scene == scene and main._hud_bar.is_visible_in_tree(), tag + " restores same scene")


func _town() -> void:
	if not _choose(main._title_overlay, "踏入青溪镇"):
		return
	_tap(KEY_F)
	await _frames(4)
	var town: Node = main._current_scene
	var player: CharacterBody3D = town.player_body
	var spawn := player.position
	# 实走至陶记门口，等题字完全褪去后再开图。
	await _walk(KEY_D, 91)
	await _walk(KEY_W, 19)
	await _frames(18)
	if not _check(player.position.distance_to(spawn) > 6.0 and main._place_title.text == "陶记客栈"
			and main._place_title.is_visible_in_tree(), "walked to inn"):
		return
	await _frames(180)
	_check(not main._place_title.is_visible_in_tree(), "inn title expired")
	for how: String in ["Esc", "G", "back"]:
		var before := player.global_position
		if not (await _open()):
			return
		await _walk(KEY_D, 10)
		if not (await _close(how, town, "qixi_town", true)):
			return
		_check(player.global_position.is_equal_approx(before), how + " no movement or respawn")
		await _walk(KEY_A if how == "G" else KEY_D, 6)
		_check(player.global_position.distance_to(before) > 0.2, how + " town movement restored")


func _chapter() -> void:
	if not _choose(main._title_overlay, "章节选读"):
		return
	await _frames(2)
	if not _choose(main._title_overlay, "持碗"):
		return
	await _frames(10)
	if not _check(gs.current_map == "posthouse" and gs.chapter.stage == "door", "posthouse entrance"):
		return
	var room: Node = main._current_scene
	var chapter: Dictionary = gs.chapter.duplicate(true)
	var feet: Vector2 = room._feet
	var elapsed: float = room._elapsed
	if not (await _open()):
		return
	# 门口的迎客动作短于这段停留。读秒、走位、快进键都不应穿过舆图。
	await _frames(90)
	_tap(KEY_F)
	await _frames(2)
	if not _check(is_instance_valid(room) and gs.chapter == chapter and room._feet == feet
			and is_equal_approx(room._elapsed, elapsed), "map freezes entrance and intercepts skip"):
		return
	if not (await _close("Esc", room, "posthouse", false)):
		return
	_check(room._feet != feet and room._elapsed > elapsed, "entrance resumes")
	_tap(KEY_F)
	await _frames(180)
	if not _check(gs.chapter.stage == "hall" and not main._place_title.is_visible_in_tree(), "hall reached"):
		return
	_check(root.get_camera_3d() == null, "idle workshop does not claim the camera")
	chapter = gs.chapter.duplicate(true)
	for how: String in ["G", "back", "Esc"]:
		feet = room._feet
		if not (await _open()):
			return
		await _walk(KEY_A, 9)
		if not (await _close(how, room, "posthouse", true)):
			return
		_check(room._feet == feet and gs.chapter == chapter, how + " preserves investigation")
		await _walk(KEY_A if how == "back" else KEY_D, 7)
		_check(room._feet != feet, how + " posthouse movement restored")

	# 明确点选异地仍应出发，与收图返回分开验证。
	if not (await _open()) or not _choose(_atlas(), "青溪镇"):
		return
	await _frames(6)
	if not _check(gs.current_map == "qixi_town" and _atlas() == null and gs.chapter == chapter,
			"posthouse to town keeps chapter"):
		return
	_check(root.get_camera_3d() == main._current_scene.camera, "town owns the camera after leaving the inn")
	if not (await _open()) or not _choose(_atlas(), "三汊驿"):
		return
	await _frames(6)
	if _check(gs.current_map == "posthouse" and _atlas() == null and gs.chapter == chapter,
			"town to posthouse keeps chapter"):
		await _workshop_return()


func _workshop_return() -> void:
	# 复用本次回到驿馆的存档。调查按实际规则走完，不伪造战术或奖励。
	for id: String in "tables hall child hall kitchen hall guess egret follow coffin plan".split(" "):
		if not _check(gs.chapter_action(id), "investigation " + id):
			return
	var plan: Dictionary = gs.chapter.duplicate(true)
	var room: Node = main._current_scene
	# 刚从舆图回来就进战，覆盖尚未提前搭好院子的路径。
	if not _check(gs.chapter_action("rope") and gs.in_combat(), "immediate workshop entry"):
		return
	var battle: Node = main._current_scene
	_check(root.get_camera_3d() == battle.camera and not room.is_visible_in_tree(), "only battle is active")
	# 压低车架耐久，真实结算失败，然后点重选战术读战前自动档。
	var cart: Dictionary = battle._get_unit("cart")
	cart.hp = 0
	cart.alive = false
	battle._check_battle_end()
	await _frames(4)
	if not _click(battle._btn_reload_auto):
		return
	await _frames(42)
	if not _check(not is_instance_valid(room) and not is_instance_valid(battle) and gs.chapter == plan,
			"tactical reload discarded old scene and restored plan"):
		return
	room = main._current_scene
	var prepared: Camera3D
	for cam: Camera3D in main.find_children("*", "Camera3D", true, false):
		if cam.get_viewport() == root:
			prepared = cam
	_check(prepared != null and root.get_camera_3d() == null, "prepared camera remains inactive")
	var elapsed: float = room._elapsed
	if not _check(gs.chapter_action("whistle") and gs.in_combat(), "reselect tactic"):
		return
	battle = main._current_scene
	_check(battle.camera == prepared and root.get_camera_3d() == prepared, "reuse prepared camera")
	_tap(KEY_R)
	for frame in 550:
		if battle._end_modal.is_visible_in_tree():
			break
		await process_frame
	if not _check(is_instance_valid(room) and not room.is_visible_in_tree() and room._elapsed == elapsed,
			"inn remains frozen in combat"):
		return
	if not _click(battle._btn_return_town):
		return
	await _frames(6)
	if not _check(is_instance_valid(room) and main._current_scene == room and room.is_visible_in_tree()
			and gs.chapter.stage == "sign" and room._page == "sign" and not room._locked,
			"victory resumes original inn at signature"):
		return
	_check(not is_instance_valid(battle) and root.get_camera_3d() == null, "battle removed on return")
	_tap(KEY_F5)
	_tap(KEY_F9)
	await _frames(5)
	_check(not is_instance_valid(room) and gs.chapter.stage == "sign" and gs.chapter.identity == ""
		and main._current_scene._page == "sign", "F9 restores saved signature in a fresh scene")


func _run() -> void:
	gs = root.get_node("GameState")
	var scratch := "user://map_return_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if not _check(DirAccess.make_dir_absolute(scratch) == OK, "isolated saves"):
		root.get_node("BattleAudio").finish(1)
		return
	var old: String = gs._save_dir
	gs._save_dir = scratch
	for chapter: bool in [false, true]:
		gs.reset_new_game()
		main = load("res://world/main.tscn").instantiate()
		root.add_child(main)
		await _frames(4)
		if chapter:
			await _chapter()
		else:
			await _town()
		main.free()
	gs.reset_new_game()
	gs._save_dir = old
	for file: String in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(file))
	_check(DirAccess.remove_absolute(scratch) == OK, "clean temporary saves")
	if not failed:
		print("MAP_RETURN_PASS checks=",checks)
	root.get_node("BattleAudio").finish(1 if failed else 0)
