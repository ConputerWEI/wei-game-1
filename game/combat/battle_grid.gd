extends RefCounted
## One-based coordinates. A fixed neighbour order also resolves equal-cost paths.
const STEPS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]
var bounds: Rect2i
var blocked: Dictionary
var elevation: Dictionary


func _init(size: Vector2i, obstacles: Dictionary = {}, heights: Dictionary = {}) -> void:
	bounds = Rect2i(Vector2i.ONE, size)
	blocked = obstacles.duplicate()
	elevation = heights.duplicate()


static func distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


func walkable(cell: Vector2i) -> bool:
	return bounds.has_point(cell) and not blocked.has(cell)


func can_step(a: Vector2i, b: Vector2i, occupied: Dictionary, climb: int = 1) -> bool:
	return distance(a, b) == 1 and walkable(a) and walkable(b) and not occupied.has(b) \
		and absi(int(elevation.get(b, 0)) - int(elevation.get(a, 0))) <= climb


func reachable(origin: Vector2i, budget: int, occupied: Dictionary, climb: int = 1) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not walkable(origin):
		return result
	var costs := {origin: 0}
	var frontier: Array[Vector2i] = [origin]
	var index := 0
	while index < frontier.size():
		var here := frontier[index]
		index += 1
		if costs[here] >= budget:
			continue
		for step: Vector2i in STEPS:
			var cell := here + step
			if not costs.has(cell) and can_step(here, cell, occupied, climb):
				costs[cell] = costs[here] + 1
				frontier.append(cell)
				result.append(cell)
	return result


## A* to an empty tile, or within attack range of an occupied target. Origin excluded.
func path(origin: Vector2i, goal: Vector2i, occupied: Dictionary, reach: int = 0, climb: int = 1) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not walkable(origin) or not walkable(goal) or reach < 0 or (reach == 0 and occupied.has(goal)):
		return result
	var frontier: Array[Vector2i] = [origin]
	var costs := {origin: 0}
	var parent := {}
	while not frontier.is_empty():
		var best := 0
		var score := 2147483647
		for i: int in range(frontier.size()):
			var cell := frontier[i]
			var estimate := int(costs[cell]) + maxi(0, distance(cell, goal) - reach)
			if estimate < score:
				best = i
				score = estimate
		var here: Vector2i = frontier.pop_at(best)
		if distance(here, goal) <= reach:
			while here != origin:
				result.append(here)
				here = parent[here]
			result.reverse()
			return result
		for step: Vector2i in STEPS:
			var next := here + step
			var cost := int(costs[here]) + 1
			if cost >= int(costs.get(next, 2147483647)) or not can_step(here, next, occupied, climb):
				continue
			costs[next] = cost
			parent[next] = here
			if not frontier.has(next):
				frontier.append(next)
	return result


## Ground footprints exclude impassable and off-board tiles. Skills handle friend/foe.
func footprint(shape: String, center: Vector2i, radius: int, facing: Vector2i = Vector2i.RIGHT) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if radius < 0 or not walkable(center):
		return cells
	var span := mini(radius, maxi(bounds.size.x, bounds.size.y))
	match shape:
		"single":
			cells.append(center)
		"line", "fan":
			if not STEPS.has(facing):
				return cells
			var across := Vector2i(-facing.y, facing.x)
			for depth: int in range(1, span + 1):
				var mid := center + facing * depth
				if shape == "line" and not walkable(mid):
					break
				var half := depth if shape == "fan" else 0
				for side: int in range(-half, half + 1):
					var cell := mid + across * side
					if not walkable(cell):
						continue
					var visible := true
					for d: int in range(1, depth) if shape == "fan" else []:
						var offset := roundi(float(side * d) / depth)
						if not walkable(center + facing * d + across * offset):
							visible = false
							break
					if visible:
						cells.append(cell)
		"cross":
			cells.append(center)
			for step: Vector2i in STEPS:
				cells.append_array(footprint("line", center, span, step))
		"ring":
			for x: int in range(-span, span + 1):
				for y: int in range(-span, span + 1):
					var cell := center + Vector2i(x, y)
					if cell != center and walkable(cell):
						cells.append(cell)
	return cells
