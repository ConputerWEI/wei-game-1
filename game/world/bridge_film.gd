extends Control
## 《多留半寸》。外层管理入场和返回，桥上的二十二秒只读两章的旧事。
signal finished()

const Timeline := preload("res://systems/bridge_timeline.gd")
const Hands := preload("res://world/bridge_hands.gd")
const Rail := preload("res://world/bridge_rail.gd")
const Paint := preload("res://world/wudang_paint.gd")
const INN := preload("res://world/inn_cast.png")
const DAWN := preload("res://world/road_scenes.png")
const PAPER := preload("res://audio/team/paper_rail.wav")
const BRUSH := preload("res://audio/team/brush_trace.wav")
const SCREEN := Rect2(0, 0, 1920, 1080)
const PAUSE := Rect2(1480, 1006, 173, 68)
const SKIP := Rect2(1665, 1006, 181, 68)
const DARK := Color("#0b1019")
const BLUE := Color("#244678")
const GREY := Color("#545567")
const PALM := Color("#eda566")
const EDGE := Color("#261e25")
const RAIL_AT := Vector2(970, 514)
const HERO_AT := Vector2(1066, 679)
const ELDER_AT := Vector2(859, 674)

var elapsed := 0.0
var paused := false
var _frame: Dictionary = {}
var _close := Control.new()
var _titles := Control.new()
var _voice := -1
var _font := WuxiaTheme.serif_font()
var _warmed := false


func _ready() -> void:
	size = SCREEN.size
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_close.size = Hands.FRAME.size
	_close.scale = Vector2(2, 2)
	_close.position = Vector2(0, 40)
	_close.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_titles.size = size
	for layer: Control in [_close, _titles]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
	_close.draw.connect(_detail)
	_titles.draw.connect(_captions)
	hide()
	set_process(false)


func begin() -> void:
	elapsed = 0.0
	paused = false
	_silence()
	show()
	set_process(true)
	BattleAudio.reading(true)
	_sample(-1.0)


func handle(code: int, click: bool, pos: Vector2) -> void:
	if not visible:
		return
	if code in [KEY_F, KEY_ESCAPE] or (click and SKIP.has_point(pos)):
		_finish()
	elif code == KEY_C or (click and PAUSE.has_point(pos)):
		paused = not paused
		if paused:
			_silence()
		_titles.queue_redraw()


func _silence() -> void:
	BattleAudio.stop_cue(_voice)
	_voice = -1


func _exit_tree() -> void:
	if visible:
		_silence()
		BattleAudio.reading(false)


func _finish() -> void:
	_silence()
	BattleAudio.reading(false)
	hide()
	set_process(false)
	finished.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	if paused:
		_titles.queue_redraw()
		return
	var previous := elapsed
	elapsed += delta
	_sample(previous)


func _sample(previous: float) -> void:
	# 以同一精度比较上下帧，避免 24 帧累加成 0.399999…，声音比纸落下迟一帧。
	_frame = Timeline.sample(snappedf(elapsed, 0.000001), GameState.chapter, GameState.wudang,
			DataLoader.wudang.get("bridge", {}), false, snappedf(previous, 0.000001))
	if _frame.return_to_map:
		_finish()
		return
	if not _warmed and not _frame.hand_visible:
		_warmed = Hands.warm_layer()
	for cue: String in _frame.cues:
		_silence()
		if cue == "paper_rail":
			_voice = BattleAudio.cue(PAPER, 1.0, -7.5)
		elif cue == "brush_trace":
			_voice = BattleAudio.cue(BRUSH, 1.0, -12.0)
	if _close.visible != _frame.hand_visible:
		_close.visible = _frame.hand_visible
		queue_redraw()
	if _close.visible:
		_close.queue_redraw()
	else:
		queue_redraw()
	_titles.queue_redraw()


func _draw() -> void:
	draw_rect(SCREEN, DARK)
	if _frame.is_empty() or _frame.hand_visible or _frame.return_to_map:
		return
	# 第四幅黎明水乡，裁在旧木栈台之前，给石栏留出一段活水。
	draw_texture_rect_region(DAWN, Rect2(0, 0, 1920, 500), Rect2(838, 472, 831, 302))
	for i: int in 44:
		var phase := fposmod(elapsed * 0.73 + i * 0.413, 1.0)
		var p := Vector2(286 + (i * 97) % 1350 + 10 * phase, 403 + (i * 47) % 93)
		draw_rect(Rect2(p.round(), Vector2(6 + i % 17, 2)), Color(1, 0.8, 0.55, sin(PI * phase) * 0.5))
	Rail.draw(self, elapsed)
	if _frame.shot == "leave":
		_depart(elapsed - Timeline.HAND_END)
	else:
		_catch(elapsed)


func _catch(t: float) -> void:
	var chase: bool = GameState.wudang.result == "chased"
	var creased: bool = GameState.wudang.verdict == "publish"
	var pursue := smoothstep(0.47, 1.18, t) if chase else 1.0
	var step := smoothstep(0.0, 3.25, t)
	var meet := smoothstep(3.3, 4.12, t)
	var show_paper := smoothstep(4.16, 5.09, t) - smoothstep(6.39, 7.68, t)
	var elder := Vector2(228, 725).lerp(ELDER_AT, step)
	var hero := HERO_AT + Vector2(220, 26) * (1.0 - pursue)
	var reach := smoothstep(0.84, 1.16, t) - smoothstep(3.98, 4.65, t)
	var offer := smoothstep(1.32, 2.12, t) - smoothstep(3.63, 4.02, t)
	# 风掀起纸角，先拍石面，再飘回清尘手边。两条来路只共用一次拍栏声。
	var slap := RAIL_AT + Vector2(205 if chase else 0, 0)
	var fall := clampf(t / Timeline.PAPER_AT, 0.0, 1.0)
	var gust := clampf((t - Timeline.PAPER_AT) / 0.76, 0.0, 1.0)
	var sheet := slap + Vector2(-376 * (1.0 - fall), -150 * (1.0 - fall * fall))
	sheet += (RAIL_AT - slap) * smoothstep(0, 1, gust)
	var flutter := sin(PI * gust)
	var loft := (112.0 if chase else 59.0) * flutter
	sheet += Vector2(-11 * offer - 18 * show_paper, -loft - 39 * offer - 48 * show_paper)
	var tilt := (fall - 1.0) * 0.68 + flutter * 0.55 - offer * 0.16
	tilt += show_paper * (-0.43 if creased else 0.20)
	var spread := 0.38 + (1.0 - fall) * 0.45 + flutter * 0.54 + 0.49 * show_paper + 0.28 * offer
	var lean := meet * (0.075 + 0.05 * sin(t * 4)) + 0.11 * smoothstep(7.32, 8.0, t)
	_boatman(elder, 630 * step, lean, meet)
	Paint.actor(self, "hero", hero, t, true, "walk" if pursue < 1 else "idle", 3.94)
	_sheet(sheet, tilt, spread, creased)
	if reach > 0:
		var wrist := hero + Vector2(-24, -96)
		var corner := sheet + Vector2(36, -7 * spread).rotated(tilt)
		_sleeve(hero + Vector2(-13, -149), wrist.lerp(corner, reach), BLUE, -1)
	if meet > 0:
		var pinch := Vector2(-35, -5)
		if creased:
			pinch.x += 26 * show_paper * (0.55 + 0.45 * sin(t * 7))
		else:
			pinch += Vector2(21, -31) * show_paper
			if show_paper > 0:
				# 握绳的手虚提灯，另一手护住纸角。
				var cuff := elder + Vector2(1 + lean * 69, -125)
				var grip := cuff + Vector2(8, -6) + Vector2(-17, -55) * show_paper
				draw_line(cuff + Vector2(-22, 9), cuff + Vector2(11, -9), EDGE, 31)
				draw_line(cuff + Vector2(-22, 9), cuff + Vector2(11, -9), GREY, 24)
				_sleeve(cuff + Vector2(-19, 9), grip, GREY, 1)
		var hand := (elder + Vector2(55, -79)).lerp(sheet + pinch.rotated(tilt), meet)
		_sleeve(elder + Vector2(38, -130), hand, GREY, 1)


# 沿用三汊驿的补肩、白胡子和旧绳。双腿交替承重，出手时让出原图的垂腕。
func _boatman(foot: Vector2, distance: float, lean: float, reach: float) -> void:
	draw_set_transform(foot, 0, Vector2(1, 0.2))
	draw_circle(Vector2.ZERO, 77, Color("#0b111a86"))
	var root := Transform2D(0, Vector2.ONE * 0.365, 0, foot.round())
	var stride := distance * TAU / 210.0
	for side: int in [-1, 1]:
		var lift := maxf(0, side * cos(stride)) * absf(sin(stride))
		var hip := Vector2(side * 78, -169)
		var leg := root.translated_local(hip + Vector2(0, -43 * lift))
		leg = leg.rotated_local(0.36 * sin(stride) * side).translated_local(-hip)
		draw_set_transform_matrix(leg)
		var x := -240 if side < 0 else 0
		draw_texture_rect_region(INN, Rect2(x, -179, 240, 195), Rect2(x + 1356, 525, 240, 195))
	var sway := 7 * absf(sin(stride)) + 2.8 * sin(elapsed * 3.5)
	var waist := Vector2(0, -170)
	var body := root.translated_local(waist + Vector2(0, -sway))
	draw_set_transform_matrix(body.rotated_local(lean).translated_local(-waist))
	draw_texture_rect_region(INN, Rect2(-240, -704, 480, 402), Rect2(1116, 0, 480, 402))
	var span := 362 if reach > 0 else 480
	draw_texture_rect_region(INN, Rect2(-240, -302, span, 154), Rect2(1116, 402, span, 154))
	draw_set_transform(Vector2.ZERO)


func _sleeve(shoulder: Vector2, palm: Vector2, cloth: Color, side: int) -> void:
	var wrist := palm - Vector2(16 * side, -3)
	var bend := (wrist - shoulder).normalized().rotated(PI * 0.5 * side)
	var elbow := shoulder.lerp(wrist, 0.51) + bend * 21.0
	var seam := PackedVector2Array([shoulder, elbow, wrist])
	draw_polyline(seam, EDGE, 33)
	draw_polyline(seam, cloth, 26)
	draw_line(elbow + Vector2(0, -7), wrist + Vector2(0, -7), cloth.lightened(0.34), 4)
	draw_line(wrist, palm, EDGE, 21)
	draw_line(wrist, palm, PALM, 15)
	draw_line(wrist + Vector2(-4 * side, -13), wrist + Vector2(-3 * side, 12), Paint.GOLD, 4)
	draw_line(palm - Vector2(4 * side, 5), palm + Vector2(8 * side, -6), Color("#ffe09e"), 5)


func _sheet(at: Vector2, angle: float, height: float, crease: bool) -> void:
	draw_set_transform(Vector2(at.x, 516), 0, Vector2(1, 0.23))
	draw_circle(Vector2.ZERO, 60, Color(EDGE, 0.35 * smoothstep(370, 512, at.y)))
	draw_set_transform(at, angle, Vector2(1, height))
	draw_rect(Rect2(-59, -37, 118, 74), EDGE)
	draw_rect(Rect2(-56, -34, 112, 68), Color("#ffe5ae"))
	draw_line(Vector2(-42, -34), Vector2(-42, 34), Color("#d79a65"), 2)
	draw_line(Vector2(-54, -32), Vector2(53, -32), Color("#fffae1"), 4)
	if crease:
		draw_line(Vector2(-20, -34), Vector2(-19, 34), Color("#bc885e"), 4)
		draw_line(Vector2(-16, -34), Vector2(-15, 34), Color("#fff9cf"), 3)
	draw_set_transform(Vector2.ZERO)


func _depart(t: float) -> void:
	var catch_up := smoothstep(0.04, 0.59, t)
	var walk := smoothstep(0.35, 2.37, t)
	var elder := ELDER_AT + Vector2(332 * walk, 42 * walk)
	var hero := HERO_AT + Vector2(332 * walk - 96 * catch_up, 44 * walk + 19 * catch_up)
	var tuck := smoothstep(0.0, 0.59, t)
	_boatman(elder, 332 * walk, 0.12 - 0.05 * tuck, 1.0)
	if tuck < 1:
		var paper := elder + Vector2(103 - 92 * tuck, -153 + 34 * tuck)
		draw_set_transform(paper, -0.26, Vector2(0.56, 0.62 * (1.0 - tuck)))
		draw_rect(Rect2(-58, -34, 116, 68), Paint.SILK)
		draw_set_transform(Vector2.ZERO)
	Paint.actor(self, "hero", hero, t, t < 0.57, "walk" if t > 0.12 else "idle", 3.94)
	var hold := (elder + Vector2(93, -149)).lerp(elder + Vector2(53, -102), catch_up)
	_sleeve(elder + Vector2(39, -138), hold, GREY, 1)
	_sleeve(hero + Vector2(-12, -142), hold + Vector2(6, 9), BLUE, -1)


func _detail() -> void:
	if _frame.is_empty() or not _frame.hand_visible:
		return
	Hands.draw(_close, Hands.FRAME.get_center(), _frame.hand_time, _frame.identity == "hidden")
	if _frame.gesture.is_empty():
		return
	# 老人从右上方比出半寸。清尘的空手停在下缘，留出描过的指尖和上方的木牌。
	var u := smoothstep(14.89, 15.29, elapsed) - smoothstep(15.62, 16.0, elapsed)
	var x := 980.0 - 332.0 * u
	if _frame.gesture == "cup_bowl":
		# 上手虚扣碗沿，下掌翻起托底。
		_close.draw_set_transform(Vector2(0, 500), 0, Vector2(1, -1))
		Hands._part(_close, "press", x - 24, 126, 0.66, 0.61)
		Hands._part(_close, "brush_sleeve", x - 18, 126, 0.66, 0.61)
		_close.draw_set_transform(Vector2.ZERO)
		Hands._part(_close, "grip", x + 32, 306 - 17 * u, 0.65, 0.61)
		Hands._part(_close, "grip_top", x + 32, 306 - 17 * u, 0.65, 0.61)
		Hands._part(_close, "brush_sleeve", x + 32, 306 - 17 * u, 0.65, 0.61)
	else:
		# 衣襟内露出一角旧拓纸，指尖按在襟上。
		var edge := x + 61.0
		_close.draw_colored_polygon(PackedVector2Array([Vector2(edge, 500), Vector2(edge + 96, 262),
				Vector2(1200, 262), Vector2(1200, 500)]), Color("#172942"))
		_close.draw_set_transform(Vector2(edge + 70, 307), 0.31)
		_close.draw_rect(Rect2(0, 0, 114, 90), Color("#d9b57b"))
		_close.draw_rect(Rect2(7, 7, 101, 78), Color("#483533"), false, 3)
		_close.draw_rect(Rect2(19, 15, 21, 16), Color("#9c4233"))
		_close.draw_set_transform(Vector2.ZERO)
		var a := Vector2(edge + 33, 500)
		var b := Vector2(edge + 209, 296)
		_close.draw_line(a, b, BLUE, 74)
		_close.draw_line(a - Vector2(20, 18), b - Vector2(20, 18), Paint.GOLD, 3)
		Hands._part(_close, "press", x + 51, 382 - 25 * u, 0.7, 0.64)
		Hands._part(_close, "brush_sleeve", x + 62, 382 - 25 * u, 0.7, 0.64)


func _captions() -> void:
	if _frame.is_empty() or _frame.return_to_map:
		return
	_titles.draw_rect(Rect2(0, 0, 1920, 40), DARK)
	_titles.draw_rect(Rect2(0, 1040, 1920, 40), DARK)
	if _frame.line_key != "":
		# 一行字幕落在指尖和腕下方。翻纸后连底色一并退出。
		var fade := 1.0 - smoothstep(17.78, 18.0, elapsed)
		var lower := Color(DARK, fade)
		var clear := Color(DARK, 0.0)
		_titles.draw_polygon(PackedVector2Array([Vector2(0, 865), Vector2(1920, 865),
				Vector2(1920, 1040), Vector2(0, 1040)]),
				PackedColorArray([clear, clear, lower, lower]))
		var words: String = _frame.text
		var w := _font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 37).x
		var baseline := Vector2((1920 - w - 159) * 0.5, 983)
		_titles.draw_string_outline(_font, baseline, _frame.speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, 6, lower)
		_titles.draw_string(_font, baseline, _frame.speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(Paint.GOLD, fade))
		_titles.draw_line(baseline + Vector2(126, -26), baseline + Vector2(126, 2), Color(Paint.GOLD, fade), 2)
		baseline.x += 159
		_titles.draw_string_outline(_font, baseline, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 37, 6, lower)
		_titles.draw_string(_font, baseline, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 37, Color(Paint.SILK, fade))
	var veil := 1.0 - smoothstep(0, 0.28, elapsed) + smoothstep(21.36, Timeline.DURATION, elapsed)
	if veil > 0:
		_titles.draw_rect(SCREEN, Color(DARK, veil))
	var mouse := get_local_mouse_position()
	if paused or _frame.line_key != "":
		_button(PAUSE, "C   继续" if paused else "C   暂停", mouse)
		_button(SKIP, "F   跳过", mouse)
	elif PAUSE.has_point(mouse) or SKIP.has_point(mouse):
		# 无字尾声只在鼠标经过时显出图形。
		var p := PAUSE.get_center()
		for dx: int in [-7, 3]:
			_titles.draw_rect(Rect2(p.x + dx, p.y - 10, 5, 20), Paint.GOLD)
		var q := SKIP.get_center()
		_titles.draw_colored_polygon(PackedVector2Array([q + Vector2(-10, -10),
				q + Vector2(5, 0), q + Vector2(-10, 10)]), Paint.GOLD)
		_titles.draw_rect(Rect2(q.x + 6, q.y - 10, 4, 20), Paint.GOLD)


func _button(box: Rect2, words: String, mouse: Vector2) -> void:
	var tint := Paint.GOLD if box.has_point(mouse) else Paint.SILK
	var at := Vector2(box.position.x, box.get_center().y + 9)
	_titles.draw_string_outline(_font, at, words, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 26, 5, DARK)
	_titles.draw_string(_font, at, words, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 26, tint)
