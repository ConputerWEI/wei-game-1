extends RefCounted
## 传入当帧胸点。相对命中秒数为零时枪锋或针尖到达，双方共用同一套出手。

const INK := Color("#36212a")
const ASH := Color("#bd7641")
const BRASS := Color("#f6b854")
const RED := Color("#c62622")
const SCARLET := Color("#ff5831")
const STEEL := Color("#7396aa")
const WHITE := Color("#fff9df")
const PINE := Color("#216b60")
const MINT := Color("#91f0ca")


static func cast(c: Control, kind: String, a: Vector2, b: Vector2, t: float) -> void:
	if t <= -0.20 or t >= 0.34 or a.distance_squared_to(b) < 1.0:
		return
	match kind:
		"spear":
			_spear(Pen.new(c, a, b), t)
		"needle":
			_needle(Pen.new(c, a, b), t)


class Pen:
	var canvas: Control
	var origin: Vector2
	var axis: Vector2
	var side: Vector2
	var span: float
	var rise: float

	func _init(c: Control, a: Vector2, b: Vector2) -> void:
		canvas = c
		span = a.distance_to(b)
		axis = (b - a) / span
		side = Vector2(-axis.y, axis.x) * (-1.0 if axis.x < 0.0 else 1.0)
		# 两张脸在横向法线上的投影上界相同。竖刺借肩外的空隙，斜刺收窄上侧笔锋。
		var guard: float = 25.0 * absf(side.x) - 12.0 * side.y
		var offset: float = maxf(5.0, guard + 10.0)
		rise = minf(1.0, (offset - guard - 1.0) / 16.0)
		origin = a + side * offset

	func at(x: float, y: float) -> Vector2:
		return origin + axis * x + side * (y * rise if y < 0.0 else y)

	func bar(x: float, end: float, y: float, width: float, tone: Color) -> void:
		canvas.draw_line(at(x, y), at(end, y), tone, width, true)

	# 分色的双尖笔触，长边沿兵器轴，刃、针和余光共用。
	func edge(x: float, end: float, y: float, radius: float, tone: Color) -> void:
		var shoulder: float = lerpf(x, end, 0.29)
		canvas.draw_colored_polygon(PackedVector2Array([
				at(x,y), at(shoulder,y-radius), at(end,y), at(shoulder,y+radius)]), tone)


static func _spear(p: Pen, t: float) -> void:
	var alpha: float = smoothstep(-0.20, -0.126, t) * (1.0 - smoothstep(0.104, 0.30, t))
	if alpha < 0.02:
		return
	var drive: float = smoothstep(-0.136, 0.0, t)
	var pull: float = smoothstep(0.047, 0.272, t)
	var rest: float = minf(52.0, p.span * 0.54)
	var reach: float = minf(p.span, 153.0)
	var tip: float = rest + (reach - rest) * (drive - pull)
	tip += 10.0 * (1.0 - smoothstep(-0.20, -0.136, t))
	var socket: float = tip - 24.0
	var rear: float = maxf(-35.0, tip - 168.0)
	# 白蜡杆只送到手臂可及处。长距离由同方向的枪芒补足，朱缨仍系在真枪上。
	var extra: float = p.span - reach
	if extra > 2.0 and t > -0.135 and t < 0.106:
		var thrust: float = 1.0 - smoothstep(0.006, 0.106, t)
		var point: float = tip + extra * drive
		var tail: float = lerpf(tip - 6.0, point - 9.0, 1.0 - thrust)
		p.edge(tail, point, 0, 6.0, Color(BRASS, 0.48 * thrust))
		p.edge(tail, point, 0, 2.6, Color(WHITE, thrust))
		p.edge(point - 20, point, 0, 5.0, Color(WHITE, thrust * drive))
	p.bar(rear, socket + 5, 0, 6.0, Color(INK, alpha))
	p.bar(rear + 1, socket + 4, -0.5, 3.5, Color(ASH, alpha))
	p.bar(rear + 2, socket, -1.5, 1.2, Color(BRASS, alpha))
	p.edge(socket - 3, tip, 0, 7.0, Color(INK, alpha))
	p.edge(socket - 1, tip, 0, 5.6, Color(STEEL, alpha))
	p.edge(socket, tip, -1.4, 3.0, Color(WHITE, alpha))
	# 枪停后缨丝仍往前甩，回抽时再垂落。每绺沿轴单调铺开，换向不会缠结。
	var whip: float = smoothstep(-0.012, 0.066, t) - smoothstep(0.066, 0.20, t)
	_tassel(p, socket, 35.0 - 17.0 * whip, -8.0 - 5.0 * whip, 2.8, Color(RED, alpha))
	_tassel(p, socket, 46.0 - 25.0 * whip, 16.0 - 9.0 * drive + 17.0 * whip, 4.0, Color(RED, alpha))
	_tassel(p, socket, 31.0 - 10.0 * whip, 10.0 - 8.0 * drive + 12.0 * whip, 2.3, Color(SCARLET, alpha))
	p.bar(socket - 3.5, socket + 2.0, 0, 9.0, Color(BRASS, alpha))
	if t >= 0.0 and t < 0.164:
		var u: float = t / 0.164
		var x: float = p.span + 26.0 * u
		p.edge(x - 9.0, x + 23.0, 0, 5.6, Color(WHITE, 1.0 - u))
		p.edge(x - 3.0, x + 13.0, -4.0 - 9.0 * u, 2.3, Color(BRASS, 1.0 - u))
		p.edge(x - 6.0, x + 8.0, 6.0 + 15.0 * u, 2.8, Color(SCARLET, 1.0 - u))


static func _tassel(p: Pen, x: float, length: float, drop: float, w: float, tone: Color) -> void:
	var mid: float = drop * 0.58
	var fold: float = drop * 0.66
	p.canvas.draw_colored_polygon(PackedVector2Array([
			p.at(x + 1, 0), p.at(x - length * 0.32, mid - w),
			p.at(x - length * 0.71, fold - w * 0.72), p.at(x - length, drop),
			p.at(x - length * 0.70, fold + w * 0.54), p.at(x - length * 0.32, mid + w)]), tone)


static func _needle(p: Pen, t: float) -> void:
	# 松青绕柄，一枚金针。针尾拖两段短光，区别于贯穿全程的指劲。
	var alpha: float = smoothstep(-0.20, -0.14, t) * (1.0 - smoothstep(0.054, 0.17, t))
	var flight: float = clampf((t + 0.154) / 0.154, 0.0, 1.0)
	var seat: float = smoothstep(0.0, 0.064, t)
	var head: float = lerpf(minf(31.0, p.span * 0.44), p.span, flight)
	var tail: float = head - 32.0 + seat * 13.0
	if alpha > 0.02:
		var wake: float = alpha * smoothstep(0.0, 0.32, flight) * (1.0 - seat)
		if wake > 0.02:
			var streak: float = minf(60.0, p.span * 0.27)
			p.edge(tail, tail - streak, 0, 2.3, Color(MINT, wake * 0.85))
			p.edge(tail - 7.0, tail - streak - 17.0, 4.0, 1.4, Color(WHITE, wake * 0.65))
		p.edge(tail, head, 0, 2.8, Color(BRASS, alpha))
		p.bar(tail + 7.0, head, -0.5, 1.7, Color(WHITE, alpha))
		p.bar(tail, tail + 10, 0, 5.5, Color(PINE, alpha))
		p.bar(tail + 1, tail + 8, -1, 2.0, Color(MINT, alpha))
		p.bar(tail + 8, tail + 10, 0, 5.5, Color(BRASS, alpha))
	if t < 0.0 or t >= 0.265:
		return
	# 入穴时一星凝住，青金两瓣先分开再收回同一点。
	var close: float = smoothstep(0.043, 0.248, t)
	var radius: float = (6.0 + 9.0 * seat) * (1.0 - close)
	var light: float = 1.0 - smoothstep(0.112, 0.265, t)
	if radius > 1.0:
		for s: int in [-1, 1]:
			var y: float = radius * s
			p.edge(p.span - radius * 0.52, p.span + radius * 0.52, y * 0.74,
					radius * 0.24, Color(MINT, light))
			p.edge(p.span + y * 0.38, p.span + y * 1.33, 0, radius * 0.20, Color(BRASS, light))
	p.canvas.draw_circle(p.at(p.span, 0), 3.6 + 2.0 * (1.0 - seat), Color(WHITE, light), true, -1.0, true)
