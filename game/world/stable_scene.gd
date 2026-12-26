extends RefCounted
## 马契上写的不是同一匹马。只有进过芦滩才让双马同框。
const GOODS := preload("res://world/inn_street_props.png")
const Parts := preload("res://world/workshop_props.gd")
const CHASE := ["cart_one","cart_two","cart_three"]
const FEET := [Vector2(1248,618),Vector2(556,646),Vector2(1149,645)]
const GRASS := Vector2(1250,583)
const REINS := Vector2(856,548)
const INK := Color("#261922")
const STRAW := Color("#ca914a")
const WATER := Color("#a6dce6")


static func station(action: String) -> Array:
	var i := ["cart_two","cart_three","horses"].find(action)
	var at: Vector2 = FEET[i]
	var feet := at + Vector2(-128 if i != 1 else 128,67)
	return [["头车","后车","车尾"][i],at-Vector2(0,117),feet,146]


static func _shade(layer: Node2D, p: Vector2, span: float) -> void:
	layer.draw_set_transform(p,0,Vector2(1,0.165))
	layer.draw_circle(Vector2.ZERO,span,Color("#150f198a"))
	layer.draw_set_transform(Vector2.ZERO)


static func _mare(layer: Node2D, x: float, y: float, dark: bool, mud: float) -> void:
	var src := Rect2(687 if dark else 60,86,512,452)
	_shade(layer,Vector2(x,y-4),129)
	layer.draw_set_transform(Vector2(x,y),0,Vector2(-1 if dark else 1,1))
	layer.draw_texture_rect_region(GOODS,Rect2(-153,-270,306,270),src,Color("#e6d9cd"))
	if mud > 0:
		# 两只前蹄上的朱泥，抹开后露出深色蹄毛。
		for dx: int in [46,61]:
			var boot := Vector2(dx,-16)
			layer.draw_line(boot,boot+Vector2(6,10),Color(Color("#914328"),mud),16)
			layer.draw_line(boot+Vector2(-4,0),boot+Vector2(2,6),Color(Color("#be6836"),mud),5)
	layer.draw_set_transform(Vector2.ZERO)


static func _wagon(layer: Node2D, at: Vector2, reversed: bool, tilt: float, phase: float) -> void:
	_shade(layer,at,96)
	layer.draw_set_transform(at,tilt,Vector2(-1 if reversed else 1,1))
	layer.draw_texture_rect(Parts.sprite("cart"),Rect2(-122,-166,244,183),false)
	# 车轴滚动。辕被桥栏挡住后，车身回弹半寸。
	var axle := Vector2(-40,-54)
	for k: int in 4:
		var d := Vector2.RIGHT.rotated(phase+k*PI/4)*36
		layer.draw_line(axle-d,axle+d,Color("#94512b"),5)
		layer.draw_line(axle-d,axle+d,Color("#e6b772"),2)
	layer.draw_circle(axle,8,Color("#59362a"))
	layer.draw_circle(axle,5,Color("#d1a568"))
	layer.draw_set_transform(Vector2.ZERO)


static func draw(layer: Node2D, page: String, t: float, actor: Callable) -> void:
	if page in CHASE:
		_road(layer,CHASE.find(page),t,actor)
		return
	if page == "lure":
		_grass(layer,t)
		_flee(layer,t,actor)
		_smoke(layer,t)
		_ford(layer,t,false)
		_ford(layer,t,true)
		return
	var both := page in ["horses","saddle","pass"]
	var mud := 1.0 if page == "s03" else (1.0-smoothstep(0.25,0.59,t) if page == "hoof" else 0.0)
	if both:
		# 同一槽边两匹马相向，鼻端刚能挨在一起。
		_mare(layer,426,611,false,0)
		_mare(layer,727,618,true,0)
	else:
		_mare(layer,514,631,false,mud)
	if page == "hoof":
		_grass(layer,0.0)
		_reins(layer)
		var wipe := smoothstep(0.25,0.62,t)
		if wipe > 0 and wipe < 1:
			var p := Vector2(656-127*wipe,598+18*sin(wipe*PI))
			layer.draw_line(p,p+Vector2(16,18),Color("#f7d6a6"),15)
		var call := smoothstep(0.63,1.0,t)
		if call > 0:
			layer.draw_arc(Vector2(637,426),14+55*call,-0.68,0.56,14,Color(1,0.89,0.58,sin(PI*call)),3)
	if page in ["pass","saddle"]:
		_wagon(layer,Vector2(1540,637),true,0,0)


static func _reins(c: Node2D) -> void:
	# 从马嚼口到桩头，空出的绳圈垂在玩家能攥住的位置。
	var line := PackedVector2Array([Vector2(649,422),Vector2(671,460),Vector2(697,488),
		Vector2(736,507),Vector2(775,515),Vector2(814,515),REINS-Vector2(0,42)])
	c.draw_polyline(line, INK, 7)
	c.draw_polyline(line, STRAW, 3)
	_shade(c, REINS+Vector2(0,48), 39)
	c.draw_set_transform(REINS)
	c.draw_rect(Rect2(-12,-68,24,118), INK)
	c.draw_rect(Rect2(-9,-65,18,110), Color("#78442d"))
	c.draw_rect(Rect2(-7,-64,5,106), Color("#ae7041"))
	c.draw_rect(Rect2(-14,-68,28,9), STRAW)
	for i in 4:
		c.draw_line(Vector2(-15,-47+i*5),Vector2(15,-42+i*5),Color("#f1c080"),4)
	var loop := PackedVector2Array([Vector2(0,-35),Vector2(20,-29),Vector2(29,-3),
		Vector2(21,15),Vector2(10,22),Vector2(-6,20),Vector2(-17,8),Vector2(-16,-16),Vector2(-5,-35)])
	c.draw_polyline(loop,INK,10)
	c.draw_polyline(loop,Color("#dd8843"),6)
	c.draw_polyline(loop,Color("#ffe095"),2)
	c.draw_rect(Rect2(-9,-38,21,13),Color("#9f291d"))
	c.draw_line(Vector2(1,-30),Vector2(-26,-6),Color("#e6421e"),6)
	c.draw_set_transform(Vector2.ZERO)


static func _grass(c: Node2D, t: float) -> void:
	_shade(c, GRASS + Vector2(0,3), 84)
	var fire := smoothstep(0.0,0.12,t)
	var ash := smoothstep(0.18,0.98,t)
	for i in 25:
		var start := GRASS + Vector2(-66+i*5, 3-(i*23)%11)
		var top := start + Vector2(18-i, -16-i*7%23) * (1-ash*0.43)
		var bend := top + Vector2(13+ash*16, -4+i*17%14)
		var stalk := PackedVector2Array([start,top,bend])
		c.draw_polyline(stalk, INK, 7)
		var color := STRAW if i%2 else Color("#89803e")
		c.draw_polyline(stalk, color.lerp(Color("#685353"),ash), 4)
		c.draw_line(top,bend,Color("#d5be80").lerp(Color("#aba19a"),ash),2)
	if t <= 0:
		return
	for i in 14:
		var age := fmod(t*3.2 + i*0.71,1.0)
		var root := GRASS + Vector2(-51+i*8, -5-i%3*4)
		var tint := Color("#ff7c2b").lerp(Color("#ffda6d"),age)
		c.draw_rect(Rect2(root,Vector2(8,4)),Color(tint,fire*(1.0-ash*0.47)))
		var spark := root + Vector2(70*age*age,-age*(36+5*i))
		c.draw_rect(Rect2(spark.round(),Vector2(4,4)),Color(tint,fire*(1.0-age)*(1.0-ash)))


static func _smoke(c: Node2D, t: float) -> void:
	# 分层的像素烟片沿风向先拔高再压向滩面，尾部的薄片随后消散。
	for i in 26:
		var age := (t - 0.035 - i*0.027) / 0.59
		if age <= 0 or age >= 1:
			continue
		var width := 11 + age*(46 + i%4*12)
		var center := GRASS + Vector2(24 + age*530 + sin(i*3.69)*age*66,
			-21 - sqrt(age)*148 - 48*age + 43*age*sin(i*4.7))
		var opacity := sin(PI*age) * (0.43 - i*0.008)
		var hue := Color("#d6d8c6") if i%3 else Color("#8e9dae")
		for j in 5:
			var s := j-2
			var half := width*(1.15 - 0.28*absi(s))
			var x := center.x + s*width*0.21 - half
			var y := center.y + s*width*0.28
			var at := Vector2(x,y).snapped(Vector2(4,4))
			c.draw_rect(Rect2(at,Vector2(half*2,ceilf(width*0.28/4)*4)),Color(hue,opacity))
	# 越过堆顶的苇屑显示风向，末帧只留下近处余烟。
	for i in 8:
		var drift := (t-0.1-i*0.06)/0.51
		if drift > 0 and drift < 1:
			var p := GRASS + Vector2(95 + drift*401, -52 - sin(PI*drift)*78 - 11*i)
			c.draw_line(p,p+Vector2(16, -4*cos(i)),Color(STRAW, sin(PI*drift)),3)


static func _flee(c: Node2D, t: float, actor: Callable) -> void:
	var run := smoothstep(0.17,0.78,t)
	var foot := Vector2(1394+612*run, 508+39*run)
	if foot.x > 1998:
		return
	actor.call(17,foot,1.60,run==0,Vector2(612*run,0))
	var hand := foot + Vector2(-28 if run>0 else 28,-39)
	c.draw_set_transform(hand,0.37*sin(run*PI*9))
	c.draw_arc(Vector2(0,21),20,PI,TAU,12,Color("#dad1b8"),3)
	c.draw_rect(Rect2(-22,18,44,33),INK)
	c.draw_rect(Rect2(-19,19,38,30),Color("#99603c"))
	for i in 4:
		c.draw_rect(Rect2(-16+i*9,20,4,28),Color("#613831"))
	c.draw_rect(Rect2(-19,17,38,6),WATER)
	c.draw_rect(Rect2(-22,39,44,5),Color("#b5a184"))
	c.draw_set_transform(Vector2.ZERO)


static func _ford(c: Node2D, t: float, dark: bool) -> void:
	# 栗马先应哨，白蹄的黑马再跟出来。按跑过的路程取步态，收步后恢复站姿。
	var progress := smoothstep(0.39,0.98,t) if dark else smoothstep(0.26,0.86,t)
	if progress <= 0:
		return
	var end := Vector2(340,621) if dark else Vector2(618,580)
	var foot := Vector2(-135,476).lerp(end,progress)
	var pace := (foot.x + 135) / 112.0
	var phase := pace * TAU
	var weight := 1.0 - smoothstep(0.86,1.0,progress)
	var zoom := 0.38 + progress*0.13
	var tint := Color("#abc0d6").lerp(Color("#f0dac1"),progress)
	var source := Vector2(687 if dark else 60,86)
	_shade(c, foot + Vector2(1,-4), 208*zoom)
	# 原图上的四条小腿各绕膝、跗关节转动，前后对角蹄同时落地。
	# 两条前蹄之间的留白很窄，用一条斜切边保留两侧完整的蹄尖。
	var bounce := weight * 7 * absf(sin(phase))
	var origin := foot - Vector2(256,449)*zoom - Vector2(0,bounce)
	c.draw_set_transform(origin,0,Vector2.ONE*zoom)
	for i in 4:
		var x0: float = [61,111,257,322][i]
		var x1: float = [111,208,322,401][i]
		var joint := Vector2([78,136,303,338][i],354)
		var side := 1.0 if i==0 or i==3 else -1.0
		var swing := weight * side * sin(phase) * 0.41
		var edges := PackedVector2Array([Vector2(x0,347),Vector2(x1,347),Vector2(x1,397),
			Vector2(333 if i==2 else x1,452),Vector2(333 if i==3 else 52 if i==0 else x0,452),Vector2(52 if i==0 else x0,397)])
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		for edge: Vector2 in edges:
			points.append(joint + (edge-joint).rotated(swing))
			uv.append((source+edge)/Vector2(GOODS.get_size()))
		c.draw_polygon(points,PackedColorArray([tint]),uv,GOODS)
	c.draw_texture_rect_region(GOODS,Rect2(0,0,512,357),Rect2(source,Vector2(512,357)),tint)
	c.draw_texture_rect_region(GOODS,Rect2(0,357,59,49),Rect2(source+Vector2(0,357),Vector2(59,49)),tint)
	c.draw_set_transform(Vector2.ZERO)
	if weight <= 0:
		return
	for i in 9:
		var age := fmod(pace*2 + i*0.33,1.0)
		var at := foot + Vector2((-81 if i%2 else 37) - age*76, -age*(1-age)*(92 + 7*i))
		var color := WATER.lerp(Color("#ccb48c"),smoothstep(0.46,0.82,progress))
		c.draw_rect(Rect2(at.round(),Vector2(6+i%3*4,4)),Color(color,weight*(1-age)))


static func _road(layer: Node2D, i: int, t: float, actor: Callable) -> void:
	var final_at: Vector2 = FEET[i]
	var reverse := i != 1
	var slide := smoothstep(0.04,0.84,t)
	var p := final_at + Vector2(1 if reverse else -1,0)*(1.0-slide)*480
	p.y -= 78*(1.0-slide)+6*absf(sin(slide*PI*6))
	var knock := sin(PI*smoothstep(0.78,0.99,t))
	for j: int in i:
		_wagon(layer,Vector2(314+j*209,504),j==0,0,0)
	if i == 2:
		for j: int in 5:
			var end := Vector2(1108+j*33,663)
			layer.draw_line(end,end+Vector2(56*sin(j*5),-25),Color("#693d27"),10)
			layer.draw_line(end,end+Vector2(56*sin(j*5),-25),Color("#c9894a"),4)
		actor.call(44,Vector2(p.x+139,p.y-9),1.72,true,Vector2(-450*slide,0) if slide<1 else Vector2.ZERO)
	_wagon(layer,p,reverse,-0.12 if i==2 else knock*0.09,slide*TAU*2)
	if i == 0:
		layer.draw_line(p+Vector2(-85,-50),Vector2(1457,526),Color("#b69561"),4)
	if t <= 0.92:
		for j: int in 5:
			var dirt := p+Vector2((1 if reverse else -1)*(43+j*19),-7-j*7)
			layer.draw_circle(dirt,float(j+2),Color(0.91,0.81,0.68,0.47*(1.0-slide)))
