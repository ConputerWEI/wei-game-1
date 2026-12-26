extends SceneTree
## 独立演武规则与授招结算。读取正式招式表，另建内存中的 GameState，不调用存读档。
const Training := preload("res://systems/companion_training.gd")
const LU := "ally_lu"
const SU := "ally_su"
const ROUTES := {LU: "342342", SU: "234332"}
const SKILLS := {LU: "skill_hengjianglan", SU: "skill_xudengzhen"}
const GATES := {LU: 40, SU: 60}
const KEYS := ["attack", "skill_boyu", "skill_koumen", "guard", "yield"]
const HERO_HP := {LU: [79, 66, 66, 45, 32, 32], SU: [78, 78, 66, 66, 66, 66]}
const MENTOR_HP := {LU: [71, 71, 46, 31, 31, 6], SU: [61, 47, 47, 31, 17, 0]}

var checks := 0
var failures := 0
var wins := 0
var arts: Dictionary
var npcs: Dictionary


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var db := root.get_node("DataLoader")
	arts = db.martial_arts
	npcs = db.npcs
	if not _check(arts.has_all(["skill_koumen", "skill_boyu", SKILLS[LU], SKILLS[SU]]) and npcs.has_all([LU, SU]), "tables"):
		quit(1)
		return
	var original := arts.duplicate(true)
	for id: String in [LU, SU]:
		_gates(id)
		_paths(id)
		_legacy(id)
		_rewards(id)
	_mixups()
	_check(arts == original, "training must not write equipment bonuses into the skill table")
	_check(wins == 96, "two mentors x twelve posture bonuses x four hp bonuses")
	if failures == 0:
		print("MENTOR_PATHS_PASS checks=", checks, " routes=", wins)
	else:
		printerr("MENTOR_PATHS_FAIL failures=", failures)
	quit(0 if failures == 0 else 1)


func _check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures += 1
		if failures <= 15:
			printerr("MENTOR_PATHS_FAIL ", label)
	return value


func _state() -> Dictionary:
	return {"player_name": "沈清尘", "quest_stage": "reported", "flags": {"q_spear_done": true},
		"affection": {"ally_lu": 40, "ally_su": 60, "ally_lu_met": true, "ally_su_met": true},
		"learned_skills": ["skill_boyu", "skill_koumen", "skill_guifan", "skill_tingchaojue"],
		"equipped_arts": ["skill_boyu", "skill_guifan"]}


func _gates(id: String) -> void:
	var state := _state()
	state.quest_stage = "start"
	state.affection[id + "_met"] = false
	_check(Training.can_spar(id, state).error_code == "COMPANION_NOT_MET", id + " not met")
	state.quest_stage = "ferry_chosen"
	_check(Training.start_spar(id, state).error_code == "BATTLE_ACTIVE"
		and Training.attempt_teach(id, state).error_code == "BATTLE_ACTIVE", id + " battle lock")
	state = _state()
	state.flags.q_spear_done = false
	if id == LU:
		_check(Training.can_spar(id, state).error_code == "SPEAR_NOT_RETURNED"
			and Training.can_teach(id, state).error_code == "SPEAR_NOT_RETURNED", "return spear first")
		state.flags.q_spear_done = true
	state.affection[id] = int(GATES[id]) - 1
	_check(Training.can_spar(id, state).ok and Training.can_teach(id, state).error_code == "AFFECTION_TOO_LOW",
		id + " low affection permits spar only")
	state.affection[id] = GATES[id]
	_check(Training.can_teach(id, state).error_code == "SPAR_WIN_REQUIRED", id + " affection alone")
	state.flags["spar_won_" + id] = true
	state.affection[id] = int(GATES[id]) - 1
	_check(not Training.attempt_teach(id, state).ok, id + " win does not replace affection")
	state.affection[id] = GATES[id]
	var lesson := Training.attempt_teach(id, state, arts)
	_check(lesson.ok and not lesson.already_learned and lesson.skill_id == SKILLS[id], id + " exact threshold")
	_check(lesson.state_delta == {"learn_skill": SKILLS[id], "flags": {"taught_" + id + "_" + SKILLS[id]: true}},
		id + " only the teacher's own lesson")
	_check(Training.can_teach(SU if id == LU else LU, state).ok == false, id + " no shared win")


func _play(id: String, state: Dictionary, keys: String, trace: bool = false) -> Dictionary:
	var start := Training.start_spar(id, state, npcs, arts)
	if not _check(start.ok and start.session.available_actions == KEYS, id + " ordered training actions"):
		return {}
	var s: Dictionary = start.session
	for i: int in keys.length():
		if s.finished:
			break
		var action: String = KEYS[int(keys.substr(i, 1)) - 1]
		var before := s.duplicate(true)
		var preview := Training.preview_strike(s, action, arts)
		var result := Training.step_spar(s, action, arts)
		if not _check(result.ok and s == before, id + " immutable input " + keys):
			return {}
		s = result.session
		if action not in ["guard", "yield"]:
			_check(s.opponent.hp == preview.hp + preview.heal, id + " preview hp " + keys)
			if not preview.breaks or preview.hp == 0:
				_check(s.opponent.posture == preview.posture, id + " preview posture " + keys)
		if trace:
			_check(s.player.hp == HERO_HP[id][i] and s.opponent.hp == MENTOR_HP[id][i],
				"%s round %d hp" % [id, i + 1])
			if id == LU and i in [1, 4]:
				_check(s.opponent.exposed == "back", "heavy guard opens back")
			if id == SU and i == 2:
				_check(s.opponent.exposed == "flank", "needle guard opens flank")
	return s


func _paths(id: String) -> void:
	var state := _state()
	var fresh := Training.start_spar(id, state, npcs, arts)
	var invalid := Training.step_spar(fresh.session, "skill_guifan", arts)
	_check(not invalid.ok and invalid.error_code == "INVALID_ACTION" and invalid.session == fresh.session, "training palette")
	for bonus: int in range(12):
		for hp: int in [0, 5, 17, 40]:
			state.bonuses = {"hp": hp, "posture": bonus}
			var old := state.duplicate(true)
			var s := _play(id, state, ROUTES[id], bonus == 0 and hp == 0)
			if not _check(s.get("outcome") == "win" and s.finished and s.round <= 6,
					"%s hp+%d posture+%d" % [id, hp, bonus]):
				continue
			wins += 1
			_check(s.player.max_hp == 100 + hp and s.player.posture_bonus == bonus, "bonuses applied once")
			_check(old == state and s.first_win and s.affection_delta == 0
				and s.state_delta == {"flags": {"spar_won_" + id: true}}, "only win flag before lesson")
			_check(Training.step_spar(s, "attack", arts).error_code == "SESSION_FINISHED", "closed exchange")
	state = _state()
	for keys: String in ["5", "111111", "444444"]:
		var loss := _play(id, state, keys)
		_check(loss.outcome == "loss" and loss.can_retry and not loss.first_win
			and loss.state_delta.is_empty() and loss.affection_delta == 0, id + " safe retry " + keys)
	if id == SU:
		var healed := _play(id, state, "21")
		_check(healed.opponent.hp == 69 and healed.player.hp == 59, "uninterrupted second round heals then attacks")
		var denied := _play(id, state, "23")
		_check(denied.opponent.hp == 47 and denied.player.hp == 78, "break cancels heal and wrist strike")


func _legacy(id: String) -> void:
	var state := _state()
	state.flags.erase("q_spear_done")
	state.affection[id] = 0
	state.learned_skills.append(SKILLS[id])
	var before := state.duplicate(true)
	var info := Training.observe(id, state, npcs, arts)
	var known := Training.attempt_teach(id, state, arts)
	_check(info.already_learned and not info.spar_won and not info.taught_flag, id + " learned-only legacy")
	_check(known.ok and known.already_learned and known.state_delta.is_empty() and state == before, "no legacy re-grant")
	state.flags.q_spear_done = true
	var rematch := _play(id, state, ROUTES[id])
	_check(rematch.outcome == "win" and not rematch.first_win_eligible and not rematch.first_win
		and rematch.state_delta.is_empty(), id + " no invented training history")

	var victory := _state()
	victory.flags["spar_won_" + id] = true
	_check(not Training.start_spar(id, victory).session.first_win_eligible
		and Training.attempt_teach(id, victory, arts).state_delta.learn_skill == SKILLS[id],
		id + " won before saving, may still request lesson")


func _snapshot(gs: Node) -> Dictionary:
	var snapshot: Dictionary = gs.serialize_state()
	snapshot.erase("saved_at")
	return snapshot


func _rounds(gs: Node, id: String, keys: String) -> Dictionary:
	var started: Dictionary = gs.begin_training(id)
	if not _check(started.ok, id + " begin in town"):
		return {}
	var session: Dictionary = started.session
	for i: int in keys.length():
		if session.finished:
			break
		var action: String = KEYS[int(keys.substr(i, 1)) - 1]
		var old := session.duplicate(true)
		var step: Dictionary = gs.play_training_move(session, action)
		if not _check(step.ok, id + " live action"):
			return {}
		session = step.session
		if session.finished:
			# 同一手在退场与重试间重复回调，持久状态也只能结算一次。
			var settled := _snapshot(gs)
			gs.play_training_move(old, action)
			_check(_snapshot(gs) == settled, id + " stale final input cannot pay twice")
	return session


func _rewards(id: String) -> void:
	var gs: Node = root.get_node("GameState").get_script().new()
	gs.reset_new_game()
	for event: String in ["e01_letter_pickup", "e02_inn_delivery", "e04_ambush_jade"]:
		gs.submit_scene_event(event)
	if id == LU:
		gs.submit_scene_event("q_spear_collect")
		_check(not gs.begin_training(LU).ok and not gs.give_gift(LU, "item_spear_tassel").ok, "delivery gate")
		gs.submit_scene_event("q_spear_turnin")
		_check(gs.affection[LU] == 80 and SKILLS[LU] not in gs.learned_skills, "returning spear gives trust only")
	else:
		# 跳过选船时的自动落盘，按截账线走实际结案与交差逻辑。
		gs.submit_scene_event("mark_met_su")
		_check(not gs.begin_training(SU).ok, "no practice before ferry")
		gs.ferry_choice = "ledger"
		gs.quest_stage = "ferry_chosen"
		gs.complete_ferry_battle("ledger", true)
		_check(not gs.begin_training(SU).ok, "must report even after victory")
		gs.request_turn_in()
		_check(gs.affection[SU] == 40, "ledger grants no healer trust")
	gs.current_map = "world_map_mini"
	_check(not gs.begin_training(id).ok and not gs.request_lesson(id).ok, "no remote lesson")
	gs.current_map = "qixi_town"
	var before := _snapshot(gs)
	var yielded := _rounds(gs, id, "5")
	_check(yielded.outcome == "loss" and _snapshot(gs) == before, "yield leaves no trace")
	var won := _rounds(gs, id, ROUTES[id])
	before.flags["spar_won_" + id] = true
	_check(won.outcome == "win" and won.first_win and _snapshot(gs) == before, "first victory grants only one flag")
	if id == SU:
		_check(gs.request_lesson(SU).error_code == "AFFECTION_TOO_LOW", "win retained while raising affection")
		for event: String in ["q_herb_ask", "q_herb_collect", "q_herb_turnin"]:
			gs.submit_scene_event(event)
		_check(gs.affection[SU] == 80 and gs.flags.spar_won_ally_su, "turn in herbs without rematch")
	var gift := "item_spear_tassel" if id == LU else "item_needle_case"
	_check(gs.give_gift(id, gift).ok and gs.affection[id] == 90 and gift not in gs.inventory, "gift once")
	var gifted := _snapshot(gs)
	_check(not gs.give_gift(id, gift).ok and gifted == _snapshot(gs), "repeat gift refused")
	var lesson: Dictionary = gs.request_lesson(id)
	gifted.flags["taught_" + id + "_" + SKILLS[id]] = true
	gifted.learned_skills.append(SKILLS[id])
	gifted.inventory.append("item_wax_spear" if id==LU else "item_needle_set")
	_check(lesson.ok and not lesson.already_learned and gifted == _snapshot(gs), "teach and pass on a matching weapon")
	var again := _rounds(gs, id, ROUTES[id])
	var known: Dictionary = gs.request_lesson(id)
	_check(again.outcome == "win" and not again.first_win and known.already_learned and known.state_delta.is_empty(),
		"rematch and repeated lesson")
	_check(gs.learned_skills.count(SKILLS[id]) == 1 and _snapshot(gs) == gifted, "no repeated reward or study credit")
	gs.free()


# AA 提出的实战边界。第三手拨雨可断寒针，即使被看破也不改削架。
func _mixups() -> void:
	var state := _state()
	var su := _play(SU, state, "22")
	var old := su.duplicate(true)
	var third := Training.preview_strike(su, "skill_boyu", arts)
	_check(su.opponent.posture == 10 and su.expected == "skill_boyu" and su.missed, "healed, watching for rain")
	_check(third.read and third.damage == 6 and third.breaks and third.posture_loss == 10, "read still interrupts")
	_check(su == old and Training.preview_strike(su, "skill_guifan", arts).is_empty(), "probe has no side effects")
	var next: Dictionary = Training.step_spar(su, "skill_boyu", arts).session
	_check(next.player.hp == su.player.hp and next.opponent.hp == third.hp and next.opponent.posture == 40
		and next.was_read and not next.countered, "interrupted cold needle, not a heal")
	var guard := Training.preview_strike(su, "guard", arts)
	var changed: Dictionary = Training.step_spar(su, "guard", arts).session
	_check(guard.restore == 18 and changed.expected == "" and changed.sequence.is_empty()
		and changed.player.posture == su.player.posture + guard.restore - 12, "guard ends repetition")
	var lu := _play(LU, state, "33")
	var switch_hit := Training.preview_strike(lu, "attack", arts)
	_check(not switch_hit.read and switch_hit.changed and switch_hit.posture_loss == 21, "switch gains six")
	_check(_play(LU, state, "34").countered and _play(SU, state, "23").countered, "both real counters")
	_check(_play(LU, state, "11").missed and not lu.missed, "interrupted spear is not a mistake")
	_check(_play(LU, state, "1").tell == "spear" and _play(SU, state, "4").tell == "needle", "full hp still telegraphs")
	var plan := _play(SU, state, "2323")
	var same := Training.preview_strike(plan, "skill_boyu", arts)
	var other := Training.preview_strike(plan, "skill_koumen", arts)
	_check(plan.expected == "skill_boyu" and same.read and same.hp == 6 and same.heal == 24,
		"anticipated alternating plan gets a visible answer before apparent KO")
	_check(other.changed and other.hp == 0 and other.heal == 0, "switch wins before healing")
	_check(_play(SU, state, "232323").outcome == "loss" and _play(SU, state, "23233").outcome == "win",
		"one change of pace can reverse a duel")
	plan.opponent.hp = 5
	_check(Training.preview_strike(plan, "skill_boyu", arts).hp == 0, "reduce before capping damage")
	var empty := _state()
	empty.learned_skills.clear()
	var starter: Dictionary = Training.start_spar(SU, empty, npcs, arts).session
	for i in 2:
		starter = Training.step_spar(starter, "attack", arts).session
	_check(starter.expected == "", "no read when there is only one attack")
	var repeated_wins := 0
	var alternating_wins := 0
	for id: String in [LU, SU]:
		for bonus: int in range(12):
			for hp: int in [0, 5, 17, 40]:
				state.bonuses = {"hp": hp, "posture": bonus}
				for keys: String in ["111111","222222","333333","232323"]:
					var s := _play(id, state, keys)
					if s.outcome == "win":
						if keys == "232323":
							alternating_wins += 1
						else:
							repeated_wins += 1
	_check(repeated_wins < 96 and alternating_wins < 96, "one pattern no longer wins everywhere")
	print("MENTOR_MIXUPS same=", repeated_wins, "/288 alternating=", alternating_wins, "/96")
