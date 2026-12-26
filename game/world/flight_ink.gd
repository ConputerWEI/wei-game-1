extends RefCounted
## 折檐步离地与落地的风痕。
const LAND := 0.76
const STEPS := 16


static func wake(c: CanvasItem, a: Vector2, b: Vector2, t: float) -> void:
	# 0.28 秒由调用者计时。按棋格还原朝向，再压扁地面气流，垂直跳也能读出前后。
	var delta: Vector2 = b - a
	if t >= 0.0 and t < 1.0 and not delta.is_zero_approx():
		var heading: float = Vector2(delta.x / 116.0, delta.y / 68.0).angle()
		if t < 0.70:
			_curl(c, a, heading + PI, t / 0.70, false)
		elif t >= LAND:
			_curl(c, b, heading, (t - LAND) / (1.0 - LAND), true)
	c.draw_set_transform(Vector2.ZERO)


static func _curl(c: CanvasItem, at: Vector2, heading: float, u: float, landing: bool) -> void:
	c.draw_set_transform(at)
	# 起势略缓，落地仅约四帧，第一帧即有白锋。
	var power: float = 1.0 - smoothstep(0.2, 1.0, u)
	if not landing:
		power *= smoothstep(0.0, 0.13, u)
	var spread: float = u * (2.0 - u)
	var radius: float = lerpf(19.0 if landing else 11.0, 46.0, spread)
	var lift: float = (7.0 if landing else 14.0) * spread
	var twist: float = -1.0 if landing else 1.0
	var dust := PackedVector2Array()
	var wind := PackedVector2Array()
	var tones := PackedColorArray()
	dust.resize(STEPS + 1)
	wind.resize(STEPS + 1)
	tones.resize(STEPS + 1)
	for i: int in range(STEPS + 1):
		var f: float = float(i) / STEPS
		var angle: float = heading + twist * (f - 0.5) * PI
		var ground := Vector2(cos(angle), 0.245 * sin(angle))
		dust[i] = ground * radius
		var turn: float = angle + twist * (0.35 + u * 0.8)
		var r: float = radius * (0.66 + 0.31 * f)
		wind[i] = Vector2(r * cos(turn), r * 0.28 * sin(turn) - 2.0 - lift * f)
		tones[i] = Color(0.78, 1.0, 0.98, power * sin(PI * f))
	c.draw_polyline(dust, Color(0.87, 0.70, 0.47, 0.42 * power), 3.5, true)
	c.draw_polyline(wind, Color(0.22, 0.83, 0.87, 0.33 * power), 6.0, true)
	c.draw_polyline_colors(wind, tones, 2.7, true)
	# 砂屑先掠出，再向脚点聚拢。只依赖进度，同一时刻重复绘制结果一致。
	var gather: float = 1.0 - smoothstep(0.43, 1.0, u)
	for i: int in 5:
		var phi: float = heading + twist * (i * 0.97 - 2.0 + 1.4 * u)
		var reach: float = (radius + 3.0 + (i % 3) * 3.0) * gather
		var grain := Vector2(cos(phi) * reach, sin(phi) * reach * 0.23)
		grain.y -= sin(PI * u) * (4.0 + (i * 5) % 13)
		var tint := Color("#bbf9ef") if i % 2 == 0 else Color("#ffdaa0")
		c.draw_line(grain, grain * 0.88, Color(tint, power), 2.6, true)
