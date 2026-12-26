extends Control
## 雁回渡，三更。标题按开始后在锁定的青溪镇上方演出，结束时不重建场景。
signal finished

const River := preload("res://world/night_ferry.png")
const Hull := preload("res://world/night_boat.gd")
const LENGTH := 12.4
const FRAME := Rect2(0,0,1920,1080)
const DARK := Color("#070e17")
const CUES := [
	[0.55,preload("res://audio/prologue/oar_stroke.wav"),-10.0],
	[2.07,preload("res://audio/prologue/river_splash.wav"),-6.0],
	[4.83,preload("res://audio/prologue/copper_tap.wav"),-7.0],
	[7.09,preload("res://audio/prologue/oar_stroke.wav"),-12.0],
	[9.28,preload("res://audio/swing.wav"),-16.0],
	[9.53,preload("res://audio/combat/blade_draw_a.wav"),-16.0],
	[9.54,preload("res://audio/block.wav"),-12.0]
]
var elapsed := 0.0
var paused := false
var _voice := AudioStreamPlayer.new()
var _playing: Array[int] = []
var _hand := WuxiaTheme.title_font()
var _song := WuxiaTheme.serif_font()
var _rain := PackedVector2Array()
var _scale := Vector2.ONE
var _origin := Vector2.ZERO
var _steps: Texture2D


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(false)
	set_process_input(false)
	_rain.resize(352)
	_voice.stream = preload("res://audio/prologue/night_rain.wav")
	add_child(_voice)


func start() -> void:
	elapsed = 0.0
	paused = false
	_steps = Hd2dActor._gait(Hd2dActor.FRAMES.npc_ajiu)
	show()
	set_process(true)
	set_process_input(true)
	BattleAudio.reading(true)
	if DisplayServer.get_name() != "headless":
		_voice.volume_db = -17.5
		_voice.play()
	queue_redraw()


func finish() -> void:
	if not visible:
		return
	hide()
	set_process(false)
	set_process_input(false)
	_voice.stop()
	_quiet()
	BattleAudio.reading(false)
	finished.emit()


func _quiet() -> void:
	for id: int in _playing:
		BattleAudio.stop_cue(id)
	_playing.clear()


func _pause() -> void:
	paused = not paused
	_voice.stream_paused = paused
	if paused:
		_quiet()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key: int = event.keycode if event.keycode else event.physical_keycode
		if key in [KEY_F11, KEY_M]:
			return
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo:
			if key in [KEY_F,KEY_ESCAPE]:
				finish()
			elif key == KEY_C:
				_pause()


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		var xy: Vector2 = (event.position - _origin) / _scale
		if xy.y > 1000 and xy.x > 1450:
			accept_event()
			if xy.x >= 1680:
				finish()
			else:
				_pause()


func _process(delta: float) -> void:
	if paused:
		return
	var before := elapsed
	elapsed += delta
	if elapsed >= LENGTH:
		finish()
		return
	for cue: Array in CUES:
		if before < cue[0] and elapsed >= cue[0]:
			_playing.append(BattleAudio.cue(cue[1],1.0,cue[2]))
	if elapsed > 8.8:
		_voice.volume_db = -17.5 - 35.0*smoothstep(8.8,9.96,elapsed)
	queue_redraw()


func _draw() -> void:
	_scale = Vector2.ONE * minf(size.x/1920.0,size.y/1080.0)
	_origin = (size - FRAME.size * _scale)*0.5
	var t := elapsed
	var opacity := 1.0-smoothstep(11.55,LENGTH,t)
	modulate.a = opacity
	draw_rect(Rect2(Vector2.ZERO,size), DARK)
	draw_set_transform(_origin,0,_scale)
	if t < 9.54:
		draw_texture_rect(River,FRAME,false)
		_water(t)
		_scene(t)
		_weather(t)
		draw_rect(Rect2(0,0,1920,58),DARK)
		draw_rect(Rect2(0,943,1920,137),DARK)
		_caption("雁 回 渡    ·    三 更",0.12,2.85,40,155)
		_caption("手给我！脚抵住船帮，我拉你上来！",2.43,5.35)
		_caption("别怕。我不松手。",5.43,8.31)
		draw_rect(FRAME,Color(DARK,1.0-smoothstep(0.0,0.55,t)))
	else:
		# 闷响后留一息空白，让认错人的第一句话落在镇上。
		_caption("青溪镇    ·    翌日清晨",10.03,12.26,44,548)
	draw_string(_song, Vector2(1487,1047), "C   继续" if paused else "C   暂停",HORIZONTAL_ALIGNMENT_CENTER,170,25,Color("#bab5a6"))
	draw_string(_song, Vector2(1685,1047), "F   跳过",HORIZONTAL_ALIGNMENT_CENTER,170,25,Color("#ece1c3"))


func _caption(line: String, start_time: float, end_time: float, points: int = 38, baseline: int = 997) -> void:
	if elapsed < start_time or elapsed > end_time:
		return
	var a := smoothstep(start_time,start_time+0.23,elapsed)*(1.0-smoothstep(end_time-0.22,end_time,elapsed))
	var font := _song if baseline == 997 else _hand
	var p := Vector2(340,baseline)
	draw_string_outline(font,p,line,HORIZONTAL_ALIGNMENT_CENTER,1240,points,6,Color(DARK,a*0.76))
	draw_string(font,p,line,HORIZONTAL_ALIGNMENT_CENTER,1240,points,Color("#ffebc5",a))


func _water(t: float) -> void:
	for i: int in 58:
		var a := fmod(t*1.17+i*0.381,1.0)
		var p := Vector2(fmod(131.0*i+33,1910.0),560+fmod(47.3*i,405.0))
		var w := (9.0+a*29.0)*(p.y-390.0)/540.0
		var r := PackedVector2Array([p+Vector2(-w,0),p+Vector2(0,0.13*w),p+Vector2(w,0)])
		draw_polyline(r,Color(0.62,0.86,0.94,0.4*sin(a*PI)),1.8)


func _weather(t: float) -> void:
	for i: int in _rain.size()/2:
		var p := Vector2(fposmod(i*197.6-t*92,2020.0),fmod(i*51.9+t*(810+i%4*82),1120.0))
		_rain[i*2] = p
		_rain[i*2+1] = p+Vector2(-3,16+i%5*4)
	draw_multiline(_rain,Color("#b9e4ff43"),1.6)


func _scene(t: float) -> void:
	var surge := smoothstep(0.0,4.65,t)
	var lift := smoothstep(4.85,6.68,t)
	var boat := Vector2(500+314*surge+10*t,747+sin(t*2.3)*4.5+sin(lift*PI)*9).round()
	var lamp := boat + Hull.LAMP
	for j: int in 12:
		var point := Vector2(lamp.x + sin(3*t+j)*12,boat.y+19+9*j)
		draw_line(point-Vector2(18+j,0),point+Vector2(18+j,0),Color(1.0,0.64,0.29,(12-j)*0.024),3)
	Hull.draw_boat(self,boat,t)
	var walk := smoothstep(2.26,4.08,t)
	var bend := smoothstep(3.65,4.78,t)*(1.0-smoothstep(5.12,6.62,t))
	var tuck := smoothstep(5.66,6.78,t)
	var foot := boat+Hull.AJIU_FOOT+Vector2(218*walk-204*lift,-7*(walk-lift))
	var moving := (walk > 0 and walk < 1) or (lift > 0 and lift < 1)
	var pose := int(t*9)%6 if moving else 2
	# 脚、腰各有支点。先蹲到船头再探身，手掌的最大距离由肩位决定。
	var legs := 0.35*bend+0.10*tuck
	var lean := 1.22*bend+0.36*tuck
	var hip := foot+Vector2(0,-53).rotated(legs)
	var shoulder := hip+Vector2(2,-32).rotated(lean)
	var reach := smoothstep(3.65,4.83,t)
	var release := smoothstep(6.53,7.72,t)
	var contact := shoulder+Vector2(20+19*lift,60-14*lift)
	var idle := shoulder+Vector2(13+4*sin(9*t)*float(moving),42)
	var hand := idle.lerp(contact,reach*(1.0-release))
	var rise := smoothstep(2.07,4.83,t)
	var head := Vector2(1260,boat.y-12+5*sin(t*6)).lerp(boat+Vector2(372,-15),rise)
	var grasp := head+Vector2(-39,-12-40*rise)
	if t >= 4.83:
		grasp = contact
		head = grasp+Vector2(39-15*lift,52-30*lift)
		# 上船时先越过船舷，手放开后，落水者留在席下。
		head.y -= 18*sin(lift*PI)
	if t > 8.07:
		_ambush(boat,hip+Vector2(-6,-61).rotated(lean),t)
	_ajiu(foot,hip,pose,legs,lean,bend)
	if t >= 2.07:
		var splash := clampf((t-2.07)/0.86,0,1)
		for i: int in 17:
			var d := (i-8)*14.0
			var spray := Vector2(1220+d*splash,boat.y+10-(65+fmod(13.0*i,65))*sin(splash*PI))
			draw_line(spray,spray+Vector2(d*0.05,-7),Color(0.75,0.93,1,1.0-splash),4)
		_survivor(head,grasp,t,lift)
	# 前臂从青衫袖口伸出。手掌在湿席上方收回，不留一根悬空的手臂。
	var elbow := shoulder.lerp(hand,0.50)+Vector2(-12+8*bend,5)
	_sleeve(shoulder,elbow,hand,Color("#3a5445"),Color("#a2a587"))
	_fingers(hand,(hand-elbow).normalized(),reach*(1.0-release))
	if t > 4.83 and t < 6.55:
		var shine := sin(PI*(t-4.83)/1.72)
		var copper := hand + Vector2(9,3)
		draw_circle(copper,7,Color("#984924"))
		draw_circle(copper,4,Color("#ffe3a6"))
		draw_line(copper-Vector2(58*shine,0),copper+Vector2(58*shine,0),Color(1,0.86,0.49,shine),2)
		draw_line(copper-Vector2(0,32*shine),copper+Vector2(0,32*shine),Color(1,0.95,0.81,shine),2)
	if t > 6.67:
		var spread := smoothstep(6.67,7.78,t)
		Hull.cover(self,boat+Vector2(71*(1.0-spread),-44*sin(PI*spread)))


func _ajiu(foot: Vector2, hip: Vector2, pose: int, legs: float, lean: float, bend: float) -> void:
	# 图集中的阿九本来抱着伤臂。只取发带、头脸和腰带以下，衣襟在原像素网格内补齐。
	var tint := Color("#cadbe5")
	var frame := pose*128
	var y := 54-pose%3
	draw_set_transform(_origin+foot*_scale,legs,_scale*2.05)
	draw_texture_rect_region(_steps,Rect2(-64,y-76,128,80-y),Rect2(frame,y,128,80-y),tint)
	draw_set_transform(_origin,0,_scale)
	var support := hip+Vector2(-14,-30).rotated(lean)
	var palm := hip+Vector2(-16+22*bend,14)
	_sleeve(support,support.lerp(palm,0.51)+Vector2(-9,0),palm,Color("#253f36"),Color("#707e70"))
	_fingers(palm,Vector2.DOWN,0.0)
	draw_set_transform(_origin+hip*_scale,lean,_scale*2.05)
	Hull._panel(self,Vector2.ZERO,DARK,[-12,-14,-5,-21,5,-21,10,-13,9,1,13,7,-13,7,-10,-2])
	Hull._panel(self,Vector2.ZERO,Color("#304c3b"),[-11,-14,-4,-20,5,-18,8,-13,8,3,-10,5])
	Hull._panel(self,Vector2.ZERO,Color("#526044"),[-8,-15,-4,-19,2,-15,5,1,-8,3])
	Hull._strokes(self,Vector2.ZERO,Color("#b4b59a"),2,[-4,-19,2,-9,2,-9,6,-16,2,-9,-1,3])
	draw_rect(Rect2(-11,0,22,4),Color("#242627"))
	draw_rect(Rect2(-8,1,15,1),Color("#7c6442"))
	draw_rect(Rect2(0,0,4,3),Color("#a08757"))
	draw_texture_rect_region(_steps,Rect2(-23,-50,43,32),Rect2(frame+41,0,43,32),tint)
	draw_set_transform(_origin,0,_scale)


func _cloth(a: Vector2, b: Vector2, wide: float, narrow: float, tint: Color) -> void:
	var d := a.direction_to(b)
	if d == Vector2.ZERO:
		return
	var n := d.orthogonal()
	var edge := PackedVector2Array([a-n*wide,a+n*wide,b+n*narrow,b-n*narrow])
	draw_colored_polygon(edge,tint)
	draw_polyline(PackedVector2Array([edge[3],edge[0],edge[1],edge[2]]),Color(DARK,tint.a),2)
	draw_line(edge[0]+n*2,edge[3]+n*2,tint.lightened(0.23),2)
	draw_line(a+n*(wide-3),b+n*(narrow-2),tint.darkened(0.28),3)


func _sleeve(a: Vector2, elbow: Vector2, hand: Vector2, cloth: Color, cuff: Color) -> void:
	var d := elbow.direction_to(hand)
	var n := d.orthogonal()
	_cloth(a,elbow,7,10,cloth)
	_cloth(elbow-d*4,hand-d*3,7,5,cuff)
	for j in 2:
		var p := elbow+d*(4+5*j)
		draw_line(p-n*6,p+n*5+d*2,cuff.darkened(0.4),2)
	draw_line(hand-d*5-n*5,hand-d*5+n*5,cloth,3)


func _fingers(p: Vector2, d: Vector2, grip: float) -> void:
	# 掌缘、并拢的四指与内扣的拇指合成一个小剪影。
	var n := d.orthogonal()
	draw_line(p-3*d,p+6*d,Color("#573a2c"),12)
	draw_line(p-3*d,p+5*d,Color("#ce956b"),9)
	for i in 3:
		var start := p+d*4+n*(i*3-3)
		var end := start+d*(5-i-3*grip)-n*grip
		draw_line(start,end,Color("#efbc85"),2)
	draw_line(p-n*4-d,p-n*6+d*4,Color("#ffcb92"),3)


func _survivor(head: Vector2, hand: Vector2, t: float, lift: float) -> void:
	# 臂从近水一侧绕过脸，先画深色湿衣，再画头和近侧小臂，保留逆光的身份悬念。
	var wet := 1.0-smoothstep(0.0,0.18,lift)
	var emergence := smoothstep(2.07,2.42,t)
	var pos := head+Vector2(0,20*(1.0-emergence))
	var elbow := pos+Vector2(-38,11-7*lift)
	var robe := Color("#182d3a")
	if lift > 0.0:
		var span := smoothstep(0.0,0.63,lift)
		var end := pos+Vector2(30+83*span,4+24*sin(span*PI))
		_cloth(pos+Vector2(4,8),end,16,9,robe)
		draw_line(pos+Vector2(15,1),end-Vector2(5,1),Color("#3f555f"),3)
	var grip := hand.lerp(pos+Vector2(-28,10),smoothstep(6.55,7.07,t))
	_sleeve(pos+Vector2(10,12),elbow,grip,robe,Color("#3d565c"))
	Hull._panel(self,pos,DARK,[-18,-5,-13,-15,0,-19,13,-17,22,-10,23,4,17,12,4,18,-12,14,-19,4])
	Hull._panel(self,pos,Color("#253746"),[-15,-6,-6,-11,10,-4,13,8,2,15,-10,12,-18,4])
	Hull._panel(self,pos,Color("#806252"),[-16,-5,-12,-7,-8,4,-1,12,-12,9,-18,4])
	draw_circle(pos+Vector2(12,-16),8,DARK)
	Hull._strokes(self,pos,Color("#6d919c"),3,[-17,-6,-13,-14,-13,-14,1,-18,8,-22,15,-23,17,-12,22,-6])
	Hull._strokes(self,pos,Color("#324851"),3,[-9,-11,4,-3,4,-3,13,7,19,6,25,10])
	_fingers(grip,elbow.direction_to(grip),smoothstep(4.64,4.87,t))
	if wet > 0.0:
		var p := head+Vector2(0,15)
		draw_line(p-Vector2(60,0),p+Vector2(59,0),Color(Color("#a2c8d2"),wet),3)
		draw_line(p+Vector2(-21+13*sin(t*10),9),p+Vector2(79,9),Color(Color("#6196b9"),wet),3)


func _ambush(boat: Vector2, head: Vector2, t: float) -> void:
	# 篷口压着斗笠，矮身跨上甲板，收起手中短棍再朝阿九后脑转腕。
	var emerge := smoothstep(8.07,8.87,t)
	var wind := smoothstep(8.42,9.24,t)
	var swing := smoothstep(9.25,9.51,t)
	var alpha := smoothstep(8.07,8.61,t)
	var heel := boat+Vector2(-10+18*emerge,-61)
	var hunch := 8*(1.0-emerge)+6*sin(PI*emerge)+9*swing
	var shoulder := heel+Vector2(5,-76+hunch)
	var hat := shoulder+Vector2(4+10*swing,-27)
	draw_line(heel-Vector2(20,0),heel+Vector2(25,0),Color(DARK,alpha*0.6),8)
	draw_set_transform(_origin+heel*_scale,0,_scale*1.9)
	draw_texture_rect_region(Hd2dActor.SHEET,Rect2(-12,-20,26,20),Rect2(948,456,26,20),Color("#263b4d",alpha))
	draw_set_transform(_origin,0,_scale)
	Hull._panel(self,shoulder,Color(DARK,alpha),[-32,44,-26,8,-15,-5,11,-9,25,9,31,45,19,39,11,48,-2,43,-20,50])
	Hull._panel(self,shoulder,Color("#21303a",alpha),[-29,39,-23,8,-14,-2,10,-6,22,8,26,38,6,33,-12,43])
	for i in 8:
		var a := shoulder+Vector2(-17+i*5,1+i%3)
		draw_line(a,a+Vector2(-9+i*2,28+i*9%15),Color("#455150" if i%3 else "#192630",alpha),3)
	draw_line(shoulder-Vector2(0,1),hat+Vector2(1,6),Color(DARK,alpha),21)
	draw_set_transform(_origin+hat*_scale,0,_scale*1.9)
	draw_texture_rect_region(Hd2dActor.SHEET,Rect2(-21,-15,42,23),Rect2(939,408,42,23),Color("#34475a",alpha))
	draw_set_transform(_origin,0,_scale)
	draw_line(hat+Vector2(-33,5),hat+Vector2(-7,-17),Color("#75715c",alpha),2)
	draw_line(hat+Vector2(-7,-17),hat+Vector2(26,-6),Color("#566870",alpha),2)
	var finish := head-Vector2(8,3)
	var angle := lerpf(lerpf(-1.35,-2.10,wind),-0.63,swing)
	var axis := Vector2.RIGHT.rotated(angle)
	var wrist := (shoulder+Vector2(23,17-46*wind)).lerp(finish-axis*60,swing)
	var tip := wrist+axis*60
	_cloth(wrist-axis*16,tip,5,8,Color("#563528",alpha))
	for i in 3:
		var p := wrist+axis*(4+4*i)
		draw_line(p-axis.orthogonal()*5,p+axis.orthogonal()*5,Color("#947047",alpha),2)
	_sleeve(shoulder,shoulder+Vector2(10,-3+24*(1.0-wind+swing)),wrist,
			Color("#283640",alpha),Color("#354849",alpha))
	draw_line(wrist-axis*6,wrist+axis*4,Color("#946647",alpha),12)
	draw_line(wrist-axis*4,wrist+axis*4,Color("#c49267",alpha),4)
