extends RefCounted
## 纯 PCM 合成。后台线程只处理本地数据，不访问场景、播放器或资源缓存。
const BGM_RATE := 11025

func _midi_hz(midi: int) -> float:
	return 440.0 * pow(2.0, (float(midi) - 69.0) / 12.0)

func render(track_key: String) -> PackedByteArray:
	# 每个曲目由 32 拍组成无缝循环：柔和铺底和弦 + 轻拨分解伴奏 + 舒缓主旋律
	var step_sec: float = 0.40
	var voice: String = "kalimba"
	var chords: Array = []
	var melody: Array = []
	var arp_order: Array = [0, 1, 2, 1]

	match track_key:
		"spring":
			# C 大调明亮田园轻快旋律（C - G - Am - F）
			step_sec = 0.36
			voice = "kalimba"
			chords = [[48, 52, 55], [43, 47, 50], [45, 48, 52], [41, 45, 48]]
			melody = [
				72, 0, 76, 79, 81, 0, 79, 76,
				74, 0, 79, 76, 74, 0, 71, 0,
				72, 0, 76, 81, 79, 0, 76, 72,
				69, 72, 74, 0, 72, 0, 0, 0
			]
		"summer":
			# G 大调晴朗微风田园曲（G - D - Em - C）
			step_sec = 0.34
			voice = "harp"
			chords = [[43, 47, 50], [50, 54, 57], [40, 43, 47], [48, 52, 55]]
			melody = [
				74, 79, 83, 0, 81, 79, 76, 0,
				78, 81, 74, 0, 76, 74, 71, 0,
				76, 79, 83, 0, 81, 79, 76, 74,
				72, 76, 79, 0, 74, 0, 0, 0
			]
		"autumn":
			# D 小调 / F 大调温暖怀旧丰收曲（Dm - Bb - F - C）
			step_sec = 0.42
			voice = "lute"
			chords = [[50, 53, 57], [46, 50, 53], [41, 45, 48], [48, 52, 55]]
			melody = [
				69, 0, 72, 74, 77, 0, 76, 74,
				70, 0, 74, 77, 74, 0, 72, 0,
				69, 72, 77, 0, 76, 74, 72, 69,
				72, 0, 74, 72, 69, 0, 0, 0
			]
		"winter":
			# A 小调 / C 大调清澈冬雪八音盒（Am - F - C - G）
			step_sec = 0.46
			voice = "celesta"
			chords = [[45, 48, 52], [41, 45, 48], [48, 52, 55], [43, 47, 50]]
			melody = [
				76, 0, 81, 0, 79, 76, 72, 0,
				77, 0, 81, 0, 79, 0, 76, 0,
				72, 76, 79, 0, 84, 0, 79, 76,
				74, 0, 76, 74, 72, 0, 0, 0
			]
			arp_order = [0, 2, 1, 2]
		"cave":
			step_sec = 0.54
			voice = "celesta"
			chords = [[40,47,55],[36,43,52],[38,45,53],[35,42,50]]
			melody = [
				71,0,0,76,0,0,67,0,
				64,0,0,0,72,0,71,0,
				69,0,0,74,0,65,0,0,
				66,0,71,0,0,0,0,0
			]
			arp_order = [0,2,1,0]
		"beach":
			# G 大调轻快舒缓海风变奏（G - Bm7 - Cmaj7 - D11/A），叠加柔和双浪潮汐
			step_sec = 0.35
			voice = "marimba"
			chords = [[43, 47, 50], [47, 50, 54], [48, 52, 55], [45, 50, 55]]
			melody = [
				79, 0, 83, 81, 79, 0, 74, 0,
				78, 0, 74, 78, 81, 0, 78, 0,
				76, 79, 83, 0, 81, 79, 76, 0,
				79, 0, 76, 74, 76, 0, 74, 0
			]
			arp_order = [0, 2, 1, 2]
		"mountain":
			# E 小调空灵萧瑟山巅变奏（Em9 - Cmaj9 - D6/9 - Bm7no3），风铃泛音与冷风
			step_sec = 0.56
			voice = "wind_chime"
			chords = [[40, 47, 54], [36, 43, 47], [38, 45, 52], [35, 42, 47]]
			melody = [
				83, 0, 0, 79, 78, 0, 0, 74,
				76, 0, 0, 0, 71, 0, 74, 0,
				78, 0, 0, 76, 0, 74, 71, 0,
				69, 0, 0, 71, 0, 0, 0, 0
			]
			arp_order = [0, 2, 1, 2]
		"night":
			# 深夜柔和静谧摇篮曲（Dm - C - Bb - Am）
			step_sec = 0.50
			voice = "lullaby"
			chords = [[50, 53, 57], [48, 52, 55], [46, 50, 53], [45, 48, 52]]
			melody = [
				69, 0, 0, 74, 72, 0, 0, 0,
				67, 0, 72, 0, 71, 0, 0, 0,
				65, 0, 70, 0, 69, 0, 67, 0,
				69, 0, 0, 64, 69, 0, 0, 0
			]
			arp_order = [0, 1, 2, 0]
		_:
			# indoor: 农舍壁炉温馨圆舞曲（F - Dm - Bb - C）
			step_sec = 0.39
			voice = "kalimba"
			chords = [[41, 45, 48], [50, 53, 57], [46, 50, 53], [48, 52, 55]]
			melody = [
				69, 72, 77, 0, 76, 72, 69, 0,
				74, 0, 77, 76, 74, 0, 72, 0,
				70, 74, 77, 0, 74, 70, 69, 0,
				72, 0, 76, 74, 72, 0, 0, 0
			]

	var total_steps := 32
	var step_samples := int(float(BGM_RATE) * step_sec)
	var total_samples := total_steps * step_samples
	var mix := PackedFloat32Array()
	mix.resize(total_samples)

	# 1. 柔和铺底和弦垫音（每 8 拍切换 1 个和弦，带平滑起落无硬切）
	var bar_samples := 8 * step_samples
	var pad_gain: float = 0.085
	if voice == "lullaby":
		pad_gain = 0.105
	elif voice == "wind_chime":
		pad_gain = 0.070
	elif voice == "marimba":
		pad_gain = 0.074
	for bar_idx in range(4):
		var ch: Array = chords[bar_idx]
		var f0: float = _midi_hz(int(ch[0]))
		var f1: float = _midi_hz(int(ch[1]))
		var f2: float = _midi_hz(int(ch[2]))
		var w0: float = TAU * f0 / float(BGM_RATE)
		var w1: float = TAU * f1 / float(BGM_RATE)
		var w2: float = TAU * f2 / float(BGM_RATE)
		var base_off := bar_idx * bar_samples
		for j in range(bar_samples):
			var u := float(j) / float(bar_samples)
			# 余弦平滑窗，消除小节切换咔哒声
			var env := sin(minf(1.0, u * 7.5) * PI * 0.5) * sin(minf(1.0, (1.0 - u) * 7.5) * PI * 0.5)
			var val: float
			if voice == "wind_chime":
				# 略带微失谐的空灵冷雾长音，突出高山苍茫萧瑟感
				var breath := 0.80 + 0.20 * sin(u * PI)
				val = (sin(w0 * float(j)) * 0.42 + sin(w0 * 1.003 * float(j)) * 0.14 + sin(w1 * float(j)) * 0.28 + sin(w2 * float(j)) * 0.16) * env * breath * pad_gain
			else:
				val = (sin(w0 * float(j)) * 0.45 + sin(w1 * float(j)) * 0.30 + sin(w2 * float(j)) * 0.25) * env * pad_gain
			mix[base_off + j] += val

	# 2. 分解和弦 / 风铃点缀 / 环境纹理
	if track_key == "mountain":
		_mix_mountain_atmosphere(mix, total_samples, step_samples, chords, arp_order)
	elif track_key == "beach":
		var b_arp_dur := int(float(BGM_RATE) * (step_sec * 2.0))
		for s_idx in range(0, total_steps, 2):
			var bar_i := s_idx / 8
			var ch2: Array = chords[bar_i]
			var pick_i: int = int(arp_order[(s_idx / 2) % arp_order.size()])
			var midi_a: int = int(ch2[pick_i]) + 12
			var start_b := s_idx * step_samples
			_mix_soft_note(mix, total_samples, start_b, _midi_hz(midi_a), b_arp_dur, 0.068, "harp")
			# 轻快弱拍反拍轻拨，营造松弛海岛摇摆律动
			if (s_idx / 2) % 2 == 1:
				var off_start := start_b + int(float(step_samples) * 0.5)
				var top_midi: int = int(ch2[2]) + 12
				_mix_soft_note(mix, total_samples, off_start, _midi_hz(top_midi), int(float(BGM_RATE) * step_sec * 1.25), 0.042, "marimba")
		_mix_ocean_waves(mix, total_samples)
	else:
		var arp_dur := int(float(BGM_RATE) * (step_sec * 2.2))
		var arp_gain: float = 0.075 if voice != "lullaby" else 0.055
		for s_idx in range(0, total_steps, 2):
			var bar_i := s_idx / 8
			var ch2: Array = chords[bar_i]
			var pick_i: int = int(arp_order[(s_idx / 2) % arp_order.size()])
			var midi_a: int = int(ch2[pick_i]) + 12
			_mix_soft_note(mix, total_samples, s_idx * step_samples, _midi_hz(midi_a), arp_dur, arp_gain, "harp")

	# 3. 主旋律（按季节/场景音色塑形）
	var mel_dur_mult: float = 2.1
	if voice == "wind_chime":
		mel_dur_mult = 3.8
	elif voice in ["celesta", "lullaby"]:
		mel_dur_mult = 2.6
	elif voice == "marimba":
		mel_dur_mult = 2.0
	var mel_dur := int(float(BGM_RATE) * step_sec * mel_dur_mult)
	var mel_gain: float = 0.20
	if voice == "lullaby":
		mel_gain = 0.16
	elif voice == "wind_chime":
		mel_gain = 0.162
	elif voice == "marimba":
		mel_gain = 0.185
	for s_idx in range(total_steps):
		var note_midi: int = int(melody[s_idx])
		if note_midi <= 0:
			continue
		_mix_soft_note(mix, total_samples, s_idx * step_samples, _midi_hz(note_midi), mel_dur, mel_gain, voice)

	# 4. 柔和限幅并导出为 16-bit 可循环 WAV
	var data := PackedByteArray()
	data.resize(total_samples * 2)
	for i in range(total_samples):
		var x: float = mix[i]
		# 温和软饱和，防破音且保持温暖听感
		var shaped: float = (x / (1.0 + absf(x) * 0.45)) * 0.82
		var pcm := int(clampf(shaped, -0.96, 0.96) * 32767.0)
		data[i * 2] = pcm & 0xFF
		data[i * 2 + 1] = (pcm >> 8) & 0xFF

	return data

func _mix_mountain_atmosphere(mix: PackedFloat32Array, total_samples: int, step_samples: int, chords: Array, arp_order: Array) -> void:
	# 稀疏高音风铃点缀，留出大片空白以衬托高山的空灵与萧瑟
	var chime_steps: Array[int] = [0, 6, 8, 13, 16, 22, 24, 29]
	var chime_dur := int(float(BGM_RATE) * 2.35)
	for k: int in range(chime_steps.size()):
		var s_idx: int = chime_steps[k]
		var ch: Array = chords[s_idx / 8]
		var pick_i: int = int(arp_order[k % arp_order.size()])
		var midi_c: int = int(ch[pick_i]) + 24
		_mix_soft_note(mix, total_samples, s_idx * step_samples, _midi_hz(midi_c), chime_dur, 0.048, "wind_chime")

	# 随阵风飘来的远处风铃碎响（轻细清冷）
	var gust_clusters: Array = [
		{"step": 10, "notes": [83, 86, 90], "gap": 0.19},
		{"step": 26, "notes": [83, 88, 90], "gap": 0.22}
	]
	for cluster in gust_clusters:
		var base_sample := int(cluster["step"]) * step_samples
		var notes: Array = cluster["notes"]
		var gap_samples := int(float(BGM_RATE) * float(cluster["gap"]))
		for n_idx: int in range(notes.size()):
			var freq: float = _midi_hz(int(notes[n_idx]))
			var start := base_sample + n_idx * gap_samples
			_mix_soft_note(mix, total_samples, start, freq, int(float(BGM_RATE) * 1.9), 0.030 - float(n_idx) * 0.004, "wind_chime")

	# 轻柔高空寒风底层（独立确定性随机源，首尾等权回卷无接缝咔哒声）
	var fade_len := int(float(BGM_RATE) * 0.35)
	var buf := PackedFloat32Array()
	buf.resize(total_samples + fade_len)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8191
	var lp_fast := 0.0
	var lp_slow := 0.0
	var bass := 0.0
	var inv_total := TAU / float(total_samples)
	for i: int in range(total_samples + fade_len):
		var white := rng.randf_range(-1.0, 1.0)
		lp_fast = lerpf(lp_fast, white, 0.11)
		lp_slow = lerpf(lp_slow, white, 0.018)
		bass = lerpf(bass, lp_slow, 0.045)
		var a := float(i % total_samples) * inv_total
		var gust := 0.42 + 0.34 * sin(a) + 0.24 * sin(a * 2.0 + 1.1)
		var hollow_wind := (lp_fast - lp_slow * 0.65) * 0.14 + bass * 0.18
		buf[i] = hollow_wind * gust
	for j: int in range(fade_len):
		var u := float(j) / float(fade_len)
		buf[j] = buf[total_samples + j] * (1.0 - u) + buf[j] * u
	for i: int in range(total_samples):
		mix[i] += buf[i]

func _mix_ocean_waves(mix: PackedFloat32Array, total_samples: int) -> void:
	# 柔和周期性双浪海潮（每循环两道舒缓浪涌），尾首回卷无接缝
	var fade_len := int(float(BGM_RATE) * 0.35)
	var buf := PackedFloat32Array()
	buf.resize(total_samples + fade_len)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4201
	var lp := 0.0
	var foam := 0.0
	var bass := 0.0
	var inv_total := TAU / float(total_samples)
	for i: int in range(total_samples + fade_len):
		var white := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, white, 0.14)
		foam = lerpf(foam, white, 0.30)
		bass = lerpf(bass, lp, 0.022)
		var a := float(i % total_samples) * inv_total
		var swell := pow(0.5 - 0.5 * cos(2.0 * a + 0.35 * sin(a)), 1.65)
		var crest := pow(swell, 1.8)
		buf[i] = bass * (0.14 + 0.36 * swell) + lp * (0.03 + 0.14 * swell) + foam * 0.048 * crest
	for j: int in range(fade_len):
		var u := float(j) / float(fade_len)
		buf[j] = buf[total_samples + j] * (1.0 - u) + buf[j] * u
	for i: int in range(total_samples):
		mix[i] += buf[i]

func _mix_soft_note(mix: PackedFloat32Array, total_samples: int, start_sample: int, freq: float, dur_samples: int, gain: float, voice: String) -> void:
	var nyquist_guard := float(BGM_RATE) * 0.44
	var w: float = TAU * freq / float(BGM_RATE)
	var atk_sec := 0.012
	if voice == "lullaby":
		atk_sec = 0.025
	elif voice == "wind_chime":
		atk_sec = 0.007
	elif voice == "marimba":
		atk_sec = 0.009
	var atk := maxi(1, int(float(BGM_RATE) * atk_sec))
	var decay_rate: float = 3.2
	var h2: float = 0.18
	var h3: float = 0.04
	match voice:
		"celesta":
			decay_rate = 3.8
			h2 = 0.28
			h3 = 0.14
		"lute":
			decay_rate = 4.2
			h2 = 0.24
			h3 = 0.08
		"lullaby":
			decay_rate = 2.4
			h2 = 0.10
			h3 = 0.0
		"harp":
			decay_rate = 3.6
			h2 = 0.16
			h3 = 0.03
		"marimba":
			decay_rate = 3.5
			h2 = 0.22
			h3 = 0.06
		"wind_chime":
			decay_rate = 2.15
			h2 = 0.26
			h3 = 0.15
	var inv_dur := 1.0 / float(maxi(1, dur_samples))
	var has_h2 := (freq * 2.0) < nyquist_guard
	var has_h3 := (freq * 3.0) < nyquist_guard
	var has_chime_p1 := voice == "wind_chime" and (freq * 2.76) < nyquist_guard
	var has_chime_p2 := voice == "wind_chime" and (freq * 4.07) < nyquist_guard
	for j in range(dur_samples):
		var u := float(j) * inv_dur
		var env: float = (float(j) / float(atk)) if j < atk else exp(-decay_rate * u) * (1.0 - u * u)
		if j >= atk and env <= 0.0005:
			break
		var ph := w * float(j)
		var sig := sin(ph)
		if voice == "wind_chime":
			# 管状风铃的非谐波泛音与极轻拍频颤动，避开奈奎斯特混叠
			var shimmer_fade := maxf(0.0, 1.0 - u * 1.15)
			sig = sig * 0.78 + sin(ph * 1.0025) * 0.22
			if has_h2:
				sig += sin(ph * 2.0) * (h2 * shimmer_fade)
			if has_chime_p1:
				sig += sin(ph * 2.76) * (h3 * shimmer_fade * shimmer_fade)
			if has_chime_p2:
				sig += sin(ph * 4.07) * (0.075 * shimmer_fade * shimmer_fade * shimmer_fade)
		elif voice == "marimba":
			# 温暖木琴质感：木质二/三次泛音迅速收拢，保留圆润清脆基频
			var wood_fade := exp(-u * 6.5)
			if has_h2:
				sig += sin(ph * 2.0) * (h2 * wood_fade)
			if has_h3:
				sig += sin(ph * 3.0) * (h3 * wood_fade * wood_fade)
		else:
			var overtone_fade := maxf(0.0, 1.0 - u * 1.5)
			if has_h2:
				sig += sin(ph * 2.0) * (h2 * overtone_fade)
			if has_h3:
				sig += sin(ph * 3.0) * (h3 * overtone_fade * overtone_fade)
		var pos := (start_sample + j) % total_samples
		mix[pos] += sig * env * gain
