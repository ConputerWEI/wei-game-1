extends Node

## 游戏根场景控制器：统一管理场景切换、固定主角与开局路线、HUD、对白框、渡口二选一、队伍经脉与存档面板。

const SCENE_PATHS: Dictionary = {
	"posthouse": preload("res://world/posthouse.tscn"),
	"post_battle": preload("res://world/qixi_bamboo.tscn"),
	"qixi_town": preload("res://world/qixi_town.tscn"),
	"qixi_bamboo": preload("res://world/qixi_bamboo.tscn"),
	"world_map_mini": preload("res://world/world_map_mini.tscn")
}

var _world_container: Node
var _current_scene: Node
var _warmup: SubViewport
var _ferry_stage: Node
var _ui_root: Control

const Scroll := preload("res://ui/scroll.gd")
var _title_overlay: PanelContainer
var _arts_panel := preload("res://world/arts_panel.gd").new()
var _hero_panel := preload("res://world/hero_panel.gd").new()
var _hud_bar: PanelContainer
var _hud_label: Label
var _coach := Button.new()
var _toast_label: Label
var _toast_timer: float = 0.0

var _dialogue := preload("res://world/story_panel.gd").new()
var _expressions: Array[Dictionary] = []
var _dlg_panel: PanelContainer
var _dlg_speaker: Label
var _dlg_text: Label
var _dlg_btn_box: HBoxContainer
var _dlg_lines: Array[String] = []
var _dlg_speakers: Array[String] = []
var _dlg_cues: Dictionary[int, Callable] = {}
var _dlg_finished: Callable
var _dlg_index: int = 0
var _dlg_choices: Array = []

var _ferry_tactic: String = ""
var _ferry_modal: PanelContainer
var _party_modal: PanelContainer
var _party_body: VBoxContainer
var _save_modal: PanelContainer
var _save_body: VBoxContainer


func _ready() -> void:
	# 隔离世界只绘制一帧，避免首次选船时同时准备地形、材质和 UI。
	_warmup = SubViewport.new()
	_warmup.size = Vector2i(192, 108)
	_warmup.own_world_3d = true
	_warmup.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_warmup)
	_ferry_stage = SCENE_PATHS.qixi_bamboo.instantiate()
	_ferry_stage.warming = true
	_ferry_stage.process_mode = Node.PROCESS_MODE_DISABLED
	_warmup.add_child(_ferry_stage)
	_ensure_input_actions()
	_world_container = Node.new()
	_world_container.name = "WorldContainer"
	add_child(_world_container)

	_build_ui_layer()
	_connect_events()
	_switch_scene("qixi_town", "gate")
	_set_active_scene_locked(true)
	_refresh_hud()
	if "--perf-probe" in OS.get_cmdline_user_args():
		add_child(preload("res://world/perf_probe.gd").new())


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_label != null:
			_toast_label.visible = false


func _overlay_open() -> bool:
	return _arts_panel.visible or _hero_panel.visible or _dlg_panel.visible or _ferry_modal.visible or _party_modal.visible or _save_modal.visible


func _on_board() -> bool:
	return GameState.in_combat() or (_current_scene != null and _current_scene.has_method("start_ferry_battle") and _current_scene._in_battle)


func _can_leave_scene() -> bool:
	if _overlay_open():
		return false
	if _on_board():
		_show_toast("请先结束当前战斗。")
		return false
	return true


func _open_sheet(sheet: Control) -> void:
	if _title_overlay.visible or not _can_leave_scene():
		return
	_set_active_scene_locked(true)
	_toast_label.hide()
	sheet.open()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and (_party_modal.visible or _save_modal.visible):
			_close_book()
			get_viewport().set_input_as_handled()
			return
		if event.keycode in [KEY_ESCAPE, KEY_K, KEY_I] and (_arts_panel.visible or _hero_panel.visible):
			if _arts_panel.visible:
				_arts_panel.close()
			else:
				_hero_panel.close()
			get_viewport().set_input_as_handled()
			return
		if event.keycode in [KEY_K, KEY_I] and not _title_overlay.visible:
			_open_sheet(_arts_panel if event.keycode == KEY_K else _hero_panel)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		_show_toast("配乐开启" if BattleAudio.toggle_music() else "配乐关闭")
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		var win := get_window()
		win.mode = Window.MODE_WINDOWED if win.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("quick_save") and not _title_overlay.visible and _can_leave_scene():
		var r: Dictionary = GameState.save_slot("slot_1")
		_show_toast("快速保存至槽位 1" if bool(r["ok"]) else "保存失败：" + str(r["error_code"]))
	elif event.is_action_pressed("quick_load") and not _title_overlay.visible and _can_leave_scene():
		var r: Dictionary = GameState.load_slot("slot_1")
		if bool(r["ok"]):
			_switch_scene(GameState.current_map, "inn")
			_show_toast("已读取槽位 1")
		else:
			_show_toast("槽位 1 为空或损坏")
	elif event.is_action_pressed("interact") and _dlg_panel.visible:
		get_viewport().set_input_as_handled()
		_advance_dialogue()


func _connect_events() -> void:
	EventBus.dialogue_requested.connect(_on_dialogue_requested)
	EventBus.scene_change_requested.connect(_switch_scene)
	EventBus.state_changed.connect(_refresh_hud)
	EventBus.toast_requested.connect(_show_toast)
	EventBus.save_notice.connect(_show_toast)
	EventBus.ferry_choice_requested.connect(_begin_ferry_dialogue)


func _switch_scene(scene_id: String, spawn_id: String) -> void:
	_toast_label.hide()
	if not SCENE_PATHS.has(scene_id):
		return
	if _current_scene != null:
		_world_container.remove_child(_current_scene)
		_current_scene.queue_free()
		_current_scene = null
	BattleAudio.fighting(false)
	var packed: PackedScene = SCENE_PATHS[scene_id] as PackedScene
	if packed == null:
		return
	if scene_id == "qixi_bamboo" and _ferry_stage != null:
		_current_scene = _ferry_stage
		_ferry_stage = null
		_warmup.remove_child(_current_scene)
		_warmup.queue_free()
		_current_scene.warming = false
		_current_scene.process_mode = Node.PROCESS_MODE_INHERIT
		_current_scene.request_ready()
	else:
		_current_scene = packed.instantiate()
	if scene_id == "post_battle":
		_current_scene.chapter_battle = true
	GameState.current_map = "posthouse" if scene_id == "post_battle" else scene_id
	_world_container.add_child(_current_scene)
	if _current_scene.has_method("place_player_at"):
		_current_scene.call("place_player_at", spawn_id)
	_refresh_hud()


func _set_active_scene_locked(locked: bool) -> void:
	if _current_scene != null and _current_scene.has_method("set_input_locked"):
		_current_scene.call("set_input_locked", locked)


func _refresh_hud() -> void:
	if _hud_label == null:
		return
	_hud_bar.visible = not _title_overlay.visible and not _on_board()
	_coach.visible = "item_road" in GameState.inventory and GameState.current_map in ["posthouse","qixi_town"]
	_coach.text = "快行 · 青溪" if GameState.current_map == "posthouse" else "快行 · 三汊驿"
	var map_name: String = "青溪镇"
	if GameState.current_map == "posthouse":
		map_name = "第一章 · 三汊驿"
		if _current_scene != null and _current_scene.has_method("refresh_from_state") and _current_scene is Control:
			_current_scene.refresh_from_state()
	if GameState.current_map == "qixi_bamboo":
		map_name = "青溪竹林 · 雁回渡"
	elif GameState.current_map == "world_map_mini":
		map_name = "山河舆图"
	var goal := GameState.get_quest_objective()
	if GameState.current_map == "posthouse":
		var progress: Dictionary = GameState.chapter
		map_name = "第一章"
		goal = "%s　·　证词 %d / 3　·　支线 %d / 3" % ["守渡" if GameState.ferry_choice == "rescue" else "截账",progress.get("clues",[]).size(),int(progress.get("s01","") != "") + int(progress.get("s02","") != "") + int(progress.get("s03","") != "")]
	_hud_label.text = "【%s】  %s　·　修为 %d" % [map_name, goal, GameState.cultivation_points]


func _show_toast(msg: String) -> void:
	if _toast_label == null:
		return
	if _on_board() or _save_modal.visible:
		return
	_toast_label.text = msg
	_toast_label.visible = true
	_toast_timer = 2.8


func _on_dialogue_requested(payload: Dictionary) -> void:
	if _overlay_open():
		return
	# 事件可以连着发多段对白。沿用同一个对话框，每句保留自己的说话人。
	_dlg_lines.clear()
	_expressions.clear()
	_dlg_speakers.clear()
	_dlg_cues.clear()
	var cues: Dictionary = payload.get("cues", {})
	var dialogue_ids: Array = payload.get("dialogue_ids", [])
	if dialogue_ids.is_empty():
		_append_lines(payload)
	else:
		for id: String in dialogue_ids:
			if cues.has(id):
				_dlg_cues[_dlg_lines.size()] = cues[id]
			_append_lines(DataLoader.get_dialogue(id, GameState.get_dialogue_vars()), id)
	if _dlg_lines.is_empty():
		return
	_dlg_index = 0
	_dlg_choices = payload.get("choices", [])
	_dlg_finished = payload.get("on_finish", Callable())
	_dlg_panel.visible = true
	_toast_label.hide()
	BattleAudio.reading(true)
	_set_active_scene_locked(true)
	_render_dialogue_line()


func _append_lines(block: Dictionary, key: String = "") -> void:
	var index := 0
	for line: String in block.get("lines", []):
		_expressions.append({"who": str(block.get("speaker_id", "")), "key": key, "index": index})
		index += 1
		_dlg_speakers.append(str(block.get("speaker_name", "旁白")))
		_dlg_lines.append(line)


func _render_dialogue_line() -> void:
	if _dlg_cues.has(_dlg_index) and _dlg_cues[_dlg_index].is_valid():
		_dlg_cues[_dlg_index].call()
	var cue := _expressions[_dlg_index]
	_dialogue.present(cue.who, _dlg_speakers[_dlg_index], _dlg_lines[_dlg_index], cue.key, cue.index)
	for child: Node in _dlg_btn_box.get_children():
		_dlg_btn_box.remove_child(child)
		child.queue_free()

	if _dlg_index < _dlg_lines.size() - 1:
		var btn_next: Button = Button.new()
		btn_next.text = "继续 [E/空格]"
		btn_next.pressed.connect(_advance_dialogue)
		_dlg_btn_box.add_child(btn_next)
	elif not _dlg_choices.is_empty():
		for ch: Variant in _dlg_choices:
			var ch_dict: Dictionary = ch as Dictionary
			var b: Button = Button.new()
			b.text = str(ch_dict.get("label", "确定"))
			var cb: Callable = ch_dict.get("action", Callable()) as Callable
			b.pressed.connect(func() -> void:
				_close_dialogue()
				if cb.is_valid():
					cb.call()
			)
			_dlg_btn_box.add_child(b)
	else:
		var btn_close: Button = Button.new()
		btn_close.text = "知道了 [E/空格]"
		btn_close.pressed.connect(_close_dialogue)
		_dlg_btn_box.add_child(btn_close)


func _advance_dialogue() -> void:
	if _dlg_index < _dlg_lines.size() - 1:
		_dlg_index += 1
		_render_dialogue_line()
	elif _dlg_choices.is_empty():
		_close_dialogue()


func _close_dialogue() -> void:
	if not _dlg_panel.visible:
		return
	var finish: Callable = _dlg_finished
	_dlg_cues.clear()
	_dlg_finished = Callable()
	_dialogue.stop()
	BattleAudio.reading(false)
	_dlg_panel.visible = false
	_set_active_scene_locked(false)
	if finish.is_valid():
		finish.call()


func _begin_ferry_dialogue() -> void:
	if _overlay_open() or GameState.current_map != "qixi_bamboo":
		return
	if GameState.quest_stage != "ambush_done":
		_open_ferry_modal()
		return
	_ferry_tactic = ""
	if GameState.flags.umbrella_clue and DataLoader.dialogues.has("e05_pole"):
		_on_dialogue_requested({
			"dialogue_ids": ["e05_recognize", "e05_pole"],
			"choices": [
				{"label": "挑篷 · 挡下首箭", "action": _continue_ferry.bind("canvas")},
				{"label": "勾绳 · 押匣人架势 -10", "action": _continue_ferry.bind("rope")}
			]
		})
	else:
		_continue_ferry("")


func _continue_ferry(tactic: String) -> void:
	_ferry_tactic = tactic
	var ids: Array[String] = []
	if not tactic.is_empty():
		ids.append("e05_" + tactic)
	ids.append("e05_ferry_intro")
	# 内置旧数据只有合并版对白。正式表按人物和支线状态分别选句。
	if DataLoader.data_source == "generated_json":
		if GameState.flags.q_herb_done:
			ids.append("e05_herb")
		ids.append("e05_su")
		ids.append("e05_lu")
		if GameState.flags.q_spear_done:
			ids.append("e05_spear")
		ids.append_array(["e05_ajiu", "e05_answer", "e05_oar"])
	_on_dialogue_requested({"dialogue_ids": ids, "on_finish": _open_ferry_modal})


func _open_ferry_modal() -> void:
	if _overlay_open():
		return
	if GameState.quest_stage != "ambush_done":
		_show_toast("当前阶段不在选船节点（若需重选请读取渡前自动档）。")
		return
	_ferry_modal.visible = true
	_set_active_scene_locked(true)


func _select_ferry_route(choice: String) -> void:
	var res: Dictionary = GameState.choose_ferry_route(choice, _ferry_tactic)
	_ferry_modal.visible = false
	if not bool(res.get("ok", false)):
		_show_toast("选船失败：" + str(res.get("error_code", "")))
		_set_active_scene_locked(false)
		return
	_show_toast("渡前已存档，读档可重选渡船去向")
	if _current_scene != null and _current_scene.has_method("start_ferry_battle"):
		_current_scene.call("start_ferry_battle", choice)


func _close_book() -> void:
	_party_modal.hide()
	_save_modal.hide()
	_set_active_scene_locked(_title_overlay.visible)


func _open_party_modal() -> void:
	if not _can_leave_scene():
		return
	_party_modal.show()
	_set_active_scene_locked(true)
	_render_meridians()


func _render_meridians() -> void:
	for c: Node in _party_body.get_children():
		_party_body.remove_child(c)
		c.queue_free()
	var header := HBoxContainer.new()
	_party_body.add_child(header)
	header.add_child(Scroll.caption("经 脉   ·   " + GameState.player_name,40,Scroll.SEAL))
	var points := Scroll.caption("余下修为   %d    " % GameState.cultivation_points,30)
	points.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(points)
	header.add_child(Scroll.action("合卷  Esc",_close_book))
	_party_body.add_child(Scroll.caption("每次贯通消耗一点修为，开战时生效。第二、三重将在后续章节开放。",23,Scroll.UMBER))
	_party_body.add_child(HSeparator.new())
	# 每支一行，先显示基础穴。后续穴位只作预览，不能消耗修为。
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation",27)
	grid.add_theme_constant_override("v_separation",17)
	_party_body.add_child(grid)
	for node: Dictionary in DataLoader.meridians:
		if node.tier == 1:
			grid.add_child(Scroll.caption(node.branch,42,Scroll.SEAL))
		var id: String = node.id
		var learned := id in GameState.unlocked_meridians
		var available: bool = node.has("bonus") and GameState.cultivation_points >= node.cost and (node.requires == "" or node.requires in GameState.unlocked_meridians)
		var label := "已贯通" if learned else ("贯通" if available else ("修为不足" if node.has("bonus") else "待续"))
		var b := Scroll.action("%s  ·  %s\n%s" % [node.name,label,node.effect],_study.bind(id),318)
		b.custom_minimum_size.y = 98
		b.add_theme_font_size_override("font_size",25)
		b.disabled = learned or not available
		if learned:
			b.add_theme_stylebox_override("disabled",WuxiaTheme.create_button_style(Scroll.SEAL,Scroll.UMBER))
			b.add_theme_color_override("font_disabled_color",Scroll.CREAM)
		grid.add_child(b)
	_party_body.add_child(HSeparator.new())
	var bottom := HBoxContainer.new()
	_party_body.add_child(bottom)
	var stats := GameState.hero_sheet()
	bottom.add_child(Scroll.caption("气血 %d　　移动 %d 格　　削架 %+d　　治疗 %+d" % [stats.hp,stats.move,stats.posture,stats.heal],24,Scroll.PINE))
	var reset := Scroll.action("散功 · 返还修为",_reset_points,238)
	reset.disabled = GameState.unlocked_meridians.is_empty()
	bottom.add_child(reset)


func _study(id: String) -> void:
	if _party_modal.visible and GameState.unlock_meridian_node(id).ok:
		_render_meridians()


func _reset_points() -> void:
	GameState.reset_meridians()
	_render_meridians()


func _open_save_modal() -> void:
	if not _can_leave_scene():
		return
	_save_modal.show()
	_set_active_scene_locked(true)
	_refresh_saves()


func _refresh_saves() -> void:
	for c: Node in _save_body.get_children():
		_save_body.remove_child(c)
		c.queue_free()
	var header := HBoxContainer.new()
	_save_body.add_child(header)
	header.add_child(Scroll.caption("江 湖 旧 事    ·    " + ("读档" if _title_overlay.visible else "存档与读档"),38,Scroll.SEAL))
	header.add_child(Scroll.action("合卷  Esc",_close_book))
	_save_body.add_child(HSeparator.new())
	var slots := {"auto_pre_ferry":"雁回渡 · 战前","auto_workshop":"三汊驿 · 战前","slot_1":"手动存档 · 一","slot_2":"手动存档 · 二"}
	for slot_id: String in slots:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 13)
		var nameplate := Scroll.caption(slots[slot_id],28,Scroll.UMBER)
		nameplate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		nameplate.custom_minimum_size = Vector2(218,64)
		row.add_child(nameplate)
		var summary := GameState.list_save_summary(slot_id)
		row.add_child(Scroll.caption(summary.replace("T"," "),22))
		if not slot_id.begins_with("auto_") and not _title_overlay.visible:
			var save := Scroll.action("保存",_write_manual.bind(slot_id),114)
			row.add_child(save)
		var read := Scroll.action("读取",_read_book.bind(slot_id),114)
		read.name = "read_"+slot_id
		read.disabled = summary in ["空槽位","读取失败","已损坏"]
		row.add_child(read)
		_save_body.add_child(row)
		_save_body.add_child(HSeparator.new())
	_save_body.add_child(Scroll.caption("自动档保留在两战之前。F5 快存、F9 快读使用手动存档一。",22,Scroll.UMBER))


func _write_manual(slot: String) -> void:
	if _title_overlay.visible or not _save_modal.visible:
		return
	var result := GameState.save_slot(slot)
	if result.ok:
		_refresh_saves()
	(_save_body.get_child(-1) as Label).text = "已保存。" if result.ok else "存档失败，请检查存储空间。"


func _read_book(slot: String) -> void:
	var result := GameState.load_slot(slot)
	if result.ok:
		_title_overlay.hide()
		_close_book()
		_switch_scene(GameState.current_map,"inn")
		_show_toast("已读取存档")
	else:
		(_save_body.get_child(-1) as Label).text = "读档失败，请选择其他存档。"


func _build_ui_layer() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 10
	add_child(layer)

	_ui_root = Control.new()
	_ui_root.theme = WuxiaTheme.create_theme()
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_ui_root)

	# 顶部常驻 HUD
	_hud_bar = PanelContainer.new()
	_hud_bar.anchor_left = 0.01
	_hud_bar.anchor_right = 0.99
	_hud_bar.offset_top = 10
	_hud_bar.offset_bottom = 66
	_hud_bar.visible = false
	_ui_root.add_child(_hud_bar)

	var hrow: HBoxContainer = HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 10)
	_hud_bar.add_child(hrow)

	_hud_label = Label.new()
	_hud_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hud_label.add_theme_color_override("font_color", WuxiaTheme.GOLD_BRIGHT)
	_hud_bar.add_theme_stylebox_override("panel",WuxiaTheme.create_panel_style(Color("#261c16ed"),Color("#b09159"),1))
	hrow.add_child(_hud_label)

	for entry: Array in [["侠客  I",_hero_panel],["武学  K",_arts_panel]]:
		var shortcut := Button.new()
		shortcut.text = entry[0]
		shortcut.pressed.connect(_open_sheet.bind(entry[1]))
		hrow.add_child(shortcut)
	var b_party: Button = Button.new()
	b_party.text = "经脉"
	b_party.pressed.connect(_open_party_modal)
	hrow.add_child(b_party)

	_coach.pressed.connect(func() -> void:
		if _can_leave_scene() and "item_road" in GameState.inventory:
			if GameState.current_map == "posthouse":
				_switch_scene("qixi_town","inn")
			else:
				GameState.enter_posthouse()
	)
	hrow.add_child(_coach)
	var b_map: Button = Button.new()
	b_map.text = "舆图"
	b_map.pressed.connect(func() -> void:
		if _can_leave_scene():
			_switch_scene("world_map_mini", "")
	)
	hrow.add_child(b_map)

	var b_save: Button = Button.new()
	b_save.text = "存/读档"
	b_save.pressed.connect(_open_save_modal)
	hrow.add_child(b_save)

	# Toast 提示
	_toast_label = Label.new()
	_toast_label.anchor_left = 0.5
	_toast_label.anchor_right = 0.5
	_toast_label.offset_left = -540
	_toast_label.offset_right = 540
	_toast_label.offset_top = 78
	_toast_label.offset_bottom = 116
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_color_override("font_color", WuxiaTheme.GOLD_BRIGHT)
	_toast_label.visible = false
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.add_theme_color_override("font_outline_color",Color("#231911"))
	_toast_label.add_theme_constant_override("outline_size",8)
	_ui_root.add_child(_toast_label)

	# 标题开局面板
	_title_overlay = PanelContainer.new()
	_title_overlay.anchor_top = 0.5
	_title_overlay.anchor_bottom = 0.5
	_title_overlay.offset_left = 92
	_title_overlay.offset_right = 692
	_title_overlay.offset_top = -420
	_title_overlay.offset_bottom = 420
	_title_overlay.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	_ui_root.add_child(_title_overlay)
	_title_overlay.draw.connect(Scroll.title.bind(_title_overlay))
	var tv := Control.new()
	_title_overlay.add_child(tv)
	_title_line(tv, "青溪镇　·　雁回渡　·　三汊驿", 182, 24)
	_title_line(tv, "直入第一章", 452, 30)
	_title_line(tv, "活 人 的 丧 席", 504, 24)
	_title_line(tv, "直入已还枪、送药，留有一点修为", 668, 23)
	_title_line(tv, "F11 全屏　 ·　 M 配乐　 ·　 I 侠客　 ·　 K 武学", 750, 21)
	var tbtns := HBoxContainer.new()
	tbtns.position = Vector2(58,300)
	tbtns.add_theme_constant_override("separation",20)
	tv.add_child(tbtns)
	var btn_start: Button = Button.new()
	btn_start.text = "踏入青溪镇"
	btn_start.pressed.connect(func() -> void:
		GameState.reset_new_game()
		_title_overlay.visible = false
		_hud_bar.visible = true
		_switch_scene("qixi_town", "gate")
		_set_active_scene_locked(false)
		_show_toast("WASD 移动 · E/空格 交互 · F5 快存 · F9 快读 · F11 全屏 · M 配乐")
	)
	btn_start.custom_minimum_size = Vector2(232,76)
	btn_start.add_theme_stylebox_override("normal",WuxiaTheme.create_button_style(Scroll.SEAL,Scroll.UMBER))
	btn_start.add_theme_font_size_override("font_size",31)
	tbtns.add_child(btn_start)
	var btn_load_init: Button = Button.new()
	btn_load_init.text = "读取存档"
	btn_load_init.pressed.connect(_open_save_modal)
	btn_load_init.custom_minimum_size = Vector2(232,76)
	btn_load_init.add_theme_font_size_override("font_size",31)
	tbtns.add_child(btn_load_init)
	var choices := HBoxContainer.new()
	choices.position = Vector2(58,575)
	choices.add_theme_constant_override("separation",20)
	tv.add_child(choices)
	for route: String in ["rescue","ledger"]:
		var enter := Button.new()
		enter.text = "守渡 · 持碗入席" if route == "rescue" else "截账 · 持印入厨"
		enter.custom_minimum_size = Vector2(232,64)
		enter.add_theme_font_size_override("font_size",25)
		enter.pressed.connect(_start_chapter.bind(route))
		choices.add_child(enter)
	# 底部对白面板
	_dlg_panel = _dialogue
	_dialogue.visible = false
	_ui_root.add_child(_dialogue)
	_dlg_speaker = _dialogue.speaker
	_dlg_text = _dialogue.words
	_dlg_btn_box = _dialogue.buttons

	# 渡口二选一面板
	_ferry_modal = PanelContainer.new()
	_ferry_modal.anchor_left = 0.5
	_ferry_modal.anchor_right = 0.5
	_ferry_modal.anchor_top = 0.5
	_ferry_modal.anchor_bottom = 0.5
	_ferry_modal.offset_left = -460
	_ferry_modal.offset_right = 460
	_ferry_modal.offset_top = -190
	_ferry_modal.offset_bottom = 190
	_ferry_modal.visible = false
	_ui_root.add_child(_ferry_modal)

	var fv: VBoxContainer = VBoxContainer.new()
	fv.add_theme_constant_override("separation", 16)
	_ferry_modal.add_child(fv)
	var ft: Label = Label.new()
	ft.text = "渡口一诺　·　渡船只有一条，选定时自动保存渡前进度"
	ft.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ft.add_theme_color_override("font_color", WuxiaTheme.GOLD_BRIGHT)
	fv.add_child(ft)
	var frow: HBoxContainer = HBoxContainer.new()
	frow.add_theme_constant_override("separation", 20)
	fv.add_child(frow)

	var card_r: PanelContainer = PanelContainer.new()
	card_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frow.add_child(card_r)
	var crv: VBoxContainer = VBoxContainer.new()
	crv.add_theme_constant_override("separation", 10)
	card_r.add_child(crv)
	var rl: Label = Label.new()
	rl.text = "把船让给阿九　·　守渡\n\n同伴：苏晚晴（隔岸施针）\n目标：护住阿九，撑过四声梆响\n可得：武当接头暗号 · 苏晚晴好感+40\n代价：错过下游账册与沈父手印"
	rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	crv.add_child(rl)
	var br: Button = Button.new()
	br.text = "选择守渡"
	br.pressed.connect(func() -> void: _select_ferry_route("rescue"))
	crv.add_child(br)

	var card_l: PanelContainer = PanelContainer.new()
	card_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frow.add_child(card_l)
	var clv: VBoxContainer = VBoxContainer.new()
	clv.add_theme_constant_override("separation", 10)
	card_l.add_child(clv)
	var ll: Label = Label.new()
	ll.text = "赶往下游夺账　·　截账\n\n同伴：陆铮（近身绕侧）\n目标：第四声梆响前击破押匣人架势\n可得：洛阳票号拓印 · 陆铮好感+40\n代价：错过阿九口述的武当暗号"
	ll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	clv.add_child(ll)
	var bl: Button = Button.new()
	bl.text = "选择截账"
	bl.pressed.connect(func() -> void: _select_ferry_route("ledger"))
	clv.add_child(bl)

	# 队伍与经脉面板
	var shade := ColorRect.new()
	shade.color = Color("#140e08c8")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.hide()
	_ui_root.add_child(shade)
	_party_modal = PanelContainer.new()
	_save_modal = PanelContainer.new()
	for modal: PanelContainer in [_party_modal,_save_modal]:
		modal.hide()
		_ui_root.add_child(modal)
		modal.visibility_changed.connect(func() -> void: shade.visible = _party_modal.visible or _save_modal.visible)
	Scroll.dialog(_party_modal,1210,762)
	Scroll.dialog(_save_modal,1150,579)
	_party_body = VBoxContainer.new()
	_party_body.add_theme_constant_override("separation",14)
	_party_modal.add_child(_party_body)
	_save_body = VBoxContainer.new()
	_save_body.add_theme_constant_override("separation",14)
	_save_modal.add_child(_save_body)
	for sheet: Control in [_arts_panel, _hero_panel]:
		_ui_root.add_child(sheet)
		sheet.closed.connect(_set_active_scene_locked.bind(false))


func _title_line(parent: Control, caption: String, y: int, points: int) -> void:
	var label := Label.new()
	label.text = caption
	label.position = Vector2(26,y)
	label.size = Vector2(548,50)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font",WuxiaTheme.title_font() if points >= 24 else WuxiaTheme.create_cjk_font())
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",Scroll.INK if points < 30 else Scroll.SEAL)
	label.add_theme_color_override("font_outline_color",Color("#faecd6ac"))
	label.add_theme_constant_override("outline_size",4)
	parent.add_child(label)


func _start_chapter(route: String) -> void:
	_title_overlay.hide()
	if not GameState.enter_posthouse(route):
		_title_overlay.show()
		_show_toast("未找到第一章数据，请同步游戏资源。")


func _ensure_input_actions() -> void:
	var fallback_keys: Dictionary = {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"interact": [KEY_E, KEY_SPACE, KEY_ENTER],
		"toggle_combat_mode": [KEY_TAB],
		"quick_save": [KEY_F5],
		"quick_load": [KEY_F9],
		"cancel": [KEY_ESCAPE]
	}
	for action_name: String in fallback_keys.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		if InputMap.action_get_events(action_name).is_empty():
			for kc: Key in fallback_keys[action_name]:
				var ev: InputEventKey = InputEventKey.new()
				ev.physical_keycode = kc
				InputMap.action_add_event(action_name, ev)
