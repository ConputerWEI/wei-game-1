extends Node

## 游戏根场景控制器：统一管理场景切换、固定主角与开局路线、HUD、对白框、渡口二选一、队伍经脉与存档面板。

const SCENE_PATHS: Dictionary = {
	"wudang": preload("res://world/wudang.tscn"),
	"posthouse": preload("res://world/posthouse.tscn"),
	"post_battle": preload("res://world/qixi_bamboo.tscn"),
	"qixi_town": preload("res://world/qixi_town.tscn"),
	"qixi_bamboo": preload("res://world/qixi_bamboo.tscn"),
	"world_map_mini": preload("res://world/world_map_mini.tscn")
}

var _world_container: Node
var _current_scene: Node
var _ferry_stage: Node3D
var _workshop: Node3D
var _waiting_room: Control
var _prepare_in := 0.0
var _atlas: Control
var _paused_scene: Node
var _origin := ""
var _ui_root: Control

const Scroll := preload("res://ui/scroll.gd")
var _title_overlay: PanelContainer
var _mentor := preload("res://world/mentor_duel.gd").new()
var _drill := preload("res://world/first_drill.gd").new()
var _teach_first_fight := false
var _intro := preload("res://world/night_opening.gd").new()
var _arts_panel := preload("res://world/arts_panel.gd").new()
var _hero_panel := preload("res://world/hero_panel.gd").new()
const Ink := preload("res://ui/ink.gd")
var _hud_bar := preload("res://ui/journey_hud.gd").new()
var _place_title := preload("res://ui/place_title.gd").new()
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

var _directed := false
var _departing := false
var _lead_time := 0.0
var _reading_time := 0.0
var _choice_age := 0.0
var _ferry_modal: PanelContainer
var _party_modal: PanelContainer
var _party_body: VBoxContainer
var _save_modal: PanelContainer
var _save_body: VBoxContainer


# 限制高分屏上景深与街景的离屏像素数。名牌、立绘、纸面 UI 仍用原生画布。
func _fit_world_buffer() -> void:
	var window := get_window()
	if not window or window.size.y <= 0:
		return
	var ratio := clampf(1224.0 / window.size.y, 0.60, 1.0)
	if "--native-world" in OS.get_cmdline_user_args():
		ratio = 1.0
	if not is_equal_approx(window.scaling_3d_scale, ratio):
		window.scaling_3d_scale = ratio


# 标题背后的青溪镇已有相机和环境，渡口仍用独立视口。
func _prepare_ferry() -> void:
	_ferry_stage = SCENE_PATHS.qixi_bamboo.instantiate()
	_ferry_stage.warming = true
	_ferry_stage.process_mode = Node.PROCESS_MODE_DISABLED
	var warmup := SubViewport.new()
	warmup.size = Vector2i(192,108)
	warmup.own_world_3d = true
	warmup.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(warmup)
	warmup.add_child(_ferry_stage)


# 驿馆是纯画布，主世界此时没有其他相机。在对白期间一次搭好院子，
# 开战时无需整棵棋盘换世界。隐藏的 CanvasLayer 与相机要分别停用。
func _prepare_workshop() -> void:
	_prepare_in = 0.0
	if _workshop:
		return
	_workshop = SCENE_PATHS.post_battle.instantiate()
	_workshop.chapter_battle = true
	_workshop.warming = true
	_workshop.process_mode = Node.PROCESS_MODE_DISABLED
	_world_container.add_child(_workshop)
	_workshop._battle_ui.hide()
	_workshop.camera.clear_current(false)
	_workshop._battle_root.show()
	for part: String in ["cart", "rope", "whistle"]:
		preload("res://world/workshop_props.gd").sprite(part)


func _forget_workshop() -> void:
	_prepare_in = 0.0
	if _workshop:
		_world_container.remove_child(_workshop)
		_workshop.queue_free()
		_workshop = null


func _enter_workshop() -> void:
	# 到这里战前档已经落盘。快进跳过准备期也走同一条启动路径。
	_prepare_workshop()
	_waiting_room = _current_scene as Control
	_waiting_room.set_input_locked(true)
	_waiting_room.process_mode = Node.PROCESS_MODE_DISABLED
	_waiting_room.hide()
	_current_scene = _workshop
	_workshop = null
	_current_scene.warming = false
	_current_scene.process_mode = Node.PROCESS_MODE_INHERIT
	_current_scene.show()
	_current_scene.camera.make_current()
	_current_scene.start_ferry_battle("rescue" if GameState.deployed_ally() == "ally_su" else "ledger")
	_refresh_hud()


func _ready() -> void:
	_fit_world_buffer()
	get_window().size_changed.connect(_fit_world_buffer)
	_prepare_ferry()
	Hd2dActor.warm_gaits()
	preload("res://world/posthouse.gd").prepare_tables()
	_ensure_input_actions()
	_world_container = Node.new()
	_world_container.name = "WorldContainer"
	add_child(_world_container)

	# 舆图单独盖在街景层之上。原场景不退树，关图后能接着走路或继续一句话。
	var map_layer := CanvasLayer.new()
	map_layer.layer = 6
	add_child(map_layer)
	_atlas = SCENE_PATHS.world_map_mini.instantiate()
	_atlas.hide()
	_atlas.process_mode = Node.PROCESS_MODE_DISABLED
	_atlas.return_requested.connect(_close_atlas)
	_atlas.wudang_requested.connect(GameState.enter_wudang)
	map_layer.add_child(_atlas)
	_build_ui_layer()
	if DisplayServer.get_name() != "headless":
		# 标题横卷遮住舆图。先排一次整幅图的字形、山水和按钮，下一帧即可收起。
		_atlas.unfold("qixi_town","main")
		_atlas.set_input_locked(true)
		# 让首次创建铜钟纹理与灯架、字体图集的工作在标题首帧完成，走到钟楼时复用。
		var primer := Control.new()
		primer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		primer.size = Vector2(320,240)
		_atlas.add_child(primer)
		# 小面积使用与武学页相同的立绘着色器，不打开面板或占用键鼠焦点。
		var proof := Sprite2D.new()
		proof.texture = preload("res://world/portraits.png")
		proof.hframes = 3
		proof.vframes = 3
		proof.position = Vector2(64,64)
		proof.scale = Vector2.ONE*0.1
		proof.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var ink := ShaderMaterial.new()
		ink.shader = preload("res://world/portrait.gdshader")
		proof.material = ink
		primer.add_child(proof)
		primer.draw.connect(_prime_pages.bind(primer),CONNECT_ONE_SHOT)
		RenderingServer.frame_post_draw.connect(primer.queue_free,CONNECT_ONE_SHOT)
		RenderingServer.frame_post_draw.connect(_hide_initial_atlas,CONNECT_ONE_SHOT)
	_connect_events()
	_switch_scene("qixi_town", "gate")
	_set_active_scene_locked(true)
	_refresh_hud()
	if "--perf-probe" in OS.get_cmdline_user_args():
		add_child(preload("res://world/perf_probe.gd").new())


func _prime_pages(c: Control) -> void:
	const Paint := preload("res://world/wudang_paint.gd")
	const Props := preload("res://world/tower_props.gd")
	c.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*0.17)
	Paint.Bell.draw(c,300,-1,false)
	Paint.Cast.lamp(c,Vector2(80,159),0,false,false)
	Props.objective(c,Vector2(172,162),0,false,false,false)
	c.draw_set_transform(Vector2.ZERO)
	# 首次查看卷宗时复用相同字号的字形缓存。
	for pt in [22,23,24,25,26,27,28,32,34,40]:
		Paint.Ink.write(c,Vector2(14,86),"武当山门 守渡截账 架势 123",pt,Paint.GOLD,-1,true)
		Paint.Ink.write(c,Vector2(14,86),"江湖纪事 合卷 随手记",pt)
	# 题签、追踪键与卷首字号跟各自面板一致，避免翻页时才建立独立的字号图集。
	Paint.Ink.write(c,Vector2(0,124),"江湖纪事 不许鸣的钟 第七碗素面",33,Paint.GOLD)
	Paint.Ink.write(c,Vector2(0,163),"点选追踪 ↑ ↓ 选择 E 确定 J 合卷　「青溪留评」",23,Paint.GOLD,-1,true)
	Paint.Ink.write(c,Vector2(0,173),"守渡救人 截账夺印 驿簿藏名具保 武当钟楼 架势气血上限",25,Paint.GOLD,-1,true)
	Paint.Ink.write(c,Vector2(0,180),"两式上阵 拨雨推离 叩门破守 缴杆 归帆侧击 半响钟 削架",22,Paint.GOLD,-1,true)
	c.draw_string(WuxiaTheme.serif_font(),Vector2(0,131),"武学 随身招式 招式谱 其余武学",HORIZONTAL_ALIGNMENT_LEFT,-1,36)
	_hud_bar.prime_pages(c)
	_arts_panel.prime_pages(c)


func _hide_initial_atlas() -> void:
	if _current_scene != _atlas:
		_atlas.hide()


func _process(delta: float) -> void:
	if _intro.visible:
		return
	if _prepare_in > 0 and _current_scene != _atlas:
		_prepare_in -= delta
		if _prepare_in <= 0:
			_prepare_workshop()
	if _workshop and _current_scene != _atlas:
		_workshop.prepare_cast()
		# 确定战术后先在不透明的作坊画布后准备 3D。资源已在树上，
		# 此时尚不启用战斗和输入。战前存档失败时立即退回纯画布。
		if not _current_scene._pending.is_empty() and not _workshop.camera.current:
			_workshop.camera.make_current()
		elif _current_scene._pending.is_empty() and _workshop.camera.current:
			_workshop.camera.clear_current(false)
	if _current_scene == _atlas and _paused_scene != null:
		_place_title.visit(_paused_scene,_origin,0.0,true)
	elif _title_overlay.visible or _on_board() or (GameState.current_map == "wudang" and _current_scene.line in ["reveal","raid","held","chased"]):
		if _place_title.visible:
			_place_title.clear()
	else:
		# 可走动时才触发区域。剧情对白可与上方题字共存，菜单和舆图不叠字。
		var covered := _hud_bar.reading() or _arts_panel.visible or _hero_panel.visible or _ferry_modal.visible or _party_modal.visible or _save_modal.visible
		_place_title.visit(_current_scene,GameState.current_map,delta,covered)
	if _dlg_panel.visible:
		if _dialogue.deciding:
			_choice_age += delta
		elif _lead_time > 0.0:
			_lead_time -= delta
			if _lead_time <= 0.0:
				_dialogue.modulate.a = 1.0
		elif _directed and GameState.auto_read and (get_window().has_focus() or DisplayServer.get_name() == "headless" or OS.has_feature("movie")):
			_reading_time -= delta
			if _reading_time <= 0.0:
				_advance_dialogue()
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_label != null:
			_toast_label.visible = false


func _overlay_open() -> bool:
	return _mentor.visible or _drill.visible or (_current_scene != null and _current_scene.has_method("speaking") and _current_scene.speaking()) or _intro.visible or (_current_scene == _atlas and _atlas != null and _atlas._events.active()) or _departing or _hud_bar.reading() or _arts_panel.visible or _hero_panel.visible or _dlg_panel.visible or _ferry_modal.visible or _party_modal.visible or _save_modal.visible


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
	var code: int = (event.keycode if event.keycode else event.physical_keycode) if event is InputEventKey else 0
	if _departing:
		if event.is_action_pressed("interact") or (code == KEY_F and event.is_pressed() and not event.is_echo()):
			_current_scene.skip_departure()
			get_viewport().set_input_as_handled()
		return
	if _dlg_panel.visible and _directed and event.is_pressed() and not event.is_echo():
		if code in [KEY_C, KEY_F]:
			get_viewport().set_input_as_handled()
			if code == KEY_C:
				GameState.auto_read = not GameState.auto_read
				_dialogue.queue_redraw()
			elif _dlg_choices.is_empty():
				_close_dialogue()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		if _dlg_panel.visible and _dialogue.deciding:
			var key: int = code
			if key in [KEY_LEFT,KEY_UP,KEY_RIGHT,KEY_DOWN]:
				_dialogue.select(_dialogue.selection+(-1 if key in [KEY_LEFT,KEY_UP] else 1))
			elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE] and _choice_age < 0.28:
				get_viewport().set_input_as_handled()
				return
			elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE]:
				(_dlg_btn_box.get_child(_dialogue.selection) as Button).pressed.emit()
			elif key >= KEY_1 and key < KEY_1 + _dlg_btn_box.get_child_count():
				(_dlg_btn_box.get_child(key-KEY_1) as Button).pressed.emit()
			else:
				return
			get_viewport().set_input_as_handled()
			return
		if _hud_bar.reading():
			_hud_bar.navigate(code)
			get_viewport().set_input_as_handled()
			return
		if _hud_bar.visible and code == KEY_F8 and _current_scene.has_method("toggle_depth"):
			_show_toast("景深开启" if _current_scene.toggle_depth() else "景深关闭")
			get_viewport().set_input_as_handled()
			return
		if _hud_bar.visible and code in [KEY_J,KEY_P,KEY_G,KEY_ESCAPE]:
			_shortcut({KEY_J:3,KEY_P:2,KEY_G:4,KEY_ESCAPE:5}[code])
			get_viewport().set_input_as_handled()
			return
		if code == KEY_ESCAPE and (_party_modal.visible or _save_modal.visible):
			_close_book()
			get_viewport().set_input_as_handled()
			return
		if code == KEY_T and _arts_panel.visible:
			_arts_panel.practice()
			get_viewport().set_input_as_handled()
			return
		if code == KEY_K and _arts_panel.visible and _arts_panel._lesson.visible:
			_arts_panel._return_to_book()
			get_viewport().set_input_as_handled()
			return
		if code in [KEY_ESCAPE, KEY_K, KEY_I] and (_arts_panel.visible or _hero_panel.visible):
			if _arts_panel.visible:
				_arts_panel.close()
			else:
				_hero_panel.close()
			get_viewport().set_input_as_handled()
			return
		if code in [KEY_K, KEY_I] and not _title_overlay.visible:
			_open_sheet(_arts_panel if code == KEY_K else _hero_panel)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo and code == KEY_M:
		_show_toast("配乐开启" if BattleAudio.toggle_music() else "配乐关闭")
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and code == KEY_F11:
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
		if _dialogue.deciding:
			if _choice_age < 0.28:
				return
			(_dlg_btn_box.get_child(_dialogue.selection) as Button).pressed.emit()
		else:
			_advance_dialogue()


func _connect_events() -> void:
	EventBus.dialogue_requested.connect(_on_dialogue_requested)
	EventBus.scene_change_requested.connect(_switch_scene)
	EventBus.state_changed.connect(_refresh_hud)
	EventBus.toast_requested.connect(_show_toast)
	EventBus.save_notice.connect(_show_toast)
	EventBus.ferry_choice_requested.connect(_begin_ferry_dialogue)


func _open_atlas() -> void:
	# 从旧档直接读入舆图时没有可恢复的现场。
	if _current_scene != null and _current_scene != _atlas:
		if GameState.current_map == "world_map_mini":
			_world_container.remove_child(_current_scene)
			_current_scene.queue_free()
		else:
			_paused_scene = _current_scene
			_origin = GameState.current_map
			_paused_scene.set_input_locked(true)
			_paused_scene.process_mode = Node.PROCESS_MODE_DISABLED
			_paused_scene.hide()
	_current_scene = _atlas
	GameState.current_map = "world_map_mini"
	_atlas.process_mode = Node.PROCESS_MODE_INHERIT
	_atlas.unfold(_origin,_hud_bar.track)
	_refresh_hud()


func _close_atlas() -> void:
	if _current_scene != _atlas:
		return
	if not _paused_scene:
		_switch_scene("qixi_town","gate" if GameState.quest_stage == "start" else "east_gate")
		return
	_atlas.hide()
	_atlas.process_mode = Node.PROCESS_MODE_DISABLED
	_current_scene = _paused_scene
	_paused_scene = null
	GameState.current_map = _origin
	_origin = ""
	_current_scene.process_mode = Node.PROCESS_MODE_INHERIT
	_current_scene.show()
	_current_scene.set_input_locked(false)
	_refresh_hud()


func _switch_scene(scene_id: String, spawn_id: String) -> void:
	_toast_label.hide()
	if not SCENE_PATHS.has(scene_id):
		return
	_departing = false
	if scene_id == "world_map_mini":
		if GameState.current_map == "world_map_mini":
			_forget_workshop() # 从存档直接读入舆图，不再保留原驿馆的布景。
		if _current_scene == _atlas:
			# 读盘替换了原先打开的地图，不能再接回读盘以前的现场。
			if _paused_scene:
				_world_container.remove_child(_paused_scene)
				_paused_scene.queue_free()
				_paused_scene = null
			_origin = ""
		_open_atlas()
		return
	if _current_scene == _atlas:
		_atlas.hide()
		_atlas.process_mode = Node.PROCESS_MODE_DISABLED
		_current_scene = _paused_scene
		_paused_scene = null
		_origin = ""
	if scene_id == "post_battle" and _current_scene is Control:
		_enter_workshop()
		return
	var victory: bool = _current_scene != null and _current_scene.has_method("start_ferry_battle") and _current_scene._battle_over and _current_scene._btn_return_town.visible
	_forget_workshop()
	if _current_scene != null:
		_world_container.remove_child(_current_scene)
		_current_scene.queue_free()
		_current_scene = null
	BattleAudio.fighting(false)
	if _waiting_room:
		var room := _waiting_room
		_waiting_room = null
		# 只有正常胜出才接回现场。重选战术依照 auto_workshop 重读战前页。
		if scene_id == "posthouse" and GameState.chapter.get("stage") == "sign":
			_current_scene = room
			room.process_mode = Node.PROCESS_MODE_INHERIT
			room.set_input_locked(false)
			room.show()
			_refresh_hud()
			if victory:
				_study_toast()
			return
		_world_container.remove_child(room)
		room.queue_free()
	var packed: PackedScene = SCENE_PATHS[scene_id] as PackedScene
	if packed == null:
		return
	if scene_id == "qixi_bamboo" and _ferry_stage:
		_current_scene = _ferry_stage
		_ferry_stage = null
		var warmup := _current_scene.get_parent()
		warmup.remove_child(_current_scene)
		warmup.queue_free()
		_current_scene.warming = false
		_current_scene.process_mode = Node.PROCESS_MODE_INHERIT
		_current_scene.request_ready()
	else:
		_current_scene = packed.instantiate()
	if scene_id == "post_battle":
		_current_scene.chapter_battle = true
	elif scene_id == "posthouse" and GameState.chapter.get("tactic", "") == "":
		_prepare_in = 0.45
	GameState.current_map = "posthouse" if scene_id == "post_battle" else scene_id
	_world_container.add_child(_current_scene)
	if scene_id == "qixi_town":
		_current_scene.mentor_requested.connect(_begin_mentor)
	if scene_id == "posthouse":
		_current_scene.practice_requested.connect(_practice_in_yard)
	if _current_scene.has_method("place_player_at"):
		_current_scene.call("place_player_at", spawn_id)
	_refresh_hud()
	if victory and scene_id == "qixi_town":
		_study_toast()


func _begin_mentor(actor_id: String, session: Dictionary, teaching: bool) -> void:
	if _mentor.visible or GameState.current_map != "qixi_town":
		return
	_toast_label.hide()
	_mentor.finished.connect(_finish_mentor.bind(_current_scene,actor_id,teaching),CONNECT_ONE_SHOT)
	_mentor.teaching = teaching
	_mentor.begin(session)
	_set_active_scene_locked(true)


func _finish_mentor(outcome: String, town: Node, actor_id: String, teaching: bool) -> void:
	if town != _current_scene:
		return
	_set_active_scene_locked(false)
	town.finish_mentor(actor_id,outcome,teaching)


func _practice_in_yard() -> void:
	if not _can_leave_scene() or GameState.current_map != "posthouse" or GameState.chapter.stage != "plan":
		return
	_open_sheet(_arts_panel)
	_arts_panel.practice()


func _study_toast() -> void:
	var notes := GameState.last_study()
	var marks := PackedStringArray()
	for skill: String in notes:
		marks.append("%s +%d" % [DataLoader.martial_arts[skill].name,notes[skill]])
	_show_toast("此战研习　%s　·　K 看心得" % "　".join(marks) if not marks.is_empty() else "此战未以随身招式命中敌手　·　K 可试招")
	_toast_timer = 4.6


func _set_active_scene_locked(locked: bool) -> void:
	_sync_hud_visibility()
	if _current_scene != null and _current_scene.has_method("set_input_locked"):
		_current_scene.call("set_input_locked", locked)


func _sync_hud_visibility() -> void:
	_hud_bar.visible = not _title_overlay.visible and not _on_board() and GameState.current_map != "world_map_mini" and (not _overlay_open() or _hud_bar.reading())


func _refresh_hud() -> void:
	if _toast_label and (GameState.tower_active or (GameState.current_map == "wudang" and _overlay_open())):
		_toast_label.hide()
	_sync_hud_visibility()
	if GameState.current_map == "posthouse" and _current_scene is Control and _current_scene.has_method("refresh_from_state"):
		_current_scene.refresh_from_state()
	_hud_bar.refresh(_current_scene)


func _shortcut(index: int) -> void:
	if not _hud_bar.visible or not _can_leave_scene():
		return
	match index:
		0: _open_sheet(_hero_panel)
		1: _open_sheet(_arts_panel)
		2: _open_party_modal()
		3: _hud_bar.open_book()
		4: _switch_scene("world_map_mini","")
		5: _open_save_modal()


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
	_directed = payload.get("directed",false) and _dlg_choices.is_empty()
	_dialogue.directed = _directed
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
	_choice_age = 0.0
	_lead_time = 0.0
	_reading_time = clampf(0.51 + _dlg_lines[_dlg_index].length() / 8.0, 1.33, 9.2)
	if _directed:
		if _current_scene.has_method("stage_beat"):
			_lead_time = _current_scene.stage_beat(cue.key, cue.index)
		elif cue.index == 0 and _current_scene.has_method("story_beat"):
			_current_scene.story_beat(cue.key)
			if cue.key in ["e05_arrow","e05_oar"]:
				_lead_time = 0.52
	_dialogue.modulate.a = 0.0 if _lead_time > 0 else 1.0
	_dialogue.present(cue.who, _dlg_speakers[_dlg_index], _dlg_lines[_dlg_index], cue.key, cue.index)
	for child: Node in _dlg_btn_box.get_children():
		_dlg_btn_box.remove_child(child)
		child.queue_free()

	_dialogue.prepare(_dlg_index == _dlg_lines.size()-1 and not _dlg_choices.is_empty())
	if _dlg_index < _dlg_lines.size() - 1:
		var btn_next: Button = Button.new()
		btn_next.text = "继续"
		btn_next.pressed.connect(_advance_dialogue)
		_dialogue.add_option(btn_next)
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
			_dialogue.add_option(b)
	else:
		var btn_close: Button = Button.new()
		btn_close.text = "知道了"
		btn_close.pressed.connect(_close_dialogue)
		_dialogue.add_option(btn_close)


func _advance_dialogue() -> void:
	if not _dlg_panel.visible:
		return
	if _dlg_index < _dlg_lines.size() - 1:
		_dlg_index += 1
		_render_dialogue_line()
	elif _dlg_choices.is_empty():
		_close_dialogue()


func _close_dialogue() -> void:
	if not _dlg_panel.visible:
		return
	var taught := _directed and _expressions.any(func(beat: Dictionary) -> bool: return beat.key == "e04_ambush_jade")
	_directed = false
	_lead_time = 0
	_dialogue.modulate.a = 1.0
	var finish: Callable = _dlg_finished
	_dlg_cues.clear()
	_dlg_finished = Callable()
	_dialogue.stop()
	BattleAudio.reading(false)
	_dlg_panel.visible = false
	_set_active_scene_locked(false)
	if finish.is_valid():
		finish.call()
	if taught and "skill_guifan" in GameState.learned_skills:
		_show_toast("习得「归帆」")
		_toast_timer = 5.0


func _begin_ferry_dialogue() -> void:
	if _overlay_open() or GameState.current_map != "qixi_bamboo":
		return
	if GameState.quest_stage != "ambush_done":
		_open_ferry_modal()
		return
	var ids: Array[String] = []
	if GameState.flags.umbrella_clue and DataLoader.dialogues.has("e05_pole"):
		ids.append_array(["e05_recognize","e05_pole"])
	if DataLoader.dialogues.has("e05_paper"):
		if GameState.flags.get("bowl_clue",false):
			ids.append("e05_children")
		match GameState.flags.get("first_question",""):
			"e01_ask_paper": ids.append("e05_paper")
			"e01_ask_hand": ids.append("e05_hand")
	ids.append("e05_ferry_intro")
	# 内置旧数据只有合并版对白。正式表按人物和支线状态分别选句。
	if DataLoader.data_source == "generated_json":
		if GameState.flags.q_herb_done:
			ids.append("e05_herb")
		match GameState.flags.get("post_response",""):
			"bind": ids.append("e05_bind")
			"parry": ids.append("e05_wrist")
		ids.append("e05_su")
		ids.append("e05_lu")
		if GameState.flags.q_spear_done:
			ids.append("e05_spear")
		ids.append_array(["e05_ajiu", "e05_answer"])
		if DataLoader.dialogues.has("e05_arrow"):
			ids.append("e05_arrow")
		ids.append("e05_oar")
	_on_dialogue_requested({"dialogue_ids": ids, "directed": true, "on_finish": _open_ferry_modal})


func _open_ferry_modal() -> void:
	if _overlay_open():
		return
	if GameState.quest_stage != "ambush_done":
		_show_toast("当前阶段不在选船节点（若需重选请读取渡前自动档）。")
		return
	_ferry_modal.visible = true
	_set_active_scene_locked(true)


func _select_ferry_route(choice: String) -> void:
	if not _ferry_modal.visible or _departing:
		return
	var tactic := ""
	if GameState.flags.umbrella_clue:
		tactic = "canvas" if choice == "rescue" else "rope"
	# 先写渡前档。保存失败时仍在原地，不演出已经离岸的假象。
	# 选船前的手动存档保留初学资格。战败读回的渡前档不再强制重演。
	_teach_first_fight = GameState.flags.get("first_drill_pending",false) == true
	GameState.flags.erase("first_drill_pending")
	var res: Dictionary = GameState.choose_ferry_route(choice, tactic)
	if not bool(res.get("ok", false)):
		if _teach_first_fight:
			GameState.flags["first_drill_pending"] = true
		_teach_first_fight = false
		_ferry_modal.hide()
		_show_toast("选船失败：" + str(res.get("error_code", "")))
		_set_active_scene_locked(false)
		return
	_departing = true
	_ferry_modal.hide()
	_set_active_scene_locked(true)
	_current_scene.depart(choice, _arrive.bind(_current_scene,choice))


func _arrive(dock: Node, choice: String) -> void:
	if dock != _current_scene or not _departing:
		return
	_departing = false
	dock.start_ferry_battle(choice)
	if _teach_first_fight:
		_teach_first_fight = false
		dock.process_mode = Node.PROCESS_MODE_DISABLED
		_drill.finished.connect(_resume_ferry.bind(dock),CONNECT_ONE_SHOT)
		_drill.begin()
	_sync_hud_visibility()


func _resume_ferry(automate: bool, dock: Node) -> void:
	if dock != _current_scene:
		return
	dock.process_mode = Node.PROCESS_MODE_INHERIT
	if automate and not dock._auto_enabled:
		dock._toggle_auto()
	_sync_hud_visibility()


func _close_book() -> void:
	_party_modal.hide()
	_save_modal.hide()
	_title_overlay.set_process_unhandled_input(true)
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
	_title_overlay.set_process_unhandled_input(false)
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
	var slots := {"auto_pre_ferry":"雁回渡 · 战前","auto_workshop":"三汊驿 · 战前",GameState.AUTO_ROAD_SLOT:"听钟岭 · 归途","auto_tower":"武当山 · 战前","slot_1":"手动存档 · 一","slot_2":"手动存档 · 二"}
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
	_save_body.add_child(Scroll.caption("三次战前、听钟岭归途各有一份自动档。F5 快存、F9 快读使用手动存档一。",22,Scroll.UMBER))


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

	_ui_root.add_child(_hud_bar)
	_hud_bar.hide()
	_hud_bar.shortcut.connect(_shortcut)
	_hud_bar.book_opened.connect(_set_active_scene_locked)
	_hud_bar.coach.pressed.connect(func() -> void:
		if _can_leave_scene() and "item_road" in GameState.inventory:
			if GameState.current_map == "posthouse":
				_switch_scene("qixi_town","inn")
			else:
				GameState.enter_posthouse()
	)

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
	_ui_root.add_child(_place_title)
	_place_title.visibility_changed.connect(func() -> void:
		_toast_label.position.y = 138 if _place_title.visible else 78
	)

	var front := preload("res://ui/front_page.gd").new()
	_title_overlay = front
	_ui_root.add_child(front)
	front.chosen.connect(_start_at)
	_ui_root.add_child(_intro)
	_intro.finished.connect(_arrive_in_town)
	# 底部对白面板
	_dialogue.advance.connect(_advance_dialogue)
	_dlg_panel = _dialogue
	_dialogue.visible = false
	_ui_root.add_child(_dialogue)
	_dlg_speaker = _dialogue.speaker
	_dlg_text = _dialogue.words
	_dlg_btn_box = _dialogue.buttons

	var ferry := preload("res://ui/ferry_choice.gd").new()
	_ferry_modal = ferry
	ferry.hide()
	_ui_root.add_child(ferry)
	ferry.picked.connect(_select_ferry_route)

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
	Scroll.dialog(_save_modal,1150,784)
	_party_body = VBoxContainer.new()
	_party_body.add_theme_constant_override("separation",14)
	_party_modal.add_child(_party_body)
	_save_body = VBoxContainer.new()
	_save_body.add_theme_constant_override("separation",14)
	_save_modal.add_child(_save_body)
	for sheet: Control in [_arts_panel, _hero_panel]:
		_ui_root.add_child(sheet)
		sheet.closed.connect(_set_active_scene_locked.bind(false))
	_ui_root.add_child(_mentor)
	_ui_root.add_child(_drill)
	for sheet: Control in [_arts_panel,_hero_panel,_save_modal,_party_modal,_dlg_panel,_ferry_modal]:
		sheet.visibility_changed.connect(_sync_hud_visibility)


func _start_at(index: int) -> void:
	if not _title_overlay.visible or _overlay_open():
		return
	_hide_initial_atlas()
	_hud_bar.track = "main"
	match index:
		0:
			GameState.reset_new_game()
			GameState.flags["first_drill_pending"] = true
			# 标题期间已建立并锁住青溪镇。复用材质、屋面、人物和相机，
			# 避免第一次按下「踏入青溪镇」时拆掉整个世界又重新装载。
			_current_scene.place_player_at("gate")
			_toast_label.hide()
			_intro.start()
			_title_overlay.hide()
			_sync_hud_visibility()
		1:
			_open_save_modal()
		6,7:
			_title_overlay.hide()
			if not GameState.enter_wudang("rescue" if index == 6 else "ledger"):
				_title_overlay.show()
				_show_toast("武当案卷未能打开，请检查游戏资源。")
		2,3:
			_start_chapter("rescue" if index == 2 else "ledger")


func _arrive_in_town() -> void:
	_current_scene.enter_street()
	_set_active_scene_locked(false)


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
		"toggle_combat_mode": [KEY_T],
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
