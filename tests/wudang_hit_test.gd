extends SceneTree
## 隔离回归，仅依赖两份纯规则。将 wudang_hit.gd 放在 res://systems/ 下。
const Hit := preload("res://systems/wudang_hit.gd")
const CombatMath := preload("res://combat/combat_math.gd")

const ACTOR := {"cell": Vector2i(4, 3)}
const VICTIM := {"cell": Vector2i(5, 3), "hp": 100, "posture": 60, "facing": Vector2i.LEFT}
const BASIC := {"id": "basic", "damage": 24, "posture": 20}
const RAIN := {"id": "skill_boyu", "damage": 22, "posture": 15}
const PALM := {"id": "skill_koumen", "damage": 18, "posture": 30}
const SAIL := {"id": "skill_guifan", "damage": 34, "posture": 24}
const FIELDS := ["angle", "hp", "posture", "damage", "posture_loss", "breaks", "push", "disarm", "note"]

var checks := 0
var failures := 0


func _initialize() -> void:
	_examples()
	_guard_edges()
	_matrix()
	if failures == 0:
		print("WUDANG_HIT_PASS checks=", checks)
	else:
		print("WUDANG_HIT_FAIL failures=", failures)
	quit(0 if failures == 0 else 1)


func _check(value: bool, label: String) -> void:
	checks += 1
	if value:
		return
	failures += 1
	if failures <= 8:
		printerr("WUDANG_HIT_FAIL ", label)


func _examples() -> void:
	var flank := VICTIM.duplicate()
	flank.facing = Vector2i.UP
	var back := VICTIM.duplicate()
	back.facing = Vector2i.RIGHT
	for rank: int in [1, 2, 3]:
		var rain := Hit.resolve(ACTOR, VICTIM, RAIN, rank, false)
		_check(rain.damage == [22, 24, 26][rank - 1] and rain.push == 1, "rain damage, push")
		var shield := Hit.resolve(ACTOR, VICTIM, RAIN, rank, true)
		_check(shield.damage == [11, 12, 13][rank - 1] and shield.push == 0, "unload rain")
		_check(shield.posture_loss == 15 and shield.note.contains("卸力"), "unload preserves posture loss")
		var palm := Hit.resolve(ACTOR, VICTIM, PALM, rank, true)
		_check(palm.disarm and palm.damage == 18 and palm.note.contains("破守"), "palm defeats guard")
		_check(palm.posture_loss == [30, 32, 34][rank - 1], "palm mastery")
		_check(not Hit.resolve(ACTOR, flank, PALM, rank, true).disarm, "flank cannot disarm")
		_check(not Hit.resolve(ACTOR, back, PALM, rank, false).disarm, "back cannot disarm")
		_check(Hit.resolve(ACTOR, VICTIM, SAIL, rank, false).damage == 34, "no front pursuit")
		_check(Hit.resolve(ACTOR, VICTIM, SAIL, rank, true).damage == 17, "front sail is guarded")
		_check(Hit.resolve(ACTOR, flank, SAIL, rank, true).damage == [43, 45, 47][rank - 1], "flank pursuit")
		_check(Hit.resolve(ACTOR, back, SAIL, rank, true).damage == [48, 50, 52][rank - 1], "rear pursuit")
	var diagonal := {"cell": Vector2i(4, 2)}
	var edge := Hit.resolve(diagonal, VICTIM, SAIL, 2, true)
	_check(edge.angle == "flank" and edge.damage == 45, "diagonal stays flank")
	var enhanced := PALM.duplicate()
	enhanced.posture = 41.0
	var near_break := VICTIM.duplicate()
	near_break.posture = 45
	var loss := Hit.resolve(ACTOR, near_break, enhanced, 3, true)
	_check(loss.breaks and loss.posture_loss == 45 and loss.disarm, "gear once, exact posture break")
	_check(not Hit.resolve(ACTOR, near_break, enhanced, 2, true).breaks, "rank two leaves two posture")
	_check(Hit.resolve(ACTOR, VICTIM, RAIN, -1, false) == Hit.resolve(ACTOR, VICTIM, RAIN, 1, false), "rank floor")
	_check(Hit.resolve(ACTOR, back, SAIL, 99, true) == Hit.resolve(ACTOR, back, SAIL, 3, true), "rank ceiling")


func _guard_edges() -> void:
	var odd := {"id": "basic", "damage": 23, "posture": 0}
	for health: int in [0, 1, 8, 11, 12, 13, 23, 30]:
		var target := VICTIM.duplicate()
		target.hp = health
		var guarded := Hit.resolve(ACTOR, target, odd, 1, true)
		_check(guarded.damage == mini(health, 12) and guarded.hp == maxi(0, health - 12), "guard then clamp")
		_check(guarded.posture_loss == 0 and not guarded.breaks, "no phantom break")
		target.facing = Vector2i.RIGHT
		var pursuit := Hit.resolve(ACTOR, target, SAIL, 3, true)
		_check(pursuit.damage == health and pursuit.hp == 0, "back pursuit never overkills")
	var armor := VICTIM.duplicate()
	armor.defense = 999
	_check(Hit.resolve(ACTOR, armor, BASIC, 1, true).damage == 1, "rounding preserves minimum hit")
	var unknown := {"id": "other", "damage": 19, "posture": 8, "push": 7}
	var fallback := Hit.resolve(ACTOR, VICTIM, unknown, 3, false)
	_check(not fallback.disarm and fallback.push == 0 and fallback.damage == 19, "unknown has no special move")


func _matrix() -> void:
	# 与同一战斗内核对照。参考值用充足气血先求原伤，再按实战剩余气血截断。
	for skill: Dictionary in [BASIC, RAIN, PALM, SAIL]:
		for rank: int in [1, 2, 3]:
			for facing: Vector2i in [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT]:
				for guard: bool in [false, true]:
					for posture: int in [0, 1, 60]:
						var actor := ACTOR.duplicate()
						actor.height = 1
						var victim := VICTIM.duplicate()
						victim.merge({"facing": facing, "posture": posture, "hp": 33, "defense": 8, "element": "阴柔"}, true)
						var art := skill.duplicate()
						art.merge({"element": "阳刚", "power": 1.1, "variation": 0.97, "critical_multiplier": 1.25})
						var before: Array = [actor.duplicate(true), victim.duplicate(true), art.duplicate(true)]
						var result := Hit.resolve(actor, victim, art, rank, guard)
						_check(before == [actor, victim, art], "all inputs unchanged")
						_check(result == Hit.resolve(actor, victim, art, rank, guard), "preview equals execution")
						_check(result.size() == FIELDS.size() and result.has_all(FIELDS), "complete strike contract")
						_check(result.push is int and result.disarm is bool and result.note is String, "new field types")
						var probe := victim.duplicate()
						probe.hp = 10000
						var reference := art.duplicate()
						if skill.id == "skill_boyu":
							reference.damage += [0, 2, 4][rank - 1]
						if skill.id == "skill_koumen":
							reference.posture += [0, 2, 4][rank - 1]
						var raw := CombatMath.strike(actor, probe, reference)
						var front: bool = facing == Vector2i.LEFT
						var disarm: bool = front and skill.id == "skill_koumen"
						var unload := guard and front and not disarm
						var damage := int(raw.damage)
						if skill.id == "skill_guifan" and not front:
							damage += [4, 6, 8][rank - 1]
						if unload:
							damage = roundi(float(damage) * 0.5)
						_check(result.damage == mini(damage, 33) and result.hp == maxi(0, 33 - damage), "damage and health")
						_check(result.angle == raw.angle and result.breaks == raw.breaks, "angle and break flag")
						_check(result.posture == raw.posture and result.posture_loss == raw.posture_loss, "posture matches")
						_check(result.disarm == disarm and result.push == int(skill.id == "skill_boyu" and not unload), "board intents")
