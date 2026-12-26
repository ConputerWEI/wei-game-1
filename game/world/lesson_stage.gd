extends Control
## 试招只演示调用方给出的结果，不改角色、武学或战斗状态。
const ROOMS := preload("res://world/inn_rooms.png")
const GARDEN := preload("res://world/garden.png")
const CAST := preload("res://world/travellers.png")
const SIZE := Vector2(944,360)
const FLOOR_Y := 276.0
const TARGET_X := 472.0
const CELL := 244.0
const HIT := 0.35
const INK := Color("#241821")
const WALNUT := Color("#71412f")
const OAK := Color("#ae693b")
const GOLD := Color("#efb268")
const STRAW := Color("#d1994d")
const IVORY := Color("#fff0bc")
const RED := Color("#bd3622")
const SHADE := Color("#110d1e83")

var _skill := ""
var _pushed := false
var _broken := false
var _time := 1.0
var _air := 0.0
var _sled: Node2D
var _body: Node2D
var _front_arm: Node2D
var _rear_arm: Node2D


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	# 静景和木人各部件只录一次绘图指令，出手只需移动木座和转动榫轴。
	_layer(self,_yard).show_behind_parent = true
	_sled = _layer(self,_base)
	_sled.show_behind_parent = true
	_sled.scale = Vector2(2,2)
	_body = _layer(_sled,_torso)
	_body.position.y = -7
	_front_arm = _layer(_body,_arm)
	_front_arm.position = Vector2(-8,-54)
	_front_arm.show_behind_parent = true
	_rear_arm = _layer(_body,_arm)
	_rear_arm.position = Vector2(8,-54)
	_rear_arm.show_behind_parent = true
	visibility_changed.connect(_on_visibility)
	_on_visibility()
	_pose()


func _layer(parent: Node, render: Callable) -> Node2D:
	var part := Node2D.new()
	parent.add_child(part)
	part.draw.connect(render.bind(part))
	return part


func _on_visibility() -> void:
	set_process(is_visible_in_tree())
	if not is_visible_in_tree():
		_time = 1.0
	else:
		_pose()


func play(skill_id: String, pushed: bool, broken: bool) -> void:
	_skill = skill_id
	_pushed = pushed
	_broken = broken
	_time = 0.0
	if is_node_ready():
		_pose()


func _process(delta: float) -> void:
	var previous := _air
	_air += delta
	if _time < 1.0:
		_time = minf(1.0,_time+delta)
	elif floori(previous*24) == floori(_air*24):
		return
	_pose()


func _pose() -> void:
	var t := _time
	var dt := maxf(0,t-HIT)
	var kick := sin(dt*45)*exp(-dt*8)*(1.0-smoothstep(0.79,1.0,t))
	var slump := (smoothstep(0.36,0.51,t)-smoothstep(0.67,0.97,t)) if _broken else 0.0
	var push := (smoothstep(HIT,0.56,t)-smoothstep(0.77,1.0,t)) if _pushed else 0.0
	_sled.position = Vector2(TARGET_X + roundf(CELL*push+kick*5),FLOOR_Y)
	_body.rotation = kick*0.21 + slump*0.39 + sin(push*PI)*0.095
	_front_arm.rotation = PI-0.18 - slump*0.86 + kick*0.26
	_rear_arm.rotation = 0.16 + slump*0.92 - kick*0.28
	queue_redraw()


static func _wash(c: Node2D, top: float, bottom: float, a: Color, b: Color) -> void:
	c.draw_polygon(PackedVector2Array([Vector2(0,top),Vector2(944,top),Vector2(944,bottom),Vector2(0,bottom)]),
		PackedColorArray([a,a,b,b]))


static func _yard(c: Node2D) -> void:
	# 木作间外的临山檐廊。山、柱、柴垛和工具分别从同一张驿馆图集取景。
	c.draw_texture_rect_region(ROOMS,Rect2(0,0,944,216),Rect2(852,488,787,207),Color("#d6a98e"))
	c.draw_texture_rect_region(ROOMS,Rect2(172,0,664,165),Rect2(1105,530,316,78),Color("#efa58c"))
	_wash(c,0,143,Color("#9f3e3bad"),Color("#ffd68027"))
	for i in 4:
		c.draw_circle(Vector2(645,64),63-i*12,Color("#ffc26120"))
	c.draw_circle(Vector2(645,64),21,Color("#ffe8a3"))
	c.draw_rect(Rect2(571,69,97,3),Color("#f3bc7dd6"))
	c.draw_texture_rect_region(ROOMS,Rect2(165,135,660,81),Rect2(931,607,636,85),Color("#ac7e6e"))
	c.draw_texture_rect_region(GARDEN,Rect2(726,-80,338,314),Rect2(822,7,432,399),Color("#bd815f"))
	c.draw_texture_rect_region(ROOMS,Rect2(0,0,196,219),Rect2(63,16,188,211),Color("#ae866c"))
	c.draw_texture_rect_region(ROOMS,Rect2(188,0,34,223),Rect2(849,508,30,188),Color("#bd846a"))
	c.draw_texture_rect_region(ROOMS,Rect2(775,0,32,222),Rect2(1428,508,31,188),Color("#ba866c"))
	c.draw_texture_rect_region(ROOMS,Rect2(0,0,944,34),Rect2(839,472,823,29),Color("#ad7861"))
	_wash(c,90,223,Color("#41354614"),Color("#201426a8"))
	# 地面受光处横铺一条滑槽。沿槽的两组铜榫对应起点和推后一格的位置。
	c.draw_texture_rect_region(ROOMS,Rect2(0,215,944,145),Rect2(4,230,825,135),Color("#b98675"))
	c.draw_polygon(PackedVector2Array([Vector2(296,215),Vector2(773,215),Vector2(554,360),Vector2(14,360)]),
		PackedColorArray([Color("#ffc15b40"),Color("#ffc9671d"),Color("#ffcd8211"),Color("#ed954213")]))
	c.draw_rect(Rect2(397,271,396,10),Color("#311c20"))
	c.draw_rect(Rect2(397,281,396,2),Color("#d69051"))
	for x: int in [405,472,716,785]:
		c.draw_rect(Rect2(x-4,272,8,7),OAK)
		c.draw_rect(Rect2(x-3,272,6,2),GOLD)
	for x: int in [228,472,716]:
		for side: int in [-1,1]:
			var p := Vector2(x+side*84,308)
			c.draw_line(p,p-Vector2(side*24,0),Color("#edb968a8"),3)
			c.draw_line(p,p+Vector2(-5,-8),Color("#edb968a8"),3)
	c.draw_texture_rect_region(GARDEN,Rect2(-128,89,241,227),Rect2(424,6,397,400),Color("#685a51"))
	c.draw_texture_rect_region(GARDEN,Rect2(815,104,216,144),Rect2(415,897,413,279),Color("#967057"))
	c.draw_texture_rect_region(GARDEN,Rect2(778,212,172,106),Rect2(832,896,422,266),Color("#bd8663"))
	_wash(c,268,360,Color("#190d2200"),Color("#190d22c7"))
	for i in 23:
		var leaf := Vector2((i*167+48)%944,230+(i*53)%120)
		c.draw_line(leaf,leaf+Vector2(4+i%5,2-i%4),Color("#de78357d"),3)


static func _box(c: CanvasItem, x: float, y: float, w: float, h: float, tint: Color) -> void:
	c.draw_rect(Rect2(x,y,w,h),tint)


static func _base(c: Node2D) -> void:
	c.draw_set_transform(Vector2(0,2),0,Vector2(1,0.16))
	c.draw_circle(Vector2.ZERO,47,SHADE)
	c.draw_set_transform(Vector2.ZERO)
	_box(c,-32,-7,64,10,INK)
	_box(c,-30,-6,60,7,WALNUT)
	_box(c,-29,-6,57,2,OAK)
	_box(c,-19,-11,38,6,INK)
	_box(c,-17,-10,34,5,OAK)
	for x: int in [-25,-9,9,25]:
		_box(c,x-2,-5,4,7,Color("#44303a"))
		_box(c,x-1,-4,2,2,GOLD)


static func _arm(c: Node2D) -> void:
	_box(c,0,-5,31,10,INK)
	_box(c,1,-4,29,8,WALNUT)
	_box(c,1,-4,27,5,OAK)
	_box(c,3,-4,20,1,GOLD)
	for x: int in [7,9,11,24,26]:
		_box(c,x,-5,2,9,Color("#593423"))
		_box(c,x,-5,1,7,STRAW)
	_box(c,29,-3,2,6,GOLD)


static func _torso(c: Node2D) -> void:
	# 木胚、肩榫、苇束、靶心和红绦。全用原生两倍像素画在同一转轴上。
	_box(c,-7,-80,14,84,INK)
	_box(c,-5,-79,10,82,OAK)
	_box(c,1,-78,4,81,WALNUT)
	_box(c,-4,-77,2,79,GOLD)
	for y: int in [-78,-71,-17,-15,-7]:
		_box(c,-7,y,14,2,WALNUT)
		_box(c,-7,y,9,1,STRAW)
	_box(c,-12,-83,24,20,INK)
	_box(c,-10,-81,20,17,STRAW)
	_box(c,-9,-81,12,16,GOLD)
	_box(c,6,-81,3,16,OAK)
	_box(c,-13,-77,26,6,Color("#642622"))
	_box(c,-12,-77,24,4,RED)
	_box(c,-10,-77,13,1,Color("#ff8850"))
	_box(c,10,-76,7,5,RED)
	_box(c,15,-73,5,9,Color("#8d2520"))
	_box(c,18,-67,5,6,RED)
	_box(c,-15,-61,30,42,INK)
	for i in 14:
		var x := -14+2*i
		var y := -60+((i*7)%3)
		var straw := [OAK,STRAW,WALNUT,GOLD,STRAW]
		_box(c,x,y,2,42+(i*7)%5,straw[i%5])
		_box(c,x,y+1,1,36,Color("#f6ce7d88"))
	for y: int in [-56,-53,-30,-27]:
		_box(c,-16,y,32,3,WALNUT)
		_box(c,-16,y,31,1,GOLD)
		_box(c,9,y,6,1,OAK)
	for i in 4:
		var colors := [INK,RED,IVORY,RED]
		c.draw_circle(Vector2(-3,-42),11-3*i,colors[i])


func _draw() -> void:
	_breeze()
	var t := _time
	var palm := _skill == "skill_koumen"
	var return_cut := _skill == "skill_guifan"
	var reach := 384.0 if palm else 336.0
	var gather := smoothstep(0.0,0.12,t)-smoothstep(0.12,0.25,t)
	var lunge := smoothstep(0.13,HIT,t)
	var retreat := smoothstep(0.48 if return_cut else 0.56,0.94,t)
	var x := TARGET_X-CELL-14*gather+(reach-TARGET_X+CELL)*(lunge-retreat)
	var bob := 0.0
	var pose := 2
	var striking := false
	if t < 0.96:
		var run := int((x-220.0)/21.0)
		if t < 0.16:
			pose = 39
			bob = 4*gather
		elif t < 0.265:
			pose = 20 + posmod(run,6)
		elif t < 0.325:
			pose = 39 if palm else 41 if return_cut else 42
		elif t < (0.54 if palm else 0.455):
			pose = 40
			striking = true
		elif t < 0.65:
			pose = 39 if palm else 42 if return_cut else 41
		elif t < 0.82:
			pose = 20 + posmod(run,6) if not return_cut else 41
		else:
			pose = 39
		bob -= 5.0*sin(lunge*PI)+3.5*sin(retreat*PI)
	else:
		bob = roundf(1.3*sin(_air*2.8))
	var foot := Vector2(roundf(x),FLOOR_Y+roundf(bob))
	draw_set_transform(Vector2(foot.x,FLOOR_Y+3),0,Vector2(1,0.17))
	draw_circle(Vector2.ZERO,61 if pose == 2 else 83,SHADE)
	draw_set_transform(Vector2.ZERO)
	if t > 0.14 and t < 0.69:
		_dust(t)
	_hero(foot,pose,palm and striking)
	if t > 0.27 and t < 0.70:
		_trail(t,palm,return_cut)
	if t >= HIT and t < 0.82:
		_contact(t-HIT,palm,return_cut)


func _hero(foot: Vector2, pose: int, palm: bool) -> void:
	draw_set_transform(foot,0,Vector2.ONE*2.4)
	# 掌法留住前踏的腰腿和肩肘，切在剑柄之前，补画展开的掌缘。
	var width := 84 if palm else 111 if pose == 40 else 128
	draw_texture_rect_region(CAST,Rect2(-64,-76,width,80),
		Rect2((pose%8)*128,(pose>>3)*80,width,80),Color("#fff5df"))
	if palm:
		_box(self,16,-43,8,7,INK)
		_box(self,17,-42,7,5,Color("#355482"))
		_box(self,20,-43,3,7,GOLD)
		_box(self,22,-46,6,10,INK)
		_box(self,24,-49,4,6,INK)
		_box(self,23,-45,4,8,Color("#d1864e"))
		_box(self,25,-48,2,9,Color("#ffd68c"))
		_box(self,22,-44,2,3,Color("#ffdc9b"))
	draw_set_transform(Vector2.ZERO)


func _breeze() -> void:
	# 红叶和飘尘掠过空处，演武时不在接触点额外叠加发光图层。
	for i in 11:
		var phase := _air*(0.11+i*0.004)+i*0.37
		var p := Vector2(fposmod(963-142*phase+134*i,968)-12,fposmod(244*phase,282))
		var edge := Vector2(5,1).rotated(phase*13)
		draw_line(p-edge,p+edge,Color("#f38b48b8") if i%3==0 else Color("#ffda8584"),3 if i%3==0 else 2)


func _dust(t: float) -> void:
	var wind := smoothstep(0.14,0.69,t)
	for i in 8:
		var p := Vector2(208+i*9-wind*(36+i*6),FLOOR_Y-(11+5*(i%4))*sin(PI*wind))
		draw_line(p,p+Vector2(11+i,0),Color(GOLD,0.5*sin(wind*PI)),2+i%3)


func _trail(t: float, palm: bool, return_cut: bool) -> void:
	var hit := Vector2(445,177)
	if palm:
		# 掌风沿直线压入草靶，短促停顿后才有回震。
		var wind := smoothstep(0.28,0.36,t)
		var fade := wind-smoothstep(0.38,0.51,t)
		for i in 4:
			var p := hit+Vector2(-10+(wind-1)*79,-21+i*14)
			draw_line(p-Vector2(45+i%2*42,0),p,Color(IVORY,fade*0.82),3)
		return
	# 拨雨顺剑势横扫，归帆在回腕时留下反方向的短弧。
	var advance := smoothstep(0.28,0.37,t)
	var erase := smoothstep(0.37,0.51,t)
	var color := Color("#99d6ff") if return_cut else Color("#7af0d8")
	var origin := Vector2(347,203)
	var start := -1.72 if not return_cut else 0.61
	var sweep := 1.99 if not return_cut else -1.37
	if return_cut and t >= 0.45:
		advance = smoothstep(0.45,0.56,t)
		erase = smoothstep(0.535,0.69,t)
		origin += Vector2(-23,1)
		start = -0.2
		sweep = -1.94
	if advance <= erase:
		return
	var alpha := sin((advance-erase)*PI*0.5)
	for k in 3:
		var radius := 126.0-k*9
		var shade := Color(IVORY,alpha) if k == 0 else Color(color,alpha*(0.77-0.24*k))
		var points := PackedVector2Array()
		for j in 19:
			var a := start+sweep*lerpf(erase,advance,j/18.0)
			points.append(origin+Vector2(cos(a)*radius,sin(a)*radius*0.89))
		draw_polyline(points,shade,3 if k==0 else 8)


func _contact(dt: float, palm: bool, return_cut: bool) -> void:
	var hit := Vector2(448,177)
	var tint := GOLD if palm else Color("#b3dfff") if return_cut else Color("#84e5d6")
	var pulse := smoothstep(0.0,0.20,dt)
	if pulse < 0.97:
		var flare := 1.0-pulse
		draw_circle(hit,32*flare,Color(IVORY,0.40*flare))
		for i in 8:
			var ray := Vector2.RIGHT.rotated(PI*i/4+0.2)
			var across := ray.orthogonal()*7*flare
			var tip := hit+ray*(65 if i%2==0 else 32)*flare
			draw_colored_polygon(PackedVector2Array([hit-across,tip,hit+across]),Color("#fff8d8",flare))
	if palm or _broken:
		for i in 2:
			var wave := smoothstep(0.06*i,0.32+0.06*i,dt)
			if wave > 0 and wave < 1:
				draw_arc(hit,17+85*wave,-2.95,3.28,32,Color(tint,1-wave),5-i*2)
	for i in (18 if _broken else 12):
		var f := minf(1,dt/(0.29+0.055*(i%4)))
		if f >= 1:
			continue
		var dir := Vector2.RIGHT.rotated(i*2.4)
		var p := hit+dir*(17+(56+i*23%76)*f)+Vector2(48*f,127*f*f-69*f)
		var splinter := dir.rotated(f*4)*(12 if _broken else 7)
		draw_line(p,p+splinter,Color(STRAW if _broken and i%2 else tint,1-f),3+i%2)
