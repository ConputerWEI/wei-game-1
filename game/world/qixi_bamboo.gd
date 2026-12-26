extends Node3D

## HD-2D 青溪竹林与雁回渡口 + 可玩 12×8 双模式战棋场。
## 坐标规则严格对齐 docs/03_序章_雁回渡.md：左上角 (1,1)，向右向下递增；
## 第 6 列为浅河，仅第 3 / 4 / 6 行可过（第 4 行近桥、第 6 行绕侧）。

const Scroll := preload("res://ui/scroll.gd")
const DockDirector := preload("res://world/dock_director.gd")
const Ink := preload("res://ui/ink.gd")
const DOCK_PATH := Vector3(-6.8,0,-1.32)
const DOCK_SPEED := 4.65
const Grid = preload("res://combat/battle_grid.gd")
const Combat = preload("res://combat/combat_math.gd")
const Notes := preload("res://systems/victory_notes.gd")
const DIRECTIONS := {Vector2i.UP: "↑", Vector2i.DOWN: "↓", Vector2i.LEFT: "←", Vector2i.RIGHT: "→"}
var _effects := preload("res://world/battle_feedback.gd").new()
var _highlighted := {}
var _assist_ready := true
var _victory_wait: Tween
var _study_attempt: Notes
var _grid: Grid
var _grid_w: int = 12
var _grid_h: int = 8
const TILE_SIZE: float = 1.65
var _river_col: int = 6
var _crossings: Array[int] = [3, 4, 6]
const Clock = preload("res://combat/combat_controller.gd")
var _clock := Clock.new()
const MOVE_RANGE: int = 3

var camera: Camera3D
var _battle_root: Node3D
var _dock_root: Node3D
var _dock_cast: DockDirector
var _battle_ui: Control
var _dock_ui: Control

# 只复用不变的资源。格子位置、颜色和高亮记录均归各战场实例所有。
const TILE_KINDS := ["grass", "bridge", "water"]
static var _tile_shape: BoxMesh
static var _tile_materials: Dictionary[String, ShaderMaterial] = {}
var _tile_batches: Dictionary[Vector2i, MultiMesh] = {}
var _tile_slots: Dictionary[Vector2i, int] = {}
var _linear_tints: bool = false
var _active_tint: Color
var _unit_actors: Dictionary = {} # unit_id -> Hd2dActor
var _telegraph_line: MeshInstance3D
const BASIC_HIT := {"name": "普攻", "range": 1, "damage": 24, "posture": 20, "push": 0}
const GUARD_CELL := Vector2i(5,4)
const BOLT_DAMAGE := 25
const GUARD_DAMAGE := 16
var _guard_ring: MeshInstance3D
var _guard_hint: Label
var _guarded := false
var _guard_name := ""
var _herb_sprite: Sprite3D

var _in_battle: bool = false
var _battle_route: String = ""
var _bonuses: Dictionary = {}
var _canvas_ready: bool = false
var _bandaged := false
var _units: Array[Dictionary] = []
var _turn_moved: bool = false
var _selected_skill: String = "attack"
var _reachable_cells: Array[Vector2i] = []
var _battle_over: bool = false
var _rt_accum: float = 0.0

var _hud_title: Label
var _hud_stats: Label
var _hud_log: Label
var _btn_mode: Button
const Tactics := preload("res://combat/auto_tactics.gd")
var _btn_auto := Button.new()
var _btn_help := Button.new()
var _help := Control.new()
var _auto_enabled := false
var _auto_delay := 0.0
var _intent := Label.new()
var _last_impact := 0.0
var _buffered := {}
var _skill_bar: HBoxContainer
var _skill_buttons: Dictionary[String, Button] = {}
var _end_modal: PanelContainer
var _end_text: Label
var _btn_retry: Button
var _btn_reload_auto: Button
var _btn_return_town: Button
var _btn_herb: Button
var _btn_qin: Button
var _btn_path: Button
var _dock_near: Button
var _dock_tip := Button.new()
var _dock_walking := false
var _dock_release := false


# 标题画面准备无状态的场地，只在真实入场时绑定任务、角色和信号。
var warming := false
var chapter_battle := false
var _fittings := 0
var _shown_pins := 0
var _saddle := false
var _markers: Array[MeshInstance3D] = []
var _character := preload("res://world/combat_vitals.gd").new()
var _order := Label.new()
var _hotkeys: Array[String] = []
var _wait: Button
var _guard := Button.new()
var _manual_skills: Dictionary[String, String] = {}
const CURSOR_STEPS := {
	KEY_D: Vector2i.RIGHT, KEY_RIGHT: Vector2i.RIGHT,
	KEY_A: Vector2i.LEFT, KEY_LEFT: Vector2i.LEFT,
	KEY_W: Vector2i.UP, KEY_UP: Vector2i.UP,
	KEY_S: Vector2i.DOWN, KEY_DOWN: Vector2i.DOWN
}
var _last_hover := Vector2i(-2,-2)
var _keyboard_cursor := false
var _cursor: MeshInstance3D
var _workshop_floor: ShaderMaterial


func _ready() -> void:
	if not _battle_root:
		_build_stage()
	if warming:
		_dock_ui.visible = false
		if chapter_battle:
			_battle_ui.hide()
			_end_modal.hide()
			_battle_root.hide()
			return
		# 渡口的舢板、岸边和来客与棋盘一起搭好。此时任务、采药、长枪均未绑定。
		_build_dock_scene()
		_battle_root.visible = true
		# 标题背后的独立视口只画一帧，先排版棋盘和战果，避免第一次弹窗才初始化。
		_battle_ui.show()
		_end_text.text = "守渡 · 船离了岸\n阿九隔水喊道：「沈大哥，回陶记等我！」"
		_end_modal.show()
		return
	_end_modal.hide()
	_battle_ui.hide()
	_battle_root.visible = false
	_dock_ui.visible = true
	if chapter_battle:
		start_ferry_battle("rescue" if GameState.deployed_ally() == "ally_su" else "ledger")
		return
	var battle_entry := GameState.quest_stage == "ferry_chosen" and not GameState.ferry_choice.is_empty()
	if not battle_entry:
		if not _dock_root:
			_build_dock_scene()
		# 标题画面与进渡口之间可能还枪或读取别的档。
		_dock_cast._lu.set_stance(Hd2dActor.FRAMES.ally_lu if GameState.flags.get("q_spear_done",false) else Hd2dActor.SABER)
	EventBus.state_changed.connect(_refresh_dock_ui)
	_refresh_dock_ui()
	if battle_entry:
		start_ferry_battle(GameState.ferry_choice)


func _build_stage() -> void:
	var area: Dictionary = DataLoader.maps.get("qixi_bamboo", {}).get("battle", {})
	if not area.is_empty():
		_grid_w = int(area.width)
		_grid_h = int(area.height)
		_river_col = int(area.river)
		_crossings.clear()
		for row: Variant in area.crossings:
			_crossings.append(int(row))
	if chapter_battle:
		_river_col = -1
		_clock.max_gongs = 5
	var obstacles := {}
	for y: int in range(1, _grid_h + 1):
		if not chapter_battle and not _crossings.has(y):
			obstacles[Vector2i(_river_col, y)] = true
	_grid = Grid.new(Vector2i(_grid_w, _grid_h), obstacles)
	_build_environment()
	var bank := preload("res://world/qixi_street.gd").new()
	add_child(bank)
	bank.riverbank()
	if chapter_battle:
		bank.workshop()
	_build_battle_grid()
	_build_ui()


func set_input_locked(locked: bool) -> void:
	if _dock_ui != null and not _in_battle:
		_dock_ui.visible = not locked
		if _dock_cast:
			_stop_dock_walk()
			if locked:
				_dock_cast._qin.set_highlighted(false)
				for actor: Hd2dActor in [_dock_cast._qin,_dock_cast._lu,_dock_cast._su,_dock_cast._ajiu]:
					actor.sprite.transparency = 0
			else:
				_dock_release = not _dock_axis().is_zero_approx()
				_layout_dock()


func story_beat(id: String) -> void:
	if _dock_cast and not _in_battle:
		_dock_cast.story_beat(id)


func depart(choice: String, done: Callable) -> void:
	if _in_battle:
		return
	if _dock_cast:
		_dock_cast.depart(choice, done)
	elif done.is_valid():
		done.call()


func skip_departure() -> void:
	if _dock_cast:
		_dock_cast.skip_departure()


func _refresh_dock_ui() -> void:
	if _herb_sprite == null:
		return
	var got := bool(GameState.flags.get("q_herb_collected",false))
	_herb_sprite.visible = not got
	_btn_herb.visible = not got
	_btn_herb.disabled = got
	# 事后重返竹林仍能寻药和回镇，不再把已经离岸的船当成任务入口。
	_btn_qin.visible = GameState.quest_stage == "ambush_done"
	_layout_dock()


func _dock_axis() -> Vector2:
	return Input.get_vector("move_left","move_right","move_up","move_down")


func _dock_point(button: Button) -> Vector3:
	if button == _btn_herb:
		return Vector3(_herb_sprite.position.x,0,_herb_sprite.position.z)
	if button == _btn_path:
		return DOCK_PATH
	return _dock_cast._qin.position


func _stop_dock_walk() -> void:
	if _dock_walking and _dock_cast:
		_dock_cast._hero.walk(Vector3.ZERO,0)
	_dock_walking = false


func _on_bank(p: Vector3) -> bool:
	# 东沿河，南北为石堆与篱笆。先走横轴再走纵轴，贴着人和物可以绕开。
	if p.x < -6.42 or p.x > 1.49 or p.z < -3.42 or p.z > 4.02:
		return false
	if (p.x > 0.89 and p.z > 3.24) or (p.x < -6.02 and p.z > -0.25 and p.z < 1.72):
		return false
	if _herb_sprite.visible and p.distance_squared_to(_dock_point(_btn_herb)) < 0.48:
		return false
	# 船沿、橹柄与船娘占同一条窄滩，问渡时留出并肩的一人宽。
	var gap := p-_dock_cast._qin.position
	if absf(gap.x) < 1.23 and absf(gap.z) < 2.68:
		return false
	for actor: Hd2dActor in [_dock_cast._su,_dock_cast._ajiu,_dock_cast._lu,_dock_cast._qin]:
		if p.distance_squared_to(actor.position) < 0.56:
			return false
	return true


func _walk_dock(delta: float) -> void:
	if not _dock_ui.visible or not _dock_cast or _dock_cast._hero.marching():
		return
	if not get_window().has_focus() and DisplayServer.get_name() != "headless" and not OS.has_feature("movie"):
		_stop_dock_walk()
		_dock_release = true
		return
	var axis := _dock_axis()
	if axis.is_zero_approx():
		_stop_dock_walk()
		_dock_release = false
		return
	if _dock_release:
		return
	var hero := _dock_cast._hero
	var before := hero.position
	var v := axis*DOCK_SPEED*minf(delta,0.05)
	if _on_bank(hero.position+Vector3.RIGHT*v.x):
		hero.position.x += v.x
	if _on_bank(hero.position+Vector3.BACK*v.y):
		hero.position.z += v.y
	if hero.position == before:
		_stop_dock_walk()
		return
	_dock_walking = true
	hero.walk((hero.position-before)/delta,delta)
	_update_dock_target()


func _use_dock(button: Button) -> void:
	if _in_battle or not _dock_cast or not _dock_ui.visible or not button.visible or button.disabled:
		return
	_stop_dock_walk()
	var hero := _dock_cast._hero
	hero.face_partner(_dock_point(button).x < hero.position.x)
	if button == _btn_path:
		EventBus.scene_change_requested.emit("world_map_mini","")
	elif button == _btn_qin:
		EventBus.ferry_choice_requested.emit()
	else:
		var result: Dictionary = GameState.submit_scene_event("q_herb_collect")
		if not result.get("dialogue_ids",[]).is_empty():
			EventBus.dialogue_requested.emit(DataLoader.get_dialogue("q_herb_collect",GameState.get_dialogue_vars()))


func _layout_dock() -> void:
	if not _dock_cast or not _herb_sprite or not _dock_ui.visible or not is_inside_tree():
		return
	_dock_cast._qin.name_label.visible = not _btn_qin.visible
	for button: Button in [_btn_qin,_btn_herb,_btn_path]:
		var foot := _dock_point(button)
		var h := 2.81 if button == _btn_qin else (1.48 if button == _btn_herb else 0.75)
		var tag := camera.unproject_position(foot+Vector3.UP*h)
		var bottom := camera.unproject_position(foot)
		var w := 179 if button == _btn_qin else 156
		# 同一按钮覆盖人物头顶题签和实体，固定镜头只在入场及分辨率变化时重投影。
		button.position = (tag-Vector2(w*0.5,29)).round()
		button.size = Vector2(w,ceilf(bottom.y-tag.y)+41)
	_update_dock_target()


func _update_dock_target() -> void:
	var at := _dock_cast._hero.position
	var closest: Button
	var best := INF
	for button: Button in [_btn_qin,_btn_herb,_btn_path]:
		if not button.visible:
			continue
		var d := at.distance_squared_to(_dock_point(button))
		var reach := 2.24 if button == _btn_qin else (1.65 if button == _btn_herb else 1.90)
		if d < best and d < reach*reach:
			best = d
			closest = button
	for actor: Hd2dActor in [_dock_cast._qin,_dock_cast._lu,_dock_cast._su,_dock_cast._ajiu]:
		var gap := actor.position-at
		if actor != _dock_cast._qin and _dock_cast._seen.is_empty():
			actor.name_label.visible = not (absf(gap.x)<0.96 and gap.z>1.25 and gap.z<4.1)
		var behind := gap.z > 0 and gap.z < 2.62
		actor.sprite.transparency = 0.67*(1-smoothstep(0.12,0.9,absf(gap.x)))*(1-smoothstep(1.82,2.62,gap.z)) if behind else 0.0
	_dock_cast._qin.set_highlighted(closest == _btn_qin)
	if closest != _dock_near:
		_dock_near = closest
		for button: Button in [_btn_qin,_btn_herb,_btn_path,_dock_tip]:
			button.queue_redraw()
	_dock_tip.visible = closest != null
	if closest:
		_dock_tip.position = (camera.unproject_position(at)+Vector2(-90,14)).round()


func _dock_marker(title: String) -> Button:
	var button := Button.new()
	Ink.bare(button)
	button.text = title
	button.pressed.connect(_use_dock.bind(button))
	button.draw.connect(_draw_dock_marker.bind(button))
	_dock_ui.add_child(button)
	return button


func _draw_dock_marker(button: Button) -> void:
	var active := button == _dock_near or button.is_hovered()
	var w := button.size.x
	var path := button == _btn_path
	var color := Ink.GOLD if active else Ink.SILK
	var title := "拾取药篓" if button == _btn_herb else button.text
	Ink.wash(button,Rect2(0,0,w,44),Ink.CINNABAR if active else Color("#1d201dd6"))
	Ink.write(button,Vector2(17 if path else 0,31),title,26,color,w-17 if path else w,true,2)
	if path:
		for i: int in 2:
			var a := Vector2(14+8*i,22)
			button.draw_polyline(PackedVector2Array([a+Vector2(8,-9),a,a+Vector2(8,9)]),Ink.GOLD,2.5,true)
	else:
		Ink.diamond(button,Vector2(w*0.5,46),8,Ink.CINNABAR,Ink.GOLD)
		Ink.rule(button,Vector2(w*0.5-10,43),-w*0.38)
		Ink.rule(button,Vector2(w*0.5+10,43),w*0.38)


func _draw_dock_tip() -> void:
	if not _dock_near:
		return
	var text := "问渡" if _dock_near == _btn_qin else ("拾药篓" if _dock_near == _btn_herb else "回舆图")
	Ink.wash(_dock_tip,Rect2(7,3,165,50),Color("#14120df0"))
	Ink.diamond(_dock_tip,Vector2(38,28),23,Ink.CINNABAR,Ink.GOLD)
	Ink.write(_dock_tip,Vector2(19,36),"E",23,Ink.SILK,38,true)
	Ink.write(_dock_tip,Vector2(58,37),text,27,Ink.GOLD,103)


func _spawn_cell(unit_id: String, fallback: Vector2i) -> Vector2i:
	var spawns: Dictionary = DataLoader.maps.get("qixi_bamboo", {}).get("battle", {}).get("spawns", {})
	var cell: Array = spawns.get(unit_id, [])
	return Vector2i(int(cell[0]), int(cell[1])) if cell.size() == 2 else fallback


func start_ferry_battle(route: String) -> void:
	_set_help(false)
	_study_attempt = Notes.new()
	BattleAudio.fighting(true)
	if _victory_wait != null:
		_victory_wait.kill()
	_effects.clear()
	_auto_enabled = false
	_buffered.clear()
	_auto_delay = 0.0
	_last_impact = 0.0
	_assist_ready = true
	_bonuses = GameState.combat_bonuses()
	_canvas_ready = GameState.ferry_tactic == "canvas"
	_in_battle = true
	_battle_route = route
	if _dock_root != null:
		_dock_root.visible = false
		if _dock_cast:
			_dock_cast.hide()
			_dock_cast.queue_free()
			_dock_cast = null
	_dock_ui.visible = false
	_battle_root.visible = true
	_battle_ui.visible = true
	_end_modal.visible = false

	_clock.reset(GameState.combat_mode)
	_turn_moved = false
	_selected_skill = "attack"
	_manual_skills.clear()
	_battle_over = false
	_rt_accum = 0.0

	_units.clear()
	_reachable_cells.clear()
	_bind_loadout()
	_last_hover = Vector2i(-2,-2)
	_cursor.hide()
	for old_id: Variant in _unit_actors.keys():
		var old_actor: Node = _unit_actors[old_id] as Node
		old_actor.queue_free()
	_unit_actors.clear()

	# 严格按 docs/03_序章_雁回渡.md 坐标与时钟布阵（首轮集气均从 0 开始，每步 +10，达 1000 行动）
	var hp := 120 + int(_bonuses.hp)
	_add_unit("mc_shen", GameState.player_name, "player", _spawn_cell("mc_shen", Vector2i(4, 4)), hp, hp, 60, 60, 0)
	var ally_id: String = "ally_su" if route == "rescue" else "ally_lu"
	var ally_name: String = "苏晚晴" if route == "rescue" else "陆铮"
	_add_unit("ally", ally_name, "ally", _spawn_cell(ally_id, Vector2i(4, 5)), 100, 100, 50, 50, 0, ally_id)
	if chapter_battle:
		_start_workshop()
		_advance_to_next_ready()
		return
	if route == "rescue":
		_add_unit("npc_ajiu", "阿九", "escort", _spawn_cell("npc_ajiu", Vector2i(2, 4)), 60, 60, 30, 30, 0)

	_add_unit("enemy_bearer", "押匣人", "enemy", _spawn_cell("enemy_bearer", Vector2i(9, 4)), 140, 140, 60, 60, 0)
	_add_unit("enemy_hook", "钩手", "enemy", _spawn_cell("enemy_hook", Vector2i(7, 5)), 75, 75, 40, 40, 0)
	_add_unit("enemy_crossbow", "弩手", "enemy", _spawn_cell("enemy_crossbow", Vector2i(10, 3)), 65, 65, 30, 30, 0)

	_bandaged = route == "rescue" and GameState.flags.get("post_response","") == "bind"
	var clue_hint := ""
	if GameState.ferry_tactic == "rope":
		_get_unit("enemy_bearer").posture -= 10
		clue_hint = "【秦婆勾住匣绳，押匣人架势 -10】"
	elif _canvas_ready:
		clue_hint = "【秦婆挑起湿篷，可挡下首箭】"
	elif GameState.flags.umbrella_clue:
		clue_hint = "【已识别押匣人身份】"
	if GameState.flags.get("post_response","") == "parry":
		_get_unit("enemy_hook").posture -= 10
		clue_hint += "【钩手伤腕，架势 -10】"
	elif _bandaged:
		clue_hint += "【阿九已包扎，首次受伤少损 10 气血】"
	var route_name: String = "守渡（保护阿九）" if route == "rescue" else "截账（破防押匣人）"
	_hud_log.text = "战斗开始：%s %s。WASD 选格，Tab 换目标，E 确认，T 切换模式。" % [route_name, clue_hint]
	_advance_to_next_ready()


# 隔帧预备护车的固定班底。进战前不读阵型、血量、装备、队伍与胜负状态。
const CREW := [
	["mc_shen","沈清尘","player"],["enemy_bearer","哨卫领队","enemy"],
	["enemy_hook","索钩手","enemy"],["enemy_crossbow","伏弩","enemy"],
	["npc_qin","木车","escort"],["sang","桑禾","escort"]]
var _extras := {}
var _cast_index := 0


func prepare_cast() -> void:
	if _cast_index >= CREW.size() or not warming:
		return
	var entry: Array = CREW[_cast_index]
	if entry[0] == "sang" and GameState.chapter.get("stage","") != "plan":
		return # 作坊现身之后才有船匠的动作缓存
	_extras[entry[0]] = _make_actor(entry[0],entry[1],entry[2])
	_cast_index += 1


func _make_actor(role: String, display: String, team: String) -> Hd2dActor:
	var actor: Hd2dActor = Hd2dActor.new()
	var color: Color = Color(0.98, 0.88, 0.56) if team == "player" else (Color(0.65, 0.92, 0.72) if team in ["ally", "escort"] else Color(0.96, 0.55, 0.50))
	actor.setup(role, display, color)
	actor.name_label.font_size = 29
	actor.battle_scale(0.79)
	_battle_root.add_child(actor)
	return actor


func _add_unit(id: String, display: String, team: String, cell: Vector2i, hp: int, max_hp: int, posture: int, max_posture: int, start_atb: int, sprite_role: String = "") -> void:
	var u: Dictionary = {
		"id": id,
		"name": display,
		"team": team,
		"cell": cell,
		"facing": Vector2i.LEFT if team == "enemy" else Vector2i.RIGHT,
		"hp": hp,
		"max_hp": max_hp,
		"posture": posture,
		"max_posture": max_posture,
		"atb": start_atb,
		"alive": true,
		"aiming": false,
		"guarding": false,
		"sprite_role": sprite_role if not sprite_role.is_empty() else id
	}
	_units.append(u)
	var role: String = u.sprite_role
	var actor: Hd2dActor = _extras.get(role)
	if actor:
		_extras.erase(role)
	else:
		actor = _make_actor(role,display,team)
	actor.position = _cell_to_world(cell)
	if id == "mc_shen":
		actor.set_stance(Hd2dActor.GUARD)
	elif sprite_role == "ally_lu" and not GameState.flags.get("q_spear_done", false):
		actor.set_stance(Hd2dActor.SABER)
	_unit_actors[id] = actor


func _process(delta: float) -> void:
	if not _in_battle:
		_walk_dock(delta)
		return
	if _battle_over or _help.visible:
		return
	if chapter_battle and _guard_ring.visible:
		var pulse := 1.0 + 0.08*sin(Time.get_ticks_msec()*0.008)
		_guard_ring.scale = Vector3(pulse,0.20,pulse)
	_last_impact = maxf(0,_last_impact-delta)
	if not _buffered.is_empty() and _buffered.unit == _clock.active_unit_id:
		var moving: Hd2dActor = _unit_actors[_clock.active_unit_id]
		if moving.marching():
			return
		var order := _buffered
		_buffered = {}
		_selected_skill = order.skill
		_on_grid_cell_clicked(order.cell)
		return
	if _auto_enabled:
		_auto_delay -= delta
		if _auto_delay > 0 or _last_impact > 0:
			return
		for actor: Hd2dActor in _unit_actors.values():
			if actor.marching():
				return
	if not _clock.active_unit_id.is_empty():
		if _auto_enabled:
			_auto_step()
		return
	# 切回回合制时，队友尚未行动也必须继续推进，不能卡在两个指令之间。
	if GameState.combat_mode == "TURN_BASED":
		_advance_to_next_ready()
	else:
		# 即时模式保留每个模拟步。只改变等待的节奏，满气同刻仍先行动再响梆。
		if _last_impact > 0:
			return
		_rt_accum += minf(delta,0.12)
		var batches := floori(_rt_accum/0.04)
		if batches > 0:
			_rt_accum -= batches*0.04
			_advance_to_next_ready(10*batches)


func _toggle_auto() -> void:
	if not _in_battle or _battle_over or _help.visible:
		return
	_buffered.clear()
	_auto_enabled = not _auto_enabled
	if not _auto_enabled and not _clock.active_unit_id.is_empty():
		_selected_skill = _manual_skills.get(_clock.active_unit_id, "attack")
	_effects.cue("ui_auto" if _auto_enabled else "ui_manual")
	_auto_delay = 0.38
	_last_hover = Vector2i(-2,-2)
	_cursor.hide()
	_hud_log.text = "我方自行应战，按 R 可随时接管。" if _auto_enabled else "已接管，继续当前行动。"
	_refresh_battle_visuals()


func _auto_step() -> void:
	var unit := _get_unit(_clock.active_unit_id)
	var goal: String = GameState.chapter.tactic if chapter_battle else _battle_route
	var skills: Array[String] = ["attack"]
	if unit.id == "mc_shen":
		for id: String in GameState.equipped_arts:
			if GameState.Arts.can_use(id, GameState.equipped_arts, GameState.learned_skills, DataLoader.martial_arts):
				skills.append(id.trim_prefix("skill_"))
	var heal: bool = unit.sprite_role == "ally_su" or (unit.id == "mc_shen" and "skill_xudengzhen" in GameState.learned_skills)
	var action := Tactics.plan(_grid,_units,unit,goal,0 if _turn_moved else _move_range(unit),skills,DataLoader.martial_arts,heal)
	_auto_delay = 0.49
	if not action.is_empty():
		if action.skill == "":
			_on_grid_cell_clicked(action.cell)
			if _turn_moved:
				_hud_log.text = "%s移步，准备出手。" % unit.name
				_auto_delay = 0.26
				return
		else:
			_selected_skill = action.skill
			_on_grid_cell_clicked(action.cell)
			if _battle_over or unit.atb == 0:
				return
	# 无路可走、目标已达成或没有合法招式时交还时钟，不循环重试。
	_hud_log.text = "%s留守。" % unit.name
	_finish_active_turn(unit)


func _input(event: InputEvent) -> void:
	if not _in_battle or _battle_over:
		return
	var code: Key = KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo:
		code = event.keycode if event.keycode else event.physical_keycode
	if code == KEY_F1:
		get_viewport().set_input_as_handled()
		_set_help(not _help.visible)
		return
	if _help.visible:
		# 在 GUI 分发之前接住整次点击，松手时才收卷，避免点中下面的按钮。
		get_viewport().set_input_as_handled()
		if code == KEY_ESCAPE or (event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			_set_help(false)
		return
	if code == KEY_R:
		get_viewport().set_input_as_handled()
		_toggle_auto()
		return
	if code == KEY_T or (not event is InputEventKey and event.is_action_pressed("toggle_combat_mode")):
		get_viewport().set_input_as_handled()
		_toggle_mode()
		return
	if not CURSOR_STEPS.has(code) and (code < KEY_1 or code > KEY_5) and code not in [
			KEY_TAB, KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		return
	get_viewport().set_input_as_handled()
	if _auto_enabled or _clock.active_unit_id.is_empty() or not _skill_bar.is_visible_in_tree():
		return
	if CURSOR_STEPS.has(code):
		_move_cursor(CURSOR_STEPS[code])
	elif code == KEY_TAB:
		_cycle_target()
	elif code in [KEY_E, KEY_ENTER, KEY_KP_ENTER]:
		if _cursor.visible and (_selected_skill == "heal" or _last_hover != _get_unit(_clock.active_unit_id).cell):
			_command_cell(_last_hover)
		else:
			_cycle_target()
	elif code == KEY_SPACE:
		_wait.pressed.emit()
	elif code == KEY_4:
		_guard.pressed.emit()
	else:
		var slot: String = "heal" if code == KEY_5 else _hotkeys[code - KEY_1]
		var button: Button = _skill_buttons[slot]
		if button.visible and not button.disabled:
			button.pressed.emit()


# 方向键只在本次金格与脚下移动。Tab 看完远处敌人后，再按方向键从脚下起步。
func _move_cursor(direction: Vector2i) -> void:
	var actor := _get_unit(_clock.active_unit_id)
	var origin: Vector2i = actor.cell
	var start := _last_hover if _keyboard_cursor and _last_hover in _reachable_cells else origin
	_keyboard_cursor = true
	var cell := start + direction
	if cell == origin or cell in _reachable_cells:
		_last_hover = cell
	elif _can_target(_get_unit_at_cell(cell)):
		_last_hover = cell
	else:
		_last_hover = start
		_hud_log.text = "已经走过。Tab 切换目标，E 出招。" if _turn_moved else "只能移至金格，Tab 可查看目标。"
	_preview_cell(_last_hover)


func _can_target(unit: Dictionary) -> bool:
	if unit.is_empty() or not unit.alive:
		return false
	if _selected_skill == "heal":
		return unit.team != "enemy" and unit.id != "cart"
	return unit.team == "enemy"


func _cycle_target() -> void:
	var actor := _get_unit(_clock.active_unit_id)
	var targets: Array[Vector2i] = []
	for unit: Dictionary in _units:
		if _can_target(unit):
			targets.append(unit.cell)
	if targets.is_empty():
		_hud_log.text = "没有可选目标。可用空格待机。"
		return
	var origin: Vector2i = actor.cell
	targets.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := Grid.distance(origin, a)
		var db := Grid.distance(origin, b)
		return a < b if da == db else da < db
	)
	var previous: int = targets.find(_last_hover) if _keyboard_cursor else -1
	_last_hover = targets[(previous + 1) % targets.size()]
	_keyboard_cursor = true
	_preview_cell(_last_hover)


func _take_guard() -> void:
	var actor := _get_unit(_clock.active_unit_id)
	if actor.is_empty() or _auto_enabled or _battle_over or _help.visible:
		return
	actor.guarding = true
	_hud_log.text = "%s 收招守势。下次行动前，首次受击只受 35%% 气血伤害。" % actor.name
	_finish_active_turn(actor)


func _toggle_mode() -> void:
	if _battle_over or not _in_battle or _help.visible:
		return
	var mode := GameState.request_mode_toggle()
	_effects.cue("ui_mode")
	_clock.set_mode(mode)
	_hud_log.text = "已切换至【%s】，当前集气与梆声（%d/%d）完整保留。" % ["回合模式" if mode == "TURN_BASED" else "即时模式", _clock.gong_count, _clock.max_gongs]
	_refresh_battle_visuals()


func _unhandled_input(event: InputEvent) -> void:
	if not _in_battle:
		if _dock_ui.visible and _dock_near and event.is_action_pressed("interact"):
			get_viewport().set_input_as_handled()
			_use_dock(_dock_near)
		return
	if _battle_over or _help.visible:
		return
	if _auto_enabled:
		return
	if event is InputEventMouseMotion:
		_keyboard_cursor = false
		var hovered := _pick_cell_under_mouse(event.position)
		if hovered != _last_hover:
			_last_hover = hovered
			_preview_cell(hovered)
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not _clock.active_unit_id.is_empty():
			var cell: Vector2i = _pick_cell_under_mouse(mb.position)
			if cell != Vector2i(-1, -1):
				_command_cell(cell)


func _command_cell(cell: Vector2i) -> void:
	# 点选与键盘确认共用行进缓冲。换招、接管、收招和重试都会取消。
	var actor: Hd2dActor = _unit_actors[_clock.active_unit_id]
	if actor.marching() and not _get_unit_at_cell(cell).is_empty():
		_buffered = {"unit": _clock.active_unit_id, "cell": cell, "skill": _selected_skill}
		_hud_log.text = "收步后出招。"
		return
	_on_grid_cell_clicked(cell)


func _move_range(unit: Dictionary) -> int:
	return MOVE_RANGE + (int(_bonuses.move) if unit.id == "mc_shen" else 0)


func _advance_to_next_ready(ticks: int = -1) -> void:
	_clock.set_mode(GameState.combat_mode)
	while not _battle_over:
		var event := _clock.next_event(_units) if ticks < 0 else _clock.step_once(_units)
		match event.type:
			"tick":
				ticks -= 1
				if ticks == 0:
					_refresh_battle_visuals()
					return
				continue
			"turn":
				var unit: Dictionary = event.unit
				# 包括即时模式重新交给 AI 的同伴。守势在本人本手真正开始时到期。
				unit.guarding = false
				if event.control == "manual" or (_auto_enabled and unit.team == "ally"):
					_clock.active_unit_id = unit.id
					_turn_moved = false
					_keyboard_cursor = false
					_selected_skill = _manual_skills.get(unit.id, "attack")
					_last_hover = Vector2i(-2, -2)
					_cursor.hide()
					_reachable_cells = _compute_reachable_cells(unit.cell, _move_range(unit))
					_refresh_battle_visuals()
					return
				if unit.team == "enemy":
					_run_enemy_turn(unit)
				else:
					_run_ally_ai(unit)
				_clock.finish_turn(unit)
			"gong":
				if chapter_battle:
					_fit_wheel()
					if _check_battle_end() or (ticks >= 0 and _last_impact > 0):
						return
					continue
				_hud_log.text = "第 %d / %d 声梆响！" % [event.gong_count, event.max_gongs]
			_:
				return
		if _check_battle_end() or (ticks >= 0 and _last_impact > 0):
			return


func _on_grid_cell_clicked(cell: Vector2i) -> void:
	if _help.visible:
		return
	var active: Dictionary = _get_unit(_clock.active_unit_id)
	if active.is_empty():
		return
	var target_unit: Dictionary = _get_unit_at_cell(cell)

	# 点击目标单位 → 直接施放当前选中技能
	if not target_unit.is_empty() and (target_unit.id != _clock.active_unit_id or _selected_skill == "heal"):
		_execute_skill_on(active, target_unit, _selected_skill)
		return

	# 点击可达空格 → 移动
	if not _turn_moved and _reachable_cells.has(cell):
		var route := _grid.path(active.cell, cell, _occupied())
		if route.is_empty() or route.size() > _move_range(active):
			return
		_walk(active, route, route.size())
		_turn_moved = true
		_reachable_cells.clear()
		_hud_log.text = "%s 移至 (%d,%d)，点击目标，或按 Tab 换目标、E 出招。" % [str(active["name"]), cell.x, cell.y]
		_refresh_battle_visuals()


func _execute_skill_on(attacker: Dictionary, target: Dictionary, skill_key: String) -> void:
	if _battle_over or not attacker.alive or not target.alive or attacker.id != _clock.active_unit_id:
		return
	if skill_key == "heal":
		if attacker.sprite_role != "ally_su" and not (attacker.id == "mc_shen" and "skill_xudengzhen" in GameState.learned_skills):
			_hud_log.text = "续灯针由苏晚晴施展。"
			return
		if not _heal(attacker, target):
			_hud_log.text = "请选择针法范围内的友方或阿九。"
			return
	else:
		if target.team != "enemy":
			_hud_log.text = "请选择敌方单位作为目标。"
			return
		var skill := BASIC_HIT.duplicate()
		# A trained player can use the existing attack command at spear distance.
		if skill_key == "attack" and attacker.sprite_role == "ally_lu":
			skill = DataLoader.martial_arts.skill_jieliu
		elif skill_key == "attack" and attacker.id == "mc_shen" and "skill_hengjianglan" in GameState.learned_skills and Grid.distance(attacker.cell, target.cell) == 2:
			var step: Vector2i = (target.cell - attacker.cell) / 2
			if not Grid.STEPS.has(step) or not _get_unit_at_cell(attacker.cell + step).is_empty() or not _grid.footprint("line", attacker.cell, 2, step).has(target.cell):
				_hud_log.text = "横江拦需直线两格，枪路上不能有人或障碍。"
				return
			skill = DataLoader.martial_arts.skill_hengjianglan
		elif skill_key != "attack":
			var skill_id := "skill_" + skill_key
			if attacker.id != "mc_shen" or not GameState.Arts.can_use(skill_id,GameState.equipped_arts,GameState.learned_skills,DataLoader.martial_arts):
				_hud_log.text = "该招未装入主角招式栏。"
				return
			skill = DataLoader.martial_arts[skill_id]
		if Grid.distance(attacker.cell, target.cell) > int(skill.range):
			_hud_log.text = "【%s】距离不足，请先移动贴近。" % skill.name
			return
		var first_hit := _strike(attacker, target, skill, _study_attempt)
		if attacker.id == "mc_shen" and target.alive:
			_try_assist(target, first_hit)
	_finish_active_turn(attacker)


# 瞄准与实战使用同一落点。击退可能令同伴失去射程，场景道具不消耗援手。
func _landing(actor: Dictionary, target: Dictionary, skill: Dictionary) -> Vector2i:
	var cell: Vector2i = target.cell
	if target.id.begins_with("rope_") or int(skill.get("push", 0)) <= 0:
		return cell
	var delta_cell: Vector2i = cell - actor.cell
	var step := Vector2i(signi(delta_cell.x), signi(delta_cell.y))
	return cell + step if _grid.can_step(cell, cell + step, _occupied()) else cell


func _assist_at(target: Dictionary, cell: Vector2i) -> Dictionary:
	var ally := _get_unit("ally")
	if not _assist_ready or ally.is_empty() or not ally.alive or not target.alive or target.team != "enemy" or target.id.begins_with("rope_"):
		return {}
	var needle: bool = ally.sprite_role == "ally_su"
	var action: Dictionary = DataLoader.martial_arts["assist_yinzhen" if needle else "assist_guojiang"]
	var reach := int(action.range) + int(not needle and not chapter_battle and ally.cell.x > _river_col)
	return action if Grid.distance(ally.cell, cell) <= reach else {}


func _try_assist(target: Dictionary, first_hit: String = "") -> void:
	var action := _assist_at(target, target.cell)
	if action.is_empty():
		return
	var ally := _get_unit("ally")
	_assist_ready = false
	var damage := mini(target.hp, action.damage)
	var posture := mini(target.posture, action.posture)
	var before := target.duplicate()
	target.hp -= damage
	target.posture -= posture
	target.alive = target.hp > 0 and target.posture > 0
	var move: String = action.name
	var tag := "破防" if target.posture == 0 else ("追击" if target.alive else "击倒")
	var note := "%s【%s】%s，气血 −%d、架势 −%d" % [ally.name, move, tag, damage, posture]
	if not first_hit.is_empty():
		note = first_hit + "  |  " + note
	_feedback(ally, target, "break" if target.posture == 0 else "assist", "%s · %s −%d" % [move, tag, damage], "", before, note)


func _heal(actor: Dictionary, target: Dictionary) -> bool:
	var needle: Dictionary = DataLoader.martial_arts.skill_xudengzhen
	if target.team == "enemy" or target.id == "cart" or not target.alive or Grid.distance(actor.cell, target.cell) > int(needle.range):
		return false
	var amount := int(needle.heal) + (int(_bonuses.heal) if actor.id == "mc_shen" else 0)
	var before := target.duplicate()
	target.hp = mini(int(target.max_hp), int(target.hp) + amount)
	var note := "%s 施展【%s】，%s 气血回至 %d/%d。" % [actor.name, needle.name, target.name, target.hp, target.max_hp]
	if target.hp > before.hp:
		_feedback(actor, target, "heal", "续灯 +%d" % (target.hp - before.hp), "", before, note)
	else:
		_hud_log.text = note
	return true


func _feedback(actor: Dictionary, target: Dictionary, kind: String, caption: String, skill_id: String = "",
		before: Dictionary = {}, message: String = "") -> float:
	var center := Vector3.UP * 0.66
	var source := camera.unproject_position(_cell_to_world(actor.cell) + center)
	var hit_height := Vector3.UP*0.82 if target.id == "cart" or target.id.begins_with("rope_") else center
	var hit := camera.unproject_position(_cell_to_world(target.cell) + hit_height)
	var victim: Hd2dActor = _unit_actors[target.id]
	var striker: Hd2dActor = _unit_actors[actor.id]
	var style := "blade"
	match actor.sprite_role:
		"enemy_crossbow": style = "shot"
		"enemy_hook": style = "hook"
		"ally_su": style = "needle"
		"ally_lu": style = "blade" if striker._stand == Hd2dActor.SABER else "thrust"
	if skill_id in ["skill_koumen","skill_hengjianglan"]:
		style = "thrust"
	if kind == "heal":
		style = "heal"
	# 在排队时按实际受击物记录声音，后续追击不能改变这一下的命中材质。
	var sound := ""
	if kind == "block" and before.get("guarding", false) and target.hp < before.hp:
		sound = "guard"
	elif style == "shot":
		if kind == "block":
			sound = "guard" if chapter_battle else "canvas"
		elif target.id == "cart":
			sound = "bolt_wood"
	elif target.id.begins_with("rope_"):
		sound = "rope_hit" if target.alive else "rope_cut"
		if skill_id == "skill_koumen":
			sound = "palm_"+sound
	elif skill_id == "skill_koumen":
		sound = "palm"
	var contact := _effects.PAUSE
	if style in ["shot","needle"]:
		contact += clampf(source.distance_to(hit) / (1840 if style == "shot" else 2380), 0.02, 0.28)
	var delay := _effects.play_hit(source, hit, kind, caption, victim.sprite,
		maxf(striker.travel_left(),victim.travel_left()), style, contact, before, message, sound)
	var lands := delay + contact
	_last_impact = maxf(_last_impact, lands + 0.24)
	var direction := (_cell_to_world(target.cell) - _cell_to_world(actor.cell)).normalized()
	striker.lunge(direction, delay, _effects.PAUSE, kind == "heal")
	if not target.alive:
		victim.withdraw(lands)
		victim.name_label.visible = true # 退场已排队，破防这一击尚未落下。
	return lands


func _show_contact(message: String) -> void:
	if not _in_battle:
		return
	if not message.is_empty():
		_hud_log.text = message
	_refresh_battle_visuals()


func _strike(actor: Dictionary, target: Dictionary, skill: Dictionary, attempt: Notes = null) -> String:
	var delta_cell: Vector2i = target.cell - actor.cell
	var step := Vector2i(signi(delta_cell.x), signi(delta_cell.y))
	if Grid.STEPS.has(step):
		actor.facing = step
	if actor.id == "mc_shen" and _bonuses.posture > 0:
		skill = skill.duplicate()
		skill.posture += int(_bonuses.posture)
	var result := Combat.strike(actor, target, skill)
	# 手动和自动都在这里扣血。只有已通过范围和两格装配检查的指令携带本局记录。
	if attempt != null:
		attempt.record(actor.id, target.id, skill.get("id", ""), result)
	var before := target.duplicate()
	target.hp = result.hp
	target.posture = result.posture
	# Tutorial enemies retreat on a break. A broken bearer immediately drops the ledger.
	target.alive = result.hp > 0 and result.posture > 0
	var hit_type: String = {"front": "正击", "flank": "侧击", "back": "背击"}[result.angle]
	var caption := "%s  −%d" % [hit_type, result.damage]
	if result.breaks:
		caption = "破防！  −%d" % result.damage
	elif not target.alive:
		caption = "击倒  −%d" % result.damage
	var landing: Vector2i = _landing(actor,target,skill) if target.alive else target.cell
	var extra := ""
	if not target.alive:
		extra = " · 破防退场" if result.breaks else " · 击倒"
	elif landing != target.cell:
		extra = " · 击退"
	var note := "%s【%s】%s%s，气血 -%d、架势 -%d%s" % [actor.name, skill.name, hit_type, target.name, result.damage, result.posture_loss, extra]
	var lands := _feedback(actor, target, "break" if result.breaks else "hit", caption, skill.get("id",""), before, note)
	if landing != target.cell:
		_unit_actors[target.id].recoil(_cell_to_world(landing),lands)
		target.cell = landing
	return note


func _finish_active_turn(unit: Dictionary) -> void:
	_buffered.clear()
	_cursor.hide()
	_last_hover = Vector2i(-2, -2)
	_clock.finish_turn(unit)
	_reachable_cells.clear()
	_refresh_battle_visuals()
	if _check_battle_end():
		return
	if GameState.combat_mode == "TURN_BASED":
		_advance_to_next_ready()


func _run_ally_ai(ally: Dictionary) -> void:
	if chapter_battle:
		# 即时模式下主角由玩家操作，同伴也要按入场前定下的战术行动。
		var skills: Array[String] = ["attack"]
		var budget := _move_range(ally)
		for phase: int in 2:
			var order := Tactics.plan(_grid,_units,ally,GameState.chapter.tactic,budget,skills,DataLoader.martial_arts,false)
			if order.is_empty():
				return
			if order.skill == "":
				_walk(ally,_grid.path(ally.cell,order.cell,_occupied()),budget)
				budget = 0
			else:
				var skill: Dictionary = DataLoader.martial_arts.skill_jieliu if ally.sprite_role == "ally_lu" else BASIC_HIT
				_strike(ally,_get_unit_at_cell(order.cell),skill)
				return
		return
	if _battle_route == "rescue":
		var reach := int(DataLoader.martial_arts.skill_xudengzhen.range)
		for id: String in ["npc_ajiu", "mc_shen"]:
			var patient := _get_unit(id)
			if patient.is_empty() or not patient.alive or patient.hp >= patient.max_hp:
				continue
			var path := _grid.path(ally.cell, patient.cell, _occupied(), reach)
			if path.is_empty() and Grid.distance(ally.cell, patient.cell) > reach:
				continue
			_walk(ally, path, MOVE_RANGE)
			_heal(ally, patient)
			break
		return
	var bearer := _get_unit("enemy_bearer")
	if bearer.is_empty() or not bearer.alive:
		return
	# Leave the near bridge to the player. Approach the lower flank if accessible.
	var lower: Vector2i = bearer.cell + Vector2i.DOWN
	var taken := _occupied()
	var flank := taken.duplicate()
	flank[Vector2i(_river_col, 4)] = true
	var route := _grid.path(ally.cell, lower, flank)
	if route.is_empty() and Grid.distance(ally.cell, bearer.cell) > 1:
		route = _grid.path(ally.cell, bearer.cell, taken, 1)
	if Grid.distance(ally.cell, bearer.cell) > 1:
		_walk(ally, route, MOVE_RANGE)
	var blade: Dictionary = DataLoader.martial_arts.skill_jieliu
	if Grid.distance(ally.cell, bearer.cell) <= int(blade.range):
		_strike(ally, bearer, blade)


# 先减免，再按剩余气血截断。预警、预判不消耗守势。
func _guard_amount(target: Dictionary, amount: int) -> int:
	if target.team in ["player", "ally"] and target.get("guarding", false) and amount > 0:
		return maxi(1, roundi(amount * 0.35))
	return amount


func _incoming(target: Dictionary, amount: int) -> int:
	if target.id == "npc_ajiu" and _bandaged:
		_bandaged = false
		amount = maxi(0,amount-10)
	var damage := _guard_amount(target, amount)
	if amount > 0:
		target.guarding = false
	return mini(target.hp, damage)


func _enemy_hit(enemy: Dictionary, target: Dictionary, amount: int, name_of_hit: String, intercept := false) -> void:
	var before := target.duplicate()
	var guarded: bool = before.get("guarding", false) and target.team in ["player", "ally"]
	var damage := _incoming(target, amount)
	target.hp -= damage
	target.alive = target.hp > 0
	var label := name_of_hit
	var note := "%s命中%s，气血 −%d（余 %d）。" % [label, target.name, damage, target.hp]
	if intercept:
		note = "%s 拦下伏弩，替木车挡住一箭，气血 −%d。" % [target.name, damage]
	elif target.id == "cart":
		note = "%s击中木车，车架受损 %d。" % [label, damage]
	if guarded:
		label = "守势挡箭" if enemy.id == "enemy_crossbow" else "守势卸力"
		note = "%s%s，守势减伤 %d → %d，实扣气血 %d。" % [target.name,
				"拦下伏弩" if intercept else "接下" + name_of_hit, amount, _guard_amount(before, amount), damage]
	if chapter_battle and enemy.id == "enemy_hook" and target.id == "mc_shen" and _saddle:
		note += "稳鞍卸力，免去这次击退。"
	var kind := "block" if intercept or guarded else "enemy"
	_feedback(enemy, target, kind, "%s  −%d" % [label, damage], "", before, note)


func _run_enemy_turn(enemy: Dictionary) -> void:
	if chapter_battle:
		_workshop_enemy(enemy)
		return
	var eid: String = str(enemy["id"])
	if eid == "enemy_crossbow":
		var aiming: bool = bool(enemy["aiming"])
		if not aiming:
			enemy["aiming"] = true
			_hud_log.text = "弩手举弩瞄准（红线预警）！下一轮将放箭！"
		else:
			enemy["aiming"] = false
			var target: Dictionary = _get_unit("npc_ajiu" if _battle_route == "rescue" else "mc_shen")
			if target.is_empty() or not target.alive:
				return
			if _canvas_ready:
				_canvas_ready = false
				_feedback(enemy, target, "block", "湿篷 · 挡箭", "", target.duplicate(),
					"秦婆挑起湿篷，头一箭扎进了篷布。破篷再挡不住下一箭了。")
				return
			var dmg: int = 20 if str(target["id"]) == "npc_ajiu" else 16
			_enemy_hit(enemy, target, dmg, "弩箭")
		return

	if eid == "enemy_hook":
		var target: Dictionary = _get_unit("npc_ajiu") if _battle_route == "rescue" else _get_unit("mc_shen")
		if not target.is_empty() and bool(target["alive"]):
			var ec: Vector2i = enemy["cell"] as Vector2i
			var tc: Vector2i = target["cell"] as Vector2i
			if Grid.distance(ec, tc) == 1:
				enemy.facing = tc - ec
				var dmg := 20 if target.id == "npc_ajiu" else Combat.damage(15, 1, 0, Combat.side(ec, tc, target.facing))
				_enemy_hit(enemy, target, dmg, "钩袭")
			else:
				var path := _grid.path(ec, tc, _occupied(), 1)
				if path.is_empty():
					_hud_log.text = "钩手去路被堵，停步戒备。"
				else:
					_walk(enemy, path, 2)
					_hud_log.text = "钩手沿桥逼近至 (%d,%d)。" % [enemy.cell.x, enemy.cell.y]
		return

	# 押匣人原地指挥
	_hud_log.text = "押匣人稳守渡口，冷眼催促手下！"


func _check_battle_end() -> bool:
	var mc: Dictionary = _get_unit("mc_shen")
	if mc.is_empty() or not bool(mc["alive"]):
		_finish_battle(false, "沈清尘倒地，没能守住退路。")
		return true

	if chapter_battle:
		if not _get_unit("cart").alive:
			_finish_battle(false,"车轴已裂。先断吊索或夺铜哨，给桑禾留出时间。")
			return true
		if _fittings == 3 and _objective_done():
			var outcome := "桑禾一把攥住缰绳。「慢着，驿簿上还有个死人。」"
			if _guarded:
				outcome = "桑禾撕下袖角，往%s伤处一扎。「这一箭，替七户人家挡的。」" % _guard_name
			elif not _get_unit("enemy_crossbow").alive and _get_unit("cart").hp == _get_unit("cart").max_hp:
				outcome = "弩弦还没松，你的剑已经到了。桑禾一抖缰绳，车上连道划痕也没添。"
			_finish_battle(true,"护车 · 三销归位\n"+outcome)
			return true
		if _clock.gong_count >= _clock.max_gongs:
			_finish_battle(false,"追兵已经合围。五声梆响前须完成战术，护住三道轮销。")
			return true
		return false
	if _battle_route == "rescue":
		var ajiu: Dictionary = _get_unit("npc_ajiu")
		if ajiu.is_empty() or not bool(ajiu["alive"]) or int(ajiu["hp"]) <= 0:
			_finish_battle(false, "阿九倒在了跳板前。\n挡住钩手，留一手续灯针给阿九。")
			return true
		var any_enemy: bool = false
		for u: Dictionary in _units:
			if str(u["team"]) == "enemy" and bool(u["alive"]):
				any_enemy = true
				break
		if not any_enemy or _clock.gong_count >= _clock.max_gongs:
			_finish_battle(true, "守渡 · 船离了岸\n阿九隔水喊道：「沈大哥，回陶记等我！」")
			return true
	else:
		var bearer: Dictionary = _get_unit("enemy_bearer")
		if bearer.is_empty() or int(bearer["hp"]) <= 0 or int(bearer["posture"]) <= 0:
			_finish_battle(true, "截账 · 渡账到手\n陆铮抖开湿纸。「这笔账，陶掌柜看得懂。」")
			return true
		if _clock.gong_count >= _clock.max_gongs:
			_finish_battle(false, "第四声梆响已至，未能破防押匣人，截账失败。")
			return true
	return false


func _finish_battle(won: bool, message: String) -> void:
	_battle_over = true
	_set_help(false)
	_reachable_cells.clear()
	_last_hover = Vector2i(-2,-2)
	_cursor.hide()
	_telegraph_line.hide()
	for u: Dictionary in _units:
		u.aiming = false
	_buffered.clear()
	_auto_enabled = false
	_clock.active_unit_id = ""
	if not chapter_battle:
		GameState.complete_ferry_battle(_battle_route, won, _study_attempt)
	if not won:
		_study_attempt = null
	# 战斗逻辑已完成。等最后一道刀光落下再显示结算面板，重试会取消旧回调。
	if _effects.is_processing():
		_victory_wait = create_tween()
		_victory_wait.tween_interval(maxf(0.52,_last_impact + 0.19))
		_victory_wait.tween_callback(func() -> void: _end_modal.visible = true)
	else:
		_end_modal.visible = true
	_end_text.text = message
	_btn_retry.visible = not won
	_btn_reload_auto.visible = not won
	_btn_return_town.visible = won
	_refresh_battle_visuals()


func _refresh_battle_visuals() -> void:
	for u: Dictionary in _units:
		var uid: String = str(u["id"])
		var actor: Hd2dActor = _unit_actors.get(uid) as Hd2dActor
		if actor == null:
			continue
		actor.visible = bool(u["alive"]) or actor.withdrawing
		if not actor.marching():
			actor.position = _cell_to_world(u.cell)
		actor.set_highlighted(uid == _clock.active_unit_id)
		var direction: String = DIRECTIONS.get(u.facing, "")
		var shown := _effects.readout(u)
		actor.name_label.visible = shown.alive
		var tag: String = "%s%s %d" % [u.name, direction if u.team != "escort" and not uid.begins_with("rope_") else "", shown.hp]
		if uid == "mc_shen":
			tag = "%s %d" % [direction, shown.hp]
		if shown.get("guarding", false):
			tag += " 守"
		actor.set_display_name(tag)
		# 前后格相邻时把下方人物的名牌移至空侧，留出后排的脸和手。
		# 若上格有人，标注移到脚下，防止侧移后再与相邻单位相叠。
		var crowded := not _get_unit_at_cell(u.cell + Vector2i.UP).is_empty()
		if chapter_battle and not crowded and _get_unit_at_cell(u.cell + Vector2i.DOWN).is_empty():
			for step: int in [-1,1]:
				if not _get_unit_at_cell(u.cell + Vector2i(step,-1)).is_empty():
					crowded = true
					break
		actor.name_label.position = Vector3(0.0, 0.0, 0.77) if crowded else Vector3(0, 2.49 if uid.begins_with("rope_") else (2.31 if uid == "cart" else 1.82), 0)

	_effects.reserve_nameplates(camera, _unit_actors)

	# 只重绘本次变化的可达格。
	var lit := {}
	for cell: Vector2i in _reachable_cells:
		if _auto_enabled:
			break
		lit[cell] = true
		if not _highlighted.has(cell):
			_tile_batches[cell].set_instance_color(_tile_slots[cell], _active_tint)
	for cell: Vector2i in _highlighted:
		if not lit.has(cell):
			_tile_batches[cell].set_instance_color(_tile_slots[cell], _instance_tint(_ground_tint(cell)))
	_highlighted = lit

	# 弩手红线预警
	var xbow: Dictionary = _get_unit("enemy_crossbow")
	var target: Dictionary = _get_unit("cart" if chapter_battle else ("npc_ajiu" if _battle_route == "rescue" else "mc_shen"))
	if chapter_battle:
		var warning: bool = not _battle_over and not xbow.is_empty() and xbow.alive and xbow.aiming and target.alive
		if warning and not _guard_ring.visible:
			_effects.cue("bolt_aim")
		_guard_ring.visible = warning
		_guard_hint.visible = warning
		if warning:
			var guard := _interceptor()
			if not guard.is_empty():
				target = guard
				var loss := mini(guard.hp, _guard_amount(guard, GUARD_DAMAGE))
				_guard_hint.text = "%s 已护在车前　·　留在青圈内承伤 %d" % [guard.name, loss]
				if guard.guarding:
					_guard_hint.text += "　·　守势可挡一次"
			else:
				_guard_hint.text = "伏弩将射　·　车架 −%d　　站入青圈代挡 −%d，或击破伏弩" % [BOLT_DAMAGE,GUARD_DAMAGE]
			if _auto_enabled:
				_guard_hint.text += "　　R 接管"
	if _telegraph_line != null:
		if not _battle_over and not xbow.is_empty() and bool(xbow["alive"]) and bool(xbow["aiming"]) and not target.is_empty() and bool(target["alive"]):
			var p1: Vector3 = _cell_to_world(xbow["cell"] as Vector2i) + Vector3(0, 0.5, 0)
			var p2: Vector3 = _cell_to_world(target["cell"] as Vector2i) + Vector3(0, 0.5, 0)
			_telegraph_line.visible = true
			_telegraph_line.position = (p1 + p2) * 0.5
			var dist_v: float = p1.distance_to(p2)
			(_telegraph_line.mesh as BoxMesh).size = Vector3(0.10, 0.08, dist_v)
			_telegraph_line.look_at(p2, Vector3.UP)
		else:
			_telegraph_line.visible = false

	# 更新顶栏数值
	var mode_str: String = "回合模式" if GameState.combat_mode == "TURN_BASED" else "即时模式"
	if _btn_mode != null:
		_btn_mode.text = "%s  [T]" % mode_str
		_btn_mode.disabled = _battle_over
	_btn_auto.text = "手动接管  [R]" if _auto_enabled else "自动战斗  [R]"
	_btn_auto.disabled = _battle_over
	_btn_help.disabled = _battle_over
	_btn_auto.set_pressed_no_signal(_auto_enabled)
	var active_u: Dictionary = _get_unit(_clock.active_unit_id)
	var active_txt: String = str(active_u.name) if not active_u.is_empty() else "众人集气中"
	var goal_txt: String = ""
	if _battle_route == "rescue":
		var ajiu_u := _effects.readout(_get_unit("npc_ajiu"))
		goal_txt = "阿九 气血 %d/60" % int(ajiu_u.get("hp", 0))
	else:
		var b_u := _effects.readout(_get_unit("enemy_bearer"))
		goal_txt = "押匣人 架势 %d/60" % int(b_u.get("posture", 0))
	if chapter_battle:
		goal_txt = "切断两根吊索" if GameState.chapter.tactic == "rope" else "破领队架势，夺铜哨"
		if _objective_done():
			goal_txt = "退路已通，护住木车"
		_hud_title.text = "三汊驿　◆　%s　　轮销 %d/3　　车架 %d" % [goal_txt, _shown_pins,_effects.readout(_get_unit("cart")).hp]
	else:
		_hud_title.text = "雁回渡　◆　%s　　%s" % ["守渡 · 护住阿九" if _battle_route == "rescue" else "截账 · 击破押匣人", goal_txt]
	_order.text = "梆响　" + "◆ ".repeat(_clock.gong_count) + "◇ ".repeat(maxi(0,_clock.max_gongs-_clock.gong_count))
	_character.show_unit(_effects.readout(active_u if not active_u.is_empty() else _get_unit("mc_shen")))
	_hud_stats.text = "战斗已结束" if _battle_over else "轮到 %s　·　%s" % [active_txt, "Tab 换目标，E 出招" if _turn_moved else "WASD 选格，Tab 换目标，E 确认"]
	if _battle_over and chapter_battle and _shown_pins < _fittings:
		_hud_stats.text = "桑禾正在钉牢轮销…"
	if _bandaged and not chapter_battle:
		_hud_stats.text += "　｜　包扎减伤 10"
	if _canvas_ready:
		_hud_stats.text += "　｜　湿篷可挡首箭"
	var helper := _get_unit("ally")
	if _assist_ready and not _battle_over and not helper.is_empty() and helper.alive:
		_hud_stats.text += "　｜　" + ("苏晚晴 3 格内追针" if helper.sprite_role == "ally_su" else "陆铮 2 格内追刀" + ("" if chapter_battle else "，过河后 3 格"))
	_intent.visible = _auto_enabled
	if _auto_enabled:
		var tactics := "拦下钩手，照看阿九" if _battle_route == "rescue" else "过桥合击，破押匣人的架势"
		if chapter_battle:
			tactics = goal_txt
		elif _battle_route == "rescue" and not _get_unit("enemy_hook").alive:
			tactics = "盯住弩手，护住阿九" if _get_unit("enemy_crossbow").alive else "护送阿九离岸"
		_intent.text = "◆　" + tactics
		_hud_stats.text = "自动战斗中　·　%s　　按 R 接管" % active_txt
	if not _battle_over and active_u.is_empty() and GameState.combat_mode == "REAL_TIME":
		var hero_charge: int = _get_unit("mc_shen").atb
		_hud_stats.text = "行气　%d%%　　T 切回合" % (hero_charge*100/_clock.atb_threshold)
		if _auto_enabled:
			_hud_stats.text += "　　R 接管"
	_skill_bar.visible = not active_u.is_empty() and not _battle_over and not _auto_enabled
	if _skill_bar.visible:
		var hero: bool = active_u.id == "mc_shen"
		var attack: Button = _skill_buttons.attack
		attack.text = "1 截流 破22" if active_u.sprite_role == "ally_lu" else "1 普攻 破%d" % (20 + (int(_bonuses.posture) if hero else 0))
		if hero and "skill_hengjianglan" in GameState.learned_skills:
			attack.text = "1 普攻/横江拦"
		for id: String in _hotkeys:
			var btn: Button = _skill_buttons[id]
			btn.visible = hero or id in ["attack","heal"]
			if id == "heal":
				btn.text = "5 续灯针 回%d" % (int(DataLoader.martial_arts.skill_xudengzhen.heal) + (int(_bonuses.heal) if hero else 0))
				btn.visible = active_u.sprite_role == "ally_su" or (hero and "skill_xudengzhen" in GameState.learned_skills)
			btn.set_pressed_no_signal(id == _selected_skill)
		_preview_cell(_last_hover)


func _compute_reachable_cells(origin: Vector2i, max_steps: int) -> Array[Vector2i]:
	return _grid.reachable(origin, max_steps, _occupied())


func _occupied() -> Dictionary:
	var result := {}
	for unit: Dictionary in _units:
		if unit.alive:
			result[unit.cell] = true
	return result


func _walk(unit: Dictionary, route: Array[Vector2i], budget: int, hammer_at: float = -1.0) -> void:
	var points: Array[Vector3] = []
	for index: int in range(mini(budget,route.size())):
		unit.facing = route[index] - unit.cell
		unit.cell = route[index]
		points.append(_cell_to_world(unit.cell))
	if not points.is_empty() or hammer_at >= 0.0:
		var actor: Hd2dActor = _unit_actors[unit.id]
		actor.march(points,0.16,hammer_at)


func _is_walkable(cell: Vector2i) -> bool:
	return _grid.walkable(cell)


func _get_unit(id: String) -> Dictionary:
	for u: Dictionary in _units:
		if str(u["id"]) == id:
			return u
	return {}


func _get_unit_at_cell(cell: Vector2i) -> Dictionary:
	for u: Dictionary in _units:
		if bool(u["alive"]) and (u["cell"] as Vector2i) == cell:
			return u
	return {}


func _cell_to_world(cell: Vector2i) -> Vector3:
	var ox: float = (float(cell.x) - (float(_grid_w) + 1.0) * 0.5) * TILE_SIZE
	var oz: float = (float(cell.y) - (float(_grid_h) + 1.0) * 0.5) * TILE_SIZE
	return Vector3(ox, 0.0, oz)


func _pick_cell_under_mouse(screen_pos: Vector2) -> Vector2i:
	var ground := _pick_floor(screen_pos)
	# 下排人物的头顶可能正好压住上排金格。保留格心的一小块落脚区。
	if not _turn_moved and _reachable_cells.has(ground):
		var center := camera.unproject_position(_cell_to_world(ground))
		var edge := camera.unproject_position(_cell_to_world(ground)+Vector3.RIGHT*TILE_SIZE)
		if center.distance_to(screen_pos) < center.distance_to(edge)*0.15:
			return ground
	for unit: Dictionary in _units:
		if not unit.alive or (unit.team == "enemy") == (_selected_skill == "heal"):
			continue
		var feet := camera.unproject_position(_cell_to_world(unit.cell))
		var top := 1.89 if unit.id == "cart" or unit.id.begins_with("rope_") else 1.49
		var head := camera.unproject_position(_cell_to_world(unit.cell)+Vector3.UP*top)
		var height := feet.y - head.y
		if Rect2(feet.x-height*0.33,head.y,height*0.66,height*1.05).has_point(screen_pos):
			return unit.cell
	return ground


func _pick_floor(screen_pos: Vector2) -> Vector2i:
	var ro: Vector3 = camera.project_ray_origin(screen_pos)
	var rd: Vector3 = camera.project_ray_normal(screen_pos)
	if absf(rd.y) < 0.0001:
		return Vector2i(-1, -1)
	var t: float = -ro.y / rd.y
	if t < 0.0:
		return Vector2i(-1, -1)
	var hit: Vector3 = ro + rd * t
	var fx: int = roundi(hit.x / TILE_SIZE + (float(_grid_w) + 1.0) * 0.5)
	var fz: int = roundi(hit.z / TILE_SIZE + (float(_grid_h) + 1.0) * 0.5)
	if fx < 1 or fx > _grid_w or fz < 1 or fz > _grid_h:
		return Vector2i(-1, -1)
	return Vector2i(fx, fz)


func _build_environment() -> void:
	var env_node: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#1c2b30")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.78, 0.76)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_node.environment = env
	add_child(env_node)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -25.0, 0.0)
	sun.light_color = Color(0.98, 0.94, 0.85)
	sun.light_energy = 1.4
	add_child(sun)

	camera = Camera3D.new()
	camera.fov = 40.0
	camera.position = Vector3(0.0, 12.6, 13.8)
	add_child(camera)
	camera.look_at(Vector3(0.0, 0.0, 0.3), Vector3.UP)


func _build_dock_scene() -> void:
	_dock_root = Node3D.new()
	add_child(_dock_root)

	var grass_mi: MeshInstance3D = MeshInstance3D.new()
	var gbox: BoxMesh = BoxMesh.new()
	gbox.size = Vector3(28.0, 0.2, 18.0)
	grass_mi.mesh = gbox
	grass_mi.material_override = _ferry_material("grass", false)
	grass_mi.position = Vector3(0.0, -0.1, 0.0)
	_dock_root.add_child(grass_mi)

	# 土岸、流水和系在岸边的最后一条渡船。
	var river: MeshInstance3D = MeshInstance3D.new()
	var rbox: BoxMesh = BoxMesh.new()
	rbox.size = Vector3(4.5, 0.22, 28.0)
	river.mesh = rbox
	river.material_override = _ferry_material("water", false)
	river.position = Vector3(4.2, -0.08, 0.0)
	_dock_root.add_child(river)

	var shore := preload("res://world/qixi_street.gd").new()
	_dock_root.add_child(shore)
	shore.landing()
	_stage_dock()

	# 红布药篓（q_herb）：缩回人物像素比例，附接触影与溪边系红布竹枝。
	_herb_sprite = Sprite3D.new()
	_herb_sprite.texture = PixelSpriteFactory.get_prop_texture("herb_basket")
	_herb_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_herb_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_herb_sprite.pixel_size = 0.028
	_herb_sprite.position = Vector3(-5.8, 0.44, 2.2)
	var basket_shadow := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.48
	disc.bottom_radius = 0.48
	disc.height = 0.004
	disc.radial_segments = 20
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color("#101b157a")
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material = smat
	basket_shadow.mesh = disc
	basket_shadow.scale.z = 0.68
	basket_shadow.position = Vector3(0.03, -0.415, 0.02)
	basket_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_herb_sprite.add_child(basket_shadow)
	var twig := MeshInstance3D.new()
	var stem := BoxMesh.new()
	stem.size = Vector3(0.045, 0.86, 0.045)
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color("#3b5c34")
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stem.material = tmat
	twig.mesh = stem
	twig.position = Vector3(0.46, -0.04, -0.04)
	twig.rotation.z = -0.18
	twig.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ribbon := MeshInstance3D.new()
	var cloth := BoxMesh.new()
	cloth.size = Vector3(0.24, 0.085, 0.022)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color("#b83c30")
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloth.material = cmat
	ribbon.mesh = cloth
	ribbon.position = Vector3(0.11, 0.24, 0.02)
	ribbon.rotation.z = -0.28
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	twig.add_child(ribbon)
	_herb_sprite.add_child(twig)
	_dock_root.add_child(_herb_sprite)


func _stage_dock() -> void:
	_dock_cast = DockDirector.new()
	_dock_cast.camera = camera
	_dock_root.add_child(_dock_cast)


func _ground_tint(c: Vector2i) -> Color:
	if c.x == _river_col:
		return Color.WHITE
	return Color("#9bb2a9") if (c.x + c.y) % 2 == 0 else Color("#8da290")


func _instance_tint(tint: Color) -> Color:
	# 与材质 albedo_color 不同，实例颜色直接参与乘法，须匹配当前渲染器的色彩空间。
	return tint.srgb_to_linear() if _linear_tints else tint


static func _ferry_material(kind: String, grid: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/ferry.gdshader")
	mat.set_shader_parameter("moss", preload("res://world/bank.png"))
	mat.set_shader_parameter("slab", preload("res://world/stone.png"))
	mat.set_shader_parameter("surface", {"grass": 0, "water": 1, "bridge": 2}[kind])
	mat.set_shader_parameter("grid", grid)
	return mat


static func warm_grid_resources() -> void:
	if _tile_shape != null:
		return
	_tile_shape = BoxMesh.new()
	_tile_shape.size = Vector3(TILE_SIZE - 0.06, 0.16, TILE_SIZE - 0.06)
	for kind: String in TILE_KINDS:
		_tile_materials[kind] = _ferry_material(kind, true)


func _add_tile_batch(kind: String, cells: Array) -> void:
	if cells.is_empty():
		return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = _tile_shape
	batch.instance_count = cells.size()
	for slot: int in range(cells.size()):
		var cell: Vector2i = cells[slot]
		var center := _cell_to_world(cell) + Vector3(0.0, -0.08, 0.0)
		batch.set_instance_transform(slot, Transform3D(Basis.IDENTITY, center))
		batch.set_instance_color(slot, _instance_tint(_ground_tint(cell)))
		_tile_batches[cell] = batch
		_tile_slots[cell] = slot
	var layer := MultiMeshInstance3D.new()
	layer.multimesh = batch
	layer.material_override = _tile_materials[kind]
	if chapter_battle:
		_workshop_floor = _tile_materials[kind].duplicate()
		_workshop_floor.set_shader_parameter("yard",true)
		layer.material_override = _workshop_floor
	_battle_root.add_child(layer)


func _build_battle_grid() -> void:
	_battle_root = Node3D.new()
	_battle_root.visible = false
	add_child(_battle_root)

	# 96 个独立地格合为按贴图分组的三批。点选仍由世界坐标反算，不依赖网格节点。
	warm_grid_resources()
	_linear_tints = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	_active_tint = _instance_tint(Color(1.32, 1.15, 0.58))
	var groups: Dictionary[String, Array] = {}
	for kind: String in TILE_KINDS:
		groups[kind] = []
	for y: int in range(1, _grid_h + 1):
		for x: int in range(1, _grid_w + 1):
			var tex_kind := "grass"
			if x == _river_col:
				tex_kind = "bridge" if _crossings.has(y) else "water"
			groups[tex_kind].append(Vector2i(x, y))
	for kind: String in TILE_KINDS:
		_add_tile_batch(kind, groups[kind])

	_telegraph_line = MeshInstance3D.new()
	var lm: BoxMesh = BoxMesh.new()
	lm.size = Vector3(0.1, 0.08, 2.0)
	_telegraph_line.mesh = lm
	var lmat: StandardMaterial3D = StandardMaterial3D.new()
	lmat.albedo_color = Color(0.95, 0.18, 0.15)
	lmat.emission_enabled = true
	lmat.emission = Color(1.0, 0.2, 0.15)
	lmat.emission_energy_multiplier = 2.0
	_telegraph_line.material_override = lmat
	_telegraph_line.visible = false
	_battle_root.add_child(_telegraph_line)
	if chapter_battle:
		_guard_ring = _floor_mark(Color("#5af8ea"),1.46)
		_guard_ring.position = _cell_to_world(GUARD_CELL)+Vector3.UP*0.12
		_guard_ring.hide()
	_cursor = _floor_mark(Color("#cdeee4"), 1.48)
	_cursor.hide()
	if chapter_battle:
		for p: Vector2i in [Vector2i(3,3),Vector2i(3,4),Vector2i(3,5)]:
			var marker := _floor_mark(Color("#f6c565"), 1.24)
			marker.position = _cell_to_world(p)+Vector3.UP*0.04
			_markers.append(marker)


func _build_ui() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 3
	add_child(layer)

	# 渡口探索 UI
	_dock_ui = Control.new()
	_dock_ui.theme = WuxiaTheme.create_theme()
	_dock_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dock_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_dock_ui)

	_btn_herb = _dock_marker("调查溪边红布条 · 拾取药篓")
	_btn_qin = _dock_marker("与秦婆交谈")
	_btn_path = _dock_marker("回大地图")
	Ink.bare(_dock_tip)
	_dock_tip.size = Vector2(180,56)
	_dock_tip.draw.connect(_draw_dock_tip)
	_dock_tip.pressed.connect(func() -> void:
		if _dock_near:
			_use_dock(_dock_near)
	)
	_dock_ui.add_child(_dock_tip)
	_dock_ui.resized.connect(_layout_dock)

	# 战棋 UI
	_battle_ui = Control.new()
	_battle_ui.theme = WuxiaTheme.create_theme()
	_battle_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_battle_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battle_ui.visible = false
	layer.add_child(_battle_ui)
	_battle_ui.add_child(_effects)
	_effects.landed.connect(_show_contact)
	_effects.pin_struck.connect(_show_pin)

	var btop: PanelContainer = PanelContainer.new()
	btop.anchor_left = 0.02
	btop.anchor_right = 0.98
	btop.offset_top = 20
	btop.offset_bottom = 143
	btop.add_theme_stylebox_override("panel",WuxiaTheme.create_panel_style(Color("#2c2019f5"),Color("#be985e"),1))
	_battle_ui.add_child(btop)
	btop.draw.connect(Scroll.rail.bind(btop))

	var btv: VBoxContainer = VBoxContainer.new()
	btop.add_child(btv)
	var btr: HBoxContainer = HBoxContainer.new()
	btv.add_child(btr)

	_hud_title = Label.new()
	_hud_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_title.add_theme_color_override("font_color", WuxiaTheme.GOLD_BRIGHT)
	_hud_title.add_theme_font_size_override("font_size",29)
	_hud_title.add_theme_font_override("font", WuxiaTheme.title_font())
	btr.add_child(_hud_title)
	_order.custom_minimum_size.x = 302
	_order.add_theme_color_override("font_color",WuxiaTheme.GOLD_BRIGHT)
	_order.add_theme_font_size_override("font_size",25)
	btr.add_child(_order)

	_btn_mode = Button.new()
	_btn_mode.pressed.connect(_toggle_mode)
	_btn_mode.focus_mode = Control.FOCUS_NONE
	btr.add_child(_btn_mode)
	_btn_auto.toggle_mode = true
	_btn_auto.focus_mode = Control.FOCUS_NONE
	_btn_auto.custom_minimum_size = Vector2(234,54)
	Scroll.command_style(_btn_auto,true)
	_btn_auto.draw.connect(Scroll.skill_mark.bind(_btn_auto,"auto"))
	_btn_auto.tooltip_text = "依当前战术行动，只在本场有效。按 R 随时接管。"
	_btn_auto.pressed.connect(_toggle_auto)
	btr.add_child(_btn_auto)

	var info := HBoxContainer.new()
	info.add_theme_constant_override("separation",16)
	btv.add_child(info)
	_hud_stats = Label.new()
	_hud_stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_stats.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hud_stats.clip_text = true
	_hud_stats.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hud_stats.add_theme_color_override("font_color", WuxiaTheme.MUTED_TEXT)
	_hud_stats.add_theme_font_size_override("font_size",23)
	info.add_child(_hud_stats)
	Ink.action(_btn_help,160,39,24)
	_btn_help.toggle_mode = true
	_btn_help.text = "F1  拆招"
	_btn_help.pressed.connect(func() -> void: _set_help(not _help.visible))
	info.add_child(_btn_help)
	_help.hide()
	_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battle_ui.add_child(_help)
	_help.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_help.offset_left = -545
	_help.offset_right = 545
	_help.offset_top = -552
	_help.offset_bottom = -231
	_help.draw.connect(_draw_help)
	if chapter_battle:
		_guard_hint = Label.new()
		_battle_ui.add_child(_guard_hint)
		_guard_hint.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_guard_hint.offset_left = -505
		_guard_hint.offset_right = 505
		_guard_hint.offset_top = 149
		_guard_hint.offset_bottom = 201
		_guard_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_guard_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_guard_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_guard_hint.add_theme_font_size_override("font_size",25)
		_guard_hint.add_theme_color_override("font_color",Color("#acfbe9"))
		_guard_hint.add_theme_stylebox_override("normal",WuxiaTheme.create_panel_style(Color("#171a19ed"),Color("#b89b6d"),1))
		_guard_hint.hide()

	var bbot: PanelContainer = PanelContainer.new()
	bbot.anchor_left = 0.02
	bbot.anchor_right = 0.98
	bbot.anchor_top = 1.0
	bbot.anchor_bottom = 1.0
	bbot.offset_top = -194
	bbot.offset_bottom = -20
	bbot.add_theme_stylebox_override("panel",WuxiaTheme.create_panel_style(Color("#231b16fa"),Color("#be985e"),1))
	_battle_ui.add_child(bbot)
	bbot.draw.connect(Scroll.rail.bind(bbot))
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation",18)
	bbot.add_child(strip)
	strip.add_child(_character)

	var bbv: VBoxContainer = VBoxContainer.new()
	bbv.add_theme_constant_override("separation", 10)
	bbv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bbv.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.add_child(bbv)

	_hud_log = Label.new()
	_hud_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud_log.custom_minimum_size.y = 44
	_hud_log.add_theme_font_size_override("font_size",22)
	_hud_log.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_intent.add_theme_font_size_override("font_size",30)
	_intent.add_theme_font_override("font",WuxiaTheme.title_font())
	_intent.add_theme_color_override("font_color",WuxiaTheme.GOLD_BRIGHT)
	_intent.hide()
	bbv.add_child(_intent)
	bbv.add_child(_hud_log)

	_skill_bar = HBoxContainer.new()
	_skill_bar.add_theme_constant_override("separation", 8)
	bbv.add_child(_skill_bar)

	_guard.text = "4 守势"
	_guard.tooltip_text = "结束本手。下次行动前，首次被击中只受 35% 气血伤害。"
	_guard.custom_minimum_size = Vector2(159,65)
	_guard.focus_mode = Control.FOCUS_NONE
	_guard.add_theme_font_size_override("font_size",23)
	Scroll.command_style(_guard)
	_guard.draw.connect(Scroll.skill_mark.bind(_guard,"skill_tingchaojue"))
	_guard.pressed.connect(_take_guard)
	_skill_bar.add_child(_guard)

	var btn_wait := Button.new()
	_wait = btn_wait
	btn_wait.text = "空格 待机"
	btn_wait.add_theme_font_size_override("font_size",23)
	btn_wait.custom_minimum_size = Vector2(183,65)
	btn_wait.focus_mode = Control.FOCUS_NONE
	Scroll.command_style(btn_wait)
	btn_wait.draw.connect(Scroll.skill_mark.bind(btn_wait,"wait"))
	btn_wait.pressed.connect(func() -> void:
		var act: Dictionary = _get_unit(_clock.active_unit_id)
		if not act.is_empty() and not _auto_enabled and not _battle_over and not _help.visible:
			_hud_log.text = "%s 待机。" % str(act["name"])
			_finish_active_turn(act)
	)
	_skill_bar.add_child(btn_wait)

	# 战斗结算弹窗
	_end_modal = PanelContainer.new()
	_end_modal.anchor_left = 0.5
	_end_modal.anchor_right = 0.5
	_end_modal.anchor_top = 0.5
	_end_modal.anchor_bottom = 0.5
	_end_modal.offset_left = -365
	_end_modal.offset_right = 365
	_end_modal.offset_top = -120
	_end_modal.offset_bottom = 120
	_end_modal.visible = false
	_end_modal.add_theme_stylebox_override("panel", WuxiaTheme.create_panel_style(Color("#2e2016fc"),WuxiaTheme.GOLD_BORDER,1))
	_battle_ui.add_child(_end_modal)

	var emv: VBoxContainer = VBoxContainer.new()
	emv.alignment = BoxContainer.ALIGNMENT_CENTER
	emv.add_theme_constant_override("separation", 18)
	_end_modal.add_child(emv)

	_end_text = Label.new()
	_end_text.add_theme_font_size_override("font_size",26)
	_end_text.add_theme_color_override("font_color", WuxiaTheme.GOLD_BRIGHT)
	_end_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	emv.add_child(_end_text)

	var emb: HBoxContainer = HBoxContainer.new()
	emb.alignment = BoxContainer.ALIGNMENT_CENTER
	emb.add_theme_constant_override("separation", 14)
	emv.add_child(emb)

	_btn_retry = Button.new()
	_btn_retry.text = "重试当前路线"
	_btn_retry.pressed.connect(func() -> void: start_ferry_battle(_battle_route))
	emb.add_child(_btn_retry)

	_btn_reload_auto = Button.new()
	_btn_reload_auto.text = "重选战术" if chapter_battle else "回到选船前自动档"
	_btn_reload_auto.pressed.connect(func() -> void:
		if chapter_battle:
			if GameState.load_slot("auto_workshop").ok:
				EventBus.scene_change_requested.emit("posthouse","")
			else:
				_end_text.text = "战前存档不可用，仍可重试。"
			return
		if not GameState.load_slot(GameState.AUTO_PRE_FERRY_SLOT).ok:
			_end_text.text = "渡前存档读取失败，可重试当前战斗。"
			return
		_in_battle = false
		BattleAudio.fighting(false)
		_battle_root.visible = false
		_battle_ui.visible = false
		if _dock_root == null:
			_build_dock_scene()
			_refresh_dock_ui()
		elif not _dock_cast:
			_stage_dock()
		_dock_root.visible = true
		_dock_ui.visible = true
		EventBus.ferry_choice_requested.emit()
	)
	emb.add_child(_btn_reload_auto)

	_btn_return_town = Button.new()
	_btn_return_town.text = "去驿簿前签字" if chapter_battle else "返回青溪镇交差"
	_btn_return_town.pressed.connect(func() -> void:
		if not _battle_over or not _btn_return_town.visible:
			return
		if chapter_battle:
			GameState.chapter_action("won", _study_attempt)
		else:
			EventBus.scene_change_requested.emit("qixi_town", "inn")
	)
	emb.add_child(_btn_return_town)


func _set_help(open: bool) -> void:
	if open and (not _in_battle or _battle_over):
		return
	_help.visible = open
	_btn_help.text = "F1  收起" if open else "F1  拆招"
	_btn_help.set_pressed_no_signal(open)
	# 只停本场棋盘和命中演出。F1 仍由场景处理，不暂停整棵场景树。
	_battle_root.process_mode = Node.PROCESS_MODE_DISABLED if open else Node.PROCESS_MODE_INHERIT
	_effects.process_mode = _battle_root.process_mode


func _draw_help() -> void:
	var title := "守渡"
	var goal := "护住阿九，撑到第四声梆响。提前击退所有敌人也能过关。"
	var tip := "先拦钩手。回合制轮到苏晚晴时，按 5 再点阿九可补血。"
	if chapter_battle:
		var rope: bool = GameState.chapter.tactic == "rope"
		title = "护车 · 断索" if rope else "护车 · 夺哨"
		goal = "第五声梆响前，分别点前索和后索出招，斩断两根吊索。" if rope else "第五声梆响前，击破哨卫领队的架势或将他击倒，夺下铜哨。"
		tip = "护住木车，等桑禾钉好三枚轮销。见红线，站进青圈替车挡箭。"
	elif _battle_route == "ledger":
		title = "截账"
		goal = "第四声梆响前，击破押匣人的架势或将他击倒。"
		tip = "走近桥过河。让陆铮靠近押匣人，再由沈清尘出手引他追击。"
	var w := _help.size.x
	_help.draw_rect(Rect2(Vector2.ZERO,_help.size),Color("#241913fa"))
	Scroll.roll(_help,w,0)
	Scroll.roll(_help,w,_help.size.y)
	Ink.diamond(_help,Vector2(40,47),11,Ink.CINNABAR,Ink.GOLD)
	Ink.write(_help,Vector2(64,58),title+"　·　拆招",32,Ink.GOLD)
	Ink.write(_help,Vector2(626,56),"战局已停　　F1 / Esc 或点击收起",24,Ink.SILK,443,true)
	Ink.rule(_help,Vector2(35,76),w-70,Scroll.BRASS)
	Ink.write(_help,Vector2(40,115),goal,28,Ink.GOLD,-1,true)
	Ink.write(_help,Vector2(40,160),tip,27,Ink.SILK,-1,true)
	Ink.write(_help,Vector2(40,204),"WASD / 方向键选金格　Tab 换目标　E / Enter 确认，或直接点击",25,Ink.SILK,-1,true)
	Ink.write(_help,Vector2(40,247),"1 普攻　2 / 3 选招　4 守势　5 续灯针　空格待机　R 托管 / 接管　T 切模式",25,Ink.SILK,-1,true)
	Ink.write(_help,Vector2(40,290),"守势结束本手。下次行动前，首次受击只受 35% 气血伤害。",25,Ink.GOLD,-1,true)


func _draw_attack_seal(button: Button) -> void:
	var spear: bool = _clock.active_unit_id == "mc_shen" and "skill_hengjianglan" in GameState.learned_skills
	Scroll.skill_mark(button,"skill_hengjianglan" if spear else "basic")


func _bind_loadout() -> void:
	for old: Button in _skill_buttons.values():
		_skill_bar.remove_child(old)
		old.queue_free()
	_skill_buttons.clear()
	_hotkeys = ["attack"]
	for id: String in GameState.equipped_arts:
		_hotkeys.append(id.trim_prefix("skill_"))
	_hotkeys.append("heal")
	for index in _hotkeys.size():
		var key := _hotkeys[index]
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(218,65)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size",23)
		Scroll.command_style(button)
		if key == "attack":
			button.text = "1　普攻"
			button.draw.connect(_draw_attack_seal.bind(button))
		else:
			var row: Dictionary = DataLoader.martial_arts["skill_xudengzhen" if key == "heal" else "skill_"+key]
			button.draw.connect(Scroll.skill_mark.bind(button,row.id))
			var detail := "施针" if key == "heal" else "破%d" % (int(row.posture) + int(_bonuses.posture))
			button.text = "%d %s %s" % [5 if key == "heal" else index + 1, row.name, detail]
			button.tooltip_text = "%s　·　范围 %d 格\n%s" % [row.category,row.range,row.desc]
		button.pressed.connect(_select_move.bind(key))
		_skill_bar.add_child(button)
		_skill_bar.move_child(button, index + 1 if key == "heal" else index)
		_skill_buttons[key] = button


func _select_move(key: String) -> void:
	if _battle_over or _help.visible or _auto_enabled or _clock.active_unit_id.is_empty():
		return
	_buffered.clear()
	_selected_skill = key
	_manual_skills[_clock.active_unit_id] = key
	for id: String in _skill_buttons:
		_skill_buttons[id].set_pressed_no_signal(id == key)
	_hud_log.text = "续灯针　·　点选友方回复气血" if key == "heal" else "已选 " + _skill_buttons[key].text + "　·　Tab 换目标，E 或点击出手"
	_preview_cell(_last_hover)


func _floor_mark(tint: Color, width: float) -> MeshInstance3D:
	var ring := TorusMesh.new()
	ring.inner_radius = width*0.40
	ring.outer_radius = width*0.50
	ring.rings = 24
	ring.ring_segments = 6
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var marker := MeshInstance3D.new()
	marker.mesh = ring
	marker.material_override = m
	marker.scale.y = 0.2
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_battle_root.add_child(marker)
	return marker


func _preview_cell(cell: Vector2i) -> void:
	var active := _get_unit(_clock.active_unit_id)
	_cursor.visible = not active.is_empty() and not _battle_over and _grid.walkable(cell)
	if not _cursor.visible:
		return
	_cursor.position = _cell_to_world(cell) + Vector3.UP*0.065
	var unit := _get_unit_at_cell(cell)
	var tint := Color("#ffffd3")
	if not unit.is_empty():
		var shown := _effects.readout(unit)
		var distance := Grid.distance(active.cell,cell)
		if unit.team == "enemy" and _selected_skill != "heal":
			var skill: Dictionary = {"name":"普攻","damage":24,"posture":20,"range":1}
			if _selected_skill != "attack":
				skill = DataLoader.martial_arts["skill_"+_selected_skill]
			elif active.sprite_role == "ally_lu":
				skill = DataLoader.martial_arts.skill_jieliu
			elif active.id == "mc_shen" and distance == 2 and "skill_hengjianglan" in GameState.learned_skills:
				skill = DataLoader.martial_arts.skill_hengjianglan
			skill = skill.duplicate()
			if active.id == "mc_shen":
				skill.posture += int(_bonuses.posture)
			var hit := Combat.strike(active,unit,skill)
			var reach := "需靠近" if distance > int(skill.range) else "可出手"
			if skill.get("id") == "skill_hengjianglan":
				var step: Vector2i = (cell-active.cell)/2
				if not Grid.STEPS.has(step) or not _get_unit_at_cell(active.cell+step).is_empty() or not _grid.footprint("line",active.cell,2,step).has(cell):
					reach = "枪路未通"
			tint = Color("#ff7051")
			var follow := ""
			var breaks: bool = hit.breaks
			if active.id == "mc_shen" and reach == "可出手" and hit.hp > 0 and hit.posture > 0:
				var landing := _landing(active,unit,skill)
				var assist := _assist_at(unit,landing)
				if not assist.is_empty():
					var dmg := mini(hit.hp, assist.damage)
					var loss := mini(hit.posture, assist.posture)
					breaks = hit.posture <= loss
					follow = "　＋%s 伤%d 破%d" % [assist.name,dmg,loss]
				elif landing != cell and not _assist_at(unit,cell).is_empty():
					follow = "　击退后超出追击范围"
			var outcome := "　◆ 可破防" if breaks and reach == "可出手" else ""
			_hud_stats.text = "%s　气血 %d/%d　架势 %d/%d　｜　%s · %s　预计伤害 %d，削架 %d%s%s" % [unit.name,shown.hp,unit.max_hp,shown.posture,unit.max_posture,skill.name,reach,hit.damage,hit.posture_loss,follow,outcome]
		else:
			_hud_stats.text = "%s　气血 %d/%d　架势 %d/%d　相距 %d 格" % [unit.name,shown.hp,unit.max_hp,shown.posture,unit.max_posture,distance]
	else:
		_hud_stats.text = "%s　·　%s　　Tab 换目标　4 守势　空格待机" % [active.name,"E 移动至此" if cell in _reachable_cells else "点击目标出招" if _turn_moved else "金格可移动"]
	_cursor.material_override.albedo_color = tint


const Parts := preload("res://world/workshop_props.gd")


func _prop_unit(id: String, part: String, scale_px: float) -> void:
	var a: Hd2dActor = _unit_actors[id]
	a.sprite.frame = 0
	a.sprite.hframes = 1
	a.sprite.vframes = 1
	a.battle_scale(1.0)
	a.sprite.texture = Parts.sprite(part)
	a.sprite.pixel_size = scale_px
	a.sprite.position.y = 0.65 if part == "cart" else 0.87
	a.sprite.offset = Vector2.ZERO


func _start_workshop() -> void:
	_guarded = false
	_guard_name = ""
	_fittings = 0
	_shown_pins = 0
	_saddle = GameState.equipment.accessory == "item_saddle"
	for ring: MeshInstance3D in _markers:
		ring.visible = true
	_add_unit("cart","木车","escort",Vector2i(2,4),68,68,20,20,0,"npc_qin")
	_prop_unit("cart","cart",0.030)
	_add_unit("sang","桑禾","escort",Vector2i(3,3),80,80,20,20,0,"sang")
	_unit_actors.sang.sprite.modulate = Color("#fff1dc")
	var guard := 72 if GameState.chapter.tactic == "whistle" else 58
	if "item_paper" in GameState.inventory:
		guard -= 8
	_add_unit("enemy_bearer","哨卫领队","enemy",Vector2i(8,4),136,136,guard,guard,0)
	_add_unit("enemy_hook","索钩手","enemy",Vector2i(8,6),68,68,39,39,0)
	_add_unit("enemy_crossbow","伏弩","enemy",Vector2i(10,3),58,58,33,33,0)
	if GameState.chapter.tactic == "rope":
		for i in 2:
			var id := "rope_%d" % i
			_add_unit(id, "前索" if i == 0 else "后索", "enemy",Vector2i(6,3) if i == 0 else Vector2i(7,6),23,23,18,18,0,"clue_umbrella")
			_prop_unit(id,"rope",0.029)
		_hud_log.text = "五轮内斩断两根吊索。每轮桑禾钉牢一枚轮销，护好木车。"
	else:
		var badge := Sprite3D.new()
		badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		badge.texture = Parts.sprite("whistle")
		badge.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		badge.pixel_size = 0.023
		badge.position = Vector3(-0.72,1.22,0.0)
		_unit_actors.enemy_bearer.add_child(badge)
		_hud_log.text = "五轮内夺哨。击破领队架势或打倒他，拖住追兵三轮。" + ("　透光纸识破埋伏，领队少 8 架势。" if "item_paper" in GameState.inventory else "")


func _objective_done() -> bool:
	if GameState.chapter.tactic == "rope":
		return not _get_unit("rope_0").alive and not _get_unit("rope_1").alive
	return not _get_unit("enemy_bearer").alive


func _fit_wheel() -> void:
	if _fittings < 3:
		var mark: MeshInstance3D = _markers[_fittings]
		var point := camera.unproject_position(mark.global_position + Vector3.UP * 0.32)
		var lag := _effects.play_hit(point + Vector2(8,-28), point, "hit", "落销  %d/3" % (_fittings+1),
			_unit_actors.cart.sprite, _unit_actors.sang.travel_left(), "pin", 0.11)
		_last_impact = maxf(_last_impact, lag + 0.35)
		_fittings += 1
		var sang := _get_unit("sang")
		var next := Vector2i(3, mini(5,3+_fittings))
		var path: Array[Vector2i] = []
		if _get_unit_at_cell(next).is_empty():
			path = _grid.path(sang.cell,next,_occupied())
		_walk(sang,path,MOVE_RANGE,lag+0.11)
	_refresh_battle_visuals()


func _show_pin() -> void:
	if _shown_pins >= _fittings:
		return
	_markers[_shown_pins].hide()
	_shown_pins += 1
	_show_contact("桑禾钉稳第 %d 枚轮销。%s" % [_shown_pins,"木车已能上路！" if _shown_pins == 3 else "再替我挡一阵！"])


func _interceptor() -> Dictionary:
	var unit := _get_unit_at_cell(GUARD_CELL)
	return unit if unit.get("id","") in ["mc_shen","ally"] else {}


func _fire_at_cart(enemy: Dictionary, cart: Dictionary) -> void:
	var guard := _interceptor()
	var block := not guard.is_empty()
	var target := guard if block else cart
	if block:
		_guarded = true
		_guard_name = target.name
	_enemy_hit(enemy, target, GUARD_DAMAGE if block else BOLT_DAMAGE, "护车挡箭" if block else "弩箭", block)


func _workshop_enemy(enemy: Dictionary) -> void:
	var cart := _get_unit("cart")
	# 埋伏在门外的第一支弩已上弦。封路能断后援，拦不住已经举起的弩。
	if enemy.id == "enemy_crossbow":
		if enemy.aiming:
			enemy.aiming = false
			_fire_at_cart(enemy,cart)
		elif _clock.gong_count == 0 or not _objective_done():
			enemy.aiming = true
			_hud_log.text = "伏弩瞄准木车，下一轮放箭！"
		return
	if enemy.id.begins_with("rope_") or _objective_done():
		return
	var hero := _get_unit("mc_shen")
	if enemy.id == "enemy_hook":
		var victim := hero if Grid.distance(enemy.cell, hero.cell) == 1 else cart
		if Grid.distance(enemy.cell, victim.cell) > 1:
			_walk(enemy, _grid.path(enemy.cell, victim.cell, _occupied(),1),2)
			return
		_enemy_hit(enemy, victim, 21, "钩袭")
		if victim == hero:
			var step: Vector2i = hero.cell-enemy.cell
			if _saddle:
				_saddle = false
				_hud_log.text = "稳鞍卸力，免去这次击退。"
			elif _grid.can_step(hero.cell,hero.cell+step, _occupied()):
				hero.cell += step
				_unit_actors.mc_shen.recoil(_cell_to_world(hero.cell),maxf(0,_last_impact-0.24))
	elif Grid.distance(enemy.cell,hero.cell) == 1:
		_enemy_hit(enemy, hero, 18, "反斩")
