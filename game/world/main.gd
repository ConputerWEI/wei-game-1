extends Node

## 游戏根场景控制器：统一管理场景切换、标题开局改名、HUD、对白框、渡口二选一、队伍经脉与存档面板。

const SCENE_PATHS: Dictionary = {
	"qixi_town": preload("res://world/qixi_town.tscn"),
	"qixi_bamboo": preload("res://world/qixi_bamboo.tscn"),
	"world_map_mini": preload("res://world/world_map_mini.tscn")
}

var _world_container: Node
var _current_scene: Node
var _ui_root: Control

var _title_overlay: PanelContainer
var _name_input: LineEdit
var _hud_bar: PanelContainer
var _hud_label: Label
var _toast_label: Label
var _toast_timer: float = 0.0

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
	return _dlg_panel.visible or _ferry_modal.visible or _party_modal.visible or _save_modal.visible


func _can_leave_scene() -> bool:
	if _overlay_open():
		return false
	if GameState.quest_stage == "ferry_chosen":
		_show_toast("请先结束渡口战斗。")
		return false
	return true


func _unhandled_input(event: InputEvent) -> void:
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
	if not SCENE_PATHS.has(scene_id):
		return
	if _current_scene != null:
		_world_container.remove_child(_current_scene)
		_current_scene.queue_free()
		_current_scene = null
	var packed: PackedScene = SCENE_PATHS[scene_id] as PackedScene
	if packed == null:
		return
	_current_scene = packed.instantiate()
	_world_container.add_child(_current_scene)
	GameState.current_map = scene_id
	if _current_scene.has_method("place_player_at"):
		_current_scene.call("place_player_at", spawn_id)
	_refresh_hud()


func _set_active_scene_locked(locked: bool) -> void:
	if _current_scene != null and _current_scene.has_method("set_input_locked"):
		_current_scene.call("set_input_locked", locked)


func _refresh_hud() -> void:
	if _hud_label == null:
		return
	var map_name: String = "青溪镇"
	if GameState.current_map == "qixi_bamboo":
		map_name = "青溪竹林 · 雁回渡"
	elif GameState.current_map == "world_map_mini":
		map_name = "山河舆图"
	var clue_str: String = ""
	if GameState.clue_unlocked == "wudang_cipher":
		clue_str = " ｜ 线索：武当暗号"
	elif GameState.clue_unlocked == "luoyang_rubbing":
		clue_str = " ｜ 线索：洛阳拓印"
	_hud_label.text = "【%s】%s  ｜  目标：%s  ｜  修为：%d%s" % [
		map_name,
		GameState.player_name,
		GameState.get_quest_objective(),
		GameState.cultivation_points,
		clue_str
	]


func _show_toast(msg: String) -> void:
	if _toast_label == null:
		return
	_toast_label.text = msg
	_toast_label.visible = true
	_toast_timer = 2.8


func _on_dialogue_requested(payload: Dictionary) -> void:
	if _overlay_open():
		return
	# 事件可以连着发多段对白。沿用同一个对话框，每句保留自己的说话人。
	_dlg_lines.clear()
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
			_append_lines(DataLoader.get_dialogue(id, GameState.get_dialogue_vars()))
	if _dlg_lines.is_empty():
		return
	_dlg_index = 0
	_dlg_choices = payload.get("choices", [])
	_dlg_finished = payload.get("on_finish", Callable())
	_dlg_panel.visible = true
	_set_active_scene_locked(true)
	_render_dialogue_line()


func _append_lines(block: Dictionary) -> void:
	for line: String in block.get("lines", []):
		_dlg_speakers.append(str(block.get("speaker_name", "旁白")))
		_dlg_lines.append(line)


func _render_dialogue_line() -> void:
	if _dlg_cues.has(_dlg_index) and _dlg_cues[_dlg_index].is_valid():
		_dlg_cues[_dlg_index].call()
	_dlg_speaker.text = _dlg_speakers[_dlg_index]
	_dlg_text.text = _dlg_lines[_dlg_index]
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
	_show_toast("已自动保存渡前存档（auto_pre_ferry）")
	if _current_scene != null and _current_scene.has_method("start_ferry_battle"):
		_current_scene.call("start_ferry_battle", choice)


func _open_party_modal() -> void:
	if not _can_leave_scene():
		return
	_party_modal.visible = true
	_set_active_scene_locked(true)
	for c: Node in _party_body.get_children():
		c.queue_free()

	var info: Label = Label.new()
	info.text = "主角：%s  ｜  当前修为：%d  ｜  数据来源：%s" % [GameState.player_name, GameState.cultivation_points, DataLoader.data_source]
	info.add_theme_color_override("font_color", WuxiaTheme.GOLD_BRIGHT)
	_party_body.add_child(info)

	var aff_title: Label = Label.new()
	aff_title.text = "【同伴好感与正式邀请（门槛 ≥ 80）】"
	_party_body.add_child(aff_title)

	for aid: String in ["ally_su", "ally_lu"]:
		var row: HBoxContainer = HBoxContainer.new()
		var aname: String = "苏晚晴" if aid == "ally_su" else "陆铮"
		var aff: int = int(GameState.affection.get(aid, 40))
		var in_party: bool = GameState.party.has(aid)
		var l: Label = Label.new()
		l.text = "%s — 好感 %d/100（%s）" % [aname, aff, "已入队" if in_party else ("可邀请" if aff >= 80 else "好感不足")]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var btn: Button = Button.new()
		btn.text = "已在队中" if in_party else "邀请入队"
		btn.disabled = in_party or aff < 80
		btn.pressed.connect(func() -> void:
			GameState.invite_companion(aid)
			_open_party_modal()
		)
		row.add_child(btn)
		_party_body.add_child(row)

	var mer_title: Label = Label.new()
	mer_title.text = "【基础经脉（12 节点，每点消耗 1 修为）】"
	_party_body.add_child(mer_title)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	_party_body.add_child(grid)

	for node: Dictionary in DataLoader.meridians:
		var nid: String = str(node["id"])
		var unlocked: bool = GameState.unlocked_meridians.has(nid)
		var b: Button = Button.new()
		b.text = "[%s] %s（%s）%s" % [str(node["branch"]), str(node["name"]), str(node["effect"]), " ✓" if unlocked else ""]
		b.disabled = unlocked or GameState.cultivation_points < 1
		b.pressed.connect(func() -> void:
			var rr: Dictionary = GameState.unlock_meridian_node(nid)
			if not bool(rr["ok"]):
				_show_toast("需先点亮同支前置节点或修为不足。")
			_open_party_modal()
		)
		grid.add_child(b)

	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_theme_constant_override("separation", 12)
	_party_body.add_child(bottom)
	var btn_reset: Button = Button.new()
	btn_reset.text = "医馆洗点（返还修为）"
	btn_reset.pressed.connect(func() -> void:
		GameState.reset_meridians()
		_open_party_modal()
	)
	bottom.add_child(btn_reset)
	var btn_close: Button = Button.new()
	btn_close.text = "关闭"
	btn_close.pressed.connect(func() -> void:
		_party_modal.visible = false
		_set_active_scene_locked(false)
	)
	bottom.add_child(btn_close)


func _open_save_modal() -> void:
	if not _can_leave_scene():
		return
	_save_modal.visible = true
	_set_active_scene_locked(true)
	for c: Node in _save_body.get_children():
		c.queue_free()

	for slot_id: String in [GameState.AUTO_PRE_FERRY_SLOT, "slot_1", "slot_2"]:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var label_name: String = "渡前自动档" if slot_id == GameState.AUTO_PRE_FERRY_SLOT else ("手动槽位 1" if slot_id == "slot_1" else "手动槽位 2")
		var l: Label = Label.new()
		l.text = "%s：%s" % [label_name, GameState.list_save_summary(slot_id)]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		if slot_id != GameState.AUTO_PRE_FERRY_SLOT:
			var bs: Button = Button.new()
			bs.text = "保存"
			bs.pressed.connect(func() -> void:
				if _title_overlay.visible:
					_show_toast("从标题页只能读取存档。")
					return
				var result: Dictionary = GameState.save_slot(slot_id)
				if not result.ok:
					_show_toast("保存失败：" + str(result.error_code))
					return
				_save_modal.visible = false
				_open_save_modal()
			)
			row.add_child(bs)
		var bl: Button = Button.new()
		bl.text = "读取"
		bl.pressed.connect(func() -> void:
			var lr: Dictionary = GameState.load_slot(slot_id)
			if bool(lr["ok"]):
				_save_modal.visible = false
				_title_overlay.visible = false
				_hud_bar.visible = true
				_switch_scene(GameState.current_map, "inn")
				_set_active_scene_locked(false)
				_show_toast("读档成功：" + label_name)
			else:
				_show_toast("读档失败：" + str(lr["error_code"]))
		)
		row.add_child(bl)
		_save_body.add_child(row)

	var bc: Button = Button.new()
	bc.text = "关闭"
	bc.pressed.connect(func() -> void:
		_save_modal.visible = false
		_set_active_scene_locked(_title_overlay.visible)
	)
	_save_body.add_child(bc)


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
	hrow.add_child(_hud_label)

	var b_party: Button = Button.new()
	b_party.text = "队伍/经脉"
	b_party.pressed.connect(_open_party_modal)
	hrow.add_child(b_party)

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
	_toast_label.offset_left = -300
	_toast_label.offset_right = 300
	_toast_label.offset_top = 78
	_toast_label.offset_bottom = 116
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_color_override("font_color", WuxiaTheme.GOLD_BRIGHT)
	_toast_label.visible = false
	_ui_root.add_child(_toast_label)

	# 标题开局面板
	_title_overlay = PanelContainer.new()
	_title_overlay.anchor_left = 0.5
	_title_overlay.anchor_right = 0.5
	_title_overlay.anchor_top = 0.5
	_title_overlay.anchor_bottom = 0.5
	_title_overlay.offset_left = -340
	_title_overlay.offset_right = 340
	_title_overlay.offset_top = -180
	_title_overlay.offset_bottom = 180
	_ui_root.add_child(_title_overlay)

	var tv: VBoxContainer = VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", 18)
	_title_overlay.add_child(tv)

	var t_title: Label = Label.new()
	t_title.text = "《江湖问道：群侠纪》\n序章 · 雁回渡"
	t_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_title.add_theme_font_size_override("font_size", 36)
	t_title.add_theme_color_override("font_color", WuxiaTheme.GOLD_BRIGHT)
	tv.add_child(t_title)

	var name_row: HBoxContainer = HBoxContainer.new()
	name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	name_row.add_theme_constant_override("separation", 12)
	tv.add_child(name_row)
	var nl: Label = Label.new()
	nl.text = "主角姓名："
	name_row.add_child(nl)
	_name_input = LineEdit.new()
	_name_input.text = "沈清尘"
	_name_input.custom_minimum_size = Vector2(220, 42)
	name_row.add_child(_name_input)

	var tbtns: HBoxContainer = HBoxContainer.new()
	tbtns.alignment = BoxContainer.ALIGNMENT_CENTER
	tbtns.add_theme_constant_override("separation", 20)
	tv.add_child(tbtns)
	var btn_start: Button = Button.new()
	btn_start.text = "踏入青溪镇"
	btn_start.pressed.connect(func() -> void:
		GameState.reset_new_game(_name_input.text)
		_title_overlay.visible = false
		_hud_bar.visible = true
		_switch_scene("qixi_town", "gate")
		_set_active_scene_locked(false)
		_show_toast("WASD 移动 · E/空格 交互 · F5 快存 · F9 快读")
	)
	tbtns.add_child(btn_start)
	var btn_load_init: Button = Button.new()
	btn_load_init.text = "读取存档"
	btn_load_init.pressed.connect(_open_save_modal)
	tbtns.add_child(btn_load_init)

	# 底部对白面板
	_dlg_panel = PanelContainer.new()
	_dlg_panel.anchor_left = 0.08
	_dlg_panel.anchor_right = 0.92
	_dlg_panel.anchor_top = 1.0
	_dlg_panel.anchor_bottom = 1.0
	_dlg_panel.offset_top = -230
	_dlg_panel.offset_bottom = -28
	_dlg_panel.visible = false
	_ui_root.add_child(_dlg_panel)

	var dv: VBoxContainer = VBoxContainer.new()
	dv.add_theme_constant_override("separation", 12)
	_dlg_panel.add_child(dv)
	_dlg_speaker = Label.new()
	_dlg_speaker.add_theme_color_override("font_color", WuxiaTheme.GOLD_BRIGHT)
	_dlg_speaker.add_theme_font_size_override("font_size", 24)
	dv.add_child(_dlg_speaker)
	_dlg_text = Label.new()
	_dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dv.add_child(_dlg_text)
	_dlg_btn_box = HBoxContainer.new()
	_dlg_btn_box.alignment = BoxContainer.ALIGNMENT_END
	_dlg_btn_box.add_theme_constant_override("separation", 14)
	dv.add_child(_dlg_btn_box)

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
	ft.text = "渡口一诺（选船前将自动写入渡前存档 auto_pre_ferry）"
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
	rl.text = "把船让给伤者 · 守渡 (rescue)\n\n同伴：苏晚晴（隔岸施针）\n目标：第 4 声梆响时阿九气血 > 0\n可得：武当接头暗号 · 苏晚晴好感+40\n代价：错过下游账册与沈父手印"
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
	ll.text = "用船抢到下游 · 截账 (ledger)\n\n同伴：陆铮（近身绕侧）\n目标：第 4 声梆响前破防押匣人\n可得：洛阳票号拓印 · 陆铮好感+40\n代价：错过阿九口述的武当暗号"
	ll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	clv.add_child(ll)
	var bl: Button = Button.new()
	bl.text = "选择截账"
	bl.pressed.connect(func() -> void: _select_ferry_route("ledger"))
	clv.add_child(bl)

	# 队伍与经脉面板
	_party_modal = PanelContainer.new()
	_party_modal.anchor_left = 0.5
	_party_modal.anchor_right = 0.5
	_party_modal.anchor_top = 0.5
	_party_modal.anchor_bottom = 0.5
	_party_modal.offset_left = -460
	_party_modal.offset_right = 460
	_party_modal.offset_top = -270
	_party_modal.offset_bottom = 270
	_party_modal.visible = false
	_ui_root.add_child(_party_modal)
	_party_body = VBoxContainer.new()
	_party_body.add_theme_constant_override("separation", 10)
	_party_modal.add_child(_party_body)

	# 存档面板
	_save_modal = PanelContainer.new()
	_save_modal.anchor_left = 0.5
	_save_modal.anchor_right = 0.5
	_save_modal.anchor_top = 0.5
	_save_modal.anchor_bottom = 0.5
	_save_modal.offset_left = -380
	_save_modal.offset_right = 380
	_save_modal.offset_top = -170
	_save_modal.offset_bottom = 170
	_save_modal.visible = false
	_ui_root.add_child(_save_modal)
	_save_body = VBoxContainer.new()
	_save_body.add_theme_constant_override("separation", 14)
	_save_modal.add_child(_save_body)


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
