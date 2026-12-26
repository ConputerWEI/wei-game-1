extends RefCounted
## 传入两人胸点与相对命中秒数。只绘制当前帧，名称、伤害和存档键均由调用方处理。

const JADE := Color("#55d2bd")
const ICE := Color("#edfff7")
const FOAM := Color("#b3f7de")
const OCHRE := Color("#e07828")
const GOLD := Color("#ffc551")
const SILK := Color("#fff7cb")
const BLUE := Color("#729cde")
const SNOW := Color("#f5faff")


static func cast(c: Control, kind: String, a: Vector2, b: Vector2, t: float) -> void:
	if t <= -0.20 or t >= 0.34 or a.distance_squared_to(b) < 1.0:
		return
	match kind:
		"sword":
			_sword(Brush.new(c, a, b), t)
		"palm":
			_palm(Brush.new(c, a, b), t)
		"finger":
			_finger(Brush.new(c, a, b), t)


class Brush:
	var canvas: Control
	var origin: Vector2
	var hit: Vector2
	var aim: Vector2
	var side: Vector2
	var span: float
	var faces: Array[Rect2]

	func _init(c: Control, a: Vector2, b: Vector2) -> void:
		canvas = c
		span = a.distance_to(b)
		aim = (b - a) / span
		# 横向弧线压低，纵向改走肩外。俯视同列时把两人之间的劲线让到同一侧。
		var flip: float = -1.0 if aim.x < 0.0 else 1.0
		side = Vector2(-aim.y, aim.x) * flip
		var shift := Vector2(side.x * 34.0 * smoothstep(0.30, 0.82, absf(aim.y)), 5)
		origin = a + shift
		hit = b + shift
		faces = [Rect2(a - Vector2(25, 80), Vector2(50, 68)),
				Rect2(b - Vector2(25, 80), Vector2(50, 68))]

	# 只在笔触触及面部区域时裁去相交部分。水平行气通常直接提交，不改画布变换。
	func paint(points: PackedVector2Array, tone: Color, first: int = 0) -> void:
		var bounds := Rect2(points[0], Vector2.ZERO)
		for point: Vector2 in points:
			bounds = bounds.expand(point)
		for i: int in range(first, faces.size()):
			var guard: Rect2 = faces[i]
			if not bounds.intersects(guard):
				continue
			if guard.encloses(bounds):
				return
			var mask := PackedVector2Array([guard.position, Vector2(guard.end.x, guard.position.y),
					guard.end, Vector2(guard.position.x, guard.end.y)])
			for piece: PackedVector2Array in Geometry2D.clip_polygons(points, mask):
				if piece.size() >= 3 and not Geometry2D.triangulate_polygon(piece).is_empty():
					paint(piece, tone, i + 1)
			return
		canvas.draw_colored_polygon(points, tone)

	# 一笔两端收尖，沿弦长单调推进。前后两缘共用采样位置，短距离也不打结。
	func stroke(p: Vector2, q: Vector2, bow: Vector2, width: float, tone: Color) -> void:
		if tone.a < 0.025 or p.distance_squared_to(q) < 4.0:
			return
		var normal := (q - p).orthogonal().normalized()
		var bend := normal * normal.dot(bow)
		var count: int = 9 if bend.length_squared() > 0.5 else 3
		var points := PackedVector2Array()
		points.resize(2 * count)
		points[0] = p
		points[count] = q
		for i: int in range(1, count):
			var u: float = float(i) / count
			var k: float = 4.0 * u * (1.0 - u)
			var mid := p.lerp(q, u) + bend * k
			var w := normal * width * k * (0.27 + 0.46 * u)
			points[i] = mid + w
			points[2 * count - i] = mid - w
		paint(points, tone)


static func _sword(p: Brush, t: float) -> void:
	# 沉腕蓄弧，刃光先至，折回的薄锋沿原切口晚半拍收掉。
	var d := p.aim
	var n := p.side
	var u: float = clampf((t + 0.20) / 0.20, 0.0, 1.0)
	var fade: float = smoothstep(-0.20, -0.11, t) * (1.0 - smoothstep(0.014, 0.19, t))
	var tail: float = smoothstep(-0.055, 0.165, t)
	var tip := p.origin.lerp(p.hit, u * u) + d * (33.0 * smoothstep(0.0, 0.085, t))
	var root := p.origin.lerp(p.hit, tail) + n * (8.0 + 10.0 * tail)
	var bend := n * minf(40.0, p.span * 0.20) * fade
	p.stroke(root, tip, bend, 19.0, Color(JADE, fade * 0.56))
	p.stroke(root + n * 2.0, tip, bend + n * 3.0, 6.0, Color(ICE, fade))
	p.stroke(root - n * 8.0, tip - d * 8.0, bend * 0.55, 3.0, Color(FOAM, fade * 0.87))
	var sweep: float = smoothstep(-0.065, 0.034, t) * (1.0 - smoothstep(0.062, 0.235, t))
	var cut := tip + d * (7.0 * sweep)
	var low := cut - d * 44.0 + n * 38.0
	var high := cut + d * 6.0 - n * 30.0
	p.stroke(low, high, d * 19.0, 12.0, Color(JADE, sweep * 0.80))
	p.stroke(low, high, d * 22.0, 4.8, Color(ICE, sweep))
	_splinters(p, t, FOAM, 5, 0.31)


static func _palm(p: Brush, t: float) -> void:
	# 掌根先送，掌沿压平，金色掌风分前后两层向外撑开。
	var d := p.aim
	var n := p.side
	var u: float = clampf((t + 0.20) / 0.20, 0.0, 1.0)
	var power: float = smoothstep(-0.20, -0.09, t)
	var front := p.origin.lerp(p.hit, u * u) + d * (16.0 * smoothstep(0.0, 0.11, t))
	var root := p.origin.lerp(p.hit, smoothstep(-0.075, 0.096, t))
	var glow: float = power * (1.0 - smoothstep(0.0, 0.14, t))
	p.stroke(root, front, n * 3.0, 23.0, Color(OCHRE, 0.54 * glow))
	p.stroke(root + n * 5.0, front, n * 3.0, 7.0, Color(GOLD, glow))
	for i: int in 2:
		var age: float = t - i * 0.048
		var spread: float = smoothstep(-0.018, 0.20, age)
		var alpha: float = power * (1.0 - smoothstep(0.025, 0.22, age)) * (1.0 - 0.38 * i)
		var center := front + d * (27.0 * spread - i * 17.0)
		var reach: float = 10.0 + power * 15.0 + spread * 22.0 - 5.0 * i
		var bend := d * (13.0 + spread * 13.0)
		var q := center - bend - n * (reach * 0.83)
		var r := center - bend + n * reach
		p.stroke(q, r, bend, 17.0 - i * 7.0, Color(GOLD, 0.90 * alpha))
		p.stroke(q, r, bend + d * 4.0, 5.0, Color(SILK, alpha))
	_splinters(p, t, GOLD, 7, 0.34)


static func _finger(p: Brush, t: float) -> void:
	# 两缕短气收于指尖，穿行段只有一线，击点炸开后迅速断尾。
	var d := p.aim
	var n := p.side
	var start := p.origin + d * minf(31.0, p.span * 0.25)
	var gather: float = smoothstep(-0.20, -0.095, t) * (1.0 - smoothstep(-0.078, -0.018, t))
	for s: int in [-1, 1]:
		var wing := n * s
		p.stroke(p.origin + wing * 14.0, start, wing * 3.0, 4.0, Color(SNOW, gather))
	var tip := start.lerp(p.hit, clampf((t + 0.096) / 0.096, 0.0, 1.0))
	tip += d * (34.0 * smoothstep(0.0, 0.046, t))
	var tail := start.lerp(tip, smoothstep(-0.018, 0.102, t))
	var flash: float = 1.0 - smoothstep(0.018, 0.105, t)
	p.stroke(tail, tip, Vector2.ZERO, 8.0, Color(BLUE, 0.72 * flash))
	p.stroke(tail, tip, Vector2.ZERO, 3.6, Color(SNOW, flash))
	var dot_alpha: float = smoothstep(-0.17, -0.09, t) * (1.0 - smoothstep(0.0, 0.082, t))
	p.stroke(tip - d * 13.0, tip + d * 4.0, Vector2.ZERO, 7.0, Color(SNOW, dot_alpha))
	_splinters(p, t, SNOW, 3, 0.225)


static func _splinters(p: Brush, t: float, hue: Color, count: int, life: float) -> void:
	if t < 0.0 or t >= life:
		return
	var burst: float = 1.0 - smoothstep(0.0, 0.090, t)
	var core := p.hit + p.aim * 4.0
	p.stroke(core - p.aim * 12.0, core + p.aim * 20.0, Vector2.ZERO, 12.0, Color(SILK, burst))
	p.stroke(core - p.side * 11.0, core + p.side * 16.0, Vector2.ZERO, 5.0, Color(SNOW, burst))
	for i: int in count:
		var u: float = minf(1.0, t / life * (1.0 + (i % 3) * 0.14))
		var angle: float = (float(i) / (count - 1) - 0.5) * 2.36
		var ray := p.aim * cos(angle) + p.side * sin(angle)
		var speed: float = 42.0 + (i * 17 % 31)
		var q := core + ray * (5.0 + speed * u * (2.0 - u)) + Vector2.DOWN * (24.0 * u * u)
		var tip := q + ray * ((16.0 + i % 3 * 4.0) * (1.0 - u))
		p.stroke(q, tip, Vector2.ZERO, 4.5 - 2.0 * u, Color(hue, 1.0 - u * u))
