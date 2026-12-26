extends Control
## 雁回渡，三更。标题按开始后在锁定的青溪镇上方演出，结束时不重建场景。
signal finished

const River := preload("res://world/night_ferry.png")
const Hull := preload("res://world/night_boat.gd")
const Fall := preload("res://world/fall_shot.gd")
const WRIT := preload("res://world/prologue/obituary.png")
const RIDGE := preload("res://world/prologue/road.png")
const CITY := preload("res://world/prologue/beacons.png")
const LIST := preload("res://world/prologue/roster.png")
const GRIP := preload("res://world/prologue/rescue.png")
const LENGTH := 64.0
const FRAME := Rect2(0,0,1920,1080)
const DARK := Color("#070e17")
const PIER := 38.6
const STEP := preload("res://audio/open39/step.wav")
const KNOCK := preload("res://audio/wudang32/judge.wav")
const CUES := [
	[5.04,STEP,-15.0],[5.67,STEP,-14.0],[6.22,STEP,-14.0],
	[17.20,STEP,-15.0],[17.82,STEP,-17.0],[18.41,STEP,-19.0],
	[19.13,preload("res://audio/team/paper_rail.wav"),-15.0],
	[22.9,preload("res://audio/team/paper_rail.wav"),-10.0],
	[29.35,KNOCK,-11.0],[29.87,KNOCK,-10.0],
	[32.45,preload("res://audio/prologue/oar_stroke.wav"),-9.0],
	[34.02,preload("res://audio/team/paper_rail.wav"),-9.5],
	[34.72,preload("res://audio/combat/blade_draw_a.wav"),-12.0],
	[PIER+4.25,preload("res://audio/open39/snap.wav"),-5.0],
	[PIER+4.65,preload("res://audio/open39/crack.wav"),-5.5],
	[PIER+6.40,preload("res://audio/prologue/river_splash.wav"),-6.0],
	[47.55,preload("res://audio/prologue/oar_stroke.wav"),-9.0],
	[50.6,preload("res://audio/prologue/copper_tap.wav"),-7.0],
	[55.78,preload("res://audio/prologue/oar_stroke.wav"),-13.0],
	[58.03,preload("res://audio/swing.wav"),-16.0],
	[58.29,preload("res://audio/block.wav"),-10.0],
	[59.94,preload("res://audio/team/paper_rail.wav"),-14.0]]
const TITLES := [
	[20, 0.32, 3.95, 45, 187],
	[21, 0.67, 4.1],
	[3, 4.6, 8.4, 36, 165],
	[4, 4.75, 6.0],
	[5, 6.3, 9.38],
	[6, 9.7, 12.3],
	[7, 12.65, 15.31],
	[8, 15.55, 19.05],
	[9, 19.25, 22.53],
	[18, 22.8, 26.4, 38, 174],
	[17, 22.8, 26.1],
	[19, 26.2, 28.5],
	[0, 28.6, 29.95],
	[1, 30.0, 31.6],
	[2, 31.7, 33.6],
	[10, 33.85, 38.5, 38, 174],
	[11, 33.9, 35.95],
	[12, 36.1, 38.48],
	[13, 46.55, 48.79],
	[14, 48.8, 51.52],
	[15, 51.72, 54.44],
	[16, 60.24, 63.22, 42, 175]]
var _score := AudioStreamPlayer.new()
var _titles: Array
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
	_score.stream = preload("res://audio/open39/river.ogg")
	add_child(_score)


func start() -> void:
	elapsed = 0.0
	paused = false
	_steps = Hd2dActor._gait(Hd2dActor.FRAMES.npc_ajiu)
	show()
	set_process(true)
	set_process_input(true)
	_titles = DataLoader.dialogues.get("prologue_river",{}).get("lines",[])
	modulate.a = 1.0
	BattleAudio.film(true)
	if DisplayServer.get_name() != "headless":
		_score.stream_paused = false
		_voice.stream_paused = false
		_score.volume_db = -80 if BattleAudio.muted() else 2.5
		_score.play()
		_voice.volume_db = -27
		_voice.play()
	queue_redraw()


func finish() -> void:
	if not visible:
		return
	hide()
	set_process(false)
	set_process_input(false)
	_voice.stop()
	_score.stop()
	_quiet()
	BattleAudio.film(false)
	finished.emit()


func _quiet() -> void:
	for id: int in _playing:
		BattleAudio.stop_cue(id)
	_playing.clear()


func _pause() -> void:
	paused = not paused
	_voice.stream_paused = paused
	_score.stream_paused = paused
	if paused:
		_quiet()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key: int = event.keycode if event.keycode else event.physical_keycode
		if key == KEY_M and event.pressed and not event.echo:
			_score.volume_db = -80.0 if BattleAudio.toggle_music() else 2.5
			get_viewport().set_input_as_handled()
			return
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
	if elapsed >= PIER and before < PIER+3.8:
		for i in 9:
			var step := PIER+0.18+i*0.34
			if before < step and elapsed >= step:
				_playing.append(BattleAudio.cue(STEP,1.04 if i%2 else 0.97,-10 if i>6 else -16))
			var pursuit := PIER+0.90+i*0.36
			if i < 8 and before < pursuit and elapsed >= pursuit:
				_playing.append(BattleAudio.cue(STEP,0.83,-15))
	_voice.volume_db = -27.0+9.5*smoothstep(28.0,38.0,elapsed)-38*smoothstep(57.5,58.44,elapsed)
	queue_redraw()


func _draw() -> void:
	_scale = Vector2.ONE * minf(size.x/1920.0,size.y/1080.0)
	_origin = (size - FRAME.size * _scale)*0.5
	var t := elapsed
	modulate.a = 1.0-smoothstep(63.28,LENGTH,t)
	draw_rect(Rect2(Vector2.ZERO,size), DARK)
	draw_set_transform(_origin,0,_scale)
	if t < 4.35:
		_plate(CITY,Color.WHITE)
		_flock(t)
		_sparks(t,Vector2(1474,562),true)
	elif t < 22.65:
		_plate(RIDGE,Color(0.79,0.78,0.84).lerp(Color(0.48,0.54,0.68),smoothstep(12,22,t)))
		_lantern(t)
		_leaves(t)
	elif t < 33.75:
		_paper(t-22.65,false)
	elif t < PIER:
		_plate(LIST,Color(1,0.91+0.055*sin(5*t),0.86))
		_sparks(t,Vector2(180,896),false)
		if t>37.76:
			draw_rect(FRAME,Color(DARK,smoothstep(37.76,38.58,t)))
	elif t < 46.6:
		draw_texture_rect(River,FRAME,false)
		_water(t)
		Fall.draw(self,t-PIER)
		_weather(t)
	elif t < 48.74:
		_plate(RIDGE,Color(0.28,0.40,0.56))
		_leaves(t)
		_weather(t)
	elif t < 50.6 or (t >= 53.62 and t<58.29):
		draw_texture_rect(River,FRAME,false)
		_water(t)
		# 合掌瞬间切近景，接回同一帧的腕、肩和船舷。
		var beat := 2.38+(t-48.74)*2.45/1.86 if t<50.6 else 4.83+(t-53.62)
		_scene(beat)
		_weather(t)
	elif t < 53.62:
		_plate(GRIP,Color.WHITE)
		_weather(t)
	elif t >= 59.75:
		_paper(t-59.75,true)
	for cut: float in [0.0,4.35,22.65,33.75,59.75]:
		if absf(t-cut)<0.5:
			draw_rect(FRAME,Color(DARK,1.0-smoothstep(0.0,0.5,absf(t-cut))))
	draw_rect(Rect2(0,0,1920,77),DARK)
	draw_rect(Rect2(0,934,1920,146),DARK)
	for item: Array in TITLES:
		if item[0] < _titles.size():
			_caption(_titles[item[0]],item[1],item[2],item[3] if item.size()>3 else 38,item[4] if item.size()>3 else 997)
	draw_string(_song,Vector2(1487,1047),"C   继续" if paused else "C   暂停",HORIZONTAL_ALIGNMENT_CENTER,170,24,Color("#bab5a6"))
	draw_string(_song,Vector2(1685,1047),"F   跳过",HORIZONTAL_ALIGNMENT_CENTER,170,24,Color("#ece1c3"))


func _plate(image: Texture2D,tint: Color) -> void:
	draw_texture_rect(image,FRAME,false,tint)


func _paper(t: float, morning: bool) -> void:
	var flicker := sin(7*t)*0.05+sin(13*t)*0.03
	var paper := Color.WHITE if morning else Color(0.89+flicker,0.60+flicker,0.35+flicker)
	_plate(WRIT,paper)
	var ink := Color("#2b2421")
	var columns := ["訃","沈清尘","昨夜三更" if morning else "三更","溺于雁回渡"]
	for i in 4:
		var pt := 117 if i==0 else (95 if i==1 else 64)
		var x := [1520,1325,1134,987][i] as int
		for j in columns[i].length():
			draw_string(_hand,Vector2(x,404+j*(pt+12)),columns[i][j],HORIZONTAL_ALIGNMENT_CENTER,132,pt,ink)
	# 两张私帖与陶记证物在同一笔断开，保留原纸的光色和纹理。
	var gap := Rect2(1403,603,12,20)
	var scale_uv := WRIT.get_size()/FRAME.size
	draw_texture_rect_region(WRIT,gap,Rect2(gap.position*scale_uv,gap.size*scale_uv),paper)
	draw_rect(Rect2(888,732,76,88),Color("#832c21ce"),false,5)
	draw_string(_hand,Vector2(892,787),"溪",HORIZONTAL_ALIGNMENT_CENTER,67,46,Color("#8e3326"))
	if morning:
		for i in 18:
			var f := fposmod(t*0.55+i*0.193,1.0)
			draw_circle(Vector2(668-240*f+sin(i*1.71)*54,505+182*f+cos(i*5.7)*45),1.4+i%3,Color(ink,0.52*(1-f)))
		return
	# 灶火从左下烧进纸，字在第二声梆子后仍完整可读。
	var burn := smoothstep(8.95,11.10,t)
	for layer in 3:
		var points := PackedVector2Array([Vector2(0,1080)])
		for i in 75:
			var x := 1920.0*i/74
			var h := 810+0.58*x-1120*burn+40*layer
			var tongue := 24*sin(x*0.037+t*7)+32*sin(t*11+x*0.016)+23*cos(i+t*14)
			points.append(Vector2(x,minf(1079,h+tongue)))
		points.append(Vector2(1920,1080))
		draw_colored_polygon(points,[Color("#f059179c"),Color("#ffb330de"),Color("#2b1410")][layer])
	_sparks(t,Vector2(261+490*burn,940-480*burn),true)


func _sparks(t: float,p: Vector2,hot: bool) -> void:
	for i in (58 if hot else 18):
		var a := fposmod(i*0.231+t*(0.24+i%5*0.044),1.0)
		var point := p+Vector2(i%9*54-150+sin(6*a+i)*45,-a*470)
		draw_line(point,point+Vector2(2,5+i%6),Color(1.0,0.66,0.21,sin(PI*a)*0.85),1+i%3)


func _leaves(t: float) -> void:
	for i in 30:
		var a := fposmod(t*(0.083+i%4*0.021)+i*0.293,1)
		var center := Vector2(1990-a*2100,98+fposmod(i*76.45,702)+a*184+sin(10*a+i)*55)
		var d := Vector2(6+i%6,sin(t*2.7+i)*8)
		var cross := d.orthogonal()*(0.24+0.18*cos(i+t*3))
		draw_colored_polygon(PackedVector2Array([center-d,center-cross,center+d,center+cross]),Color("#9c4926") if i%2 else Color("#d58a43"))


func _flock(t: float) -> void:
	for i in 9:
		var p := Vector2(150+96*t-i*45,401-18*t+sin(2.4*i)*60)
		var h := 12*sin(t*5.4+i*1.6)
		draw_polyline(PackedVector2Array([p+Vector2(-14,h),p,p+Vector2(13,h*0.89)]),Color("#16202a"),3,true)


# 清尘喊错了人。老汉提灯入画，止步、应声，走远后只剩树上的风。
func _lantern(t: float) -> void:
	var enter := smoothstep(4.35,6.68,t)
	var depart := smoothstep(16.75,19.53,t)
	var moving := 1.0-enter+depart
	var rhythm := (t-5.04)*5.05
	var lamp := Vector2(2520-880*enter+940*depart,563+moving*11*sin(rhythm*2))
	var sway := sin(rhythm)*moving*0.10+0.04*sin(t*2.5)
	lamp.x += sway*144
	for i in 9:
		draw_circle(lamp,264-i*22,Color(1,0.55,0.17,0.019+i*0.003))
	draw_set_transform(_origin+lamp*_scale,sway,_scale)
	draw_line(Vector2(-38,-74),Vector2(0,-161),Color("#20171b"),6)
	draw_line(Vector2(38,-74),Vector2(0,-161),Color("#20171b"),6)
	draw_line(Vector2(0,-161),Vector2(423,-321),Color("#281a13"),19)
	draw_line(Vector2(0,-167),Vector2(423,-327),Color("#774730"),4)
	for i in 12:
		var w := 62.0+14*sin((i+0.5)*PI/12)
		var y := i*12.0-72.0
		draw_rect(Rect2(-w,y,w*2,12.5),Color(1,0.61+0.27*sin(i*PI/12.0)+sin(t*6)*0.034,0.28))
		draw_line(Vector2(-w,y),Vector2(w,y),Color("#b451277a"),2)
	for end_y in [-85,72]:
		draw_rect(Rect2(-65,end_y,130,15),Color("#482216"))
	draw_line(Vector2(0,85),Vector2(-13+8*sin(t*3),145),Color("#9c3423"),11)
	draw_set_transform(_origin,0,_scale)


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
