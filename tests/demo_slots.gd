extends SceneTree
## 只在 tools/test_godot.py 创建的空白临时工程内运行。
const FIXTURE := "user://demo_test_010/slot_2.json"
var failures := 0


func _initialize() -> void:
	call_deferred("_check")


func _check() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("wei_test_") or "--demo-test" not in OS.get_cmdline_user_args():
		quit(1)
		return
	var state := root.get_node("GameState")
	state.reset_new_game()
	for slot: String in ["slot_1", "auto_pre_ferry"]:
		if not state.save_slot(slot).ok or not FileAccess.file_exists("user://demo_test_010/%s.json" % slot) or FileAccess.file_exists("user://saves/%s.json" % slot):
			quit(1)
			return
		state.reset_new_game()
		if not state.list_save_summary(slot).begins_with("沈清尘") or not state.load_slot(slot).ok or state.player_name != "沈清尘":
			quit(1)
			return
	_check_v2(state)
	if not failures:
		print("DEMO_SLOTS_PASS")
	quit(1 if failures else 0)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL demo slots: ", what)


func _write_fixture(snapshot: Dictionary) -> void:
	var file := FileAccess.open(FIXTURE, FileAccess.WRITE)
	if file == null:
		_expect(false, "cannot create isolated fixture")
		return
	file.store_string(JSON.stringify(snapshot))
	file.close()


func _check_v2(state: Node) -> void:
	# 旧档仍有自定义姓名，没有装配和章节字段。用真实剧情标志构造过驿站的旧档。
	state.reset_new_game()
	for event: String in ["e01_letter_pickup", "e02_inn_delivery", "e03_umbrella_clue",
			"e04_ambush_jade", "q_spear_collect", "q_spear_turnin", "q_herb_ask",
			"q_herb_collect", "q_herb_turnin"]:
		state.submit_scene_event(event)
	var old: Dictionary = state.serialize_state()
	old.schema_version = 2
	old.player_name = "江上客"
	for field: String in ["chapter", "equipment", "equipped_arts"]:
		old.erase(field)
	old.learned_skills.erase("skill_guifan")
	old.inventory.erase("item_huilan")
	# 另一件奖励已在包里，读档时既应补缺件，也不能重发已有奖励。
	_write_fixture(old)
	state.reset_new_game()
	_expect(state.load_slot("slot_2").ok, "load v2")
	_expect(state.player_name == "沈清尘" and state.list_save_summary("slot_2").begins_with("沈清尘"), "canonical hero name")
	_expect(state.flags.umbrella_clue and state.quest_stage == "ambush_done", "keep clue and progress")
	_expect(state.equipped_arts == ["skill_boyu", "skill_koumen"] and state.chapter.is_empty(), "default slots")
	_expect(state.equipment == {"weapon": "", "armor": "", "accessory": ""}, "gear starts in bag")
	_expect(state.equip_gear("item_huilan") and state.equip_gear("item_cuff"), "equip migrated rewards")
	_expect(state.equip_art(0, "skill_guifan"), "equip migrated art")
	var bonuses: Dictionary = state.combat_bonuses()
	_expect(state.save_slot("slot_2").ok, "save migrated state")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	_expect(saved.schema_version == state.SAVE_SCHEMA_VERSION and saved.player_name == "沈清尘", "persist upgraded name and version")
	for attempt: int in range(2):
		state.reset_new_game()
		_expect(state.load_slot("slot_2").ok, "reload %d" % attempt)
		for id: String in ["item_huilan", "item_cuff"]:
			_expect(state.inventory.count(id) == 1 and state.equipment.values().count(id) == 1, "unique equipment " + id)
		_expect(state.learned_skills.count("skill_guifan") == 1 and state.equipped_arts[0] == "skill_guifan", "unique art")
		_expect(state.combat_bonuses() == bonuses, "no stacking on load")
	# 错槽穿戴同一件装备、损坏的旧名均须拒读，不能影响当前局。
	saved.equipment.armor = saved.equipment.weapon
	old.player_name = "  "
	for invalid: Dictionary in [saved, old]:
		_write_fixture(invalid)
		_expect(state.load_slot("slot_2").error_code == "SAVE_CORRUPTED", "reject malformed snapshot")
		_expect(state.equipment.armor == "item_cuff" and state.combat_bonuses() == bonuses, "keep live gear")
