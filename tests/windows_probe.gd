extends Node
## Included only in the isolated QA export. A regular release never runs or ships this code.

func _ready() -> void:
	call_deferred("_verify")


func _verify() -> void:
	var tree := get_tree()
	var window := tree.root
	var suite := preload("ferry_scenarios.gd").new()
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("wei_test_"):
		tree.quit(2)
		return
	var environment := "%s %s | %s" % [OS.get_name(), OS.get_version(), DisplayServer.get_name()]
	window.title = "QA running | " + environment
	var state := window.get_node("GameState")
	var restart := FileAccess.file_exists("user://previous_pass")
	if restart:
		for route: String in ["rescue", "ledger"]:
			suite.check(state.load_slot("verify_" + route).ok and state.ferry_choice == route
				and state.player_name == "江小雨" and state.quest_stage == "reported", "restart " + route)
		suite.check(state.load_slot("auto_pre_ferry").ok and state.ferry_choice == "", "restart auto")
	state.reset_new_game()
	await suite.run(window)
	var passed := suite.failures.is_empty() and suite.runs == 8 and suite.dialogues == 8 and suite.tactics_done
	var msg := "%s | %s | battles %d/8 | dialogs %d/8 | %s" % [
		"QA_PASS" if passed else "QA_FAIL", environment, suite.runs, suite.dialogues,
		"restart checked" if restart else "first launch"]
	if not suite.failures.is_empty():
		msg += " | " + suite.failures[0]
	if passed:
		var file := FileAccess.open("user://previous_pass", FileAccess.WRITE)
		if file == null:
			msg = "QA_FAIL | cannot write checkpoint"
			passed = false
		else:
			file.store_line(msg)
			file.close()
	print(msg)
	window.title = msg
	if DisplayServer.get_name() == "headless":
		tree.quit(0 if passed else 1)
		return
	state.reset_new_game()
	tree.change_scene_to_file("res://world/main.tscn")
