extends AudioStreamPlayer
## 在标题页一次性打开音频流，命中时只提交短采样。
## 空闲时不播放音效。全局共享，不在每个战场创建新的播放器。
var _mix: AudioStreamPlaybackPolyphonic


func _ready() -> void:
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
