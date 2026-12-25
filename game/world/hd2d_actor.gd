class_name Hd2dActor
extends Node3D

## HD-2D 像素纸片人角色节点（Fixed-Y Billboard + Nearest + AlphaCut 投射阴影）。

var role_id: String = "mc_shen"
var sprite: Sprite3D
var name_label: Label3D
var ring_mesh: MeshInstance3D
var _bob_phase: float = 0.0


func setup(p_role_id: String, display_name: String, label_color: Color = Color(0.96, 0.92, 0.80)) -> void:
	role_id = p_role_id
	_bob_phase = float(abs(p_role_id.hash() % 100)) * 0.06

	if sprite == null:
		sprite = Sprite3D.new()
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sprite.shaded = true
		sprite.pixel_size = 0.062
		sprite.position = Vector3(0.0, 0.88, 0.0)
		add_child(sprite)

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
		var torus: CylinderMesh = CylinderMesh.new()
		torus.top_radius = 0.62
		torus.bottom_radius = 0.62
		torus.height = 0.04
		ring_mesh.mesh = torus
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color(0.92, 0.78, 0.42, 0.65)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled = true
		mat.emission = Color(0.92, 0.74, 0.32)
		mat.emission_energy_multiplier = 1.2
		ring_mesh.material_override = mat
		ring_mesh.position = Vector3(0.0, 0.03, 0.0)
		ring_mesh.visible = false
		add_child(ring_mesh)


func set_display_name(new_name: String) -> void:
	if name_label != null:
		name_label.text = new_name


func set_highlighted(active: bool) -> void:
	if ring_mesh != null:
		ring_mesh.visible = active


func _process(delta: float) -> void:
	_bob_phase += delta * 2.4
	if sprite != null:
		sprite.position.y = 0.88 + sin(_bob_phase) * 0.035
