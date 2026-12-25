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
var _active: Array[Dictionary] = []
var _voices: Array[int] = []
var _font := WuxiaTheme.create_cjk_font()


func _ready() -> void:
	set_process(false)


func clear() -> void:
	_active.clear()
	for voice in _voices:
		BattleAudio.stop_cue(voice)
	_voices.clear()
	set_process(false)
	queue_redraw()


func play_hit(from: Vector2, to: Vector2, kind: String, caption: String, target: Sprite3D) -> float:
	# 同一次集气中多人出手时，错开落点和数字，最多同时保留八次演出。
	var delay := 0.0
	var lane := 0
	for fx: Dictionary in _active:
		delay = maxf(delay, 0.155 - float(fx.age))
		if to.distance_squared_to(fx.to) < 6000:
			lane += 1
	if _active.size() >= 8:
		_active.pop_front()
	_active.append({"from": from, "to": to, "kind": kind, "caption": caption,
		"age": -minf(delay, 0.36), "lane": lane % 3, "target": weakref(target)})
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
		var alpha := clampf((LIFE - fx.age) / 0.16, 0.0, 1.0)
		var size := 38 if heavy else 30
		var at := p - Vector2(_font.get_string_size(fx.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2, 70 + u * 41 + fx.lane * 85)
		draw_string_outline(_font, at, fx.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 8, Color(0.06, 0.05, 0.09, alpha))
		draw_string(_font, at, fx.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(color, alpha))
