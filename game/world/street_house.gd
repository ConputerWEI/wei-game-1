extends Node3D
## 青溪镇四间街屋。保留原店铺图集的外轮廓及像素坐标，在檐、瓦坡、屋脊处分带折起。
## 局部 +Z 朝街道；门面略收在檐下。每座房子一个 ArrayMesh，房体与接地影各一面材质。

# shops.png 全图坐标：前檐行、脊行、两侧墙柱和斜山尖的位置。
const EAVES := [112, 258, 688, 691]
const RIDGES := [35, 145, 573, 567]
const POSTS := [Vector2(126, 639), Vector2(891, 1441), Vector2(107, 665), Vector2(853, 1442)]
const PEAKS := [Vector2(207, 568), Vector2(950, 1373), Vector2(151, 618), Vector2(906, 1389)]
# 帘下、圆拱、药柜、火塘的门洞。台阶从上往下依次记录踏面与立面交界的像素行。
const DOORS := [Rect2(282,348,211,105), Rect2(1113,340,98,108),
		Rect2(314,798,151,142), Rect2(992,744,315,204)]
const STAIRS := [Vector2(217,561), Vector2(1074,1264), Vector2(249,522), Vector2(964,1292)]
const STEPS := [[460,470,474,485,490,503], [455,466,470,480,485,497],
		[947,958,962,974,978,992], [955,966,970,981,985,999]]
const PLASTER := Rect2(1398, 306, 29, 74)
const BRICK := Rect2(961, 421, 41, 45)
const TIMBER := Rect2(157, 397, 70, 23)
const POST := Rect2(106, 319, 10, 74)
const WINDOW := Rect2(1319, 319, 78, 79)
const BOARD := Rect2(326, 281, 120, 9)
const FRONT := Color(0.89, 0.88, 0.87)
const SOUTH := Color(0.54, 0.63, 0.71)
const DEPTH := 2.4

var _points := PackedVector3Array()
var _uv := PackedVector2Array()
var _colors := PackedColorArray()
var _triangles := PackedInt32Array()
var _atlas_size: Vector2
var _surface: StandardMaterial3D
var _ground: StandardMaterial3D
var _tint: Color
var _alpha := 1.0


func build(atlas: Texture2D, rect: Rect2, frame: int, width: float) -> void:
	if _surface != null:
		return
	_atlas_size = atlas.get_size()
	_tint = SOUTH if frame >= 2 else FRONT
	var unit := width / rect.size.x
	var mid := rect.get_center().x
	var bottom := rect.end.y
	var eave_row: int = EAVES[frame]
	var ridge_row: int = RIDGES[frame]
	var eave := (bottom - eave_row) * unit
	# 斜坡投影会自然抬高屋脊，略压实高，避免遮住北面树冠。
	var ridge := eave + (eave_row - ridge_row) * unit * (0.81 if frame == 0 else 0.73)
	var left_right: Vector2 = (POSTS[frame] - Vector2.ONE * mid) * unit
	var peaks: Vector2 = (PEAKS[frame] - Vector2.ONE * mid) * unit
	var wall_z := -0.34 if frame == 0 else -0.18
	var sill := 0.0

	if frame == 0:
		# 客栈另有一道挑檐。底层店面较宽，二层栏杆退到主檐下。
		var skirt := (bottom - 265) * unit
		sill = (bottom - 224) * unit
		_shopfront(rect, frame, width, 265, -0.08)
		_fascia(rect, width, 224, 265, sill, skirt, wall_z, 0.0)
		_fascia(rect, width, eave_row + 10, 224, eave - unit * 10, sill, wall_z, wall_z)
		for edge: int in range(2):
			var x := ((682.0 if edge else 85.0) - mid) * unit
			_wall(x, edge, 0.0, skirt, -0.08)
			# 侧面的二层披檐，从上层墙角伸至外柱。
			var a := Vector3(left_right[edge], sill, wall_z)
			var b := Vector3(x, skirt, 0.0)
			_quad(a, a + Vector3(0,0,-1.72), b + Vector3(0,0,-DEPTH), b,
					Rect2(112, 235, 108, 26), Color("#b9bec7"), edge == 0)
	else:
		_shopfront(rect, frame, width, eave_row + 10, wall_z)
	_fascia(rect, width, eave_row, eave_row + 10, eave, eave - unit * 10, 0, wall_z)
	for edge: int in range(2):
		_wall(left_right[edge], edge, sill, eave, wall_z)
		_gable(left_right[edge], peaks[edge], edge, eave, ridge)
	_roof(rect, width, ridge_row, eave_row, eave, ridge)
	var mesh := ArrayMesh.new()
	_surface = _material()
	_surface.albedo_texture = atlas
	_surface.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_surface.alpha_scissor_threshold = 0.48
	_commit(mesh, _surface)
	_contact_shadow(width)
	_ground = _material()
	_ground.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_commit(mesh, _ground)
	var house := MeshInstance3D.new()
	house.mesh = mesh
	house.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(house)


func set_fade(alpha: float) -> void:
	var amount := clampf(alpha, 0.0, 1.0)
	if _surface == null or amount == _alpha:
		return
	_alpha = amount
	visible = amount > 0.001
	# 仅在离开或回到实色时切换裁剪，淡化状态下不能用固定的 alpha 阈值。
	var blend := BaseMaterial3D.TRANSPARENCY_ALPHA if amount < 1.0 else BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	if _surface.transparency != blend:
		_surface.transparency = blend
	_surface.albedo_color = Color(1, 1, 1, amount)
	_ground.albedo_color = Color(1, 1, 1, amount)


func _material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	return mat


func _commit(mesh: ArrayMesh, material: StandardMaterial3D) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _triangles
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	_points.clear()
	_uv.clear()
	_colors.clear()
	_triangles.clear()


# 左上、右上、右下、左下；反向山墙交换绕序，保留背面剔除以免淡化时重叠。
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, src: Rect2,
		shade: Color, reverse: bool = false, low: Color = Color.WHITE) -> void:
	var i := _points.size()
	_points.append_array(PackedVector3Array([a, b, c, d]))
	var p := src.position / _atlas_size
	var q := src.end / _atlas_size
	_uv.append_array(PackedVector2Array([p, Vector2(q.x,p.y), q, Vector2(p.x,q.y)]))
	var color := _tint * shade
	_colors.append_array(PackedColorArray([color, color, color * low, color * low]))
	if reverse:
		_triangles.append_array(PackedInt32Array([i, i+2, i+1, i, i+3, i+2]))
	else:
		_triangles.append_array(PackedInt32Array([i, i+1, i+2, i, i+2, i+3]))


func _fascia(rect: Rect2, width: float, row: float, end_row: float,
		high: float, low: float, back: float, front: float, shade: Color = Color.WHITE) -> void:
	var half := width * 0.5
	var patch := Rect2(rect.position.x + 1, row, rect.size.x - 2, end_row - row)
	_quad(Vector3(-half,high,back), Vector3(half,high,back),
			Vector3(half,low,front), Vector3(-half,low,front), patch, shade)


func _shopfront(rect: Rect2, frame: int, width: float, top: float, front: float) -> void:
	# 门楣与外柱保留原位。门洞内收，踏面向外挑，侧视时可以看到过门的进深。
	var door: Rect2 = DOORS[frame]
	var jambs := Vector2(door.position.x, door.end.x)
	var unit := width / rect.size.x
	var lintel := door.position.y
	_fascia(rect, width, top, lintel, (rect.end.y-top)*unit, (rect.end.y-lintel)*unit, front, front)
	var recess := -0.29 if frame == 0 else -0.22
	_relief(rect, width, front, jambs, lintel, lintel + 19, 0.0, recess)
	_relief(rect, width, front, jambs, lintel + 19, door.end.y - 17, recess, recess)
	_relief(rect, width, front, jambs, door.end.y - 17, door.end.y, recess, 0.0)
	var row := door.end.y
	var depth := 0.0
	var steps: Array = STEPS[frame]
	for i: int in range(steps.size()):
		var next_row: float = steps[i]
		var next_depth := depth + (0.107 if i % 2 == 0 else 0.0)
		_relief(rect, width, front, STAIRS[frame], row, next_row, depth, next_depth)
		row = next_row
		depth = next_depth
	_relief(rect, width, front, STAIRS[frame], row, rect.end.y, depth, depth)


func _relief(rect: Rect2, width: float, front: float, span: Vector2,
		top: float, bottom: float, high_depth: float, low_depth: float) -> void:
	var unit := width / rect.size.x
	var high := (rect.end.y - top) * unit
	var low := (rect.end.y - bottom) * unit
	var x_unit := width / (rect.size.x - 2)
	var cols := [rect.position.x + 1, span.x - 8, span.x + 15, span.y - 15, span.y + 8, rect.end.x - 1]
	var a := Vector3(-width * 0.5, high, front)
	var d := Vector3(a.x, low, front)
	for i: int in range(1, cols.size()):
		var x: float = (cols[i] - rect.get_center().x) * x_unit
		var inner := i == 2 or i == 3
		var b := Vector3(x, high, front + high_depth if inner else front)
		var c := Vector3(x, low, front + low_depth if inner else front)
		var patch := Rect2(cols[i-1], top, cols[i] - cols[i-1], bottom - top)
		_quad(a, b, c, d, patch, Color.WHITE)
		a = b
		d = c


func _roof(rect: Rect2, width: float, top: float, foot: float, eave: float, ridge: float) -> void:
	# 前后坡共享原瓦纹。近檐处舒缓，靠脊处较陡，原画的翘角不裁成方形。
	for j: int in range(3):
		var lo := j / 3.0
		var hi := (j + 1) / 3.0
		var row0 := lerpf(foot, top, lo)
		var row1 := lerpf(foot, top, hi)
		var y0 := lerpf(eave, ridge, lo * (0.65 + 0.35 * lo))
		var y1 := lerpf(eave, ridge, hi * (0.65 + 0.35 * hi))
		var z0 := -DEPTH * 0.5 * lo
		var z1 := -DEPTH * 0.5 * hi
		_fascia(rect, width, row1, row0, y1, y0, z1, z0)
		_fascia(rect, width, row0, row1, y0, y1, -DEPTH-z0, -DEPTH-z1, Color("#a0a8b8"))
	var cap := (top - rect.position.y) * width / rect.size.x
	_fascia(rect, width, rect.position.y + 1, top, ridge + cap, ridge, -DEPTH * 0.5, -DEPTH * 0.5)


func _wall(x: float, edge: int, base: float, top: float, front: float) -> void:
	var back := -DEPTH - front
	var flip := edge == 0
	var out := -1.0 if flip else 1.0
	var shade := Color("#9dabb8") if flip else Color("#c1bec1")
	var sill := base + 0.42
	var mid := (front + back) * 0.5
	for j: int in range(4):
		var z0 := lerpf(front, back, j * 0.25)
		var z1 := lerpf(front, back, (j + 1) * 0.25)
		_panel(x, z0, z1, base, sill, BRICK, shade, flip)
		_panel(x, z0, z1, sill, top, PLASTER, shade, flip)
	# 同一张图里的木窗和腰枋。不同构件之间留出实际厚度，避开共面闪烁。
	var pane := x + out * 0.014
	_panel(pane, mid + 0.34, mid - 0.34, base + 0.81, base + 1.57, WINDOW, shade, flip)
	for height: float in [sill, top - 0.19]:
		_panel(pane, front, back, height, height + 0.13, TIMBER, shade, flip)
	for at: float in [front - 0.05, mid + 0.39, mid - 0.39, back + 0.05]:
		_panel(x + out * 0.029, at + 0.05, at - 0.05, base, top, POST, shade, flip)
	_panel(x + out * 0.035, front, back, top - 0.31, top - 0.19, BOARD, shade, flip)


func _panel(x: float, front: float, back: float, low: float, high: float,
		patch: Rect2, shade: Color, flip: bool) -> void:
	_quad(Vector3(x,high,front), Vector3(x,high,back), Vector3(x,low,back),
			Vector3(x,low,front), patch, shade, flip, Color("#dadbe2"))


func _gable(x: float, apex: float, edge: int, eave: float, ridge: float) -> void:
	var flip := edge == 0
	var shade := Color("#909dae") if flip else Color("#b0acac")
	# 山尖内收，随瓦坡折线收口。山墙最下缘插进侧墙。
	for j: int in range(3):
		var lo := j / 3.0
		var hi := (j + 1) / 3.0
		var a := Vector3(lerpf(x,apex,lo), lerpf(eave,ridge,lo*(0.65+0.35*lo)), -DEPTH * 0.5 * lo)
		var b := Vector3(lerpf(x,apex,hi), lerpf(eave,ridge,hi*(0.65+0.35*hi)), -DEPTH * 0.5 * hi)
		var rear_a := Vector3(a.x, a.y, -DEPTH - a.z)
		var rear_b := Vector3(b.x, b.y, -DEPTH - b.z)
		_quad(b, rear_b, rear_a, a, PLASTER, shade, flip)
		# 山墙中央的竖木沿墙面折线延伸，顶部收进两条斜枋。
		var center := -DEPTH * 0.5
		var offset := -0.012 if flip else 0.012
		var beam_top := Vector3(b.x + offset, b.y, center)
		var beam_base := Vector3(a.x + offset, a.y, center)
		var radius := Vector3(0, 0, 0.055)
		_quad(beam_top + radius, beam_top - radius, beam_base - radius, beam_base + radius,
				POST, shade, flip)
		var band := Vector3(-0.015 if flip else 0.015, -0.075, 0)
		_quad(a, b, b + band, a + band, BOARD, shade, flip)
		_quad(rear_b, rear_a, rear_a + band, rear_b + band, BOARD, shade, flip)


func _contact_shadow(width: float) -> void:
	# 软边的平面接地影，免开实时阴影。前后坡、挑檐和店内灯火的亮度由原图保留。
	var x := width * 0.40
	var dark := Color("#1b1119ad")
	var clear := Color(1,1,1,0)
	var z := -DEPTH * 0.5
	var middle := PackedVector3Array([
		Vector3(-x,0.012,z-1.12), Vector3(x,0.012,z-1.12),
		Vector3(x,0.012,z+1.12), Vector3(-x,0.012,z+1.12)])
	var outer := PackedVector3Array([
		Vector3(-x-0.49,0.012,z-1.71), Vector3(x+0.86,0.012,z-1.71),
		Vector3(x+0.86,0.012,z+1.71), Vector3(-x-0.49,0.012,z+1.71)])
	_quad(middle[0],middle[1],middle[2],middle[3],Rect2(),dark)
	for i: int in range(4):
		var j := (i + 1) % 4
		_quad(middle[i], middle[j], outer[j], outer[i], Rect2(), dark, true, clear)
