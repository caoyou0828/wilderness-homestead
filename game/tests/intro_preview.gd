extends SceneTree
## Run with Godot --path game --script res://tests/intro_preview.gd --fixed-fps 60
## Captures real in-engine Godot screenshots of the 27-shot prologue player.
var folder := "res://../docs/intro-preview/"

func _initialize() -> void:
	run.call_deferred()

func wait_frames(n: int) -> void:
	for _i in range(n):
		await RenderingServer.frame_post_draw

func shoot(label: String) -> void:
	var err := root.get_texture().get_image().save_png(folder + label + ".png")
	print("preview ", label, " err=", err)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	root.size = Vector2i(1280, 720)
	root.get_node("SfxManager").muted = true

	var intro = game.intro_cards
	game.title_screen.visible = false
	intro.play(Callable(), false)
	intro.set_voice_lang("zh")
	for shot_idx in [5, 17, 20, 24, 26]:
		intro._show_card(shot_idx, false)
		for _t in range(28):
			intro._process(0.04)
		await wait_frames(3)
		shoot("shot_%02d_start" % (shot_idx + 1))
		var steps := int((intro._shot_target_dur * 0.86 - 1.12) / 0.04)
		for _t in range(maxi(10, steps)):
			intro._process(0.04)
		await wait_frames(3)
		shoot("shot_%02d_end" % (shot_idx + 1))

	intro.set_voice_lang("en")
	intro._show_card(20, false)
	for _t in range(150):
		intro._process(0.04)
	await wait_frames(3)
	shoot("shot_21_en")

	intro.set_voice_lang("zh")
	quit(0)
