extends SceneTree
const Moves := preload("res://systems/sect_moves.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	_test_sweep()
	_test_resolve()
	if failures == 0:
		print("SECT_MOVES_PASS checks=", checks)
	else:
		printerr("SECT_MOVES_FAIL failures=", failures)
	quit(0 if failures == 0 else 1)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 10:
			printerr("SECT_MOVES_FAIL ", label)


func _test_sweep() -> void:
	var a := Vector2i(3, 3)
	_check(Moves.sweep(a, Vector2i(4, 3)) == [Vector2i(4, 3), Vector2i(4, 2), Vector2i(4, 4)], "east")
	_check(Moves.sweep(a, Vector2i(2, 3)) == [Vector2i(2, 3), Vector2i(2, 4), Vector2i(2, 2)], "west")
	_check(Moves.sweep(a, Vector2i(3, 2)) == [Vector2i(3, 2), Vector2i(2, 2), Vector2i(4, 2)], "north")
	_check(Moves.sweep(a, Vector2i(3, 4)) == [Vector2i(3, 4), Vector2i(4, 4), Vector2i(2, 4)], "south")
	for x: int in range(-3, 4):
		for y: int in range(-3, 4):
			var b := a + Vector2i(x, y)
			if a.distance_squared_to(b) != 1:
				_check(Moves.sweep(a, b).is_empty(), "reject offset %s" % (b - a))
	var edge := Moves.sweep(Vector2i.RIGHT, Vector2i.ZERO)
	_check(edge == [Vector2i.ZERO, Vector2i.DOWN, Vector2i.UP], "caller clips off-board cells")
	edge.clear()
	_check(Moves.sweep(Vector2i.RIGHT, Vector2i.ZERO).size() == 3, "independent sweep results")


func _test_resolve() -> void:
	_check(Moves.resolve(30, 15, true, true) == {"taken": 12, "hp": 18, "reflected": 11, "bonus": 8},
		"link before guard, defender takes odd point")
	_check(Moves.resolve(3, 15, true, true) == {"taken": 3, "hp": 0, "reflected": 11, "bonus": 8},
		"overkill cannot turn into extra reflection")
	_check(Moves.resolve(8, 0, false, true) == {"taken": 8, "hp": 0, "reflected": 0, "bonus": 8},
		"exact lethal from link")
	_check(Moves.resolve(12, -4, true, false) == {"taken": 0, "hp": 12, "reflected": 0, "bonus": 0},
		"negative damage cannot heal")
	_check(Moves.resolve(-1, 9, true, true) == {"taken": 0, "hp": 0, "reflected": 0, "bonus": 8},
		"defeated target does not counter")
	for hp: int in [0, 1, 7, 12, 99]:
		for damage: int in range(65):
			for guard: bool in [false, true]:
				for linked: bool in [false, true]:
					var result := Moves.resolve(hp, damage, guard, linked)
					var bonus := 8 if linked else 0
					var raw := damage + bonus
					var due := ceili(raw * 0.5) if guard else raw
					var taken := mini(hp, due)
					var reflected := raw - due if hp > 0 else 0
					var label := "hp=%d damage=%d guard=%s linked=%s" % [hp, damage, guard, linked]
					_check(result == {"taken": taken, "hp": hp - taken, "reflected": reflected, "bonus": bonus}, label)
					_check(result.get("taken") is int and result.get("hp") is int
						and result.get("reflected") is int and result.get("bonus") is int, "integer outputs " + label)
