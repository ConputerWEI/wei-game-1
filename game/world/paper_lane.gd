extends RefCounted
## 「纸人不落地」的舞台。只按当前页和 0..1 的进度取样，跳过、暂停均由驿馆处理。
const ATLAS := preload("res://world/inn_street_props.png")
const ROOMS := preload("res://world/inn_rooms.png")
const BANK := preload("res://world/bank.png")
const CAST := preload("res://world/travellers.png")
const JUDGE := Rect2(142, 678, 342, 534)
const STOPS: Array[Vector2] = [Vector2(430, 644), Vector2(886, 622), Vector2(1342, 608)]
const METHODS := ["pole", "umbrella", "wall"]
const INK := Color("#261e26")
const BAMBOO := Color("#b98948")
const SILK := Color("#ffe4a9")
const HIGHLIGHT := Color("#ffe1a0")
const MUD := Color("#674130")
const WATER := Color("#bbd8dc")
const SHADOW := Color("#100e1e7d")
const BOOTS := Vector2(108, -34)
# 对应主角侧跑 20–25 帧的前手，坐标相对 2 倍图的脚底。
const GRIP: Array[Vector2] = [Vector2(40,-74),Vector2(31,-72),Vector2(41,-78),
	Vector2(26,-60),Vector2(23,-58),Vector2(39,-79)]

var _chosen := ""
var _page := ""
var _method := ""
var _start := 0
var _drying := false
var _child_returns := false
var _used := ""
var _depart := Vector2.INF
var _walk_in := 0.0
var _damp := 0.0


func station(id: String) -> Array:
	var a: Vector2 = STOPS[_start]
	match id:
		"pole": return ["长竹竿",a+Vector2(-136,-170),a+Vector2(-96,-12),69]
		"umbrella": return ["油纸伞",a+Vector2(-120,36),a+Vector2(-77,92),69]
		"wall": return ["墙头的孩子",a+Vector2(72,-234),a+Vector2(18,-92),69]
		"wet": return ["泥水",a+Vector2(214,34),a+Vector2(122,44),76]
	return []


func walkable(p: Vector2) -> bool:
	# 只许在这一段落脚石上来回试探，不能从画面下方绕过泥沟。
	var d: Vector2 = (p - STOPS[_start]).abs()
	return d.x <= 132 and d.y <= 104 and d.x + d.y <= 212


func choose(id: String, foot: Vector2 = Vector2.INF) -> void:
	# 第二次成功直接进入 debt，状态表的 moves 此时已清空。
	_chosen = id if id in METHODS else ""
	_depart = foot if _page == "s02" and (id in METHODS or id == "wet") else Vector2.INF


func begin(page: String, moves: Array) -> float:
	_drying = page == "s02" and _page == "wet"
	_child_returns = page == "s02" and _page == "wall"
	_used = moves[0] if not moves.is_empty() else ""
	_page = page
	_method = page if page in METHODS else ""
	_start = mini(1, moves.size()) if page in ["s02", "wet"] else 0
	if page == "debt":
		_method = _chosen
		_start = 2 if _method.is_empty() else 1
	elif page in ["paper", "swallow"]:
		_start = 2
	_chosen = ""
	_walk_in = 0.0
	if _depart.is_finite() and (_method != "" or page == "wet"):
		_walk_in = minf(0.34, _depart.distance_to(STOPS[_start])/430.0)
	match page:
		"pole": return 1.92 + _walk_in
		"umbrella": return 2.15 + _walk_in
		"wall": return 2.33 + _walk_in
		"wet": return 2.18 + _walk_in
		"debt": return 0.62 if _method.is_empty() else 2.70 + _walk_in
		"swallow", "paper": return 2.45
	return 1.08 if _drying or _child_returns else 0.62


func _progress(t: float) -> float:
	if _walk_in > 0.0:
		t = clampf(inverse_lerp(_walk_in / (2.15 + _walk_in), 1.0, t), 0.0, 1.0)
	return minf(t / 0.8, 1.0) if _page == "debt" and not _method.is_empty() else t


func feet(t: float) -> Vector2:
	var a: Vector2 = STOPS[_start]
	var u := _progress(t)
	if _walk_in > 0.0 and u == 0.0:
		return _depart.lerp(a, smoothstep(0.0, _walk_in / (2.15 + _walk_in), t))
	if _page == "wet":
		var step := smoothstep(0.05, 0.37, u) - smoothstep(0.53, 0.9, u)
		return a + Vector2(128 * step, 16 * step + 11 * sin(PI * smoothstep(0.32, 0.55, u)))
	if _page == "swallow":
		var leap := smoothstep(0.08, 0.48, u)
		return a.lerp(Vector2(1264, 435), leap) - Vector2(0, 101 * 4 * leap * (1.0 - leap))
	if _method.is_empty():
		return a
	var b: Vector2 = STOPS[_start + 1]
	if _method == "pole":
		# 竹篙落点固定，手沿圆弧越过沟，落地前先收腿。
		var phase := smoothstep(0.15, 0.82, u)
		var angle := lerpf(-1.20, 1.20, phase)
		var radius := (b.x - a.x) * 0.5 / sin(1.20)
		var point := a.lerp(b, 0.5 + sin(angle) * 0.5 / sin(1.20))
		point.y -= radius * (cos(angle) - cos(1.20))
		point.y += 9 * sin(PI * smoothstep(0.82, 0.96, u))
		return point
	var walk := smoothstep(0.2, 0.85, u)
	var foot := a.lerp(b, walk)
	foot.y += 13 * sin(walk * PI) - 5 * absf(sin(walk * PI * 6))
	return foot


static func _oval(c: Node2D, center: Vector2, rx: float, ry: float, tint: Color) -> void:
	c.draw_set_transform(center, 0, Vector2(1, ry / rx))
	c.draw_circle(Vector2.ZERO, rx, tint)
	c.draw_set_transform(Vector2.ZERO)


func paint(c: Node2D) -> void:
	# 只在换页时画。纸扎铺退至左侧檐内，右侧敞廊露出远山，门槛外才是两道水沟。
	c.draw_texture_rect_region(ROOMS, Rect2(1054,0,866,493),Rect2(1080,472,578,223),Color("#d1dae6"))
	c.draw_texture_rect_region(ROOMS, Rect2(-26,0,1172,492),Rect2(8,471,821,251))
	c.draw_texture_rect_region(ROOMS, Rect2(0,480,1920,603),Rect2(845,702,819,234),Color("#c9d4de"))
	c.draw_texture_rect_region(ROOMS, Rect2(0,474,1146,30),Rect2(12,689,810,16))
	c.draw_texture_rect_region(ROOMS, Rect2(0,504,1139,23),Rect2(62,50,227,8),Color("#bdac9e"))
	c.draw_rect(Rect2(0,527,1140,12),SHADOW)
	# 矮墙两端留出铺门和巷口。瓦当、砖面与柱础直接取自同一图集。
	for i in 5:
		var x := 373 + 222*i
		c.draw_texture_rect_region(ROOMS,Rect2(x,426,223,74),Rect2(1242,167,143,47),Color("#929cba"))
	c.draw_texture_rect_region(ROOMS,Rect2(359,404,1137,43),Rect2(845,471,814,27),Color("#c4cbd1"))
	for x: int in [360,1466]:
		c.draw_texture_rect_region(ROOMS,Rect2(x,444,31,59),Rect2(1398,183,23,43))
	c.draw_rect(Rect2(374,500,1108,7),SHADOW)
	for i in 2:
		var mid: Vector2 = STOPS[i].lerp(STOPS[i+1],0.5)
		_ditch(c, mid, i)
	for i: int in STOPS.size():
		_stone(c, STOPS[i], i)
	if _page == "s02":
		var a: Vector2 = STOPS[_start]
		if _used != "pole":
			# 靠着门槛的长篙，朱缨和竹节让它跟墙后扎纸的短竹分开。
			var butt := a + Vector2(-151,6)
			var tip := butt + Vector2(43,-256)
			_oval(c,butt,20,5,SHADOW)
			_bamboo(c,butt,tip,11)
			for side: int in [-1,1]:
				var knot := tip + Vector2(-4,24)
				c.draw_line(knot,knot+Vector2(side*16,31),Color("#ac3b21"),6)
				c.draw_line(knot+Vector2(-7,0),knot+Vector2(7,0),SILK,4)
		if _used != "umbrella":
			_parasol(c,a + Vector2(-134,108))


# 给凹凸不齐的石面和泥岸取局部纹理，避免在石板街上盖两块平涂色。
static func _patch(c: Node2D, points: PackedVector2Array, texture: Texture2D,
		origin: Vector2, scale: Vector2, tint: Color) -> void:
	var uv := PackedVector2Array()
	for p: Vector2 in points:
		uv.append((origin + p*scale) / texture.get_size())
	c.draw_colored_polygon(points, tint, uv, texture)


static func _stone(c: Node2D, at: Vector2, index: int) -> void:
	var angle := 0.024*sin(2.0+index*4.0)
	var lip := PackedVector2Array([Vector2(-166,-65),Vector2(-124,-109),Vector2(80,-114),
		Vector2(148,-92),Vector2(165,-38),Vector2(156,71),Vector2(106,104),
		Vector2(67,108),Vector2(59,103),Vector2(43,111),Vector2(-93,112),
		Vector2(-158,80),Vector2(-163,22),Vector2(-155,2)])
	c.draw_set_transform(at+Vector2(5,29),angle)
	c.draw_colored_polygon(lip,SHADOW)
	c.draw_set_transform(at+Vector2(0,18),angle)
	var offset := Vector2(990+index*172,813)
	_patch(c,lip,ROOMS,offset,Vector2(0.67,0.65),Color("#827478"))
	c.draw_set_transform(at,angle)
	_patch(c,lip,ROOMS,offset,Vector2(0.67,0.65),Color("#ffeccc"))
	c.draw_polyline(lip,Color("#464047"),4)
	c.draw_polyline(lip.slice(5,12),Color("#cfb28d"),3)
	c.draw_polyline(PackedVector2Array([lip[8],Vector2(51,93),Vector2(39,89),Vector2(30,71)]),
		Color("#474244"),3)
	c.draw_set_transform(Vector2.ZERO)


static func _ditch(c: Node2D, mid: Vector2, seed: int) -> void:
	c.draw_set_transform(mid,0.0)
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in 20:
		var y := -77.0 + i*29
		var bend := sin(0.6*i + seed*3.2)*13 + 0.18*y
		var width := 30.0 + minf(i*17.0,51.0) + maxf(0,y-81)*0.24
		left.append(Vector2(bend-width-(i*31%17),y))
		right.append(Vector2(bend+width+(i*13%18),y))
	right.reverse()
	var bed := left+right
	var origin := Vector2(355+seed*452,196)
	_patch(c,bed,BANK,origin,Vector2(1.1,1.25),Color("#b17575"))
	var wet := PackedVector2Array()
	for p: Vector2 in bed:
		wet.append(Vector2(p.x*0.82,p.y+12))
	_patch(c,wet,BANK,origin,Vector2(0.67,1.12),Color("#89616e"))
	c.draw_colored_polygon(wet,Color("#47555e8c"))
	for i in 44:
		var p := Vector2(0.0,float((i*47)%490)-36)
		p.x = p.y*0.15 + sin(7.56*i)*(26+p.y*0.14)
		var d := Vector2(4.0+i*17%48,0)
		c.draw_line(p-d,p+d,Color("#c9e4eb65") if i%3 else Color("#edbe787e"),2+i%3)
	for i in 6:
		var p := Vector2(-4+sin(i*7.1)*33,5+i*72)
		c.draw_arc(p,14+i*2,0.36,2.4,8,Color("#fbd09885"),3)
	c.draw_set_transform(Vector2.ZERO)


static func _parasol(c: Node2D, p: Vector2) -> void:
	_oval(c,p,53,11,SHADOW)
	_bamboo(c,p,p+Vector2(-26,-157),6)
	c.draw_set_transform(p,-0.16)
	var top := Vector2(0,-143)
	for i in 6:
		var left := Vector2(-57+i*19,-81+absf(i-3)*3)
		var right := Vector2(left.x+19,-81+absf(i-2)*3)
		var mid := left.lerp(right,0.5)+Vector2(0,4)
		var shade := Color("#b73a25") if i%2 else Color("#de6041")
		c.draw_polygon(PackedVector2Array([top,left,mid,right]),PackedColorArray([SILK,shade,shade,shade]))
		c.draw_line(top,left,Color("#943326"),2)
		c.draw_polyline(PackedVector2Array([left,mid,right]),SILK,3)
	c.draw_line(top,top-Vector2(0,12),INK,6)
	c.draw_set_transform(Vector2.ZERO)


static func _yoke(c: Node2D, foot: Vector2, judge: Vector2) -> void:
	# 束带固定在肩上。另一手撑竿时，竹托仍压在肩背，不跟着拳头上下抡。
	var knot := foot.round() + Vector2(0,-79)
	var end := judge - Vector2(0,59)
	var along := knot.direction_to(end)
	_bamboo(c,knot-19*along,end,6)
	c.draw_line(knot-Vector2(6,0),knot+Vector2(6,16),INK,10)
	c.draw_line(knot-Vector2(6,0),knot+Vector2(6,16),Color("#324c6d"),6)
	for i in 3:
		var p := knot+along*(i*4-5)
		c.draw_line(p-Vector2(3,5),p+Vector2(2,5),Color("#e5be74") if i != 1 else MUD,3)


func carry(c: Node2D, foot: Vector2) -> void:
	var p := foot + BOOTS - Vector2(0,29*_damp)
	_oval(c, Vector2(p.x,foot.y),51,8,SHADOW)
	_yoke(c,foot,p)
	_puppet(c,p,0,_damp)


func draw(c: Node2D, t: float, person: Callable) -> void:
	var u := _progress(t)
	var foot := feet(t)
	var a: Vector2 = STOPS[_start]
	var lift := smoothstep(0.26,0.425,u)-smoothstep(0.60,0.76,u) if _method == "wall" else 0.0
	var arrival := smoothstep(0.76, 1.0, t) if _page == "debt" and _start == 1 else float(_start == 2)
	var wet := smoothstep(0.30, 0.4, u) if _page == "wet" else 1.0 - smoothstep(0.12, 0.84, t) if _drying else 0.0
	var tap := smoothstep(0.48, 0.58, t) - smoothstep(0.58, 0.65, t) if _page == "swallow" else 0.0
	var judge := _boots(foot, u, tap)
	var canopy := smoothstep(0.02, 0.19, u) - smoothstep(0.82, 0.98, u) if _method == "umbrella" else 0.0
	var swing := sin(u * TAU) * (-0.23 if _method == "pole" else 0.08)
	if _method == "wall":
		swing = -0.26 * sin(TAU * smoothstep(0.11, 0.44, u)) + 0.21 * sin(TAU * smoothstep(0.59, 0.89, u))
	_cast(c, person, t, u, lift, arrival, judge, swing)
	if _page == "s02":
		# 场内自由走动时由驿馆绘制主角，再以同一落脚点调用 carry。
		_damp = wet
		if _drying:
			_brazier(c,a+Vector2(108,21),1.0-smoothstep(0.7,1.0,t),t)
		return
	var moving := foot.distance_squared_to(feet(maxf(0, t - 0.014))) > 0.02
	var air := (_method == "pole" and u > 0.15 and u < 0.82) or (_page == "swallow" and t > 0.08 and t < 0.48)
	var reverse := _page == "wet" and u > 0.52 and u < 0.9
	var frame := 20 + int(foot.distance_to(a) / 24) % 6 if moving else 2
	var hand := foot.round() + Vector2(-15,-52)
	if moving:
		hand = foot.round() + GRIP[frame-20]*Vector2(-1 if reverse else 1,1)
	elif _page == "swallow":
		frame = 3
		hand = foot.round() + Vector2(43,-86)
	if air:
		_oval(c, Vector2(foot.x, a.y), 43, 9, SHADOW)
	if _method == "pole":
		_vault(c, a, u, hand)
	if canopy > 0:
		_umbrella(c, foot, hand, canopy, u)
	person.call(frame, foot, 2.0, reverse, Vector2.ZERO, "", INF, not air, 1.0)
	if _page == "wet":
		_brazier(c,a + Vector2(108,21),smoothstep(0.64,0.92,u),u)
		_splash(c,a + Vector2(233,19),smoothstep(0.29,0.62,u),true)
	if _page == "swallow":
		_strings(c, hand, judge, t, tap)
	elif not (_method == "wall" and u > 0.11 and u < 0.89):
		_yoke(c,foot,judge)
	var shadow_y := lerpf(a.y, feet(1.0).y, u) if _page != "swallow" else 608.0
	_oval(c, Vector2(judge.x, shadow_y), 51, 8, SHADOW)
	_puppet(c, judge, swing, wet)
	if _page in ["paper", "swallow", "debt"]:
		_contract(c, t, arrival)


func _boots(foot: Vector2, u: float, tap: float) -> Vector2:
	var p := foot + BOOTS
	if _method == "wall":
		var up := smoothstep(0.11, 0.44, u)
		var down := smoothstep(0.59, 0.89, u)
		var perch := Vector2(STOPS[_start].x + 372, 321)
		p = (foot + BOOTS).lerp(perch, up).lerp(foot + BOOTS, down)
		p.y -= 94 * (sin(PI * up) + sin(PI * down))
	elif _page == "wet":
		p.y += 37 * (smoothstep(0.23, 0.39, u) - smoothstep(0.44, 0.56, u))
		p.y -= 29 * smoothstep(0.63, 0.89, u)
	elif _drying:
		p.y -= 29 * (1.0 - smoothstep(0.67, 1.0, u))
	elif _page == "swallow":
		p = STOPS[2] + BOOTS - Vector2(0, 29 * smoothstep(0.33, 0.46, u) + tap * 58)
	elif _method == "pole":
		p.y += 31 * sin(PI * smoothstep(0.02, 0.25, u))
	return p


static func _puppet(c: Node2D, p: Vector2, angle: float, wet: float) -> void:
	# 纸偶是一件硬纸扎物。旋转绕竹托，整张原画使用同一个比例。
	c.draw_set_transform(p - Vector2(0, 59), angle, Vector2.ONE * 0.34)
	c.draw_texture_rect_region(ATLAS, Rect2(Vector2(-171, -531 + 59 / 0.34), JUDGE.size), JUDGE)
	if wet > 0:
		for x: int in [-47, 46]:
			c.draw_rect(Rect2(x - 26, 153, 52, 18), Color(BAMBOO, wet * 0.86))
			c.draw_rect(Rect2(x - 18, 144, 15, 12), Color(BAMBOO, wet))
			c.draw_rect(Rect2(x + 8, 148, 12, 8), Color(MUD, wet))
	c.draw_set_transform(Vector2.ZERO)


static func _sleeve(c: Node2D, side: int, lift: float, sole: Vector2) -> void:
	# 远袖在身后，近袖绕开脸。接物时先抬肘再翻掌，掌面贴住转动后的靴底。
	var far := side < 0
	var shoulder := Vector2(-10 if far else 2,-38)
	var elbow := Vector2(-14 if far else 6,-30).lerp(Vector2(-29 if far else -17,-43 if far else -37),lift)
	elbow.x -= 4*sin(lift*PI)
	var rest := Vector2(-16 if far else 4,-23)
	var palm := rest.lerp(sole + Vector2(0,2),lift)
	var wrist := palm+palm.direction_to(elbow)*4.0
	var arm := PackedVector2Array([shoulder,elbow,wrist])
	c.draw_polyline(arm,Color("#281a1b"),9)
	c.draw_circle(elbow,4.6,Color("#281a1b"))
	var cloth := Color("#623b27") if far else Color("#865432")
	c.draw_polyline(arm,cloth,6)
	c.draw_circle(elbow,3,cloth)
	c.draw_line(shoulder+Vector2(0,-1),elbow+Vector2(0,-1),Color("#bc8750"),1.5)
	var across := elbow.direction_to(wrist).orthogonal()*3.6
	c.draw_line(wrist-across,wrist+across,Color("#37232a"),4)
	c.draw_line(wrist-across,wrist+across,Color("#e7bc77"),2)
	var fingers := Vector2(1.6+3*lift,0)
	c.draw_line(palm-fingers,palm+fingers,INK,6)
	c.draw_line(palm-fingers,palm+fingers,Color("#e8a462"),4)
	c.draw_line(palm-fingers,palm+Vector2(1,-1),Color("#ffdb9d"),2)


static func _child(c: Node2D, pos: Vector2, stride: Vector2, lift: float, grounded: bool,
		judge: Vector2, swing: float) -> void:
	# 原图第九格只取发髻、脸、围裙和两只鞋，避开端碗的手臂。上衣在图集像素坐标内补画。
	var at := pos.round()
	if grounded:
		_oval(c,at,34,7,SHADOW)
	var zoom := Vector2(-1.65 if stride.x > 0 and lift == 0 else 1.65,1.65)
	c.draw_set_transform(at,0,zoom)
	var step := roundf(2.0*sin(stride.length()/6.5))
	var tint := Color("#fff1dc")
	for i in 2:
		var x := -17+16*i
		var rise := maxf(0,step if i == 0 else -step)
		c.draw_texture_rect_region(CAST,Rect2(x,-9-rise,16,9),Rect2(192+x,147,16,9),tint)
	c.draw_texture_rect_region(CAST,Rect2(-17,-25,34,17),Rect2(175,131,34,17),tint)
	var soles: Array[Vector2] = []
	for side: int in [-1,1]:
		var seat := Vector2(-38+15*side,-105)
		if lift > 0.0:
			var boot := judge-at-Vector2(0,59)+Vector2(15*side,59).rotated(swing)
			seat = seat.lerp(boot,smoothstep(0.95,1.0,lift))
		soles.append(seat/zoom)
	_sleeve(c,-1,lift,soles[0])
	var coat := PackedVector2Array([Vector2(-7,-43),Vector2(1,-43),Vector2(6,-39),
		Vector2(5,-26),Vector2(-12,-24),Vector2(-12,-38)])
	c.draw_colored_polygon(coat,Color("#744727"))
	c.draw_polyline(coat,Color("#301e1b"),1.7)
	c.draw_line(Vector2(-8,-41),Vector2(-4,-36),Color("#cf995b"),2)
	c.draw_line(Vector2(0,-42),Vector2(-10,-29),Color("#ffdaa0"),2)
	c.draw_rect(Rect2(-12,-27,18,3),Color("#3b2020"))
	c.draw_rect(Rect2(-10,-26,10,1),Color("#d09a60"))
	c.draw_texture_rect_region(CAST,Rect2(-13,-65,33,23),Rect2(179,91,33,23),tint)
	_sleeve(c,1,lift,soles[1])
	c.draw_set_transform(Vector2.ZERO)


func _cast(c: Node2D, person: Callable, t: float, u: float, lift: float, arrival: float,
		judge: Vector2, swing: float) -> void:
	person.call(-4,Vector2(175,563),2.0,false,Vector2.ZERO,"燕师傅")
	# 孩子在矮墙上同路走。递判官时跑到沟对岸，两段走完才会跳下墙。
	var home := Vector2(STOPS[_start].x+116,426)
	var perch := Vector2(STOPS[_start].x+410,426)
	var meet := 0.0
	if _method == "wall":
		meet = smoothstep(0.0,0.34,u)
	elif _child_returns:
		home = Vector2(STOPS[0].x+410,426)
		perch = Vector2(STOPS[1].x+116,426)
		meet = smoothstep(0.0,1.0,u)
	elif not _method.is_empty():
		perch = Vector2(STOPS[_start+1].x+116,426)
		meet = smoothstep(0.13,0.83,u)
	var child := home.lerp(perch,meet).lerp(Vector2(1558,609),arrival)
	child.y -= 58*sin(PI*arrival)
	var stride := child-home if (meet > 0 and meet < 1) or (arrival > 0 and arrival < 1) else Vector2.ZERO
	_child(c,child,stride,lift,arrival==0 or arrival==1,judge,swing)
	# 巷口避雨的斗笠客和蒙面汉只在纸人过墙时惊退，讨债时才逼近。
	for i in 2:
		var recoil := sin(PI*smoothstep(0.36+i*0.04,0.86,u)) if _method == "wall" else 0.0
		var flee := smoothstep(0.65+i*0.06,1.0,t) if _page == "swallow" else 0.0
		var bow := sin(PI*smoothstep(0.52,1.0,t)) if _page == "paper" else 0.0
		var spot := Vector2(1690+i*119,517+i*17)
		var move := Vector2(-34*arrival+366*flee+29*recoil,80*arrival+bow*18-15*recoil)
		var pace := move if (arrival > 0 and arrival < 1) or flee > 0 else Vector2.ZERO
		person.call(47 if i == 0 else 17,spot+move,1.79,flee<=0,pace)


static func _bamboo(c: Node2D, start: Vector2, end: Vector2, width: float) -> void:
	c.draw_line(start, end, INK, width + 3)
	c.draw_line(start, end, BAMBOO, width)
	var along := start.direction_to(end)
	var offset := Vector2(along.y, -along.x) * width * 0.4
	c.draw_line(start + offset, end + offset, HIGHLIGHT, 1.6)
	for i in range(18, int(start.distance_to(end)), 44):
		var p := start + along * i
		c.draw_line(p - offset * 1.7, p + offset * 1.7, Color("#69502d"), 3)


static func _splash(c: Node2D, contact: Vector2, s: float, dirty: bool) -> void:
	if s <= 0 or s >= 1:
		return
	var tint := Color(BAMBOO if dirty else WATER, 1.0 - s)
	c.draw_set_transform(contact, 0.0, Vector2(1.0, 0.24))
	c.draw_arc(Vector2.ZERO, 7 + s * 69, 0, TAU, 24, tint, 4)
	c.draw_arc(Vector2.ZERO, 4 + s * 39, 0, TAU, 24, tint, 3)
	c.draw_set_transform(Vector2.ZERO)
	for i in 10:
		var speed := 22 + (i * 23) % 46
		var delta := Vector2((i - 4.5) * 19 * s, -4 * s * (1 - s) * speed)
		c.draw_rect(Rect2(contact + delta, Vector2(4, 6)), tint)


static func _vault(c: Node2D, a: Vector2, u: float, hand: Vector2) -> void:
	var pivot := a + Vector2(250, 15)
	var plant := smoothstep(0.02, 0.15, u)
	var release := smoothstep(0.82, 0.98, u)
	var base := (hand + Vector2(103, -207)).lerp(pivot, plant).lerp(hand - Vector2(108, 215), release)
	var alpha := plant - release
	if alpha > 0:
		_bamboo(c, base, hand + base.direction_to(hand) * 56, 8)
		c.draw_line(hand, hand + base.direction_to(hand) * 18, Color("#904025"), 10)
	_splash(c, pivot, smoothstep(0.14, 0.40, u), false)
	_splash(c, pivot, smoothstep(0.81, 1.0, u), false)


func _umbrella(c: Node2D, foot: Vector2, hand: Vector2, open: float, u: float) -> void:
	# 每片伞骨由收拢角度撑开。落水在碰到伞面的位置截止，汇成两端水帘。
	var gutter: float = STOPS[_start].x + 235.0
	var pressure := 1.0 - smoothstep(40, 152, absf(foot.x + 60 - gutter))
	var peak := foot + Vector2(61, -286 + pressure * 19)
	var radius := maxf(4.0, 165 * sin(open * 1.19))
	var depth := sqrt(maxf(0.0, 166.0 * 166.0 - radius * radius))
	_bamboo(c, hand, peak - Vector2(0, 10), 6)
	for i in 20:
		var x := gutter - 60 + i * 6
		var end := peak.y + depth * absf(x - peak.x) / radius if absf(x - peak.x) < radius else 626.0
		var y := fmod(u * 1080 + i * 71, maxf(1, end - 163)) + 130
		c.draw_line(Vector2(x, y), Vector2(x, y + 26), Color("#d3e6e4b0"), 2)
	for i in 10:
		var x0 := -1.0 + i * 0.2
		var x1 := x0 + 0.2
		var left := peak + Vector2(x0 * radius, depth + 11 * (1 - x0 * x0))
		var right := peak + Vector2(x1 * radius, depth + 11 * (1 - x1 * x1))
		var mid := left.lerp(right, 0.5) + Vector2(0, 4)
		var shade := Color("#b73825") if i % 2 else Color("#d3522e")
		c.draw_polygon(PackedVector2Array([peak, left, mid, right]), PackedColorArray([Color("#fff1b2"), shade, shade, shade]))
		c.draw_line(peak, left, Color("#8e3929"), 2)
		c.draw_polyline(PackedVector2Array([left, mid, right]), HIGHLIGHT, 3)
	c.draw_circle(peak, 7, INK)
	c.draw_circle(peak, 4, HIGHLIGHT)
	if pressure > 0:
		for side: int in [-1, 1]:
			var edge := peak + Vector2(side * radius, depth)
			for i in 5:
				var d := fmod(u * 5 + i * 0.2, 1.0)
				var stream := edge + Vector2(side * d * 50, d * d * 185)
				c.draw_line(stream, stream + Vector2(side * 3, 11), Color(WATER, pressure), 3)
			_splash(c, Vector2(edge.x + side * 50, foot.y), fmod(u * 6, 1.0), false)


static func _brazier(c: Node2D, p: Vector2, heat: float, t: float) -> void:
	if heat <= 0:
		return
	_oval(c, p, 54, 12, Color(SHADOW, heat * 0.4))
	c.draw_rect(Rect2(p - Vector2(32, 26), Vector2(64, 26)), Color("#402b2a", heat))
	_oval(c, p - Vector2(0, 27), 42, 15, Color(INK, heat))
	_oval(c, p - Vector2(0, 30), 36, 9, Color("#f46622", heat))
	for i in 6:
		var coal := p + Vector2(-25 + i * 10, -30 + 3 * sin(i))
		c.draw_line(coal, coal - Vector2(0, 9 + sin(t * 39 + i * 1.4) * 8), Color(HIGHLIGHT, heat), 6)
		var v := fmod(t * 1.7 + i * 0.17, 1.0)
		var mist := coal + Vector2(12 * sin(v * 9 + i), -46 - 87 * v)
		c.draw_circle(mist, 4 + 9 * v, Color(SILK, heat * (1.0 - v) * 0.47))


static func _strings(c: Node2D, hand: Vector2, p: Vector2, t: float, tap: float) -> void:
	var pull := smoothstep(0.18, 0.45, t)
	var anchor := hand.lerp(Vector2(1450, 267 - 24 * tap), pull)
	if pull > 0:
		_bamboo(c, hand, anchor, 7)
		for side: int in [-1, 1]:
			var dx := Vector2(32 * side, 0)
			c.draw_line(anchor + dx * 0.3, p - Vector2(0, 160) + dx, Color(SILK, pull), 2)
	var strike := Vector2(1370, 505)
	c.draw_rect(Rect2(strike + Vector2(-24, 0), Vector2(16, 94)), INK)
	c.draw_rect(Rect2(strike + Vector2(-47, 0), Vector2(106, 16)), Color("#582c20"))
	c.draw_line(strike - Vector2(47, 0), strike + Vector2(59, 0), BAMBOO, 5)
	c.draw_rect(Rect2(p - Vector2(107, 57), Vector2(60, 17)), INK)
	c.draw_rect(Rect2(p - Vector2(105, 55), Vector2(56, 12)), Color("#be6233"))
	var wave := smoothstep(0.65, 0.89, t)
	if wave > 0 and wave < 1:
		for side: int in [-1, 1]:
			var at := strike + Vector2(side * 26, -8)
			c.draw_line(at + Vector2(side * 22 * wave, -11 * wave), at + Vector2(side * 47 * wave, -27 * wave), Color(HIGHLIGHT, 1 - wave), 4)


func _contract(c: Node2D, t: float, arrival: float) -> void:
	var start := Vector2(1620, 519)
	var pos := start
	var angle := -0.19
	var reveal := 0.0
	if _page == "swallow":
		var toss := smoothstep(0.65, 0.98, t)
		pos = start.lerp(Vector2(1604, 661), toss) - Vector2(0, 131 * sin(PI * toss))
		angle += toss * 5
	elif _page == "paper":
		var light := smoothstep(0.02, 0.42, t)
		var give := smoothstep(0.69, 0.99, t)
		var lamp := Vector2(1221, 468)
		pos = start.lerp(lamp, light).lerp(Vector2(1406, 509), give)
		pos.y -= 68 * sin(PI * light)
		reveal = smoothstep(0.34, 0.59, t)
		angle += light * 0.19
		for i in 5:
			c.draw_circle(lamp, 96 - i * 14, Color("#ffb52d", light * 0.13))
		c.draw_line(lamp, lamp - Vector2(0, 196), Color(INK, light), 3)
		c.draw_rect(Rect2(lamp - Vector2(23, 42), Vector2(46, 84)), Color("#ffbb4e", light))
	if arrival <= 0:
		return
	c.draw_set_transform(pos, angle)
	c.draw_rect(Rect2(-35, -45, 70, 90), Color(INK, arrival))
	c.draw_rect(Rect2(-32, -42, 64, 84), Color(SILK, arrival))
	for i in 5:
		var x := 21 - i * 10
		c.draw_line(Vector2(x, -32), Vector2(x, 13 + 8 * (i % 2)), Color(MUD, arrival), 3)
		if reveal > 0:
			c.draw_line(Vector2(x - 4, -24), Vector2(x - 4, 28), Color("#416a7e", reveal), 3)
	c.draw_rect(Rect2(5, 20, 16, 16), Color("#ba3520", arrival))
	c.draw_set_transform(Vector2.ZERO)
