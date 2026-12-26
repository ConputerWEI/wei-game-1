extends SceneTree
## --fixed-fps 60。只移动真实场景中的主角，不调用题字组件的显示、隐藏或计时接口。
var checks := 0
var failed := false
var gs: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, detail: String) -> bool:
	checks += 1
	if not ok:
		failed = true
		printerr("PLACE_TITLE_FAIL ",detail)
	return ok


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _shot(label: String) -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			var dir := arg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(dir)
			RenderingServer.force_draw(false)
			_check(root.get_texture().get_image().save_png(dir.path_join(label+".png")) == OK,"capture "+label)


func _expect(title: Control, place: String) -> void:
	await _frames(38)
	_shot(place)
	var text := str(title.get("text"))
	_check(title.is_visible_in_tree() and text == place,place+" got "+text)
	_check(title.mouse_filter == Control.MOUSE_FILTER_IGNORE,place+" ignores clicks")
	var center := title.global_position+title.size*0.5
	var view := title.get_viewport_rect()
	_check(absf(center.x-view.get_center().x) <= 2.0 and center.y > 0 and center.y < view.size.y*0.4,
		place+" top center "+str(center))


func _approach(player: CharacterBody3D, title: Control) -> void:
	# 录屏也只用方向动作，不通过投送位置触发地名。
	await _frames(141)
	Input.action_press("move_right")
	for i: int in 140:
		await process_frame
		if player.position.x >= -0.24:
			break
	Input.action_release("move_right")
	await _frames(10)
	Input.action_press("move_up")
	await _frames(19)
	Input.action_release("move_up")
	await _expect(title,"陶记客栈")
	await _frames(176)
	_check(not title.is_visible_in_tree(),"vanishes in front of inn")
	Input.action_press("move_down")
	await _frames(27)
	Input.action_release("move_down")
	await _frames(36)


func _street(main: Node, title: Control) -> void:
	main._start_at(0)
	preload("night_opening.gd").skip(main)
	if not _check(gs.current_map == "qixi_town" and not main._title_overlay.visible,"new game"):
		return
	await _expect(title,"青溪镇")
	var player: CharacterBody3D = main._current_scene.player_body
	if "--walk" in OS.get_cmdline_user_args():
		await _approach(player,title)
		return
	var door := Vector3(0,0,0.2)
	player.position = door
	await _expect(title,"陶记客栈")
	await _frames(180)
	_shot("客栈停留")
	_check(not title.is_visible_in_tree(),"same location fades")
	var quiet := true
	for i: int in 48:
		player.position = door+Vector3.RIGHT*(0.36 if i%16 < 8 else -0.36)
		await process_frame
		quiet = quiet and not title.is_visible_in_tree()
	_check(quiet,"small steps do not restart title")
	player.position = Vector3(0,0,3.6)
	await _frames(60)
	player.position = door
	await _expect(title,"陶记客栈")
	player.position = Vector3(-6.2,0,5.2)
	await _expect(title,"周氏铁匠铺")
	player.position = Vector3(3.4,0,6)
	await _expect(title,"许氏医馆")
	main._shortcut(4)
	await _frames(3)
	_check(gs.current_map == "world_map_mini" and not title.is_visible_in_tree(),"hide on map")


func _run() -> void:
	gs = root.get_node("GameState")
	var scratch := "user://place_title_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	if not _check(DirAccess.make_dir_absolute(scratch) == OK,"isolated saves"):
		root.get_node("BattleAudio").finish(1)
		return
	var old: String = gs._save_dir
	gs._save_dir = scratch
	for preset: int in [0,2]:
		gs.reset_new_game()
		var main: Node = load("res://world/main.tscn").instantiate()
		root.add_child(main)
		await _frames(3)
		var title := main.get("_place_title") as Control
		if _check(title != null,"main has place title"):
			_check(main._title_overlay.visible and not title.is_visible_in_tree(),"hidden at menu")
			if preset == 0:
				await _street(main,title)
			else:
				main._start_at(preset) # 1 是读档，2 才是持碗直达。
				_check(gs.current_map == "posthouse","chapter entry")
				await _expect(title,"三汊驿")
		main.free()
		if "--walk" in OS.get_cmdline_user_args():
			break
	gs.reset_new_game()
	gs._save_dir = old
	for file: String in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(file))
	_check(DirAccess.remove_absolute(scratch) == OK,"remove isolated saves")
	if not failed:
		print("PLACE_TITLE_PASS checks=",checks)
	root.get_node("BattleAudio").finish(1 if failed else 0)
