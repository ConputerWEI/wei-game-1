extends RefCounted
## 沈清尘的战棋招式。两格只放主动攻击，普攻、施针、内功和同伴追击各走原有规则。

const Training := preload("res://systems/companion_training.gd")
const SLOT_COUNT := 2
const MODES := {
	"skill_boyu": "slot",
	"skill_koumen": "slot",
	"skill_guifan": "slot",
	"skill_hengjianglan": "attack",
	"skill_xudengzhen": "heal",
	"skill_tingchaojue": "internal"
}


static func default_slots() -> Array[String]:
	return ["skill_boyu", "skill_koumen"]


# JSON 读回的整数可能是浮点数。这里同时排除缺表和战棋没有实现的招式形状。
static func _supported(skill_id: String, arts: Dictionary) -> bool:
	if not MODES.has(skill_id) or not arts.get(skill_id) is Dictionary:
		return false
	var row: Dictionary = arts[skill_id]
	if row.get("id") != skill_id:
		return false
	for key: String in ["name", "category", "desc"]:
		if not row.get(key) is String or str(row[key]).strip_edges().is_empty():
			return false
	for key: String in ["range", "damage", "posture", "push", "heal"]:
		var n: Variant = row.get(key, 0 if key == "heal" else null)
		if typeof(n) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(n) or n < 0 or n != floorf(n):
			return false
	match MODES[skill_id]:
		"slot":
			return row.range == 1 and row.damage > 0 and row.push <= 1 and row.get("heal", 0) == 0
		"attack":
			return row.range == 2 and row.damage > 0 and row.push == 1
		"heal":
			return row.range > 0 and row.get("heal", 0) > 0 and row.damage == 0
		"internal":
			return row.range == 0 and row.damage == 0
	return false


static func is_valid(slots: Array, learned: Array, arts: Dictionary) -> bool:
	if slots.size() != SLOT_COUNT:
		return false
	for id: Variant in slots:
		if not id is String or MODES.get(id) != "slot" or id not in learned or not _supported(id, arts):
			return false
	return slots[0] != slots[1]


static func can_use(skill_id: String, slots: Array, learned: Array, arts: Dictionary) -> bool:
	return skill_id in slots and is_valid(slots, learned, arts)


## 传入完整 skill_ ID。选中另一格中已有的招式时交换两格；失败不改动原数组。
static func equip(slots: Array, slot: int, skill_id: String, learned: Array, arts: Dictionary) -> Dictionary:
	var error := ""
	if slot < 0 or slot >= SLOT_COUNT:
		error = "INVALID_SLOT"
	elif not is_valid(slots, learned, arts):
		error = "INVALID_LOADOUT"
	elif MODES.get(skill_id) != "slot":
		error = "NOT_EQUIPPABLE"
	elif skill_id not in learned:
		error = "NOT_LEARNED"
	elif not _supported(skill_id, arts):
		error = "INVALID_SKILL_DATA"
	if not error.is_empty():
		return {"ok": false, "error_code": error, "slots": slots.duplicate()}

	var result: Array[String] = [slots[0], slots[1]]
	var previous := result.find(skill_id)
	if previous >= 0:
		result[previous] = result[slot]
	result[slot] = skill_id
	return {"ok": true, "error_code": "", "slots": result}


static func _source(skill_id: String) -> String:
	if skill_id == "skill_guifan":
		return "陈伯 · 驿站托付"
	for teacher: Dictionary in Training.COMPANION_PROFILES.values():
		if teacher.teach_skill == skill_id:
			var gate := "归还旧枪" if teacher.require_flag == "q_spear_done" else "渡口交差后"
			return "%s，%s好感达到 %d，切磋胜后请教" % [gate, teacher.name, teacher.min_teach_affection]
	return "开局自带"


static func _usage(row: Dictionary) -> String:
	match row.mode:
		"attack":
			return "普攻直线两格处的敌人时使出，沿途须畅通"
		"heal":
			return "单独施针，可救治 %d 格内的同伴或阿九" % row.range
		"internal":
			return "入门内功，无需出招，不占招式位"
	if row.push > 0:
		return "攻击邻敌，后方可通行时击退 %d 格" % row.push
	return "贴身削减架势" if row.id == "skill_koumen" else "近身出剑，绕到侧后方可增伤"


## 返回副本供详情页读取。数值为表内基础量，实战再结算经脉、方位和目标剩余气血。
static func catalog(learned: Array, slots: Array, arts: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var valid := is_valid(slots, learned, arts)
	for id: String in MODES:
		if not _supported(id, arts):
			continue
		var row: Dictionary = arts[id].duplicate(true)
		row.mode = MODES[id]
		row.learned = id in learned
		row.equippable = row.mode == "slot" and row.learned
		row.slot = slots.find(id) if valid else -1
		row.source = _source(id)
		row.usage = _usage(row)
		row.action_cost = 0 if row.mode == "internal" else 1
		row.heal = row.get("heal", 0)
		rows.append(row)
	return rows
