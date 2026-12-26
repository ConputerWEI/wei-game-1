extends RefCounted
## 山门钟。器物纹样以画面的一半分辨率绘制一次，运行时只摆动槌、绳和钟体。
const INK := Color("#101420")
const DARK := Color("#27222a")
const PATINA := Color("#325154")
const COLD := Color("#749496")
const OXIDE := Color("#51372b")
const BRASS := Color("#b27b41")
const GOLD := Color("#d9a758")
const LIT := Color("#ffda87")
const RED := Color("#ab3923")
const FACE := Vector2(1110,502)
const BEAM := 123.0
const HALF := 108
static var _bell: Texture2D
static var _ram: Texture2D
static var _hemp: Texture2D


static func draw(c: CanvasItem, gap: float, age: float, rang: bool) -> void:
	if not _bell:
		_bell = ImageTexture.create_from_image(_cast())
		_ram = ImageTexture.create_from_image(_timber())
		_hemp = ImageTexture.create_from_image(_twine())
	var distance := clampf(gap,0,300)
	var head := FACE-Vector2(distance,60.0*pow(distance/300.0,2))
	var hit := age >= 0.0 and rang
	var recoil := 0.0
	if hit and age < 1.8:
		recoil = (5.0*sin(49*age)+3.0*sin(15*age))*exp(-3.1*age)
	# 顶环不离梁，震动随钟身向下逐渐放大。
	var bottom := Vector2(roundf(recoil),0)
	var corner := Vector2(1064,122)
	_quad(c,_bell,corner,corner+Vector2(432,0),corner+Vector2(432,520)+bottom,corner+Vector2(0,520)+bottom)
	for offset: float in [285.0,77.0]:
		var upper := Vector2(FACE.x-offset-80,BEAM)
		var lower := head-Vector2(offset,24)
		var n := upper.direction_to(lower).orthogonal()*7
		_quad(c,_hemp,upper-n,upper+n,lower+n,lower-n)
		c.draw_rect(Rect2(upper-Vector2(13,4),Vector2(26,13)),INK)
		c.draw_rect(Rect2(upper-Vector2(10,2),Vector2(20,7)),OXIDE)
		c.draw_rect(Rect2(upper-Vector2(8,1),Vector2(9,2)),GOLD)
		for j in 3:
			var p := lower.lerp(upper,0.018+j*0.015)
			c.draw_line(p-n*1.23,p+n*1.23,DARK,6)
			c.draw_line(p-n,p+n,BRASS,3)
	var base := head.round()-Vector2(360,46)
	c.draw_texture_rect(_ram,Rect2(base,Vector2(360,92)),false)
	if hit and age < 1.65:
		_echo(c,age)


static func _quad(c: CanvasItem, tex: Texture2D, a: Vector2, b: Vector2, d: Vector2, e: Vector2) -> void:
	c.draw_colored_polygon(PackedVector2Array([a,b,d,e]),Color.WHITE,
		PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]),tex)


static func _echo(c: CanvasItem, age: float) -> void:
	# 撞处先闪一线铜色，再沿钟腹向两侧扩散。托停不会惊动山门。
	if age < 0.20:
		var flash := 1.0-smoothstep(0,0.20,age)
		c.draw_circle(FACE,36*flash,Color(LIT,0.30*flash))
		for i in 9:
			var ray := Vector2.RIGHT.rotated(i*TAU/9+0.18)
			c.draw_line(FACE+ray*7,FACE+ray*(7+(54+i%3*23)*flash),Color(LIT,flash),2+i%3)
	for i in 3:
		var wave := (age-i*0.21)/1.18
		if wave <= 0 or wave >= 1:
			continue
		var span := 173+230*(1.0-pow(1-wave,2))
		var opacity := sin(PI*pow(wave,0.56))*(1-wave)
		for angle: float in [0.0,PI]:
			var tint := Color(LIT if i==0 else Color("#bbdeed"),opacity*0.59)
			c.draw_arc(Vector2(1280,454),span,angle-0.57,angle+0.61,32,tint,3.0-wave*2)
			c.draw_arc(Vector2(1280,454),span+10,angle-0.27,angle+0.38,20,Color(tint,tint.a*0.6),2)


# 小纹样按原生像素落笔，不依赖字体、额外场景或逐帧贴图上传。
static func _rect(im: Image, x: int, y: int, w: int, h: int, color: Color) -> void:
	im.fill_rect(Rect2i(x,y,w,h),color)


static func _line(im: Image, a: Vector2i, b: Vector2i, color: Color, width: int = 1) -> void:
	var d := b-a
	var length := maxi(1,maxi(absi(d.x),absi(d.y)))
	for i in length+1:
		var x := a.x + roundi(float(d.x*i)/length) - (width>>1)
		var y := a.y + roundi(float(d.y*i)/length) - (width>>1)
		_rect(im,x,y,width,width,color)


static func _path(im: Image, origin: Vector2i, points: Array, color: Color, width: int = 1,
		sign_x: int = 1) -> void:
	var prev := origin+Vector2i(sign_x*points[0],points[1])
	for i in range(2,points.size(),2):
		var p := origin+Vector2i(sign_x*points[i],points[i+1])
		_line(im,prev,p,color,width)
		prev = p


static func _oval(im: Image, p: Vector2i, rx: int, ry: int, tint: Color) -> void:
	for j in range(-ry,ry+1):
		var span := roundi(rx*sqrt(maxf(0,1.0-float(j*j)/(ry*ry))))
		_rect(im,p.x-span,p.y+j,span*2+1,1,tint)


static func _stud(im: Image, x: int, y: int, r: int) -> void:
	var p := Vector2i(x,y)
	_oval(im,p+Vector2i(0,1),r+1,r+1,INK)
	_oval(im,p,r,r,BRASS)
	_oval(im,p+Vector2i(0,1),r-1,r-1,OXIDE)
	_rect(im,x-1,y-r+1,2,1,LIT)


static func _crest(im: Image) -> void:
	# 梁下销轴与双兽形钮。兽首朝外，脊背留一轮月光。
	_rect(im,HALF-11,0,23,20,INK)
	_rect(im,HALF-8,0,17,18,OXIDE)
	_rect(im,HALF-6,0,4,17,BRASS)
	_rect(im,HALF-3,1,1,14,LIT)
	_oval(im,Vector2i(HALF,21),13,14,INK)
	_oval(im,Vector2i(HALF,21),10,11,BRASS)
	_oval(im,Vector2i(HALF,22),6,8,INK)
	for side: int in [-1,1]:
		var o := Vector2i(HALF,14)
		var loop := [0,29, 15,13, 22,10, 29,12, 33,21, 28,29, 17,36]
		_path(im,o,loop,INK,13,side)
		_path(im,o,loop,OXIDE,9,side)
		_path(im,o+Vector2i(0,-2),loop,BRASS,4,side)
		_path(im,o,[4,21, 14,11, 22,8, 28,9],LIT if side<0 else GOLD,1,side)
		_path(im,o,[24,12, 31,8, 36,2, 37,10, 31,16],DARK,4,side)
		_path(im,o,[24,12, 32,9, 36,3],GOLD,2,side)
		_path(im,o,[30,20, 38,19, 41,24, 48,25, 45,29, 36,28, 29,34],INK,8,side)
		_path(im,o,[30,20, 38,19, 40,24, 48,25],BRASS,5,side)
		_path(im,o,[27,18, 38,17, 42,23, 48,22],GOLD,1,side)
		_path(im,o,[32,30, 45,31, 47,28],BRASS,2,side)
		_rect(im,HALF+side*36,34,2,2,LIT)
		_path(im,o,[25,33, 33,34, 42,32, 49,36],PATINA,3,side)
		_path(im,o,[30,32, 43,30, 48,34],COLD,1,side)
	_rect(im,HALF-17,44,35,6,INK)
	_rect(im,HALF-15,43,31,3,BRASS)
	_rect(im,HALF-12,43,10,1,LIT)


static func _radius(y: int) -> int:
	if y < 75:
		var v := float(y-47)/28.0
		return roundi(21+52*sqrt(maxf(0,1.0-(1.0-v)*(1.0-v))))
	var depth := (y-75)/166.0
	return roundi(73+5*depth+16*depth*depth*depth)


static func _palette() -> Array[Color]:
	# 月色照左肩，檐灯在右腹形成一道窄反光，背光处露出铜绿。
	var stops := [0,5,11,19,31,48,78,109,145,164,178,187,194,200]
	var tones := ["#161826","#638585","#8baeac","#456268","#233a44","#465956","#67604a",
		"#41443c","#2a3133","#33312b","#755239","#b47942","#765032","#211e26"]
	var ramp: Array[Color] = []
	var i := 0
	for x in 201:
		if x > stops[i+1]:
			i += 1
		var factor := inverse_lerp(stops[i],stops[i+1],x)
		ramp.append(Color(tones[i]).lerp(Color(tones[i+1]),factor))
	return ramp


static func _cast() -> Image:
	var im := Image.create_empty(216,260,false,Image.FORMAT_RGBA8)
	_crest(im)
	var palette := _palette()
	# 钟腰收窄，口沿外撇。腹部的纬线随曲率下垂，横带及错金回纹共用该投影。
	for y in range(47,246):
		var r := _radius(y)
		var band := -1
		for top: int in [71,83,144,153,207,218,230,237]:
			if y>=top and y<top+5:
				band = y-top
		if band >= 0:
			r += 2
		r = mini(r,95)
		for x in range(-r,mini(95,r+1)):
			var u := float(x)/r
			var light: Color = palette[roundi(100+100*u)]
			var depth := sqrt(maxf(0,1-u*u))
			var row := y+roundi((y-47)*0.052*depth)
			var tint := light
			if band >= 0:
				match band:
					0: tint = light.lerp(GOLD,0.7)
					1: tint = light.lerp(BRASS,0.6)
					2: tint = light.lerp(OXIDE,0.5)
					_: tint = light.lerp(INK,0.75)
			elif y >= 242 or absi(x) >= r-1:
				tint = INK
			elif y < 57:
				tint = light.lerp(DARK,0.4)
			else:
				var fleck := posmod(x*29+y*47+x*y*17,97)
				if fleck < 5:
					tint = light.lerp(PATINA,0.48)
				elif fleck > 90:
					tint = light.lightened(0.045)
			im.set_pixel(HALF+x,row,tint)
			im.set_pixel(HALF+x,row+1,tint)
	_engrave(im)
	return im


static func _engrave(im: Image) -> void:
	# 肩上莲瓣，上腹乳钉九枚一格。左右两端纹饰随钟身转到侧面逐渐变窄。
	for i in range(-4,5):
		var p := Vector2i(HALF+roundi(66*sin(i*0.30)),66-roundi(i*i*0.31))
		var w := roundi(8*cos(i*0.30))
		var petal := [-w,3,-w+1,-3,0,-9,w-1,-3,w,3,0,5,-w,3]
		_path(im,p,petal,DARK,3)
		_path(im,p+Vector2i(0,-1),petal,BRASS if i>0 else COLD)
		_line(im,p,p+Vector2i(0,-5),GOLD)
	for i in range(-5,6):
		var x := roundi(74*sin(i*0.275))
		var width := roundi(9*cos(i*0.275))
		var p := Vector2i(HALF+x,79+roundi(2*cos(i*0.275)))
		_path(im,p,[-width,2,-width,-2,width,-2,width,2,0,2,0,0],BRASS)
	for side: int in [-1,1]:
		for dx: int in [24,65]:
			var origin := Vector2i(HALF+side*dx,90)
			_path(im,origin,[0,0,3,58],DARK,5,side)
			_path(im,origin,[0,0,3,58],BRASS,2,side)
		for col in 3:
			for row in 3:
				_stud(im,HALF+side*(34+col*11+row),100+row*17-col,4 if col<2 else 3)
		# 向内回卷的云头，先錾阴线，再用单像素的金丝描出脊线。
		var p := Vector2i(HALF,187)
		var curl := [24,9,32,8,44,-3,53,-5,58,-2,58,4,54,8,48,7,47,3,51,1]
		var crest := [27,-4,36,-7,40,-17,46,-20,52,-17,51,-12,46,-11]
		var tail := [30,14,44,13,54,18,65,14,68,6,66,0]
		for path: Array in [curl,crest,tail]:
			_path(im,p,path,DARK,4,side)
			_path(im,p+Vector2i(0,-1),path,BRASS,2,side)
		_path(im,p,[33,6,44,-4,53,-6],GOLD,1,side)
		_path(im,p,[41,-17,46,-20,52,-17],GOLD,1,side)
		_stud(im,HALF+side*68,173,3)
		_stud(im,HALF+side*73,199,3)
	# 中央悬叶与八瓣撞座。另一个撞座转到左侧，露出棱和被敲亮的铜面。
	for side: int in [-1,1]:
		var p := Vector2i(HALF,119)
		var edge := [0,-27,9,-17,19,-13,19,10,9,16,0,27]
		_path(im,p,edge,DARK,4,side)
		_path(im,p,edge,BRASS,2,side)
		_path(im,p,[0,18,10,6,13,-6,9,-10,5,-7,6,-3],GOLD,1,side)
		_path(im,p,[0,8,5,-2,0,-16],BRASS,2,side)
	_stud(im,HALF,119,4)
	var heart := Vector2i(HALF,190)
	_oval(im,heart,26,26,INK)
	_oval(im,heart,24,24,BRASS)
	_oval(im,heart,22,22,DARK)
	for i in 8:
		var a := i*PI/4
		var d := Vector2.RIGHT.rotated(a)
		var b := Vector2i((d*20).round())
		var across := d.orthogonal()*4
		_line(im,heart+Vector2i(d*10+across),heart+b,GOLD,2)
		_line(im,heart+b,heart+Vector2i(d*10-across),BRASS,2)
	_stud(im,heart.x,heart.y,11)
	_oval(im,heart-Vector2i(2,3),6,5,GOLD)
	var pad := Vector2i(HALF-82,190)
	_oval(im,pad,12,25,INK)
	_oval(im,pad,10,23,BRASS)
	_oval(im,pad,8,21,OXIDE)
	_oval(im,pad-Vector2i(3,1),6,17,GOLD)
	_oval(im,pad-Vector2i(5,3),3,12,LIT)
	for i in range(-6,7):
		var p := Vector2i(HALF+roundi(86*sin(i*0.225)),226+roundi(9*cos(i*0.225)))
		var w := roundi(8*cos(i*0.225))
		_path(im,p,[-w,-2,0,2,w,-2],GOLD)


static func _timber() -> Image:
	var im := Image.create_empty(180,46,false,Image.FORMAT_RGBA8)
	# 乌木圆槌，木理顺着圆截面渐隐，靠钟的一端箍铜。
	var colors := [INK,Color("#825344"),Color("#aa6850"),Color("#86472d"),
		Color("#5c3328"),Color("#45272a"),Color("#2b1b23"),INK]
	for i in colors.size():
		_rect(im,5,7+i*4,169,4,colors[i])
	_oval(im,Vector2i(6,23),6,16,INK)
	_oval(im,Vector2i(6,23),4,14,OXIDE)
	_oval(im,Vector2i(6,22),2,11,BRASS)
	for i in 36:
		var x := 9+(i*29)%140
		var y := 10+(i*13)%25
		var w := 8+i*9%20
		_path(im,Vector2i(x,y),[0,0,w,0,w+3,1],Color("#c48657") if y<14 else Color("#392127"))
	_path(im,Vector2i(61,19),[-8,0,0,-1,8,-4,16,-4,23,-1,40,-1],OXIDE,2)
	_path(im,Vector2i(61,19),[0,0,13,3,24,1,30,1],BRASS)
	for x: int in [13,151,166]:
		_rect(im,x-2,6,10,34,INK)
		_rect(im,x,7,6,32,OXIDE)
		_rect(im,x,9,6,20,BRASS)
		_rect(im,x,10,6,5,GOLD)
		_rect(im,x,10,6,1,LIT)
		_rect(im,x+4,16,2,20,DARK)
		_stud(im,x+2,21,2)
	_oval(im,Vector2i(174,23),5,14,DARK)
	_oval(im,Vector2i(175,22),4,12,Color("#744531"))
	for x: int in [37,141]:
		for i in range(-2,3):
			var start := Vector2i(x+3*i,6)
			_path(im,start,[0,0,1,10,1,21,-1,32],DARK,4)
			_path(im,start,[0,0,1,10,1,21,-1,32],BRASS,2)
			_path(im,start,[-1,2,0,8],GOLD)
		_path(im,Vector2i(x,4),[-7,2,-4,-1,3,-1,7,3],DARK,4)
		_line(im,Vector2i(x-5,5),Vector2i(x+4,5),GOLD,2)
	_rect(im,118,7,11,32,Color("#651f22"))
	_rect(im,119,8,9,21,RED)
	_line(im,Vector2i(120,10),Vector2i(126,10),Color("#de8647"),2)
	_path(im,Vector2i(123,25),[0,0,-4,10,-10,14,-20,16],Color("#7d2122"),5)
	_path(im,Vector2i(123,25),[0,0,-4,9,-14,15],RED,2)
	return im


static func _twine() -> Image:
	var im := Image.create_empty(8,180,false,Image.FORMAT_RGBA8)
	im.fill(INK)
	_rect(im,1,0,6,180,OXIDE)
	for y in range(0,176,4):
		_line(im,Vector2i(1,y),Vector2i(6,y+3),BRASS,2)
		_line(im,Vector2i(1,y),Vector2i(3,y+1),GOLD)
	return im


## 以脚跟为根，沿木槌下沿收腕。第 3 格保留背手、衣摆与整张脸，仅接出右袖。
static func brace(c: CanvasItem, actors: Texture2D, gap: float, lift: float) -> void:
	var zoom := 3.57
	var foot := Vector2(973-gap,760)
	var target := Vector2(1055-gap,532-60.0*pow(gap/300.0,2))
	var t := clampf(lift,0.0,1.0)
	var pulse := sin(t*PI)
	var palm := (target-foot)/zoom + Vector2(-3,16)*(1-t) + Vector2(2*pulse,0)
	var wrist := palm + Vector2(-2,4)
	var elbow := Vector2(15,-34).lerp(Vector2(18,lerpf(-42.0,wrist.y,0.48)+4),t)
	elbow.x += pulse*2
	c.draw_set_transform(foot,0,Vector2(1,0.22))
	c.draw_circle(Vector2.ZERO,23*zoom,Color("#14131c81"))
	c.draw_set_transform(foot,0,Vector2.ONE*zoom)
	var tint := Color("#c3d4ee")
	c.draw_texture_rect_region(actors,Rect2(-64,-76,78,30),Rect2(384,0,78,30),tint)
	c.draw_texture_rect_region(actors,Rect2(-64,-46,72,12),Rect2(384,30,72,12),tint)
	c.draw_texture_rect_region(actors,Rect2(-64,-34,128,38),Rect2(384,42,128,38),tint)
	# 弧线从肘外绕向掌缘，靠槌后只余一弯微光。
	var arc := wrist + Vector2(-4,2)
	var shine := 0.23*t + 0.74*pulse
	c.draw_arc(arc,11+2*pulse,-0.33,2.08-t*0.7,19,Color("#81e4ff",shine*0.40),2.4)
	c.draw_arc(arc,11+2*pulse,-0.39,1.56-t*0.66,18,Color("#e3fbff",shine),0.85)
	c.draw_arc(arc,9,0.12,1.85-t*0.36,14,Color("#b4f4ff",shine),0.55)
	_brace_sleeve(c,Vector2(3,-42),elbow,5.1,5.5)
	_brace_sleeve(c,elbow,wrist,5.3,3.1)
	# 掌底包住袖口，四指并拢贴在槌底，拇指弯扣。
	c.draw_rect(Rect2(palm+Vector2(-5,0),Vector2(11,3)),INK)
	c.draw_rect(Rect2(palm+Vector2(-5,2),Vector2(7,3)),INK)
	c.draw_rect(Rect2(palm+Vector2(-4,1),Vector2(6,3)),Color("#ae6c51"))
	c.draw_rect(Rect2(palm+Vector2(-3,1),Vector2(8,1)),Color("#f4c389"))
	c.draw_rect(Rect2(palm+Vector2(-4,0),Vector2(3,2)),Color("#dc9762"))
	c.draw_rect(Rect2(palm+Vector2(-3,0),Vector2(2,1)),Color("#ffe1ae"))
	c.draw_rect(Rect2(palm+Vector2(1,0),Vector2(4,1)),Color("#fff2cf"))
	c.draw_set_transform(Vector2.ZERO)


static func _brace_sleeve(c: CanvasItem, a: Vector2, b: Vector2, start: float, end: float) -> void:
	var d := a.direction_to(b)
	var n := d.orthogonal()
	var back := a-d*1.5
	var tip := b+d
	c.draw_colored_polygon(PackedVector2Array([
		back+n*start,tip+n*end,tip-n*end,back-n*start]),INK)
	c.draw_colored_polygon(PackedVector2Array([
		a+n*(start-1),b+n*(end-1),b-n*(end-1),a-n*(start-1)]),Color("#233558"))
	c.draw_colored_polygon(PackedVector2Array([
		a+n*(start-1),b+n*(end-1),b,a+d*2-n*1.5]),Color("#34567a"))
	c.draw_line(a+n*(start-1),b+n*(end-1),Color("#6b91ae"),0.9)
	c.draw_line(a+n*2.2,a.lerp(b,0.47)-n*2.1,Color("#17263f"),1.1)
	var hem := b-d*2
	c.draw_line(hem+n*end,hem-n*end,Color("#141d31"),2.9)
	c.draw_line(hem+n*(end-0.6),hem-n*(end-0.6),Color("#a58155"),1)
	c.draw_line(hem+n*(end-0.6),hem+n,Color("#e4c383"),1)
