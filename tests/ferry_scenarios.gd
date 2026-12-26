extends RefCounted

var root: Window
var runs := 0
var dialogues := 0
var preparations := 0
var tactics_done := false
var training_done := false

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
	_check_assists()
	_check_training()
	gs.reset_new_game()
	for route: String in ["rescue", "ledger"]:
		await _check_preparation(route)
		for herb: bool in [false, true]:
			for spear: bool in [false, true]:
				await _check_ferry_dialogue(herb, spear, route)
		for side: bool in [false, true]:
			for live: bool in [false, true]:
				_run_route(route, side, live)
	check(runs == 8 and dialogues == 8 and preparations == 4 and tactics_done and training_done, "scenario count")


func _start_town(main: Node) -> bool:
	if not _press_button(main._title_overlay, "踏入青溪镇"):
		return false
	_key(KEY_F)
	return not main._intro.visible and main._hud_bar.visible


func _check_town_input() -> void:
	var main: Node = load("res://world/main.tscn").instantiate()
	root.add_child(main)
	check(_start_town(main), "start game")
	await root.get_tree().physics_frame
	await root.get_tree().physics_frame
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = true
	_tap(event)
	check(gs.quest_stage == "letter_received" and main._dlg_panel.visible, "E opens dialogue")
	check(main._dlg_index == 0, "interaction skipped the first line")
	event.physical_keycode = KEY_SPACE
	_tap(event)
	check(main._dlg_index == 1 and main._dlg_panel.visible, "space advances one line")
	main._open_save_modal()
	check(not main._save_modal.visible, "do not open menus during dialogue")
	main._close_dialogue()
	var town: Node = main._current_scene
	town._trigger_interaction({"id": "npc_xu"})
	check("陈伯" not in str(main._dlg_lines) and gs.flags.q_herb_accepted, "no premature injury")
	main._close_dialogue()
	check(not gs.has_method("set_player_name"),"story name fixed")
	main._current_scene._trigger_interaction({"id": "npc_tao"})
	check("沈清尘" in main._dlg_speakers and "陈伯" in main._dlg_speakers, "inn speaker labels")
	var props: Dictionary = town._props
	check(props.umbrella_canopy.visible and not props.bowl_inverted.visible and not props.bowl_broken.visible, "delivery starts before signal")
	var beats: Array[String] = []
	for i: int in range(main._dlg_lines.size()):
		if props.bowl_inverted.visible:
			var beat := "bowl" if props.umbrella_canopy.visible else "fold"
			if beats.is_empty() or beats.back() != beat:
				beats.append(beat)
		if props.bowl_broken.visible and not "break" in beats:
			check(main._dlg_text.text == dl.dialogues.e02_warning.lines[1], "bowl breaks during Chen's warning")
			beats.append("break")
		main._advance_dialogue()
	if props.bowl_broken.visible and not "break" in beats:
		beats.append("break")
	check(beats == ["bowl", "fold", "break"] and not main._dlg_panel.visible, "inn cue order")
	check(props.bowl_broken.visible and props.umbrella_scales.visible, "end of inn scene")
	town._trigger_interaction({"id": "umbrella_stall"})
	check(gs.flags.umbrella_clue and dl.dialogues.e03_trace.lines[0] in main._dlg_lines, "discover the second case")
	main._close_dialogue()
	main._current_scene._trigger_interaction({"id": "npc_chen"})
	check(gs.quest_stage == "inn_delivered" and main._dlg_choices.is_empty() and
		dl.dialogues.e04_parry.lines[0] in main._dlg_lines and dl.dialogues.e04_bind.lines[0] not in main._dlg_lines,
		"footprints lead to automatic parry before reward")
	check("陆铮" in main._dlg_speakers and "苏晚晴" in str(main._dlg_lines), "escort introduced before dock")
	var jade: int = main._dlg_lines.find(dl.dialogues.e04_ambush_jade.lines[0])
	check(jade > 0, "Chen hands over the jade after the ambush")
	for i in range(jade):
		check(gs.quest_stage == "inn_delivered" and not gs.flags.bamboo_unlocked, "no early station reward")
		main._advance_dialogue()
	check(gs.quest_stage == "ambush_done" and gs.flags.post_response == "parry", "parry persists at handover")
	main._close_dialogue()
	town._trigger_interaction({"id": "npc_xu"})
	check("陈伯" in str(main._dlg_lines), "Xu can now discuss Chen's injury")
	main._close_dialogue()
	gs.reset_new_game()
	gs.submit_scene_event("e01_letter_pickup")
	gs.submit_scene_event("e02_inn_delivery")
	town._trigger_interaction({"id": "npc_chen"})
	check(main._dlg_choices.is_empty() and dl.dialogues.e04_bind.lines[0] in main._dlg_lines
		and dl.dialogues.e04_parry.lines[0] not in main._dlg_lines, "without footprints Shen binds the wound")
	_key(KEY_F)
	check(not main._dlg_panel.visible and gs.quest_stage == "ambush_done" and gs.flags.post_response == "bind"
		and gs.inventory.count("item_jade_half") == 1, "fast-forward settles the unvisited handover once")
	main.free()


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	_tap(event)


func _check_departure(main: Node, route: String, use_key: bool) -> void:
	var battle: Node = main._current_scene
	check(main._departing and not battle._in_battle and gs.ferry_choice == route and gs.in_combat(),
		"departure commits route before battle")
	check(not battle._dock_ui.visible and battle.board == null and not main._hud_bar.visible
		and not main._ferry_modal.visible, "departure locks dock and battle controls")
	check(gs.save_slot("slot_1").get("error_code") == "BATTLE_ACTIVE", "cannot save during departure")
	for code: Key in [KEY_I, KEY_G, KEY_ESCAPE, KEY_F5, KEY_F9, KEY_R]:
		_key(code)
	check(main._current_scene == battle and main._departing and not main._hero_panel.visible
		and not main._save_modal.visible and battle.board == null and not battle._in_battle,
		"menus, quickload and autoplay blocked before landing")
	if use_key:
		_key(KEY_E)
	else:
		battle.skip_departure()
	var board: Node = battle.board
	var friend := "ally_su" if route == "rescue" else "ally_lu"
	check(not main._departing and battle._in_battle and board.kind == "ferry"
		and board.is_visible_in_tree() and not battle._dock_root.visible, "skip enters the selected battle")
	check(board.battle.units[1].id == friend and board.phase == "ready" and not board.auto,
		"route selects companion and manual control")
	_key(KEY_2)
	battle.skip_departure()
	check(battle.board == board and board.selected == 1, "second skip cannot restart battle")


func _resolve_board(board: Node, win: bool) -> void:
	var before: Dictionary = gs.record_book.get(board.kind, {"wins":0, "losses":0}).duplicate()
	if win:
		_key(KEY_R)
		check(board.auto, "autoplay owns this battle")
	# 沿用实际决策、行动、受击和战绩入口，仅快进画面时间。
	for frame: int in 1800:
		if board.phase == "end":
			break
		if not win and board.phase == "ready" and board._actor == 0:
			_key(KEY_SPACE)
		board._process(0.05)
	check(board.phase == "end" and board.battle.result == ("win" if win else "loss"),
		board.kind + " expected outcome")
	_key(KEY_E)
	check(board.phase == "end" and board.visible, "last blow cannot dismiss result")
	board._process(0.24)
	var record: Dictionary = gs.record_book.get(board.kind, {})
	check(record.get("wins") == before.wins + int(win) and record.get("losses") == before.losses + int(not win),
		board.kind + " result counted exactly once")


func _check_preparation(route: String) -> void:
	gs.reset_new_game()
	var main: Node = load("res://world/main.tscn").instantiate()
	root.add_child(main)
	main._title_overlay.visible = false
	for id: String in ["e01_letter_pickup", "e02_inn_delivery", "e03_umbrella_clue"]:
		gs.submit_scene_event(id)
	gs.submit_scene_event("e04_ambush_jade", {"response":"parry"})
	gs.current_map = "qixi_bamboo"
	check(not gs.choose_ferry_route(route, "both").ok and gs.ferry_choice == "", "invalid combined tactic")
	# 先直测非默认搭配，失败后回读真正的渡前档，再由对话和选船界面决定常规搭配。
	for via_ui: bool in [false, true]:
		var cover := (route == "rescue") == via_ui
		var tactic := "canvas" if cover else "rope"
		if via_ui:
			check(main._dlg_panel.visible and main._dlg_choices.is_empty() and gs.ferry_choice == "",
				"the pole does not require another choice")
			check(main._dlg_text.text == dl.dialogues.e05_recognize.lines[0] and dl.dialogues.e05_pole.lines[0] in main._dlg_lines,
				"identify the peddler at the dock")
			check(not main._ferry_modal.visible and "阿九" in main._dlg_speakers, "crew debates before the route choice")
			_key(KEY_F)
			check(_press_button(main._ferry_modal, "选择守渡" if route == "rescue" else "选择截账"), "choose route after fast-forward")
			_check_departure(main, route, true)
		else:
			check(gs.choose_ferry_route(route, tactic).ok, "explicit alternate tactic " + tactic)
		check(gs.ferry_tactic == tactic, "tactic committed with the boat")
		main._switch_scene("qixi_bamboo", "")
		await root.get_tree().process_frame
		var battle: Node = main._current_scene
		check(battle._in_battle and not main._departing, "scene re-entry does not repeat departure")
		var board: Node = battle.board
		for attempt: int in range(2):
			var units: Array = board.battle.units
			check(board.phase == "ready" and board.battle.round_no == 1 and not board._lesson
				and not board.auto and not board.battle.moved, "fresh board without replaying tutorial")
			check(units[2].id == "enemy_hook" and units[2].hp == 32 and units[2].max_hp == 42, "parry once per try")
			check(units[3].id == "enemy_bearer" and units[3].hp == (55 if cover else 45)
				and units[3].max_hp == 55, "rope once per try")
			check(units[4].id == "enemy_crossbow" and units[4].arts[0].power == (7 if cover else 12),
				"canvas once per try")
			check(units[0].hp == units[0].max_hp and units[1].hp == units[1].max_hp, "both allies reset")
			# 苏晚晴可能独自打赢。构造我方濒危局面，让敌方正常行动完成败局。
			units[0].hp = 1
			units[1].hp = 1
			_resolve_board(board, false)
			check(gs.quest_stage == "ferry_chosen" and gs.ferry_tactic == tactic
				and gs.cultivation_points == 0, "loss preserves route without rewards")
			if attempt == 0:
				_key(KEY_R)
		preparations += 1
		if not via_ui:
			_key(KEY_ESCAPE)
			check(main._current_scene != battle and not main._current_scene._in_battle
				and gs.record_book.get("ferry",{}).get("losses") == 2, "reload dock and keep both losses")
			check(gs.flags.umbrella_clue and gs.ferry_tactic.is_empty() and gs.cultivation_points == 0 and gs.quest_stage == "ambush_done", "reload retains clue only")
	main.free()


func _run_route(route: String, side: bool, live: bool) -> void:
	var context: String = "%s side=%s live=%s " % [route, side, live]
	gs.reset_new_game()
	check(not gs.choose_ferry_route(route).ok, context + "cannot skip introduction")
	for event: String in ["e01_letter_pickup", "e02_inn_delivery", "e03_umbrella_clue", "e04_ambush_jade"]:
		var result: Dictionary = gs.submit_scene_event(event)
		check(result.ok and not result.dialogue_ids.is_empty(), context + event)
	var dlg: Dictionary = dl.get_dialogue("e02_inn_delivery", gs.get_dialogue_vars())
	check("沈清尘" in str(dlg.lines) and "{player_name}" not in str(dlg.lines), context + "fixed name")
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
			battle._finish_active_turn(battle._get_unit(battle._clock.active_unit_id))
		check(battle._battle_over and gs.quest_stage == "ferry_chosen", context + "timeout")
		check(gs.cultivation_points == 0 and not gs.request_turn_in().ok, context + "failed fight paid rewards")
		battle._btn_retry.pressed.emit()
	if live:
		# Exercise the Tab action while the next command is pending, including the last 10 ATB.
		var tab: InputEventAction = InputEventAction.new()
		tab.action = "toggle_combat_mode"
		tab.pressed = true
		_tap(tab)
		check(gs.combat_mode == "REAL_TIME", context + "Tab selects live")
		battle._finish_active_turn(battle._get_unit("mc_shen"))
		_tap(tab)
		battle._process(0.01)
		check(battle._clock.active_unit_id == "ally", context + "no stall returning to turns")
		battle.start_ferry_battle(route)
		battle._clock.active_unit_id = ""
		battle._clock.gong_pending = false
		battle._clock.sim_steps = 99
		for unit: Dictionary in battle._units:
			if unit.team != "escort":
				unit.atb = 990
		_tap(tab)
		battle._process(0.09)
		check(battle._clock.active_unit_id == "mc_shen" and battle._clock.sim_steps == 100 and battle._clock.gong_count == 0, context + "990 + 10")
	var hero_turn: int = 0
	for turn: int in range(16):
		if battle._battle_over:
			break
		if live and battle._clock.active_unit_id.is_empty():
			# 即时模式会逐步行气，给同伴和敌人留出命中时刻。
			for frame: int in 40:
				battle._process(0.09)
				if battle._battle_over or not battle._clock.active_unit_id.is_empty():
					break
			if battle._battle_over:
				break
		if live:
			check(battle._clock.active_unit_id == "mc_shen", context + "companion should use AI")
		var active: Dictionary = battle._get_unit(battle._clock.active_unit_id)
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
		check(battle._clock.gong_count == 4 and battle._get_unit("npc_ajiu").hp > 0, context + "escort")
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
	check(not gs.load_slot("invalid").ok and gs.player_name == "沈清尘", context + "reject incomplete save")
	broken = gs.serialize_state()
	broken.player_name = "  "
	file = FileAccess.open("user://saves/invalid.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(broken))
	file.close()
	check(not gs.load_slot("invalid").ok and gs.player_name == "沈清尘", context + "reject blank name")
	runs += 1


func _press_button(panel: Control, label: String) -> bool:
	for button: Node in panel.find_children("*", "Button", true, false):
		if label in button.text and not button.disabled and not button.is_queued_for_deletion() and button.is_visible_in_tree():
			button.pressed.emit()
			return true
	return false


func _check_ferry_dialogue(herb: bool, spear: bool, route: String) -> void:
	var main: Node = load("res://world/main.tscn").instantiate()
	root.add_child(main)
	check(_start_town(main), "start branch test")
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
	check(not gs.choose_ferry_route(route, "rope").ok and gs.ferry_choice == "", "cannot prepare without the clue")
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
			_tap(advance)
	check("苏晚晴" in actors and "陆铮" in actors and "阿九" in actors, "ferry speakers")
	check("沈清尘" in str(words) and "{player_name}" not in str(words), "ferry name")
	for pair: Array in [["e05_herb", herb], ["e05_spear", spear]]:
		check((dl.dialogues[pair[0]].lines[0] in words) == pair[1], "wrong branch " + pair[0])
	check(main._ferry_modal.visible and not main._dlg_panel.visible, "dialogue then choice")
	check(gs.quest_stage == "ambush_done" and gs.ferry_choice == "", "no choice before player confirms")
	check(_press_button(main._ferry_modal, "选择守渡" if route == "rescue" else "选择截账"), "route button")
	_check_departure(main, route, false)
	var board: Node = bamboo.board
	check(board._lesson and board.battle.round_no == 1 and board.can_process(), "teach on the first live board")
	_key(KEY_F)
	check(board.phase == "ready" and not board.auto and board.battle.current == 0, "skip key cannot spend the first turn")
	check(bamboo._in_battle and gs.ferry_choice == route, "chosen battle")
	_resolve_board(board, true)
	_key(KEY_E)
	check(gs.quest_stage == "battle_won" and gs.current_map == "qixi_town", "victory returns to inn")
	await root.get_tree().process_frame
	var town: Node = main._current_scene
	for actor: String in ["su", "lu"]:
		town._trigger_interaction({"id": "ally_" + actor})
		var key := "e08_" + route + "_" + actor
		check(main._dlg_text.text == dl.dialogues[key].lines[0] and main._dlg_choices.is_empty(), "before turn-in " + key)
		main._close_dialogue()
	if not spear and herb:
		gs.submit_scene_event("q_spear_collect")
		town._trigger_interaction({"id": "ally_lu"})
		check(gs.flags.q_spear_done and main._dlg_text.text == dl.dialogues.q_spear_wait.lines[0] and main._dlg_choices.is_empty(), "late spear waits for inn report")
		main._close_dialogue()
	town._trigger_interaction({"id": "umbrella_stall"})
	check(main._dlg_text.text == dl.dialogues.e03_empty.lines[0] and not gs.flags.umbrella_clue, "no late clue")
	main._close_dialogue()
	town._trigger_interaction({"id": "npc_tao"})
	check(main._dlg_panel.visible and ("武当" in str(main._dlg_lines)) == (route == "rescue"), "inn clue")
	check(("洛阳" in str(main._dlg_lines)) == (route == "ledger"), "inn rubbing")
	main._close_dialogue()
	if route == "rescue":
		town._trigger_interaction({"id": "npc_ajiu"})
		check(main._dlg_text.text == dl.dialogues.e09_ajiu_after.lines[0], "no repeated bowl scene")
		main._close_dialogue()
	for actor: String in ["su", "lu"]:
		var key: String = "e09_" + route + "_" + actor
		town._trigger_interaction({"id": "ally_" + actor})
		check(main._dlg_panel.visible and main._dlg_text.text == dl.dialogues[key].lines[0], key)
		var invite: bool = int(gs.affection["ally_" + actor]) >= 80
		check((dl.dialogues["e09_invite_" + actor].lines[0] in main._dlg_lines) == invite, "invitation " + key)
		main._close_dialogue()
	check(gs.cultivation_points == 1, "no payout when revisiting")
	check(_press_button(main._hud_bar, "舆图"), "open map after report")
	var atlas: Control = main._current_scene
	check(not atlas._btn_departure.disabled and _press_button(atlas, "远行（序章结语）"), "open departure")
	var destination := "武当" if route == "rescue" else "洛阳"
	var ending := "守渡线完" if route == "rescue" else "截账线完"
	check(atlas._ending_panel.visible and destination in atlas._ending_body.text and ending in atlas._ending_body.text and "沈清尘" in atlas._ending_body.text, "branch ending " + route)
	check(_press_button(atlas, "读取渡前自动档"), "reload from ending")
	check(gs.quest_stage == "ambush_done" and gs.ferry_choice.is_empty() and gs.current_map == "qixi_bamboo" and not main._current_scene._in_battle, "restored before ferry")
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
	check(courier.hp == 20 and battle._clock.active_unit_id == "mc_shen", "non-medic cannot heal")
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
	courier.hp = courier.max_hp
	hero.hp = 5
	battle._run_ally_ai(ally)
	check(hero.hp == 30, "Su heals injured hero when courier is healthy")
	battle.start_ferry_battle("ledger")
	ally = battle._get_unit("ally")
	carrier = battle._get_unit("enemy_bearer")
	battle._run_ally_ai(ally)
	check(ally.cell == Vector2i(6,6) and carrier.posture == 60, "Lu closes the gap first")
	for action: int in range(2):
		battle._run_ally_ai(ally)
	check(carrier.posture < 60 and carrier.hp < 140, "Lu can flank with his own blade")
	battle.start_ferry_battle("ledger")
	battle._finish_active_turn(battle._get_unit("mc_shen"))
	ally = battle._get_unit("ally")
	carrier = battle._get_unit("enemy_bearer")
	ally.cell = Vector2i(8,4)
	battle._execute_skill_on(ally, carrier, "attack")
	check(carrier.posture == 38 and carrier.hp == 112, "Lu uses his blade in manual mode")
	battle.free()
	tactics_done = true


func _choose(main: Node, label: String) -> void:
	for line: int in range(main._dlg_lines.size()):
		if main._dlg_index + 1 >= main._dlg_lines.size():
			break
		var event := InputEventAction.new()
		event.action = "interact"
		event.pressed = true
		_tap(event)
	check(_press_button(main._dlg_btn_box, label), "choice " + label + " after " + main._dlg_text.text)


func _exchange(main: Node, win: bool) -> void:
	var duel: Node = main._mentor
	check(duel.visible and not main._dlg_panel.visible and not main._hud_bar.visible,"duel owns input")
	if not duel.visible:
		return
	var records: Dictionary = gs.record_book.duplicate(true)
	_key(KEY_5)
	_key(KEY_F5)
	check(duel.phase == "ready" and duel.battle.round_no == 1 and duel.battle.units.size() == 2
		and duel.battle.units[1].id == duel.kind and not main._save_modal.visible, "manual one-on-one duel")
	_key(KEY_ESCAPE)
	_key(KEY_SPACE)
	check(duel._ask and duel.visible and duel.phase == "ready", "space cannot concede")
	_key(KEY_ESCAPE)
	check(not duel._ask and duel.visible and gs.record_book == records, "cancel exit without a result")
	_resolve_board(duel, win)
	_key(KEY_E)
	check(not duel.visible and main._dlg_panel.visible,"teacher feedback")


func _check_training() -> void:
	gs.reset_new_game()
	var main: Node = load("res://world/main.tscn").instantiate()
	root.add_child(main)
	check(_start_town(main), "start training playthrough")
	var town: Node = main._current_scene
	for event: String in ["e01_letter_pickup", "e02_inn_delivery", "e04_ambush_jade"]:
		check(gs.submit_scene_event(event).ok, event)
	check(not gs.begin_training("ally_lu").ok, "no spear before delivery")
	check(not gs.begin_training("ally_su").ok, "no training before meeting Su")
	gs.submit_scene_event("q_spear_collect")
	check(gs.available_gifts("ally_lu").is_empty() and not gs.give_gift("ally_lu", "item_spear_tassel").ok, "gift needs returned spear")
	check(not gs.give_gift("ally_lu", "item_repaired_spear").ok and "item_repaired_spear" in gs.inventory, "protect old spear")
	town._trigger_interaction({"id": "ally_lu"})
	check(gs.flags.q_spear_done and "skill_hengjianglan" not in gs.learned_skills, "no automatic lesson")
	_choose(main, "赠予红缨")
	check(gs.flags.gifted_ally_lu and gs.affection.ally_lu == 90 and "item_spear_tassel" not in gs.inventory, "Lu gift")
	check(not gs.give_gift("ally_lu", "item_spear_tassel").ok, "no gift farming")
	_choose(main, "观察")
	check("杨家枪法" in main._dlg_text.text, "Lu observation")
	_choose(main, "请教")
	check("skill_hengjianglan" not in gs.learned_skills, "no lesson before win")
	var before: Dictionary = gs.affection.duplicate()
	_exchange(main, false)
	check(not gs.flags.spar_won_ally_lu and gs.affection == before, "loss is safe")
	_choose(main, "切磋")
	_exchange(main, true)
	check(gs.flags.spar_won_ally_lu and gs.affection == before, "Lu training victory")
	_choose(main, "请教")
	check(gs.flags.taught_ally_lu_skill_hengjianglan, "Lu teaches")
	_choose(main, "请教")
	check(gs.learned_skills.count("skill_hengjianglan") == 1, "learn once")
	_choose(main, "告辞")
	check(not main._dlg_panel.visible, "leave training")
	check(gs.choose_ferry_route("rescue").ok, "ferry with spear")
	check(not gs.begin_training("ally_lu").ok, "no combat training")
	var battle: Node = load("res://world/qixi_bamboo.tscn").instantiate()
	root.add_child(battle)
	var hero: Dictionary = battle._get_unit("mc_shen")
	var carrier: Dictionary = battle._get_unit("enemy_bearer")
	var hook: Dictionary = battle._get_unit("enemy_hook")
	hero.cell = Vector2i(7,4)
	hero.facing = Vector2i.LEFT
	hook.cell = Vector2i(8,4)
	battle._on_grid_cell_clicked(carrier.cell)
	check(carrier.hp == 140 and battle._clock.active_unit_id == "mc_shen", "no spear through unit")
	hook.cell = Vector2i(7,5)
	battle._on_grid_cell_clicked(carrier.cell)
	check(carrier.hp < 140 and carrier.cell == Vector2i(10,4) and hero.facing == Vector2i.RIGHT, "two-tile spear and push")
	battle.free()
	gs.complete_ferry_battle("rescue", true)
	check(gs.request_turn_in().ok, "return to Su")
	for event: String in ["q_herb_ask", "q_herb_collect", "q_herb_turnin"]:
		gs.submit_scene_event(event)
	check(not gs.give_gift("ally_lu", "item_needle_case").ok and "item_needle_case" in gs.inventory, "keep unsuitable gift")
	town._trigger_interaction({"id": "ally_su"})
	_choose(main, "赠予竹针筒")
	check(gs.affection.ally_su == 100 and "item_needle_case" not in gs.inventory, "Su gift capped")
	_choose(main, "请教")
	_exchange(main, true)
	check(gs.flags.spar_won_ally_su, "Su training victory")
	check(gs.flags.taught_ally_su_skill_xudengzhen and "skill_xudengzhen" in gs.learned_skills, "Su teaches")
	_choose(main, "告辞")
	main.free()
	check(gs.save_slot("training").ok, "save training")
	gs.reset_new_game()
	check(gs.load_slot("training").ok and gs.flags.spar_won_ally_lu and gs.flags.spar_won_ally_su, "load victories")
	check(gs.flags.gifted_ally_lu and gs.flags.gifted_ally_su and gs.available_gifts("ally_lu").is_empty(), "persist gifts")
	var legacy: Dictionary = gs.serialize_state()
	legacy.schema_version = 1
	for flag: String in gs.TRAINING_DEFAULTS:
		legacy.flags.erase(flag)
	legacy.learned_skills.erase("skill_xudengzhen")
	# v1 从未发过请教兵器。迁移只能按该档已学招式补发。
	legacy.inventory.erase("item_wax_spear")
	legacy.inventory.erase("item_needle_set")
	var file := FileAccess.open("user://saves/legacy.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	check(gs.load_slot("legacy").ok and not gs.flags.spar_won_ally_lu, "migrate without fictitious win")
	check("item_spear_tassel" in gs.inventory and "item_needle_case" in gs.inventory, "legacy gift availability")
	check(gs.request_lesson("ally_lu").get("already_learned", false) and "skill_xudengzhen" not in gs.learned_skills, "retain legacy spear only")
	check(gs.inventory.count("item_wax_spear")==1 and "item_needle_set" not in gs.inventory,"only replace earned gear")
	legacy.schema_version = 99
	file = FileAccess.open("user://saves/future.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	check(not gs.load_slot("future").ok and not gs.save_slot("future").ok, "protect newer saves")
	training_done = true


func _tap(event: InputEvent) -> void:
	root.push_input(event)
	var release: Variant = event.duplicate()
	release.pressed = false
	root.push_input(release)


func _check_assists() -> void:
	gs.reset_new_game()
	var b: Node = load("res://world/qixi_bamboo.tscn").instantiate()
	root.add_child(b)
	b.start_ferry_battle("rescue")
	var hook: Dictionary = b._get_unit("enemy_hook")
	b._on_grid_cell_clicked(Vector2i(7, 4))
	b._preview_cell(hook.cell)
	check("银针破隙" in b._hud_stats.text and b._assist_ready and hook.hp == 75, "preview assist without spending")
	b._skill_buttons.boyu.pressed.emit()
	b._preview_cell(hook.cell)
	check("击退后超出追击范围" in b._hud_stats.text, "landing changes assist range")
	b._skill_buttons.attack.pressed.emit()
	b._on_grid_cell_clicked(hook.cell)
	check(not b._assist_ready and hook.posture == 10 and hook.hp == 37, "Su assists from three tiles across the bridge")
	check(b._clock.active_unit_id == "ally", "assist does not consume ally command")
	check(b._effects._active.size() == 2 and b._effects._active.back().kind == "assist", "distinct strike and assist")
	b._try_assist(hook)
	check(hook.hp == 37, "no duplicate assist")
	b.start_ferry_battle("ledger")
	var bearer: Dictionary = b._get_unit("enemy_bearer")
	check(b._assist_ready and b._effects._active.is_empty(), "retry clears effects and resets assist")
	b._try_assist(bearer)
	check(b._assist_ready and bearer.hp == 140, "cannot assist from far away")
	b._on_grid_cell_clicked(Vector2i(7, 4))
	b._finish_active_turn(b._get_unit("mc_shen"))
	b._on_grid_cell_clicked(Vector2i(6, 6))
	b._finish_active_turn(b._get_unit("ally"))
	b._on_grid_cell_clicked(Vector2i(8, 4))
	b._skill_buttons.koumen.pressed.emit()
	b._on_grid_cell_clicked(bearer.cell)
	check(b._assist_ready and bearer.posture == 30, "Lu still at ford")
	b._on_grid_cell_clicked(Vector2i(8, 5))
	b._finish_active_turn(b._get_unit("ally"))
	check(b._selected_skill == "koumen", "Lu does not reset Shen's last selection")
	b._skill_buttons.attack.pressed.emit()
	b._preview_cell(bearer.cell)
	check("过江刀" in b._hud_stats.text and "可破防" in b._hud_stats.text and bearer.posture == 30, "Lu breaks in preview")
	b._on_grid_cell_clicked(bearer.cell)
	check(b._battle_over and not b._assist_ready and bearer.posture == 0, "Lu assists from far bank and breaks bearer")
	check(b._effects._active.back().kind == "break", "guard break cue on finisher")
	b.start_ferry_battle("rescue")
	hook = b._get_unit("enemy_hook")
	b._on_grid_cell_clicked(Vector2i(7,4))
	b._skill_buttons.boyu.pressed.emit()
	b._on_grid_cell_clicked(hook.cell)
	check(hook.cell == Vector2i(7,6) and hook.hp == 50 and b._assist_ready, "push beyond needle range retains assist")
	var bow: Dictionary = b._get_unit("enemy_crossbow")
	b._get_unit("npc_ajiu").alive = false
	b._canvas_ready = true
	bow.aiming = true
	b._run_enemy_turn(bow)
	check(b._canvas_ready, "do not consume canvas for an inactive target")
	b.free()
