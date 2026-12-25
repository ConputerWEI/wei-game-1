extends Node3D

## HD-2D 青溪竹林与雁回渡口 + 可玩 12×8 双模式战棋场。
## 坐标规则严格对齐 docs/03_序章_雁回渡.md：左上角 (1,1)，向右向下递增；
## 第 6 列为浅河，仅第 3 / 4 / 6 行可过（第 4 行近桥、第 6 行绕侧）。

const Grid = preload("res://combat/battle_grid.gd")
const Combat = preload("res://combat/combat_math.gd")
const DIRECTIONS := {Vector2i.UP: "↑", Vector2i.DOWN: "↓", Vector2i.LEFT: "←", Vector2i.RIGHT: "→"}
var _effects := preload("res://world/battle_feedback.gd").new()
var _highlighted := {}
var _normal_tiles := {}
var _bright_tiles := {}
var _assist_ready := true
var _victory_wait: Tween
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
var _battle_ui: Control
var _dock_ui: Control

var _tile_meshes: Dictionary = {} # Vector2i -> MeshInstance3D
var _unit_actors: Dictionary = {} # unit_id -> Hd2dActor
var _telegraph_line: MeshInstance3D
var _herb_sprite: Sprite3D

var _in_battle: bool = false
var _battle_route: String = ""
var _bonuses: Dictionary = {}
var _canvas_ready: bool = false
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
var _skill_bar: HBoxContainer
var _skill_buttons: Dictionary[String, Button] = {}
var _end_modal: PanelContainer
var _end_text: Label
var _btn_retry: Button
var _btn_reload_auto: Button
var _btn_return_town: Button
var _btn_herb: Button


func _ready() -> void:
	var area: Dictionary = DataLoader.maps.get("qixi_bamboo", {}).get("battle", {})
	if not area.is_empty():
		_grid_w = int(area.width)
		_grid_h = int(area.height)
		_river_col = int(area.river)
		_crossings.clear()
		for row: Variant in area.crossings:
			_crossings.append(int(row))
	var obstacles := {}
	for y: int in range(1, _grid_h + 1):
		if not _crossings.has(y):
			obstacles[Vector2i(_river_col, y)] = true
	_grid = Grid.new(Vector2i(_grid_w, _grid_h), obstacles)
	_build_environment()
	var battle_entry := GameState.quest_stage == "ferry_chosen" and not GameState.ferry_choice.is_empty()
	if not battle_entry:
		_build_dock_scene()
	_build_battle_grid()
	_build_ui()
	EventBus.state_changed.connect(_refresh_dock_ui)
	_refresh_dock_ui()
	if battle_entry:
		start_ferry_battle(GameState.ferry_choice)


func set_input_locked(locked: bool) -> void:
	if _dock_ui != null and not _in_battle:
		_dock_ui.visible = not locked


func _refresh_dock_ui() -> void:
	if _herb_sprite != null:
		_herb_sprite.visible = not bool(GameState.flags.get("q_herb_collected", false))
	if _btn_herb != null:
		var got: bool = bool(GameState.flags.get("q_herb_collected", false))
		_btn_herb.disabled = got
		_btn_herb.text = "已拾取止血草药篓" if got else "调查溪边红布条 · 拾取药篓"


func _spawn_cell(unit_id: String, fallback: Vector2i) -> Vector2i:
	var spawns: Dictionary = DataLoader.maps.get("qixi_bamboo", {}).get("battle", {}).get("spawns", {})
	var cell: Array = spawns.get(unit_id, [])
	return Vector2i(int(cell[0]), int(cell[1])) if cell.size() == 2 else fallback


func start_ferry_battle(route: String) -> void:
	if _victory_wait != null:
		_victory_wait.kill()
	_effects.clear()
	_assist_ready = true
	_bonuses = GameState.meridian_bonuses()
	_canvas_ready = GameState.ferry_tactic == "canvas"
	_in_battle = true
	_battle_route = route
	if _dock_root != null:
		_dock_root.visible = false
	_dock_ui.visible = false
	_battle_root.visible = true
	_battle_ui.visible = true
	_end_modal.visible = false

	_clock.reset(GameState.combat_mode)
	_turn_moved = false
	_selected_skill = "attack"
	_battle_over = false
	_rt_accum = 0.0

	_units.clear()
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
	if route == "rescue":
		_add_unit("npc_ajiu", "阿九", "escort", _spawn_cell("npc_ajiu", Vector2i(2, 4)), 60, 60, 30, 30, 0)

	_add_unit("enemy_bearer", "押匣人", "enemy", _spawn_cell("enemy_bearer", Vector2i(9, 4)), 140, 140, 60, 60, 0)
	_add_unit("enemy_hook", "钩手", "enemy", _spawn_cell("enemy_hook", Vector2i(7, 5)), 75, 75, 40, 40, 0)
	_add_unit("enemy_crossbow", "弩手", "enemy", _spawn_cell("enemy_crossbow", Vector2i(10, 3)), 65, 65, 30, 30, 0)

	var clue_hint := ""
	if GameState.ferry_tactic == "rope":
		_get_unit("enemy_bearer").posture -= 10
		clue_hint = "【秦婆勾住匣绳，押匣人架势 -10】"
	elif _canvas_ready:
		clue_hint = "【秦婆挑起湿篷，可挡下首箭】"
	elif GameState.flags.umbrella_clue:
		clue_hint = "【已识别押匣人身份】"
	_refresh_battle_visuals()
	var route_name: String = "守渡（保护阿九）" if route == "rescue" else "截账（破防押匣人）"
	_hud_log.text = "战斗开始：%s %s。按 Tab 可随时切换回合/即时模式（保留集气进度）。" % [route_name, clue_hint]
	_advance_to_next_ready()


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
		"sprite_role": sprite_role if not sprite_role.is_empty() else id
	}
	_units.append(u)
	var actor: Hd2dActor = Hd2dActor.new()
	var color: Color = Color(0.98, 0.88, 0.56) if team == "player" else (Color(0.65, 0.92, 0.72) if team in ["ally", "escort"] else Color(0.96, 0.55, 0.50))
	actor.setup(str(u["sprite_role"]), display, color)
	actor.name_label.font_size = 25
	actor.position = _cell_to_world(cell)
	_battle_root.add_child(actor)
	if id == "mc_shen":
		actor.sprite.frame = 2
	elif sprite_role == "ally_lu":
		actor.sprite.flip_h = true
	_unit_actors[id] = actor


func _process(delta: float) -> void:
	if not _in_battle or _battle_over:
		return
	if not _clock.active_unit_id.is_empty():
		return
	# 切回回合制时，队友尚未行动也必须继续推进，不能卡在两个指令之间。
	if GameState.combat_mode == "TURN_BASED":
		_advance_to_next_ready()
	else:
		_rt_accum += delta
		if _rt_accum >= 0.08:
			_rt_accum = 0.0
			_advance_to_next_ready()


func _input(event: InputEvent) -> void:
	if not _in_battle or _battle_over:
		return
	if event.is_action_pressed("toggle_combat_mode"):
		get_viewport().set_input_as_handled()
		var new_mode: String = GameState.request_mode_toggle()
		_hud_log.text = "已切换至【%s】，当前集气与梆声（%d/%d）完整保留。" % ["回合模式" if new_mode == "TURN_BASED" else "即时模式", _clock.gong_count, _clock.max_gongs]
		_refresh_battle_visuals()
		return


func _unhandled_input(event: InputEvent) -> void:
	if not _in_battle or _battle_over:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not _clock.active_unit_id.is_empty():
			var cell: Vector2i = _pick_cell_under_mouse(mb.position)
			if cell != Vector2i(-1, -1):
				_on_grid_cell_clicked(cell)


func _move_range(unit: Dictionary) -> int:
	return MOVE_RANGE + (int(_bonuses.move) if unit.id == "mc_shen" else 0)


func _advance_to_next_ready() -> void:
	_clock.set_mode(GameState.combat_mode)
	while not _battle_over:
		var event := _clock.next_event(_units)
		match event.type:
			"turn":
				var unit: Dictionary = event.unit
				if event.control == "manual":
					_turn_moved = false
					_selected_skill = "attack"
					_reachable_cells = _compute_reachable_cells(unit.cell, _move_range(unit))
					_refresh_battle_visuals()
					return
				if unit.team == "enemy":
					_run_enemy_turn(unit)
				else:
					_run_ally_ai(unit)
				_clock.finish_turn(unit)
			"gong":
				_hud_log.text = "第 %d / %d 声梆响！" % [event.gong_count, event.max_gongs]
			_:
				return
		if _check_battle_end():
			return


func _on_grid_cell_clicked(cell: Vector2i) -> void:
	var active: Dictionary = _get_unit(_clock.active_unit_id)
	if active.is_empty():
		return
	var target_unit: Dictionary = _get_unit_at_cell(cell)

	# 点击目标单位 → 直接施放当前选中技能
	if not target_unit.is_empty() and str(target_unit["id"]) != _clock.active_unit_id:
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
		_hud_log.text = "%s 移至 (%d,%d)，请点击敌人/队友施展招式或待机。" % [str(active["name"]), cell.x, cell.y]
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
		var skill := {"name": "普攻", "range": 1, "damage": 24, "posture": 20, "push": 0}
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
			if attacker.id != "mc_shen" or skill_id not in GameState.learned_skills or skill_key not in ["boyu", "koumen"]:
				_hud_log.text = "此招需由习得该武学的主角施展。"
				return
			skill = DataLoader.martial_arts[skill_id]
		if Grid.distance(attacker.cell, target.cell) > int(skill.range):
			_hud_log.text = "【%s】距离不足，请先移动贴近。" % skill.name
			return
		_strike(attacker, target, skill)
		if attacker.id == "mc_shen" and target.alive:
			_try_assist(target)
	_finish_active_turn(attacker)


# 同伴按攻击后的位置援手一次。伤害固定，不递归触发，不挪用同伴的行动。
func _try_assist(target: Dictionary) -> void:
	var ally := _get_unit("ally")
	if not _assist_ready or ally.is_empty() or not ally.alive or not target.alive or target.team != "enemy":
		return
	var needle: bool = ally.sprite_role == "ally_su"
	var action: Dictionary = DataLoader.martial_arts["assist_yinzhen" if needle else "assist_guojiang"]
	var reach := int(action.range) + int(not needle and ally.cell.x > _river_col)
	if Grid.distance(ally.cell, target.cell) > reach:
		return
	_assist_ready = false
	var damage := mini(target.hp, action.damage)
	var posture := mini(target.posture, action.posture)
	target.hp -= damage
	target.posture -= posture
	target.alive = target.hp > 0 and target.posture > 0
	var move: String = action.name
	var tag := "破防" if target.posture == 0 else ("追击" if target.alive else "击倒")
	_feedback(ally, target, "break" if target.posture == 0 else "assist", "%s · %s −%d" % [move, tag, damage])
	_hud_log.text += "  |  %s【%s】%s，气血 −%d、架势 −%d" % [ally.name, move, tag, damage, posture]


func _heal(actor: Dictionary, target: Dictionary) -> bool:
	var needle: Dictionary = DataLoader.martial_arts.skill_xudengzhen
	if target.team == "enemy" or not target.alive or Grid.distance(actor.cell, target.cell) > int(needle.range):
		return false
	var amount := int(needle.heal) + (int(_bonuses.heal) if actor.id == "mc_shen" else 0)
	var before: int = target.hp
	target.hp = mini(int(target.max_hp), int(target.hp) + amount)
	if target.hp > before:
		_feedback(actor, target, "heal", "续灯 +%d" % (target.hp - before))
	_hud_log.text = "%s 施展【%s】，%s 气血回至 %d/%d。" % [actor.name, needle.name, target.name, target.hp, target.max_hp]
	return true


func _feedback(actor: Dictionary, target: Dictionary, kind: String, caption: String) -> void:
	var center := Vector3.UP * 0.82
	var source := camera.unproject_position(_cell_to_world(actor.cell) + center)
	var hit := camera.unproject_position(_cell_to_world(target.cell) + center)
	var victim: Hd2dActor = _unit_actors[target.id]
	var delay := _effects.play_hit(source, hit, kind, caption, victim.sprite)
	var striker: Hd2dActor = _unit_actors[actor.id]
	if kind != "heal" and actor.id != "enemy_crossbow":
		var direction := (_cell_to_world(target.cell) - _cell_to_world(actor.cell)).normalized()
		striker.lunge(direction, delay)
	if not target.alive:
		victim.withdraw(delay + _effects.PAUSE)


func _strike(actor: Dictionary, target: Dictionary, skill: Dictionary) -> void:
	var delta_cell: Vector2i = target.cell - actor.cell
	var step := Vector2i(signi(delta_cell.x), signi(delta_cell.y))
	if Grid.STEPS.has(step):
		actor.facing = step
	if actor.id == "mc_shen" and _bonuses.posture > 0:
		skill = skill.duplicate()
		skill.posture += int(_bonuses.posture)
	var result := Combat.strike(actor, target, skill)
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
	_feedback(actor, target, "break" if result.breaks else "hit", caption)
	var extra := ""
	if not target.alive:
		extra = " · 破防退场" if result.breaks else " · 击倒"
	elif int(skill.get("push", 0)) > 0 and _grid.can_step(target.cell, target.cell + step, _occupied()):
		target.cell += step
		extra = " · 击退"
	_hud_log.text = "%s【%s】%s%s，气血 -%d、架势 -%d%s" % [actor.name, skill.name, hit_type, target.name, result.damage, result.posture_loss, extra]


func _finish_active_turn(unit: Dictionary) -> void:
	_clock.finish_turn(unit)
	_reachable_cells.clear()
	_refresh_battle_visuals()
	if _check_battle_end():
		return
	if GameState.combat_mode == "TURN_BASED":
		_advance_to_next_ready()


func _run_ally_ai(ally: Dictionary) -> void:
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


func _run_enemy_turn(enemy: Dictionary) -> void:
	var eid: String = str(enemy["id"])
	if eid == "enemy_crossbow":
		var aiming: bool = bool(enemy["aiming"])
		if not aiming:
			enemy["aiming"] = true
			_hud_log.text = "弩手举弩瞄准（红线预警）！下一轮将放箭！"
		else:
			enemy["aiming"] = false
			var target: Dictionary = _get_unit("npc_ajiu" if _battle_route == "rescue" else "mc_shen")
			if _canvas_ready:
				_canvas_ready = false
				_feedback(enemy, target, "block", "湿篷 · 挡箭")
				_hud_log.text = "秦婆挑起湿篷，头一箭扎进了篷布。破篷再挡不住下一箭了。"
				return
			if not target.is_empty() and bool(target["alive"]):
				var dmg: int = 20 if str(target["id"]) == "npc_ajiu" else 16
				dmg = mini(target.hp, dmg)
				target["hp"] = maxi(0, int(target["hp"]) - dmg)
				if int(target["hp"]) <= 0:
					target["alive"] = false
				_feedback(enemy, target, "enemy", "弩箭  −%d" % dmg)
				_hud_log.text = "弩手放箭！%s 气血 -%d（余 %d）。" % [str(target["name"]), dmg, int(target["hp"])]
		return

	if eid == "enemy_hook":
		var target: Dictionary = _get_unit("npc_ajiu") if _battle_route == "rescue" else _get_unit("mc_shen")
		if not target.is_empty() and bool(target["alive"]):
			var ec: Vector2i = enemy["cell"] as Vector2i
			var tc: Vector2i = target["cell"] as Vector2i
			if Grid.distance(ec, tc) == 1:
				enemy.facing = tc - ec
				var dmg := 20 if target.id == "npc_ajiu" else Combat.damage(15, 1, 0, Combat.side(ec, tc, target.facing))
				dmg = mini(target.hp, dmg)
				target.hp = maxi(0, int(target.hp) - dmg)
				target.alive = target.hp > 0
				_feedback(enemy, target, "enemy", "钩袭  −%d" % dmg)
				_hud_log.text = "钩手突袭 %s（气血 -%d）。" % [target.name, dmg]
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
		_finish_battle(false, "主角倒地，渡口之战失利。")
		return true

	if _battle_route == "rescue":
		var ajiu: Dictionary = _get_unit("npc_ajiu")
		if ajiu.is_empty() or not bool(ajiu["alive"]) or int(ajiu["hp"]) <= 0:
			_finish_battle(false, "阿九重伤不治，守渡失败（未写入任何永久奖励）。")
			return true
		var any_enemy: bool = false
		for u: Dictionary in _units:
			if str(u["team"]) == "enemy" and bool(u["alive"]):
				any_enemy = true
				break
		if not any_enemy or _clock.gong_count >= _clock.max_gongs:
			_finish_battle(true, "第四声梆响！阿九成功登船脱险，守渡胜利！")
			return true
	else:
		var bearer: Dictionary = _get_unit("enemy_bearer")
		if bearer.is_empty() or int(bearer["hp"]) <= 0 or int(bearer["posture"]) <= 0:
			_finish_battle(true, "押匣人破防！渡账落入掌中，截账胜利！")
			return true
		if _clock.gong_count >= _clock.max_gongs:
			_finish_battle(false, "第四声梆响已至，未能破防押匣人，截账失败。")
			return true
	return false


func _finish_battle(won: bool, message: String) -> void:
	_battle_over = true
	_clock.active_unit_id = ""
	GameState.complete_ferry_battle(_battle_route, won)
	# 战斗逻辑已完成。等最后一道刀光落下再显示结算面板，重试会取消旧回调。
	if _effects.is_processing():
		_victory_wait = create_tween()
		_victory_wait.tween_interval(0.52)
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
		actor.position = _cell_to_world(u["cell"] as Vector2i)
		actor.set_highlighted(uid == _clock.active_unit_id)
		var direction: String = DIRECTIONS.get(u.facing, "")
		var tag: String = "%s%s %d" % [u.name, direction if u.team != "escort" else "", u.hp]
		actor.set_display_name(tag)

	# 只重绘本次变化的可达格。
	var lit := {}
	for cell: Vector2i in _reachable_cells:
		lit[cell] = true
		if not _highlighted.has(cell):
			_tile_meshes[cell].material_override = _bright_tiles[cell]
	for cell: Vector2i in _highlighted:
		if not lit.has(cell):
			_tile_meshes[cell].material_override = _normal_tiles[cell]
	_highlighted = lit

	# 弩手红线预警
	var xbow: Dictionary = _get_unit("enemy_crossbow")
	var target: Dictionary = _get_unit("npc_ajiu") if _battle_route == "rescue" else _get_unit("mc_shen")
	if _telegraph_line != null:
		if not xbow.is_empty() and bool(xbow["alive"]) and bool(xbow["aiming"]) and not target.is_empty() and bool(target["alive"]):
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
		_btn_mode.text = "模式：%s (Tab 切换)" % mode_str
	var active_u: Dictionary = _get_unit(_clock.active_unit_id)
	var active_txt: String = "%s (集气 %d)" % [str(active_u["name"]), int(active_u["atb"])] if not active_u.is_empty() else "时钟推进中"
	var goal_txt: String = ""
	if _battle_route == "rescue":
		var ajiu_u: Dictionary = _get_unit("npc_ajiu")
		goal_txt = "阿九 HP %d/60" % int(ajiu_u.get("hp", 0))
	else:
		var b_u: Dictionary = _get_unit("enemy_bearer")
		goal_txt = "押匣人 架势 %d/60" % int(b_u.get("posture", 0))
	_hud_title.text = "雁回渡战棋 · %s · 梆声 %d/%d · %s" % ["守渡" if _battle_route == "rescue" else "截账", _clock.gong_count, _clock.max_gongs, goal_txt]
	_hud_stats.text = "当前：%s  |  模拟步：%d" % [active_txt, _clock.sim_steps]
	if _canvas_ready:
		_hud_stats.text += "  |  湿篷可挡首箭"

	if _assist_ready:
		_hud_stats.text += "  |  主角命中后可追击一次 · " + ("苏晚晴距敌 3 格内" if _battle_route == "rescue" else "陆铮距敌 2 格内，过河后 3 格")

	if _skill_bar != null:
		_skill_bar.visible = not active_u.is_empty() and not _battle_over
		if _skill_bar.visible:
			var attack: Button = _skill_buttons.attack
			attack.text = "截流 (-22架势)" if active_u.sprite_role == "ally_lu" else "普攻 (-20架势)"
			if active_u.id == "mc_shen" and "skill_hengjianglan" in GameState.learned_skills:
				attack.text = "普攻 / 横江拦 (两格)"
			for key: String in ["boyu", "koumen"]:
				_skill_buttons[key].disabled = active_u.id != "mc_shen"
			_skill_buttons.heal.disabled = active_u.sprite_role != "ally_su" and not (active_u.id == "mc_shen" and "skill_xudengzhen" in GameState.learned_skills)


func _compute_reachable_cells(origin: Vector2i, max_steps: int) -> Array[Vector2i]:
	return _grid.reachable(origin, max_steps, _occupied())


func _occupied() -> Dictionary:
	var result := {}
	for unit: Dictionary in _units:
		if unit.alive:
			result[unit.cell] = true
	return result


func _walk(unit: Dictionary, route: Array[Vector2i], budget: int) -> void:
	for index: int in range(mini(budget, route.size())):
		unit.facing = route[index] - unit.cell
		unit.cell = route[index]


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
	var gmat: StandardMaterial3D = StandardMaterial3D.new()
	gmat.albedo_texture = PixelSpriteFactory.get_ground_texture("grass")
	gmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	gmat.uv1_scale = Vector3(8, 5, 1)
	grass_mi.material_override = gmat
	grass_mi.position = Vector3(0.0, -0.1, 0.0)
	_dock_root.add_child(grass_mi)

	# 浅河示意
	var river: MeshInstance3D = MeshInstance3D.new()
	var rbox: BoxMesh = BoxMesh.new()
	rbox.size = Vector3(4.5, 0.22, 18.0)
	river.mesh = rbox
	var rmat: StandardMaterial3D = StandardMaterial3D.new()
	rmat.albedo_texture = PixelSpriteFactory.get_ground_texture("water")
	rmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	rmat.uv1_scale = Vector3(2, 6, 1)
	river.material_override = rmat
	river.position = Vector3(4.2, -0.08, 0.0)
	_dock_root.add_child(river)

	# 渡口人物
	for spec: Array in [
		["mc_shen", GameState.player_name, Vector3(-3.0, 0, 1.0)],
		["ally_su", "苏晚晴", Vector3(-1.4, 0, -0.6)],
		["npc_ajiu", "阿九（伤）", Vector3(-2.6, 0, -1.2)],
		["ally_lu", "陆铮", Vector3(0.5, 0, 1.6)],
		["npc_qin", "船娘秦婆", Vector3(1.4, 0, -0.2)]
	]:
		var a: Hd2dActor = Hd2dActor.new()
		a.setup(str(spec[0]), str(spec[1]))
		a.position = spec[2] as Vector3
		_dock_root.add_child(a)

	# 药篓占位（q_herb）
	_herb_sprite = Sprite3D.new()
	_herb_sprite.texture = PixelSpriteFactory.get_prop_texture("herb_basket")
	_herb_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_herb_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_herb_sprite.pixel_size = 0.06
	_herb_sprite.position = Vector3(-5.8, 0.55, 2.2)
	_dock_root.add_child(_herb_sprite)


func _ground_tint(c: Vector2i) -> Color:
	if c.x == _river_col:
		return Color(0.62, 0.45, 0.28) if _crossings.has(c.y) else Color(0.24, 0.48, 0.60)
	return Color(0.32, 0.44, 0.28) if (c.x + c.y) % 2 == 0 else Color(0.28, 0.39, 0.24)


func _build_battle_grid() -> void:
	_battle_root = Node3D.new()
	_battle_root.visible = false
	add_child(_battle_root)

	var materials := {}
	var bm := BoxMesh.new()
	bm.size = Vector3(TILE_SIZE - 0.06, 0.16, TILE_SIZE - 0.06)
	for y: int in range(1, _grid_h + 1):
		for x: int in range(1, _grid_w + 1):
			var c: Vector2i = Vector2i(x, y)
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = bm
			var tex_kind: String = "grass"
			if x == _river_col and _crossings.has(y):
				tex_kind = "bridge"
			elif x == _river_col:
				tex_kind = "water"
			var tint := _ground_tint(c)
			if not materials.has(tint):
				var mat := StandardMaterial3D.new()
				mat.albedo_color = tint
				mat.albedo_texture = PixelSpriteFactory.get_ground_texture(tex_kind)
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				materials[tint] = mat
			if not materials.has(tex_kind):
				var bright: StandardMaterial3D = materials[tint].duplicate()
				bright.albedo_color = Color(0.88, 0.80, 0.40)
				materials[tex_kind] = bright
			_bright_tiles[c] = materials[tex_kind]
			_normal_tiles[c] = materials[tint]
			mi.material_override = _normal_tiles[c]
			mi.position = _cell_to_world(c) + Vector3(0.0, -0.08, 0.0)
			_battle_root.add_child(mi)
			_tile_meshes[c] = mi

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

	var dock_bar: PanelContainer = PanelContainer.new()
	dock_bar.anchor_left = 0.5
	dock_bar.anchor_right = 0.5
	dock_bar.anchor_top = 1.0
	dock_bar.anchor_bottom = 1.0
	dock_bar.offset_left = -380
	dock_bar.offset_right = 380
	dock_bar.offset_top = -126
	dock_bar.offset_bottom = -32
	_dock_ui.add_child(dock_bar)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 18)
	dock_bar.add_child(hbox)

	_btn_herb = Button.new()
	_btn_herb.text = "调查溪边红布条 · 拾取药篓"
	_btn_herb.pressed.connect(func() -> void:
		var r: Dictionary = GameState.submit_scene_event("q_herb_collect")
		var d: Dictionary = DataLoader.get_dialogue("q_herb_collect", GameState.get_dialogue_vars())
		if not r.get("dialogue_ids", []).is_empty():
			EventBus.dialogue_requested.emit(d)
	)
	hbox.add_child(_btn_herb)

	var btn_ferry: Button = Button.new()
	btn_ferry.text = "与秦婆交谈 · 渡口一诺"
	btn_ferry.pressed.connect(func() -> void: EventBus.ferry_choice_requested.emit())
	hbox.add_child(btn_ferry)

	var btn_back: Button = Button.new()
	btn_back.text = "回大地图"
	btn_back.pressed.connect(func() -> void: EventBus.scene_change_requested.emit("world_map_mini", ""))
	hbox.add_child(btn_back)

	# 战棋 UI
	_battle_ui = Control.new()
	_battle_ui.theme = WuxiaTheme.create_theme()
	_battle_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_battle_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battle_ui.visible = false
	layer.add_child(_battle_ui)
	_battle_ui.add_child(_effects)

	var btop: PanelContainer = PanelContainer.new()
	btop.anchor_left = 0.02
	btop.anchor_right = 0.98
	btop.anchor_top = 0.08
	btop.offset_bottom = 148
	_battle_ui.add_child(btop)

	var btv: VBoxContainer = VBoxContainer.new()
	btop.add_child(btv)
	var btr: HBoxContainer = HBoxContainer.new()
	btv.add_child(btr)

	_hud_title = Label.new()
	_hud_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_title.add_theme_color_override("font_color", WuxiaTheme.GOLD_BRIGHT)
	btr.add_child(_hud_title)

	_btn_mode = Button.new()
	_btn_mode.pressed.connect(func() -> void:
		GameState.request_mode_toggle()
		_refresh_battle_visuals()
	)
	btr.add_child(_btn_mode)

	_hud_stats = Label.new()
	_hud_stats.add_theme_color_override("font_color", WuxiaTheme.MUTED_TEXT)
	btv.add_child(_hud_stats)

	var bbot: PanelContainer = PanelContainer.new()
	bbot.anchor_left = 0.06
	bbot.anchor_right = 0.94
	bbot.anchor_top = 1.0
	bbot.anchor_bottom = 1.0
	bbot.offset_top = -150
	bbot.offset_bottom = -20
	_battle_ui.add_child(bbot)

	var bbv: VBoxContainer = VBoxContainer.new()
	bbv.add_theme_constant_override("separation", 10)
	bbot.add_child(bbv)

	_hud_log = Label.new()
	_hud_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bbv.add_child(_hud_log)

	_skill_bar = HBoxContainer.new()
	_skill_bar.add_theme_constant_override("separation", 12)
	bbv.add_child(_skill_bar)

	for s_spec: Array in [
		["普攻 (-20架势)", "attack"],
		["拨雨 (击退)", "boyu"],
		["叩门 (-30架势)", "koumen"],
		["续灯针 (+25血)", "heal"]
	]:
		var key_str: String = str(s_spec[1])
		var sb: Button = Button.new()
		sb.text = str(s_spec[0])
		sb.pressed.connect(func() -> void:
			_selected_skill = key_str
			_hud_log.text = "已选招式：%s，请点击对应目标。" % sb.text
		)
		_skill_buttons[key_str] = sb
		_skill_bar.add_child(sb)

	var btn_wait: Button = Button.new()
	btn_wait.text = "待机（结束回合）"
	btn_wait.pressed.connect(func() -> void:
		var act: Dictionary = _get_unit(_clock.active_unit_id)
		if not act.is_empty():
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
	_end_modal.offset_left = -280
	_end_modal.offset_right = 280
	_end_modal.offset_top = -120
	_end_modal.offset_bottom = 120
	_end_modal.visible = false
	_battle_ui.add_child(_end_modal)

	var emv: VBoxContainer = VBoxContainer.new()
	emv.alignment = BoxContainer.ALIGNMENT_CENTER
	emv.add_theme_constant_override("separation", 18)
	_end_modal.add_child(emv)

	_end_text = Label.new()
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
	_btn_reload_auto.text = "回到选船前自动档"
	_btn_reload_auto.pressed.connect(func() -> void:
		if not GameState.load_slot(GameState.AUTO_PRE_FERRY_SLOT).ok:
			EventBus.toast_requested.emit("渡前存档读取失败，可重试当前战斗。")
			return
		_in_battle = false
		_battle_root.visible = false
		_battle_ui.visible = false
		if _dock_root == null:
			_build_dock_scene()
			_refresh_dock_ui()
		_dock_root.visible = true
		_dock_ui.visible = true
		EventBus.ferry_choice_requested.emit()
	)
	emb.add_child(_btn_reload_auto)

	_btn_return_town = Button.new()
	_btn_return_town.text = "返回青溪镇交差"
	_btn_return_town.pressed.connect(func() -> void: EventBus.scene_change_requested.emit("qixi_town", "inn"))
	emb.add_child(_btn_return_town)
