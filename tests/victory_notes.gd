extends SceneTree
## godot --headless --fixed-fps 60 --path game --script "$PWD/tests/victory_notes.gd"

const Notes := preload("res://systems/victory_notes.gd")
const BOYU := "skill_boyu"
const KOUMEN := "skill_koumen"
const GUIFAN := "skill_guifan"
const PLAN := "enter sit hall tables hall child hall kitchen hall guess egret follow coffin plan"
var gs: Node
var checks := 0
var failures := 0
var scratch: String


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("VICTORY_NOTES_FAIL ", reason)
	return ok


func _run() -> void:
	gs = root.get_node("GameState")
	scratch = "user://notes_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if not _check(DirAccess.make_dir_absolute(scratch) == OK, "isolated directory"):
		root.get_node("BattleAudio").finish(1)
		return
	var previous: String = gs._save_dir
	gs._save_dir = scratch
	_rules()
	_early_road()
	if _manual_ferry():
		await _workshop()
		_late_road()
	gs.reset_new_game()
	_check(gs.study_count(KOUMEN) == 0 and gs.last_study().is_empty(), "reset clears history")
	_check(gs.enter_posthouse("rescue") and gs.serialize_state().victory_notes == {"ferry": {}}
		and gs.study_rank(GUIFAN) == 1, "chapter selection never invents a hit")
	gs.reset_new_game()
	gs._save_dir = previous
	for file: String in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(file))
	_check(DirAccess.remove_absolute(scratch) == OK, "remove isolated directory")
	if failures == 0:
		print("VICTORY_NOTES_PASS checks=", checks)
	root.get_node("BattleAudio").finish(0 if failures == 0 else 1)


func _rules() -> void:
	var arts: Dictionary = root.get_node("DataLoader").martial_arts
	var slots := [BOYU, KOUMEN]
	var learned := [BOYU, KOUMEN, GUIFAN]
	var notes := Notes.new()
	var hit := {"damage": 1, "posture_loss": 0}
	notes.record("ally", "enemy_hook", BOYU, hit)
	notes.record("mc_shen", "rope_0", BOYU, hit)
	notes.record("mc_shen", "enemy_hook", BOYU, {"damage": 0, "posture_loss": 0})
	notes.record("mc_shen", "enemy_hook", "skill_hengjianglan", hit)
	notes.record("mc_shen", "enemy_hook", GUIFAN, hit)
	var empty := notes.settle({}, "ferry", slots, learned, arts)
	_check(empty == {"ferry": {}}, "no ally, rope, zero, passive or benched credit")
	_check(notes.settle({}, "workshop", slots, learned, arts).is_empty(), "ferry must come first")
	for i in 3:
		notes.record("mc_shen", "enemy_bearer", BOYU, hit)
		notes.record("mc_shen", "enemy_bearer", KOUMEN, {"damage": 0, "posture_loss": 5})
	_check(notes.settle(empty, "ferry", slots, learned, arts) == empty, "empty win is final")
	var full := notes.settle(empty, "workshop", slots, learned, arts)
	_check(full.workshop == {BOYU: 2, KOUMEN: 2} and not empty.has("workshop"), "two per slot, no mutation")
	_check(notes.settle(full, "workshop", slots, learned, arts) == full, "workshop cannot pay twice")
	_check(not Notes.valid(full, "reported", {}, learned), "cannot claim early workshop")
	_check(not Notes.valid(full, "reported", {"tactic": "rope", "stage": "sign"}, [BOYU]), "must know the art")


func _spawn(workshop: bool) -> Node:
	var battle: Node = load("res://world/qixi_bamboo.tscn").instantiate()
	battle.chapter_battle = workshop
	root.add_child(battle)
	return battle


func _wait_turn(b: Node) -> void:
	b._finish_active_turn(b._get_unit(b._clock.active_unit_id))


func _manual_ferry() -> bool:
	gs.reset_new_game()
	_check(gs.study_rank(BOYU) == 1 and gs.study_rank(KOUMEN) == 1 and gs.study_rank(GUIFAN) == 0
		and gs.study_rank("skill_tingchaojue") == 0 and not gs.equip_art(0, GUIFAN), "initial lessons")
	for event: String in ["e01_letter_pickup","e02_inn_delivery","e04_ambush_jade","q_spear_collect","q_spear_turnin"]:
		_check(gs.submit_scene_event(event).ok, event)
	var spar: Dictionary = gs.begin_training("ally_lu")
	_check(spar.ok and gs.play_training_move(spar.session, KOUMEN).ok and gs.study_count(KOUMEN) == 0, "sparring excluded")
	_check(gs.study_rank(GUIFAN) == 1 and gs.equip_art(0, GUIFAN), "Chen lesson")
	gs.current_map = "qixi_bamboo"
	if not _check(gs.choose_ferry_route("ledger").ok, "ferry autosave"):
		return false
	var b := _spawn(false)
	_check(not gs.equip_art(1, BOYU), "loadout locked")
	for attempt in 2:
		var captain: Dictionary = b._get_unit("enemy_bearer")
		var hero: Dictionary = b._get_unit("mc_shen")
		b._execute_skill_on(hero, captain, "guifan")
		b._on_grid_cell_clicked(Vector2i(7,4))
		_wait_turn(b)
		_wait_turn(b)
		b._on_grid_cell_clicked(Vector2i(8,4))
		b._execute_skill_on(hero, captain, "boyu")
		b._skill_buttons.guifan.pressed.emit()
		for repeat in 3:
			b._preview_cell(captain.cell)
		_check(captain.posture == 60 and b._clock.active_unit_id == "mc_shen", "range, slot and preview")
		b._on_grid_cell_clicked(captain.cell)
		_check(captain.posture == 36 and gs.study_count(GUIFAN) == 0, "one hit remains provisional")
		if attempt == 0:
			for turn in 8:
				if b._battle_over:
					break
				_wait_turn(b)
			_check(b._battle_over and gs.quest_stage == "ferry_chosen" and gs.study_count(GUIFAN) == 0, "timeout discarded")
			b._btn_retry.pressed.emit()
		else:
			for turn in 2:
				_wait_turn(b)
				b._skill_buttons.koumen.pressed.emit()
				b._on_grid_cell_clicked(captain.cell)
	b.free()
	if not _check(gs.quest_stage == "battle_won" and gs.last_study() == {GUIFAN: 1, KOUMEN: 2}, "winning blow and retry"):
		return false
	gs.complete_ferry_battle("ledger", true)
	_check(gs.study_rank(GUIFAN) == 2 and gs.study_rank(KOUMEN) == 3 and gs.study_rank(BOYU) == 1, "rank by skill")
	_check(gs.request_turn_in().ok and gs.equip_art(0, BOYU) and gs.save_slot("won").ok, "swap after win")
	_check(gs.load_slot("auto_pre_ferry").ok and gs.study_count(GUIFAN) == 0, "rollback all hits")
	for repeat in 2:
		_check(gs.load_slot("won").ok and gs.study_count(GUIFAN) == 1 and GUIFAN not in gs.equipped_arts,
			"benched art survives repeated loads")
	return true


func _workshop() -> void:
	if not _check(gs.enter_posthouse(), "chapter from real ferry"):
		return
	for action: String in PLAN.split(" "):
		if not _check(gs.chapter_action(action), action):
			return
	for tactic: String in ["whistle", "rope"]:
		if tactic == "rope":
			_check(gs.load_slot("auto_workshop").ok and gs.study_count(KOUMEN) == 2, "rollback workshop only")
		if not _check(gs.chapter_action(tactic), tactic):
			return
		var b := _spawn(true)
		b._btn_auto.pressed.emit()
		for frame in 1200:
			if b._battle_over and b._end_modal.is_visible_in_tree():
				break
			await process_frame
		if not _check(b._btn_return_town.is_visible_in_tree() and gs.chapter.stage == "battle"
				and gs.study_count(KOUMEN) == 2, "auto victory waits for return " + tactic):
			b.free()
			return
		b._btn_return_town.pressed.emit()
		b.free()
		_check(gs.chapter.stage == "sign" and not gs.chapter_action("won"), "only one return")
		if tactic == "whistle":
			var count: int = gs.study_count(KOUMEN)
			_check(count > 2 and count <= 4 and gs.study_rank(KOUMEN) == 3 and gs.last_study() == {KOUMEN: count-2},
				"autoplay earns actual Koumen contacts with capped rank")
			_snapshots(count)
		else:
			_check(gs.last_study().is_empty() and gs.study_count(KOUMEN) == 2
				and gs.serialize_state().victory_notes.has("workshop"), "cutting ropes alone seals empty win")


func _write(data: Dictionary) -> void:
	var file := FileAccess.open(scratch.path_join("fixture.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()


func _early_road() -> void:
	gs.reset_new_game()
	gs.current_map = "world_map_mini"
	var changes: Array[Dictionary] = []
	var on_change := func() -> void: changes.append(gs.road_memories.duplicate())
	var bus := root.get_node("EventBus")
	bus.state_changed.connect(on_change)
	_check(not gs.remember_road("wick", "kept") and not gs.remember_road("bell", "quiet")
		and not gs.remember_road("unknown", "kept") and not gs.remember_road("reed", "rung"), "encounter gates")
	_check(gs.remember_road("reed", "kept") and not gs.remember_road("reed", "kept"), "first visit only")
	bus.state_changed.disconnect(on_change)
	_check(changes == [{"reed": "kept"}] and DirAccess.get_files_at(scratch).is_empty(), "one notification, no disk write")
	var early: Dictionary = gs.serialize_state()
	for bad: Variant in [null, [], {"unknown": "kept"}, {"reed": 1}, {"reed": "lost"}, {"wick": "kept"}, {"bell": "quiet"}]:
		early.road_memories = bad
		_write(early)
		_check(not gs.load_slot("fixture").ok and gs.road_memories == {"reed": "kept"}, "reject bad encounter " + str(bad))
	early.erase("road_memories")
	_write(early)
	_check(gs.load_slot("fixture").ok and gs.road_memories.is_empty(), "older v4 has no visits")


func _late_road() -> void:
	if not _check(gs.chapter.get("stage") == "sign" and gs.road_memories.is_empty(), "new journey clears visits"):
		return
	_check(gs.remember_road("wick", "kept") and not gs.remember_road("bell", "rung"), "wick independent of reed")
	for action: String in ["hidden", "board", "trace", "finish"]:
		if not _check(gs.chapter_action(action), action):
			return
	gs.current_map = "world_map_mini"
	_check(gs.save_slot("before_bell").ok and not gs.remember_road("bell", "kept"), "bell has two choices")
	_check(gs.remember_road("bell", "quiet") and not gs.remember_road("bell", "rung")
		and gs.road_memories.bell == "quiet" and gs.save_slot("quiet").ok, "cannot rewrite bell")
	_check(gs.load_slot("before_bell").ok and gs.remember_road("bell", "rung") and gs.remember_road("reed", "kept")
		and gs.save_slot("rung").ok, "rolled back before decision")
	_check(gs.load_slot("quiet").ok and gs.road_memories == {"wick": "kept", "bell": "quiet"}, "independent slots")
	_check(gs.load_slot("rung").ok and gs.road_memories == {"reed": "kept", "wick": "kept", "bell": "rung"}
		and gs.current_map == "world_map_mini", "all three memories retained")


func _snapshots(count: int) -> void:
	_check(gs.save_slot("sign").ok, "save both wins")
	var data: Dictionary = gs.serialize_state()
	for bad: Variant in [null, {}, {"workshop": {}}, {"ferry": {}, "unknown": {}},
			{"ferry": {}, "workshop": {BOYU: 1, GUIFAN: 1, KOUMEN: 1}},
			{"ferry": {}, "workshop": {"skill_tingchaojue": 1}}]:
		data.victory_notes = bad
		_write(data)
		_check(not gs.load_slot("fixture").ok and gs.study_count(KOUMEN) == count, "reject bad history or skills")
	for n: Variant in [0, -1, 1.5, 3, true, "2"]:
		data.victory_notes = {"ferry": {KOUMEN: n}, "workshop": {}}
		_write(data)
		_check(not gs.load_slot("fixture").ok and gs.study_count(KOUMEN) == count, "reject bad count " + str(n))
	data.schema_version = 3
	data.erase("victory_notes")
	data.erase("road_memories")
	_write(data)
	_check(gs.load_slot("fixture").ok and gs.study_rank(KOUMEN) == 1 and gs.road_memories.is_empty()
		and gs.serialize_state().victory_notes == {"ferry": {}, "workshop": {}}, "v3 seals history without credit")
	_check(gs.load_slot("sign").ok and gs.study_count(KOUMEN) == count and gs.study_count(GUIFAN) == 1, "both wins restored")
