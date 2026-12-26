extends Node3D
## 雁回渡固定机位。只排人物和道具，战术、存档及开战由场景主程处理。
const Boat := preload("res://world/ferry_boat.gd")
const PIN := Vector3(2.21, 0.88, 0.87)
const HAND := Vector3(0.36, -0.03, 0.09)
const CUP_HANDS := 43
const BANK := Vector3(1.76, 0.10, 0.74)
const PILOT := Vector3(0.18, 0, -1.44)
const BOARD_SECONDS := 0.86
const PUSH_SECONDS := 1.62

var camera: Camera3D
var _boat := Boat.new()
var _black: Boat
var _hero: Hd2dActor
var _su: Hd2dActor
var _lu: Hd2dActor
var _qin: Hd2dActor
var _ajiu: Hd2dActor
var _bow: Hd2dActor
var _oar: Node3D
var _arrow: Node3D
var _litter: Node3D
var _basin: Node3D
var _bob: Tween
static var _tub_tex: ImageTexture
static var _ripple_tex: ImageTexture
static var _foam: ImmediateMesh
var _seen := {}
var _cue: Tween
var _departure: Tween
var _done: Callable


func _ready() -> void:
	# 船首靠浅滩，后舱留给掌舵人。镜头沿河望向上游（-Z）。
	_boat.position = Vector3(3.14, 0.04, 0.12)
	_boat.rotation.y = -0.39
	add_child(_boat)
	_waterline(_boat)
	_hero = _person("mc_shen", GameState.player_name, Vector3(-4.1, 0, 1.4))
	_su = _person("ally_su", "苏晚晴", Vector3(-1.45, 0, -0.4))
	_ajiu = _person("npc_ajiu", "阿九（伤）", Vector3(-3.4, 0, -1.85))
	_lu = _person("ally_lu", "陆铮", Vector3(-2.3, 0, 3.35))
	_qin = _person("npc_qin", "船娘秦婆", Vector3(1.4, 0, -0.2))
	if not GameState.flags.get("q_spear_done", false):
		_lu.set_stance(Hd2dActor.SABER)


func _person(id: String, title: String, at: Vector3) -> Hd2dActor:
	var actor := Hd2dActor.new()
	actor.setup(id, title)
	actor.position = at
	actor.sprite.pixel_size = 0.025
	actor.name_label.position.y = 2.47
	actor.name_label.visible = id != "mc_shen" and not title.is_empty()
	actor.sprite.flip_h = id in ["ally_lu", "npc_qin"] or id.begins_with("enemy_")
	add_child(actor)
	return actor


func _piece(parent: Node3D, at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box.material = mat
	node.mesh = box
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	parent.add_child(node)
	return node


func _waterline(boat: Boat) -> void:
	# 两船共用一层断续的碎浪。沿船影外侧收窄到首尾，跟船转向，无逐帧重绘。
	if not _foam:
		_foam = ImmediateMesh.new()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		_foam.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
		for side: int in [-1,1]:
			for i in range(Boat.SECTIONS.size()-1):
				var a: Vector3 = Boat.SECTIONS[i]
				var b: Vector3 = Boat.SECTIONS[i+1]
				var edge := Vector3(0.12 + 0.08*side, 0.014, 0.065)
				var start := edge + Vector3(a.x*side,0,a.z)
				var end := edge + Vector3(b.x*side,0,b.z)
				var froth := Vector3(0.046*side,0,0)
				var p := start.lerp(end,0.03 if i%2 else 0.25)
				var q := start.lerp(end,0.82 if i%3 else 0.57)
				_foam.surface_set_color(Color("#a4dfd6") if (i+side)%3 != 0 else Color("#69b9b8"))
				for v: Vector3 in [p,q,p+froth,p+froth,q,q+froth*0.55]:
					_foam.surface_add_vertex(v)
		_foam.surface_end()
	var crest := MeshInstance3D.new()
	crest.mesh = _foam
	crest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	boat.add_child(crest)


func _begin() -> void:
	for actor: Hd2dActor in [_hero, _su, _ajiu, _qin, _lu]:
		actor.name_label.hide()
	_black = Boat.new()
	_black.position = Vector3(5.33, 0.04, -3.12)
	_black.scale = Vector3.ONE * 0.83
	add_child(_black)
	_waterline(_black)
	var hull := _black.get_child(0) as MeshInstance3D
	var lacquer := hull.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	lacquer.albedo_color = Color("#554963")
	hull.material_override = lacquer
	var bearer := _person("enemy_bearer", "", Vector3.ZERO)
	_bow = _person("enemy_crossbow", "", Vector3.ZERO)
	bearer.reparent(_black, false)
	_bow.reparent(_black, false)
	bearer.position = Vector3(0, 0.32, 1.32)
	_bow.position = Vector3(0, 0.35, -1.69)
	_bow.hide()
	# 朱缨短箭，箭尖是局部原点。递出的桨与箭分开，不能在跳句后把箭塞给主角。
	_arrow = Node3D.new()
	add_child(_arrow)
	_arrow.hide()
	_piece(_arrow, Vector3(0, 0, 0.71), Vector3(0.046, 0.046, 1.42), Color("#eac582"))
	_piece(_arrow, Vector3(0, 0, 1.27), Vector3(0.10, 0.13, 0.33), Color("#e63a24"))
	_oar = Node3D.new()
	add_child(_oar)
	_oar.hide()
	_oar.rotation.z = 0.68
	_piece(_oar, Vector3.ZERO, Vector3(0.065, 1.78, 0.065), Color("#eac185"))
	_piece(_oar, Vector3(0,-0.97,0), Vector3(0.20, 0.60, 0.084), Color("#a15d2e"))
	_piece(_oar, Vector3(0,-0.66,0), Vector3(0.14, 0.10, 0.10), Color("#cc3b24"))
	# 自由探索时玩家可能已走到秦婆身边。先留在当下站位，众人会合再走。
	_hero.face_partner(_qin.position.x < _hero.position.x)


func _walk(actor: Hd2dActor, target: Vector3, seconds: float) -> void:
	var steps := maxi(1, ceili(actor.global_position.distance_to(target) / 0.95))
	var path: Array[Vector3] = []
	for i in steps:
		path.append(actor.global_position.lerp(target, float(i + 1) / steps))
	actor.march(path, seconds / steps)


func _gather() -> void:
	_walk(_qin, Vector3(1.64, 0, -1.52), 0.36)
	_walk(_ajiu, BANK, 0.97)
	_walk(_su, Vector3(0.53, 0, 0.44), 0.50)
	_walk(_hero, Vector3(-1.29, 0, -1.34), 0.62)


static func _ensure_tub_textures() -> void:
	if _tub_tex != null and _ripple_tex != null:
		return
	# 木盆外壁像素贴图（48x24）：竖拼木板纹、两道深竹箍与底部浸水暗线。
	var wall := Image.create(48, 24, false, Image.FORMAT_RGBA8)
	var planks := [Color("#8c5630"), Color("#a4683b"), Color("#7c4a28"), Color("#995f35")]
	for y: int in range(24):
		var wet: float = smoothstep(13.0, 23.0, float(y))
		var hoop: bool = y in [5, 6, 17, 18]
		for x: int in range(48):
			var seam: bool = x % 6 == 0
			var c: Color = planks[(x / 6) % planks.size()]
			if seam:
				c = c.darkened(0.45)
			elif (x + y * 3) % 11 == 0:
				c = c.lightened(0.08)
			if hoop:
				c = Color("#4a3324") if y in [5, 17] else Color("#2f2018")
			if wet > 0.0:
				c = c.lerp(Color("#2a2621"), wet * 0.62)
			if y == 14 and (x % 5 != 0):
				c = c.lightened(0.14)
			wall.set_pixel(x, y, c)
	_tub_tex = ImageTexture.create_from_image(wall)

	# 水面接触波纹贴图（64x64）：盆底沉影、碎白水花与外扩涟漪环。
	var ripple := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	ripple.fill(Color(0, 0, 0, 0))
	var center := Vector2(31.5, 31.5)
	for y: int in range(64):
		for x: int in range(64):
			var p := Vector2(x, y) - center
			var r: float = p.length()
			var ang: float = atan2(p.y, p.x)
			if r >= 13.5 and r < 19.5:
				var depth: float = 1.0 - smoothstep(14.0, 19.5, r)
				ripple.set_pixel(x, y, Color(Color("#0d2630"), 0.54 * depth))
			if r >= 15.8 and r <= 18.2:
				var wave: float = sin(ang * 7.0 + r * 1.4)
				if wave > -0.25:
					ripple.set_pixel(x, y, Color(Color("#dff5f0"), 0.78 if wave > 0.35 else 0.42))
			if r >= 22.8 and r <= 24.4:
				var ring_cut: float = sin(ang * 5.0 - 0.8)
				if ring_cut > 0.05:
					ripple.set_pixel(x, y, Color(Color("#93dbd7"), 0.48))
			if r >= 27.6 and r <= 29.0 and p.y < 10.0:
				var trail: float = sin(ang * 4.0 + 1.1)
				if trail > 0.25:
					ripple.set_pixel(x, y, Color(Color("#c6eee8"), 0.32))
	_ripple_tex = ImageTexture.create_from_image(ripple)


func _children() -> void:
	# 查过碎碗才看见木盆。沿北岸划近，给两条船让出河道，略吃水并附水波接触影。
	_ensure_tub_textures()
	_basin = Node3D.new()
	add_child(_basin)
	_basin.position = Vector3(3.72, -0.02, -6.71)
	for i in 3:
		var tub := CylinderMesh.new()
		tub.radial_segments = 16
		tub.top_radius = [0.76, 0.79, 0.69][i]
		tub.bottom_radius = [0.58, 0.75, 0.67][i]
		tub.height = [0.44, 0.07, 0.03][i]
		var wood := StandardMaterial3D.new()
		wood.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wood.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		if i == 0:
			wood.albedo_texture = _tub_tex
			wood.albedo_color = Color.WHITE
		else:
			wood.albedo_color = Color("#c89354") if i == 1 else Color("#352014")
		tub.material = wood
		var ring := MeshInstance3D.new()
		ring.mesh = tub
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position.y = [0.20, 0.41, 0.43][i]
		_basin.add_child(ring)

	# 河面高 0.03；盆在 y=-0.02 时，局部 0.055 贴合水面且不穿插。
	for w: int in 2:
		var plane := PlaneMesh.new()
		plane.size = Vector2(2.45, 2.45) if w == 0 else Vector2(2.95, 2.95)
		var rmat := StandardMaterial3D.new()
		rmat.albedo_texture = _ripple_tex
		rmat.albedo_color = Color(1, 1, 1, 0.92 if w == 0 else 0.42)
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		plane.material = rmat
		var ripple_node := MeshInstance3D.new()
		ripple_node.mesh = plane
		ripple_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ripple_node.position = Vector3(0.0, 0.056 if w == 0 else 0.053, 0.0 if w == 0 else -0.14)
		_basin.add_child(ripple_node)
		if w == 1:
			var pulse := ripple_node.create_tween().set_loops()
			pulse.tween_property(ripple_node, "scale", Vector3(1.07, 1.0, 1.07), 0.95).set_trans(Tween.TRANS_SINE)
			pulse.tween_property(ripple_node, "scale", Vector3(0.97, 1.0, 0.97), 0.95).set_trans(Tween.TRANS_SINE)

	for side: float in [-1.0, 1.0]:
		var child := Sprite3D.new()
		child.texture = Hd2dActor.SHEET
		child.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		child.region_enabled = true
		child.region_rect = Rect2(3*128+30, 2*80, 68, 53)
		child.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		child.flip_h = side > 0
		child.pixel_size = 0.015 if side > 0 else 0.014
		child.position = Vector3(0.28*side, 0.785, 0.09*side)
		_basin.add_child(child)
	var float_in := _basin.create_tween()
	float_in.tween_property(_basin, "position", Vector3(2.44, -0.02, -3.54), 1.73).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_bob = _basin.create_tween().set_loops()
	_bob.tween_property(_basin, "position:y", 0.004, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_bob.tween_property(_basin, "position:y", -0.022, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func story_beat(id: String) -> void:
	if not id.begins_with("e05_") or _departure or _seen.has(id):
		return
	if _seen.is_empty():
		_begin()
	_seen[id] = true
	match id:
		"e05_recognize":
			_hero.face_partner(false)
		"e05_pole", "e05_wrist":
			_bow.show()
			_qin.sprite.flip_h = false
		"e05_children":
			_children()
		"e05_ferry_intro":
			_gather()
		"e05_herb", "e05_bind", "e05_su":
			if not _seen.has("e05_ferry_intro") and id == "e05_su":
				_gather()
			_su.set_stance(Hd2dActor.TEND)
			_hero.set_stance(Hd2dActor.STAND_SIDE)
			_qin.sprite.flip_h = true
		"e05_lu":
			_walk(_lu, Vector3(-0.92, 0, 2.21), 0.35)
			_lu.set_stance(49 if not GameState.flags.q_spear_done else 12)
		"e05_spear":
			_lu.set_stance(Hd2dActor.SABER)
		"e05_ajiu":
			_ajiu.sprite.flip_h = true
			_lu.sprite.flip_h = false
			_su.set_stance(Hd2dActor.PRAY)
		"e05_answer":
			_su.set_stance(Hd2dActor.TEND)
		"e05_arrow":
			_shoot()
		"e05_oar":
			_pass_oar()


func _shoot() -> void:
	_ajiu.finish_march()
	_bow.show()
	_bow.set_stance(58)
	_arrow.position = _bow.global_position + Vector3(-0.44, 0.93, 0.06)
	_arrow.look_at(PIN)
	_arrow.show()
	BattleAudio.cue(preload("res://audio/swing.wav"), 1.50, -10)
	_cue = create_tween()
	_cue.tween_property(_arrow, "position", PIN, 0.19)
	_cue.tween_callback(func() -> void:
		BattleAudio.cue(preload("res://audio/block.wav"), 0.87, -11)
		_hero.set_stance(Hd2dActor.GUARD)
		_su.set_stance(Hd2dActor.NEEDLE)
		_walk(_qin, Vector3(1.85, 0, -0.32), 0.21)
	)
	_cue.tween_property(_ajiu.sprite, "position:x", -0.14, 0.07)
	_cue.tween_property(_ajiu.sprite, "position:x", 0.0, 0.17)


func _pass_oar() -> void:
	if _cue:
		_cue.kill()
	_ajiu.sprite.position = Hd2dActor.REST
	_bow.set_stance(Hd2dActor.FRAMES.enemy_crossbow)
	_su.set_stance(Hd2dActor.TEND)
	_walk(_hero, PILOT, 0.40)
	_walk(_qin, Vector3(1.60, 0, -1.46), 0.32)
	_cue = create_tween()
	_cue.tween_property(_arrow, "position", PIN + Vector3(0.48, 0.80, -0.18), 0.18)
	_cue.tween_callback(_arrow.hide)
	_cue.tween_interval(0.19)
	_cue.tween_callback(func() -> void:
		# 递桨时收手接住。GIVE 帧里已有一张白帖。
		_hero.set_stance(CUP_HANDS)
		_qin.sprite.flip_h = true
		_oar.position = _qin.position + Vector3(-0.39, 0.92, 0.06)
		_oar.show()
	)
	_cue.tween_property(_oar, "position", PILOT + Hd2dActor.REST + Vector3(0.13,0.07,0.09), 0.33)
	_cue.parallel().tween_property(_oar, "rotation:z", -0.33, 0.33)


func depart(choice: String, done: Callable) -> void:
	if _departure:
		return
	# 快进可能直接从第一句进入选择。以确定的登船位置起步，不补播错过的对白动作。
	if _seen.is_empty():
		_begin()
	if _cue:
		_cue.kill()
	_arrow.hide()
	if _bob:
		_bob.kill()
		_bob = null
	if _basin:
		_basin.hide()
	for actor: Hd2dActor in [_hero, _su, _ajiu, _lu, _qin]:
		actor.finish_march()
	_hero.position = PILOT
	_hero.set_stance(Hd2dActor.STAND_SIDE)
	_ajiu.position = BANK
	_ajiu.sprite.position = Hd2dActor.REST
	_su.position = Vector3(0.53, 0, 0.44)
	_qin.position = Vector3(1.6, 0, -1.46)
	_lu.position = Vector3(-0.92, 0, 2.21)
	_lu.set_stance(Hd2dActor.SABER)
	_oar.reparent(_hero, false)
	_oar.position = Hd2dActor.REST + HAND
	_oar.rotation.z = 0.68
	_oar.show()
	_done = done
	var rescue := choice == "rescue"
	_departure = create_tween().set_parallel()
	# 逃船抢先过滩。救人时它沿相反方向驶出画面，夺账时趁其减速追近。
	var escape := _departure.tween_property(_black, "position:z", 7.8 if rescue else 4.74, BOARD_SECONDS + PUSH_SECONDS)
	if not rescue:
		escape.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_walk(_hero, _boat.to_global(Vector3(0, 0.35, -1.76)), 0.70)
	if rescue:
		_walk(_ajiu, _boat.to_global(Vector3(0.28, 0.24, 0.61)), 0.56)
		_walk(_su, _boat.to_global(Vector3(-0.23, 0.31, 1.53)), 0.76)
		_walk(_qin, Vector3(0.42, 0, -2.03), 0.33)
		_walk(_lu, Vector3(0.65, 0, 4.36), 0.81)
	else:
		_walk(_lu, _boat.to_global(Vector3(0, 0.27, 1.28)), 0.75)
		_stretcher()
	_departure.tween_callback(_push_off.bind(rescue)).set_delay(BOARD_SECONDS)
	var destination := Vector3(3.54, 0.04, -4.47 if rescue else 3.08)
	var push := _departure.tween_property(_boat, "position", destination, PUSH_SECONDS)
	push.set_delay(BOARD_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_departure.tween_property(_boat, "rotation:y", -0.08, PUSH_SECONDS).set_delay(BOARD_SECONDS)
	_departure.tween_method(_stroke, 0.0, TAU * 2.0, PUSH_SECONDS).set_delay(BOARD_SECONDS)
	_departure.finished.connect(_complete)


func _stroke(phase: float) -> void:
	_oar.rotation.z = 0.72 + 0.31 * sin(phase)
	_oar.position.y = 0.72 + 0.13 * sin(phase)
	_oar.position.z = HAND.z + 0.33 * cos(phase)


func _stretcher() -> void:
	# 陆铮的外衫兜在两根杆之间。阿九随担架移动，不让伤者自己跑过岭。
	_litter = Node3D.new()
	add_child(_litter)
	_litter.position = Vector3(0.30, 0.0, 0.26)
	_litter.hide()
	for side: float in [-1.0, 1.0]:
		_piece(_litter, Vector3(0,0.72,side*0.23), Vector3(2.94,0.075,0.075), Color("#cfa168"))
	_piece(_litter, Vector3(0,0.67,0), Vector3(1.92,0.12,0.52), Color("#a22d24"))
	_su.set_stance(Hd2dActor.FRAMES.ally_su)
	_walk(_su, _litter.position + Vector3.LEFT * 1.28, 0.47)
	_walk(_qin, _litter.position + Vector3.RIGHT * 1.28, 0.57)
	_ajiu.sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_ajiu.sprite.flip_h = false
	_ajiu.sprite.global_basis = camera.global_basis
	_departure.tween_callback(_litter.show).set_delay(0.31)
	_departure.tween_property(_ajiu, "position", _litter.position, 0.57)
	_departure.tween_property(_ajiu.sprite, "rotation:z", 1.45, 0.51).set_delay(0.09)
	_departure.tween_property(_litter, "position", Vector3(-4.92,0,-1.81), PUSH_SECONDS).set_delay(BOARD_SECONDS)


func _push_off(rescue: bool) -> void:
	var crew: Array[Hd2dActor] = [_hero]
	if rescue:
		crew.append(_ajiu)
		crew.append(_su)
		_ajiu.sprite.flip_h = true
		_su.sprite.flip_h = false
	else:
		crew.append(_lu)
		_ajiu.reparent(_litter)
		_walk(_su, Vector3(-6.20,0,-1.81), PUSH_SECONDS)
		_walk(_qin, Vector3(-3.64,0,-1.81), PUSH_SECONDS)
	for actor in crew:
		actor.finish_march()
		actor.reparent(_boat)
	for side: float in [-1.0, 1.0]:
		var direction := 1.0 if rescue else -1.0
		var foam := _piece(_boat, Vector3(side*0.84,0.021,direction*1.51), Vector3(0.036,0.012,1.86), Color("#a9e3da"))
		foam.rotation.y = side * direction * 0.21


func skip_departure() -> void:
	if _departure and _done.is_valid():
		_departure.kill()
		_complete()


func _complete() -> void:
	var done := _done
	_done = Callable()
	if done.is_valid() and is_inside_tree() and not is_queued_for_deletion():
		done.call()
