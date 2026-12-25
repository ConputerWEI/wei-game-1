extends SceneTree

## Headless 冒烟测试（Slice 1a/1b 核心状态流与场景加载验证）。
## 运行方式：python tools/test_godot.py（仅运行于隔离的临时工程）

var _failures: Array[String] = []


func _init() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("wei_test_"):
		printerr("Use tools/test_godot.py to isolate saves.")
		quit(2)
		return
	call_deferred("_run_all")


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("ASSERT FAILED: " + msg)


func _run_all() -> void:
	# 1. 四大核心场景可正常加载
	for path: String in [
		"res://world/main.tscn",
		"res://world/qixi_town.tscn",
		"res://world/qixi_bamboo.tscn",
		"res://world/world_map_mini.tscn"
	]:
		var ps: PackedScene = load(path) as PackedScene
		_assert(ps != null, "场景加载失败: " + path)

	var gs: Node = root.get_node_or_null("GameState")
	var dl: Node = root.get_node_or_null("DataLoader")
	_assert(gs != null, "Autoload GameState 未注册")
	_assert(dl != null, "Autoload DataLoader 未注册")
	if gs == null or dl == null:
		_finish()
		return

	# 1.5 验证 DataLoader 实际使用 Codex 生成的 generated_json 正式数据
	var src: String = str(dl.get("data_source"))
	print("DATA_SOURCE=" + src)
	_assert(src == "generated_json", "DataLoader 未使用 generated_json，当前为: " + src)
	_assert((dl.get("martial_arts") as Dictionary).size() == 14, "martial_arts 应有 12 项武学与 2 项追击")
	_assert((dl.get("meridians") as Array).size() == 12, "meridians 数量不为 12")
	_assert((dl.get("npcs") as Dictionary).size() >= 12, "npcs 数量不足 12")
	_assert((dl.get("dialogues") as Dictionary).size() >= 14, "dialogues 数量不足 14")

	# 2. 自定义主角姓名替换
	gs.call("reset_new_game", "测试少侠")
	var dlg: Dictionary = dl.call("get_dialogue", "e02_inn_delivery", gs.call("get_dialogue_vars"))
	var joined: String = "\n".join(PackedStringArray(dlg.get("lines", [])))
	_assert(joined.find("测试少侠") >= 0, "e02_inn_delivery 未正确替换 {player_name}")

	# 3. 共有主线推进：e01 -> e02 -> e03 -> e04
	gs.call("submit_scene_event", "e01_letter_pickup")
	_assert(str(gs.get("quest_stage")) == "letter_received", "e01 阶段未推进")
	gs.call("submit_scene_event", "e02_inn_delivery")
	_assert(str(gs.get("quest_stage")) == "inn_delivered", "e02 阶段未推进")
	_assert(str((gs.get("flags") as Dictionary).get("bowl_state", "")) == "broken", "e02 未碎碗")
	gs.call("submit_scene_event", "e03_umbrella_clue")
	_assert(bool((gs.get("flags") as Dictionary).get("umbrella_clue", false)), "e03 未记录伞摊线索")
	gs.call("submit_scene_event", "e04_ambush_jade")
	_assert(bool((gs.get("flags") as Dictionary).get("bamboo_unlocked", false)), "e04 未解锁竹林")

	# 4. 守渡选船 + 自动存档 + 拒绝重复选船
	var r_choose: Dictionary = gs.call("choose_ferry_route", "rescue")
	_assert(bool(r_choose.get("ok", false)), "choose_ferry_route(rescue) 失败")
	var r_dup: Dictionary = gs.call("choose_ferry_route", "ledger")
	_assert(not bool(r_dup.get("ok", true)), "重复选船未被拒绝")

	# 5. F05：战败无奖励，胜利后重复交差幂等
	gs.call("complete_ferry_battle", "rescue", false)
	_assert(int(gs.get("cultivation_points")) == 0, "战败不应发放修为")
	_assert(str(gs.get("quest_stage")) == "ferry_chosen", "战败不应推进阶段")

	var r_win: Dictionary = gs.call("complete_ferry_battle", "rescue", true)
	_assert(bool(r_win.get("won", false)), "守渡胜利状态未写入")
	var t1: Dictionary = gs.call("request_turn_in")
	var t2: Dictionary = gs.call("request_turn_in")
	_assert(bool(t1.get("ok", false)) and not bool(t1.get("already_claimed", true)), "首次交差应正常发奖")
	_assert(bool(t2.get("already_claimed", false)), "重复交差应返回 already_claimed")
	_assert(int(gs.get("cultivation_points")) == 1, "重复交差导致修为异常")
	_assert(int((gs.get("affection") as Dictionary).get("ally_su", 0)) == 80, "F01 苏晚晴好感不为 80")
	_assert(str(gs.get("clue_unlocked")) == "wudang_cipher", "F01 线索应为 wudang_cipher")
	_assert(not bool((gs.get("flags") as Dictionary).get("rubbing_visible", true)), "F01 不应显示洛阳拓印")
	_assert(str((gs.get("flags") as Dictionary).get("bowl_state", "")) == "returned_chipped", "F01 应显示缺口白碗")

	# 6. F07 + F02：保存槽位 1 → 读渡前自动档 → 改走截账线验证互斥
	var r_save: Dictionary = gs.call("save_slot", "slot_1")
	_assert(bool(r_save.get("ok", false)), "手动存档 slot_1 失败")
	var r_load_auto: Dictionary = gs.call("load_slot", "auto_pre_ferry")
	_assert(bool(r_load_auto.get("ok", false)), "读取 auto_pre_ferry 失败")
	_assert(str(gs.get("ferry_choice")) == "", "渡前自动档应未锁定选船")
	var r_ledger: Dictionary = gs.call("choose_ferry_route", "ledger")
	_assert(bool(r_ledger.get("ok", false)), "读自动档后改选截账失败")
	gs.call("complete_ferry_battle", "ledger", true)
	gs.call("request_turn_in")
	_assert(int((gs.get("affection") as Dictionary).get("ally_lu", 0)) == 80, "F02 陆铮好感不为 80")
	_assert(str(gs.get("clue_unlocked")) == "luoyang_rubbing", "F02 线索应为 luoyang_rubbing")
	_assert(bool((gs.get("flags") as Dictionary).get("rubbing_visible", false)), "F02 应显示洛阳拓印")
	_assert(str((gs.get("flags") as Dictionary).get("bowl_state", "")) != "returned_chipped", "F02 不应出现缺口白碗")

	# 7. 回读 slot_1 确认守渡存档完整独立
	var r_load_1: Dictionary = gs.call("load_slot", "slot_1")
	_assert(bool(r_load_1.get("ok", false)), "回读 slot_1 失败")
	_assert(str(gs.get("clue_unlocked")) == "wudang_cipher", "slot_1 线索被覆盖")

	# 8. 实际战场脚本测试：守渡全歼（押匣人 HP=0 / 架势=0）、F04 边界、F06 模式切换
	var bamboo_ps: PackedScene = load("res://world/qixi_bamboo.tscn") as PackedScene
	var bamboo: Node = bamboo_ps.instantiate()
	root.add_child(bamboo)

	# 8a. 守渡线押匣人 HP 归零应计入全歼胜利
	gs.call("reset_new_game", "沈清尘")
	gs.call("submit_scene_event", "e01_letter_pickup")
	gs.call("submit_scene_event", "e02_inn_delivery")
	gs.call("submit_scene_event", "e04_ambush_jade")
	gs.call("choose_ferry_route", "rescue")
	bamboo.call("start_ferry_battle", "rescue")
	var u_mc: Dictionary = bamboo.call("_get_unit", "mc_shen")
	var u_bearer: Dictionary = bamboo.call("_get_unit", "enemy_bearer")
	var u_hook: Dictionary = bamboo.call("_get_unit", "enemy_hook")
	var u_xbow: Dictionary = bamboo.call("_get_unit", "enemy_crossbow")
	u_hook["alive"] = false
	u_xbow["alive"] = false
	u_mc["cell"] = Vector2i(8, 4)
	u_bearer["hp"] = 20
	u_bearer["posture"] = 60
	bamboo.call("_execute_skill_on", u_mc, u_bearer, "attack")
	_assert(not bool(u_bearer["alive"]), "守渡线押匣人 HP 归零后 alive 仍为 true")
	_assert(bool(bamboo.get("_battle_over")), "守渡线全歼（HP=0）未触发战斗结束")
	_assert(str(gs.get("quest_stage")) == "battle_won", "守渡线全歼（HP=0）未判定胜利")

	# 8b. 守渡线押匣人架势归零应计入全歼胜利
	gs.call("load_slot", "auto_pre_ferry")
	gs.call("choose_ferry_route", "rescue")
	bamboo.call("start_ferry_battle", "rescue")
	u_mc = bamboo.call("_get_unit", "mc_shen")
	u_bearer = bamboo.call("_get_unit", "enemy_bearer")
	u_hook = bamboo.call("_get_unit", "enemy_hook")
	u_xbow = bamboo.call("_get_unit", "enemy_crossbow")
	u_hook["alive"] = false
	u_xbow["alive"] = false
	u_mc["cell"] = Vector2i(8, 4)
	u_bearer["hp"] = 100
	u_bearer["posture"] = 20
	bamboo.call("_execute_skill_on", u_mc, u_bearer, "koumen")
	_assert(not bool(u_bearer["alive"]), "守渡线押匣人架势归零后 alive 仍为 true")
	_assert(bool(bamboo.get("_battle_over")), "守渡线全歼（架势=0）未触发战斗结束")
	_assert(str(gs.get("quest_stage")) == "battle_won", "守渡线全歼（架势=0）未判定胜利")

	# 8c. 截账线 F04：第 4 声梆响边界，剩 1 架势判负；恰好破防判胜且先于第 4 声梆响
	gs.call("load_slot", "auto_pre_ferry")
	gs.call("choose_ferry_route", "ledger")
	bamboo.call("start_ferry_battle", "ledger")
	bamboo._clock.set("sim_steps", 400)
	bamboo._clock.set("gong_count", 3)
	bamboo._clock.set("gong_pending", true)
	u_mc = bamboo.call("_get_unit", "mc_shen")
	var u_ally: Dictionary = bamboo.call("_get_unit", "ally")
	u_bearer = bamboo.call("_get_unit", "enemy_bearer")
	u_hook = bamboo.call("_get_unit", "enemy_hook")
	u_xbow = bamboo.call("_get_unit", "enemy_crossbow")
	u_mc["atb"] = 1000
	u_ally["atb"] = 0
	u_bearer["atb"] = 0
	u_hook["atb"] = 0
	u_xbow["atb"] = 0
	u_mc["cell"] = Vector2i(8, 4)
	u_bearer["hp"] = 100
	u_bearer["posture"] = 31
	bamboo.call("_execute_skill_on", u_mc, u_bearer, "koumen")
	_assert(int(u_bearer["posture"]) == 1, "F04 剩 1 架势样例数值不符")
	_assert(int(bamboo._clock.get("gong_count")) == 4, "F04 第 4 声梆响未按边界敲响")
	_assert(bool(bamboo.get("_battle_over")), "F04 剩 1 架势未在第四声判负")
	_assert(str(gs.get("quest_stage")) == "ferry_chosen", "F04 失败不应推进任务阶段")

	bamboo.call("start_ferry_battle", "ledger")
	bamboo._clock.set("sim_steps", 400)
	bamboo._clock.set("gong_count", 3)
	bamboo._clock.set("gong_pending", true)
	u_mc = bamboo.call("_get_unit", "mc_shen")
	u_ally = bamboo.call("_get_unit", "ally")
	u_bearer = bamboo.call("_get_unit", "enemy_bearer")
	u_hook = bamboo.call("_get_unit", "enemy_hook")
	u_xbow = bamboo.call("_get_unit", "enemy_crossbow")
	u_mc["atb"] = 1000
	u_ally["atb"] = 0
	u_bearer["atb"] = 0
	u_hook["atb"] = 0
	u_xbow["atb"] = 0
	u_mc["cell"] = Vector2i(8, 4)
	u_bearer["hp"] = 100
	u_bearer["posture"] = 30
	bamboo.call("_execute_skill_on", u_mc, u_bearer, "koumen")
	_assert(bool(bamboo.get("_battle_over")), "F04 恰好破防未判胜")
	_assert(int(bamboo._clock.get("gong_count")) == 3, "F04 应先破防胜利再响第 4 声梆")
	_assert(str(gs.get("quest_stage")) == "battle_won", "F04 恰好破防未写入 battle_won")

	# 8d. F06：请求切换模式在 990 集气下保留进度且 request_mode 同态不反转
	var m1: Dictionary = gs.call("request_mode", "REAL_TIME")
	var m2: Dictionary = gs.call("request_mode", "REAL_TIME")
	_assert(bool(m1.get("ok", false)) and bool(m1.get("changed", false)), "request_mode(REAL_TIME) 应触发切换")
	_assert(bool(m2.get("ok", false)) and not bool(m2.get("changed", true)), "request_mode 同态不应反转")
	bamboo.call("start_ferry_battle", "rescue")
	u_mc = bamboo.call("_get_unit", "mc_shen")
	u_mc["atb"] = 990
	bamboo._clock.set("gong_count", 2)
	gs.call("request_mode", "TURN_BASED")
	_assert(int(u_mc["atb"]) == 990, "F06 切换模式后集气 990 丢失")
	_assert(int(bamboo._clock.get("gong_count")) == 2, "F06 切换模式后梆声计数变化")

	bamboo.queue_free()

	# 清理测试产生的存档
	for f: String in ["slot_1.json", "slot_1.json.bak", "auto_pre_ferry.json", "auto_pre_ferry.json.bak"]:
		var p: String = "user://saves/" + f
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)

	_finish()


func _finish() -> void:
	if _failures.is_empty():
		print("SMOKE_SLICE1A_PASS")
		quit(0)
	else:
		print("SMOKE_SLICE1A_FAIL count=%d" % _failures.size())
		quit(1)
