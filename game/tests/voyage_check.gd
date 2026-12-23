extends "res://tests/harvest_ui_check.gd"
## 全程使用内存存档，不覆盖用户槽位。带 -- --voyage-shots 可在有渲染器时输出预览。
var journal
var voyage
var db
var schema
var harbor := Vector2i(199,360)

func shot(label: String) -> void:
	if "--voyage-shots" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		check(image.save_png("res://.godot/sea-"+label+".png")==OK,"save preview "+label)

func hit(view, target: String) -> void:
	check(view._regions.has(target),"visible action "+target)
	if view._regions.has(target):
		click(view.get_global_transform() * (view._origin()+view._regions[target].get_center()))
	await settle()

func payload() -> Dictionary:
	return {"meta":{"seed":12345,"day":tm.day,"gold":gm.gold},"time":tm.serialize(),
		"player":gm.serialize_player(),"world":world.serialize_world_deltas()}

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	root.size = Vector2i(1280,720)
	root.get_node("SfxManager").muted = true
	gm = root.get_node("GameManager")
	db = root.get_node("ItemDB")
	schema = load("res://systems/storage/save_schema.gd")
	tm = root.get_node("TimeManager")
	gm.reset_player_state()
	gm.in_game = true
	tm.load_state({"day":5,"weather":"sunny","time_of_day":0.22})
	tm.paused = false
	game.title_screen.hide()
	game.hud.show()
	world = game.world
	world.show()
	world.start_world(12345)
	journal = game.journal
	voyage = world.voyage
	await settle()
	check(voyage.entries.has("shore") and not voyage.at_port(),"beach start with shore entry")
	var old := payload()
	old.world.erase("voyage")
	check(schema.accepts(old),"no voyage field on legacy save")
	for index in 3:
		var plan = load("res://scripts/sea_chart.gd").new(index)
		for cargo in [false,true]:
			plan.reset()
			var route = plan.solution(cargo)
			check(not route.is_empty() and route.size()<=plan.budget,"solvable route %d"%index)
			check(not plan.move(-1) and not plan.move(plan.finish),"invalid water step")
			for dest in route:
				check(plan.move(dest),"step along solution")
			check(plan.arrived() and (not cargo or plan.marks & 4),"reaches lighthouse")
			check(not cargo or plan.perfect(),"shortest salvage earns stamp")
			plan.undo()
			check(not plan.arrived() and not plan.perfect(),"undo before committing")
		plan.reset()
		var with_box = plan.solution(true)
		plan.move(with_box.front())
		plan.move(plan.origin)
		for dest in with_box:
			check(plan.move(dest),"spare steps can be used")
		check(plan.arrived() and not plan.perfect() and plan.steps.size()==plan.budget,"detour still earns cargo, no stamp")
	gm.add_item("radish",1,{"quality":3})
	gm.add_item("radish",1)
	gm.add_item("surf_clam",2)
	gm.add_item("cloud_tea",1)
	key(KEY_N)
	await settle()
	check(journal.visible and gm.ui_modal_open and journal._preview.grade==0,"N opens, preview cheapest")
	check(not voyage.send(0,1,"radish",0),"cannot gift from beach")
	check(not journal._regions.has("send"),"remote gift disabled")
	await hit(journal,"tab/notes")
	var frozen: float = tm.time_of_day
	check(voyage.pages.size()==16 and voyage.pages.all(func(k): return voyage.CLUES.has(k)),"clue for each entry")
	await hit(journal,"entry/bottle")
	check(journal._entry=="bottle" and not voyage.entries.has("bottle") and tm.time_of_day==frozen,"view clue without advancing time or unlocking")
	await shot("notes")
	await hit(journal,"entry/shore")
	check(journal._entry=="shore","read unlocked entry")
	key(KEY_ESCAPE)
	await settle()
	check(not journal.visible and not gm.ui_modal_open,"dismiss notes")
	world.player.global_position = world.tile_to_world_center(harbor)
	world.player._camera.reset_smoothing()
	world.player._camera.force_update_scroll()
	await settle()
	check(voyage.at_port(),"on pier")
	var unposted: Dictionary = voyage.snapshot()
	var unposted_bag: Array = gm.inventory.duplicate(true)
	for kind in [0,2]:
		var slot: int = voyage.offers(kind).front()
		var stack: Dictionary = gm.inventory[slot]
		var before: int = gm.count_item(stack.id)
		var id: String = stack.id
		check(voyage.send(kind,slot,id,stack.get("quality",0)) and gm.count_item(id)==before-1,"one gift for option %d"%kind)
		check(voyage.manifest(0,true).get("compost" if kind==0 else "salt",0)==2,"cargo reflects gift")
		gm.inventory.assign(unposted_bag.duplicate(true))
		voyage.reset(unposted)
	game.container_shop_modal.open_shop()
	await settle()
	var found := false
	for node in game.container_shop_modal.find_children("*","Button",true,false):
		if node.is_visible_in_tree() and node.text.begins_with("雾海回信"):
			click(node.get_global_rect().get_center())
			found = true
			break
	await settle()
	check(found and journal.visible and not game.container_shop_modal.visible,"shop to journal")
	await hit(journal,"cycle")
	check(journal._preview.grade==3,"specific quality can be selected")
	await hit(journal,"gift/2")
	check(journal._preview.id=="cloud_tea","expedition offer")
	await hit(journal,"gift/1")
	await shot("mail")
	check(not voyage.send(1,journal._preview.slot,"striped_tuna",0),"no stale stack deduction")
	await hit(journal,"send")
	check(voyage.gift==1 and gm.count_item("surf_clam")==1 and gm.count_item("radish")==2,"one item posted")
	check(not voyage.send(1,2,"surf_clam",0),"no double gift")
	check(not voyage.repair(),"cannot repair before reply")
	var waiting: Dictionary = voyage.snapshot()
	tm.day += 3
	voyage.reset(waiting)
	check(voyage.entries.get("reply")==int(waiting.entries.sent)+1,"late return retains delivery day")
	tm.day -= 3
	voyage.reset(waiting)
	tm.day += 1
	tm.time_of_day = 139.0/1440.0
	voyage.sync_mail()
	check(not voyage.entries.has("reply"),"not delivered at 08:19")
	tm.time_of_day = 140.0/1440.0
	voyage.sync_mail()
	check(voyage.entries.has("reply"),"08:20 delivery")
	gm.add_item("wood",8)
	gm.add_item("rope",2)
	check(not voyage.repair() and gm.count_item("wood")==8,"all or nothing repairs")
	gm.add_item("stone",4)
	journal.queue_redraw()
	await settle()
	await shot("letter")
	await hit(journal,"repair")
	check(gm.count_item("wood")==0 and gm.count_item("rope")==0 and gm.count_item("stone")==0 and not voyage.repair(),"charged exactly once")
	var plan = voyage.get_chart()
	await hit(journal,"hint")
	check(journal._hint>=0,"next move")
	await hit(journal,"move/%d"%journal._hint)
	key(KEY_BACKSPACE)
	check(plan.steps.is_empty(),"undo input")
	key(KEY_D)
	check(plan.steps.size()==1,"keyboard sailing")
	await hit(journal,"restart")
	var route = plan.solution(true)
	for i in mini(5,route.size()):
		await hit(journal,"move/%d"%route[i])
	await shot("chart")
	var data: Dictionary = JSON.parse_string(JSON.stringify(payload()))
	check(schema.accepts(data),"world JSON round trip")
	var bad := data.duplicate(true)
	bad.world.voyage.steps[0] = 999
	check(not schema.accepts(bad),"reject illegal route")
	bad = data.duplicate(true)
	bad.world.voyage.gift = 3
	check(not schema.accepts(bad),"reject illegal gift")
	bad = data.duplicate(true)
	bad.world.voyage.seals = 4
	check(not schema.accepts(bad),"reject seal on unvisited route")
	key(KEY_N)
	gm.load_player_dict(data.player)
	world.start_world(12345,data)
	await settle()
	check(voyage.get_chart().steps==plan.steps,"restore partial path after switching world")
	key(KEY_N)
	await settle()
	await hit(journal,"tab/chart")
	plan = voyage.get_chart()
	for dest in plan.solution(true):
		check(plan.move(dest),"continue saved route")
	journal.queue_redraw()
	await settle()
	await shot("finish")
	world.player.global_position = world.tile_to_world_center(world.generator.spawn_tile)
	check(voyage.sail().is_empty(),"must depart at port")
	world.player.global_position = world.tile_to_world_center(harbor)
	await hit(journal,"sail")
	check(voyage.trips==1 and gm.count_item("tide_lamp")==1 and gm.count_item("fish_bait")==2,"lamp and selected cargo")
	check(voyage.seals==1 and not voyage.golden_sail(),"first voyage stamp")
	check(voyage.sail().is_empty() and not voyage.can_plan(),"no second claim")
	await shot("replay")
	await hit(journal,"skip")
	await shot("home")
	key(KEY_N)
	await settle()
	check(schema.accepts(payload()),"completed save")
	check(game.hud._journal_link.text.contains("已返港"),"return updates guidance")
	await shot("dock")
	var lamp := Vector2i(-1,-1)
	for dx in range(-13,-6):
		var pos: Vector2i = world.generator.spawn_tile+Vector2i(dx,0)
		if world.place_structure(pos.x,pos.y,"tide_lamp"):
			lamp = pos
			break
	check(lamp.x>=0,"lamp can be placed")
	if lamp.x>=0:
		var at: Vector2 = world.tile_to_world_center(lamp)
		check(world.is_near_light_source(at) and not world.is_near_heat_source(at),"night protection without heat")
		check(world.dismantle_structure(lamp.x,lamp.y) and not world.is_near_light_source(at),"recover lamp")
	tm.day += 1
	check(voyage.get_chart().index==1 and voyage.can_plan(),"rotate route next day")
	plan = voyage.get_chart()
	plan.move(plan.solution().front())
	tm.day += 1
	check(not voyage.snapshot().has("steps") and voyage.sail().is_empty() and voyage.get_chart().steps.is_empty(),"new day clears unconfirmed route")
	await return_trips()
	await dishes()
	game._close_all_modals()
	world.start_world(54321,{"world":{"landscape_version":2}})
	await settle()
	key(KEY_N)
	await settle()
	check(voyage.entries.is_empty() and not voyage.can_plan() and journal._page=="notes","valley stays independent")
	check(voyage.pages.size()==10 and not journal._regions.has("entry/sent") and not voyage.golden_sail(),"legacy pages filter out island goals")
	await hit(journal,"entry/harvest")
	await shot("valley")
	game._close_all_modals()
	gm.in_game = false
	game.queue_free()
	await process_frame
	print("Voyage checks finished. Failures: ",failures)
	quit(failures)

func return_trips() -> void:
	var plan = voyage.get_chart()
	var bait: int = gm.count_item("fish_bait")
	for dest in plan.solution(true):
		plan.move(dest)
	check(not voyage.sail().is_empty() and voyage.trips==2,"second trip")
	check(voyage.seals==3 and gm.count_item("fish_bait")==bait+6,"merge identical reward and cargo")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(payload()))
	check(schema.accepts(saved),"two stamps saved")
	world.start_world(12345,saved)
	await settle()
	check(voyage.seals==3 and not voyage.can_plan() and voyage.sail().is_empty(),"reloading keeps stamps and daily lock")
	world.player.global_position = world.tile_to_world_center(harbor)
	world.player._camera.reset_smoothing()
	world.player._camera.force_update_scroll()
	tm.day += 1
	key(KEY_N)
	await settle()
	await shot("next")
	await hit(journal,"tab/chart/start")
	plan = voyage.get_chart()
	for dest in plan.solution(true):
		plan.move(dest)
	journal.queue_redraw()
	await settle()
	await hit(journal,"sail")
	check(journal._replay!=null and voyage.golden_sail() and voyage.trips==3,"complete all three stamps")
	check(world.harbor.model_claimed and gm.count_item("golden_model")==1,"golden ship model awarded once")
	await hit(journal,"skip")
	await shot("gold")
	key(KEY_ESCAPE)
	await settle()
	await shot("gold-dock")
	var sail: Vector2 = world.atmosphere.skiff.global_position + Vector2(0,-19)
	var cursor: Vector2 = world.get_canvas_transform() * sail
	check(voyage.on_skiff(sail) and not voyage.on_skiff(sail+Vector2(42,0)),"only the hull and sails are clickable")
	var spot: Vector2i = world.world_to_tile(sail)
	world.fishery.pots[spot] = {}
	check(not voyage.on_skiff(sail),"pot has priority over skiff")
	check(not world.harbor.can_greet(sail,true),"targeted pot keeps priority over nearby captain")
	world.fishery.pots.erase(spot)
	click(cursor,MOUSE_BUTTON_RIGHT)
	await settle()
	check(journal.visible and journal._page=="mail","right click after landing shows receipt")
	game._close_all_modals()
	var gold_save: Dictionary = JSON.parse_string(JSON.stringify(payload()))
	check(schema.accepts(gold_save),"gold sail save valid")
	voyage.reset(gold_save.world.voyage)
	check(voyage.golden_sail(),"golden sail restored")
	tm.day += 1
	# 鼠标事件与玩家瞄准共用屏幕坐标。靠岸时船和老潮都在交互距离内。
	var pointer:=InputEventMouseMotion.new()
	pointer.position=world.get_canvas_transform()*sail
	pointer.global_position=pointer.position
	root.push_input(pointer,true)
	check(world.harbor.nearby() and world.player.mouse_in_world().is_equal_approx(sail),"aim at skiff next to docked captain")
	key(KEY_E)
	await settle()
	check(journal.visible and journal._page=="chart","E on the skiff goes directly to chart")
	plan = voyage.get_chart()
	for dest in plan.solution():
		plan.move(dest)
	check(plan.index==0 and (plan.marks & plan.CARGO)==0,"skip optional cargo on normal route")
	var spare: Array = gm.inventory.duplicate(true)
	for i in gm.inventory.size():
		gm.inventory[i] = gm.make_item_instance("stone",1)
	journal.queue_redraw()
	await settle()
	await hit(journal,"sail")
	check(journal._prize.contains("脚边") and voyage.trips==4 and not voyage.last_bonus,"full bag overflow disclosed")
	key(KEY_N)
	check(not journal.visible and voyage.sail().is_empty(),"early close during replay is safe")
	var lamp_count := 0
	for node in world.ysort_root.get_children():
		if node.get("item_id")=="tide_lamp" and not node.is_queued_for_deletion() and node.global_position.distance_to(world.player.global_position)<10:
			lamp_count += node.count
	check(lamp_count==1 and gm.count_item("tide_lamp")==0,"only one overflow lamp at feet")
	gm.inventory.assign(spare)
	await settle()

func dishes() -> void:
	check(db.fish_dishes.size()==31,"all 31 catches have a dish")
	check(db.fire_recipes.size()==35,"complete campfire cookbook")
	for id in db.fish_dishes:
		var dish: Dictionary = db.fish_dishes[id]
		check(voyage.matches(1,id) and id in dish.ingredients and db.get_item(dish.output).has("hunger"),"edible recipe for "+id)
	check(voyage.matches(0,"radish") and not voyage.matches(0,"wood") and voyage.matches(2,"echo_shard"),"valid gifts")
	var dishes_added := 0
	for entry in db.shop_items:
		if entry.get("type")=="item":
			check(db.get_sell_price(entry.item_id)*entry.get("count",1)<=entry.price,"no resale profit "+entry.id)
	for recipe in db.recipes:
		var item = db.get_item(recipe.output)
		if not item.has("sea_dish"):
			continue
		dishes_added += 1
		for ingredient in recipe.ingredients:
			gm.add_item(ingredient,recipe.ingredients[ingredient])
		check(gm.craft_recipe(recipe,{"campfire":true}),"cook "+recipe.output)
		check(gm.count_item(recipe.output)>0,"dish created "+recipe.output)
		if recipe.output in ["moon_roll","pond_pot"]:
			for i in gm.inventory.size():
				if gm.inventory[i]!=null and gm.inventory[i].id==recipe.output:
					check(world.player.supplies.consume_food_at_slot(i),"eat "+recipe.output)
					break
	check(dishes_added==12,"12 new dishes")
	check(gm.active_buffs.has("angler") and gm.get_equip_totals().glow_radius>=4.5,"meal effects")
	key(KEY_L)
	await settle()
	var guide = game.nature_guide
	await hit(guide,"fish/moon_squid")
	await shot("fish")
	await hit(guide,"dish")
	var book = game.cookbook
	check(book.visible and book.station=="campfire" and book.rows[book.index].output=="moon_roll","fish to meal")
	await shot("cookbook")
	await hit(book,"fire")
	var results: Array = game.inv_modal.catalog._results
	check(game.inv_modal.visible and results.size()==1 and results[0].output=="moon_roll","dish to exact workshop recipe")
	for entry in db.fire_recipes:
		game.inv_modal.catalog.find_output(entry.output)
		results = game.inv_modal.catalog._results
		check(results.size()==1 and results[0].output==entry.output,"craft link "+entry.output)
	game._close_all_modals()
	var p = world.player
	var fish = p.fishing
	gm.inventory[0] = gm.make_item_instance("fishing_rod",1)
	gm.set_selected_slot(0)
	var water := Vector2i(-1,-1)
	for dy in range(-2,4):
		for dx in range(-3,4):
			var tile := harbor + Vector2i(dx,dy)
			if fish.cast_error(world,p.global_position,tile).is_empty():
				water = tile
				break
		if water.x>=0:
			break
	check(water.x>=0,"can cast off the pier")
	fish._rng.seed = 3752
	fish.press(world,p,water)
	var wait: float = fish._biting_after
	var window: float = fish._bite_window
	check(fish.state=="cast" and gm.active_buffs.has("angler"),"cast with meal")
	fish.cancel()
	gm.loadout.tick(600)
	check(not gm.active_buffs.has("angler") and gm.get_equip_totals().glow_radius<4.5,"meal effects expire")
	fish._rng.seed = 3752
	fish.press(world,p,water)
	check(is_equal_approx(wait,fish._biting_after*0.7) and is_equal_approx(window,fish._bite_window+0.8),"meal affects real rod timing")
	fish.cancel()
