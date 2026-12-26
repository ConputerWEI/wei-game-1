extends RefCounted
## 山门会武。a 为起手胸点，b 为受招胸点，t 以接触为零，单位为秒。
## 横扫传正前一格的 b，一次画完三格。卸力原地起袖时可以传 a == b。
const GOLD := Color("#ecab48")
const COPPER := Color("#bd7038")
const JADE := Color("#79cfb1")
const TEAL := Color("#499b92")
const SILK := Color("#fff2cf")
const N := 17


static func cast(c: Control, kind: String, a: Vector2, b: Vector2, t: float) -> void:
	if t > -0.16 and t < 0.32:
		var delta: Vector2 = b - a
		var side: float = -1.0 if delta.x < 0.0 else 1.0
		c.draw_set_transform(b, 0.0, Vector2(side, 1))
		match kind:
			"sweep":
				if not delta.is_zero_approx():
					_sweep(c, delta, b, t)
			"ward":
				_ward(c, t)
			"join":
				_join(c, t)
	c.draw_set_transform(Vector2.ZERO)


static func _sweep(c: Control, delta: Vector2, b: Vector2, t: float) -> void:
	# 贴近正面的一段亮，左右两翼随棍梢走。靠外沿时只裁笔程，不挪动击点。
	var column: bool = absf(delta.y) > absf(delta.x)
	var from := Vector2(-47, -80)
	var mid := Vector2(3, 4)
	var to := Vector2(-47, 88)
	var inset := Vector2(-9, 0)
	var first: float = clampf((268.0 - b.y + 80.0) / 168.0, 0.0, 1.0)
	var last: float = clampf((926.0 - b.y + 80.0) / 168.0, 0.0, 1.0)
	if column:
		var facing: float = signf(delta.y)
		from = Vector2(-142, 8 - 21 * facing)
		mid = Vector2(0, 8 + 21 * facing)
		to = Vector2(142, 8 - 21 * facing)
		inset = Vector2(0, -7 * facing)
		first = clampf((93.0 - b.x + 142.0) / 284.0, 0.0, 1.0)
		last = clampf((1827.0 - b.x + 142.0) / 284.0, 0.0, 1.0)
	var head: float = smoothstep(-0.16, 0.035, t)
	var tail: float = smoothstep(-0.041, 0.215, t)
	var alpha: float = smoothstep(-0.16, -0.068, t) * (1.0 - smoothstep(0.018, 0.215, t))
	_ribbon(c, from, mid, to, maxf(first, tail), minf(last, head), 9, GOLD, alpha)
	_ribbon(c, from + inset, mid + inset, to + inset,
			maxf(first, tail + 0.045), minf(last, head - 0.12), 3.5, COPPER, alpha * 0.82)
	if t >= 0.0 and t < 0.115:
		var contact: Vector2 = from * 0.25 + mid * 0.5 + to * 0.25
		_chip(c, contact, Vector2(14, 5), t / 0.115, GOLD)
		_chip(c, contact, Vector2(6, -7), t / 0.115, SILK)


static func _ward(c: Control, t: float) -> void:
	# 袖缘先兜住，再反卷进肘弯。上方留开，胸口以下才显出袖底的深青。
	var lift: float = smoothstep(-0.16, 0.055, t)
	var back: float = smoothstep(-0.028, 0.218, t)
	var gain: float = smoothstep(-0.16, -0.072, t) * (1.0 - smoothstep(0.03, 0.22, t))
	_ribbon(c, Vector2(-42, -6), Vector2(-25, 41), Vector2(33, 15),
			back, lift, 11, JADE, gain)
	_ribbon(c, Vector2(-46, 3), Vector2(-20, 48), Vector2(28, 22),
			back + 0.04, lift - 0.13, 3.5, TEAL, gain)
	var turn: float = smoothstep(-0.016, 0.143, t)
	var fold: float = smoothstep(0.089, 0.31, t)
	_ribbon(c, Vector2(32, 16), Vector2(42, -9), Vector2(-10, 5),
			fold, turn, 6.5, JADE, 0.94 * (1.0 - fold))


static func _join(c: Control, t: float) -> void:
	# 两位各占一侧，锋线在胸口下方交会。辅锋略迟收，留出交叉的一瞬。
	var gain: float = smoothstep(-0.15, -0.061, t) * (1.0 - smoothstep(0.035, 0.20, t))
	_ribbon(c, Vector2(-66, 34), Vector2(-4, 11), Vector2(58, -21),
			smoothstep(-0.02, 0.20, t), smoothstep(-0.146, 0.044, t), 6.5, JADE, gain)
	_ribbon(c, Vector2(66, 34), Vector2(4, 11), Vector2(-58, -21),
			smoothstep(0.012, 0.24, t), smoothstep(-0.108, 0.038, t), 7, GOLD,
			smoothstep(-0.11, -0.03, t) * (1.0 - smoothstep(0.052, 0.24, t)))
	if t >= 0.0 and t < 0.135:
		_chip(c, Vector2(0, 7), Vector2(-11, 10), t / 0.135, JADE)
		_chip(c, Vector2(0, 7), Vector2(11, 10), t / 0.135, GOLD)
		_chip(c, Vector2(0, 7), Vector2(1, -10), t / 0.135, SILK)


static func _ribbon(c: Control, a: Vector2, ctrl: Vector2, b: Vector2,
		tail: float, head: float, width: float, tint: Color, power: float) -> void:
	if head - tail < 0.045 or power < 0.035:
		return
	# 用曲线的法向分开笔腹和锋线，两端渐细。收势只缩短笔迹，不缩放角色。
	var body := PackedVector2Array()
	var edge := PackedVector2Array()
	var shades := PackedColorArray()
	body.resize(2 * N)
	edge.resize(N)
	shades.resize(2 * N)
	for i: int in N:
		var f: float = float(i) / (N - 1)
		var u: float = lerpf(tail, head, f)
		var p: Vector2 = a.lerp(ctrl, u)
		var q: Vector2 = ctrl.lerp(b, u)
		var point: Vector2 = p.lerp(q, u)
		var normal: Vector2 = (q - p).orthogonal().normalized()
		var weight: float = sin(PI * f) * (0.68 + 0.53 * f)
		var span: Vector2 = normal * (0.20 + width * weight * power)
		var j: int = 2 * N - 1 - i
		body[i] = point + span * 0.29
		body[j] = point - span * 0.71
		shades[i] = Color(tint, power * (0.35 + weight * 0.62))
		shades[j] = Color(tint, power * 0.14)
		edge[i] = body[i]
	c.draw_polygon(body, shades)
	c.draw_polyline(edge, Color(tint.lerp(SILK, 0.59), power), minf(2.8, width * 0.5), true)


static func _chip(c: Control, origin: Vector2, vector: Vector2, u: float, tint: Color) -> void:
	var tip: Vector2 = origin + vector * (1.0 + u * 0.55)
	var foot: Vector2 = origin + vector * (1.5 * u)
	var side: Vector2 = vector.orthogonal().normalized() * (2.7 - 2.4 * u)
	var shoulder: Vector2 = foot.lerp(tip, 0.32)
	c.draw_colored_polygon(PackedVector2Array([foot, shoulder + side, tip, shoulder - side]),
			Color(tint, 1.0 - u))
