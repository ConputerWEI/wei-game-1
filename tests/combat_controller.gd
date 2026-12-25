extends SceneTree

## 独立无头边界单元测试：CombatController 双模式战斗时钟（T1-06a）。
## 运行方式：godot --headless --path game --script ../tests/combat_controller.gd

const Clock = preload("res://combat/combat_controller.gd")

var checks: int = 0
var failures: int = 0


func _init() -> void:
	_run_all()
	if failures == 0:
		print("COMBAT_CONTROLLER_PASS checks=%d" % checks)
		quit(0)
	else:
		printerr("COMBAT_CONTROLLER_FAIL failures=%d checks=%d" % [failures, checks])
		quit(1)


func _check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		printerr("FAIL " + label)


func _make_ferry_units(include_escort: bool = true) -> Array[Dictionary]:
	var units: Array[Dictionary] = [
		{"id": "enemy_crossbow", "team": "enemy", "alive": true, "atb": 0},
		{"id": "enemy_hook", "team": "enemy", "alive": true, "atb": 0},
		{"id": "enemy_bearer", "team": "enemy", "alive": true, "atb": 0},
		{"id": "ally", "team": "ally", "alive": true, "atb": 0},
		{"id": "mc_shen", "team": "player", "alive": true, "atb": 0}
	]
	if include_escort:
		units.append({"id": "npc_ajiu", "team": "escort", "alive": true, "atb": 0})
	return units


func _find_unit(units: Array[Dictionary], uid: String) -> Dictionary:
	for u: Dictionary in units:
		if str(u["id"]) == uid:
			return u
	return {}


func _run_all() -> void:
	_test_zero_start_and_tie_order()
	_test_real_time_tie_order_and_custom_actor()
	_test_gong_waits_for_all_ready_units()
	_test_fourth_gong_boundary_f04()
	_test_990_to_1000_and_mode_switch_f06()
	_test_control_routing_and_no_stall()
	_test_edge_cases()


func _test_zero_start_and_tie_order() -> void:
	var clock: Clock = Clock.new()
	var units: Array[Dictionary] = _make_ferry_units(true)

	# 1. 从 0 开始推进 100 步，全部非护送单位达 1000，护送单位保持 0
	var first: Dictionary = clock.next_event(units)
	_check(first["type"] == "turn" and first["unit_id"] == "mc_shen", "first ready is mc_shen")
	_check(first["control"] == "manual", "mc_shen is manual")
	_check(clock.sim_steps == 100, "exact 100 ticks to first action")
	_check(clock.gong_pending and clock.gong_count == 0, "gong pending but not yet settled")
	_check(clock.active_unit_id == "mc_shen", "active_unit_id set on manual turn")
	for u: Dictionary in units:
		if u["team"] == "escort":
			_check(int(u["atb"]) == 0, "escort atb stays 0")
		else:
			_check(int(u["atb"]) == 1000, "actor atb reached 1000: " + str(u["id"]))

	# 2. 同刻顺序严格按 TIE_ORDER，与数组存放顺序无关
	var expected_order: Array[String] = ["mc_shen", "ally", "enemy_bearer", "enemy_hook", "enemy_crossbow"]
	var expected_ctrl: Array[String] = ["manual", "manual", "ai", "ai", "ai"]
	for i: int in range(expected_order.size()):
		var ev: Dictionary = first if i == 0 else clock.next_event(units)
		_check(ev["type"] == "turn" and ev["unit_id"] == expected_order[i], "tie order #" + str(i))
		_check(ev["control"] == expected_ctrl[i], "turn-based control #" + str(i))
		clock.finish_turn(ev["unit"] as Dictionary)
		_check(int((ev["unit"] as Dictionary)["atb"]) == 0, "atb reset after finish_turn #" + str(i))


func _test_real_time_tie_order_and_custom_actor() -> void:
	var clock: Clock = Clock.new()
	clock.set_mode(Clock.MODE_REAL_TIME)
	var units: Array[Dictionary] = _make_ferry_units(true)
	units.append({"id": "guest_wanderer", "team": "ally", "alive": true, "atb": 0})

	var seen: Array[String] = []
	var ctrls: Array[String] = []
	for _i: int in range(6):
		var ev: Dictionary = clock.next_event(units)
		_check(ev["type"] == "turn", "real-time turn before gong")
		seen.append(str(ev["unit_id"]))
		ctrls.append(str(ev["control"]))
		clock.finish_turn(ev["unit"] as Dictionary)
	_check(seen == ["mc_shen", "ally", "enemy_bearer", "enemy_hook", "enemy_crossbow", "guest_wanderer"], "real-time tie order plus custom fallback")
	_check(ctrls == ["manual", "ai", "ai", "ai", "ai", "ai"], "real-time control routing")
	var gong_ev: Dictionary = clock.next_event(units)
	_check(gong_ev["type"] == "gong" and int(gong_ev["gong_count"]) == 1, "gong fires after custom actor")


func _test_gong_waits_for_all_ready_units() -> void:
	var clock: Clock = Clock.new()
	var units: Array[Dictionary] = _make_ferry_units(true)
	for _i: int in range(5):
		var ev: Dictionary = clock.next_event(units)
		_check(ev["type"] == "turn", "turn precedes pending gong")
		_check(clock.gong_count == 0 and clock.gong_pending, "gong still pending during tie wave")
		clock.finish_turn(ev["unit"] as Dictionary)
	var gong_ev: Dictionary = clock.next_event(units)
	_check(gong_ev["type"] == "gong" and int(gong_ev["gong_count"]) == 1 and not bool(gong_ev["reached_max"]), "first gong settles after trailing enemy")
	_check(not clock.gong_pending and clock.active_unit_id == "", "pending cleared after gong")


func _test_fourth_gong_boundary_f04() -> void:
	# 情景 A：第四声梆响边界，主角先行动并立即结束（如截账破防押匣人）-> gong_count 停留在 3
	var clock_a: Clock = Clock.new()
	var units_a: Array[Dictionary] = _make_ferry_units(false)
	for wave: int in range(3):
		for _j: int in range(5):
			var tev: Dictionary = clock_a.next_event(units_a)
			clock_a.finish_turn(tev["unit"] as Dictionary)
		var gev: Dictionary = clock_a.next_event(units_a)
		_check(gev["type"] == "gong" and int(gev["gong_count"]) == wave + 1, "wave gong #" + str(wave + 1))

	var final_mc: Dictionary = clock_a.next_event(units_a)
	_check(final_mc["type"] == "turn" and final_mc["unit_id"] == "mc_shen", "F04 mc_shen acts before 4th gong")
	_check(clock_a.sim_steps == 400 and clock_a.gong_count == 3 and clock_a.gong_pending, "F04 state before settlement")
	# 调用方在此刻判胜结束战斗，gong_count 保持 3
	_check(clock_a.gong_count == 3, "F04 early win leaves gong_count at 3")

	# 情景 B：第四声梆响边界，所有就绪单位行动完仍未分胜负 -> 敲响第 4 声并标记 reached_max=true
	clock_a.finish_turn(final_mc["unit"] as Dictionary)
	for _k: int in range(4):
		var rem: Dictionary = clock_a.next_event(units_a)
		_check(rem["type"] == "turn", "F04 remaining unit acts before 4th gong")
		clock_a.finish_turn(rem["unit"] as Dictionary)
	var fourth: Dictionary = clock_a.next_event(units_a)
	_check(fourth["type"] == "gong" and int(fourth["gong_count"]) == 4 and bool(fourth["reached_max"]), "F04 4th gong fires after all ready units")


func _test_990_to_1000_and_mode_switch_f06() -> void:
	var clock: Clock = Clock.new()
	var units: Array[Dictionary] = _make_ferry_units(true)
	clock.sim_steps = 99
	clock.gong_pending = false
	for u: Dictionary in units:
		if u["team"] != "escort":
			u["atb"] = 990

	var before: String = JSON.stringify(clock.snapshot(units))
	_check(clock.toggle_mode() == Clock.MODE_REAL_TIME, "F06 toggle to REAL_TIME")
	_check(clock.toggle_mode() == Clock.MODE_TURN_BASED, "F06 toggle back to TURN_BASED")
	_check(clock.toggle_mode() == Clock.MODE_REAL_TIME, "F06 toggle to REAL_TIME again")
	_check(not clock.set_mode("INVALID_MODE"), "F06 reject invalid mode")
	_check(clock.mode == Clock.MODE_REAL_TIME, "F06 mode unchanged after invalid set_mode")
	_check(clock.set_mode(Clock.MODE_TURN_BASED), "F06 set_mode TURN_BASED")
	_check(JSON.stringify(clock.snapshot(units)) == before, "F06 mode switches preserve full snapshot")

	var tick_ev: Dictionary = clock.step_once(units)
	_check(tick_ev["type"] == "tick" and int(tick_ev["sim_steps"]) == 100 and bool(tick_ev["gong_pending"]), "F06 single tick 990->1000")
	var turn_ev: Dictionary = clock.next_event(units)
	_check(turn_ev["type"] == "turn" and turn_ev["unit_id"] == "mc_shen", "F06 mc_shen acts right after 990->1000")
	_check(clock.gong_count == 0 and clock.sim_steps == 100, "F06 gong not prematurely fired")
	_check(int(_find_unit(units, "ally")["atb"]) == 1000, "F06 ally reached 1000")
	_check(int(_find_unit(units, "npc_ajiu")["atb"]) == 0, "F06 escort still 0")


func _test_control_routing_and_no_stall() -> void:
	var clock: Clock = Clock.new()
	var units: Array[Dictionary] = _make_ferry_units(true)
	var mc: Dictionary = _find_unit(units, "mc_shen")
	var ally: Dictionary = _find_unit(units, "ally")
	var enemy: Dictionary = _find_unit(units, "enemy_hook")
	var escort: Dictionary = _find_unit(units, "npc_ajiu")

	_check(clock.control_for(mc) == "manual", "mc manual in TURN_BASED")
	_check(clock.control_for(ally) == "manual", "ally manual in TURN_BASED")
	_check(clock.control_for(enemy) == "ai", "enemy ai in TURN_BASED")
	_check(clock.control_for(escort) == "none", "escort none")

	_check(clock.control_for(ally, Clock.MODE_REAL_TIME) == "ai", "override ally to REAL_TIME ai")
	_check(clock.mode == Clock.MODE_TURN_BASED, "override does not mutate mode")
	_check(clock.control_for(ally, "BAD_MODE") == "manual", "invalid override falls back to current mode")

	# 模拟即时模式下 mc_shen 行动完毕后切回回合制，紧接的 ally 必须立刻获得 manual 回合（不卡死）
	clock.set_mode(Clock.MODE_REAL_TIME)
	var ev_mc: Dictionary = clock.next_event(units)
	_check(ev_mc["unit_id"] == "mc_shen" and ev_mc["control"] == "manual", "no-stall setup mc")
	clock.finish_turn(ev_mc["unit"] as Dictionary)
	clock.set_mode(Clock.MODE_TURN_BASED)
	var ev_ally: Dictionary = clock.next_event(units)
	_check(ev_ally["type"] == "turn" and ev_ally["unit_id"] == "ally" and ev_ally["control"] == "manual", "no-stall ally manual after switching back")
	_check(clock.active_unit_id == "ally", "no-stall active_unit_id updated to ally")


func _test_edge_cases() -> void:
	var clock: Clock = Clock.new()
	var units: Array[Dictionary] = _make_ferry_units(true)
	for u: Dictionary in units:
		if u["team"] != "escort":
			u["atb"] = 1000
	# 同刻已达 1000 的单位被击倒后立即跳过
	_find_unit(units, "mc_shen")["alive"] = false
	_check(clock.control_for(_find_unit(units, "mc_shen")) == "none", "dead unit control none")
	var ev1: Dictionary = clock.next_event(units)
	_check(ev1["type"] == "turn" and ev1["unit_id"] == "ally", "dead ready unit skipped")

	# 全部非护送单位阵亡 -> 返回 idle 不死循环
	for u: Dictionary in units:
		if u["team"] != "escort":
			u["alive"] = false
	var idle_ev: Dictionary = clock.next_event(units)
	_check(idle_ev["type"] == "idle", "all dead escort-only returns idle")

	# reset 清空内部状态并可选切换初始模式
	clock.sim_steps = 250
	clock.gong_count = 2
	clock.gong_pending = true
	clock.active_unit_id = "ally"
	clock.reset(Clock.MODE_REAL_TIME)
	_check(clock.sim_steps == 0 and clock.gong_count == 0 and not clock.gong_pending and clock.active_unit_id == "", "reset clears counters")
	_check(clock.mode == Clock.MODE_REAL_TIME, "reset applies valid start_mode")
	clock.reset("BAD_MODE")
	_check(clock.mode == Clock.MODE_REAL_TIME, "reset ignores invalid start_mode")
