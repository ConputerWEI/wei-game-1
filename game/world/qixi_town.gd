extends Node3D

## HD-2D 青溪镇场景（Slice 1a/1b 完整动线与热区状态联动）。
## 涵盖：镇口、早摊长街、伞贩摊位、陶记客栈与窗台、镇外驿站、许氏医馆、周氏铁匠铺、出镇口。

const MOVE_SPEED: float = 6.2
const INTERACT_RANGE: float = 2.9

var player_body: CharacterBody3D
var player_actor: Hd2dActor
var camera: Camera3D

var _interactables: Array[Dictionary] = []
var _actors: Dictionary = {}
var _props: Dictionary = {}
var _nearest_interactable: Dictionary = {}
var _input_locked: bool = false
var _last_player := Vector3.INF
var _last_view := Vector2.ZERO
var _inn_beat: String = ""
var _prompt_label: Label
var _sign_labels: Array[Label3D] = []
const GATE_SPAWN := Vector3(-9.6, 0.0, 2.3)


func _ready() -> void:
	_build_environment()
	_build_ground_and_buildings()
	_build_player()
	_build_npcs_and_props()
	_build_prompt_hud()
	EventBus.state_changed.connect(refresh_from_state)
	EventBus.props_updated.connect(func(_p: Dictionary) -> void: refresh_from_state())
	refresh_from_state()


func set_input_locked(locked: bool) -> void:
	_input_locked = locked
	_last_player = Vector3.INF
	if locked and player_actor != null:
		player_body.velocity = Vector3.ZERO
		player_actor.walk(Vector3.ZERO, 0.0)
	if _prompt_label != null and locked:
		_prompt_label.visible = false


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
		player_actor.set_display_name(GameState.player_name)

	var props: Dictionary = GameState.get_scene_props()
	var bowl_state: String = str(props.get("bowl_state", "empty"))
	var umbrella_empty: bool = bool(props.get("umbrella_empty", false))
	var rubbing_visible: bool = bool(props.get("rubbing_visible", false))
	var chen_awake: bool = bool(props.get("chen_awake", false))
	var ajiu_in_inn: bool = bool(props.get("ajiu_in_inn", false))

	# 送信已结算，演出临时覆盖显示。存档只保留最终道具状态。
	if not _inn_beat.is_empty():
		bowl_state = "empty" if _inn_beat == "letter" else "inverted"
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
		chen_node.position = Vector3(5.8, 0.0, -2.5)
		chen_node.set_display_name("陈伯（驿站）")
	else:
		chen_node.visible = true
		chen_node.position = Vector3(1.8, 0.0, 6.2)
		chen_node.set_display_name("陈伯（清醒）" if chen_awake else "陈伯（昏睡）")

	# 陆铮：遇袭后出现在驿站，战后在客栈外
	var lu_node: Hd2dActor = _actors["ally_lu"]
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
		su_node.position = Vector3(-2.8, 0.0, -1.0) if GameState.ferry_choice == "rescue" else Vector3(5.2, 0.0, 5.2)
	else:
		su_node.visible = false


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
			if player_actor.sprite.frame != Hd2dActor.FRAMES.mc_shen:
				player_actor.walk(Vector3.ZERO, delta)
		if not player_body.velocity.is_zero_approx():
			player_body.move_and_slide()
			player_actor.walk(player_body.velocity, delta)
		player_body.position.x = clampf(player_body.position.x, -14.2, 13.8)
		player_body.position.z = clampf(player_body.position.z, -5.2, 8.6)
		player_body.position.y = 0.0

	var target_cam := player_body.position + Vector3(0.0, 8.6, 11.4)
	var view := get_viewport().get_visible_rect().size
	if _last_player == player_body.position and view == _last_view and camera.position == target_cam:
		return
	if _last_player != player_body.position:
		_last_player = player_body.position
		_update_nearest_interactable()
	_last_view = view
	camera.position = camera.position.lerp(target_cam, minf(1.0, delta * 5.2))
	if camera.position.distance_squared_to(target_cam) < 0.000001:
		camera.position = target_cam
	camera.look_at(player_body.position + Vector3(0.0, 0.8, -0.4), Vector3.UP)
	_update_scene_text()


# Keep billboards entirely inside the playable area, away from the HUD and prompt.
func _update_scene_text() -> void:
	var size := get_viewport().get_visible_rect().size
	var area := Rect2(Vector2(12, size.y * 0.10), Vector2(size.x - 24, size.y * 0.77))
	for label: Label3D in _sign_labels:
		label.visible = _fits_screen(label, area)
	var player_tag := player_actor.name_label
	var player_center := camera.unproject_position(player_tag.global_position)
	var hide_player_tag := false
	for actor: Hd2dActor in _actors.values():
		if not actor.visible:
			continue
		actor.name_label.visible = _fits_screen(actor.name_label, area)
		var head := camera.unproject_position(actor.global_position + Vector3.UP * 1.15)
		var diff := (head - player_center).abs()
		if diff.x < size.y * (0.05 + 0.014 * player_tag.text.length()) and diff.y < size.y * 0.09:
			hide_player_tag = true
	player_tag.visible = not hide_player_tag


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
	if event.is_action_pressed("interact") and not _nearest_interactable.is_empty():
		get_viewport().set_input_as_handled()
		_trigger_interaction(_nearest_interactable)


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
	if best == _nearest_interactable and _prompt_label.visible == (not best.is_empty() and not _input_locked):
		return
	_nearest_interactable = best

	for key: Variant in _actors.keys():
		var act: Hd2dActor = _actors[key] as Hd2dActor
		act.set_highlighted(not best.is_empty() and best["node"] == act)

	if _prompt_label != null:
		if not best.is_empty() and not _input_locked:
			_prompt_label.text = "[E / 空格] %s" % str(best["prompt"])
			_prompt_label.visible = true
		else:
			_prompt_label.visible = false


func _trigger_interaction(entry: Dictionary) -> void:
	var id: String = str(entry["id"])
	match id:
		"npc_ajiu":
			if GameState.quest_stage == "start":
				_play_event("e01_letter_pickup")
			elif GameState.quest_stage == "reported" and GameState.ferry_choice == "rescue":
				_town_line("e09_ajiu_after", "阿九", "碗留给你，面归我。")
			else:
				_say("阿九", "“慢点走……有人盯着这条街，快把信交给陶掌柜。”")
		"npc_tao":
			if GameState.quest_stage == "letter_received":
				_play_event("e02_inn_delivery")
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
				_say("伞贩", "伞贩压低斗笠，一言不发地擦着黑漆伞骨。")
		"npc_chen":
			if GameState.quest_stage == "inn_delivered":
				_play_event("e04_ambush_jade")
			elif GameState.quest_stage == "start" or GameState.quest_stage == "letter_received":
				_say("陈伯", "“%s，清晨早街有点不对劲，送完信快回驿站找我。”" % GameState.player_name)
			elif bool(GameState.flags.get("chen_awake", false)):
				EventBus.dialogue_requested.emit(DataLoader.get_dialogue("e04_chen_awake_note", GameState.get_dialogue_vars()))
			else:
				_say("旁白", "陈伯仍昏睡未醒，许郎中说若能找来止血草或许能唤他醒片刻。")
		"npc_xu":
			if bool(GameState.flags.get("q_herb_collected", false)) and not bool(GameState.flags.get("q_herb_done", false)):
				_play_event("q_herb_turnin")
			elif bool(GameState.flags.get("q_herb_done", false)):
				_say("许郎中", "“陈伯脉象已稳些了。若想重调经脉，随时打开【队伍/经脉】面板洗点即可。”")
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
				_say("陆铮", "“随时听候差遣！在【队伍/经脉】里就能正式邀我同行。”")
			else:
				_say("陆铮", "“墨麟楼往东边竹林跑了，咱们先赶去雁回渡口截他们！”")
		"ally_su":
			if _play_ferry_return("su"):
				return
			if int(GameState.affection.get("ally_su", 40)) >= 80:
				_say("苏晚晴", "“我的针匣已备好。打开【队伍/经脉】即可邀我同行。”")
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
	refresh_from_state()


func _play_event(event_id: String) -> void:
	var res: Dictionary = GameState.submit_scene_event(event_id)
	var ids: Array = res.get("dialogue_ids", [])
	if DataLoader.data_source == "generated_json" and not ids.is_empty():
		if event_id == "e02_inn_delivery":
			ids.append_array(["e02_fee", "e02_debt", "e02_jest", "e02_signal", "e02_fold", "e02_warning"])
		elif event_id == "e03_umbrella_clue":
			ids.append("e03_trace")
		elif event_id == "e04_ambush_jade":
			ids.append("e04_escort")
	if not ids.is_empty():
		var payload := {"dialogue_ids": ids}
		if "e02_fold" in ids:
			payload.cues = {
				"e02_inn_delivery": _show_inn_beat.bind("letter"),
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
	env.fog_enabled = true
	env.fog_light_color = Color(0.76, 0.80, 0.78)
	env.fog_density = 0.002
	env_node.environment = env
	add_child(env_node)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 1.45
	add_child(sun)

	camera = Camera3D.new()
	camera.fov = 38.0
	camera.position = GATE_SPAWN + Vector3(0, 8.6, 11.4)
	add_child(camera)


func _build_ground_and_buildings() -> void:
	# 主地面（青石板长街 + 外围草坪）
	var lawn: MeshInstance3D = _make_box(Vector3(54.0, 0.2, 38.0), Vector3(0.0, -0.15, 2.0), Color(0.24, 0.36, 0.22), "grass")
	add_child(lawn)
	var street: MeshInstance3D = _make_box(Vector3(31.0, 0.22, 6.4), Vector3(0.0, -0.10, 1.5), Color(0.60, 0.57, 0.52), "cobble")
	add_child(street)

	# 陶记客栈（中央北侧）
	add_child(_make_building("陶记客栈", Vector3(0.0, 0.0, -4.6), Vector3(7.4, 3.6, 4.4), Color(0.46, 0.34, 0.24), Color(0.19, 0.23, 0.28)))
	_add_lantern(Vector3(-2.6, 2.5, -2.1), Color(1.0, 0.62, 0.28))
	_add_lantern(Vector3(2.6, 2.5, -2.1), Color(1.0, 0.62, 0.28))

	# 镇外驿站（东偏北）
	add_child(_make_building("镇外驿站", Vector3(7.4, 0.0, -4.8), Vector3(5.6, 3.1, 3.8), Color(0.40, 0.35, 0.30), Color(0.24, 0.22, 0.20)))

	# 南街的两座前景屋顶退到摊位后方，避免整条街上的人被挡住。
	for x: float in [-6.2, 2.5]:
		add_child(_make_box(Vector3(6, 0.20, 6.6), Vector3(x, -0.1, 8.0), Color(0.52, 0.51, 0.45), "cobble"))
	# 许氏医馆（南侧偏东）
	add_child(_make_building("许氏医馆", Vector3(2.2, 0.0, 13.8), Vector3(5.4, 3.0, 3.6), Color(0.48, 0.44, 0.36), Color(0.20, 0.30, 0.26)))

	# 周氏铁匠铺（西偏南）
	add_child(_make_building("周氏铁匠铺", Vector3(-6.2, 0.0, 13.1), Vector3(5.0, 2.8, 3.5), Color(0.32, 0.28, 0.25), Color(0.18, 0.16, 0.15)))
	_add_lantern(Vector3(-7.7, 1.4, 5.8), Color(1.0, 0.42, 0.14))

	# 镇口牌坊（西）与出镇口路牌（东）
	add_child(_make_signpost("镇口", Vector3(-13.2, 0.0, 1.4)))
	var exit_sign: Node3D = _make_signpost("出镇 → 竹林/大地图", Vector3(12.8, 0.0, 1.6))
	add_child(exit_sign)
	_interactables.append({"id": "town_exit_east", "node": exit_sign, "prompt": "出镇前往大地图"})

	# 伞贩摊位
	var canopy: MeshInstance3D = _make_box(Vector3(2.6, 0.18, 2.2), Vector3(-5.8, 2.1, -1.6), Color(0.18, 0.22, 0.28))
	add_child(canopy)
	_props["umbrella_canopy"] = canopy
	var scales_sprite: Sprite3D = _make_prop_sprite("umbrella_scales", Vector3(-5.8, 0.35, -1.4))
	add_child(scales_sprite)
	_props["umbrella_scales"] = scales_sprite
	# 使用常驻锚点保证未收摊/已收摊均只有一个伞摊交互项
	var stall_anchor: Node3D = Node3D.new()
	stall_anchor.position = Vector3(-5.8, 0.0, -1.4)
	add_child(stall_anchor)
	_interactables.append({"id": "umbrella_stall", "node": stall_anchor, "prompt": "查看伞贩摊位"})

	# 客栈窗台物件（碎碗、缺口白碗、洛阳拓印）
	_props["bowl_inverted"] = _make_prop_sprite("bowl_inverted", Vector3(-0.6, 0.65, -2.0))
	add_child(_props["bowl_inverted"])
	_props["bowl_broken"] = _make_prop_sprite("bowl_broken", Vector3(-0.6, 0.45, -2.0))
	_props["bowl_chipped"] = _make_prop_sprite("bowl_chipped", Vector3(-0.6, 0.65, -2.0))
	_props["rubbing"] = _make_prop_sprite("rubbing", Vector3(0.8, 0.65, -2.0))
	add_child(_props["bowl_broken"])
	add_child(_props["bowl_chipped"])
	add_child(_props["rubbing"])

	# 几株竹子点缀
	for pos: Vector3 in [Vector3(-12.5, 0, -4.5), Vector3(-14.8, 0, 6.8), Vector3(11.6, 0, -3.8), Vector3(11.8, 0, 6.6)]:
		add_child(_make_bamboo_cluster(pos))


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
	player_actor.setup("mc_shen", GameState.player_name, Color(0.98, 0.88, 0.56))
	player_body.add_child(player_actor)
	add_child(player_body)


func _build_npcs_and_props() -> void:
	_spawn_npc("npc_ajiu", "阿九", Vector3(-11.2, 0.0, 0.4), "与阿九交谈")
	_spawn_npc("npc_tao", "陶掌柜", Vector3(0.0, 0.0, -1.5), "与陶掌柜交谈")
	_spawn_npc("clue_umbrella", "伞贩", Vector3(-5.8, 0.0, -0.6), "观察伞贩")
	_spawn_npc("npc_chen", "陈伯", Vector3(5.8, 0.0, -2.5), "与陈伯交谈")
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
	_prompt_label = Label.new()
	_prompt_label.theme = WuxiaTheme.create_theme()
	_prompt_label.add_theme_color_override("font_outline_color", Color(0.08, 0.08, 0.06))
	_prompt_label.add_theme_constant_override("outline_size", 6)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.anchor_left = 0.5
	_prompt_label.anchor_right = 0.5
	_prompt_label.anchor_top = 1.0
	_prompt_label.anchor_bottom = 1.0
	_prompt_label.offset_left = -220
	_prompt_label.offset_right = 220
	_prompt_label.offset_top = -110
	_prompt_label.offset_bottom = -64
	_prompt_label.visible = false
	layer.add_child(_prompt_label)


func _make_box(size: Vector3, pos: Vector3, color: Color, tex_kind: String = "") -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mi.mesh = box
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	if not tex_kind.is_empty():
		mat.albedo_texture = PixelSpriteFactory.get_ground_texture(tex_kind)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat.uv1_scale = Vector3(maxf(1.0, size.x / 2.2), maxf(1.0, size.z / 2.2), 1.0)
	mi.material_override = mat
	mi.position = pos
	return mi


func _make_building(title: String, pos: Vector3, size: Vector3, wall_color: Color, roof_color: Color) -> Node3D:
	var root: Node3D = Node3D.new()
	root.position = pos
	root.add_child(_make_box(size, Vector3(0.0, size.y * 0.5, 0.0), wall_color))
	root.add_child(_make_box(Vector3(size.x + 1.0, 0.55, size.z + 0.9), Vector3(0.0, size.y + 0.25, 0.0), roof_color))
	var lbl: Label3D = Label3D.new()
	lbl.text = title
	lbl.font = WuxiaTheme.create_cjk_font()
	lbl.font_size = 36
	lbl.outline_size = 8
	lbl.pixel_size = 0.011
	lbl.position = Vector3(0.0, size.y + 1.2, size.z * 0.5 + 0.1)
	if pos.z > 0.0:
		# The entrance is on the north wall of the southern shops.
		lbl.position = Vector3(0.0, size.y + 0.7, -size.z * 0.5 - 0.6)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = WuxiaTheme.GOLD_BRIGHT
	root.add_child(lbl)
	_sign_labels.append(lbl)
	return root


func _make_signpost(title: String, pos: Vector3) -> Node3D:
	var root: Node3D = Node3D.new()
	root.position = pos
	root.add_child(_make_box(Vector3(0.22, 1.8, 0.22), Vector3(0.0, 0.9, 0.0), Color(0.36, 0.24, 0.15)))
	root.add_child(_make_box(Vector3(1.4, 0.5, 0.14), Vector3(0.0, 1.55, 0.0), Color(0.54, 0.38, 0.22)))
	var lbl: Label3D = Label3D.new()
	lbl.text = title
	lbl.font = WuxiaTheme.create_cjk_font()
	lbl.font_size = 26
	lbl.outline_size = 6
	lbl.pixel_size = 0.009
	lbl.position = Vector3(0.0, 2.25, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(lbl)
	_sign_labels.append(lbl)
	return root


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


func _make_bamboo_cluster(pos: Vector3) -> Node3D:
	var root: Node3D = Node3D.new()
	root.position = pos
	for offset: Vector3 in [Vector3(0, 0, 0), Vector3(0.45, 0, 0.3), Vector3(-0.38, 0, -0.25)]:
		var stalk: MeshInstance3D = MeshInstance3D.new()
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = 0.08
		cyl.bottom_radius = 0.11
		cyl.height = 4.6
		stalk.mesh = cyl
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color(0.24, 0.44, 0.22)
		stalk.material_override = mat
		stalk.position = offset + Vector3(0, 2.3, 0)
		root.add_child(stalk)
	return root


func _add_lantern(pos: Vector3, color: Color) -> void:
	var light: OmniLight3D = OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = 2.2
	light.omni_range = 7.5
	add_child(light)
	var bulb: MeshInstance3D = _make_box(Vector3(0.26, 0.36, 0.26), pos, color)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.4
	bulb.material_override = mat
	add_child(bulb)
