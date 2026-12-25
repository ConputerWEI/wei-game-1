extends Node3D
## 雁回渡的乌篷船。局部 +Z 为船头，水线 y=0。明暗烘入顶点，整船单个表面。
## 各横断面依次为半宽、舷高、纵向位置，首尾抬升，船腰稍宽。
const SECTIONS := [
	Vector3(0.26, 0.49, -2.23), Vector3(0.52, 0.41, -1.87),
	Vector3(0.68, 0.35, -1.35), Vector3(0.75, 0.32, -0.62),
	Vector3(0.76, 0.32, 0.25), Vector3(0.70, 0.34, 0.94),
	Vector3(0.58, 0.38, 1.48), Vector3(0.38, 0.45, 1.92),
	Vector3(0.12, 0.54, 2.25),
]
const INK := Color("#261d1b")
const EDGE := Color("#a67546")
const FIBER := Color("#c59a5e")
const RED := Color("#bd3c29")
const ARCH_STEPS := 12

static var _boat: ArrayMesh
var _points := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func _ready() -> void:
	if _boat == null:
		_hull()
		_canopy()
		_fittings()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _points
		arrays[Mesh.ARRAY_COLOR] = _colors
		arrays[Mesh.ARRAY_INDEX] = _indices
		_boat = ArrayMesh.new()
		_boat.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		_boat.surface_set_material(0, mat)
		_points.clear()
		_colors.clear()
		_indices.clear()
	var hull := MeshInstance3D.new()
	hull.mesh = _boat
	hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hull)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	var n := _points.size()
	_points.append_array(PackedVector3Array([a, b, c, d]))
	_colors.append_array(PackedColorArray([tint, tint, tint, tint]))
	_indices.append_array(PackedInt32Array([n, n + 1, n + 2, n, n + 2, n + 3]))


# 横板和杆件的上面、侧面与端面。
func _beam(a: Vector3, b: Vector3, width: float, depth: float, tint: Color) -> void:
	var v := (b - a).cross(Vector3.UP).normalized() * width * 0.5
	var h := Vector3.UP * depth
	_quad(a - v, b - v, b + v, a + v, tint)
	_quad(a + v, b + v, b + v - h, a + v - h, tint.darkened(0.38))
	_quad(a - v, b - v, b - v - h, a - v - h, tint.darkened(0.48))
	_quad(b - v, b + v, b + v - h, b - v - h, tint.darkened(0.33))


func _hull() -> void:
	for i: int in range(SECTIONS.size() - 1):
		var back: Vector3 = SECTIONS[i]
		var fore: Vector3 = SECTIONS[i + 1]
		# 下缘与水面的交界，右侧留一段青黑的船影。
		var s := Vector3(0.12, 0.008, 0.065)
		var x1 := Vector3(back.x + 0.07, 0, 0)
		var x2 := Vector3(fore.x + 0.07, 0, 0)
		var z1 := s + Vector3(0, 0, back.z)
		var z2 := s + Vector3(0, 0, fore.z)
		_quad(z1 - x1, z1 + x1, z2 + x2, z2 - x2, Color("#20383a"))
		for side: int in [-1, 1]:
			var a := Vector3(back.x * side, back.y, back.z)
			var b := Vector3(fore.x * side, fore.y, fore.z)
			var low_a := Vector3(a.x * 0.73, -0.03, a.z)
			var low_b := Vector3(b.x * 0.73, -0.03, b.z)
			var seam_a := a.lerp(low_a, 0.42)
			var seam_b := b.lerp(low_b, 0.42)
			_quad(seam_a, seam_b, low_b, low_a, INK)
			_quad(a, b, seam_b, seam_a, Color("#533425"))
			_beam(a, b, 0.067, 0.055, EDGE)
		# 纵向铺板。篷下舱底压暗，船头随舷线微抬。
		for j: int in range(6):
			var left := (j - 3.0) / 3.0
			var right := (j - 2.0) / 3.0
			var plank := Color("#805136") if j % 2 == 0 else Color("#72462e")
			var a := Vector3(0, back.y - 0.13, back.z)
			var b := Vector3(0, fore.y - 0.13, fore.z)
			var w1 := Vector3(back.x * (1.0 - 0.27 * 0.13 / (back.y + 0.03)), 0, 0)
			var w2 := Vector3(fore.x * (1.0 - 0.27 * 0.13 / (fore.y + 0.03)), 0, 0)
			_quad(a + w1 * left, b + w2 * left, b + w2 * right, a + w1 * right, plank.darkened(0.48) if i in [2, 3] else plank)
	for end: Vector3 in [SECTIONS.front(), SECTIONS.back()]:
		var a := Vector3(-end.x, end.y, end.z)
		_quad(a, end, Vector3(end.x * 0.73, -0.03, end.z), Vector3(-end.x * 0.73, -0.03, end.z), INK)
		_beam(a, end, 0.08, 0.08, EDGE)


func _arch(index: int, z: float, offset: float = 0.0) -> Vector3:
	var angle := PI * index / ARCH_STEPS
	return Vector3((0.66 + offset) * cos(angle), 0.42 + (0.73 + offset) * sin(angle), z)


func _canopy() -> void:
	# 乌油竹篾，篷口竹圈略高于油布，脊部受光。
	const WEAVE := [Color("#313331"), Color("#44453c"), Color("#555446"), Color("#65604d")]
	for i: int in range(ARCH_STEPS):
		var grade := clampi(5 - absi(6 - i), 0, 3)
		for j: int in range(4):
			var z := -1.40 + j * 0.42
			var shade: Color = WEAVE[grade]
			if (i + j) % 2 == 0:
				shade = shade.darkened(0.10)
			_quad(_arch(i, z), _arch(i + 1, z), _arch(i + 1, z + 0.42), _arch(i, z + 0.42), shade)
		for j: int in range(5):
			var z := -1.40 + j * 0.42
			var edge := j == 0 or j == 4
			var w := 0.029 if edge else 0.015
			_quad(_arch(i, z - w, 0.013), _arch(i + 1, z - w, 0.013), _arch(i + 1, z + w, 0.013), _arch(i, z + w, 0.013), EDGE if edge else Color("#94754d"))
	for side: int in [-1, 1]:
		_beam(Vector3(0.66 * side, 0.435, -1.44), Vector3(0.66 * side, 0.435, 0.32), 0.084, 0.13, Color("#634127"))


func _fittings() -> void:
	# 两块横座、艄板。
	for z: float in [-1.73, -0.42, 0.74]:
		var span := 0.54 if z < -1.0 else 0.70
		_beam(Vector3(-span, 0.388, z), Vector3(span, 0.388, z), 0.24, 0.075, Color("#a16b3e"))
	# 麻绳盘在前舱，绳头系在左舷。
	for i: int in range(32):
		var t := i * TAU / 12.0
		var r := 0.06 + 0.005 * i
		var a := Vector3(-0.18 + r * cos(t), 0.27, 1.32 + r * sin(t))
		var b := Vector3(-0.18 + (r + 0.005) * cos(t + TAU / 12), 0.27, 1.32 + (r + 0.005) * sin(t + TAU / 12))
		_beam(a, b, 0.041, 0.026, FIBER if i % 3 != 0 else EDGE)
	_beam(Vector3(-0.28, 0.27, 1.50), Vector3(-0.51, 0.43, 1.60), 0.032, 0.025, FIBER)
	# 右舷压桨，桨叶贴水。朱布结从左侧系缆处垂下。
	_beam(Vector3(0.20, 0.625, 0.30), Vector3(0.91, 0.20, 1.74), 0.066, 0.052, FIBER)
	_beam(Vector3(0.89, 0.21, 1.70), Vector3(1.12, 0.054, 2.19), 0.175, 0.058, EDGE)
	_beam(Vector3(-0.54, 0.46, 1.56), Vector3(-0.50, 0.46, 1.65), 0.15, 0.10, RED)
	_beam(Vector3(-0.55, 0.46, 1.62), Vector3(-0.70, 0.25, 1.79), 0.10, 0.016, RED)
	_beam(Vector3(-0.51, 0.44, 1.62), Vector3(-0.47, 0.22, 1.94), 0.078, 0.016, RED.darkened(0.15))
