extends RefCounted
## 雁回渡近景。以秒取样，可倒放、跳帧。所有骨架都用画内坐标，保留上层镜头变换。
const DECK := 510.0
const HINGE := Vector2(816, DECK)
const HEAD := Vector2(596, 116)
const WATER := 747.0
const DROP := Vector2(1250, WATER)
const SEVER := 4.25
const BREAK := 4.65
const SPLASH := 6.40
const DARK := Color("#050e1a")
const EDGE := Color("#9fcbd8")
const BLUE := Color("#233f5c")
const STRAW := Color("#555039")
const WOOD := Color("#47393a")


# 剪影入水时逐个裁掉水线以下的面和笔触，保留远岸倒影。
class Ink:
	var canvas: Control
	var sinking := false

	func fill(points: PackedVector2Array, color: Color) -> void:
		if sinking:
			var above := PackedVector2Array()
			var last := points[-1]
			var cuts := 0
			var top := WATER
			for p: Vector2 in points:
				if (last.y < WATER) != (p.y < WATER):
					above.append(last.lerp(p, (WATER - last.y) / (p.y - last.y)))
					cuts += 1
				if p.y < WATER:
					above.append(p)
					top = minf(top, p.y)
				last = p
			if above.size() < 3 or top > WATER-0.08:
				return
			# 燕尾、发带会和水线相交四次。分片再裁，避免在水线上把两角错误连起来。
			if cuts > 2:
				var ids := Geometry2D.triangulate_polygon(points)
				for j: int in range(0, ids.size(), 3):
					fill(PackedVector2Array([points[ids[j]], points[ids[j+1]], points[ids[j+2]]]), color)
				return
			points = above
		canvas.draw_colored_polygon(points, color)

	func line(a: Vector2, b: Vector2, color: Color, width: float) -> void:
		if sinking:
			if a.y >= WATER and b.y >= WATER:
				return
			if a.y >= WATER:
				a = a.lerp(b, (WATER - a.y) / (b.y - a.y))
			elif b.y >= WATER:
				b = b.lerp(a, (WATER - b.y) / (a.y - b.y))
		canvas.draw_line(a, b, color, width, true)

	func _points(pose: Transform2D, xy: Array) -> PackedVector2Array:
		var result := PackedVector2Array()
		result.resize(xy.size() >> 1)
		for i: int in result.size():
			result[i] = pose * Vector2(xy[2 * i], xy[2 * i + 1])
		return result

	func panel(pose: Transform2D, color: Color, xy: Array) -> void:
		fill(_points(pose, xy), color)

	func stroke(pose: Transform2D, color: Color, width: float, xy: Array) -> void:
		var pts := _points(pose, xy)
		if sinking:
			for i: int in range(1, pts.size()):
				line(pts[i - 1], pts[i], color, width)
		else:
			canvas.draw_polyline(pts, color, width, true)

	func marks(pose: Transform2D, color: Color, width: float, xy: Array) -> void:
		var pts := _points(pose, xy)
		if sinking:
			for i: int in range(0, pts.size(), 2):
				line(pts[i], pts[i + 1], color, width)
		else:
			canvas.draw_multiline(pts, color, width)


static func draw(c: Control, t: float) -> void:
	var ink := Ink.new()
	ink.canvas = c
	var plank := Transform2D(_tilt(t), HINGE)
	_pier(ink, t)
	_plank(ink, plank, t)
	_tackle(ink, plank, t)
	if t < 7.12:
		_runner(ink, t, plank)
	if t > 0.49:
		_hunter(ink, t)
	if t >= SPLASH:
		_water(ink, t - SPLASH)


static func _tilt(t: float) -> float:
	# 前两脚吃力，吊索回弹。斩断后榫头先勉强兜住，断裂后只靠下方铁箍吊着。
	var bounce := 0.0
	for beat: float in [2.56, 2.90]:
		var x := maxf(t - beat, 0.0)
		bounce += 0.019 * sin(18.0 * x) * exp(-5.0 * x)
	var break_time := maxf(t - BREAK, 0.0)
	var hang := 0.59 * smoothstep(5.24, 5.63, t)
	var rebound := 0.10 * sin(12.0 * maxf(t - 5.63, 0.0)) * exp(-3.2 * maxf(t - 5.63, 0.0))
	return bounce + 0.045 * smoothstep(SEVER, BREAK, t) + 0.088 * smoothstep(0.0, 0.65, break_time) + hang + rebound


static func _pier(ink: Ink, t: float) -> void:
	var c := ink.canvas
	# 湿柱下到河面，横撑和反光都在前梁之后。
	for x: int in [83, 392, 724]:
		var post := Transform2D(0, Vector2(x, DECK))
		ink.panel(post, DARK, [-23,8, 23,4, 17,245, -17,245])
		ink.panel(post, Color("#162433"), [-18,41, 5,49, 1,224, -12,235])
		ink.panel(post, DARK, [-9,135, 112,17, 142,20, -5,165, -142,18, -113,21])
		ink.marks(post, Color("#465366"), 3, [-20,65,-16,155, -10,169,-12,226, 14,193,12,224, -112,31,-37,109, 23,103,84,42])
		ink.marks(post, Color("#182230"), 8, [-28,63,26,68, -29,75,26,78, -22,192,22,195])
		ink.marks(post, Color("#726453"), 3, [-28,61,26,66, -29,73,26,76])
		var dx := 9.0 * sin(t * 2.3 + x)
		ink.marks(post, Color("#729ab4"), 2, [-59+dx,237,20,236, 22,236,54+dx,236, -25,245,40-dx,244])
	# 拔杆和吊灯。挑梁不穿过月轮。
	var base := Transform2D(0.0, Vector2.ZERO)
	ink.panel(base, DARK, [477,512, 507,94, 533,96, 514,512])
	ink.panel(base, Color("#1c2a38"), [482,508, 510,112, 520,100, 500,512])
	ink.panel(base, DARK, [500,213, 572,117, 589,120, 501,244])
	ink.panel(base, DARK, [439,96, 612,98, 610,123, 432,120])
	ink.marks(base, Color("#738a94"), 3, [480,476,504,162, 439,96,502,97, 516,98,609,98, 529,178,563,133, 484,121,442,120])
	for i: int in 4:
		ink.line(Vector2(504, 104+i*8), Vector2(535, 108+i*8), Color("#7b6854"), 5)
	c.draw_circle(HEAD, 15, DARK)
	c.draw_circle(HEAD, 10, Color("#705841"))
	c.draw_circle(HEAD, 5, Color("#161d25"))
	var lamp := Vector2(452, 123) + Vector2(0, 117).rotated(0.12 + sin(t*3.1)*0.085)
	var flicker := 0.9 + 0.07*sin(t*12.0) + 0.03*sin(t*26.0)
	ink.line(Vector2(452, 119), lamp, DARK, 5)
	for r: int in 6:
		c.draw_circle(lamp, 48+r*17, Color(1.0,0.47,0.12,(0.092-r*0.014)*flicker))
	var light := Transform2D(0.04 + sin(t*3.1)*0.065, lamp)
	ink.panel(light, Color("#ae4a24"), [-22,-41, 22,-41, 34,-24, 35,23, 20,41, -20,41, -35,24, -35,-21])
	ink.panel(light, Color(1.0,0.69*flicker,0.26), [-12,-37, 11,-37, 25,-22, 25,21, 12,36, -14,36, -25,21, -25,-24])
	ink.stroke(light, Color("#ffdea0"), 12, [0,-21, 0,24])
	ink.marks(light, Color("#843f2b"), 3, [-34,-21,33,-21, -34,-6,34,-6, -35,15,34,15, -16,-36,-19,35, 15,-35,18,36])
	ink.marks(light, DARK, 9, [-24,-41,24,-41, -23,40,23,40])
	ink.stroke(light, Color("#b2482f"), 6, [0,44,-2,65,-8+sin(7*t)*6,84])
	# 水膜、板缝、钉眼。近边斜下三尺才见水。
	var board := Transform2D(0, Vector2(0, DECK))
	ink.panel(board, DARK, [-20,-10, 817,-10, 820,31, 801,45, -20,44])
	ink.panel(board, WOOD, [-10,12, 812,10, 809,26, -10,31])
	ink.panel(board, Color("#3b5368"), [-10,-8, 808,-8, 816,7, -10,9])
	ink.marks(board, Color("#8da9b6"), 3, [0,-10,490,-10, 541,-10,807,-10, 12,6,191,6, 458,5,615,5, 782,6,812,6])
	ink.panel(board, Color("#f5a8588f"), [401,-8, 484,-8, 571,9, 356,8])
	for i: int in 12:
		var strip := Transform2D(0, Vector2(67*i, DECK))
		ink.marks(strip, DARK, 3, [9,-9,1,9, 1,10,1,32, 54,18,59,18, 20,22,34,22])
		ink.marks(strip, Color("#a6b6b38e"), 2, [19,-5,56,-5, 36,3,51,3, 4,11,25,11])


static func _plank(ink: Ink, pose: Transform2D, t: float) -> void:
	ink.sinking = pose.get_rotation() > 0.6
	ink.panel(pose, DARK, [-13,-9, 349,-12, 354,15, 307,22, 7,26])
	ink.panel(pose, Color("#6c5243"), [8,5, 350,3, 348,14, 19,20])
	ink.panel(pose, Color("#526477"), [2,-8, 346,-10, 352,2, 7,6])
	ink.marks(pose, Color("#273343"), 3, [41,-8,37,6, 122,-9,119,4, 208,-9,207,3, 287,-9,287,3, 34,13,77,12, 193,10,227,10, 248,8,258,8])
	ink.marks(pose, Color("#e8b576"), 3, [23,4,116,3, 169,2,283,1, 293,0,345,-2])
	ink.marks(pose, EDGE, 2, [1,-9,159,-10, 211,-11,348,-12, 19,1,39,1, 224,-5,268,-5, 272,-5,296,-5])
	for i: int in 4:
		ink.stroke(pose, Color("#322d27"), 7, [312+7*i,-13,315+7*i,20])
		ink.stroke(pose, Color("#ae8963"), 3, [310+7*i,-12,313+7*i,14])
	ink.sinking = false
	ink.canvas.draw_circle(HINGE + Vector2(0, 7), 17, DARK)
	ink.canvas.draw_circle(HINGE + Vector2(0, 7), 10, Color("#88735c"))
	ink.canvas.draw_circle(HINGE + Vector2(0, 7), 5, Color("#293039"))
	if t >= BREAK:
		ink.panel(pose, Color("#bc8c5c"), [19,4, 39,-15, 33,3, 51,-6, 43,11])
		ink.stroke(pose, DARK, 4, [41,-9,30,4,39,10,30,19])
		var dt := t - BREAK
		for i: int in 11:
			var p := HINGE + Vector2(-116+i*25, -103-i*57%139)*dt + Vector2(0, 520*dt*dt)
			if p.y < WATER:
				var splinter := Vector2(3+i%3*5, 0).rotated(i + dt*11)
				ink.line(p, p+splinter, Color("#d49e69"), 2+i%3)


# 索自滑轮斜牵至跳板远端。刀口斩中后上下两股分别向受力方向抽走。
static func _tackle(ink: Ink, plank: Transform2D, t: float) -> void:
	var end := plank * Vector2(325,-5)
	var cut := HEAD.lerp(HINGE + Vector2(325,-5), 0.529)
	if t <= SEVER:
		_rope(ink, HEAD, end, Vector2.ZERO, false)
		return
	var dt := t - SEVER
	var recoil := smoothstep(0,0.19,dt)
	var swing := smoothstep(0.08,0.96,dt)
	var angle := (cut-HEAD).angle() - 0.18*recoil + 1.1*swing + 0.5*sin((dt-0.96)*4.4)*swing*exp(-0.6*dt)
	var upper := HEAD + Vector2(HEAD.distance_to(cut),0).rotated(angle)
	_rope(ink, HEAD, upper, Vector2(32*sin(5*dt),-43)*recoil*exp(-1.4*dt), true)
	var lower := cut.lerp(cut + Vector2(50,40),recoil) + Vector2(52*dt, 556*dt*dt)
	ink.sinking = true
	var tail := end + (lower-end).limit_length(cut.distance_to(HINGE+Vector2(325,-5)))
	_rope(ink, end, tail, Vector2(61*recoil, -48*recoil), true)
	ink.sinking = false
	if dt < 0.36:
		for i: int in 12:
			var fiber := Vector2(95+i%5*52,0).rotated(i*2.4)
			var p := cut + fiber*dt + Vector2(0,456*dt*dt)
			ink.line(p, p+fiber*0.05, Color(1,0.82,0.48,1-dt/0.36), 2.5)


static func _rope(ink: Ink, a: Vector2, b: Vector2, bow: Vector2, split: bool) -> void:
	var last := a
	var twists := PackedVector2Array()
	for i: int in 14:
		var u := float(i+1)/14.0
		var p := a.lerp(b,u) + bow*sin(PI*u)
		var d := last.direction_to(p)
		var n := d.orthogonal()
		ink.line(last-d, p+d, DARK, 14)
		ink.line(last-d, p+d, Color("#856348"), 9)
		ink.line(last+n*4, p+n*4, Color("#eed2a2"), 2.7)
		for j: int in 2:
			var twine := last.lerp(p, 0.2 + 0.5*j)
			if twine.y < WATER-7:
				twists.append(twine-n*5+d*3)
				twists.append(twine+n*4-d*3)
		last = p
	if not twists.is_empty():
		ink.canvas.draw_multiline(twists, Color("#473527"), 3)
	if split:
		for i: int in 5:
			ink.line(b, b + Vector2(5+i*3,0).rotated((b-a).angle() + 0.41*(i-2)), Color("#ddbb84"), 2)


# 一个单位是一只脚的一步。支撑期固定脚底，摆动期只让离地的那条腿前送。
static func _sole(step: float, leg: int, chase: bool) -> Vector2:
	var k := floorf((step - leg)*0.5)*2.0 + leg
	var u := clampf((step-k-0.64)/1.36, 0, 1)
	if k >= (6 if chase else 7):
		u = 0.0
	var stride := 120.0 if chase else 123.0
	var x := (-84.0 if chase else 116.0) + stride*(k+2*smoothstep(0,1,u))
	return Vector2(x, DECK-52.0*sin(PI*pow(u,0.71)))


static func _run_height(step: float) -> float:
	return 124.0 - 11.0*cos((step-0.27)*TAU)


static func _runner(ink: Ink, t: float, board: Transform2D) -> void:
	var step := minf((t-0.18)/0.34, 8)
	var stop := smoothstep(7.45,8,step)
	var glance := smoothstep(3.22,3.82,t)
	var slip := smoothstep(SEVER,5.24,t)
	var air := smoothstep(5.24,5.93,t)
	var reach := smoothstep(4.44,5.51,t)
	var sink := smoothstep(6.18,6.72,t)
	var heave := sin(PI*smoothstep(2.9,3.3,t))
	var height := _run_height(step) - 18*heave + 8*glance - 26*slip
	var feet: Array[Vector2] = [_sole(step,0,false), _sole(step,1,false)]
	var slide := pow(clampf((t-SEVER)/(5.24-SEVER), 0, 1), 2.0)
	var center := Vector2(116 + 123*step - 46 - 9*glance + 46*slide, DECK-height)
	# 起跳板上的支点和衣身同转。脱离的初速度延续到慢镜落水，不随跳板回摆。
	var pivot := board if t <= 5.24 else Transform2D(_tilt(5.24), HINGE)
	var hip := pivot * (center-HINGE)
	for i: int in 2:
		var foot: Vector2 = feet[i]
		if foot.x > HINGE.x:
			feet[i] = pivot*(foot-HINGE+Vector2((50 if i == 0 else 29)*slide,0))
	if t > 5.24:
		var u := (t-5.24)/(SPLASH-5.24)
		var progress := minf(u,1.0)
		var lift := Vector2(1219-hip.x, WATER-119-hip.y)
		var travel := Vector2(lift.x*progress, lift.y*progress*(0.11+0.89*progress))
		if t >= SPLASH:
			var wet := t - SPLASH
			travel += Vector2(58*wet, 304*wet+365*wet*wet)
			ink.sinking = true
		hip += travel
		var kick := sin(PI*progress)
		feet[0] = (feet[0]+travel).lerp(hip+Vector2(31+73*kick,118-98*kick), air)
		feet[1] = (feet[1]+travel).lerp(hip+Vector2(-54+30*kick,92-39*kick), air)
	var roll := 0.37 - 0.29*stop - 0.27*glance - 0.34*slip - 0.27*air + 0.65*sink
	var body := Transform2D(roll,hip)
	var shoulder := body*Vector2(3,-80)
	var stride := cos((step+0.05)*PI)
	var left := shoulder+Vector2(32+62*stride, 46-27*stride)
	left = left.lerp(shoulder+Vector2(84,-12),stop)
	left += Vector2(-29*glance,46*glance)
	left = left.lerp(shoulder+Vector2(-87,-41),reach)
	left += Vector2(32*air,-30*air+16*sink)
	var right := shoulder+Vector2(22-69*stride, 41+26*stride)
	right = right.lerp(body*Vector2(18,-22),smoothstep(1.65,2.38,t))
	right = right.lerp(shoulder + Vector2(86,-28+50*sink), smoothstep(5.19,5.75,t))
	var aft: Vector2 = feet[1]
	var fore: Vector2 = feet[0]
	var angle := pivot.get_rotation()
	_leg(ink, hip, aft, angle + maxf(DECK-aft.y,0)*0.014, false)
	_arm(ink, shoulder, left, false, false, reach)
	var toe := (angle - 0.61*air)*(1-smoothstep(6.02,6.37,t))
	_leg(ink, hip, fore, toe + maxf(DECK-fore.y,0)*0.014, true)
	_coat(ink, body, t, false, slip, air)
	_head(ink, body, t, false, glance * (1.0-smoothstep(5.02,5.56,t)), air)
	_arm(ink, shoulder, right, true, false, air)
	ink.sinking = false
	if step >= 0 and t < 3.11:
		_footfall(ink, step, fore if int(step)%2 == 0 else aft, t-2.9)


static func _hunter(ink: Ink, t: float) -> void:
	var step := minf((t-0.90)/0.36, 7)
	var brace := smoothstep(6.35,7.0,step)
	var wind := smoothstep(3.36,4.04,t)
	var swing := smoothstep(4.06,SEVER,t)
	var follow := smoothstep(SEVER,4.43,t)
	var settle := smoothstep(4.54,5.62,t)
	var look := smoothstep(5.5,6.64,t)
	var stride := cos((step+0.06)*PI)
	var hip := Vector2(-84 + step*120 - 45 - 20*brace - 33*wind + 32*swing + 8*follow - 12*settle, DECK-_run_height(step))
	hip.y += 14*brace - 11*wind + 22*swing + 7*follow - 24*settle + 2*sin(t*6)
	var roll := 0.33-0.15*brace-0.32*wind+0.63*swing+0.14*follow-0.42*settle+0.13*look
	var body := Transform2D(roll,hip)
	var shoulder := body*Vector2(3,-80)
	var fore := _sole(step,1,true)
	var aft := _sole(step,0,true)
	var off_hand := shoulder + Vector2(25-63*stride,39+30*stride)
	off_hand = off_hand.lerp(shoulder + Vector2(80,27),wind)
	off_hand = off_hand.lerp(shoulder + Vector2(-79,53),swing)
	off_hand += Vector2(74, 30)*settle
	var wrist := shoulder + Vector2(38+32*stride,54-9*stride)
	wrist = wrist.lerp(shoulder + Vector2(53,-73),wind)
	wrist = wrist.lerp(shoulder + Vector2(95,-20),swing)
	wrist += Vector2(-20,73)*follow + Vector2(-34,31)*settle
	var cut := HEAD.lerp(HINGE + Vector2(325,-5), 0.529)
	# 过索后刀锋继续下压，不能再朝断口回勾。
	var strike := maxf(0.01, wrist.angle_to_point(cut))
	var blade := lerpf(-3.34 + stride*0.15, -2.24, wind)
	blade = lerpf(blade, strike, swing)
	blade = lerpf(blade, 0.93, follow)
	blade -= 0.51*settle
	_leg(ink,hip,aft,maxf(DECK-aft.y,0)*0.014,false)
	_arm(ink,shoulder,off_hand,false,true,wind*(1-swing))
	_leg(ink,hip,fore,maxf(DECK-fore.y,0)*0.014,true)
	_coat(ink,body,t,true,swing-settle,0.0)
	_cape(ink,body,t,1.0-brace+swing-settle)
	_head(ink,body,t,true,look,0.0)
	_blade(ink,wrist,blade,t)
	_arm(ink,shoulder,wrist,true,true,0)
	if step >= 0 and t < 3.62:
		_footfall(ink, step, fore if int(step)%2 == 1 else aft, t-3.42)


static func _footfall(ink: Ink, step: float, foot: Vector2, final_beat: float) -> void:
	var u := maxf(fposmod(step,1.0), final_beat/0.36)
	if u > 0.57:
		return
	for i: int in 5:
		var p := foot + Vector2((i*27-65)*u, -sin(u*PI/0.57)*(5+i%3*5))
		ink.line(p,p+Vector2(3,1),Color(0.72,0.91,1.0,0.78-1.3*u),2)


# 上下肢分别解二连杆。屈膝朝前、肘尖朝后，起落时腿长不随步幅拉伸。
static func _joint(root: Vector2, end: Vector2, length: float, forward: bool) -> Vector2:
	var radius := minf(root.distance_to(end)*0.5, length)
	var offset := sqrt(maxf(length*length-radius*radius,0.0))
	return (root+end)*0.5 + root.direction_to(end).orthogonal() * (offset if forward else -offset)


static func _part(a: Vector2, b: Vector2) -> Transform2D:
	return Transform2D(a.angle_to_point(b)-PI*0.5, a).scaled_local(Vector2(1, a.distance_to(b)/70.0))


static func _leg(ink: Ink, hip: Vector2, foot: Vector2, angle: float, near: bool) -> void:
	var sole := Transform2D(angle, foot)
	var ankle := sole*Vector2(0,-10)
	var knee := _joint(hip, ankle, 75.5, true)
	var thigh := _part(hip,knee)
	var calf := _part(knee,ankle)
	var cloth := Color("#182b3e") if near else Color("#0c1928")
	ink.panel(thigh, DARK, [-24,-4, 20,-6, 22,32, 18,56, 19,66, 9,80, -11,79, -21,42])
	ink.panel(thigh, cloth, [-18,4, 13,3, 18,48, 10,70, -7,70])
	ink.stroke(thigh,Color("#405369"),3,[-20,19,-15,46,-9,58])
	ink.panel(calf, DARK, [-16,-4, 13,-7, 12,27, 7,64, 11,72, -11,74, -15,38])
	ink.panel(calf,cloth,[-12,4, 8,0, 7,26, -2,57, -10,35])
	ink.marks(calf,Color("#566272"),3,[-12,18,12,14, -11,26,9,21, -10,34,8,29, -10,44,7,39])
	ink.stroke(calf,Color("#7298a5"),2,[-14,3,-15,27,-9,56])
	ink.panel(sole,DARK,[-11,-16, 7,-17, 17,-10, 30,-9, 32,-4, 28,1, -12,1])
	ink.stroke(sole,Color("#91a0a0"),2,[-10,-1,18,-1,29,-3])


static func _arm(ink: Ink, shoulder: Vector2, wrist: Vector2, near: bool, hunter: bool, open: float) -> void:
	var elbow := _joint(shoulder,wrist,53,false)
	var sleeve := _part(shoulder,elbow)
	var cuff := _part(elbow,wrist)
	var upper := Color("#343932") if hunter else BLUE
	var color := upper if near else upper.darkened(0.45)
	ink.panel(sleeve,DARK,[-14,-6, -7,-15, 10,-12, 18,6, 14,48, 19,68, -5,86, -23,77, -18,51])
	ink.panel(sleeve,color,[-10,-5, 6,-7, 14,12, 10,50, -8,72, -19,70, -12,58])
	ink.stroke(sleeve,Color("#7995a2"),2,[-10,-6,-15,20,-16,49])
	ink.stroke(sleeve,Color("#0d1b28"),4,[13,40,-6,55,12,50])
	ink.panel(cuff,DARK,[-13,-2, 13,-8, 17,11, 9,63, -9,67, -12,25])
	ink.panel(cuff,color.lightened(0.09),[-10,3, 9,-1, 6,55, -5,61])
	ink.marks(cuff,Color("#18202a"),4,[-12,10,12,6, -11,21,10,16, -8,48,8,42])
	ink.marks(cuff,Color("#b7a37c" if hunter else "#83a8b2"),2,[-12,3,11,1, -10,15,10,10, -9,57,7,52])
	var palm := Transform2D(elbow.angle_to_point(wrist), wrist)
	ink.panel(palm,DARK,[-10,-9, 4,-10, 11,-4, 10,6, -2,9, -10,5])
	ink.panel(palm,Color("#775440"),[-7,-5, 4,-7, 7,3, 0,6, -7,4])
	ink.stroke(palm,Color("#da9961"),2,[-7,-7, 0,-9, 5,-7])
	if open > 0.04:
		for i: int in 4:
			var start := palm*Vector2(3,i*3-5)
			ink.line(start,start+palm.basis_xform(Vector2((12-i)*open,(i-2)*3*open)),Color("#bd8c66"),2.6)


static func _coat(ink: Ink, body: Transform2D, t: float, hunter: bool, slip: float, air: float) -> void:
	var cloth := Color("#313432") if hunter else BLUE
	var accent := Color("#837554") if hunter else Color("#5280a1")
	var flutter := 8*sin(17.1*t) + 3*sin(31*t)
	var tail := 38.0 + 10.0*sin(t*6) - air*56
	# 后襟和腰带受风向左，失足时跟着重心滞后向上扬。
	ink.panel(body,DARK,[-19,-23, 9,-15, -7,39, -29,57, -26,43, -62,tail+16,
		-57,tail+5, -90,tail+flutter, -55,tail-17, -35,-10])
	ink.panel(body,cloth,[-18,-18, 5,-10, -16,26, -53,tail+6, -42,tail-6, -79,tail+flutter-2, -47,tail-16])
	ink.stroke(body,accent,3,[-25,-12,-48,tail-17,-81,tail+flutter-2])
	ink.panel(body,DARK,[-23,-9, -30,-43, -24,-79, -9,-94, 12,-96, 28,-80, 30,-60,
		19,-24, 41,35, 11,49, -8,9, -32,30])
	ink.panel(body,cloth,[-17,-14, -25,-52, -20,-81, 0,-88, 22,-80, 26,-57, 15,-20, 34,31, 16,41, -9,1, -24,18])
	ink.panel(body,cloth.darkened(0.38),[-23,-72, 4,-62, -10,-46, 6,-31, -18,-26])
	ink.stroke(body,accent,5,[-17,-86, 11,-49, 21,-75])
	ink.stroke(body,EDGE,2,[-26,-55,-22,-79,-12,-87])
	ink.stroke(body,accent,3,[19,-17,28,16,33,31,15,40])
	if not hunter:
		# 腰封内只露出几张名帖的折角，跌落时始终随身。
		ink.panel(body,Color("#b29161"),[0,-20, 19,-47, 34,-39, 21,-9])
		ink.panel(body,Color("#ebd29f"),[0,-18, 16,-44, 30,-39, 19,-11])
		ink.marks(body,Color("#a23e2b"),3,[11,-35,25,-30, 20,-32,14,-19])
	ink.panel(body,DARK,[-25,-27, 22,-22, 26,-8, -27,-12])
	ink.stroke(body,Color("#824432"),6,[-26,-21,21,-16])
	ink.stroke(body,Color("#bd9267"),2,[-22,-16,15,-12])
	ink.panel(body,Color("#69352b"),[-15,-23,-15,-12,-52,-9+slip*4,-97,2+flutter,-81,-7+flutter,-56,-17])
	ink.stroke(body,Color("#c8744c"),2,[-19,-21,-56,-15,-88,-1+flutter])


static func _head(ink: Ink, body: Transform2D, t: float, hunter: bool, glance: float, air: float) -> void:
	var neck := body * Vector2(5,-91)
	var angle := body.get_rotation()*0.53 + glance*0.28 + air*0.18
	var center := neck + Vector2(5,-19).rotated(angle)
	var head := Transform2D(angle,center)
	ink.line(neck+Vector2(-3,11),center,DARK,24)
	ink.stroke(body,Color("#536d76"),4,[-10,-93,-1,-89,13,-89])
	if not hunter:
		# 回头的三分之二拍用后脑过渡，保留身份悬念。
		var side := 1.0-2*smoothstep(0.34,0.67,glance)
		var knot := head*Vector2(-12*side,-20)
		var wave := sin(t*13.6)*8 + sin(t*22)*4
		var band := Transform2D(0,knot)
		ink.panel(band,Color("#255372"),[0,-3, -31,-5, -64,-16+wave, -96,-8+wave-air*34,
			-67,-8+wave, -40,4, -3,5])
		ink.stroke(band,Color("#78b7c7"),2,[0,-3, -31,-5, -64,-16+wave, -93,-8+wave-air*34])
		ink.stroke(band,Color("#456579"),4,[-6,1, -32,6, -66,12-wave-air*43])
		ink.panel(band,DARK,[-10,-7,-5,-13,6,-12,11,-3,6,7,-8,6])
		ink.stroke(band,EDGE,2,[-9,-7,-5,-11,3,-11])
		ink.stroke(band,Color("#b87c4a"),4,[-9,-2,8,3])
		if absf(side) > 0.42:
			var face := head.scaled_local(Vector2(side,1))
			ink.panel(face,DARK,[4,-15,19,-9,20,-2,24,4,19,6,16,17,6,18,-6,10])
			ink.stroke(face,Color("#b48058"),2,[20,-2,23,4,19,5])
	ink.panel(head,DARK,[-20,-6, -15,-20, -4,-25, 11,-23, 19,-15, 18,3, 12,13, 3,18, -13,14, -20,19, -17,6])
	ink.panel(head,Color("#132435"),[-17,-7,-12,-18,0,-21,12,-17,3,-14,-11,-3,-12,8])
	ink.stroke(head,Color("#81a6b3"),2.5,[-19,-5,-14,-19,-4,-24,7,-23])
	if hunter:
		ink.panel(head,DARK,[-56,-4, -11,-36, 4,-39, 55,-9, 59,-2, 8,2, -43,2])
		ink.panel(head,STRAW,[-48,-7, -9,-34, 2,-35, 48,-10, 12,-7])
		ink.panel(head,Color("#37362d"),[-37,-11,-5,-34,2,-34,20,-10])
		ink.marks(head,Color("#90805a"),2,[-33,-10,-8,-30, -23,-10,-7,-29, -2,-8,-4,-30, 12,-11,0,-31, 32,-11,3,-32])
		ink.stroke(head,Color("#cbc6a2"),3,[-54,-6,-10,-36,2,-38,15,-31])
		ink.stroke(head,Color("#938e74"),3,[-48,-5,7,-6,54,-8])
		ink.stroke(head,Color("#584b37"),2,[-28,-1, -8,21, 20,2])


static func _cape(ink: Ink, body: Transform2D, t: float, speed: float) -> void:
	# 蓑衣分长短两层。草梗起点绑死在肩，末端随步伐前后错开。
	var spread := 22*speed + 4*sin(11*t)
	ink.panel(body,DARK,[10,-93, -18,-93, -48,-71, -85-spread,4, -61-spread,1,
		-64-spread,12, -29,7, -30,18, 18,3, 24,-62])
	for layer: int in 2:
		var reeds := PackedVector2Array()
		var edges := PackedVector2Array()
		for i: int in 22:
			var u := i / 21.0
			var root := Vector2(-31+51*u,-85+17*absf(u-0.5))
			var tip := Vector2(lerpf(-77-spread,19,u),1+i*11%15+4*sin(t*11+i))
			if layer == 1:
				tip = tip.lerp(root,0.36)
			reeds.append(body*root)
			reeds.append(body*tip)
			if i%3 != 1:
				edges.append(body*root.lerp(tip, 0.20+0.11*(i%4)))
				edges.append(body*tip)
		ink.canvas.draw_multiline(reeds, STRAW if layer else Color("#343631"), 7.0)
		ink.canvas.draw_multiline(edges, Color("#9c936a") if layer else Color("#72694d"), 2.1)
	ink.stroke(body,Color("#b9ba97"),3,[-46,-62,-28,-86,-8,-96,11,-92])


static func _blade(ink: Ink, hand: Vector2, angle: float, t: float) -> void:
	var sword := Transform2D(angle,hand)
	var glint := 1.0 - smoothstep(0.02,0.17,absf(t-SEVER))
	if glint > 0:
		for i: int in 12:
			var a := angle - i*0.078
			var wide := 22.0-i*1.7
			var pivot := hand + Vector2.UP*10.0
			var p := pivot + Vector2(151,0).rotated(a)
			var q := pivot + Vector2(151,0).rotated(a-0.079)
			ink.fill(PackedVector2Array([p, q, q-q.direction_to(pivot)*wide, p-p.direction_to(pivot)*wide]), Color(0.70,0.93,1.0,0.47*glint*(1.0-i/12.0)))
	ink.panel(sword,DARK,[-28,-6,26,-6,26,6,-28,6])
	ink.marks(sword,Color("#ae7847"),5,[-26,-6,-26,6,16,-16,16,15])
	ink.panel(sword,DARK,[19,-8,114,-10,157,-20,149,-6,132,3,91,7,19,7])
	ink.panel(sword,Color("#688493"),[20,-5,100,-5,150,-16,136,-3,118,1,20,4])
	ink.stroke(sword,Color("#e0f8fa"),3,[21,4,94,3,130,0,145,-8,154,-18])
	ink.stroke(sword,Color("#bfdde6"),2,[21,-6,101,-7,133,-13])
	if glint > 0:
		ink.stroke(sword,Color(1,1,0.96,glint),5,[34,3,108,2,133,-1,153,-16])


static func _water(ink: Ink, dt: float) -> void:
	# 两次排水。先是脚尖，等肩背落下再荡出更宽的白浪。
	for wave: int in 2:
		var span := dt - wave*0.22
		if span < 0:
			continue
		var strength := (1-smoothstep(0.46,1.27,span))*smoothstep(0,0.08,span)
		var origin := DROP + Vector2(-24*wave,4*wave)
		var radius := 36.0 + 174*sqrt(span)
		for side: int in [-1,1]:
			for j: int in 3:
				var edge := origin + Vector2((radius-28*j)*side, j*8)
				ink.line(edge,edge+Vector2(44*side,-2),Color(0.68,0.91,1,0.63*strength),3-j*0.5)
			var u := clampf(span/0.69,0,1)
			if u >= 1.0 or u <= 0.0:
				continue
			var plume := Transform2D(0,origin).scaled_local(Vector2(side*(0.29+u),sin(u*PI)*(0.82+wave*0.38)))
			ink.panel(plume,Color(0.15,0.35,0.47,0.94),[-1,2, 0,-45, 31,-98, 36,-67, 82,-129, 74,-67, 151,-105, 125,-60, 184,-68, 142,-24, 206,-7, 124,6])
			ink.panel(plume,Color(0.44,0.71,0.81,0.91),[-1,0, 20,-45, 32,-24, 68,-79, 59,-29, 121,-70, 99,-31, 165,-54, 130,-14, 191,-3])
			ink.stroke(plume,Color("#d6f6fa"),3,[24,-66, 31,-98, 36,-67, 80,-125])
			ink.stroke(plume,EDGE,4,[91,-77, 151,-105, 125,-60])
			ink.stroke(plume,Color("#c5edf0"),3,[2,-12, 26,-30, 39,-10, 66,-23, 119,-7, 159,-10, 203,0])
		for i: int in 43:
			var age := span - 0.014*(i%9)
			if age <= 0:
				continue
			var velocity := Vector2((i*83)%484-242, -205-i*137%393)
			var p := origin + velocity*age + Vector2(0,635*age*age)
			if p.y < WATER:
				var delta := Vector2(velocity.x,velocity.y+1270*age)
				ink.line(p,p+delta*0.014,Color(0.74,0.95,1,0.90-0.64*age),1.8+i%4)
