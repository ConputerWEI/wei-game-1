extends RefCounted

## 可复用的青溪镇可见性与物理键位回归套件（T1-16b）。
## 仅允许在 application/config/name 以 "wei_test_" 开头的隔离工程中运行，绝不触碰玩家真实存档目录。
## 注意：本类不调用 quit()，结束前会彻底释放场景节点、按键/动作状态与 GameState，以便与其它套件同进程串跑。

var checks: int = 0
var failures: int = 0
var completed: bool = false
var failure_messages: Array[String] = []

var _window: Window
var _tree: SceneTree


func _check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		failure_messages.append(label)
		printerr("FAIL " + label)


func _has_physical_binding(action: String, keycode: Key) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == keycode:
			return true
	return false


func _send_key_input(keycode: Key, pressed: bool, via_push: bool = false) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = pressed
	ev.echo = false
	if via_push:
		_window.push_input(ev)
	else:
		Input.parse_input_event(ev)


func _tap_physical_interact(keycode: Key) -> void:
	_send_key_input(keycode, true, true)
	_send_key_input(keycode, false, true)


func _walk_with_key(keycode: Key, steps: int = 10) -> void:
	_send_key_input(keycode, true, false)
	for _i: int in range(steps):
		await _tree.physics_frame
	_send_key_input(keycode, false, false)
	await _tree.physics_frame
	await _tree.physics_frame


func _release_all_inputs() -> void:
	for kc: Key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_E, KEY_SPACE]:
		_send_key_input(kc, false, false)
	for action: String in ["move_up", "move_down", "move_left", "move_right", "interact"]:
		if InputMap.has_action(action):
			Input.action_release(action)
	Input.flush_buffered_events()


func _settle_camera(town: Node, frames: int = 8) -> void:
	var cam: Camera3D = town.camera as Camera3D
	var body: CharacterBody3D = town.player_body as CharacterBody3D
	if cam != null and body != null:
		cam.position = body.position + Vector3(0.0, 8.6, 11.4)
		cam.look_at(body.position + Vector3(0.0, 0.8, -0.4), Vector3.UP)
	for _i: int in range(frames):
		await _tree.physics_frame


func _project_billboard_rect(cam: Camera3D, center: Vector3, half_w: float, half_h: float) -> Dictionary:
	var right: Vector3 = cam.global_basis.x * half_w
	var up: Vector3 = cam.global_basis.y * half_h
	var corners: Array[Vector3] = [
		center - right - up,
		center + right - up,
		center - right + up,
		center + right + up
	]
	var min_x: float = INF
	var min_y: float = INF
	var max_x: float = -INF
	var max_y: float = -INF
	for p: Vector3 in corners:
		if cam.is_position_behind(p):
			return {"valid": false, "rect": Rect2()}
		var s: Vector2 = cam.unproject_position(p)
		min_x = minf(min_x, s.x)
		min_y = minf(min_y, s.y)
		max_x = maxf(max_x, s.x)
		max_y = maxf(max_y, s.y)
	return {"valid": true, "rect": Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))}


func _project_mesh_rect(cam: Camera3D, mesh_node: MeshInstance3D) -> Dictionary:
	if mesh_node.mesh == null:
		return {"valid": false, "rect": Rect2()}
	var box: AABB = mesh_node.mesh.get_aabb()
	var xf: Transform3D = mesh_node.global_transform
	var min_x: float = INF
	var min_y: float = INF
	var max_x: float = -INF
	var max_y: float = -INF
	for ix: int in range(2):
		for iy: int in range(2):
			for iz: int in range(2):
				var local_p: Vector3 = box.position + Vector3(box.size.x * ix, box.size.y * iy, box.size.z * iz)
				var world_p: Vector3 = xf * local_p
				if cam.is_position_behind(world_p):
					return {"valid": false, "rect": Rect2()}
				var s: Vector2 = cam.unproject_position(world_p)
				min_x = minf(min_x, s.x)
				min_y = minf(min_y, s.y)
				max_x = maxf(max_x, s.x)
				max_y = maxf(max_y, s.y)
	return {"valid": true, "rect": Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))}


func _find_label_by_text(node: Node, target_text: String) -> Label3D:
	if node is Label3D and (node as Label3D).text == target_text:
		return node as Label3D
	for child: Node in node.get_children():
		var found: Label3D = _find_label_by_text(child, target_text)
		if found != null:
			return found
	return null


func _collect_bamboo_stalks(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh is CylinderMesh:
			var cyl: CylinderMesh = mi.mesh as CylinderMesh
			if cyl.height >= 3.0:
				out.append(mi)
	for child: Node in node.get_children():
		_collect_bamboo_stalks(child, out)


func _press_button(container: Node, label: String) -> bool:
	for child: Node in container.get_children():
		if child is Button and (child as Button).text == label:
			(child as Button).pressed.emit()
			return true
		if _press_button(child, label):
			return true
	return false


func _estimate_label_half_width(lbl: Label3D) -> float:
	var char_count: int = maxi(1, lbl.text.length())
	return (float(char_count * lbl.font_size) * 0.5 + float(lbl.outline_size)) * lbl.pixel_size


func run(window: Window) -> void:
	checks = 0
	failures = 0
	completed = false
	failure_messages.clear()

	_window = window
	_tree = window.get_tree()
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("wei_test_"):
		printerr("Use an isolated wei_test_ project (tools/test_godot.py) to run tests/town_scenarios.gd.")
		_check(false, "unsafe test namespace")
		return

	if _window.size.x <= 0 or _window.size.y <= 0:
		_window.size = Vector2i(1280, 720)
	var vp_rect: Rect2 = _window.get_visible_rect()

	# A. 核验 WASD 与 E / 空格 物理键映射
	_check(_has_physical_binding("move_up", KEY_W), "physical binding move_up=W")
	_check(_has_physical_binding("move_down", KEY_S), "physical binding move_down=S")
	_check(_has_physical_binding("move_left", KEY_A), "physical binding move_left=A")
	_check(_has_physical_binding("move_right", KEY_D), "physical binding move_right=D")
	_check(_has_physical_binding("interact", KEY_E), "physical binding interact=E")
	_check(_has_physical_binding("interact", KEY_SPACE), "physical binding interact=Space")

	var gs: Node = _window.get_node("GameState")
	var dl: Node = _window.get_node("DataLoader")
	gs.reset_new_game("沈清尘")

	var main: Node = (load("res://world/main.tscn") as PackedScene).instantiate()
	_window.add_child(main)
	_check(_press_button(main._title_overlay, "踏入青溪镇") and bool(main._hud_bar.visible), "start game from title")

	var town: Node = main._current_scene
	await _settle_camera(town, 8)
	var cam: Camera3D = town.camera as Camera3D
	var body: CharacterBody3D = town.player_body as CharacterBody3D
	var player_actor: Hd2dActor = town.player_actor as Hd2dActor
	var ajiu: Hd2dActor = town._actors["npc_ajiu"] as Hd2dActor
	var prompt: Label = town._prompt_label as Label

	# B. 出生点可见性、相机投影与阿九交谈
	_check(str(town._nearest_interactable.get("id", "")) == "npc_ajiu", "spawn nearest interactable is npc_ajiu")
	_check(prompt.visible and "阿九" in prompt.text, "spawn prompt visible for Ajiu")

	var p_lbl_proj: Dictionary = _project_billboard_rect(cam, player_actor.name_label.global_position, _estimate_label_half_width(player_actor.name_label), 0.18)
	var a_lbl_proj: Dictionary = _project_billboard_rect(cam, ajiu.name_label.global_position, _estimate_label_half_width(ajiu.name_label), 0.18)
	var a_spr_proj: Dictionary = _project_billboard_rect(cam, ajiu.sprite.global_position, 0.45, 0.65)
	_check(bool(p_lbl_proj["valid"]) and vp_rect.encloses(p_lbl_proj["rect"]), "player label inside viewport at spawn")
	_check(bool(a_lbl_proj["valid"]) and vp_rect.encloses(a_lbl_proj["rect"]), "Ajiu label inside viewport at spawn")
	_check(bool(a_spr_proj["valid"]) and vp_rect.encloses(a_spr_proj["rect"]), "Ajiu sprite inside viewport at spawn")
	_check(not (p_lbl_proj["rect"] as Rect2).intersects(a_lbl_proj["rect"] as Rect2), "player label does not overlap Ajiu label")
	_check(not (p_lbl_proj["rect"] as Rect2).intersects(a_spr_proj["rect"] as Rect2), "player label does not overlap Ajiu sprite")

	# 前景竹子不得遮挡底部交互提示框
	var prompt_rect: Rect2 = prompt.get_global_rect()
	var stalks: Array[MeshInstance3D] = []
	_collect_bamboo_stalks(town, stalks)
	var fg_bamboo_blocked: bool = false
	for stalk: MeshInstance3D in stalks:
		if stalk.global_position.z <= body.global_position.z:
			continue
		var sproj: Dictionary = _project_mesh_rect(cam, stalk)
		if bool(sproj["valid"]) and (sproj["rect"] as Rect2).intersects(prompt_rect):
			fg_bamboo_blocked = true
			print("INFO bamboo intersects prompt at ", stalk.global_position, " rect=", sproj["rect"])
	_check(not fg_bamboo_blocked, "foreground bamboo does not overlap prompt label")

	# 诊断记录周氏铁匠铺招牌投影（仅报告实测值，不掩盖现状）
	var smith_lbl: Label3D = _find_label_by_text(town, "周氏铁匠铺")
	if smith_lbl != null:
		var smith_at_spawn: Dictionary = _project_billboard_rect(cam, smith_lbl.global_position, _estimate_label_half_width(smith_lbl), 0.24)
		print("INFO smith_sign_spawn valid=", smith_at_spawn["valid"], " rect=", smith_at_spawn["rect"], " vp=", vp_rect, " enclosed=", bool(smith_at_spawn["valid"]) and vp_rect.encloses(smith_at_spawn["rect"]))

	# 用物理 E 键开启阿九交谈，再用物理空格键推进并关闭对白
	_tap_physical_interact(KEY_E)
	await _tree.physics_frame
	_check(gs.quest_stage == "letter_received", "physical E triggers e01_letter_pickup")
	_check(bool(main._dlg_panel.visible) and "阿九" in main._dlg_speakers, "Ajiu dialogue visible via E")
	for _i: int in range(6):
		if not bool(main._dlg_panel.visible):
			break
		_tap_physical_interact(KEY_SPACE)
		await _tree.physics_frame
	_check(not bool(main._dlg_panel.visible), "physical Space advances and closes Ajiu dialogue")

	# C. 物理 WASD 移动检查
	var pos0: Vector3 = body.position
	await _walk_with_key(KEY_D, 10)
	var pos1: Vector3 = body.position
	_check(pos1.x > pos0.x + 0.3, "physical D moves east")
	await _walk_with_key(KEY_S, 10)
	var pos2: Vector3 = body.position
	_check(pos2.z > pos1.z + 0.3, "physical S moves south")
	await _walk_with_key(KEY_A, 10)
	var pos3: Vector3 = body.position
	_check(pos3.x < pos2.x - 0.3, "physical A moves west")
	await _walk_with_key(KEY_W, 10)
	var pos4: Vector3 = body.position
	_check(pos4.z < pos3.z - 0.3, "physical W moves north")

	# 诊断记录靠近周铁匠时的招牌投影
	var zhou: Hd2dActor = town._actors["npc_zhou"] as Hd2dActor
	if smith_lbl != null and zhou != null:
		body.position = zhou.position + Vector3(0.0, 0.0, 1.2)
		await _settle_camera(town, 4)
		var smith_near_zhou: Dictionary = _project_billboard_rect(cam, smith_lbl.global_position, _estimate_label_half_width(smith_lbl), 0.24)
		print("INFO smith_sign_near_zhou valid=", smith_near_zhou["valid"], " rect=", smith_near_zhou["rect"], " vp=", vp_rect, " enclosed=", bool(smith_near_zhou["valid"]) and vp_rect.encloses(smith_near_zhou["rect"]))

	# D. 截账回镇：许郎中与苏晚晴位置分离、名字不重叠且均可分别交谈
	gs.quest_stage = "reported"
	gs.ferry_choice = "ledger"
	gs.affection["ally_su_met"] = true
	gs.flags["q_herb_done"] = false
	gs.flags["q_herb_collected"] = false
	gs.flags["rubbing_visible"] = true
	town.refresh_from_state()
	await _tree.physics_frame

	var xu: Hd2dActor = town._actors["npc_xu"] as Hd2dActor
	var su: Hd2dActor = town._actors["ally_su"] as Hd2dActor
	_check(xu.visible and su.visible, "Xu and Su both visible on ledger return")
	_check(Vector2(xu.position.x, xu.position.z).distance_to(Vector2(su.position.x, su.position.z)) >= 1.5, "Xu and Su separated >= 1.5m")

	# 靠近许郎中（微按 S 更新相机与最近交互对象）
	body.position = xu.position + Vector3(-0.3, 0.0, -1.6)
	await _walk_with_key(KEY_S, 4)
	await _settle_camera(town, 4)
	_check(str(town._nearest_interactable.get("id", "")) == "npc_xu", "nearest interactable is npc_xu")
	var xu_lbl_proj: Dictionary = _project_billboard_rect(cam, xu.name_label.global_position, _estimate_label_half_width(xu.name_label), 0.18)
	var su_lbl_proj: Dictionary = _project_billboard_rect(cam, su.name_label.global_position, _estimate_label_half_width(su.name_label), 0.18)
	_check(bool(xu_lbl_proj["valid"]) and vp_rect.encloses(xu_lbl_proj["rect"]), "Xu label inside viewport")
	_check(bool(su_lbl_proj["valid"]) and vp_rect.encloses(su_lbl_proj["rect"]), "Su label inside viewport")
	_check(not (xu_lbl_proj["rect"] as Rect2).intersects(su_lbl_proj["rect"] as Rect2), "Xu and Su labels do not overlap")

	_tap_physical_interact(KEY_E)
	await _tree.physics_frame
	_check(bool(main._dlg_panel.visible) and "许郎中" in main._dlg_speakers, "physical E talks to Xu")
	for _i: int in range(6):
		if not bool(main._dlg_panel.visible):
			break
		_tap_physical_interact(KEY_SPACE)
		await _tree.physics_frame
	_check(not bool(main._dlg_panel.visible), "physical Space closes Xu dialogue")

	# 向东以物理 D 键走到苏晚晴身旁
	var moved_to_su: bool = false
	for _step: int in range(16):
		await _walk_with_key(KEY_D, 4)
		if body.position.x >= su.position.x - 0.3:
			moved_to_su = true
			break
	await _settle_camera(town, 4)
	_check(moved_to_su, "walked east via physical D to Su")
	_check(str(town._nearest_interactable.get("id", "")) == "ally_su", "nearest interactable switched to ally_su")

	_tap_physical_interact(KEY_SPACE)
	await _tree.physics_frame
	_check(bool(main._dlg_panel.visible) and "苏晚晴" in main._dlg_speakers, "physical Space talks to Su")
	if str(dl.data_source) == "generated_json":
		_check(main._dlg_choices.size() >= 4, "Su dialogue exposes practice choices")
	if bool(main._dlg_panel.visible):
		main._close_dialogue()

	# 彻底清理输入状态、临时场景节点与全局状态，确保后续套件无污染
	_release_all_inputs()
	if main.get_parent() == _window:
		_window.remove_child(main)
	main.free()
	gs.reset_new_game()
	await _tree.process_frame
	await _tree.physics_frame
	completed = true
