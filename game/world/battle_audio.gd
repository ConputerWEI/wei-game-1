extends AudioStreamPlayer
## 在标题页一次性打开音频流，命中时只提交短采样。
## 空闲时不播放音效。全局共享，不在每个战场创建新的播放器。
var _mix: AudioStreamPlaybackPolyphonic
var _closing := false
var _music: AudioStreamPlayer
var _fade: Tween
var _muted := false
var _fighting := false
var _reading := false
var _film := false


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_tree().auto_accept_quit = false
	var pool := AudioStreamPolyphonic.new()
	pool.polyphony = 8
	stream = pool
	play()
	_mix = get_stream_playback() as AudioStreamPlaybackPolyphonic
	_music = AudioStreamPlayer.new()
	_music.stream = preload("res://audio/qingxi.ogg")
	_music.volume_db = -32.0
	add_child(_music)
	_music.play()
	_update_mix()


func reading(active: bool) -> void:
	_reading = active
	_update_mix()


func fighting(active: bool) -> void:
	_fighting = active
	_update_mix()


func film(active: bool) -> void:
	_film = active
	_update_mix()


func muted() -> bool:
	return _muted


func toggle_music() -> bool:
	_muted = not _muted
	_update_mix()
	return not _muted


func _update_mix() -> void:
	if not _music or _closing:
		return
	if _fade:
		_fade.kill()
	_fade = create_tween()
	var quiet := _muted or _fighting or _film
	var level := -72.0 if quiet else (-11.0 if _reading else -5.5)
	_music.stream_paused = false
	_fade.tween_property(_music, "volume_db", level, 0.48 if quiet else 0.7)
	if quiet:
		_fade.tween_callback(_music.set_stream_paused.bind(true))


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
	if _fade:
		_fade.kill()
	if _music:
		_music.stop()
	if _mix != null:
		# 让混音线程消费 stop。等到 _exit_tree 才停会遗留播放实例。
		stop()
		_mix = null
		await get_tree().create_timer(0.12, true, false, true).timeout
	get_tree().quit(code)
