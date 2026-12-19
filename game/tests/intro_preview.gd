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
	for shot_idx in [5, 17, 19, 20, 24, 25]:
		intro._show_card(shot_idx, false)
		for _t in range(40):
			intro._process(0.04)
		await wait_frames(3)
		shoot("shot_%02d_ingame" % (shot_idx + 1))

	quit(0)
