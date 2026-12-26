extends RefCounted
## 武当钟楼。入参已含装备、经脉。预判与实击共用，地形、持杆状态与守势消耗由棋盘处理。
const CombatMath := preload("res://combat/combat_math.gd")


static func resolve(actor: Dictionary, victim: Dictionary, skill: Dictionary,
		rank: int, guarding: bool) -> Dictionary:
	var art_id := str(skill.get("id", "basic"))
	var bonus := (clampi(rank, 1, 3) - 1) * 2
	var art := skill.duplicate()
	var push := 0
	var note := ""
	match art_id:
		"skill_boyu":
			art.damage = float(skill.damage) + bonus
			push = 1
			note = "拨雨 · 推一格"
			if bonus > 0:
				note += "  劲＋%d" % bonus
		"skill_koumen":
			art.posture = int(skill.posture) + bonus
			note = "叩门 · 削架"
			if bonus > 0:
				note += "＋%d" % bonus

	# strike 会先按剩余气血截断。卸力时让副本保留两倍余量，保证先减半再截断。
	# 例如余血 8、来伤 22，减半后仍应倒地，不能先截为 8 再除以二。
	var hp := int(victim.hp)
	var target := victim.duplicate()
	if guarding:
		target.hp = hp * 2
	var result := CombatMath.strike(actor, target, art)
	var front: bool = result.angle == "front"
	var disarm := front and art_id == "skill_koumen"
	var damage := int(result.damage)
	if disarm:
		note = "叩门 · 破守缴杆" if guarding else "叩门 · 正面缴杆"
		if bonus > 0:
			note += "  破＋%d" % bonus
	elif guarding and front:
		damage = ceili(damage * 0.5)
		note = "半响钟 · 卸力免推" if push > 0 else "半响钟 · 卸力"
		push = 0
	elif art_id == "skill_guifan" and not front:
		var extra := 4 + bonus
		damage += extra
		note = "归帆 · 追伤＋%d" % extra

	result.damage = mini(hp, damage)
	result.hp = hp - int(result.damage)
	result.push = push
	result.disarm = disarm
	result.note = note
	return result
