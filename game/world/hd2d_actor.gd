class_name Hd2dActor
extends Node3D

## 人物原图共用一张无 mipmap 图集。每格 128×80，脚底基准线为 76。
const Shipwright := preload("res://world/shipwright.gd")
const SHEET := preload("res://world/travellers.png")
const FRAMES := {
	"mc_shen": 4, "npc_tao": 5, "clue_umbrella": 47, "npc_chen": 44,
	"npc_ajiu": 10, "ally_su": 11, "ally_lu": 12, "npc_xu": 13, "npc_zhou": 14,
	"npc_qin": 46, "enemy_bearer": 16, "enemy_hook": 17, "enemy_crossbow": 18
}
const STAND_SIDE := 2
const GIVE := 3
const REACH := 6
const RUN_SIDE := 20
const RUN_AWAY := 26
const RUN_FRONT := 32
const STAND_BACK := 38
const DRAW := 39
const CUT := 40
const RECOVER := 41
const GUARD := 42
const INJURED := 45
const SABER := 48
const NEEDLE := 52
const PRAY := 54
const TEND := 55
const DROP_CASE := 59
# 起势、落点、回收。陆铮随还枪支线切换刀枪。
const STRIKES := {
	"mc_shen": [DRAW, CUT, RECOVER],
	"ally_su": [NEEDLE, 53, NEEDLE],
	"ally_lu": [12, 51, 12],
	"enemy_hook": [17, 57, 17],
	"enemy_bearer": [16, 56, 16],
	"enemy_crossbow": [58, 58, 18]
}
const REST := Vector3(0.0, 0.88, 0.0)
const CYCLE_DISTANCE := 2.8
const STEPS := 6
# 各站姿的腰线中心和衣摆下沿。按图集原像素合成步态，不缩放脸、衣袖和武器。
const HEMS := {
	5: Vector2i(66,70), 10: Vector2i(61,68), 11: Vector2i(62,71),
	12: Vector2i(62,68), 13: Vector2i(65,71), 14: Vector2i(60,66),
	15: Vector2i(62,67), 16: Vector2i(59,64), 17: Vector2i(61,65),
	18: Vector2i(60,66), 19: Vector2i(64,67), 44: Vector2i(64,67), 46: Vector2i(65,70),
	47: Vector2i(63,66), 48: Vector2i(63,69)
}
const NPC_CYCLE := 1.20
const FRAME_SIZE := Vector2i(128,80)
static var _source: Image
static var _boots: Image
static var _gaits: Dictionary = {}

var role_id: String = "mc_shen"
var sprite: Sprite3D
var name_label: Label3D
var ring_mesh: MeshInstance3D
static var _ring: TorusMesh
static var _shadow: CylinderMesh
var _rest := REST
var _stand: int = FRAMES.mc_shen
var _stride := 0.0
var _in_stride := false
var withdrawing := false
var _dash: Tween
var _march: Tween
var _travel_seconds := 0.0
var _landing: Vector3
var _land_left: bool


func setup(p_role_id: String, display_name: String, label_color: Color = Color(0.96, 0.92, 0.80)) -> void:
	role_id = p_role_id

	if sprite == null:
		sprite = Sprite3D.new()
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sprite.shaded = false
		sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sprite.pixel_size = 0.062
		sprite.position = _rest
		add_child(sprite)

	if role_id == "sang":
		sprite.texture = Shipwright.sheet()
		sprite.hframes = 4
		sprite.vframes = 1
		sprite.frame = 0
		_stand = 0
		sprite.pixel_size = 0.022
		sprite.offset.y = 4
		sprite.flip_h = true
	elif FRAMES.has(role_id):
		sprite.texture = SHEET
		sprite.hframes = 8
		sprite.vframes = 8
		_stand = FRAMES[role_id]
		sprite.frame = _stand
		sprite.pixel_size = 0.022
		sprite.offset.y = 4
		sprite.flip_h = role_id.begins_with("enemy_")
	else:
		sprite.texture = PixelSpriteFactory.get_character_texture(p_role_id)

	if name_label == null:
		name_label = Label3D.new()
		name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		name_label.font = WuxiaTheme.create_cjk_font()
		name_label.font_size = 28
		name_label.outline_size = 8
		name_label.pixel_size = 0.0085
		name_label.position = Vector3(0.0, 2.23, 0.0)
		name_label.no_depth_test = true
		add_child(name_label)

	name_label.text = display_name
	name_label.modulate = label_color

	if ring_mesh == null:
		if not _ring:
			_ring = TorusMesh.new()
			_ring.inner_radius = 0.54
			_ring.outer_radius = 0.60
			_ring.rings = 32
			_ring.ring_segments = 6
			var gold := StandardMaterial3D.new()
			gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			gold.albedo_color = Color("#ffce69")
			_ring.material = gold
			_shadow = CylinderMesh.new()
			_shadow.top_radius = 0.45
			_shadow.bottom_radius = 0.45
			_shadow.height = 0.003
			_shadow.radial_segments = 24
			var ink := StandardMaterial3D.new()
			ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			ink.albedo_color = Color("#130e1a80")
			ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_shadow.material = ink
		var shadow := MeshInstance3D.new()
		shadow.mesh = _shadow
		shadow.scale.z = 0.62
		shadow.position = Vector3(0.04, 0.027, 0.0)
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shadow)
		ring_mesh = MeshInstance3D.new()
		ring_mesh.mesh = _ring
		ring_mesh.position.y = 0.045
		ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring_mesh.visible = false
		add_child(ring_mesh)


# 站立、前踏、回收都绕脚点缩放，不影响街景人物。
func battle_scale(factor: float) -> void:
	_rest = REST * factor
	sprite.position = _rest
	sprite.pixel_size = 0.0235 * factor
	ring_mesh.scale = Vector3.ONE * (0.84 if factor < 1.0 else 1.0)


func set_display_name(new_name: String) -> void:
	if name_label != null and name_label.text != new_name:
		name_label.text = new_name


func set_highlighted(active: bool) -> void:
	if ring_mesh != null and ring_mesh.visible != active:
		ring_mesh.visible = active


func walk(velocity: Vector3, delta: float) -> void:
	if velocity.is_zero_approx():
		if _march:
			return
		_restore_sheet()
		_stride = 0.0
		if sprite.frame != _stand:
			sprite.frame = _stand
		return
	if _march:
		_march.kill()
		_march = null
	# 按实际位移选帧。斜行优先显示侧脸，转弯不会重置步态。
	var cycle := CYCLE_DISTANCE if role_id == "mc_shen" else NPC_CYCLE
	_stride = fmod(_stride + velocity.length() * delta / cycle, 1.0)
	if role_id == "mc_shen":
		_stand = _show_stride(velocity, int(_stride * STEPS))
	else:
		_npc_stride(velocity)


# 每只靴从脚跟着地、重心移过，到后蹬、抬膝、向前伸。另一只脚错开半圈。
# 同一套腿部底稿只绘一次。正向缩短横向步幅，侧向靠触地点后移抵消人物前进。
static func _boot_strip() -> Image:
	var image := Image.create_empty(128 * STEPS, 160, false, Image.FORMAT_RGBA8)
	var steps := [Vector2i(11,75),Vector2i(3,75),Vector2i(-5,75),
			Vector2i(-12,74),Vector2i(-12,70),Vector2i(1,71)]
	var outline := Color("#160f16")
	for row: int in 2:
		for i: int in STEPS:
			for side: int in [-1,1]:
				var phase := (i + (3 if side == -1 else 0)) % STEPS
				var foot: Vector2i = steps[phase]
				var origin := Vector2i(128*i+64,80*row)
				var toe := origin + Vector2i(foot.x if row == 0 else side*5,foot.y)
				var hip := origin + Vector2i(side*4,58)
				var knee := (hip.x + toe.x)*0.5 + (4.0 if row == 0 and phase >= 4 else 1.0)
				var leather := Color("#4b3630") if side == 1 else Color("#302328")
				for y: int in range(hip.y,toe.y-1):
					var t := float(y-hip.y)/(toe.y-2-hip.y)
					var x := roundi(lerpf(lerpf(hip.x,knee,t),lerpf(knee,toe.x,t),t))
					image.fill_rect(Rect2i(x-4,y,8,1),outline)
					image.fill_rect(Rect2i(x-3,y,6,1),leather)
					if y < toe.y-5:
						image.fill_rect(Rect2i(x-2,y,4,1),Color("#686066") if side == 1 else Color("#443d44"))
				var boot := toe - Vector2i(4,3)
				image.fill_rect(Rect2i(boot,Vector2i(11,4)),outline)
				image.fill_rect(Rect2i(boot+Vector2i(1,0),Vector2i(8,3)),leather)
				image.fill_rect(Rect2i(boot+Vector2i(5,1),Vector2i(4,1)),Color("#966d47"))
	return image


static func warm_gaits() -> void:
	Shipwright.sheet()
	# 启动时一次读取人物图集，避免首段走动在渲染帧中回读 GPU。
	for role: String in ["npc_ajiu", "npc_tao", "ally_lu", "enemy_hook"]:
		_gait(FRAMES[role])


static func _gait(pose: int) -> Texture2D:
	if _gaits.has(pose):
		return _gaits[pose]
	if not _source:
		_source = SHEET.get_image()
		if not _source or _source.is_empty():
			_source = null
			return null
		_source.convert(Image.FORMAT_RGBA8)
		_boots = _boot_strip()
	var hem: Vector2i = HEMS[pose]
	var sheet := Image.create_empty(128*STEPS,160,false,Image.FORMAT_RGBA8)
	sheet.blit_rect(_boots,Rect2i(8,0,128*STEPS-16,160),Vector2i(8+hem.x-64,0))
	var cell := Vector2i(pose%8, floori(pose/8.0))*FRAME_SIZE
	for row: int in 2:
		for i: int in STEPS:
			var lift := i%3
			var out := Vector2i(i,row)*FRAME_SIZE
			var crop := Rect2i(cell+Vector2i(0,lift),Vector2i(128,hem.y-lift))
			sheet.blend_rect(_source,crop,out)
			# 陆铮的长枪、桑禾的伞柄越过衣摆，单独保留末端。
			if pose == 12 or pose == 15:
				var tail := Vector2i(82 if pose == 12 else 74,hem.y)
				sheet.blend_rect(_source,Rect2i(cell+tail,Vector2i(10,76-hem.y)),out+tail-Vector2i(0,lift))
	var texture := ImageTexture.create_from_image(sheet)
	_gaits[pose] = texture
	return texture


func _npc_stride(velocity: Vector3) -> void:
	if role_id == "sang":
		if absf(velocity.x) > absf(velocity.z)*0.15:
			sprite.flip_h = velocity.x < 0
		sprite.frame = Shipwright.step(_stride)
		return
	if not _in_stride:
		if sprite.texture != SHEET or not FRAMES.has(role_id):
			return
		var pose: int = _stand if HEMS.has(_stand) else FRAMES[role_id]
		if not HEMS.has(pose):
			return
		var texture := _gait(pose)
		if texture == null:
			return
		sprite.frame = 0
		sprite.hframes = STEPS
		sprite.vframes = 2
		sprite.texture = texture
		_in_stride = true
	if absf(velocity.x) > absf(velocity.z)*0.15:
		sprite.flip_h = velocity.x < 0.0
	var first := STEPS if absf(velocity.z) > absf(velocity.x) else 0
	sprite.frame = first + int(_stride*STEPS)


func _restore_sheet() -> void:
	if not _in_stride:
		return
	sprite.texture = SHEET
	sprite.hframes = 8
	sprite.vframes = 8
	sprite.frame = _stand
	_in_stride = false


# 走街停步保留方向，战斗只借用步态，落地仍须恢复原来的持械架势。
func _show_stride(velocity: Vector3, index: int) -> int:
	var first := RUN_FRONT
	var rest: int = FRAMES.mc_shen
	if absf(velocity.x) >= absf(velocity.z):
		first = RUN_SIDE
		rest = STAND_SIDE
	elif velocity.z < 0.0:
		first = RUN_AWAY
		rest = STAND_BACK
	sprite.flip_h = velocity.x < 0.0
	sprite.frame = first + index
	return rest


# 战棋路径不含起点。格心交替落左、右脚，影子和选中圈始终贴着地面。
func march(points: Array[Vector3], seconds_per_cell: float, hammer_at: float = -1.0) -> void:
	var repairing := role_id == "sang" and hammer_at >= 0
	if (points.is_empty() and not repairing) or withdrawing:
		return
	if _march:
		_march.kill()
		_march = null
	_stop_dash()
	_travel_seconds = 0.0
	_landing = global_position if points.is_empty() else points.back()
	_land_left = sprite.flip_h
	if repairing:
		# 落锤后再换到下一个轮销。重试或切场销毁人物时，这段动作一并取消。
		_march = create_tween()
		_march.finished.connect(_land)
		_march.tween_interval(maxf(0,hammer_at-0.04))
		_march.tween_callback(sprite.set_flip_h.bind(true))
		_march.tween_callback(sprite.set_frame.bind(Shipwright.HAMMER))
		_march.tween_interval(0.16)
		_march.tween_callback(sprite.set_frame.bind(0))
		_travel_seconds = hammer_at+0.12
	var origin := global_position
	var phase := _stride
	for point: Vector3 in points:
		var step := point - origin
		if step.is_zero_approx():
			continue
		if absf(step.x) > absf(step.z)*0.15:
			_land_left = step.x < 0.0
		if seconds_per_cell > 0.0:
			var cycles := 0.5 if role_id == "mc_shen" else minf(step.length()/NPC_CYCLE,seconds_per_cell*3.5)
			if not _march:
				_march = create_tween()
				_march.finished.connect(_land)
				_march_step(0.0, origin, step, phase, cycles)
			_travel_seconds += seconds_per_cell
			_march.tween_method(_march_step.bind(origin, step, phase, cycles), 0.0, 1.0, seconds_per_cell)
			phase = fmod(phase+cycles,1.0)
		origin = point
	if not _march:
		_land()


func _march_step(t: float, origin: Vector3, step: Vector3, phase: float, cycles: float) -> void:
	# 蹬地加速，收步时减速；跨格不顿住。只升降人物，不移动头顶标签。
	var progress := t - 0.035 * sin(TAU * t)
	global_position = origin + step * progress
	_stride = fmod(phase+cycles*progress,1.0)
	if role_id == "mc_shen":
		_show_stride(step, int(_stride*STEPS))
	else:
		_npc_stride(step)


# 击退随命中滑出，不转身跑步。
func recoil(point: Vector3, after: float) -> void:
	finish_march()
	_landing = point
	_land_left = sprite.flip_h
	_travel_seconds = after + 0.14
	_march = create_tween()
	_march.finished.connect(_land)
	_march.tween_interval(after)
	_march.tween_property(self,"global_position",point,0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func travel_left() -> float:
	return maxf(0.0,_travel_seconds-_march.get_total_elapsed_time()) if _march else 0.0


func marching() -> bool:
	return _march != null


func finish_march() -> void:
	if _march:
		_march.kill()
		_land()
	elif _in_stride:
		# 外部驱动 walk 的人物也能直接转入出招或击退，不能把攻击帧写进步态小图。
		_restore_sheet()
		_stride = 0.0


func _land() -> void:
	_march = null
	_stride = 0.0
	global_position = _landing
	_restore_sheet()
	if sprite.texture == SHEET or role_id == "sang":
		sprite.position = _rest
		sprite.frame = _stand
		sprite.flip_h = _land_left


func face_partner(on_left: bool) -> void:
	if role_id == "mc_shen":
		_stand = STAND_SIDE
		sprite.frame = _stand
	sprite.flip_h = on_left


func inn_gesture(active: bool) -> void:
	if _in_stride:
		return
	if role_id == "mc_shen":
		sprite.frame = GIVE if active else _stand
	elif role_id == "npc_tao":
		sprite.frame = REACH if active else _stand


func set_stance(pose: int) -> void:
	_stand = pose
	if not _in_stride:
		sprite.frame = pose


func _stop_dash() -> void:
	if _dash != null:
		_dash.kill()
		_dash = null
	if sprite.texture == SHEET or role_id == "sang":
		sprite.position = _rest
		sprite.frame = _stand


func lunge(heading: Vector3, delay: float, windup: float, healing: bool) -> void:
	if withdrawing:
		return
	_stop_dash()
	var poses: Array = STRIKES.get(role_id, [_stand, _stand, _stand])
	if role_id == "ally_lu" and _stand == SABER:
		poses = [49, 50, 49]
	if healing:
		var pose := PRAY if role_id == "ally_su" else 43
		poses = [pose, pose, pose]
	var reach := 0.65 if _rest != REST else 0.53
	if healing or role_id == "enemy_crossbow":
		reach = 0.0
	elif role_id in ["ally_su", "ally_lu"]:
		reach = 0.28
	_dash = create_tween()
	_dash.tween_interval(maxf(delay,travel_left()))
	_dash.tween_callback(func() -> void:
		finish_march()
		if absf(heading.x) > 0.001:
			sprite.flip_h = heading.x < 0.0
		sprite.frame = poses[0]
	)
	# 与 BattleFeedback 的落点一致，出剑、命中、收势不占回合时钟。
	# 后撤蓄力、蹬地送刃。命中时短暂停在最远处，随后回到格心。
	_dash.tween_property(sprite, "position", _rest - heading * 0.10 + Vector3.DOWN * 0.04, windup * 0.34)
	_dash.tween_property(sprite, "position", _rest + heading * reach, windup * 0.66).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_dash.tween_callback(sprite.set_frame.bind(poses[1]))
	_dash.tween_interval(0.10)
	_dash.tween_callback(sprite.set_frame.bind(poses[2]))
	_dash.tween_property(sprite, "position", _rest, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_dash.tween_callback(sprite.set_frame.bind(_stand))


func withdraw(delay: float) -> void:
	if withdrawing:
		return
	withdrawing = true
	name_label.visible = false
	var exit := create_tween()
	exit.tween_interval(maxf(delay,travel_left()))
	exit.tween_callback(func() -> void:
		finish_march()
		_stop_dash()
		if role_id == "enemy_bearer":
			sprite.frame = DROP_CASE
	)
	exit.tween_interval(0.13)
	exit.tween_property(sprite, "modulate:a", 0.0, 0.10)
	exit.tween_callback(func() -> void:
		withdrawing = false
		hide()
	)
