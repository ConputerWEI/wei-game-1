extends SceneTree
## 从对话框实际选择，验证口供、物证、救法和渡前回读。不碰玩家档。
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


func choose(m: Node, option: int) -> void:
	for step in m._dlg_lines.size():
		if m._dialogue.deciding:
			break
		m._advance_dialogue()
	if not m._dialogue.deciding or option >= m._dlg_btn_box.get_child_count():
		check(false,"missing choice")
		return
	m._dlg_btn_box.get_child(option).pressed.emit()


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
	var town: Node = m._current_scene
	town._trigger_interaction({"id":"npc_ajiu"})
	check("捞" in m._dlg_text.text,"first line is a mystery")
	m._advance_dialogue()
	check(m._dialogue._notice.visible,"obituary on screen")
	choose(m,branch % 2)
	check(("铜管" if branch % 2 == 0 else "灶灰") in str(m._dlg_lines),"question selects testimony")
	m._close_dialogue()
	town._trigger_interaction({"id":"npc_tao"})
	check("两张" in m._dlg_text.text,"second witness")
	m._close_dialogue()
	if branch > 0:
		town._trigger_interaction({"id":"npc_tao"})
		check(gs.flags.bowl_clue and not gs.flags.umbrella_clue,"independent shard clue")
		m._close_dialogue()
	if branch >= 2:
		town._trigger_interaction({"id":"umbrella_stall"})
		m._close_dialogue()
	var start: Vector3 = town.player_body.position
	town._trigger_interaction({"id":"npc_chen"})
	check(not gs.flags.bamboo_unlocked and town._ambusher.visible,"witness the ambush even when rushing straight to Chen")
	choose(m,branch % 2)
	check(gs.quest_stage == "ambush_done" and "skill_guifan" in gs.learned_skills and not town._ambusher.visible,"intervene before reward")
	m._close_dialogue()
	check(town.player_body.position == start and not town._actors.npc_ajiu.visible,"reset staging, no forced movement")
	m._switch_scene("world_map_mini","")
	check("客栈" not in m._current_scene._goal.text and m._current_scene._sites.size()==3,"regional map")
	m._switch_scene("qixi_bamboo","")
	await process_frame
	m._begin_ferry_dialogue()
	if branch >= 2:
		choose(m,0)
	var lines := str(m._dlg_lines)
	check(("木盆" in lines) == (branch>0),"warning pays off")
	check(("二更" in lines) == (branch%2==1) and ("铜指套" in lines) == (branch%2==0),"discovery pays off")
	check("短箭" in lines and "阿九" in lines and not m._ferry_modal.visible,"threat before commitment")
	m._close_dialogue()
	check(m._ferry_modal.visible and gs.ferry_choice == "","choice remains with player")
	m._select_ferry_route("rescue")
	var b: Node = m._current_scene
	check(b._in_battle and b._get_unit("enemy_hook").posture == (40 if branch%2==1 else 30),"parried wrist")
	var bow: Dictionary = b._get_unit("enemy_crossbow")
	for i in 4:
		b._run_enemy_turn(bow)
	check(b._get_unit("npc_ajiu").hp == [20,30,40,50][branch],"two arrows, one bandage or canvas")
	var flags: Dictionary = gs.flags.duplicate()
	check(gs.load_slot("auto_pre_ferry").ok and gs.flags.post_response == flags.post_response and gs.flags.first_question == flags.first_question and gs.flags.bowl_clue == flags.bowl_clue,"save retains evidence")
	check(gs.quest_stage == "ambush_done" and gs.ferry_choice == "" and gs.flags.umbrella_clue == (branch>=2),"restore before choice")
	m._switch_scene("qixi_bamboo","")
	await process_frame
	m._begin_ferry_dialogue()
	if branch >= 2:
		choose(m,1)
	check("短箭" in str(m._dlg_lines) and not gs.in_combat(),"can reconsider")
	m._close_dialogue()
	m._select_ferry_route("ledger")
	var other: Node = m._current_scene
	check(other._get_unit("enemy_bearer").posture == (50 if branch>=2 else 60) and not other._bandaged and not other._canvas_ready,"no carryover when changing routes")
	m.free()
	await process_frame
