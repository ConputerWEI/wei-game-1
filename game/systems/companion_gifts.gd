extends RefCounted
## 同伴赠礼纯逻辑模块（T1-07c）。
## 约束：无场景树、无 Autoload、无存档读写副作用；绝不修改传入的 state / items / npcs。
## 仅接受可选赠礼（竹针筒 -> 苏晚晴，红缨 -> 陆铮），严格保护全部 6 件剧情物品，
## 每位同伴仅首次赠礼成功时加少量好感并封顶，不得绕过还枪或切磋前置门槛。

const MAX_AFFECTION: int = 100
const PROTECTED_STORY_ITEMS: Array[String] = [
	"item_obituary",
	"item_jade_half",
	"item_herb_basket",
	"item_repaired_spear",
	"item_chipped_bowl",
	"item_luoyang_rubbing"
]

const GIFT_PROFILES: Dictionary = {
	"ally_su": {
		"name": "苏晚晴",
		"gift_item": "item_needle_case",
		"gift_item_name": "竹针筒",
		"gift_flag": "gifted_ally_su",
		"affection_bonus": 10
	},
	"ally_lu": {
		"name": "陆铮",
		"gift_item": "item_spear_tassel",
		"gift_item_name": "红缨",
		"gift_flag": "gifted_ally_lu",
		"affection_bonus": 10
	}
}


static func get_supported_companions() -> Array[String]:
	return ["ally_su", "ally_lu"]


static func get_protected_story_items() -> Array[String]:
	return PROTECTED_STORY_ITEMS.duplicate()


static func is_story_item(item_id: String) -> bool:
	return PROTECTED_STORY_ITEMS.has(item_id)


static func get_preferred_item_id(companion_id: String) -> String:
	if not GIFT_PROFILES.has(companion_id):
		return ""
	return str(GIFT_PROFILES[companion_id]["gift_item"])


## 纯读取兼容函数：兼容不含 gifted_ally_su / gifted_ally_lu 键的旧档。
static func normalize_gift_flags(state: Dictionary) -> Dictionary:
	var flags: Dictionary = state.get("flags", {}) if typeof(state.get("flags")) == TYPE_DICTIONARY else {}
	var result: Dictionary = {}
	for cid: String in get_supported_companions():
		var profile: Dictionary = GIFT_PROFILES[cid]
		result[cid] = {
			"gifted": bool(flags.get(str(profile["gift_flag"]), false)),
			"preferred_item_id": str(profile["gift_item"])
		}
	return result


static func can_gift(companion_id: String, item_id: String, state: Dictionary, items: Dictionary = {}) -> Dictionary:
	if not GIFT_PROFILES.has(companion_id):
		return _can_gift_fail("UNSUPPORTED_COMPANION", companion_id, item_id, "", false, 0)

	var profile: Dictionary = GIFT_PROFILES[companion_id]
	var preferred_id: String = str(profile["gift_item"])
	var flags: Dictionary = state.get("flags", {}) if typeof(state.get("flags")) == TYPE_DICTIONARY else {}
	var already_gifted: bool = bool(flags.get(str(profile["gift_flag"]), false))
	var current_aff: int = _get_affection(companion_id, state)

	var stage: String = str(state.get("quest_stage", "start"))
	if stage == "ferry_chosen":
		return _can_gift_fail("BATTLE_ACTIVE", companion_id, item_id, preferred_id, already_gifted, current_aff)

	if not _is_companion_met(companion_id, state):
		return _can_gift_fail("COMPANION_NOT_MET", companion_id, item_id, preferred_id, already_gifted, current_aff)

	if is_story_item(item_id):
		return _can_gift_fail("PROTECTED_STORY_ITEM", companion_id, item_id, preferred_id, already_gifted, current_aff)

	if item_id.is_empty() or (not _is_known_gift_item(item_id) and (items.is_empty() or not items.has(item_id))):
		return _can_gift_fail("UNKNOWN_ITEM", companion_id, item_id, preferred_id, already_gifted, current_aff)

	if item_id != preferred_id:
		return _can_gift_fail("UNSUITABLE_ITEM", companion_id, item_id, preferred_id, already_gifted, current_aff)

	if already_gifted:
		return _can_gift_fail("ALREADY_GIFTED", companion_id, item_id, preferred_id, true, current_aff)

	var inventory: Array = state.get("inventory", []) if typeof(state.get("inventory")) == TYPE_ARRAY else []
	if not inventory.has(item_id):
		return _can_gift_fail("ITEM_NOT_OWNED", companion_id, item_id, preferred_id, false, current_aff)

	var bonus: int = int(profile["affection_bonus"])
	var next_aff: int = mini(MAX_AFFECTION, current_aff + bonus)
	var actual_delta: int = next_aff - current_aff
	return {
		"ok": true,
		"error_code": "",
		"companion_id": companion_id,
		"item_id": item_id,
		"preferred_item_id": preferred_id,
		"already_gifted": false,
		"affection_delta": actual_delta,
		"current_affection": current_aff,
		"next_affection": next_aff
	}


static func give_gift(
	companion_id: String,
	item_id: String,
	state: Dictionary,
	items: Dictionary = {},
	npcs: Dictionary = {}
) -> Dictionary:
	var check: Dictionary = can_gift(companion_id, item_id, state, items)
	var companion_name: String = _resolve_companion_name(companion_id, npcs)
	var item_name: String = _resolve_item_name(item_id, companion_id, items)
	if not bool(check["ok"]):
		return {
			"ok": false,
			"error_code": str(check["error_code"]),
			"companion_id": companion_id,
			"companion_name": companion_name,
			"item_id": item_id,
			"item_name": item_name,
			"consumed": false,
			"already_gifted": bool(check["already_gifted"]),
			"affection_delta": 0,
			"current_affection": int(check["current_affection"]),
			"next_affection": int(check["current_affection"]),
			"state_delta": {}
		}

	var profile: Dictionary = GIFT_PROFILES[companion_id]
	var actual_delta: int = int(check["affection_delta"])
	var flag_key: String = str(profile["gift_flag"])
	return {
		"ok": true,
		"error_code": "",
		"companion_id": companion_id,
		"companion_name": companion_name,
		"item_id": item_id,
		"item_name": item_name,
		"consumed": true,
		"already_gifted": false,
		"affection_delta": actual_delta,
		"current_affection": int(check["current_affection"]),
		"next_affection": int(check["next_affection"]),
		"state_delta": {
			"remove_item": item_id,
			"flags": {flag_key: true},
			"affection": {companion_id: actual_delta}
		}
	}


static func list_giftable_items(companion_id: String, state: Dictionary, items: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not GIFT_PROFILES.has(companion_id):
		return out
	var inventory: Array = state.get("inventory", []) if typeof(state.get("inventory")) == TYPE_ARRAY else []
	var seen: Dictionary = {}
	for entry: Variant in inventory:
		var item_id: String = str(entry)
		if seen.has(item_id):
			continue
		seen[item_id] = true
		var check: Dictionary = can_gift(companion_id, item_id, state, items)
		if bool(check["ok"]):
			out.append({
				"item_id": item_id,
				"name": _resolve_item_name(item_id, companion_id, items),
				"affection_delta": int(check["affection_delta"])
			})
	return out


static func _can_gift_fail(
	error_code: String,
	companion_id: String,
	item_id: String,
	preferred_id: String,
	already_gifted: bool,
	current_aff: int
) -> Dictionary:
	return {
		"ok": false,
		"error_code": error_code,
		"companion_id": companion_id,
		"item_id": item_id,
		"preferred_item_id": preferred_id,
		"already_gifted": already_gifted,
		"affection_delta": 0,
		"current_affection": current_aff,
		"next_affection": current_aff
	}


static func _is_known_gift_item(item_id: String) -> bool:
	for cid: String in GIFT_PROFILES.keys():
		if str(GIFT_PROFILES[cid]["gift_item"]) == item_id:
			return true
	return false


static func _is_companion_met(companion_id: String, state: Dictionary) -> bool:
	var aff: Dictionary = state.get("affection", {}) if typeof(state.get("affection")) == TYPE_DICTIONARY else {}
	if bool(aff.get(companion_id + "_met", false)):
		return true
	var stage: String = str(state.get("quest_stage", "start"))
	if stage in ["ferry_chosen", "battle_won", "reported"]:
		return true
	if companion_id == "ally_lu" and stage == "ambush_done":
		return true
	return false


static func _get_affection(companion_id: String, state: Dictionary) -> int:
	var aff: Dictionary = state.get("affection", {}) if typeof(state.get("affection")) == TYPE_DICTIONARY else {}
	return clampi(int(aff.get(companion_id, 40)), 0, MAX_AFFECTION)


static func _resolve_companion_name(companion_id: String, npcs: Dictionary) -> String:
	if typeof(npcs.get(companion_id)) == TYPE_DICTIONARY:
		return str((npcs[companion_id] as Dictionary).get("name", companion_id))
	if GIFT_PROFILES.has(companion_id):
		return str(GIFT_PROFILES[companion_id]["name"])
	return companion_id


static func _resolve_item_name(item_id: String, companion_id: String, items: Dictionary) -> String:
	if typeof(items.get(item_id)) == TYPE_DICTIONARY:
		return str((items[item_id] as Dictionary).get("name", item_id))
	for cid: String in GIFT_PROFILES.keys():
		if str(GIFT_PROFILES[cid]["gift_item"]) == item_id:
			return str(GIFT_PROFILES[cid]["gift_item_name"])
	if GIFT_PROFILES.has(companion_id) and str(GIFT_PROFILES[companion_id]["gift_item"]) == item_id:
		return str(GIFT_PROFILES[companion_id]["gift_item_name"])
	return item_id
