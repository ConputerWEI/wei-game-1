extends SceneTree
## --fixed-fps 60 --quit-after 3000。实景取图加 --disable-render-loop 和 -- --out=绝对目录。
## 帧时单独使用 --resolution 2560x1440 --disable-vsync --max-fps 120 --script ... -- --frame-times。
const Road := preload("res://world/road_walk.gd")
const Case := preload("res://systems/wudang_case.gd")
var gs: Node
var main: Node
var atlas: Control
var out := ""
var checks := 0
var failed := false
var climbs := 0
var folds := 0
var bank_visits := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failed = true
		printerr("ROAD_WALK_FAIL frame=",Engine.get_process_frames()," ",label)
	return ok


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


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


func _walk(code: Key, frames: int) -> void:
	_key(code,true)
	await _frames(frames)
	_key(code,false)
	await _frames(2)


func _click(at: Vector2) -> void:
	var xy: Vector2 = atlas._sheet.get_global_transform_with_canvas()*at
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = xy
		event.global_position = xy
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event,true)


func _shot(label: String) -> void:
	if out.is_empty():
		return
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	_check(image != null and not image.is_empty() and image.save_png(out.path_join(label+".png")) == OK,
			"capture "+label)


func _arrive(id: int) -> bool:
	for frame: int in 540:
		if atlas._walk.route.is_empty():
			break
		await process_frame
	await _frames(2)
	return _check(atlas._near == id and atlas._walk.feet.distance_to(Road.stop(id)) < 2
			and not atlas._walk.moving and atlas._walk.route.is_empty(),"reach "+str(id))


func _branches() -> void:
	# 留灯祠的四条路必须能按直觉选中，不能卡在桥拱或台阶的短弯上。
	var road := Road.new()
	var directions := [Vector2.DOWN,Vector2.RIGHT,Vector2.UP,Vector2.LEFT]
	for target: int in directions.size():
		road.reset(4)
		for step: int in 250:
			road.advance(directions[target],1.0/60)
		_check(road.feet.is_equal_approx(Road.stop(target)),"shrine fork "+str(target))
	road.reset(3)
	for step: int in 340:
		road.advance(Vector2.UP,1.0/60)
	_check(road.feet.is_equal_approx(Road.stop(5)),"from reeds up to bell")
	road.reset(2,true)
	for step: int in 180:
		road.advance(Vector2(-1,-1).normalized(),1.0/60)
	_check(road.feet.is_equal_approx(Road.stop(6)),"northwest up the pass from the posthouse")
	for step: int in 180:
		road.advance(Vector2.RIGHT,1.0/60)
	_check(road.feet.is_equal_approx(Road.stop(2)),"reverse at the mountain gate and descend")
	road.reset(2)
	_check(not road.walk_to(Road.stop(6)),"loading an earlier save removes the mountain trail")
	road.reset(1,true,false,true)
	for step: int in 220:
		road.advance(Vector2.RIGHT,1.0/60)
	_check(road.feet.is_equal_approx(Road.stop(7)),"right from the ferry follows the bend to Luoyang")
	road.reset(7,true,true,true)
	_check(road.walk_to(Road.stop(1)),"return by water")
	for step: int in 220:
		road.advance(Vector2.ZERO,1.0/60)
	_check(road.feet.is_equal_approx(Road.stop(1)),"disembark at the ferry")
	road.reset(1,true)
	_check(not road.walk_to(Road.stop(7)),"loading an earlier save removes the river")


func _journey() -> void:
	main._start_at(0)
	_tap(KEY_F)
	await _frames(5)
	var town: Node = main._current_scene
	var gate: Vector3 = town.player_body.position
	_tap(KEY_G)
	await _frames(3)
	if not _check(gs.current_map == "world_map_mini","G opens roads"):
		return
	atlas = main._current_scene
	var start: Vector2 = atlas._walk.feet
	_check(atlas._near == 0 and atlas._sites.size() == 3 and atlas._sites[1].disabled
			and atlas._sites[2].disabled,"start at town with two locked destinations")
	_shot("01_start")
	_click(Road.stop(6))
	_check(not atlas._signs[6].visible and atlas._walk.route.is_empty(),"no mountain shortcut before the case")
	await _walk(KEY_D,25)
	var midway: Vector2 = atlas._walk.feet
	_check(midway.x > start.x+45 and midway.y < start.y and town.player_body.position == gate,
			"D follows the rising trail without moving the town")
	await _walk(KEY_LEFT,9)
	_check(atlas._walk.feet.x < midway.x-10,"left arrow reverses on same path")
	_click(Road.stop(4))
	if not (await _arrive(4)):
		return
	_tap(KEY_E)
	_check(not atlas._events.active() and not atlas._notice.is_empty(),"shrine explains the missing errand")
	_shot("02_locked")
	_click(atlas._signs[3].get_rect().get_center())
	await _frames(30)
	_check(atlas._walk.moving and atlas._walk.feet.x < Road.stop(4).x
			and atlas._walk.feet.x > Road.stop(3).x and not atlas._events.active(),"reed marker walks, never teleports")
	await _walk(KEY_RIGHT,4)
	_check(atlas._walk.route.is_empty() and not atlas._walk.moving and not atlas._waymarks.visible,
			"manual input interrupts route and erases waymarks")
	_click(Vector2(172,512)*Road.SCALE) # 直接点芦花汀的茅屋也能沿路抵达。
	if not (await _arrive(3)):
		return
	_shot("03_reed")
	_tap(KEY_E)
	if not _check(atlas._events.active(),"E examines the reeds"):
		return
	var at: Vector2 = atlas._walk.feet
	await _walk(KEY_W,9)
	atlas._back.pressed.emit()
	_check(main._current_scene == atlas and atlas._events.active() and atlas._walk.feet == at,
			"event owns walking and fold")
	_shot("04_event")
	_tap(KEY_ESCAPE)
	await _frames(4)
	if not _check(main._current_scene == atlas and not atlas._events.active(),"first Esc closes only event"):
		return
	_tap(KEY_G)
	if not _check(main._current_scene == town and town.player_body.position == gate,"second G restores field"):
		return
	for event_id: String in ["e01_letter_pickup","e02_inn_delivery","e04_ambush_jade"]:
		_check(gs.submit_scene_event(event_id).ok,event_id)
	gs.party.assign(["mc_shen","ally_su","ally_lu"])
	_tap(KEY_G)
	await _frames(4)
	_check(not atlas._sites[1].disabled and atlas._sites[2].disabled and atlas._suggested == 1,"ferry objective")
	_click(Road.stop(1))
	var trail: PackedVector2Array = atlas._dots.duplicate()
	await _frames(93)
	_check(atlas._waymarks.visible and atlas._first_dot > 0 and atlas._dots == trail,
			"waymarks stay fixed to the ground as the party passes")
	var hero: Vector2 = atlas._walk.feet
	var first: Vector2 = atlas._walk.follower(1)
	var last: Vector2 = atlas._walk.follower(2)
	_check(hero.x > first.x and first.x > last.x and hero.distance_to(last) > 64,"party trails along eastern fork")
	_shot("05_party")
	if not (await _arrive(1)):
		return
	_check(not atlas._waymarks.visible,"waymarks clear on arrival")
	_shot("06_ferry")
	_tap(KEY_E)
	await _frames(4)
	_check(gs.current_map == "qixi_bamboo" and not atlas.visible,"E enters unlocked ferry")


func _mountain() -> void:
	# 读档可先派发镇子状态，下一帧才换掉原来的 Control。
	main._place_title.visit(main._atlas,"qixi_town",0.0,false)
	_check(not main._place_title.visible,"stale town event never reads player_body from a Control")
	# 单独检查地图发出的请求，避免实际切场替代对重复触发和原地收图的验证。
	main.free()
	main = load("res://world/world_map_mini.tscn").instantiate()
	atlas = main
	gs.reset_new_game()
	if not _check(gs.enter_posthouse("ledger"),"set up the posthouse"):
		return
	var path := "enter sit hall tables hall child hall kitchen hall guess egret follow coffin plan whistle won hidden board trace finish"
	for action: String in path.split(" "):
		if not _check(gs.chapter_action(action),"posthouse "+action):
			return
	gs.current_map = "world_map_mini"
	gs.party.assign(["mc_shen","ally_su","ally_lu"])
	root.add_child(atlas)
	atlas.wudang_requested.connect(func() -> void: climbs += 1)
	atlas.return_requested.connect(func() -> void: folds += 1)
	root.get_node("EventBus").scene_change_requested.connect(func(map: String, _spawn: String) -> void:
		if map == "luoyang":
			bank_visits += 1
	)
	atlas.unfold("posthouse","main")
	await _frames(3)
	var signpost: Button = atlas._signs[6]
	if not _check(signpost.visible and "武当山" in signpost.text and atlas._suggested == 6
			and not gs.road_memories.has("bell"),"case alone unlocks Wudang"):
		return
	_click(Vector2(747,130)*Road.SCALE)
	await _frames(46)
	_check(atlas._walk.moving and atlas._walk.feet.x < Road.stop(8).x and climbs == 0,
			"clicking the mountain gate takes the trail past the bridge")
	_shot("07_wudang_road")
	if not (await _arrive(6)):
		return
	_shot("08_wudang_gate")
	_tap(KEY_E)
	_check(climbs == 1 and folds == 0 and not atlas._events.active(),"E requests Wudang once")
	atlas.unfold("qixi_town","main")
	_click(signpost.get_rect().get_center())
	_check(climbs == 2 and atlas._near == 0,"title is an instant shortcut")
	atlas.unfold("wudang","main")
	_check(atlas._near == 6 and atlas._walk.feet.is_equal_approx(Road.stop(6)),"Wudang origin")
	_tap(KEY_E)
	_check(folds == 1 and climbs == 2,"fold back to Wudang without re-entering")
	await _back_mountain()


func _back_mountain() -> void:
	# 同一张舆图切换两种章末进度，核对尚未听完嘱托、归剑、亮账三种路网。
	var bridge := Vector2(559,221)*Road.SCALE
	_click(bridge)
	_check(atlas._walk.route.is_empty(),"reaching Wudang does not open the old trail")
	var before := Case.fresh()
	for action: String in "arrive sleeve oil rope 2 5 held".split(" "):
		before = Case.step(before,action)
	gs.wudang = Case.step(Case.step(before,"conceal"),"return_sword")
	atlas.unfold("wudang","main")
	_click(Road.stop(7))
	_check(not atlas._signs[7].visible and atlas._walk.route.is_empty() and not gs.enter_luoyang(),
		"Luoyang remains closed before the promise")
	_click(bridge)
	_check(gs.wudang.get("stage") == "ending" and atlas._walk.route.is_empty(),"wait for the lamp promise")
	gs.wudang = Case.step(gs.wudang,"close")
	atlas.unfold("wudang","main")
	await _frames(2)
	_check("一高一低" in atlas._goal.text and atlas._suggested == 7 and atlas._walk.walk_to(Road.stop(7)),
		"the two lamps identify the shortcut and Luoyang opens")
	_check(atlas._walk.route.has(Road.stop(8)) and atlas._walk.route.has(Road.stop(1)),
		"route to Luoyang descends past bridge and ferry")
	atlas._walk.cancel()
	_shot("09_wudang_lanterns")
	await _walk(KEY_A,145)
	_check(atlas._walk.feet.is_equal_approx(Road.stop(5)),"walk west from Wudang to the bell")
	_click(bridge)
	if not _check(not atlas._walk.route.is_empty() and atlas._walk.route[-1].distance_to(bridge) < 1,
			"click a plank to walk the bridge in reverse"):
		return
	atlas.unfold("wudang","main")
	_click(atlas._signs[5].get_rect().get_center())
	if not (await _arrive(5)):
		return
	var short_walk: float = atlas._walk.distance
	_check(short_walk < 500,"bell marker takes the short trail")
	gs.wudang = before
	for action: String in ["publish","east","west","close"]:
		gs.wudang = Case.step(gs.wudang,action)
	atlas.unfold("wudang","main")
	await _frames(2)
	_check(gs.wudang.get("stage") == "end" and "后山已封" in atlas._goal.text,"public verdict seals the pass")
	_shot("10_wudang_sealed")
	_click(bridge)
	await _walk(KEY_A,12)
	_check(atlas._walk.feet.is_equal_approx(Road.stop(6)) and atlas._walk.route.is_empty(),
			"no stale shortcut after loading the other verdict")
	_click(atlas._signs[5].get_rect().get_center())
	_check(atlas._walk.route.has(Road.stop(8)),"the normal road still passes the posthouse bridge")
	if await _arrive(5):
		_check(atlas._walk.distance > short_walk*3,"bell remains accessible by the longer road")
	await _bank()


func _bank() -> void:
	atlas.unfold("qixi_bamboo","main")
	await _frames(2)
	var signpost: Button = atlas._signs[7]
	_check(signpost.visible and not signpost.disabled and "第三章" in signpost.text
			and atlas._suggested == 7 and "洛阳" in atlas._goal.text, "new eastern objective after public verdict")
	_click(Vector2(1520,264)*Road.SCALE)
	await _frames(86)
	_check(atlas._walk.afloat(atlas._walk.feet) and atlas._walk.moving and bank_visits == 0,
			"clicking the bank boards a boat without teleporting")
	_shot("11_east_boat")
	if not (await _arrive(7)):
		return
	_check(not atlas._walk.afloat(atlas._walk.feet), "land at Luoyang quay")
	_shot("12_luoyang")
	_tap(KEY_E)
	_check(bank_visits == 1 and gs.luoyang.get("stage") == "queue", "first visit starts at the queue")
	gs.current_map = "luoyang"
	var guide := load("res://ui/quest_guide.gd")
	_check("念号" in guide.entries()[0].goal, "guide follows the queue")
	_check(gs.luoyang_step("print") and "手印" in guide.entries()[0].goal, "guide advances to the ledger")
	gs.current_map = "world_map_mini"
	atlas.unfold("qixi_town","main")
	_click(signpost.get_rect().get_center())
	_check(bank_visits == 2 and gs.luoyang.get("stage") == "print" and atlas._near == 0,
			"the title goes straight to the saved stage")
	atlas.unfold("luoyang","main")
	_check(atlas._near == 7 and atlas._walk.feet.is_equal_approx(Road.stop(7)), "Luoyang origin")
	_tap(KEY_E)
	_check(folds == 2 and bank_visits == 2, "fold to the bank without a second entry")
	gs.luoyang.clear()
	gs.wudang = Case.fresh()
	atlas.unfold("wudang","main")
	_check(not signpost.visible and atlas._suggested == 6 and not atlas._walk.walk_to(Road.stop(7)),
			"old progress clears both river and shortcut")


# 只统计打开舆图后三人实际赶路的帧，不掺入原地停步、截图或首次加载。
func _measure_travel() -> void:
	main._start_at(0)
	_tap(KEY_F)
	await _frames(10)
	for id: String in ["e01_letter_pickup","e02_inn_delivery","e04_ambush_jade"]:
		if not _check(gs.submit_scene_event(id).ok,id):
			return
	gs.party.assign(["mc_shen","ally_su","ally_lu"])
	_tap(KEY_G)
	await _frames(4)
	atlas = main._current_scene
	var samples := PackedInt64Array()
	var stalls: Array[String] = []
	var over := 0
	var total := 0
	for dest: int in [1,3,5,0]:
		_click(Road.stop(dest))
		var last := Time.get_ticks_usec()
		while not atlas._walk.route.is_empty() and total < 35000000:
			await process_frame
			var now := Time.get_ticks_usec()
			var elapsed := now-last
			samples.append(elapsed)
			total += elapsed
			if elapsed > 16667:
				over += 1
			if elapsed > 33333:
				stalls.append("site=%d sample=%d feet=%s dt=%.2f" % [
					dest,samples.size(),atlas._walk.feet.round(),elapsed/1000.0])
			last = now
		if not _check(atlas._walk.feet.distance_to(Road.stop(dest)) < 2.0,"travel "+str(dest)):
			return
		await _frames(4)
	if not _check(samples.size()>100,"insufficient movement"):
		return
	samples.sort()
	for stall: String in stalls:
		print("ROAD_STALL ",stall)
	print("ROAD_TIMING size=%s frames=%d fps=%.1f p99=%.2f worst=%.2f over16=%d" % [
		root.size, samples.size(), samples.size()*1000000.0/total,
		samples[ceili(0.99*samples.size())-1]/1000.0, samples[-1]/1000.0, over])


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			out = arg.trim_prefix("--out=")
			if not _check(out.is_absolute_path() and DirAccess.make_dir_recursive_absolute(out) == OK,"capture path"):
				root.get_node("BattleAudio").finish(1)
				return
	gs = root.get_node("GameState")
	_branches()
	var scratch := "user://roads_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	if not _check(DirAccess.make_dir_absolute(scratch) == OK,"isolated saves"):
		root.get_node("BattleAudio").finish(1)
		return
	var previous: String = gs._save_dir
	gs._save_dir = scratch
	gs.reset_new_game()
	main = load("res://world/main.tscn").instantiate()
	root.add_child(main)
	await _frames(3)
	if "--frame-times" in OS.get_cmdline_user_args():
		if _check(out.is_empty() and DisplayServer.get_name() != "headless"
				and "--fixed-fps" not in OS.get_cmdline_args() and "--disable-render-loop" not in OS.get_cmdline_args(),
				"frame times require a real window with no capture or fixed step"):
			await _measure_travel()
	else:
		await _journey()
		if not failed:
			await _mountain()
	main.free()
	gs.reset_new_game()
	gs._save_dir = previous
	for file: String in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(file))
	_check(DirAccess.remove_absolute(scratch) == OK,"clean temporary saves")
	if not failed:
		print("ROAD_WALK_PASS checks=",checks)
	root.get_node("BattleAudio").finish(1 if failed else 0)
