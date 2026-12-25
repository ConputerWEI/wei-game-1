extends SceneTree
## 相同窗口和时间线。--disable-vsync --fixed-fps 20 只令动画步幅可重复。
## 统计的是两次 frame_post_draw 之间的真实用时，包含提交，非 GPU 独占时长。
const WARMUP := 35
const COUNT := 240


func _initialize() -> void:
	_measure.call_deferred()


func _measure() -> void:
	var detail := "--detail" in OS.get_cmdline_user_args()
	var path := "res://review/review.tscn" if detail else "res://review_pixel/street.tscn"
	var packed := load(path) as PackedScene
	if not packed or DisplayServer.get_name() == "headless":
		push_error("需要有窗口的 Godot 和已导入的美术样板")
		quit(1)
		return
	root.add_child(packed.instantiate())
	var samples := PackedFloat64Array()
	samples.resize(COUNT)
	var calls := 0.0
	for i: int in range(WARMUP):
		await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	var last := start
	for i: int in range(COUNT):
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples[i] = (now - last) / 1000.0
		last = now
		calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	samples.sort()
	var mean := (last - start) / (1000.0 * COUNT)
	var slow := COUNT - samples.bsearch(1000.0 / 60.0, false)
	print("PERF scene=%s window=%s frames=%d mean_ms=%.3f p95_ms=%.3f p99_ms=%.3f over_60_budget=%d draws=%.1f" % [
		"detail" if detail else "pixel", root.size, COUNT, mean,
		samples[ceili(COUNT * 0.95) - 1], samples[ceili(COUNT * 0.99) - 1], slow, calls / COUNT
	])
	quit()
