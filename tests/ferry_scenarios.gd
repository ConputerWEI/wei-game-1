extends RefCounted

var root: Window
var runs := 0
var dialogues := 0
var tactics_done := false

## Run with tools/test_godot.py so no personal save slots are touched.
var failures: Array[String] = []
var gs: Node
var dl: Node


func check(value: bool, detail: String) -> void:
	if not value:
		failures.append(detail)
		printerr("FAIL " + detail)


func run(window: Window) -> void:
	root = window
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("wei_test_"):
		printerr("Use tools/test_godot.py to isolate saves.")
		check(false, "unsafe test namespace")
		return
	gs = root.get_node("GameState")
	dl = root.get_node("DataLoader")
	check(dl.data_source == "generated_json", "must load the generated index")
	for table: String in ["martial_arts", "npcs", "meridians", "dialogues", "quests", "items", "maps"]:
		var expected: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://generated/data/" + table + ".json"))
		check(dl.get(table) == expected, "loaded table differs from JSON: " + table)
	await _check_town_input()
	_check_tactics()
	gs.reset_new_game()
	for route: String in ["rescue", "ledger"]:
		for herb: bool in [false, true]:
			for spear: bool in [false, true]:
				await _check_ferry_dialogue(herb, spear, route)
		for side: bool in [false, true]:
			for live: bool in [false, true]:
				_run_route(route, side, live)
	check(runs == 8 and dialogues == 8 and tactics_done, "scenario count")


func _check_town_input() -> void:
	var main: Node = load("res://world/main.tscn").instantiate()
	root.add_child(main)
	main._title_overlay.visible = false
	main._set_active_scene_locked(false)
	await root.get_tree().physics_frame
	await root.get_tree().physics_frame
	var event: InputEventAction = InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	root.push_input(event)
	check(gs.quest_stage == "letter_received" and main._dlg_panel.visible, "E opens dialogue")
	check(main._dlg_index == 0, "interaction skipped the first line")
	main._open_save_modal()
	check(not main._save_modal.visible, "do not open menus during dialogue")
	main._close_dialogue()
	gs.set_player_name("林过江")
	main._current_scene._trigger_interaction({"id": "npc_tao"})
	check("林过江" in main._dlg_speakers and "陈伯" in main._dlg_speakers, "inn speaker labels")
	main._close_dialogue()
	main._current_scene._trigger_interaction({"id": "npc_chen"})
	check("陆铮" in main._dlg_speakers and "苏晚晴" in str(main._dlg_lines), "escort introduced before dock")
	main.free()


func _run_route(route: String, side: bool, live: bool) -> void:
	var context: String = "%s side=%s live=%s " % [route, side, live]
	gs.reset_new_game("江小雨")
	check(not gs.choose_ferry_route(route).ok, context + "cannot skip introduction")
	for event: String in ["e01_letter_pickup", "e02_inn_delivery", "e03_umbrella_clue", "e04_ambush_jade"]:
		var result: Dictionary = gs.submit_scene_event(event)
		check(result.ok and not result.dialogue_ids.is_empty(), context + event)
	var dlg: Dictionary = dl.get_dialogue("e02_inn_delivery", gs.get_dialogue_vars())
	check("江小雨" in str(dlg.lines) and "{player_name}" not in str(dlg.lines), context + "rename")
	if side:
		for event: String in ["q_herb_ask", "q_herb_collect", "q_herb_turnin", "q_spear_collect", "q_spear_turnin"]:
			check(gs.submit_scene_event(event).ok, context + event)
		check(gs.flags.chen_awake, context + "herb quest")
	gs.current_map = "qixi_bamboo"
	# Block the temporary file with a directory. The choice must be retryable.
	var temp_path: String = "user://saves/auto_pre_ferry.json.tmp"
	check(DirAccess.make_dir_recursive_absolute(temp_path) == OK, context + "inject write failure")
	var failed: Dictionary = gs.choose_ferry_route(route)
	check(not failed.ok and failed.get("error_code") == "AUTO_SAVE_FAILED", context + "autosave failure")
	check(gs.quest_stage == "ambush_done" and gs.ferry_choice.is_empty(), context + "no choice committed")
	check(DirAccess.remove_absolute(temp_path) == OK, context + "restore writes")
	var chosen: Dictionary = gs.choose_ferry_route(route)
	check(chosen.ok and chosen.auto_save_result.ok, context + "autosave")
	check(not gs.choose_ferry_route(route).ok, context + "duplicate choice")
	var battle: Node = load("res://world/qixi_bamboo.tscn").instantiate()
	root.add_child(battle)
	check(battle._in_battle, context + "scene entry")
	check(not gs.save_slot("slot_1").ok, context + "cannot overwrite slot during combat")
	check(not battle._is_walkable(Vector2i(6, 5)) and battle._is_walkable(Vector2i(6, 4)), context + "crossing")
	var before: String = JSON.stringify(battle._units)
	gs.request_mode_toggle()
	gs.request_mode_toggle()
	check(before == JSON.stringify(battle._units), context + "mode toggle changed units")
	# Exercise the real grid, damage, AI, gong clock and win/lose callback.
	if route == "ledger":
		for turn: int in range(16):
			if battle._battle_over:
				break
			battle._finish_active_turn(battle._get_unit(battle._active_unit_id))
		check(battle._battle_over and gs.quest_stage == "ferry_chosen", context + "timeout")
		check(gs.cultivation_points == 0 and not gs.request_turn_in().ok, context + "failed fight paid rewards")
		battle._btn_retry.pressed.emit()
	if live:
		# Exercise the Tab action while the next command is pending, including the last 10 ATB.
		var tab: InputEventAction = InputEventAction.new()
		tab.action = "toggle_combat_mode"
		tab.pressed = true
		root.push_input(tab)
		check(gs.combat_mode == "REAL_TIME", context + "Tab selects live")
		battle._finish_active_turn(battle._get_unit("mc_shen"))
		root.push_input(tab)
		battle._process(0.01)
		check(battle._active_unit_id == "ally", context + "no stall returning to turns")
		battle.start_ferry_battle(route)
		battle._active_unit_id = ""
		battle._gong_pending = false
		battle._sim_steps = 99
		for unit: Dictionary in battle._units:
			if unit.team != "escort":
				unit.atb = 990
		root.push_input(tab)
		battle._process(0.09)
		check(battle._active_unit_id == "mc_shen" and battle._sim_steps == 100 and battle._gong_count == 0, context + "990 + 10")
	var hero_turn: int = 0
	for turn: int in range(16):
		if battle._battle_over:
			break
		if live and battle._active_unit_id.is_empty():
			battle._process(0.09)
			if battle._battle_over:
				break
		if live:
			check(battle._active_unit_id == "mc_shen", context + "companion should use AI")
		var active: Dictionary = battle._get_unit(battle._active_unit_id)
		if active.is_empty():
			break
		if active.id == "mc_shen":
			hero_turn += 1
			if route == "ledger":
				if hero_turn == 1:
					battle._on_grid_cell_clicked(Vector2i(7, 4))
				elif hero_turn == 2:
					battle._on_grid_cell_clicked(Vector2i(8, 4))
				if hero_turn >= 2:
					battle._selected_skill = "koumen"
					battle._on_grid_cell_clicked(Vector2i(9, 4))
					continue
		elif route == "rescue":
			battle._selected_skill = "heal"
			battle._on_grid_cell_clicked(Vector2i(2, 4))
			continue
		battle._finish_active_turn(active)
	check(battle._battle_over and gs.quest_stage == "battle_won", context + "battle " + str(battle._hud_log.text))
	if route == "rescue":
		check(battle._gong_count == 4 and battle._get_unit("npc_ajiu").hp > 0, context + "escort")
		if live:
			check(battle._get_unit("npc_ajiu").hp == 40, context + "Su healed escort before last shot")
	battle.free()
	gs.current_map = "qixi_town"
	var turn_in: Dictionary = gs.request_turn_in()
	check(turn_in.get("reward_name") == dl.items[dl.get_ferry_route(route).reward].name, context + "item name")
	check(turn_in.ok and gs.request_turn_in().get("already_claimed", false), context + "turn in")
	check(gs.cultivation_points == 1, context + "grant once")
	var is_rescue: bool = route == "rescue"
	check(gs.clue_unlocked == ("wudang_cipher" if is_rescue else "luoyang_rubbing"), context + "clue")
	check(gs.inventory.has("item_chipped_bowl") == is_rescue and gs.inventory.has("item_luoyang_rubbing") != is_rescue, context + "rewards")
	for actor: String in ["ally_su", "ally_lu"]:
		check(gs.invite_companion(actor).ok == (side or actor == chosen.ally_id), context + actor)
	check(gs.unlock_meridian_node("mer_atk_1").ok and not gs.unlock_meridian_node("mer_atk_1").ok, context + "meridians")
	var slot: String = "verify_" + route
	check(gs.save_slot(slot).ok, context + "manual save")
	check(gs.load_slot("auto_pre_ferry").ok and gs.quest_stage == "ambush_done" and gs.ferry_choice == "", context + "load auto")
	check(gs.load_slot(slot).ok and gs.quest_stage == "reported" and gs.ferry_choice == route, context + "load manual")
	check(gs.get_scene_props().ajiu_in_inn == is_rescue, context + "inn props")
	var broken: Dictionary = gs.serialize_state()
	broken.player_name = "错误存档"
	broken.flags.erase("q_herb_done")
	var file: FileAccess = FileAccess.open("user://saves/invalid.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(broken))
	file.close()
	check(not gs.load_slot("invalid").ok and gs.player_name == "江小雨", context + "reject incomplete save")
	broken = gs.serialize_state()
	broken.player_name = "  "
	file = FileAccess.open("user://saves/invalid.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(broken))
	file.close()
	check(not gs.load_slot("invalid").ok and gs.player_name == "江小雨", context + "reject blank name")
	runs += 1


func _press_button(panel: Control, label: String) -> bool:
	for button: Node in panel.find_children("*", "Button", true, false):
		if label in button.text and not button.is_queued_for_deletion() and button.is_visible_in_tree():
			button.pressed.emit()
			return true
	return false


func _check_ferry_dialogue(herb: bool, spear: bool, route: String) -> void:
	gs.reset_new_game("江小雨")
	var main: Node = load("res://world/main.tscn").instantiate()
	root.add_child(main)
	main._title_overlay.visible = false
	main._set_active_scene_locked(false)
	for event: String in ["e01_letter_pickup", "e02_inn_delivery", "e04_ambush_jade"]:
		gs.submit_scene_event(event)
	if herb:
		for event: String in ["q_herb_ask", "q_herb_collect", "q_herb_turnin"]:
			gs.submit_scene_event(event)
	if spear:
		gs.submit_scene_event("q_spear_collect")
		gs.submit_scene_event("q_spear_turnin")
	main._switch_scene("qixi_bamboo", "")
	await root.get_tree().process_frame
	var bamboo: Node = main._current_scene
	check(_press_button(bamboo._dock_ui, "秦婆"), "dock conversation button")
	var actors: Array[String] = []
	var words: Array[String] = []
	for step: int in range(32):
		if not main._dlg_panel.visible:
			break
		check(not main._ferry_modal.visible and gs.ferry_choice.is_empty(), "no early choice")
		actors.append(main._dlg_speaker.text)
		words.append(main._dlg_text.text)
		if step == 0:
			root.get_node("EventBus").ferry_choice_requested.emit()
		if main._dlg_index + 1 == main._dlg_lines.size():
			check(_press_button(main._dlg_btn_box, "知道了"), "finish Qin's dialogue")
		else:
			var advance: InputEventAction = InputEventAction.new()
			advance.action = "interact"
			advance.pressed = true
			root.push_input(advance)
	check("苏晚晴" in actors and "陆铮" in actors and "阿九" in actors, "ferry speakers")
	check("江小雨" in str(words) and "{player_name}" not in str(words), "ferry name")
	for pair: Array in [["e05_herb", herb], ["e05_spear", spear]]:
		check((dl.dialogues[pair[0]].lines[0] in words) == pair[1], "wrong branch " + pair[0])
	check(main._ferry_modal.visible and not main._dlg_panel.visible, "dialogue then choice")
	check(gs.quest_stage == "ambush_done" and gs.ferry_choice == "", "no choice before player confirms")
	check(_press_button(main._ferry_modal, "选择守渡" if route == "rescue" else "选择截账"), "route button")
	check(bamboo._in_battle and gs.ferry_choice == route, "chosen battle")
	# Full battle is covered separately. Drive the actual inn and both follow-up conversations.
	gs.complete_ferry_battle(route, true)
	main._switch_scene("qixi_town", "inn")
	await root.get_tree().process_frame
	var town: Node = main._current_scene
	town._trigger_interaction({"id": "npc_tao"})
	check(main._dlg_panel.visible and ("武当" in str(main._dlg_lines)) == (route == "rescue"), "inn clue")
	check(("洛阳" in str(main._dlg_lines)) == (route == "ledger"), "inn rubbing")
	main._close_dialogue()
	for actor: String in ["su", "lu"]:
		var key: String = "e09_" + route + "_" + actor
		town._trigger_interaction({"id": "ally_" + actor})
		check(main._dlg_panel.visible and main._dlg_text.text == dl.dialogues[key].lines[0], key)
		var invite: bool = int(gs.affection["ally_" + actor]) >= 80
		check((dl.dialogues["e09_invite_" + actor].lines[0] in main._dlg_lines) == invite, "invitation " + key)
		main._close_dialogue()
	check(gs.cultivation_points == 1, "no payout when revisiting")
	check(gs.load_slot("auto_pre_ferry").ok and gs.ferry_choice.is_empty(), "dialogue auto save")
	main.free()
	dialogues += 1


func _check_tactics() -> void:
	gs.reset_new_game()
	var battle: Node = load("res://world/qixi_bamboo.tscn").instantiate()
	root.add_child(battle)
	battle.start_ferry_battle("rescue")
	var hero: Dictionary = battle._get_unit("mc_shen")
	var ally: Dictionary = battle._get_unit("ally")
	var hook: Dictionary = battle._get_unit("enemy_hook")
	var carrier: Dictionary = battle._get_unit("enemy_bearer")
	var courier: Dictionary = battle._get_unit("npc_ajiu")
	courier.hp = 20
	battle._execute_skill_on(hero, courier, "heal")
	check(courier.hp == 20 and battle._active_unit_id == "mc_shen", "non-medic cannot heal")
	hero.cell = Vector2i(7, 4)
	hook.cell = Vector2i(8, 4)
	battle._execute_skill_on(hero, hook, "boyu")
	check(hook.cell == Vector2i(8,4) and hook.hp == 53, "occupied push destination")
	check(carrier.cell == Vector2i(9,4), "do not move bystander")
	var skill: Dictionary = dl.martial_arts.skill_boyu
	battle._strike(hero, hook, skill)
	check(hook.cell == Vector2i(8,4), "no overlap on second strike")
	hook.posture = 40
	hook.cell = Vector2i(7,5)
	hero.cell = Vector2i(8,5)
	battle._strike(hero, hook, skill)
	check(hook.cell == Vector2i(7,5) and hook.hp == 2, "back attack and blocked river")
	hook.hp = 75
	hero.cell = Vector2i(7,4)
	battle._strike(hero, hook, skill)
	check(hook.cell == Vector2i(7,6) and hook.hp == 50, "side attack with push")
	ally.cell = Vector2i(10, 4)
	battle._run_ally_ai(ally)
	check(courier.hp == 20, "no map-wide healing")
	battle._run_enemy_turn(hook)
	check(hook.cell == Vector2i(5,6), "cross through the lower ford")
	battle.start_ferry_battle("ledger")
	ally = battle._get_unit("ally")
	carrier = battle._get_unit("enemy_bearer")
	battle._run_ally_ai(ally)
	check(ally.cell != Vector2i(4,5) and carrier.posture == 60, "Lu closes the gap first")
	for action: int in range(2):
		battle._run_ally_ai(ally)
	check(carrier.posture < 60 and carrier.hp < 140, "Lu can flank with his own blade")
	battle.free()
	tactics_done = true
