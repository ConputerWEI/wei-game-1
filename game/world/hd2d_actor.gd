class_name Hd2dActor
extends Node3D

## 地图与战斗共用同一张 32 像素角色图集，待机时不轮询场景。
const SHEET := preload("res://world/travellers.png")
const FRAMES := {
	"mc_shen": 4, "npc_tao": 5, "clue_umbrella": 7, "npc_chen": 8,
	"npc_ajiu": 10, "ally_su": 11, "ally_lu": 12, "npc_xu": 13, "npc_zhou": 14,
	"npc_qin": 15, "enemy_bearer": 16, "enemy_hook": 17, "enemy_crossbow": 18
}
const STRIDE := [0, 2, 1, 2]

var role_id: String = "mc_shen"
var sprite: Sprite3D
var name_label: Label3D
var ring_mesh: MeshInstance3D
static var _ring: CylinderMesh
var _stride := 0.0
var withdrawing := false
var _dash: Tween


func setup(p_role_id: String, display_name: String, label_color: Color = Color(0.96, 0.92, 0.80)) -> void:
	role_id = p_role_id

	if sprite == null:
		sprite = Sprite3D.new()
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sprite.shaded = false
		sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sprite.pixel_size = 0.062
		sprite.position = Vector3(0.0, 0.88, 0.0)
		add_child(sprite)

	if FRAMES.has(role_id):
		sprite.texture = SHEET
		sprite.hframes = 5
		sprite.vframes = 4
		sprite.frame = FRAMES[role_id]
		sprite.pixel_size = 0.052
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
		name_label.position = Vector3(0.0, 2.02, 0.0)
		name_label.no_depth_test = true
		add_child(name_label)

	name_label.text = display_name
	name_label.modulate = label_color

	if ring_mesh == null:
		ring_mesh = MeshInstance3D.new()
		if not _ring:
			_ring = CylinderMesh.new()
			_ring.top_radius = 0.62
			_ring.bottom_radius = 0.62
			_ring.height = 0.04
			_ring.radial_segments = 24
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.92, 0.78, 0.42, 0.65)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.emission_enabled = true
			mat.emission = Color(0.92, 0.74, 0.32)
			mat.emission_energy_multiplier = 1.2
			_ring.material = mat
		ring_mesh.mesh = _ring
		ring_mesh.position = Vector3(0.0, 0.03, 0.0)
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
		sprite.frame = FRAMES.mc_shen
		sprite.flip_h = false
		return
	_stride += delta
	sprite.frame = STRIDE[int(_stride * 8.0) % 4]
	if velocity.x != 0:
		sprite.flip_h = velocity.x < 0


func lunge(heading: Vector3, delay: float) -> void:
	if _dash != null:
		_dash.kill()
	var rest := Vector3(0.0, 0.88, 0.0)
	_dash = create_tween()
	_dash.tween_interval(delay)
	_dash.tween_property(sprite, "position", rest + heading * 0.53, 0.075).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_dash.tween_interval(0.045)
	_dash.tween_property(sprite, "position", rest, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func withdraw(delay: float) -> void:
	withdrawing = true
	name_label.visible = false
	var exit := create_tween()
	exit.tween_interval(delay + 0.055)
	exit.tween_property(sprite, "scale", Vector3(0.95, 0.75, 1.0), 0.08)
	exit.tween_callback(func() -> void:
		withdrawing = false
		hide()
	)
