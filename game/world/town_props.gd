extends RefCounted
## 镇口小件共用顶点色。只在第一次入镇时拼装，每件一个网格，动画仍由原来的挂点控制。
static var _meshes := {}
var _vertices := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func attach(anchor: Node3D, kind: String) -> void:
	if kind == "tracks":
		# 街道拾取逐个投影子节点。保留每双足迹与敲痕的点击区域，几何只交一次。
		for i: int in 13:
			var at := _print_position(i)
			_hit_marker(anchor,at)
			_hit_marker(anchor,at-Vector3(0.23,0,0))
			if i%2:
				_hit_marker(anchor,at+Vector3(0.31,0,-0.56))
	if not _meshes.has(kind):
		match kind:
			"umbrella": _umbrella()
			"case": _case()
			"tracks": _tracks()
			"table": _table()
			"coins": _coins()
			_: return
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _vertices
		arrays[Mesh.ARRAY_COLOR] = _colors
		arrays[Mesh.ARRAY_INDEX] = _indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		if kind == "tracks":
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mesh.surface_set_material(0,mat)
		_meshes[kind] = mesh
		_vertices.clear()
		_colors.clear()
		_indices.clear()
	var item := MeshInstance3D.new()
	item.mesh = _meshes[kind]
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	anchor.add_child(item)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, shade := Color.WHITE) -> void:
	var i := _vertices.size()
	_vertices.append_array(PackedVector3Array([a,b,c,d]))
	_colors.append_array(PackedColorArray([tint,tint,tint*shade,tint*shade]))
	_indices.append_array(PackedInt32Array([i,i+1,i+2,i,i+2,i+3]))


# 固定俯视只需顶、前、左右四面。横梁、榫脚和铜扣用同一套明暗。
func _block(at: Vector3, size: Vector3, tint: Color) -> void:
	var a := at+Vector3(-size.x,size.y,-size.z)*0.5
	var b := a+Vector3.RIGHT*size.x
	var c := b+Vector3.BACK*size.z
	var d := a+Vector3.BACK*size.z
	var down := Vector3.DOWN*size.y
	_quad(a,b,c,d,tint,Color("#eed9bd"))
	_quad(d,c,c+down,d+down,tint.darkened(0.21),Color("#ab8981"))
	_quad(a,d,d+down,a+down,tint.darkened(0.12),Color("#bf9a91"))
	_quad(c,b,b+down,c+down,tint.darkened(0.40),Color("#b39891"))


func _canopy(angle: float, r: float, raise_by := 0.0) -> Vector3:
	return Vector3(cos(angle)*r,0.258-0.37*r+0.034*r*r+raise_by,sin(angle)*r)


func _umbrella() -> void:
	_block(Vector3(0,-0.53,0),Vector3(0.055,1.63,0.055),Color("#9b622d"))
	_block(Vector3(0,-1.23,0),Vector3(0.075,0.26,0.075),Color("#543424"))
	_block(Vector3(0,0.28,0),Vector3(0.093,0.135,0.093),Color("#783f20"))
	# 朱红纸面分瓣留出竹骨。顶心的套纸与外缘两道金线随合伞一起收拢。
	var radii := [0.04,0.147,0.196,0.745,0.765,0.882,0.917,0.951]
	var colors := [Color("#aa5730"),Color("#ffcf81"),Color("#d74226"),Color("#fbbd70"),
			Color("#b62a1e"),Color("#ffcd80"),Color("#6e241a")]
	for i: int in 20:
		var a := TAU*i/20
		var b := TAU*(i+1)/20
		var shade := 0.08+0.10*cos(a-0.8)+0.045*(i%2)
		for band: int in colors.size():
			var inner: float = radii[band]
			var outer: float = radii[band+1]
			var color: Color = colors[band]
			_quad(_canopy(a,inner),_canopy(b,inner),_canopy(b,outer),_canopy(a,outer),
					color.darkened(shade),Color("#e8c1ac"))
		_quad(_canopy(a,0.095,0.005),_canopy(a+0.022,0.095,0.005),
				_canopy(a+0.022,0.946,0.005),_canopy(a,0.946,0.005),Color("#8f3420"))
		var tip := _canopy(a,0.95)
		var other := _canopy(b,0.95)
		_quad(tip,other,other+Vector3.DOWN*0.026,tip+Vector3.DOWN*0.026,Color("#67261a"))
		# 点梅。纸面上大小不一的四瓣浅金小花。
		if i in [2,3,5,6,7,13,15]:
			var center := _canopy(a+0.15,0.52+0.088*cos(i*3.2),0.009)
			var slope := Vector3(cos(a+0.15),0,sin(a+0.15))*(-0.334)
			for petal: int in 4:
				var t := PI*petal*0.5+0.46
				var axis := Vector3(cos(t),0,sin(t))
				var side := Vector3(-axis.z,0,axis.x)*0.035
				axis.y = axis.dot(slope)
				side.y = side.dot(slope)
				var end := center+axis*(0.099 if i%2 else 0.077)
				_quad(center,center+axis*0.048-side,end,center+axis*0.048+side,Color("#ffddb2"))


func _case() -> void:
	_block(Vector3.ZERO,Vector3(1.63,0.245,0.235),Color("#693728"))
	_block(Vector3(0,0.113,0),Vector3(1.65,0.064,0.25),Color("#99563a"))
	_block(Vector3(0,0.069,0.121),Vector3(1.61,0.028,0.021),Color("#2f1818"))
	_block(Vector3(0,-0.084,0.12),Vector3(1.61,0.018,0.018),Color("#ad6742"))
	for x: float in [-0.746,-0.453,0.453,0.746]:
		_block(Vector3(x,0.01,0),Vector3(0.088,0.28,0.272),Color("#c1843e"))
		_block(Vector3(x,0.01,0),Vector3(0.032,0.29,0.281),Color("#f4cf78"))
	_block(Vector3(0,0.018,0.136),Vector3(0.155,0.135,0.04),Color("#ebae57"))
	_block(Vector3(0,0.013,0.16),Vector3(0.048,0.068,0.024),Color("#41231a"))
	_block(Vector3(-0.27,0.012,0),Vector3(0.073,0.292,0.273),Color("#b52e1c"))


func _table() -> void:
	for x: float in [-0.55,0.55]:
		for z: float in [-0.198,0.198]:
			_block(Vector3(x,0.34,z),Vector3(0.11,0.66,0.11),Color("#895333"))
			_block(Vector3(x,0.075,z),Vector3(0.127,0.083,0.127),Color("#ba7c3c"))
		_block(Vector3(x,0.185,0),Vector3(0.074,0.07,0.46),Color("#773b20"))
		_block(Vector3(x,0.514,0),Vector3(0.204,0.103,0.54),Color("#874527"))
	_block(Vector3(0,0.25,0),Vector3(1.16,0.087,0.092),Color("#98542c"))
	_block(Vector3(0,0.61,0),Vector3(1.42,0.15,0.56),Color("#75391d"))
	_block(Vector3(0,0.642,0),Vector3(1.54,0.053,0.644),Color("#b37136"))
	for i: int in 3:
		var z := (i-1)*0.224
		_block(Vector3(0,0.708,z),Vector3(1.56,0.092,0.216),Color("#c78950").darkened(i*0.044))
		for k: int in 3:
			var x := sin(i*7+k)*0.37
			_block(Vector3(x,0.757,z+0.05*(k-1)),Vector3(0.49+0.18*cos(k),0.006,0.012),Color("#a06438"))
	for x: float in [-0.64,0.64]:
		_block(Vector3(x,0.702,0),Vector3(0.064,0.108,0.675),Color("#87512e"))
		_block(Vector3(x,0.713,0.343),Vector3(0.04,0.042,0.019),Color("#ffcd75"))


func _coins() -> void:
	# 伞贩逃跑后遗下的浅木钱匣。铜钱留方孔，红绳搭过匣沿。
	_block(Vector3(0,0.056,0),Vector3(0.73,0.11,0.48),Color("#4a2519"))
	for side: int in [-1,1]:
		_block(Vector3(side*0.338,0.122,0),Vector3(0.062,0.156,0.51),Color("#b17438"))
		_block(Vector3(0,0.122,side*0.222),Vector3(0.646,0.123,0.06),Color("#9d5933"))
		_block(Vector3(side*0.305,0.118,0.26),Vector3(0.054,0.135,0.025),Color("#cb944e"))
	for i: int in 5:
		var p := Vector3(-0.21+0.103*i,0.13+i*0.012,0.071*cos(i*2.4))
		for j: int in 8:
			var a := Vector3(cos(j*PI/4),0,sin(j*PI/4))
			var b := Vector3(cos((j+1)*PI/4),0,sin((j+1)*PI/4))
			_quad(p+a*(0.0396 if j%2 else 0.028),p+b*(0.028 if j%2 else 0.0396),
					p+b*0.092,p+a*0.092,Color("#ffe59c"),Color("#d8a052"))
	_block(Vector3(0.193,0.196,0.146),Vector3(0.055,0.018,0.24),Color("#d33421"))


func _print_position(i: int) -> Vector3:
	return Vector3(-2.37+i*0.68,0,0.69-0.05*pow(i-7,2)+0.18*(1 if i%2 else -1))


func _hit_marker(anchor: Node3D, at: Vector3) -> void:
	var marker := Node3D.new()
	marker.position = at
	anchor.add_child(marker)


func _tracks() -> void:
	# 前掌、鞋腰、鞋跟分段收窄，湿的一侧墨重，另一侧跟着细短的磕痕。
	var profile := [0.034,0.067,0.057,0.049,0.078,0.085,0.056,0.019]
	for i: int in 13:
		var at := _print_position(i)
		var angle := atan((7-i)*0.146)+(0.087 if i%2 else -0.087)
		var u := Vector3(cos(angle),0,sin(angle))
		var v := Vector3(-u.z,0,u.x)
		var wet := Color("#251f1ae0") if i%2 else Color("#423425a3")
		for j: int in range(7):
			var a := at+u*(j-4)*0.061
			var b := a+u*0.061
			var s: Vector3 = v*profile[j]
			var t: Vector3 = v*profile[j+1]
			_quad(a-s,a+s,b+t,b-t,Color(wet,wet.a*(0.53 if j == 2 else 1.0)))
		if i%2:
			var p := at+Vector3(0.23,0,-0.54)
			_quad(p,p+u*0.23-v*0.044,p+u*0.196,p+v*0.032,Color("#473323c6"))
			_quad(p+v*0.032,p+u*0.196,p+u*0.135+v*0.032,p+u*0.04+v*0.043,Color("#e7be8493"))
