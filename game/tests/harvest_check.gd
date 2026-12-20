extends SceneTree
## Headless end-to-end farming checks. Runs only in memory and never triggers an autosave.
var rules
var errors := 0
var assertions := 0
var game
var gm
var tm
var db
var art
var world
var sm

func check(ok: bool, what: String) -> void:
	assertions += 1
	if not ok:
		errors += 1
		if errors < 35:
			push_error(what)

func _initialize() -> void:
	run.call_deferred()

func fresh(day: int) -> void:
	gm.reset_player_state()
	tm.load_state({"day":day,"weather":"sunny"})
	world.start_world(12345,{"world":{"landscape_version":2}}) # 固定山谷坐标的场景

func bed(tile: Vector2i, wet := false) -> void:
	var sp = world._split_tile(tile.x, tile.y)
	var ch = world._ensure_chunk(sp[0], sp[1])
	var key := "%d,%d" % [sp[2],sp[3]]
	if ch.props.erase(key):
		world._remove_view(tile, "prop")
	check(not ch.crops.has(key),"test plot free %s" % tile)
	world.set_outdoor_tile_type(tile.x,tile.y,"tilled_wet" if wet else "tilled_dry")

func morning(rain := false) -> void:
	tm.day += 1
	tm.weather = "rainy" if rain else "sunny"
	world.on_new_day(tm.day, rain, tm.get_season())

func check_calendar() -> void:
	check(tm.DAYS_PER_SEASON==30,"one month")
	for n in range(1,362):
		tm.day = n
		check(tm.get_year()==1+(n-1)/120 and tm.get_season_day()==(n-1)%30+1 and tm.get_season()==tm.SEASONS[(n-1)/30%4], "calendar %s" % n)
	for day in [1,8,9,16,17,24,25,32,33,57,129]:
		var old := {"meta":{"day":day},"time":{"day":day},"world":{"modified_chunks":{"5,5":{"props":{"0,0":{"picked_day":day-2}}}}}}
		var plants := {"1,1":{"id":"wheat", "days_grown":2, "mature":false}, "1,2":{"id":"radish","mature":true,"days_grown":2}}
		old.world.modified_chunks["5,5"]["crops"] = plants
		sm.migrate_calendar(old)
		check(int(plants["1,1"].days_grown)==5 and int(plants["1,2"].days_grown)==4 and plants["1,2"].mature, "legacy crops")
		var expected: int = (day-1)/8*30+(day-1)%8+1
		check(old.time.day==expected and old.meta.day==expected and old.time.days_per_season==30,"legacy date %d" % day)
		check(old.world.modified_chunks["5,5"].props["0,0"].picked_day==expected-2,"legacy fruit cooldown")
		sm.migrate_calendar(old)
		check(old.time.day==expected,"no second conversion")
		tm.load_state(old.time)
		check(tm.day==expected and tm.serialize().days_per_season==30,"new dates")
	print("Calendar and legacy saves checked.")

func check_catalog() -> void:
	check(db.crops.size()==48, "catalog size")
	var seed_set := {}
	var produce_set := {}
	var num_repeat := 0
	var offered := {}
	for row in db.shop_items:
		if row.has("item_id"):
			offered[row.item_id]=int(row.price)
	for c in db.crops.values():
		var id := String(c.id)
		check(not seed_set.has(c.seed_id) and not produce_set.has(c.produce_id),id+" unique")
		seed_set[c.seed_id] = true
		produce_set[c.produce_id] = true
		check(db.get_item(c.seed_id).crop_id==id and offered.has(c.seed_id) and offered[c.seed_id]==c.seed_price, id+" seed")
		check(db.is_sellable(c.produce_id) and db.get_sell_price(c.produce_id)>0,id+" sale")
		check(c.growth=="flower" or db.get_item(c.produce_id).can_cookpot,id+" cooking")
		check(c.stage_days.size()==5 and c.stage_names.size()==5 and c.stage_days[0]==0 and c.stage_days[4]==c.grow_days,id+" stages")
		for i in 5:
			if i>0:
				check(c.stage_days[i]>c.stage_days[i-1],id+" ordered milestones")
			check(art._crop_textures.has(id+"_"+str(i)) and art.get_crop_texture(id,i).get_size()==Vector2(32,44), id+" artwork")
			if rules.underground(c):
				check(art.get_root_texture(id,i)!=null,id+" underground section")
		if c.regrow_days>0:
			num_repeat+=1
			check(art._crop_textures.has(id+"_5") and c.regrow_days<c.grow_days,id+" after harvest")
		for key in [c.produce_id,c.seed_id]:
			check(art.get_item_icon(key) is AtlasTexture,id+" item art")
		for s in tm.SEASONS:
			if not c.seasons.has(s):
				continue
			var base: int = tm.SEASONS.find(s)*30
			for d in range(1,31):
				var plan = rules.forecast(c,s,d,50)
				var first: int = base + d
				var wet := 0
				while wet<int(c.grow_days):
					if c.seasons.has(tm.season_on(first)):
						wet+=1
					first+=1
				check(first==int(plan.first),id+" forecast")
				var expected: int = 0
				if d+int(c.grow_days)<=30:
					var harvest_day := d+int(c.grow_days)
					var fertility := 50
					while harvest_day<=30:
						expected += 1
						if c.regrow_days==0:
							break
						fertility = clampi(fertility+int(c.soil_return)-int(c.soil_cost),0,100)
						var speed := 0.5 if fertility<c.min_fertility else (1.2 if fertility>=70 else 1.0)
						harvest_day += ceili(c.regrow_days/speed)
				check(plan.picks.size()==expected,id+" forecast count")
	check(num_repeat==22, "22 repeat varieties")
	print("Catalog, icons, recipes and forecasts checked.")

func check_growing() -> void:
	var planted := 0
	var harvested := 0
	var regrown := 0
	for season in tm.SEASONS:
		fresh(tm.SEASONS.find(season)*30+1)
		gm.add_item("trellis",20)
		var plots := {}
		var i := 0
		for c in db.seasonal_crops(season):
			var t := Vector2i(92+i%8,96+i/8)
			i+=1
			bed(t)
			var prev: int = gm.count_item("trellis")
			check(world.plant_seed(t.x,t.y,c.seed_id),c.id+" sow")
			check(gm.count_item("trellis")==prev-int(c.growth=="trellis"),c.id+" rack")
			check(not world.plant_seed(t.x,t.y,c.seed_id),c.id+" no overwrite")
			check(not world.can_place_structure(t.x,t.y,"wood_floor"),c.id+" no flooring over crops")
			check(not world.harvest_or_pick(t.x,t.y),c.id+" no early harvest")
			plots[t]=c
			planted+=1
		morning(true)
		for t in plots:
			var crop = world.get_crop_at(t.x,t.y)
			check(crop.days_grown==0,"dry day no growth")
		for d in range(1,21):
			morning(true)
			for t in plots.keys():
				var c: Dictionary = plots[t]
				var crop: Dictionary = world.get_crop_at(t.x,t.y)
				var expected: int = int(c.grow_days) if d<=int(c.grow_days) else int(c.grow_days+c.regrow_days)
				check(crop.mature==(expected==d),c.id+" day "+str(d))
				var stage: int = rules.stage(c,crop)
				var view = world._active_views["%d,%d:crop" % [t.x,t.y]]
				check(view.sprite==art.get_crop_texture(c.id,stage),c.id+" cached art")
				if d<=int(c.grow_days) and c.stage_days.has(float(d)):
					check(c.stage_days[stage]==d,c.id+" stage at day "+str(d))
				check(rules.days_left(c,crop)==expected-d,c.id+" days left")
				check(world.inspect_tile(t.x,t.y).title.contains(c.name),c.id+" tile inspection")
				if not crop.mature:
					continue
				var drops_start: int = world.ysort_root.get_child_count()
				var bonus := int(world._flower_bonus(t.x,t.y,c))
				if c.harvest_tool != "hand":
					check(not world.harvest_or_pick(t.x,t.y),c.id+" needs a tool")
				check(world.harvest_or_pick(t.x,t.y,c.harvest_tool),c.id+" mature harvest")
				var drop = world.ysort_root.get_child(drops_start)
				check(drop.item_id==c.produce_id and drop.count>=int(c.yield_min)+bonus and drop.count<=int(c.yield_max)+bonus+int(season=="autumn"),c.id+" produce count")
				check(not world.harvest_or_pick(t.x,t.y),c.id+" cannot harvest twice")
				if c.growth=="runner":
					var extra: int = world.ysort_root.get_child_count() - drops_start
					if d==int(c.grow_days):
						check(extra==1 and crop.runner_picks==1, "runner starts")
					else:
						check(extra==2 and world.ysort_root.get_child(drops_start+1).item_id==c.seed_id and crop.runner_picks==0, "new runner seed")
				if d==int(c.grow_days):
					harvested+=1
				else:
					regrown+=1
				if int(c.regrow_days)==0:
					check(world.get_crop_at(t.x,t.y).is_empty(),c.id+" removed")
					plots.erase(t)
				else:
					check(crop.regrowing and not crop.mature and rules.stage(c,crop)==5,c.id+" re-sprouting")
					# Keep standard speed for this duration regression. Variable rates are tested separately.
					world.set_fertility(t.x,t.y,50)
					if d>int(c.grow_days):
						check(world.clear_crop(t.x,t.y) and not world.clear_crop(t.x,t.y),c.id+" safe removal")
						plots.erase(t)
			if plots.is_empty():
				break
		check(plots.is_empty() and gm.count_item("trellis")==20,season+" refunded racks")
	check(74==planted and harvested==planted and regrown>22,"all eligible seasons played")
	print("Full crop runs ",planted,", first harvests ",harvested,", repeats ",regrown)

func check_special_cases() -> void:
	fresh(31)
	var tile := Vector2i(97,96)
	bed(tile,true)
	gm.add_item("tomato_seed",2)
	gm.add_item("wood",2)
	gm.add_item("fiber",1)
	var pos: Vector2 = world.tile_to_world_center(tile)
	world.player._perform_primary_action(pos)
	check(world.get_crop_at(97,96).is_empty() and gm.count_item("tomato_seed")==2,"no rack preserves seed")
	var craft: Dictionary=db.get_recipe_for_structure("trellis")
	check(gm.craft_recipe(craft,{}) and gm.count_item("trellis")==1 and gm.count_item("wood")==0 and gm.count_item("fiber")==0, "hand craft rack")
	world.player._action_cooldown=0
	world.player._perform_primary_action(pos)
	check(gm.count_item("tomato_seed")==1 and gm.count_item("trellis")==0,"sow consumes one seed and rack")
	for i in 10:
		morning(true)
	check(world.harvest_or_pick(97,96),"initial tomato")
	morning(true)
	var data: Dictionary = JSON.parse_string(JSON.stringify({"world":world.serialize_world_deltas(),"player":gm.serialize_player(),"time":tm.serialize()}))
	tm.load_state(data.time)
	gm.load_player_dict(data.player)
	world.start_world(12345,data)
	var c: Dictionary = world.get_crop_at(97,96)
	check(c.trellis and c.regrowing and c.days_grown==1 and not c.mature,"restore regrowth")
	world._set_interior_mode(true,false)
	morning(true)
	morning(true)
	world._set_interior_mode(false,false)
	check(c.mature and world._active_views["97,96:crop"].sprite==art.get_crop_texture("tomato",4),"grow and refresh while inside")
	check(world.harvest_or_pick(97,96) and world.clear_crop(97,96) and gm.count_item("trellis")==1,"refund on reload")
	fresh(31)
	bed(Vector2i(94,96))
	check(world.plant_seed(94,96,"corn_seed") and gm.count_item("trellis")==0,"corn independent")
	bed(Vector2i(95,96),true)
	check(world.plant_seed(95,96,"blueberry_seed"),"blueberry")
	bed(Vector2i(97,96),true)
	check(world.plant_seed(97,96,"sunflower_seed"),"pollinator")
	for i in 11:
		morning(true)
	check(world._flower_bonus(95,96,db.get_crop("blueberry")),"pollination across chunk boundary")
	check(not world._flower_bonus(94,96,db.get_crop("corn")) and not world._flower_bonus(94,96,db.get_crop("tomato")),"range and crop type")
	world.harvest_or_pick(97,96)
	check(not world._flower_bonus(95,96,db.get_crop("blueberry")),"flower picked")
	fresh(31)
	world.set_outdoor_tile_type(96,95,"water")
	for id in ["rice","taro"]:
		var t := Vector2i(95 if id=="rice" else 97,96)
		bed(t)
		world.plant_seed(t.x,t.y,id+"_seed")
		check(world.get_tile_type(t.x,t.y)=="tilled_wet","water-edge planting")
	bed(Vector2i(96,98))
	world.plant_seed(96,98,"rice_seed")
	for i in 12:
		morning(false)
	check(world.get_crop_at(95,96).mature and world.get_crop_at(97,96).mature and world.get_crop_at(96,98).days_grown==0,"water-edge irrigation")
	check(world.water_tile(96,98),"manual upland rice")
	morning(false)
	check(world.get_crop_at(96,98).days_grown==1 and world.get_tile_type(96,98)=="tilled_dry","manual water advances once")
	print("Trellis, harvest, water banks, pollination, indoor and save checks complete.")

func check_boundary() -> void:
	fresh(30)
	bed(Vector2i(96,96),true)
	check(not world.plant_seed(96,96,"corn_seed"),"out of season blocked")
	check(world.plant_seed(96,96,"potato_seed"),"spring planting")
	morning(true)
	check(world.get_crop_at(96,96).days_grown==1,"spring 30 counts once")
	for d in 30:
		morning(true)
	check(tm.day==61 and world.get_crop_at(96,96).days_grown==1,"dormant all summer")
	for d in 7:
		morning(true)
	check(world.get_crop_at(96,96).mature,"autumn resumed")
	check(world.harvest_or_pick(96,96,"hoe") and world.get_crop_at(96,96).is_empty(),"underground single harvest")
	fresh(117)
	bed(Vector2i(96,96),true)
	check(world.plant_seed(96,96,"spinach_seed"),"winter spinach")
	for i in 5:
		morning(true)
	check(tm.get_year()==2 and tm.get_season_day()==2 and world.get_crop_at(96,96).mature,"year rollover")
	fresh(23)
	bed(Vector2i(96,96),true)
	world.plant_seed(96,96,"potato_seed")
	for i in 8:
		morning(true)
	check(tm.get_season()=="summer" and world.harvest_or_pick(96,96,"hoe"),"harvest after last day")
	print("Season boundary checks complete.")

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	gm = root.get_node("GameManager")
	tm = root.get_node("TimeManager")
	db = root.get_node("ItemDB")
	sm = root.get_node("SaveManager")
	art = root.get_node("ArtDB")
	world = game.world
	rules = load("res://autoload/crop_rules.gd")
	root.get_node("SfxManager").muted=true
	game.title_screen.hide()
	world.show()
	gm.in_game=true
	tm.paused=false
	check_calendar()
	check_catalog()
	check_growing()
	check_special_cases()
	check_boundary()
	gm.in_game=false
	game.queue_free()
	await process_frame
	print("Harvest checks finished. Assertions: ",assertions,", failures: ",errors)
	quit(1 if errors>0 else 0)
