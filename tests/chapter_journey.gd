extends SceneTree
## 每次只走一个新档。默认查碎碗、守渡、断绳、隐名，--ledger 加查脚印、截账、夺哨、具保。
## godot --headless --fixed-fps 60 --path game --script "$PWD/tests/chapter_journey.gd" -- --ledger
## 截图去掉 --headless，增加 --disable-render-loop，在 -- 后加 --out="$PWD/builds/review/journey"。
var main: Node
var gs: Node
var scratch := ""
var out := ""
var route := "rescue"
var checks := 0
var failure := ""
var evidence := {}
# --watch 在渡口开战后留出阅览时间，供本机 60 fps 演出录像使用。
var watch := false
var realtime := false
var _stamp := 0
var _part := ""
var _samples := PackedInt64Array()
var _max_us := 0
var _peak := ""


func _initialize() -> void:
	_run.call_deferred()


# --frame-times 使用真实窗口。不写截图、不固定频率、不用 sleep 跨过输入冷却。
func _measure() -> void:
	var now := Time.get_ticks_usec()
	var part: String = gs.current_map
	if main._intro.visible:
		part = "night_opening"
	elif gs.in_combat():
		part = "tower" if part == "wudang" else ("cart" if part == "posthouse" else "ferry")
	elif part == "qixi_town" and gs.quest_stage == "battle_won":
		part = "return"
	if _part != part:
		_report_sample()
		_part = part
	if _stamp:
		var elapsed := now - _stamp
		_samples.append(elapsed)
		if elapsed > _max_us:
			_max_us = elapsed
			_peak = "%s/%s#%d" % [gs.quest_stage,gs.chapter.get("stage","-"),_samples.size()]
	_stamp = now


func _report_sample() -> void:
	var n := _samples.size()
	if not n:
		return
	var total := 0
	var over := 0
	var long_frames := 0
	var first := _samples[0]
	for us in _samples:
		total += us
		over += int(us > 16667)
		long_frames += int(us > 33333)
	_samples.sort()
	print("JOURNEY_TIMING %s frames=%d fps=%.1f p99=%.2f first=%.2f worst=%.2f peak=%s over16=%d over33=%d" % [
		_part,n,n*1000000.0/total,_samples[ceili(n*0.99)-1]/1000.0,first/1000.0,_max_us/1000.0,_peak,over,long_frames])
	_samples.clear()
	_max_us = 0


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok and failure.is_empty():
		failure = label
		printerr("JOURNEY_FAIL %s frame=%d map=%s quest=%s chapter=%s %s" % [
			route,Engine.get_process_frames(),gs.current_map,gs.quest_stage,gs.chapter.get("stage","-"),label])
	return ok


func _run() -> void:
	gs = root.get_node("GameState")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg == "--frame-times":
			realtime = true
		elif arg == "--watch":
			watch = true
		elif arg == "--ledger":
			route = "ledger"
	if realtime and (not out.is_empty() or DisplayServer.get_name() == "headless" or "--fixed-fps" in OS.get_cmdline_args()):
		printerr("Use --frame-times with a real window and no capture or fixed frame rate.")
		quit(1)
		return
	if not out.is_empty():
		if not _check(out.is_absolute_path() and DirAccess.make_dir_recursive_absolute(out) == OK,"output path"):
			quit(1)
			return
	if not _check(root.get_node("DataLoader").data_source == "generated_json","sync the game data first"):
		quit(1)
		return
	scratch = "user://journey_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	if not _check(not DirAccess.dir_exists_absolute(scratch) and DirAccess.make_dir_absolute(scratch) == OK,"scratch saves"):
		quit(1)
		return
	# 唯一的环境替换。标题扫描、两次战前自动保存和 F5/F9 均走游戏自己的逻辑。
	var previous: String = gs._save_dir
	gs._save_dir = scratch
	main = load("res://world/main.tscn").instantiate()
	root.add_child(main)
	if realtime:
		await create_timer(1.4).timeout
		process_frame.connect(_measure)
	await _play()
	if realtime:
		process_frame.disconnect(_measure)
		_report_sample()
	main.free()
	gs._save_dir = previous
	for file: String in DirAccess.get_files_at(scratch):
		_check(DirAccess.remove_absolute(scratch.path_join(file)) == OK,"clean "+file)
	_check(DirAccess.remove_absolute(scratch) == OK,"clean scratch directory")
	if failure.is_empty():
		print("CHAPTER_JOURNEY_PASS route=%s checks=%d frames=%d" % [route,checks,Engine.get_process_frames()])
	root.get_node("BattleAudio").finish(0 if failure.is_empty() else 1)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(label: String) -> void:
	print("JOURNEY %s frame=%d %s" % [route,Engine.get_process_frames(),label])
	await _frames(3)
	if out.is_empty() or DisplayServer.get_name() == "headless":
		return
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	_check(image != null and not image.is_empty() and image.save_png(out.path_join(route+"_"+label+".png")) == OK,"capture "+label)


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(code: Key) -> void:
	_key(code,true)
	_key(code,false)


func _click(button: Button, label: String) -> bool:
	if not _check(button != null and button.is_visible_in_tree() and not button.disabled,"button "+label):
		return false
	_pointer(button,button.size*0.5)
	return true


func _pointer(control: Control, at: Vector2) -> void:
	var point := control.get_global_transform_with_canvas()*at
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event,true)


func _button(panel: Node, text: String) -> bool:
	for button: Button in panel.find_children("*","Button",true,false):
		if text in button.text and button.is_visible_in_tree():
			return _click(button,text)
	return _check(false,"missing "+text)


func _wait(until: Callable, limit: int, label: String) -> bool:
	# 编排中的上限以 60 帧为参考。实时模式改按秒计，120 帧不会把耐心砍半。
	var deadline := Time.get_ticks_usec() + roundi(limit * 1000000.0 / 60.0)
	var n := 0
	while (Time.get_ticks_usec() < deadline if realtime else n < limit):
		if until.call():
			return true
		n += 1
		await process_frame
	return _check(until.call(),"timeout "+label)


func _walk(code: Key, reached: Callable, label: String) -> bool:
	_key(code,true)
	var ok := await _wait(reached,240,label)
	_key(code,false)
	await _frames(2)
	return ok


func _read(required: Array, label: String) -> bool:
	if not _check(main._dlg_panel.visible and main._dlg_choices.is_empty(),label+" dialogue"):
		return false
	if gs.auto_read:
		_tap(KEY_C)
	if not _check(not gs.auto_read,"C switches to manual reading"):
		return false
	var seen := []
	for i in 40:
		if not main._dlg_panel.visible:
			break
		if not _check(main._dlg_index == i and not main._dialogue.deciding,label+" line "+str(i)):
			return false
		var cue: Dictionary = main._expressions[i]
		if not (await _wait(func() -> bool: return main._lead_time <= 0.0,360,"lead "+cue.key)):
			return false
		if cue.key in required and cue.index == 0:
			if cue.key in ["e09_report_rescue","e09_report_ledger"]:
				if not _check(not main._current_scene._props.bowl_broken.visible,"shards swept after crossing"):
					return false
			if cue.key == "e09_report_rescue":
				if not _check(main._current_scene._stage._boy.is_visible_in_tree(),"Ajiu is present when he orders noodles"):
					return false
			seen.append(cue.key)
			await _shot(label+"_"+cue.key)
		if cue.key == "e09_report_ledger" and cue.index in [1,2]:
			await _shot(label+"_rubbing_%d"%cue.index)
		if watch and cue.key.begins_with("e09"):
			await _frames(49 + main._dlg_lines[i].length()*5)
		_tap(KEY_E)
		await _frames(2)
	return _check(not main._dlg_panel.visible and seen == required,label+" expected "+str(required)+" saw "+str(seen))


func _talk(npc: String, cues: Array, label: String) -> bool:
	var town: Node = main._current_scene
	if not _check(town._nearest_interactable.get("id","") == npc,"expected "+npc+" at "+str(town.player_body.position)):
		return false
	_tap(KEY_E)
	return await _read(cues,label)


func _street() -> bool:
	var town: Node = main._current_scene
	var hero: Node3D = town.player_body
	await _frames(42)
	if not (await _talk("npc_ajiu",["e01_letter_pickup","e01_observe","e01_ask_hand"],"01_gate")):
		return false
	if not (await _walk(KEY_D,func() -> bool: return hero.position.x >= -0.18,"inn east")):
		return false
	if not (await _walk(KEY_W,func() -> bool: return hero.position.z <= 0.35,"inn north")):
		return false
	if not (await _talk("npc_tao",["e02_inn_delivery","e02_fold","e02_warning"],"02_inn")):
		return false
	if not (await _walk(KEY_A,func() -> bool: return hero.position.x <= -1.55,"ceramic")):
		return false
	if not (await _talk("bowl_shards",["e03_shard"],"03_clue")):
		return false
	if route == "ledger":
		if not (await _walk(KEY_S,func() -> bool: return hero.position.z >= 1.51,"trail south")):
			return false
		if not (await _walk(KEY_A,func() -> bool: return hero.position.x <= -3.23,"trail west")):
			return false
		if not (await _talk("wet_prints",["e03_umbrella_clue"],"04_clue")):
			return false
		if not (await _walk(KEY_W,func() -> bool: return hero.position.z <= 0.5,"station approach")):
			return false
	if not (await _walk(KEY_D,func() -> bool: return main._dlg_panel.visible,"automatic ambush")):
		return false
	var intervention := "e04_parry" if route == "ledger" else "e04_bind"
	if not (await _read(["e04_door",intervention,"e04_ambush_jade","e04_escort"],"05_station")):
		return false
	if not _check(gs.flags.bowl_clue and gs.flags.umbrella_clue == (route == "ledger")
			and gs.flags.bamboo_unlocked and "skill_guifan" in gs.learned_skills and "item_jade_half" in gs.inventory,"jade and evidence"):
		return false
	if not (await _walk(KEY_D,func() -> bool: return town._nearest_interactable.get("id","") == "town_exit_east","east gate")):
		return false
	await _shot("06_east_gate")
	_tap(KEY_E)
	return _check(gs.current_map == "world_map_mini","leave through east gate")


func _fight(workshop: bool) -> bool:
	var b: Node = main._current_scene
	var label := "18_cart" if workshop else "10_ferry"
	if not _check(b._in_battle and not b._auto_enabled and b.chapter_battle == workshop,label+" ready"):
		return false
	await _shot(label)
	if watch:
		await _frames(84)
	_tap(KEY_R)
	if not _check(b._auto_enabled,label+" R starts auto"):
		return false
	await _frames(60)
	await _shot(label+"_auto")
	if not (await _wait(func() -> bool: return b._battle_over and b._end_modal.visible,2400,label+" auto battle")):
		return false
	if not _check(not b._auto_enabled and b._btn_return_town.is_visible_in_tree() and not b._btn_retry.visible,
			label+" victory "+b._end_text.text):
		return false
	if workshop:
		if not _check(b._fittings == 3 and b._get_unit("cart").alive,"cart survived all repairs"):
			return false
	elif not _check(gs.quest_stage == "battle_won","ferry won"):
		return false
	await _shot(label+"_won")
	if watch:
		await _frames(158)
	if not _click(b._btn_return_town,label+" return"):
		return false
	await _frames(4)
	return _check(gs.chapter.get("stage") == "sign" if workshop else gs.current_map == "qixi_town",label+" settlement")


func _ferry() -> bool:
	await _shot("07_map")
	if not _button(main._current_scene,"青溪竹林"):
		return false
	await _frames(6)
	if not _check(gs.current_map == "qixi_bamboo","arrive on foot"):
		return false
	var dock: Node = main._current_scene
	if not (await _walk(KEY_D,func() -> bool: return dock._dock_near == dock._btn_qin,"approach Qin")):
		return false
	_tap(KEY_E)
	if not (await _read(["e05_children","e05_ferry_intro","e05_arrow","e05_oar"],"08_dock")):
		return false
	if not _check(main._ferry_modal.visible and gs.ferry_choice.is_empty(),"choice before sailing"):
		return false
	await _shot("09_choice")
	if not _button(main._ferry_modal,"选择守渡" if route == "rescue" else "选择截账"):
		return false
	if not _check(main._departing and gs.ferry_choice == route,"boarding "+route):
		return false
	await _frames(84)
	await _shot("09_depart")
	if not (await _wait(func() -> bool: return dock._in_battle,240,"boat arrival")):
		return false
	var d: Node = main._drill
	if not _check(d.visible and not dock.can_process(),"lesson only at first landing"):
		return false
	if route == "ledger":
		_tap(KEY_R)
		if not _check(d.visible and not dock._auto_enabled,"skip cannot silently set auto"):
			return false
		_tap(KEY_ESCAPE)
	else:
		var inputs := [KEY_D,KEY_1,KEY_4,KEY_3,KEY_1]
		for i in inputs.size():
			if not (await _wait(func() -> bool: return d.step == i and not d.busy and d.elapsed >= 0.3,390,"drill "+str(i))):
				return false
			_tap(inputs[i])
			if i == 0:
				_tap(KEY_RIGHT)
				if not _check(d._marked and not d.busy,"D and right select before commit"):
					return false
				await _shot("09_marked")
				_tap(KEY_E)
			await _frames(47)
			await _shot("09_drill"+str(i))
		if not (await _wait(func() -> bool: return not d.visible,780,"drill finish")):
			return false
	if not _check(dock.can_process() and not d.visible and not dock._auto_enabled,"hand control to player"):
		return false
	return await _fight(false)


func _report() -> bool:
	var town: Node = main._current_scene
	if not (await _walk(KEY_W,func() -> bool: return town.player_body.position.z <= 0.38,"return to Tao")):
		return false
	if not (await _talk("npc_tao",["e09_report_"+route,"e09_road_"+route,"e09_road_bill","e09_road_depart"],"11_report")):
		return false
	var reward := "item_chipped_bowl" if route == "rescue" else "item_luoyang_rubbing"
	if not _check(gs.quest_stage == "reported" and reward in gs.inventory and gs.chapter.is_empty(),"turn-in "+reward):
		return false
	_tap(KEY_G)
	await _shot("12_post_map")
	if watch:
		await _frames(80)
	if not _check(gs.current_map == "world_map_mini","open map after report") or not _button(main._current_scene,"三汊驿"):
		return false
	await _frames(4)
	return _check(gs.current_map == "posthouse" and gs.chapter.get("stage") == "door" and gs.chapter.route == route
			and reward in gs.inventory and not gs.flags.q_spear_done and not gs.flags.q_herb_done,"first chapter without preset")


func _settle() -> bool:
	# 每页等角色走完再按 E。防连点用真实毫秒，固定帧运行也不改界面计时器。
	var room: Node = main._current_scene
	for i in 12:
		if gs.in_combat():
			return true
		if not (await _wait(func() -> bool: return gs.in_combat() or not main._current_scene._moving,300,"stage movement")):
			return false
		if gs.in_combat():
			return true
		if room._automatic:
			if not _check(room._story.visible and room._story.portrait.visible == (room._voice != "旁白"),
					"portrait matches speaker "+room._voice):
				return false
		var delay: int = room._next_press - Time.get_ticks_msec()
		if not _check(delay <= 1000,"input cooldown"):
			return false
		if delay > 0:
			if realtime:
				while Time.get_ticks_msec() <= room._next_press:
					await process_frame
			else:
				OS.delay_msec(delay+1)
				await process_frame
		if not room._automatic:
			if watch:
				await _frames(51 if room._field else 180)
			return true
		if watch:
			await _frames(38 + room._body.text.length()*4)
		_tap(KEY_E)
		await _frames(2)
	return _check(false,"narration did not yield to investigation")


func _choose(id: String, expected: String) -> bool:
	var room: Node = main._current_scene
	var index := -1
	for i in room._actions.size():
		if room._actions[i].id == id:
			index = i
	if not _check(index >= 0,"missing action "+id+" at "+gs.chapter.stage):
		return false
	# 从堂中走向桌牌。其他证人、席位、巷口均点画面上开放的标记。
	if id == "tables":
		if not (await _walk(KEY_A,func() -> bool: return room._nearest == index,"approach table")):
			return false
		_tap(KEY_E)
	elif not _click(room._markers[index] if room._field else room._buttons[index],id):
		return false
	if id in ["rope","whistle"]:
		if not _check(room._pending == id,"tactic staging "+id):
			return false
	elif not _check(gs.chapter.stage == ("wrong" if id == "goose" else id),"input "+id+" got "+gs.chapter.stage):
		return false
	if not (await _settle()):
		return false
	print("JOURNEY_CHOICE ",id," -> ",gs.chapter.stage)
	return _check(gs.chapter.stage == expected,id+" expected "+expected+" got "+gs.chapter.stage)


func _chapter() -> bool:
	await _shot("13_door")
	if not (await _settle()) or not _check(gs.chapter.stage == "hall","enter investigation"):
		return false
	# 走后门时不用碰桌牌。第一次选择战术后回到驿馆也无需重解本案。
	var shortcut := "--trail" in OS.get_cmdline_user_args()
	var path: Array[String] = ["follow","coffin"]
	if shortcut:
		for clue: String in ["child","kitchen"]:
			if not (await _choose(clue,"hall")):
				return false
		await _shot("14_clues")
		if not (await _choose("shavings","shavings")) or not _check(gs.chapter.clues == ["child","kitchen"],"no table visit"):
			return false
		await _shot("15_shavings")
	else:
		for clue: String in ["tables","child","kitchen"]:
			if not (await _choose(clue,"hall")) or not _check(gs.chapter.clues.count(clue) == 1,"one clue "+clue):
				return false
		await _shot("14_clues")
		if not (await _choose("guess","guess")) or not (await _choose("goose","wrong")):
			return false
		await _shot("15_wrong")
		path = ["guess","egret","follow","coffin"]
	for id: String in path:
		if not (await _choose(id,"plan" if id == "coffin" else id)):
			return false
	if shortcut:
		if not (await _choose("hall","hall")) or not (await _choose("plan","plan")):
			return false
	await _shot("16_plan")
	var tactic := "rope" if route == "rescue" else "whistle"
	if not (await _choose(tactic,"battle")) or not (await _fight(true)):
		return false
	if not (await _settle()) or not _check(gs.chapter.identity == "","player must sign"):
		return false
	await _shot("19_signature")
	var identity := "hidden" if route == "rescue" else "guarantor"
	if not (await _choose(identity,"end")):
		return false
	await _shot("20_end")
	var state: Dictionary = gs.chapter.duplicate(true)
	if not (await _choose("registry","end")) or not _check(gs.chapter == state,"clerk cannot rewrite the ledger"):
		return false
	return _check(gs.chapter.finished and gs.chapter.tactic == tactic and gs.chapter.identity == identity
			and "item_seal1" in gs.inventory and "item_seal2" in gs.inventory and "skill_zheyan" in gs.learned_skills,"ending rewards")


func _proof() -> void:
	_tap(KEY_F5)
	await _frames(4)
	for id: String in ["auto_pre_ferry","auto_workshop","slot_1"]:
		var path := scratch.path_join(id+".json")
		if not _check(FileAccess.file_exists(path),"missing "+id):
			return
		var record: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not _check(record is Dictionary and record.flags.bowl_clue and "skill_guifan" in record.learned_skills
				and record.flags.post_response == gs.flags.post_response,"save continuity "+id):
			return
		evidence[id] = record
	var before: Dictionary = evidence.auto_pre_ferry
	var plan: Dictionary = evidence.auto_workshop
	var end: Dictionary = evidence.slot_1
	if not _check(before.quest_stage == "ambush_done" and before.ferry_choice == "" and before.chapter.is_empty()
			and plan.chapter.stage == "plan" and plan.ferry_choice == route and plan.chapter.clues == end.chapter.clues
			and plan.clue_unlocked == end.clue_unlocked and plan.chapter.identity == ""
			and end.chapter == gs.chapter and end.ferry_choice == route and end.inventory == gs.inventory,"three consecutive saves"):
		return
	var old_scene: int = main._current_scene.get_instance_id()
	_tap(KEY_F9)
	await _frames(4)
	if not _check(main._current_scene.get_instance_id() != old_scene and gs.current_map == "posthouse"
			and gs.chapter == end.chapter and gs.inventory == end.inventory and gs.learned_skills == end.learned_skills
			and gs.cultivation_points == end.cultivation_points,"F9 reload preserves ending"):
		return
	if not (await _settle()):
		return
	await _shot("21_reload")
	if not out.is_empty():
		var proof := FileAccess.open(out.path_join(route+"_journey.json"),FileAccess.WRITE)
		if not _check(proof != null,"open proof"):
			return
		proof.store_string(JSON.stringify(evidence,"  ")+"\n")
		proof.close()
	print("JOURNEY_SAVES auto_pre_ferry -> auto_workshop -> F5 -> F9 ",gs.chapter)


func _play() -> void:
	await _shot("00_title")
	if not _button(main._title_overlay,"踏入青溪镇"):
		return
	if not _check(not main._title_overlay.visible and gs.quest_stage == "start" and gs.party == ["mc_shen"],"new game"):
		return
	if realtime or watch:
		if not (await _wait(func() -> bool: return not main._intro.visible,8200,"night opening")):
			return
	else:
		_tap(KEY_F)
	if not _check(not main._intro.visible and main._hud_bar.visible,"enter street"):
		return
	if not (await _street()) or not (await _ferry()) or not (await _report()) or not (await _chapter()):
		return
	await _proof()
	if failure.is_empty() and "--through" in OS.get_cmdline_user_args():
		await _mountain()


func _read_lines(stage: Control) -> void:
	for i in 10:
		if stage.line == "":
			return
		_tap(KEY_E)
		await _frames(3)
	_check(false,"stuck in Wudang dialogue")


func _visit(stage: Control, point: String) -> bool:
	_pointer(stage._scene,stage.POINTS[point]-Vector2(0,72))
	await _frames(3)
	return await _wait(func() -> bool: return stage.pending == "",480,"mountain "+point)


# 不复制任务数据。沿用真实通关档的背包、落款、配招及渡口与护车两笔战绩。
func _mountain() -> void:
	var before: Dictionary = gs.serialize_state()
	gs.auto_read = false
	_tap(KEY_G)
	await _frames(4)
	if not _check(gs.current_map == "world_map_mini","open map at posthouse") or not _button(main._atlas,"武当山"):
		return
	await _frames(5)
	if not _check(gs.current_map == "wudang","cross the pass"):
		return
	var stage: Control = main._current_scene
	if not _check(stage.line == route and gs.equipped_arts == before.equipped_arts and gs.serialize_state().victory_notes == before.victory_notes,"incoming route and arts"):
		return
	_tap(KEY_E)
	await _frames(3)
	_check(stage.line == before.chapter.identity,"incoming signature")
	await _read_lines(stage)
	for id: String in ["sleeve","oil","rope"]:
		if not await _visit(stage,id):
			return
		if not _check(stage.line == id,"question "+id):
			return
		await _read_lines(stage)
	_tap(KEY_2)
	_tap(KEY_5)
	await _frames(4)
	if not _check(stage.line == "reveal","river seen"):
		return
	await _read_lines(stage)
	if not (await _visit(stage,"tower")) or not _check(stage.board != null,"enter battle from actual first chapter"):
		return
	for i in 2:
		var attack: Dictionary = stage.board.model.arts[i+1]
		_check(attack.id == before.equipped_arts[i] and attack.rank == gs.study_rank(attack.id),"transfer learned ranks")
	_tap(KEY_R)
	if not await _wait(func() -> bool: return stage.board.model.result != "" and stage.board.duration == 0,1800,"tower"):
		return
	if not _check(stage.board.model.result in ["held","chased"],"defend with actual loadout"):
		return
	_tap(KEY_E)
	await _frames(4)
	await _read_lines(stage)
	if not _check(stage.decision == "decide","choose verdict"):
		return
	var secret := route == "ledger"
	_tap(KEY_2 if secret else KEY_1)
	await _frames(4)
	await _read_lines(stage)
	for key: String in (["return_sword"] if secret else ["east","west"]):
		if not await _visit(stage,key):
			return
		await _read_lines(stage)
	_tap(KEY_F5)
	await _frames(3)
	_tap(KEY_F9)
	await _frames(5)
	if not _check(gs.current_map == "wudang" and gs.wudang.stage == "end" and gs.chapter == before.chapter
			and gs.wudang.verdict == ("conceal" if secret else "publish") and "skill_banxiangzhong" in gs.learned_skills,
			"second ending after reload"):
		return
	_tap(KEY_G)
	await _frames(5)
	_check(main._atlas._bridge_open == secret,"post-verdict bridge")
	await _shot("22_bridge")
	print("JOURNEY_THROUGH route=",route," verdict=",gs.wudang.verdict," notes=",gs.serialize_state().victory_notes)
