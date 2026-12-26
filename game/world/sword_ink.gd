extends RefCounted
## 守钟四式。a、b 取前踏前的胸口，t 以接触为零，单位为秒。

const SILK := Color("#fff8dd")
const WHITE := Color("#edf3ef")
const JADE := Color("#80d9c7")
const RAIN := Color("#aed6f1")
const GOLD := Color("#ffb74e")
const N := 14


static func cut(c: CanvasItem, id: String, a: Vector2, b: Vector2, t: float, broken: bool) -> void:
	if t < -0.14 or t >= 0.36 or a.is_equal_approx(b):
		return
	var d: Vector2 = b - a
	var column: bool = absf(d.y) > absf(d.x)
	var side: float = signf(d.y if column else d.x)
	# 同列时剑从肩外走，避开前排的脸。横向只翻转左右，斜撩始终往上。
	if column:
		c.draw_set_transform(b + Vector2(-35.0 * side, 0), side * PI * 0.5, Vector2(0.68, 0.60))
	else:
		c.draw_set_transform(b + Vector2(0, 3), 0.0, Vector2(side, 1))
	var tint: Color = WHITE
	match id:
		"skill_guifan":
			tint = JADE
			# 沉腕走下弦，随后翻腕，从敌身外向里兜回。
			_edge(c, Vector2(-90, 0), Vector2(44, -5), 23, 10, JADE, t, 0.17)
			_edge(c, Vector2(-67, 17), Vector2(33, 11), 14, 3, JADE, t - 0.024, 0.14)
			_edge(c, Vector2(44, 18), Vector2(-64, 10), -19, 8, JADE, t - 0.102, 0.205)
		"skill_boyu":
			tint = RAIN
			_edge(c, Vector2(-76, 43), Vector2(50, -21), 1, 8, RAIN, t, 0.155)
			_edge(c, Vector2(-68, 46), Vector2(31, 0), 5, 3, RAIN, t - 0.02, 0.14)
			_drops(c, t)
		"skill_koumen":
			tint = GOLD
			_palm(c, t)
		_:
			_edge(c, Vector2(-77, 9), Vector2(34, 6), -8, 6, WHITE, t * 1.4, 0.155)
			_edge(c, Vector2(-58, 13), Vector2(18, 11), -4, 2, WHITE, t * 1.4 - 0.012, 0.11)
	if t >= 0.0:
		if column:
			c.draw_set_transform(b + Vector2(-23.0 * side, 2), side * PI * 0.5, Vector2(0.75, 0.75))
		_contact(c, t, tint, broken, column)
	c.draw_set_transform(Vector2.ZERO)


## 单笔分锋。笔尖先到，笔根随后追上。两边共用同一组横坐标，反向收剑也不会交叉。
static func _edge(c: CanvasItem, start: Vector2, end: Vector2, bow: float, width: float,
		tint: Color, t: float, life: float) -> void:
	if t <= -0.116 or t >= life:
		return
	var head: float = smoothstep(-0.116, 0.044, t)
	var tail: float = smoothstep(-0.037, life, t)
	var alpha: float = smoothstep(-0.116, -0.048, t) * (1.0 - smoothstep(0.016, life, t))
	if head - tail < 0.035 or alpha < 0.035:
		return
	var band := PackedVector2Array()
	var colors := PackedColorArray()
	var ridge := PackedVector2Array()
	band.resize(2 * N)
	colors.resize(2 * N)
	ridge.resize(N)
	var split: float = -1.0 if bow < 0.0 else 1.0
	for i: int in N:
		var f: float = float(i) / (N - 1)
		var u: float = lerpf(tail, head, f)
		var at: Vector2 = start.lerp(end, u)
		at.y += 4.0 * bow * u * (1.0 - u)
		var pressure: float = sin(PI * f) * (0.6 + 0.65 * f)
		var bias: float = split * (0.16 + width * pressure * alpha)
		var j: int = 2 * N - 1 - i
		band[i] = at + Vector2(0, bias * 0.24)
		band[j] = at - Vector2(0, bias * 0.76)
		colors[i] = Color(tint, alpha * (0.32 + 0.68 * pressure))
		colors[j] = Color(tint, alpha * 0.12)
		ridge[i] = band[i]
	c.draw_polygon(band, colors)
	c.draw_polyline(ridge, Color(tint.lerp(SILK, 0.70), alpha * 0.94), minf(2.6, width * 0.52), true)


static func _drops(c: CanvasItem, t: float) -> void:
	# 撩开的雨珠随刃抛起，然后下坠。最靠近脸的两滴只升到肩下。
	for i: int in 6:
		var u: float = (t + 0.055 - 0.012 * i) / 0.215
		if u <= 0.0 or u >= 1.0:
			continue
		var x: float = -56.0 + 15.0 * i + u * (18.0 + 2.0 * i)
		var y: float = 32.0 - 5.0 * i - (74.0 + 8.0 * (i % 3)) * u + 85.0 * u * u
		var tip := Vector2(x, y)
		var tail := Vector2(-4, 9.0 - u * 13.0)
		var alpha: float = 1.0 - smoothstep(0.35, 1.0, u)
		_fleck(c, tip, tail, 2.2, Color(RAIN, alpha))


static func _palm(c: CanvasItem, t: float) -> void:
	# 两道贴腕劲线，到胸前急停。掌沿只向前送一寸，余力分上下两股。
	_edge(c, Vector2(-60, 0), Vector2(5, 3), 2, 6, GOLD, t * 1.6, 0.126)
	_edge(c, Vector2(-51, 17), Vector2(2, 9), -2, 4, GOLD, t * 1.6, 0.108)
	if t < -0.052 or t >= 0.16:
		return
	var press: float = smoothstep(-0.052, 0.008, t)
	var release: float = smoothstep(0.0, 0.16, t)
	var x: float = -24.0 + 25.0 * press + 12.0 * release
	var alpha: float = press * (1.0 - release)
	var top := Vector2(x - 8, -10)
	var heel := Vector2(x - 10, 22)
	var palm := Vector2(x + 4, 4)
	c.draw_colored_polygon(PackedVector2Array([
		top, Vector2(x + 2, -5), palm, Vector2(x + 1, 14), heel,
		Vector2(x - 4, 7), Vector2(x - 5, 0)]), Color(GOLD, alpha))
	c.draw_polyline(PackedVector2Array([top, palm, heel]), Color(SILK, alpha), 2.7, true)
	_fleck(c, palm + Vector2(10, 0), Vector2(15, -8), 3, Color(GOLD, alpha))
	_fleck(c, palm + Vector2(8, 5), Vector2(12, 12), 2.6, Color(GOLD, alpha))


static func _contact(c: CanvasItem, t: float, tint: Color, broken: bool, column: bool) -> void:
	# 接触是一枚短楔。破架再迸出三片朱金碎屑，不画整圈闪光。
	if t < 0.098:
		var k: float = t / 0.098
		var hit := Vector2(k * 9.0, 2)
		_fleck(c, hit - Vector2(4, 0), Vector2(17, -6), 7 if broken else 5, Color(tint, 1.0 - k))
		_fleck(c, hit + Vector2(2, -6), Vector2(-5, 17), 3.5, Color(SILK, 1.0 - k))
	if broken and t < 0.22:
		var u: float = t / 0.22
		for i: int in 3:
			var x: float = (14.0 + 11.0 * i) * u + 7.0
			var y: float = 5.0 + (i - 1) * 32.0 * u + 19.0 * u * u
			if column:
				y = 8.0 + y * 0.58
			var hue: Color = Color("#ec7041") if i == 1 else Color("#ffd081")
			_fleck(c, Vector2(x, y), Vector2(9, (i - 1) * 7), 3.1, Color(hue, 1.0 - u))


static func _fleck(c: CanvasItem, p: Vector2, reach: Vector2, width: float, color: Color) -> void:
	var n: Vector2 = reach.orthogonal().normalized() * width
	c.draw_colored_polygon(PackedVector2Array([
		p, p + reach * 0.28 + n, p + reach, p + reach * 0.28 - n]), color)
