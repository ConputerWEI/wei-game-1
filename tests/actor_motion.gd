extends SceneTree

const STEP := 1.0 / 60.0
const SPEED := 6.2
const DIRECTIONS := [Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT, Vector3.BACK]
var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func disjoint(a: Dictionary, b: Dictionary) -> bool:
	for frame: int in a:
		if b.has(frame):
			return false
	return true


func _init() -> void:
	var actor := Hd2dActor.new()
	actor.setup("mc_shen", "沈清尘")
	var frames := {}
	var flips := {}
	for direction: Vector3 in DIRECTIONS:
		var seen := {}
		var mirrors := {}
		for tick in 60:
			actor.walk(direction * SPEED, STEP)
			seen[actor.sprite.frame] = true
			mirrors[actor.sprite.flip_h] = true
		frames[direction] = seen
		flips[direction] = actor.sprite.flip_h
		check(seen.size() >= 4, "walk frames " + str(direction))
		if direction.x != 0.0:
			check(mirrors.size() == 1, "side facing " + str(direction))

		actor.walk(Vector3.ZERO, STEP)
		check(actor.sprite.flip_h == flips[direction], "stop facing " + str(direction))
		var idle := actor.sprite.frame
		var stable := true
		for tick in 10:
			actor.walk(Vector3.ZERO, STEP)
			stable = stable and actor.sprite.frame == idle and actor.sprite.flip_h == flips[direction]
		check(stable, "idle " + str(direction))

	check(frames[Vector3.LEFT] == frames[Vector3.RIGHT], "shared side frames")
	check(flips[Vector3.LEFT] != flips[Vector3.RIGHT], "mirrored sides")
	check(disjoint(frames[Vector3.BACK], frames[Vector3.FORWARD]), "front/back")
	check(disjoint(frames[Vector3.RIGHT], frames[Vector3.BACK]), "side/front")
	check(disjoint(frames[Vector3.RIGHT], frames[Vector3.FORWARD]), "side/back")

	# 连续转向只检查朝向，不限制落脚相位。
	for direction: Vector3 in DIRECTIONS:
		actor.walk(direction * SPEED, STEP)
		var facing: bool = frames[direction].has(actor.sprite.frame)
		if direction.x != 0.0:
			facing = facing and actor.sprite.flip_h == flips[direction]
		check(facing, "turn " + str(direction))
	actor.free()
	if not failures:
		print("ACTOR_MOTION_PASS checks=", checks)
	quit(1 if failures else 0)
