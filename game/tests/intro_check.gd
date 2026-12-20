extends SceneTree
## Run with --headless --path game --script res://tests/intro_check.gd. No slot is written.
var errors := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		errors += 1
		push_error(what)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	root.size = Vector2i(1280, 720)
	var sfx = root.get_node("SfxManager")
	var prefs = root.get_node("Preferences")
	sfx.muted = true

	var intro = game.intro_cards
	check(intro != null, "intro_cards attached")
	check(not intro.is_active(), "intro inactive on startup")
	check(intro.SHOTS.size() == 27, "27 prologue shots defined")
	check(intro._mat_curr != null and intro._mat_curr.shader != null, "2.5D motion shader loaded")

	# 校验全部 27 张图片、5 首章节配乐与 54 条中英旁白均可正常加载
	for key in ["intro_voyage", "intro_storm", "intro_oasis", "intro_battle", "intro_awaken"]:
		check(intro._load_intro_bgm(key) != null, "intro bgm loaded: " + key)
	for i in range(27):
		check(intro._get_texture(i) != null, "shot %02d texture loaded" % (i + 1))
		check(intro._load_voice_stream(i + 1, "zh") != null, "shot %02d zh voice loaded" % (i + 1))
		check(intro._load_voice_stream(i + 1, "en") != null, "shot %02d en voice loaded" % (i + 1))
	for anim_id in [4, 6, 12, 18, 20, 21, 25, 27]:
		var aframes = intro._get_anim_frames(anim_id - 1)
		check(aframes.size() == 6, "shot %02d has 6 sequential animation frames (got %d)" % [anim_id, aframes.size()])

	var done := [false]
	prefs.intro_voice_lang = "zh"
	intro.play(func(): done[0] = true, false)
	check(intro.is_active() and intro.visible, "intro opens cleanly")
	check(intro._index == 0 and intro._auto_play, "starts on shot 01 with auto-play on")
	check(sfx.bgm_suppressed, "gameplay bgm suppressed while prologue music plays")
	check(intro._voice_lang == "zh" and intro._full_text.contains("雨夜"), "starts in Chinese narration mode")

	# 切换为英文旁白与字幕
	intro.cycle_voice_lang()
	check(intro._voice_lang == "en" and prefs.intro_voice_lang == "en", "cycled to English narration")
	check(intro._full_text.contains("no return"), "English subtitle displayed")
	check(intro._chapter_label.text.contains("Chapter I"), "English chapter title displayed")

	# 切换为无旁白模式并测试自动连播推进
	intro.cycle_voice_lang()
	check(intro._voice_lang == "off", "cycled to voice off mode")
	intro._process(5.5)
	check(intro._index == 1, "auto-play advances to shot 02 after duration")

	# 测试暂停 / 继续自动连播
	intro.toggle_auto_play()
	check(not intro._auto_play, "auto-play paused")
	intro._process(6.0)
	check(intro._index == 1, "paused intro does not auto-advance")
	intro.toggle_auto_play()
	check(intro._auto_play, "auto-play resumed")

	# 切回中文并校验 Shader 动效参数、单向递进帧同步与缓存清理
	intro.set_voice_lang("zh")
	intro._show_card(20, false)
	check(intro._index == 20 and int(intro._mat_curr.get_shader_parameter("motion_mode")) == 7, "shot 21 boss battle shader mode active")
	check(int(intro._mat_curr.get_shader_parameter("hero_style")) == 2, "shot 21 hero rig active")
	var s21_frames = intro._get_anim_frames(20)
	intro._apply_anim_sequence(20, 0.1)
	check(intro._art_curr.texture == s21_frames[0], "shot 21 starts on frame 1")
	intro._apply_anim_sequence(20, 5.0)
	check(intro._art_curr.texture != s21_frames[0] and intro._art_curr.texture != s21_frames[5], "shot 21 mid-narration progresses smoothly")
	intro._apply_anim_sequence(20, 9.9)
	check(intro._art_curr.texture == s21_frames[5], "shot 21 holds culminating frame 6 without repeating")
	check(intro._textures.size() <= 7, "texture cache pruned to keep VRAM low")
	check(intro._anim_textures.size() <= 5, "anim frame cache pruned to keep VRAM low")

	# 跳到第 27 幕并完成淡出收尾
	intro._show_card(26, false)
	intro._advance_or_reveal(true)
	intro._advance_or_reveal(true)
	check(intro._closing, "shot 27 enters fade-out close")
	for _f in range(40):
		intro._process(0.03)
	check(done[0] and not intro.is_active() and not intro.visible, "intro completes callback and hides")
	check(not sfx.bgm_suppressed, "gameplay bgm suppression cleared after finish")
	check(intro._textures.is_empty(), "texture cache cleared after finish")
	check(intro._anim_textures.is_empty(), "anim frame cache cleared after finish")

	# 测试从标题界面预览序章与 Esc 跳过
	game.title_screen.replay_intro_requested.emit()
	check(not game.title_screen.visible and intro.is_active(), "title preview hides menu and opens intro")
	intro._begin_finish()
	for _f in range(40):
		intro._process(0.03)
	check(game.title_screen.visible and not intro.is_active(), "title preview restores title screen")

	print("intro_check (27 shots + 8x6 hero anims + rig shader + 5 BGMs + 54 ZH/EN VOs) errors=", errors)
	quit(errors)
