extends RefCounted
## 听钟岭 · 半声钟。只取本次放槌后的秒数。演示、正式出手和回放使用同一条轨迹。
## 两处见闻都只提前可托的时刻，不改变撞钟时刻。有效距离为 (low, high]。

const TRAVEL := 300.0
const DURATION := 3.0
const OPEN_MS := 2000
const REED_ADVANCE_MS := 350
const WICK_ADVANCE_MS := 200


static func _gap(elapsed: float) -> float:
	# 单摆从最高点松开，越近钟身越快。以剩余时间计算，撞钟时恰为零。
	return TRAVEL * sin((DURATION - elapsed) / DURATION * PI * 0.5)


static func sample(seconds: float, reed: bool, wick: bool) -> Dictionary:
	var elapsed := 0.0 if is_nan(seconds) else clampf(seconds, 0.0, DURATION)
	var start_ms := OPEN_MS - (REED_ADVANCE_MS if reed else 0) - (WICK_ADVANCE_MS if wick else 0)
	var opens := float(start_ms) / 1000.0
	var early := elapsed < opens
	var expired := elapsed >= DURATION
	var lead := 0.95 if wick else 0.30
	var cue := 0.0 if expired else smoothstep(opens - lead, opens, elapsed)
	return {
		"gap": _gap(elapsed), "ideal": not early and not expired,
		"early": early, "expired": expired, "cue": cue,
		"duration": DURATION, "low": 0.0, "high": _gap(opens)
	}


static func resolve(seconds: float, reed: bool, wick: bool) -> String:
	var state := sample(seconds, reed, wick)
	if state.expired:
		return "rung"
	return "early" if state.early else "quiet"
