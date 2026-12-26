extends RefCounted
## 两位路遇人物。以 64×74 原生像素绘制，首次登场时各烘焙一次。
const INK := 0x171520
const HAIR := 0x2b2630
const CORD := 0x915029
const GOLD := 0xe09a44
const LIT := 0xffde87
const CLOTH := 0x344051
const GREY := 0x70869b
const SKY := 0xabc4d2
const SNOW := 0xeff3dc
static var _boatman: Texture2D
static var _priest: Texture2D


static func elder(c: CanvasItem, foot: Vector2, daoist: bool) -> void:
	if daoist and not _priest:
		_priest = _portrait(true)
	elif not daoist and not _boatman:
		_boatman = _portrait(false)
	var zoom := 2.92 if daoist else 2.72
	c.draw_set_transform(foot,0,Vector2(1,0.22))
	c.draw_circle(Vector2.ZERO,22*zoom,Color("#14131c81"))
	c.draw_set_transform(foot.round(),0,Vector2.ONE*zoom)
	c.draw_texture(_priest if daoist else _boatman,Vector2(-32,-71))
	c.draw_set_transform(Vector2.ZERO)


static func _portrait(daoist: bool) -> Texture2D:
	var im := Image.create_empty(64,74,false,Image.FORMAT_RGBA8)
	im.fill(Color.TRANSPARENT)
	if daoist:
		_mountain(im)
	else:
		_marsh(im)
	# 用原透明通道只描一道外轮廓，保留蓑草、胡须和马尾丝的缺口。
	var copy := im.duplicate() as Image
	var edge := Color.hex((INK<<8)|255)
	for y in range(1,73):
		for x in range(1,63):
			if copy.get_pixel(x,y).a > 0:
				continue
			if copy.get_pixel(x+1,y).a+copy.get_pixel(x-1,y).a+copy.get_pixel(x,y-1).a+copy.get_pixel(x,y+1).a > 0:
				im.set_pixel(x,y,edge)
	return ImageTexture.create_from_image(im)


# 顶点为成对的原生像素坐标。闭合色块按扫描线填充，边线单独走笔。
static func _paint(im: Image, value: int, pts: Array) -> void:
	var color := Color.hex((value<<8)|255)
	for row in range(1,72):
		var xs: Array[float] = []
		var j := pts.size()-2
		for i in range(0,pts.size(),2):
			var ya := int(pts[j+1])
			var yb := int(pts[i+1])
			if (ya > row) != (yb > row):
				xs.append(lerpf(float(pts[j]),float(pts[i]),(row+0.5-ya)/(yb-ya)))
			j = i
		xs.sort()
		for k in range(1,xs.size(),2):
			var x := roundi(xs[k-1])
			var width := roundi(xs[k])-x
			if width > 0:
				im.fill_rect(Rect2i(x,row,width,1),color)


static func _pen(im: Image, value: int, pts: Array, w: int = 1) -> void:
	var color := Color.hex((value<<8)|255)
	for i in range(2,pts.size(),2):
		var a := Vector2(pts[i-2],pts[i-1])
		var b := Vector2(pts[i],pts[i+1])
		var n := maxi(1,ceili(a.distance_to(b)))
		for k in range(n+1):
			var p := Vector2i(a.lerp(b,float(k)/n).round())
			im.fill_rect(Rect2i(p,Vector2i(w,w)),color)


static func _marsh(im: Image) -> void:
	# 草鞋、束腿、斜襟短褐。
	_paint(im,HAIR,[21,46,44,46,43,65,49,68,49,70,36,70,33,51,29,65,32,69,31,70,18,70,20,66])
	for x: int in [21,37]:
		_pen(im,0x996049,[x,54,x,65],4)
		_pen(im,0xcc955c,[x+1,56,x+2,64],2)
		for y in range(57,65,3):
			_pen(im,0x633e31,[x-1,y+1,x+5,y-1])
		_pen(im,GOLD,[x-1,68,x+7,68])
		_pen(im,0xd79d60,[x,67,x+4,66,x+6,67])
	_paint(im,0x1e3136,[30,24,40,27,47,33,41,42,46,54,36,56,33,52,29,57,16,54,21,34])
	_paint(im,0x406063,[36,30,41,35,39,44,44,53,38,54,34,46,31,51,25,54,30,36])
	_pen(im,0x779080,[36,31,34,40,38,50])
	_pen(im,0x633531,[23,42,40,42],4)
	_pen(im,GOLD,[25,43,40,43])
	_pen(im,0x923b29,[30,44,27,51,22,54],2)
	# 背后蓑衣分长短两层，反光落在右肩和草尖。
	_paint(im,0x503525,[34,22,20,24,14,32,7,50,12,49,10,54,22,51,30,45,35,30])
	for i in range(10):
		var x := 8+2*i
		var y := 51-(i*3)%5
		_pen(im,0x94612e,[x+9,30,x+4,40,x,y],2)
		_pen(im,0xd6a251,[x+4,39,x+1,y-2])
	_paint(im,0x654324,[31,20,20,23,11,37,17,34,14,39,25,35,34,25])
	for i in range(8):
		_pen(im,0xc78b38,[21+i*2,23,17+i*2,29,12+i*2,36-(i%3)],2)
		_pen(im,LIT,[20+i*2,24,17+i*2,28])
	# 两臂向前收缆，绳头与画面 (422,643) 的主缆相交。
	_pen(im,0x203237,[24,32,23,39,34,36],7)
	_pen(im,0x58706a,[24,32,24,39,34,37],4)
	_pen(im,0xa5aa88,[25,32,25,36,32,35])
	_pen(im,0xcf8041,[34,35,39,34],4)
	_pen(im,0xf3b970,[35,35,39,34],2)
	for r in range(3):
		_pen(im,0x442521,[35,37,31-r,40,30-r,48,34,52+r,40+r,49,42+r,42,38,37],2)
		_pen(im,GOLD,[35,37,31-r,40,30-r,48,34,52+r,40+r,49,42+r,42,38,37])
	_pen(im,LIT,[30,40,29,42,29,45])
	# 侧面，铜肤白髭，帽带压在耳后。
	_paint(im,HAIR,[21,14,41,14,42,21,44,23,41,28,33,29,24,25])
	_paint(im,0xb1643f,[29,16,41,16,41,21,44,23,40,24,40,27,34,27,31,24,28,22])
	_pen(im,0xed9d60,[38,21,41,22,42,22],2)
	_pen(im,0xf2b675,[29,20,30,21,30,22])
	_pen(im,0xa3a397,[23,18,24,22,20,26,24,25,26,22],2)
	_pen(im,0xeee3b9,[26,18,27,23,30,25])
	_pen(im,0xd8cba9,[35,19,38,18,40,18])
	_pen(im,INK,[36,20,39,20,39,21])
	_paint(im,0xbcbba6,[31,23,36,25,42,24,42,28,45,31,39,31,41,33,34,30])
	_pen(im,0xffeac2,[37,24,41,24,43,26])
	_pen(im,SNOW,[34,25,37,29,40,30])
	# 斗笠略向后扬起，竹篾顺帽顶放射。
	_paint(im,0x512e25,[10,16,29,6,34,6,53,16,47,18,17,20])
	_paint(im,0xbf7c31,[10,16,29,6,34,6,52,15,30,17])
	_paint(im,0xeaac4f,[26,11,32,6,35,8,51,15,31,15])
	for x in range(13,51,5):
		_pen(im,0x916029,[31,7,x,16])
	_pen(im,0x683826,[24,9,32,10,39,9])
	_pen(im,LIT,[11,16,24,17,42,16,52,15])
	_pen(im,0x9a3923,[27,7,34,7],2)


static func _mountain(im: Image) -> void:
	# 布履、长袍、向右飘的后襟。
	_paint(im,INK,[22,59,43,60,43,70,31,70,32,68,36,66,29,64,28,70,15,70,15,68,21,66])
	_pen(im,GREY,[16,68,22,66,26,67])
	_pen(im,GREY,[33,68,37,66,41,67])
	_paint(im,0x252c42,[27,22,39,22,45,30,40,44,45,57,51,63,41,66,30,64,24,66,14,64,23,41,18,36,20,28])
	_paint(im,0x506782,[27,22,38,24,37,40,46,63,34,64,30,57,30,63,17,63,25,41,22,30])
	_paint(im,GREY,[24,28,33,28,31,39,36,62,30,57,26,63,21,62,26,41])
	_pen(im,SKY,[26,44,24,56,20,62])
	_pen(im,CLOTH,[30,44,32,55,37,62],2)
	_pen(im,SKY,[33,45,37,57,40,62])
	_pen(im,0xd7bb80,[16,63,25,64,30,62,42,64,47,63])
	_pen(im,CLOTH,[25,24,31,35,36,25],3)
	_pen(im,SKY,[36,24,26,39],2)
	_pen(im,SNOW,[35,25,27,37])
	_pen(im,0x272334,[23,39,39,39],4)
	_pen(im,0xb48d58,[23,39,38,39])
	_pen(im,0x619c9b,[30,39,30,41],2)
	_pen(im,0xb8e8d1,[31,40,31,40])
	_pen(im,0x325260,[32,42,35,53,39,57],2)
	# 高髻由簪束住，鬓发、眉须受冷月光。
	_paint(im,HAIR,[23,13,26,9,31,8,30,4,33,2,39,3,40,7,37,9,41,13,41,21,36,26,28,24])
	_pen(im,GREY,[33,6,34,4,37,4])
	_pen(im,0x486074,[33,8,44,15,44,21,49,25,55,24],2)
	_pen(im,SKY,[39,12,43,17,43,21,47,24])
	_pen(im,GOLD,[30,8,39,8],2)
	_pen(im,LIT,[27,9,41,7])
	_pen(im,SKY,[24,14,28,10,33,10,37,12])
	_pen(im,GREY,[28,12,35,13,39,17,39,21],2)
	_paint(im,0xb48464,[24,13,30,12,35,17,35,22,31,24,24,23,21,20,23,18])
	_paint(im,0xe0b78a,[24,14,29,13,32,17,30,21,26,22,22,20,24,18])
	_pen(im,SNOW,[23,16,27,15,29,15])
	_pen(im,INK,[24,18,27,17])
	_pen(im,0x926351,[26,19,29,19])
	_pen(im,SKY,[32,14,32,19,29,23],2)
	_pen(im,0xf2cb99,[34,17,34,20])
	_paint(im,GREY,[22,21,28,22,32,20,31,26,27,31,22,33,24,29,21,30,23,25])
	_pen(im,SNOW,[26,20,22,22,20,24])
	_pen(im,SKY,[24,23,25,27,23,31],2)
	_pen(im,SNOW,[30,21,28,26,26,28])
	# 拢袖托尘，手腕在柄中段，拂丝顺势向左下方垂落。
	_paint(im,CLOTH,[38,25,43,26,47,35,45,43,41,52,36,53,25,36,27,32,37,34])
	_paint(im,GREY,[39,26,43,29,45,35,42,44,38,49,30,36,36,34])
	_paint(im,SKY,[39,27,43,31,44,35,38,40,33,37,38,34])
	_pen(im,CLOTH,[42,33,38,35,35,39])
	_pen(im,0x33304a,[25,32,29,41,36,51],3)
	_pen(im,0xd7bb80,[25,32,29,41,36,51])
	_pen(im,SKY,[26,32,32,46,36,50])
	_pen(im,0x683d35,[14,24,32,40],2)
	_pen(im,0xde9c55,[14,24,32,40])
	_pen(im,0xb88968,[22,32,26,34],4)
	_pen(im,0xf4c492,[23,32,26,33],2)
	_paint(im,GREY,[14,23,17,27,16,35,11,44,6,47,9,43,11,37,10,29])
	_pen(im,SKY,[14,26,12,31,12,37,9,43,6,46],2)
	_pen(im,SNOW,[14,25,11,29,10,35,11,39,8,44])
	_pen(im,SNOW,[15,29,15,34,13,39])
	_pen(im,GOLD,[13,25,17,22],2)
	_pen(im,LIT,[13,25,17,22])
