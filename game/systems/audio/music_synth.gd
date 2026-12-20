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
	var pad_gain: float = 0.085 if voice != "lullaby" else 0.105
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
			var val := (sin(w0 * float(j)) * 0.45 + sin(w1 * float(j)) * 0.30 + sin(w2 * float(j)) * 0.25) * env * pad_gain
			mix[base_off + j] += val

	# 2. 轻柔分解和弦伴奏（每 2 拍拨动 1 声，余音循环回卷以保证首尾无缝）
	var arp_dur := int(float(BGM_RATE) * (step_sec * 2.2))
	var arp_gain: float = 0.075 if voice != "lullaby" else 0.055
	for s_idx in range(0, total_steps, 2):
		var bar_i := s_idx / 8
		var ch2: Array = chords[bar_i]
		var pick_i: int = int(arp_order[(s_idx / 2) % arp_order.size()])
		var midi_a: int = int(ch2[pick_i]) + 12
		_mix_soft_note(mix, total_samples, s_idx * step_samples, _midi_hz(midi_a), arp_dur, arp_gain, "harp")

	# 3. 主旋律（按季节/场景音色塑形）
	var mel_dur_mult: float = 2.6 if voice in ["celesta", "lullaby"] else 2.1
	var mel_dur := int(float(BGM_RATE) * step_sec * mel_dur_mult)
	var mel_gain: float = 0.20 if voice != "lullaby" else 0.16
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

func _mix_soft_note(mix: PackedFloat32Array, total_samples: int, start_sample: int, freq: float, dur_samples: int, gain: float, voice: String) -> void:
	var w: float = TAU * freq / float(BGM_RATE)
	var atk := maxi(1, int(float(BGM_RATE) * (0.025 if voice == "lullaby" else 0.012)))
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
	var inv_dur := 1.0 / float(maxi(1, dur_samples))
	for j in range(dur_samples):
		var u := float(j) * inv_dur
		var env: float = (float(j) / float(atk)) if j < atk else exp(-decay_rate * u) * (1.0 - u * u)
		if j >= atk and env <= 0.0005:
			break
		var ph := w * float(j)
		var overtone_fade := maxf(0.0, 1.0 - u * 1.5)
		var sig := sin(ph) + sin(ph * 2.0) * (h2 * overtone_fade) + sin(ph * 3.0) * (h3 * overtone_fade * overtone_fade)
		var pos := (start_sample + j) % total_samples
		mix[pos] += sig * env * gain
