extends Node2D
## 逻辑即时结算。演出按出手顺序错开，不暂停场景、不写入战斗时钟。
const AUDIO := {
	"swing": preload("res://audio/swing.wav"), "hit": preload("res://audio/hit.wav"),
	"break": preload("res://audio/break.wav"), "block": preload("res://audio/block.wav"),
	"heal": preload("res://audio/heal.wav")
}
const COLORS := {
	"hit": Color("#ffbf77"), "break": Color("#ffdf63"), "block": Color("#84d7ff"),
	"heal": Color("#75f6b4"), "enemy": Color("#ff8268"), "assist": Color("#9cddff")
}
const PAUSE := 0.075
const LIFE := 0.68
const RISE := 41.0
const OUTLINE := 8
const TEXT_PAD := OUTLINE + 4
const HUD_GAP := 8.0
var _active: Array[Dictionary] = []
var _nameplates: Array[Rect2] = []
var _voices: Array[int] = []
var _font := WuxiaTheme.create_cjk_font()


func _ready() -> void:
	set_process(false)


func clear() -> void:
	_active.clear()
	_nameplates.clear()
	for voice in _voices:
		BattleAudio.stop_cue(voice)
	_voices.clear()
	set_process(false)
	queue_redraw()


func reserve_nameplates(camera: Camera3D, actors: Dictionary) -> void:
	# 名牌居中并始终朝向镜头。按镜头平面投射字框，保留各行景深和拥挤时的名牌偏移。
	_nameplates.clear()
	for actor: Hd2dActor in actors.values():
		var tag := actor.name_label
		if not tag.is_visible_in_tree() or camera.is_position_behind(tag.global_position):
			continue
		var text := tag.font.get_string_size(tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tag.font_size)
		var half := (text * 0.5 + Vector2.ONE * tag.outline_size) * tag.pixel_size
		var corner := camera.global_basis.x * half.x + camera.global_basis.y * half.y
		var center := camera.unproject_position(tag.global_position)
		var radius := (camera.unproject_position(tag.global_position + corner) - center).abs()
		# 把身体并入同一个占位框，避免飘字为让开姓名，反而落到邻敌身上。
		var feet := camera.unproject_position(actor.global_position)
		var head := camera.unproject_position(actor.global_position + Vector3.UP * 1.85)
		var body := Rect2(head, Vector2.ZERO).expand(feet).grow_individual(33,0,33,0)
		_nameplates.append(Rect2(center - radius, radius * 2).merge(body).grow(HUD_GAP))


func play_hit(from: Vector2, to: Vector2, kind: String, caption: String, target: Sprite3D, earliest: float = 0.0) -> float:
	# 同一次集气中多人出手时，错开落点和数字，最多同时保留八次演出。
	var delay := 0.0
	var lane := 0
	for fx: Dictionary in _active:
		delay = maxf(delay, 0.155 - float(fx.age))
		if to.distance_squared_to(fx.to) < 6000:
			lane += 1
	if _active.size() >= 8:
		_active.pop_front()
	var font_size := 38 if kind == "break" else 30
	var text := _font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).ceil()
	var ascent := ceilf(_font.get_ascent(font_size))
	text.y = maxf(text.y, ascent + ceilf(_font.get_descent(font_size)))
	_active.append({"from": from, "to": to, "kind": kind, "caption": caption,
		"age": -maxf(earliest,minf(delay, maxf(0.36,earliest+0.32))), "lane": lane % 3, "target": weakref(target),
		"font_size": font_size, "baseline": Vector2(TEXT_PAD, TEXT_PAD + ascent),
		"extent": text + Vector2(TEXT_PAD * 2, TEXT_PAD * 2 + RISE), "track": Rect2()})
	set_process(true)
	return -float(_active.back().age)


func _sound(key: String, pitch: float, db: float) -> void:
	if _voices.size() == 8:
		BattleAudio.stop_cue(_voices.pop_front())
	var before := Time.get_ticks_usec()
	_voices.append(BattleAudio.cue(AUDIO[key], pitch, db))
	var elapsed := Time.get_ticks_usec() - before
	if elapsed > 5000 and "--perf-probe" in OS.get_cmdline_user_args():
		print("PERF_AUDIO key=%s start_ms=%.2f" % [key, elapsed / 1000.0])


func _process(delta: float) -> void:
	for fx: Dictionary in _active:
		var t: float = fx.age
		fx.age += delta
		if t <= 0.0 and fx.age > 0.0 and fx.kind != "heal":
			_sound("swing", 1.25 if fx.kind == "assist" else 1.0, -10.0)
		if t < PAUSE and fx.age >= PAUSE:
			var key: String = fx.kind if AUDIO.has(fx.kind) else "hit"
			_sound(key, 1.18 if fx.kind == "assist" else (0.88 if fx.kind == "enemy" else 1.0), -9.0 if key == "heal" else -5.0)
			var sprite := fx.target.get_ref() as Sprite3D
			if sprite and sprite.is_visible_in_tree():
				var tint := Color(COLORS[fx.kind]) * 1.6
				tint.a = 1
				sprite.modulate = tint
				var twitch := sprite.create_tween()
				twitch.tween_interval(0.045)
				twitch.tween_property(sprite, "modulate", Color.WHITE, 0.095)
	while not _active.is_empty() and _active.front().age >= LIFE:
		_active.pop_front()
	queue_redraw()
	set_process(not _active.is_empty())


func _clear_track(rect: Rect2, area: Rect2, occupied: Array[Rect2]) -> bool:
	if not rect.has_area() or not area.encloses(rect):
		return false
	for other: Rect2 in occupied:
		if rect.intersects(other):
			return false
	return true


func _place_caption(fx: Dictionary, area: Rect2, occupied: Array[Rect2]) -> Rect2:
	# 保留整段上浮轨迹。主击消失时，仍在播放的追击不能突然跳回第一行。
	if _clear_track(fx.track, area, occupied):
		return fx.track
	var extent: Vector2 = fx.extent
	var wanted: Vector2 = fx.to - Vector2(extent.x * 0.5, 70 + RISE + fx.baseline.y + fx.lane * 85)
	wanted = wanted.clamp(area.position, area.end - extent)
	var best := Rect2(wanted, extent)
	if _clear_track(best, area, occupied):
		return best

	# 靠近顶栏时，直接逐行钳制会让两句重合。先找同高度的空侧，再考虑换行。
	var xs: Array[float] = [wanted.x]
	var ys: Array[float] = [wanted.y]
	for other: Rect2 in occupied:
		xs.append(other.end.x)
		xs.append(other.position.x - extent.x)
		ys.append(other.position.y - extent.y)
		ys.append(other.end.y)
	var score := INF
	for x: float in xs:
		for y: float in ys:
			var candidate := Rect2(Vector2(x, y), extent)
			var distance := absf(x - wanted.x) * 0.82 + absf(y - wanted.y)
			if distance < score and _clear_track(candidate, area, occupied):
				best = candidate
				score = distance
	return best


func _layout_captions() -> void:
	# 投影坐标和战斗面板同属逻辑画布，窗口拉伸后仍使用面板布局后的实际边界。
	var ui := get_parent() as Control
	var top := 0.0
	var bottom := ui.size.y
	var occupied: Array[Rect2] = []
	for panel: Node in ui.get_children():
		if not panel is PanelContainer or not panel.visible:
			continue
		var rect: Rect2 = panel.get_rect()
		if panel.anchor_top < 0.5:
			top = maxf(top, rect.end.y)
		elif panel.anchor_top > 0.5:
			bottom = minf(bottom, rect.position.y)
		else:
			occupied.append(rect.grow(HUD_GAP))
	var area := Rect2(0, top, ui.size.x, bottom - top).grow(-HUD_GAP)
	var reserved: Array[Rect2] = occupied.duplicate()
	reserved.append_array(_nameplates)
	for fx: Dictionary in _active:
		fx.track = _place_caption(fx, area, reserved)
		# 极端拥挤时，仍优先保证主击、追击和结算框互不遮挡。
		if not _clear_track(fx.track, area, occupied):
			fx.track = _place_caption(fx, area, occupied)
		occupied.append(fx.track)
		reserved.append(fx.track)


func _caption_position(fx: Dictionary, t: float) -> Vector2:
	var rise := clampf((t - 0.045) / 0.25, 0.0, 1.0)
	return fx.track.position + fx.baseline + Vector2.DOWN * RISE * (1.0 - rise)


func _draw() -> void:
	for fx: Dictionary in _active:
		if fx.age < 0.0 or fx.age >= LIFE:
			continue
		var t := float(fx.age) - PAUSE
		var start: Vector2 = fx.from
		var p: Vector2 = fx.to
		var color: Color = COLORS[fx.kind]
		var heavy: bool = fx.kind == "break"
		var heal: bool = fx.kind == "heal"
		var tilt := -0.8 if start.x <= p.x else 0.8
		if t < 0:
			var tip := start.lerp(p, 1.0 + t / PAUSE)
			draw_line(tip.lerp(start, 0.4), tip, color, 5.0)
			draw_circle(tip, 6, Color.WHITE)
			continue
		var u := clampf((t - 0.045) / 0.25, 0.0, 1.0)
		if u < 1.0:
			if heal or fx.kind == "block":
				draw_arc(p, 24 + u * 50, 0, TAU, 24, color, 6 * (1 - u))
			else:
				for a: float in [tilt, -tilt] if heavy else [tilt]:
					var axis := Vector2.from_angle(a) * (106 if heavy else 79)
					var n := axis.orthogonal().normalized() * 11 * (1 - u)
					draw_colored_polygon(PackedVector2Array([p - axis, p + n, p + axis, p - n]), color)
					draw_line(p - axis, p + axis, Color.WHITE, 4 * (1 - u))
			for i: int in range(14 if heavy else 8):
				var dir := Vector2.from_angle(i * 2.4)
				var end := p + dir * (20 + (62 + (i % 4) * 11) * u) + Vector2(0, (-65 if heal else 28) * u * u)
				draw_line(end - dir * (1 - u) * 14, end, color, (1 - u) * 6)

	# 同一帧的刀光、火花都画完后再写字，防止追击特效盖住主击数字。
	if _active.is_empty():
		return
	_layout_captions()
	for fx: Dictionary in _active:
		if fx.age < PAUSE or fx.age >= LIFE:
			continue
		var alpha := clampf((LIFE - fx.age) / 0.16, 0.0, 1.0)
		var at := _caption_position(fx, float(fx.age) - PAUSE)
		var size: int = fx.font_size
		draw_string_outline(_font, at, fx.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size, OUTLINE, Color(0.06, 0.05, 0.09, alpha))
		draw_string(_font, at, fx.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(COLORS[fx.kind], alpha))
