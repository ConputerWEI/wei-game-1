extends Node3D
## 渡口探索共用层。战场只在离岸后出现。
const DockDirector := preload("res://world/dock_director.gd")
const Ink := preload("res://ui/ink.gd")
const DOCK_PATH := Vector3(-6.8,0,-1.32)
const DOCK_SPEED := 4.65
var camera: Camera3D
var _dock_root: Node3D
var _dock_cast: DockDirector
var _dock_ui: Control

var _herb_sprite: Sprite3D

var _in_battle: bool = false
var _battle_over: bool = false
var _btn_herb: Button
var _btn_qin: Button
var _btn_path: Button
var _dock_near: Button
var _dock_tip := Button.new()
var _dock_walking := false
var _dock_release := false


# 标题画面准备无状态的场地，只在真实入场时绑定任务、角色和信号。
var warming := false
var chapter_battle := false
func set_input_locked(locked: bool) -> void:
	if _dock_ui != null and not _in_battle:
		_dock_ui.visible = not locked
		if _dock_cast:
			_stop_dock_walk()
			if locked:
				_dock_cast._qin.set_highlighted(false)
				for actor: Hd2dActor in [_dock_cast._qin,_dock_cast._lu,_dock_cast._su,_dock_cast._ajiu]:
					actor.sprite.transparency = 0
			else:
				_dock_release = not _dock_axis().is_zero_approx()
				_layout_dock()


func story_beat(id: String) -> void:
	if _dock_cast and not _in_battle:
		_dock_cast.story_beat(id)


func depart(choice: String, done: Callable) -> void:
	if _in_battle:
		return
	if _dock_cast:
		_dock_cast.depart(choice, done)
	elif done.is_valid():
		done.call()


func skip_departure() -> void:
	if _dock_cast:
		_dock_cast.skip_departure()


func _refresh_dock_ui() -> void:
	if _herb_sprite == null:
		return
	var got := bool(GameState.flags.get("q_herb_collected",false))
	_herb_sprite.visible = not got
	_btn_herb.visible = not got
	_btn_herb.disabled = got
	# 事后重返竹林仍能寻药和回镇，不再把已经离岸的船当成任务入口。
	_btn_qin.visible = GameState.quest_stage == "ambush_done"
	_layout_dock()


func _dock_axis() -> Vector2:
	return Input.get_vector("move_left","move_right","move_up","move_down")


func _dock_point(button: Button) -> Vector3:
	if button == _btn_herb:
		return Vector3(_herb_sprite.position.x,0,_herb_sprite.position.z)
	if button == _btn_path:
		return DOCK_PATH
	return _dock_cast._qin.position


func _stop_dock_walk() -> void:
	if _dock_walking and _dock_cast:
		_dock_cast._hero.walk(Vector3.ZERO,0)
	_dock_walking = false


func _on_bank(p: Vector3) -> bool:
	# 东沿河，南北为石堆与篱笆。先走横轴再走纵轴，贴着人和物可以绕开。
	if p.x < -6.42 or p.x > 1.49 or p.z < -3.42 or p.z > 4.02:
		return false
	if (p.x > 0.89 and p.z > 3.24) or (p.x < -6.02 and p.z > -0.25 and p.z < 1.72):
		return false
	if _herb_sprite.visible and p.distance_squared_to(_dock_point(_btn_herb)) < 0.48:
		return false
	# 船沿、橹柄与船娘占同一条窄滩，问渡时留出并肩的一人宽。
	var gap := p-_dock_cast._qin.position
	if absf(gap.x) < 1.23 and absf(gap.z) < 2.68:
		return false
	for actor: Hd2dActor in [_dock_cast._su,_dock_cast._ajiu,_dock_cast._lu,_dock_cast._qin]:
		if p.distance_squared_to(actor.position) < 0.56:
			return false
	return true


func _walk_dock(delta: float) -> void:
	if not _dock_ui.visible or not _dock_cast or _dock_cast._hero.marching():
		return
	if not get_window().has_focus() and DisplayServer.get_name() != "headless" and not OS.has_feature("movie"):
		_stop_dock_walk()
		_dock_release = true
		return
	var axis := _dock_axis()
	if axis.is_zero_approx():
		_stop_dock_walk()
		_dock_release = false
		return
	if _dock_release:
		return
	var hero := _dock_cast._hero
	var before := hero.position
	var v := axis*DOCK_SPEED*minf(delta,0.05)
	if _on_bank(hero.position+Vector3.RIGHT*v.x):
		hero.position.x += v.x
	if _on_bank(hero.position+Vector3.BACK*v.y):
		hero.position.z += v.y
	if hero.position == before:
		_stop_dock_walk()
		return
	_dock_walking = true
	hero.walk((hero.position-before)/delta,delta)
	_update_dock_target()


func _use_dock(button: Button) -> void:
	if _in_battle or not _dock_cast or not _dock_ui.visible or not button.visible or button.disabled:
		return
	_stop_dock_walk()
	var hero := _dock_cast._hero
	hero.face_partner(_dock_point(button).x < hero.position.x)
	if button == _btn_path:
		EventBus.scene_change_requested.emit("world_map_mini","")
	elif button == _btn_qin:
		EventBus.ferry_choice_requested.emit()
	else:
		var result: Dictionary = GameState.submit_scene_event("q_herb_collect")
		if not result.get("dialogue_ids",[]).is_empty():
			EventBus.dialogue_requested.emit(DataLoader.get_dialogue("q_herb_collect",GameState.get_dialogue_vars()))


func _layout_dock() -> void:
	if not _dock_cast or not _herb_sprite or not _dock_ui.visible or not is_inside_tree():
		return
	_dock_cast._qin.name_label.visible = not _btn_qin.visible
	for button: Button in [_btn_qin,_btn_herb,_btn_path]:
		var foot := _dock_point(button)
		var h := 2.81 if button == _btn_qin else (1.48 if button == _btn_herb else 0.75)
		var tag := camera.unproject_position(foot+Vector3.UP*h)
		var bottom := camera.unproject_position(foot)
		var w := 179 if button == _btn_qin else 156
		# 同一按钮覆盖人物头顶题签和实体，固定镜头只在入场及分辨率变化时重投影。
		button.position = (tag-Vector2(w*0.5,29)).round()
		button.size = Vector2(w,ceilf(bottom.y-tag.y)+41)
	_update_dock_target()


func _update_dock_target() -> void:
	var at := _dock_cast._hero.position
	var closest: Button
	var best := INF
	for button: Button in [_btn_qin,_btn_herb,_btn_path]:
		if not button.visible:
			continue
		var d := at.distance_squared_to(_dock_point(button))
		var reach := 2.24 if button == _btn_qin else (1.65 if button == _btn_herb else 1.90)
		if d < best and d < reach*reach:
			best = d
			closest = button
	for actor: Hd2dActor in [_dock_cast._qin,_dock_cast._lu,_dock_cast._su,_dock_cast._ajiu]:
		var gap := actor.position-at
		if actor != _dock_cast._qin and _dock_cast._seen.is_empty():
			actor.name_label.visible = not (absf(gap.x)<0.96 and gap.z>1.25 and gap.z<4.1)
		var behind := gap.z > 0 and gap.z < 2.62
		actor.sprite.transparency = 0.67*(1-smoothstep(0.12,0.9,absf(gap.x)))*(1-smoothstep(1.82,2.62,gap.z)) if behind else 0.0
	_dock_cast._qin.set_highlighted(closest == _btn_qin)
	if closest != _dock_near:
		_dock_near = closest
		for button: Button in [_btn_qin,_btn_herb,_btn_path,_dock_tip]:
			button.queue_redraw()
	_dock_tip.visible = closest != null
	if closest:
		_dock_tip.position = (camera.unproject_position(at)+Vector2(-90,14)).round()


func _dock_marker(title: String) -> Button:
	var button := Button.new()
	Ink.bare(button)
	button.text = title
	button.pressed.connect(_use_dock.bind(button))
	button.draw.connect(_draw_dock_marker.bind(button))
	_dock_ui.add_child(button)
	return button


func _draw_dock_marker(button: Button) -> void:
	var active := button == _dock_near or button.is_hovered()
	var w := button.size.x
	var path := button == _btn_path
	var color := Ink.GOLD if active else Ink.SILK
	var title := "拾取药篓" if button == _btn_herb else button.text
	Ink.wash(button,Rect2(0,0,w,44),Ink.CINNABAR if active else Color("#1d201dd6"))
	Ink.write(button,Vector2(17 if path else 0,31),title,26,color,w-17 if path else w,true,2)
	if path:
		for i: int in 2:
			var a := Vector2(14+8*i,22)
			button.draw_polyline(PackedVector2Array([a+Vector2(8,-9),a,a+Vector2(8,9)]),Ink.GOLD,2.5,true)
	else:
		Ink.diamond(button,Vector2(w*0.5,46),8,Ink.CINNABAR,Ink.GOLD)
		Ink.rule(button,Vector2(w*0.5-10,43),-w*0.38)
		Ink.rule(button,Vector2(w*0.5+10,43),w*0.38)


func _draw_dock_tip() -> void:
	if not _dock_near:
		return
	var text := "问渡" if _dock_near == _btn_qin else ("拾药篓" if _dock_near == _btn_herb else "回舆图")
	Ink.wash(_dock_tip,Rect2(7,3,165,50),Color("#14120df0"))
	Ink.diamond(_dock_tip,Vector2(38,28),23,Ink.CINNABAR,Ink.GOLD)
	Ink.write(_dock_tip,Vector2(19,36),"E",23,Ink.SILK,38,true)
	Ink.write(_dock_tip,Vector2(58,37),text,27,Ink.GOLD,103)


func _build_environment() -> void:
	var env_node: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#1c2b30")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.78, 0.76)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_node.environment = env
	add_child(env_node)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -25.0, 0.0)
	sun.light_color = Color(0.98, 0.94, 0.85)
	sun.light_energy = 1.4
	add_child(sun)

	camera = Camera3D.new()
	camera.fov = 40.0
	camera.position = Vector3(0.0, 12.6, 13.8)
	add_child(camera)
	camera.look_at(Vector3(0.0, 0.0, 0.3), Vector3.UP)


func _build_dock_scene() -> void:
	_dock_root = Node3D.new()
	add_child(_dock_root)

	var grass_mi: MeshInstance3D = MeshInstance3D.new()
	var gbox: BoxMesh = BoxMesh.new()
	gbox.size = Vector3(28.0, 0.2, 18.0)
	grass_mi.mesh = gbox
	grass_mi.material_override = _ferry_material("grass", false)
	grass_mi.position = Vector3(0.0, -0.1, 0.0)
	_dock_root.add_child(grass_mi)

	# 土岸、流水和系在岸边的最后一条渡船。
	var river: MeshInstance3D = MeshInstance3D.new()
	var rbox: BoxMesh = BoxMesh.new()
	rbox.size = Vector3(4.5, 0.22, 28.0)
	river.mesh = rbox
	river.material_override = _ferry_material("water", false)
	river.position = Vector3(4.2, -0.08, 0.0)
	_dock_root.add_child(river)

	var shore := preload("res://world/qixi_street.gd").new()
	_dock_root.add_child(shore)
	shore.landing()
	_stage_dock()

	# 红布药篓（q_herb）：缩回人物像素比例，附接触影与溪边系红布竹枝。
	_herb_sprite = Sprite3D.new()
	_herb_sprite.texture = PixelSpriteFactory.get_prop_texture("herb_basket")
	_herb_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_herb_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_herb_sprite.pixel_size = 0.028
	_herb_sprite.position = Vector3(-5.8, 0.44, 2.2)
	var basket_shadow := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.48
	disc.bottom_radius = 0.48
	disc.height = 0.004
	disc.radial_segments = 20
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color("#101b157a")
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material = smat
	basket_shadow.mesh = disc
	basket_shadow.scale.z = 0.68
	basket_shadow.position = Vector3(0.03, -0.415, 0.02)
	basket_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_herb_sprite.add_child(basket_shadow)
	var twig := MeshInstance3D.new()
	var stem := BoxMesh.new()
	stem.size = Vector3(0.045, 0.86, 0.045)
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color("#3b5c34")
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stem.material = tmat
	twig.mesh = stem
	twig.position = Vector3(0.46, -0.04, -0.04)
	twig.rotation.z = -0.18
	twig.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ribbon := MeshInstance3D.new()
	var cloth := BoxMesh.new()
	cloth.size = Vector3(0.24, 0.085, 0.022)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color("#b83c30")
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloth.material = cmat
	ribbon.mesh = cloth
	ribbon.position = Vector3(0.11, 0.24, 0.02)
	ribbon.rotation.z = -0.28
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	twig.add_child(ribbon)
	_herb_sprite.add_child(twig)
	_dock_root.add_child(_herb_sprite)


func _stage_dock() -> void:
	_dock_cast = DockDirector.new()
	_dock_cast.camera = camera
	_dock_root.add_child(_dock_cast)


static func _ferry_material(kind: String, grid: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/ferry.gdshader")
	mat.set_shader_parameter("moss", preload("res://world/bank.png"))
	mat.set_shader_parameter("slab", preload("res://world/stone.png"))
	mat.set_shader_parameter("surface", {"grass": 0, "water": 1, "bridge": 2}[kind])
	mat.set_shader_parameter("grid", grid)
	return mat


func _dock_controls(layer: CanvasLayer) -> void:
	# 渡口探索 UI
	_dock_ui = Control.new()
	_dock_ui.theme = WuxiaTheme.create_theme()
	_dock_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dock_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_dock_ui)

	_btn_herb = _dock_marker("调查溪边红布条 · 拾取药篓")
	_btn_qin = _dock_marker("与秦婆交谈")
	_btn_path = _dock_marker("回大地图")
	Ink.bare(_dock_tip)
	_dock_tip.size = Vector2(180,56)
	_dock_tip.draw.connect(_draw_dock_tip)
	_dock_tip.pressed.connect(func() -> void:
		if _dock_near:
			_use_dock(_dock_near)
	)
	_dock_ui.add_child(_dock_tip)
	_dock_ui.resized.connect(_layout_dock)
