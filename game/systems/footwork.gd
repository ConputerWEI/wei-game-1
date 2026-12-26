extends RefCounted
## 轻功只检查落脚处，起落之间允许跨人、越桩。圆形射程按两格中心的距离计算。
const ZHEYAN := "skill_zheyan"
const ZHIYAN := "skill_zhiyan"
const REACH := 7


static func radius(paper: bool) -> int:
	return REACH + int(paper)


static func legal(board: Rect2i, start: Vector2i, tile: Vector2i, reach: int, occupied: Dictionary) -> bool:
	return board.has_point(tile) and tile != start and not occupied.has(tile) and start.distance_squared_to(tile) <= reach*reach


static func cells(board: Rect2i, start: Vector2i, reach: int, occupied: Dictionary) -> Dictionary:
	var available := {}
	var area := Rect2i(start - Vector2i.ONE*reach,Vector2i.ONE*(2*reach+1)).intersection(board)
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var tile := Vector2i(x,y)
			if legal(board,start,tile,reach,occupied):
				available[tile] = true
	return available
