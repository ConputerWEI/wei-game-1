extends SceneTree
## 验证走位、场内调查、自动应对、两船离岸和渡前回读。不碰玩家档。
var gs: Node
var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("OPENING_FAIL ", label)


func advance_to(m: Node, id: String) -> void:
	for step in m._dlg_lines.size():
		if not m._dlg_panel.visible or m._dialogue.deciding:
			break
		if m._expressions[m._dlg_index].key == id:
			return
		m._advance_dialogue()
	check(false,"missing beat "+id)


func wait_for_motion(actor: Node3D, label: String) -> void:
	var start := actor.global_position
	for i in 20:
		await process_frame
		if start.distance_to(actor.global_position) > 0.025:
			break
	check(actor.marching() and start.distance_to(actor.global_position)>0.0,label)


func key(m: Node, code: Key) -> void:
	var press := InputEventKey.new()
	press.keycode = code
	press.physical_keycode = code
	press.pressed = true
	m._unhandled_input(press)


func first_turn(board: Node, prints: bool) -> void:
	var units: Array = board.battle.units
	var hook: Dictionary = units[2]
	check(board.kind == "ferry" and board._lesson and board.can_process() and not board.auto
		and board.phase == "ready" and board.battle.current == 0, "teach on first manual turn")
	check(units[1].id == "ally_su" and hook.id == "enemy_hook" and hook.hp == (32 if prints else 42),
		"covering the wrist changes the real hook's starting health")
	check(units[3].hp == 55 and units[4].arts[0].power == (7 if prints else 12), "canvas weakens bolts only")
	for step: int in 3:
		board.handle(KEY_D, false, Vector2.ZERO)
	board.handle(KEY_E, false, Vector2.ZERO)
	check(board.phase == "walk" and board.battle.moved and units[0].cell == Vector2i(7,4), "move into range")
	board.handle(KEY_SPACE, false, Vector2.ZERO)
	board._process(0.32)
	check(board.phase == "ready" and board.battle.current == 0, "cannot wait during movement")
	board.handle(KEY_2, false, Vector2.ZERO)
	check(board.selected == 1 and board.cursor == hook.cell, "select a move and target")
	var hp: int = hook.hp
	var damage := mini(hp, units[0].arts[1].power)
	board.handle(KEY_E, false, Vector2.ZERO)
	board._process(0.19)
	check(board.phase == "attack" and hook.hp == hp, "no premature hit")
	board.handle(KEY_E, false, Vector2.ZERO)
	board._process(0.04)
	check(hook.hp == hp - damage and board.battle.current == 1, "one hit hands the turn to Su")
	board._process(0.60)
	check(board.phase == "ready" and board._actor == 1 and hook.hp == hp - damage, "no duplicate strike")


func run() -> void:
	gs = root.get_node("GameState")
	var path := "user://case_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(path) != OK:
		quit(1)
		return
	var old: String = gs._save_dir
	gs._save_dir = path
	check(gs.title_party() == ["mc_shen"],"no fabricated companions")
	for branch in 4:
		await story(branch)
	gs.reset_new_game()
	gs.party.assign(["mc_shen","ally_su","ally_lu"])
	check(gs.save_slot("slot_1").ok,"write roster")
	gs.reset_new_game()
	var snapshot: Dictionary = gs.serialize_state()
	snapshot.party = ["mc_shen","bad"]
	snapshot.saved_at = "9999-12-01"
	var file := FileAccess.open(path.path_join("slot_2.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(snapshot))
	file.close()
	check(gs.title_party() == ["mc_shen","ally_su","ally_lu"] and gs.party == ["mc_shen"],"title skips invalid newer file without loading")
	var main: Node = load("res://world/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	check(main._title_overlay._walkers == ["mc_shen","ally_su","ally_lu"],"saved title party")
	var title: Node = main._title_overlay
	check(not title._buttons[2].visible and title._buttons[4].visible,"avoid ferry spoilers")
	title._buttons[4].pressed.emit()
	check(title._buttons[2].visible and title._buttons[3].visible,"read chapter choices")
	title._buttons[5].pressed.emit()
	check(title._buttons[0].visible and title._selected == 0,"return to normal title")
	gs.party.append("ally_lu")
	await process_frame
	await process_frame
	check(main._title_overlay._walkers == gs.party,"live roster refresh")
	main.free()
	gs.reset_new_game()
	snapshot = gs.serialize_state()
	for key: String in gs.OPENING_DEFAULTS:
		snapshot.flags.erase(key)
	file = FileAccess.open(path.path_join("slot_1.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(snapshot))
	file.close()
	check(gs.load_slot("slot_1").ok and not gs.flags.bowl_clue and gs.flags.post_response == "" and gs.flags.first_question == "","0.3.1 compatibility")
	gs._save_dir = old
	for name: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(name))
	DirAccess.remove_absolute(path)
	if failures == 0:
		print("OPENING_PASS checks=",checks)
	root.get_node("BattleAudio").finish(0 if failures == 0 else 1)


func story(branch: int) -> void:
	gs.reset_new_game()
	var m: Node = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	m._start_at(0)
	preload("night_opening.gd").skip(m)
	var town: Node = m._current_scene
	var hero: Vector3 = town.player_body.position
	check(town._actors.npc_ajiu.marching() and not town._input_locked,"street already alive before input")
	town._trigger_interaction({"id":"npc_ajiu"})
	check("回头" in m._dlg_text.text and "捞" in str(m._dlg_lines) and m._dlg_choices.is_empty(),"witness without minor choices")
	key(m,KEY_C)
	check(not gs.auto_read,"can take time to read")
	m._process(1.0)
	m._process(20.0)
	check(m._dlg_index == 0,"C pauses reading after the entrance")
	if DisplayServer.get_name() == "headless":
		key(m,KEY_C)
		m._process(10.0)
		check(m._dlg_index == 1,"automatic dialogue begins on its own")
		key(m,KEY_C)
	else:
		m._advance_dialogue()
	check(m._dialogue._notice.visible and town._stage._papers.visible,"obituary is handed over")
	check("铜管" in str(m._dlg_lines) and "灶灰" in str(m._dlg_lines),"both clues without a quiz")
	key(m,KEY_F)
	check(town.player_body.position == hero and town.player_actor.global_position == hero and not town._stage._papers.visible,"no residual gesture")
	town.player_body.position = Vector3(0,0,0.37)
	town._trigger_interaction({"id":"npc_tao"})
	check("又一张" in m._dlg_text.text and "两张" in str(m._dlg_lines),"second witness")
	advance_to(m,"e02_fold")
	await wait_for_motion(town._actors.clue_umbrella,"peddler crosses the street")
	check(town._actors.npc_chen.marching() and town._stage._case.visible and not town._props.bowl_broken.visible,"witness and case move before impact")
	advance_to(m,"e02_warning")
	key(m,KEY_F)
	check(town._props.bowl_broken.visible and not town._actors.clue_umbrella.visible and not town._actors.clue_umbrella.marching(),"settle on skip")
	var shard := branch % 2 == 1
	var prints := branch >= 2
	if shard:
		town._trigger_interaction({"id":"bowl_shards"})
		check(gs.flags.bowl_clue and not gs.flags.umbrella_clue,"independent shard clue")
		m._close_dialogue()
	if prints:
		town._trigger_interaction({"id":"wet_prints"})
		m._close_dialogue()
	check(town._stage._shard.visible != shard and town._stage._trail.visible != prints,"clues remain independently accessible")
	var start := Vector3(4.8,0,0.77)
	town.player_body.position = start
	town._physics_process(1.0/60)
	check(not gs.flags.bamboo_unlocked and town._stage.hook.visible and m._dlg_choices.is_empty(),"crossing threshold triggers attack without menu")
	check(town._stage._case.is_visible_in_tree() and town._actors.clue_umbrella.marching(),"same case leaves the station before the attack")
	advance_to(m,"e04_shout")
	check(not town._stage._case.is_visible_in_tree() and not town._actors.clue_umbrella.marching(),"fugitive clears when text advances")
	await wait_for_motion(town._actors.npc_ajiu,"boy intervenes")
	advance_to(m,"e04_parry" if prints else "e04_bind")
	check(town.player_actor.marching() and gs.quest_stage == "inn_delivered","hero intervenes before reward")
	if branch != 0:
		var fleeing: Node = town._stage.hook
		check(fleeing.visible and fleeing.marching(),"strike drives hook away")
		if branch == 1:
			for frame: int in 480:
				await process_frame
				if fleeing.position.x > 11.48:
					break
			check(fleeing.visible and fleeing.position.z > -0.4 and fleeing.position.x > 11.35,"passes in front of the cart")
			check(m._lead_time > 0.0,"the attacker flees before bandaging starts")
			for frame: int in 360:
				await process_frame
				if not fleeing.visible:
					break
			check(not fleeing.visible and town.player_actor.global_position.distance_to(Vector3(6.72,0,0.16)) < 0.1,"Shen returns to the boy as Lu covers him")
			check(not town.player_actor.sprite.flip_h and town.player_actor.sprite.frame == town._stage.CUP_HANDS and town._stage._sash.is_visible_in_tree(),"turn back to the boy before offering the belt")
		advance_to(m,"e04_wrist" if prints else "e04_grin")
		check(not fleeing.visible and not fleeing.marching(),"advancing never leaves the attacker behind")
		advance_to(m,"e04_ambush_jade")
		check(gs.quest_stage == "ambush_done" and "skill_guifan" in gs.learned_skills and not town._stage.hook.visible,"reward after fight")
	key(m,KEY_F)
	check(gs.flags.post_response == ("parry" if prints else "bind") and "skill_guifan" in gs.learned_skills,"skip never loses jade or skill")
	check(town.player_body.position == start and town.player_actor.global_position == start and not town._actors.npc_ajiu.visible and not town._input_locked,"restore control")
	m._switch_scene("world_map_mini","")
	check("客栈" not in m._current_scene._goal.text and m._current_scene._sites.size()==3,"regional map")
	var prepared_dock: Node = m._ferry_stage._dock_cast
	var spear: bool = gs.flags.get("q_spear_done",false)
	m._switch_scene("qixi_bamboo","")
	await process_frame
	var dock: Node = m._current_scene
	check(dock._dock_cast == prepared_dock and dock._dock_cast._lu._stand == (Hd2dActor.FRAMES.ally_lu if spear else Hd2dActor.SABER), "prepared dock follows actual story equipment")
	var hero_start: Vector3 = dock._dock_cast._hero.position
	Input.action_press("move_right")
	for tick in 60:
		dock._process(1.0/60)
	Input.action_release("move_right")
	dock._process(1.0/60)
	check(dock._dock_near == dock._btn_qin and dock._dock_cast._hero.position.x > hero_start.x+3,"walk to Qin")
	var talk := InputEventAction.new()
	talk.action = "interact"
	talk.pressed = true
	dock._unhandled_input(talk)
	check(m._dlg_panel.visible and not dock._dock_ui.visible,"E opens dock dialogue and hides tracking")
	var lines := str(m._dlg_lines)
	check(("木盆" in lines) == shard and ("匣绳" in lines) == prints,"both clues pay off")
	check("二更" in lines and "阿九" in lines and not m._ferry_modal.visible and m._dlg_choices.is_empty(),"conflict before commitment")
	advance_to(m,"e05_arrow")
	check(m._current_scene._dock_cast._seen.has("e05_arrow"),"physical arrow")
	key(m,KEY_F)
	check(m._ferry_modal.visible and gs.ferry_choice == "","choice remains with player")
	var b: Node = m._current_scene
	var press := InputEventKey.new()
	press.keycode = KEY_SPACE
	press.physical_keycode = KEY_SPACE
	press.pressed = true
	m._ferry_modal._input(press)
	check(m._ferry_modal.visible and gs.ferry_choice == "","rapid taps do not lock in fate")
	m._select_ferry_route("rescue")
	check(not b._in_battle and m._departing and not m._can_leave_scene(),"locked until cast departs")
	m._select_ferry_route("ledger")
	check(gs.ferry_choice == "rescue","second request ignored")
	key(m,KEY_E)
	check(b._in_battle and not m._departing and not gs.flags.has("first_drill_pending"),"arrival consumes first lesson")
	first_turn(b.board, prints)
	var flags: Dictionary = gs.flags.duplicate()
	check(gs.load_slot("auto_pre_ferry").ok and gs.flags.post_response == flags.post_response and gs.flags.first_question == flags.first_question and gs.flags.bowl_clue == flags.bowl_clue,"save retains evidence")
	check(gs.quest_stage == "ambush_done" and gs.ferry_choice == "" and gs.flags.umbrella_clue == prints,"restore before choice")
	m._switch_scene("qixi_bamboo","")
	await process_frame
	m._begin_ferry_dialogue()
	check("捞人" in str(m._dlg_lines) and not gs.in_combat(),"can reconsider")
	key(m,KEY_C)
	key(m,KEY_F)
	m._select_ferry_route("ledger")
	var other: Node = m._current_scene
	key(m,KEY_F)
	var units: Array = other.board.battle.units
	check(not other.board._lesson and not other.board.auto and other.board.phase == "ready","retry does not repeat tutorial")
	check(units[1].id == "ally_lu" and units[2].hp == (32 if prints else 42) and units[3].hp == (45 if prints else 55)
		and units[4].arts[0].power == 12, "rope replaces canvas without carrying over combat damage")
	m.free()
	await process_frame
