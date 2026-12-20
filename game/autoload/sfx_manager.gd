extends Node
## 音效、动态环境音和场景音乐播放。曲目缓存由 MusicLibrary 管理，设置由 Preferences 持久化。

const SAMPLE_RATE := 22050
const MusicLibrary := preload("res://systems/audio/music_library.gd")
const POOL_SIZE := 12
const BGM_CROSSFADE_SEC := 1.8

var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _ambient_streams: Dictionary = {}
var music := MusicLibrary.new()

var _ambient_player: AudioStreamPlayer
var _fire_player: AudioStreamPlayer
var _bgm_players: Array[AudioStreamPlayer] = []
var _active_bgm_idx: int = 0
var _current_bgm_key: String = ""
var _bgm_fade_weights: Array[float] = [0.0, 0.0]

var _current_ambient_key: String = ""
var _next_idx: int = 0
var _env_timer: float = 0.0
var _is_headless: bool = false

var master_volume: float = 0.85
var bgm_volume: float = 0.65
var sfx_volume: float = 0.85
var ambient_volume: float = 0.70
var bgm_suppressed: bool = false

var muted: bool = false:
	set(v):
		muted = v
		if muted:
			if _ambient_player != null:
				_ambient_player.stop()
			if _fire_player != null:
				_fire_player.stop()
			for bp in _bgm_players:
				if bp != null:
					bp.stop()
		else:
			_apply_live_volumes()

func _ready() -> void:
	_is_headless = (DisplayServer.get_name() == "headless")
	for _i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.volume_db = -21.0
	add_child(_ambient_player)

	_fire_player = AudioStreamPlayer.new()
	_fire_player.volume_db = -22.0
	add_child(_fire_player)

	for _b in range(2):
		var bp := AudioStreamPlayer.new()
		bp.volume_db = -80.0
		add_child(bp)
		_bgm_players.append(bp)

	if _is_headless:
		return
	music.prepare()
	_build_default_sounds()
	_build_ambient_loops()
	master_volume = Preferences.audio.master_volume
	bgm_volume = Preferences.audio.bgm_volume
	sfx_volume = Preferences.audio.sfx_volume
	ambient_volume = Preferences.audio.ambient_volume
	muted = Preferences.audio.muted
	_apply_live_volumes()

func _exit_tree() -> void:
	music.finish()
	for child in get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream = null

func _gain_to_db(gain: float, base_db: float) -> float:
	if muted or gain <= 0.005:
		return -80.0
	return base_db + linear_to_db(clampf(gain, 0.005, 1.0))

func _apply_live_volumes() -> void:
	if _ambient_player != null:
		_ambient_player.volume_db = _gain_to_db(master_volume * ambient_volume, -19.0)
	if _fire_player != null:
		_fire_player.volume_db = _gain_to_db(master_volume * ambient_volume, -20.0)
	_update_bgm_player_volumes()

func _update_bgm_player_volumes() -> void:
	var pause_duck := 0.72 if TimeManager.paused else 1.0
	var bgm_gain := master_volume * bgm_volume * pause_duck
	for idx in range(_bgm_players.size()):
		var bp: AudioStreamPlayer = _bgm_players[idx]
		if bp == null:
			continue
		var w: float = _bgm_fade_weights[idx]
		if muted or bgm_gain <= 0.005 or w <= 0.004:
			bp.volume_db = -80.0
		else:
			bp.volume_db = _gain_to_db(bgm_gain * w, -12.5)

func set_volume(channel: String, value: float, persist: bool = true) -> void:
	var v := clampf(value, 0.0, 1.0)
	match channel:
		"master":
			master_volume = v
		"bgm":
			bgm_volume = v
		"sfx":
			sfx_volume = v
		"ambient":
			ambient_volume = v
	_apply_live_volumes()
	Preferences.audio[channel + "_volume"] = v
	if persist:
		save_settings()
	else:
		Preferences.queue_save()

func set_muted(value: bool, persist: bool = true) -> void:
	muted = value
	Preferences.audio.muted = muted
	if persist:
		save_settings()

func save_settings() -> void:
	Preferences.save()

func _resolve_bgm_key() -> String:
	if GameManager.world_node!=null and GameManager.world_node.caves.active:
		return "cave"
	if GameManager.world_node != null and bool(GameManager.world_node.in_interior):
		return "indoor"
	if TimeManager.is_night():
		return "night"
	var s := TimeManager.get_season()
	if s in ["spring", "summer", "autumn", "winter"]:
		return s
	return "spring"

func _process(delta: float) -> void:
	if _is_headless:
		return
	music.poll()
	if muted or not GameManager.in_game:
		if _ambient_player.playing:
			_ambient_player.stop()
		if _fire_player.playing:
			_fire_player.stop()
		for idx in range(_bgm_players.size()):
			if _bgm_players[idx].playing:
				_bgm_players[idx].stop()
			_bgm_fade_weights[idx] = 0.0
		_current_bgm_key = ""
		return

	# BGM 淡入淡出更新（暂停界面中也保持轻柔播放，便于拖动 BGM 滑块实时试听）
	_tick_bgm(delta)

	if TimeManager.paused:
		if _ambient_player.playing:
			_ambient_player.stop()
		if _fire_player.playing:
			_fire_player.stop()
		return

	_env_timer -= delta
	if _env_timer > 0.0:
		return
	_env_timer = 0.6

	var want_key := "day"
	if GameManager.world_node != null and (GameManager.world_node.in_interior or GameManager.world_node.caves.active):
		want_key = "indoor"
	elif TimeManager.is_raining():
		want_key = "rain"
	elif TimeManager.is_night():
		want_key = "night"

	if ambient_volume <= 0.005 or master_volume <= 0.005:
		if _ambient_player.playing:
			_ambient_player.stop()
		if _fire_player.playing:
			_fire_player.stop()
		return

	if want_key == "indoor":
		if _ambient_player.playing:
			_ambient_player.stop()
		_current_ambient_key = "indoor"
	elif want_key != _current_ambient_key or not _ambient_player.playing:
		_current_ambient_key = want_key
		_ambient_player.stream = _ambient_streams.get(want_key)
		_ambient_player.volume_db = _gain_to_db(master_volume * ambient_volume, -19.0)
		if _ambient_player.stream != null:
			_ambient_player.play()

	var near_fire := false
	if GameManager.world_node != null and GameManager.player_node != null:
		var st: Dictionary = GameManager.world_node.get_nearby_stations(GameManager.player_node.global_position)
		near_fire = bool(st.get("campfire", false))
	if near_fire:
		if not _fire_player.playing:
			_fire_player.stream = _ambient_streams.get("fire")
			_fire_player.volume_db = _gain_to_db(master_volume * ambient_volume, -20.0)
			_fire_player.play()
	else:
		if _fire_player.playing:
			_fire_player.stop()

func _tick_bgm(delta: float) -> void:
	if _is_headless or bgm_suppressed or bgm_volume <= 0.005 or master_volume <= 0.005:
		for idx in range(_bgm_players.size()):
			if _bgm_players[idx].playing:
				_bgm_players[idx].stop()
			_bgm_fade_weights[idx] = 0.0
		_current_bgm_key = ""
		return

	var want_bgm := _resolve_bgm_key()
	if want_bgm != _current_bgm_key or not _bgm_players[_active_bgm_idx].playing:
		var stream := music.get_track(want_bgm)
		if stream != null:
			var next_idx := 1 - _active_bgm_idx
			_active_bgm_idx = next_idx
			_current_bgm_key = want_bgm
			var bp: AudioStreamPlayer = _bgm_players[next_idx]
			bp.stream = stream
			_bgm_fade_weights[next_idx] = 0.02
			bp.play()

	var step := delta / BGM_CROSSFADE_SEC
	for idx in range(2):
		if idx == _active_bgm_idx:
			_bgm_fade_weights[idx] = minf(1.0, _bgm_fade_weights[idx] + step)
		else:
			_bgm_fade_weights[idx] = maxf(0.0, _bgm_fade_weights[idx] - step)
			if _bgm_fade_weights[idx] <= 0.004 and _bgm_players[idx].playing:
				_bgm_players[idx].stop()
	_update_bgm_player_volumes()

func get_current_bgm_label() -> String:
	match _current_bgm_key:
		"spring":
			return "春风牧歌"
		"summer":
			return "盛夏微风"
		"autumn":
			return "秋日丰收"
		"winter":
			return "冬雪八音盒"
		"cave":
			return "晶岩回声"
		"night":
			return "星夜摇篮曲"
		"indoor":
			return "壁炉圆舞曲"
	return "静谧"

func play(sfx_name: String, pitch_variance: float = 0.08, volume_offset_db: float = 0.0) -> void:
	if muted or not _streams.has(sfx_name):
		return
	var sfx_gain := master_volume * sfx_volume
	if sfx_gain <= 0.005:
		return
	var p := _players[_next_idx]
	_next_idx = (_next_idx + 1) % POOL_SIZE
	p.stream = _streams[sfx_name]
	p.pitch_scale = randf_range(1.0 - pitch_variance, 1.0 + pitch_variance)
	p.volume_db = _gain_to_db(sfx_gain, -6.5) + volume_offset_db
	p.play()

func _build_default_sounds() -> void:
	_register("chop", _synth_tone(170.0, 75.0, 0.09, "noise_punch"))
	_register("mine", _synth_tone(620.0, 220.0, 0.10, "square"))
	_register("till", _synth_tone(140.0, 95.0, 0.11, "noise_punch"))
	_register("water", _synth_tone(320.0, 520.0, 0.14, "sine"))
	_register("pickup", _synth_tone(520.0, 880.0, 0.08, "sine"))
	_register("craft", _synth_arp([440.0, 554.0, 659.0], 0.06))
	_register("cook_done", _synth_arp([523.0, 659.0, 784.0, 1046.0], 0.07))
	_register("chest_open", _synth_arp([392.0, 523.0, 659.0, 784.0], 0.08))
	_register("equip", _synth_tone(360.0, 580.0, 0.09, "sine"))
	_register("eat", _synth_arp([330.0, 420.0], 0.07))
	_register("swing", _synth_tone(280.0, 110.0, 0.08, "noise_soft"))
	_register("bow_shoot", _synth_tone(720.0, 210.0, 0.10, "sine"))
	_register("dash", _synth_tone(240.0, 460.0, 0.10, "noise_soft"))
	_register("hit", _synth_tone(220.0, 90.0, 0.10, "square"))
	_register("hurt", _synth_tone(240.0, 100.0, 0.16, "saw"))
	_register("coin", _synth_arp([784.0, 1046.0], 0.07))
	_register("sleep", _synth_arp([392.0, 330.0, 262.0], 0.14))
	_register("ui_click", _synth_tone(640.0, 720.0, 0.04, "sine"))
	_register("error", _synth_tone(180.0, 130.0, 0.12, "saw"))
	_register("intro_turn", _synth_arp([330.0, 392.0, 494.0], 0.09))
	_register("intro_storm", _synth_tone(190.0, 68.0, 0.42, "noise_punch"))
	_register("intro_chime", _synth_arp([784.0, 988.0, 1175.0, 1568.0], 0.09))
	_register("intro_dawn", _synth_arp([392.0, 494.0, 587.0, 784.0], 0.11))
	_register("intro_ominous", _synth_arp([165.0, 155.0, 131.0], 0.11))
	_register("intro_clash", _synth_tone(420.0, 140.0, 0.16, "noise_punch"))
	_register("intro_boss", _synth_arp([131.0, 196.0, 156.0, 110.0], 0.10))
	_register("intro_triumph", _synth_arp([392.0, 494.0, 587.0, 784.0, 988.0], 0.09))
	_register("intro_shatter", _synth_arp([1318.0, 1046.0, 880.0, 659.0], 0.07))
	_register("whistle", _synth_whistle(0.42))
	_register("hoof_horse", _synth_hoof(false))
	_register("hoof_ox", _synth_hoof(true))
	_register("wing_flap", _synth_wing_flap(0.28))

func _build_ambient_loops() -> void:
	_ambient_streams["day"] = _synth_ambient_loop("day", 2.4)
	_ambient_streams["night"] = _synth_ambient_loop("night", 2.4)
	_ambient_streams["rain"] = _synth_ambient_loop("rain", 2.0)
	_ambient_streams["fire"] = _synth_ambient_loop("fire", 1.8)

# ==================== 环境白噪音与基础 SFX 合成 ====================

func _synth_ambient_loop(kind: String, duration: float) -> AudioStreamWAV:
	var samples := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var lp := 0.0
	for i in range(samples):
		var t := float(i) / float(SAMPLE_RATE)
		var white := rng.randf_range(-1.0, 1.0)
		var s := 0.0
		if kind == "day":
			lp = lp * 0.94 + white * 0.06
			var breeze := lp * (0.5 + 0.5 * sin(t * TAU / duration))
			var bird := 0.0
			if t > 0.5 and t < 0.66:
				bird = sin(t * TAU * 1850.0) * 0.08 * sin((t - 0.5) / 0.16 * PI)
			s = breeze * 0.55 + bird
		elif kind == "night":
			lp = lp * 0.96 + white * 0.04
			var chirp_gate := maxf(0.0, sin(t * TAU * 3.0)) * maxf(0.0, sin(t * TAU * 18.0))
			var cricket := sin(t * TAU * 3600.0) * chirp_gate * 0.10
			s = lp * 0.30 + cricket
		elif kind == "rain":
			lp = lp * 0.78 + white * 0.22
			s = lp * 0.65
		elif kind == "fire":
			lp = lp * 0.88 + white * 0.12
			var crackle := white * 0.45 if rng.randf() < 0.008 else 0.0
			s = lp * 0.35 + crackle
		var pcm := int(clampf(s, -1.0, 1.0) * 32767.0)
		data[i * 2] = pcm & 0xFF
		data[i * 2 + 1] = (pcm >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = samples
	wav.data = data
	return wav

func _register(sfx_name: String, fallback: AudioStreamWAV) -> void:
	var custom_path := "res://assets/sfx/%s.wav" % sfx_name
	if ResourceLoader.exists(custom_path):
		var loaded = load(custom_path)
		if loaded is AudioStream:
			_streams[sfx_name] = loaded
			return
	_streams[sfx_name] = fallback

func _synth_tone(f_start: float, f_end: float, duration: float, wave: String) -> AudioStreamWAV:
	var samples := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f_start * 13.0 + f_end * 7.0)
	for i in range(samples):
		var t := float(i) / float(max(1, samples - 1))
		var freq := lerpf(f_start, f_end, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 1.6)
		var s := 0.0
		match wave:
			"sine":
				s = sin(phase)
			"square":
				s = 0.7 if sin(phase) >= 0.0 else -0.7
			"saw":
				s = fmod(phase / TAU, 1.0) * 2.0 - 1.0
			"noise_punch":
				s = (rng.randf_range(-1.0, 1.0) * 0.65 + sin(phase) * 0.35)
			"noise_soft":
				s = rng.randf_range(-0.6, 0.6)
		var pcm := int(clampf(s * env * 0.45, -1.0, 1.0) * 32767.0)
		data[i * 2] = pcm & 0xFF
		data[i * 2 + 1] = (pcm >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav

func _synth_arp(freqs: Array, step_dur: float) -> AudioStreamWAV:
	var step_samples := int(SAMPLE_RATE * step_dur)
	var total := step_samples * freqs.size()
	var data := PackedByteArray()
	data.resize(total * 2)
	var phase := 0.0
	for idx in range(freqs.size()):
		var freq := float(freqs[idx])
		for j in range(step_samples):
			var i := idx * step_samples + j
			var t := float(j) / float(max(1, step_samples - 1))
			phase += TAU * freq / float(SAMPLE_RATE)
			var env := (1.0 - t * 0.75) * (1.0 - float(i) / float(total) * 0.3)
			var s := sin(phase) * 0.75 + sin(phase * 2.0) * 0.25
			var pcm := int(clampf(s * env * 0.42, -1.0, 1.0) * 32767.0)
			data[i * 2] = pcm & 0xFF
			data[i * 2 + 1] = (pcm >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav

func _synth_whistle(duration: float) -> AudioStreamWAV:
	# 急促响亮的双声唤马哨：短促锐利上挑 + 极短气口 + 响亮高速高音甩尾
	var samples := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9091
	var phase := 0.0
	var hp_prev := 0.0
	var hp_out := 0.0
	for i in range(samples):
		var sec := float(i) / float(SAMPLE_RATE)
		var freq := 1800.0
		var env := 0.0
		if sec < 0.125:
			# 第一声：急促刺破空气的短促上挑
			var u1 := sec / 0.125
			freq = lerpf(1520.0, 2480.0, pow(u1, 0.72))
			env = smoothstep(0.0, 0.04, u1) * (1.0 - smoothstep(0.80, 1.0, u1))
		elif sec < 0.16:
			# 紧促换气断口
			freq = 2100.0
			env = 0.0
		else:
			# 第二声：响亮高亢的主哨音 + 急促微抖 + 利落收尾
			var u2 := (sec - 0.16) / maxf(0.01, duration - 0.16)
			if u2 < 0.18:
				freq = lerpf(1920.0, 2760.0, u2 / 0.18)
			elif u2 < 0.72:
				freq = 2760.0 + sin(sec * TAU * 18.0) * 55.0
			else:
				freq = lerpf(2760.0, 2120.0, smoothstep(0.72, 1.0, u2))
			env = smoothstep(0.0, 0.035, u2) * (1.0 - smoothstep(0.82, 1.0, u2))
		phase += TAU * freq / float(SAMPLE_RATE)
		var raw_n := rng.randf_range(-1.0, 1.0)
		hp_out = 0.85 * (hp_out + raw_n - hp_prev)
		hp_prev = raw_n
		# 明亮哨音主体 + 少量高频齿隙气流声，突出"响亮急促"的穿透感
		var sig := (sin(phase) * 0.86 + sin(phase * 2.0) * 0.14 + hp_out * 0.14) * env * 0.78
		var pcm := int(clampf(sig, -0.98, 0.98) * 32767.0)
		data[i * 2] = pcm & 0xFF
		data[i * 2 + 1] = (pcm >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav

func _synth_hoof(heavy: bool) -> AudioStreamWAV:
	# 马蹄清脆 "嗒嗒" 敲击 / 驮牛沉厚踏地声
	var duration := 0.11 if heavy else 0.085
	var samples := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3307 if heavy else 5519
	var phase1 := 0.0
	var phase2 := 0.0
	var lp := 0.0
	for i in range(samples):
		var u := float(i) / float(maxi(1, samples - 1))
		var f1 := lerpf(155.0 if heavy else 430.0, 68.0 if heavy else 165.0, pow(u, 0.5))
		var f2 := lerpf(280.0 if heavy else 940.0, 120.0 if heavy else 380.0, u)
		phase1 += TAU * f1 / float(SAMPLE_RATE)
		phase2 += TAU * f2 / float(SAMPLE_RATE)
		var env := exp(-(14.0 if heavy else 22.0) * u) * smoothstep(0.0, 0.03, u)
		var n := rng.randf_range(-1.0, 1.0)
		lp = lp * (0.88 if heavy else 0.65) + n * (0.12 if heavy else 0.35)
		var body := sin(phase1) * 0.62 + sin(phase2) * (0.18 if heavy else 0.42)
		var click := lp * (0.45 if heavy else 0.55) * exp(-28.0 * u)
		var s := (body * env + click) * (0.62 if heavy else 0.52)
		var pcm := int(clampf(s, -0.98, 0.98) * 32767.0)
		data[i * 2] = pcm & 0xFF
		data[i * 2 + 1] = (pcm >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav

func _synth_wing_flap(duration: float) -> AudioStreamWAV:
	# 巨隼有力扇动双翼的低中频呼呼风声
	var samples := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7723
	var lp := 0.0
	var lp2 := 0.0
	var phase := 0.0
	for i in range(samples):
		var u := float(i) / float(maxi(1, samples - 1))
		var env := pow(sin(u * PI), 1.35)
		var n := rng.randf_range(-1.0, 1.0)
		# 动态截止频率：下扑瞬时风声更宽更闷厚
		var alpha := lerpf(0.08, 0.34, sin(u * PI))
		lp = lp + (n - lp) * alpha
		lp2 = lp2 + (lp - lp2) * 0.25
		phase += TAU * lerpf(92.0, 56.0, u) / float(SAMPLE_RATE)
		var whoosh := (lp - lp2 * 0.45) * 1.15 + sin(phase) * 0.16
		var s := whoosh * env * 0.62
		var pcm := int(clampf(s, -0.98, 0.98) * 32767.0)
		data[i * 2] = pcm & 0xFF
		data[i * 2 + 1] = (pcm >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
