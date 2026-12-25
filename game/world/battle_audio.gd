extends AudioStreamPlayer
## 在标题页一次性打开音频流，命中时只提交短采样。
## 空闲时不播放音效。全局共享，不在每个战场创建新的播放器。
var _mix: AudioStreamPlaybackPolyphonic
var _closing := false


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_tree().auto_accept_quit = false
	var pool := AudioStreamPolyphonic.new()
	pool.polyphony = 8
	stream = pool
	play()
	_mix = get_stream_playback() as AudioStreamPlaybackPolyphonic


func cue(sample: AudioStream, pitch: float, db: float) -> int:
	if _mix == null:
		return -1
	return _mix.play_stream(sample, 0.0, db, pitch)


func stop_cue(id: int) -> void:
	if id >= 0 and _mix != null and _mix.is_stream_playing(id):
		_mix.stop_stream(id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		finish()


func finish(code: int = 0) -> void:
	if _closing:
		return
	_closing = true
	if _mix != null:
		# 让混音线程消费 stop。等到 _exit_tree 才停会遗留播放实例。
		stop()
		_mix = null
		await get_tree().create_timer(0.12, true, false, true).timeout
	get_tree().quit(code)
