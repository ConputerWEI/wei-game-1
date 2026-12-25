extends SceneTree

## 独立无头入口：青溪镇可见性与物理键位回归测试（T1-16b）。
## 主体位于相邻脚本 town_scenarios.gd，供 Windows 探针复用。


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var suite := preload("town_scenarios.gd").new()
	await suite.run(root)
	if suite.completed and suite.failures == 0:
		print("TOWN_VISIBILITY_PASS checks=%d" % suite.checks)
		quit(0)
	else:
		printerr("TOWN_VISIBILITY_FAIL failures=%d checks=%d completed=%s" % [suite.failures, suite.checks, str(suite.completed)])
		quit(1)
