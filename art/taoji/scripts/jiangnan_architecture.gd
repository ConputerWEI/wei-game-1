extends RefCounted

## 原创江南雨后立体建筑、石拱桥、水岸乌篷船、紧凑伞摊与自然前景构建器（T1-14b · 第三轮精修）。
## 构图呼应气氛参考（仅原创 3D 建模与程序贴图）：
## 左侧水岸石栏 + 石拱桥 + 点灯乌篷船 + 垂柳翠竹；右侧陶记客栈敞窗 + 竹帘 + 竖挂「陶記客棧」招牌；
## 右下角自然低伏飞檐，底部留干净湿青石板字幕区。


static func _make_box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var b: BoxMesh = BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	return mi


static func _make_cyl(top_r: float, bot_r: float, height: float, radial: int, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bot_r
	c.height = height
	c.radial_segments = radial
	mi.mesh = c
	mi.material_override = mat
	mi.position = pos
	return mi


static func build_curved_roof(
	width: float,
	depth: float,
	height: float,
	overhang: float,
	tile_mat: Material,
	wood_mat: Material,
	ridge_mat: Material,
	with_rafters: bool = true
) -> Node3D:
	var root: Node3D = Node3D.new()
	var half_w: float = width * 0.5 + overhang
	var half_d: float = depth * 0.5 + overhang
	var seg_x: int = 12
	var seg_z: int = 6

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in [-1, 1]:
		var fside: float = float(side)
		for iz: int in range(seg_z):
			var tz0: float = float(iz) / float(seg_z)
			var tz1: float = float(iz + 1) / float(seg_z)
			for ix: int in range(seg_x):
				var tx0: float = float(ix) / float(seg_x)
				var tx1: float = float(ix + 1) / float(seg_x)
				var p00: Vector3 = _roof_pt(tx0, tz0, half_w, half_d, height, fside)
				var p10: Vector3 = _roof_pt(tx1, tz0, half_w, half_d, height, fside)
				var p01: Vector3 = _roof_pt(tx0, tz1, half_w, half_d, height, fside)
				var p11: Vector3 = _roof_pt(tx1, tz1, half_w, half_d, height, fside)
				var uv00: Vector2 = Vector2(tx0 * (width / 2.4), tz0 * (depth / 2.0))
				var uv10: Vector2 = Vector2(tx1 * (width / 2.4), tz0 * (depth / 2.0))
				var uv01: Vector2 = Vector2(tx0 * (width / 2.4), tz1 * (depth / 2.0))
				var uv11: Vector2 = Vector2(tx1 * (width / 2.4), tz1 * (depth / 2.0))
				if side > 0:
					st.set_uv(uv00); st.add_vertex(p00)
					st.set_uv(uv10); st.add_vertex(p10)
					st.set_uv(uv11); st.add_vertex(p11)
					st.set_uv(uv00); st.add_vertex(p00)
					st.set_uv(uv11); st.add_vertex(p11)
					st.set_uv(uv01); st.add_vertex(p01)
				else:
					st.set_uv(uv00); st.add_vertex(p00)
					st.set_uv(uv11); st.add_vertex(p11)
					st.set_uv(uv10); st.add_vertex(p10)
					st.set_uv(uv00); st.add_vertex(p00)
					st.set_uv(uv01); st.add_vertex(p01)
					st.set_uv(uv11); st.add_vertex(p11)
	st.generate_normals()
	var roof_mesh: MeshInstance3D = MeshInstance3D.new()
	roof_mesh.mesh = st.commit()
	var roof_mat_dup: StandardMaterial3D = (tile_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
	roof_mat_dup.cull_mode = BaseMaterial3D.CULL_DISABLED
	roof_mesh.material_override = roof_mat_dup
	root.add_child(roof_mesh)

	var ridge_len: float = width + overhang * 1.95
	root.add_child(_make_box(Vector3(ridge_len, 0.22, 0.22), Vector3(0.0, height + 0.08, 0.0), ridge_mat))
	root.add_child(_make_box(Vector3(ridge_len + 0.14, 0.08, 0.28), Vector3(0.0, height + 0.20, 0.0), ridge_mat))
	for sx: float in [-1.0, 1.0]:
		var finial: MeshInstance3D = _make_box(Vector3(0.24, 0.44, 0.24), Vector3(sx * (ridge_len * 0.5 + 0.06), height + 0.28, 0.0), ridge_mat)
		finial.rotation_degrees.z = -sx * 24.0
		root.add_child(finial)

	if with_rafters:
		var rafter_count: int = maxi(6, int(width * 2.2))
		for i: int in range(rafter_count + 1):
			var tx: float = float(i) / float(rafter_count)
			var rx: float = lerpf(-half_w + 0.12, half_w - 0.12, tx)
			var edge_p: Vector3 = _roof_pt(tx, 1.0, half_w, half_d, height, 1.0)
			var rafter: MeshInstance3D = _make_box(Vector3(0.08, 0.09, overhang + 0.55), Vector3(rx, edge_p.y - 0.06, edge_p.z - (overhang + 0.25) * 0.5), wood_mat)
			rafter.rotation_degrees.x = 18.0
			root.add_child(rafter)
			var cap: MeshInstance3D = _make_cyl(0.075, 0.075, 0.07, 8, Vector3(rx, edge_p.y + 0.02, edge_p.z + 0.01), ridge_mat)
			cap.rotation_degrees.x = 90.0
			root.add_child(cap)
	return root


static func _roof_pt(tx: float, tz: float, half_w: float, half_d: float, height: float, fside: float) -> Vector3:
	var x: float = lerpf(-half_w, half_w, tx)
	var z: float = tz * half_d * fside
	var slope_y: float = height * pow(1.0 - tz, 1.48)
	var corner_x: float = pow(absf(tx * 2.0 - 1.0), 2.4)
	var corner_z: float = pow(tz, 1.8)
	var lift: float = corner_x * corner_z * 0.48
	return Vector3(x, slope_y + lift, z)


## 构建陶记客栈：左侧雨棚酒坛柴堆、中段半掩木门、右侧敞开窗台（竹帘+干净深木台面）、竖挂「陶記客棧」招牌与双琥珀灯笼。
static func build_taoji_inn(mats: Dictionary) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "TaojiInn"
	root.position = Vector3(2.45, 0.0, -3.55)

	var w: float = 6.2
	var d: float = 3.8
	var fz: float = d * 0.5 # +1.9 (world z = -1.65)

	# 1. 台基 + 门口/窗前 3 级青石台阶
	root.add_child(_make_box(Vector3(w + 0.36, 0.52, d + 0.36), Vector3(0.0, 0.26, 0.0), mats["plinth_stone"]))
	root.add_child(_make_box(Vector3(4.2, 0.16, 0.92), Vector3(0.55, 0.08, fz + 0.56), mats["curb_stone"]))
	root.add_child(_make_box(Vector3(4.0, 0.32, 0.62), Vector3(0.55, 0.16, fz + 0.36), mats["curb_stone"]))
	root.add_child(_make_box(Vector3(3.8, 0.48, 0.34), Vector3(0.55, 0.24, fz + 0.18), mats["curb_stone"]))

	# 2. 一层粉墙主体 + 木立柱（左侧缩半米留雅致廊檐酒坛）
	root.add_child(_make_box(Vector3(w, 2.55, d), Vector3(0.0, 0.52 + 1.275, 0.0), mats["plaster"]))
	# 右侧敞窗下方深栗木柜壁（干净整洁，绝无酒坛！）
	root.add_child(_make_box(Vector3(2.85, 0.98, 0.16), Vector3(1.15, 0.96, fz + 0.04), mats["wood_dark"]))
	# 左侧茶座外木栏杆
	root.add_child(_make_box(Vector3(2.2, 0.68, 0.12), Vector3(-1.95, 1.05, fz + 0.04), mats["wood_dark"]))
	for px: float in [-w * 0.5, -1.85, -0.35, 2.48, w * 0.5]:
		root.add_child(_make_box(Vector3(0.24, 2.75, 0.24), Vector3(px, 1.82, fz + 0.05), mats["wood_dark"]))
	root.add_child(_make_box(Vector3(w + 0.28, 0.22, 0.30), Vector3(0.0, 3.04, fz + 0.06), mats["wood_dark"]))

	# 3. 客栈左侧半开放廊棚：温润暖窗 + 酒坛与整齐柴堆（远离右侧窗台！）
	root.add_child(_make_box(Vector3(2.15, 1.32, 0.10), Vector3(-1.98, 1.98, fz - 0.02), mats["lattice_window"]))
	var jar_shelf: Node3D = Node3D.new()
	jar_shelf.position = Vector3(-2.65, 0.52, fz + 0.42)
	for jx: float in [-0.36, 0.0, 0.36]:
		jar_shelf.add_child(_make_cyl(0.14, 0.17, 0.42, 10, Vector3(jx, 0.21, 0.0), mats["clay_jar"]))
	jar_shelf.add_child(_make_box(Vector3(1.18, 0.07, 0.48), Vector3(0.0, 0.45, 0.0), mats["wood_dark"]))
	for jx: float in [-0.22, 0.22]:
		jar_shelf.add_child(_make_cyl(0.13, 0.16, 0.38, 10, Vector3(jx, 0.68, 0.0), mats["clay_jar"]))
	root.add_child(jar_shelf)

	# 4. 中段半掩木格大门
	var door_x: float = -0.78
	root.add_child(_make_box(Vector3(1.12, 2.22, 0.12), Vector3(door_x, 1.62, fz - 0.05), mats["inn_interior"]))
	var door_leaf: MeshInstance3D = _make_box(Vector3(0.48, 2.15, 0.08), Vector3(door_x - 0.32, 1.58, fz + 0.12), mats["wood_dark"])
	door_leaf.rotation_degrees.y = -28.0
	root.add_child(door_leaf)

	# 5. 右侧敞开交付窗口 + 竹帘 + 干净深木窗台（陶掌柜立于窗内，白碗/缺口碗/湿拓印一眼可辨）
	var win_x: float = 1.08
	var win_w: float = 2.48
	# 内堂暗暖背景
	root.add_child(_make_box(Vector3(win_w, 1.48, 0.10), Vector3(win_x, 2.02, fz - 0.08), mats["inn_interior"]))
	# 顶部卷半截的竹帘
	root.add_child(_make_box(Vector3(win_w - 0.08, 0.42, 0.06), Vector3(win_x, 2.66, fz + 0.12), mats["bamboo_blind"]))
	# 深木窗台（平整宽阔，下方绝不放酒坛）
	var sill_node: Node3D = Node3D.new()
	sill_node.name = "InnWindowsill"
	sill_node.position = Vector3(win_x, 1.32, fz + 0.36)
	sill_node.add_child(_make_box(Vector3(win_w + 0.36, 0.13, 0.78), Vector3.ZERO, mats["wood_sill"]))
	for bx: float in [-1.05, 1.05]:
		sill_node.add_child(_make_box(Vector3(0.14, 0.36, 0.46), Vector3(bx, -0.22, -0.10), mats["wood_dark"]))
	root.add_child(sill_node)

	# 6. 一层前挑雨棚小青瓦腰檐
	var mid_eave: Node3D = build_curved_roof(w + 0.4, 1.45, 0.62, 0.48, mats["roof_tile"], mats["wood_dark"], mats["ridge"], true)
	mid_eave.position = Vector3(0.0, 2.98, fz + 0.28)
	root.add_child(mid_eave)

	# 7. 二层粉墙、雕花木格长窗（绝不发白）与小青瓦主屋顶
	root.add_child(_make_box(Vector3(w - 0.16, 2.10, d - 0.20), Vector3(0.0, 4.24, -0.06), mats["plaster"]))
	for px: float in [-2.85, -0.95, 0.95, 2.85]:
		root.add_child(_make_box(Vector3(0.20, 2.12, 0.22), Vector3(px, 4.24, fz - 0.14), mats["wood_dark"]))
	for wx: float in [-1.88, 0.0, 1.88]:
		root.add_child(_make_box(Vector3(1.22, 1.12, 0.10), Vector3(wx, 4.28, fz - 0.16), mats["lattice_window_upper"]))
		root.add_child(_make_box(Vector3(1.40, 0.09, 0.16), Vector3(wx, 3.74, fz - 0.04), mats["wood_dark"]))

	var main_roof: Node3D = build_curved_roof(w + 0.4, d + 0.2, 1.72, 0.64, mats["roof_tile"], mats["wood_dark"], mats["ridge"], true)
	main_roof.position = Vector3(0.0, 5.22, -0.06)
	root.add_child(main_roof)

	# 8. 右侧白墙外挂竖版木质「陶記客棧」招牌 + 铁架 + 垂藤黄花
	var bracket_h: MeshInstance3D = _make_box(Vector3(0.95, 0.08, 0.08), Vector3(w * 0.5 + 0.36, 2.94, fz + 0.26), mats["iron"])
	root.add_child(bracket_h)
	var sign_pivot: Node3D = Node3D.new()
	sign_pivot.name = "InnSignboardPivot"
	sign_pivot.position = Vector3(w * 0.5 + 0.48, 2.88, fz + 0.32)
	var sign_mesh: MeshInstance3D = MeshInstance3D.new()
	var sq: QuadMesh = QuadMesh.new()
	sq.size = Vector2(0.76, 2.18)
	sign_mesh.mesh = sq
	sign_mesh.material_override = mats["inn_signboard"]
	sign_mesh.position = Vector3(0.0, -1.12, 0.0)
	sign_pivot.add_child(sign_mesh)
	root.add_child(sign_pivot)

	# 墙角花草藤蔓点缀
	for fp: Vector3 in [Vector3(w * 0.5 + 0.22, 0.92, fz + 0.28), Vector3(-w * 0.5 - 0.22, 0.85, fz + 0.55)]:
		var bush: MeshInstance3D = MeshInstance3D.new()
		var bq: QuadMesh = QuadMesh.new()
		bq.size = Vector2(1.15, 1.15)
		bush.mesh = bq
		bush.material_override = mats["flower_bush"]
		bush.position = fp
		root.add_child(bush)

	# 9. 两盏暖琥珀灯笼（照亮窗台与石板长条琥珀倒影）
	var lanterns: Array[Node3D] = []
	for lx: float in [-0.36, 1.98]:
		var lantern: Node3D = _build_lantern(Vector3(lx, 2.96, fz + 0.78), mats)
		root.add_child(lantern)
		lanterns.append(lantern)

	# 窗台柔和暖顶光（克制亮度，不冲白陶掌柜与白碗/湿拓印）
	var sill_light: OmniLight3D = OmniLight3D.new()
	sill_light.position = Vector3(win_x, 2.15, fz + 0.78)
	sill_light.light_color = Color(1.0, 0.64, 0.24)
	sill_light.light_energy = 0.72
	sill_light.omni_range = 3.8
	root.add_child(sill_light)

	# 门前石板地面的琥珀暖反射补光（营造浓郁冷暖对撞）
	var street_pool: OmniLight3D = OmniLight3D.new()
	street_pool.position = Vector3(0.45, 0.85, fz + 2.45)
	street_pool.light_color = Color(1.0, 0.54, 0.16)
	street_pool.light_energy = 2.8
	street_pool.omni_range = 6.4
	root.add_child(street_pool)

	return {
		"root": root,
		"sill_world_pos": root.position + sill_node.position + Vector3(0.0, 0.065, 0.04),
		"sign_pivot": sign_pivot,
		"lanterns": lanterns
	}


static func _build_lantern(pos: Vector3, mats: Dictionary) -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.position = pos
	pivot.add_child(_make_cyl(0.015, 0.015, 0.28, 6, Vector3(0.0, -0.14, 0.0), mats["iron"]))
	pivot.add_child(_make_cyl(0.14, 0.14, 0.06, 10, Vector3(0.0, -0.30, 0.0), mats["wood_dark"]))
	pivot.add_child(_make_cyl(0.14, 0.14, 0.06, 10, Vector3(0.0, -0.82, 0.0), mats["wood_dark"]))
	var bulb: MeshInstance3D = MeshInstance3D.new()
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = 0.24
	sph.height = 0.54
	sph.radial_segments = 12
	sph.rings = 8
	bulb.mesh = sph
	bulb.material_override = mats["lantern_paper"]
	bulb.position = Vector3(0.0, -0.56, 0.0)
	pivot.add_child(bulb)
	pivot.add_child(_make_cyl(0.03, 0.04, 0.22, 6, Vector3(0.0, -0.96, 0.0), mats["ridge"]))

	var light: OmniLight3D = OmniLight3D.new()
	light.position = Vector3(0.0, -0.56, 0.44)
	light.light_color = Color(1.0, 0.54, 0.14)
	light.light_energy = 3.2
	light.omni_range = 8.4
	light.omni_attenuation = 1.3
	light.shadow_enabled = true
	pivot.add_child(light)
	return pivot


## 紧凑斜置墨青油纸伞摊（缩小伞面露出斗笠伞贩，配竹筐折伞与木钱匣）。
static func build_umbrella_stall(mats: Dictionary) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "UmbrellaStall"
	root.position = Vector3(-3.55, 0.0, 0.05)

	# 干地圈 + 黑漆碎屑 + 向东湿脚印贴花（收摊后显露）
	var decal: MeshInstance3D = MeshInstance3D.new()
	var dq: QuadMesh = QuadMesh.new()
	dq.size = Vector2(3.6, 2.25)
	decal.mesh = dq
	decal.material_override = mats["dry_ground_decal"]
	decal.rotation_degrees.x = -90.0
	decal.position = Vector3(0.95, 0.016, 0.18)
	decal.visible = false
	root.add_child(decal)

	var stall_props: Node3D = Node3D.new()
	root.add_child(stall_props)
	# 小木凳
	stall_props.add_child(_make_box(Vector3(0.55, 0.07, 0.36), Vector3(-0.45, 0.42, -0.18), mats["wood_dark"]))
	for lx: float in [-0.66, -0.24]:
		stall_props.add_child(_make_box(Vector3(0.07, 0.42, 0.30), Vector3(lx, 0.21, -0.18), mats["wood_dark"]))
	# 小竹筐（插着两把折伞）
	stall_props.add_child(_make_cyl(0.24, 0.19, 0.48, 8, Vector3(-1.05, 0.24, 0.02), mats["wood_jetty"]))
	for ux: float in [-0.08, 0.08]:
		var folded: MeshInstance3D = _make_cyl(0.05, 0.03, 0.95, 6, Vector3(-1.05 + ux, 0.56, 0.02), mats["umbrella_canopy"])
		folded.rotation_degrees.z = -ux * 110.0
		stall_props.add_child(folded)
	# 矮木钱匣/工具箱
	var cashbox: Node3D = Node3D.new()
	cashbox.position = Vector3(0.26, 0.16, 0.38)
	cashbox.add_child(_make_box(Vector3(0.46, 0.28, 0.32), Vector3.ZERO, mats["wood_sill"]))
	cashbox.add_child(_make_box(Vector3(0.49, 0.05, 0.35), Vector3(0.0, 0.14, 0.0), mats["iron"]))
	stall_props.add_child(cashbox)

	# 缩小并斜置在伞贩身侧前方的墨青油纸伞（绝不挡住伞贩头肩！）
	var canopy_pivot: Node3D = Node3D.new()
	canopy_pivot.position = Vector3(0.32, 0.88, -0.24)
	canopy_pivot.rotation_degrees = Vector3(44.0, 18.0, -34.0)
	var canopy: MeshInstance3D = MeshInstance3D.new()
	canopy.mesh = _build_umbrella_dome_mesh(0.86, 0.34, 12)
	canopy.material_override = mats["umbrella_canopy"]
	canopy_pivot.add_child(canopy)
	canopy_pivot.add_child(_make_cyl(0.03, 0.03, 0.92, 6, Vector3(0.0, -0.32, 0.0), mats["wood_dark"]))
	stall_props.add_child(canopy_pivot)

	return {
		"root": root,
		"stall_props": stall_props,
		"canopy_pivot": canopy_pivot,
		"cashbox": cashbox,
		"decal": decal
	}


static func _build_umbrella_dome_mesh(radius: float, height: float, sides: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var apex: Vector3 = Vector3(0.0, height, 0.0)
	for i: int in range(sides):
		var a0: float = float(i) / float(sides) * TAU
		var a1: float = float(i + 1) / float(sides) * TAU
		var p0: Vector3 = Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var p1: Vector3 = Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		var mid0: Vector3 = p0.lerp(apex, 0.5) + Vector3(0.0, 0.06, 0.0)
		var mid1: Vector3 = p1.lerp(apex, 0.5) + Vector3(0.0, 0.06, 0.0)
		var u0: float = float(i) / float(sides)
		var u1: float = float(i + 1) / float(sides)
		st.set_uv(Vector2((u0 + u1) * 0.5, 0.0)); st.add_vertex(apex)
		st.set_uv(Vector2(u1, 0.5)); st.add_vertex(mid1)
		st.set_uv(Vector2(u0, 0.5)); st.add_vertex(mid0)
		st.set_uv(Vector2(u0, 0.5)); st.add_vertex(mid0)
		st.set_uv(Vector2(u1, 0.5)); st.add_vertex(mid1)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p1)
		st.set_uv(Vector2(u0, 0.5)); st.add_vertex(mid0)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p1)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(p0)
	st.generate_normals()
	return st.commit()


## 湿青石板长街 + 石栏杆 + 石拱桥 + 点灯乌篷船 + 远岸薄雾灰瓦民居。
static func build_street_and_waterfront(mats: Dictionary) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "StreetAndWaterfront"

	# 1. 湿石板街面 + 中央平整行走带 + 北侧石沿
	root.add_child(_make_box(Vector3(24.0, 0.24, 9.4), Vector3(0.4, -0.12, 2.7), mats["street_wet"]))
	root.add_child(_make_box(Vector3(22.0, 0.02, 2.15), Vector3(0.4, 0.002, 1.25), mats["street_walk"]))

	# 2. 左侧河岸青石栏杆与花簇
	var rail_root: Node3D = Node3D.new()
	rail_root.position = Vector3(-5.2, 0.0, -1.85)
	rail_root.rotation_degrees.y = -6.0
	rail_root.add_child(_make_box(Vector3(9.6, 0.22, 0.42), Vector3(0.0, 0.11, 0.0), mats["curb_stone"]))
	rail_root.add_child(_make_box(Vector3(9.4, 0.12, 0.24), Vector3(0.0, 0.88, 0.0), mats["curb_stone"]))
	rail_root.add_child(_make_box(Vector3(9.4, 0.08, 0.14), Vector3(0.0, 0.48, 0.0), mats["curb_stone"]))
	for rx: float in [-4.2, -2.5, -0.8, 0.9, 2.6, 4.3]:
		rail_root.add_child(_make_box(Vector3(0.28, 1.05, 0.28), Vector3(rx, 0.52, 0.0), mats["curb_stone"]))
		rail_root.add_child(_make_box(Vector3(0.36, 0.10, 0.36), Vector3(rx, 1.06, 0.0), mats["curb_stone"]))
	# 栏旁小黄花簇
	for fx: float in [-3.4, 1.8]:
		var fb: MeshInstance3D = MeshInstance3D.new()
		var fq: QuadMesh = QuadMesh.new()
		fq.size = Vector2(1.25, 1.15)
		fb.mesh = fq
		fb.material_override = mats["flower_bush"]
		fb.position = Vector3(fx, 0.60, -0.22)
		rail_root.add_child(fb)
	root.add_child(rail_root)

	# 3. 河面
	var water: MeshInstance3D = _make_box(Vector3(38.0, 0.12, 22.0), Vector3(-4.5, -0.52, -12.6), mats["water"])
	root.add_child(water)

	# 4. 远景石拱桥（经典单拱石桥横跨河道）
	var bridge: Node3D = _build_stone_arch_bridge(Vector3(-3.3, -0.5, -10.8), 18.0, mats)
	root.add_child(bridge)

	# 5. 点灯乌篷船（船头挂小暖灯笼映出金色水波）
	var boats: Array[Node3D] = []
	var b1: Node3D = _build_wupeng_boat(Vector3(-5.8, -0.34, -5.6), 22.0, mats, true)
	root.add_child(b1)
	boats.append(b1)

	# 6. 远岸灰瓦粉墙民居（融入远距深度雾）
	var far_shore: Node3D = Node3D.new()
	far_shore.position = Vector3(-3.8, -0.3, -16.8)
	far_shore.add_child(_make_box(Vector3(34.0, 0.72, 1.8), Vector3(0.0, 0.06, 1.2), mats["plaster_far"]))
	for sp: Array in [
		[-8.5, 4.2, 3.3, 3.2],
		[-4.2, 3.9, 4.0, 3.0],
		[-0.2, 4.6, 3.5, 3.2],
		[4.5, 4.0, 4.1, 3.0]
	]:
		var bx: float = sp[0]
		var bw: float = sp[1]
		var bh: float = sp[2]
		var bd: float = sp[3]
		far_shore.add_child(_make_box(Vector3(bw, bh, bd), Vector3(bx, bh * 0.5, 0.0), mats["plaster_far"]))
		var rf: Node3D = build_curved_roof(bw, bd, 1.15, 0.45, mats["roof_tile_far"], mats["wood_dark"], mats["ridge"], false)
		rf.position = Vector3(bx, bh - 0.05, 0.0)
		far_shore.add_child(rf)
		far_shore.add_child(_make_box(Vector3(0.58, 0.68, 0.1), Vector3(bx - 0.4, bh * 0.60, bd * 0.5 + 0.02), mats["lattice_window_upper"]))
	root.add_child(far_shore)

	return {"root": root, "boats": boats, "water": water}


static func _build_stone_arch_bridge(pos: Vector3, yaw_deg: float, mats: Dictionary) -> Node3D:
	var root: Node3D = Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	var segs: int = 12
	var span: float = 7.4
	for i: int in range(segs + 1):
		var t: float = float(i) / float(segs) * 2.0 - 1.0 # -1 .. +1
		var x: float = t * (span * 0.5)
		var deck_y: float = 2.65 - t * t * 1.65
		var block: MeshInstance3D = _make_box(Vector3(0.84, 0.52, 2.2), Vector3(x, deck_y, 0.0), mats["curb_stone"])
		block.rotation_degrees.z = -t * 26.0
		root.add_child(block)
		# 弧形石护栏
		for rz: float in [-0.98, 0.98]:
			var rail: MeshInstance3D = _make_box(Vector3(0.82, 0.62, 0.18), Vector3(x, deck_y + 0.48, rz), mats["curb_stone"])
			rail.rotation_degrees.z = -t * 26.0
			root.add_child(rail)
		# 桥墩向下落水（两端）
		if absf(t) > 0.65:
			root.add_child(_make_box(Vector3(0.95, 2.2, 2.3), Vector3(x, deck_y - 1.1, 0.0), mats["curb_stone"]))
	return root


static func _build_wupeng_boat(pos: Vector3, yaw_deg: float, mats: Dictionary, with_lantern: bool) -> Node3D:
	var root: Node3D = Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	root.add_child(_make_box(Vector3(3.4, 0.36, 1.05), Vector3(0.0, 0.08, 0.0), mats["boat_hull"]))
	for sx: float in [-1.0, 1.0]:
		var bow: MeshInstance3D = _make_box(Vector3(1.05, 0.28, 0.72), Vector3(sx * 1.92, 0.22, 0.0), mats["boat_hull"])
		bow.rotation_degrees.z = sx * 18.0
		root.add_child(bow)
	var awning: MeshInstance3D = _make_cyl(0.54, 0.54, 1.92, 10, Vector3(-0.15, 0.36, 0.0), mats["boat_awning"])
	awning.rotation_degrees.z = 90.0
	awning.scale = Vector3(0.76, 1.0, 1.08)
	root.add_child(awning)
	if with_lantern:
		var bl: MeshInstance3D = _make_cyl(0.09, 0.09, 0.24, 8, Vector3(1.02, 0.54, 0.42), mats["lantern_paper"])
		root.add_child(bl)
		var l: OmniLight3D = OmniLight3D.new()
		l.position = Vector3(1.02, 0.54, 0.42)
		l.light_color = Color(1.0, 0.58, 0.18)
		l.light_energy = 2.4
		l.omni_range = 4.6
		root.add_child(l)
	return root


## 低伏自然的右下角前景飞檐（柔和虚化，不再像一堵竖墙）。
static func build_neighbors_and_fg_eave(mats: Dictionary) -> Dictionary:
	var root: Node3D = Node3D.new()
	# 右下角自然低伏一角青瓦飞檐（轻虚化框住右下构图）
	var fg_eave: Node3D = Node3D.new()
	fg_eave.name = "ForegroundRightEave"
	fg_eave.position = Vector3(5.65, 0.25, 5.45)
	fg_eave.rotation_degrees = Vector3(8.0, -24.0, 12.0)
	var fg_roof: Node3D = build_curved_roof(3.6, 2.8, 0.95, 0.55, mats["fg_roof_tile"], mats["fg_wood_dark"], mats["fg_wood_dark"], false)
	fg_eave.add_child(fg_roof)
	root.add_child(fg_eave)
	return {"root": root, "fg_eave": fg_eave}


## 左上角苍劲垂柳 + 垂柳柳丝帘 + 左下角竹梢与小黄花（优雅框景不入中路）。
static func build_flora(mats: Dictionary) -> Dictionary:
	var root: Node3D = Node3D.new()

	# 左上垂柳树干与多段柔和垂枝（藏进柳丝帘后）
	var willow: Node3D = Node3D.new()
	willow.position = Vector3(-7.35, 0.0, 0.55)
	var trunk: MeshInstance3D = _make_cyl(0.22, 0.34, 5.4, 8, Vector3(0.0, 2.6, 0.0), mats["tree_bark"])
	trunk.rotation_degrees.z = -18.0
	willow.add_child(trunk)
	var branch_a: MeshInstance3D = _make_cyl(0.08, 0.14, 2.4, 8, Vector3(1.5, 4.9, 0.1), mats["tree_bark"])
	branch_a.rotation_degrees.z = -74.0
	willow.add_child(branch_a)
	var branch_b: MeshInstance3D = _make_cyl(0.05, 0.09, 2.2, 8, Vector3(3.2, 4.5, -0.2), mats["tree_bark"])
	branch_b.rotation_degrees.z = -104.0
	willow.add_child(branch_b)
	for wp: Vector3 in [
		Vector3(0.95, 3.85, 0.45),
		Vector3(2.05, 4.15, 0.25),
		Vector3(3.15, 4.25, -0.15),
		Vector3(4.10, 4.35, -0.45),
		Vector3(1.55, 4.55, -1.55)
	]:
		var curtain: MeshInstance3D = MeshInstance3D.new()
		var cq: QuadMesh = QuadMesh.new()
		cq.size = Vector2(2.05, 3.85)
		curtain.mesh = cq
		curtain.material_override = mats["willow_curtain"]
		curtain.position = wp
		curtain.rotation_degrees = Vector3(0.0, 12.0, 0.0)
		willow.add_child(curtain)
	root.add_child(willow)

	# 桥头远景翠柳
	var far_willow: MeshInstance3D = MeshInstance3D.new()
	var fwq: QuadMesh = QuadMesh.new()
	fwq.size = Vector2(2.8, 4.4)
	far_willow.mesh = fwq
	far_willow.material_override = mats["willow_curtain"]
	far_willow.position = Vector3(-1.35, 3.2, -5.85)
	root.add_child(far_willow)

	# 左下角前景竹梢 + 黄花灌木
	var fg_bamboo: Node3D = Node3D.new()
	fg_bamboo.name = "ForegroundBambooLeft"
	fg_bamboo.position = Vector3(-5.15, -0.25, 4.85)
	for sp: Array in [
		[Vector3(0.0, 0.0, 0.0), 3.4, 24.0, 10.0],
		[Vector3(-0.65, 0.0, 0.2), 2.9, 32.0, 4.0]
	]:
		var stalk: Node3D = Node3D.new()
		stalk.position = sp[0]
		stalk.rotation_degrees = Vector3(sp[3], 0.0, -sp[2])
		var h: float = sp[1]
		stalk.add_child(_make_cyl(0.035, 0.055, h, 8, Vector3(0.0, h * 0.5, 0.0), mats["bamboo_culm"]))
		for ly: float in [h * 0.45, h * 0.72, h * 0.94]:
			var lf: MeshInstance3D = MeshInstance3D.new()
			var q: QuadMesh = QuadMesh.new()
			q.size = Vector2(1.9, 1.9)
			lf.mesh = q
			lf.material_override = mats["bamboo_leaf"]
			lf.position = Vector3(0.28, ly, 0.14)
			lf.rotation_degrees = Vector3(-18.0, 18.0, -12.0)
			stalk.add_child(lf)
		fg_bamboo.add_child(stalk)
	# 左下角小黄花点缀
	var fg_fl: MeshInstance3D = MeshInstance3D.new()
	var fg_fq: QuadMesh = QuadMesh.new()
	fg_fq.size = Vector2(1.85, 1.45)
	fg_fl.mesh = fg_fq
	fg_fl.material_override = mats["flower_bush"]
	fg_fl.position = Vector3(0.95, 0.65, 0.45)
	fg_bamboo.add_child(fg_fl)
	root.add_child(fg_bamboo)

	return {"root": root, "fg_bamboo": fg_bamboo}
