extends SceneTree
## --fixed-fps 60 --script ../tests/luoyang_journey.gd，实景可另传 -- /绝对输出目录 或 -- --out=目录。
## 以选章和既有武当判定准备前情。由舆图点击进入第三章，随后只用按键和点击推进。
var main: Node
var gs: Node
var bank: Control
var out := ""
var scratch := ""
var route := ""
var checks := 0
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, key: String) -> bool:
	checks += 1
	if not ok:
		failed = true
		printerr("LUOYANG_JOURNEY_FAIL ",route," frame=",Engine.get_process_frames()," ",key)
	return ok


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _tap(code: Key) -> void:
	for down: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _click(control: Control, point: Vector2) -> void:
	var pos := control.get_global_transform_with_canvas()*point
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = pos
		event.global_position = pos
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event,true)


func _shot(label: String) -> void:
	if out.is_empty():
		return
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	_check(image!=null and not image.is_empty() and image.save_png(out.path_join(route+"_"+label+".png"))==OK,label)


func _at(expected: String) -> bool:
	return _check(bank.line==expected,"want "+expected+", got "+bank.line)


func _next(expected: String, click := false) -> bool:
	if click:
		_click(bank._scene,Vector2(1483,1008))
	else:
		_tap(KEY_E)
	await _frames(3)
	return _at(expected)


func _visit(expected: String, click: bool) -> bool:
	if click:
		_click(bank._scene,bank._site()-Vector2(0,100))
	else:
		_tap(KEY_E)
	for i: int in 280:
		await process_frame
		if not bank.pending:
			break
	await _frames(3)
	return _check(not bank.pending and bank.speaking() and not main._hud_bar.visible,"approach "+expected) and _at(expected)


func _free(stage: String) -> bool:
	return _check(gs.current_map=="luoyang" and gs.luoyang.stage==stage and not bank.speaking()
			and main._hud_bar.visible and gs._valid_snapshot(gs.serialize_state()),"free "+stage)


func _reload(stage: String) -> bool:
	if not _free(stage):
		return false
	var snapshot: Dictionary = gs.luoyang.duplicate(true)
	var before := bank.get_instance_id()
	_tap(KEY_F5)
	await _frames(3)
	if not _check(FileAccess.file_exists(scratch.path_join("slot_1.json")),"save "+stage):
		return false
	_tap(KEY_F9)
	await _frames(6)
	bank = main._current_scene
	return _check(bank.get_instance_id()!=before and gs.luoyang==snapshot,"load "+stage) and _free(stage)


func _arrive(ledger: bool) -> bool:
	route = "ledger" if ledger else "rescue"
	gs.reset_new_game()
	gs.auto_read = false
	if is_instance_valid(main):
		main.free()
	main = load("res://world/main.tscn").instantiate()
	root.add_child(main)
	await _frames(6)
	main._start_at(7 if ledger else 6)
	await _frames(6)
	if not _check(gs.current_map=="wudang" and gs.ferry_choice==route,"chapter select"):
		return false
	_check(not gs.enter_luoyang(),"bank closed before judgement")
	for i: int in 10:
		if not main._current_scene.speaking():
			break
		_tap(KEY_E)
		await _frames(2)
	if not _check(gs.wudang.stage=="court","Wudang arrival"):
		return false
	var path := "sleeve oil rope 2 5 "+("chased conceal return_sword close" if ledger else "held publish east west close")
	for key: String in path.split(" "):
		if key in ["held","chased"]:
			gs.tower_active = true
		if not _check(gs.wudang_step(key),"prior event "+key):
			return false
	_tap(KEY_G)
	await _frames(4)
	if not _check(main._current_scene==main._atlas and main._atlas._signs.size()>7,"atlas"):
		return false
	var sign: Button = main._atlas._signs[7]
	if not _check(sign.is_visible_in_tree() and not sign.disabled and "洛阳" in sign.text,"Luoyang open"):
		return false
	_shot("00_atlas")
	_click(sign,sign.size*0.5)
	await _frames(20)
	if not _check(gs.current_map=="luoyang" and gs.luoyang.stage=="queue","bank entrance"):
		return false
	bank = main._current_scene
	_shot("01_arrival")
	_check(_at(route) and not main._hud_bar.visible,"first line")
	_check(not gs.luoyang_step("won") and not gs.luoyang_step("print","keep"),"cannot jump or award early")
	await _next("ask")
	await _next("")
	return _free("queue")


func _call(ledger: bool) -> bool:
	_shot("02_queue")
	if not await _visit("board",not ledger):
		return false
	await _next("hesitate")
	_tap(KEY_C)
	_tap(KEY_F)
	_tap(KEY_G)
	await _frames(142)
	if not _check(gs.auto_read and _at("hesitate") and gs.current_map=="luoyang","stop at surname"):
		return false
	_shot("03_name")
	_tap(KEY_C)
	await _next("name",ledger)
	await _next("answer")
	await _frames(20)
	_shot("04_response")
	for id: String in ["who","father","open",""]:
		if not await _next(id):
			return false
	if not await _reload("print"):
		return false
	_tap(KEY_G)
	await _frames(4)
	_check(main._current_scene==main._atlas and bank.locked,"map while waiting")
	_tap(KEY_ESCAPE)
	await _frames(4)
	if not _check(not bank.locked and main._current_scene==bank,"restore bank"):
		return false
	if not await _visit("print",ledger):
		return false
	_tap(KEY_F)
	await _frames(54)
	_check(_at("print"),"manual press only")
	_shot("05_overlap")
	await _next("wood",not ledger)
	_tap(KEY_E)
	await _frames(24)
	_check(_at("wood"),"stamp makes contact before continuing")
	_shot("06_press")
	await _frames(62)
	_shot("07_identical")
	for id: String in ["doubt","stranger","rip","fire",""]:
		if not await _next(id):
			return false
		if id=="rip":
			await _frames(30)
			_shot("08_rip")
	return await _reload("alarm")


func _rescue(ledger: bool) -> bool:
	if not await _visit("shoulder",true):
		return false
	_tap(KEY_F)
	if not _at("shoulder"):
		return false
	await _next("help")
	await _frames(40)
	_shot("09_beam")
	await _next("")
	if not _check(bank.fire!=null and bank.speaking() and not gs.in_combat(),"simple rescue"):
		return false
	var vault: RefCounted = bank.fire
	_tap(KEY_G)
	_tap(KEY_F9)
	_tap(KEY_F)
	await _frames(3)
	if not _check(main._current_scene==bank and vault.saved.is_empty() and not vault.busy(),"rescue owns input"):
		return false
	_shot("10_vault")
	var order := [3,2,1,0] if ledger else [0,1,2,3]
	for index: int in 4:
		var id: int = order[index]
		if index==0:
			_click(bank._scene,vault.PLACES[id]-Vector2(0,67))
		elif index==1:
			_click(bank._scene,vault._slot(id).get_center())
		elif index==2:
			_tap(KEY_2 if ledger else KEY_3)
		else:
			_tap(KEY_E)
		if not _check(vault.busy() and vault.choice==id,"rescue "+str(id)):
			return false
		_tap(KEY_TAB)
		_tap(KEY_E)
		await _frames(31)
		if index==0:
			_shot("11_water")
		_check(vault.saved.size()==index and vault.choice==id,"no second action in transit")
		for frame: int in 190:
			if not vault.busy():
				break
			await process_frame
		if not _check(vault.saved==order.slice(0,index+1),"delivery order"):
			return false
		if index < 3:
			_click(bank._scene,vault.PLACES[id])
			_check(not vault.busy() and gs.luoyang.stage=="alarm","no duplicate")
			if index==1:
				_shot("12_delivery")
	await _frames(5)
	_check(bank.fire==null and not bank._ember.playing and gs.luoyang.ledger=="","fire cleaned up")
	return await _reload("won")


func _verdict(ledger: bool) -> bool:
	var result := "release" if ledger else "keep"
	if not await _visit("choose",ledger):
		return false
	await _next("")
	_tap(KEY_1)
	_tap(KEY_F)
	await _frames(20)
	_tap(KEY_E)
	if not _check(bank.decision and gs.luoyang.stage=="won" and gs.luoyang.ledger=="","no automatic decision"):
		return false
	_shot("13_choice")
	if ledger:
		_click(bank._scene,bank._option(1).get_center())
	else:
		_tap(KEY_LEFT)
		_tap(KEY_E)
	await _frames(55)
	if not _check(_at(result) and gs.luoyang.ledger==result,"record ledger once"):
		return false
	_shot("14_"+result)
	await _next("")
	if not await _reload("testimony"):
		return false
	if not await _visit("after",not ledger):
		return false
	for id: String in ["teacher","letter","admit","where","hand","which","right","close"]:
		if not await _next(id):
			return false
	await _frames(19)
	_shot("15_wrist")
	await _frames(66)
	_shot("16_gate")
	await _next("")
	if not await _reload("end"):
		return false
	_shot("17_return")
	var prior: Dictionary = gs.luoyang.duplicate(true)
	if not await _visit(result,ledger):
		return false
	await _next("")
	return _check(gs.luoyang==prior and not gs.luoyang_step("testimony",result),"revisit does not repeat judgement") and _free("end")


func _run() -> void:
	gs = root.get_node("GameState")
	for arg: String in OS.get_cmdline_user_args():
		if DisplayServer.get_name()!="headless" and (arg.begins_with("--out=") or arg.is_absolute_path()):
			out = arg.trim_prefix("--out=")
			if not _check(out.is_absolute_path() and DirAccess.make_dir_recursive_absolute(out)==OK,"output directory"):
				root.get_node("BattleAudio").finish(1)
				return
	scratch = "user://luoyang_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	var previous: String = gs._save_dir
	var auto: bool = gs.auto_read
	if _check(DirAccess.make_dir_absolute(scratch)==OK,"isolated saves"):
		gs._save_dir = scratch
		for ledger: bool in [false,true]:
			if not await _arrive(ledger) or not await _call(ledger) or not await _rescue(ledger) or not await _verdict(ledger):
				failed = true
				break
		if is_instance_valid(main):
			main.free()
		gs._save_dir = previous
		gs.auto_read = auto
		for item: String in DirAccess.get_files_at(scratch):
			DirAccess.remove_absolute(scratch.path_join(item))
		_check(DirAccess.remove_absolute(scratch)==OK,"clean saves")
	if not failed:
		print("LUOYANG_JOURNEY_PASS checks=",checks," frames=",Engine.get_process_frames())
	root.get_node("BattleAudio").finish(1 if failed else 0)
