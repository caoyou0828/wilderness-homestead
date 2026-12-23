extends SceneTree
## Run with --headless --path game --script res://tests/valley_check.gd. No slot is written.
var errors := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		errors += 1
		push_error(what)

func _initialize() -> void:
	run.call_deferred()

func check_regions(gen) -> void:
	var zones: PackedByteArray = gen.zones.duplicate()
	var size: int = gen.size
	var smallest := zones.size()
	var kinds := {}
	var steps := PackedInt32Array([1,-1,size,-size])
	for start in zones.size():
		var zone := zones[start]
		if zone < 2:
			continue
		kinds[zone] = true
		var stack := [start]
		zones[start] = 0
		var area := 0
		while not stack.is_empty():
			var i: int = stack.pop_back()
			area += 1
			for step in steps:
				if zones[i+step] == zone:
					zones[i+step] = 0
					stack.append(i+step)
		smallest = mini(smallest,area)
	print("Seed ",gen.seed_value," smallest biome: ",smallest)
	check(smallest >= gen.MIN_REGION and kinds.size()==3,"minimum biome area and diversity")

func check_river(world) -> void:
	# 家园桥下的水道跨过 y=352 的区块边界，前后两块应读到相同的采样值。
	var north = world._active_terrains["11,21"]
	var south = world._active_terrains["11,22"]
	var upper: Image = north._channel_mask()
	var lower: Image = south._channel_mask()
	var margin: int = north.MARGIN
	for y in range(2 * margin):
		for x in upper.get_width():
			check(upper.get_pixel(x,y+north.CHUNK_SIZE)==lower.get_pixel(x,y),"continuous water across chunks")
	var bridge: Vector2i = Vector2i(183,350) - north.chunk_coord*north.CHUNK_SIZE + Vector2i.ONE*margin
	var span := upper.get_pixelv(bridge)
	check(span.r==1 and span.b==0 and upper.get_pixelv(bridge+Vector2i.LEFT).r==0,"river under span, dry bridgehead")
	var downstream := lower.get_pixel(bridge.x,2+margin)
	check(downstream.r==1 and downstream.b==1,"open water below waterfall")

func check_bank_movement(world) -> void:
	var hero = world.player
	var bridge_start: Vector2 = world.tile_to_world_center(Vector2i(181,350))
	hero.global_position = bridge_start
	hero.movement.apply_slide_step(Vector2(160,0),world)
	check(hero.global_position.distance_to(bridge_start+Vector2(160,0))<.1,"walk across bridge span")
	var pier_start: Vector2 = world.tile_to_world_center(Vector2i(198,357)) + Vector2(16,0)
	hero.global_position = pier_start
	for i in 128:
		hero.movement.apply_slide_step(Vector2.DOWN,world)
	check(hero.global_position.distance_to(pier_start+Vector2(0,128))<.1,"walk onto pier at slow speed")
	for i in 128:
		hero.movement.apply_slide_step(Vector2.UP,world)
	check(hero.global_position.distance_to(pier_start)<.1,"walk off pier at slow speed")
	check(not world.is_circle_walkable(world.tile_to_world_center(Vector2i(184,353)),8.5),"waterfall stays solid")

	# 在四个区块交界构造斜河。先查询再改水道，保证不依赖地表重绘。
	var origin := Vector2i(192,336)
	var base := Vector2(origin)*32
	world.is_circle_walkable(base,8.5)
	for y in range(-6,7):
		for x in range(-6,7):
			var tile := origin+Vector2i(x,y)
			var sp = world.split_tile(tile.x,tile.y)
			world._ensure_chunk(sp[0],sp[1]).props.erase("%d,%d" % [sp[2],sp[3]])
			world.set_outdoor_tile_type(tile.x,tile.y,"water" if x-y in [0,1,2] else "grass")
	var corner := base+Vector2(2,30)
	check(world.is_tile_blocked(origin.x,origin.y,true) and world.is_circle_walkable(corner,8.5),"stand on dry corner of water tile, no building")
	check(not world.is_circle_walkable(base+Vector2(-2,2),8.5),"water extending into land tile blocks feet")
	check(world.safe_standing_position(corner)==corner,"load on curved bank")
	for stride in [1,3,6]:
		hero.global_position = base-Vector2(48,24)
		for i in range(0,240,stride):
			hero.movement.apply_slide_step(Vector2(stride,0),world)
			check(world.is_circle_walkable(hero.global_position,8.5),"slide stays on bank")
		check(hero.global_position.y>base.y+75 and hero.global_position.x>base.x+55,"follow slope across chunk edge at stride %d"%stride)
	hero.global_position = corner
	hero.movement.apply_slide_step(Vector2(110,-110),world)
	check(hero.global_position.x-hero.global_position.y<base.x-base.y-12,"long dash cannot cross river")
	hero.global_position = corner
	hero.movement.knockback_velocity = Vector2(420,-420)
	hero.movement.handle_movement(.25)
	check(hero.global_position.x-hero.global_position.y<base.x-base.y-12,"knockback cannot cross river")
	hero.movement.reset()

func check_island(world, gm, tm) -> void:
	var gen = world.generator
	var ship = world.atmosphere.ship
	var p = world.player
	var db = root.get_node("ItemDB")
	var offer: Dictionary = db.shop_items.filter(func(row): return row.id == "ship_salt")[0]
	check(gen.size == 384 and gen.chunk_count == 24, "larger island")
	check(world.get_structure_info_at(198,355).data.id == "shop_stall", "harbor stall")
	check(world.get_tile_type(110,132) == "water" and world.get_tile_type(192,192) == "mountain" and world.get_tile_type(146,277)!="mountain", "lake and mountain")
	check(world.is_tile_blocked(192,192) and not world.can_place_structure(192,192,"wood_floor"), "mountain protected")
	for y in range(358,362):
		check(world.get_tile_type(198,y) == "pier" and not world.is_tile_blocked(198,y), "pier usable")
		check(not world.can_place_structure(198,y,"wood_floor"), "pier protected")
	check(gen.in_fog(ship.position_at(64)) and gen.in_fog(ship.position_at(200)), "ship crosses fog")
	check(not gen.in_fog(ship.position_at(110)) and ship.position_at(110)==ship.position_at(148), "ship docked")
	for minute in range(64,201):
		var tile = world.world_to_tile(ship.position_at(minute))
		check(world.get_tile_type(tile.x,tile.y)=="water","clear shipping lane")
	check(not gm.economy.buy(offer,1), "cargo unavailable before docking")
	tm.time_of_day = 140.0/1440.0
	check(gm.economy.buy(offer,5) and gm.count_item("salt")==5, "one daily shipment")
	var save = JSON.parse_string(JSON.stringify({"world":world.serialize_world_deltas(),"player":gm.serialize_player()}))
	gm.load_player_dict(save.player)
	world.start_world(12345,save)
	check(not gm.economy.buy(offer,1), "load does not duplicate cargo")
	gm.economy.settle_shipping()
	tm.load_state({"day":2,"time_of_day":0.04})
	check(not gm.economy.buy(offer,1),"next day awaits new ship")
	tm.time_of_day = 0.2
	check(gm.economy.buy(offer,1) and gm.count_item("salt")==10, "daily restock")
	p = world.player
	p.global_position = world.tile_to_world_center(Vector2i(192,359))
	p.movement.apply_slide_step(Vector2(0,320),world)
	check(p.global_position.y < 360*32,"shore blocks walking")
	world.ranch.flying = true
	p.movement.apply_slide_step(Vector2(0,320),world)
	check(p.global_position.y > 363*32 and not world.generator.in_fog(p.global_position),"fog stops flight")
	world.ranch.flying = false
	var corner := Vector2(192,352)*32
	var chunk = world._ensure_chunk(12,22)
	for key in ["0,0","1,0","0,1"]:
		chunk.props[key] = gen.make_prop_dict("tree")
	for axis in [Vector2.RIGHT,Vector2.DOWN]:
		var start: Vector2 = corner + Vector2(32,32) - axis*32
		p.global_position = start
		p.movement.apply_slide_step(axis*58,world)
		check((p.global_position-start).dot(axis)>55,"pass between adjacent trunks")
	check(not world.is_circle_walkable(corner+Vector2(16,16),8.5),"solid trunk")
	chunk.props["0,0"] = gen.make_prop_dict("rock")
	check(not world.is_circle_walkable(corner+Vector2(16,16),8.5) and world.is_circle_walkable(corner+Vector2(-4,16),8.5),"rock footprint")
	var base := Vector2(198,355)*32
	check(world.is_circle_walkable(base+Vector2(-5,32),8.5) and not world.is_circle_walkable(base+Vector2(32,32),8.5),"shop footprint")
	check(world.is_tile_blocked(198,355,true) and world.is_tile_blocked(192,352,true),"placement stays tile-based")

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	var gm = root.get_node("GameManager")
	var tm = root.get_node("TimeManager")
	var world = game.world
	root.get_node("SfxManager").muted = true
	gm.reset_player_state()
	gm.in_game = true
	tm.reset_for_new_game()
	tm.paused = false
	world.show()
	world.start_world(12345,{})
	check_river(world)
	check_island(world, gm, tm)
	check_bank_movement(world)
	gm.reset_player_state()
	tm.reset_for_new_game()
	world.start_world(12345,{})
	var p = world.player
	check(world.world_to_tile(p.global_position)==world.generator.spawn_tile and world.get_tile_type(192,358)=="sand","beach start")
	check(p.global_position==p.respawn_position and world.is_circle_walkable(p.global_position,8.5),"clear spawn and respawn")
	check(world.get_tile_type(184,350)=="bridge" and not world.is_tile_blocked(184,350), "bridge")
	check(world.get_tile_type(184,353)=="waterfall" and world.is_tile_blocked(184,353), "waterfall")
	check(not world.can_place_structure(184,353,"wood_floor"), "waterfall construction")
	var gen = world.generator.get_script()
	for seed_val in [1,12435,999999]:
		var a = gen.new(seed_val)
		var b = gen.new(seed_val)
		check_regions(a)
		for cy in range(a.chunk_count):
			for cx in range(a.chunk_count):
				var data = a.generate_chunk(cx,cy)
				check(data.tiles==b.generate_chunk(cx,cy).tiles,"seed reproducibility")
				for index in data.props:
					var xy = index.split(",")
					var t = data.tiles[int(xy[1])*16+int(xy[0])]
					check(t not in ["water","waterfall","bridge","cliff","mountain","pier"],"blocked resource")
	p.global_position = world.tile_to_world_center(Vector2i(190,354))
	gm.inventory[0] = gm.make_item_instance("stone_axe",1)
	var target = world.tile_to_world_center(Vector2i(189,354))
	p._perform_primary_action(target)
	check(world.get_prop_at(189,354).hp==100,"early strike")
	p._update_strike(0.2)
	check(world.get_prop_at(189,354).hp==75 and gm.inventory[0].durability==44,"axe contact")
	p._action_cooldown = 0.0
	p._perform_primary_action(target)
	gm.set_selected_slot(1)
	p._update_strike(0.2)
	check(world.get_prop_at(189,354).hp==75,"slot change")
	gm.set_selected_slot(0)
	p.global_position = world.tile_to_world_center(Vector2i(192,352))
	for id in ["stone_hoe","watering_can"]:
		gm.inventory[0] = gm.make_item_instance(id,1)
		p._action_cooldown = 0.0
		p._perform_primary_action(world.tile_to_world_center(Vector2i(193,352)))
		p._update_strike(0.2)
	check(world.get_tile_type(193,352)=="tilled_wet","till and water")
	gm.inventory[0] = gm.make_item_instance("fishing_rod",1)
	p.global_position = world.tile_to_world_center(Vector2i(184,351))
	var fish = p.fishing
	var pond := Vector2i(184,352)
	var pool: Dictionary = world.fishery.catch_pool(world.fishery.zone(pond),"rod",world.fishery.school(pond),"")
	fish.press(world,p,pond)
	var landed: String = fish.catch_id
	var previous: int = gm.count_item(landed)
	check(pool.has(landed),"catch belongs to local rod pool")
	fish.tick(0.5,world,p)
	check(fish.state=="float","cast")
	fish.tick(4.0,world,p)
	fish.press(world,p,pond)
	if fish.state=="tug":
		for beat in fish.BEATS:
			fish.tick(beat-fish._timer,world,p)
			fish.press(world,p,pond)
		fish.tick(0.55,world,p)
	fish.tick(0.4,world,p)
	check(gm.count_item(landed)==previous+1 and gm.inventory[0].durability==44,"catch and rod wear")
	check(world.fishery.landings.get(landed,0)==1 and world.voyage.entries.has("catch"),"first catch recorded")
	game.inv_modal.open_modal()
	for button in game.inv_modal._style_buttons.values():
		button.pressed.emit()
	game.inv_modal.close_modal()
	check(gm.appearance=={"hair":1,"skin":1,"style":1,"shirt":1},"wardrobe")
	tm.load_state({"day":31,"time_of_day":0.2})
	gm.inventory[0] = null
	p.global_position = world.tile_to_world_center(Vector2i(196,355))
	p._action_cooldown = 0.0
	p._perform_primary_action(world.tile_to_world_center(Vector2i(196,354)))
	check(p._pending.get("action","")=="gather" and world.has_ripe_apple(196,354,world.get_prop_at(196,354)),"hand gather starts timed animation")
	p._update_strike(0.40)
	check(not world.has_ripe_apple(196,354,world.get_prop_at(196,354)) and not world.harvest_or_pick(196,354),"apple gathered after animation & cooldown")
	var data = JSON.parse_string(JSON.stringify({"player":gm.serialize_player(),"world":world.serialize_world_deltas()}))
	gm.load_player_dict(data.player)
	world.start_world(12345,data)
	check(gm.appearance.hair==1 and world.get_tile_type(193,352)=="tilled_wet","round trip")
	world._set_interior_mode(true,true)
	check(not world.atmosphere.visible, "indoor weather")
	world._set_interior_mode(false,true)
	check(world.atmosphere.visible, "outdoor weather")
	world.start_world(12345,{"world":{"landscape_version":2}})
	check(world.generator.size==192 and world.get_tile_type(88,94)=="bridge" and world.get_structure_info_at(102,92).data.id=="shop_stall", "v2 valley and stall")
	world.start_world(12345,{"world":{},"player":{}})
	p = world.player
	check(world.get_tile_type(88,94)=="grass" and world.serialize_world_deltas().landscape_version==1,"legacy terrain")
	# Check knockback is safely bounded (even if passed a large vector) and hunger cap is 150
	gm.reset_player_state()
	check(gm.max_hunger==150.0 and gm.hunger==150.0 and gm.inventory.size()==32,"raised hunger cap and 32-slot base bag")
	var before_kb: Vector2 = p.global_position
	p.take_damage(5.0, Vector2(245.0, 0.0))
	check(p.global_position.distance_to(before_kb)==0.0,"no instant knockback teleport")
	for _k in 20:
		p._handle_movement(0.05)
	check(p.global_position.distance_to(before_kb)<=64.0,"smooth bounded knockback")
	# Check broken tool retention + repair bench repair + trash destroy
	gm.inventory[0] = gm.make_item_instance("iron_pickaxe", 1)
	gm.inventory[0]["durability"] = 1
	gm.damage_tool_in_slot(0, 1)
	check(gm.inventory[0] != null and gm.is_tool_broken(gm.inventory[0]), "broken tool stays at 0 durability")
	gm.add_item("iron_ingot", 2)
	gm.add_item("wood", 2)
	check(gm.repair_inventory_slot(0) and not gm.is_tool_broken(gm.inventory[0]) and int(gm.inventory[0]["durability"]) == int(root.get_node("ItemDB").get_item("iron_pickaxe").get("durability", 0)), "repair restores tool to full durability")
	gm.inventory[5] = gm.make_item_instance("fiber", 4)
	check(gm.destroy_inventory_slot(5) and gm.inventory[5] == null, "trash destroys slot")
	# Check Q drop does not immediately re-pickup at player feet
	gm.inventory[0] = gm.make_item_instance("stone", 3)
	gm.set_selected_slot(0)
	var before_drops: int = get_nodes_in_group("pasture_pickups").size()
	p.drop_selected_item(false)
	var after_nodes: Array = get_nodes_in_group("pasture_pickups")
	check(gm.count_item("stone") == 2 and after_nodes.size() == before_drops + 1, "drop_selected_item spawns dropped item")
	var dropped = after_nodes[after_nodes.size() - 1]
	dropped.global_position = p.global_position
	dropped._process(0.5)
	check(dropped._must_leave_first and gm.count_item("stone") == 2, "dropped item does not immediately vacuum back")
	# Check quick heal (H) and quick eat (J) from non-selected slots
	gm.inventory[10] = gm.make_item_instance("herb_salve", 1)
	gm.inventory[11] = gm.make_item_instance("cooked_meat", 1)
	gm.hp = 50.0
	gm.hunger = 60.0
	p.quick_heal()
	check(gm.hp > 50.0 and gm.inventory[10] == null, "quick_heal consumes salve from backpack")
	p.quick_eat()
	check(gm.hunger > 60.0 and gm.inventory[11] == null, "quick_eat consumes food from backpack")
	# Check eating food while standing next to workbench is not hijacked
	var wb_tile: Vector2i = world.world_to_tile(p.global_position) + Vector2i(1, 0)
	world.place_structure(wb_tile.x, wb_tile.y, "workbench")
	gm.inventory[0] = gm.make_item_instance("berry", 2)
	gm.set_selected_slot(0)
	gm.hunger = 80.0
	p._perform_context_interact()
	check(gm.count_item("berry") == 1 and gm.hunger > 80.0, "holding food near workbench eats instead of being blocked")
	game.queue_free()
	await process_frame
	print("Valley checks finished. Failures: ",errors)
	quit(errors)
