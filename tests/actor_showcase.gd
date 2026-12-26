extends SceneTree
## 在仓库根目录运行，先同步数据并让 Godot 导入 game。
## godot --path game --fixed-fps 60 --write-movie "$PWD/showcase.avi" --script "$PWD/tests/actor_showcase.gd" -- --out="$PWD/builds/review/actors"
## 不传 --out 时只走流程。截帧可用 --disable-render-loop 配合 -- --stills --out=绝对目录。
## 录制用固定时间步长，不能用来测性能。

const FPS := 60
const DOCK_FRAME := 2240
const LINE_FRAMES := 82
const FERRY_LINES := [
	["e05_children","npc_qin"], ["e05_paper","npc_qin"], ["e05_ferry_intro","npc_qin"],
	["e05_bind","ally_su"], ["e05_su","ally_su"], ["e05_su","ally_su"],
	["e05_lu","ally_lu"], ["e05_lu","ally_lu"], ["e05_ajiu","npc_ajiu"], ["e05_ajiu","npc_ajiu"],
	["e05_answer","ally_su"], ["e05_answer","ally_su"], ["e05_arrow",""], ["e05_oar","npc_qin"]
]
const STATION_LINES := [
	"e04_door","e04_shout","e04_second","e04_bind","e04_grin",
	"e04_ambush_jade","e04_ambush_jade","e04_ambush_jade","e04_escort","e04_escort","e04_escort"
]
const STATION_FRAMES := [1510,1556,1615,1668,1728,1783,1860,1934,1997,2054,2112,2170]
const DEPART_FRAME := 3514
const BATTLE_FRAME := 3660
const FRAMES := 4920
const SHOTS := {
	48: "01_gate", 122: "02_ajiu", 196: "18_ajiu_reply", 278: "03_right", 303: "04_stride",
	345: "05_up", 375: "06_down", 395: "07_left", 420: "08_turn",
	460: "09_inn", 497: "10_letter", 625: "11_tao", 724: "12_shen",
	980: "28_bowl", 1090: "29_fold", 1296: "30_warn", 1846: "31_chen",
	1580: "37_shout", 1635: "38_hook", 1708: "39_bind", 2150: "40_escort",
	2623: "19_su_1", 2705: "20_su_2", 2787: "21_lu_1", 2869: "22_lu_2",
	2951: "24_ajiu_1", 3033: "25_ajiu_2", 3115: "23_answer",
	3235: "41_flying_arrow", 3279: "26_arrow", 3361: "27_oar", 3450: "32_choice",
	3557: "42_board", 3615: "43_depart",
	3674: "13_battle", 3865: "14_hit", 3984: "15_strike", 3995: "16_break",
	4056: "17_result", 4320: "33_home", 4615: "34_end",
	4740: "35_posthouse", 4860: "36_ledger"
}

var _out := ""
var _move := ""
var _main: Node
var _probe: Node
var _scratch := ""


func _initialize() -> void:
	_record.call_deferred()


func _record() -> void:
	if DisplayServer.get_name() == "headless":
		_finish("requires a window")
		return
	if root.get_node("DataLoader").data_source != "generated_json":
		_finish("sync the dialogue data with tools/sync_data.py")
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
			if not _out.is_absolute_path() or DirAccess.make_dir_recursive_absolute(_out) != OK:
				_finish("--out requires a writable absolute directory")
				return
	# 选船经过与玩家相同的自动保存；使用单独的临时目录，绝不读写玩家槽位。
	var path := "user://reel_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.dir_exists_absolute(path) or DirAccess.make_dir_absolute(path) != OK:
		_finish("no isolated directory")
		return
	_scratch = path
	var state := root.get_node("GameState")
	state._save_dir = _scratch
	state.auto_read = false
	_main = load("res://world/main.tscn").instantiate()
	root.add_child(_main)
	for button: Button in _main._title_overlay.find_children("*", "Button", true, false):
		if button.text == "踏入青溪镇":
			button.pressed.emit()
			break
	preload("night_opening.gd").skip(_main)
	# 进入街景后锁掉手动快存、快读，对话和移动由下方时间线驱动。
	_main.set_process_unhandled_input(false)
	if _main._title_overlay.visible or _main._intro.visible:
		_finish("could not enter town")
		return
	# 复用探针的战棋指令，选船、回镇、远行均走正式按钮。不要加入场景树，以免启动计时测试。
	_probe = load("res://world/perf_probe.gd").new()
	_probe._main = _main
	var stills := "--stills" in OS.get_cmdline_user_args()
	for frame: int in range(FRAMES):
		await process_frame
		if not _step(frame):
			_finish("cue failed at frame %d" % frame)
			return
		if not _out.is_empty() and SHOTS.has(frame):
			if stills:
				RenderingServer.force_draw(false)
			else:
				await RenderingServer.frame_post_draw
			var shot := _out.path_join("%s.png" % SHOTS[frame])
			var image := root.get_texture().get_image()
			if image == null or image.is_empty() or image.save_png(shot) != OK:
				_finish("capture failed at frame %d" % frame)
				return
			print("ACTOR_CAPTURE frame=%d size=%s file=%s" % [frame, image.get_size(), SHOTS[frame]])
	_finish("")


func _press(panel: Node, label: String) -> bool:
	for b: Button in panel.find_children("*","Button",true,false):
		if label in b.text and b.is_visible_in_tree() and not b.disabled:
			b.pressed.emit()
			return true
	return false


func _tap_e() -> void:
	for down: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = KEY_E
		event.physical_keycode = KEY_E
		event.pressed = down
		root.push_input(event,true)


func _step(frame: int) -> bool:
	var scene: Node = _main._current_scene
	var state := root.get_node("GameState")
	if frame < 1370:
		return _town(frame)
	if frame in STATION_FRAMES:
		return _station(scene, state, STATION_FRAMES.find(frame))
	if frame >= DOCK_FRAME and frame <= DOCK_FRAME + FERRY_LINES.size()*LINE_FRAMES:
		if frame == DOCK_FRAME:
			return (_press(scene._dock_ui, "与秦婆交谈") and _main._dlg_choices.is_empty()
				and _main._dlg_lines.size() == FERRY_LINES.size())
		if (frame - DOCK_FRAME) % LINE_FRAMES == 0:
			_main._advance_dialogue()
		if frame == DOCK_FRAME + FERRY_LINES.size()*LINE_FRAMES:
			return _main._ferry_modal.visible and state.ferry_choice.is_empty() and not _main._dlg_panel.visible
		if (frame - DOCK_FRAME) % LINE_FRAMES == 55:
			var line := floori(float(frame - DOCK_FRAME) / LINE_FRAMES)
			return _speaking(FERRY_LINES[line][1], line) and _main._expressions[line].key == FERRY_LINES[line][0]
	elif frame == DEPART_FRAME:
		return (_press(_main._ferry_modal, "选择截账") and state.ferry_choice == "ledger"
			and _main._departing and not _main._dlg_panel.visible)
	elif frame >= BATTLE_FRAME and frame < 4080:
		# 先录下登船和担架离岸，尾帧对齐固定战棋时间线。
		if frame == BATTLE_FRAME and not scene._in_battle:
			scene.skip_departure()
		if not scene._in_battle or state.ferry_choice != "ledger":
			return false
		_probe._combo(roundi((frame - BATTLE_FRAME) * 1000.0 / FPS))
	else:
		match frame:
			1370: _walk("move_right")
			1438: _walk("move_up")
			1450: _walk("")
			4240,4370,4480:
				_main._advance_dialogue()
			2180,4490: return _press(_main._hud_bar, "舆图")
			2210: return _press(scene, "青溪竹林")
			4080:
				if not scene._battle_over or scene._assist_ready or scene._get_unit("enemy_bearer").posture != 0:
					return false
				return state.quest_stage == "battle_won" and _press(scene._end_modal, "返回青溪镇交差")
			4110:
				scene._trigger_interaction({"id": "npc_tao"})
				return state.quest_stage == "reported" and _main._dlg_panel.visible
			4530: return _press(scene, "远行（序章结语）")
			4615: return scene._ending_panel.visible and "截账线完" in scene._ending_body.text
			4680: return _press(scene, "第一章 · 三汊驿")
			4740:
				return (state.current_map == "posthouse" and state.chapter.get("stage") == "door"
					and state.chapter.route == "ledger" and state.ferry_choice == "ledger"
					and state.clue_unlocked == "luoyang_rubbing" and "item_luoyang_rubbing" in state.inventory
					and "item_chipped_bowl" not in state.inventory and not state.flags.q_spear_done)
			4800:
				_tap_e()
				return state.chapter.stage == "welcome"
			4860:
				return state.chapter.stage == "welcome" and "洛阳票号" in scene._body.text
	return true


func _station(scene: Node, state: Node, line: int) -> bool:
	if line == 0:
		# 接近驿站已自动触发。重新按键会跳过首句。
		if not scene._stage.running or not _main._dlg_panel.visible:
			return false
	else:
		_main._advance_dialogue()
	if line == STATION_LINES.size():
		return not _main._dlg_panel.visible and state.flags.post_response == "bind"
	var jade := line >= STATION_LINES.find("e04_ambush_jade")
	return (_main._dlg_panel.visible and _main._dlg_choices.is_empty() and _main._dlg_index == line
		and _main._expressions[line].key == STATION_LINES[line]
		and state.quest_stage == ("ambush_done" if jade else "inn_delivered")
		and ("skill_guifan" in state.learned_skills) == jade and ("item_jade_half" in state.inventory) == jade)


func _speaking(role: String, line: int) -> bool:
	return _main._dlg_panel.is_visible_in_tree() and _main._dlg_index == line and _main._dialogue.role == role


func _town(frame: int) -> bool:
	var town: Node = _main._current_scene
	match frame:
		78, 475:
			var pickup := frame == 78
			var npc := "npc_ajiu" if pickup else "npc_tao"
			if town._nearest_interactable.get("id", "") != npc or _main._dlg_panel.visible:
				return false
			_tap_e()
			var stage := "letter_received" if pickup else "inn_delivered"
			return (_main._dlg_panel.visible and root.get_node("GameState").quest_stage == stage
				and _main._dlg_choices.is_empty() and _main._dlg_lines.size() == (6 if pickup else 9))
		125, 577, 683:
			_main._advance_dialogue()
			return _main._dlg_panel.visible and _main._dlg_index == (2 if frame == 683 else 1)
		122, 196:
			return _speaking("npc_ajiu", 0 if frame == 122 else 3)
		497, 625:
			return _speaking("npc_tao", 0 if frame == 497 else 1)
		724:
			return _speaking("mc_shen", 2)
		160,190,210,233:
			_main._advance_dialogue()
			var beat := [160,190,210,233].find(frame)
			return (_main._dlg_index == beat+2
				and _main._expressions[beat+2].key == ["e01_observe","e01_ask_hand","e01_ask_hand","e01_promise"][beat])
		248:
			_main._advance_dialogue()
			return not _main._dlg_panel.visible
		250, 401:
			_walk("move_right")
		320:
			_walk("move_up")
		360:
			_walk("move_down")
		382:
			_walk("move_left")
		435:
			_walk("")
		1303:
			if _main._dlg_panel.visible:
				return false
			town._trigger_interaction({"id":"bowl_shards"})
			return _main._dlg_panel.visible and _main._expressions[0].key == "e03_shard"
		772,844,916,1036,1156,1246,1299,1318,1335,1348,1366:
			_main._advance_dialogue()
			if frame == 1366:
				return not _main._dlg_panel.visible and root.get_node("GameState").flags.bowl_clue
	return true


func _walk(action: String) -> void:
	if not _move.is_empty():
		Input.action_release(_move)
	_move = action
	if not _move.is_empty():
		Input.action_press(_move)


func _finish(reason: String) -> void:
	_walk("")
	if not _scratch.is_empty():
		var autosave := _scratch.path_join("auto_pre_ferry.json")
		if FileAccess.file_exists(autosave):
			DirAccess.remove_absolute(autosave)
		DirAccess.remove_absolute(_scratch)
	if _probe != null:
		_probe.free()
	if reason.is_empty():
		print("ACTOR_SHOWCASE_PASS frames=%d fps=%d shots=%d" % [FRAMES, FPS, 0 if _out.is_empty() else SHOTS.size()])
	else:
		printerr("ACTOR_SHOWCASE_FAIL " + reason)
	root.get_node("BattleAudio").finish(0 if reason.is_empty() else 1)
