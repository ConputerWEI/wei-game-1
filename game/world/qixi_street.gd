extends Node3D
## 透视地面 + 分层的固定朝向布景。店铺、树木共用两张图集，不在运行时裁图。
const SHOPS := preload("res://world/shops.png")
const GARDEN := preload("res://world/garden.png")
const STONE := preload("res://world/stone.png")
const PAVING := preload("res://world/courtyard.gdshader")
const WILLOW := 0
const BAMBOO := 1
const MAPLE := 2
const WALL := 3
const GATE := 4
const STALL := 5
const CART := 6
const ROCK := 7
const FENCE := 8
const GARDEN_RECTS := [
	Rect2(0, 7, 421, 398), Rect2(424, 6, 397, 400), Rect2(822, 7, 432, 399),
	Rect2(0, 473, 416, 341), Rect2(419, 414, 416, 405), Rect2(836, 439, 418, 380),
	Rect2(0, 888, 412, 304), Rect2(415, 897, 413, 279), Rect2(832, 896, 422, 266)
]
const SHOP_RECTS := [
	Rect2(9, 1, 748, 506), Rect2(785, 110, 732, 392),
	Rect2(29, 527, 713, 470), Rect2(773, 528, 748, 475)
]
const COOL := Color(0.70, 0.79, 0.84)
const DUSK := Color(0.54, 0.63, 0.71)
const SHADE := Color(0.42, 0.51, 0.57)
var signs: Array[Label3D] = []
var stall: Sprite3D
var east: Node3D
const House := preload("res://world/street_house.gd")
var _foreground: Array[House] = []
var _near_props: Array[Sprite3D] = []
var _hidden_signs: Array[float] = []
static var _shadow_mat: StandardMaterial3D


func build() -> void:
	var floor_mesh := MeshInstance3D.new()
	var ground := PlaneMesh.new()
	ground.size = Vector2(62, 50)
	var paving := ShaderMaterial.new()
	paving.shader = PAVING
	paving.set_shader_parameter("blocks", STONE)
	ground.material = paving
	floor_mesh.mesh = ground
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_mesh)
	# 街北檐后。非透明裁剪避免多层树冠互相穿透。
	for i in range(11):
		var kind: int = [BAMBOO, WILLOW, BAMBOO, MAPLE][i % 4]
		_prop(kind, -26.0 + 5.2*i, -10.0 - (i%3), 7.8 + i%3, DUSK, i%2 == 0)
	for i in range(10):
		_prop(WALL, -22.5 + i*5, -6.25, 5.35, COOL, i%2 == 0)
	_prop(BAMBOO, -17.2, -4.5, 6.3, COOL)
	_prop(WILLOW, -13.9, -5.8, 7.8, COOL)
	_prop(MAPLE, -8.2, -5.6, 6.6)
	_prop(BAMBOO, -4.9, -6.58, 4.7, COOL)
	_prop(WILLOW, 5.7, -6.3, 8.3)
	_prop(MAPLE, 11.5, -6.54, 5.6)
	_prop(BAMBOO, 16.5, -5.4, 7.1, COOL)
	# 保持主街视线通畅。南街铺面在两翼，不能挡住路中央的交互点。
	_shop(0, "陶记客栈", 0.0, -3.45, 9.25)
	_shop(1, "镇外驿站", 8.2, -3.57, 7.45)
	_shop(2, "许氏医馆", 10.9, 8.5, 6.5)
	_shop(3, "周氏铁匠铺", -12.9, 8.5, 6.4)
	_lanterns()
	_prop(GATE, -11.6, -3.05, 4.8)
	_sign("青溪镇", Vector3(-11.6, 2.93, -3.0), 0.009)
	_prop(GATE, 14.2, -3.1, 4.6)
	_prop(CART, -8.6, -1.95, 2.35)
	_prop(ROCK, -14.6, -1.2, 2.45)
	_prop(ROCK, -3.95, -2.55, 1.84)
	_prop(ROCK, 4.3, -2.71, 1.56, COOL)
	_prop(CART, 11.85, -1.42, 2.54, COOL, true)
	stall = _prop(STALL, -6.22, -2.5, 3.47)
	east = _prop(FENCE, 13.65, 1.6, 2.15)
	_sign("出镇 → 竹林", Vector3(13.2, 1.65, 1.6), 0.009)
	for side: int in [-1, 1]:
		_prop(BAMBOO, 17.8*side, -1.0, 6.1, COOL)
		_prop(WILLOW, 18.5*side, 4.6, 7.1, COOL)
		_prop(ROCK, 15.8*side, 4.2, 2.85, COOL)
		_prop(BAMBOO, 17.0*side, 8.9, 5.0, SHADE)
	# 低矮前景沿两处空隙摆放，战后医馆与铁铺的姓名留空。
	_prop(FENCE, -1.32, 5.48, 2.75, COOL, true)
	_prop(ROCK, -0.37, 5.93, 1.74, COOL)
	_prop(CART, -8.15, 6.94, 2.04, COOL)
	_prop(ROCK, 6.85, 7.65, 1.72)
	for i in range(10):
		_prop(FENCE, -18.0+i*3.92, 11.55, 4.0, DUSK, i%2 != 0)
		_prop(BAMBOO if i%2 else WILLOW, -19.0+i*4.3, 15.65, 3.75, SHADE, i%2 != 0)


func _lanterns() -> void:
	# 按图集中的灯芯布点，共用一张无纹理网格，不开实时光照和阴影。
	var lights := MultiMesh.new()
	lights.transform_format = MultiMesh.TRANSFORM_3D
	var plane := QuadMesh.new()
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://world/lamplight.gdshader")
	plane.material = glow
	lights.mesh = plane
	var centers: Array[Vector3] = [
		Vector3(-1.66,2.30,-3.28), Vector3(1.86,2.30,-3.28),
		Vector3(-0.96,1.88,-3.33), Vector3(1.07,1.88,-3.33),
		Vector3(7.47,1.65,-3.52), Vector3(9.17,1.65,-3.52),
		Vector3(-13.12,2.24,-3.0), Vector3(-10.10,2.24,-3.0)]
	lights.instance_count = centers.size()
	for i in centers.size():
		var k := 2.05 if i < 2 or i >= 6 else 1.28
		lights.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3(k,k,1)),centers[i]))
	var row := MultiMeshInstance3D.new()
	row.multimesh = lights
	row.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(row)


func _piece(tex: Texture2D, rect: Rect2, x: float, z: float, width: float, tint: Color) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.region_enabled = true
	sp.region_rect = rect
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.pixel_size = width / rect.size.x
	sp.offset.y = rect.size.y * 0.5
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.alpha_scissor_threshold = 0.48
	sp.modulate = tint * Color(0.89, 0.88, 0.87)
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.position = Vector3(x, 0, z)
	add_child(sp)
	if z > -6.0 and z < 10.0:
		_shadow(x, z, width)
	return sp


func _prop(frame: int, x: float, z: float, width: float, tint: Color = Color.WHITE, flip: bool = false) -> Sprite3D:
	var prop := _piece(GARDEN, GARDEN_RECTS[frame], x, z, width, tint)
	prop.flip_h = flip
	if frame in [STALL, CART, FENCE, ROCK, GATE] and z > -3.0 and z < 10.0:
		_near_props.append(prop)
	return prop


func _shop(frame: int, title: String, x: float, z: float, width: float) -> void:
	var house := House.new()
	add_child(house)
	house.position = Vector3(x,0,z)
	var rect: Rect2 = SHOP_RECTS[frame]
	house.build(SHOPS, rect, frame, width)
	if frame >= 2:
		_foreground.append(house)
	var h := width * rect.size.y / rect.size.x
	_sign(title, Vector3(x,h * (0.57 if frame == 0 else 0.65),z+0.13),0.007)


func _sign(title: String, at: Vector3, size: float) -> void:
	var label := Label3D.new()
	label.text = title
	label.font = WuxiaTheme.create_cjk_font()
	label.font_size = 38
	label.outline_size = 11
	label.modulate = Color("#ffe5a7")
	label.outline_modulate = Color("#21120f")
	label.pixel_size = size
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)
	signs.append(label)


func clear_view(player: Vector3) -> void:
	_hidden_signs.clear()
	for house: House in _foreground:
		var dx := absf(player.x - house.position.x)
		# 三维屋脊仍在人物与镜头之间，跨过基脚也不能突然恢复。
		var opacity := smoothstep(3.54,5.32,dx)
		house.set_fade(opacity)
		if opacity < 0.6:
			_hidden_signs.append(house.position.x)
	for prop: Sprite3D in _near_props:
		var size := prop.region_rect.size * prop.pixel_size
		var dz := prop.position.z - player.z
		var y := 0.34 + dz * (8.6 - 0.34) / 11.4
		var cover := 1.0 - smoothstep(size.y*0.62,size.y,y)
		cover *= 1.0 - smoothstep(size.x*0.4,size.x*0.6+0.48,absf(player.x-prop.position.x))
		prop.transparency = 0.87 * cover if dz >= 0.0 else 0.0


func sign_visible(label: Label3D) -> bool:
	return not label.position.x in _hidden_signs


func _shadow(x: float, z: float, width: float) -> void:
	if not _shadow_mat:
		var fade := Gradient.new()
		fade.colors = PackedColorArray([Color("12111de0"), Color("12111d8a"), Color("12111d00")])
		fade.offsets = PackedFloat32Array([0.0, 0.47, 1.0])
		var mask := GradientTexture2D.new()
		mask.width = 64
		mask.height = 64
		mask.gradient = fade
		mask.fill = GradientTexture2D.FILL_RADIAL
		mask.fill_from = Vector2(0.5, 0.5)
		mask.fill_to = Vector2(1.0, 0.5)
		_shadow_mat = StandardMaterial3D.new()
		_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_mat.albedo_texture = mask
	var plane := PlaneMesh.new()
	plane.size = Vector2(width * 1.28, width * 0.49)
	var mark := MeshInstance3D.new()
	mark.position = Vector3(x+width*0.06, 0.012, z)
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.mesh = plane
	mark.material_override = _shadow_mat
	add_child(mark)


func riverbank() -> void:
	# 渡口边界，所有树根与礁石均位于棋盘外。两岸使用同一套资源。
	var ground := PlaneMesh.new()
	ground.size = Vector2(40, 28)
	var dark := StandardMaterial3D.new()
	dark.albedo_texture = preload("res://world/bank.png")
	dark.uv1_scale = Vector3(3, 2, 1)
	dark.albedo_color = Color("#525a60")
	var turf := MeshInstance3D.new()
	turf.mesh = ground
	turf.position.y = -0.19
	turf.material_override = dark
	add_child(turf)
	for side: int in [-1,1]:
		for i in range(5):
			_prop(BAMBOO if i%2 == 0 else WILLOW, (12.7 + 0.4 * (i%2)) * side, -7.0 + 3.2*i, 4.7, SHADE, side > 0)
			_prop(ROCK, 11.3 * side, -5.2 + 2.6*i, 2.7, COOL, i%2 == 0)
		_prop(FENCE, 8.6 * side, -7.1, 4.3, DUSK)
		_prop(MAPLE, 7.7 * side, -8.8, 6.3, DUSK)


func landing() -> void:
	# 仅对话时显示。棋盘和行动范围不受岸边景物影响。
	for side: int in [-1, 1]:
		_prop(BAMBOO, 8.8*side, 0.2, 5.1, COOL, side > 0)
		_prop(ROCK, 8.0*side, 1.0, 3.2, COOL, side < 0)
		_prop(WILLOW, 10.1*side, 4.3, 5.6, SHADE, side > 0)
		_prop(FENCE, 8.9*side, 4.6, 3.9, COOL)
	_prop(MAPLE, -6.9, -4.35, 5.0)
	_prop(BAMBOO, -4.6, -6.8, 5.0, DUSK)
	_prop(FENCE, -5.35, -4.76, 3.9, COOL)
	_prop(ROCK, -5.3, -4.08, 1.97)
	_prop(ROCK, -1.2, -5.46, 2.6, COOL)
	_prop(WILLOW, 0.8, -6.4, 6.3, COOL)
	_prop(FENCE, 0.4, -5.24, 3.7)
	_prop(ROCK, 1.73, -4.8, 1.8, COOL, true)
	_prop(ROCK, 5.87, -8.5, 2.8, DUSK)
	_prop(BAMBOO, 7.7, -4.42, 5.5, COOL)
	_prop(ROCK, 6.63, -3.7, 2.25)
	_prop(ROCK, 6.58, -1.8, 1.3, COOL, true)
	_prop(ROCK, 6.64, 2.8, 1.93)
	_prop(ROCK, 1.78, 4.06, 1.48, COOL)
	_prop(FENCE, -3.15, 5.13, 3.85, COOL, true)
	_prop(ROCK, -5.2, 5.5, 2.54, DUSK)


func workshop() -> void:
	# 破围关以石院和北墙货车作边界，保持十二列战棋可点击。
	for i in range(5):
		_prop(WALL,-10.4+i*5.2,-7.1,5.3,COOL)
	for side: int in [-1,1]:
		_prop(CART,11.2*side,1.4,3.1,COOL,side<0)
		_prop(CART,7.3*side,-6.95,3.2,COOL,side>0)
		_prop(FENCE,11.35*side,4.3,2.8,DUSK)
	_prop(GATE,0,-7.21,5.1)
