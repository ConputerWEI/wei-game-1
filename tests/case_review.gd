extends SceneTree
## 30 fps 展示脚本。标题用独立三人档，新开游戏后选择验纸、磕腕，略过渡口后半对白以免揭底。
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
	main.set_process_unhandled_input(false)
	await hold(93,"party")
	assert(saved.ok and main._title_overlay._walkers.size() == 3)
	main._start_at(0)
	var town: Node = main._current_scene
	await hold(38,"gate")
	town._trigger_interaction(town._nearest_interactable)
	await hold(107,"talk")
	main._advance_dialogue()
	await hold(106,"question")
	main._dlg_btn_box.get_child(1).pressed.emit()
	for n: int in [88,107,136,146]:
		await hold(n,"paper" if n == 88 else "")
		main._advance_dialogue()
	await walk("move_right",46)
	await walk("move_up",10)
	await hold(22,"inn")
	assert(town._nearest_interactable.id == "npc_tao")
	town._trigger_interaction(town._nearest_interactable)
	for n: int in [135,146,88,98,78,118,109,97,143]:
		await hold(n,"tao" if n == 135 else ("signal" if n == 118 else ""))
		main._advance_dialogue()
	await walk("move_right",28)
	await hold(20)
	assert(town._nearest_interactable.id == "npc_chen")
	town._trigger_interaction(town._nearest_interactable)
	await hold(147,"yard")
	main._advance_dialogue()
	await hold(44)
	main._advance_dialogue()
	await hold(121,"decision")
	main._dlg_btn_box.get_child(0).pressed.emit()
	await hold(35)
	main._advance_dialogue()
	await hold(110,"parry")
	main._close_dialogue()
	main._shortcut(4)
	await hold(103,"map")
	main._current_scene._btn_bamboo.pressed.emit()
	await hold(28)
	main._begin_ferry_dialogue()
	await hold(101,"time")
	main._close_dialogue()
	main._select_ferry_route("ledger")
	var b: Node = main._current_scene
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
	for name: String in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(name))
	DirAccess.remove_absolute(scratch)
	if ok:
		print("CASE_REVIEW_PASS frames=",frames)
	else:
		printerr("CASE_REVIEW_FAIL")
	root.get_node("BattleAudio").finish(0 if ok else 1)
