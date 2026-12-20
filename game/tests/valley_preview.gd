extends SceneTree
## Run with Godot --path game --script res://tests/valley_preview.gd --fixed-fps 60
## Runs in memory only. Never call the new-game/save entry points from preview code.
var game
var world
var gm
var tm
var player
var folder := "res://../docs/valley-preview/"

func _initialize() -> void:
	run.call_deferred()

func wait_frames(n: int) -> void:
	for frame in n:
		await RenderingServer.frame_post_draw

func shoot(label: String) -> void:
	var err := root.get_texture().get_image().save_png(folder + label + ".png")
	print("preview ", label, " ", err)

func set_time(day: int, time: float, weather: String) -> void:
	tm.load_state({"day": day, "time_of_day": time, "weather": weather})
	game.hud.refresh_all()

func go_to(tile: Vector2i) -> void:
	player.global_position = world.tile_to_world_center(tile)
	player._camera.reset_smoothing()
	player._camera.force_update_scroll()

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	root.size = Vector2i(1280,720)
	gm = root.get_node("GameManager")
	tm = root.get_node("TimeManager")
	gm.reset_player_state()
	gm.give_starter_items()
	tm.reset_for_new_game()
	game.title_screen.hide()
	world = game.world
	world.show()
	game.hud.show()
	game.hud._toast_box.hide()
	game.hud._hover_panel.hide()
	game.hud._hover_panel.modulate.a = 0.0
	gm.in_game = true
	tm.paused = false
	world.start_world(12345,{"world":{"landscape_version":2}}) # 固定山谷坐标的场景
	player = gm.player_node
	root.get_node('SfxManager').muted = true
	game.hud.refresh_all()
	go_to(Vector2i(96,96))
	if "--reel" in OS.get_cmdline_user_args():
		game.hud.hide()
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/valley_frames"))
		await wait_frames(4)
		for n in 360:
			match n:
				0: set_time(1,0.055,"sunny")
				72:
					go_to(Vector2i(88,94))
					set_time(33,0.29,"rainy")
				144:
					go_to(Vector2i(96,96))
					set_time(92,0.20,"snowy")
					Input.action_press("move_right")
				192: Input.action_release("move_right")
				216:
					go_to(Vector2i(96,96))
					world.place_structure(93,93,"farmhouse")
					world.place_structure(98,96,"campfire")
					set_time(61,0.5,"sunny")
			if n>=216:
				tm.time_of_day = 0.50 + 0.31*smoothstep(216,330,n)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/valley_frames/%04d.png" % n)
		game.queue_free()
		await process_frame
		quit()
		return
	await wait_frames(36)
	shoot("spring")
	set_time(32,0.25,"sunny")
	await wait_frames(9)
	shoot("summer")
	set_time(62,0.58,"sunny")
	await wait_frames(10)
	shoot("autumn")
	set_time(93,0.29,"snowy")
	await wait_frames(9)
	shoot("winter")
	set_time(1,0.3,"rainy")
	await wait_frames(12)
	shoot("rain")
	go_to(Vector2i(88,94))
	set_time(1,0.22,"sunny")
	await wait_frames(30)
	shoot("bridge")
	game.inv_modal.open_modal()
	await wait_frames(6)
	shoot("wardrobe")
	game.inv_modal.close_modal()
	go_to(Vector2i(96,96))
	print("house ",world.place_structure(93,93,"farmhouse")," fire ",world.place_structure(98,96,"campfire"))
	set_time(32,0.645,"sunny")
	await wait_frames(25)
	shoot("evening")
	set_time(32,0.81,"sunny")
	await wait_frames(20)
	shoot("night")
	set_time(91,0.77,"snowy")
	await wait_frames(12)
	shoot("snow_night")
	world._set_interior_mode(true,true)
	player._camera.reset_smoothing()
	await wait_frames(10)
	shoot("inside")
	game.queue_free()
	await process_frame
	quit()
