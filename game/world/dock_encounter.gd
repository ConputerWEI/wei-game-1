extends "res://world/dock_walk.gd"

const Board := preload("res://world/plain_board.gd")
var board: Board
var _layer := CanvasLayer.new()


func _ready() -> void:
	if not _layer.is_inside_tree():
		_layer.layer = 3
		add_child(_layer)
		if not chapter_battle:
			_build_environment()
			var bank := preload("res://world/qixi_street.gd").new()
			add_child(bank)
			bank.riverbank()
			_build_dock_scene()
			_dock_controls(_layer)
	if chapter_battle:
		_dock_tip.free()
		start_ferry_battle("rescue" if GameState.deployed_ally()=="ally_su" else "ledger")
		return
	_dock_ui.visible = not warming
	if warming:
		return
	_dock_cast._lu.set_stance(Hd2dActor.FRAMES.ally_lu if GameState.flags.get("q_spear_done",false) else Hd2dActor.SABER)
	EventBus.state_changed.connect(_refresh_dock_ui)
	_refresh_dock_ui()
	if GameState.quest_stage == "ferry_chosen" and not GameState.ferry_choice.is_empty():
		start_ferry_battle(GameState.ferry_choice)


func _process(delta: float) -> void:
	if not _in_battle and not warming:
		_walk_dock(delta)


func _unhandled_input(event: InputEvent) -> void:
	if not _in_battle and _dock_ui.visible and _dock_near and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_use_dock(_dock_near)


func start_ferry_battle(route: String, first := false) -> void:
	if _in_battle:
		return
	_in_battle = true
	if _dock_root:
		_dock_ui.hide()
		_dock_root.hide()
		_dock_root.process_mode = Node.PROCESS_MODE_DISABLED
		camera.clear_current(false)
		hide()
	board = Board.new()
	_layer.add_child(board)
	board.finished.connect(_finish.bind(route),CONNECT_ONE_SHOT)
	board.begin("cart" if chapter_battle else "ferry","ally_su" if route=="rescue" else "ally_lu",first)


func _finish(outcome: String, route: String) -> void:
	if outcome == "reset":
		var records := GameState.record_book.duplicate(true)
		var restore := GameState.load_slot("auto_workshop" if chapter_battle else "auto_pre_ferry")
		if not restore.ok:
			board.finished.connect(_finish.bind(route),CONNECT_ONE_SHOT)
			board.begin("cart" if chapter_battle else "ferry",board.companion)
			return
		GameState.record_book = records
		var workshop := chapter_battle
		EventBus.scene_change_requested.emit("posthouse" if workshop else "qixi_bamboo","")
		if not workshop:
			EventBus.ferry_choice_requested.emit()
		return
	if outcome != "win":
		return
	_battle_over = true
	if chapter_battle:
		GameState.chapter_action("won")
	else:
		GameState.complete_ferry_battle(route,true)
		EventBus.scene_change_requested.emit("qixi_town","inn")
