extends SceneTree

const Loadout := preload("res://systems/martial_loadout.gd")
const Combat := preload("res://combat/combat_math.gd")
const INITIAL := ["skill_boyu", "skill_koumen", "skill_tingchaojue"]
const RETURN := "skill_guifan"
var checks := 0
var failures := 0


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", message)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://generated/data/martial_arts.json"))
	if not data is Dictionary:
		printerr("Missing martial arts table")
		quit(1)
		return
	_test(data)
	_test_panel()
	if failures == 0:
		print("MARTIAL_LOADOUT_PASS checks=%d" % checks)
	quit(0 if failures == 0 else 1)


func _test(arts: Dictionary) -> void:
	var slots := Loadout.default_slots()
	var original := arts.duplicate(true)
	_check(slots == ["skill_boyu", "skill_koumen"] and Loadout.is_valid(slots, INITIAL, arts), "initial slots")
	var locked := Loadout.equip(slots, 0, RETURN, INITIAL, arts)
	_check(not locked.ok and locked.error_code == "NOT_LEARNED" and locked.slots == slots, "before E04")
	var rows := Loadout.catalog(INITIAL, slots, arts)
	_check(rows.size() == 6, "only hero moves, lessons and internal skill")
	if rows.size() != 6:
		return
	_check(rows[0].slot == 0 and rows[0].range == 1 and rows[0].push == 1, "Boyu push")
	_check(rows[1].slot == 1 and rows[1].posture == 30, "Koumen posture")
	_check(rows[2].id == RETURN and not rows[2].learned and not rows[2].equippable and
		rows[2].source == "陈伯 · 驿站托付", "Chen teaches Guifan")
	_check(rows[3].mode == "attack" and not rows[3].learned and "归还旧枪" in rows[3].source and
		"40" in rows[3].source and rows[3].range == 2, "Lu lesson and extended attack")
	_check(rows[4].mode == "heal" and not rows[4].learned and "60" in rows[4].source and
		rows[4].range == 3 and rows[4].heal == 25, "Su lesson and separate heal")
	_check(rows[5].mode == "internal" and rows[5].learned and rows[5].action_cost == 0, "internal")
	rows[0].damage = -999
	_check(arts == original, "read-only table")

	var learned := INITIAL + [RETURN, "skill_xudengzhen", "skill_hengjianglan"]
	var loadout := Loadout.equip(slots, 0, RETURN, learned, arts)
	_check(loadout.ok and loadout.slots == [RETURN, "skill_koumen"], "replace first slot")
	_check(Loadout.can_use(RETURN, loadout.slots, learned, arts), "new slot can attack")
	_check(not Loadout.can_use("skill_boyu", loadout.slots, learned, arts), "unequipped attack blocked")
	_check(not Loadout.can_use(RETURN, loadout.slots, INITIAL, arts), "forged save cannot teach")
	var swap := Loadout.equip(loadout.slots, 1, RETURN, learned, arts)
	_check(swap.ok and swap.slots == ["skill_koumen", RETURN], "move to other slot swaps")
	_check(Loadout.equip(swap.slots, 1, RETURN, learned, arts).slots == swap.slots, "same slot idempotent")
	_check(slots == Loadout.default_slots() and loadout.slots[0] == RETURN, "input arrays intact")
	for row: Dictionary in Loadout.catalog(learned, swap.slots, arts):
		_check(row.learned and row.slot == swap.slots.find(row.id), "assigned index " + row.id)
		_check(row.equippable == (row.mode == "slot"), "separate command " + row.id)
		_check(row.action_cost == int(row.mode != "internal"), "action consumption " + row.id)

	for id: String in ["attack", "skill_hengjianglan", "skill_xudengzhen", "skill_tingchaojue",
			"skill_jieliu", "skill_fenxi", "assist_guojiang", "assist_yinzhen", "unknown"]:
		var forged := learned + [id]
		_check(not Loadout.equip(slots, 1, id, forged, arts).ok, "cannot slot " + id)
		_check(not Loadout.can_use(id, [id, "skill_koumen"], forged, arts), "cannot inject " + id)
	for bad: Array in [[], [RETURN], [RETURN, RETURN], [null, RETURN], [42, RETURN], learned]:
		_check(not Loadout.is_valid(bad, learned, arts), "malformed loadout " + str(bad))
	for index: int in [-1, 2]:
		_check(not Loadout.equip(slots, index, RETURN, learned, arts).ok, "invalid slot")
	var broken := arts.duplicate(true)
	for bad: Variant in [null, {}, arts.skill_boyu, 42]:
		broken[RETURN] = bad
		_check(not Loadout.equip(slots, 0, RETURN, learned, broken).ok, "missing or mismatched skill")
	for bad: Variant in [0, 1.5, 2, "1", true]:
		broken[RETURN] = arts[RETURN].duplicate()
		broken[RETURN].range = bad
		_check(not Loadout.is_valid(swap.slots, learned, broken), "invalid range " + str(bad))

	# 真实战棋公式只给侧击和背击一次方位加成，归帆不额外叠乘。
	var target := {"cell": Vector2i(9, 4), "facing": Vector2i.LEFT, "hp": 140, "posture": 60}
	var expected := {Vector2i(8, 4): 34, Vector2i(9, 5): 39, Vector2i(10, 4): 44}
	for cell: Vector2i in expected:
		var hit := Combat.strike({"cell": cell}, target, arts[swap.slots[1]])
		_check(hit.damage == expected[cell] and hit.posture_loss == 24, "Guifan " + hit.angle)
	_check(arts == original, "combat did not mutate table")


func _test_panel() -> void:
	# 只在内存中完成驿站和两条支线，不选船、不写渡前档。
	var gs := root.get_node("GameState")
	var db := root.get_node("DataLoader")
	gs.reset_new_game()
	var panel: Node = load("res://world/hero_panel.gd").new()
	root.add_child(panel)
	_check(not panel.visible, "hidden on launch")
	panel.open()
	_check(panel.visible and panel._summary.hp.text == "120", "opening sheet")
	_check(panel._gear_buttons.item_huilan.disabled, "cannot wear missing gear")
	panel._tabs[2].pressed.emit()
	_check(panel._invite_buttons.ally_lu.disabled and panel._invite_buttons.ally_su.disabled, "affection gate")
	panel._close_button.pressed.emit()
	_check(not panel.visible, "close sheet")
	_check(not gs.equip_art(0, RETURN), "locked before Chen")
	for event: String in ["e01_letter_pickup", "e02_inn_delivery", "e04_ambush_jade", "e04_ambush_jade",
			"q_spear_collect", "q_spear_turnin", "q_herb_ask", "q_herb_collect", "q_herb_turnin", "mark_met_su"]:
		_check(gs.submit_scene_event(event).ok, event)
	_check(gs.learned_skills.count(RETURN) == 1 and gs.equip_art(0, RETURN), "learn once at E04")
	panel.open()
	_check(gs.hero_sheet().xp == 40 and panel._summary.hp.text == "125", "level two")
	panel._gear_buttons.item_huilan.pressed.emit()
	panel._gear_buttons.item_cuff.pressed.emit()
	_check(panel._summary.posture.text == "33" and panel._summary.hp.text == "137", "derived stats refresh")
	panel._gear_buttons.item_cuff.pressed.emit()
	_check(gs.equipment.armor == "" and panel._summary.hp.text == "125", "take off cuff")
	panel._tabs[2].pressed.emit()
	panel._invite_buttons.ally_lu.pressed.emit()
	panel._invite_buttons.ally_su.pressed.emit()
	_check(gs.deployed_ally() == "ally_su" and panel._deploy_buttons.ally_su.disabled, "last invited fights")
	panel._deploy_buttons.ally_lu.pressed.emit()
	_check(gs.deployed_ally() == "ally_lu" and panel._deploy_buttons.ally_lu.disabled, "switch companion")
	for id: String in db.items:
		if id not in gs.inventory:
			gs.inventory.append(id)
	panel._tabs[0].pressed.emit()
	panel._gear_buttons.item_token.pressed.emit()
	panel._gear_buttons.item_saddle.pressed.emit()
	_check(gs.equipment.accessory == "item_saddle" and panel._summary.posture.text == "33", "accessory replaces")
	panel._tabs[1].pressed.emit()
	_check(panel._quest_labels.size() == 3 and panel._next_button.visible, "quest hints and pagination")
	var total: int = panel._bag_labels.size()
	panel._next_button.pressed.emit()
	total += panel._bag_labels.size()
	_check(total == gs.hero_sheet().bag.size() and panel._next_button.disabled, "every bag item shown once")
	panel._prev_button.pressed.emit()
	_check(panel._index == 0, "previous page")
	gs.quest_stage = "ferry_chosen"
	panel.open()
	_check(panel._gear_buttons.item_huilan.disabled and not gs.equip_art(1, "skill_boyu"), "combat gear lock")
	panel._tabs[2].pressed.emit()
	_check(panel._deploy_buttons.ally_su.disabled, "combat companion lock")
	panel.close()
	panel.free()
