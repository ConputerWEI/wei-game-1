extends RefCounted
## 山门会武。阵营、棋盘边界与反伤目标的气血由战局处理。


## 依次返回正靶、出手者左侧、右侧。棋盘坐标向下为正。
static func sweep(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var forward := b - a
	if absi(forward.x) + absi(forward.y) != 1:
		return cells
	var left := Vector2i(forward.y, -forward.x)
	cells.append(b)
	cells.append(b + left)
	cells.append(b - left)
	return cells


## 先合击，再平分。奇数多出的一点由守方承受，溢出气血的伤害不计入反伤。
static func resolve(hp: int, damage: int, guard: bool, linked: bool) -> Dictionary:
	var remaining := maxi(0, hp)
	var bonus := 8 if linked else 0
	var incoming := maxi(0, damage) + bonus
	var reflected := (incoming >> 1) if guard and remaining > 0 else 0
	var taken := mini(remaining, incoming - reflected)
	return {"taken": taken, "hp": remaining - taken, "reflected": reflected, "bonus": bonus}
