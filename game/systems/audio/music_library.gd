extends RefCounted
## 标题出现时开始依次合成。场景切换只查缓存，曲目尚未就绪时继续播放原曲。
const Synth := preload("res://systems/audio/music_synth.gd")
const KEYS := ["spring", "beach", "indoor", "night", "mountain", "summer", "autumn", "winter", "cave"]

var _cache := {}
var _queue: Array[String] = []
var _current := ""
var _worker := Thread.new()
var _synth := Synth.new()
var _can_thread := not OS.has_feature("web") or OS.has_feature("threads")

func prepare() -> void:
	for key in KEYS:
		for ext in ["ogg", "wav"]:
			var path := "res://assets/bgm/%s.%s" % [key, ext]
			if ResourceLoader.exists(path):
				var custom = load(path)
				if custom is AudioStream:
					_cache[key] = custom
					break
		if not _cache.has(key):
			_queue.append(key)
	if _can_thread:
		_start_next()

func _start_next() -> void:
	if _queue.is_empty():
		return
	_current = _queue.pop_front()
	if _worker.start(_synth.render.bind(_current), Thread.PRIORITY_LOW) != OK:
		# 不支持工作线程时退回按需合成，避免启动阶段一次性卡顿。
		_can_thread = false
		_queue.push_front(_current)
		_current = ""

func poll() -> void:
	if not _can_thread or not _worker.is_started() or _worker.is_alive():
		return
	var pcm: PackedByteArray = _worker.wait_to_finish()
	_cache[_current] = _wav(pcm)
	_start_next()

func get_track(key: String) -> AudioStream:
	if _cache.has(key):
		return _cache.get(key)
	if not _can_thread and key in KEYS:
		_cache[key] = _wav(_synth.render(key))
		_queue.erase(key)
		return _cache.get(key)
	return null

func finish() -> void:
	if _worker.is_started():
		_worker.wait_to_finish()

func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = Synth.BGM_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = data.size() / 2
	wav.data = data
	return wav
