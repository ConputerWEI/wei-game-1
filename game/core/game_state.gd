extends Node

## 全局状态容器与规则契约入口（Slice 1a/1b 完整实现）。
## 接口严格对齐 docs/02_TECH_ARCHITECTURE_技术架构与语言选型.md 第三节 与 docs/04_序章演出清单.md 第五节。
## 后续 Codex 在 T1-07 强化存档校验、迁移或状态机时，可保持以下公开方法签名不变。

const Training = preload("res://systems/companion_training.gd")
const Gifts = preload("res://systems/companion_gifts.gd")
const OPENING_DEFAULTS := {"first_question":"", "bowl_clue":false, "post_response":""}
const TRAINING_DEFAULTS := {
	"gifted_ally_lu": false, "gifted_ally_su": false,
	"spar_won_ally_lu": false, "spar_won_ally_su": false,
	"taught_ally_lu_skill_hengjianglan": false, "taught_ally_su_skill_xudengzhen": false
}
const SAVE_SCHEMA_VERSION: int = 6
const PlainArts := preload("res://systems/plain_arts.gd")
const BANK_STAGES := ["queue","print","alarm","won","testimony","end"]
const MATCHES := ["ferry","cart","tower","sect","ally_lu","ally_su"]
const Lineage := preload("res://systems/lineage.gd")
var lineage := Lineage.fresh()
var loadout: Array[String] = []
var record_book: Dictionary = {}
var luoyang: Dictionary = {}
const Wudang := preload("res://systems/wudang_case.gd")
const Journey := preload("res://systems/progression.gd")
const FirstChapter := preload("res://systems/first_chapter.gd")
const HERO_NAME := "沈清尘"
const Arts := preload("res://systems/martial_loadout.gd")
const Notes := preload("res://systems/victory_notes.gd")
const AUTO_ROAD_SLOT := "auto_road"
const AUTO_PRE_FERRY_SLOT: String = "auto_pre_ferry"

# 同一份发行包供玩家与 Windows 测试使用。只有显式测试启动才切换目录。
var _save_dir: String = "user://demo_test_010" if "--demo-test" in OS.get_cmdline_user_args() else "user://saves"
var schema_version: int = SAVE_SCHEMA_VERSION
var player_name: String:
	get: return HERO_NAME
var current_map: String = "qixi_town"
var quest_stage: String = "start"
# start -> letter_received -> inn_delivered -> ambush_done -> ferry_chosen -> battle_won -> reported

var ferry_choice: String = "" # "" | "rescue" | "ledger"
# 只在本次战斗有效。重建战场时沿用，读取渡前档则重新选。
var ferry_tactic: String = ""
var auto_read: bool = true  # 本次会话的阅读偏好，跨场景保留。
var combat_mode: String = "TURN_BASED" # "TURN_BASED" | "REAL_TIME"

var flags: Dictionary = {}
var affection: Dictionary = {}
var party: Array[String] = []
var cultivation_points: int = 0
var unlocked_meridians: Array[String] = []
var learned_skills: Array[String] = []
var equipped_arts: Array[String] = []
var _victory_notes: Dictionary = {}
var road_memories: Dictionary = {}
var chapter: Dictionary = {}
var wudang: Dictionary = {}
var tower_active := false
var equipment := {"weapon":"", "armor":"", "accessory":""}
var inventory: Array[String] = []
var clue_unlocked: String = "" # "" | "wudang_cipher" | "luoyang_rubbing"


# 预设按原剧情逐项结算，避免通知即将离场的青溪镇反复更新角色和道具。
var _preparing_entry := false


func _ready() -> void:
	reset_new_game()


func reset_new_game() -> void:
	schema_version = SAVE_SCHEMA_VERSION
	_victory_notes = {}
	road_memories = {}
	chapter = {}
	wudang = {}
	lineage = Lineage.fresh()
	loadout.clear()
	record_book.clear()
	luoyang.clear()
	tower_active = false
	equipment = {"weapon":"", "armor":"", "accessory":""}
	current_map = "qixi_town"
	quest_stage = "start"
	ferry_choice = ""
	ferry_tactic = ""
	combat_mode = "TURN_BASED"
	flags = {
		"umbrella_clue": false,
		"chen_awake": false,
		"q_herb_accepted": false,
		"q_herb_collected": false,
		"q_herb_done": false,
		"q_spear_collected": false,
		"q_spear_done": false,
		"bowl_state": "empty", # empty | inverted | broken | returned_chipped
		"rubbing_visible": false,
		"bamboo_unlocked": false,
		"departure_unlocked": false,
		"battle_reward_claimed": false,
		"turn_in_claimed": false
	}
	flags.merge(TRAINING_DEFAULTS)
	flags.merge(OPENING_DEFAULTS)
	affection = {
		"ally_su": 40,
		"ally_lu": 40,
		"ally_su_pending": 0,
		"ally_lu_pending": 0,
		"ally_su_met": false,
		"ally_lu_met": false
	}
	party = ["mc_shen"]
	cultivation_points = 0
	unlocked_meridians = []
	equipped_arts = Arts.default_slots()
	learned_skills.assign(DataLoader.progression.get("rewards",{}).get("start",{}).get("arts", ["skill_boyu", "skill_koumen", "skill_tingchaojue"]))
	inventory = []
	clue_unlocked = ""
	if not _preparing_entry:
		EventBus.state_changed.emit()


func equip_art(slot: int, skill_id: String) -> bool:
	if in_combat():
		return false
	var result := Arts.equip(equipped_arts, slot, skill_id, learned_skills, DataLoader.martial_arts)
	if not result.ok:
		return false
	equipped_arts.assign(result.slots)
	EventBus.state_changed.emit()
	return true


func study_count(skill_id: String) -> int:
	return Notes.count(_victory_notes, skill_id)


func study_rank(skill_id: String) -> int:
	if skill_id not in learned_skills or Arts.MODES.get(skill_id) != "slot":
		return 0
	return mini(3, 1 + study_count(skill_id))


func last_study() -> Dictionary:
	var fight := Notes.WORKSHOP if _victory_notes.has(Notes.WORKSHOP) else Notes.FERRY
	var hits: Dictionary = _victory_notes.get(fight, {})
	return hits.duplicate()


func _record_victory(fight: String, attempt: Notes) -> void:
	# 保留原剧情接口。没有战场出招凭据的结算只封账。
	if attempt == null:
		attempt = Notes.new()
	_victory_notes = attempt.settle(_victory_notes, fight, equipped_arts, learned_skills, DataLoader.martial_arts)


static func _road_allowed(id: String, choice: String, facts: Dictionary, story: Dictionary) -> bool:
	match id:
		"reed":
			return choice == "kept"
		"wick":
			return choice == "kept" and facts.get("bamboo_unlocked", false)
		"bell":
			return choice in ["quiet", "rung"] and story.get("finished", false)
	return false


## 行路时只留第一次的选择。重访可以回看，修为随选择入账。章末离开听钟岭另存独立行路档。
func remember_road(id: String, choice: String) -> bool:
	if road_memories.has(id) or not _road_allowed(id, choice, flags, chapter):
		return false
	road_memories[id] = choice
	cultivation_points += 2 if id == "bell" else 1
	EventBus.state_changed.emit()
	return true


func get_dialogue_vars() -> Dictionary:
	return {"player_name": player_name}


func get_quest_objective() -> String:
	if current_map == "luoyang":
		return {"queue":"到矮窗前替婆婆念号","print":"去账台验手印","alarm":"进后库救人","won":"找阮小秤商量总账","testimony":"到闸门前问墨渊","end":"案已结，按 G 回舆图"}.get(luoyang.get("stage",""),"查访票号")
	if current_map == "wudang":
		if wudang.get("stage") == "end" and luoyang.get("stage") != "end":
			return "按 G，从雁回渡乘船去洛阳"
		return Wudang.goal(wudang)
	if current_map == "posthouse" and not chapter.is_empty():
		return "三汊驿 · 木车脱围" if chapter.stage == "battle" else str(chapter_view().get("goal","查访驿馆"))
	if current_map == "world_map_mini" and not chapter.is_empty():
		return "重返三汊驿，或回青溪访友"
	match quest_stage:
		"start":
			return "问问镇口是谁在喊你的名字"
		"letter_received":
			return "问陶掌柜，今早谁来报过丧"
		"inn_delivered":
			return "回东边驿站找陈伯" if has_inn_lead() else "去驿站找陈伯，也可追查碎碗和伞摊"
		"ambush_done":
			if current_map == "qixi_bamboo":
				return "与船娘秦婆交谈，决定渡船去向"
			return "经东头或舆图前往青溪竹林 · 雁回渡"
		"ferry_chosen":
			if ferry_choice == "rescue":
				return "守渡 · 和苏晚晴一起击退追兵"
			return "截账 · 和陆铮一起击退押匣人一行"
		"battle_won":
			return "向陶掌柜交差" if current_map == "qixi_town" else "返回青溪镇陶记客栈交差"
		"reported":
			if chapter.get("finished", false):
				return "第一章已完，可回三汊驿了却余事"
			if not chapter.is_empty():
				return "回到三汊驿，继续调查"
			return "选「第一章 · 三汊驿」继续，或点远行读序章结语" if current_map == "world_map_mini" else "与同伴话别，打开舆图前往三汊驿"
	return "游历青溪镇"


func has_inn_lead() -> bool:
	return flags.get("bowl_clue",false) or flags.get("umbrella_clue",false)


func submit_scene_event(event_id: String, _payload: Dictionary = {}) -> Dictionary:
	var result: Dictionary = {"ok": true, "event_id": event_id, "dialogue_ids": [], "flags_delta": {}, "affection_delta": []}

	match event_id:
		"e01_letter_pickup":
			if quest_stage == "start":
				quest_stage = "letter_received"
				_add_item_once("item_obituary")
				result["dialogue_ids"] = ["e01_letter_pickup"]
				result["flags_delta"] = {"quest_stage": quest_stage}
		"e01_ask_hand", "e01_ask_paper":
			if quest_stage != "letter_received" or flags.first_question != "":
				return {"ok":false, "error_code":"QUESTION_CLOSED"}
			flags.first_question = event_id
			result.flags_delta = {"first_question":event_id}
			result.dialogue_ids = [event_id,"e01_promise"]
			if event_id == "e01_ask_paper":
				result.dialogue_ids.push_front("e01_observe")
		"e03_shard":
			if quest_stage == "inn_delivered":
				result.dialogue_ids = ["e03_recall"] if flags.bowl_clue else ["e03_shard", "e03_bowl", "e03_warn"]
				flags.bowl_clue = true
				result.flags_delta = {"bowl_clue":true}
		"e02_inn_delivery":
			if quest_stage == "letter_received":
				quest_stage = "inn_delivered"
				flags["bowl_state"] = "broken"
				result["dialogue_ids"] = ["e02_inn_delivery"]
				result["flags_delta"] = {"quest_stage": quest_stage, "bowl_state": "broken"}
		"e03_umbrella_clue":
			if not bool(flags["umbrella_clue"]) and quest_stage in ["inn_delivered", "ambush_done", "ferry_chosen"]:
				flags["umbrella_clue"] = true
				result["flags_delta"] = {"umbrella_clue": true}
			result["dialogue_ids"] = ["e03_umbrella_clue"]
		"e04_ambush_jade":
			if quest_stage == "inn_delivered":
				var response := str(_payload.get("response",""))
				if response not in ["", "parry", "bind"]:
					return {"ok":false,"error_code":"INVALID_POST_RESPONSE"}
				flags.post_response = response
				quest_stage = "ambush_done"
				flags["bamboo_unlocked"] = true
				_add_item_once("item_jade_half")
				_reward("e04_ambush_jade")
				result["learned_art"] = "skill_guifan"
				_mark_met("ally_lu")
				result["dialogue_ids"] = ["e04_ambush_jade"]
				result["flags_delta"] = {"quest_stage": quest_stage, "bamboo_unlocked": true, "post_response":response}
			elif quest_stage == "ambush_done":
				result["dialogue_ids"] = ["e04_ambush_jade"]
		"q_herb_ask":
			if not bool(flags["q_herb_done"]):
				flags["q_herb_accepted"] = true
				var early: bool = quest_stage in ["start", "letter_received", "inn_delivered"]
				result["dialogue_ids"] = ["q_herb_early" if early else "q_herb_ask"]
		"q_herb_collect":
			if not bool(flags["q_herb_collected"]):
				flags["q_herb_collected"] = true
				_add_item_once("item_herb_basket")
				result["dialogue_ids"] = ["q_herb_collect"]
		"q_herb_turnin":
			if bool(flags["q_herb_collected"]) and not bool(flags["q_herb_done"]):
				flags["q_herb_done"] = true
				_reward("q_herb_turnin")
				flags["chen_awake"] = true
				_erase_item("item_herb_basket")
				_add_item_once("item_needle_case")
				var aff_res: Dictionary = _grant_affection("ally_su", 40)
				result["affection_delta"] = [aff_res]
				result["dialogue_ids"] = ["q_herb_turnin", "e04_chen_awake_note"]
		"q_spear_collect":
			if not bool(flags["q_spear_collected"]) and not bool(flags["q_spear_done"]):
				flags["q_spear_collected"] = true
				_add_item_once("item_repaired_spear")
				_add_item_once("item_spear_tassel")
				result["dialogue_ids"] = ["q_spear_collect"]
		"q_spear_turnin":
			if bool(flags["q_spear_collected"]) and not bool(flags["q_spear_done"]):
				flags["q_spear_done"] = true
				_reward("q_spear_turnin")
				_erase_item("item_repaired_spear")
				var aff_lu: Dictionary = _grant_affection("ally_lu", 40)
				result["affection_delta"] = [aff_lu]
				var late: bool = quest_stage == "battle_won" and DataLoader.dialogues.has("q_spear_wait")
				result["dialogue_ids"] = ["q_spear_wait" if late else "q_spear_turnin"]
		"mark_met_su":
			result["affection_delta"] = _mark_met("ally_su")
		"e09_town_report":
			return request_turn_in()
		_:
			return {"ok": false, "error_code": "UNKNOWN_EVENT", "event_id": event_id}

	if not _preparing_entry:
		EventBus.props_updated.emit(get_scene_props())
		EventBus.state_changed.emit()
	return result


func choose_ferry_route(choice: String, tactic: String = "") -> Dictionary:
	if not tactic.is_empty() and (not flags.umbrella_clue or tactic not in ["canvas", "rope"]):
		return {"ok": false, "error_code": "INVALID_FERRY_TACTIC"}
	if choice != "rescue" and choice != "ledger":
		return {"ok": false, "error_code": "INVALID_CHOICE"}
	if quest_stage != "ambush_done":
		return {"ok": false, "error_code": "INVALID_STATE_FOR_FERRY_CHOICE"}
	if not ferry_choice.is_empty():
		return {"ok": false, "error_code": "FERRY_ALREADY_CHOSEN"}

	# 关键约束：选船前强制写入渡前自动存档；写入失败必须阻止选船（T0-06）
	var auto_res: Dictionary = save_slot(AUTO_PRE_FERRY_SLOT)
	if not bool(auto_res.get("ok", false)):
		return {"ok": false, "error_code": "AUTO_SAVE_FAILED", "auto_save_result": auto_res}
	ferry_choice = choice
	ferry_tactic = tactic
	quest_stage = "ferry_chosen"
	_mark_met("ally_su")
	_mark_met("ally_lu")

	EventBus.state_changed.emit()
	return {
		"ok": true,
		"choice": choice,
		"ally_id": DataLoader.get_ferry_route(choice).get("ally", "ally_su" if choice == "rescue" else "ally_lu"),
		"goal": "PROTECT_AJIU_4_GONGS" if choice == "rescue" else "BREAK_BEARER_BEFORE_4_GONGS",
		"auto_save_result": auto_res
	}


func complete_ferry_battle(route: String, won: bool, attempt: Notes = null) -> Dictionary:
	if route != ferry_choice:
		return {"ok": false, "error_code": "ROUTE_MISMATCH"}
	if not won:
		# 失败不得写任何永久奖励或推进阶段（F05）
		return {"ok": true, "won": false, "permanent_changed": false}
	if quest_stage == "ferry_chosen":
		_record_victory(Notes.FERRY, attempt)
		ferry_tactic = ""
		quest_stage = "battle_won"
		EventBus.state_changed.emit()
	return {"ok": true, "won": true, "quest_stage": quest_stage}


func request_turn_in() -> Dictionary:
	if quest_stage == "reported" or bool(flags["turn_in_claimed"]):
		return {
			"ok": true,
			"already_claimed": true,
			"clue_unlocked": clue_unlocked,
			"dialogue_ids": ["e09_already_claimed"]
		}
	if quest_stage != "battle_won":
		return {"ok": false, "error_code": "BATTLE_NOT_WON"}

	flags["battle_reward_claimed"] = true
	flags["turn_in_claimed"] = true
	flags["departure_unlocked"] = true
	quest_stage = "reported"
	cultivation_points += 1

	var aff_delta: Array[Dictionary] = []
	var route: Dictionary = DataLoader.get_ferry_route(ferry_choice)
	var rescue: bool = ferry_choice == "rescue"
	var reward: String = str(route.get("reward", "item_chipped_bowl" if rescue else "item_luoyang_rubbing"))
	var dlg_id: String = str(route.get("report", "e09_report_rescue" if rescue else "e09_report_ledger"))
	clue_unlocked = str(route.get("clue", "wudang_cipher" if rescue else "luoyang_rubbing"))
	_add_item_once(reward)
	aff_delta.append(_grant_affection(str(route.get("ally", "ally_su" if rescue else "ally_lu")), 40))
	flags["rubbing_visible"] = not rescue
	if rescue:
		flags["bowl_state"] = "returned_chipped"
	elif str(flags["bowl_state"]) == "returned_chipped":
		flags["bowl_state"] = "broken"

	if not _preparing_entry:
		EventBus.props_updated.emit(get_scene_props())
		EventBus.state_changed.emit()
	return {
		"ok": true,
		"already_claimed": false,
		"cultivation_gained": 1,
		"reward_name": DataLoader.items.get(reward, {}).get("name", reward),
		"clue_unlocked": clue_unlocked,
		"affection_delta": aff_delta,
		"dialogue_ids": [dlg_id]
	}


func request_mode(mode_request: String) -> Dictionary:
	if mode_request != "TURN_BASED" and mode_request != "REAL_TIME":
		return {"ok": false, "error_code": "INVALID_COMBAT_MODE", "combat_mode": combat_mode}
	var changed: bool = (combat_mode != mode_request)
	combat_mode = mode_request
	if changed:
		EventBus.state_changed.emit()
	return {"ok": true, "combat_mode": combat_mode, "changed": changed}


func request_mode_toggle() -> String:
	combat_mode = "REAL_TIME" if combat_mode == "TURN_BASED" else "TURN_BASED"
	EventBus.state_changed.emit()
	return combat_mode


func unlock_meridian_node(node_id: String) -> Dictionary:
	if unlocked_meridians.has(node_id):
		return {"ok": false, "error_code": "ALREADY_UNLOCKED"}
	var target_node: Dictionary = {}
	for node: Dictionary in DataLoader.meridians:
		if str(node.get("id", "")) == node_id:
			target_node = node
			break
	if target_node.is_empty():
		return {"ok": false, "error_code": "NODE_NOT_FOUND"}
	var req_id: String = str(target_node.get("requires", ""))
	if not req_id.is_empty() and not unlocked_meridians.has(req_id):
		return {"ok": false, "error_code": "PREREQUISITE_MISSING"}
	if not target_node.has("bonus"):
		return {"ok": false, "error_code": "NOT_AVAILABLE"}
	var cost: int = int(target_node.get("cost", 1))
	if cultivation_points < cost:
		return {"ok": false, "error_code": "INSUFFICIENT_CULTIVATION"}
	cultivation_points -= cost
	unlocked_meridians.append(node_id)
	EventBus.state_changed.emit()
	return {"ok": true, "node_id": node_id, "cultivation_points": cultivation_points}


func reset_meridians() -> Dictionary:
	var refund: int = unlocked_meridians.size()
	unlocked_meridians.clear()
	cultivation_points += refund
	EventBus.state_changed.emit()
	return {"ok": true, "refunded": refund, "cultivation_points": cultivation_points}


## 只在开战时读取当前点亮的经脉，避免读档、洗点或切换模式重复加成。
func meridian_bonuses() -> Dictionary:
	var bonuses := {"hp": 0, "move": 0, "heal": 0, "posture": 0}
	for node: Dictionary in DataLoader.meridians:
		if node.id in unlocked_meridians:
			var bonus: Dictionary = node.get("bonus", {})
			for stat: String in bonus:
				if bonuses.has(stat):
					bonuses[stat] += int(bonus[stat])
	return bonuses


## Training exchanges live only in this scene. Keep win and teaching flags in saves.
func _training_state() -> Dictionary:
	return {"flags": flags, "quest_stage": quest_stage, "affection": affection,
		"learned_skills": learned_skills, "player_name": player_name, "inventory": inventory}


func observe_companion(actor_id: String) -> Dictionary:
	return Training.observe(actor_id, _training_state(), DataLoader.npcs, DataLoader.martial_arts)


func _can_train_here(actor_id: String) -> bool:
	return current_map == "qixi_town" and (quest_stage == "reported" or
		(quest_stage == "ambush_done" and actor_id == "ally_lu"))


func _can_gift_here(actor_id: String) -> bool:
	return _can_train_here(actor_id) and (actor_id != "ally_lu" or flags.q_spear_done)


func available_gifts(actor_id: String) -> Array[Dictionary]:
	if not _can_gift_here(actor_id):
		return []
	return Gifts.list_giftable_items(actor_id, _training_state(), DataLoader.items)


func give_gift(actor_id: String, item_id: String) -> Dictionary:
	if not _can_gift_here(actor_id):
		return {"ok": false, "error_code": "GIFT_UNAVAILABLE"}
	var result := Gifts.give_gift(actor_id, item_id, _training_state(), DataLoader.items, DataLoader.npcs)
	if result.ok:
		_erase_item(result.state_delta.remove_item)
		flags.merge(result.state_delta.flags, true)
		_grant_affection(actor_id, result.affection_delta)
		EventBus.state_changed.emit()
	return result


func begin_training(actor_id: String) -> Dictionary:
	if not _can_train_here(actor_id):
		return {"ok": false, "error_code": "TRAINING_UNAVAILABLE"}
	var state := _training_state()
	state["bonuses"] = combat_bonuses()
	return Training.start_spar(actor_id, state, DataLoader.npcs, DataLoader.martial_arts)


func play_training_move(session: Dictionary, action: String) -> Dictionary:
	var actor_id := str(session.get("companion_id", ""))
	if not _can_train_here(actor_id) or not Training.can_spar(actor_id, _training_state()).ok:
		return {"ok": false, "error_code": "TRAINING_UNAVAILABLE"}
	var result := Training.step_spar(session, action, DataLoader.martial_arts)
	if result.ok and result.session.finished and result.session.first_win:
		flags.merge(result.session.state_delta.flags, true)
		EventBus.state_changed.emit()
	return result


func request_lesson(actor_id: String) -> Dictionary:
	if not _can_train_here(actor_id):
		return {"ok": false, "error_code": "TRAINING_UNAVAILABLE"}
	var result := Training.attempt_teach(actor_id, _training_state(), DataLoader.martial_arts)
	if result.ok and not result.already_learned:
		flags.merge(result.state_delta.flags, true)
		var skill: String = result.state_delta.learn_skill
		_learn_skill_once(skill)
		var weapon: String = DataLoader.progression.get("teaching_gear",{}).get(skill,"")
		if not weapon.is_empty():
			_add_item_once(weapon)
		EventBus.state_changed.emit()
	return result


func deployed_ally() -> String:
	if party.size() > 1:
		return party.back()
	return "ally_su" if ferry_choice == "rescue" else "ally_lu"


func deploy_ally(id: String) -> bool:
	if in_combat() or id not in ["ally_su","ally_lu"] or id not in party:
		return false
	party.erase(id)
	party.append(id)
	EventBus.state_changed.emit()
	return true


func invite_companion(actor_id: String) -> Dictionary:
	if in_combat():
		return {"ok":false, "error_code":"BATTLE_ACTIVE"}
	if actor_id != "ally_su" and actor_id != "ally_lu":
		return {"ok": false, "error_code": "NOT_INVITABLE"}
	if party.has(actor_id):
		return {"ok": true, "already_in_party": true}
	var current_aff: int = int(affection.get(actor_id, 0))
	if current_aff < 80:
		return {"ok": false, "error_code": "AFFECTION_TOO_LOW", "affection": current_aff}
	party.append(actor_id)
	EventBus.state_changed.emit()
	return {"ok": true, "actor_id": actor_id, "party": party}


func get_scene_props() -> Dictionary:
	return {
		"bowl_state": str(flags.get("bowl_state", "empty")),
		"umbrella_empty": quest_stage in ["inn_delivered", "ambush_done", "ferry_chosen", "battle_won", "reported"],
		"rubbing_visible": bool(flags.get("rubbing_visible", false)),
		"chen_awake": bool(flags.get("chen_awake", false)),
		"ajiu_in_inn": quest_stage == "reported" and ferry_choice == "rescue",
		"clue_unlocked": clue_unlocked
	}


func has_unfinished_side_quests() -> bool:
	return (not bool(flags["q_herb_done"])) or (not bool(flags["q_spear_done"]))


func serialize_state() -> Dictionary:
	var notes := Notes.history(quest_stage, chapter)
	notes.merge(_victory_notes.duplicate(true), true)
	return {
		"schema_version": SAVE_SCHEMA_VERSION,
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"player_name": player_name,
		"current_map": current_map,
		"quest_stage": quest_stage,
		"ferry_choice": ferry_choice,
		"combat_mode": combat_mode,
		"flags": flags.duplicate(true),
		"affection": affection.duplicate(true),
		"party": party.duplicate(),
		"cultivation_points": cultivation_points,
		"unlocked_meridians": unlocked_meridians.duplicate(),
		"learned_skills": learned_skills.duplicate(),
		"equipped_arts": equipped_arts.duplicate(),
		"victory_notes": notes,
		"road_memories": road_memories.duplicate(),
		"equipment": equipment.duplicate(),
		"chapter": chapter.duplicate(true),
		"wudang": wudang.duplicate(true),
		"luoyang": luoyang.duplicate(true),
		"record_book": record_book.duplicate(true),
		"loadout": loadout.duplicate(),
		"lineage": lineage.duplicate(true),
		"inventory": inventory.duplicate(),
		"clue_unlocked": clue_unlocked
	}


func save_slot(slot_id: String) -> Dictionary:
	if in_combat():
		return {"ok": false, "slot_id": slot_id, "error_code": "BATTLE_ACTIVE"}
	var dir_err: Error = DirAccess.make_dir_recursive_absolute(_save_dir)
	if dir_err != OK and not DirAccess.dir_exists_absolute(_save_dir):
		return {"ok": false, "slot_id": slot_id, "error_code": "DIR_CREATE_FAILED"}

	var final_path: String = "%s/%s.json" % [_save_dir, slot_id]
	var tmp_path: String = final_path + ".tmp"
	var bak_path: String = final_path + ".bak"
	if FileAccess.file_exists(final_path):
		var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(final_path))
		if old is Dictionary and typeof(old.get("schema_version")) in [TYPE_INT, TYPE_FLOAT] and old.schema_version > SAVE_SCHEMA_VERSION:
			return {"ok": false, "slot_id": slot_id, "error_code": "NEWER_SCHEMA_UNSUPPORTED"}
	var payload_json: String = JSON.stringify(serialize_state(), "\t")

	var tmp_file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if tmp_file == null:
		return {"ok": false, "slot_id": slot_id, "error_code": "WRITE_OPEN_FAILED"}
	tmp_file.store_string(payload_json)
	tmp_file.flush()
	tmp_file.close()

	# 回读校验确保写盘完整
	var check_file: FileAccess = FileAccess.open(tmp_path, FileAccess.READ)
	if check_file == null:
		return {"ok": false, "slot_id": slot_id, "error_code": "VERIFY_OPEN_FAILED"}
	var verified: Variant = JSON.parse_string(check_file.get_as_text())
	check_file.close()
	if typeof(verified) != TYPE_DICTIONARY:
		return {"ok": false, "slot_id": slot_id, "error_code": "VERIFY_PARSE_FAILED"}

	if FileAccess.file_exists(final_path):
		DirAccess.copy_absolute(final_path, bak_path)
	var ren_err: Error = DirAccess.rename_absolute(tmp_path, final_path)
	if ren_err != OK:
		return {"ok": false, "slot_id": slot_id, "error_code": "ATOMIC_RENAME_FAILED"}

	if slot_id in ["slot_1","slot_2"]:
		EventBus.save_notice.emit("进度已存入手动槽位 " + slot_id.right(1))
	return {"ok": true, "slot_id": slot_id, "error_code": ""}


func _valid_snapshot(data: Dictionary) -> bool:
	var shape: Dictionary = serialize_state()
	for key: String in shape:
		if key in ["chapter", "victory_notes", "road_memories", "wudang", "luoyang", "record_book", "lineage"]:
			continue
		var value: Variant = data.get(key)
		if typeof(shape[key]) == TYPE_INT:
			if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or int(value) != value or value < 0:
				return false
		elif typeof(value) != typeof(shape[key]):
			return false
		elif value is Array:
			for entry: Variant in value:
				if typeof(entry) != TYPE_STRING:
					return false
		elif value is Dictionary:
			for field: String in shape[key]:
				var field_type: int = typeof(shape[key][field])
				var actual: Variant = value.get(field)
				if field_type in [TYPE_INT, TYPE_FLOAT] and typeof(actual) in [TYPE_INT, TYPE_FLOAT]:
					continue
				if typeof(actual) != field_type:
					return false
	if data.party.is_empty() or data.party[0] != "mc_shen":
		return false
	for ally: String in data.party:
		if ally not in ["mc_shen", "ally_su", "ally_lu"] or data.party.count(ally) != 1:
			return false
	if data.player_name != HERO_NAME or not Arts.is_valid(data.equipped_arts, data.learned_skills, DataLoader.martial_arts):
		return false
	if ("skill_guifan" in data.learned_skills) != (data.quest_stage in ["ambush_done", "battle_won", "reported", "ferry_chosen"]):
		return false
	var teaching: Dictionary = DataLoader.progression.get("teaching_gear",{})
	for skill: String in teaching:
		if data.inventory.count(teaching[skill]) > int(skill in data.learned_skills):
			return false
	if not Journey.allowed(data.equipment, data.inventory, DataLoader.progression) or not data.get("chapter") is Dictionary:
		return false
	if not data.chapter.is_empty():
		if data.quest_stage != "reported" or not FirstChapter.valid(data.chapter, data.ferry_choice) or data.chapter.stage == "battle":
			return false
	elif data.current_map == "posthouse":
		return false
	if not data.get("wudang") is Dictionary or (data.current_map == "wudang" and data.wudang.is_empty()):
		return false
	if not data.wudang.is_empty() and (not data.chapter.get("finished",false) or not Wudang.valid(data.wudang) or DataLoader.wudang.lines.is_empty()):
		return false
	if not _valid_journey(data) or not Lineage.valid(data) or not PlainArts.valid(data.loadout, data):
		return false
	if data.learned_skills.count(Wudang.ART) != int(data.wudang.get("stage","") in ["ending","end"]):
		return false
	if not data.get("victory_notes") is Dictionary or not Notes.valid(data.victory_notes, data.quest_stage, data.chapter, data.learned_skills):
		return false
	if not data.get("road_memories") is Dictionary:
		return false
	for id: String in data.road_memories:
		var choice: Variant = data.road_memories[id]
		if not choice is String or not _road_allowed(id, choice, data.flags, data.chapter):
			return false
	var earned: Array = []
	var arts: Array = []
	for key: String in Journey.milestones(data.flags, data.chapter):
		var reward: Dictionary = DataLoader.progression.get("rewards",{}).get(key,{})
		earned.append_array(reward.get("items",[]))
		arts.append_array(reward.get("arts",[]))
	for rule: Dictionary in DataLoader.progression.get("rewards",{}).values():
		for item: String in rule.items:
			if (item in earned) != (item in data.inventory):
				return false
		for skill: String in rule.arts:
			if (skill in arts) != (skill in data.learned_skills):
				return false
	if data.current_map not in ["qixi_town", "world_map_mini", "qixi_bamboo", "posthouse", "wudang", "luoyang"] or data.combat_mode not in ["TURN_BASED", "REAL_TIME"]:
		return false
	if data.quest_stage in ["start", "letter_received", "inn_delivered", "ambush_done"]:
		return data.ferry_choice == ""
	return data.quest_stage in ["ferry_chosen", "battle_won", "reported"] and data.ferry_choice in ["rescue", "ledger"]


# 标题只读取最近有效快照的队列。迁移、校验与读档共用，不改动当前进度。
func title_party() -> Array[String]:
	var members: Array[String] = party.duplicate()
	if quest_stage != "start" or members.size() > 1:
		return members
	var latest := ""
	for slot: String in ["slot_1", "slot_2", "auto_tower", AUTO_ROAD_SLOT, "auto_workshop", AUTO_PRE_FERRY_SLOT]:
		var record := _read_slot(slot)
		if not record.ok:
			continue
		var stamp := str(record.data.get("saved_at",""))
		if latest.is_empty() or stamp > latest:
			latest = stamp
			members.assign(record.data.party)
	return members


func _read_slot(slot_id: String) -> Dictionary:
	var path: String = "%s/%s.json" % [_save_dir, slot_id]
	if not FileAccess.file_exists(path):
		return {"ok": false, "slot_id": slot_id, "error_code": "SAVE_NOT_FOUND"}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "slot_id": slot_id, "error_code": "READ_OPEN_FAILED"}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "slot_id": slot_id, "error_code": "SAVE_CORRUPTED"}
	var data: Dictionary = parsed
	if typeof(data.get("schema_version")) not in [TYPE_INT, TYPE_FLOAT]:
		return {"ok": false, "slot_id": slot_id, "error_code": "SAVE_CORRUPTED"}
	var file_version: int = int(data["schema_version"])
	if file_version > SAVE_SCHEMA_VERSION:
		return {"ok": false, "slot_id": slot_id, "error_code": "NEWER_SCHEMA_UNSUPPORTED"}

	# Version 1 granted the spear move on delivery. Preserve the move without inventing a duel.
	if data.schema_version == 1 and data.get("flags") is Dictionary:
		data.flags.merge(TRAINING_DEFAULTS)
		if data.get("inventory") is Array:
			for key: String in ["q_spear_collected", "q_herb_done"]:
				var item_id := "item_spear_tassel" if key == "q_spear_collected" else "item_needle_case"
				var companion := "ally_lu" if key == "q_spear_collected" else "ally_su"
				if data.flags.get(key, false) == true and not data.flags["gifted_" + companion] and item_id not in data.inventory:
					data.inventory.append(item_id)
		data.schema_version = 2
	# 旧存档保留线索、礼物、同伴和已学招式。已过驿站者补领武当绵掌。
	if data.schema_version == 2 and data.get("learned_skills") is Array:
		if not (data.get("player_name") is String) or data.player_name.strip_edges().is_empty() or data.player_name.length() > 12:
			return {"ok": false, "slot_id": slot_id, "error_code": "SAVE_CORRUPTED"}
		data.player_name = HERO_NAME
		data.equipped_arts = Arts.default_slots()
		data.chapter = {}
		data.equipment = {"weapon":"", "armor":"", "accessory":""}
		if data.get("flags") is Dictionary and data.get("inventory") is Array:
			for key: String in Journey.milestones(data.flags,{}):
				for item: String in DataLoader.progression.get("rewards",{}).get(key,{}).get("items",[]):
					if item not in data.inventory:
						data.inventory.append(item)
		if data.get("quest_stage", "") in ["ambush_done", "battle_won", "reported", "ferry_chosen"] and "skill_guifan" not in data.learned_skills:
			data.learned_skills.append("skill_guifan")
		data.schema_version = 3
	if data.schema_version == 3 and data.get("quest_stage") is String and data.get("chapter") is Dictionary:
		data.victory_notes = Notes.history(data.quest_stage, data.chapter)
		data.schema_version = 4
	if data.schema_version == 4:
		data.wudang = {}
		data.schema_version = 5
	if data.schema_version == 5:
		data.luoyang = {}
		data.record_book = {}
		data.lineage = Lineage.fresh()
		data.loadout = PlainArts.migrated(data, data.equipped_arts) if data.get("equipped_arts") is Array else []
		if data.get("inventory") is Array and data.get("learned_skills") is Array:
			var teaching: Dictionary = DataLoader.progression.get("teaching_gear",{})
			for skill: String in teaching:
				if skill in data.learned_skills and teaching[skill] not in data.inventory:
					data.inventory.append(teaching[skill])
		data.schema_version = 6
	if not data.has("road_memories"):
		data.road_memories = {}
	if data.get("flags") is Dictionary:
		data.flags.merge(OPENING_DEFAULTS)
		if data.flags.first_question not in ["","e01_ask_paper","e01_ask_hand"] or data.flags.post_response not in ["","parry","bind"]:
			return {"ok":false,"slot_id":slot_id,"error_code":"SAVE_CORRUPTED"}
	# JSON 数值解析为 float。先检查整个快照，再替换内存，避免损坏的存档沿用上一局状态。
	if data.schema_version != SAVE_SCHEMA_VERSION or not _valid_snapshot(data):
		return {"ok": false, "slot_id": slot_id, "error_code": "SAVE_CORRUPTED"}

	return {"ok":true, "data":data}


func load_slot(slot_id: String) -> Dictionary:
	var record := _read_slot(slot_id)
	if not record.ok:
		return record
	var data: Dictionary = record.data
	equipment = data.equipment.duplicate()
	chapter = data.chapter.duplicate(true)
	wudang = data.wudang.duplicate(true)
	lineage = data.lineage.duplicate(true)
	for skill: String in lineage.wins:
		lineage.wins[skill] = int(lineage.wins[skill])
	loadout.assign(data.loadout)
	luoyang = data.luoyang.duplicate(true)
	record_book = data.record_book.duplicate(true)
	for row: Dictionary in record_book.values():
		row.wins = int(row.wins)
		row.losses = int(row.losses)
	tower_active = false
	_victory_notes = data.victory_notes.duplicate(true)
	road_memories = data.road_memories.duplicate()
	equipped_arts.assign(data.equipped_arts)
	current_map = str(data.get("current_map", "qixi_town"))
	quest_stage = str(data.get("quest_stage", "start"))
	ferry_choice = str(data.get("ferry_choice", ""))
	ferry_tactic = ""
	combat_mode = str(data.get("combat_mode", "TURN_BASED"))
	if typeof(data.get("flags")) == TYPE_DICTIONARY:
		flags = (data["flags"] as Dictionary).duplicate(true)
	if typeof(data.get("affection")) == TYPE_DICTIONARY:
		affection = (data["affection"] as Dictionary).duplicate(true)
	party.clear()
	for p_item: Variant in data.get("party", ["mc_shen"]):
		party.append(str(p_item))
	cultivation_points = int(data.get("cultivation_points", 0))
	unlocked_meridians.clear()
	for m_item: Variant in data.get("unlocked_meridians", []):
		unlocked_meridians.append(str(m_item))
	learned_skills.clear()
	for s_item: Variant in data.get("learned_skills", []):
		learned_skills.append(str(s_item))
	inventory.clear()
	for i_item: Variant in data.get("inventory", []):
		inventory.append(str(i_item))
	clue_unlocked = str(data.get("clue_unlocked", ""))

	EventBus.props_updated.emit(get_scene_props())
	EventBus.state_changed.emit()
	return {"ok": true, "slot_id": slot_id, "current_map": current_map, "error_code": ""}


func list_save_summary(slot_id: String) -> String:
	var path: String = "%s/%s.json" % [_save_dir, slot_id]
	if not FileAccess.file_exists(path):
		return "空槽位"
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return "读取失败"
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return "已损坏"
	var d: Dictionary = parsed
	var place: String = {"start": "青溪镇口", "letter_received": "一纸讣闻", "inn_delivered": "碎碗与空伞",
		"ambush_done": "渡前一诺", "battle_won": "归镇", "reported": "话别"}.get(d.get("quest_stage", ""), "游历")
	if d.get("current_map") == "luoyang":
		place = "第三章 · 洛阳票号"
	elif d.get("current_map") == "wudang":
		place = "第二章 · 武当山"
	elif d.get("current_map") == "posthouse":
		place = "第一章 · 三汊驿"
	elif d.get("current_map") == "world_map_mini":
		place = "山河行路"
		var memories: Variant = d.get("road_memories")
		if memories is Dictionary:
			match memories.get("bell", ""):
				"quiet": place = "半声钟 · 留渡"
				"rung": place = "半声钟 · 开路"
	return "%s · %s · %s" % [HERO_NAME, place, str(d.get("saved_at", ""))]


func _grant_affection(actor_id: String, delta: int) -> Dictionary:
	var met_key: String = actor_id + "_met"
	var pending_key: String = actor_id + "_pending"
	if bool(affection.get(met_key, false)):
		var next_val: int = mini(100, int(affection.get(actor_id, 40)) + delta)
		affection[actor_id] = next_val
		return {"actor_id": actor_id, "delta": delta, "new_value": next_val, "deferred": false}
	affection[pending_key] = int(affection.get(pending_key, 0)) + delta
	return {"actor_id": actor_id, "delta": delta, "new_value": int(affection.get(actor_id, 40)), "deferred": true}


func _mark_met(actor_id: String) -> Array[Dictionary]:
	var met_key: String = actor_id + "_met"
	var pending_key: String = actor_id + "_pending"
	var out: Array[Dictionary] = []
	if bool(affection.get(met_key, false)):
		return out
	affection[met_key] = true
	var pending: int = int(affection.get(pending_key, 0))
	if pending > 0:
		var next_val: int = mini(100, int(affection.get(actor_id, 40)) + pending)
		affection[actor_id] = next_val
		affection[pending_key] = 0
		out.append({"actor_id": actor_id, "delta": pending, "new_value": next_val, "deferred": false})
	return out


func _add_item_once(item_id: String) -> void:
	if not inventory.has(item_id):
		inventory.append(item_id)


func _erase_item(item_id: String) -> void:
	var idx: int = inventory.find(item_id)
	if idx >= 0:
		inventory.remove_at(idx)


func _learn_skill_once(skill_id: String) -> void:
	if not learned_skills.has(skill_id):
		learned_skills.append(skill_id)


func in_combat() -> bool:
	return tower_active or quest_stage == "ferry_chosen" or chapter.get("stage") == "battle"


func _reward(key: String) -> String:
	var record: Dictionary = DataLoader.progression.get("rewards",{}).get(key,{})
	var labels := PackedStringArray()
	for id: String in record.get("items", []):
		_add_item_once(id)
		labels.append(DataLoader.items[id].name)
	for id: String in record.get("arts", []):
		_learn_skill_once(id)
		labels.append(DataLoader.martial_arts[id].name)
	return " · ".join(labels)


func hero_sheet() -> Dictionary:
	return Journey.sheet(self, DataLoader)


func combat_bonuses() -> Dictionary:
	return Journey.bonuses(self, DataLoader.progression)


func equip_gear(id: String) -> bool:
	if in_combat() or id not in inventory or id not in DataLoader.progression.get("gear",{}):
		return false
	var slot: String = DataLoader.progression.gear[id].slot
	equipment[slot] = "" if equipment[slot] == id else id
	if not _preparing_entry:
		EventBus.state_changed.emit()
	return true


func enter_posthouse(preset: String = "", silent := false) -> bool:
	if DataLoader.first_chapter.is_empty() or in_combat():
		return false
	# 直入第一章的预设不写渡前自动档，沿用正常事件发奖、好感和引荐逻辑。
	if preset in ["rescue", "ledger"]:
		_preparing_entry = true
		reset_new_game()
		for id: String in ["e01_letter_pickup","e02_inn_delivery","e04_ambush_jade","q_spear_collect","q_spear_turnin","q_herb_ask","q_herb_collect","q_herb_turnin"]:
			submit_scene_event(id)
		_mark_met("ally_su")
		ferry_choice = preset
		quest_stage = "battle_won"
		_victory_notes = Notes.history(quest_stage, chapter)
		request_turn_in()
		equip_gear("item_huilan")
		equip_gear("item_cuff")
		_preparing_entry = false
		EventBus.state_changed.emit()
	if quest_stage != "reported":
		return false
	if chapter.is_empty():
		chapter = FirstChapter.initial(ferry_choice)
	current_map = "posthouse"
	if not silent:
		EventBus.scene_change_requested.emit("posthouse", "")
	return true


func chapter_view() -> Dictionary:
	return FirstChapter.view(chapter, DataLoader.first_chapter) if not chapter.is_empty() else {}


func chapter_action(id: String, attempt: Notes = null) -> bool:
	if chapter.is_empty() or current_map != "posthouse" or (id == "won" and not in_combat()):
		return false
	var result := FirstChapter.step(chapter, id, DataLoader.first_chapter)
	if not result.ok:
		return false
	if result.state.stage == "battle" and not save_slot("auto_workshop").ok:
		EventBus.toast_requested.emit("战前存档失败，请检查磁盘后重试。")
		return false
	chapter = result.state
	if chapter.stage == "battle":
		EventBus.scene_change_requested.emit("post_battle","")
		return true
	var key: String = result.get("reward","")
	if not key.is_empty():
		var label := _reward(key)
		var amount: int = DataLoader.progression.rewards[key].xp
		if key == "chapter":
			cultivation_points += 1
			label += " · 修为 +1"
		EventBus.toast_requested.emit("获得 " + label + "　阅历 +%d" % amount)
	if id == "won":
		_record_victory(Notes.WORKSHOP, attempt)
		EventBus.scene_change_requested.emit("posthouse","")
	EventBus.state_changed.emit()
	return true


func enter_wudang(preset: String = "") -> bool:
	if in_combat() or DataLoader.wudang.lines.is_empty():
		return false
	if preset in ["rescue","ledger"]:
		if not enter_posthouse(preset,true):
			return false
		# 预设沿用驿馆的合法路径，不动玩家存档，也不凭空增加武学战绩。
		var path := "enter sit hall tables hall child hall kitchen hall guess egret follow coffin plan whistle won hidden board trace finish"
		if preset == "ledger":
			path = path.replace("hidden","guarantor").replace("whistle","rope")
		for key in path.split(" "):
			var move := FirstChapter.step(chapter,key,DataLoader.first_chapter)
			if not move.ok:
				return false
			chapter = move.state
			if move.get("reward","") != "":
				_reward(move.reward)
				if move.reward == "chapter":
					cultivation_points += 1
		_victory_notes = Notes.history(quest_stage,chapter)
	if not chapter.get("finished",false):
		return false
	if wudang.is_empty():
		wudang = Wudang.fresh()
	current_map = "wudang"
	EventBus.scene_change_requested.emit("wudang","")
	return true


func wudang_step(action: String) -> bool:
	if current_map != "wudang" or tower_active != (action in ["held","chased"]):
		return false
	var next := Wudang.step(wudang,action)
	if next.is_empty():
		return false
	wudang = next
	tower_active = false
	if wudang.stage == "ending":
		_learn_skill_once(Wudang.ART)
	if action in ["truth","copy"]:
		cultivation_points += 1
	EventBus.state_changed.emit()
	return true


func _valid_journey(data: Dictionary) -> bool:
	if not data.get("record_book") is Dictionary or not data.get("luoyang") is Dictionary:
		return false
	for id: String in data.record_book:
		var row: Variant = data.record_book[id]
		if id not in MATCHES or not row is Dictionary or row.size() != 2:
			return false
		for key in ["wins","losses"]:
			var n: Variant = row.get(key)
			if typeof(n) not in [TYPE_FLOAT, TYPE_INT] or n < 0 or n > 999999 or n != int(n):
				return false
	var bank: Dictionary = data.luoyang
	if bank.is_empty():
		return data.current_map != "luoyang"
	if data.wudang.get("stage") != "end" or bank.size() != 2 or bank.get("stage") not in BANK_STAGES:
		return false
	return bank.get("ledger") in ["keep","release"] if bank.stage in ["testimony","end"] else bank.get("ledger") == ""


func _art_context() -> Dictionary:
	return {"lineage":lineage,"record_book":record_book,"wudang":wudang,"chapter":chapter,"quest_stage":quest_stage}


func art_source(id: String) -> String:
	if id in lineage.learned or in_combat():
		return ""
	return Lineage.source(_art_context(),id)


func study_art(id: String) -> String:
	if in_combat():
		return ""
	var response := Lineage.learn(_art_context(),id)
	if not response.is_empty():
		EventBus.state_changed.emit()
	return response


func record_match(id: String, won: bool, active: Array = []) -> void:
	if id not in MATCHES:
		return
	var row: Dictionary = record_book.get(id,{"wins":0,"losses":0})
	var key := "wins" if won else "losses"
	row[key] = mini(999999, row[key]+1)
	record_book[id] = row
	if won and active.size()==4 and PlainArts.valid(active,PlainArts.snapshot(self)):
		Lineage.train(lineage,active)
	if won and id in ["ally_lu","ally_su"] and current_map == "qixi_town":
		flags["spar_won_"+id] = true
	EventBus.state_changed.emit()


func enter_luoyang() -> bool:
	if in_combat() or wudang.get("stage") != "end" or DataLoader.luoyang.is_empty():
		return false
	if luoyang.is_empty():
		luoyang = {"stage":"queue","ledger":""}
	EventBus.scene_change_requested.emit("luoyang","")
	return true


func luoyang_step(next_stage: String, ledger: String = "") -> bool:
	if current_map != "luoyang" or luoyang.is_empty() or next_stage not in BANK_STAGES:
		return false
	if BANK_STAGES.find(next_stage) != BANK_STAGES.find(luoyang.stage)+1:
		return false
	if next_stage == "testimony":
		if ledger not in ["keep","release"]:
			return false
		luoyang.ledger = ledger
	elif ledger != "":
		return false
	luoyang.stage = next_stage
	EventBus.state_changed.emit()
	return true
