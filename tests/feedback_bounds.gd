extends SceneTree

var checks := 0
var failures := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", detail)


func _run() -> void:
	# 正式工程使用 canvas_items。另测原生 720 逻辑画布，给上下栏留出最小空间。
	var hd := Vector2i(1280, 720)
	var full := Vector2i(1920, 1080)
	await _viewport(hd, full)
	await _viewport(full, full)
	await _viewport(Vector2i(2560, 1440), full)
	await _viewport(hd, hd)
	if failures == 0:
		print("FEEDBACK_BOUNDS_PASS checks=", checks)
	quit(0 if failures == 0 else 1)


func _viewport(pixels: Vector2i, canvas: Vector2i) -> void:
	var view := SubViewport.new()
	view.size = pixels
	view.size_2d_override = canvas
	view.size_2d_override_stretch = true
	root.add_child(view)
	var battle: Node = load("res://world/qixi_bamboo.tscn").instantiate()
	view.add_child(battle)
	battle.start_ferry_battle("ledger")
	await process_frame
	await process_frame
	var ui: Control = battle._battle_ui
	var label := "%s canvas=%s " % [pixels, canvas]
	_check(ui.size.is_equal_approx(Vector2(canvas)), label + "canvas size")
	var top := 0.0
	var bottom := ui.size.y
	for panel: Node in ui.get_children():
		if panel.is_ancestor_of(battle._hud_title):
			top = panel.get_rect().end.y
		if panel.is_ancestor_of(battle._hud_log):
			bottom = panel.get_rect().position.y
	_check(top > 0.0 and bottom < ui.size.y, label + "real HUD bars")
	var area := Rect2(0, top, ui.size.x, bottom - top)
	# 重现截账追刀：押匣人退场，主角站在他左边，后排弩手的名牌正好在追击轨迹附近。
	var shen: Dictionary = battle._get_unit("mc_shen")
	var lu: Dictionary = battle._get_unit("ally")
	var bearer: Dictionary = battle._get_unit("enemy_bearer")
	shen.cell = Vector2i(8, 4)
	lu.cell = Vector2i(8, 5)
	bearer.alive = false
	var point: Vector3 = battle._cell_to_world(battle._get_unit("enemy_bearer").cell)
	var hit: Vector2 = battle.camera.unproject_position(point + Vector3.UP * 0.82)
	_pair(battle, hit, area, label + "bearer")
	_pair(battle, Vector2(5, top + 75), area, label + "top left")
	_pair(battle, ui.size - Vector2(5, 5), area, label + "bottom right")
	view.free()


func _pair(battle: Node, hit: Vector2, area: Rect2, label: String) -> void:
	var effects: Node = battle._effects
	var target: Sprite3D = battle._unit_actors["enemy_bearer"].sprite
	effects.clear()
	battle._refresh_battle_visuals()
	var bow: Label3D = battle._unit_actors["enemy_crossbow"].name_label
	var camera: Camera3D = battle.camera
	var center := camera.unproject_position(bow.global_position)
	var right := camera.unproject_position(bow.global_position + camera.global_basis.x)
	var scale_px := center.distance_to(right) * bow.pixel_size
	var text_px := bow.font.get_string_size(bow.text, HORIZONTAL_ALIGNMENT_LEFT, -1, bow.font_size)
	var half := (text_px * 0.5 + Vector2.ONE * bow.outline_size) * scale_px
	var plate := Rect2(center - half, half * 2)
	_check(bow.is_visible_in_tree() and plate.has_area(), label + " visible crossbow name")
	var first: float = effects.play_hit(Vector2.ZERO, hit, "hit", "正击  −24", target)
	var second: float = effects.play_hit(Vector2.ZERO, hit, "break", "过江刀 · 破防 −12", target)
	effects.set_process(false)
	_check(first == 0 and is_equal_approx(second, 0.155) and effects.PAUSE == 0.075, label + " timing")
	effects._layout_captions()
	var joint_frames := 0
	var overlaps_name := false
	# 用字体度量和实际描边重建每帧字框，不用布局函数的预留框作判据。
	for frame: int in range(102):
		var boxes: Array[Rect2] = []
		for fx: Dictionary in effects._active:
			var age: float = frame / 120.0 + fx.age
			if age < effects.PAUSE or age >= effects.LIFE:
				continue
			var at: Vector2 = effects._caption_position(fx, age - effects.PAUSE)
			var font: Font = effects._font
			var size: int = fx.font_size
			var text := font.get_string_size(fx.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
			var box := Rect2(at - Vector2(0, font.get_ascent(size)), text).grow(effects.OUTLINE)
			_check(area.encloses(box), "%s frame=%d HUD collision %s" % [label, frame, box])
			overlaps_name = overlaps_name or box.intersects(plate)
			boxes.append(box)
		if boxes.size() == 2:
			joint_frames += 1
			_check(not boxes[0].intersects(boxes[1]), "%s frame=%d overlapping captions" % [label, frame])
	_check(joint_frames > 45, label + " simultaneous captions")
	_check(not overlaps_name, label + " avoid crossbow name including outline")
	var last: Rect2 = effects._active.back().track
	effects._active.pop_front()
	effects._layout_captions()
	_check(effects._active.back().track == last, label + " follow-up stays put after first hit fades")
