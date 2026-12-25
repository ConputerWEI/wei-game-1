extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var suite := preload("ferry_scenarios.gd").new()
	await suite.run(root)
	if not suite.failures.is_empty() or suite.runs != 8 or suite.dialogues != 8 or suite.preparations != 4 or not suite.tactics_done or not suite.training_done:
		quit(1)
		return
	var dl: Node = suite.dl
	# Only in the isolated project. Hide a table and verify all seven fall back together.
	var path: String = "res://generated/data/items.json"
	suite.check(DirAccess.rename_absolute(path, path + ".off") == OK, "hide items table")
	dl._load_or_fallback()
	suite.check(dl.data_source == "fallback_embedded" and dl.quests.is_empty(), "partial data labeled generated")
	suite.check(DirAccess.rename_absolute(path + ".off", path) == OK, "restore items table")
	dl._load_or_fallback()
	suite.check(dl.data_source == "generated_json", "restore all tables")
	if suite.failures.is_empty():
		print("FERRY_INTEGRATION_PASS battles=%d dialogs=%d preparations=%d" % [suite.runs, suite.dialogues, suite.preparations])
	quit(0 if suite.failures.is_empty() else 1)
