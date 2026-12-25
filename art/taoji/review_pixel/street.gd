extends Node2D
## 陶记客栈街。1–4 定格四个剧情状态，空格重播 15 秒。仅画会变化的部分。
const STREET := preload("res://review_pixel/street.png")
const CAST := preload("res://review_pixel/cast.png")
const Props := preload("res://review_pixel/props.gd")
const SHOTS := [
	"shot01_before.png", "shot02_after_umbrella.png",
	"shot03_return_rescue.png", "shot04_return_ledger.png",
]
const INK := Color("#20202c")
const PORCELAIN := Color("#ffefc9")
const TEAL := [Color("#1b3741"), Color("#2e555a"), Color("#426e6d"), Color("#628b80")]
var _time: float = 0.0
var _shot: int = 0
var _batch: bool = false


func _ready() -> void:
	var window := get_window()
	window.content_scale_size = Vector2i(960, 540)
	scale = Vector2(2, 2)
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.disable_3d = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if CAST.get_size() != Vector2(1024, 640):
		push_error("请按 1024 × 640 的导入尺寸重新导入 cast.png")
		get_tree().quit(1)
		return
	for kind: String in ["chipped", "shards", "rubbing"]:
		Props.make(kind)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--batch="):
			_batch = true
			_capture.call_deferred(arg.trim_prefix("--batch="))
			return


func _capture(folder: String) -> void:
	if not folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(folder) != OK:
		push_error("--batch 需要可写的绝对路径")
		get_tree().quit(1)
		return
	for index: int in range(SHOTS.size()):
		_select(index + 1)
		await RenderingServer.frame_post_draw
		var frame := get_viewport().get_texture().get_image()
		var path := folder.path_join(SHOTS[index])
		if frame.get_size() != Vector2i(960, 540) or frame.save_png(path) != OK:
			push_error("无法输出 960 × 540 静帧 " + path)
			get_tree().quit(1)
			return
		print("CAPTURE_OK ", path)
	get_tree().quit()


func _unhandled_key_input(event: InputEvent) -> void:
	if _batch or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_SPACE:
		_select(0)
	elif event.keycode >= KEY_1 and event.keycode <= KEY_4:
		_select(event.keycode - KEY_1 + 1)


func _select(index: int) -> void:
	_shot = index
	_time = [0.0, 4.2, 13.8, 2.0, 5.0][index]
	set_process(index == 0)
	queue_redraw()


func _process(delta: float) -> void:
	_time = fmod(_time + delta, 15.0)
	queue_redraw()


func _draw() -> void:
	draw_texture(STREET, Vector2.ZERO)
	# 与烘焙底图分离，招牌笔画用 1 像素的横竖，避免远处中文糊成一片。
	draw_set_transform(Vector2(420, 95), 0.10)
	_box(-2, -1, 20, 62, Color("#71371d"))
	_box(-1, 0, 18, 60, Color("#a5512a"))
	for i: int in range(4):
		draw_string(ThemeDB.fallback_font, Vector2(1, 13 + 15 * i), "陶记客栈"[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PORCELAIN)
	draw_set_transform(Vector2.ZERO)
	_river()
	var serving := _shot < 3
	var signal_active := serving and _time >= 8.2 and _time < 11.4
	# 半身被窗台自然截住。
	_actor(6 if signal_active else 5, 338, 147, 53, not signal_active)
	if not serving:
		_tracks()
		_actor(4, 301, 207)
		if _shot == 3:
			_actor(10, 353, 191, 80, true)
			_actor(11, 256, 199)
			draw_texture(Props.make("chipped"), Vector2(359, 122))
		else:
			_actor(12, 369, 199, 80, true)
			draw_texture(Props.make("rubbing"), Vector2(357, 123))
		return

	_stall()
	var walk := minf(1.0, _time / 4.2)
	var pose := 3 if _time < 6.7 else 2
	if walk < 1.0:
		pose = 20 + int(_time * 10.0) % 6
	_actor(pose, roundi(145 + 162 * walk), roundi(202 - 10 * walk))
	if _time < 8.0:
		_actor(9, roundi(315 - 39 * _time), 230 - int(_time * 6.0) % 2)
	if _time > 10.5:
		var dodge := smoothstep(11.4, 11.85, _time)
		_actor(19, 402 + roundi(26 * dodge), 207 - roundi(sin(dodge * PI) * 7))
	if _time >= 11.0:
		var rush := clampf((_time - 11.0) / 0.4, 0.0, 1.0)
		_actor(8, 500 - roundi(110 * rush), 178 - roundi(15 * rush))
	_bowl()


func _actor(frame: int, x: int, y: int, height: int = 80, mirror: bool = false) -> void:
	if height == 80:
		draw_set_transform(Vector2(x + 2, y), -0.06, Vector2(1.0, 0.27))
		draw_circle(Vector2.ZERO, 13, Color("#1014216c"))
		draw_circle(Vector2(-2, 0), 8, Color("#14161f82"))
	var region := Rect2((frame % 8) * 128, floori(frame / 8.0) * 80, 128, height)
	# 角色以 1:1 像素落在 960×540 的视口，底图只放大一次。
	draw_set_transform(Vector2(x, y), 0.0, Vector2(-0.5 if mirror else 0.5, 0.5))
	draw_texture_rect_region(CAST, Rect2(-64, -76, 128, height), region)
	draw_set_transform(Vector2.ZERO)


func _box(x: int, y: int, w: int, h: int, tint: Color) -> void:
	draw_rect(Rect2(x, y, w, h), tint)


func _river() -> void:
	for i: int in range(9):
		var f := fmod(_time * 0.8 + i * 0.37, 1.0)
		var w := roundi(6 * sin(f * PI))
		if w > 0:
			_box((i * 43) % 93 + roundi(f * 6), 112 + (i * 11) % 28, w, 1, Color("#c4e2dc9c"))


func _tracks() -> void:
	_box(111, 181, 37, 7, Color("#beaa8399"))
	_box(116, 178, 27, 3, Color("#beaa8399"))
	_box(116, 188, 27, 3, Color("#beaa8399"))
	_box(125, 184, 3, 2, INK)
	_box(132, 182, 2, 2, INK)
	_box(136, 185, 2, 1, INK)
	for i: int in range(6):
		var x := 149 + i * 11
		var y := 180 + 4 * (i % 2) - i
		_box(x, y, 2, 2, Color("#1d2733ae"))
		_box(x + 3, y, 3, 2, Color("#1d2733ae"))


func _stall() -> void:
	var fold := smoothstep(8.7, 10.25, _time)
	if fold > 0.35:
		_tracks()
	if _time >= 11.2:
		return
	var exit_t := smoothstep(10.2, 11.2, _time)
	var x := 128 + roundi(18 * fold + 95 * exit_t)
	var y := 182 - roundi(14 * exit_t)
	# 墨青伞由展到收。每条伞骨共享一个伞顶，外缘从扁弧收成直线。
	var tip := Vector2(x, y - 43 + roundi(5 * fold))
	var radius := roundi(26 - fold * 22)
	var bottom := tip.y + 12 + roundi(fold * 14)
	_box(x - 1, int(tip.y) - 3, 3, y - int(tip.y), Color("#443323"))
	_box(x, int(tip.y) - 2, 1, y - int(tip.y) - 1, Color("#d5ae76"))
	var left := Vector2(x - radius, bottom)
	for i: int in range(6):
		var right := Vector2(x + roundi(radius * (i - 2) / 3.0), bottom + roundi((1.0 - fold) * 4 * sin(PI * (i + 1) / 6)))
		draw_colored_polygon(PackedVector2Array([tip, left, right]), TEAL[[0, 1, 2, 3, 2, 1][i]])
		draw_line(left, right, Color("#b49f70"))
		draw_line(tip, right, Color("#152d39ba"))
		left = right
	_actor(47, x - 14, y + 2)
	if exit_t < 0.1:
		_box(x - 9, y - 8, 14, 8, INK)
		_box(x - 8, y - 7, 12, 6, Color("#845032"))
		_box(x - 8, y - 5, 12, 1, Color("#422424"))
		_box(x - 3, y - 5, 2, 3, Color("#ffc861"))
	if x > 215:
		# 伞贩从客栈左侧绕到屋后，用墙面挡住离场。
		var wall := Rect2(211, 109, 43, 69)
		draw_texture_rect_region(STREET, wall, wall)


func _bowl() -> void:
	if _time >= 11.4:
		# 窗台碎片先飞起再落到阶前。
		var t := minf(1.0, (_time - 11.4) / 0.44)
		draw_texture(Props.make("shards"), Vector2(355, roundi(125 + 45 * t * t - 12 * t)))
		if t < 1.0:
			for i: int in range(5):
				_box(368 + roundi((i - 2) * 14 * t), 131 + roundi(42 * t * t - 31 * t + (i % 2) * 9 * t), 3, 2, PORCELAIN)
		return
	var flip := smoothstep(8.04, 8.36, _time)
	var y := 136 - roundi(7 * sin(flip * PI))
	var sign_y := 1 if flip < 0.5 else -1
	for i: int in range(7):
		var width := 10 - int(i * 0.75)
		_box(369 - width, y + (i - 3) * sign_y, 2 * width, 1, Color("#5377a0") if i == 2 else PORCELAIN)
	_box(365, y + 4 * sign_y, 8, 1, Color("#b9c6ce"))
	_box(361, y - 3 * sign_y, 16, 1, Color("#8296ac") if sign_y > 0 else PORCELAIN)
