extends SceneTree
## Render a temporary farm and field guide. No save slots are loaded or written.
var game
var gm
var tm
var world
var db
var out := "res://../docs/harvest-preview/"

func _initialize() -> void:
	run.call_deferred()

func snap(label: String) -> void:
	for i in 5:
		await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(out + label + ".png")
	print(label, " ", error_string(result))

func plot(x: int, y: int, cid: String, stage := 4) -> void:
	var split = world._split_tile(x, y)
	var chunk = world._ensure_chunk(split[0], split[1])
	var key := "%d,%d" % [split[2], split[3]]
	if chunk.props.erase(key):
		world._remove_view(Vector2i(x,y), "prop")
	world.set_outdoor_tile_type(x,y,"tilled_wet" if (x+y*17)%5!=1 else "tilled_dry")
	var c: Dictionary = db.get_crop(cid)
	if not world.plant_seed(x,y,c.seed_id):
		push_error("Failed preview at %s %s %s" % [x,y,cid])
		return
	var crop = world.get_crop_at(x,y)
	crop.days_grown = int(c.stage_days[stage])
	crop.mature = stage==4
	world._refresh_view(x,y,"crop")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	root.size = Vector2i(1280, 720)
	gm = root.get_node("GameManager")
	tm = root.get_node("TimeManager")
	db = root.get_node("ItemDB")
	root.get_node("SfxManager").muted = true
	gm.reset_player_state()
	gm.in_game = true
	tm.load_state({"day":34, "time_of_day":0.18,"weather":"sunny"})
	tm.paused = false
	gm.add_item("stone_hoe")
	gm.add_item("watering_can")
	gm.add_item("tomato_seed",4)
	gm.add_item("trellis",17)
	gm.add_item("corn",3)
	gm.add_item("blueberry",8)
	gm.add_item("sunflower",2)
	gm.add_item("summer_melon",3)
	gm.add_gold(400)
	game.title_screen.hide()
	world = game.world
	world.show()
	game.hud.show()
	game.hud._toast_box.hide()
	game.hud._hover_panel.hide()
	game.hud._hover_panel.modulate.a = 0.0
	world.start_world(12345,{"world":{"landscape_version":2}}) # 固定山谷坐标的场景
	game.hud.refresh_all()
	world.player._camera.reset_smoothing()
	world.player._camera.force_update_scroll()
	for i in range(5):
		plot(91+i,92,"corn",4 if i!=1 else 3)
		plot(91+i,93,"tomato",3 if i==3 else 4)
		plot(91+i,94,"chili",3 if i==1 else 4)
	for i in range(4):
		plot(97+i,92,"sunflower")
		plot(97+i,93,"cucumber",3 if i==0 else 4)
		plot(97+i,94,"blueberry")
	for i in range(6):
		plot(90+i,97,"eggplant",3 if i==2 else 4)
		plot(90+i,98,"summer_melon",min(4,i+2))
		plot(90+i,99,"peanut",min(4,i))
		plot(97+i,97,"green_bean",3 if i==2 else 4)
		plot(97+i,98,"wheat",min(4,i+1))
		plot(97+i,99,"lavender",3 if i==3 else 4)
	await snap("summer-field")
	for cid in ["tomato","potato","corn","snow_lotus","spinach","rice"]:
		game.almanac.open_modal(cid)
		await snap(cid)
	game.almanac.open_modal("potato")
	game.almanac.sow_day = 30
	game.almanac._update_plan()
	await snap("late-sowing")
	game.almanac.close_modal()
	game.container_shop_modal.open_shop()
	await snap("stall")
	game.container_shop_modal.close_modal()
	game.hud.hide()
	for pair in [[4,"spring"],[65,"autumn"],[93,"winter"]]:
		tm.load_state({"day":pair[0],"time_of_day":0.20,"weather":"snowy" if pair[0]==93 else "sunny"})
		world.start_world(12345,{"world":{"landscape_version":2}}) # 固定山谷坐标的场景
		world.player._camera.reset_smoothing()
		world.player._camera.force_update_scroll()
		gm.remove_item("trellis", gm.count_item("trellis"))
		gm.add_item("trellis",17)
		var rows: Array = {
			"spring":["cucumber","potato","radish","snow_pea","cauliflower","tulip","wheat","lettuce","strawberry","pea","carrot","lavender"],
			"autumn":["corn","sweet_potato","pumpkin","grape","sorghum","chrysanthemum","tomato","eggplant","wax_gourd","rice","taro","beet"],
			"winter":["snow_pea","broccoli","daikon","barley","winter_cabbage","cranberry","garlic","kale","snow_lotus","scallion","spinach","turnip"]
		}[tm.get_season()]
		for k in 12:
			var y := 92 + k%3 + int(k>=6)*5
			var x := 91 if k%6 < 3 else 97
			for j in range(4):
				plot(x+j,y,rows[k],j+1)
		await snap(pair[1]+"-stages")
	gm.in_game = false
	quit()
