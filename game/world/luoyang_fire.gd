extends RefCounted
## 票号后库。选人之后清尘泼水、开路，亲自送到门口。没有回合、倒计时或失败重来。
const Paint := preload("res://world/wudang_paint.gd")
const Ink := Paint.Ink
const VAULT := preload("res://world/luoyang_vault.png")
const WATER := preload("res://audio/luoyang/water.wav")
const GUESTS := preload("res://world/inn_cast.png")
const PEOPLE := preload("res://world/travellers.png")
const NAMES := ["豆花妇","柴翁","孩子","总账"]
const PLACES := [Vector2(298,452),Vector2(733,505),Vector2(1133,411),Vector2(1610,483)]
const ENTRY := Vector2(923,831)
const CAST := 0.34
const ARRIVE := 0.93
const RETURN := 1.13
const DELIVER := 2.06
static var _halo: Texture2D
static var _flame := PackedColorArray([Color("#ff871ce6"),Color("#fd57148b"),
		Color("#ff9a21d9"),Color("#fc641cca"),Color("#ff9524e3"),
		Color("#ff981952"),Color("#ff7a14eb"),Color("#ff9e2af5"),
		Color("#fb4d187a"),Color("#f76a1ecd"),Color("#ff9f18eb"),Color("#ffd450")])
static var _core := PackedColorArray([Color("#ffca42"),Color("#ffd45496"),
		Color("#ffd34e"),Color("#ffe882c8"),Color("#ffb024"),Color("#fff695")])
var saved: Array[int] = []
var choice := 0
var _active := -1
var _time := 0.0
var _splash := -1


func busy() -> bool:
	return _active >= 0


func stop() -> void:
	BattleAudio.stop_cue(_splash)
	_splash = -1


func _slot(i: int) -> Rect2:
	return Rect2(297+335*i,957,317,78)


func _hot(i: int) -> Rect2:
	return Rect2(PLACES[i]-Vector2(133,242),Vector2(266,300))


func _cycle(direction: int) -> void:
	for i: int in NAMES.size():
		choice = posmod(choice+direction,NAMES.size())
		if choice not in saved:
			return


func handle(code: int, click: bool, pos: Vector2) -> void:
	if busy():
		return
	var index := -1
	if click:
		for i: int in NAMES.size():
			if _slot(i).has_point(pos) or _hot(i).has_point(pos):
				index = i
				break
	elif code in [KEY_A,KEY_LEFT,KEY_D,KEY_RIGHT,KEY_TAB]:
		_cycle(-1 if code in [KEY_A,KEY_LEFT] else 1)
	elif code >= KEY_1 and code <= KEY_4:
		index = code-KEY_1
	elif code in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE]:
		index = choice
	if index >= 0 and index not in saved:
		_active = index
		choice = index
		_time = 0


func advance(delta: float) -> bool:
	if not busy():
		return false
	var before := _time
	_time += delta
	if before < CAST and _time >= CAST:
		_splash = BattleAudio.cue(WATER,1.0,-8)
	if _time < DELIVER:
		return false
	saved.append(_active)
	_active = -1
	_time = 0
	_cycle(1)
	return saved.size() == NAMES.size()


# 前堂应声和后库救援沿用同一组人物。豆花妇手里有碗，柴翁背的是柴，孩子穿红。
static func person(c: Control, id: int, p: Vector2, t: float, left := false, walk := false) -> void:
	var bounce := absf(sin(t*12.0))*6.0 if walk else sin(t*3.65+id)*1.5
	c.draw_set_transform(p,0,Vector2(1,0.21))
	c.draw_circle(Vector2.ZERO,31 if id==2 else 46,Color("#140f1ab2"))
	var foot := p-Vector2(0,bounce)
	if id >= 4:
		# 柜后阮小秤、排头的婆婆。按原图四等分裁出人物。
		var size := GUESTS.get_size()/Vector2(4,1)
		var index := 0 if id == 4 else 1
		var tint := Color("#c7def4") if id == 4 else Color.WHITE
		c.draw_set_transform(foot.round(),0,Vector2(-1 if left else 1,1))
		c.draw_texture_rect_region(GUESTS,Rect2(-73,-180,146,185),Rect2(index*size.x,0,size.x,size.y),tint)
	else:
		var frame: int = [9,44,19,15][id]
		var tex: Texture2D = PEOPLE
		var cell := Rect2((frame%8)*128,(frame>>3)*80,128,80)
		if walk and Hd2dActor.HEMS.has(frame):
			var gait := Hd2dActor._gait(frame)
			if gait:
				tex = gait
				cell = Rect2((int(t*11)%6)*128,0,128,80)
		var flip := not left if id == 0 else left
		var zoom := 2.18 if id == 2 else 2.60
		c.draw_set_transform(foot.round(),0,Vector2(-zoom if flip else zoom,zoom))
		c.draw_texture_rect_region(tex,Rect2(-64,-76,128,80),cell)
		if id == 1:
			for j: int in 4:
				var a := Vector2(-23+j*3,-32)
				c.draw_line(a,a-Vector2(4,19+j%3*3),Color("#402620"),3)
				c.draw_line(a,a-Vector2(4,18+j%3*3),Color("#b8793d"),1)
	c.draw_set_transform(Vector2.ZERO)


static func book(c: Control, p: Vector2, zoom := 1.0) -> void:
	c.draw_set_transform(p,-0.11,Vector2.ONE*zoom)
	c.draw_rect(Rect2(-56,-38,114,83),Color("#1c1820"))
	c.draw_rect(Rect2(-51,-25,106,65),Color("#dfc48d"))
	c.draw_rect(Rect2(-55,-38,110,71),Color("#263958"))
	c.draw_rect(Rect2(-51,-34,102,63),Color("#718393"),false,2)
	c.draw_dashed_line(Vector2(-41,-34),Vector2(-41,29),Ink.SILK,3,8)
	c.draw_rect(Rect2(14,-30,29,53),Ink.SILK)
	Ink.write(c,Vector2(14,-8),"总",21,Ink.BLACK,29)
	Ink.write(c,Vector2(14,15),"账",21,Ink.BLACK,29)
	c.draw_set_transform(Vector2.ZERO)


static func _glow() -> Texture2D:
	if _halo==null:
		# 火心暖光和贴地的反光合成在一起，边缘完全透明。所有火堆共用一张纹理。
		var image := Image.create_empty(88,76,false,Image.FORMAT_RGBA8)
		for y: int in 76:
			for x: int in 88:
				var u := (x-43.5)/43.5
				var flame := maxf(0,1-u*u-pow((y-37.0)/37.0,2))
				var floor_light := maxf(0,1-u*u-pow((y-47.0)/11.0,2))
				image.set_pixel(x,y,Color(1,0.37+0.18*floor_light,0.06,0.30*flame*flame+0.28*floor_light*floor_light))
		_halo = ImageTexture.create_from_image(image)
	return _halo


static func ember(c: Control, p: Vector2, t: float, scale: float) -> void:
	if scale < 0.03:
		return
	c.draw_set_transform(p,0,Vector2(scale,scale))
	c.draw_texture_rect(_glow(),Rect2(-176,-188,352,304),false,Color(1,1,1,0.93+0.07*sin(t*11)))
	for i: int in 5:
		var base := Vector2(i*31-62,7*sin(i*3.7+t*0.8))
		var h := 72+24*sin(t*8+i*37)+15*cos(t*13+i)-5*absi(i-2)
		var drift := -4+13*sin(t*5+i)
		var points := PackedVector2Array([base+Vector2(-25,-7),base+Vector2(-26,-h*0.60),
			base+Vector2(-15,-h*0.37),base+Vector2(-14,-h*0.62),base+Vector2(-6,-h*0.73),
			base+Vector2(drift,-h),base+Vector2(7,-h*0.71),base+Vector2(11,-h*0.31),
			base+Vector2(22,-h*0.57),base+Vector2(25,-h*0.24),base+Vector2(15,1),base+Vector2(-12,3)])
		c.draw_polygon(points,_flame)
		c.draw_polygon(PackedVector2Array([base+Vector2(-18,0),base+Vector2(-10,-h*0.31),
				base+Vector2(-6,-h*0.24),base+Vector2(0,-h*0.57),base+Vector2(15,-3),base+Vector2(2,1)]),_core)
		c.draw_line(base-Vector2(8,4),base+Vector2(10,-6),Color("#ffefad"),5)
		var u := fposmod(t*(0.87+i*0.08)+i*0.37,1.0)
		var spark := base-Vector2(26*u+16*sin(i+u*6),0.51*h+(93+11*i)*u)
		var flash := 0.78+0.22*cos(31*u+i)
		c.draw_line(spark,spark+Vector2(5*cos(u*5+i),4+9*flash),Color(1,0.81,0.38,(1-u)*flash),3+i%2)
	c.draw_set_transform(Vector2.ZERO)


func _splash_at(c: Control, from: Vector2, to: Vector2) -> void:
	var age := _time-CAST
	if age < 0 or age >= 0.54:
		return
	for i: int in 32:
		var u := (age-0.006*i)/0.34
		if u < 0 or u > 1:
			continue
		var p := from.lerp(to,u)
		p.x += sin(i*2.7)*u*47
		p.y -= sin(PI*u)*(57+i%6*10)
		c.draw_line(p,p+Vector2(-8,7+6*cos(PI*u)),Color("#c0ebf6dc"),3+i%5,true)


func _lane(c: Control, i: int, t: float) -> void:
	var p: Vector2 = PLACES[i]
	var flame := p.lerp(ENTRY,0.31)
	var wet := i in saved
	var doused := 1.0 if wet else (smoothstep(0.49,0.76,_time) if i==_active else 0.0)
	# 豆花妇获救后帮着递水，余下几路的明火先低一截。
	if doused > 0.0 or 0 in saved:
		c.draw_set_transform(flame,0,Vector2(1,0.23))
		c.draw_circle(Vector2.ZERO,92,Color(0.12,0.29,0.37,0.21+0.46*doused))
		c.draw_arc(Vector2.ZERO,79,0,PI,20,Color("#a3d6ec7b"),4)
		c.draw_set_transform(Vector2.ZERO)
	if wet:
		return
	var selected := i==_active
	var focus := not busy() and (choice == i or _hot(i).has_point(c.get_local_mouse_position()))
	var retreat := smoothstep(RETURN,DELIVER,_time) if selected else 0.0
	if i < 3:
		var exit := Vector2(809,838)
		var foot := p.lerp(exit,retreat)
		person(c,i,foot,t,foot.x>exit.x,retreat>0)
	elif not selected or _time < ARRIVE:
		book(c,p-Vector2(0,40),1.45)
	ember(c,flame,t+i,(1.0-doused)*(0.57 if 0 in saved else 0.93))
	if selected:
		_splash_at(c, ENTRY.lerp(p,0.23)-Vector2(0,72),flame)
	if not selected or _time < 0.65:
		var label := p-Vector2(121,193 if i!=2 else 149)
		Ink.write(c,label,str(i+1)+"  "+NAMES[i],30,Ink.GOLD if focus else Ink.SILK,242,true,6)
		Ink.diamond(c,label+Vector2(121,21),11 if focus else 8,Ink.CINNABAR,Ink.GOLD)


func draw(c: Control, t: float) -> void:
	c.draw_texture_rect(VAULT,Rect2(0,0,1920,1080),false)
	for i: int in 6:
		ember(c,Vector2(28 if i%2==0 else 1904,392+(i>>1)*230),t+i,1.28)
	for i: int in NAMES.size():
		_lane(c,i,t)
	var who := ENTRY
	var pose := "idle"
	var face_left := false
	if busy():
		var dest: Vector2 = PLACES[_active]+Vector2(94 if _active<2 else -95,19)
		var progress := 0.29*smoothstep(0,CAST,_time)+0.71*smoothstep(0.47,ARRIVE,_time)-smoothstep(RETURN,DELIVER,_time)
		who = ENTRY.lerp(dest,progress)
		face_left = (dest.x < ENTRY.x) != (_time > RETURN)
		pose = "walk" if _time < ARRIVE else ("descend" if _time > RETURN else "block")
		if absf(_time-CAST)<0.12:
			pose = "palm"
	Paint.actor(c,"hero",who,t,face_left,pose,2.55)
	if _active==3 and _time>=ARRIVE:
		book(c,who+Vector2(18,-83),0.69)
	person(c,4,Vector2(685,843),t)
	for i: int in saved:
		if i < 3:
			person(c,i,Vector2(187+i*171,849),t)
		else:
			book(c,Vector2(763,842),0.88)
	if 0 in saved:
		c.draw_arc(Vector2(265,778),24,PI,TAU,16,Color("#bc9763"),4,true)
		c.draw_rect(Rect2(242,776,46,45),Color("#78432b"))
		c.draw_rect(Rect2(244,775,42,8),Color("#a7dfed"))
		c.draw_rect(Rect2(240,797,50,6),Color("#d8a55b"))
	Ink.wash(c,Rect2(616,46,688,88),Paint.DARK)
	Ink.write(c,Vector2(634,102),"后库    ·    接出三人，抢出总账       %d / 4"%saved.size(),32,Ink.SILK,652)
	Ink.wash(c,Rect2(167,876,1586,173),Paint.DARK)
	var prompt := "点人或总账，清尘会泼水开路。    方向键选择    E  出手"
	if busy():
		prompt = ("送出总账" if _active==3 else "接应"+NAMES[_active])+"　·　"+("送往门口" if _time>=ARRIVE else "泼水开路")
	elif 0 in saved:
		prompt = "豆花妇在门口递水，火势小了。    点选下一处或按 E"
	Ink.write(c,Vector2(174,929),prompt,26,Ink.SILK,1572,true)
	for i: int in NAMES.size():
		var label: String = ("已送出　" if i in saved else str(i+1)+"　")+NAMES[i]
		Paint.action(c,_slot(i),label,choice==i,29,"",i in saved)
