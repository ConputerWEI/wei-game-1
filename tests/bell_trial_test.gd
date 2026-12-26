extends SceneTree
## 与 bell_trial.gd 同目录独立运行，无主场景、存档、Autoload 或真实计时器依赖。

const Trial := preload("res://systems/bell_trial.gd")
const FIELDS := ["gap", "ideal", "early", "expired", "cue", "duration", "low", "high"]
var checks := 0
var failures := 0


func _initialize() -> void:
	_check_swing(false, false, 2.00)
	_check_swing(true, false, 1.65)
	_check_swing(false, true, 1.80)
	_check_swing(true, true, 1.45)
	_check_clues()
	if failures == 0:
		print("BELL_TRIAL_PASS checks=", checks)
	else:
		print("BELL_TRIAL_FAIL failures=", failures)
	quit(0 if failures == 0 else 1)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		if failures <= 8:
			printerr("BELL_TRIAL_FAIL ", label)


func _check_swing(reed: bool, wick: bool, opens: float) -> void:
	var start := Trial.sample(0.0, reed, wick)
	var hit := Trial.sample(3.0, reed, wick)
	_check(start.size() == FIELDS.size() and start.has_all(FIELDS), "field contract")
	for name: String in FIELDS:
		var expected := TYPE_BOOL if name in ["early", "ideal", "expired"] else TYPE_FLOAT
		_check(typeof(start[name]) == expected, "type of " + name)
	_check(start.early and start.gap == 300.0 and start.duration == 3.0 and start.cue == 0.0, "release")
	_check(start.low == 0.0 and start.high > start.low and start.high < start.gap, "catch band")
	_check(hit.expired and hit.gap == 0.0 and hit.cue == 0.0, "impact")
	_check(Trial.sample(-1.0, reed, wick) == start, "before release")
	_check(Trial.sample(-INF, reed, wick) == start and Trial.sample(NAN, reed, wick) == start, "invalid time")
	_check(Trial.sample(INF, reed, wick) == hit and Trial.sample(30.0, reed, wick) == hit, "no wrap")
	_check(Trial.resolve(opens - 0.000001, reed, wick) == "early", "one microsecond early")
	_check(Trial.resolve(opens, reed, wick) == "quiet", "inclusive start")
	_check(Trial.resolve(2.999999, reed, wick) == "quiet", "last chance")
	_check(Trial.resolve(3.0, reed, wick) == "rung", "exclusive end")
	_check(Trial.resolve(10.0, reed, wick) == "rung", "late frame")
	_check(Trial.sample(opens, reed, wick).gap == start.high, "visual and timing edge")
	var prev := start
	for tick: int in range(1, 301):
		var t := float(tick) / 100.0
		var state := Trial.sample(t, reed, wick)
		var wanted := "early" if t < opens else ("quiet" if t < 3.0 else "rung")
		_check(Trial.resolve(t, reed, wick) == wanted, "expected result")
		_check(state.early == (wanted == "early") and state.ideal == (wanted == "quiet")
			and state.expired == (wanted == "rung"), "mutually exclusive states")
		_check(state.gap >= 0.0 and state.gap < prev.gap, "monotone swing")
		_check(state.ideal == (state.gap > state.low and state.gap <= state.high), "visible distance")
		_check(state.cue >= 0.0 and state.cue <= 1.0, "cue range")
		_check(state.expired or state.cue >= prev.cue, "no flashing")
		_check(not state.ideal or state.cue == 1.0, "steady light throughout catch")
		prev = state
	# 从不同帧相位进入，最低 5 FPS 下也有多个有效采样。另模拟一次越过起点的卡顿。
	for fps: int in [5, 10, 15, 24, 30, 60, 120]:
		for phase: float in [0.0, 0.25, 0.5, 0.99]:
			var chances := 0
			for index: int in range(fps * 3):
				var t := (float(index) + phase) / float(fps)
				if Trial.resolve(t, reed, wick) == "quiet":
					chances += 1
			_check(chances >= fps, "one second minimum at %d FPS" % fps)
	_check(Trial.sample(opens - 0.1, reed, wick).early and Trial.sample(opens + 0.4, reed, wick).ideal,
		"half second hitch")
	_check(Trial.sample(0.0, reed, wick) == start, "fresh retry after impact")


func _check_clues() -> void:
	_check(Trial.resolve(1.90, false, false) == "early", "no clue")
	_check(Trial.resolve(1.90, false, true) == "quiet", "wick helps alone")
	_check(Trial.resolve(1.70, true, false) == "quiet", "reed helps alone")
	_check(Trial.resolve(1.50, true, true) == "quiet", "combined opening")
	_check(Trial.sample(1.1, false, true).cue > 0.0 and Trial.sample(1.1, false, false).cue == 0.0,
		"wick gives advance warning")
	for tick: int in range(301):
		var t := float(tick) / 100.0
		var base := Trial.sample(t, false, false)
		var reed := Trial.sample(t, true, false)
		var wick := Trial.sample(t, false, true)
		var both := Trial.sample(t, true, true)
		_check(base.gap == reed.gap and base.gap == wick.gap and base.gap == both.gap, "same motion")
		_check(not base.ideal or (reed.ideal and wick.ideal and both.ideal), "no lost baseline time")
		_check(not (reed.ideal or wick.ideal) or both.ideal, "clues only help")
		_check(base.high < wick.high and wick.high < reed.high and reed.high < both.high, "band widens")
