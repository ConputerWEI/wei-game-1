extends RefCounted

## 原创程序像素纹理与 PBR 贴图生成器（陶记客栈街样板 T1-14b · 第三轮精修）。
## 全部由代码确定性绘制，无任何外部或原作素材依赖。
## 重点：冷青湿石板与琥珀灯影强对比、清晰木格窗棂、垂柳柳丝、小黄花、可读「陶記客棧」竖匾与干地线索贴花。


static func _h(x: int, y: int, seed_v: int = 0) -> float:
	var n: int = (x * 374761393 + y * 668265263 + seed_v * 1442695041) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	n = n ^ (n >> 16)
	return float(n & 0xffff) / 65535.0


static func _smooth_noise(u: float, v: float, period_x: int, period_y: int, seed_v: int) -> float:
	var x0: int = int(floor(u))
	var y0: int = int(floor(v))
	var fx: float = u - float(x0)
	var fy: float = v - float(y0)
	var sx: float = fx * fx * (3.0 - 2.0 * fx)
	var sy: float = fy * fy * (3.0 - 2.0 * fy)
	var px0: int = posmod(x0, period_x)
	var px1: int = posmod(x0 + 1, period_x)
	var py0: int = posmod(y0, period_y)
	var py1: int = posmod(y0 + 1, period_y)
	var n00: float = _h(px0, py0, seed_v)
	var n10: float = _h(px1, py0, seed_v)
	var n01: float = _h(px0, py1, seed_v)
	var n11: float = _h(px1, py1, seed_v)
	return lerpf(lerpf(n00, n10, sx), lerpf(n01, n11, sx), sy)


static func _fbm_tile(u: float, v: float, freq: int, seed_v: int) -> float:
	return (
		_smooth_noise(u * freq, v * freq, freq, freq, seed_v) * 0.56
		+ _smooth_noise(u * freq * 2.0, v * freq * 2.0, freq * 2, freq * 2, seed_v + 17) * 0.30
		+ _smooth_noise(u * freq * 4.0, v * freq * 4.0, freq * 4, freq * 4, seed_v + 41) * 0.14
	)


static func _height_to_normal(heights: PackedFloat32Array, w: int, h: int, strength: float) -> ImageTexture:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y: int in range(h):
		for x: int in range(w):
			var hl: float = heights[y * w + posmod(x - 1, w)]
			var hr: float = heights[y * w + posmod(x + 1, w)]
			var hu: float = heights[posmod(y - 1, h) * w + x]
			var hd: float = heights[posmod(y + 1, h) * w + x]
			var n: Vector3 = Vector3((hl - hr) * strength, (hu - hd) * strength, 1.0).normalized()
			img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0))
	return ImageTexture.create_from_image(img)


static func _make_pbr_mat(albedo: Texture2D, normal: Texture2D = null, rough: Texture2D = null, rough_val: float = 0.78, uv_scale: Vector3 = Vector3.ONE) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = albedo
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = rough_val
	if normal != null:
		mat.normal_enabled = true
		mat.normal_texture = normal
		mat.normal_scale = 1.0
	if rough != null:
		mat.roughness_texture = rough
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.roughness = 1.0
	mat.uv1_scale = uv_scale
	return mat


static func build_all_materials() -> Dictionary:
	var mats: Dictionary = {}

	# 1. 青灰湿石板（方正拼缝 + 水洼高反射长街反光 + 缝隙微苔）
	var cob: Dictionary = _gen_flagstones(128, 128, true, 11)
	mats["street_wet"] = _make_pbr_mat(cob["albedo"], cob["normal"], cob["rough"], 1.0, Vector3(7.0, 3.6, 1.0))
	mats["street_wet"].metallic = 0.24
	mats["street_wet"].specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX

	var cob_walk: Dictionary = _gen_flagstones(128, 128, false, 29)
	mats["street_walk"] = _make_pbr_mat(cob_walk["albedo"], cob_walk["normal"], cob_walk["rough"], 1.0, Vector3(6.8, 1.05, 1.0))
	mats["street_walk"].metallic = 0.28

	# 2. 石栏杆/台阶/拱桥青石
	var curb: Dictionary = _gen_curb_stone(64, 64, 47)
	mats["curb_stone"] = _make_pbr_mat(curb["albedo"], curb["normal"], curb["rough"], 1.0, Vector3(2.2, 1.0, 1.0))
	mats["plinth_stone"] = _make_pbr_mat(curb["albedo"], curb["normal"], curb["rough"], 1.0, Vector3(3.0, 1.0, 1.0))

	# 3. 江南小青瓦（饱满深青蓝、雨湿微亮瓦脊）
	var roof: Dictionary = _gen_roof_tiles(128, 128, 61)
	mats["roof_tile"] = _make_pbr_mat(roof["albedo"], roof["normal"], roof["rough"], 1.0, Vector3(2.3, 1.7, 1.0))
	mats["roof_tile"].metallic = 0.14
	mats["roof_tile_far"] = _make_pbr_mat(roof["albedo"], roof["normal"], null, 0.68, Vector3(1.8, 1.4, 1.0))
	mats["roof_tile_far"].albedo_color = Color(0.56, 0.65, 0.72)

	# 4. 粉墙（温润冷灰白，墙脚受潮青斑）
	var wall: Dictionary = _gen_plaster_wall(128, 128, 73)
	mats["plaster"] = _make_pbr_mat(wall["albedo"], wall["normal"], null, 0.90, Vector3(1.4, 1.0, 1.0))
	mats["plaster"].albedo_color = Color(0.76, 0.75, 0.72)
	mats["plaster_far"] = _make_pbr_mat(wall["albedo"], null, null, 0.94, Vector3(1.0, 1.0, 1.0))
	mats["plaster_far"].albedo_color = Color(0.60, 0.67, 0.73)

	# 5. 深栗木构与窗台暗木
	var wood: Dictionary = _gen_wood(64, 64, Color(0.22, 0.14, 0.09), 89)
	mats["wood_dark"] = _make_pbr_mat(wood["albedo"], wood["normal"], null, 0.64, Vector3(2.0, 1.0, 1.0))
	var sill: Dictionary = _gen_wood(64, 64, Color(0.16, 0.10, 0.06), 97)
	mats["wood_sill"] = _make_pbr_mat(sill["albedo"], sill["normal"], null, 0.34, Vector3(2.2, 1.0, 1.0))
	var bamboo_blind: Dictionary = _gen_bamboo_blind(64, 64)
	mats["bamboo_blind"] = _make_pbr_mat(bamboo_blind["albedo"], bamboo_blind["normal"], null, 0.76, Vector3(2.0, 1.0, 1.0))
	var bridge_wood: Dictionary = _gen_wood(64, 64, Color(0.25, 0.18, 0.12), 103)
	mats["wood_jetty"] = _make_pbr_mat(bridge_wood["albedo"], bridge_wood["normal"], null, 0.62, Vector3(2.4, 1.0, 1.0))

	# 6. 雕花暖光木窗（厚实深木格，克制琥珀微光，绝不发白过曝）
	var win: Dictionary = _gen_lattice_window(64, 64)
	var win_mat: StandardMaterial3D = _make_pbr_mat(win["albedo"], null, null, 0.62)
	win_mat.emission_enabled = true
	win_mat.emission = Color(0.98, 0.50, 0.15)
	win_mat.emission_texture = win["emission"]
	win_mat.emission_energy_multiplier = 0.46
	mats["lattice_window"] = win_mat

	var win_upper: StandardMaterial3D = _make_pbr_mat(win["albedo"], null, null, 0.65)
	win_upper.emission_enabled = true
	win_upper.emission = Color(0.92, 0.50, 0.18)
	win_upper.emission_texture = win["emission"]
	win_upper.emission_energy_multiplier = 0.30
	mats["lattice_window_upper"] = win_upper

	# 客栈敞窗内堂暗暖木壁背景（压暗暖色，突出窗前的陶掌柜与白碗/拓印）
	var interior_mat: StandardMaterial3D = StandardMaterial3D.new()
	interior_mat.albedo_texture = _gen_inn_interior(64, 64)
	interior_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	interior_mat.emission_enabled = true
	interior_mat.emission = Color(0.88, 0.44, 0.14)
	interior_mat.emission_texture = interior_mat.albedo_texture
	interior_mat.emission_energy_multiplier = 0.16
	interior_mat.roughness = 0.90
	mats["inn_interior"] = interior_mat

	# 7. 墨青油纸伞（细腻竹骨辐射线，柔和哑湿高光）
	var umb: Dictionary = _gen_umbrella_canopy(64, 64)
	mats["umbrella_canopy"] = _make_pbr_mat(umb["albedo"], null, umb["rough"], 1.0)
	mats["umbrella_canopy"].cull_mode = BaseMaterial3D.CULL_DISABLED
	mats["umbrella_canopy"].metallic = 0.02

	# 8. 屋脊砖、铁件、灯笼琥珀灯纸
	var ridge_mat: StandardMaterial3D = StandardMaterial3D.new()
	ridge_mat.albedo_color = Color(0.14, 0.17, 0.20)
	ridge_mat.roughness = 0.70
	mats["ridge"] = ridge_mat

	var lantern_tex: ImageTexture = _gen_lantern_paper(48, 48)
	var lantern_mat: StandardMaterial3D = StandardMaterial3D.new()
	lantern_mat.albedo_texture = lantern_tex
	lantern_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	lantern_mat.emission_enabled = true
	lantern_mat.emission = Color(1.0, 0.52, 0.12)
	lantern_mat.emission_texture = lantern_tex
	lantern_mat.emission_energy_multiplier = 2.4
	lantern_mat.roughness = 0.65
	mats["lantern_paper"] = lantern_mat

	var iron_mat: StandardMaterial3D = StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.11, 0.11, 0.13)
	iron_mat.metallic = 0.68
	iron_mat.roughness = 0.42
	mats["iron"] = iron_mat

	# 9. 乌篷船与酒坛/柴堆
	var boat_hull: StandardMaterial3D = StandardMaterial3D.new()
	boat_hull.albedo_color = Color(0.19, 0.13, 0.09)
	boat_hull.roughness = 0.56
	mats["boat_hull"] = boat_hull

	var boat_awning: StandardMaterial3D = StandardMaterial3D.new()
	boat_awning.albedo_color = Color(0.20, 0.19, 0.17)
	boat_awning.roughness = 0.80
	mats["boat_awning"] = boat_awning

	var jar_mat: StandardMaterial3D = StandardMaterial3D.new()
	jar_mat.albedo_color = Color(0.24, 0.14, 0.10)
	jar_mat.roughness = 0.38
	mats["clay_jar"] = jar_mat

	# 10. 竹叶、垂柳柳丝、苔绿爬藤与小黄花
	var leaf_mat: StandardMaterial3D = StandardMaterial3D.new()
	leaf_mat.albedo_texture = _gen_bamboo_leaf_cluster(64, 64)
	leaf_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	leaf_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	leaf_mat.alpha_scissor_threshold = 0.45
	leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf_mat.roughness = 0.58
	mats["bamboo_leaf"] = leaf_mat

	var willow_mat: StandardMaterial3D = StandardMaterial3D.new()
	willow_mat.albedo_texture = _gen_willow_curtain(64, 128)
	willow_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	willow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	willow_mat.alpha_scissor_threshold = 0.45
	willow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	willow_mat.roughness = 0.68
	mats["willow_curtain"] = willow_mat

	var flower_mat: StandardMaterial3D = StandardMaterial3D.new()
	flower_mat.albedo_texture = _gen_flower_bush(48, 48)
	flower_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	flower_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	flower_mat.alpha_scissor_threshold = 0.45
	flower_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flower_mat.roughness = 0.72
	mats["flower_bush"] = flower_mat

	var culm_mat: StandardMaterial3D = StandardMaterial3D.new()
	culm_mat.albedo_color = Color(0.20, 0.34, 0.19)
	culm_mat.roughness = 0.48
	mats["bamboo_culm"] = culm_mat

	var bark_mat: StandardMaterial3D = StandardMaterial3D.new()
	bark_mat.albedo_color = Color(0.16, 0.13, 0.11)
	bark_mat.roughness = 0.88
	mats["tree_bark"] = bark_mat

	# 11. 竖挂木质「陶記客棧」招牌（无自发光冲白，字迹清晰锐利）
	var plaque_mat: StandardMaterial3D = StandardMaterial3D.new()
	plaque_mat.albedo_texture = _gen_vertical_signboard(64, 192)
	plaque_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	plaque_mat.roughness = 0.56
	plaque_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats["inn_signboard"] = plaque_mat

	# 12. 干地圈 + 黑漆碎屑 + 向东湿脚印（低对比自然干石，关 DoF/Glow 仍清晰可辨）
	var dry_mat: StandardMaterial3D = StandardMaterial3D.new()
	dry_mat.albedo_texture = _gen_dry_ground_decal(208, 128)
	dry_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	dry_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dry_mat.roughness = 0.96
	dry_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats["dry_ground_decal"] = dry_mat

	# 13. 接触影
	var shadow_mat: StandardMaterial3D = StandardMaterial3D.new()
	shadow_mat.albedo_texture = _gen_contact_shadow(48, 48)
	shadow_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mats["contact_shadow"] = shadow_mat

	# 14. 河水（冷青碧色，高镜面反射桥拱与船灯）
	var water_mat: StandardMaterial3D = StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.14, 0.28, 0.33, 0.96)
	water_mat.roughness = 0.06
	water_mat.metallic = 0.42
	water_mat.normal_enabled = true
	water_mat.normal_texture = _gen_water_normal(64, 64)
	water_mat.normal_scale = 0.18
	water_mat.uv1_scale = Vector3(12.0, 6.0, 1.0)
	mats["water"] = water_mat

	# 15. 前景右檐专用材质
	var fg_tile: StandardMaterial3D = mats["roof_tile"].duplicate() as StandardMaterial3D
	fg_tile.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mats["fg_roof_tile"] = fg_tile
	var fg_wood: StandardMaterial3D = mats["wood_dark"].duplicate() as StandardMaterial3D
	fg_wood.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mats["fg_wood_dark"] = fg_wood

	# 16. 精致半透明热气像素片
	var steam_mat: StandardMaterial3D = StandardMaterial3D.new()
	steam_mat.albedo_texture = _gen_steam_wisp(24, 32)
	steam_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steam_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mats["steam_wisp"] = steam_mat

	return mats


static func _gen_flagstones(w: int, h: int, heavy_joints: bool, seed_v: int) -> Dictionary:
	var alb: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rgh: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var hgt: PackedFloat32Array = PackedFloat32Array()
	hgt.resize(w * h)
	var rows: int = 4
	var row_h: int = h / rows
	var cols: int = 4
	var col_w: int = w / cols

	for y: int in range(h):
		var r_idx: int = y / row_h
		var ly: int = y % row_h
		var stagger: int = (col_w / 2) if (r_idx % 2 == 1) else 0
		for x: int in range(w):
			var sx: int = posmod(x + stagger, w)
			var c_idx: int = sx / col_w
			var lx: int = sx % col_w
			var tile_hash: float = _h(c_idx, r_idx, seed_v)
			var edge: int = mini(mini(lx, col_w - 1 - lx), mini(ly, row_h - 1 - ly))
			var is_joint: bool = (edge == 0) or (heavy_joints and edge == 1 and _h(x, y, seed_v + 5) < 0.28)
			var u: float = float(x) / float(w)
			var v: float = float(y) / float(h)
			var grain: float = _fbm_tile(u, v, 8, seed_v + 9)
			var puddle: float = _fbm_tile(u, v, 3, seed_v + 101)
			var wet_factor: float = clampf((puddle - 0.40) * 4.2, 0.0, 1.0)

			var col: Color
			var rv: float
			var hv: float
			if is_joint:
				if _h(x, y, seed_v + 33) > 0.72 and heavy_joints:
					col = Color(0.18, 0.26, 0.17)
				else:
					col = Color(0.13, 0.16, 0.19)
				rv = 0.74 - wet_factor * 0.36
				hv = 0.10
			else:
				var base_luma: float = 0.27 + (tile_hash - 0.5) * 0.09 + (grain - 0.5) * (0.09 if heavy_joints else 0.04)
				col = Color(
					clampf(base_luma * 0.84, 0.13, 0.46),
					clampf(base_luma * 0.99, 0.17, 0.52),
					clampf(base_luma * 1.15, 0.21, 0.58)
				)
				if edge == 1:
					col = col.darkened(0.20)
				elif ly == 1 or lx == 1:
					col = col.lightened(0.12)
				# 水洼微凉青色并极光滑以映出琥珀灯影
				col = col.lerp(col.darkened(0.22) * Color(0.86, 1.00, 1.12), wet_factor * 0.65)
				rv = lerpf(0.80, 0.06, wet_factor)
				hv = 0.78 + (tile_hash - 0.5) * 0.08 + (grain - 0.5) * 0.06
				# 偶见雨后落花黄瓣
				if heavy_joints and _h(x / 2, y / 2, seed_v + 99) > 0.993 and edge > 3:
					col = Color(0.82, 0.70, 0.22)
					rv = 0.45
			alb.set_pixel(x, y, col)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))
			hgt[y * w + x] = hv

	return {
		"albedo": ImageTexture.create_from_image(alb),
		"normal": _height_to_normal(hgt, w, h, 3.4),
		"rough": ImageTexture.create_from_image(rgh)
	}


static func _gen_curb_stone(w: int, h: int, seed_v: int) -> Dictionary:
	var alb: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rgh: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var hgt: PackedFloat32Array = PackedFloat32Array()
	hgt.resize(w * h)
	for y: int in range(h):
		for x: int in range(w):
			var block: int = (x / 16) + (y / 16) * 7
			var tone: float = 0.28 + (_h(block, 3, seed_v) - 0.5) * 0.07
			var g: float = _fbm_tile(float(x) / w, float(y) / h, 6, seed_v + 3)
			var joint: bool = (x % 16 == 0) or (y % 16 == 0)
			var damp: float = clampf(float(y) / float(h), 0.0, 1.0)
			var col: Color = Color(tone * 0.88, tone * 0.99, tone * 1.08).lightened((g - 0.5) * 0.08)
			if joint:
				col = Color(0.11, 0.14, 0.16)
			col = col.darkened(damp * 0.20)
			if y > h - 12 and _h(x, y, seed_v + 12) > 0.55:
				col = col.lerp(Color(0.20, 0.30, 0.19), 0.50)
			var rv: float = lerpf(0.82, 0.36, damp)
			alb.set_pixel(x, y, col)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))
			hgt[y * w + x] = 0.15 if joint else 0.72 + (g - 0.5) * 0.08
	return {
		"albedo": ImageTexture.create_from_image(alb),
		"normal": _height_to_normal(hgt, w, h, 3.0),
		"rough": ImageTexture.create_from_image(rgh)
	}


static func _gen_roof_tiles(w: int, h: int, seed_v: int) -> Dictionary:
	var alb: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rgh: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var hgt: PackedFloat32Array = PackedFloat32Array()
	hgt.resize(w * h)
	var cols: int = 16
	var col_w: float = float(w) / float(cols)
	var rows: int = 8
	var row_h: int = h / rows

	for y: int in range(h):
		var r_idx: int = y / row_h
		var ly: int = y % row_h
		for x: int in range(w):
			var c_f: float = float(x) / col_w
			var c_idx: int = int(floor(c_f))
			var phase: float = (c_f - float(c_idx)) * TAU
			var wave: float = (sin(phase - PI * 0.5) + 1.0) * 0.5
			var lap_shadow: float = 1.0 if ly >= 2 else (0.50 if ly == 1 else 0.30)
			var tile_var: float = (_h(c_idx, r_idx, seed_v) - 0.5) * 0.06
			var grain: float = _fbm_tile(float(x) / w, float(y) / h, 6, seed_v + 13)
			var luma: float = (0.14 + wave * 0.16 + tile_var + (grain - 0.5) * 0.03) * lap_shadow
			var col: Color = Color(luma * 0.84, luma * 0.98, luma * 1.16)
			if wave < 0.28 and _h(x / 2, y / 2, seed_v + 41) > 0.72:
				col = col.lerp(Color(0.18, 0.27, 0.19), 0.42)
			var rv: float = lerpf(0.58, 0.18, wave * (0.4 + grain * 0.6))
			alb.set_pixel(x, y, col)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))
			hgt[y * w + x] = wave * 0.88 * lap_shadow
	return {
		"albedo": ImageTexture.create_from_image(alb),
		"normal": _height_to_normal(hgt, w, h, 4.8),
		"rough": ImageTexture.create_from_image(rgh)
	}


static func _gen_plaster_wall(w: int, h: int, seed_v: int) -> Dictionary:
	var alb: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var hgt: PackedFloat32Array = PackedFloat32Array()
	hgt.resize(w * h)
	for y: int in range(h):
		var vy: float = float(y) / float(h)
		for x: int in range(w):
			var ux: float = float(x) / float(w)
			var g: float = _fbm_tile(ux, vy, 5, seed_v)
			var streak: float = _fbm_tile(ux * 3.0, vy * 0.4, 4, seed_v + 19)
			var base: Color = Color(0.84, 0.83, 0.79).darkened((1.0 - g) * 0.12)
			if vy < 0.20:
				base = base.darkened((0.20 - vy) * 1.25)
			if vy > 0.72:
				var damp: float = (vy - 0.72) / 0.28
				base = base.lerp(Color(0.46, 0.49, 0.48), damp * (0.42 + streak * 0.38))
			alb.set_pixel(x, y, base)
			hgt[y * w + x] = 0.5 + (g - 0.5) * 0.25
	return {
		"albedo": ImageTexture.create_from_image(alb),
		"normal": _height_to_normal(hgt, w, h, 1.4)
	}


static func _gen_wood(w: int, h: int, tint: Color, seed_v: int) -> Dictionary:
	var alb: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var hgt: PackedFloat32Array = PackedFloat32Array()
	hgt.resize(w * h)
	for y: int in range(h):
		var plank_gap: bool = (y % 16 == 0)
		for x: int in range(w):
			var grain: float = _fbm_tile(float(x) / w, float(y) / h * 3.5, 4, seed_v)
			var fiber: float = sin(float(y) * 0.85 + grain * 4.0) * 0.5 + 0.5
			var col: Color = tint.lightened((fiber - 0.5) * 0.08 + (grain - 0.5) * 0.05)
			if plank_gap:
				col = tint.darkened(0.45)
			alb.set_pixel(x, y, col)
			hgt[y * w + x] = 0.16 if plank_gap else 0.55 + fiber * 0.18
	return {
		"albedo": ImageTexture.create_from_image(alb),
		"normal": _height_to_normal(hgt, w, h, 2.2)
	}


static func _gen_bamboo_blind(w: int, h: int) -> Dictionary:
	var alb: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var hgt: PackedFloat32Array = PackedFloat32Array()
	hgt.resize(w * h)
	for y: int in range(h):
		var slat: bool = (y % 4 == 0)
		for x: int in range(w):
			var cord: bool = (x == 14 or x == 32 or x == 50)
			var col: Color = Color(0.56, 0.44, 0.25) if not slat else Color(0.28, 0.21, 0.12)
			if cord:
				col = Color(0.26, 0.18, 0.10)
			alb.set_pixel(x, y, col)
			hgt[y * w + x] = 0.25 if slat else 0.78
	return {
		"albedo": ImageTexture.create_from_image(alb),
		"normal": _height_to_normal(hgt, w, h, 2.6)
	}


static func _gen_lattice_window(w: int, h: int) -> Dictionary:
	var alb: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var em: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y: int in range(h):
		for x: int in range(w):
			var border: bool = x < 5 or x >= w - 5 or y < 5 or y >= h - 5
			var mid_v: bool = absi(x - w / 2) <= 2 or absi(x - w / 4) <= 1 or absi(x - 3 * w / 4) <= 1
			var mid_h: bool = absi(y - h / 2) <= 2 or y == 16 or y == 17 or y == 46 or y == 47
			if border or mid_v or mid_h:
				alb.set_pixel(x, y, Color(0.14, 0.09, 0.06))
				em.set_pixel(x, y, Color(0.0, 0.0, 0.0))
			else:
				var warm: float = 0.88 - float(y) / float(h) * 0.28
				alb.set_pixel(x, y, Color(0.92, 0.64, 0.28) * (0.62 + warm * 0.38))
				em.set_pixel(x, y, Color(warm * 0.85, warm * 0.62, warm * 0.32))
	return {
		"albedo": ImageTexture.create_from_image(alb),
		"emission": ImageTexture.create_from_image(em)
	}


static func _gen_inn_interior(w: int, h: int) -> ImageTexture:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y: int in range(h):
		for x: int in range(w):
			var shelf: bool = (y == 20 or y == 21 or y == 36 or y == 37) and x > 6 and x < w - 6
			var post: bool = x < 4 or x >= w - 4 or absi(x - 20) <= 1 or absi(x - 44) <= 1
			if post or shelf:
				img.set_pixel(x, y, Color(0.14, 0.09, 0.06))
			elif y > 10 and y < 20 and (x % 9 >= 2 and x % 9 <= 6):
				img.set_pixel(x, y, Color(0.32, 0.21, 0.14))
			else:
				var g: float = clampf(1.0 - Vector2(float(x) - 32.0, float(y) - 34.0).length() / 42.0, 0.2, 1.0)
				img.set_pixel(x, y, Color(0.56, 0.34, 0.16) * g)
	return ImageTexture.create_from_image(img)


static func _gen_lantern_paper(w: int, h: int) -> ImageTexture:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y: int in range(h):
		var vy: float = float(y) / float(h)
		var horiz_rib: bool = (y % 8 == 0)
		for x: int in range(w):
			var vert_rib: bool = (x % 8 == 0)
			var belly: float = sin(vy * PI)
			var col: Color = Color(1.0, 0.56 + belly * 0.24, 0.14 + belly * 0.14)
			if horiz_rib or vert_rib:
				col = Color(0.68, 0.24, 0.05)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _gen_umbrella_canopy(w: int, h: int) -> Dictionary:
	var alb: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rgh: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y: int in range(h):
		var vy: float = float(y) / float(h)
		for x: int in range(w):
			var rib: bool = posmod(x, 8) == 0
			var rim: bool = vy > 0.88
			var col: Color = Color(0.10, 0.29, 0.34).lightened((1.0 - vy) * 0.10)
			if rib:
				col = Color(0.32, 0.24, 0.16)
			elif rim:
				col = Color(0.06, 0.16, 0.20)
			var rv: float = 0.54 if not rib else 0.80
			alb.set_pixel(x, y, col)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))
	return {
		"albedo": ImageTexture.create_from_image(alb),
		"rough": ImageTexture.create_from_image(rgh)
	}


static func _gen_bamboo_leaf_cluster(w: int, h: int) -> ImageTexture:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var leaves: Array = [
		[Vector2(30, 34), -0.60, 26.0, 4.4],
		[Vector2(30, 34), -0.10, 28.0, 4.6],
		[Vector2(30, 34), 0.38, 26.0, 4.2],
		[Vector2(30, 34), 0.92, 23.0, 3.8],
		[Vector2(30, 34), -1.20, 22.0, 3.6],
		[Vector2(30, 34), 2.55, 22.0, 3.8],
		[Vector2(30, 34), -2.40, 21.0, 3.5]
	]
	for lf: Array in leaves:
		var origin: Vector2 = lf[0]
		var ang: float = lf[1]
		var length: float = lf[2]
		var max_hw: float = lf[3]
		var dir: Vector2 = Vector2(cos(ang), sin(ang))
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		for s: int in range(int(length)):
			var t: float = float(s) / length
			var hw: float = sin(t * PI) * max_hw
			var center: Vector2 = origin + dir * float(s)
			for o: int in range(-int(ceil(hw)), int(ceil(hw)) + 1):
				var px: int = int(round(center.x + perp.x * float(o)))
				var py: int = int(round(center.y + perp.y * float(o)))
				if px < 0 or px >= w or py < 0 or py >= h:
					continue
				var tone: Color = Color(0.11, 0.24, 0.13) if t < 0.24 else (Color(0.28, 0.49, 0.24) if o < 0 else Color(0.16, 0.34, 0.17))
				if t > 0.72 and o <= 0:
					tone = tone.lightened(0.14)
				img.set_pixel(px, py, tone)
	return ImageTexture.create_from_image(img)


static func _gen_willow_curtain(w: int, h: int) -> ImageTexture:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var strands: Array = [
		[8, 118, 0.8], [18, 102, -0.5], [27, 124, 0.3], [36, 94, 0.6],
		[46, 116, -0.4], [55, 88, 0.2]
	]
	for st: Array in strands:
		var sx: float = float(st[0])
		var length: int = int(st[1])
		var drift: float = float(st[2])
		for y: int in range(length):
			var cx: int = int(round(sx + sin(float(y) * 0.06) * 2.5 + drift * float(y) * 0.08))
			if cx >= 0 and cx < w:
				img.set_pixel(cx, y, Color(0.18, 0.28, 0.14))
			if y % 6 == 0 and y > 4:
				var side: int = 1 if (y / 6) % 2 == 0 else -1
				for d: int in range(1, 5):
					var lx: int = cx + side * d
					var ly: int = y + d * 2
					if lx >= 0 and lx < w and ly >= 0 and ly < h:
						var lc: Color = Color(0.28, 0.44, 0.19) if d < 3 else Color(0.38, 0.56, 0.24)
						img.set_pixel(lx, ly, lc)
						if ly + 1 < h:
							img.set_pixel(lx, ly + 1, lc.darkened(0.16))
	return ImageTexture.create_from_image(img)


static func _gen_flower_bush(w: int, h: int) -> ImageTexture:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y: int in range(8, h):
		for x: int in range(4, w - 4):
			var d: float = Vector2((float(x) - 24.0) / 19.0, (float(y) - 30.0) / 18.0).length()
			var n: float = (_h(x / 2, y / 2, 501) - 0.5) * 0.45
			if d + n < 0.92:
				var col: Color = Color(0.14, 0.28, 0.15) if d > 0.52 else Color(0.24, 0.44, 0.22)
				img.set_pixel(x, y, col)
	var blossoms: Array[Vector2i] = [
		Vector2i(14, 22), Vector2i(22, 16), Vector2i(32, 20), Vector2i(26, 28),
		Vector2i(18, 32), Vector2i(35, 31), Vector2i(29, 38)
	]
	for b: Vector2i in blossoms:
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				if absi(dx) + absi(dy) <= 1:
					img.set_pixel(b.x + dx, b.y + dy, Color(0.95, 0.80, 0.22) if dx == 0 and dy == 0 else Color(0.84, 0.64, 0.14))
	return ImageTexture.create_from_image(img)


static func _gen_dry_ground_decal(w: int, h: int) -> ImageTexture:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var center: Vector2 = Vector2(68.0, 62.0)
	var rx: float = 48.0
	var ry: float = 36.0
	# 柔和不规则干地斑块（不过于死圆）
	for y: int in range(h):
		for x: int in range(w):
			var dx: float = (float(x) - center.x) / rx
			var dy: float = (float(y) - center.y) / ry
			var d: float = sqrt(dx * dx + dy * dy)
			var n: float = (_fbm_tile(float(x) / w, float(y) / h, 5, 211) - 0.5) * 0.52
			if d + n < 0.95:
				var alpha: float = clampf((0.95 - (d + n)) * 1.9, 0.0, 0.58)
				var col: Color = Color(0.47, 0.46, 0.43, alpha)
				if d + n > 0.68:
					col = Color(0.28, 0.30, 0.31, alpha * 0.72)
				img.set_pixel(x, y, col)
	# 黑漆碎屑与墨色鱼鳞
	var flakes: Array[Vector2i] = [
		Vector2i(48, 56), Vector2i(62, 74), Vector2i(78, 58), Vector2i(88, 72),
		Vector2i(70, 48), Vector2i(56, 46), Vector2i(94, 54), Vector2i(74, 80)
	]
	for idx: int in range(flakes.size()):
		var fp: Vector2i = flakes[idx]
		for dy: int in range(-2, 3):
			for dx: int in range(-3, 4):
				if absi(dx) + absi(dy) <= 3:
					var px: int = fp.x + dx
					var py: int = fp.y + dy
					if px >= 0 and px < w and py >= 0 and py < h:
						img.set_pixel(px, py, Color(0.28, 0.36, 0.42) if (dx == -1 and dy == -1 and idx % 2 == 0) else Color(0.05, 0.06, 0.09))
	# 清晰的 4 枚向东湿脚印
	for fp: Vector2i in [Vector2i(118, 56), Vector2i(140, 70), Vector2i(162, 55), Vector2i(184, 69)]:
		for dy: int in range(-5, 6):
			for dx: int in range(-8, 9):
				var toe: bool = dx > 1 and (dx - 3) * (dx - 3) + dy * dy <= 18
				var heel: bool = dx <= -1 and (dx + 4) * (dx + 4) + dy * dy <= 12
				if toe or heel:
					var px: int = fp.x + dx
					var py: int = fp.y + dy
					if px >= 0 and px < w and py >= 0 and py < h:
						img.set_pixel(px, py, Color(0.04, 0.06, 0.09, 0.92))
	return ImageTexture.create_from_image(img)


static func _gen_contact_shadow(w: int, h: int) -> ImageTexture:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var cx: float = float(w) * 0.5
	var cy: float = float(h) * 0.5
	for y: int in range(h):
		for x: int in range(w):
			var d: float = Vector2((float(x) - cx) / (cx * 0.90), (float(y) - cy) / (cy * 0.72)).length()
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.03, 0.04, 0.06, a * a * 0.68))
	return ImageTexture.create_from_image(img)


static func _gen_steam_wisp(w: int, h: int) -> ImageTexture:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y: int in range(h):
		var vy: float = float(y) / float(h)
		var cx: float = float(w) * 0.5 + sin(vy * TAU * 1.4) * 3.5
		var hw: float = sin(vy * PI) * 5.2
		for x: int in range(w):
			var dx: float = absf(float(x) - cx)
			if dx <= hw:
				var a: float = (1.0 - dx / maxf(0.1, hw)) * sin(vy * PI) * 0.55
				img.set_pixel(x, y, Color(0.92, 0.95, 0.96, a))
	return ImageTexture.create_from_image(img)


## 竖挂旧木匾「陶記客棧」（干净温润木底 + 浓墨手绘楷意像素字）
static func _gen_vertical_signboard(w: int, h: int) -> ImageTexture:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y: int in range(h):
		for x: int in range(w):
			var border: bool = x < 4 or x >= w - 4 or y < 4 or y >= h - 4
			var inner: bool = (x == 7 or x == w - 8 or y == 7 or y == h - 8) and x >= 7 and x < w - 7 and y >= 7 and y < h - 7
			var g: float = _fbm_tile(float(x) / w, float(y) / h * 2.5, 4, 809)
			var wood: Color = Color(0.58, 0.44, 0.27).darkened((1.0 - g) * 0.18)
			if border:
				wood = Color(0.20, 0.13, 0.08)
			elif inner:
				wood = Color(0.26, 0.18, 0.11)
			img.set_pixel(x, y, wood)

	var ink: Color = Color(0.10, 0.07, 0.05)
	var glyphs: Array = [
		# 陶 (13x11)
		[
			"###...#######",
			"#.#...#.....#",
			"###...#.#####",
			"#.#..#..#....",
			"###..#.######",
			"#.#.....#...#",
			"#.#..########",
			"#.#..#..#..#.",
			"#.#..#..####.",
			"#....#..#...#",
			"#....########"
		],
		# 記 (13x11)
		[
			"..#...#######",
			"#####.......#",
			"......#######",
			"#####.#......",
			"......#.#####",
			".###..#.#...#",
			".#.#..#.#...#",
			".###..#.#...#",
			".#.#..#.#####",
			".###..#......",
			"......#######"
		],
		# 客 (13x11)
		[
			"......#......",
			".###########.",
			".#.........#.",
			"....#####....",
			"...#...#.....",
			"....###......",
			"..##...##....",
			".#.......#...",
			"..#########..",
			"..#.......#..",
			"..#########.."
		],
		# 棧 (13x11)
		[
			"..#...###..##",
			"#####..#...#.",
			"..#..########",
			".###...#..#..",
			"#.#.#.#######",
			"..#....#..#..",
			"..#...#####..",
			"..#...#.#..#.",
			"..#..##.#..#.",
			"..#.....#.#..",
			"..#...##...##"
		]
	]
	for gi: int in range(glyphs.size()):
		var g: Array = glyphs[gi]
		var ox: int = 12
		var oy: int = 14 + gi * 43
		_stamp_glyph(img, g, ox, oy, 3, ink)
	return ImageTexture.create_from_image(img)


static func _stamp_glyph(img: Image, rows: Array, ox: int, oy: int, scale: int, color: Color) -> void:
	for r: int in range(rows.size()):
		var row: String = str(rows[r])
		for c: int in range(row.length()):
			if row[c] == "#":
				for sy: int in range(scale):
					for sx: int in range(scale):
						var px: int = ox + c * scale + sx
						var py: int = oy + r * scale + sy
						if px >= 0 and px < img.get_width() and py >= 0 and py < img.get_height():
							img.set_pixel(px, py, color)


static func _gen_water_normal(w: int, h: int) -> ImageTexture:
	var hgt: PackedFloat32Array = PackedFloat32Array()
	hgt.resize(w * h)
	for y: int in range(h):
		for x: int in range(w):
			var u: float = float(x) / float(w)
			var v: float = float(y) / float(h)
			hgt[y * w + x] = sin(u * TAU * 2.0 + sin(v * TAU) * 1.2) * 0.4 + cos(v * TAU * 4.0) * 0.35 + _fbm_tile(u, v, 4, 307) * 0.25
	return _height_to_normal(hgt, w, h, 1.5)
