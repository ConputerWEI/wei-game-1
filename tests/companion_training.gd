extends SceneTree

## 独立无头单元测试：同伴观察、切磋输赢、请教门槛、仅首次获益与旧档兼容（T1-07a）。
## 运行方式：godot --headless --path game --script ../tests/companion_training.gd

const Training = preload("res://systems/companion_training.gd")

var checks: int = 0
var failures: int = 0
var npcs: Dictionary = {}
var martial_arts: Dictionary = {}


func _init() -> void:
	npcs = _load_table("npcs.json")
	martial_arts = _load_table("martial_arts.json")
	_run_all()
	if failures == 0:
		print("COMPANION_TRAINING_PASS checks=%d" % checks)
		quit(0)
	else:
		printerr("COMPANION_TRAINING_FAIL failures=%d checks=%d" % [failures, checks])
		quit(1)


func _load_table(filename: String) -> Dictionary:
	var generated_path: String = "res://generated/data/" + filename
	if FileAccess.file_exists(generated_path):
		return _load_json(generated_path)
	return _load_json("res://../data/" + filename)


func _load_json(path: String) -> Dictionary:
	var text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	return parsed as Dictionary if typeof(parsed) == TYPE_DICTIONARY else {}


func _check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		printerr("FAIL " + label)


func _base_state() -> Dictionary:
	return {
		"player_name": "沈清尘",
		"quest_stage": "ambush_done",
		"flags": {
			"q_spear_done": false
		},
		"affection": {
			"ally_su": 40,
			"ally_lu": 40,
			"ally_su_met": false,
			"ally_lu_met": true
		},
		"learned_skills": ["skill_boyu", "skill_koumen", "skill_tingchaojue"]
	}


func _apply_delta(state: Dictionary, delta: Dictionary) -> Dictionary:
	var out: Dictionary = state.duplicate(true)
	if delta.has("flags") and typeof(delta["flags"]) == TYPE_DICTIONARY:
		var fl: Dictionary = out["flags"]
		for k: String in (delta["flags"] as Dictionary).keys():
			fl[k] = delta["flags"][k]
	if delta.has("learn_skill"):
		var sid: String = str(delta["learn_skill"])
		var skills: Array = out["learned_skills"]
		if not skills.has(sid):
			skills.append(sid)
	return out


func _run_all() -> void:
	_check(not npcs.is_empty() and not martial_arts.is_empty(), "tables loaded")
	# 1. 支持列表与非法对象拦截
	_check(Training.get_supported_companions() == ["ally_su", "ally_lu"], "supported companions")
	_check(Training.can_spar("npc_tao", _base_state()).error_code == "UNSUPPORTED_COMPANION", "reject resident spar")
	_check(Training.can_teach("mc_shen", _base_state()).error_code == "UNSUPPORTED_COMPANION", "reject player teach")

	# 2. 陆铮前置门槛：未还枪 / 战斗中 / 已还枪未切磋
	var s_lu: Dictionary = _base_state()
	var s_lu_snap: String = JSON.stringify(s_lu)
	var obs_lu: Dictionary = Training.observe("ally_lu", s_lu, npcs, martial_arts)
	_check(obs_lu.ok and obs_lu.name == "陆铮" and obs_lu.teach_skill_id == "skill_hengjianglan", "observe Lu")
	_check(JSON.stringify(s_lu) == s_lu_snap, "observe must be pure")
	_check(Training.can_spar("ally_lu", s_lu).error_code == "SPEAR_NOT_RETURNED", "Lu requires spear before spar")
	_check(Training.can_teach("ally_lu", s_lu).error_code == "SPEAR_NOT_RETURNED", "Lu requires spear before teach")

	s_lu["quest_stage"] = "ferry_chosen"
	_check(Training.can_spar("ally_lu", s_lu).error_code == "BATTLE_ACTIVE", "block spar during ferry battle")
	_check(Training.can_teach("ally_lu", s_lu).error_code == "BATTLE_ACTIVE", "block teach during ferry battle")

	s_lu["quest_stage"] = "ambush_done"
	s_lu["flags"]["q_spear_done"] = true
	_check(Training.can_spar("ally_lu", s_lu).ok, "Lu spar unlocked after spear")
	_check(Training.can_teach("ally_lu", s_lu).error_code == "SPAR_WIN_REQUIRED", "Lu teach requires spar win")

	# 3. 陆铮真实战败（硬吃攻击）与认输，均可再试、无好感无奖励
	var loss_res: Dictionary = Training.start_spar("ally_lu", s_lu, npcs, martial_arts)
	_check(loss_res.ok, "start Lu loss spar")
	var ses: Dictionary = loss_res.session
	var before_step: String = JSON.stringify(ses)
	var step_bad: Dictionary = Training.step_spar(ses, "skill_hengjianglan", martial_arts)
	_check(not step_bad.ok and step_bad.error_code == "INVALID_ACTION", "reject unlearned action")
	_check(JSON.stringify(ses) == before_step, "step_spar must not mutate input")

	for _i: int in range(6):
		if ses.finished:
			break
		var r: Dictionary = Training.step_spar(ses, "attack", martial_arts)
		_check(r.ok, "Lu passive attack step")
		ses = r.session
	_check(ses.finished and ses.outcome == "loss" and ses.can_retry, "Lu real defeat via poor play")
	_check(not ses.first_win and ses.affection_delta == 0 and ses.state_delta.is_empty(), "Lu loss gives no reward")
	_check(Training.step_spar(ses, "attack", martial_arts).error_code == "SESSION_FINISHED", "reject step after finish")

	var yield_ses: Dictionary = Training.start_spar("ally_lu", s_lu, npcs, martial_arts).session
	yield_ses = Training.step_spar(yield_ses, "yield", martial_arts).session
	_check(yield_ses.finished and yield_ses.outcome == "loss" and yield_ses.can_retry and yield_ses.state_delta.is_empty(), "Lu yield")

	# 4. 陆铮重赛战术获胜 → 首次记录标志 → 请教学会横江拦 → 再胜不再发奖
	var win_lu: Dictionary = Training.start_spar("ally_lu", s_lu, npcs, martial_arts).session
	for act: String in ["skill_koumen", "guard", "skill_koumen", "skill_boyu", "guard", "skill_boyu"]:
		if win_lu.finished:
			break
		win_lu = Training.step_spar(win_lu, act, martial_arts).session
	_check(win_lu.finished and win_lu.outcome == "win", "Lu tactical win")
	_check(win_lu.first_win and win_lu.affection_delta == 0 and win_lu.state_delta.flags.get("spar_won_ally_lu", false), "Lu first win delta")

	s_lu = _apply_delta(s_lu, win_lu.state_delta)
	var teach_lu: Dictionary = Training.attempt_teach("ally_lu", s_lu, martial_arts)
	_check(teach_lu.ok and not teach_lu.already_learned and teach_lu.skill_id == "skill_hengjianglan", "Lu teaches hengjianglan")
	_check(teach_lu.state_delta.get("learn_skill", "") == "skill_hengjianglan", "Lu teach delta")
	s_lu = _apply_delta(s_lu, teach_lu.state_delta)

	var repeat_lu: Dictionary = Training.start_spar("ally_lu", s_lu, npcs, martial_arts).session
	for act: String in ["skill_koumen", "guard", "skill_koumen", "skill_boyu", "guard", "skill_boyu"]:
		if repeat_lu.finished:
			break
		repeat_lu = Training.step_spar(repeat_lu, act, martial_arts).session
	_check(repeat_lu.outcome == "win" and not repeat_lu.first_win and repeat_lu.affection_delta == 0 and repeat_lu.state_delta.is_empty(), "Lu second win grants nothing")

	var teach_lu_dup: Dictionary = Training.attempt_teach("ally_lu", s_lu, martial_arts)
	_check(teach_lu_dup.ok and teach_lu_dup.already_learned and teach_lu_dup.state_delta.is_empty(), "Lu repeat teach idempotent")

	# 5. 苏晚晴门槛、真实输赢与请教续灯针
	var s_su: Dictionary = _base_state()
	_check(Training.can_spar("ally_su", s_su).error_code == "COMPANION_NOT_MET", "Su requires met")
	s_su["affection"]["ally_su_met"] = true
	s_su["quest_stage"] = "reported"
	_check(Training.can_spar("ally_su", s_su).ok, "Su spar unlocked after met")
	_check(Training.can_teach("ally_su", s_su).error_code == "AFFECTION_TOO_LOW", "Su teach requires affection 60")
	s_su["affection"]["ally_su"] = 80
	_check(Training.can_teach("ally_su", s_su).error_code == "SPAR_WIN_REQUIRED", "Su teach requires spar win")

	var su_loss: Dictionary = Training.start_spar("ally_su", s_su, npcs, martial_arts).session
	for _i: int in range(6):
		if su_loss.finished:
			break
		su_loss = Training.step_spar(su_loss, "attack", martial_arts).session
	_check(su_loss.finished and su_loss.outcome == "loss" and su_loss.can_retry and su_loss.state_delta.is_empty(), "Su real defeat via poor play")

	var su_win: Dictionary = Training.start_spar("ally_su", s_su, npcs, martial_arts).session
	for act: String in ["skill_koumen", "skill_koumen", "guard", "skill_boyu", "skill_koumen", "skill_boyu"]:
		if su_win.finished:
			break
		su_win = Training.step_spar(su_win, act, martial_arts).session
	_check(su_win.finished and su_win.outcome == "win" and su_win.first_win and su_win.affection_delta == 0, "Su tactical win")
	s_su = _apply_delta(s_su, su_win.state_delta)
	var teach_su: Dictionary = Training.attempt_teach("ally_su", s_su, martial_arts)
	_check(teach_su.ok and not teach_su.already_learned and teach_su.skill_id == "skill_xudengzhen", "Su teaches xudengzhen")

	# 6. 旧档兼容：无 spar_won_* / taught_* 键，但 learned_skills 已有横江拦
	var legacy: Dictionary = {
		"player_name": "老存档",
		"quest_stage": "reported",
		"flags": {"q_spear_done": true},
		"affection": {"ally_lu": 40, "ally_lu_met": true},
		"learned_skills": ["skill_boyu", "skill_koumen", "skill_hengjianglan"]
	}
	var legacy_obs: Dictionary = Training.observe("ally_lu", legacy, npcs, martial_arts)
	_check(legacy_obs.already_learned and not legacy_obs.spar_won, "legacy observe recognizes learned skill")
	var legacy_teach: Dictionary = Training.attempt_teach("ally_lu", legacy, martial_arts)
	_check(legacy_teach.ok and legacy_teach.already_learned and legacy_teach.state_delta.is_empty(), "legacy teach returns already_learned")
	var legacy_spar: Dictionary = Training.start_spar("ally_lu", legacy, npcs, martial_arts).session
	_check(not legacy_spar.first_win_eligible, "legacy spar does not re-enable first_win")
	for act: String in ["skill_koumen", "guard", "skill_koumen", "skill_boyu", "guard", "skill_boyu"]:
		if legacy_spar.finished:
			break
		legacy_spar = Training.step_spar(legacy_spar, act, martial_arts).session
	_check(legacy_spar.outcome == "win" and not legacy_spar.first_win and legacy_spar.state_delta.is_empty(), "legacy win grants no duplicate reward")
