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
	sfx.muted = true

	var intro = game.intro_cards
	check(intro != null, "intro_cards attached")
	check(not intro.is_active(), "intro inactive on startup")
	check(intro.SHOTS.size() == 27, "27 prologue shots defined")

	# 校验全部 27 张图片均可正常加载
	for i in range(27):
		var tex = intro._get_texture(i)
		check(tex != null, "shot %02d texture loaded" % (i + 1))

	var done := [false]
	intro.play(func(): done[0] = true, false)
	check(intro.is_active() and intro.visible, "intro opens cleanly")
	check(intro._index == 0 and intro._auto_play, "starts on shot 01 with auto-play on")
	check(sfx.bgm_suppressed, "shot 01 suppresses bgm during storm chapter")

	# 第一次推进：瞬间显全当前幕文案
	intro._advance_or_reveal(true)
	check(intro._index == 0 and intro._body_label.visible_characters == -1, "first advance reveals full text")

	# 第二次推进：进入第 2 幕
	intro._advance_or_reveal(true)
	check(intro._index == 1 and sfx.bgm_suppressed, "shot 02 stays in storm chapter")

	# 测试自动连播倒计时自动翻页
	intro._process(5.0)
	check(intro._index == 2, "auto-play advances to shot 03 after duration")

	# 测试暂停 / 继续自动连播
	intro.toggle_auto_play()
	check(not intro._auto_play, "auto-play paused")
	intro._process(6.0)
	check(intro._index == 2, "paused intro does not auto-advance")
	intro.toggle_auto_play()
	check(intro._auto_play, "auto-play resumed")

	# 跳转第 6 幕（梦中绿洲）检查 BGM 释放
	intro._show_card(5, false)
	check(intro._index == 5 and not sfx.bgm_suppressed, "shot 06 releases warm bgm")

	# 跳转第 21 幕（恶魔君主决战）检查暗影氛围静音与懒加载缓存清理
	intro._show_card(20, false)
	check(intro._index == 20 and sfx.bgm_suppressed, "shot 21 suppresses calm bgm during demon lord clash")
	check(intro._textures.size() <= 7, "texture cache pruned to keep VRAM low")

	# 跳到第 27 幕并完成淡出收尾
	intro._show_card(26, false)
	check(not sfx.bgm_suppressed, "shot 27 restores warm bgm")
	intro._advance_or_reveal(true)
	intro._advance_or_reveal(true)
	check(intro._closing, "shot 27 enters fade-out close")
	for _f in range(40):
		intro._process(0.03)
	check(done[0] and not intro.is_active() and not intro.visible, "intro completes callback and hides")
	check(not sfx.bgm_suppressed, "bgm suppression cleared after finish")
	check(intro._textures.is_empty(), "texture cache cleared after finish")

	# 测试从标题界面预览序章与 Esc 跳过
	game.title_screen.replay_intro_requested.emit()
	check(not game.title_screen.visible and intro.is_active(), "title preview hides menu and opens intro")
	intro._begin_finish()
	for _f in range(40):
		intro._process(0.03)
	check(game.title_screen.visible and not intro.is_active(), "title preview restores title screen")

	print("intro_check (27 shots) errors=", errors)
	quit(errors)
