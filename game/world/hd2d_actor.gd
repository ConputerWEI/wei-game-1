class_name Hd2dActor
extends Node3D

## 全部动作共用一张无 mipmap 图集。每格 128×80，脚底基准线为 76。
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

var role_id: String = "mc_shen"
var sprite: Sprite3D
var name_label: Label3D
var ring_mesh: MeshInstance3D
static var _ring: TorusMesh
static var _shadow: CylinderMesh
var _stand: int = FRAMES.mc_shen
var _stride := 0.0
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
		sprite.position = REST
		add_child(sprite)

	if FRAMES.has(role_id):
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


func set_display_name(new_name: String) -> void:
	if name_label != null and name_label.text != new_name:
		name_label.text = new_name


func set_highlighted(active: bool) -> void:
	if ring_mesh != null and ring_mesh.visible != active:
		ring_mesh.visible = active


func walk(velocity: Vector3, delta: float) -> void:
	if velocity.is_zero_approx():
		_stride = 0.0
		if sprite.frame != _stand:
			sprite.frame = _stand
		return
	# 按实际位移选帧。斜行优先显示侧脸，转弯不会重置步态。
	_stride = fmod(_stride + velocity.length() * delta, CYCLE_DISTANCE)
	_stand = _show_stride(velocity, int(_stride * STEPS / CYCLE_DISTANCE))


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
func march(points: Array[Vector3], seconds_per_cell: float) -> void:
	if points.is_empty() or withdrawing:
		return
	if _march:
		_march.kill()
		_march = null
	_stop_dash()
	_travel_seconds = 0.0
	_landing = points.back()
	_land_left = sprite.flip_h
	var origin := global_position
	var foot := 0
	for point: Vector3 in points:
		var step := point - origin
		if step.is_zero_approx():
			continue
		if not is_zero_approx(step.x):
			_land_left = step.x < 0.0
		if seconds_per_cell > 0.0:
			if not _march:
				_march = create_tween()
				_march.finished.connect(_land)
				_march_step(0.0, origin, step, foot)
			_travel_seconds += seconds_per_cell
			_march.tween_method(_march_step.bind(origin, step, foot), 0.0, 1.0, seconds_per_cell)
		origin = point
		foot = 1 - foot
	if not _march:
		_land()


func _march_step(t: float, origin: Vector3, step: Vector3, foot: int) -> void:
	# 蹬地加速，收步时减速；跨格不顿住。只升降人物，不移动头顶标签。
	var progress := t - 0.035 * sin(TAU * t)
	global_position = origin + step * progress
	if sprite.texture != SHEET:
		return
	if role_id == "mc_shen":
		_show_stride(step, int((foot + t) * STEPS * 0.5) % STEPS)
		return
	if not is_zero_approx(step.x):
		sprite.flip_h = step.x < 0.0
	var lift := sin(PI * t)
	var sway := 0.044 if foot == 0 else -0.044
	sprite.position = REST + Vector3(sway, 0.095, 0.0) * lift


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


func _land() -> void:
	_march = null
	global_position = _landing
	if sprite.texture == SHEET:
		sprite.position = REST
		sprite.frame = _stand
		sprite.flip_h = _land_left


func face_partner(on_left: bool) -> void:
	_stand = STAND_SIDE
	sprite.frame = _stand
	sprite.flip_h = on_left


func inn_gesture(active: bool) -> void:
	if role_id == "mc_shen":
		sprite.frame = GIVE if active else _stand
	elif role_id == "npc_tao":
		sprite.frame = REACH if active else _stand


func set_stance(pose: int) -> void:
	_stand = pose
	sprite.frame = pose


func _stop_dash() -> void:
	if _dash != null:
		_dash.kill()
		_dash = null
	if sprite.texture == SHEET:
		sprite.position = REST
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
	var reach := 0.53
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
	_dash.tween_property(sprite, "position", REST + heading * reach, windup).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_dash.tween_callback(sprite.set_frame.bind(poses[1]))
	_dash.tween_interval(0.10)
	_dash.tween_callback(sprite.set_frame.bind(poses[2]))
	_dash.tween_property(sprite, "position", REST, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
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
