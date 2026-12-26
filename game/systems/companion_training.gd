extends RefCounted
## 同伴观察、短回合切磋与请教的纯逻辑模块（T1-07a）。
## 约束：无场景树、无 Autoload、无存档文件读写副作用；直接复用 combat_math.gd。
## 所有方法均不直接修改传入的 state / session，而是返回结果或 state_delta 供调用方（Codex T1-07b）合入 GameState。

const Combat = preload("res://combat/combat_math.gd")

const MAX_ROUNDS: int = 6
const PLAYER_MAX_HP: int = 100
const PLAYER_MAX_POSTURE: int = 50
const PLAYER_DEFENSE: int = 8
const PLAYER_ELEMENT: String = "调和"
const GUARD_POSTURE_RECOVER: int = 12
const MIXUP_BONUS := 6
const STAGGER_RECOVER_RATIO: float = 0.70

const COMPANION_PROFILES: Dictionary = {
	"ally_su": {
		"name": "苏晚晴",
		"title": "百草谷弟子",
		"teach_skill": "skill_xudengzhen",
		"min_teach_affection": 60,
		"require_flag": "",
		"require_error": "",
		"spar_flag": "spar_won_ally_su",
		"taught_flag": "taught_ally_su_skill_xudengzhen",
		"max_hp": 82,
		"max_posture": 40,
		"defense": 6,
		"element": "阴柔",
		"signature_skills": ["skill_xudengzhen"],
		"observe_hint": "第二回合若气血不满会试施续灯针回血，第三回合蓄势寒针点脉；以叩门破防可打断调息，守势卸下重针后可绕侧反击。"
	},
	"ally_lu": {
		"name": "陆铮",
		"title": "落魄游侠",
		"teach_skill": "skill_hengjianglan",
		"min_teach_affection": 40,
		"require_flag": "q_spear_done",
		"require_error": "SPEAR_NOT_RETURNED",
		"spar_flag": "spar_won_ally_lu",
		"taught_flag": "taught_ally_lu_skill_hengjianglan",
		"max_hp": 86,
		"max_posture": 45,
		"defense": 8,
		"element": "阳刚",
		"signature_skills": ["skill_jieliu", "skill_hengjianglan"],
		"observe_hint": "第二、五回合会挥出重式横江拦；提前守势卸力会露出背门，再以叩门或拨雨乘势破防。"
	}
}

const DEFAULT_SKILLS: Dictionary = {
	"attack": {"id": "attack", "name": "普攻", "damage": 20, "posture": 15, "element": "调和"},
	"skill_boyu": {"id": "skill_boyu", "name": "拨雨", "damage": 22, "posture": 15, "element": "调和"},
	"skill_koumen": {"id": "skill_koumen", "name": "叩门", "damage": 18, "posture": 30, "element": "调和"}
}


static func get_supported_companions() -> Array[String]:
	return ["ally_su", "ally_lu"]


## 纯读取兼容函数：兼容没有 spar_won_* / taught_* 键的旧档。
static func normalize_training_flags(state: Dictionary) -> Dictionary:
	var flags: Dictionary = state.get("flags", {}) if typeof(state.get("flags")) == TYPE_DICTIONARY else {}
	var learned: Array = state.get("learned_skills", []) if typeof(state.get("learned_skills")) == TYPE_ARRAY else []
	var result: Dictionary = {}
	for cid: String in get_supported_companions():
		var profile: Dictionary = COMPANION_PROFILES[cid]
		var teach_id: String = str(profile["teach_skill"])
		result[cid] = {
			"spar_won": bool(flags.get(str(profile["spar_flag"]), false)),
			"taught_flag": bool(flags.get(str(profile["taught_flag"]), false)),
			"already_learned": learned.has(teach_id)
		}
	return result


static func can_spar(companion_id: String, state: Dictionary) -> Dictionary:
	if not COMPANION_PROFILES.has(companion_id):
		return {"ok": false, "error_code": "UNSUPPORTED_COMPANION"}
	var stage: String = str(state.get("quest_stage", "start"))
	if stage == "ferry_chosen":
		return {"ok": false, "error_code": "BATTLE_ACTIVE"}
	if not _is_companion_met(companion_id, state):
		return {"ok": false, "error_code": "COMPANION_NOT_MET"}
	var profile: Dictionary = COMPANION_PROFILES[companion_id]
	var req_flag: String = str(profile["require_flag"])
	if not req_flag.is_empty():
		var flags: Dictionary = state.get("flags", {}) if typeof(state.get("flags")) == TYPE_DICTIONARY else {}
		if not bool(flags.get(req_flag, false)):
			return {"ok": false, "error_code": str(profile["require_error"])}
	return {"ok": true, "error_code": ""}


static func can_teach(companion_id: String, state: Dictionary) -> Dictionary:
	if not COMPANION_PROFILES.has(companion_id):
		return {"ok": false, "error_code": "UNSUPPORTED_COMPANION", "already_learned": false, "skill_id": ""}
	var profile: Dictionary = COMPANION_PROFILES[companion_id]
	var skill_id: String = str(profile["teach_skill"])
	var required_aff: int = int(profile["min_teach_affection"])
	var current_aff: int = _get_affection(companion_id, state)

	var stage: String = str(state.get("quest_stage", "start"))
	if stage == "ferry_chosen":
		return {
			"ok": false,
			"error_code": "BATTLE_ACTIVE",
			"already_learned": false,
			"skill_id": skill_id,
			"required_affection": required_aff,
			"current_affection": current_aff
		}

	# 旧档兼容：若 learned_skills 已包含目标招式，则直接视作已学会，不再索要切磋或重复发奖。
	var status: Dictionary = normalize_training_flags(state)[companion_id]
	if bool(status["already_learned"]):
		return {
			"ok": true,
			"error_code": "",
			"already_learned": true,
			"skill_id": skill_id,
			"required_affection": required_aff,
			"current_affection": current_aff
		}

	if not _is_companion_met(companion_id, state):
		return {
			"ok": false,
			"error_code": "COMPANION_NOT_MET",
			"already_learned": false,
			"skill_id": skill_id,
			"required_affection": required_aff,
			"current_affection": current_aff
		}

	var req_flag: String = str(profile["require_flag"])
	if not req_flag.is_empty():
		var flags: Dictionary = state.get("flags", {}) if typeof(state.get("flags")) == TYPE_DICTIONARY else {}
		if not bool(flags.get(req_flag, false)):
			return {
				"ok": false,
				"error_code": str(profile["require_error"]),
				"already_learned": false,
				"skill_id": skill_id,
				"required_affection": required_aff,
				"current_affection": current_aff
			}

	if current_aff < required_aff:
		return {
			"ok": false,
			"error_code": "AFFECTION_TOO_LOW",
			"already_learned": false,
			"skill_id": skill_id,
			"required_affection": required_aff,
			"current_affection": current_aff
		}

	if not bool(status["spar_won"]):
		return {
			"ok": false,
			"error_code": "SPAR_WIN_REQUIRED",
			"already_learned": false,
			"skill_id": skill_id,
			"required_affection": required_aff,
			"current_affection": current_aff
		}

	return {
		"ok": true,
		"error_code": "",
		"already_learned": false,
		"skill_id": skill_id,
		"required_affection": required_aff,
		"current_affection": current_aff
	}


static func observe(companion_id: String, state: Dictionary, npcs: Dictionary = {}, martial_arts: Dictionary = {}) -> Dictionary:
	if not COMPANION_PROFILES.has(companion_id):
		return {"ok": false, "error_code": "UNSUPPORTED_COMPANION"}
	var profile: Dictionary = COMPANION_PROFILES[companion_id]
	var npc_meta: Dictionary = npcs.get(companion_id, {}) if typeof(npcs.get(companion_id)) == TYPE_DICTIONARY else {}
	var status: Dictionary = normalize_training_flags(state)[companion_id]
	var teach_id: String = str(profile["teach_skill"])
	var teach_meta: Dictionary = martial_arts.get(teach_id, {}) if typeof(martial_arts.get(teach_id)) == TYPE_DICTIONARY else {}
	var sig_list: Array[Dictionary] = []
	for sid_var: Variant in profile["signature_skills"]:
		var sid: String = str(sid_var)
		var sm: Dictionary = martial_arts.get(sid, {}) if typeof(martial_arts.get(sid)) == TYPE_DICTIONARY else {}
		sig_list.append({
			"id": sid,
			"name": str(sm.get("name", sid)),
			"category": str(sm.get("category", "")),
			"desc": str(sm.get("desc", ""))
		})
	return {
		"ok": true,
		"error_code": "",
		"companion_id": companion_id,
		"name": str(npc_meta.get("name", profile["name"])),
		"title": str(npc_meta.get("title", profile["title"])),
		"affection": _get_affection(companion_id, state),
		"spar_won": bool(status["spar_won"]),
		"already_learned": bool(status["already_learned"]),
		"taught_flag": bool(status["taught_flag"]),
		"teach_skill_id": teach_id,
		"teach_skill_name": str(teach_meta.get("name", teach_id)),
		"teach_skill_desc": str(teach_meta.get("desc", "")),
		"min_teach_affection": int(profile["min_teach_affection"]),
		"signature_skills": sig_list,
		"observe_hint": str(profile["observe_hint"]),
		"can_spar": can_spar(companion_id, state),
		"can_teach": can_teach(companion_id, state)
	}


static func start_spar(companion_id: String, state: Dictionary, npcs: Dictionary = {}, martial_arts: Dictionary = {}) -> Dictionary:
	var gate: Dictionary = can_spar(companion_id, state)
	if not bool(gate["ok"]):
		return {"ok": false, "error_code": str(gate["error_code"]), "session": {}}

	var profile: Dictionary = COMPANION_PROFILES[companion_id]
	var npc_meta: Dictionary = npcs.get(companion_id, {}) if typeof(npcs.get(companion_id)) == TYPE_DICTIONARY else {}
	var status: Dictionary = normalize_training_flags(state)[companion_id]
	var learned: Array = state.get("learned_skills", []) if typeof(state.get("learned_skills")) == TYPE_ARRAY else []

	var actions: Array[String] = ["attack"]
	if learned.has("skill_boyu"):
		actions.append("skill_boyu")
	if learned.has("skill_koumen"):
		actions.append("skill_koumen")
	actions.append("guard")
	actions.append("yield")

	var player_name: String = str(state.get("player_name", "沈清尘")).strip_edges()
	if player_name.is_empty():
		player_name = "沈清尘"
	var opp_name: String = str(npc_meta.get("name", profile["name"]))
	var first_intent: Dictionary = _opponent_intent(companion_id, 1, int(profile["max_hp"]), int(profile["max_hp"]), martial_arts)

	var bonuses: Dictionary = state.get("bonuses", {})
	var hp := PLAYER_MAX_HP + int(bonuses.get("hp", 0))
	var session: Dictionary = {
		"companion_id": companion_id,
		"round": 1,
		"max_rounds": MAX_ROUNDS,
		"finished": false,
		"outcome": "ongoing", # ongoing | win | loss
		"first_win_eligible": (not bool(status["spar_won"])) and (not bool(status["already_learned"])),
		"first_win": false,
		"affection_delta": 0,
		"can_retry": false,
		"state_delta": {},
		"available_actions": actions,
		"sequence": [],
		"expected": "",
		"tell": "",
		"countered": false,
		"missed": false,
		"was_read": false,
		"player": {
			"name": player_name,
			"hp": hp,
			"max_hp": hp,
			"posture_bonus": int(bonuses.get("posture", 0)),
			"posture": PLAYER_MAX_POSTURE,
			"max_posture": PLAYER_MAX_POSTURE,
			"defense": PLAYER_DEFENSE,
			"element": PLAYER_ELEMENT,
			"guarding": false
		},
		"opponent": {
			"id": companion_id,
			"name": opp_name,
			"hp": int(profile["max_hp"]),
			"max_hp": int(profile["max_hp"]),
			"posture": int(profile["max_posture"]),
			"max_posture": int(profile["max_posture"]),
			"defense": int(profile["defense"]),
			"element": str(profile["element"]),
			"exposed": "front" # front | flank | back
		},
		"next_opponent_intent": str(first_intent["label"]),
		"log": ["点到为止，六合为限。%s抱拳请教，%s先起手：%s。" % [player_name, opp_name, str(first_intent["label"])]]
	}
	return {"ok": true, "error_code": "", "session": session}


# 师傅只记这一场最近四次进攻。连招或两式成套重演才押招，守势断开套路。
static func _anticipate(actions: Array, sequence: Array) -> String:
	if not actions.has("skill_boyu") and not actions.has("skill_koumen"):
		return ""
	if sequence.size() >= 2 and sequence[-1] == sequence[-2]:
		return sequence[-1]
	if sequence.size() == 4 and sequence[0] == sequence[2] and sequence[1] == sequence[3]:
		return sequence[0]
	return ""


# 选招、演出第一拍和规则结算共用同一个落点。看破只卸气血伤害，不取消本可打断的来招。
static func preview_strike(session: Dictionary, action: String, arts: Dictionary = {}) -> Dictionary:
	if session.is_empty() or session.finished or not session.available_actions.has(action):
		return {}
	var foe: Dictionary = session.opponent
	var expected: String = session.get("expected", "")
	var changed := expected != "" and action != expected and action != "yield"
	if action in ["guard", "yield"]:
		var regain := GUARD_POSTURE_RECOVER + (MIXUP_BONUS if changed else 0)
		return {"hp":foe.hp, "posture":foe.posture, "damage":0, "posture_loss":0,
			"breaks":false, "angle":"front", "read":false, "changed":changed,
			"restore":mini(regain, session.player.max_posture-session.player.posture) if action == "guard" else 0}
	var skill := _resolve_player_skill(action, arts)
	skill.posture += int(session.player.get("posture_bonus", 0)) + (MIXUP_BONUS if changed else 0)
	var angle: String = foe.exposed
	if action == "skill_boyu" and angle == "front":
		angle = "flank"
	var raw := Combat.damage(skill.damage, skill.power, foe.defense, angle, skill.element, foe.element, foe.posture == 0)
	var read := expected == action
	var damage := mini(foe.hp, ceili(raw / 4.0) if read else raw)
	var drain := clampi(skill.posture, 0, foe.posture)
	var breaks: bool = drain > 0 and drain == foe.posture
	var hp: int = foe.hp - damage
	var heal := 0
	if not breaks and hp > 0:
		var intent := _opponent_intent(session.companion_id, session.round, hp, foe.max_hp, arts)
		heal = mini(intent.heal, foe.max_hp-hp)
	return {"name":skill.name, "changed":changed, "read":read, "angle":angle,
		"hp":hp, "posture":foe.posture-drain, "damage":damage, "posture_loss":drain,
		"breaks":breaks, "heal":heal}


static func step_spar(session: Dictionary, action_id: String, martial_arts: Dictionary = {}) -> Dictionary:
	if session.is_empty() or not COMPANION_PROFILES.has(str(session.get("companion_id", ""))):
		return {"ok": false, "error_code": "INVALID_SESSION", "session": session.duplicate(true)}
	if bool(session.get("finished", false)):
		return {"ok": false, "error_code": "SESSION_FINISHED", "session": session.duplicate(true)}

	var allowed: Array = session.get("available_actions", [])
	if not allowed.has(action_id):
		return {"ok": false, "error_code": "INVALID_ACTION", "session": session.duplicate(true)}

	var s: Dictionary = session.duplicate(true)
	var cid: String = str(s["companion_id"])
	var profile: Dictionary = COMPANION_PROFILES[cid]
	var player: Dictionary = s["player"]
	var opp: Dictionary = s["opponent"]
	var logs: Array = s["log"]
	var round_num: int = int(s["round"])

	player["guarding"] = false

	# 认输收手：立即判负，可重试，无惩罚也无奖励。
	if action_id == "yield":
		logs.append("第 %d 回合：%s收招抱拳认输，点到为止。" % [round_num, str(player["name"])])
		_finalize_session(s, "loss", profile)
		return {"ok": true, "error_code": "", "session": s}

	# 1. 主角回合
	var opp_staggered: bool = false
	var res := preview_strike(session, action_id, martial_arts)
	opp["exposed"] = "front"
	var sequence: Array = s.sequence
	if action_id == "guard":
		sequence.clear()
		player["guarding"] = true
		player["posture"] += res.restore
		logs.append("第 %d 回合：%s沉气守势，静待来招（架势回复至 %d）。" % [round_num, str(player["name"]), int(player["posture"])])
	else:
		sequence.append(action_id)
		if sequence.size() > 4:
			sequence.pop_front()
		s.was_read = s.was_read or res.read
		opp["hp"] = int(res["hp"])
		opp["posture"] = int(res["posture"])
		var angle_label: String = {"front": "正击", "flank": "侧击", "back": "背击"}[str(res["angle"])]
		var extra: String = " · 看破卸劲" if res.read else (" · 变招" if res.changed else "")
		if bool(res["breaks"]):
			opp_staggered = true
			extra += " · 破防打断！"
		logs.append("第 %d 回合：%s施展【%s】%s%s，气血 -%d，架势 -%d%s" % [
			round_num, str(player["name"]), str(res.name), angle_label,
			str(opp["name"]), int(res["damage"]), int(res["posture_loss"]), extra
		])
		if int(opp["hp"]) <= 0:
			_finalize_session(s, "win", profile)
			return {"ok": true, "error_code": "", "session": s}

	# 2. 同伴回合
	var intent := _opponent_intent(cid, round_num, opp.hp, opp.max_hp, martial_arts)
	if opp_staggered:
		if intent.heal > 0:
			s.countered = true
		var rec: int = maxi(1, roundi(float(opp["max_posture"]) * STAGGER_RECOVER_RATIO))
		# 看破仍会被打断，但师傅落地即能站稳。
		opp["posture"] = opp.max_posture if res.read else rec
		logs.append("第 %d 回合：%s架势被打散，本回合调息稳住身形（架势回至 %d）。" % [round_num, str(opp["name"]), int(opp["posture"])])
	else:
		if intent.get("tell", "") == "spear":
			s.countered = s.countered or player.guarding
			s.missed = s.missed or not player.guarding
		if int(intent["heal"]) > 0:
			s.missed = true
			var before_hp: int = int(opp["hp"])
			opp["hp"] = mini(int(opp["max_hp"]), before_hp + int(intent["heal"]))
			logs.append("第 %d 回合：%s运起【续灯针】自愈 +%d 气血。" % [round_num, str(opp["name"]), int(opp["hp"]) - before_hp])

		var atk_skill: Dictionary = {
			"name": str(intent["name"]),
			"damage": float(intent["damage"]),
			"posture": int(intent["posture"]),
			"element": str(opp["element"]),
			"power": 1.0,
			"variation": 1.0
		}
		var player_victim: Dictionary = {
			"cell": Vector2i(5, 5),
			"facing": Vector2i.LEFT,
			"hp": int(player["hp"]),
			"posture": int(player["posture"]),
			"defense": int(player["defense"]),
			"element": str(player["element"])
		}
		var opp_res: Dictionary = Combat.strike({"cell": Vector2i(4, 5)}, player_victim, atk_skill)
		var dmg_taken: int = int(opp_res["damage"])
		var pos_taken: int = int(opp_res["posture_loss"])
		var note: String = ""
		if bool(player["guarding"]):
			dmg_taken = maxi(1, roundi(float(dmg_taken) * 0.35))
			pos_taken = roundi(float(pos_taken) * 0.5)
			if bool(intent["heavy"]):
				opp["exposed"] = str(intent["expose_on_guard"])
				note = " · 卸力反露出破绽！"
			else:
				note = " · 守势卸力"
		player["hp"] = maxi(0, int(player["hp"]) - dmg_taken)
		player["posture"] = maxi(0, int(player["posture"]) - pos_taken)
		logs.append("第 %d 回合：%s使出【%s】，%s气血 -%d、架势 -%d%s" % [
			round_num, str(opp["name"]), str(intent["name"]), str(player["name"]), dmg_taken, pos_taken, note
		])
		if int(player["hp"]) <= 0:
			_finalize_session(s, "loss", profile)
			return {"ok": true, "error_code": "", "session": s}

	# 3. 回合推进或收局判定
	if round_num >= int(s["max_rounds"]):
		var p_ratio: int = int(player["hp"]) * int(opp["max_hp"])
		var o_ratio: int = int(opp["hp"]) * int(player["max_hp"])
		var end_outcome: String = "win" if p_ratio > o_ratio else "loss"
		logs.append("六合已满，双方收招：%s。" % ("略胜一筹" if end_outcome == "win" else "差之毫厘，不妨再试"))
		_finalize_session(s, end_outcome, profile)
		return {"ok": true, "error_code": "", "session": s}

	var next_round: int = round_num + 1
	s["round"] = next_round
	var next_intent: Dictionary = _opponent_intent(cid, next_round, int(opp["hp"]), int(opp["max_hp"]), martial_arts)
	s["next_opponent_intent"] = str(next_intent["label"])
	s.tell = next_intent.get("tell", "")
	s.expected = _anticipate(allowed, sequence)
	return {"ok": true, "error_code": "", "session": s}


static func attempt_teach(companion_id: String, state: Dictionary, martial_arts: Dictionary = {}) -> Dictionary:
	var gate: Dictionary = can_teach(companion_id, state)
	if not bool(gate["ok"]):
		return {
			"ok": false,
			"error_code": str(gate["error_code"]),
			"already_learned": false,
			"skill_id": "",
			"skill_name": "",
			"state_delta": {}
		}

	var profile: Dictionary = COMPANION_PROFILES[companion_id]
	var skill_id: String = str(gate["skill_id"])
	var meta: Dictionary = martial_arts.get(skill_id, {}) if typeof(martial_arts.get(skill_id)) == TYPE_DICTIONARY else {}
	var skill_name: String = str(meta.get("name", skill_id))

	if bool(gate["already_learned"]):
		return {
			"ok": true,
			"error_code": "",
			"already_learned": true,
			"skill_id": skill_id,
			"skill_name": skill_name,
			"state_delta": {}
		}

	return {
		"ok": true,
		"error_code": "",
		"already_learned": false,
		"skill_id": skill_id,
		"skill_name": skill_name,
		"state_delta": {
			"learn_skill": skill_id,
			"flags": {str(profile["taught_flag"]): true}
		}
	}


static func _finalize_session(s: Dictionary, outcome: String, profile: Dictionary) -> void:
	s["finished"] = true
	s["outcome"] = outcome
	s["can_retry"] = true
	s["affection_delta"] = 0
	s["next_opponent_intent"] = ""
	s.tell = ""
	s.expected = ""
	if outcome == "win" and bool(s.get("first_win_eligible", false)):
		s["first_win"] = true
		s["state_delta"] = {
			"flags": {str(profile["spar_flag"]): true}
		}
	else:
		s["first_win"] = false
		s["state_delta"] = {}


static func _resolve_player_skill(action_id: String, martial_arts: Dictionary) -> Dictionary:
	var base: Dictionary = (DEFAULT_SKILLS[action_id] as Dictionary).duplicate()
	if martial_arts.has(action_id) and typeof(martial_arts[action_id]) == TYPE_DICTIONARY:
		var src: Dictionary = martial_arts[action_id]
		base["name"] = str(src.get("name", base["name"]))
		base["damage"] = float(src.get("damage", base["damage"]))
		base["posture"] = int(src.get("posture", base["posture"]))
	base["power"] = 1.0
	base["variation"] = 1.0
	return base


static func _opponent_intent(companion_id: String, round_num: int, hp: int, max_hp: int, martial_arts: Dictionary) -> Dictionary:
	if companion_id == "ally_lu":
		var cycle: int = (round_num - 1) % 3
		if cycle == 1:
			var heng: Dictionary = martial_arts.get("skill_hengjianglan", {}) if typeof(martial_arts.get("skill_hengjianglan")) == TYPE_DICTIONARY else {}
			return {
				"name": str(heng.get("name", "横江拦")),
				"damage": 42,
				"posture": 28,
				"heal": 0,
				"heavy": true,
				"expose_on_guard": "back",
				"tell": "spear",
				"label": "沉肩横枪 · 重式"
			}
		if cycle == 2:
			var jie: Dictionary = martial_arts.get("skill_jieliu", {}) if typeof(martial_arts.get("skill_jieliu")) == TYPE_DICTIONARY else {}
			return {
				"name": str(jie.get("name", "截流")),
				"damage": 30,
				"posture": 22,
				"heal": 0,
				"heavy": false,
				"expose_on_guard": "front",
				"label": "截流刀势"
			}
		return {
			"name": "截流试手",
			"damage": 26,
			"posture": 16,
			"heal": 0,
			"heavy": false,
			"expose_on_guard": "front",
			"label": "截流试手"
		}

	# ally_su：第二、五回合优先续灯针调息（可被破防打断），第三、六回合寒针重击
	var su_cycle: int = (round_num - 1) % 3
	if su_cycle == 1:
		var heal_val: int = 24 if hp < max_hp else 0
		return {
			"name": "银针点腕",
			"damage": 22,
			"posture": 14,
			"heal": heal_val,
			"heavy": false,
			"expose_on_guard": "front",
			"tell": "needle",
			"label": "抬腕捻针 · 受伤便回气"
		}
	if su_cycle == 2:
		return {
			"name": "寒针点脉",
			"damage": 34,
			"posture": 24,
			"heal": 0,
			"heavy": true,
			"expose_on_guard": "flank",
			"label": "寒针点脉 · 重式"
		}
	return {
		"name": "拂穴试针",
		"damage": 24,
		"posture": 16,
		"heal": 0,
		"heavy": false,
		"expose_on_guard": "front",
		"label": "拂穴试针"
	}


static func _is_companion_met(companion_id: String, state: Dictionary) -> bool:
	var aff: Dictionary = state.get("affection", {}) if typeof(state.get("affection")) == TYPE_DICTIONARY else {}
	if bool(aff.get(companion_id + "_met", false)):
		return true
	var stage: String = str(state.get("quest_stage", "start"))
	if stage in ["battle_won", "reported"]:
		return true
	if companion_id == "ally_lu" and stage == "ambush_done":
		return true
	return false


static func _get_affection(companion_id: String, state: Dictionary) -> int:
	var aff: Dictionary = state.get("affection", {}) if typeof(state.get("affection")) == TYPE_DICTIONARY else {}
	return int(aff.get(companion_id, 0))
