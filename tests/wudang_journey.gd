extends SceneTree
## 标题、舆图、两种裁决及重读均从实际场景进入。只在一次性目录读写。
const Case := preload("res://systems/wudang_case.gd")
const Arts := preload("res://systems/plain_arts.gd")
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
			if is_instance_valid(stage) and (is_instance_valid(stage.board) or is_instance_valid(stage.spar)):
				var b: Node = stage.board if stage.board else stage.spar
				detail = "%s round=%d actor=%d %s %.3f" % [b.kind,b.battle.round_no,b._actor,b.phase,b._time]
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
		for field: String in ["wudang","luoyang","record_book","loadout"]:
			old.erase(field)
		old.equipped_arts = ["skill_guifan","skill_koumen"]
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
		_check(gs.loadout.size() == 4 and gs.loadout.slice(0,2) == old.equipped_arts
				and gs.record_book.is_empty(), "old active pair migrated without invented wins")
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
	if not await _tower(b,ledger):
		return false
	phase = "verdict"
	_tap(KEY_E)
	await _frames(4)
	_check(stage.board == null and gs.wudang.result == ("chased" if ledger else "held")
			and stage.line == gs.wudang.result, "tower rounds select the story outcome")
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
	_check(main._atlas.visible and main._atlas._signs[7].visible and main._atlas._suggested == 7,
			"return to map with Luoyang open")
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
	_tap(KEY_TAB)
	await _frames(3)
	_check(main._arts_panel._history and main._arts_panel._state.record_book == gs.record_book, "battle record tab")
	_shot("14b_history")
	_tap(KEY_ESCAPE)
	await _frames(6)
	phase = "spar"
	var ruling: Dictionary = gs.wudang.duplicate(true)
	await _visit("tower")
	if not _check(stage.board != null,"spar"):
		return false
	b = stage.board
	_check(b.battle.units[0].arts == Arts.build(gs).arts, "replay uses the current loadout")
	_tap(KEY_R)
	if not await _settled(b,"win"):
		return false
	_shot("14c_replay")
	_check(_record("tower",2,int(ledger)), "another tower victory")
	_tap(KEY_E)
	await _frames(6)
	_check(stage.board == null and not gs.in_combat() and gs.wudang == ruling and stage.line == "",
			"replay keeps the original verdict")
	if not timed or "--team" in OS.get_cmdline_user_args():
		if not await _extras(ledger):
			return false
	phase = "restore"
	var before: Dictionary = gs.wudang.duplicate(true)
	var history: Dictionary = gs.record_book.duplicate(true)
	_check(gs.save_slot("latest").ok, "save after practice")
	_check(gs.load_slot("wick").ok and gs.wudang.out == ["5"] and not gs.learned_skills.has(Case.ART)
			and gs.record_book.is_empty(), "rewind puzzle")
	_check(gs.load_slot("auto_tower").ok and gs.wudang.stage == "ready" and gs.record_book.is_empty(), "combat checkpoint")
	_check(gs.load_slot("final").ok and gs.wudang == before and _record("tower",1,int(ledger))
			and not gs.record_book.has("sect"), "permanent verdict before practice")
	_check(gs.load_slot("latest").ok and gs.record_book == history, "records survive save and load")
	var bad: Dictionary = gs.serialize_state()
	bad.wudang.clues = ["rope","oil","rope"]
	_check(not gs._valid_snapshot(bad),"duplicate clues rejected")
	bad = gs.serialize_state()
	bad.learned_skills.erase(Case.ART)
	_check(not gs._valid_snapshot(bad),"missing teaching rejected")
	bad = gs.serialize_state()
	bad.record_book.tower.losses = -1
	_check(not gs._valid_snapshot(bad), "negative losses rejected")
	await _frames(2)
	phase = ""
	return failures == 0


func _progress() -> Dictionary:
	var record: Dictionary = gs.serialize_state()
	record.erase("saved_at")
	return record


func _record(kind: String, wins: int, losses: int) -> bool:
	return gs.record_book.get(kind,{}) == {"wins":wins,"losses":losses}


func _until_manual(b: Node) -> bool:
	for frame in 1200:
		if b.phase == "ready" and b._actor == 0 and not b.auto:
			return true
		if b.phase == "end":
			break
		await process_frame
	return _check(false,"did not reach a manual turn")


# 按实际界面时钟等到可结算，不假定固定帧数。被动路线每轮仅让清尘待机。
func _settled(b: Node, outcome: String, passive := false) -> bool:
	for frame in 5200:
		if b.phase == "end":
			if b._time < 0.22:
				_tap(KEY_E)
				_check(b.phase == "end", "settlement cannot bleed through a key press")
				while b._time < 0.23:
					await process_frame
			return _check(b.battle.result == outcome and not b.auto,b.kind+" "+outcome)
		if passive and b.phase == "ready" and b._actor == 0:
			_tap(KEY_SPACE)
		if frame == 145 and b.kind == "sect" and not passive:
			_shot("17_action")
		await process_frame
	return _check(false, b.kind+" result timeout")


func _tower(b: Node, ledger: bool) -> bool:
	var kit := Arts.build(gs)
	var hero: Dictionary = b.battle.units[0]
	_check(b.kind == "tower" and b.battle.units.size() == 3 and b.battle.current == 0, "tower formation")
	_check(hero.arts == kit.arts and hero.hp == kit.hp and hero.steps == kit.steps, "battle uses the previewed build")
	_check(b.phase == "ready" and not b.auto and not b._ask, "start in player control")
	await _frames(10)
	_shot("06_tower")
	for y in b.battle.BOARD.size.y:
		for x in b.battle.BOARD.size.x:
			var tile := Vector2i(x,y)
			_check(Vector2i((b._foot(tile)-b.FIELD.position)/b.TILE) == tile,"cell center maps to itself")
	_tap(KEY_R)
	_tap(KEY_ESCAPE)
	_tap(KEY_SPACE)
	_tap(KEY_R)
	await _frames(42)
	_check(b._ask and b.auto and b.phase == "ready" and not b.battle.moved, "withdrawal pauses auto and swallows wait")
	_shot("06b_confirm")
	_tap(KEY_ESCAPE)
	_tap(KEY_R)
	_check(not b._ask and not b.auto and gs.record_book.is_empty(), "resume without forfeiting")
	if ledger:
		if not await _settled(b,"loss",true):
			return false
		_check(_record("tower",0,1) and gs.wudang.stage == "ready", "losing records one defeat without advancing story")
		_shot("12_loss")
		_tap(KEY_R)
		await _frames(3)
		_check(b.phase == "ready" and b.battle.round_no == 1 and b.battle.units[0].hp == kit.hp
				and not b.auto and _record("tower",0,1), "retry resets the board and preserves losses")
		_tap(KEY_SPACE)
		if not await _until_manual(b):
			return false
		_check(b.battle.round_no == 2 and b.battle.units[0].hp < kit.hp, "waiting gives both opponents a turn")
	else:
		_click(b._view,b._foot(Vector2i(14,8)))
		_check(b.phase == "ready" and not b.battle.moved and b._hint != "", "distant click is free")
		_click(b._view,b._foot(Vector2i(4,4)))
		for i in 3:
			_tap(KEY_D)
		_check(b.cursor == Vector2i(7,4) and hero.cell == Vector2i(4,4), "keyboard aims first")
		_tap(KEY_ENTER)
		_tap(KEY_SPACE)
		_check(b.phase == "walk" and b.battle.moved, "walking ignores other actions")
		if not await _until_manual(b):
			return false
		_check(hero.cell == Vector2i(7,4) and b.battle.paths.size() == 1, "one move, then select a target")
		_click(b._view,b._slot(0).get_center())
		var first: Vector2i = b.cursor
		_tap(KEY_TAB)
		_check(b.cursor != first and b.battle.at(b.cursor) > 0, "cycle the two targets in reach")
		_tap(KEY_2)
		var target: int = b.battle.at(b.cursor)
		var forecast: Dictionary = b.battle.preview(1,target)
		if not _check(target == 1 and not forecast.is_empty(), "aim the close-range palm"):
			return false
		var hp: int = b.battle.units[target].hp
		_click(b._view,b._foot(b.cursor))
		_check(b.phase == "attack" and b.battle.units[target].hp == hp, "start without early damage")
		for frame in 160:
			if not b._hit.is_empty():
				break
			await process_frame
		_check(b._hit == forecast and b.battle.units[target].hp == hp - forecast.hits[0].damage, "contact matches forecast")
		_shot("07_impact")
	_tap(KEY_R)
	if not await _settled(b,"win"):
		return false
	_check(_record("tower",1,int(ledger)) and gs.wudang.stage == "ready", "settled exactly once before closing")
	_shot("12_chase" if ledger else "07b_win")
	return _check((b.battle.round_no > 4) == ledger, "both sides of the four-round cutoff")


func _extras(ledger: bool) -> bool:
	var old := _progress()
	phase = "assembly"
	await _visit("assembly")
	await _talk()
	if not _check(stage.spar != null and gs.tower_active,"team opens from court"):
		return false
	var duel: Node = stage.spar
	_check(duel.kind == "sect" and duel.battle.units.size() == 5 and duel.battle.units[1].id == "host", "two against three")
	_tap(KEY_ESCAPE)
	_tap(KEY_SPACE)
	if not _check(stage.spar == duel and duel._ask,"wait never confirms withdrawal"):
		return false
	_tap(KEY_ESCAPE)
	_check(not duel._ask and duel.phase == "ready", "Esc resumes")
	_click(duel._view,duel.LEAVE.get_center())
	_tap(KEY_ENTER)
	await _frames(2)
	if not _check(stage.spar == null and not gs.tower_active and old == _progress(), "confirmed withdrawal is unranked"):
		return false
	await _visit("assembly")
	await _talk()
	duel = stage.spar
	_shot("16_assembly")
	_click(duel._view,duel.AUTO.get_center())
	if not await _settled(duel,"win"):
		return false
	_check(_record("sect",1,0), "win counted once")
	_shot("18_result")
	_tap(KEY_E)
	await _frames(43)
	_check(stage.line == "team_win","salute clear of results")
	_shot("18_salute")
	await _talk()
	old.record_book.sect = {"wins":1,"losses":0}
	for id: String in Arts.build(gs).loadout:
		old.lineage.wins[id] = mini(3,old.lineage.wins.get(id,0)+1)
	_check(not gs.tower_active and stage.spar == null and old == _progress(),"practice changes only records and active arts")
	_check(Arts.valid(["skill_boyu","skill_koumen","skill_yijin","skill_caoshangfei"],Arts.snapshot(gs)), "sect victory unlocks inner art")
	phase = "apprentice"
	var equipped: Array = Arts.build(gs).loadout.duplicate()
	for visit in [["gu","skill_taiji_quan","gu_return"],["monk","skill_luohan","monk_return"]]:
		await _visit(visit[0])
		if not _check(stage._offer() == visit[1], "offer "+visit[0]):
			return false
		_shot("18_offer_"+visit[0])
		if visit[0]=="gu":
			_tap(KEY_1)
		else:
			_click(stage._scene,stage.STUDY_BUTTON.get_center())
		await _frames(22)
		if not _check(stage.line=="accepted" and visit[1] in gs.lineage.learned, "learn "+visit[0]):
			return false
		_shot("18_master_"+visit[0])
		await _talk()
		await _visit(visit[0])
		_check(stage.line==visit[2] and stage._offer().is_empty(), "mentor returns "+visit[0])
		await _talk()
	_check(gs.lineage.schools==["武当","少林"] and Arts.build(gs).loadout==equipped, "no forced equip")
	_check(gs._valid_snapshot(gs.serialize_state()),"court save valid")
	old = _progress()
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
