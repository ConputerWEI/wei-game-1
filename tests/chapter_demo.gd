extends SceneTree
## 复用真实菜单和战棋输入，从标题直入第一章；测试存档单独暂存。
var main: Node
var gs: Node
var scratch := ""
var out := ""
var checks := 0
var visual := false
var movie := false
var timed := false
var highlights := false
var prefix := ""
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, why: String) -> bool:
	checks += 1
	if not ok:
		printerr("CHAPTER_DEMO_FAIL ",why)
		failed = true
	return ok


func _run() -> void:
	gs = root.get_node("GameState")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		if arg == "--timings":
			timed = true
		if arg == "--highlights":
			highlights = true
		if arg == "--movie":
			movie = true
	visual = not out.is_empty() and DisplayServer.get_name() != "headless"
	if visual:
		DirAccess.make_dir_recursive_absolute(out)
	scratch = "user://chapter_check_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.dir_exists_absolute(scratch) or DirAccess.make_dir_absolute(scratch) != OK:
		quit(1)
		return
	gs._save_dir = scratch
	var routes := ["ledger","rescue"] if "--ledger" in OS.get_cmdline_user_args() else ["rescue","ledger"]
	for route: String in routes:
		prefix = route + "_"
		main = load("res://world/main.tscn").instantiate()
		root.add_child(main)
		await _play(route)
		main.free()
		if failed or movie or timed:
			break
	for file: String in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(file))
	DirAccess.remove_absolute(scratch)
	if not failed:
		print("CHAPTER_DEMO_PASS checks=",checks," frames=",Engine.get_process_frames())
	root.get_node("BattleAudio").finish(1 if failed else 0)


func _shot(label: String, frames: int = 60) -> void:
	if timed and (label in ["00_title","01_chapter","02_gear","05_arts","06_battle"] or label.begins_with("08_turn")):
		var ms: Array[float] = []
		var n := 300 if label in ["01_chapter","06_battle"] else (120 if label == "00_title" else 45)
		var last := Time.get_ticks_usec()
		for i in n+1:
			await process_frame
			var now := Time.get_ticks_usec()
			if i > 0:
				ms.append((now-last)/1000.0)
			last = now
		var worst := ms.find(ms.max()) + 1
		var long_frames := ms.filter(func(t: float) -> bool: return t > 33.33).size()
		ms.sort()
		print("CHAPTER_TIMING %s window=%s fps=%.2f p99_ms=%.2f max_ms=%.2f worst_frame=%d over33=%d" % [label,root.size,1000.0*n/ms.reduce(func(a,b): return a+b,0.0),ms[ceili(0.99*n)-1],ms.back(),worst,long_frames])
	for frame in (frames if movie else 3):
		await process_frame
		if highlights and label not in ["00_title","journal","cue_coffin","cue_trace","cue_board","cue_end","cue_hidden","cue_guarantor","08_turn2","09_win","10_choice","11_end","step_coffin","end_book","cue_child","cue_compare","step_s01","step_s02","step_sides","cue_s01","step_guess","step_goose","cue_shavings","step_kitchen","step_child","cue_kitchen","cue_s02","cue_hoof","cue_lure","cue_pole","cue_debt","cue_plan","cue_cart_one","cue_cart_three","step_cart_two","cue_horses","cue_wall","cue_wet","step_hoof","cue_chase"]:
			continue
		if visual and frame == (frames/2 if movie else 2):
			if movie:
				await RenderingServer.frame_post_draw
			else:
				RenderingServer.force_draw(false)
			var screen := root.get_texture().get_image()
			check(screen.save_png(out.path_join(prefix+label+".png")) == OK, "write "+label)
			print("DEMO_FRAME ",prefix+label," ",screen.get_size())


func _press(control: Node, label: String) -> bool:
	for button: Button in control.find_children("*","Button",true,false):
		if label in button.text and button.is_visible_in_tree() and not button.disabled:
			button.pressed.emit()
			return true
	return check(false, "cannot press "+label)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _walk_inn() -> void:
	var inn: Node = main._current_scene
	var start: Vector2 = inn._feet
	# 只发键盘事件。录制时每步等长，实时计时模式允许回程跨过起点一帧。
	for code: Key in [KEY_D, KEY_A]:
		var target := start.x + 110.0 if code == KEY_D else start.x
		var stride := 0.0
		_key(code, true)
		for tick in 240:
			var last: Vector2 = inn._feet
			await process_frame
			stride = last.distance_to(inn._feet)
			if (inn._feet.x >= target if code == KEY_D else inn._feet.x <= target + 0.01):
				break
		_key(code, false)
		await process_frame
		if code == KEY_D:
			if not check(inn._feet.x >= target and is_equal_approx(inn._feet.y, start.y), "D walks right in inn"):
				return
		else:
			check(start.distance_to(inn._feet) <= maxf(0.01, stride), "A returns to start in inn")


func _tap(code: Key) -> void:
	_key(code,true)
	_key(code,false)


# 正常回归发真实快进键。实拍在每段关键动作上留一帧，录像完整播放。
func _settle() -> void:
	var room: Node = main._current_scene
	if gs.in_combat():
		return
	for step in 9:
		if not is_instance_valid(room) or room != main._current_scene or not (room._automatic or room._moving):
			return
		var page: String = room._page
		var tactic: String = room._pending
		if visual or movie:
			var label: String = "cue_"+(tactic if tactic != "" else page)
			var shot_at: float = room._duration*(0.49 if page in ["welcome","coffin","follow","door"] else 0.73)
			if page in ["pole", "wet", "wall", "debt"]:
				shot_at = room._duration * (0.38 if page == "debt" else 0.45)
			for frame in 400:
				if room._elapsed >= shot_at:
					break
				await process_frame
			await _shot(label, 3)
		if movie or (page == "tables" and prefix == "rescue_" and not visual):
			# 至少让一段证词自行播完，确认能自然归还调查权。
			for frame in 840:
				if not is_instance_valid(room) or room != main._current_scene or room._page != page or not (room._automatic or room._moving):
					break
				await process_frame
			if not check(not is_instance_valid(room) or room != main._current_scene or room._page != page or not (room._automatic or room._moving), "cinematic timeout "+page):
				return
		else:
			room._next_press = 0
			_tap(KEY_E if visual else KEY_F)
	check(false,"cinematic did not yield to player")


# 在可走区域用真实键盘事件接近目标，测试不能直接改脚底位置或指定焦点。
func _approach(scene: Node, index: int, id: String) -> void:
	var directions := [KEY_A]
	if id == "follow":
		directions = [KEY_DOWN,KEY_RIGHT]
	elif id == "wall":
		directions = [KEY_UP]
	elif id == "wet" or id == "cart_one":
		directions = [KEY_RIGHT]
	elif id == "umbrella":
		directions = [KEY_LEFT,KEY_DOWN]
	for direction: Key in directions:
		_key(direction,true)
		for tick in 200:
			await process_frame
			if id == "umbrella" and direction == KEY_LEFT and tick == 6:
				break
			if scene._nearest == index or (direction == KEY_DOWN and scene._feet.y >= 799):
				break
		_key(direction,false)
		await process_frame
	if not check(scene._nearest == index and scene._hint.visible and scene._actions[index].label in scene._hint.text,"walk up to "+id+" "+str(scene._feet)):
		return
	await _shot("near_"+id,38)
	scene._next_press = 0
	_tap(KEY_E)


func _path(ids: String) -> void:
	for id: String in ids.split(" "):
		if failed:
			return
		var scene: Node = main._current_scene
		var found := false
		for i: int in scene._actions.size():
			if scene._actions[i].id != id:
				continue
			scene._next_press = 0
			if scene._markers[i].visible:
				check(not scene._buttons[i].visible and scene._markers[i].text.is_empty() and scene._markers[i].tooltip_text.is_empty(),"no floating sign for "+id)
				if id in ["tables","egret","follow","coffin","wall","pole","wet","umbrella","cart_one"]:
					await _approach(scene,i,id)
				else:
					scene._markers[i].pressed.emit()
			elif scene._buttons[i].visible:
				scene._buttons[i].pressed.emit()
			else:
				continue
			found = true
			break
		if not check(found,gs.chapter.stage + " missing "+id):
			return
		if id in ["rope","whistle"]:
			check(scene._pending == id and not gs.in_combat(), "tactic staged "+id)
		if id in ["hidden","guarantor"]:
			check(gs.chapter.identity == id and scene._automatic and scene._moving, "sign "+id)
			check((scene._guest_end.y < 500) == (id == "hidden"), "Sang exits only when hidden")
		if id in ["tables","child","kitchen"]:
			check(id in gs.chapter.clues and scene._automatic, "one clue and no return prompt "+id)
		if id in ["egret","follow","s02","hoof"]:
			check(scene._automatic and scene._body.visible and scene._pause.visible and not scene._markers[0].visible, "read before exploring "+id)
			if id == "egret" and prefix == "rescue_" and not visual and not movie:
				_tap(KEY_C)
				for frame in 72:
					await process_frame
				var frozen: float = scene._elapsed
				await process_frame
				check(not gs.auto_read and not scene._moving and scene._elapsed == frozen and scene._body.visible, "manual reading keeps the clue open")
				_tap(KEY_C)
		if id == "child" and not visual and not movie:
			check(gs.save_slot("slot_1").ok, "save during child interview")
			_tap(KEY_F9)
			check(main._current_scene != scene and main._current_scene._page == id and gs.chapter.clues.count(id) == 1, "reload cue without repeating clue")
		await _settle()
		if failed:
			return
		if not gs.in_combat() and main._current_scene._field:
			check(not main._current_scene._body.visible and not main._current_scene._speaker.visible and main._current_scene._markers[0].visible, "no scroll while walking "+id)
		await _shot("step_"+id,78 if movie else 3)


func _play(route: String) -> void:
	var rescue := route == "rescue"
	await _shot("00_title",96)
	var started := Time.get_ticks_usec()
	if not _press(main._title_overlay,"章节选读"):
		return
	if not _press(main._title_overlay,"持碗" if rescue else "持印"):
		return
	if timed:
		print("CHAPTER_ENTRY cpu_ms=%.2f" % ((Time.get_ticks_usec()-started)/1000.0))
	if not check(gs.current_map == "posthouse" and gs.ferry_choice == route,"entry"):
		return
	var room: Node = main._current_scene
	var start: Vector2 = room._feet
	var clerk: Vector2 = room._guest
	check(gs.auto_read and room._automatic and not room._buttons[0].visible, "door plays without a choice")
	if timed:
		_tap(KEY_C)
	for frame in 120:
		if room._elapsed >= 0.24:
			break
		await process_frame
	await _shot("01_chapter",84)
	check(room._feet != start and room._guest != clerk, "hero and host move on entry")
	if not movie:
		if not timed:
			_tap(KEY_C)
		check(not gs.auto_read, "C pauses auto read")
		var stopped: float = room._elapsed
		_press(main._hud_bar,"侠客")
		await process_frame
		await process_frame
		check(room._elapsed == stopped and room._locked, "menu suspends cue")
		main._hero_panel.close()
		_tap(KEY_C)
		check(gs.auto_read, "resume auto read")
		_tap(KEY_E)
		check(gs.chapter.stage == "welcome" and room._automatic, "E advances one line")
	await _settle()
	if not check(gs.chapter.stage == "hall" and not room._moving, "entry yields at investigation"):
		return
	if not movie:
		_tap(KEY_SPACE)
		check(gs.chapter.stage == "hall" and gs.chapter.clues.is_empty(),"rapid confirm cannot pick a clue")
	check(room._field and room._markers[0].visible and not room._buttons[0].visible and not room._body.visible,"scene investigation without scroll")
	room._next_press = 0
	_tap(KEY_1)
	check(gs.chapter.stage == "hall","number keys cannot choose a clue")
	await _walk_inn()
	if failed:
		return
	_press(main._hud_bar,"侠客")
	await _shot("02_gear",100)
	var hero: Node = main._hero_panel
	hero._tabs[1].pressed.emit()
	await _shot("03_bag",74)
	hero._tabs[2].pressed.emit()
	var id := "ally_su" if rescue else "ally_lu"
	hero._invite_buttons[id].pressed.emit()
	check(id in gs.party, "companion recruited")
	await _shot("04_team",75)
	hero.close()
	_press(main._hud_bar,"武学")
	var arts: Node = main._arts_panel
	arts._art_buttons[2].pressed.emit()
	check(gs.equipped_arts[0] == "skill_guifan", "equip learned sword")
	await _shot("05_arts",120)
	arts.close()
	_press(main._hud_bar,"经脉")
	_press(main._party_modal,"曲池")
	check(gs.cultivation_points == 0 and gs.hero_sheet().posture == 9, "meridian preview")
	await _shot("05_meridians",98)
	_press(main._party_modal,"返还")
	check(gs.cultivation_points == 1 and gs.hero_sheet().posture == 4, "refund and refresh")
	_press(main._party_modal,"合卷")
	if not movie:
		_press(main._hud_bar,"存/读档")
		_press(main._save_modal,"保存")
		await _shot("05_save",35)
		var reader: Button = main._save_modal.find_child("read_slot_1",true,false)
		check(not reader.disabled,"manual slot ready")
		reader.pressed.emit()
		check(not main._save_modal.visible and id in gs.party and gs.current_map == "posthouse", "book reopens inn")
		await _settle()
	if not movie:
		await _path("sides s01 compare token s02")
		await _path("pole umbrella swallow" if rescue else "wet wall pole swallow")
		await _path("s03 hoof")
		await _path("lure saddle back" if rescue else "cart_one cart_two cart_three horses saddle back")
		if failed:
			return
		check(gs.equip_gear("item_saddle"),"saddle ready")
		check(gs.hero_sheet().move == 4, "paper swallow")
	await _path("tables child kitchen guess")
	if not movie:
		_press(main._hud_bar,"任务")
		await _shot("journal",4)
		check(main._hud_bar.reading(),"journal open")
		main._hud_bar.close_book()
	if not movie:
		await _path("goose guess")
		if not check(gs.chapter.stage == "guess","wrong table can be corrected"):
			return
	await _path("egret follow coffin")
	if failed:
		return
	check(gs.save_slot("chapter").ok,"save before choice")
	var snap: Dictionary = gs.chapter.duplicate(true)
	gs.reset_new_game()
	check(gs.load_slot("chapter").ok and gs.chapter == snap and gs.equipped_arts[0] == "skill_guifan" and id in gs.party, "load chapter, skills, ally")
	if failed:
		return
	var tactic := "rope" if rescue else "whistle"
	await _path(tactic)
	if not check(gs.in_combat() and main._current_scene.chapter_battle,"arena opened"):
		return
	var b: Node = main._current_scene
	check(b._get_unit("ally").sprite_role == id and b._skill_buttons.has("guifan") and not b._skill_buttons.has("boyu"),"selected party and moves")
	check(b._get_unit("mc_shen").hp == gs.hero_sheet().hp and b._bonuses.posture == 4,"hp and weapon applied")
	check(not gs.equip_art(0,"skill_boyu") and not gs.equip_gear("item_huilan") and not gs.save_slot("chapter").ok, "battle locked")
	if rescue:
		var rope: Dictionary = b._get_unit("rope_0")
		check(b._assist_at(rope,b._get_unit("ally").cell).is_empty() and b._assist_ready,"rope cannot spend companion assist")
	if not movie:
		# 在本来就会回档的失败局中摆好边界距离，执行真实出招与同伴判定。
		var hero_unit: Dictionary = b._get_unit("mc_shen")
		var helper: Dictionary = b._get_unit("ally")
		if rescue:
			var line: Dictionary = b._get_unit("rope_0")
			hero_unit.cell = Vector2i(5,3)
			helper.cell = Vector2i(5,4)
			# 无剑加成时正面拨雨只打掉 22 气血和 15 架势，吊索还在。
			gs.equipped_arts[0] = "skill_boyu"
			b._bonuses.posture = 0
			b._execute_skill_on(hero_unit,line,"boyu")
			check(line.hp == 1 and line.posture == 3 and line.alive and b._assist_ready,"no assist on damaged rope")
			gs.equipped_arts[0] = "skill_guifan"
			b._bonuses.posture = 4
		else:
			var captain: Dictionary = b._get_unit("enemy_bearer")
			hero_unit.cell = Vector2i(7,4)
			helper.cell = Vector2i(7,6)
			b._preview_cell(captain.cell)
			check("过江刀" not in b._hud_stats.text and b._assist_ready,"no river bonus in inn")
			helper.cell = Vector2i(7,5)
			b._preview_cell(captain.cell)
			check("过江刀" in b._hud_stats.text,"Lu previews at two tiles")
			b._execute_skill_on(hero_unit,captain,"attack")
			check(not b._assist_ready and captain.hp == 100,"Lu actually follows at two tiles")
		for tick in 14:
			if b._battle_over:
				break
			b._wait.pressed.emit()
		check(b._battle_over and b._btn_reload_auto.visible,"deliberate defeat")
		b._btn_reload_auto.pressed.emit()
		if not check(gs.chapter == snap and not gs.in_combat(), "tactical checkpoint"):
			return
		await _settle()
		await _path(tactic)
		b = main._current_scene
	await _shot("06_battle",100)
	for turn in 12:
		if b._battle_over:
			break
		var who: String = b._clock.active_unit_id
		if who == "mc_shen":
			if rescue and b._get_unit("rope_0").alive:
				b._on_grid_cell_clicked(Vector2i(6,4))
				b._skill_buttons.guifan.pressed.emit()
				b._preview_cell(Vector2i(6,3))
				await _shot("07_aim",68)
				b._on_grid_cell_clicked(Vector2i(6,3))
			elif rescue and b._get_unit("rope_1").alive:
				b._on_grid_cell_clicked(Vector2i(6,6))
				b._skill_buttons.koumen.pressed.emit()
				b._on_grid_cell_clicked(Vector2i(7,6))
			elif not rescue and b._get_unit("enemy_bearer").alive:
				b._on_grid_cell_clicked(Vector2i(7,4))
				b._skill_buttons.koumen.pressed.emit()
				b._preview_cell(Vector2i(8,4))
				await _shot("07_aim",64)
				b._on_grid_cell_clicked(Vector2i(8,4))
			else:
				b._wait.pressed.emit()
		else:
			b._wait.pressed.emit()
		await _shot("08_turn%d"%turn,34)
	for tick in 45:
		await process_frame
	if not check(b._battle_over and b._btn_return_town.visible, "battle won "+b._hud_log.text):
		return
	for frame: int in 150:
		if b._end_modal.visible:
			break
		await process_frame
	check(b._end_modal.visible and b._shown_pins == 3 and not b._telegraph_line.visible, "victory after final hammer without crossbow line")
	await _shot("09_win",78)
	b._btn_return_town.pressed.emit()
	await _settle()
	await _shot("10_choice",116)
	if not check(gs.chapter.stage == "sign" and gs.chapter.identity == "", "fast forward stops before signature"):
		return
	await _path("hidden" if rescue else "guarantor")
	if failed:
		return
	check(gs.chapter.finished and "item_seal2" in gs.inventory and "skill_zheyan" in gs.learned_skills and gs.hero_sheet().move == 4, "ending and lightness")
	check(gs.save_slot("chapter").ok and gs.load_slot("chapter").ok, "end save")
	await _shot("11_end",90)
	if not movie:
		_tap(KEY_J)
		await _shot("end_book",4)
		var record: String = root.get_node("DataLoader").first_chapter[gs.chapter.identity].record
		var mystery: String = root.get_node("DataLoader").first_chapter["end_"+gs.chapter.route].record
		var found := false
		var found_mystery := false
		for entry in main._hud_bar._lines.get_children():
			if entry is Label and entry.text == mystery:
				found_mystery = true
			if entry is Label and entry.text == record:
				found = true
		check(found and found_mystery and main._hud_bar.reading(), "signature and mystery visible in journal after reload")
		_tap(KEY_J)
