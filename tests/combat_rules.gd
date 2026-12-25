extends SceneTree

const Grid = preload("res://combat/battle_grid.gd")
const Combat = preload("res://combat/combat_math.gd")
var failures := 0
var checks := 0


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL ", label)


func _init() -> void:
	check(Combat.damage(40, 1.5, 20) == 47, "front")
	check(Combat.damage(40, 1.5, 20, "back") == 61, "back")
	check(Combat.damage(40, 1.5, 20, "flank") == 54, "side")
	check(Combat.damage(1, 0, 9000) == 1, "excess defense")
	check(Combat.damage(100, 1, 0, "front", "", "", false, 1.5) == 150, "critical")
	check(Combat.damage(100, 1, 0, "front", "", "", true) == 135, "broken")
	check(Combat.damage(100, 1, 0, "front", "", "", false, 1, 0) == 95, "min roll")
	check(Combat.damage(100, 1, 0, "front", "", "", false, 1, 2) == 105, "max roll")
	check(Combat.damage(100, 1, 0, "front", "", "", false, 1, 1, true) == 110, "height")
	check(Combat.damage(14, 1, 1, "flank", "调和", "阳刚", true, 1.5, 1.03) == 37, "round once")
	for pair: Array in [["阳刚","阴柔"], ["阴柔","调和"], ["调和","阳刚"]]:
		check(Combat.damage(100, 1, 0, "front", pair[0], pair[1]) == 115, "counter")
		check(Combat.damage(100, 1, 0, "front", pair[1], pair[0]) == 100, "reverse")
	var center := Vector2i(4, 4)
	for face: Vector2i in Grid.STEPS:
		check(Combat.side(center + face, center, face) == "front", "front rotation")
		check(Combat.side(center - face, center, face) == "back", "behind rotation")
		check(Combat.side(center + Vector2i(face.y, -face.x), center, face) == "flank", "side rotation")
	var target := {"cell": center, "facing": Vector2i.LEFT, "hp": 60, "posture": 20}
	var hit := Combat.strike({"cell": center + Vector2i.RIGHT}, target, {"damage": 24, "posture": 30})
	check(hit.breaks and hit.posture == 0 and hit.damage == 31 and hit.posture_loss == 20, "posture cap")
	check(target.hp == 60 and target.posture == 20, "preview must be pure")
	var blocked := {}
	for y: int in [1, 2, 5, 7, 8]:
		blocked[Vector2i(6, y)] = true
	var board := Grid.new(Vector2i(12, 8), blocked)
	var bridge := Vector2i(6, 4)
	var occupied := {bridge: true, center: true}
	var dest := Vector2i(7, 4)
	check(board.path(center, dest, {}).size() == 3, "open bridge")
	check(board.path(center, dest, occupied).size() == 5, "blocked bridge detour")
	check(not board.reachable(center, 3, occupied).has(dest), "budget")
	check(board.path(center, bridge, occupied).is_empty(), "occupied endpoint")
	check(board.path(center, bridge, occupied, 1) == [Vector2i(5,4)], "strike from next tile")
	check(board.path(center, Vector2i(0,2), {}).is_empty(), "off board")
	var wall := {bridge:true, Vector2i(6,3):true, Vector2i(6,6):true}
	check(board.path(center, dest, wall).is_empty(), "sealed river")
	var hill := Grid.new(Vector2i(3,1), {}, {Vector2i(2,1): 2})
	check(hill.path(Vector2i.ONE, Vector2i(3,1), {}).is_empty(), "cliff")
	check(hill.path(Vector2i.ONE, Vector2i(3,1), {}, 0, 2).size() == 2, "leap")
	check(board.footprint("single", center, 0) == [center], "single")
	check(board.footprint("line", Vector2i(4,5), 4) == [Vector2i(5,5)], "line stops")
	check(Vector2i(7,5) not in board.footprint("fan", Vector2i(4,5), 3), "fan stops at obstacles")
	check(board.footprint("fan", center, 2, Vector2i.LEFT).size() == 8, "fan")
	check(board.footprint("cross", Vector2i.ONE, 1).size() == 3, "corner")
	check(board.footprint("ring", center, 1).size() == 8, "surround")
	check(board.footprint("ring", Vector2i.ONE, 1).size() == 3, "clipped ring")
	check(board.footprint("line", center, 3, Vector2i.ZERO).is_empty(), "bad direction")
	# Compare A* with independent flood-fill distances on the actual board.
	for budget: int in range(1, 8):
		for cell: Vector2i in board.reachable(center, budget, occupied):
			var path := board.path(center, cell, occupied)
			check(not path.is_empty() and path.back() == cell and path.size() <= budget, "reachable path")
			var here := center
			for next: Vector2i in path:
				check(board.can_step(here, next, occupied), "path validity")
				here = next
	if not failures:
		print("COMBAT_RULES_PASS checks=", checks)
	quit(1 if failures else 0)
