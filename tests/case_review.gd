extends SceneTree
## 以独立槽位连走新档到渡口。F 仅跳过片头，进入街景后按正文长度安排 E，保留完整走位和转场。
var main: Node
var state: Node
var out := ""
var stills := false
var scratch := ""
var frames := 0


func _initialize() -> void:
	record.call_deferred()


func hold(count: int, name := "") -> void:
	for i in count:
		await process_frame
		frames += 1
	if stills and not name.is_empty():
		RenderingServer.force_draw(false)
		var image := root.get_texture().get_image()
		assert(image.save_png(out.path_join(name+".png")) == OK)
		print("CASE ",name," ",image.get_size())


func walk(action: String, count: int) -> void:
	Input.action_press(action)
	await hold(count)
	Input.action_release(action)


func lines() -> void:
	var targets := {"e01_letter_pickup":"gate_talk","e01_observe":"ash","e02_inn_delivery":"tao",
		"e02_signal":"bowl","e02_fold":"case","e02_warning":"shards","e03_shard":"inspect",
		"e04_shout":"push","e04_second":"hook","e04_parry":"parry","e04_bind":"bind",
		"e04_ambush_jade":"jade","e04_escort":"aid","e05_ajiu":"answer","e05_arrow":"arrow","e05_oar":"oar"}
	for line in main._dlg_lines.size():
		assert(main._dlg_panel.visible and main._dlg_choices.is_empty())
		var cue: Dictionary = main._expressions[line]
		var n := roundi((main._lead_time + clampf(0.76+main._dlg_lines[line].length()/7.6,1.65,7.4))*30)
		var shot: String = targets.get(cue.key,"") if cue.index == 0 else ""
		var when := 27
		match cue.key:
			"e01_letter_pickup":
				if cue.index == 1:
					shot = "paper"
					when = 34
			"e02_fold": when = 18
			"e02_warning": when = 17
			"e04_shout": when = 17
			"e04_second": when = 6
			"e04_ambush_jade": when = 20
			"e04_escort":
				if cue.index == 2:
					shot = "carry"
					when = 25
			"e05_arrow": when = 11
		await hold(when,shot)
		await hold(maxi(0,n-when))
		main._advance_dialogue()


func watch_scene(town: Node) -> void:
	var first := frames
	assert(main._directed and main._dlg_panel.visible and state.auto_read)
	for i in 1260:
		if not main._dlg_panel.visible:
			break
		assert(main._dlg_choices.is_empty())
		await hold(1)
	assert(not town._input_locked and not town._stage.running and not main._dlg_panel.visible)
	print("PLAY_THROUGH scene ",state.quest_stage," seconds=", (frames-first)/30.0)


func tap() -> void:
	var e := InputEventAction.new()
	e.action = "interact"
	e.pressed = true
	root.push_input(e)
	e.pressed = false
	root.push_input(e)


func opening() -> void:
	# 不注入任何对白推进、剧情标记或位移，等每段自动完成再以原键位走街。
	state.auto_read = true
	main._start_at(0)
	preload("night_opening.gd").skip(main)
	var town: Node = main._current_scene
	await hold(35)
	tap()
	await watch_scene(town)
	await walk("move_right",46)
	await walk("move_up",10)
	await hold(9)
	tap()
	await watch_scene(town)
	await hold(22)
	await walk("move_right",26)
	await watch_scene(town)
	await walk("move_right",18)
	await hold(21)
	assert(state.quest_stage == "ambush_done" and not town._input_locked)
	print("OPENING_MOVIE_PASS frames=",frames)


func record() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
			stills = true
	if stills and (not out.is_absolute_path() or DirAccess.make_dir_recursive_absolute(out) != OK):
		quit(1)
		return
	state = root.get_node("GameState")
	scratch = "user://case_review_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(scratch) != OK:
		quit(1)
		return
	state._save_dir = scratch
	state.party.assign(["mc_shen","ally_su","ally_lu"])
	var saved: Dictionary = state.save_slot("slot_1")
	state.reset_new_game()
	main = load("res://world/main.tscn").instantiate()
	root.add_child(main)
	if "--opening-only" in OS.get_cmdline_user_args():
		await opening()
		cleanup(true)
		return
	state.auto_read = false
	await hold(55,"party")
	assert(saved.ok and main._title_overlay._walkers.size() == 3)
	main._start_at(0)
	preload("night_opening.gd").skip(main)
	main.set_process_unhandled_input(false)
	var town: Node = main._current_scene
	await hold(31,"gate")
	town._trigger_interaction(town._nearest_interactable)
	await lines()
	await walk("move_right",46)
	await walk("move_up",10)
	await hold(15,"inn")
	assert(town._nearest_interactable.id == "npc_tao")
	town._trigger_interaction(town._nearest_interactable)
	await lines()
	await hold(13,"evidence")
	await walk("move_left",8)
	await walk("move_up",5)
	await hold(13,"trail")
	assert(town._nearest_interactable.id == "bowl_shards")
	town._trigger_interaction(town._nearest_interactable)
	await lines()
	await walk("move_down",10)
	await walk("move_left",8)
	await hold(14,"footprints")
	assert(town._nearest_interactable.id == "wet_prints")
	town._trigger_interaction(town._nearest_interactable)
	await lines()
	await walk("move_up",6)
	await walk("move_right",40)
	await hold(10,"yard")
	assert(town._stage.running and main._dlg_panel.visible)
	await lines()
	await walk("move_right",30)
	main._shortcut(4)
	await hold(41,"map")
	main._current_scene._btn_bamboo.pressed.emit()
	await hold(23,"shore")
	await walk("move_right",34)
	await hold(16,"approach")
	var shore: Node = main._current_scene
	print("DOCK_NEAR ",shore._dock_near == shore._btn_qin," ",shore._dock_cast._hero.position)
	shore._btn_qin.pressed.emit()
	await lines()
	await hold(44,"choice")
	main._select_ferry_route("ledger")
	var b: Node = main._current_scene
	await hold(26,"board")
	await hold(26,"depart")
	await hold(26,"arrival")
	assert(b._in_battle)
	await hold(48,"battle")
	b._btn_auto.pressed.emit()
	for i in 540:
		var frame := ""
		if i == 18:
			frame = "march"
		if i == 34:
			frame = "auto"
		await hold(1,frame)
		if b._end_modal.visible:
			break
	await hold(75,"won")
	var ok: bool = state.quest_stage == "battle_won" and b._battle_over and not b._auto_enabled
	cleanup(ok)


func cleanup(ok: bool) -> void:
	for name: String in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(name))
	DirAccess.remove_absolute(scratch)
	if ok:
		print("CASE_REVIEW_PASS frames=",frames)
	else:
		printerr("CASE_REVIEW_FAIL")
	root.get_node("BattleAudio").finish(0 if ok else 1)
