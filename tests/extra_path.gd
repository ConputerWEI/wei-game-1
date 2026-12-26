extends SceneTree
## AA (T1-29) 补测跨战前、结案、家书的路线。主程补足场景过场、断言和自动回归。
## 覆盖路径：
##   战前只做 s02(透光纸) + s03(稳鞍并装备) -> 走双证词捷径进 whistle 战核对效果
##   -> 回读 auto_workshop 切 rope 战术核对回礼/装备不丢失
##   -> 结案(guarantor) -> 结案后折返 sides 补完最后一条 s01(recipe) 触发陶掌柜家书 letter
##   -> back 回 end -> 手动存/读档核对全部状态保留。
## 运行命令：
##   godot --headless --fixed-fps 60 --path game --script "$PWD/tests/extra_path.gd"
## 成功标记：EXTRA_PATH_PASS checks=<n>

var gs: Node
var battle: Node
var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, detail: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("EXTRA_PATH_FAIL ", detail)
	return ok


func _run() -> void:
	gs = root.get_node("GameState")
	var scratch: String = "user://aa29_extra_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if not _check(DirAccess.make_dir_absolute(scratch) == OK, "isolated save directory"):
		root.get_node("BattleAudio").finish(1)
		return
	var previous_dir: String = gs._save_dir
	gs._save_dir = scratch

	await _play_partial_then_post_end()

	if is_instance_valid(battle):
		battle.free()
	gs.reset_new_game()
	gs._save_dir = previous_dir
	for file_name: String in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(file_name))
	_check(DirAccess.remove_absolute(scratch) == OK, "temporary saves removed")

	if failures == 0:
		print("EXTRA_PATH_PASS checks=", checks)
	root.get_node("BattleAudio").finish(0 if failures == 0 else 1)


func _step(action: String, label: String = "") -> bool:
	var tag: String = label if not label.is_empty() else action
	return _check(gs.chapter_action(action), "action " + tag + " at " + str(gs.chapter.get("stage", "")))


func _spawn_workshop() -> bool:
	if is_instance_valid(battle):
		battle.free()
	battle = load("res://world/qixi_bamboo.tscn").instantiate()
	battle.chapter_battle = true
	root.add_child(battle)
	await process_frame
	await process_frame
	return _check(battle._in_battle and battle.chapter_battle, "workshop battle started")


func _play_partial_then_post_end() -> void:
	gs.reset_new_game()
	if not _check(gs.enter_posthouse("ledger"), "enter ledger posthouse"):
		return

	# 1) 进堂后先去完成 s02(拿透光纸) 与 s03(拿稳鞍并装备)，故意留空 s01
	for act: String in "enter sit hall sides s02 pole s02 umbrella paper sides s03 hoof lure horses saddle sides back".split(" "):
		if not _step(act):
			return
	_check(gs.chapter.s01 == "" and gs.chapter.s02 == "paper" and gs.chapter.s03 == "saddle", "two side quests completed before battle")
	_check("item_paper" in gs.inventory and "item_saddle" in gs.inventory, "battle rewards acquired")
	_check(gs.equip_gear("item_saddle") and gs.equipment.accessory == "item_saddle", "saddle equipped")

	# 2) 走双证词捷径 (child + kitchen -> shavings) 进 plan 并开 whistle 脱围战
	for act: String in "child hall kitchen hall shavings follow coffin plan whistle".split(" "):
		if not _step(act):
			return
	if not await _spawn_workshop():
		return
	var bearer: Dictionary = battle._get_unit("enemy_bearer")
	_check(int(bearer.max_posture) == 64, "item_paper reduces whistle leader max_posture 72->64 (got %d)" % int(bearer.max_posture))
	_check(bool(battle._saddle), "item_saddle active inside whistle workshop battle")

	# 3) 模拟重选战术：回读 auto_workshop，确认回礼与装备未丢失，再切换 rope 战术
	battle.free()
	battle = null
	if not _check(gs.load_slot("auto_workshop").ok, "reload auto_workshop checkpoint"):
		return
	_check(gs.chapter.stage == "plan" and gs.chapter.s01 == "" and gs.chapter.s02 == "paper" and gs.chapter.s03 == "saddle", "checkpoint keeps partial side quests")
	_check("item_paper" in gs.inventory and "item_saddle" in gs.inventory and gs.equipment.accessory == "item_saddle", "checkpoint keeps gear and rewards")

	if not _step("rope"):
		return
	if not await _spawn_workshop():
		return
	var rope_0: Dictionary = battle._get_unit("rope_0")
	var rope_1: Dictionary = battle._get_unit("rope_1")
	_check(not rope_0.is_empty() and not rope_1.is_empty() and bool(battle._saddle), "rope tactic spawns ropes with saddle active")

	# 4) 结算脱围战 -> 签字 guarantor -> 结案（仍未做 s01）
	battle.free()
	battle = null
	for act: String in "won guarantor board trace finish".split(" "):
		if not _step(act):
			return
	_check(gs.chapter.finished and gs.chapter.stage == "end" and gs.chapter.identity == "guarantor" and gs.chapter.tactic == "rope", "chapter finished with rope + guarantor")
	_check("skill_zheyan" in gs.learned_skills and "item_seal1" in gs.inventory and "item_seal2" in gs.inventory, "ending rewards present")
	_check(gs.chapter.s01 == "", "s01 still open after ending")

	# 5) 结案后折返 sides 补完最后一条 s01 -> 应触发陶掌柜家书 letter -> back 回到 end
	for act: String in "sides s01 compare chase recipe".split(" "):
		if not _step(act):
			return
	_check(gs.chapter.s01 == "recipe" and gs.chapter.finished, "post-ending s01 settled without clearing finished")
	if not _step("sides", "open_letter_after_all_three"):
		return
	var letter_view: Dictionary = gs.chapter_view()
	_check(str(letter_view.get("title", "")) == "三汊驿家书", "completing third side post-ending reveals Tao's letter (got %s)" % str(letter_view.get("title", "")))
	if not _step("back", "return_end_from_letter"):
		return
	_check(gs.chapter.stage == "end" and gs.chapter.finished, "back from letter returns to end stage")

	# 6) 手动存档并回读核对全部跨阶段状态
	if not _check(gs.save_slot("slot_1").ok, "save post-letter ending"):
		return
	var expected_chapter: Dictionary = gs.chapter.duplicate(true)
	var expected_inv: Array = gs.inventory.duplicate()
	gs.reset_new_game()
	if not _check(gs.load_slot("slot_1").ok, "reload post-letter ending"):
		return
	_check(gs.chapter == expected_chapter and gs.inventory == expected_inv and gs.equipment.accessory == "item_saddle", "reload preserves ending, seals, all three side quests and saddle")
	_check("skill_zheyan" in gs.learned_skills and int(gs.hero_sheet().move) == 4, "reload preserves lightness move bonus")
