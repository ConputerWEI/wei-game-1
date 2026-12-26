extends SceneTree
## 从镇上请教按钮进入战棋，取得兵器并读回。可选 -- su / --out=目录 / --timed。
var out := ""
var timed := false
var samples := PackedInt64Array()

func _initialize() -> void:
	_run.call_deferred()


func _shot(key: String) -> void:
	if out.is_empty():
		return
	RenderingServer.force_draw(false)
	var img := root.get_texture().get_image()
	print("SIZE ",img.get_size()," ",key)
	img.save_png(out+"/"+key+".png")


func _tap(code: int) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event,true)


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		timed = timed or arg=="--timed"
	var gs := root.get_node("GameState")
	var old_dir: String = gs._save_dir
	var scratch := "user://proof_mentor" + str(Time.get_ticks_usec())
	gs._save_dir = scratch
	assert(DirAccess.make_dir_absolute(scratch)==OK)
	gs.reset_new_game()
	var main: Node = load("res://world/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main._title_overlay.hide()
	for id in ["e01_letter_pickup","e02_inn_delivery","e04_ambush_jade","q_spear_collect","q_spear_turnin"]:
		assert(gs.submit_scene_event(id).ok)
	var town: Node = main._current_scene
	var su := "su" in OS.get_cmdline_user_args()
	var id := "ally_su" if su else "ally_lu"
	if su:
		gs.submit_scene_event("mark_met_su")
		gs.ferry_choice = "ledger"
		gs.quest_stage = "ferry_chosen"
		gs.complete_ferry_battle("ledger",true)
		gs.request_turn_in()
		for eid in ["q_herb_ask","q_herb_collect","q_herb_turnin"]:
			gs.submit_scene_event(eid)
	town.refresh_from_state()
	town.player_body.position = town._actors[id].position + Vector3(-1.25,0,0.6)
	await physics_frame
	for f in 40: await process_frame
	town.set_input_locked(false)
	town._trigger_interaction({"id":id})
	for line in range(main._dlg_lines.size()):
		if main._dlg_index + 1 >= main._dlg_lines.size(): break
		for down in [true,false]:
			var evt := InputEventAction.new()
			evt.action = "interact"
			evt.pressed = down
			root.push_input(evt)
	for btn in main._dlg_btn_box.find_children("*","Button", true, false):
		if "请教" in btn.text and btn.is_visible_in_tree() and not btn.is_queued_for_deletion():
			btn.pressed.emit()
			break
	var d: Control = main._mentor
	if not d.visible:
		print("ENTER_FAIL ",id,main._dlg_text.text)
		quit(1)
		return
	await process_frame
	for i in 3:
		_tap(KEY_RIGHT)
	assert(d._can_reach_from_cursor(1))
	_tap(KEY_2)
	assert(not d._can_reach_from_cursor(1))
	_tap(KEY_1)
	await process_frame
	_shot(id+"_start")
	_tap(KEY_ESCAPE)
	assert(d._ask)
	_tap(KEY_ESCAPE)
	assert(not d._ask and gs.record_book.is_empty())
	_tap(KEY_R)
	assert(d.auto)
	var shown := false
	var last := Time.get_ticks_usec()
	for i in 2200:
		await process_frame
		var now := Time.get_ticks_usec()
		if timed and i>10:
			samples.append(now-last)
		last = now
		if not shown and d.phase=="attack" and d._time>=0.24 and d._plan.index>=0:
			_shot(id+"_strike")
			shown = true
		if d.phase=="end" and d._time>0.45:
			break
	assert(shown and d.phase=="end" and d.battle.result=="win")
	assert(gs.record_book[id].wins==1 and d._growth.contains("二重"))
	_shot(id+"_victory")
	if timed and not samples.is_empty():
		samples.sort()
		print("MENTOR_PERF viewport=",root.size," n=",samples.size()," fps=",snappedf(1e6*samples.size()/float(sum_usec()),0.1),
			" p95_ms=",samples[floori(samples.size()*0.95)]/1000.0," p99_ms=",samples[floori(samples.size()*0.99)]/1000.0," peak_ms=",samples[-1]/1000.0)
	_tap(KEY_E)
	for i in 3:
		await process_frame
	var skill := "skill_xudengzhen" if su else "skill_hengjianglan"
	var item := "item_needle_set" if su else "item_wax_spear"
	assert(not d.visible and skill in gs.learned_skills and gs.inventory.count(item)==1)
	assert(gs.equip_gear(item))
	_shot(id+"_award")
	assert(gs.save_slot("duel").ok)
	gs.reset_new_game()
	assert(gs.load_slot("duel").ok and gs.equipment.weapon==item and gs.record_book[id].wins==1)
	for file in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(file))
	DirAccess.remove_absolute(scratch)
	gs._save_dir = old_dir
	print("MENTOR_JOURNEY_PASS ",id," ",item)
	quit()


func sum_usec() -> int:
	var total := 0
	for usec in samples:
		total += usec
	return total
