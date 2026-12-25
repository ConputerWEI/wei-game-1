extends "res://scripts/taoji_street.gd"

# 独立评审镜头。按像素边界切图，保留 AA 样板的原始入口和导出参数。
const CAST := {
	"mc_shen_walk_a": 0, "mc_shen_walk_b": 1, "mc_shen_idle": 2, "mc_shen_deliver": 3,
	"npc_tao_laugh": 4, "npc_tao_tidy": 4, "npc_tao_flip": 5,
	"clue_umbrella_mend": 6, "clue_umbrella_turn": 7, "npc_chen": 8,
	"npc_waiter_a": 9, "npc_waiter_b": 10, "npc_child_idle": 11, "npc_child_dodge": 11,
	"npc_ajiu_a": 12, "npc_ajiu_b": 12, "ally_su": 13, "ally_lu_spear": 15, "ally_lu_knife": 14
}
var _dressing: Texture2D
var _river_surface: ShaderMaterial


func _cell(sheet: Texture2D, xs: Array, ys: Array, n: int) -> AtlasTexture:
	var tex := AtlasTexture.new()
	var x := n % (xs.size() - 1)
	var y := floori(float(n) / (xs.size() - 1))
	tex.atlas = sheet
	tex.region = Rect2(xs[x], ys[y], xs[x+1]-xs[x], ys[y+1]-ys[y])
	tex.filter_clip = true
	return tex


func _build_actors() -> void:
	var cast := preload("res://review/actors.png")
	for key: String in CAST:
		_char_tex[key] = _cell(cast, [0, 317, 623, 939, 1254], [0, 313, 630, 939, 1254], CAST[key])
	super._build_actors()
	for aid: String in _actors:
		var sp: Sprite3D = _actors[aid].get_node("Sprite")
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		sp.shaded = false
		sp.pixel_size = 0.00535 if aid != "npc_child" else 0.00445
		sp.no_depth_test = true
		sp.render_priority = 2
		sp.modulate = Color(0.97, 0.98, 1.01)
		# 精灵锚点设在脚底，避免切换姿势时上下跳动。
		sp.position = Vector3(0, 0, 0)
		sp.offset = Vector2(0, 145)
		if aid != "npc_tao":
			_actors[aid].get_child(1).position.y = 0.038
			_actors[aid].get_child(1).scale = Vector3(1.55, 1.45, 1.0)
	# 图集中面碗自带蒸气，避免同一碗画两遍。
	for sm: MeshInstance3D in _props["steam"]:
		sm.visible = false
	_props.steam.clear()
	_env.ambient_light_energy = 0.98
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.06
	_env.adjustment_brightness = 1.1
	_env.glow_intensity = 0.27
	for lamp: Node in _inn_data["root"].find_children("*", "OmniLight3D", true, false):
		lamp.light_energy *= 0.38
	_mats["lattice_window"].emission_energy_multiplier = 0.48
	_mats["lattice_window_upper"].emission_energy_multiplier = 0.26
	_decorate()
	_detail_scene()
	_cam.fov = 37.45
	for node: Node in _actors.values():
		if node == _actors.npc_tao:
			continue
		var shadow := Sprite3D.new()
		shadow.texture = _mats.contact_shadow.albedo_texture
		shadow.position = Vector3(0, 0.052, 0.03)
		shadow.rotation_degrees.x = -90
		shadow.pixel_size = 1.4 / shadow.texture.get_width()
		shadow.modulate = Color(0.1, 0.15, 0.20, 0.95)
		node.add_child(shadow)


func _place_tao() -> void:
	_actors["npc_tao"].position = Vector3(2.98, 0.0, -1.13)
	var sp: Sprite3D = _actors["npc_tao"].get_node("Sprite")
	sp.region_enabled = true
	sp.region_rect = Rect2(0, 0, 305, 164)
	sp.offset = Vector2(0, 358)
	sp.pixel_size = 0.0055


func apply_timeline(t: float) -> void:
	super.apply_timeline(t)
	_river_surface.set_shader_parameter("progress", t)
	_place_tao()
	_cam.position.x += lerpf(-0.42, 0.0, smoothstep(0.0, 3.82, t))
	var shen: Node3D = _actors["mc_shen"]
	shen.position = Vector3(lerpf(-2.46, 2.01, minf(t/4.2, 1.0)), 0, lerpf(1.38, 0.54, minf(t/4.2, 1.0)))
	if t < 4.2:
		_set_actor_tex("mc_shen", ["mc_shen_walk_a", "mc_shen_idle", "mc_shen_walk_b", "mc_shen_idle"][int(t*6)%4])
	var innkeeper: Sprite3D = _actors["npc_tao"].get_node("Sprite")
	innkeeper.flip_h = t > 7.8
	var peddler: Node3D = _actors["clue_umbrella"]
	peddler.position.x -= 0.28
	if t >= 9.40:
		peddler.position.x = lerpf(-4.15, -7.8, smoothstep(9.40, 11.2, t))
		peddler.position.z = lerpf(-0.13, 0.43, smoothstep(9.40, 11.2, t))
		var bundle: Node3D = _stall_data.canopy_pivot
		bundle.position.x = 0.32 + peddler.position.x + 4.15
		bundle.position.y += 0.06*sin((t-9.4)*11.5)

	var chen: Node3D = _actors["npc_chen"]
	if t >= 11:
		chen.position = Vector3(lerpf(6.9, 4.69, smoothstep(11.0, 11.46, t)), 0, -0.67)
	var child: Node3D = _actors["npc_child"]
	child.visible = t > 9.3
	child.position.x = 6.6 - smoothstep(9.3, 11.2, t)*3.37 + smoothstep(11.28, 11.73, t)*0.48
	child.position.z = 0.95
	var waiter: Node3D = _actors["npc_waiter"]
	var wt := clampf((t-2.93)/6.29, 0, 1)
	waiter.position = Vector3(lerpf(0.07, -6.8, wt), 0, lerpf(0.1, 1.45, smoothstep(0.00, 0.32, wt)))
	waiter.visible = t>2.93 and t<9.22
	if t>=8.0 and t<8.4:
		var bowl: Node3D = _props["bowl_whole"]
		var turn := smoothstep(8.0, 8.4, t)
		bowl.rotation_degrees.x = turn*180.0
		bowl.position.y += 0.25*sin(turn*PI)


func _apply_return_rescue() -> void:
	super._apply_return_rescue()
	_river_surface.set_shader_parameter("progress", 13.8)
	_actors["npc_tao"].get_node("Sprite").flip_h = false
	_place_tao()
	_actors["ally_su"].position = Vector3(0.33, 0, 0.39)
	_actors["npc_ajiu"].position = Vector3(2.25, 0, 0.34)


func _apply_return_ledger() -> void:
	super._apply_return_ledger()
	_river_surface.set_shader_parameter("progress", 13.8)
	_actors["npc_tao"].get_node("Sprite").flip_h = false
	_place_tao()
	_actors["ally_lu"].position = Vector3(3.40, 0, 0.34)


func _prop(n: int, pos: Vector3, width: float, tint := Color.WHITE, mirror := false) -> Sprite3D:
	var item := Sprite3D.new()
	item.texture = _cell(_dressing, [0, 415, 838, 1254], [0, 421, 831, 1254], n)
	item.pixel_size = width/418.0
	item.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	item.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	item.modulate = tint
	item.position = pos
	item.flip_h = mirror
	add_child(item)
	return item


func _decorate() -> void:
	_dressing = preload("res://review/props.png")
	var cold := Color(0.59, 0.73, 0.83)
	var dusk := Color(0.45, 0.6, 0.73)
	var covered := Color(0.34, 0.48, 0.60)
	_flora_data.root.visible = false
	_prop(0, Vector3(-6.56, 4.50, -0.96), 5.48, cold)
	_prop(0, Vector3(-2.3, 3.65, -6.02), 3.94, dusk, true)
	_prop(1, Vector3(-8.92, 1.83, -15.7), 4.0, dusk)
	_prop(1, Vector3(-0.77, 1.67, -2.24), 3.7, dusk)
	_prop(1, Vector3(6.09, 2.12, -1.73), 4.33, dusk, true)
	_prop(2, Vector3(4.93, 3.94, -0.26), 1.80, cold)
	_prop(2, Vector3(0.17, 3.0, -0.33), 1.46, dusk, true)
	_prop(3, Vector3(-0.44, 0.64, -0.84), 1.32, cold)
	_prop(4, Vector3(-0.43, 0.36, -0.30), 0.86, Color(0.83, 0.81, 0.87))
	_prop(5, Vector3(5.85, 0.74, 0.35), 1.93, cold)
	_prop(6, Vector3(-5.38, 0.56, -0.62), 1.44, dusk)
	_prop(7, Vector3(4.98, 0.43, -0.85), 0.99, cold)
	_prop(7, Vector3(-2.11, 0.36, -1.74), 1.04, dusk, true)
	_prop(6, Vector3(4.58, 0.36, 3.48), 1.51, cold, true)
	_prop(1, Vector3(-4.47, -0.26, 4.38), 3.95, covered)
	_prop(6, Vector3(-3.46, 0.10, 3.23), 1.64, dusk)
	_prop(7, Vector3(3.25, -0.05, 4.35), 1.70, dusk)
	for i: int in range(2):
		var lantern: Node3D = _inn_data.lanterns[i]
		for obj: Node in lantern.get_children():
			if obj is MeshInstance3D:
				obj.visible = false
		var lamp := _prop(8, lantern.global_position + Vector3(0, -0.58, 0.13), 1.29, Color(1.1, 1.03, 1.0))
		lamp.reparent(lantern)
	var board: Node3D = _inn_data.sign_pivot
	var plank := BoxMesh.new()
	plank.size = Vector3(0.70, 2.14, 0.035)
	var timber := MeshInstance3D.new()
	timber.mesh = plank
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("965d32")
	timber.material_override = wood
	timber.position = Vector3(0, -1.09, 0.04)
	board.add_child(timber)
	var _sign := Label3D.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Songti SC", "STSong", "PingFang SC", "SimSun"])
	_sign.font = font
	_sign.text = "陶\n記\n客\n棧"
	_sign.font_size = 60
	_sign.pixel_size = 0.006
	_sign.modulate = Color("ffe1a8")
	_sign.outline_size = 3
	_sign.position = Vector3(0, -1.08, 0.085)
	board.add_child(_sign)


func _detail_scene() -> void:
	for node: Node in _water_data.root.get_children():
		if node is MeshInstance3D and node.material_override in [_mats.street_walk, _mats.street_wet]:
			node.material_override = _ground()
	_river_surface = _river()
	_water_data.water.material_override = _river_surface
	_stall_data.cashbox.reparent(_stall_data.root)
	_stall_data.cashbox.position.x -= 0.18
	_stall_data.cashbox.position.z -= 0.16
	_stall_data.decal.position.y = 0.031
	var rng := RandomNumberGenerator.new()
	rng.seed = 73
	for i: int in range(135):
		var x := rng.randf_range(-6.2, 6.4)
		var z := rng.randf_range(-1.5, 4.2)
		if absf(x)<3.3 and z < 2.4 and rng.randf() < 0.94:
			continue
		var leaf := StandardMaterial3D.new()
		leaf.albedo_color = Color("cc8830").lerp(Color("ddbc52"), rng.randf())
		var mesh: MeshInstance3D = Arch._make_cyl(0.027, 0.03, 0.005, 5, Vector3(x, 0.018, z), leaf)
		mesh.rotation.y = rng.randf_range(0, PI)
		mesh.scale.x = 2.0
		add_child(mesh)
	var lattice := StandardMaterial3D.new()
	lattice.albedo_color = Color("3d2016")
	for center: Vector3 in [Vector3(0.57, 4.30, -1.66), Vector3(2.45, 4.30, -1.66), Vector3(4.33, 4.30, -1.66), Vector3(0.46, 1.95, -1.46)]:
		var wide := center.y<2
		var w := 2.05 if wide else 1.30
		var h := 1.42 if wide else 1.19
		var divisions := 8 if wide else 6
		for u: int in range(divisions+1):
			add_child(Arch._make_box(Vector3(0.047 if u%3 else 0.084, h, 0.06), center+Vector3(w*(float(u)/divisions-0.5), 0, 0), lattice))
		for dy: float in [-0.5, -0.39, -0.25, 0.0, 0.25, 0.39, 0.50]:
			add_child(Arch._make_box(Vector3(w, 0.055, 0.07), center+Vector3(0, h*dy, 0.0), lattice))
	var backdrop := StandardMaterial3D.new()
	backdrop.albedo_color = Color("251b15")
	backdrop.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add_child(Arch._make_box(Vector3(2.39, 1.46, 0.09), Vector3(3.50, 2.03, -1.45), backdrop))
	for y: float in [1.68, 2.16, 2.44, 2.66]:
		add_child(Arch._make_box(Vector3(2.30, 0.06, 0.07), Vector3(3.5, y, -1.38), lattice))
	for j: int in range(4):
		var jar: MeshInstance3D = Arch._make_cyl(0.08, 0.125, 0.24, 10, Vector3(3.4+float(j)*0.23, 1.84, -1.33), _mats.clay_jar)
		add_child(jar)


func _shader(source: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
varying vec3 wp;
float hash(vec2 p) {
	vec3 p3=fract(vec3(p.xyx)*vec3(.1031, .1030, .0973));
	p3+=dot(p3, p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float noise(vec2 p){
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i), hash(i+vec2(1, 0)), f.x), mix(hash(i+vec2(0, 1)), hash(i+1.), f.x), f.y);
}
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX, 1.)).xyz;}
""" + source
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _ground() -> ShaderMaterial:
	return _shader("""
void fragment(){
	vec2 p=wp.xz;
	float grains=hash(floor(p*55.0));
	float n=noise(p*6.0)*0.6+noise(p*24.)*0.25+grains*0.15;
	vec2 v=p*vec2(1.0, 1.65)+n*0.022;
	v.x+=hash(vec2(0., floor(v.y)))*2.;
	vec2 d=0.5-abs(fract(v)-0.5);
	float edge=min(d.x, d.y);
	float tile=hash(floor(v));
	float crack=smoothstep(.006, .027, edge);
	float rim=smoothstep(.020, .050, edge)*(1.-smoothstep(.041, .080, edge));
	float wet=smoothstep(.53, .68, noise(p*1.1)+0.24*n);
	vec3 stone=vec3(.102, .121, .133)*(.55+n*0.54+tile*0.5);
	stone=mix(stone, vec3(.041, .070, .070), 1.-crack);
	stone+=rim*vec3(.047, .053, .055)*n;
	vec3 sky=vec3(.092, .117, .137);
	float smear=noise(p*vec2(3., 18.))*0.5+0.5*grains;
	float lights=(exp(-pow(abs((p.x-2.27)*2.6), 2.))+exp(-pow(abs((p.x-4.75)*2.3), 2.)))*smoothstep(-.2, 2., p.y);
	vec3 gold=vec3(.78, .32, .055)*lights*smear;
	ALBEDO=stone;
	EMISSION=(sky*(.08+wet*.48)+gold*(wet+.08))*crack*(.40+smear);
	ROUGHNESS=mix(.56, .23, wet);
	SPECULAR=.27;
}
""")


func _river() -> ShaderMaterial:
	return _shader("""
uniform float progress;
void fragment(){
	vec2 f=wp.xz*vec2(1.5, 12.) + vec2(0.24, -0.43)*progress;
	float n=noise(f)*.55+noise(f*3.2)*.29+noise(f*.25)*.16;
	float ripple=smoothstep(.71, .89, n);
	ALBEDO=mix(vec3(.022, .071, .099), vec3(.075, .135, .16), n);
	EMISSION=vec3(.021, .036, .052)*n+vec3(.40, .60, .69)*ripple;
	ROUGHNESS=.32;
}
""")
