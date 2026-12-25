extends RefCounted
## No scene or RNG dependencies. Pass pre-rolled critical / variation values for replays.
const COUNTERS := {"阳刚": "阴柔", "阴柔": "调和", "调和": "阳刚"}


static func side(source: Vector2i, target: Vector2i, facing: Vector2i) -> String:
	# At a diagonal, neither the front nor the back arc wins.
	var offset := source - target
	if facing == Vector2i.ZERO or offset == Vector2i.ZERO:
		return "front"
	var depth := offset.x * facing.x + offset.y * facing.y
	var lateral := absi(offset.x * facing.y - offset.y * facing.x)
	if absi(depth) <= lateral:
		return "flank"
	return "back" if depth < 0 else "front"


static func damage(attack: float, power: float, defense: float, angle: String = "front",
		element: String = "", guard: String = "", broken: bool = false,
		critical_multiplier: float = 1.0, variation: float = 1.0, elevated: bool = false) -> int:
	var base := maxf(1.0, attack * power - maxf(0.0, defense) * 0.65)
	var direction := 1.30 if angle == "back" else (1.15 if angle == "flank" else 1.0)
	var counter := 1.15 if COUNTERS.has(element) and COUNTERS[element] == guard else 1.0
	var final := base * direction * counter * (1.35 if broken else 1.0)
	final *= maxf(1.0, critical_multiplier) * clampf(variation, 0.95, 1.05)
	return maxi(1, roundi(final * (1.1 if elevated else 1.0)))


## Return the outcome without touching either fighter. Stagger affects the next hit.
static func strike(actor: Dictionary, victim: Dictionary, skill: Dictionary) -> Dictionary:
	var angle := side(actor.cell, victim.cell, victim.facing)
	var hit := damage(float(skill.damage), float(skill.get("power", 1.0)),
		float(victim.get("defense", 0)), angle, str(skill.get("element", "")),
		str(victim.get("element", "")), int(victim.posture) == 0,
		float(skill.get("critical_multiplier", 1.0)), float(skill.get("variation", 1.0)),
		int(actor.get("height", 0)) > int(victim.get("height", 0)))
	var hp := maxi(0, int(victim.hp) - hit)
	var posture := maxi(0, int(victim.posture) - maxi(0, int(skill.posture)))
	return {"angle": angle, "hp": hp, "posture": posture, "damage": int(victim.hp) - hp,
		"posture_loss": int(victim.posture) - posture, "breaks": posture == 0 and int(victim.posture) > 0}
