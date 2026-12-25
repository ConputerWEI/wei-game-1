extends SceneTree

## 独立无头单元测试：同伴赠礼纯逻辑、剧情物保护、防重复与门槛不绕过校验（T1-07c）。
## 运行方式：godot --headless --path game --script ../tests/companion_gifts.gd

const Gifts = preload("res://systems/companion_gifts.gd")
const Training = preload("res://systems/companion_training.gd")

const STORY_IDS: Array[String] = [
	"item_obituary",
	"item_jade_half",
	"item_herb_basket",
	"item_repaired_spear",
	"item_chipped_bowl",
	"item_luoyang_rubbing"
]
const OPTIONAL_GIFT_IDS: Array[String] = ["item_needle_case", "item_spear_tassel"]

var checks: int = 0
var failures: int = 0
var items_table: Dictionary = {}
var npcs_table: Dictionary = {}


func _init() -> void:
	var required_items: Array[String] = []
	required_items.append_array(STORY_IDS)
	required_items.append_array(OPTIONAL_GIFT_IDS)
	items_table = _load_table("items.json", required_items)
	npcs_table = _load_table("npcs.json", ["ally_su", "ally_lu"])
	_run_all()
	if failures == 0:
		print("COMPANION_GIFTS_PASS checks=%d" % checks)
		quit(0)
	else:
		printerr("COMPANION_GIFTS_FAIL failures=%d checks=%d" % [failures, checks])
		quit(1)


func _load_table(filename: String, required_keys: Array[String] = []) -> Dictionary:
	var gen_path: String = "res://generated/data/" + filename
	var src_path: String = "res://../data/" + filename
	var gen_data: Dictionary = _load_json(gen_path) if FileAccess.file_exists(gen_path) else {}
	if not gen_data.is_empty() and _has_all_keys(gen_data, required_keys):
		return gen_data
	if FileAccess.file_exists(src_path):
		var src_data: Dictionary = _load_json(src_path)
		if not src_data.is_empty():
			return src_data
	return gen_data


func _load_json(path: String) -> Dictionary:
	var text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	return parsed as Dictionary if typeof(parsed) == TYPE_DICTIONARY else {}


func _has_all_keys(table: Dictionary, keys: Array[String]) -> bool:
	for k: String in keys:
		if not table.has(k):
			return false
	return true


func _check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		printerr("FAIL " + label)


func _base_state() -> Dictionary:
	return {
		"player_name": "沈清尘",
		"quest_stage": "reported",
		"flags": {
			"q_spear_done": false,
			"spar_won_ally_su": false,
			"spar_won_ally_lu": false
		},
		"affection": {
			"ally_su": 40,
			"ally_lu": 40,
			"ally_su_met": true,
			"ally_lu_met": true
		},
		"learned_skills": ["skill_boyu", "skill_koumen", "skill_tingchaojue"],
		"inventory": []
	}


func _apply_delta(state: Dictionary, delta: Dictionary) -> Dictionary:
	var out: Dictionary = state.duplicate(true)
	if delta.has("remove_item"):
		var rid: String = str(delta["remove_item"])
		var inv: Array = out["inventory"]
		var idx: int = inv.find(rid)
		if idx >= 0:
			inv.remove_at(idx)
	if delta.has("flags") and typeof(delta["flags"]) == TYPE_DICTIONARY:
		var fl: Dictionary = out["flags"]
		for k: String in (delta["flags"] as Dictionary).keys():
			fl[k] = delta["flags"][k]
	if delta.has("affection") and typeof(delta["affection"]) == TYPE_DICTIONARY:
		var aff: Dictionary = out["affection"]
		for k: String in (delta["affection"] as Dictionary).keys():
			aff[k] = clampi(int(aff.get(k, 0)) + int(delta["affection"][k]), 0, Gifts.MAX_AFFECTION)
	return out


func _run_all() -> void:
	# 1. 数据表就绪校验
	_check(_has_all_keys(items_table, STORY_IDS) and _has_all_keys(items_table, OPTIONAL_GIFT_IDS), "items table has 6 story + 2 optional gift items")
	_check(_has_all_keys(npcs_table, ["ally_su", "ally_lu"]), "npcs table has companions")

	# 2. 支持列表与非法对象拦截
	_check(Gifts.get_supported_companions() == ["ally_su", "ally_lu"], "supported companions")
	_check(Gifts.get_protected_story_items() == STORY_IDS, "protected story items list")
	_check(Gifts.get_preferred_item_id("ally_su") == "item_needle_case", "Su preferred gift")
	_check(Gifts.get_preferred_item_id("ally_lu") == "item_spear_tassel", "Lu preferred gift")
	_check(Gifts.can_gift("npc_tao", "item_needle_case", _base_state(), items_table).error_code == "UNSUPPORTED_COMPANION", "reject resident gift")
	_check(Gifts.give_gift("mc_shen", "item_spear_tassel", _base_state(), items_table, npcs_table).error_code == "UNSUPPORTED_COMPANION", "reject player gift")

	# 3. 战斗中与未见面拦截
	var s_battle: Dictionary = _base_state()
	s_battle["quest_stage"] = "ferry_chosen"
	s_battle["inventory"] = ["item_needle_case", "item_spear_tassel"]
	_check(Gifts.can_gift("ally_su", "item_needle_case", s_battle, items_table).error_code == "BATTLE_ACTIVE", "block gift during ferry battle")
	_check(Gifts.can_gift("ally_lu", "item_spear_tassel", s_battle, items_table).error_code == "BATTLE_ACTIVE", "block Lu gift during ferry battle")

	var s_unmet: Dictionary = _base_state()
	s_unmet["quest_stage"] = "ambush_done"
	s_unmet["affection"]["ally_su_met"] = false
	s_unmet["inventory"] = ["item_needle_case", "item_spear_tassel"]
	_check(Gifts.can_gift("ally_su", "item_needle_case", s_unmet, items_table).error_code == "COMPANION_NOT_MET", "block gift to unmet Su")
	_check(Gifts.can_gift("ally_lu", "item_spear_tassel", s_unmet, items_table).ok, "Lu already met at ambush_done")

	# 4. 全部 6 件剧情物品严格拒收且不扣物
	var s_story: Dictionary = _base_state()
	s_story["inventory"] = STORY_IDS.duplicate()
	var s_story_snap: String = JSON.stringify(s_story)
	for sid: String in STORY_IDS:
		for cid: String in ["ally_su", "ally_lu"]:
			var r: Dictionary = Gifts.give_gift(cid, sid, s_story, items_table, npcs_table)
			_check(not r.ok and r.error_code == "PROTECTED_STORY_ITEM" and not r.consumed and r.state_delta.is_empty(), "protect story item %s from %s" % [sid, cid])
	_check(JSON.stringify(s_story) == s_story_snap, "story rejection must be pure")
	_check(Gifts.list_giftable_items("ally_su", s_story, items_table).is_empty(), "no story items in Su giftable list")
	_check(Gifts.list_giftable_items("ally_lu", s_story, items_table).is_empty(), "no story items in Lu giftable list")

	# 5. 错送 / 未知物品 / 未持有物品不扣物不加好感
	var s_wrong: Dictionary = _base_state()
	s_wrong["inventory"] = ["item_needle_case", "item_spear_tassel"]
	var r_wrong_lu: Dictionary = Gifts.give_gift("ally_lu", "item_needle_case", s_wrong, items_table, npcs_table)
	_check(not r_wrong_lu.ok and r_wrong_lu.error_code == "UNSUITABLE_ITEM" and not r_wrong_lu.consumed and r_wrong_lu.state_delta.is_empty(), "reject needle case for Lu")
	var r_wrong_su: Dictionary = Gifts.give_gift("ally_su", "item_spear_tassel", s_wrong, items_table, npcs_table)
	_check(not r_wrong_su.ok and r_wrong_su.error_code == "UNSUITABLE_ITEM" and not r_wrong_su.consumed and r_wrong_su.state_delta.is_empty(), "reject spear tassel for Su")
	var r_unknown: Dictionary = Gifts.give_gift("ally_su", "item_nonexistent", s_wrong, items_table, npcs_table)
	_check(not r_unknown.ok and r_unknown.error_code == "UNKNOWN_ITEM" and not r_unknown.consumed and r_unknown.state_delta.is_empty(), "reject unknown item")

	var s_empty: Dictionary = _base_state()
	var r_missing: Dictionary = Gifts.give_gift("ally_su", "item_needle_case", s_empty, items_table, npcs_table)
	_check(not r_missing.ok and r_missing.error_code == "ITEM_NOT_OWNED" and not r_missing.consumed and r_missing.affection_delta == 0 and r_missing.state_delta.is_empty(), "reject unowned gift")

	# 6. 首次赠送成功（苏晚晴 & 陆铮），纯函数不修改输入，重复赠送拒收（即使仍持有第二件）
	var s_ok: Dictionary = _base_state()
	s_ok["inventory"] = ["item_needle_case", "item_needle_case", "item_spear_tassel", "item_spear_tassel"]
	var s_ok_snap: String = JSON.stringify(s_ok)
	var list_su: Array[Dictionary] = Gifts.list_giftable_items("ally_su", s_ok, items_table)
	_check(list_su.size() == 1 and list_su[0]["item_id"] == "item_needle_case" and list_su[0]["name"] == "竹针筒", "deduplicated giftable list for Su")

	var g_su: Dictionary = Gifts.give_gift("ally_su", "item_needle_case", s_ok, items_table, npcs_table)
	_check(g_su.ok and g_su.consumed and g_su.affection_delta == 10 and g_su.current_affection == 40 and g_su.next_affection == 50, "first gift Su 40->50")
	_check(g_su.state_delta.remove_item == "item_needle_case" and g_su.state_delta.flags.gifted_ally_su == true and g_su.state_delta.affection.ally_su == 10, "Su state_delta contract")
	_check(JSON.stringify(s_ok) == s_ok_snap, "give_gift must not mutate input")

	var s_after_su: Dictionary = _apply_delta(s_ok, g_su.state_delta)
	_check(int(s_after_su["affection"]["ally_su"]) == 50, "Su affection applied")
	_check(s_after_su["inventory"].count("item_needle_case") == 1, "only one needle case consumed")
	var g_su_dup: Dictionary = Gifts.give_gift("ally_su", "item_needle_case", s_after_su, items_table, npcs_table)
	_check(not g_su_dup.ok and g_su_dup.error_code == "ALREADY_GIFTED" and not g_su_dup.consumed and g_su_dup.affection_delta == 0 and g_su_dup.state_delta.is_empty(), "reject duplicate gift Su even when owning extra copy")

	var g_lu: Dictionary = Gifts.give_gift("ally_lu", "item_spear_tassel", s_after_su, items_table, npcs_table)
	_check(g_lu.ok and g_lu.consumed and g_lu.affection_delta == 10 and g_lu.next_affection == 50 and g_lu.item_name == "红缨", "first gift Lu 40->50")
	var s_after_both: Dictionary = _apply_delta(s_after_su, g_lu.state_delta)
	var g_lu_dup: Dictionary = Gifts.give_gift("ally_lu", "item_spear_tassel", s_after_both, items_table, npcs_table)
	_check(not g_lu_dup.ok and g_lu_dup.error_code == "ALREADY_GIFTED" and not g_lu_dup.consumed and g_lu_dup.state_delta.is_empty(), "reject duplicate gift Lu")

	# 7. 好感封顶（95 -> +5 至 100；100 -> +0 至 100 且仍只允许一次）
	var s_cap95: Dictionary = _base_state()
	s_cap95["affection"]["ally_su"] = 95
	s_cap95["inventory"] = ["item_needle_case"]
	var g_cap95: Dictionary = Gifts.give_gift("ally_su", "item_needle_case", s_cap95, items_table, npcs_table)
	_check(g_cap95.ok and g_cap95.affection_delta == 5 and g_cap95.next_affection == 100 and g_cap95.state_delta.affection.ally_su == 5, "cap affection 95 -> 100 (+5)")

	var s_cap100: Dictionary = _base_state()
	s_cap100["affection"]["ally_lu"] = 100
	s_cap100["inventory"] = ["item_spear_tassel", "item_spear_tassel"]
	var g_cap100: Dictionary = Gifts.give_gift("ally_lu", "item_spear_tassel", s_cap100, items_table, npcs_table)
	_check(g_cap100.ok and g_cap100.consumed and g_cap100.affection_delta == 0 and g_cap100.next_affection == 100, "cap affection 100 -> 100 (+0)")
	var s_cap100_after: Dictionary = _apply_delta(s_cap100, g_cap100.state_delta)
	_check(Gifts.give_gift("ally_lu", "item_spear_tassel", s_cap100_after, items_table, npcs_table).error_code == "ALREADY_GIFTED", "cannot repeat gift at 100")

	# 8. 严禁绕过还枪与切磋前置门槛（交叉校验 companion_training.gd）
	_check(Training.can_spar("ally_lu", s_after_both).error_code == "SPEAR_NOT_RETURNED", "gift cannot bypass Lu spear before spar")
	_check(Training.can_teach("ally_lu", s_after_both).error_code == "SPEAR_NOT_RETURNED", "gift cannot bypass Lu spear before teach")
	var s_lu_spear: Dictionary = s_after_both.duplicate(true)
	s_lu_spear["flags"]["q_spear_done"] = true
	_check(Training.can_teach("ally_lu", s_lu_spear).error_code == "SPAR_WIN_REQUIRED", "gift cannot bypass Lu spar win before teach")

	_check(Training.can_teach("ally_su", s_after_both).error_code == "AFFECTION_TOO_LOW", "gift 40->50 still below Su teach affection 60")
	var s_su_high: Dictionary = _base_state()
	s_su_high["affection"]["ally_su"] = 80
	s_su_high["inventory"] = ["item_needle_case"]
	s_su_high = _apply_delta(s_su_high, Gifts.give_gift("ally_su", "item_needle_case", s_su_high, items_table, npcs_table).state_delta)
	_check(int(s_su_high["affection"]["ally_su"]) == 90, "Su gifted to 90")
	_check(Training.can_teach("ally_su", s_su_high).error_code == "SPAR_WIN_REQUIRED", "gift cannot bypass Su spar win before teach")

	# 9. 旧档兼容（缺少 gifted_* 标志键）
	var s_legacy: Dictionary = {"quest_stage": "reported", "flags": {}, "affection": {"ally_su": 40, "ally_lu": 40}, "inventory": ["item_needle_case"]}
	var norm: Dictionary = Gifts.normalize_gift_flags(s_legacy)
	_check(norm["ally_su"]["gifted"] == false and norm["ally_lu"]["gifted"] == false, "normalize legacy flags")
	_check(Gifts.list_giftable_items("ally_su", s_legacy, items_table).size() == 1, "legacy save can list giftable item")
