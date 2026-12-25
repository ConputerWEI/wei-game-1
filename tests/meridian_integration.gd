extends SceneTree

const FIRST_NODES := ["mer_atk_1", "mer_def_1", "mer_agi_1", "mer_odd_1"]
const SLOT := "verify_meridians"

var gs: Node
var battle: Node
var checks := 0
var failures := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL " + detail)


func _run() -> void:
	var project := str(ProjectSettings.get_setting("application/config/name"))
	if not project.begins_with("wei_test_") or ProjectSettings.get_setting("application/config/use_custom_user_dir", false):
		printerr("Use tools/test_godot.py to isolate saves.")
		quit(1)
		return
	gs = root.get_node("GameState")
	_check(root.get_node("DataLoader").data_source == "generated_json", "generated tables")
	# The prologue awards its first point after the ferry. Replay the battle with a trained hero.
	gs.quest_stage = "reported"
	gs.flags.bamboo_unlocked = true
	gs.learned_skills.append("skill_guifan")
	gs.ferry_choice = "rescue"
	gs.learned_skills.append("skill_xudengzhen")
	battle = load("res://world/qixi_bamboo.tscn").instantiate()
	root.add_child(battle)
	_check(not gs.unlock_meridian_node("mer_atk_1").ok, "no points")
	gs.cultivation_points = 1
	_check(not gs.unlock_meridian_node("mer_atk_2").ok, "missing prerequisite")
	for id: String in FIRST_NODES:
		_check(gs.unlock_meridian_node(id).ok and gs.cultivation_points == 0, id + " cost")
		_exercise([id])
		_check(gs.reset_meridians().refunded == 1 and gs.cultivation_points == 1, id + " refund")

	gs.cultivation_points = FIRST_NODES.size()
	for id: String in FIRST_NODES:
		_check(gs.unlock_meridian_node(id).ok, id + " combined")
		_check(not gs.unlock_meridian_node(id).ok, id + " duplicate")
	gs.cultivation_points = 1
	_check(not gs.unlock_meridian_node("mer_atk_2").ok and gs.cultivation_points == 1, "preview cannot spend points")
	gs.cultivation_points = 0
	_check(gs.save_slot(SLOT).ok, "save four nodes")
	_check(gs.reset_meridians().refunded == 4 and gs.reset_meridians().refunded == 0, "refund once")
	_check(gs.load_slot(SLOT).ok and gs.load_slot(SLOT).ok, "reload twice")
	_check(gs.cultivation_points == 0 and gs.unlocked_meridians.size() == 4, "loaded points")
	_exercise(FIRST_NODES)
	_exercise([])
	battle.free()
	if failures == 0:
		print("MERIDIAN_INTEGRATION_PASS checks=%d" % checks)
	quit(0 if failures == 0 else 1)


func _exercise(nodes: Array) -> void:
	var context := str(nodes) + " "
	var hp_bonus := 10 if "mer_def_1" in nodes else 0
	var loss := 35 if "mer_atk_1" in nodes else 30
	var heal := 30 if "mer_odd_1" in nodes else 25
	battle.start_ferry_battle("rescue")
	var hero: Dictionary = battle._get_unit("mc_shen")
	var ally: Dictionary = battle._get_unit("ally")
	var courier: Dictionary = battle._get_unit("npc_ajiu")
	courier.hp = 15
	battle._execute_skill_on(hero, courier, "heal")
	_check(courier.hp == 15 + heal, context + "hero healing")
	hero.hp = 20
	battle._execute_skill_on(ally, hero, "heal")
	_check(hero.hp == 45, context + "Su healing unchanged")
	if nodes == FIRST_NODES:
		battle._execute_skill_on(hero, courier, "heal")
		_check(courier.hp == 60, context + "healing capped at courier maximum")

	var spar: Dictionary = gs.begin_training("ally_su")
	_check(spar.ok, context + "start spar")
	if not spar.ok:
		return
	battle.start_ferry_battle("ledger")
	# A reset changes the next fight, never a fight already in progress.
	if nodes == FIRST_NODES:
		_check(gs.reset_meridians().refunded == 4, context + "reset after start")
	var player: Dictionary = spar.session.player
	_check(player.hp == 100 + hp_bonus and player.max_hp == player.hp, context + "spar HP")
	var move: Dictionary = gs.play_training_move(spar.session, "skill_koumen")
	_check(move.ok and move.session.opponent.posture == 40 - loss, context + "spar strike")

	hero = battle._get_unit("mc_shen")
	ally = battle._get_unit("ally")
	var bearer: Dictionary = battle._get_unit("enemy_bearer")
	_check(hero.hp == 120 + hp_bonus and hero.max_hp == hero.hp, context + "ferry HP")
	_check(ally.hp == 100 and ally.max_hp == 100, context + "Lu HP unchanged")
	var bridge := Vector2i(8, 4)
	battle._on_grid_cell_clicked(bridge)
	_check(hero.cell == (bridge if "mer_agi_1" in nodes else Vector2i(4, 4)), context + "four steps")
	hero.cell = bridge
	battle._execute_skill_on(hero, bearer, "koumen")
	_check(bearer.posture == 60 - loss, context + "ferry strike")
	battle._on_grid_cell_clicked(Vector2i(1, 6))
	_check(ally.cell == Vector2i(4, 5), context + "Lu movement unchanged")
	ally.cell = Vector2i(9, 5)
	battle._execute_skill_on(ally, bearer, "attack")
	_check(bearer.posture == 60 - loss - 22, context + "Lu strike unchanged")
