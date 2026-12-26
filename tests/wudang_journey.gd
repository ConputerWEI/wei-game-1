extends SceneTree
## 标题、舆图、两种裁决及重读均从实际场景进入。只在一次性目录读写。
const Case := preload("res://systems/wudang_case.gd")
var main: Node
var stage: Control
var gs: Node
var out := ""
var scratch := ""
var failures := 0
var checks := 0
var timed := false
var last := 0
var phases := {}
var phase := ""


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("WUDANG_JOURNEY_FAIL frame ",Engine.get_process_frames()," ",label)
	return ok


func _measure() -> void:
	var now := Time.get_ticks_usec()
	if last != 0 and phase != "":
		if not phases.has(phase):
			phases[phase] = []
		phases[phase].append((now-last)/1000.0)
		if now-last > 25000:
			var detail: String = stage.line if is_instance_valid(stage) else ""
			if is_instance_valid(stage) and is_instance_valid(stage.board):
				var b: Node = stage.board
				detail = "wave=%d left=%d elapsed=%.3f duration=%.3f fly=%s reading=%s" % [b.model.wave,b.model.left,b.elapsed,b.duration,b._flying,b.reading]
			print("WUDANG_PEAK %.2fms frame=%d %s %s %s" % [(now-last)*0.001,Engine.get_process_frames(),phase,gs.wudang.get("stage",""),detail])
	last = now


func _report() -> void:
	for key: String in phases:
		var frames: Array = phases[key]
		frames.sort()
		var total := 0.0
		var over := 0
		for ms: float in frames:
			total += ms
			over += int(ms>16.67)
		print("WUDANG_TIMING %s size=%s n=%d fps=%.1f p99=%.2f peak=%.2f over16=%d" % [key,root.size,frames.size(),1000*frames.size()/total,frames[int(frames.size()*0.99)],frames.back(),over])


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _tap(code: Key) -> void:
	for down: bool in [true,false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		Input.parse_input_event(key)
		Input.flush_buffered_events()


func _click(c: Control, pos: Vector2) -> void:
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = c.get_global_transform_with_canvas()*pos
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event,true)


func _shot(key: String) -> void:
	if out != "":
		RenderingServer.force_draw(false)
		var image := root.get_texture().get_image()
		_check(image != null and image.save_png(out.path_join(key+".png")) == OK,key)


func _visit(key: String) -> void:
	_click(stage._scene,stage.POINTS[key]-Vector2(0,66))
	for i in 620:
		await process_frame
		if stage.pending == "":
			break
	await _frames(6)
	_check(stage.pending == "","walk "+key)


func _talk() -> void:
	for i in 9:
		if stage.line == "":
			return
		_tap(KEY_E)
		await _frames(3)
	_check(false,"conversation stuck")


func _chapter(ledger: bool) -> bool:
	if is_instance_valid(main):
		main.free()
	gs.reset_new_game()
	main = load("res://world/main.tscn").instantiate()
	root.add_child(main)
	await _frames(5)
	main._title_overlay._buttons[4].pressed.emit()
	await _frames(4)
	_shot("00_title")
	main._title_overlay._buttons[7 if ledger else 6].pressed.emit()
	await _frames(9)
	if not _check(gs.current_map == "wudang" and gs.chapter.finished and gs._valid_snapshot(gs.serialize_state()),"chapter select"):
		return false
	stage = main._current_scene
	if ledger:
		# 模拟第一章既有档，确认保留通关、招式评语和听钟岭判断，读盘不虚构第二章结果。
		var old: Dictionary = gs.serialize_state()
		old.current_map = "posthouse"
		old.schema_version = 4
		old.erase("wudang")
		old.road_memories = {"bell":"rung"}
		old.victory_notes.ferry = {"skill_guifan":2}
		var f := FileAccess.open(scratch.path_join("old.json"),FileAccess.WRITE)
		f.store_string(JSON.stringify(old))
		f.close()
		if not _check(gs.load_slot("old").ok and gs.wudang.is_empty(),"v4 migration"):
			return false
		main._switch_scene(gs.current_map,"")
		await _frames(5)
		_tap(KEY_G)
		await _frames(9)
		var atlas: Node = main._atlas
		if not _check(main._current_scene == atlas and atlas._signs[6].is_visible_in_tree(),"road unlocked"):
			return false
		_shot("10_atlas")
		var button: Button = atlas._signs[6]
		_click(button,button.size*0.5)
		await _frames(4)
		await _frames(6)
		if not _check(gs.current_map == "wudang" and gs.study_rank("skill_guifan") == 3,"travel up mountain"):
			return false
		stage = main._current_scene
		_check(gs.equip_art(0,"skill_guifan"),"equip old art")
	phase = "gate"
	_check(stage.line == ("ledger" if ledger else "rescue"),"first line")
	await _frames(30)
	_shot("11_ledger" if ledger else "01_arrive")
	_tap(KEY_E)
	await _frames(4)
	_check(stage.line == ("guarantor" if ledger else "hidden"),"registry")
	_tap(KEY_E)
	await _frames(4)
	_check(stage.line == ("rung" if ledger else "unknown"),"bell outcome")
	await _talk()
	await _frames(18)
	if not _check(gs.wudang.stage == "court" and main._hud_bar.visible,"free movement"):
		return false
	_shot("02_court")
	_check(not stage.reading,"notes optional")
	_tap(KEY_F1)
	_check(stage.reading,"open notes")
	_click(stage._scene,stage.POINTS.noodle)
	_check(not stage.reading and stage.pending == "" and stage.target == stage.hero,"closing click ignored")
	await _visit("noodle")
	await _talk()
	await _visit("scholar")
	await _talk()
	_check(stage.decision == "scholar","optional supper")
	_tap(KEY_2 if ledger else KEY_1)
	await _talk()
	_check(gs.wudang.noodle == ("copy" if ledger else "truth") and not gs.wudang_step("copy"),"side quest once")
	for id: String in (["rope","oil","sleeve"] if ledger else ["oil","sleeve","rope"]):
		await _visit(id)
		if not _check(stage.line == id,"evidence "+id):
			return false
		await _talk()
	phase = "lamps"
	await _frames(32)
	_shot("03_lamps")
	_click(stage._scene,stage.GUIDE.get_center())
	_tap(KEY_2)
	_check(stage.reading and gs.wudang.out.is_empty(),"notes do not answer lamps")
	await _frames(3)
	_shot("03b_notes")
	_tap(KEY_ESCAPE)
	_check(not stage.reading and main._hud_bar.visible,"dismiss notes")
	_tap(KEY_2)
	_check(gs.wudang.out == ["2"],"first wick")
	_tap(KEY_1)
	_check(gs.wudang.out.is_empty(),"wrong lamp resets")
	_click(stage._scene,stage._lamp_base(4)-Vector2(0,145))
	_check(gs.wudang.out == ["5"] and gs.save_slot("wick").ok,"save in puzzle")
	_tap(KEY_2)
	if not _check(gs.wudang.stage == "ready" and stage.line == "reveal","river reveal"):
		return false
	phase = "river"
	await _frames(141 if not timed else 280)
	_shot("04_river")
	await _talk()
	phase = "journal"
	_tap(KEY_J)
	await _frames(8)
	_shot("05_journal")
	_tap(KEY_ESCAPE)
	await _frames(4)
	phase = "approach"
	await _visit("tower")
	if not _check(gs.in_combat() and stage.board != null and not gs.save_slot("battle").ok,"tower battle"):
		return false
	phase = "battle"
	var b: Node = stage.board
	_check(b.model.arts[1].rank == (3 if ledger else 1),"rank reaches board")
	await _frames(10)
	_shot("06_tower")
	_check(not b.reading,"no forced lesson")
	for art_id: String in ["skill_boyu","skill_koumen","skill_guifan"]:
		if art_id not in gs.equipped_arts:
			for wave in 3:
				_check(not str(b._tactic(wave,false)).contains(root.get_node("DataLoader").martial_arts[art_id].name),"guide follows loadout")
	var hands: int = b.model.left
	_tap(KEY_R)
	_tap(KEY_F1)
	_tap(KEY_SPACE)
	await _frames(55)
	_check(b.reading and b.auto and b.duration == 0 and b.model.left == hands,"tactics pauses auto")
	_shot("06b_help")
	_click(b,b._point(Vector2i(5,4)))
	_tap(KEY_R)
	_check(not b.auto and not b.reading and b.duration == 0 and b.model.hero.cell == Vector2i(4,4),"no move through hint")
	_click(b,b.GUIDE.get_center())
	_check(b.reading,"mouse can open tactics")
	_tap(KEY_ESCAPE)
	_check(not b.reading,"keyboard can dismiss tactics")
	_check(b.model.BOARD.size == Vector2i(15,9) and b.model.can_fly(),"folded eaves learned on both routes")
	for tile in b.model.POSTS:
		_check(tile not in b.paths and tile not in b.landings,"posts block paths and landings")
	for y in b.model.BOARD.size.y:
		for x in b.model.BOARD.size.x:
			var tile := Vector2i(x,y)
			_check(b._tile(b._point(tile)) == tile,"cell center maps to itself")
	_tap(KEY_2)
	_tap(KEY_Q)
	await _frames(4)
	var target := Vector2i(9,4) if ledger else Vector2i(8,3)
	_check(b.aiming and b.landing == target,"return behind, rain across pole line")
	_shot("06c_flight")
	_tap(KEY_UP)
	_check(b.landing == target+Vector2i.UP,"arrow aims without moving")
	_tap(KEY_F1)
	_tap(KEY_E)
	_tap(KEY_ESCAPE)
	_check(not b.reading and b.aiming and b.model.left == hands,"reading preserves aim")
	for cell in [Vector2i(6,3),Vector2i(8,4),Vector2i(14,8)]:
		_click(b,b._point(cell))
		_check(b.aiming and b.model.can_fly() and b.model.steps == b.model.max_steps,"reject blocked target")
	_tap(KEY_ESCAPE)
	_check(not b.aiming and b.model.hero.cell == Vector2i(4,4),"cancel free")
	_click(b,b._slot(4).get_center())
	_check(b.aiming,"click light step")
	_click(b,b._slot(4).get_center())
	_check(not b.aiming,"click cancel")
	var distant := Vector2i(11,4)
	_click(b,b._point(distant))
	_check(b.aiming and b.landing == distant and b.model.can_fly(),"distant click previews without spending")
	_tap(KEY_ESCAPE)
	_check(not b.aiming and b.model.left == hands,"decline distant leap")
	_tap(KEY_1)
	if ledger:
		for i in 3:
			_tap(KEY_SPACE)
			await _idle(b)
		_check(b.model.chase and b.ring >= 0,"pursuit starts")
		_check(not b._air or not b._air.playing,"wind stops when bell rings")
		_shot("12_chase")
		for i in 4:
			if b.model.result != "":
				break
			_tap(KEY_SPACE)
			await _idle(b)
		_check(b.model.result == "lost","missed bird")
		_tap(KEY_E)
		await _frames(4)
		_check(b.model.result == "" and not b.model.chase and b.ring < 0,"retry resets")
		_check(not b._air or b._air.playing,"retry restarts wind")
		for i in 3:
			_tap(KEY_SPACE)
			await _idle(b)
	else:
		_tap(KEY_D)
		_tap(KEY_F1)
		await _idle(b)
		_check(b.reading and b.model.hero.cell == Vector2i(5,4),"wait until step ends")
		_tap(KEY_F1)
		_tap(KEY_Q)
		_check(not b.aiming and b.model.flight_ready,"walking locks this hand")
		_click(b,b._point(Vector2i(7,4)))
		await _idle(b)
		_tap(KEY_3)
		_tap(KEY_E)
		await _frames(17)
		_shot("07_impact")
		await _frames(26)
		_shot("07b_fall")
		await _idle(b)
		_check(b.selected == 2,"retain choice after attack")
		if b.model.wave == 0:
			_tap(KEY_1)
			_tap(KEY_E)
			await _idle(b)
		_check(b.model.wave == 1,"manual first wave")
		# 第二拨从上方正面削架，最后一拨再验副索确实拦住单发叩门。
		_tap(KEY_Q)
		_click(b,b._point(Vector2i(10,6)))
		_check(b._flying and b.model.steps == 0 and not b.model.flight_ready,"lift off")
		await _frames(8 if not timed else 15)
		_shot("07d_air")
		await _idle(b)
		_check(b.model.hero.cell == Vector2i(10,6) and b.model.left == 2,"land without consuming strike")
		_tap(KEY_3)
		_tap(KEY_E)
		await _idle(b)
		if b.model.wave == 1:
			_tap(KEY_E)
			await _idle(b)
		_check(b.model.wave == 2 and not b.model.chase,"manual second wave")
		_check(b.model.can_fly(),"new wave refreshes light step")
		_tap(KEY_Q)
		_click(b,b._point(Vector2i(7,1)))
		await _idle(b)
		_tap(KEY_3)
		await _frames(2)
		_shot("07c_tether")
		_tap(KEY_E)
		await _idle(b)
		_check(b.model.wave == 2 and b.model.result == "" and not b.model.foe.guard,"third wave tether holds")
		_tap(KEY_1)
		_tap(KEY_E)
		await _idle(b)
	_tap(KEY_R)
	for i in 2000:
		await process_frame
		if b.model.result != "" and b.duration == 0:
			break
	if not _check(b.model.result == ("chased" if ledger else "held"),"auto win"):
		return false
	_check(not b._air or not b._air.playing,"wind stops at verdict")
	phase = "verdict"
	_tap(KEY_E)
	await _frames(4)
	await _talk()
	phase = "gate"
	if not _check(stage.decision == "decide" and not gs.in_combat(),"court reconvenes"):
		return false
	_shot("08_decision")
	_tap(KEY_2 if ledger else KEY_1)
	await _frames(6)
	if ledger:
		_check(stage.line == "oath","promise to keep the pass")
		await _talk()
		await _visit("return_sword")
	else:
		await _visit("west")
		_check(stage.line == "escort_west" and gs.wudang.houses == ["west"],"first family departs")
		await _talk()
		await _visit("east")
	_check(stage.line == ("conceal" if ledger else "publish"),"verdict")
	await _frames(18)
	_shot("13_conceal" if ledger else "09_publish")
	await _talk()
	phase = "save_map"
	if not _check(gs.wudang.stage == "end" and gs.learned_skills.has(Case.ART) and gs.save_slot("final").ok,"teaching"):
		return false
	_tap(KEY_G)
	await _frames(6)
	_check(main._atlas.visible,"return to map")
	_shot("15_shortcut" if ledger else "15_sealed")
	_tap(KEY_G)
	await _frames(6)
	phase = "gate"
	await _visit("gu")
	_check(stage.line == ("leave" if ledger else "stay"),"revisit Gu")
	await _talk()
	phase = "arts"
	_tap(KEY_K)
	await _frames(5)
	_shot("14_arts")
	_check(main._arts_panel.visible,"K opens")
	_tap(KEY_ESCAPE)
	await _frames(6)
	phase = "spar"
	await _visit("tower")
	if not _check(stage.board != null,"spar"):
		return false
	b = stage.board
	_check(b.model.max_posture == (80 if ledger else 77),"escort reward or secret route")
	_tap(KEY_Q)
	_tap(KEY_E)
	await _frames(8 if not timed else 14)
	_shot("14b_cross")
	await _idle(b)
	_check(b.model.hero.cell == Vector2i(9,4) and not b.aiming,"keyboard vaults through foe")
	_tap(KEY_2)
	await _frames(3)
	_shot("14c_back")
	_tap(KEY_4)
	await _idle(b)
	_check(b.model.wave == 1 and not b.model.brace,"new guard")
	_tap(KEY_R)
	for i in 1300:
		await process_frame
		if b.model.result != "" and b.duration == 0:
			break
	_tap(KEY_E)
	await _frames(6)
	if not timed or "--team" in OS.get_cmdline_user_args():
		if not await _extras(ledger):
			return false
	phase = "restore"
	var before: Dictionary = gs.wudang.duplicate(true)
	_check(gs.load_slot("wick").ok and gs.wudang.out == ["5"] and not gs.learned_skills.has(Case.ART),"rewind puzzle")
	_check(gs.load_slot("auto_tower").ok and gs.wudang.stage == "ready","combat checkpoint")
	_check(gs.load_slot("final").ok and gs.wudang == before,"permanent verdict")
	var bad: Dictionary = gs.serialize_state()
	bad.wudang.clues = ["rope","oil","rope"]
	_check(not gs._valid_snapshot(bad),"duplicate clues rejected")
	bad = gs.serialize_state()
	bad.learned_skills.erase(Case.ART)
	_check(not gs._valid_snapshot(bad),"missing teaching rejected")
	await _frames(2)
	phase = ""
	return failures == 0


func _progress() -> Dictionary:
	var record: Dictionary = gs.serialize_state()
	record.erase("saved_at")
	return record


func _extras(ledger: bool) -> bool:
	var old := _progress()
	phase = "assembly"
	await _visit("assembly")
	await _talk()
	if not _check(stage.spar != null and gs.tower_active,"team opens from court"):
		return false
	var duel: Node = stage.spar
	_tap(KEY_ESCAPE)
	_tap(KEY_SPACE)
	if not _check(stage.spar == duel and duel._leaving,"wait never confirms withdrawal"):
		return false
	_tap(KEY_ESCAPE)
	_tap(KEY_F1)
	_tap(KEY_R)
	_check(duel.reading and not duel.auto,"team F1 consumes autoplay")
	_tap(KEY_F1)
	_shot("16_assembly")
	_tap(KEY_R)
	for i in 4100:
		await process_frame
		if i == 145:
			_shot("17_action")
		if duel.model.result != "" and duel.duration == 0:
			break
	if not _check(duel.model.result == "win","team made it"):
		return false
	_shot("18_result")
	_tap(KEY_E)
	await _frames(43)
	_check(stage.line == "team_win","salute clear of results")
	_shot("18_salute")
	await _talk()
	_check(not gs.tower_active and stage.spar == null and old == _progress(),"practice keeps ending")
	phase = "bridge"
	await _visit("bridge")
	if not _check(stage.film != null,"bridge live"):
		return false
	await _frames(64)
	_shot("19_river")
	_tap(KEY_C)
	var at: float = stage.film.elapsed
	await _frames(7)
	_check(stage.film.paused and stage.film.elapsed == at,"cutscene held")
	_tap(KEY_C)
	for i in 3200:
		await process_frame
		if stage.film == null:
			break
		if stage.film.elapsed > 10.1 and at < 10.1:
			_check(stage.film._frame.identity == ("guarantor" if ledger else "hidden"),"identity on bridge")
			_shot("20_corner" + ("_ledger" if ledger else "_rescue"))
			at = 11
		if stage.film.elapsed > 13.2 and at < 13.2:
			_shot("20_hands" + ("_ledger" if ledger else "_rescue"))
			at = 14
			if ledger:
				_tap(KEY_F)
	return _check(at == 14 and stage.film == null and old == _progress(),"bridge done without state mutation")


func _idle(board: Node) -> void:
	await _frames(2)
	for i in 300:
		if board.duration == 0:
			return
		await process_frame
	_check(false,"animation timed out")


func _run() -> void:
	gs = root.get_node("GameState")
	gs.auto_read = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			out = arg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(out)
		elif arg == "--frame-times":
			timed = true
			process_frame.connect(_measure)
	scratch = "user://tower_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	var previous: String = gs._save_dir
	if _check(DirAccess.make_dir_absolute(scratch) == OK,"isolated saves"):
		gs._save_dir = scratch
		if await _chapter(false):
			await _chapter(true)
		if is_instance_valid(main):
			main.free()
		gs.reset_new_game()
		gs._save_dir = previous
		for file: String in DirAccess.get_files_at(scratch):
			DirAccess.remove_absolute(scratch.path_join(file))
		DirAccess.remove_absolute(scratch)
	if timed:
		_report()
	if not failures:
		print("WUDANG_JOURNEY_PASS checks=",checks," frames=",Engine.get_process_frames())
	root.get_node("BattleAudio").finish(1 if failures else 0)
