extends SceneTree
## 仓库根目录执行 godot --headless --path art/taoji --script ../taoji_lite/export.gd
## 原稿只用于离线导入。逐格留边，防止小人在行走或翻转时带入相邻武器。

func _initialize() -> void:
	var base := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	var src := Image.load_from_file(base.path_join("art/taoji_lite/travellers.png"))
	if not src or src.get_size() != Vector2i(1402, 1122):
		quit(1)
		return
	var sheet := Image.create(160, 128, false, Image.FORMAT_RGBA8)
	var rows := [0, 278, 548, 841, 1122]
	for y: int in range(4):
		for x: int in range(5):
			var cell := src.get_region(Rect2i(x*280, rows[y], 280, rows[y+1]-rows[y]))
			cell.convert(Image.FORMAT_RGBA8)
			var bounds := cell.get_used_rect()
			var glyph := cell.get_region(bounds)
			glyph.fix_alpha_edges()
			var width := mini(30, roundi(30.0 * bounds.size.x / bounds.size.y))
			glyph.resize(width, 30, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(glyph, Rect2i(0, 0, width, 30), Vector2i(32*x + ((32-width) >> 1), 32*y + 1))
	var prop_sheet := Image.create(72, 18, false, Image.FORMAT_RGBA8)
	var props := preload("res://review_pixel/props.gd")
	for i: int in range(3):
		var tex := props.make(["shards", "chipped", "rubbing"][i])
		prop_sheet.blit_rect(tex.get_image(), Rect2i(0, 0, 24, 18), Vector2i(24 * i, 0))
	var dest := base.path_join("game/world")
	var ok := sheet.save_png(dest.path_join("travellers.png")) == OK
	ok = sheet.save_png("res://review_pixel/cast.png") == OK and ok
	ok = prop_sheet.save_png(dest.path_join("inn_props.png")) == OK and ok
	quit(0 if ok else 1)
