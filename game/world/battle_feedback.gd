extends Node2D
## 逻辑即时结算。演出按出手顺序错开，不暂停场景、不写入战斗时钟。
signal landed(message: String)
signal pin_struck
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
var _reactions: Dictionary = {}
var _voices: Array[int] = []
var _font := WuxiaTheme.create_cjk_font()


func _ready() -> void:
	set_process(false)


func clear() -> void:
	for reaction: Dictionary in _reactions.values():
		_pose(reaction, 1.0)
	_reactions.clear()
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


# 下一击的出手前快照，就是上一击命中后应显示的读数。清空演出即丢弃快照。
func readout(unit: Dictionary) -> Dictionary:
	for fx: Dictionary in _active:
		if fx.age < fx.contact and not fx.before.is_empty() and fx.before.id == unit.get("id"):
			return fx.before
	return unit


func play_hit(from: Vector2, to: Vector2, kind: String, caption: String, target: Sprite3D, earliest: float = 0.0,
		style: String = "blade", contact: float = PAUSE, before: Dictionary = {}, message: String = "") -> float:
	# 同一次集气中多人出手时，错开落点和数字，最多同时保留八次演出。
	var delay := 0.0
	var lane := 0
	for fx: Dictionary in _active:
		delay = maxf(delay, 0.155 + maxf(0.0, float(fx.contact) - contact) - float(fx.age))
		# 远箭后跟近击时，不能让延时上限把同一人的两次落点挤在一起。
		if not before.is_empty() and fx.target.get_ref() == target:
			earliest = maxf(earliest, 0.155 + fx.contact - fx.age - contact)
		if to.distance_squared_to(fx.to) < 6000:
			lane += 1
	if _active.size() >= 8:
		_active.pop_front()
	var font_size := 38 if kind == "break" else 30
	var text := _font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).ceil()
	var ascent := ceilf(_font.get_ascent(font_size))
	text.y = maxf(text.y, ascent + ceilf(_font.get_descent(font_size)))
	_active.append({"from": from, "to": to, "kind": kind, "caption": caption,
		"before": before, "message": message,
		"style": style, "contact": contact, "age": -maxf(earliest,minf(delay, maxf(0.36,earliest+0.32))), "lane": lane % 3, "target": weakref(target),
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


func _pose(r: Dictionary, u: float) -> void:
	var sprite := r.target.get_ref() as Sprite3D
	if not sprite:
		return
	# 只挪动纸片，寻路的脚点、受击格和退场时的透明度由各自的控制器管理。
	var ease := 1.0 - smoothstep(0.21, 1.0, u)
	sprite.offset = r.base + r.kick * ease
	var tint: Color = r.tint.lerp(r.flash, 1.0 - smoothstep(0.24, 0.83, u))
	tint.a = sprite.modulate.a
	sprite.modulate = tint


func _contact(fx: Dictionary) -> void:
	if not fx.before.is_empty() and fx.target.get_ref():
		landed.emit(fx.message)
	var key: String = fx.kind if AUDIO.has(fx.kind) else "hit"
	if fx.style == "pin":
		_sound("block", 1.38, -9.0)
		pin_struck.emit()
	else:
		var pitch := 1.21 if fx.style == "needle" else (0.87 if fx.kind in ["break", "enemy"] else 1.0)
		_sound(key, pitch, -9.0 if key == "heal" else -4.5)
	var sprite := fx.target.get_ref() as Sprite3D
	if not sprite or not sprite.is_visible_in_tree():
		return
	var id := sprite.get_instance_id()
	if _reactions.has(id):
		_pose(_reactions[id], 1.0)
	var direction: Vector2 = fx.from.direction_to(fx.to)
	var strength := 9.0 if fx.kind == "break" else (2.5 if fx.kind == "block" else 5.5)
	var kick := Vector2(direction.x, -direction.y * 0.45 + 0.36) * strength
	if fx.kind == "heal" or fx.style == "pin":
		kick = Vector2.ZERO
	_reactions[id] = {"target": fx.target, "base": sprite.offset, "kick": kick,
		"tint": sprite.modulate, "flash": Color(COLORS[fx.kind]) * 1.65, "age": 0.0,
		"duration": 0.20 if fx.kind == "break" else 0.145}
	_pose(_reactions[id], 0.0)


func _process(delta: float) -> void:
	for id: int in _reactions.keys():
		var r: Dictionary = _reactions[id]
		r.age += delta
		_pose(r, minf(1.0, r.age / r.duration))
		if r.age >= r.duration:
			_reactions.erase(id)
	for fx: Dictionary in _active:
		var t: float = fx.age
		fx.age += delta
		if t <= 0.0 and fx.age > 0.0 and fx.kind != "heal" and fx.style != "pin":
			var light: bool = fx.style in ["shot", "needle"]
			_sound("swing", 1.56 if light else (0.83 if fx.style == "hook" else 1.0), -11.0)
		if t < fx.contact and fx.age >= fx.contact:
			_contact(fx)
	# 不同武器飞行时间不同，后发的刀可能先退场。
	for i: int in range(_active.size()-1, -1, -1):
		if _active[i].age >= LIFE + _active[i].contact - PAUSE:
			_active.remove_at(i)
	queue_redraw()
	set_process(not _active.is_empty() or not _reactions.is_empty())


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


func _trail(fx: Dictionary, t: float, color: Color) -> void:
	var start: Vector2 = fx.from
	var p: Vector2 = fx.to
	var axis := start.direction_to(p)
	var n := axis.orthogonal()
	var f := clampf(1.0 + t / float(fx.contact), 0.0, 1.0)
	var fade := 1.0 - smoothstep(0.014, 0.14, t)
	if fx.style == "pin":
		return
	if fx.style == "heal":
		if t < 0.0:
			draw_arc(p, 17 + 21 * (1.0-f), -PI * f, PI * f, 18, Color(color, f), 3.0)
		return
	if fx.style in ["shot", "needle"]:
		if t >= 0:
			return
		var bow: bool = fx.style == "shot"
		var tip := start.lerp(p, f) + Vector2.UP * sin(PI*f) * (20 if bow else 4)
		var tail := tip - axis * minf(42.0 if bow else 26.0, start.distance_to(tip))
		draw_line(tail - axis * 20, tip, Color(color, 0.4), 6.0)
		draw_line(tail, tip, Color.WHITE, 2.5)
		if bow:
			draw_colored_polygon(PackedVector2Array([tip,tip-axis*13+n*6,tip-axis*13-n*6]), color)
			draw_line(tail,tail+axis*9,color,7.0)
		return
	if fx.style == "thrust":
		var tip := start.lerp(p, f) + axis * minf(25, maxf(0,t*490))
		draw_line(start.lerp(tip, 1.0-0.86*fade), tip, Color(color, fade*0.65), 10.0*fade)
		draw_line(start.lerp(tip, 0.39), tip, Color(Color.WHITE,fade), 3.0*fade)
		return
	# 用刀尖绕手腕扫过的弧线画刀背和刃光。钩手反向收钩，弧线更紧。
	var hook: bool = fx.style == "hook"
	var reach := minf(87, start.distance_to(p)*0.8)
	var sweep := (-1 if hook else 1) * (-1 if axis.x < 0 else 1)
	var head := lerpf(-1.48, 0.0, f*f) + clampf(t*15.0, 0, 0.98)
	var arc := PackedVector2Array()
	var glint := PackedVector2Array()
	for i: int in 13:
		var v := i / 12.0
		var a := (head - (1.64 if hook else 1.32) * (1.0-v) * f) * sweep
		var spoke := axis.rotated(a)
		var point := p - axis * reach + spoke * reach
		arc.append(point)
		glint.append(point + spoke * sin(v*PI) * 5.0)
	draw_polyline(arc, Color(color, 0.38*fade), 14.0*fade)
	draw_polyline(glint, Color(color, fade), 6.0*fade)
	draw_polyline(arc, Color(Color.WHITE, fade), 2.4*fade)


func _draw() -> void:
	for fx: Dictionary in _active:
		if fx.age < 0.0:
			continue
		var t := float(fx.age) - float(fx.contact)
		var p: Vector2 = fx.to
		var color: Color = COLORS[fx.kind]
		var heavy: bool = fx.kind == "break"
		var heal: bool = fx.kind == "heal"
		var repair: bool = fx.style == "pin"
		if t < 0.135:
			_trail(fx, t, color)
		if t < 0 or t >= 0.295:
			continue
		var u := clampf((t - 0.035) / 0.26, 0.0, 1.0)
		var fade := 1.0 - u
		if heal or fx.kind == "block" or heavy:
			draw_arc(p, 20 + (1.0 - fade*fade) * (63 if heavy else 43), 0, TAU, 30, Color(color,fade), 5 * fade)
		if not heal and not repair and t < 0.15 and not p.is_equal_approx(fx.from):
			var aim: Vector2 = fx.from.direction_to(p)
			var flash := 1.0 - smoothstep(0.025, 0.16, t)
			var length := (93 if heavy else 54) * flash
			for dir: Vector2 in [aim, aim.orthogonal()] if heavy else [aim]:
				var blade := dir.rotated(-0.55 if fx.style == "blade" else 0.0) * length
				var width := blade.orthogonal() * 0.12
				draw_colored_polygon(PackedVector2Array([p-blade, p+width, p+blade, p-width]), color)
				draw_line(p-blade, p+blade, Color.WHITE, 4*flash)
		for i: int in range(14 if heavy else 7):
			var dir := Vector2.from_angle(i * 2.4)
			var end := p + dir * (10 + (52 + (i % 4)*11) * u) + Vector2(0, (-65 if heal else 35)*u*u)
			draw_line(end - dir * fade * 15, end, Color(color,fade), fade * 5)

	# 同一帧的刀光、火花都画完后再写字，防止追击特效盖住主击数字。
	if _active.is_empty():
		return
	_layout_captions()
	for fx: Dictionary in _active:
		if fx.age < fx.contact:
			continue
		var alpha := clampf((LIFE - PAUSE + fx.contact - fx.age) / 0.16, 0.0, 1.0)
		var at := _caption_position(fx, float(fx.age) - float(fx.contact))
		var size: int = fx.font_size
		draw_string_outline(_font, at, fx.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size, OUTLINE, Color(0.06, 0.05, 0.09, alpha))
		draw_string(_font, at, fx.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(COLORS[fx.kind], alpha))
