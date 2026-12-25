extends Node3D

## HD-2D 青溪镇场景（Slice 1a/1b 完整动线与热区状态联动）。
## 涵盖：镇口、早摊长街、伞贩摊位、陶记客栈与窗台、镇外驿站、许氏医馆、周氏铁匠铺、出镇口。

static var depth_enabled := true
const WALK_FOV := 38.0
var street := preload("res://world/qixi_street.gd").new()

const MOVE_SPEED: float = 6.2
const INTERACT_RANGE: float = 2.9

var player_body: CharacterBody3D
var player_actor: Hd2dActor
var camera: Camera3D
var _focus := CameraAttributesPractical.new()

var _interactables: Array[Dictionary] = []
var _actors: Dictionary = {}
var _props: Dictionary = {}
var _nearest_interactable: Dictionary = {}
var _input_locked: bool = false
var _last_player := Vector3.INF
var _last_view := Vector2.ZERO
var _inn_beat: String = ""
var _ambusher: Hd2dActor
var _ambush_step := ""
const Ink := preload("res://ui/ink.gd")
var _prompt_label: Label
var _names := Control.new()
var _brush := Control.new()
var _sign_labels: Array[Label3D] = []
const GATE_SPAWN := Vector3(-9.6, 0.0, 2.3)


func _ready() -> void:
	_build_environment()
	_build_ground_and_buildings()
	_build_player()
	_build_npcs_and_props()
	_build_prompt_hud()
	EventBus.state_changed.connect(refresh_from_state)
	refresh_from_state()


func set_input_locked(locked: bool) -> void:
	_input_locked = locked
	_last_player = Vector3.INF
	if locked and player_actor != null:
		player_body.velocity = Vector3.ZERO
		player_actor.walk(Vector3.ZERO, 0.0)
	if _prompt_label != null and locked:
		_prompt_label.visible = false
	if not locked and is_node_ready():
		_update_nearest_interactable()


func place_player_at(spawn_id: String) -> void:
	if player_body == null:
		return
	match spawn_id:
		"inn":
			player_body.position = Vector3(0.0, 0.0, 1.5)
		"east_gate":
			player_body.position = Vector3(11.0, 0.0, 2.0)
		_:
			player_body.position = GATE_SPAWN


func refresh_from_state() -> void:
	_last_player = Vector3.INF
	if player_actor != null:
		player_actor.name_label.hide()

	var props: Dictionary = GameState.get_scene_props()
	var bowl_state: String = str(props.get("bowl_state", "empty"))
	var umbrella_empty: bool = bool(props.get("umbrella_empty", false))
	var rubbing_visible: bool = bool(props.get("rubbing_visible", false))
	var chen_awake: bool = bool(props.get("chen_awake", false))
	var ajiu_in_inn: bool = bool(props.get("ajiu_in_inn", false))

	# 陶记问话已结算，演出临时覆盖显示。存档只保留最终道具状态。
	if not _inn_beat.is_empty():
		bowl_state = "empty" if _inn_beat in ["letter", "listen"] else "inverted"
		umbrella_empty = _inn_beat == "fold"
	(_props["bowl_inverted"] as Node3D).visible = bowl_state == "inverted"
	# 白碗状态（空 -> 倒扣/破碎 -> 守渡线缺口白碗归还）
	(_props["bowl_broken"] as Node3D).visible = (bowl_state == "broken")
	(_props["bowl_chipped"] as Node3D).visible = (bowl_state == "returned_chipped")
	(_props["rubbing"] as Node3D).visible = rubbing_visible

	# 伞摊状态（交信前有人撑伞，交信后变干土+墨色鱼鳞）
	(_actors["clue_umbrella"] as Node3D).visible = not umbrella_empty
	(_props["umbrella_canopy"] as Node3D).visible = not umbrella_empty
	(_props["umbrella_scales"] as Node3D).visible = umbrella_empty

	# 阿九位置：开场在镇口，遇袭后移往渡口，仅守渡线战后回客栈
	var ajiu_node: Hd2dActor = _actors["npc_ajiu"]
	if GameState.quest_stage == "start" or GameState.quest_stage == "letter_received":
		ajiu_node.visible = true
		ajiu_node.position = Vector3(-11.2, 0.0, 0.4)
	elif ajiu_in_inn:
		ajiu_node.visible = true
		ajiu_node.position = Vector3(-1.4, 0.0, -1.6)
	else:
		ajiu_node.visible = false

	# 陈伯位置：驿站遇袭后移至医馆
	var chen_node: Hd2dActor = _actors["npc_chen"]
	if GameState.quest_stage in ["start", "letter_received", "inn_delivered"]:
		chen_node.visible = true
		chen_node.position = Vector3(5.8, 0.0, -2.18)
		chen_node.set_stance(Hd2dActor.FRAMES.npc_chen)
		chen_node.set_display_name("陈伯（驿站）")
	else:
		chen_node.visible = true
		chen_node.position = Vector3(1.8, 0.0, 6.2)
		chen_node.set_stance(Hd2dActor.FRAMES.npc_chen if chen_awake else Hd2dActor.INJURED)
		chen_node.set_display_name("陈伯（清醒）" if chen_awake else "陈伯（昏睡）")

	# 陆铮：遇袭后出现在驿站，战后在客栈外
	var lu_node: Hd2dActor = _actors["ally_lu"]
	lu_node.set_stance(Hd2dActor.FRAMES.ally_lu if GameState.flags.get("q_spear_done", false) else Hd2dActor.SABER)
	if GameState.quest_stage in ["ambush_done"]:
		lu_node.visible = true
		lu_node.position = Vector3(7.6, 0.0, -2.2)
	elif GameState.quest_stage in ["battle_won", "reported"]:
		lu_node.visible = true
		lu_node.position = Vector3(2.4, 0.0, -1.3)
	else:
		lu_node.visible = false

	# 苏晚晴：战后回镇出现（守渡在客栈旁，截账在医馆旁）
	var su_node: Hd2dActor = _actors["ally_su"]
	if GameState.quest_stage in ["battle_won", "reported"]:
		su_node.visible = true
		su_node.set_stance(Hd2dActor.TEND if ajiu_in_inn else Hd2dActor.FRAMES.ally_su)
		su_node.position = Vector3(-2.8, 0.0, -1.0) if GameState.ferry_choice == "rescue" else Vector3(5.2, 0.0, 5.2)
	else:
		su_node.visible = false
	if not _ambush_step.is_empty():
		chen_node.position = Vector3(5.45,0,-2.18)
		chen_node.set_stance(Hd2dActor.INJURED)
		lu_node.show()
		lu_node.position = Vector3(7.05,0,-1.55)
		lu_node.sprite.flip_h = false
		ajiu_node.visible = _ambush_step != "door"
		ajiu_node.position = Vector3(8.45,0,-0.35)
		ajiu_node.sprite.flip_h = false


func _physics_process(delta: float) -> void:
	if player_body == null:
		return
	if not _input_locked:
		var input_vec: Vector2 = Vector2.ZERO
		if Input.is_action_pressed("move_left"):
			input_vec.x -= 1.0
		if Input.is_action_pressed("move_right"):
			input_vec.x += 1.0
		if Input.is_action_pressed("move_up"):
			input_vec.y -= 1.0
		if Input.is_action_pressed("move_down"):
			input_vec.y += 1.0
		if input_vec.length_squared() > 0.0:
			input_vec = input_vec.normalized()
			player_body.velocity = Vector3(input_vec.x * MOVE_SPEED, 0.0, input_vec.y * MOVE_SPEED)
		else:
			player_body.velocity = Vector3.ZERO
		var before := player_body.position
		if not player_body.velocity.is_zero_approx():
			player_body.move_and_slide()
		player_body.position.x = clampf(player_body.position.x, -14.2, 13.8)
		player_body.position.z = clampf(player_body.position.z, -2.7, 8.6)
		player_body.position.y = 0.0
		player_actor.walk((player_body.position - before) / delta, delta)

	# 角色、碰撞体与取景中心共用同一位置，交谈只转身。
	var target_cam := player_body.position + Vector3(0.0, 8.6, 11.4)
	var view := get_viewport().get_visible_rect().size
	if _last_player == player_body.position and view == _last_view and camera.position == target_cam:
		return
	if _last_player != player_body.position:
		_last_player = player_body.position
		street.clear_view(player_body.position)
		_update_nearest_interactable()
	_last_view = view
	camera.position = target_cam
	camera.look_at(camera.position + Vector3(0.0, -7.8, -11.8), Vector3.UP)
	_update_scene_text()
	_names.queue_redraw()


# Keep billboards entirely inside the playable area, away from the HUD and prompt.
func _update_scene_text() -> void:
	var size := get_viewport().get_visible_rect().size
	var area := Rect2(Vector2(12, size.y * 0.10), Vector2(size.x - 24, size.y * (0.59 if _input_locked else 0.77)))
	for label: Label3D in _sign_labels:
		label.visible = _fits_screen(label, area) and street.sign_visible(label)
	for actor: Hd2dActor in _actors.values():
		if not actor.visible:
			continue
		actor.name_label.visible = not _input_locked and _fits_screen(actor.name_label, area)
		var gap := actor.global_position - player_body.global_position
		# 同位时让前面的 NPC 局部退淡，主角仍留在玩家选择的位置。
		var crossing := absf(gap.x) < 0.62 and gap.z >= -0.05 and gap.z < 1.55
		actor.sprite.transparency = 0.63 * (1.0 - smoothstep(0.20,0.62,absf(gap.x))) * (1.0 - smoothstep(0.8,1.55,gap.z)) if crossing else 0.0
		var tag_delta := (camera.unproject_position(actor.name_label.global_position) - camera.unproject_position(player_actor.sprite.global_position)).abs()
		if tag_delta.x < size.y * (0.05 + 0.014 * actor.name_label.text.length()) and tag_delta.y < size.y * 0.11:
			actor.name_label.visible = false


# 姓名和匾额从头顶坐标投到独立画层。与树冠共用虚化通道会把字也抹掉。
func _draw_names() -> void:
	if _input_locked:
		return
	for actor: Hd2dActor in _actors.values():
		if actor.visible and actor.name_label.visible:
			_name_at(actor.name_label, 24, Color("#fff4d7") if not actor.ring_mesh.visible else Color("#ffda81"))
	for label: Label3D in _sign_labels:
		if label.visible:
			_name_at(label, 23, Color("#fed489"))


func _name_at(label: Label3D, points: int, color: Color) -> void:
	var at := camera.unproject_position(label.global_position).round()
	var w := (points+1)*label.text.length()+12
	if (at.x < 452 or at.x > _last_view.x - 582) and at.y < 161:
		return
	Ink.write(_names,at+Vector2(-0.5*w,8),label.text,points,color,w,true,6)


func _fits_screen(label: Label3D, area: Rect2) -> bool:
	var center := label.global_position
	if camera.is_position_behind(center):
		return false
	var span := label.pixel_size * (label.font_size * label.text.length() + 2 * label.outline_size)
	var height := label.pixel_size * (label.font_size + 2 * label.outline_size)
	var bounds := camera.global_basis * Vector3(span, height, 0) * 0.5
	return area.has_point(camera.unproject_position(center - bounds)) and area.has_point(camera.unproject_position(center + bounds))


func _unhandled_input(event: InputEvent) -> void:
	if _input_locked:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var target := _pointed_at(event.position)
		if not target.is_empty():
			get_viewport().set_input_as_handled()
			_trigger_interaction(target)
	elif event.is_action_pressed("interact") and not _nearest_interactable.is_empty():
		get_viewport().set_input_as_handled()
		_trigger_interaction(_nearest_interactable)


# 鼠标可直接点画面中的人物或姓名，选最近的投影，避免点到更近的摊位。
func _pointed_at(point: Vector2) -> Dictionary:
	var best := 1.0
	var result := {}
	for entry: Dictionary in _interactables:
		var actor := entry.node as Hd2dActor
		if not actor:
			var item: Node3D = entry.node
			if not item.is_visible_in_tree() or camera.is_position_behind(item.global_position):
				continue
			var at := camera.unproject_position(item.global_position)
			var up := camera.unproject_position(item.global_position+Vector3.UP)
			var extent := Vector2(1.35,1.2) if entry.id == "umbrella_stall" else Vector2(1.22,0.95)
			var scale := maxf(1.0,absf(at.y-up.y))
			var hit := ((point-at.lerp(up,extent.y*0.82))/(extent*scale)).length_squared()
			if hit < 1.0 and result.is_empty():
				result = entry
			continue
		if not actor.is_visible_in_tree() or camera.is_position_behind(actor.global_position):
			continue
		var feet := camera.unproject_position(actor.global_position)
		var tag := camera.unproject_position(actor.name_label.global_position)
		var height := absf(feet.y - tag.y)
		if height < 1.0:
			continue
		var d := ((point - feet.lerp(tag,0.45)) / Vector2(height*0.36,height*0.50)).length_squared()
		if actor.name_label.visible:
			var extent := Vector2(height * maxf(0.24, actor.name_label.text.length()*0.085), height*0.125)
			d = minf(d, ((point-tag)/extent).length_squared())
		if d < best:
			best = d
			result = entry
	return result


func _update_nearest_interactable() -> void:
	var best: Dictionary = {}
	var best_dist: float = INTERACT_RANGE * INTERACT_RANGE
	for entry: Dictionary in _interactables:
		var node: Node3D = entry["node"] as Node3D
		if node == null or not node.visible:
			continue
		var d: float = player_body.global_position.distance_squared_to(node.global_position)
		if d < best_dist:
			best_dist = d
			best = entry
	if not _input_locked and best == _nearest_interactable and _prompt_label.visible == (not best.is_empty()):
		return
	_nearest_interactable = best

	for key: Variant in _actors.keys():
		var act: Hd2dActor = _actors[key] as Hd2dActor
		act.set_highlighted(not _input_locked and not best.is_empty() and best["node"] == act)

	if _prompt_label != null:
		if not best.is_empty() and not _input_locked:
			_prompt_label.text = "%s" % str(best["prompt"])
			_brush.queue_redraw()
			_prompt_label.visible = true
		else:
			_prompt_label.visible = false


func _trigger_interaction(entry: Dictionary) -> void:
	var id: String = str(entry["id"])
	var partner := entry.get("node", _actors.get(id)) as Hd2dActor
	if partner:
		var on_left := partner.position.x < player_body.position.x
		player_actor.face_partner(on_left)
		partner.sprite.flip_h = not on_left
	match id:
		"npc_ajiu":
			if GameState.quest_stage == "start":
				_play_event("e01_letter_pickup")
			elif GameState.quest_stage == "reported" and GameState.ferry_choice == "rescue":
				_town_line("e09_ajiu_after", "阿九", "碗留给你，面归我。")
			else:
				_town_line("e01_remind","阿九","有人跟了我一路。")
		"npc_tao":
			if GameState.quest_stage == "letter_received":
				_play_event("e02_inn_delivery")
			elif GameState.quest_stage == "inn_delivered" and DataLoader.dialogues.has("e03_shard"):
				_play_event("e03_shard")
			elif GameState.quest_stage == "battle_won":
				_play_event("e09_town_report")
			elif GameState.quest_stage == "reported":
				_play_event("e09_town_report")
			else:
				_say("陶掌柜", "“早街刚开了火，{player_name}吃点热的还是先办正事？”".replace("{player_name}", GameState.player_name))
		"clue_umbrella", "umbrella_stall":
			if GameState.quest_stage in ["inn_delivered", "ambush_done", "ferry_chosen"]:
				_play_event("e03_umbrella_clue")
			elif GameState.quest_stage in ["battle_won", "reported"]:
				_town_line("e03_empty", "旁白", "伞摊空了。")
			else:
				if GameState.quest_stage == "letter_received" and DataLoader.dialogues.has("e01_watch"):
					_town_line("e01_watch","","")
					return
				_say("伞贩", "伞贩压低斗笠，一言不发地擦着黑漆伞骨。")
		"npc_chen":
			if GameState.quest_stage == "inn_delivered":
				if DataLoader.dialogues.has("e04_door"):
					_station_encounter()
				else:
					_play_event("e04_ambush_jade")
			elif GameState.quest_stage == "start" or GameState.quest_stage == "letter_received":
				_say("陈伯", "“%s？方才你从我跟前过，怎么叫了三声都不肯回头？”" % GameState.player_name)
			elif bool(GameState.flags.get("chen_awake", false)):
				EventBus.dialogue_requested.emit(DataLoader.get_dialogue("e04_chen_awake_note", GameState.get_dialogue_vars()))
			else:
				_say("旁白", "陈伯仍昏睡未醒，许郎中说若能找来止血草或许能唤他醒片刻。")
		"npc_xu":
			if bool(GameState.flags.get("q_herb_collected", false)) and not bool(GameState.flags.get("q_herb_done", false)):
				_play_event("q_herb_turnin")
			elif bool(GameState.flags.get("q_herb_done", false)):
				_say("许郎中", "“陈伯脉象稳了。你行气若有滞涩，去【经脉】里散功，换条路试试。”")
			else:
				_play_event("q_herb_ask")
		"npc_zhou":
			if not bool(GameState.flags.get("q_spear_collected", false)) and not bool(GameState.flags.get("q_spear_done", false)):
				_play_event("q_spear_collect")
			elif bool(GameState.flags.get("q_spear_done", false)):
				_say("周铁匠", "“那杆旧枪算寻回主儿了，路上保重！”")
			else:
				_say("周铁匠", "“快把修好的旧枪带给陆游侠吧，他多半在驿站或客栈附近。”")
		"ally_lu":
			if bool(GameState.flags.get("q_spear_collected", false)) and not bool(GameState.flags.get("q_spear_done", false)):
				_play_event("q_spear_turnin")
			elif _play_ferry_return("lu"):
				return
			elif GameState.quest_stage == "ambush_done" and DataLoader.data_source == "generated_json":
				_training_line("ally_lu", "ready" if GameState.flags.q_spear_done else "need")
			elif int(GameState.affection.get("ally_lu", 40)) >= 80:
				_say("陆铮", "“我这杆枪也闲得够久了。要走时，在【侠客】的【同行】页招呼我。”")
			else:
				_say("陆铮", "“墨麟楼往东边竹林跑了，咱们先赶去雁回渡口截他们！”")
		"ally_su":
			if _play_ferry_return("su"):
				return
			if int(GameState.affection.get("ally_su", 40)) >= 80:
				_say("苏晚晴", "“针匣收好了。要我随行，在【侠客】的【同行】页叫我便是。”")
			else:
				_say("苏晚晴", "“有伤者需要照顾，我先在镇上待命。”")
		"town_exit_east":
			if not bool(GameState.flags.get("bamboo_unlocked", false)):
				_say("路牌", "先去镇内把讣帖交给陶掌柜，再去驿站见陈伯吧。")
			elif GameState.has_unfinished_side_quests() and GameState.quest_stage == "ambush_done":
				EventBus.dialogue_requested.emit({
					"speaker_id": "",
					"speaker_name": "出镇口提示",
					"lines": ["你还有可选支线未办（许郎中止血草 / 周铁匠旧枪），是否仍先前往大地图？"],
					"choices": [
						{"label": "前往大地图", "action": func() -> void: EventBus.scene_change_requested.emit("world_map_mini", "")},
						{"label": "折返镇内", "action": func() -> void: pass}
					]
				})
			else:
				EventBus.scene_change_requested.emit("world_map_mini", "")


func _town_line(key: String, speaker: String, fallback: String) -> void:
	if DataLoader.dialogues.has(key):
		EventBus.dialogue_requested.emit(DataLoader.get_dialogue(key, GameState.get_dialogue_vars()))
	else:
		_say(speaker, fallback)


func _play_ferry_return(who: String) -> bool:
	if GameState.quest_stage == "battle_won":
		_town_line("e08_%s_%s" % [GameState.ferry_choice, who], "陆铮" if who == "lu" else "苏晚晴", "先去陶记报个信吧。")
		return true
	if GameState.quest_stage != "reported":
		return false
	var key: String = "e09_%s_%s" % [GameState.ferry_choice, who]
	if not DataLoader.dialogues.has(key):
		return false
	var ids: Array[String] = [key]
	if int(GameState.affection.get("ally_" + who, 0)) >= 80:
		ids.append("e09_invite_" + who)
	EventBus.dialogue_requested.emit({"dialogue_ids": ids, "choices": _practice_choices("ally_" + who)})
	return true


func _practice_choices(actor_id: String) -> Array:
	var options: Array = [
		{"label": "观察", "action": _observe.bind(actor_id)},
		{"label": "切磋", "action": _spar.bind(actor_id)},
		{"label": "请教", "action": _lesson.bind(actor_id)}
	]
	for gift: Dictionary in GameState.available_gifts(actor_id):
		options.append({"label": "赠予" + str(gift.name), "action": _give.bind(actor_id, gift.item_id)})
	options.append({"label": "告辞"})
	return options


func _give(actor_id: String, item_id: String) -> void:
	var result := GameState.give_gift(actor_id, item_id)
	if result.ok:
		_training_line(actor_id, "gift")


func _training_line(actor_id: String, key: String) -> void:
	var block := DataLoader.get_dialogue("practice_" + actor_id.trim_prefix("ally_") + "_" + key, GameState.get_dialogue_vars())
	block.choices = _practice_choices(actor_id)
	EventBus.dialogue_requested.emit(block)


func _observe(actor_id: String) -> void:
	var info := GameState.observe_companion(actor_id)
	if not info.ok:
		return
	var status := "已习得" if info.already_learned else ("切磋已胜" if info.spar_won else "尚未取胜")
	var summary := "%s · %s　好感 %d　%s（%s，需好感 %d）" % [info.title, info.name, info.affection, info.teach_skill_name, status, info.min_teach_affection]
	EventBus.dialogue_requested.emit({"speaker_name": "观察", "lines": [summary + "\n" + info.observe_hint],
		"choices": _practice_choices(actor_id)})


func _lesson(actor_id: String) -> void:
	var lesson := GameState.request_lesson(actor_id)
	if lesson.ok:
		_training_line(actor_id, "known" if lesson.already_learned else "learn")
	elif lesson.error_code == "SPAR_WIN_REQUIRED":
		_training_line(actor_id, "before")
	else:
		_training_line(actor_id, "need")


func _spar(actor_id: String) -> void:
	var result := GameState.begin_training(actor_id)
	if not result.ok:
		_training_line(actor_id, "need")
		return
	_training_round(result.session)


func _training_round(session: Dictionary) -> void:
	if session.finished:
		_training_line(session.companion_id, session.outcome)
		return
	var actions := {"attack": "普攻", "guard": "守势", "yield": "收招"}
	var choices: Array[Dictionary] = []
	for action: String in session.available_actions:
		var label: String = DataLoader.martial_arts[action].name if DataLoader.martial_arts.has(action) else actions[action]
		choices.append({"label": label, "action": _practice_move.bind(session, action)})
	var player: Dictionary = session.player
	var other: Dictionary = session.opponent
	var status := "我方气血 %d　架势 %d　　%s气血 %d　架势 %d" % [player.hp, player.posture, other.name, other.hp, other.posture]
	var clue: String = {"front": "", "flank": "　侧身有隙", "back": "　背门大开"}[other.exposed]
	var intent := "来招　%s%s" % [session.next_opponent_intent, clue]
	var previous := "六招内击倒对手或余血占比更高即胜。破防可打断来招。" if session.round == 1 else str(session.log.back())
	EventBus.dialogue_requested.emit({"speaker_name": "切磋　%d / %d" % [session.round, session.max_rounds],
		"lines": [status + "\n" + previous + "\n" + intent], "choices": choices})


func _practice_move(session: Dictionary, action: String) -> void:
	var result := GameState.play_training_move(session, action)
	if result.ok:
		_training_round(result.session)


func _show_inn_beat(beat: String) -> void:
	_inn_beat = beat
	player_actor.inn_gesture(beat == "letter")
	var tao: Hd2dActor = _actors.npc_tao
	tao.inn_gesture(beat == "bowl")
	if beat == "bowl":
		tao.sprite.flip_h = player_body.position.x > tao.position.x
	refresh_from_state()


# 先让玩家目睹遇袭。选择救法之前不发玉珏、不解锁渡口，也不改变玩家和镜头站位。
func _station_encounter() -> void:
	if _ambusher == null:
		_ambusher = Hd2dActor.new()
		_ambusher.setup("enemy_hook","")
		_ambusher.name_label.hide()
		_ambusher.position = Vector3(9.93,0,-1.30)
		add_child(_ambusher)
	_ambusher.show()
	_ambusher.set_stance(Hd2dActor.FRAMES.enemy_hook)
	_station_pose("door")
	EventBus.dialogue_requested.emit({
		"dialogue_ids":["e04_door","e04_shout","e04_second"],
		"cues":{"e04_shout":_station_pose.bind("rush"),"e04_second":_station_pose.bind("hook")},
		"choices":[
			{"label":"翻剑脊，磕他手腕","action":_station_act.bind("parry")},
			{"label":"拉开阿九，先止血","action":_station_act.bind("bind")}
		]
	})


func _station_pose(beat: String) -> void:
	_ambush_step = beat
	refresh_from_state()
	if beat == "rush":
		var boy: Hd2dActor = _actors.npc_ajiu
		boy.position.x -= 1.8
		boy.march([Vector3(8.45,0,-0.35)],0.24)
	elif beat == "hook":
		_ambusher.lunge(Vector3.LEFT,0.0,0.1,false)
		BattleAudio.cue(preload("res://audio/swing.wav"),0.86,-11)


func _station_act(response: String) -> void:
	_ambusher.hide()
	if response == "parry":
		BattleAudio.cue(preload("res://audio/block.wav"),0.93,-10)
		player_actor.lunge(Vector3.RIGHT if player_body.position.x < 9.9 else Vector3.LEFT,0,0.08,false)
	_play_event("e04_ambush_jade", response)


func _clear_station() -> void:
	_ambush_step = ""
	refresh_from_state()


func _play_event(event_id: String, response: String = "") -> void:
	var res: Dictionary = GameState.submit_scene_event(event_id, {"response":response})
	var ids: Array = res.get("dialogue_ids", [])
	if DataLoader.data_source == "generated_json" and not ids.is_empty():
		if event_id == "e02_inn_delivery":
			ids.append_array(["e02_fee", "e02_debt", "e02_jest", "e02_signal", "e02_fold", "e02_warning"])
		elif event_id == "e03_umbrella_clue":
			ids.append("e03_trace")
		elif event_id == "e04_ambush_jade":
			if response == "parry":
				ids.push_front("e04_wrist")
				ids.push_front("e04_parry")
			elif response == "bind":
				ids.push_front("e04_grin")
				ids.push_front("e04_bind")
			ids.append("e04_escort")
	if not ids.is_empty():
		var payload := {"dialogue_ids": ids}
		if not response.is_empty():
			payload.on_finish = _clear_station
		if event_id == "e01_letter_pickup" and DataLoader.dialogues.has("e01_ask_hand"):
			payload.choices = [
				{"label":"你看清他的脸了么？", "action":_play_event.bind("e01_ask_hand")},
				{"label":"捻一捻纸角", "action":_play_event.bind("e01_ask_paper")}
			]
		if "e02_fold" in ids:
			payload.cues = {
				"e02_inn_delivery": _show_inn_beat.bind("letter"),
				"e02_fee": _show_inn_beat.bind("listen"),
				"e02_signal": _show_inn_beat.bind("bowl"),
				"e02_fold": _show_inn_beat.bind("fold"),
				"e02_warning": _show_inn_beat.bind("")
			}
			payload.on_finish = _show_inn_beat.bind("")
		if event_id == "q_spear_turnin" and DataLoader.data_source == "generated_json" and GameState.quest_stage in ["ambush_done", "reported"]:
			payload.choices = _practice_choices("ally_lu")
		EventBus.dialogue_requested.emit(payload)


func _say(speaker: String, text: String) -> void:
	EventBus.dialogue_requested.emit({
		"speaker_id": "",
		"speaker_name": speaker,
		"lines": [text]
	})


func _build_environment() -> void:
	var env_node: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.58, 0.67, 0.72)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.76, 0.78, 0.74)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.85
	env.fog_enabled = true
	env.fog_light_color = Color(0.76, 0.80, 0.78)
	env.fog_density = 0.001
	env_node.environment = env
	add_child(env_node)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 1.45
	add_child(sun)

	camera = Camera3D.new()
	camera.fov = WALK_FOV
	# 沈清尘与相机沿视轴相隔约 14 单位，脚到头都在焦平面以内。
	# 只影响城镇 3D 通道。不开全屏采样，低配机可单独关闭。
	_focus.dof_blur_near_enabled = true
	_focus.dof_blur_near_distance = 11.35
	_focus.dof_blur_near_transition = 3.2
	_focus.dof_blur_far_enabled = true
	_focus.dof_blur_far_distance = 16.65
	_focus.dof_blur_far_transition = 6.3
	_focus.dof_blur_amount = 0.043
	camera.attributes = _focus if depth_enabled else null
	camera.position = GATE_SPAWN + Vector3(0, 8.6, 11.4)
	add_child(camera)


func toggle_depth() -> bool:
	depth_enabled = not depth_enabled
	camera.attributes = _focus if depth_enabled else null
	return depth_enabled


func _build_ground_and_buildings() -> void:
	add_child(street)
	street.build()
	_sign_labels = street.signs
	_props["umbrella_canopy"] = street.stall
	_interactables.append({"id": "town_exit_east", "node": street.east, "prompt": "出镇前往大地图"})
	var scales_sprite: Sprite3D = _make_prop_sprite("umbrella_scales", Vector3(-5.8, 0.35, -1.4))
	add_child(scales_sprite)
	_props["umbrella_scales"] = scales_sprite
	# 使用常驻锚点保证未收摊/已收摊均只有一个伞摊交互项
	var stall_anchor: Node3D = Node3D.new()
	stall_anchor.position = Vector3(-5.8, 0.0, -1.4)
	add_child(stall_anchor)
	_interactables.append({"id": "umbrella_stall", "node": stall_anchor, "prompt": "查看伞贩摊位"})

	# 客栈窗台物件（碎碗、缺口白碗、洛阳拓印）
	_props["bowl_inverted"] = _make_prop_sprite("bowl_inverted", Vector3(-1.05, 0.65, -2.0))
	add_child(_props["bowl_inverted"])
	_props["bowl_broken"] = _make_prop_sprite("bowl_broken", Vector3(-1.05, 0.45, -2.0))
	_props["bowl_chipped"] = _make_prop_sprite("bowl_chipped", Vector3(-1.05, 0.65, -2.0))
	_props["rubbing"] = _make_prop_sprite("rubbing", Vector3(0.8, 0.65, -2.0))
	add_child(_props["bowl_broken"])
	add_child(_props["bowl_chipped"])
	add_child(_props["rubbing"])


func _build_player() -> void:
	player_body = CharacterBody3D.new()
	player_body.position = GATE_SPAWN
	var col: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.2
	col.shape = cap
	col.position = Vector3(0.0, 0.7, 0.0)
	player_body.add_child(col)
	player_actor = Hd2dActor.new()
	player_actor.setup("mc_shen", "", Color(0.98, 0.88, 0.56))
	player_actor.name_label.hide()
	player_body.add_child(player_actor)
	add_child(player_body)


func _build_npcs_and_props() -> void:
	_spawn_npc("npc_ajiu", "阿九", Vector3(-11.2, 0.0, 0.4), "与阿九交谈")
	_spawn_npc("npc_tao", "陶掌柜", Vector3(0.0, 0.0, -1.5), "与陶掌柜交谈")
	_spawn_npc("clue_umbrella", "伞贩", Vector3(-5.8, 0.0, -0.6), "观察伞贩")
	_spawn_npc("npc_chen", "陈伯", Vector3(5.8, 0.0, -2.18), "与陈伯交谈")
	_spawn_npc("npc_xu", "许郎中", Vector3(3.4, 0.0, 6.0), "与许郎中交谈")
	_spawn_npc("npc_zhou", "周铁匠", Vector3(-6.2, 0.0, 5.2), "与周铁匠交谈")
	_spawn_npc("ally_lu", "陆铮", Vector3(7.6, 0.0, -2.2), "与陆铮交谈")
	_spawn_npc("ally_su", "苏晚晴", Vector3(-2.8, 0.0, -1.0), "与苏晚晴交谈")


func _spawn_npc(id: String, display: String, pos: Vector3, prompt: String) -> void:
	var actor: Hd2dActor = Hd2dActor.new()
	actor.setup(id, display)
	actor.position = pos
	add_child(actor)
	_actors[id] = actor
	_interactables.append({"id": id, "node": actor, "prompt": prompt})


func _build_prompt_hud() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	var veil := ColorRect.new()
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tint := ShaderMaterial.new()
	tint.shader = preload("res://world/street_light.gdshader")
	veil.material = tint
	layer.add_child(veil)
	layer.add_child(_names)
	_names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_names.draw.connect(_draw_names)
	# 原 Label3D 仅作投影锚点，关闭其 3D 绘制层。
	for actor: Hd2dActor in _actors.values():
		actor.name_label.layers = 0
	for label: Label3D in _sign_labels:
		label.layers = 0
	_prompt_label = Label.new()
	_prompt_label.theme = WuxiaTheme.create_theme()
	_prompt_label.add_theme_color_override("font_outline_color", Color(0.08, 0.08, 0.06))
	_prompt_label.add_theme_font_size_override("font_size", 28)
	_prompt_label.add_theme_constant_override("outline_size", 3)
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.add_child(_brush)
	_brush.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brush.show_behind_parent = true
	_brush.draw.connect(_draw_prompt)
	_prompt_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_prompt_label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_prompt_label.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not _input_locked and not _nearest_interactable.is_empty():
			_prompt_label.accept_event()
			_trigger_interaction(_nearest_interactable)
	)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.anchor_left = 0.5
	_prompt_label.anchor_right = 0.5
	_prompt_label.anchor_top = 1.0
	_prompt_label.anchor_bottom = 1.0
	_prompt_label.offset_left = -122
	_prompt_label.offset_right = 198
	_prompt_label.offset_top = -104
	_prompt_label.offset_bottom = -38
	_prompt_label.visible = false
	layer.add_child(_prompt_label)


func _draw_prompt() -> void:
	var c := _brush
	Ink.wash(c,Rect2(-78,0,400,67),Color("#181914f2"))
	var p := Vector2(160-_prompt_label.get_theme_font("font").get_string_size(_prompt_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,28).x*0.5-45,33)
	Ink.diamond(c,p,28,Ink.CINNABAR,Ink.GOLD,2)
	Ink.write(c,p+Vector2(-18,9),"E",25,Ink.SILK,36,true)
	Ink.rule(c,Vector2(-32,4),315)
	Ink.rule(c,Vector2(268,62),-312)


func _make_prop_sprite(kind: String, pos: Vector3) -> Sprite3D:
	var sp: Sprite3D = Sprite3D.new()
	var frame := ["bowl_broken", "bowl_chipped", "rubbing"].find(kind)
	if frame >= 0:
		sp.texture = preload("res://world/inn_props.png")
		sp.hframes = 3
		sp.frame = frame
	else:
		sp.texture = PixelSpriteFactory.get_prop_texture(kind)
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.pixel_size = 0.048
	sp.position = pos
	return sp
