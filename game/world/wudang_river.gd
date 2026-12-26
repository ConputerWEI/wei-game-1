extends RefCounted
## 武当西壁。灯、灯影与过滩的船共用同一条航迹，停靠后水面仍有余波。
const RIVER := preload("res://world/night_ferry.png")
const Boat := preload("res://world/night_boat.gd")
const Cast := preload("res://world/wudang_cast.gd")
const FRAME := Rect2(0,0,1920,1080)
const MARKS := [0.20,0.49,0.76]
const LEDGES := [592.0,537.0,491.0]
const LIGHT := Color("#ffdf92")
const WATER := Color("#9acedc")
static var _rocks: Texture2D


static func draw(c: Control, t: float) -> void:
	if not _rocks:
		_rocks = _shoal()
	var time := maxf(0.0,t)
	var distance := smoothstep(0.12,4.0,time)
	var way := _course(distance)
	var speed := sin(PI*distance)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_rect(FRAME,Color("#0d1f2b"))
	c.draw_texture_rect(RIVER,Rect2(0,-48,1920,1056),false,Color("#b0c6e1"))
	# 压暗远处的暖窗，留出三处灯影与第一层水纹。
	c.draw_rect(Rect2(0,490,1920,590),Color("#09193147"))
	_water(c,time)
	_ledge(c,Vector2(618,568),2.45,false)
	_ledge(c,Vector2(906,509),1.70,true)
	for i in range(3):
		var point := _course(MARKS[i])
		var seat := Vector2(point.x,LEDGES[i])
		var factor := 0.75-0.09*i
		var on := smoothstep(0.04+0.31*i,0.39+0.31*i,time)
		_ledge(c,seat,3.15*factor,i == 1)
		Cast.lamp(c,seat,time,false,on < 0.08,factor)
		if on > 0:
			_reflection(c,seat+Vector2(0,42*factor),point,time+2*i,on)
	_guide(c,time)
	_cross(c,way,time,distance,speed)
	# 前景礁石压住水尾，给船让出一条由宽变窄的弯道。
	_ledge(c,Vector2(1024,675),2.28,true)
	_ledge(c,Vector2(1176,716),3.00,false)
	_ledge(c,Vector2(1281,760),2.15,true)
	_ledge(c,Vector2(834,755),2.65,false)
	_ledge(c,Vector2(689,806),3.90,true)
	_ledge(c,Vector2(143,818),4.60,true)
	_ledge(c,Vector2(1826,771),4.40,false)
	_drizzle(c,time)
	if time < 0.35:
		c.draw_rect(FRAME,Color("#061321",1.0-smoothstep(0.0,0.35,time)))


static func _course(s: float) -> Vector2:
	# 先从背水礁外绕过，再借第二处回水斜切到石阶。
	return Vector2(186+1144*s,733-212*s+50*sin(TAU*s)*sin(PI*s))


static func _water(c: CanvasItem, t: float) -> void:
	var glints := PackedVector2Array()
	var wakes := PackedVector2Array()
	for i in range(56):
		var age := fposmod(t*0.89+i*0.381,1.0)
		var p := Vector2(fmod(131*i+33,1910),501+fmod(47.3*i,330))
		var length := (6+age*32)*(p.y-358.0)/429.0
		var rays := glints if sin(age*PI) > 0.72 else wakes
		rays.append(p-Vector2(length,0))
		rays.append(p+Vector2(length,0.07*length))
	c.draw_multiline(glints,Color(WATER,0.31),2.0)
	c.draw_multiline(wakes,Color(WATER,0.12),1.8)


static func _reflection(c: CanvasItem, seat: Vector2, crossing: Vector2, t: float, on: float) -> void:
	var bands := PackedVector2Array()
	var gold := PackedVector2Array()
	var length := crossing.y-seat.y+42
	for i in range(27):
		var ratio := i/26.0
		if ratio > on:
			break
		var sway := sin(i*3.17+t*2.7)+cos(i*1.26-t*3.4)
		var p := seat+Vector2((6+ratio*7)*sway,ratio*length)
		var r := (0.66+0.36*sin(i*9.3-t*4.5))*(14+ratio*9)
		bands.append(p-Vector2(r*1.75,0))
		bands.append(p+Vector2(r*1.75,0))
		if i%4 != 1:
			gold.append(p-Vector2(r,0))
			gold.append(p+Vector2(r,0))
	if not bands.is_empty():
		c.draw_multiline(bands,Color("#fe9c3d",on*0.38),4.5)
	if not gold.is_empty():
		c.draw_multiline(gold,Color(LIGHT,on*0.92),2.8)


static func _guide(c: CanvasItem, t: float) -> void:
	# 以重叠的横波串起灯影，亮点从近向远散开，避开实线和箭头。
	var end := smoothstep(0.18,1.66,t)
	var trail := PackedVector2Array()
	var gleam := PackedVector2Array()
	for i in range(83):
		var s := 0.08+0.011*i
		if s > end:
			break
		var p := _course(s)
		var flutter := sin(3.9*t+2.71*i)
		p.y += 7*flutter+3*cos(1.6*i+2*t)
		var w := 9+4*sin(i*1.74+4.7*t)
		trail.append(p-Vector2(w*1.45,0))
		trail.append(p+Vector2(w*1.45,0))
		if flutter > -0.35:
			gleam.append(p-Vector2(w,0))
			gleam.append(p+Vector2(w,0))
	if not trail.is_empty():
		c.draw_multiline(trail,Color("#f7a84068"),5)
	if not gleam.is_empty():
		c.draw_multiline(gleam,Color("#ffe3aabd"),2.5)


static func _cross(c: CanvasItem, p: Vector2, t: float, distance: float, speed: float) -> void:
	var scale := lerpf(0.51,0.30,distance)
	var waterline := p+Vector2(0,2.4*sin(3.7*t))
	var foam := PackedVector2Array()
	for i in range(18):
		var age := fposmod(0.91*t+0.061*i,1.0)
		var origin := _course(maxf(0,distance-age*0.16*speed))
		var side := 1 if i%2 else -1
		origin += Vector2(-186*scale,side*(5+age*19*speed))
		foam.append(origin)
		foam.append(origin+Vector2(-16-14*age,side*1.8))
	c.draw_multiline(foam,Color(WATER,0.14+speed*0.38),2.2)
	c.draw_set_transform(waterline,0,Vector2(scale,scale*0.085))
	c.draw_circle(Vector2.ZERO,256,Color("#06122288"))
	c.draw_set_transform(waterline,0.012*sin(3.7*t),Vector2.ONE*scale)
	# 艄后长橹贴着水线起落，抵达台阶便横收。
	var sweep := sin(5.1*t)*speed
	var blade := Vector2(-402-14*sweep,3+8*sweep)
	c.draw_line(Vector2(-187,-122),blade,Color("#101925"),10)
	c.draw_line(Vector2(-187,-123),blade,Color("#ae8259"),4)
	c.draw_line(blade+Vector2(43,-24),blade,Color("#714b39"),14)
	c.draw_line(blade+Vector2(-18,3),blade+Vector2(54,4),Color("#91bfca"),3)
	Boat.draw_boat(c,Vector2.ZERO,t)
	c.draw_set_transform(Vector2.ZERO)


static func _drizzle(c: CanvasItem, t: float) -> void:
	var drops := PackedVector2Array()
	for i in range(96):
		var p := Vector2(fposmod(53.7*i-t*22,1920),fposmod(743*t+i*91.3,874))
		drops.append(p)
		drops.append(p+Vector2(-1,10+i%8))
	c.draw_multiline(drops,Color("#afdfed35"),1.4)


static func _ledge(c: CanvasItem, p: Vector2, scale: float, mirror: bool) -> void:
	c.draw_set_transform(p.round(),0,Vector2(-scale if mirror else scale,scale))
	c.draw_texture(_rocks,Vector2(-48,-43))
	c.draw_set_transform(Vector2.ZERO)


static func _shoal() -> Texture2D:
	var b := Cast.Brush.new(1)
	# 水下深色砾石与迎月的断面，灯台只在正中留一块平石。
	b.p(0x0b1e30,[4,56,14,48,22,48,29,43,41,47,57,45,71,49,79,47,90,54,92,58,72,61,33,60,15,62])
	b.p(0x264056,[5,55,15,48,27,50,23,55,14,58])
	b.p(0x355366,[21,49,29,43,42,49,37,52,27,50])
	b.p(0x446072,[66,53,76,47,82,49,86,53,79,52,78,56,67,57])
	b.p(0x1a2a3b,[29,53,37,43,59,43,69,48,64,57,55,59,34,57])
	b.p(0x344d5d,[31,52,37,43,58,43,52,47,41,48,38,53,32,56])
	b.p(0x516979,[36,46,39,43,58,43,53,46,43,47])
	b.l(0x8aa1a6,[34,47,38,43,51,43])
	b.l(0xc6a36a,[43,44,51,44])
	b.l(0x476271,[56,47,62,48,63,52])
	b.l(0x566f76,[12,50,15,48,22,49])
	b.l(0x74828a,[23,47,29,43,32,44])
	b.l(0x658393,[73,49,77,47,82,49])
	b.l(0x163b42,[25,47,22,40,15,37,21,42,20,36,24,43,28,35,26,45],2)
	b.l(0x48604d,[25,44,27,38,30,35])
	b.l(0x6e7e60,[24,43,21,39,17,38])
	b.l(0x5f765e,[26,43,32,40])
	b.l(0x374f5e,[9,57,18,58,34,56])
	b.l(0x4f798d,[58,59,74,58,87,58])
	b.l(0x83a7b0,[11,59,20,59])
	b.l(0x8aa1a7,[47,57,53,57])
	b.l(0x527580,[31,63,52,63])
	return ImageTexture.create_from_image(b.im)
