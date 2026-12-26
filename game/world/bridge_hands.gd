extends RefCounted
## 石桥 · 多留半寸。只绘近景，传入 hand_time（全片秒数减 8），由调用方控制切回桥上。
## 使用半块领木牌压角或拈同一张纸角迎光。只描老人，翻面后不留墨迹。

const FRAME := Rect2(0, 0, 960, 500)
const PEN := 4.0
const STROKE_TIME := 2.51
const TRACE := [
	Vector2(310, 369), Vector2(301, 343), Vector2(292, 313), Vector2(288, 280), Vector2(277, 241),
	Vector2(260, 192), Vector2(259, 182), Vector2(261, 174), Vector2(266, 168), Vector2(272, 165),
	Vector2(280, 164), Vector2(289, 168), Vector2(297, 179), Vector2(324, 225), Vector2(324, 221),
	Vector2(307, 144), Vector2(307, 130), Vector2(311, 121), Vector2(318, 115), Vector2(326, 113),
	Vector2(335, 115), Vector2(343, 121), Vector2(349, 132), Vector2(372, 202), Vector2(366, 109),
	Vector2(367, 99), Vector2(371, 91), Vector2(378, 85), Vector2(387, 82), Vector2(399, 83),
	Vector2(407, 89), Vector2(412, 98), Vector2(415, 112), Vector2(424, 197), Vector2(442, 125),
	Vector2(446, 114), Vector2(454, 107), Vector2(463, 105), Vector2(471, 106), Vector2(480, 112),
	Vector2(484, 122), Vector2(483, 137), Vector2(466, 237), Vector2(467, 246), Vector2(474, 252),
	Vector2(481, 250), Vector2(495, 240), Vector2(514, 224), Vector2(531, 216), Vector2(545, 213),
	Vector2(557, 216), Vector2(565, 224), Vector2(566, 233), Vector2(562, 242), Vector2(552, 250),
	Vector2(515, 293), Vector2(501, 309), Vector2(487, 340), Vector2(464, 370), Vector2(440, 390),
	Vector2(434, 411)
]
static var _images: Dictionary = {}
static var _lengths := PackedFloat32Array()


# 可在转场前调用一次，避免首帧解析图层。每帧只变化位姿、裁切区与墨迹长度。
static var _loaded := 0
static var _keys := ART.keys()


# 桥上远景开始后逐帧准备一层，近景首帧不集中解码。
static func warm_layer() -> bool:
	if _loaded >= _keys.size():
		return true
	if _loaded == 0:
		_lengths.append(0.0)
		for i: int in range(1, TRACE.size()):
			var a: Vector2 = TRACE[i - 1]
			_lengths.append(_lengths[i - 1] + a.distance_to(TRACE[i]))
	var key: String = _keys[_loaded]
	var layer := Image.new()
	var status := layer.load_svg_from_string(ART[key][1])
	if status == OK:
		_images[key] = ImageTexture.create_from_image(layer)
	else:
		push_error("石桥近景图层解析失败 " + key)
	_loaded += 1
	return _loaded == _keys.size()


static func prepare() -> void:
	while not warm_layer():
		pass


static func _part(c: CanvasItem, key: String, x: float = 0.0, y: float = 0.0,
		sx: float = 1.0, sy: float = 1.0, alpha: float = 1.0) -> void:
	if alpha <= 0.001 or sx <= 0.0 or sy <= 0.0 or not _images.has(key):
		return
	var basis: Rect2 = ART[key][0]
	var scale := Vector2(sx, sy)
	var dest := Rect2(Vector2(x, y) + basis.position * scale, basis.size * scale)
	var visible: Rect2 = dest.intersection(FRAME)
	if not visible.has_area():
		return
	var source := Rect2((visible.position - dest.position) / scale, visible.size / scale)
	c.draw_texture_rect_region(_images[key], visible, source, Color(1, 1, 1, alpha))


static func _trace(c: CanvasItem, fraction: float, width: float, rise: float) -> Vector2:
	var distance: float = fraction * _lengths[-1]
	var stroke := PackedVector2Array()
	for i: int in TRACE.size():
		var point: Vector2 = TRACE[i]
		var last: bool = i > 0 and _lengths[i] >= distance
		if last:
			var start: Vector2 = TRACE[i - 1]
			var u: float = inverse_lerp(_lengths[i - 1], _lengths[i], distance)
			point = start.lerp(point, u)
		point.x = 475.0 + (point.x - 475.0) * width
		point.y -= 19.0 * rise
		stroke.append(point)
		if last:
			break
	if fraction > 0.0001 and width > 0.025:
		c.draw_polyline(stroke, Color("#392724"), 3.6 * minf(1.0, width * 3.0), true)
	return stroke[-1]


static func _press(c: CanvasItem, x: float, y: float) -> void:
	_part(c, "press", x, y)
	_part(c, "brush_sleeve", x + 17.0, y + 4.0)


static func _corner(c: CanvasItem, t: float, hidden: bool) -> void:
	if hidden and t < 8.04:
		var pull: float = 1.0 - smoothstep(1.05, 2.08, t) + smoothstep(7.64, 8.04, t)
		var tx: float = 690.0 + 333.0 * pull
		var ty: float = 49.0 - 58.0 * pull
		_part(c, "tagshadow", tx + 4.0, ty + 7.0 + 10.0 * pull)
		_part(c, "token", tx, ty)
		if t < 2.83 or t > 7.28:
			var release: float = smoothstep(2.13, 2.83, t) - smoothstep(7.28, 7.64, t)
			_press(c, tx + 43.0 + 267.0 * release, ty + 19.0)
	elif not hidden and t > 0.82 and t < 3.39:
		var lift: float = smoothstep(1.48, 2.32, t) - smoothstep(2.56, 3.12, t)
		if lift > 0.02:
			_part(c, "corner", 815.0 - 163.0 * lift, 29.0, lift, lift)
			_part(c, "shine", 567.0 - 108.0 * lift, 46, 1, 1, lift)
		var px: float = 766.0 + 214.0 * (1.0 - smoothstep(0.82, 1.48, t))
		px += 220.0 * smoothstep(3.12, 3.39, t) - 100.0 * lift
		_press(c, px, 58.0 + 65.0 * lift)


static func _write(c: CanvasItem, t: float, tip: Vector2) -> void:
	var approach: float = 1.0 - smoothstep(3.12, 3.96, t)
	var lift: float = smoothstep(6.51, 6.94, t)
	var x: float = tip.x + 675.0 * approach + 558.0 * lift
	var y: float = tip.y - 38.0 * (1.0 - smoothstep(3.67, 4.0, t)) - 107.0 * lift
	_part(c, "grip", x, y)
	_part(c, "brush", x, y, 1.0 + 0.08 * sin(t * 7.0))
	_part(c, "grip_top", x, y)
	_part(c, "brush_sleeve", x, y)


static func _measure(c: CanvasItem, x: float, y: float, opening: float) -> void:
	# 两次都以拇指为准，食指独立张开，同一个手势留出同样的空隙。
	_part(c, "measuring", x, y)
	_part(c, "index", x, y + 17.0 * (1.0 - opening))
	_part(c, "thumb", x, y)
	_part(c, "old_sleeve", x, y)


static func _turn(c: CanvasItem, t: float, rise: float) -> void:
	var x: float = -150.0 + 323.0 * smoothstep(7.78, 8.12, t)
	x += 307.0 * smoothstep(8.12, 9.16, t) - 9.0 * smoothstep(9.68, 10.22, t)
	var y: float = 275.0 + 36.0 * smoothstep(7.78, 8.12, t) - 94.0 * rise
	y += 85.0 * smoothstep(9.0, 9.74, t)
	_part(c, "support", x, y)
	if t >= 9.03:
		var pull: float = 1.0 - smoothstep(9.03, 9.94, t)
		var shy: float = smoothstep(9.91, 10.18, t) - smoothstep(10.21, 10.61, t)
		var hx: float = 120.0 + 156.0 * pull + 13.0 * shy
		var hy: float = 43.0 + 470.0 * pull + 23.0 * shy
		_part(c, "shade", hx + 6, hy + 8, 0.92, 0.92, 0.75)
		_part(c, "younger", hx, hy, 0.92, 0.92)
		_part(c, "indigo", hx, hy, 0.92, 0.92)
	var hold: float = smoothstep(8.98, 9.49, t) - smoothstep(9.53, 10.18, t)
	_part(c, "assist", x - 24.0 * hold, y)
	_part(c, "support_sleeve", x, y)


static func draw(c: CanvasItem, at: Vector2, seconds: float, hidden: bool) -> void:
	if not is_finite(seconds):
		return
	prepare()
	var t: float = clampf(seconds, 0.0, 12.0)
	c.draw_set_transform(at - FRAME.size * 0.5)
	_part(c, "stone")
	var slide: float = 1.0 - smoothstep(0.0, 1.42, t)
	var flip: float = smoothstep(8.12, 9.16, t)
	var w: float = absf(cos(flip * PI))
	var rise: float = sin(flip * PI)
	var ax: float = 475.0 - 350.0 * w - 72.0 * slide
	var ay: float = 20.0 + 169.0 * slide - 19.0 * rise
	_part(c, "pshadow", ax + 5, ay + 7 + 23 * rise, w, 1, 0.87 - 0.48 * rise)
	if w > 0.025:
		_part(c, "paper" if flip < 0.5 else "back", ax, ay, w)
	if rise > 0.01:
		_part(c, "edge", ax + (0.0 if flip < 0.5 else 700.0 * w) - 13, ay - 6, 1, 1, rise)
	_corner(c, t, hidden)
	var tip := Vector2(310, 369)
	if t >= PEN and flip < 0.5:
		tip = _trace(c, minf(1.0, (t - PEN) / STROKE_TIME), w, rise)
	if t < 7.29:
		var pull: float = smoothstep(6.52, 7.29, t)
		var dx: float = -43 * slide + 9 * (1.0 - smoothstep(1.33, 3.31, t)) - 51 * pull
		var dy: float = 204 * slide + 68 * (1.0 - smoothstep(1.24, 3.32, t)) + 475 * pull
		var hover: float = 1.0 - smoothstep(2.8, 3.54, t) + pull
		_part(c, "shade", dx + 6 + 6 * hover, dy + 6 + 7 * hover)
		_part(c, "elder", dx, dy)
		_part(c, "grey", dx, dy)
	if t > 3.12 and t < 7.01:
		_write(c, t, tip)
	if t >= 6.53 and t < 8.14:
		var reach: float = smoothstep(6.53, 7.15, t) - smoothstep(7.77, 8.14, t)
		_measure(c, 987 - 601 * reach, 111 - 28 * reach, smoothstep(7.02, 7.43, t))
	if t >= 7.78:
		_turn(c, t, rise)
	if t >= 10.02:
		var reach: float = smoothstep(10.02, 10.91, t)
		_measure(c, 987 - 516 * reach, 155 - 32 * reach, smoothstep(10.72, 11.27, t))
	c.draw_set_transform(Vector2.ZERO)


# 每层的局部边界与原创矢量路径。手、袖、笔杆、指尖和托腕分层，不读取外部资源。
const ART := {
	"stone": [Rect2(0, 0, 960, 500), """<svg xmlns="http://www.w3.org/2000/svg" width="960" height="500" viewBox="0 0 960 500">
<rect x="0" y="0" width="960" height="500" fill="#383946"/>
<path d="M0 30L617 24L960 28V470L0 474Z" fill="#5b5960" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M0 39L642 31L757 40L960 36V461L0 463Z" fill="#6b6663" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M0 39L620 34L828 39L646 131L195 249L0 284Z" fill="#77716a" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M0 410L960 109V500H0Z" fill="#514f54" stroke="none" stroke-width="0" stroke-linejoin="round" stroke-linecap="round" opacity="0.38"/>
<rect x="2" y="422" width="12" height="2" fill="#777371"/>
<rect x="804" y="286" width="1" height="2" fill="#867c6c"/>
<rect x="151" y="408" width="3" height="2" fill="#5c595c"/>
<rect x="360" y="67" width="1" height="1" fill="#4c4950"/>
<rect x="884" y="72" width="6" height="1" fill="#867c6c"/>
<rect x="795" y="280" width="6" height="1" fill="#4c4950"/>
<rect x="780" y="344" width="1" height="2" fill="#5c595c"/>
<rect x="909" y="247" width="5" height="3" fill="#4c4950"/>
<rect x="333" y="421" width="3" height="1" fill="#5c595c"/>
<rect x="811" y="303" width="6" height="1" fill="#4c4950"/>
<rect x="724" y="433" width="5" height="2" fill="#777371"/>
<rect x="165" y="121" width="6" height="2" fill="#867c6c"/>
<rect x="797" y="263" width="2" height="3" fill="#4c4950"/>
<rect x="897" y="84" width="1" height="3" fill="#777371"/>
<rect x="927" y="293" width="7" height="2" fill="#867c6c"/>
<rect x="159" y="303" width="8" height="1" fill="#4c4950"/>
<rect x="150" y="338" width="6" height="1" fill="#777371"/>
<rect x="97" y="258" width="1" height="2" fill="#867c6c"/>
<rect x="205" y="49" width="1" height="3" fill="#777371"/>
<rect x="456" y="46" width="1" height="3" fill="#867c6c"/>
<rect x="895" y="395" width="1" height="3" fill="#867c6c"/>
<rect x="819" y="372" width="6" height="3" fill="#777371"/>
<rect x="948" y="284" width="1" height="3" fill="#867c6c"/>
<rect x="590" y="450" width="2" height="1" fill="#5c595c"/>
<rect x="922" y="69" width="7" height="1" fill="#4c4950"/>
<rect x="101" y="327" width="1" height="3" fill="#777371"/>
<rect x="75" y="110" width="1" height="1" fill="#5c595c"/>
<rect x="791" y="215" width="4" height="1" fill="#4c4950"/>
<rect x="96" y="300" width="5" height="1" fill="#4c4950"/>
<rect x="635" y="436" width="1" height="3" fill="#4c4950"/>
<rect x="64" y="358" width="9" height="3" fill="#4c4950"/>
<rect x="2" y="386" width="5" height="3" fill="#5c595c"/>
<rect x="133" y="456" width="1" height="3" fill="#4c4950"/>
<rect x="817" y="440" width="1" height="2" fill="#867c6c"/>
<rect x="23" y="347" width="4" height="3" fill="#5c595c"/>
<rect x="89" y="154" width="9" height="1" fill="#777371"/>
<rect x="59" y="68" width="1" height="3" fill="#5c595c"/>
<rect x="161" y="160" width="1" height="3" fill="#4c4950"/>
<rect x="29" y="339" width="1" height="1" fill="#777371"/>
<rect x="141" y="357" width="1" height="3" fill="#867c6c"/>
<rect x="78" y="327" width="1" height="1" fill="#777371"/>
<rect x="253" y="423" width="1" height="2" fill="#5c595c"/>
<rect x="802" y="91" width="2" height="3" fill="#4c4950"/>
<rect x="201" y="428" width="1" height="3" fill="#4c4950"/>
<rect x="864" y="433" width="2" height="3" fill="#5c595c"/>
<rect x="877" y="42" width="3" height="1" fill="#4c4950"/>
<rect x="238" y="452" width="4" height="2" fill="#777371"/>
<rect x="212" y="459" width="3" height="1" fill="#777371"/>
<rect x="153" y="302" width="1" height="3" fill="#4c4950"/>
<rect x="898" y="262" width="10" height="1" fill="#5c595c"/>
<rect x="794" y="155" width="1" height="2" fill="#4c4950"/>
<rect x="614" y="420" width="1" height="3" fill="#777371"/>
<rect x="219" y="450" width="1" height="2" fill="#5c595c"/>
<rect x="825" y="181" width="12" height="3" fill="#4c4950"/>
<rect x="887" y="168" width="7" height="2" fill="#777371"/>
<rect x="152" y="384" width="1" height="2" fill="#867c6c"/>
<rect x="4" y="120" width="7" height="3" fill="#5c595c"/>
<rect x="931" y="187" width="7" height="3" fill="#4c4950"/>
<rect x="384" y="430" width="2" height="2" fill="#777371"/>
<rect x="857" y="312" width="1" height="3" fill="#867c6c"/>
<rect x="814" y="228" width="10" height="3" fill="#5c595c"/>
<rect x="807" y="350" width="1" height="3" fill="#777371"/>
<rect x="953" y="402" width="1" height="3" fill="#867c6c"/>
<rect x="127" y="368" width="1" height="2" fill="#5c595c"/>
<rect x="891" y="228" width="1" height="1" fill="#4c4950"/>
<rect x="153" y="399" width="5" height="3" fill="#777371"/>
<rect x="699" y="449" width="8" height="1" fill="#5c595c"/>
<rect x="935" y="441" width="11" height="2" fill="#867c6c"/>
<rect x="870" y="156" width="1" height="1" fill="#867c6c"/>
<rect x="928" y="395" width="1" height="2" fill="#4c4950"/>
<rect x="170" y="341" width="8" height="3" fill="#867c6c"/>
<rect x="890" y="154" width="1" height="3" fill="#5c595c"/>
<rect x="808" y="459" width="9" height="3" fill="#4c4950"/>
<rect x="65" y="80" width="5" height="2" fill="#867c6c"/>
<rect x="249" y="458" width="11" height="1" fill="#5c595c"/>
<rect x="902" y="335" width="1" height="2" fill="#4c4950"/>
<rect x="952" y="272" width="1" height="3" fill="#777371"/>
<rect x="823" y="144" width="1" height="2" fill="#867c6c"/>
<rect x="96" y="260" width="12" height="3" fill="#5c595c"/>
<rect x="855" y="345" width="1" height="1" fill="#867c6c"/>
<rect x="692" y="63" width="2" height="3" fill="#4c4950"/>
<rect x="207" y="456" width="5" height="1" fill="#777371"/>
<rect x="819" y="120" width="2" height="1" fill="#5c595c"/>
<rect x="923" y="460" width="1" height="1" fill="#4c4950"/>
<rect x="679" y="435" width="11" height="3" fill="#777371"/>
<rect x="876" y="324" width="1" height="2" fill="#5c595c"/>
<rect x="782" y="410" width="8" height="1" fill="#777371"/>
<rect x="71" y="175" width="5" height="3" fill="#5c595c"/>
<rect x="826" y="164" width="8" height="1" fill="#867c6c"/>
<rect x="65" y="161" width="9" height="2" fill="#5c595c"/>
<rect x="6" y="339" width="5" height="2" fill="#777371"/>
<rect x="796" y="362" width="10" height="2" fill="#867c6c"/>
<rect x="149" y="382" width="1" height="2" fill="#5c595c"/>
<rect x="957" y="401" width="1" height="2" fill="#4c4950"/>
<rect x="889" y="366" width="8" height="1" fill="#867c6c"/>
<rect x="873" y="87" width="4" height="1" fill="#5c595c"/>
<rect x="410" y="52" width="1" height="2" fill="#4c4950"/>
<rect x="959" y="62" width="1" height="3" fill="#867c6c"/>
<rect x="775" y="39" width="6" height="3" fill="#4c4950"/>
<rect x="809" y="67" width="11" height="2" fill="#777371"/>
<rect x="801" y="240" width="10" height="2" fill="#867c6c"/>
<rect x="96" y="410" width="4" height="2" fill="#4c4950"/>
<rect x="926" y="283" width="3" height="3" fill="#867c6c"/>
<rect x="797" y="212" width="1" height="3" fill="#4c4950"/>
<rect x="600" y="43" width="7" height="3" fill="#867c6c"/>
<rect x="857" y="393" width="1" height="3" fill="#4c4950"/>
<rect x="882" y="249" width="1" height="3" fill="#777371"/>
<rect x="885" y="255" width="1" height="3" fill="#867c6c"/>
<rect x="872" y="101" width="1" height="3" fill="#4c4950"/>
<rect x="797" y="288" width="1" height="1" fill="#867c6c"/>
<rect x="495" y="449" width="1" height="2" fill="#5c595c"/>
<rect x="207" y="47" width="1" height="3" fill="#777371"/>
<rect x="87" y="337" width="4" height="2" fill="#777371"/>
<rect x="448" y="433" width="1" height="1" fill="#5c595c"/>
<rect x="32" y="119" width="10" height="1" fill="#4c4950"/>
<rect x="920" y="58" width="1" height="3" fill="#777371"/>
<rect x="130" y="405" width="1" height="2" fill="#867c6c"/>
<rect x="847" y="84" width="1" height="2" fill="#5c595c"/>
<rect x="941" y="153" width="1" height="2" fill="#867c6c"/>
<rect x="901" y="349" width="12" height="3" fill="#4c4950"/>
<rect x="138" y="143" width="1" height="1" fill="#777371"/>
<rect x="50" y="191" width="5" height="3" fill="#5c595c"/>
<rect x="99" y="299" width="5" height="1" fill="#777371"/>
<rect x="828" y="80" width="3" height="2" fill="#867c6c"/>
<rect x="203" y="439" width="1" height="1" fill="#777371"/>
<rect x="717" y="453" width="7" height="1" fill="#5c595c"/>
<rect x="905" y="201" width="1" height="2" fill="#867c6c"/>
<rect x="477" y="70" width="4" height="1" fill="#777371"/>
<rect x="269" y="62" width="1" height="1" fill="#867c6c"/>
<rect x="887" y="449" width="3" height="1" fill="#867c6c"/>
<rect x="857" y="445" width="1" height="1" fill="#5c595c"/>
<rect x="913" y="214" width="3" height="2" fill="#777371"/>
<rect x="798" y="421" width="1" height="2" fill="#867c6c"/>
<rect x="854" y="335" width="1" height="1" fill="#5c595c"/>
<rect x="923" y="155" width="2" height="1" fill="#4c4950"/>
<rect x="28" y="362" width="7" height="2" fill="#777371"/>
<rect x="925" y="126" width="1" height="2" fill="#867c6c"/>
<rect x="31" y="249" width="2" height="1" fill="#5c595c"/>
<rect x="944" y="428" width="1" height="3" fill="#777371"/>
<rect x="107" y="285" width="1" height="2" fill="#867c6c"/>
<rect x="811" y="201" width="6" height="3" fill="#5c595c"/>
<rect x="76" y="301" width="12" height="3" fill="#4c4950"/>
<rect x="933" y="400" width="1" height="1" fill="#777371"/>
<rect x="158" y="206" width="12" height="3" fill="#4c4950"/>
<rect x="826" y="415" width="3" height="2" fill="#777371"/>
<rect x="356" y="48" width="3" height="2" fill="#867c6c"/>
<rect x="206" y="46" width="1" height="3" fill="#777371"/>
<rect x="71" y="242" width="1" height="2" fill="#867c6c"/>
<rect x="207" y="452" width="2" height="3" fill="#777371"/>
<rect x="139" y="267" width="1" height="2" fill="#867c6c"/>
<rect x="258" y="59" width="2" height="1" fill="#5c595c"/>
<rect x="886" y="99" width="3" height="2" fill="#4c4950"/>
<rect x="864" y="309" width="3" height="1" fill="#777371"/>
<rect x="94" y="144" width="1" height="3" fill="#5c595c"/>
<rect x="948" y="127" width="6" height="1" fill="#777371"/>
<rect x="129" y="448" width="5" height="1" fill="#4c4950"/>
<rect x="795" y="164" width="5" height="2" fill="#5c595c"/>
<rect x="120" y="99" width="2" height="1" fill="#777371"/>
<rect x="139" y="229" width="1" height="2" fill="#5c595c"/>
<rect x="68" y="87" width="3" height="1" fill="#4c4950"/>
<rect x="36" y="316" width="9" height="1" fill="#5c595c"/>
<rect x="540" y="447" width="11" height="1" fill="#777371"/>
<rect x="95" y="95" width="1" height="1" fill="#5c595c"/>
<rect x="740" y="42" width="1" height="3" fill="#777371"/>
<rect x="874" y="114" width="6" height="3" fill="#867c6c"/>
<rect x="923" y="323" width="5" height="3" fill="#777371"/>
<rect x="162" y="453" width="5" height="2" fill="#4c4950"/>
<rect x="468" y="56" width="12" height="2" fill="#5c595c"/>
<rect x="153" y="310" width="6" height="2" fill="#4c4950"/>
<rect x="740" y="42" width="4" height="3" fill="#867c6c"/>
<rect x="795" y="411" width="6" height="3" fill="#4c4950"/>
<rect x="523" y="441" width="1" height="1" fill="#777371"/>
<rect x="596" y="53" width="1" height="3" fill="#5c595c"/>
<rect x="508" y="428" width="4" height="3" fill="#867c6c"/>
<rect x="528" y="56" width="4" height="3" fill="#5c595c"/>
<rect x="501" y="65" width="3" height="1" fill="#777371"/>
<rect x="146" y="115" width="7" height="3" fill="#867c6c"/>
<rect x="532" y="451" width="2" height="1" fill="#5c595c"/>
<rect x="503" y="40" width="3" height="2" fill="#4c4950"/>
<rect x="440" y="70" width="12" height="1" fill="#777371"/>
<rect x="816" y="50" width="1" height="1" fill="#5c595c"/>
<rect x="555" y="437" width="1" height="3" fill="#5c595c"/>
<rect x="806" y="288" width="3" height="3" fill="#4c4950"/>
<rect x="846" y="336" width="1" height="1" fill="#777371"/>
<rect x="942" y="286" width="2" height="1" fill="#867c6c"/>
<rect x="57" y="363" width="1" height="3" fill="#5c595c"/>
<rect x="891" y="359" width="3" height="1" fill="#4c4950"/>
<rect x="10" y="118" width="1" height="2" fill="#777371"/>
<rect x="402" y="440" width="1" height="1" fill="#867c6c"/>
<rect x="940" y="382" width="10" height="2" fill="#5c595c"/>
<rect x="86" y="261" width="8" height="2" fill="#4c4950"/>
<rect x="86" y="384" width="1" height="2" fill="#5c595c"/>
<rect x="467" y="56" width="1" height="3" fill="#4c4950"/>
<rect x="549" y="431" width="9" height="1" fill="#5c595c"/>
<rect x="23" y="297" width="12" height="1" fill="#867c6c"/>
<rect x="772" y="454" width="4" height="2" fill="#5c595c"/>
<rect x="80" y="401" width="2" height="2" fill="#4c4950"/>
<rect x="854" y="207" width="3" height="2" fill="#867c6c"/>
<rect x="955" y="235" width="1" height="2" fill="#777371"/>
<rect x="73" y="212" width="1" height="3" fill="#867c6c"/>
<rect x="546" y="454" width="1" height="3" fill="#5c595c"/>
<rect x="150" y="351" width="1" height="3" fill="#5c595c"/>
<rect x="156" y="354" width="1" height="2" fill="#4c4950"/>
<rect x="579" y="63" width="4" height="3" fill="#4c4950"/>
<rect x="469" y="74" width="11" height="2" fill="#777371"/>
<rect x="946" y="333" width="1" height="1" fill="#777371"/>
<rect x="858" y="268" width="1" height="1" fill="#867c6c"/>
<rect x="562" y="74" width="11" height="2" fill="#4c4950"/>
<rect x="337" y="61" width="6" height="3" fill="#5c595c"/>
<rect x="892" y="96" width="1" height="2" fill="#777371"/>
<rect x="668" y="449" width="7" height="3" fill="#867c6c"/>
<rect x="113" y="342" width="2" height="3" fill="#867c6c"/>
<rect x="865" y="242" width="1" height="1" fill="#5c595c"/>
<rect x="151" y="305" width="2" height="3" fill="#4c4950"/>
<rect x="348" y="74" width="1" height="3" fill="#777371"/>
<rect x="717" y="70" width="5" height="1" fill="#867c6c"/>
<rect x="781" y="426" width="1" height="1" fill="#5c595c"/>
<rect x="85" y="72" width="11" height="1" fill="#777371"/>
<rect x="959" y="341" width="4" height="3" fill="#867c6c"/>
<rect x="795" y="384" width="1" height="3" fill="#4c4950"/>
<rect x="18" y="367" width="2" height="1" fill="#777371"/>
<rect x="948" y="71" width="3" height="3" fill="#867c6c"/>
<rect x="814" y="150" width="11" height="3" fill="#777371"/>
<rect x="597" y="431" width="5" height="2" fill="#5c595c"/>
<rect x="40" y="387" width="2" height="1" fill="#4c4950"/>
<rect x="897" y="383" width="6" height="1" fill="#777371"/>
<rect x="21" y="433" width="1" height="1" fill="#5c595c"/>
<rect x="82" y="206" width="1" height="2" fill="#777371"/>
<rect x="78" y="348" width="7" height="1" fill="#867c6c"/>
<rect x="660" y="459" width="1" height="3" fill="#5c595c"/>
<rect x="163" y="296" width="1" height="2" fill="#777371"/>
<rect x="567" y="445" width="1" height="2" fill="#4c4950"/>
<rect x="834" y="148" width="1" height="3" fill="#777371"/>
<rect x="132" y="455" width="1" height="3" fill="#867c6c"/>
<rect x="941" y="211" width="3" height="1" fill="#5c595c"/>
<rect x="797" y="209" width="3" height="3" fill="#4c4950"/>
<rect x="724" y="434" width="3" height="1" fill="#777371"/>
<rect x="919" y="370" width="11" height="2" fill="#4c4950"/>
<rect x="938" y="460" width="2" height="3" fill="#867c6c"/>
<rect x="12" y="140" width="4" height="2" fill="#5c595c"/>
<rect x="355" y="431" width="1" height="3" fill="#5c595c"/>
<rect x="28" y="335" width="7" height="3" fill="#5c595c"/>
<rect x="786" y="255" width="10" height="1" fill="#777371"/>
<rect x="671" y="48" width="5" height="2" fill="#867c6c"/>
<rect x="130" y="120" width="4" height="1" fill="#4c4950"/>
<rect x="48" y="235" width="1" height="3" fill="#777371"/>
<rect x="14" y="107" width="3" height="2" fill="#4c4950"/>
<rect x="25" y="400" width="1" height="2" fill="#867c6c"/>
<rect x="63" y="281" width="9" height="3" fill="#4c4950"/>
<rect x="139" y="400" width="2" height="1" fill="#5c595c"/>
<rect x="44" y="449" width="1" height="3" fill="#5c595c"/>
<rect x="510" y="62" width="1" height="3" fill="#4c4950"/>
<rect x="543" y="67" width="1" height="2" fill="#777371"/>
<rect x="780" y="413" width="1" height="2" fill="#867c6c"/>
<rect x="145" y="371" width="1" height="2" fill="#4c4950"/>
<rect x="906" y="219" width="6" height="3" fill="#777371"/>
<rect x="545" y="443" width="8" height="1" fill="#4c4950"/>
<path d="M95 33L91 130L94 223L86 265L88 453M871 31L878 201L875 430L892 462" fill="none" stroke="#302f39" stroke-width="6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M99 39L96 132L99 234M94 262L92 413M882 39L885 210" fill="none" stroke="#a69376" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M0 317L25 306L29 298L80 284L89 261M875 164L916 118L923 117L960 69M875 260L861 271L857 299L835 313M46 304L45 333L34 353" fill="none" stroke="#39333a" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M1 44L73 44M100 44L543 38M685 42L867 42M893 42L960 42" fill="none" stroke="#9a8e76" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<ellipse cx="30" cy="320" rx="12" ry="5" fill="#383e41" opacity="0.7"/>
<ellipse cx="34" cy="317" rx="7" ry="4" fill="#5d644f" opacity="1"/>
<ellipse cx="24" cy="319" rx="4" ry="2" fill="#899066" opacity="1"/>
<ellipse cx="904" cy="265" rx="12" ry="5" fill="#383e41" opacity="0.7"/>
<ellipse cx="908" cy="262" rx="7" ry="4" fill="#5d644f" opacity="1"/>
<ellipse cx="898" cy="264" rx="4" ry="2" fill="#899066" opacity="1"/>
<ellipse cx="65" cy="386" rx="12" ry="5" fill="#383e41" opacity="0.7"/>
<ellipse cx="69" cy="383" rx="7" ry="4" fill="#5d644f" opacity="1"/>
<ellipse cx="59" cy="385" rx="4" ry="2" fill="#899066" opacity="1"/>
<ellipse cx="938" cy="185" rx="12" ry="5" fill="#383e41" opacity="0.7"/>
<ellipse cx="942" cy="182" rx="7" ry="4" fill="#5d644f" opacity="1"/>
<ellipse cx="932" cy="184" rx="4" ry="2" fill="#899066" opacity="1"/>
<ellipse cx="64" cy="197" rx="12" ry="5" fill="#383e41" opacity="0.7"/>
<ellipse cx="68" cy="194" rx="7" ry="4" fill="#5d644f" opacity="1"/>
<ellipse cx="58" cy="196" rx="4" ry="2" fill="#899066" opacity="1"/>
<ellipse cx="907" cy="389" rx="12" ry="5" fill="#383e41" opacity="0.7"/>
<ellipse cx="911" cy="386" rx="7" ry="4" fill="#5d644f" opacity="1"/>
<ellipse cx="901" cy="388" rx="4" ry="2" fill="#899066" opacity="1"/>
<path d="M0 467L195 462L244 466L780 458L960 464V500H0Z" fill="#33313a" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M0 464L84 463M106 464L406 462M702 460L872 460M890 461H960" fill="none" stroke="#be9964" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="0.58"/>
</svg>"""],
	"paper": [Rect2(0, 0, 700, 432), """<svg xmlns="http://www.w3.org/2000/svg" width="700" height="432" viewBox="0 0 700 432">
<path d="M9 21L686 21L694 427L18 430L10 420Z" fill="#8b6842" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M10 15L164 12L301 15L448 10L543 13L688 9L692 37L688 169L694 297L690 421L658 423L420 419L340 422L151 417L13 420L9 336L12 217L6 70Z" fill="#e5bc7b" stroke="#6d5035" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M13 17L167 14L300 17L449 12L543 16L686 11L688 135L681 291L676 407L503 410L310 405L183 410L20 413L14 243Z" fill="#f6daa2" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M14 17L190 15L448 12L687 11L688 33L359 149L14 292Z" fill="#fbe5b4" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M15 17L451 14L517 15L14 95Z" fill="#fff0cc" stroke="none" stroke-width="0" stroke-linejoin="round" stroke-linecap="round" opacity="0.43"/>
<path d="M499 199l10 1" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M244 210l7 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M483 385l12 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M641 176l6 1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M405 387l9 1" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M80 320l1 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M498 398l9 0" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M582 237l8 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M395 90l6 1" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M70 107l9 0" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M83 358l9 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M265 197l12 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M633 375l5 0" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M304 120l3 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M438 253l11 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M492 271l2 2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M504 173l4 -1" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M220 334l1 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M561 240l4 0" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M461 147l8 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M368 191l12 1" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M349 318l10 0" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M161 102l5 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M564 38l11 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M247 399l7 -1" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M213 184l12 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M244 318l5 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M242 235l10 1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M643 210l8 0" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M496 183l11 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M255 150l1 -2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M119 138l7 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M156 258l3 2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M652 207l4 2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M231 177l8 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M307 104l10 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M545 329l11 2" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M324 239l8 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M543 360l8 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M570 137l12 -1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M29 263l4 0" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M560 33l5 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M379 216l6 0" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M563 139l1 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M386 355l3 1" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M525 370l5 2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M307 253l12 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M166 310l1 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M104 237l1 -2" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M21 46l5 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M669 286l7 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M620 206l3 1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M122 262l8 -1" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M514 137l12 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M181 150l3 2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M180 311l12 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M442 60l4 2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M323 29l2 0" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M40 340l11 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M249 135l10 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M631 55l3 2" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M362 363l5 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M165 127l6 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M546 231l11 0" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M103 180l5 -2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M445 163l2 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M165 197l8 -2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M235 266l8 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M579 136l7 0" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M466 328l2 1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M282 292l6 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M604 103l11 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M390 65l5 2" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M233 20l7 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M486 20l5 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M421 399l9 -2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M345 382l9 1" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M70 155l1 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M311 169l5 2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M117 220l8 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M409 212l11 -1" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M93 230l3 -2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M286 123l10 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M382 222l9 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M382 301l3 1" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M270 247l6 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M118 236l4 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M543 379l4 1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M486 369l5 -2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M570 279l5 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M667 145l4 0" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M494 312l7 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M602 27l10 2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M463 298l6 -2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M379 104l3 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M416 263l4 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M287 128l8 1" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M266 93l3 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M364 28l10 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M331 348l8 -1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M140 287l12 -1" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M643 355l1 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M145 113l5 -2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M151 229l7 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M173 270l6 2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M138 275l6 -1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M543 114l9 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M656 112l1 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M418 319l6 0" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M655 221l3 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M533 192l11 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M645 123l3 -1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M124 162l2 2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M322 108l8 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M159 202l3 2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M58 62l1 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M385 384l11 2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M189 101l6 -1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M249 350l12 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M670 244l8 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M133 199l12 1" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M603 317l4 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M104 175l8 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M250 243l1 -1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M400 69l10 -2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M259 109l1 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M147 290l11 2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M562 117l11 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M190 156l3 2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M43 29l6 1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M446 112l10 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M360 154l7 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M20 162l1 2" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M584 255l12 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M396 109l8 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M159 206l2 1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M66 49l1 -2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M430 390l1 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M543 130l5 -1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M501 329l11 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M216 382l8 -2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M41 245l1 2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M28 378l10 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M152 218l9 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M420 149l5 2" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M623 232l10 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M499 381l7 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M350 152l1 1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M34 101l8 -1" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M377 55l9 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M339 373l12 2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M183 172l2 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M417 181l2 2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M221 203l6 -2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M369 389l9 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M248 27l11 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M346 114l8 1" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M91 15L93 132L89 281L90 416M99 15L98 222L95 418" fill="none" stroke="#c89554" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="0.5"/>
<path d="M94 15L96 219L93 416M101 17L100 188" fill="none" stroke="#fff2cc" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="0.93"/>
<path d="M644 423L685 373L689 423Z" fill="#c69455" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="0.64"/>
<path d="M645 422L687 376L675 410Z" fill="#ffeaba" stroke="#b2824f" stroke-width="1.1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M15 19L163 15M420 15L687 12M16 418L159 415" fill="none" stroke="#fff4d6" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</svg>"""],
	"back": [Rect2(0, 0, 700, 432), """<svg xmlns="http://www.w3.org/2000/svg" width="700" height="432" viewBox="0 0 700 432">
<g transform="translate(700,0) scale(-1,1)">
<path d="M9 21L686 21L694 427L18 430L10 420Z" fill="#8b6842" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M10 15L164 12L301 15L448 10L543 13L688 9L692 37L688 169L694 297L690 421L658 423L420 419L340 422L151 417L13 420L9 336L12 217L6 70Z" fill="#e5bc7b" stroke="#6d5035" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M13 17L167 14L300 17L449 12L543 16L686 11L688 135L681 291L676 407L503 410L310 405L183 410L20 413L14 243Z" fill="#f6daa2" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M14 17L190 15L448 12L687 11L688 33L359 149L14 292Z" fill="#fbe5b4" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M15 17L451 14L517 15L14 95Z" fill="#fff0cc" stroke="none" stroke-width="0" stroke-linejoin="round" stroke-linecap="round" opacity="0.43"/>
<path d="M499 199l10 1" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M244 210l7 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M483 385l12 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M641 176l6 1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M405 387l9 1" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M80 320l1 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M498 398l9 0" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M582 237l8 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M395 90l6 1" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M70 107l9 0" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M83 358l9 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M265 197l12 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M633 375l5 0" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M304 120l3 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M438 253l11 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M492 271l2 2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M504 173l4 -1" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M220 334l1 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M561 240l4 0" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M461 147l8 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M368 191l12 1" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M349 318l10 0" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M161 102l5 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M564 38l11 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M247 399l7 -1" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M213 184l12 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M244 318l5 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M242 235l10 1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M643 210l8 0" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M496 183l11 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M255 150l1 -2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M119 138l7 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M156 258l3 2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M652 207l4 2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M231 177l8 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M307 104l10 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M545 329l11 2" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M324 239l8 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M543 360l8 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M570 137l12 -1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M29 263l4 0" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M560 33l5 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M379 216l6 0" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M563 139l1 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M386 355l3 1" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M525 370l5 2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M307 253l12 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M166 310l1 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M104 237l1 -2" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M21 46l5 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M669 286l7 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M620 206l3 1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M122 262l8 -1" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M514 137l12 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M181 150l3 2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M180 311l12 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M442 60l4 2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M323 29l2 0" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M40 340l11 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M249 135l10 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M631 55l3 2" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M362 363l5 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M165 127l6 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M546 231l11 0" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M103 180l5 -2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M445 163l2 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M165 197l8 -2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M235 266l8 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M579 136l7 0" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M466 328l2 1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M282 292l6 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M604 103l11 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M390 65l5 2" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M233 20l7 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M486 20l5 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M421 399l9 -2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M345 382l9 1" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M70 155l1 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M311 169l5 2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M117 220l8 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M409 212l11 -1" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M93 230l3 -2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M286 123l10 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M382 222l9 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M382 301l3 1" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M270 247l6 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M118 236l4 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M543 379l4 1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M486 369l5 -2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M570 279l5 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M667 145l4 0" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M494 312l7 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M602 27l10 2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M463 298l6 -2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M379 104l3 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M416 263l4 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M287 128l8 1" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M266 93l3 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M364 28l10 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M331 348l8 -1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M140 287l12 -1" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M643 355l1 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M145 113l5 -2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M151 229l7 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M173 270l6 2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M138 275l6 -1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M543 114l9 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M656 112l1 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M418 319l6 0" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M655 221l3 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M533 192l11 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M645 123l3 -1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M124 162l2 2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M322 108l8 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M159 202l3 2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M58 62l1 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M385 384l11 2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M189 101l6 -1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M249 350l12 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M670 244l8 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M133 199l12 1" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M603 317l4 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M104 175l8 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M250 243l1 -1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M400 69l10 -2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M259 109l1 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M147 290l11 2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M562 117l11 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M190 156l3 2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M43 29l6 1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M446 112l10 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M360 154l7 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M20 162l1 2" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M584 255l12 -2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M396 109l8 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M159 206l2 1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M66 49l1 -2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M430 390l1 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M543 130l5 -1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M501 329l11 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M216 382l8 -2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M41 245l1 2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M28 378l10 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M152 218l9 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M420 149l5 2" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M623 232l10 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M499 381l7 -1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M350 152l1 1" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M34 101l8 -1" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M377 55l9 2" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M339 373l12 2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M183 172l2 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M417 181l2 2" fill="none" stroke="#b88949" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M221 203l6 -2" fill="none" stroke="#fff7dc" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M369 389l9 1" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M248 27l11 0" fill="none" stroke="#b88949" stroke-width="0.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.25"/>
<path d="M346 114l8 1" fill="none" stroke="#fff7dc" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round" opacity="0.6"/>
<path d="M91 15L93 132L89 281L90 416M99 15L98 222L95 418" fill="none" stroke="#c89554" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="0.5"/>
<path d="M94 15L96 219L93 416M101 17L100 188" fill="none" stroke="#fff2cc" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="0.93"/>
<path d="M644 423L685 373L689 423Z" fill="#c69455" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="0.64"/>
<path d="M645 422L687 376L675 410Z" fill="#ffeaba" stroke="#b2824f" stroke-width="1.1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M15 19L163 15M420 15L687 12M16 418L159 415" fill="none" stroke="#fff4d6" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
</svg>"""],
	"corner": [Rect2(0, 0, 166, 160), """<svg xmlns="http://www.w3.org/2000/svg" width="166" height="160" viewBox="0 0 166 160">
<path d="M-2 0H166V160L162 144L1 10Z" fill="#676361" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M0 6L156 148L22 138Z" fill="#aa804c" stroke="none" stroke-width="0" stroke-linejoin="round" stroke-linecap="round" opacity="0.53"/>
<path d="M0 5Q91 50 154 142L10 127Z" fill="#fff4d3" stroke="#ac7943" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M6 13L11 127L28 125Z" fill="#ffe4a7" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M3 7Q85 54 151 142" fill="none" stroke="#fff9e4" stroke-width="4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M18 121L76 128L135 132" fill="none" stroke="#e9c580" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</svg>"""],
	"pshadow": [Rect2(0, 0, 700, 432), """<svg xmlns="http://www.w3.org/2000/svg" width="700" height="432" viewBox="0 0 700 432">
<path d="M10 15L164 12L301 15L448 10L543 13L688 9L692 37L688 169L694 297L690 421L658 423L420 419L340 422L151 417L13 420L9 336L12 217L6 70Z" fill="#211c27" stroke="#221d24" stroke-width="5" stroke-linejoin="round" stroke-linecap="round" opacity="0.63"/>
</svg>"""],
	"edge": [Rect2(0, 0, 38, 446), """<svg xmlns="http://www.w3.org/2000/svg" width="38" height="446" viewBox="0 0 38 446">
<path d="M14 4Q34 163 23 440L6 429Q12 286 2 23Z" fill="#97683e" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M12 3Q26 157 18 431L7 419Q11 207 4 15Z" fill="#ffe8ae" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M7 24Q14 201 10 401" fill="none" stroke="#fff8d9" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</svg>"""],
	"token": [Rect2(0, 0, 130, 101), """<svg xmlns="http://www.w3.org/2000/svg" width="130" height="101" viewBox="0 0 130 101">
<path d="M10 25L107 6L122 61L108 76L48 92L41 80L20 78Z" fill="#32201b" stroke="#33242a" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M10 23L107 4L118 49L109 58L113 64L53 80L44 70L19 72Z" fill="#96512b" stroke="#33242a" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M13 24L105 8L114 44L98 47L104 54L59 64L23 68Z" fill="#be7942" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M24 28L94 15M31 63L87 51M61 44L110 35M53 30L88 24" fill="none" stroke="#62301e" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M14 23L104 6M66 55L91 50M53 78L109 64" fill="none" stroke="#f2b762" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<ellipse cx="37" cy="39" rx="9" ry="10" fill="#39201b" opacity="1"/>
<path d="M37 39Q12 16 7 26Q1 34 23 40L36 39" fill="none" stroke="#591f1a" stroke-width="8" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M37 37Q15 17 7 26Q1 32 28 39" fill="none" stroke="#d64727" stroke-width="4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</svg>"""],
	"elder": [Rect2(242, 70, 336, 405), """<svg xmlns="http://www.w3.org/2000/svg" width="336" height="405" viewBox="242 70 336 405">
<path d="M322 431Q324 402 313 371Q291 320 293 277L283 241L265 191Q260 174 272 170Q284 165 292 181L323 233Q332 247 333 232L312 143Q307 122 323 118Q338 115 344 134L371 214Q377 227 379 212L371 109Q370 90 387 87Q404 85 408 104L420 208Q421 219 427 208L447 126Q452 107 466 110Q483 114 478 135L461 237Q458 251 470 257C494 262 516 221 539 219Q555 216 561 228Q563 237 548 247L510 291Q494 307 482 339Q468 367 437 386L426 424L426 470L321 469Z" fill="#c88150" stroke="#42272a" stroke-width="5" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M306 337L306 292L313 268L301 245L279 201L294 226L326 253L342 250L322 159L344 229L355 243L379 248L390 240L380 125L397 217L406 245L422 241L444 208L455 177L443 247L452 270L469 281L498 267L536 236L510 272L475 310L453 347L424 358L411 396L408 435L326 435L319 386Z" fill="#995035" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="0.45"/>
<path d="M301 258L278 193L276 180L286 184L326 246L346 239L323 141L326 130L333 134L361 229L391 233L381 111L391 96L400 110L408 234L430 229L455 129L468 120L451 226L449 249L467 268L475 283L452 318L438 326L412 366L396 391L348 393L345 361L326 335Z" fill="#e7a364" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M327 262L343 253L358 273L362 343L345 326ZM366 245L382 231L398 251L397 325L386 358L382 276ZM413 257L426 246L445 256L429 294L405 356L404 310Z" fill="#c88150" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="0.8"/>
<path d="M449 338Q467 277 490 259L525 231L546 225L533 245L504 274L479 309L455 348Z" fill="#e7a364" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M328 426L350 405L384 405L420 394L414 423L415 458L326 453Z" fill="#995035" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M294 256L307 257M324 242L332 255L334 270M370 224L376 239L374 250M416 221L417 236L414 248M455 249L460 268L473 282M486 298Q464 322 454 349M305 297L319 364M335 397L361 403L399 398" fill="none" stroke="#7d402e" stroke-width="2.3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M269 184L274 199M318 140L327 170M376 107L383 157M455 126L442 177M306 275L307 302M353 272L365 345M399 259L398 310M453 306L433 351M496 256L528 230" fill="none" stroke="#ffcb88" stroke-width="3.5" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M343 175L351 204M403 109L406 158M454 204L451 228M391 332L384 365M321 300L330 332M478 309L467 331" fill="none" stroke="#ffcb88" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<g transform="translate(278 187) rotate(-24) scale(0.72)">
<path d="M-10 9L-10 -2Q-10 -12 0 -13Q10 -13 10 -4L10 8Q1 12 -10 9Z" fill="#e6ac7c" stroke="#7d402e" stroke-width="1.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-8 -5Q-5 -11 4 -10M-7 -2L-6 4" fill="none" stroke="#ffe2b2" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-12 23Q-5 19 7 21M-10 27L2 25M-11 59Q1 54 13 59" fill="none" stroke="#7d402e" stroke-width="2.2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-7 32L3 30M-8 65L8 61M-3 69L5 66M-11 49L-9 53" fill="none" stroke="#7d402e" stroke-width="1.8" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-9 18L2 16M-7 52L6 51" fill="none" stroke="#ffcb88" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
<g transform="translate(329 138) rotate(-16) scale(0.88)">
<path d="M-10 9L-10 -2Q-10 -12 0 -13Q10 -13 10 -4L10 8Q1 12 -10 9Z" fill="#e6ac7c" stroke="#7d402e" stroke-width="1.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-8 -5Q-5 -11 4 -10M-7 -2L-6 4" fill="none" stroke="#ffe2b2" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-12 23Q-5 19 7 21M-10 27L2 25M-11 59Q1 54 13 59" fill="none" stroke="#7d402e" stroke-width="2.2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-7 32L3 30M-8 65L8 61M-3 69L5 66M-11 49L-9 53" fill="none" stroke="#7d402e" stroke-width="1.8" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-9 18L2 16M-7 52L6 51" fill="none" stroke="#ffcb88" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
<g transform="translate(390 108) rotate(-5) scale(1)">
<path d="M-10 9L-10 -2Q-10 -12 0 -13Q10 -13 10 -4L10 8Q1 12 -10 9Z" fill="#e6ac7c" stroke="#7d402e" stroke-width="1.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-8 -5Q-5 -11 4 -10M-7 -2L-6 4" fill="none" stroke="#ffe2b2" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-12 23Q-5 19 7 21M-10 27L2 25M-11 59Q1 54 13 59" fill="none" stroke="#7d402e" stroke-width="2.2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-7 32L3 30M-8 65L8 61M-3 69L5 66M-11 49L-9 53" fill="none" stroke="#7d402e" stroke-width="1.8" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-9 18L2 16M-7 52L6 51" fill="none" stroke="#ffcb88" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
<g transform="translate(462 130) rotate(12) scale(0.91)">
<path d="M-10 9L-10 -2Q-10 -12 0 -13Q10 -13 10 -4L10 8Q1 12 -10 9Z" fill="#e6ac7c" stroke="#7d402e" stroke-width="1.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-8 -5Q-5 -11 4 -10M-7 -2L-6 4" fill="none" stroke="#ffe2b2" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-12 23Q-5 19 7 21M-10 27L2 25M-11 59Q1 54 13 59" fill="none" stroke="#7d402e" stroke-width="2.2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-7 32L3 30M-8 65L8 61M-3 69L5 66M-11 49L-9 53" fill="none" stroke="#7d402e" stroke-width="1.8" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-9 18L2 16M-7 52L6 51" fill="none" stroke="#ffcb88" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
<g transform="translate(541 234) rotate(55) scale(0.82)">
<path d="M-10 9L-10 -2Q-10 -12 0 -13Q10 -13 10 -4L10 8Q1 12 -10 9Z" fill="#e6ac7c" stroke="#7d402e" stroke-width="1.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-8 -5Q-5 -11 4 -10M-7 -2L-6 4" fill="none" stroke="#ffe2b2" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-9 22Q1 17 9 21M-12 27L2 24" fill="none" stroke="#7d402e" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
<g transform="translate(308 263) scale(0.8)" opacity="0.43">
<path d="M-16 0L-13 -8L-7 -13L3 -11L14 -5L16 5L8 12L-5 13L-14 9Z" fill="#b97541" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-13 -2L-6 -10L4 -9L12 -5L13 2L7 8L-5 9L-12 5Z" fill="#db9651" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-9 -3L-4 -7L5 -6M-7 1L1 -2" fill="none" stroke="#f9c47e" stroke-width="2.7" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-10 6L-3 5L0 2M10 -4L6 1L7 8M-2 -9L1 -5" fill="none" stroke="#955635" stroke-width="1.55" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
<g transform="translate(351 245) scale(1.06)" opacity="0.43">
<path d="M-16 0L-13 -8L-7 -13L3 -11L14 -5L16 5L8 12L-5 13L-14 9Z" fill="#b97541" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-13 -2L-6 -10L4 -9L12 -5L13 2L7 8L-5 9L-12 5Z" fill="#db9651" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-9 -3L-4 -7L5 -6M-7 1L1 -2" fill="none" stroke="#f9c47e" stroke-width="2.7" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-10 6L-3 5L0 2M10 -4L6 1L7 8M-2 -9L1 -5" fill="none" stroke="#955635" stroke-width="1.55" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
<g transform="translate(394 239) scale(1.05)" opacity="0.43">
<path d="M-16 0L-13 -8L-7 -13L3 -11L14 -5L16 5L8 12L-5 13L-14 9Z" fill="#b97541" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-13 -2L-6 -10L4 -9L12 -5L13 2L7 8L-5 9L-12 5Z" fill="#db9651" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-9 -3L-4 -7L5 -6M-7 1L1 -2" fill="none" stroke="#f9c47e" stroke-width="2.7" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-10 6L-3 5L0 2M10 -4L6 1L7 8M-2 -9L1 -5" fill="none" stroke="#955635" stroke-width="1.55" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
<g transform="translate(436 244) scale(0.93)" opacity="0.43">
<path d="M-16 0L-13 -8L-7 -13L3 -11L14 -5L16 5L8 12L-5 13L-14 9Z" fill="#b97541" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-13 -2L-6 -10L4 -9L12 -5L13 2L7 8L-5 9L-12 5Z" fill="#db9651" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-9 -3L-4 -7L5 -6M-7 1L1 -2" fill="none" stroke="#f9c47e" stroke-width="2.7" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-10 6L-3 5L0 2M10 -4L6 1L7 8M-2 -9L1 -5" fill="none" stroke="#955635" stroke-width="1.55" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
<g transform="translate(498 278) scale(0.83)" opacity="0.43">
<path d="M-16 0L-13 -8L-7 -13L3 -11L14 -5L16 5L8 12L-5 13L-14 9Z" fill="#b97541" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-13 -2L-6 -10L4 -9L12 -5L13 2L7 8L-5 9L-12 5Z" fill="#db9651" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-9 -3L-4 -7L5 -6M-7 1L1 -2" fill="none" stroke="#f9c47e" stroke-width="2.7" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-10 6L-3 5L0 2M10 -4L6 1L7 8M-2 -9L1 -5" fill="none" stroke="#955635" stroke-width="1.55" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
<path d="M325 277L331 299L339 311M435 285L418 332L400 361M345 371L374 382L386 380M333 379L366 389M300 314L313 332M382 274L382 292M459 283L449 294M402 225L393 218M411 376L423 369" fill="none" stroke="#864328" stroke-width="2.2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M354 375L364 350L359 320M364 350L383 325L378 309L374 274M392 369L413 345L419 322L432 308" fill="none" stroke="#786351" stroke-width="2.8" stroke-linejoin="round" stroke-linecap="round" opacity="0.72"/>
<ellipse cx="371" cy="354" rx="2.6" ry="1.9" fill="#955530" opacity="0.77"/>
<ellipse cx="421" cy="300" rx="2.6" ry="1.9" fill="#955530" opacity="0.77"/>
<ellipse cx="382" cy="312" rx="2.6" ry="1.9" fill="#955530" opacity="0.77"/>
<ellipse cx="323" cy="318" rx="2.6" ry="1.9" fill="#955530" opacity="0.77"/>
<ellipse cx="414" cy="378" rx="2.6" ry="1.9" fill="#955530" opacity="0.77"/>
<ellipse cx="329" cy="285" rx="2.6" ry="1.9" fill="#955530" opacity="0.77"/>
<ellipse cx="357" cy="165" rx="2.6" ry="1.9" fill="#955530" opacity="0.77"/>
<ellipse cx="452" cy="193" rx="2.6" ry="1.9" fill="#955530" opacity="0.77"/>
<ellipse cx="344" cy="365" rx="2.6" ry="1.9" fill="#955530" opacity="0.77"/>
</svg>"""],
	"younger": [Rect2(242, 70, 336, 405), """<svg xmlns="http://www.w3.org/2000/svg" width="336" height="405" viewBox="242 70 336 405">
<path d="M322 431Q324 402 313 371Q291 320 293 277L283 241L265 191Q260 174 272 170Q284 165 292 181L323 233Q332 247 333 232L312 143Q307 122 323 118Q338 115 344 134L371 214Q377 227 379 212L371 109Q370 90 387 87Q404 85 408 104L420 208Q421 219 427 208L447 126Q452 107 466 110Q483 114 478 135L461 237Q458 251 470 257C494 262 516 221 539 219Q555 216 561 228Q563 237 548 247L510 291Q494 307 482 339Q468 367 437 386L426 424L426 470L321 469Z" fill="#e7a570" stroke="#42272a" stroke-width="5" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M306 337L306 292L313 268L301 245L279 201L294 226L326 253L342 250L322 159L344 229L355 243L379 248L390 240L380 125L397 217L406 245L422 241L444 208L455 177L443 247L452 270L469 281L498 267L536 236L510 272L475 310L453 347L424 358L411 396L408 435L326 435L319 386Z" fill="#bc6a46" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="0.28"/>
<path d="M301 258L278 193L276 180L286 184L326 246L346 239L323 141L326 130L333 134L361 229L391 233L381 111L391 96L400 110L408 234L430 229L455 129L468 120L451 226L449 249L467 268L475 283L452 318L438 326L412 366L396 391L348 393L345 361L326 335Z" fill="#ffcb8f" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M327 262L343 253L358 273L362 343L345 326ZM366 245L382 231L398 251L397 325L386 358L382 276ZM413 257L426 246L445 256L429 294L405 356L404 310Z" fill="#e7a570" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="0.8"/>
<path d="M449 338Q467 277 490 259L525 231L546 225L533 245L504 274L479 309L455 348Z" fill="#ffcb8f" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M328 426L350 405L384 405L420 394L414 423L415 458L326 453Z" fill="#bc6a46" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M294 256L307 257M324 242L332 255L334 270M370 224L376 239L374 250M416 221L417 236L414 248M455 249L460 268L473 282M486 298Q464 322 454 349M305 297L319 364M335 397L361 403L399 398" fill="none" stroke="#ad6242" stroke-width="2.3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M269 184L274 199M318 140L327 170M376 107L383 157M455 126L442 177M306 275L307 302M353 272L365 345M399 259L398 310M453 306L433 351M496 256L528 230" fill="none" stroke="#ffe0a6" stroke-width="3.5" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M343 175L351 204M403 109L406 158M454 204L451 228M391 332L384 365M321 300L330 332M478 309L467 331" fill="none" stroke="#ffe0a6" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<g transform="translate(278 187) rotate(-24) scale(0.72)">
<path d="M-10 9L-10 -2Q-10 -12 0 -13Q10 -13 10 -4L10 8Q1 12 -10 9Z" fill="#ffd29f" stroke="#ad6242" stroke-width="1.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-8 -5Q-5 -11 4 -10M-7 -2L-6 4" fill="none" stroke="#ffe2b2" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-12 23Q-5 19 7 21M-10 27L2 25M-11 59Q1 54 13 59" fill="none" stroke="#ad6242" stroke-width="2.2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-9 18L2 16M-7 52L6 51" fill="none" stroke="#ffe0a6" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
<g transform="translate(329 138) rotate(-16) scale(0.88)">
<path d="M-10 9L-10 -2Q-10 -12 0 -13Q10 -13 10 -4L10 8Q1 12 -10 9Z" fill="#ffd29f" stroke="#ad6242" stroke-width="1.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-8 -5Q-5 -11 4 -10M-7 -2L-6 4" fill="none" stroke="#ffe2b2" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-12 23Q-5 19 7 21M-10 27L2 25M-11 59Q1 54 13 59" fill="none" stroke="#ad6242" stroke-width="2.2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-9 18L2 16M-7 52L6 51" fill="none" stroke="#ffe0a6" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
<g transform="translate(390 108) rotate(-5) scale(1)">
<path d="M-10 9L-10 -2Q-10 -12 0 -13Q10 -13 10 -4L10 8Q1 12 -10 9Z" fill="#ffd29f" stroke="#ad6242" stroke-width="1.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-8 -5Q-5 -11 4 -10M-7 -2L-6 4" fill="none" stroke="#ffe2b2" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-12 23Q-5 19 7 21M-10 27L2 25M-11 59Q1 54 13 59" fill="none" stroke="#ad6242" stroke-width="2.2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-9 18L2 16M-7 52L6 51" fill="none" stroke="#ffe0a6" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
<g transform="translate(462 130) rotate(12) scale(0.91)">
<path d="M-10 9L-10 -2Q-10 -12 0 -13Q10 -13 10 -4L10 8Q1 12 -10 9Z" fill="#ffd29f" stroke="#ad6242" stroke-width="1.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-8 -5Q-5 -11 4 -10M-7 -2L-6 4" fill="none" stroke="#ffe2b2" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-12 23Q-5 19 7 21M-10 27L2 25M-11 59Q1 54 13 59" fill="none" stroke="#ad6242" stroke-width="2.2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-9 18L2 16M-7 52L6 51" fill="none" stroke="#ffe0a6" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
<g transform="translate(541 234) rotate(55) scale(0.82)">
<path d="M-10 9L-10 -2Q-10 -12 0 -13Q10 -13 10 -4L10 8Q1 12 -10 9Z" fill="#ffd29f" stroke="#ad6242" stroke-width="1.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-8 -5Q-5 -11 4 -10M-7 -2L-6 4" fill="none" stroke="#ffe2b2" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-9 22Q1 17 9 21M-12 27L2 24" fill="none" stroke="#ad6242" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
</svg>"""],
	"shade": [Rect2(242, 70, 336, 405), """<svg xmlns="http://www.w3.org/2000/svg" width="336" height="405" viewBox="242 70 336 405">
<path d="M322 431Q324 402 313 371Q291 320 293 277L283 241L265 191Q260 174 272 170Q284 165 292 181L323 233Q332 247 333 232L312 143Q307 122 323 118Q338 115 344 134L371 214Q377 227 379 212L371 109Q370 90 387 87Q404 85 408 104L420 208Q421 219 427 208L447 126Q452 107 466 110Q483 114 478 135L461 237Q458 251 470 257C494 262 516 221 539 219Q555 216 561 228Q563 237 548 247L510 291Q494 307 482 339Q468 367 437 386L426 424L426 470L321 469Z" fill="#693f2c" stroke="#693f2c" stroke-width="7" stroke-linejoin="round" stroke-linecap="round" opacity="0.38"/>
</svg>"""],
	"grey": [Rect2(248, 372, 236, 154), """<svg xmlns="http://www.w3.org/2000/svg" width="236" height="154" viewBox="248 372 236 154">
<path d="M301 383Q367 403 443 383L454 408L462 452L475 524H256L277 426Z" fill="#506771" stroke="#33242a" stroke-width="5" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M302 405L345 436L312 506L378 453L415 512L463 510L447 428L422 410Z" fill="#293d4a" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M294 418L321 431L281 507L276 472ZM395 436L430 420L455 494L427 470Z" fill="#809397" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M299 382Q367 399 441 381L454 413Q368 450 283 414Z" fill="#334853" stroke="#33242a" stroke-width="4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M296 390Q359 409 443 389M290 411Q367 435 449 409" fill="none" stroke="#98a09a" stroke-width="4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M308 420L355 433L343 467L289 449Z" fill="#63757b" stroke="#33242a" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M308 427L306 437M318 430L316 440M331 434L329 444M344 436L342 446M307 447L319 451M326 452L339 457" fill="none" stroke="#d6c099" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</svg>"""],
	"indigo": [Rect2(248, 372, 236, 154), """<svg xmlns="http://www.w3.org/2000/svg" width="236" height="154" viewBox="248 372 236 154">
<path d="M301 383Q367 403 443 383L454 408L462 452L475 524H256L277 426Z" fill="#25426b" stroke="#33242a" stroke-width="5" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M302 405L345 436L312 506L378 453L415 512L463 510L447 428L422 410Z" fill="#172642" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M294 418L321 431L281 507L276 472ZM395 436L430 420L455 494L427 470Z" fill="#426398" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M299 382Q367 399 441 381L454 413Q368 450 283 414Z" fill="#162a4e" stroke="#33242a" stroke-width="4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M296 390Q359 409 443 389M290 411Q367 435 449 409" fill="none" stroke="#e7b269" stroke-width="4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M309 403L321 416L333 408L345 419L360 412L373 422L385 411L398 417L411 406L424 412L434 399" fill="none" stroke="#bf8843" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</svg>"""],
	"grip": [Rect2(7, -97, 266, 180), """<svg xmlns="http://www.w3.org/2000/svg" width="266" height="180" viewBox="7 -97 266 180">
<path d="M39 -69Q59 -87 95 -73L147 -63L190 -34L248 -12L247 76L157 48Q125 41 107 34L70 22Q45 14 48 -4L43 -21L21 -27L24 -52Z" fill="#db8f5a" stroke="#42272a" stroke-width="4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M42 -41L105 -40L146 -24L149 18L197 41L190 55L145 42L97 30L51 9Z" fill="#ab5940" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M58 -39L101 -15L109 16Q96 34 77 19L53 2L59 -17L43 -25Z" fill="#efae76" stroke="#42272a" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M53 -42L75 -38L94 -17L79 5Q67 18 56 6L41 -17Z" fill="#e59b66" stroke="#42272a" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M55 -8L71 -16M61 -1L73 -10M79 16L93 4M94 25L103 16" fill="none" stroke="#844631" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M74 12L79 16M54 -8L60 2M161 6L197 11" fill="none" stroke="#ffd597" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</svg>"""],
	"brush": [Rect2(-7, -211, 100, 220), """<svg xmlns="http://www.w3.org/2000/svg" width="100" height="220" viewBox="-7 -211 100 220">
<path d="M0 0Q-3 -14 3 -24L10 -35L21 -31Q19 -15 10 -10Z" fill="#292232" stroke="#33242a" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M4 -24L10 -34L20 -30L14 -18L8 -21L5 -14Z" fill="#796257" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M10 -30L6 -22M15 -27L11 -18" fill="none" stroke="#cfb687" stroke-width="1.7" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M7 -35L65 -197L79 -192L21 -30Z" fill="#a95627" stroke="#271a1a" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M11 -36L69 -194" fill="none" stroke="#e5a24f" stroke-width="5" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M19 -38L74 -191" fill="none" stroke="#643a22" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M4 -35L12 -52L28 -46L22 -29Z" fill="#322331" stroke="#33242a" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M7 -38L23 -32M12 -48L26 -43M59 -180L74 -175" fill="none" stroke="#d2a459" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M62 -189L67 -204L82 -198L77 -184Z" fill="#292432" stroke="#33242a" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M65 -193L78 -188" fill="none" stroke="#f2c573" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</svg>"""],
	"grip_top": [Rect2(6, -93, 258, 162), """<svg xmlns="http://www.w3.org/2000/svg" width="258" height="162" viewBox="6 -93 258 162">
<path d="M91 -63Q79 -86 60 -87L38 -86Q19 -82 17 -62L16 -48Q20 -38 30 -42L37 -57L54 -61L71 -38L95 -25L122 -19L170 22L228 32L240 -30L170 -53L129 -75Q106 -86 91 -63Z" fill="#efae73" stroke="#42272a" stroke-width="4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M24 -65L30 -79L61 -82L78 -75L82 -64L60 -72L33 -63L27 -49L20 -50Z" fill="#ffc989" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M37 -81L43 -67M42 -80L47 -69M70 -77L64 -67M93 -62L103 -48L127 -37M151 -52L180 -27" fill="none" stroke="#844631" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M158 -23Q124 -42 96 -46L65 -62Q51 -69 39 -59L24 -44Q14 -34 23 -25Q31 -18 46 -25L63 -32L104 -5Q133 16 171 14L203 26L210 -9Z" fill="#f2b276" stroke="#42272a" stroke-width="3.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M31 -43L47 -58L58 -58L88 -42L124 -35L145 -19L115 -29L95 -26L66 -44Z" fill="#ffcc8b" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M24 -38L35 -47L46 -35L34 -27Q22 -24 24 -38Z" fill="#ffe0a8" stroke="#844631" stroke-width="1.6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M54 -54L60 -43M60 -55L67 -45M96 -35L106 -23M141 -10L152 -6" fill="none" stroke="#844631" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M122 -65L148 -56M165 -24L191 -10" fill="none" stroke="#ffc884" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</svg>"""],
	"brush_sleeve": [Rect2(140, -126, 900, 300), """<svg xmlns="http://www.w3.org/2000/svg" width="900" height="300" viewBox="140 -126 900 300">
<g transform="translate(203 10)">
<path d="M-8 -66L82 -64L164 -77L805 -126L805 131L214 114L29 85L-16 65Z" fill="#244472" stroke="#33242a" stroke-width="5" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M16 -29L133 -49L94 -31L313 -59L757 -74L781 -4L240 1L101 18L285 47L149 70L49 72L8 61Z" fill="#13243d" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-3 -61L100 -58L49 -44L2 -39ZM74 -1L141 -18L269 -20L171 -11L102 4ZM52 63L124 37L104 57L264 76Z" fill="#446696" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-26 -59L14 -68L21 66L-19 74L-29 20Z" fill="#13243d" stroke="#33242a" stroke-width="4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-17 -57L-10 66M6 -63L13 62" fill="none" stroke="#d9a251" stroke-width="3.5" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-14 -48L1 -37L-12 -23L3 -7L-10 7L3 21L-8 35L3 48L-7 59" fill="none" stroke="#c49350" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
</svg>"""],
	"measuring": [Rect2(56, -56, 214, 150), """<svg xmlns="http://www.w3.org/2000/svg" width="214" height="150" viewBox="56 -56 214 150">
<path d="M91 -17L132 -38Q156 -52 182 -36L231 -24L252 -22L262 45L217 62L149 83Q120 90 109 62L76 43L81 16Z" fill="#c9824f" stroke="#42272a" stroke-width="4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M90 -8L201 1L160 25L132 75L95 53Z" fill="#965137" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<g transform="translate(0 0)">
<path d="M68 8Q64 -8 80 -7L98 -4L109 28L107 49Q101 61 87 52L75 41L80 20Z" fill="#d68f55" stroke="#42272a" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M72 6L84 1L101 15L94 31L104 45L93 50L82 36L85 19Z" fill="#ac5733" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M73 4L78 0L93 2" fill="none" stroke="#ffd18d" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M84 29L97 24M87 34L99 28" fill="none" stroke="#844631" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
<g transform="translate(23 8)">
<path d="M68 8Q64 -8 80 -7L98 -4L109 28L107 49Q101 61 87 52L75 41L80 20Z" fill="#d68f55" stroke="#42272a" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M72 6L84 1L101 15L94 31L104 45L93 50L82 36L85 19Z" fill="#ac5733" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M73 4L78 0L93 2" fill="none" stroke="#ffd18d" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M84 29L97 24M87 34L99 28" fill="none" stroke="#844631" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
<g transform="translate(46 16)">
<path d="M68 8Q64 -8 80 -7L98 -4L109 28L107 49Q101 61 87 52L75 41L80 20Z" fill="#d68f55" stroke="#42272a" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M72 6L84 1L101 15L94 31L104 45L93 50L82 36L85 19Z" fill="#ac5733" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M73 4L78 0L93 2" fill="none" stroke="#ffd18d" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M84 29L97 24M87 34L99 28" fill="none" stroke="#844631" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
<path d="M174 -19L199 -12L213 -7M177 53L199 45" fill="none" stroke="#e7aa68" stroke-width="4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</svg>"""],
	"index": [Rect2(-12, -66, 237, 82), """<svg xmlns="http://www.w3.org/2000/svg" width="237" height="82" viewBox="-12 -66 237 82">
<path d="M0 -24Q-8 -27 -5 -38Q-2 -48 13 -48L53 -53L103 -51L144 -57Q171 -61 186 -38L207 -17L173 3L143 -20Q100 -12 74 -24L36 -25Z" fill="#d48b52" stroke="#42272a" stroke-width="4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-1 -39L10 -45L52 -50L111 -47L150 -54L170 -45L176 -33L146 -40L110 -35L58 -40L20 -34Z" fill="#efae6e" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M1 -37Q0 -44 11 -44L24 -44L26 -33L8 -32Z" fill="#e8b47e" stroke="#844631" stroke-width="1.5" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M37 -49L41 -40L39 -30M46 -48L47 -37M75 -49L79 -38L77 -28M81 -51L85 -40M132 -47L142 -32" fill="none" stroke="#874938" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M5 -42L20 -42M55 -48L70 -47M99 -46L125 -47" fill="none" stroke="#ffe09b" stroke-width="2.5" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</svg>"""],
	"thumb": [Rect2(-12, -7, 258, 102), """<svg xmlns="http://www.w3.org/2000/svg" width="258" height="102" viewBox="-12 -7 258 102">
<path d="M-2 9Q-2 0 12 -1L40 1Q68 3 88 24L110 39L152 37L194 18L224 30Q196 71 149 78L107 72L75 55L52 34L15 26Q-4 24 -2 9Z" fill="#d99459" stroke="#42272a" stroke-width="4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M14 21L63 24L92 49L119 60L169 54L204 36L181 61L145 71L110 68L79 52L52 31Z" fill="#ad5c37" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M6 12L36 5L65 11L85 26L61 18L23 19Z" fill="#f6b572" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M4 10Q6 3 17 4L29 6L29 19L10 19Z" fill="#e9ae78" stroke="#844631" stroke-width="1.5" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M41 6L38 22M47 7L43 19M72 23L63 34M80 27L69 40M122 45L150 43" fill="none" stroke="#844631" stroke-width="2.1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M9 7L23 8M94 39L112 44M55 9L64 13" fill="none" stroke="#ffe0a2" stroke-width="2.3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</svg>"""],
	"old_sleeve": [Rect2(166, -134, 915, 297), """<svg xmlns="http://www.w3.org/2000/svg" width="915" height="297" viewBox="166 -134 915 297">
<g transform="translate(225 10)">
<path d="M-8 -66L82 -64L164 -77L805 -126L805 131L214 114L29 85L-16 65Z" fill="#465e69" stroke="#33242a" stroke-width="5" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M16 -29L133 -49L94 -31L313 -59L757 -74L781 -4L240 1L101 18L285 47L149 70L49 72L8 61Z" fill="#263747" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-3 -61L100 -58L49 -44L2 -39ZM74 -1L141 -18L269 -20L171 -11L102 4ZM52 63L124 37L104 57L264 76Z" fill="#77898b" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-26 -59L14 -68L21 66L-19 74L-29 20Z" fill="#263747" stroke="#33242a" stroke-width="4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-17 -57L-10 66M6 -63L13 62" fill="none" stroke="#baa681" stroke-width="3.5" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M20 -30L76 -36L83 8L28 18Z" fill="#68767b" stroke="#263747" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M29 -27L30 -18M40 -29L41 -20M54 -30L55 -22M66 -32L68 -24M34 5L48 3M59 1L73 -1" fill="none" stroke="#c6b796" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
</svg>"""],
	"press": [Rect2(-11, -55, 250, 156), """<svg xmlns="http://www.w3.org/2000/svg" width="250" height="156" viewBox="-11 -55 250 156">
<path d="M202 -25L149 -42L108 -48L28 -40Q5 -41 6 -26Q6 -18 19 -17L77 -15L15 -2Q-3 1 -3 13Q0 24 16 21L66 10L45 22Q33 28 41 40L56 42L74 39L62 47Q59 58 75 59L117 51L145 41L122 66Q110 86 129 90L167 62L206 24L225 22L226 -20Z" fill="#e8a467" stroke="#42272a" stroke-width="4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M12 -30L39 -38L108 -44L154 -35L119 -31L76 -26L22 -23ZM3 10L72 -11L119 -11L96 -5L46 6L6 16ZM50 28L95 12L129 9L98 22L50 37Z" fill="#fac98d" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M74 -16L118 -21M66 10L105 -1M74 39L104 25M146 41L165 22M41 -34L44 -23M38 -1L41 11M62 -36L66 -24" fill="none" stroke="#844631" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M9 10L18 8M16 -29L27 -29M50 33L59 30" fill="none" stroke="#ffe2ac" stroke-width="6" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</svg>"""],
	"support": [Rect2(-310, -116, 434, 200), """<svg xmlns="http://www.w3.org/2000/svg" width="434" height="200" viewBox="-310 -116 434 200">
<path d="M-305 -51L-214 -42L-142 -67L-101 -101Q-83 -112 -65 -94L-24 -79L64 -75Q98 -76 100 -55Q101 -45 88 -42Q110 -43 111 -28Q112 -14 98 -9Q118 -3 105 18L90 26Q99 47 71 51L-80 73L-200 49L-281 46Z" fill="#d38a51" stroke="#42272a" stroke-width="5" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-184 -29L-94 -47L39 -62L87 -46L77 -35L93 -14L79 1L88 26L69 41L-68 58L-167 41Z" fill="#a45234" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M38 -39L90 -42M49 -8L98 -9M38 22L90 26M-124 -11L-156 33" fill="none" stroke="#844631" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M51 -69L79 -69L91 -61M69 -32L94 -36L101 -31M72 3L95 -2M-199 -38L-171 -49" fill="none" stroke="#ffca83" stroke-width="4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</svg>"""],
	"assist": [Rect2(-257, -80, 281, 145), """<svg xmlns="http://www.w3.org/2000/svg" width="281" height="145" viewBox="-257 -80 281 145">
<path d="M-237 -34L-155 -54L-112 -51L-86 -45L-49 -66Q-21 -76 -8 -60Q2 -46 -22 -34L-51 -13L-82 7L-100 33L-146 48L-246 47Z" fill="#de985e" stroke="#42272a" stroke-width="4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-172 -38L-130 -28L-86 -31L-41 -54L-18 -53L-73 -8L-91 20L-143 42L-219 33Z" fill="#b46439" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-45 -64Q-20 -71 -12 -58L-28 -45L-46 -48Z" fill="#eab478" stroke="#844631" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-141 -44L-106 -42L-92 -38M-77 -42L-58 -53M-34 -62L-24 -62M-125 20L-106 8" fill="none" stroke="#ffd18b" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-65 -47L-53 -31M-70 -43L-59 -27M-149 -26L-106 -17M-130 38L-111 26" fill="none" stroke="#844631" stroke-width="2.5" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</svg>"""],
	"support_sleeve": [Rect2(-1040, -117, 863, 274), """<svg xmlns="http://www.w3.org/2000/svg" width="863" height="274" viewBox="-1040 -117 863 274">
<g transform="scale(-1,1)">
<g transform="translate(213 7)">
<path d="M-8 -66L82 -64L164 -77L805 -126L805 131L214 114L29 85L-16 65Z" fill="#465e69" stroke="#33242a" stroke-width="5" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M16 -29L133 -49L94 -31L313 -59L757 -74L781 -4L240 1L101 18L285 47L149 70L49 72L8 61Z" fill="#263747" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-3 -61L100 -58L49 -44L2 -39ZM74 -1L141 -18L269 -20L171 -11L102 4ZM52 63L124 37L104 57L264 76Z" fill="#77898b" stroke="none" stroke-width="1" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-26 -59L14 -68L21 66L-19 74L-29 20Z" fill="#263747" stroke="#33242a" stroke-width="4" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M-17 -57L-10 66M6 -63L13 62" fill="none" stroke="#baa681" stroke-width="3.5" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M20 -30L76 -36L83 8L28 18Z" fill="#68767b" stroke="#263747" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
<path d="M29 -27L30 -18M40 -29L41 -20M54 -30L55 -22M66 -32L68 -24M34 5L48 3M59 1L73 -1" fill="none" stroke="#c6b796" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" opacity="1"/>
</g>
</g>
</svg>"""],
	"shine": [Rect2(0, 0, 228, 361), """<svg xmlns="http://www.w3.org/2000/svg" width="228" height="361" viewBox="0 0 228 361">
<path d="M0 0L119 0L224 360L141 360Z" fill="#fff4d9" stroke="none" stroke-width="0" stroke-linejoin="round" stroke-linecap="round" opacity="0.43"/>
<path d="M166 80L180 80L212 185L190 174Z" fill="#ffffff" stroke="none" stroke-width="0" stroke-linejoin="round" stroke-linecap="round" opacity="0.35"/>
</svg>"""],
	"tagshadow": [Rect2(0, 0, 130, 101), """<svg xmlns="http://www.w3.org/2000/svg" width="130" height="101" viewBox="0 0 130 101">
<path d="M10 25L107 6L122 61L108 76L48 92L41 80L20 78Z" fill="#40241e" stroke="#33242a" stroke-width="5" stroke-linejoin="round" stroke-linecap="round" opacity="0.55"/>
</svg>"""]
}
