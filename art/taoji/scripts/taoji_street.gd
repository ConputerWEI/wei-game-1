extends Node3D

## 陶记客栈街 · 独立 HD-2D 江南雨后美术样板主场景（T1-14b · 第三轮精修）。
## 关键修正：batch/frames 模式下立即置 _playing = false，防止 _process() 覆盖 Shot-03 / Shot-04。
##
## 用法示例：
##   godot --windowed --resolution 1280x720 --path art/taoji res://scenes/taoji_street.tscn -- --batch=all --out-dir=../../builds/taoji
##   godot --windowed --resolution 1280x720 --path art/taoji res://scenes/taoji_street.tscn -- --shot=shot03 --quality=low --out=../../builds/taoji/shot03_low.png
##   godot --windowed --resolution 1280x720 --path art/taoji res://scenes/taoji_street.tscn -- --frames-dir=../../builds/taoji/frames --fps=12 --duration=15

const Textures = preload("res://scripts/pixel_textures.gd")
const Arch = preload("res://scripts/jiangnan_architecture.gd")
const Chars = preload("res://scripts/pixel_characters.gd")

const CAM_POS: Vector3 = Vector3(-0.75, 5.25, 11.45)
const CAM_TARGET: Vector3 = Vector3(-0.35, 1.45, -1.65)
const CAM_FOV: float = 36.5

var _mats: Dictionary = {}
var _char_tex: Dictionary = {}
var _env: Environment
var _cam: Camera3D
var _cam_attr: CameraAttributesPractical

var _inn_data: Dictionary = {}
var _stall_data: Dictionary = {}
var _water_data: Dictionary = {}
var _fg_data: Dictionary = {}
var _flora_data: Dictionary = {}
var _props: Dictionary = {}

var _actors: Dictionary = {}
var _playing: bool = true
var _time: float = 0.0
var _quality: String = "normal"


func _ready() -> void:
	_mats = Textures.build_all_materials()
	_char_tex = Chars.build_character_textures()
	_build_environment()
	_build_world()
	_build_actors()

	var args: Dictionary = _parse_user_args()
	if args.has("batch") and str(args["batch"]) == "all":
		_playing = false
		call_deferred("_run_batch_capture", str(args.get("out-dir", "../../builds/taoji")))
		return
	if args.has("frames-dir"):
		_playing = false
		var fps: int = maxi(1, int(args.get("fps", "10")))
		var dur: float = clampf(float(args.get("duration", "15.0")), 0.5, 30.0)
		call_deferred("_run_frame_sequence", str(args["frames-dir"]), fps, dur)
		return
	if args.has("shot") or args.has("time"):
		_playing = false
		_quality = str(args.get("quality", "normal"))
		_apply_quality(_quality)
		if args.has("shot"):
			apply_shot(str(args["shot"]))
		else:
			apply_timeline(float(args["time"]))
		if args.has("out"):
			call_deferred("_capture_single_and_quit", str(args["out"]))
		return

	_apply_quality("normal")
	apply_timeline(0.0)


func _process(delta: float) -> void:
	if not _playing:
		return
	_time = fmod(_time + delta, 15.0)
	apply_timeline(_time)


func _build_environment() -> void:
	var we: WorldEnvironment = WorldEnvironment.new()
	_env = Environment.new()
	var sky: Sky = Sky.new()
	var psky: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	psky.sky_top_color = Color(0.20, 0.34, 0.44)
	psky.sky_horizon_color = Color(0.46, 0.60, 0.66)
	psky.ground_horizon_color = Color(0.28, 0.39, 0.44)
	psky.ground_bottom_color = Color(0.12, 0.17, 0.20)
	sky.sky_material = psky
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_sky_contribution = 0.58
	_env.ambient_light_energy = 0.32
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 1.02
	_env.glow_enabled = true
	_env.glow_intensity = 0.42
	_env.glow_bloom = 0.12
	_env.glow_hdr_threshold = 1.15
	# 深度雾仅在 21m 外生效：近中景 100% 通透清晰，远岸石拱桥与民居柔和入雾
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_light_color = Color(0.46, 0.58, 0.64)
	_env.fog_light_energy = 0.85
	_env.fog_depth_begin = 21.0
	_env.fog_depth_end = 46.0
	_env.fog_depth_curve = 1.3
	_env.fog_sky_affect = 0.20
	_env.ssao_enabled = true
	_env.ssao_intensity = 1.85
	we.environment = _env
	add_child(we)

	# 雨后清晨冷青天光为主
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34.0, -40.0, 0.0)
	sun.light_color = Color(0.80, 0.90, 0.98)
	sun.light_energy = 0.68
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.68
	sun.shadow_blur = 1.6
	add_child(sun)

	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-48.0, 145.0, 0.0)
	fill.light_color = Color(0.52, 0.72, 0.86)
	fill.light_energy = 0.26
	fill.shadow_enabled = false
	add_child(fill)

	_cam = Camera3D.new()
	_cam.fov = CAM_FOV
	_cam.near = 0.2
	_cam.far = 90.0
	_cam_attr = CameraAttributesPractical.new()
	_cam_attr.dof_blur_near_enabled = true
	_cam_attr.dof_blur_near_distance = 7.4
	_cam_attr.dof_blur_near_transition = 2.6
	_cam_attr.dof_blur_far_enabled = true
	_cam_attr.dof_blur_far_distance = 22.0
	_cam_attr.dof_blur_far_transition = 10.0
	_cam_attr.dof_blur_amount = 0.055
	_cam.attributes = _cam_attr
	add_child(_cam)
	_cam.look_at_from_position(CAM_POS, CAM_TARGET, Vector3.UP)
	_cam.current = true


func _build_world() -> void:
	_water_data = Arch.build_street_and_waterfront(_mats)
	add_child(_water_data["root"])

	_inn_data = Arch.build_taoji_inn(_mats)
	add_child(_inn_data["root"])

	_stall_data = Arch.build_umbrella_stall(_mats)
	add_child(_stall_data["root"])

	_fg_data = Arch.build_neighbors_and_fg_eave(_mats)
	add_child(_fg_data["root"])

	_flora_data = Arch.build_flora(_mats)
	add_child(_flora_data["root"])

	_props = Chars.build_narrative_props(_inn_data["sill_world_pos"], _mats["steam_wisp"])
	add_child(_props["root"])


func _build_actors() -> void:
	var s_mat: Material = _mats["contact_shadow"]
	for sp: Array in [
		["mc_shen", "mc_shen_idle"],
		["npc_tao", "npc_tao_laugh"],
		["npc_ajiu", "npc_ajiu_a"],
		["ally_su", "ally_su"],
		["ally_lu", "ally_lu_spear"],
		["npc_chen", "npc_chen"],
		["clue_umbrella", "clue_umbrella_mend"],
		["npc_waiter", "npc_waiter_a"],
		["npc_child", "npc_child_idle"]
	]:
		var node: Node3D = Chars.create_actor_node(str(sp[0]), _char_tex[str(sp[1])], s_mat)
		add_child(node)
		_actors[str(sp[0])] = node


func _set_actor_tex(aid: String, tkey: String) -> void:
	var node: Node3D = _actors[aid]
	(node.get_node("Sprite") as Sprite3D).texture = _char_tex[tkey]


func _apply_quality(q: String) -> void:
	_quality = q
	var is_low: bool = (q == "low")
	_env.glow_enabled = not is_low
	_env.ssao_enabled = not is_low
	_cam_attr.dof_blur_near_enabled = not is_low
	_cam_attr.dof_blur_far_enabled = not is_low


func _reset_ambient_motion(t: float) -> void:
	_cam.look_at_from_position(CAM_POS, CAM_TARGET, Vector3.UP)
	(_inn_data["sign_pivot"] as Node3D).rotation_degrees.z = sin(t * 1.1) * 2.0
	var lanterns: Array = _inn_data["lanterns"]
	for i: int in range(lanterns.size()):
		(lanterns[i] as Node3D).rotation_degrees.z = sin(t * 1.5 + float(i) * 1.4) * 2.8
	var boats: Array = _water_data["boats"]
	for i: int in range(boats.size()):
		(boats[i] as Node3D).position.y = -0.34 + sin(t * 1.1 + float(i) * 2.0) * 0.04


func apply_shot(shot_name: String) -> void:
	match shot_name:
		"shot01":
			apply_timeline(4.2)
		"close_umbrella":
			apply_timeline(9.6)
		"shot02":
			apply_timeline(13.8)
		"shot03":
			_apply_return_rescue()
		"shot04":
			_apply_return_ledger()
		_:
			apply_timeline(4.2)


func apply_timeline(t: float) -> void:
	_time = clampf(t, 0.0, 15.0)
	_reset_ambient_motion(_time)

	_actors["npc_ajiu"].visible = false
	_actors["ally_su"].visible = false
	_actors["ally_lu"].visible = false
	_props["bowl_chipped"].visible = false
	_props["rubbing"].visible = false

	# 沈清尘（3/4 背影朝向客栈窗台，脚下留足湿石板字幕区）
	var shen_walk_t: float = clampf(_time / 4.2, 0.0, 1.0)
	var shen: Node3D = _actors["mc_shen"]
	shen.visible = true
	shen.position = Vector3(lerpf(-2.6, 2.25, shen_walk_t), 0.0, lerpf(1.25, 0.62, shen_walk_t))
	if _time < 4.0:
		_set_actor_tex("mc_shen", "mc_shen_walk_a" if int(_time * 5.0) % 2 == 0 else "mc_shen_walk_b")
	elif _time < 8.4:
		_set_actor_tex("mc_shen", "mc_shen_deliver")
	else:
		_set_actor_tex("mc_shen", "mc_shen_idle")

	# 端面伙计（向左 3/4 侧身迈步，居中偏左错开伞贩）
	var waiter: Node3D = _actors["npc_waiter"]
	waiter.visible = _time < 9.5
	var wt: float = clampf(_time / 8.0, 0.0, 1.0)
	waiter.position = Vector3(lerpf(0.85, -3.8, wt), 0.0, lerpf(-0.15, 0.52, wt))
	_set_actor_tex("npc_waiter", "npc_waiter_a" if int(_time * 4.5) % 2 == 0 else "npc_waiter_b")

	var steam_nodes: Array = _props["steam"]
	for i: int in range(steam_nodes.size()):
		var sm: MeshInstance3D = steam_nodes[i]
		sm.visible = waiter.visible
		var phase: float = fmod(_time * 0.8 + float(i) * 0.5, 1.0)
		sm.position = waiter.position + Vector3(-0.36 + sin(phase * TAU) * 0.06, 1.15 + phase * 0.62, 0.05)

	# 陶掌柜（立于敞窗内堂，置于窗台后方、背景板前方，清晰露出笑脸与半身）
	var tao: Node3D = _actors["npc_tao"]
	tao.visible = true
	tao.position = Vector3(3.02, 0.56, -1.42)
	var bowl_whole: Node3D = _props["bowl_whole"]
	var shards: Node3D = _props["shards"]
	if _time < 8.2:
		_set_actor_tex("npc_tao", "npc_tao_laugh")
		bowl_whole.visible = true
		bowl_whole.rotation_degrees.x = 0.0
		bowl_whole.position = (_inn_data["sill_world_pos"] as Vector3) + Vector3(0.52, 0.14, 0.08)
		shards.visible = false
	elif _time < 11.4:
		_set_actor_tex("npc_tao", "npc_tao_flip")
		bowl_whole.visible = true
		bowl_whole.rotation_degrees.x = 180.0
		bowl_whole.position = (_inn_data["sill_world_pos"] as Vector3) + Vector3(0.52, 0.13, 0.08)
		shards.visible = false
	else:
		_set_actor_tex("npc_tao", "npc_tao_tidy")
		bowl_whole.visible = false
		shards.visible = true

	# 紧凑墨青伞摊（伞面缩小露出斗笠伞贩；8.7s 晚半拍合伞露钱匣；11.2s 空摊露干地线索）
	var canopy: Node3D = _stall_data["canopy_pivot"]
	var stall_props: Node3D = _stall_data["stall_props"]
	var decal: MeshInstance3D = _stall_data["decal"]
	var umb_actor: Node3D = _actors["clue_umbrella"]
	if _time < 8.7:
		stall_props.visible = true
		decal.visible = false
		canopy.scale = Vector3.ONE
		canopy.position = Vector3(0.32, 0.88, -0.24)
		canopy.rotation_degrees = Vector3(44.0, 18.0, -34.0)
		umb_actor.visible = true
		umb_actor.position = Vector3(-4.02, 0.0, -0.28)
		_set_actor_tex("clue_umbrella", "clue_umbrella_mend")
	elif _time < 11.2:
		var fold_t: float = clampf((_time - 8.7) / 1.8, 0.0, 1.0)
		stall_props.visible = true
		decal.visible = fold_t > 0.35
		canopy.scale = Vector3(lerpf(1.0, 0.36, fold_t), lerpf(1.0, 1.35, fold_t), lerpf(1.0, 0.36, fold_t))
		canopy.position.y = lerpf(0.88, 1.15, fold_t)
		umb_actor.visible = true
		umb_actor.position = Vector3(lerpf(-4.02, -3.12, fold_t), 0.0, lerpf(-0.28, -0.18, fold_t))
		_set_actor_tex("clue_umbrella", "clue_umbrella_turn")
	else:
		stall_props.visible = false
		decal.visible = true
		umb_actor.visible = false

	# 陈伯冲入扫碎白碗（错开掌柜与沈清尘）
	var chen: Node3D = _actors["npc_chen"]
	if _time < 11.0:
		chen.visible = false
	else:
		chen.visible = true
		var ct: float = clampf((_time - 11.0) / 1.1, 0.0, 1.0)
		chen.position = Vector3(lerpf(0.65, 1.48, ct), 0.0, lerpf(-0.65, -0.58, ct))

	# 街边孩童躲避碎瓷（只在碎碗阶段显眼避让）
	var child: Node3D = _actors["npc_child"]
	child.visible = _time >= 10.6
	child.position = Vector3(4.35, 0.0, 0.65)
	_set_actor_tex("npc_child", "npc_child_dodge" if _time >= 11.4 else "npc_child_idle")


## Shot-03 守渡回镇：缺口白碗 + 筷子、阿九持筷轻叩、苏晚晴旁立；严禁湿拓印。
func _apply_return_rescue() -> void:
	_reset_ambient_motion(2.0)
	_stall_data["stall_props"].visible = false
	_stall_data["decal"].visible = true
	_actors["clue_umbrella"].visible = false
	_actors["npc_waiter"].visible = false
	_actors["npc_chen"].visible = false
	_actors["ally_lu"].visible = false
	_actors["npc_child"].visible = false
	for sm: MeshInstance3D in _props["steam"]:
		sm.visible = false

	_props["bowl_whole"].visible = false
	_props["shards"].visible = false
	_props["rubbing"].visible = false
	_props["bowl_chipped"].visible = true

	var shen: Node3D = _actors["mc_shen"]
	shen.visible = true
	shen.position = Vector3(1.15, 0.0, 0.68)
	_set_actor_tex("mc_shen", "mc_shen_idle")

	var su: Node3D = _actors["ally_su"]
	su.visible = true
	su.position = Vector3(-0.35, 0.0, 0.48)

	var ajiu: Node3D = _actors["npc_ajiu"]
	ajiu.visible = true
	ajiu.position = Vector3(2.85, 0.0, -0.55)
	_set_actor_tex("npc_ajiu", "npc_ajiu_a")

	var tao: Node3D = _actors["npc_tao"]
	tao.visible = true
	tao.position = Vector3(3.02, 0.56, -1.42)
	_set_actor_tex("npc_tao", "npc_tao_laugh")


## Shot-04 截账回镇：空窗台、湿拓印 + 深石镇纸、陆铮背负长枪红缨；严禁阿九与缺口碗。
func _apply_return_ledger() -> void:
	_reset_ambient_motion(5.0)
	_stall_data["stall_props"].visible = false
	_stall_data["decal"].visible = true
	_actors["clue_umbrella"].visible = false
	_actors["npc_waiter"].visible = false
	_actors["npc_chen"].visible = false
	_actors["npc_ajiu"].visible = false
	_actors["ally_su"].visible = false
	_actors["npc_child"].visible = false
	for sm: MeshInstance3D in _props["steam"]:
		sm.visible = false

	_props["bowl_whole"].visible = false
	_props["shards"].visible = false
	_props["bowl_chipped"].visible = false
	_props["rubbing"].visible = true

	var shen: Node3D = _actors["mc_shen"]
	shen.visible = true
	shen.position = Vector3(1.15, 0.0, 0.68)
	_set_actor_tex("mc_shen", "mc_shen_idle")

	var lu: Node3D = _actors["ally_lu"]
	lu.visible = true
	lu.position = Vector3(3.58, 0.0, -0.35)
	_set_actor_tex("ally_lu", "ally_lu_spear")

	var tao: Node3D = _actors["npc_tao"]
	tao.visible = true
	tao.position = Vector3(3.02, 0.56, -1.42)
	_set_actor_tex("npc_tao", "npc_tao_tidy")


func _resolve_out_path(raw: String) -> String:
	if raw.is_absolute_path():
		return raw
	return ProjectSettings.globalize_path("res://").path_join(raw).simplify_path()


func _save_viewport(abs_path: String) -> bool:
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	var img: Image = get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		printerr("CAPTURE_EMPTY " + abs_path)
		return false
	var err: Error = img.save_png(abs_path)
	if err != OK:
		printerr("CAPTURE_SAVE_FAIL err=%d path=%s" % [err, abs_path])
		return false
	print("CAPTURE_OK %s size=%dx%d" % [abs_path, img.get_width(), img.get_height()])
	return true


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await RenderingServer.frame_post_draw


func _capture_single_and_quit(raw_out: String) -> void:
	await _wait_frames(4)
	var ok: bool = _save_viewport(_resolve_out_path(raw_out))
	get_tree().quit(0 if ok else 1)


func _run_batch_capture(raw_dir: String) -> void:
	_playing = false
	var base: String = _resolve_out_path(raw_dir)
	var jobs: Array = [
		["shot01", "normal", "shot01_before.png"],
		["close_umbrella", "normal", "shot01b_close_umbrella.png"],
		["shot02", "normal", "shot02_after_umbrella.png"],
		["shot03", "normal", "shot03_return_rescue.png"],
		["shot04", "normal", "shot04_return_ledger.png"],
		["shot02", "low", "shot02_low.png"],
		["shot03", "low", "shot03_low.png"],
		["shot04", "low", "shot04_low.png"]
	]
	var all_ok: bool = true
	for job: Array in jobs:
		_apply_quality(str(job[1]))
		apply_shot(str(job[0]))
		await _wait_frames(4)
		if not _save_viewport(base.path_join(str(job[2]))):
			all_ok = false
	get_tree().quit(0 if all_ok else 1)


func _run_frame_sequence(raw_dir: String, fps: int, duration: float) -> void:
	_playing = false
	var base: String = _resolve_out_path(raw_dir)
	var total: int = int(round(duration * float(fps)))
	_apply_quality("normal")
	var all_ok: bool = true
	for idx: int in range(total):
		apply_timeline(float(idx) / float(fps))
		await _wait_frames(2)
		if not _save_viewport(base.path_join("frame_%04d.png" % idx)):
			all_ok = false
	print("SEQUENCE_DONE count=%d dir=%s" % [total, base])
	get_tree().quit(0 if all_ok else 1)


func _parse_user_args() -> Dictionary:
	var out: Dictionary = {}
	for raw: String in OS.get_cmdline_user_args():
		if raw.begins_with("--"):
			var body: String = raw.trim_prefix("--")
			var eq: int = body.find("=")
			if eq >= 0:
				out[body.substr(0, eq)] = body.substr(eq + 1)
			else:
				out[body] = "true"
	return out
