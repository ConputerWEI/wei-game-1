extends SceneTree
## 仅测试工具。以独立进程复现首次守渡结算，改变显示时刻或文本换行作对照。
## godot --path game --disable-vsync --resolution 2560x1440 --script ... -- [--later|--single-line]
var _start := 0
var _won_at := 0
var _visible_at := 0
var _events: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _shown() -> void:
	_visible_at = Time.get_ticks_usec()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := "later" if "--later" in args else ("single" if "--single-line" in args else "normal")
	var state := root.get_node("GameState")
	state._save_dir = "user://result_timing_%d" % OS.get_process_id()
	var main: Node = load("res://world/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.7).timeout
	main._start_at(0)
	preload("night_opening.gd").skip(main)
	var probe: Node = load("res://world/perf_probe.gd").new()
	probe._main = main
	state.submit_scene_event("e01_letter_pickup")
	state.submit_scene_event("e02_inn_delivery")
	probe._enter_ferry(0)
	var b: Node = main._current_scene
	b._end_modal.visibility_changed.connect(_shown)
	if mode == "single":
		b._end_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	await create_timer(0.65).timeout
	_start = Time.get_ticks_usec()
	var last := _start
	var worst := 0
	var max_at := 0
	var at_show := 0
	while last - _start < 11000000:
		probe._battle(floori((last - _start)/1000.0))
		if b._battle_over and not _won_at:
			_won_at = Time.get_ticks_usec()
			if mode == "later" and b._victory_wait:
				b._victory_wait.set_speed_scale(0.5)
		await process_frame
		var now := Time.get_ticks_usec()
		if _won_at:
			var elapsed := now-last
			if elapsed > worst:
				worst = elapsed
				max_at = last
			if _visible_at and now-_visible_at < 180000 and last-_visible_at > -60000:
				at_show = maxi(at_show,elapsed)
			if elapsed > 18000:
				_events.append("frame=%.2f after_win=%.1f after_show=%.1f" % [elapsed/1000.0,(last-_won_at)/1000.0,(last-_visible_at)/1000.0 if _visible_at else -1.0])
		last = now
		if _visible_at and now-_visible_at > 240000:
			break
	var ok: bool = _visible_at > 0 and state.quest_stage == "battle_won" and b._clock.gong_count == 4
	print("RESULT_TIMING_%s mode=%s win_ms=%.1f modal_ms=%.1f peak_ms=%.2f peak_at=%.1f modal_peak=%.2f frames=%s" % [
		"PASS" if ok else "FAIL", mode, (_won_at-_start)/1000.0,(_visible_at-_start)/1000.0,worst/1000.0,
		(max_at-_start)/1000.0, at_show/1000.0, str(_events)])
	probe.free()
	root.get_node("BattleAudio").finish(0 if ok else 1)
