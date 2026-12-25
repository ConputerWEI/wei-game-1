extends RefCounted
## 无 Node / SceneTree / Autoload 依赖的固定步长战斗时钟（T1-06a）。
## 负责 ATB 集气推进、同刻出手顺序、梆声挂起与结算（先行动后敲梆）、
## 以及回合/即时模式下的手控与 AI 路由。

const MODE_TURN_BASED: String = "TURN_BASED"
const MODE_REAL_TIME: String = "REAL_TIME"
const DEFAULT_TIE_ORDER: Array[String] = ["mc_shen", "ally", "enemy_bearer", "enemy_hook", "enemy_crossbow"]
const DEFAULT_MAX_GONGS: int = 4
const DEFAULT_GONG_INTERVAL: int = 100
const DEFAULT_ATB_THRESHOLD: int = 1000
const DEFAULT_ATB_PER_STEP: int = 10

var tie_order: Array[String] = []
var max_gongs: int = DEFAULT_MAX_GONGS
var gong_interval: int = DEFAULT_GONG_INTERVAL
var atb_threshold: int = DEFAULT_ATB_THRESHOLD
var atb_per_step: int = DEFAULT_ATB_PER_STEP

var mode: String = MODE_TURN_BASED
var sim_steps: int = 0
var gong_count: int = 0
var gong_pending: bool = false
var active_unit_id: String = ""


func _init(
	p_tie_order: Array[String] = DEFAULT_TIE_ORDER,
	p_max_gongs: int = DEFAULT_MAX_GONGS,
	p_gong_interval: int = DEFAULT_GONG_INTERVAL,
	p_atb_threshold: int = DEFAULT_ATB_THRESHOLD,
	p_atb_per_step: int = DEFAULT_ATB_PER_STEP
) -> void:
	tie_order.clear()
	for uid: String in p_tie_order:
		tie_order.append(uid)
	max_gongs = maxi(1, p_max_gongs)
	gong_interval = maxi(0, p_gong_interval)
	atb_threshold = maxi(1, p_atb_threshold)
	atb_per_step = maxi(1, p_atb_per_step)


func reset(start_mode: String = "") -> void:
	sim_steps = 0
	gong_count = 0
	gong_pending = false
	active_unit_id = ""
	if _is_valid_mode(start_mode):
		mode = start_mode


func set_mode(new_mode: String) -> bool:
	if not _is_valid_mode(new_mode):
		return false
	mode = new_mode
	return true


func toggle_mode() -> String:
	mode = MODE_REAL_TIME if mode == MODE_TURN_BASED else MODE_TURN_BASED
	return mode


func is_actor(unit: Dictionary) -> bool:
	return bool(unit.get("alive", false)) and str(unit.get("team", "")) != "escort"


func control_for(unit: Dictionary, mode_override: String = "") -> String:
	if not is_actor(unit):
		return "none"
	var eff_mode: String = mode_override if _is_valid_mode(mode_override) else mode
	var team: String = str(unit.get("team", ""))
	if team == "player":
		return "manual"
	if team == "enemy":
		return "ai"
	if team == "ally":
		return "manual" if eff_mode == MODE_TURN_BASED else "ai"
	return "none"


func next_ready_unit(units: Array[Dictionary]) -> Dictionary:
	for tid: String in tie_order:
		for u: Dictionary in units:
			if str(u.get("id", "")) == tid and is_actor(u) and int(u.get("atb", 0)) >= atb_threshold:
				return u
	for u: Dictionary in units:
		var uid: String = str(u.get("id", ""))
		if not tie_order.has(uid) and is_actor(u) and int(u.get("atb", 0)) >= atb_threshold:
			return u
	return {}


## 单次原子状态推进：
## 1) 有就绪单位 -> 返回 "turn"（确保梆响边界先行动再结算，兼容第四声边界 F04）；
## 2) 无就绪单位且 gong_pending -> 结算梆声并返回 "gong"；
## 3) 否则若有可行动单位 -> 推进一步集气并在间隔边界置 gong_pending，返回 "tick"；
##    若已无存活非护送单位 -> 返回 "idle"（防止死循环）。
func step_once(units: Array[Dictionary], mode_override: String = "") -> Dictionary:
	var ready: Dictionary = next_ready_unit(units)
	if not ready.is_empty():
		var uid: String = str(ready.get("id", ""))
		var ctrl: String = control_for(ready, mode_override)
		active_unit_id = uid if ctrl == "manual" else ""
		return {
			"type": "turn",
			"unit_id": uid,
			"unit": ready,
			"control": ctrl,
			"sim_steps": sim_steps,
			"gong_count": gong_count,
			"gong_pending": gong_pending
		}

	if gong_pending:
		gong_pending = false
		gong_count += 1
		active_unit_id = ""
		return {
			"type": "gong",
			"gong_count": gong_count,
			"max_gongs": max_gongs,
			"reached_max": gong_count >= max_gongs,
			"sim_steps": sim_steps,
			"gong_pending": false
		}

	var has_actor: bool = false
	for u: Dictionary in units:
		if is_actor(u):
			has_actor = true
			break
	if not has_actor:
		active_unit_id = ""
		return {
			"type": "idle",
			"sim_steps": sim_steps,
			"gong_count": gong_count,
			"gong_pending": false
		}

	sim_steps += 1
	for u: Dictionary in units:
		if is_actor(u):
			u["atb"] = mini(atb_threshold, int(u.get("atb", 0)) + atb_per_step)
	if gong_interval > 0 and sim_steps % gong_interval == 0:
		gong_pending = true
	return {
		"type": "tick",
		"sim_steps": sim_steps,
		"gong_count": gong_count,
		"gong_pending": gong_pending
	}


func next_event(units: Array[Dictionary], mode_override: String = "", max_ticks: int = 1000) -> Dictionary:
	var budget: int = maxi(1, max_ticks)
	for _i: int in range(budget):
		var ev: Dictionary = step_once(units, mode_override)
		if str(ev["type"]) != "tick":
			return ev
	return {
		"type": "idle",
		"sim_steps": sim_steps,
		"gong_count": gong_count,
		"gong_pending": gong_pending
	}


func finish_turn(unit: Dictionary) -> void:
	if unit.is_empty():
		return
	unit["atb"] = 0
	if active_unit_id == str(unit.get("id", "")):
		active_unit_id = ""


func snapshot(units: Array[Dictionary] = []) -> Dictionary:
	var atb_map: Dictionary = {}
	for u: Dictionary in units:
		var uid: String = str(u.get("id", ""))
		if not uid.is_empty():
			atb_map[uid] = int(u.get("atb", 0))
	return {
		"mode": mode,
		"sim_steps": sim_steps,
		"gong_count": gong_count,
		"gong_pending": gong_pending,
		"active_unit_id": active_unit_id,
		"atb": atb_map
	}


func _is_valid_mode(value: String) -> bool:
	return value == MODE_TURN_BASED or value == MODE_REAL_TIME
