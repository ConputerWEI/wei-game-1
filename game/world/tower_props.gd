extends RefCounted
## 钟楼战棋末格。整个图集一次烘焙，扣与门、鸽翼、断杆各有自己的转轴。
const Cast := preload("res://world/wudang_cast.gd")
const INK := 0x161827
const PLUM := 0x422632
const OAK := 0x834332
const CUT := 0xbe7345
const COPPER := 0xb87638
const BRASS := 0xe4ab51
const GOLD := 0xffda80
const RED := 0xad3224
const WHITE := 0xfff8db
const GREY := 0x77969f
const PALE := 0xc6dbd5
const CENTER := Vector2(48,66)
const BREAST := Vector2(47,46)
static var _sheet: Texture2D


static func _draw(c: Control, id: int, transform: Transform2D, tint: Color = Color.WHITE) -> void:
	c.draw_set_transform_matrix(transform)
	c.draw_texture_rect_region(_sheet,Rect2(0,0,96,74),Rect2(96*id,0,96,74),tint)


static func objective(c: Control, base: Vector2, t: float, chase: bool, last: bool, escaped: bool) -> void:
	if not _sheet:
		_sheet = _build()
	var root := Transform2D(0.0,Vector2.ONE*1.62,0.0,base.round())
	c.draw_set_transform_matrix(root.scaled_local(Vector2(1,0.09)))
	c.draw_circle(Vector2.ZERO,24,Color("#130c1ec0"))
	var frame := root.translated_local(-CENTER)
	if chase:
		_cage(c,frame,t,escaped)
	else:
		_draw(c,1 if last else 0,frame)
		for i: int in range(2 if last else 1):
			var phase := fposmod(0.61*t+0.17*i,1.0)
			if phase < 0.27:
				var x := 36+24*i if last else 48
				var p := Vector2(x-6+40*phase,38-(3 if not last else 0))
				var k := sin(PI*phase/0.27)
				c.draw_line(p-Vector2(3*k,0),p+Vector2(3*k,0),Color("#fff1a8",k),0.9)
				c.draw_line(p-Vector2(0,3*k),p+Vector2(0,3*k),Color("#fffad8",k),0.8)
	c.draw_set_transform(Vector2.ZERO)


static func _cage(c: Control, frame: Transform2D, t: float, escaped: bool) -> void:
	var opened := smoothstep(0.0,0.15,t) if escaped else 0.0
	var hinge := Vector2(61,37)
	var door := frame.translated_local(hinge).scaled_local(Vector2(1-0.92*opened,1)).translated_local(-hinge)
	_draw(c,2,frame)
	var flying := escaped and t > 0.12
	if not flying:
		var nod := 0.04*sin(t*5)+0.09*pow(maxf(0,sin(t*3)),8)
		var perch := frame.translated_local(Vector2(45,55)).rotated_local(nod).translated_local(Vector2(-45,-55))
		_draw(c,5,perch)
	_draw(c,3,frame)
	_draw(c,4,door)
	if flying and t < 1.65:
		# 先穿过敞开的笼门，再爬高离开棋盘。远翼先扬，近翼稍后跟上。
		var a := t-0.12
		var wing := a*24
		var across := 45*a+95*a*a
		var rise := 42*a+126*a*a
		var position := Vector2(across,-rise+2*sin(wing))
		var size := 1.0-0.28*minf(a,1.0)
		var body := frame.translated_local(BREAST+position).rotated_local(-0.18).scaled_local(Vector2.ONE*size)
		_draw(c,7,body.rotated_local(-0.33-0.97*cos(wing+0.45)).translated_local(-BREAST),Color("#a6bcc7"))
		_draw(c,6,body.translated_local(-BREAST))
		_draw(c,7,body.rotated_local(-0.88-0.97*cos(wing)).translated_local(-BREAST))


static func falling_pole(c: Control, point: Vector2, k: float) -> void:
	if not _sheet:
		_sheet = _build()
	var u := clampf(k,0,1)
	var fall := minf(1.0,u/0.78)
	var bounce := 7.5*sin((u-0.78)*PI/0.22) if u > 0.78 else 0.0
	var center := point+Vector2(-20*(1-u),-77+70*fall*fall-bounce)
	var alpha := 1.0-0.35*smoothstep(0.86,1.0,u)
	c.draw_set_transform(point,0,Vector2(1,0.07))
	c.draw_circle(Vector2.ZERO,75,Color("#130c1e",0.56*u))
	for side: int in [-1,1]:
		var angle := lerpf(1.06,0,smoothstep(0.0,0.78,u))+side*(0.55*sin(PI*fall)-0.075*u)
		var shift := Vector2(side*10*u,side*2*sin(PI*u))
		c.draw_set_transform(center+shift,angle,Vector2.ONE*1.63)
		var id := 8 if side < 0 else 9
		c.draw_texture_rect_region(_sheet,Rect2(-48,-36,96,74),Rect2(id*96,0,96,74),Color(Color.WHITE,alpha))
	c.draw_set_transform(Vector2.ZERO)


static func _build() -> Texture2D:
	var b := Cast.Brush.new(10)
	_trigger(b,false)
	b.stamp(0)
	_trigger(b,true)
	b.stamp(1)
	_aviary(b)
	_dove(b)
	_broken(b)
	return ImageTexture.create_from_image(b.sheet)


static func _trigger(b: Cast.Brush, twin: bool) -> void:
	b.p(PLUM,[21,65,22,61,27,57,68,57,74,61,75,65])
	b.r(OAK,22,61,52,3)
	b.l(CUT,[23,61,28,58,67,58,73,61])
	b.r(COPPER,32,62,32,1)
	for x in [26,63]:
		b.r(INK,x,26,7,35)
		b.r(OAK,x+1,27,5,33)
		b.r(CUT,x+1,29,1,25)
		b.l(0x572c29,[x+3,33,x+4,40,x+3,49])
		b.r(COPPER,x,55,7,4)
		b.r(GOLD,x,55,7,1)
		b.r(PLUM,x+2,56,2,2)
		b.r(BRASS,x,35,7,1)
	b.r(PLUM,21,24,54,7)
	b.r(OAK,22,25,52,4)
	b.r(CUT,22,25,52,1)
	for x in [23,29,64,70]:
		b.r(COPPER,x,24,3,7)
		b.r(GOLD,x,24,1,6)
		b.r(INK,x+1,27,1,1)
	for i: int in range(2 if twin else 1):
		var x := 36+24*i if twin else 48
		# 索头绕过横梁，受力方向指向上方钟槌。
		b.l(PLUM,[x-7,18,x-2,25,x-2,36],5)
		b.l(BRASS,[x-6,18,x-1,25,x-1,36],3)
		for j in range(5):
			b.l(0x754025,[x-1,25+j*2,x+1,26+j*2])
		b.l(GOLD,[x-6,18,x-2,24])
		b.r(RED,x-4,28,9,5)
		b.r(0xed6139,x-3,29,7,1)
		b.l(RED,[x+2,30,x+6,32,x+9,30],2)
		_ring(b,x,45,9 if twin else 12)


static func _ring(b: Cast.Brush, x: int, y: int, r: int) -> void:
	for offset: int in [0,1,2,3,4,5]:
		var width := 7-offset
		var colors := [INK,0x552a27,0x91522c,BRASS,COPPER,GOLD]
		var points: Array = []
		for i: int in range(17):
			var a := TAU*i/16.0
			points.append(roundi(x+r*cos(a)-width*0.5))
			points.append(roundi(y+r*sin(a)-width*0.5))
		b.l(colors[offset],points,width)
	b.l(WHITE,[x-r+1,y-3,x-r+4,y-7,x-r+7,y-r+2],1)
	b.r(PLUM,x-4,y+r-3,8,6)
	b.r(RED,x-3,y+r-3,6,5)
	b.r(GOLD,x-2,y+r-2,4,1)
	b.r(BRASS,x-1,y+r,2,2)


static func _aviary(b: Cast.Brush) -> void:
	# 半圆篾顶，乌木后栅和飞门分开。正面留出无遮挡的看鸽窗口。
	b.l(COPPER,[43,26,43,21,46,18,51,18,53,21,53,26],2)
	b.l(GOLD,[43,23,44,20,47,18,50,18])
	b.p(0x2b2232,[25,56,25,35,31,28,43,24,54,24,67,28,71,35,71,56,67,61,29,61])
	b.p(0x54414a,[28,36,35,28,59,27,68,35,68,54,57,57,36,57,28,54])
	for x in range(28,69,5):
		b.r(0x302634,x,35,2,20)
	b.r(OAK,26,53,45,5)
	b.r(CUT,26,53,45,1)
	b.l(BRASS,[29,56,38,57,53,57,66,56])
	b.r(PLUM,29,58,8,8)
	b.r(PLUM,59,58,8,8)
	b.r(BRASS,30,63,6,1)
	b.r(BRASS,60,63,6,1)
	b.stamp(2)
	for x in range(24,74,6):
		b.l(COPPER,[x,36,x+roundi((48-x)*0.21),30,48,24],2)
		b.l(GOLD,[x,35,x+roundi((48-x)*0.21),30])
	b.l(BRASS,[24,34,27,30,36,26,45,24,51,24,60,26,69,30,72,34],2)
	b.l(WHITE,[27,30,36,26,44,24])
	b.r(RED,42,23,13,4)
	b.r(BRASS,46,24,5,2)
	for x in [24,29,34,61,66,71]:
		b.r(OAK,x,36,2,22)
		b.r(BRASS,x,36,1,22)
	for y in [34,57]:
		b.r(PLUM,23,y,51,5)
		b.r(CUT,23,y,51,3)
		b.r(GOLD,25,y,46,1)
		for x in [25,33,61,69]:
			b.r(BRASS,x,y,3,4)
			b.r(INK,x+1,y+1,1,1)
	b.r(GOLD,61,40,4,3)
	b.r(GOLD,61,52,4,3)
	b.stamp(3)
	for x in [36,43,50,60]:
		b.r(COPPER,x,38,1,19)
	b.r(BRASS,36,37,25,1)
	b.r(CUT,36,56,25,1)
	b.r(COPPER,33,45,6,5)
	b.r(GOLD,34,45,5,1)
	b.r(RED,35,47,3,7)
	b.stamp(4)


static func _dove(b: Cast.Brush) -> void:
	for flying in [false,true]:
		if not flying:
			b.l(0xc65a38,[44,51,44,54,46,54],2)
			b.l(0xc65a38,[49,51,49,54,52,54],2)
		b.p(PALE,[44,45,37,45,32,43,34,47,31,48,36,49,35,51,41,50,46,52,52,51,56,47,55,43,51,41])
		b.p(WHITE,[46,44,51,39,53,39,56,44,54,49,51,50,47,49])
		b.l(WHITE,[50,43,51,39,53,38,55,39,55,43],2)
		b.l(0x588480,[48,44,50,42,53,43])
		b.l(0x91b5a9,[49,44,52,45])
		b.r(0xe28e36,54,39,2,2)
		b.r(INK,54,39,1,1)
		b.l(0xee8a49,[56,41,59,42,56,42])
		if not flying:
			b.p(GREY,[36,48,43,44,48,44,49,47,45,50,40,50])
			b.l(PALE,[38,48,45,45,47,47],2)
			b.l(WHITE,[34,46,40,47,46,44])
		# 红绳下压一节竹管。
		b.r(RED,42,50,6,3)
		b.r(GOLD,43,51,4,1)
		b.r(OAK,45,50,1,3)
		b.stamp(6 if flying else 5)
	b.p(GREY,[47,48,40,43,33,39,27,29,25,22,33,28,31,22,38,31,38,26,45,34,51,43])
	b.p(PALE,[47,46,41,42,34,37,28,27,35,32,36,29,42,35,42,31,49,42])
	b.l(WHITE,[46,45,44,40,40,36,35,34,29,27],2)
	b.l(WHITE,[48,42,45,36,39,30])
	b.l(0x839da8,[33,31,36,36,42,39])
	b.stamp(7)


static func _broken(b: Cast.Brush) -> void:
	for side: int in [-1,1]:
		var left := 18 if side < 0 else 49
		b.r(0x562b28,left,35,30,4)
		b.r(CUT,left,35,30,2)
		b.r(GOLD,left,35,30,1)
		for x in [left+3,left+22]:
			b.r(PLUM,x,35,3,4)
			b.r(BRASS,x,35,1,3)
		if side < 0:
			b.l(RED,[27,37,27,43,31,46,34,44,37,45],2)
			b.l(0xf66737,[26,37,26,43,31,46,34,44])
			b.l(GOLD,[45,35,50,35,46,37,49,38])
		else:
			b.l(BRASS,[51,36,47,37,51,37])
		b.stamp(8 if side < 0 else 9)
