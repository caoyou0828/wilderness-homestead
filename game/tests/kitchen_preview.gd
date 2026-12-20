extends SceneTree
## Render staged examples in an isolated, in-memory world. No slot writes.
var game
var world
var gm
var tm
var db
var kitchen
var folder := "res://../docs/kitchen-preview/"

func _initialize() -> void:
	run.call_deferred()

func snap(label: String) -> void:
	for i in 6:
		await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(folder+label+".png")
	print(label," ",error_string(result))

func clean(x: int, y: int) -> void:
	var pos = world._split_tile(x,y)
	var chunk = world._ensure_chunk(pos[0],pos[1])
	if chunk.props.erase("%d,%d" % [pos[2],pos[3]]):
		world._remove_view(Vector2i(x,y),"prop")
	world.set_outdoor_tile_type(x,y,"grass")

func slot(id: String, grade := 0) -> Dictionary:
	return {"id":id,"count":1,"quality":grade}

func activate(id: String, stuff: Array) -> void:
	while stuff.size()<4:
		stuff.append(null)
	game.container_shop_modal.open_cookpot({"id":id,"slots":stuff})

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	root.size=Vector2i(1280,720)
	gm=root.get_node("GameManager")
	tm=root.get_node("TimeManager")
	db=root.get_node("ItemDB")
	kitchen=load("res://autoload/kitchen_rules.gd")
	root.get_node("SfxManager").muted=true
	gm.reset_player_state()
	gm.in_game=true
	tm.load_state({"day":65,"time_of_day":0.19})
	tm.paused=false
	game.title_screen.hide()
	world=game.world
	world.show()
	game.hud.show()
	game.hud._toast_box.hide()
	game.hud._hover_panel.modulate.a=0.0
	world.start_world(12345,{"world":{"landscape_version":2}}) # 固定山谷坐标的场景
	game.hud.refresh_all()
	world.player._camera.reset_smoothing()
	world.player._camera.force_update_scroll()
	for id in ["sickle","stone_hoe","watering_can","compost","bone_meal","manure"]:
		gm.add_item(id,1 if db.get_item(id).category=="tool" else 4)
	for q in [3,2,1,0]:
		gm.add_item("tomato",3,{"quality":q})
	for id in ["potato","noodles","flour","raw_meat","onion","scallion","cucumber","peanut","fiber","wheat","dough","spinach","cooking_oil","rice"]:
		gm.add_item(id,3)
	for t in 3:
		var fertility: int=[14,50,88][t]
		for dx in 3:
			for dy in 4:
				var x:=91+t*4+dx
				var y:=96+dy
				clean(x,y)
				world.till_tile(x,y,true)
				world.set_fertility(x,y,fertility)
				if dy in [1,3]:
					world.water_tile(x,y,true)
				if dy>=2:
					var cid: String = "potato" if dy==2 else "wheat"
					world.plant_seed(x,y,db.get_crop(cid).seed_id)
					var c = world.get_crop_at(x,y)
					for i in 6:
						kitchen_grow(db.get_crop(cid),c,fertility)
					world._refresh_view(x,y,"crop")
	var ids:=["compost_bin","grain_mill","kneading_board","pickle_crock","fryer","bakery","cookpot"]
	for i in ids.size():
		var x: int=[91,93,95,97,99,101,103][i]
		var y:=94 if i<5 else 95
		clean(x,y)
		if not world.place_structure(x,y,ids[i]):
			push_error(ids[i])
			continue
		var data = world.get_structure_info_at(x,y).data
		if i in [1,4]:
			data["job"]={"output":"flour" if i==1 else "fries","count":1,"minutes":60,"finish":0}
		elif i in [0,3]:
			var batch: Dictionary = db.preparations[ids[i]][0]
			data["job"]={"output":batch.output,"count":batch.count,"minutes":batch.minutes,
				"finish":tm.game_minutes()+batch.minutes/2.0,"ingredients":batch.ingredients}
	await snap("farm")
	gm.set_selected_slot(3)
	var motion := InputEventMouseMotion.new()
	motion.position = world.get_canvas_transform()*world.tile_to_world_center(Vector2i(96,98))
	motion.global_position = motion.position
	root.push_input(motion,true)
	game.hud._hover_panel.modulate.a = 1.0
	await snap("fertilizer")
	game.hud._hover_panel.modulate.a = 0.0
	gm.set_selected_slot(0)
	activate("cookpot",[slot("tomato",2)])
	await snap("matching")
	activate("cookpot",[slot("tomato",2),slot("noodles"),slot("scallion")])
	await snap("dinner")
	game.container_shop_modal.inspect_recipe()
	await snap("cookbook")
	game.cookbook._activate("link/noodles")
	await snap("noodles")
	game.cookbook._activate("link/dough")
	game.cookbook._activate("link/flour")
	await snap("sources")
	game.cookbook._activate("tab/classic")
	await snap("classic")
	game.cookbook.close_modal()
	activate("compost_bin",[slot("fiber"),slot("potato")])
	await snap("compost")
	activate("grain_mill",[])
	await snap("mill")
	gm.purchased_upgrades.append("backpack_1")
	gm.purchased_upgrades.append("backpack_2")
	gm.ensure_inventory_size()
	for id in ["meatballs","hunter_feast","slime_gel","salt","pepper_fish","tomato_noodles","gold_hoe","copper_watering_can","radish","wild_flower","apple","pickled_beet","mushroom","corn","grape","blueberry"]:
		if db.items.has(id):
			gm.add_item(id,1)
	var bin = world.get_structure_info_at(91,94).data
	game.container_shop_modal.open_cookpot(bin)
	await snap("progress")
	game.container_shop_modal.close_modal()
	game.almanac.open_modal("tomato","autumn",80)
	await snap("forecast")
	game.almanac.open_modal("grape","autumn",20)
	await snap("dormancy")
	game.almanac.close_modal()
	gm.in_game=false
	quit()

func kitchen_grow(definition: Dictionary, crop: Dictionary, level: int) -> void:
	var logic=load("res://autoload/soil_rules.gd")
	logic.grow(definition,crop,level)
