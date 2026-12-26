extends RefCounted
## 小径用底图原像素标定。前八处对应舆图题签，8 是驿桥北口，9 是西岔口。
const SCALE := Vector2(1920.0/1672.0,1080.0/941.0)
const STOPS := [
	Vector2(704,560),Vector2(1308,658),Vector2(1179,318),
	Vector2(193,559),Vector2(828,492),Vector2(391,201),Vector2(748,186),
	Vector2(1591,359),Vector2(1121,336),Vector2(699,455)
]
const ROADS := [
	[0,Vector2(725,549),Vector2(759,539),Vector2(786,515),Vector2(806,496),4],
	[4,Vector2(873,496),Vector2(900,510),Vector2(928,535),Vector2(960,545),
		Vector2(1012,551),Vector2(1030,558),Vector2(1056,585),Vector2(1080,592),
		Vector2(1128,601),Vector2(1153,612),Vector2(1167,637),Vector2(1190,650),
		Vector2(1252,666),1],
	[4,Vector2(865,488),Vector2(906,470),Vector2(922,436),Vector2(941,413),
		Vector2(980,395),Vector2(1015,364),Vector2(1047,348),Vector2(1074,343),
		Vector2(1109,344),8,Vector2(1141,329),2],
	[4,Vector2(796,486),Vector2(761,472),9],
	[9,Vector2(652,472),Vector2(610,483),Vector2(522,485),Vector2(446,509),
		Vector2(360,512),Vector2(329,523),Vector2(295,549),Vector2(246,562),3],
	[9,Vector2(682,435),Vector2(678,418),Vector2(659,405),Vector2(612,396),
		Vector2(537,371),Vector2(518,348),Vector2(508,327),Vector2(462,299),5]
]
const ASCENT := [8,Vector2(1092,326),Vector2(1060,316),Vector2(1025,319),Vector2(986,310),
		Vector2(956,290),Vector2(937,274),Vector2(887,266),Vector2(854,257),
		Vector2(837,248),Vector2(846,231),Vector2(822,209),Vector2(786,198),6]
# 顾守拙提灯接人的后山栈桥。木板与灯桩也从这些脚点绘制。
const LANTERN_BRIDGE := [6,Vector2(709,187),Vector2(672,195),Vector2(637,208),
		Vector2(597,218),Vector2(559,221),Vector2(521,218),Vector2(488,211),
		Vector2(451,204),Vector2(421,202),5]
# 从雁回渡木栈上船。东行各段均朝右，按住右键即可顺河转弯，向左原路返航。
const EAST_RIVER := [1,Vector2(1341,655),Vector2(1376,665),Vector2(1406,676),
		Vector2(1440,697),Vector2(1483,704),Vector2(1523,686),Vector2(1552,652),
		Vector2(1563,611),Vector2(1570,559),Vector2(1576,502),Vector2(1581,454),
		Vector2(1586,407),7]
const SPEED := 208.0
const SPACING := 56.0
const LOOK_AHEAD := 104.0  # 留灯祠东侧两条路起步都向右，到桥下才分出东北和东南。

var feet := Vector2.ZERO
var bearing := Vector2.RIGHT
var distance := 0.0
var moving := false
var route := PackedVector2Array()
var _graph := AStar2D.new()
var _edges: Array[Vector2i] = []
var _history := PackedVector2Array()
var _axis := Vector2.ZERO
var _toward := -1
var _pass_open := false
var _bridge_open := false
var _river_open := false


func _init() -> void:
	_connect_roads()


func _connect_roads() -> void:
	_graph.clear()
	_edges.clear()
	for i: int in STOPS.size():
		_graph.add_point(i,stop(i))
	var paths := ROADS.duplicate()
	if _pass_open:
		paths.append(ASCENT)
		if _bridge_open:
			paths.append(LANTERN_BRIDGE)
		if _river_open:
			paths.append(EAST_RIVER)
	for road: Array in paths:
		var last: int = road.front()
		for i: int in range(1,road.size()):
			var next: int
			if road[i] is Vector2:
				next = _graph.get_point_count()
				_graph.add_point(next,road[i]*SCALE)
			else:
				next = road[i]
			_edges.append(Vector2i(last,next))
			_graph.connect_points(last,next)
			last = next


static func stop(id: int) -> Vector2:
	return STOPS[id]*SCALE


func reset(id: int, open_pass: bool = false, open_bridge: bool = false, open_river: bool = false) -> void:
	cancel()
	if _pass_open != open_pass or _bridge_open != open_bridge or _river_open != open_river:
		_pass_open = open_pass
		_bridge_open = open_bridge
		_river_open = open_river
		_connect_roads()
	feet = stop(id)
	bearing = Vector2.RIGHT if id == 0 else Vector2.LEFT
	distance = 0.0
	# 开图时同伴分站城外空地、栈桥和驿门前，避开屋瓦。出发后按脚印排成一队。
	var tail := Vector2(113,3)
	match id:
		0: tail = Vector2(108,35)
		2: tail = Vector2(109,28)
		6:
			bearing = Vector2.DOWN
			tail = Vector2(99,47)
		7:
			tail = Vector2(-106,-6)
	_history = PackedVector2Array([feet,feet+tail*0.5,feet+tail])


func afloat(point: Vector2) -> bool:
	return _river_open and point.x >= 1406.0*SCALE.x and point.y > 371.0*SCALE.y


func cancel() -> void:
	route.clear()
	_axis = Vector2.ZERO
	_toward = -1
	moving = false


func _nearest(at: Vector2) -> Vector2i:
	var result := Vector2i.ZERO
	var d := INF
	for edge: Vector2i in _edges:
		var d2 := at.distance_squared_to(_project(at,edge))
		if d2 < d:
			d = d2
			result = edge
	return result


func _project(at: Vector2, edge: Vector2i) -> Vector2:
	return Geometry2D.get_closest_point_to_segment(at,
			_graph.get_point_position(edge.x),_graph.get_point_position(edge.y))


func _attach(at: Vector2, edge: Vector2i) -> int:
	var id := _graph.get_point_count()
	_graph.add_point(id,at)
	_graph.connect_points(id,edge.x)
	_graph.connect_points(id,edge.y)
	return id


func walk_to(at: Vector2) -> bool:
	var end_edge := _nearest(at)
	var end := _project(at,end_edge)
	if end.distance_to(at) > 52.0:
		return false
	cancel()
	if end.distance_to(feet) < 0.1:
		return true
	# 把两端落在半道上的脚点临时接到各自路段，换目标不用先折回整条路的起点。
	var start_edge := _nearest(feet)
	if start_edge != end_edge:
		var start_id := _attach(feet,start_edge)
		var end_id := _attach(end,end_edge)
		var path := _graph.get_point_path(start_id,end_id)
		_graph.remove_point(end_id)
		_graph.remove_point(start_id)
		if path.is_empty():
			return false
		for p: Vector2 in path:
			if p != feet and p != end:
				route.append(p)
	route.append(end)
	return true


# 在岔口按整段方向选支路，避免桥拱、台阶、拐弯处短短一截横路卡住方向键。
func _look_ahead(from: int, to: int) -> Vector2:
	var origin := _graph.get_point_position(from)
	var point := _graph.get_point_position(to)
	# 灯桥接通后山门与钟亭都多了一条出路，不能透过门口预判下一段路。
	while origin.distance_to(point) < LOOK_AHEAD and to != 5 and to != 6:
		var ends := _graph.get_point_connections(to)
		if ends.size() != 2:
			break
		var next := ends[1] if ends[0] == from else ends[0]
		from = to
		to = next
		point = _graph.get_point_position(to)
	return point


func _pick() -> int:
	var edge := _nearest(feet)
	var vertex := -1
	for id: int in [edge.x,edge.y]:
		if feet.is_equal_approx(_graph.get_point_position(id)):
			vertex = id
	var candidates := _graph.get_point_connections(vertex) if vertex >= 0 else PackedInt64Array([edge.x,edge.y])
	var best := -1
	var score := 0.015
	for next: int in candidates:
		var other := vertex if vertex >= 0 else (edge.y if next == edge.x else edge.x)
		var dot := feet.direction_to(_look_ahead(other,next)).dot(_axis)
		if dot > score:
			score = dot
			best = next
	return best


func advance(axis: Vector2, delta: float) -> bool:
	if axis != _axis:
		_axis = axis
		_toward = -1
		if not axis.is_zero_approx():
			route.clear()
	var budget := SPEED * delta
	var previous := feet
	var manual := not _axis.is_zero_approx()
	while budget > 0.001 and (manual or not route.is_empty()):
		if manual and _toward == -1:
			_toward = _pick()
			if _toward < 0:
				# 尽头持续按同方向时无需每一帧再遍历所有路段找路。
				_toward = -2
		if manual and _toward == -2:
			break
		var aim := _graph.get_point_position(_toward) if manual else route[0]
		var travel := minf(budget,feet.distance_to(aim))
		if travel > 0.0:
			bearing = feet.direction_to(aim)
			feet = feet.move_toward(aim,travel)
			distance += travel
			budget -= travel
			_remember()
		if not feet.is_equal_approx(aim):
			break
		feet = aim
		if manual:
			_toward = -1
		else:
			route.remove_at(0)
	var was_moving := moving
	moving = previous != feet
	return moving or was_moving


# 只存最近两个身位的折线，跟随者按路程取点，走过桥和折角时不会切到水里。
func _remember() -> void:
	if _history.size() > 1 and _history[1].direction_to(_history[0]).dot(bearing) > 0.9999:
		_history[0] = feet
	else:
		_history.insert(0,feet)
	var length := 0.0
	for i: int in range(1,_history.size()):
		length += _history[i-1].distance_to(_history[i])
		if length >= SPACING*2+5:
			_history.resize(i+1)
			break


func follower(index: float) -> Vector2:
	var remaining := index*SPACING
	for i: int in range(1,_history.size()):
		var leg := _history[i-1].distance_to(_history[i])
		if remaining <= leg:
			return _history[i-1].move_toward(_history[i],remaining)
		remaining -= leg
	return _history[-1]
