extends Node3D
## 镇口、陶记、驿站共用同一条街。短动作先演再出字，读到下一句才开始下一拍。
## 过场不建新世界。可存档的结果由 GameState 维护，瞬时位置、手中物和受击只存在此节点。
const Ink := preload("res://ui/ink.gd")
const KNOCK := preload("res://audio/block.wav")
const SLASH := preload("res://audio/swing.wav")
const SHATTER := preload("res://audio/break.wav")
const HAND := Vector3(0,0.98,0.08)
const WAIT := Vector3(-11.2,0,0.4)
const WINDOW := Vector3(-3.12,0,-1.33)
const BOWL := Vector3(-1.65,1.04,-2.15)
const Papers := preload("res://world/town_papers.gd")
const RUBBING_DESK := Vector3(-1.65,0.789,-2.15)
const CUP_HANDS := 43 # 低头合掌。GIVE 的手上已画着一封红印白帖。
const WAIST := Vector3(0,0.83,0)
var running := false
var _scene := ""
var _town: Node3D
var _cast: Dictionary
var _props: Dictionary
var _hero: Hd2dActor
var _boy: Hd2dActor
var _tao: Hd2dActor
var _chen: Hd2dActor
var _lu: Hd2dActor
var _vendor: Hd2dActor
var hook := Hd2dActor.new()
var _speaker: Hd2dActor
var _left_gate := false
var _returning := false
var _papers := Sprite3D.new()
var _jade := Sprite3D.new()
var _china: Array[Sprite3D] = []
var _sash := Sprite3D.new()
var _litter := Node3D.new()
var _bearers: Array[Hd2dActor] = []
# 第 16 帧的金锁匣和双手在同一层。跑动时跟踪整张持匣图，不再另挂背匣。
var _case: Sprite3D
var _trail := Node3D.new()
var _shard := Node3D.new()
var _dust := Node3D.new()
var _umbrella := Node3D.new()
var _fold: Tween
var _surprise: Hd2dActor
var _startle_left := 0.0
var _cut: Tween
var _after: Callable
var _home: Vector3


func setup(town: Node3D) -> void:
	_town = town
	_cast = town._actors
	_props = town._props
	_build_counter()
	_hero = town.player_actor
	_boy = _cast.npc_ajiu
	_tao = _cast.npc_tao
	_chen = _cast.npc_chen
	_lu = _cast.ally_lu
	_vendor = _cast.clue_umbrella
	# 固定摊架留在原地。伞贩合拢的是手上的伞。
	_vendor.add_child(_umbrella)
	_props.umbrella_canopy = _umbrella
	_umbrella.position = Vector3(-0.41,1.94,-0.31)
	var props := preload("res://world/town_props.gd").new()
	props.attach(_umbrella,"umbrella")
	hook.setup("enemy_hook","")
	hook.name_label.hide()
	add_child(hook)
	hook.hide()
	for prop: Node3D in [_papers,_trail,_shard,_dust,_jade,_litter]:
		add_child(prop)
		prop.hide()
	_jade.texture = PixelSpriteFactory.get_prop_texture("half_jade")
	_jade.pixel_size = 0.039
	_jade.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_jade.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_jade.no_depth_test = true
	_make_hand_props()
	for side: int in [-1,1]:
		_piece(_litter,Vector3(0,0.69,side*0.22),Vector3(2.75,0.07,0.07),Color("#d0a662"))
		var porter := Hd2dActor.new()
		porter.setup("npc_zhou","")
		porter.name_label.hide()
		porter.sprite.modulate = Color("#91b3bc") if side == -1 else Color("#cb9695")
		add_child(porter)
		porter.hide()
		_bearers.append(porter)
	_piece(_litter,Vector3(0,0.69,0),Vector3(1.88,0.12,0.48),Color("#a23923"))
	_case = _vendor.sprite
	_papers.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_papers.pixel_size = 0.020
	_papers.no_depth_test = true
	_papers.rotation.x = -0.56
	# 只替换原图集的拓印节点，守渡的白碗和碎瓷仍沿用各自的帧。
	var rubbing := _props.rubbing as Sprite3D
	rubbing.frame = 0
	rubbing.hframes = 1
	rubbing.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	rubbing.pixel_size = 0.021
	_rest_rubbing()
	for i in 7:
		_piece(_dust,Vector3.ZERO,Vector3.ONE*(0.036+0.018*(i%3)),Color("#524637"))
	# 同一双鞋的印子一深一浅。敲痕和步幅在对白出现前就能看见。
	_trail.position = Vector3(-3.28,0.042,1.53)
	props.attach(_trail,"tracks")
	_shard.position = _props.bowl_broken.position
	town._interactables.append({"node":_shard,"id":"bowl_shards","prompt":"拼一拼碎碗"})
	town._interactables.append({"node":_trail,"id":"wet_prints","prompt":"辨认湿脚印"})


func _make_hand_props() -> void:
	# 两片青花合拢，鸟颈跨过裂缝。布带用主角的靛蓝和铜扣，与白帖区别开。
	var glaze := _pixels([
		"..............####..", ".....#########wwww##", ".####wwwwwwwwwwbbww#",
		"#wwwwwwwwwwwwwbwwb##", "#wwwbbwwwwwwwwbwww#.", ".#wwwbbbbbbbbbwgw#..",
		".#ggwwbbbbbbwwwwg#..", "..#gwwwwbwwbwwwg#...", "...#gwwwbwwbwwg#....",
		"....#ggwbwwggg#.....", ".....#########......"])
	for i in 2:
		var chip := Sprite3D.new()
		chip.texture = glaze
		chip.region_enabled = true
		chip.region_rect = Rect2(10*i,0,10,11)
		add_child(chip)
		_china.append(chip)
	_boy.add_child(_sash)
	_sash.texture = _pixels([
		"....####............", "####bbgb#####.......", "#ggbboyobgggg#######",
		"#bbboyyyobbbbbbbbgg#", ".###bbobbb##########", "...#gb#bbb#.........",
		"..#gb#.#bb#.........", "..#b#..#bg#.........", "..##....#bb#........",
		"........###........."])
	for prop: Sprite3D in [_china[0],_china[1],_sash]:
		prop.pixel_size = 0.024
		prop.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		prop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		prop.no_depth_test = true
		prop.hide()


func _pixels(rows: Array[String]) -> Texture2D:
	var palette := {"#":Color("#211923"),"w":Color("#fff5dd"),"g":Color("#84b9ce"),
		"b":Color("#204378"),"o":Color("#ae6324"),"y":Color("#ffda68")}
	var art := Image.create_empty(rows[0].length(),rows.size(),false,Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] != ".":
				art.set_pixel(x,y,palette[rows[y][x]])
	return ImageTexture.create_from_image(art)


func _build_counter() -> void:
	# 外卖汤面的窄案。碗的像素底沿离桌面 0.29 个世界单位。
	var table := Node3D.new()
	add_child(table)
	table.position = Vector3(BOWL.x,0,BOWL.z)
	preload("res://world/town_props.gd").new().attach(table,"table")


func _piece(parent: Node3D, at: Vector3, span: Vector3, color: Color) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = span
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mesh.material = mat
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.position = at
	parent.add_child(part)


func refresh_trail() -> void:
	_trail.visible = GameState.quest_stage in ["inn_delivered","ambush_done"] and not GameState.flags.umbrella_clue
	_shard.visible = GameState.quest_stage == "inn_delivered" and not GameState.flags.bowl_clue


func enter() -> void:
	_boy.position = Vector3(-12.22,0,1.55)
	_boy.march([Vector3(-11.72,0,0.51), WAIT],0.31)
	_town._last_player = Vector3.INF


func _startle(actor: Hd2dActor) -> void:
	_surprise = actor
	_startle_left = 0.62


func framing(origin: Vector3, delta: float) -> Vector3:
	if _startle_left > 0:
		_startle_left -= delta
		if _startle_left <= 0:
			_surprise = null
			_town._names.queue_redraw()
	var aim := origin
	var current: Vector3 = _town.camera.position - Vector3(0,8.6,11.4)
	if _scene == "e02_inn_delivery":
		aim = Vector3(-0.92,0,0.56) if _speaker != _chen else Vector3(0.82,0,0.48)
	elif _scene == "station":
		aim = Vector3(6.54,0,0.84)
	else:
		return origin
	# 仅剧情横移。角色站位、镜头俯角和焦距始终不变。
	if _returning:
		aim = origin
	return current.lerp(aim,1.0-exp(-delta*5.3)).snapped(Vector3.ONE*0.0001)


func waiting_place() -> Vector3:
	return WINDOW if _left_gate else WAIT


func on_walk(at: Vector3) -> void:
	if GameState.quest_stage == "letter_received" and not _left_gate and at.x > -8.4:
		_left_gate = true
		_boy.march([Vector3(-8.3,0,-1.38),Vector3(-5.51,0,-2.06),WINDOW],0.65)
	# 不要求再对着伤者按交谈。从街南绕路或折返查线索也可以。
	elif GameState.quest_stage == "inn_delivered" and at.x > 4.25 and at.z < 1.35 and DataLoader.dialogues.has("e04_door"):
		_town._station_encounter()


func moving() -> bool:
	return _boy.marching() or (running and (_cut != null or _chen.marching() or _vendor.marching() or _lu.marching() or hook.marching() or _hero.marching() or _tao.marching()))


func draw_speaker(layer: Control, cam: Camera3D) -> void:
	if _surprise and _surprise.visible:
		var above := cam.unproject_position(_surprise.global_position+Vector3.UP*2.21).round()
		Ink.diamond(layer,above,26,Ink.CINNABAR,Ink.GOLD,2)
		Ink.write(layer,above+Vector2(-20,12),"!",34,Ink.SILK,40)
		return
	if not running or not _speaker or not _speaker.visible:
		return
	var p := cam.unproject_position(_speaker.global_position+Vector3.UP*2.04).round()
	if p.y < 32 or p.y > layer.get_viewport_rect().size.y*0.69:
		return
	Ink.wash(layer,Rect2(p-Vector2(28,18),Vector2(56,31)),Color("#211916df"))
	for dx in [-11,0,11]:
		Ink.diamond(layer,p+Vector2(dx,-2),3.8,Ink.SILK,Ink.GOLD)


func begin(scene: String) -> void:
	_scene = scene
	_returning = false
	running = true
	_home = _hero.global_position
	if scene == "station":
		_lu.show()
		_lu.position = Vector3(9.9,0,-2.44)
		_boy.show()
		_boy.position = Vector3(2.05,0,-0.18)
		hook.show()
		hook.position = Vector3(10.8,0,-1.15)
		hook.set_stance(Hd2dActor.FRAMES.enemy_hook)


func _settle() -> void:
	if _cut:
		_cut.kill()
		_cut = null
	if _after.is_valid():
		_after.call()
		_after = Callable()
	_dust.hide()
	for chip in _china:
		chip.hide()
	if _hero.sprite.frame == CUP_HANDS and not _hero.marching():
		_hero.inn_gesture(false)


func _award() -> void:
	if GameState.quest_stage == "inn_delivered":
		GameState.submit_scene_event("e04_ambush_jade",{"response":"parry" if GameState.flags.umbrella_clue else "bind"})


func finish() -> void:
	_settle()
	if _scene == "station":
		_award()
	for a: Hd2dActor in [_hero,_boy,_tao,_chen,_lu,_vendor,hook]:
		a.finish_march()
		a._stop_dash()
	_hero.global_position = _home
	_hero.inn_gesture(false)
	_tao.inn_gesture(false)
	_tao.position = Vector3(0,0,-1.5)
	_vendor.position = Vector3(-5.8,0,-0.6)
	_vendor.set_stance(Hd2dActor.FRAMES.clue_umbrella)
	_boy.set_stance(Hd2dActor.FRAMES.npc_ajiu)
	_surprise = null
	_startle_left = 0.0
	if _fold:
		_fold.kill()
		_fold = null
	_umbrella.scale = Vector3.ONE
	_props.bowl_inverted.position = BOWL
	_props.bowl_inverted.rotation.z = 0.0
	_jade.hide()
	_litter.hide()
	for porter in _bearers:
		porter.finish_march()
		porter.hide()
	_boy.sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_boy.sprite.rotation = Vector3.ZERO
	_sash.hide()
	_props.bowl_chipped.position = BOWL
	_rest_rubbing()
	_papers.hide()
	hook.hide()
	_speaker = null
	_scene = ""
	running = false
	_town.refresh_from_state()
	_town._update_nearest_interactable()
	_town._names.queue_redraw()


func beat(key: String, index: int) -> float:
	_settle()
	_speaker = _cast.get(DataLoader.dialogues.get(key,{}).get("speaker_id",""))
	if DataLoader.dialogues.get(key,{}).get("speaker_id","") == "mc_shen":
		_speaker = _hero
	_town._last_player = Vector3.INF
	if key == "e02_warning" and index == 1 or key == "e04_escort" and index == 2:
		_returning = true
	if _scene == "station":
		return _attack(key,index)
	if _scene == "e02_inn_delivery":
		return _inn(key,index)
	if _scene == "e09_town_report":
		return _report(key,index)
	return _street(key,index)


func _rest_rubbing() -> void:
	var sheet := _props.rubbing as Sprite3D
	sheet.texture = Papers.texture(Papers.Kind.RUBBING)
	sheet.position = RUBBING_DESK
	sheet.rotation = Vector3(-PI*0.5,0.09,0)
	sheet.scale = Vector3.ONE
	sheet.no_depth_test = false


func _turn_rubbing(t: float) -> void:
	var sheet := _props.rubbing as Sprite3D
	var side := Papers.texture(Papers.Kind.REVERSE if t > 0.5 else Papers.Kind.RUBBING)
	if sheet.texture != side:
		sheet.texture = side
	sheet.scale.x = maxf(0.055,absf(cos(t*PI)))
	sheet.rotation = Vector3(lerpf(-0.59,-PI*0.5,t),0.09*t,0.08*(1.0-t))
	# 递到近处才压在手上，向后送回案面时从人物身后经过。
	sheet.no_depth_test = t <= 0.02


func _pass_paper(a: Vector3,b: Vector3, kind: Papers.Kind = Papers.Kind.NOTICE) -> void:
	_papers.texture = Papers.texture(kind)
	_papers.position = a+HAND
	_papers.rotation.z = -0.41
	_papers.show()
	_cut = create_tween()
	_cut.tween_property(_papers,"position",b+HAND,0.45).set_trans(Tween.TRANS_SINE)
	_cut.parallel().tween_property(_papers,"rotation:z",0.14,0.45)
	_after = _papers.hide


func _street(key: String,index: int) -> float:
	match key:
		"e01_letter_pickup":
			if index == 0:
				_startle(_boy)
				_boy.march([_hero.global_position+Vector3(-1.21,0,-0.94)],0.42)
				return 0.48
			_hero.face_partner(true)
			_pass_paper(_boy.position,_home+Vector3(-0.49,0,0))
			return 0.58
		"e01_observe":
			_hero.inn_gesture(true)
			_dust.show()
			_cut = create_tween().set_parallel()
			var start := _home+Vector3(-0.55,1.13,0.16)
			for i in _dust.get_child_count():
				var bit := _dust.get_child(i) as Node3D
				bit.position = start
				_cut.tween_property(bit,"position",_home+Vector3(-0.95+i*0.14,0.05,0.24),0.42+i*0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			return 0.38
		"e01_ask_hand":
			_hero.inn_gesture(false)
			if index == 1:
				_boy.lunge(Vector3.RIGHT,0.0,0.22,false)
		"e01_promise","e01_watch":
			_vendor.sprite.flip_h = true
			_hero.face_partner(false)
			_boy.march([WAIT],0.56)
			return 0.44
		"e03_shard":
			_hero.face_partner(false)
			_hero.sprite.frame = CUP_HANDS
			_cut = create_tween().set_parallel()
			for i: int in 2:
				var chip := _china[i]
				var side := 2*i-1
				chip.position = _shard.position+Vector3(0.21*side,0.08,0)
				chip.show()
				var palm := _home+Vector3(0.12*side,0.93,0.06)
				_cut.tween_property(chip,"position",palm,0.36).set_trans(Tween.TRANS_SINE)
			_tao.march([Vector3(-0.77,0,-1.37)],0.36)
			_cut.chain().tween_callback(BattleAudio.cue.bind(KNOCK,1.44,-20))
			return 0.41
		"e03_warn":
			_tao.march([Vector3(-0.2,0,-2.73)],0.46)
			_tao.sprite.flip_h = true
		"e03_umbrella_clue":
			_hero.face_partner(_trail.position.x < _home.x)
			_hero.sprite.frame = CUP_HANDS
		"e03_trace":
			_hero.face_partner(false)
			BattleAudio.cue(KNOCK,0.7,-17)
	return 0.0


func _run_with_case(path: Array[Vector3], pace: float) -> void:
	_vendor.set_stance(Hd2dActor.FRAMES.enemy_bearer)
	_case.flip_h = false
	_vendor.show()
	_vendor.march(path,pace)


func _inn(key: String,index: int) -> float:
	match key:
		"e02_inn_delivery":
			if index == 0:
				_hero.face_partner(_tao.position.x < _home.x)
				_pass_paper(_home,_tao.position+Vector3(-0.47,0,0))
				return 0.46
			_hero.inn_gesture(false)
			_tao.inn_gesture(true)
		"e02_fee":
			_tao.inn_gesture(false)
			_boy.march([Vector3(-2.74,0,-1.52)],0.72)
		"e02_debt":
			_boy.sprite.flip_h = false
			_tao.march([Vector3(0.48,0,-0.98)],0.33)
		"e02_jest":
			_vendor.sprite.flip_h = false
			_tao.march([Vector3(-0.89,0,-1.64)],0.57)
		"e02_signal":
			_hero.face_partner(true)
			_tao.finish_march()
			_tao.sprite.flip_h = true
			_tao.inn_gesture(true)
			var bowl := _props.bowl_inverted as Sprite3D
			bowl.show()
			bowl.position = _tao.position+Vector3(-0.38,1.14,0)
			bowl.rotation.z = PI
			_cut = create_tween()
			_cut.tween_property(bowl,"rotation:z",0.0,0.31)
			_cut.parallel().tween_property(bowl,"position",BOWL,0.33)
			_cut.tween_callback(BattleAudio.cue.bind(KNOCK,1.24,-11))
			_cut.tween_interval(0.22)
			_cut.tween_callback(_startle.bind(_vendor))
			_fold = create_tween()
			_fold.tween_interval(0.68)
			_fold.tween_property(_umbrella,"scale",Vector3(0.09,1.01,0.09),0.38).set_trans(Tween.TRANS_SINE)
			_after = func() -> void:
				bowl.position = BOWL
				bowl.rotation.z = 0.0
		"e02_fold":
			_tao.inn_gesture(false)
			_tao.march([Vector3(1.24,0,-1.25)],0.67)
			_umbrella.hide()
			_props.umbrella_scales.show()
			_run_with_case([Vector3(-3.1,0,1.8),Vector3(0.2,0,2.23),Vector3(3.5,0,1.47),Vector3(6.6,0,-0.1),Vector3(14.4,0,-1.1)],0.48)
			_chen.march([Vector3(2.9,0,-1.87),Vector3(-0.88,0,-1.61)],0.89)
			_boy.march([Vector3(-3.2,0,-0.6),Vector3(-1.92,0,0.51),Vector3(1.91,0,0.18)],0.94)
			_cut = create_tween()
			_cut.tween_interval(0.3)
			_cut.tween_callback(BattleAudio.cue.bind(KNOCK,0.73,-13))
			_cut.tween_interval(0.78)
			_cut.tween_callback(BattleAudio.cue.bind(KNOCK,0.68,-16))
			_cut.tween_interval(1.32)
			_cut.tween_callback(_vendor.hide)
			_after = _vendor.hide
			return 1.62
		"e02_warning":
			if index == 0:
				_chen.finish_march()
				_startle(_chen)
				_chen.lunge(Vector3.LEFT,0,0.18,false)
				_tao.recoil(Vector3(1.14,0,-1.37),0.18)
				_cut = create_tween()
				_cut.tween_interval(0.17)
				_cut.tween_property(_props.bowl_inverted,"position",_shard.position,0.19)
				_cut.parallel().tween_property(_props.bowl_inverted,"rotation:z",-2.15,0.18)
				_cut.tween_callback(_break_bowl)
				_cut.tween_callback(BattleAudio.cue.bind(SHATTER,1.31,-11))
				_after = _break_bowl
				return 0.75
			_hero.face_partner(false)
			_chen.march([Vector3(2.66,0,-1.79),Vector3(5.8,0,-2.18)],0.62)
			_boy.march([Vector3(4.13,0,0.1),Vector3(10.75,0,-1.2)],0.76)
			_tao.march([Vector3(0,0,-1.5)],0.54)
	return 0.0


func _break_bowl() -> void:
	_props.bowl_inverted.hide()
	_props.bowl_broken.show()


func _cross(to: Vector3, seconds: float) -> void:
	var from := _hero.global_position
	var steps := maxi(1,ceili(from.distance_to(to)/0.92))
	var points: Array[Vector3] = []
	for i in range(1,steps+1):
		points.append(from.lerp(to,float(i)/steps))
	_hero.march(points,seconds/steps)


func _bring_litter() -> void:
	for i in 2:
		var porter := _bearers[i]
		porter.position = Vector3(12.93+1.4*i,0,0.62)
		porter.show()
		porter.march([Vector3(6.21+2.45*i,0,0.6)],1.19)
	_boy.finish_march()
	_boy.sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_boy.sprite.global_basis = _town.camera.global_basis
	_litter.position = Vector3(7.43,0,0.6)
	_cut = create_tween()
	_cut.tween_interval(0.62)
	_cut.tween_property(_boy,"position",_litter.position,0.45)
	_cut.parallel().tween_property(_boy.sprite,"rotation:z",1.45,0.45)
	_cut.tween_callback(_litter.show)
	_after = func() -> void:
		_boy.position = _litter.position
		_boy.sprite.rotation.z = 1.45
		_litter.show()


func _carry_out() -> void:
	var exit := Vector3(15.33,0,-0.52)
	for i in 2:
		_bearers[i].march([exit+Vector3(2.45*i-1.22,0,0)],1.85)
	_cut = create_tween()
	_cut.tween_method(_move_litter.bind(_litter.position,exit),0.0,1.0,1.85)
	_cut.tween_callback(_boy.hide)
	_cut.tween_callback(_litter.hide)


func _move_litter(t: float, from: Vector3, to: Vector3) -> void:
	_litter.position = from.lerp(to,t-0.035*sin(TAU*t)) + Vector3.UP*absf(sin(PI*t*7))*0.045
	_boy.position = _litter.position


func _flee_east() -> void:
	# 绕到货车前，再折向城门。最后一段越过画面右沿。
	hook.march([Vector3(11.28,0,0.06),Vector3(13.84,0,0.18),
		Vector3(16.5,0,-0.63),Vector3(20.1,0,-1.44)],0.42)


func _clear_threat() -> void:
	hook.finish_march()
	hook.hide()


func _cover_boy() -> void:
	_cross(Vector3(6.72,0,0.16),0.44)
	_lu.march([Vector3(8.26,0,-0.91)],0.53)


func _tie_sash() -> void:
	_hero.face_partner(false)
	_hero.sprite.frame = CUP_HANDS
	_sash.global_position = _hero.global_position + HAND
	_sash.show()


func _attack(key: String,index: int) -> float:
	match key:
		"e04_door":
			# 红巾人抱着同一只金锁匣冲出驿门，钩手迎着陆铮截路。
			_vendor.position = Vector3(8.13,0,-2.92)
			_run_with_case([Vector3(9.69,0,-0.54),Vector3(12.31,0,0.55),
				Vector3(15.12,0,0.36),Vector3(18.84,0,-0.63)],0.53)
			_chen.march([Vector3(4.47,0,-1.59)],0.43)
			_lu.march([Vector3(7.49,0,-1.82)],0.63)
			hook.march([Vector3(9.09,0,-1.35)],0.53)
			_hero.face_partner(true)
			BattleAudio.cue(KNOCK,0.69,-10)
			_cut = create_tween()
			_cut.tween_interval(0.47)
			_cut.tween_callback(_chen.set_stance.bind(Hd2dActor.INJURED))
			_cut.tween_interval(1.69)
			_cut.tween_callback(_vendor.hide)
			_after = func() -> void:
				_chen.set_stance(Hd2dActor.INJURED)
				_vendor.finish_march()
				_vendor.hide()
			return 0.74
		"e04_shout":
			_lu.sprite.flip_h = true
			_startle(_lu)
			_boy.march([Vector3(4.48,0,0.18),Vector3(6.44,0,0.12),Vector3(8.05,0,-0.86)],0.26)
			_hero.face_partner(false)
			return 0.33
		"e04_second":
			_boy.finish_march()
			_lu.recoil(Vector3(6.59,0,-2.14),0.03)
			hook.lunge(Vector3.LEFT,0,0.16,false)
			_boy.recoil(Vector3(7.55,0,0.14),0.16)
			BattleAudio.cue(SLASH,1.08,-9)
			_cut = create_tween()
			_cut.tween_interval(0.17)
			_cut.tween_callback(BattleAudio.cue.bind(preload("res://audio/hit.wav"),1.0,-10))
			return 0.54
		"e04_parry","e04_bind":
			var parry := key == "e04_parry"
			# 知道步法能磕中手腕。没看过脚印，也先架开钩子，等陆铮补位再回身救人。
			var at := Vector3(8.17,0,-1.16)
			_cross(at,clampf(_home.distance_to(at)/7.0,0.27,0.79))
			var contact := _hero.travel_left()+0.11
			_hero.lunge(Vector3.RIGHT,0,0.11,false)
			hook.recoil(Vector3(10.21 if parry else 9.74,0,-1.53),contact)
			BattleAudio.cue(SLASH,1.14,-12)
			_cut = create_tween()
			_cut.tween_interval(contact)
			_cut.tween_callback(BattleAudio.cue.bind(KNOCK,0.94,-9))
			_cut.tween_interval(0.16)
			_cut.tween_callback(_flee_east)
			if not parry:
				_cut.tween_interval(0.28)
				_cut.tween_callback(_cover_boy)
				_cut.tween_interval(1.06)
				_cut.tween_callback(_tie_sash)
				_cut.tween_property(_sash,"position",WAIST,0.28).set_trans(Tween.TRANS_SINE)
				_cut.tween_interval(0.09)
			else:
				_cut.tween_interval(1.71)
			_cut.tween_callback(_clear_threat)
			_after = func() -> void:
				_clear_threat()
				if not parry:
					_sash.position = WAIST
					_sash.show()
			return 0.35 if parry else contact+1.8
		"e04_wrist","e04_grin":
			if key == "e04_wrist":
				_lu.march([Vector3(8.26,0,-0.69)],0.56)
			_cross(Vector3(5.53,0,-1.32),0.79)
			return 0.47
		"e04_ambush_jade":
			if index == 0:
				_award()
				_hero.finish_march()
				_hero.face_partner(true)
				_hero.sprite.frame = CUP_HANDS
				_jade.position = _chen.position+HAND
				_jade.show()
				_cut = create_tween()
				_cut.tween_property(_jade,"position",_hero.global_position+Vector3(0,1.01,0),0.55)
				_after = _jade.hide
				_cut.tween_callback(BattleAudio.cue.bind(preload("res://audio/heal.wav"),1.32,-18))
				return 0.52
			if index == 2:
				_hero.lunge(Vector3.RIGHT,0.12,0.18,false)
				BattleAudio.cue(preload("res://audio/prologue/sheathe.wav"),1.0,-9)
				return 0.39
		"e04_escort":
			if index == 0:
				_cross(_home,0.49)
				_lu.sprite.flip_h = true
			if index == 1:
				_sash.hide()
				_lu.march([Vector3(8.85,0,-1.84)],0.44)
				_bring_litter()
			if index == 2:
				_lu.march([Vector3(7.69,0,-2.1)],0.53)
				_carry_out()
				return 0.64
	return 0.0


func _report(key: String,index: int) -> float:
	if key in ["e09_road_rescue", "e09_road_ledger"]:
		var companion := _boy if key == "e09_road_rescue" else _lu
		companion.finish_march()
		if index == 0:
			var side := -1.0 if companion == _boy else 1.0
			companion.march([_home+Vector3(side*1.62,0,-0.72)],0.38)
			_hero.face_partner(side < 0)
			# 白碗/拓印先放回案边，给掌柜递来的新帖留出位置。快进也要落位。
			var keepsake := (_props.bowl_chipped if companion == _boy else _props.rubbing) as Sprite3D
			var spot := BOWL if companion == _boy else RUBBING_DESK
			_cut = create_tween()
			_cut.tween_property(keepsake,"position",spot,0.36).set_trans(Tween.TRANS_SINE)
			if companion == _lu:
				_cut.parallel().tween_method(_turn_rubbing,0.0,1.0,0.36)
			_after = func() -> void:
				keepsake.position = spot
				if keepsake == _props.rubbing:
					_turn_rubbing(1.0)
			return 0.39
		companion.sprite.flip_h = companion.position.x > _tao.position.x
		_tao.inn_gesture(true)
		return 0.25
	if key == "e09_road_bill":
		_hero.face_partner(_tao.position.x < _home.x)
		_pass_paper(_tao.position,_home+Vector3(-0.68 if _hero.sprite.flip_h else 0.68,0.1,0),Papers.Kind.INVITATION)
		BattleAudio.cue(SLASH,1.44,-20)
		return 0.48
	if key == "e09_road_depart":
		_tao.inn_gesture(false)
		if index == 0:
			# _settle 已收掉飞行中的纸，接过后只画角色手里的那一张。
			_hero.inn_gesture(true)
			return 0.34
		_papers.hide()
		_hero.inn_gesture(false)
		_hero.face_partner(false)
		var saved := GameState.ferry_choice == "rescue"
		var actor := _boy if saved else _lu
		actor.march([Vector3(-1.4,0,-1.6) if saved else Vector3(2.4,0,-1.3)],0.52)
		return 0.54
	if key not in ["e09_report_rescue","e09_report_ledger"]:
		return 0.0
	var rescue := key == "e09_report_rescue"
	var witness := _boy if rescue else _lu
	var item := (_props.bowl_chipped if rescue else _props.rubbing) as Sprite3D
	if index == 0:
		# 交差先写入状态，常驻人物要等 finish 才刷新。让伤者从苏晚晴身前入镜。
		if rescue:
			witness.finish_march()
			witness.position = _home+Vector3(-2.89,0,0.5)
			witness.show()
		_hero.face_partner(rescue)
		witness.march([_home+Vector3(-1.45 if rescue else 1.45,0,-1.12)],0.72)
		return 0.62
	if index == 1:
		if not rescue:
			_turn_rubbing(0.0)
		item.position = witness.position + HAND
		item.show()
		_cut = create_tween()
		_cut.tween_property(item,"position",_home+Vector3(-0.67 if rescue else 0.67,0.86,0),0.51)
		if rescue:
			_cut.tween_callback(BattleAudio.cue.bind(KNOCK,1.22,-9))
			_cut.tween_interval(0.46)
			_cut.tween_callback(BattleAudio.cue.bind(KNOCK,1.35,-19))
		return 1.18 if rescue else 0.68
	_hero.face_partner(rescue)
	return 0.0
