extends SceneTree
## 走街构图与交互复核。用 --disable-render-loop --fixed-fps 60 --script ... -- --out=绝对目录。
## 短片用 --fixed-fps 30 --write-movie 绝对路径.avi --script ... -- --clip。
var main: Node
var town: Node
var out := ""

func _initialize() -> void:
	run.call_deferred()

func shot(id: String, frames := 4) -> void:
	for i in frames:
		await process_frame
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(out.path_join(id + ".png")) != OK:
		push_error("Capture failed: " + id)
		quit(1)
		return
	print("STREET ", id, " ", image.get_size())

func click(button: Button) -> void:
	var p := button.get_global_rect().get_center()
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.position = p
		event.global_position = p
		root.push_input(event,true)


func tap_e() -> void:
	for down: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = KEY_E
		event.physical_keycode = KEY_E
		event.pressed = down
		root.push_input(event,true)


func run() -> void:
	var clip := "--clip" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	if not clip and (not out.is_absolute_path() or DirAccess.make_dir_recursive_absolute(out) != OK):
		quit(1)
		return
	var gs := root.get_node("GameState")
	gs.auto_read = false
	gs._save_dir = "user://street_review_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	main = load("res://world/main.tscn").instantiate()
	root.add_child(main)
	if clip:
		await _movie()
		return
	await shot("title")
	gs.party.assign(["mc_shen","ally_su","ally_lu"])
	await shot("party",26)
	gs.reset_new_game()
	for b: Button in main._title_overlay.find_children("*", "Button", true, false):
		if b.text == "踏入青溪镇":
			click(b)
			break
	preload("night_opening.gd").skip(main)
	if main._title_overlay.visible or main._intro.visible:
		push_error("Title did not respond")
		quit(1)
		return
	town = main._current_scene
	await shot("gate", 16)
	if main._hud_bar.has_method("open_book"):
		click(main._hud_bar._bar.get_child(3))
		assert(main._hud_bar.reading())
		await shot("journal")
		main._hud_bar.navigate(KEY_DOWN)
		main._hud_bar.navigate(KEY_E)
		await shot("herb",16)
		main._shortcut(3)
		main._hud_bar.navigate(KEY_UP)
		main._hud_bar.navigate(KEY_E)
	town.player_body.position = Vector3(-11.2, 0, 1.45)
	await shot("near", 10)
	tap_e()
	assert(main._dlg_panel.visible and main._dlg_choices.is_empty() and main._dlg_lines.size() == 6)
	await shot("talk", 36)
	main._advance_dialogue()
	await shot("question",42)
	main._advance_dialogue()
	assert(main._expressions[main._dlg_index].key == "e01_observe")
	await shot("paper",30)
	main._advance_dialogue()
	main._advance_dialogue()
	await shot("hand",14)
	main._advance_dialogue()
	await shot("promise",35)
	main._advance_dialogue()
	assert(not main._dlg_panel.visible and gs.quest_stage == "letter_received")
	for entry: Array in [["inn",-1,2.4],["side",-4.2,1.4],["south",0,8.6],["cart",-6.2,7.6],["doctor",3.4,8.4],["smith",-12,8.6],["east",9.8,7.2],["chen",7.7,1.55]]:
		town.player_body.position = Vector3(entry[1],0,entry[2])
		await shot(entry[0], 14)
	click(main._hud_bar._bar.get_child(4))
	await shot("map")
	assert(gs.current_map == "world_map_mini")
	if not gs.enter_posthouse("rescue"):
		quit(1)
		return
	await shot("posthouse",56)
	tap_e()
	assert(gs.chapter.stage == "welcome")
	await shot("welcome",58)
	root.get_node("BattleAudio").finish(0)

# 30 帧固定步长录下走街与操作，性能另用 --perf-probe 验证。
func _movie() -> void:
	var success := true
	for frame in 892:
		await process_frame
		match frame:
			54:
				main._start_at(0)
				preload("night_opening.gd").skip(main)
				main.set_process_unhandled_input(false)
				town = main._current_scene
			118:
				tap_e()
				success = success and main._dlg_speaker.text == "阿九" and main._dlg_lines.size() == 6 and main._dlg_choices.is_empty()
			144,166,187,209,228,244:
				main._advance_dialogue()
			249:
				success = success and not main._dlg_panel.visible
				Input.action_press("move_right")
			295:
				Input.action_release("move_right")
				Input.action_press("move_up")
			304:
				Input.action_release("move_up")
			326:
				tap_e()
				success = success and main._dlg_speaker.text == "陶掌柜" and main._dlg_lines.size() == 9 and main._dlg_choices.is_empty()
			363,396,427,458,490,532,574,611,646:
				main._advance_dialogue()
			651:
				success = success and not main._dlg_panel.visible and root.get_node("GameState").quest_stage == "inn_delivered"
				Input.action_press("move_down")
			693:
				Input.action_release("move_down")
				Input.action_press("move_left")
			722:
				Input.action_release("move_left")
			746:
				main._shortcut(3)
				success = success and main._hud_bar.reading()
			778:
				main._hud_bar.navigate(KEY_DOWN)
			807:
				main._hud_bar.navigate(KEY_ENTER)
			832:
				main._shortcut(4)
				success = success and root.get_node("GameState").current_map == "world_map_mini"
	print("STREET_MOVIE_PASS" if success else "STREET_MOVIE_FAIL")
	root.get_node("BattleAudio").finish(0 if success else 1)
