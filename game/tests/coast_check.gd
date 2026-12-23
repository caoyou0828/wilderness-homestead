extends "res://tests/voyage_check.gd"
## 只在内存中构建一座岛。-- --coast-shots 会把实机预览写入 .godot/。
var use_renderer:=false
var kitchen
var build
var book
var hero
var old_path_terrain:= ""

func capture(label:String) -> void:
	if not use_renderer:
		return
	if gm.in_game and is_instance_valid(hero):
		if label in ["pier","pool","yard","house","house-night","lantern","wild","summit","moon-peak","mineshaft","cart","ferry","altar","treasure"]:
			var motion:=InputEventMouseMotion.new()
			motion.position=Vector2(1080,611)
			motion.global_position=motion.position
			root.push_input(motion,true)
			hero.interaction_hints.update_hover_inspection()
		game.hud._update_time_header()
		game.hud._minimap_timer=0.0
		game.hud._refresh_hotbar()
		hero.queue_redraw()
	await settle()
	await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	check(frame.save_png("res://.godot/coast-"+label+".png")==OK,"capture "+label)

# 时间跳跃只用于切换实机场景。各场景的临时提示互不干扰，叠加情况另有用例。
func clear_popups() -> void:
	if not use_renderer:
		return
	for c in game.hud._toast_box.get_children():
		c.queue_free()
	game.hud.fish_card._process(4.0)

func warp(cell:Vector2i) -> void:
	hero.global_position=world.tile_to_world_center(cell)
	hero._camera.reset_smoothing()
	hero._camera.force_update_scroll()

func run() -> void:
	use_renderer=DisplayServer.get_name()!="headless" and "--coast-shots" in OS.get_cmdline_user_args()
	root.size=Vector2i(1280,720)
	root.get_node("SfxManager").muted=true
	gm=root.get_node("GameManager")
	tm=root.get_node("TimeManager")
	db=root.get_node("ItemDB")
	schema=load("res://systems/storage/save_schema.gd")
	kitchen=load("res://autoload/kitchen_rules.gd")
	game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await settle()
	await capture("title")
	var title=game.title_screen
	check(title._cover.visible and not title._deck.visible,"title begins on compact menu")
	title._new_button.pressed.emit()
	await settle()
	check(title._form.visible and title._slot_select.item_count==3,"seed and slot selection")
	await capture("new")
	title._page("files")
	await capture("archive")
	check(title._slots_box.get_child_count()==3,"three save slots accessible")
	title._page("title")
	title.hide()
	gm.reset_player_state()
	gm.in_game=true
	tm.load_state({"day":1,"weather":"sunny","time_of_day":0.13})
	tm.paused=false
	tm.set_process(false)
	game.hud.show()
	world=game.world
	world.show()
	world.start_world(12345)
	hero=world.player
	voyage=world.voyage
	build=world.construction
	book=game.home_book
	await settle()
	print("Coast: world loaded")
	_jobs()
	await _chart()
	await _pier()
	await _ecology()
	await _fishing()
	await _yard()
	await _giants()
	await _house()
	await _workshops()
	await _trail()
	await _atlas()
	check(schema.accepts(payload()),"new farm and captain save accepted")
	var old:=payload()
	for k in ["lengths","house_style","harbor"]:
		old.world.erase(k)
	check(schema.accepts(old),"pre-expansion save accepted")
	var bad:=payload()
	bad.world.house_style={"floor":4}
	check(not schema.accepts(bad),"invalid finish rejected")
	bad=payload()
	bad.world.lengths["moon_squid"]=-1
	check(not schema.accepts(bad),"negative record rejected")
	await _upgrade_station_save()
	game.queue_free()
	await settle()
	print("Coast checks finished. Failures: ",failures)
	quit(failures)

func _jobs() -> void:
	var seen:=0
	for station in db.preparations:
		for recipe in db.preparations[station]:
			check(recipe.minutes>=0 and recipe.minutes<=240,"batch length "+recipe.output)
			seen+=1
	for recipe in db.furnace_recipes:
		check(kitchen.furnace_duration(recipe.minutes,500)<=240,"large furnace order bounded")
	check(seen>=108 and db.furnace_recipes.size()>=5,"complete preparation catalog")
	var task={"id":"cookpot","job":kitchen.job_for("radish",1,24)}
	check(kitchen.minutes_left(task)==24,"job uses game clock")
	var saved:float=tm.time_of_day
	tm.paused=true
	tm._process(200.0)
	check(kitchen.minutes_left(task)==24,"pause freezes job")
	tm.paused=false
	gm.ui_modal_open=true
	tm._process(200.0)
	check(kitchen.minutes_left(task)==24,"modal freezes job")
	gm.ui_modal_open=false
	tm.speed_multiplier=2
	tm._process(2.0)
	check(kitchen.minutes_left(task)==8,"2x advances by 16 game minutes")
	tm.speed_multiplier=1
	tm._process(2.0)
	check(kitchen.minutes_left(task)==0,"job done after remaining game minutes")
	tm.time_of_day=.83
	var bin_job={"id":"compost_bin","job":kitchen.job_for("compost",1,240)}
	tm.day+=1
	tm.time_of_day=0
	check(kitchen.minutes_left(bin_job)==0,"jobs advance with the jump to 06:00")
	tm.day-=1
	tm.time_of_day=saved
	var legacy={"id":"campfire","job":{"output":"grilled_fish","count":1,"minutes":120,"finish":tm.game_minutes()+60}}
	kitchen.migrate_job(legacy)
	check(kitchen.minutes_left(legacy)==4,"legacy job retains percent completed")
	kitchen.migrate_job(legacy)
	check(kitchen.minutes_left(legacy)==4,"migration runs once")
	var complete={"id":"campfire","job":{"output":"grilled_fish","count":1,"finish":tm.game_minutes()-1}}
	kitchen.migrate_job(complete)
	check(kitchen.minutes_left(complete)==0,"old completed batch remains ready")
	var old_no_recipe={"id":"grain_mill","job":{"output":"flour","count":1,"minutes":40,"finish":tm.game_minutes()+20}}
	kitchen.migrate_job(old_no_recipe)
	check(kitchen.minutes_left(old_no_recipe)==6,"old save without ingredient list")
	var old_noodle={"id":"cookpot","job":{"output":"tomato_noodles","count":1,"minutes":32,"finish":tm.game_minutes()+16,"ingredients":["noodles","scallion","tomato"]}}
	kitchen.migrate_job(old_noodle)
	check(kitchen.minutes_left(old_noodle)==10,"ingredient order does not change transferred completion")

func _chart() -> void:
	var pos:=Vector2i(184,356)
	var center:Vector2=world.tile_to_world_center(pos)
	check(world.rivers.contact(center,0)>12,"fresh plunge pool")
	for i in 16:
		var edge:=center+Vector2(103.5,76)*Vector2.RIGHT.rotated(i*TAU/16.0)
		if edge.y<center.y-55:
			continue
		check(absf(world.rivers.depth(edge))<4.0,"continuous pool contour "+str(i))
	warp(Vector2i(187,358))
	await capture("pool")
	var pocket=game.hud._minimap_base
	var pos_screen:Vector2=pocket.get_global_rect().get_center()
	click(pos_screen)
	check(not game.hud._pocket.local_view,"click pocket chart to see all islands")
	await capture("isle-hud")
	click(pos_screen)
	check(game.hud._pocket.local_view,"toggle pocket chart back")
	var env=world.atmosphere
	env.elapsed=0.25
	env.tick(.001)
	var step:int=env._frame
	var now:float=env.elapsed
	env.tick(.003)
	check(env.elapsed>now and env._frame==step,"light particles advance inside one water frame")
	game.map_pause_modal.open_map()
	await settle()
	await capture("chart")
	var chart=game.map_pause_modal._panel_holder.find_children("*","Control",true,false).filter(func(c):return c.has_method("focus_at")).back()
	var target:=Vector2(230,289)
	var t:Vector2i=chart.tile_at(target)
	chart.focus_at(2.4,target)
	check(chart.tile_at(target)==t,"zoom retains point of interest")
	click(chart.get_global_transform()*target)
	check(gm.map_markers.size()==1,"place flag at zoom")
	click(chart.get_global_transform()*target,MOUSE_BUTTON_RIGHT)
	check(gm.map_markers.is_empty() and chart.zoom>1,"remove flag, keep zoom")
	chart.center_player()
	await capture("chart-near")
	game.map_pause_modal.close_modal()
	await settle()

func _pier() -> void:
	print("Coast: pier")
	var captain=world.harbor
	tm.time_of_day=109.0/1440
	warp(Vector2i(199,359))
	check(not captain.docked(),"before berthing")
	key(KEY_N)
	await settle()
	await hit(game.journal,"tab/orders")
	check(game.journal._page=="orders" and not game.journal._regions.has("meet"),"orders visible before berthing without remote turn-in")
	await capture("orders")
	key(KEY_ESCAPE)
	await settle()
	tm.time_of_day=110.0/1440
	check(captain.docked() and captain.nearby(),"07:50 captain")
	tm.time_of_day=126.0/1440
	await settle()
	check(world.atmosphere.ship.visible and world.atmosphere.ship.position.distance_to(world.atmosphere.ship.BERTH*32)<1,"captain and merchant ship share berthing clock")
	await capture("pier")
	key(KEY_E)
	await settle()
	check(book.visible and book.mode=="captain","E greets old skipper")
	if not book.visible:
		captain.greet()
	var first:Array=captain.orders()[0]
	gm.add_item(first[0],first[1])
	var gold:int=gm.gold
	book._activate("order/0")
	await capture("captain")
	book._activate("order/0")
	check(gm.gold==gold+first[2] and gm.count_item("tide_plan")==1,"weekly reward, one per order")
	var fish_order:Array=captain.orders()[1]
	book._activate("order/1")
	check(captain.finished==1,"insufficient cargo does not complete order")
	gm.add_item(fish_order[0],fish_order[1])
	book._activate("order/1")
	check(gm.gold==gold+first[2]+fish_order[2] and gm.count_item("fish_bait")==5,"seasonal commission pays for delivered fish")
	book.close_modal()
	gm.ui_modal_open=false
	key(KEY_N)
	await settle()
	await hit(game.journal,"tab/orders")
	check(captain.order_info(0).done and captain.order_info(1).done,"journal and skipper share completed orders")
	await hit(game.journal,"meet")
	check(book.visible and book.mode=="captain" and not game.journal.visible,"return from checklist to skipper at the pier")
	book.close_modal()
	gm.ui_modal_open=false
	captain.reset(captain.snapshot())
	check(captain.finished==3,"weekly flag persists")
	var count:=0
	for recipe in db.recipes:
		if recipe.get("category")!="decor":
			continue
		count+=1
		for id in recipe.ingredients:
			check(db.items.has(id),"available home ingredient "+id)
		if recipe.output=="coral_screen":
			gm.add_item("wood",5)
			gm.add_item("slime_gel",2)
			check(gm.craft_recipe(recipe,{"hand":true}) and gm.count_item("tide_plan")==0 and gm.count_item("coral_screen")==1,"turn captain plan into a screen")
	check(count==17,"decor collection")
	tm.time_of_day=150.0/1440
	check(not captain.docked(),"08:30 departure")
	tm.day=8
	check(captain.orders()[0][0]!=first[0] and captain.finished==0,"orders rotate every seven days")
	tm.time_of_day=.24

func wild(id:String, pos:Vector2):
	var mob=load("res://scenes/entities/creature.gd").new()
	world.ysort_root.add_child(mob)
	mob.setup(id,pos)
	mob.set_physics_process(false)
	mob.state="idle"
	return mob

func _ecology() -> void:
	gm.set_selected_slot(7)
	var art=load("res://assets/fauna_art.gd")
	check(art.SIZE.size()==41 and art.SIZE.size()==db.animals.size(),"animal scale profiles complete")
	for id in db.animals:
		check(art.SIZE.has(id) and art.radius(id)>0,"animal geometry "+id)
	check(art.radius("bear")>art.radius("wild_rabbit") and art.growth(1)<art.growth(3),"species and age")
	warp(Vector2i(187,346))
	clear_test_props(186,343,191,350)
	clear_popups()
	var water:Vector2=world.tile_to_world_center(Vector2i(184,346))
	var shore:=water
	for i in range(0,105,2):
		shore=water+Vector2(i,0)
		if world.rivers.contact(shore,0)<=0:
			shore+=Vector2(6,0)
			break
	var bird=wild("egret",shore)
	var scene=bird.habits.scene
	scene.look(bird,world)
	check(scene.search>0 and world.rivers.contact(scene.target,0)>0,"egret finds real water")
	check(scene.feed(bird)==Vector2.ZERO and scene.meal=="fry","egret strikes from bank")
	scene.update(bird,1.22)
	bird.queue_redraw()
	var cell:=Vector2i(189,344)
	var hive:Dictionary=world.generator.make_prop_dict("wild_hive")
	var chunk:Dictionary=world.chunk_stream.at_tile(cell.x,cell.y)
	var local_key:String=world.chunk_stream.local_key(cell.x,cell.y)
	world.chunk_stream.set_prop(chunk,local_key,hive)
	world.views.spawn("prop",cell,hive)
	var bear=wild("bear",world.tile_to_world_center(cell)-Vector2(36,-4))
	var bees:int=gm.count_item("honey")
	bear.habits.scene.look(bear,world)
	check(bear.habits.scene.search>0,"bear finds hive")
	bear.habits.roam(bear,250,0)
	check(bear.habits.scene.meal=="honey","bear reaches a hive")
	bear.habits.scene.update(bear,1.33)
	bear.queue_redraw()
	var fox=wild("fox",world.tile_to_world_center(Vector2i(186,348)))
	var rabbit=wild("wild_rabbit",world.tile_to_world_center(Vector2i(190,348)))
	fox.habits._observe(fox,world,db.wildlife.fox)
	var step:Vector2=fox.habits.roam(fox,250,0)
	check(fox.habits.scene.stalking and step.x>0,"fox spots rabbit")
	rabbit.habits._observe(rabbit,world,db.wildlife.wild_rabbit)
	check(rabbit.habits.alarm_time<=0,"distant stalking does not startle prey")
	fox.queue_redraw()
	await capture("wild")
	fox.position=rabbit.position-Vector2(70,0)
	check(fox.habits.roam(fox,260,0).length()>step.length(),"predator breaks into sprint")
	rabbit.habits._observe(rabbit,world,db.wildlife.wild_rabbit)
	check(rabbit.habits.alarm_time>0 and rabbit.hp==rabbit.max_hp,"prey warned without taking damage")
	scene.update(bird,1.6)
	check(scene.meal=="" and gm.count_item("honey")==bees and hive.hp==60,"scenes finish without taking resources")
	world.chunk_stream.erase_prop(chunk,local_key)
	world._remove_view(cell,"prop")
	bear.habits.scene.check_hive(bear,world)
	check(bear.habits.scene.meal=="","meal interrupted when hive is gone")
	fox.queue_free()
	tm.time_of_day=(tm.DUSK_START+tm.NIGHT_START)*.5
	var wolf=wild("wolf",rabbit.position-Vector2(144,0))
	wolf.habits._observe(wolf,world,db.wildlife.wolf)
	wolf.habits.roam(wolf,320,0)
	check(rabbit.active_now() and wolf.active_now() and wolf.habits.scene.stalking,"wolf and rabbit overlap at twilight")
	for mob in [wolf,rabbit,bird,bear]:
		mob.queue_free()
	tm.time_of_day=.24
	await settle()

func _fishing() -> void:
	var fish=hero.fishing
	var fishery=world.fishery
	check(fishery.LENGTH.size()==31 and fishery.LENGTH.size()==db.fish_dishes.size(),"every aquatic species has a length range")
	for id in db.fish_dishes:
		check(fishery.crown(id)>0 and fishery.measure(id)>0,"measured "+id)
	var old_rng:int=fishery._size_rng.state
	var largest:=maxi(fishery.measure("brook_trout"),fishery.measure("brook_trout"))
	fishery._size_rng.state=old_rng
	check(fishery.best_size("brook_trout",2)==largest,"double catch uses the larger fish for the tug")
	check(fishery.needs_tug("firefin",260) and not fishery.needs_tug("brook_trout",600) and fishery.needs_tug("brook_trout",610),"rare or crown triggers tug")
	var cast:=Vector2i(184,352)
	warp(Vector2i(184,351))
	gm.set_selected_slot(0)
	if gm.inventory[0]!=null:
		var empty:int=gm.inventory.find(null)
		if empty>=0:gm.inventory[empty]=gm.inventory[0]
	gm.inventory[0]=gm.make_item_instance("fishing_rod",1)
	gm.add_item("fish_bait",2)
	var starting:int=gm.count_item("fish_bait")
	var wear:int=gm.inventory[0].durability
	for result in ["escape","trophy","simple"]:
		fish.press(world,hero,cast)
		check(fish.state=="cast","valid bank cast "+result)
		fish.tick(.5,world,hero)
		fish.tick(4,world,hero)
		fish._baited=result!="simple"
		fish.catch_id="brook_trout" if result!="simple" else "stream_fish"
		fish.size_mm=652 if result!="simple" else 128
		fish.challenge=fishery.needs_tug(fish.catch_id,fish.size_mm)
		fish.press(world,hero,cast)
		if result=="simple":
			check(fish.state=="reel","ordinary catch has no tug")
		else:
			check(fish.state=="tug","rare catch has a tug")
			if result=="trophy":
				fish.tick(.5,world,hero)
				key(KEY_SPACE)
				key(KEY_SPACE)
				check(fish.beats.count(1)==1,"same beat cannot score twice")
				if use_renderer:
					clear_popups()
					hero.set_physics_process(false)
					fish._timer=1.05
					hero.interaction_hints.update_interaction_hint()
					game.hud.queue_redraw()
					await capture("tug")
					hero.set_physics_process(true)
				fish._timer=1.27
				fish.press(world,hero,cast)
			fish.tick(3.0,world,hero)
		fish.tick(.41,world,hero)
		if result=="escape":
			check(gm.count_item("fish_bait")==starting and gm.inventory[0].durability==wear and not fishery.lengths.has("brook_trout"),"escape refunds bait with no tool wear")
		if result=="trophy":
			check(gm.count_item("fish_bait")==starting-1 and fishery.lengths.get("brook_trout")==652,"rare catch and record")
			if use_renderer:
				await create_timer(0.58).timeout
				await capture("record")
			key(KEY_L)
			await settle()
			check(game.nature_guide.visible and game.nature_guide._fish=="brook_trout","record opens the correct species")
			await capture("lengths")
			key(KEY_ESCAPE)
			await settle()
	check(gm.inventory[0].durability==wear-2,"one wear per catch")
	var after_tug:int=fishery._size_rng.state
	fishery.record("brook_trout",2,350)
	check(fishery._size_rng.state==after_tug,"no second roll after a successful tug")
	check(fishery.lengths.get("brook_trout")==652,"smaller catch cannot overwrite record")

func _yard() -> void:
	print("Coast: yard")
	clear_popups()
	gm.set_selected_slot(7)
	clear_test_props(185,342,203,350)
	warp(Vector2i(192,346))
	var center:Vector2=world.tile_to_world_center(Vector2i(192,346))
	check(build.aim(center,"farmhouse")==Vector2i(191,345),"3x3 snaps around cursor")
	check(not build.in_reach(Vector2i(201,346),"flower_box"),"reach from nearest cell")
	var blocked:=[]
	check(build.placement_error(191,345,"farmhouse",blocked)!="" and blocked.has(Vector2i(192,346)),"preview identifies obstructed cell")
	check(not build.can_place_structure(198,357,"stone_bench") and not build.dismantle_structure(197,354),"fixed public deck")
	var path_tile:Vector2i=Vector2i(193,346)
	var old_tile:String=world.get_tile_type(path_tile.x,path_tile.y)
	check(build.place_structure(193,346,"slate_path"),"lay paving")
	check(not build.place_structure(193,346,"pebble_path"),"reject path stacking")
	check(build.dismantle_structure(193,346) and world.get_tile_type(193,346)==old_tile,"remove paving restores previous soil")
	for a in [[190,343,"wood_arch"],[189,343,"wind_lantern"],[193,343,"wind_lantern"],[190,344,"pebble_path"],[191,344,"pebble_path"],[192,344,"pebble_path"],[189,345,"flower_box"],[193,345,"stone_bench"],[194,347,"straw_guard"],[187,346,"farm_sign"],[189,347,"picnic_table"]]:
		check(build.place_structure(a[0],a[1],a[2]),"outdoor placement "+str(a))
	if use_renderer:await create_timer(1.65).timeout
	old_path_terrain=world.get_tile_type(190,349)
	await _painting(center)
	var lamp:=Vector2i(189,343)
	var near_lamp:Vector2=world.tile_to_world_center(lamp+Vector2i(-3,0))
	check(world.is_near_light_source(near_lamp) and not world.is_near_heat_source(near_lamp),"wind lamp protects without heat")
	check(not world.is_near_light_source(near_lamp-Vector2(64,0)),"lamp has a finite radius")
	var at:=Vector2i(187,346)
	var sign_data=world.get_structure_info_at(at.x,at.y).get("data",{})
	book.open_modal(world,"farm_sign",at,sign_data)
	book._activate("sign/wheat")
	check(sign_data.get("sign")=="wheat","farm sign icon")
	await capture("sign")
	book.close_modal()
	gm.ui_modal_open=false
	clear_popups()
	await capture("yard")
	await _large_hud()
	await _relocations()
	clear_popups()
	tm.time_of_day=.86
	await capture("lantern")
	tm.time_of_day=.21
	var ranch=world.ranch
	var pet={"bond":0,"id":"cat"}
	check(ranch.bond_tier(pet)==0,"new helper")
	for j in 7:
		ranch._build_bond(pet,2)
		if j==2:check(ranch.bond_tier(pet)==1,"first bond level")
	check(ranch.bond_tier(pet)==2 and ranch.bond_effect(pet).contains("10"),"bond improves preservation range")
	check(build.place_structure(198,343,"kennel"),"place kennel")
	warp(Vector2i(196,346))
	var key_home:String=ranch.key_at(Vector2i(198,343))
	var cat:Dictionary=ranch.admit(key_home,"cat")
	gm.add_item("milk",2)
	if not cat.is_empty():
		check(ranch.feed(cat,"milk") and not ranch.feed(cat,"milk") and cat.bond==2,"hand-feed once")
		check(build.begin_move(Vector2i(198,343))!="" and build.moving.is_empty(),"occupied kennel stays in place")
		ranch.pet(cat)
		ranch.pet(cat)
		check(cat.bond==3,"cat pet once a day")
	else:
		check(false,"admit cat")
	if use_renderer:
		game.inv_modal.open_modal("craft")
		game.inv_modal.catalog._select("decor")
		await capture("craft")
		game._close_all_modals()
	_field_and_house()

func _field_and_house() -> void:
	check(build.place_structure(196,347,"straw_guard"),"second field guard")
	var soil:Dictionary=world.chunk_stream.at_tile(195,348)
	var k:String=world.chunk_stream.local_key(195,348)
	var outside:String=world.chunk_stream.local_key(201,348)
	soil.crops[k]={"id":"radish"}
	soil.crops[outside]={"id":"radish"}
	soil.fertility[k]=72
	soil.fertility[outside]=23
	world.cultivation._tend_guarded_fields()
	check(soil.fertility[k]==73 and soil.fertility[outside]==23,"overlapping guards add only one inside their area")
	soil.fertility[k]=100
	world.cultivation._tend_guarded_fields()
	check(soil.fertility[k]==100,"field fertility capped")
	for field in [k,outside]:
		soil.crops.erase(field)
		soil.fertility.erase(field)
	warp(Vector2i(196,348))
	var reason:String=build.placement_error(197,347,"farmhouse")
	if build.place_structure(197,347,"farmhouse"):
		var door:Vector2=world.tile_to_world_center(Vector2i(198,350))
		var shifted:Vector2=world.tile_to_world_center(Vector2i(199,350))
		world.outdoor_return_pos=door
		check(hero.respawn_position==door and not build.can_place_structure(198,350,"chest"),"house door reserved")
		middle_drag(Vector2i(198,348),Vector2i(199,348))
		check(hero.respawn_position==shifted and world.outdoor_return_pos==shifted,"respawn and outdoor return follow house")
		check(not build.can_place_structure(199,350,"chest") and build.can_place_structure(198,350,"chest"),"moving door releases old corridor")
	else:
		check(false,"place actual farmhouse "+reason)

func middle_drag(src:Vector2i,dst:Vector2i,cancel:=false) -> void:
	for pressed in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.position=hero.get_canvas_transform()*world.tile_to_world_center(src if pressed else dst)
		ev.global_position=ev.position
		ev.button_index=MOUSE_BUTTON_MIDDLE
		ev.pressed=pressed
		root.push_input(ev,true)
		if pressed:
			check(not build.moving.is_empty(),"start middle drag "+str(src))
			if cancel: click(ev.position,MOUSE_BUTTON_RIGHT)
	check(build.moving.is_empty(),"middle drag complete")

func _relocations() -> void:
	var old:=Vector2i(191,350)
	var fresh:=Vector2i(192,350)
	check(build.place_structure(old.x,old.y,"grain_mill"),"place portable station")
	var job=world.get_structure_info_at(old.x,old.y).get("data",{})
	job.job=kitchen.job_for("flour",1,12)
	var finish:float=job.job.finish
	await settle()
	middle_drag(old,fresh,true)
	check(is_same(job,build.get_structure_info_at(old.x,old.y).get("data")),"cancel leaves machine intact")
	middle_drag(old,Vector2i(192,346))
	check(is_same(job,build.get_structure_info_at(old.x,old.y).get("data")),"invalid drop leaves machine intact")
	middle_drag(old,fresh)
	check(build.get_structure_info_at(old.x,old.y).is_empty() and is_same(job,build.get_structure_info_at(fresh.x,fresh.y).get("data")),"move active machine between chunks")
	check(job.job.finish==finish and kitchen.minutes_left(job)==12,"move preserves deadline")
	check(build.place_structure(191,350,"chest"),"old footprint released")
	var box=build.get_structure_info_at(191,350).get("data",{})
	if box.has("inventory"):
		box.inventory[0]=gm.make_item_instance("radish",3)
		box.inventory[0].quality=2
		middle_drag(old,Vector2i(190,350))
		check(build.get_structure_info_at(190,350).get("data",{}).get("inventory",[{}])[0].get("quality")==2,"storage moves without dropping items")
	check(build.place_structure(193,350,"campfire"),"move campfire")
	middle_drag(Vector2i(193,350),old)
	var fire=build.get_structure_info_at(old.x,old.y).get("data",{})
	check(fire.get("id")=="campfire","move fire to another chunk")
	build.tick_campfires_and_furnaces(1)
	check(fire.get("fuel")==119,"relocated fire remains in fuel index")
	check(build.begin_move(world.generator.shop_anchor)!="" and build.moving.is_empty(),"public buildings do not move")

func _painting(center:Vector2) -> void:
	var action=hero.primary_action
	var previous=gm.inventory[7]
	gm.inventory[7]=gm.make_item_instance("slate_path",8)
	gm.set_selected_slot(7)
	var start:=Vector2i(187,349)
	var last:=Vector2i(194,349)
	action.reset()
	action.press(world.tile_to_world_center(start))
	action.release(world.tile_to_world_center(last+Vector2i.RIGHT))
	for x in range(start.x,last.x+1):
		check(world.get_tile_type(x,349)=="slate_path","quick stroke no gaps "+str(x))
	check(not action.holding and gm.inventory[7]==null and world.get_tile_type(195,349)!="slate_path","stop at end of stack")
	gm.inventory[7]=gm.make_item_instance("wood_fence",5)
	action.reset()
	action.press(world.tile_to_world_center(Vector2i(197,345)))
	action.release(world.tile_to_world_center(Vector2i(192,345)))
	check(gm.inventory[7].count==2 and not action.holding,"fence stops at bench")
	action.reset()
	action.press(world.tile_to_world_center(Vector2i(195,345)))
	action.release(world.tile_to_world_center(Vector2i(197,345)))
	check(gm.inventory[7].count==2,"retracing costs no materials")
	action.reset()
	action.press(world.tile_to_world_center(Vector2i(197,345)))
	gm.set_selected_slot(0)
	action.release(world.tile_to_world_center(Vector2i(197,346)))
	check(gm.inventory[7].count==2 and world.get_structure_info_at(197,346).is_empty(),"changing tool ends stroke")
	var end:=last+Vector2i.UP*3
	var reversed:Array=build.stroke_cells(end,start)
	reversed.push_front(end)
	reversed.reverse()
	var forward:Array=build.stroke_cells(start,end)
	forward.push_front(start)
	check(reversed==forward and forward.size()==11,"diagonal four-connected reversible path")
	check(build.aim(center-Vector2(2,0),"stone_bench").x==191 and build.aim(center+Vector2(2,0),"stone_bench").x==192,"even footprint follows nearest grid line")
	gm.set_selected_slot(7)
	gm.inventory[7]=gm.make_item_instance("farmhouse",1)
	var cursor:=InputEventMouseMotion.new()
	cursor.position=hero.get_canvas_transform()*(center+Vector2(-32,-30))
	cursor.global_position=cursor.position
	root.push_input(cursor,true)
	check(build.aim(hero.mouse_in_world(),"farmhouse")==Vector2i(190,344),"cursor and world preview agree")
	clear_popups()
	await capture("placement")
	gm.inventory[7]=previous
	action.reset()
	gm.set_selected_slot(7)

func _large_hud() -> void:
	var prefs=root.get_node("Preferences")
	var old_scale:float=prefs.ui_scale
	prefs.ui_scale=prefs.UI_MAX
	prefs.ui_scale_changed.emit()
	for message in ["今天天气晴朗","折叠起多余的消息","收到了老潮的来信。","背包已满，可用木箱存放物品。","第一座风铃路灯已点亮。","靠近告示牌按 E 可以更换图案。"]:
		game.hud._on_toast(message,Color("#ffe59e"))
	await settle()
	check(game.hud._toast_box.get_child_count()==4,"bounded toast queue")
	for hotbar in game.hud._hotbar_panels:
		var box:Rect2=hotbar.get_global_rect()
		check(box.position.x>=0 and box.end.x<=1281 and box.end.y<=721,"scaled hotbar remains on screen")
	await capture("large-hud")
	prefs.ui_scale=old_scale
	prefs.ui_scale_changed.emit()

func _giants() -> void:
	var rules=load("res://autoload/soil_rules.gd")
	for id in rules.GIANTS.values():
		check(db.items.has(id) and root.get_node("ArtDB").get_prop_texture(id).get_width()==28,"giant crop art "+id)
	clear_test_props(191,341,193,342)
	warp(Vector2i(191,342))
	var definition:Dictionary=db.get_crop("radish")
	for x in range(191,194):
		for y in [341,342]:
			world.set_tile_type(x,y,"tilled_wet")
			world.set_fertility(x,y,90)
			check(world.cultivation.plant_seed(x,y,definition.seed_id),"start prize plants")
			var plant:Dictionary=world.get_crop_at(x,y)
			if plant.is_empty():return
			for day in definition.grow_days:
				rules.grow(definition,plant,world.get_fertility(x,y))
			world.views.refresh_at(x,y,"crop")
	var first:Dictionary=world.get_crop_at(191,342)
	var other:Dictionary=world.get_crop_at(192,341)
	var at:=Vector2i(191,342)
	other.soil_sum-=1
	world.set_fertility(192,341,100)
	check(world.harvest.giant_group(at,first).is_empty(),"late fertilizer cannot raise a crop's growth average")
	other.soil_sum+=1
	other.mature=false
	check(world.harvest.giant_group(at,first).is_empty(),"all four must be ready")
	other.mature=true
	for d in [Vector2i.ZERO,Vector2i.UP,Vector2i.RIGHT,Vector2i(1,-1)]:
		var pt:Vector2i=at+d
		check(world.harvest.giant_group(pt,world.get_crop_at(pt.x,pt.y)).size()==4,"harvest from any corner")
	check(world.inspect_tile(at.x,at.y).detail.contains("巨型萝卜"),"prize visible before harvest")
	check(world.harvest_or_pick(at.x,at.y,definition.harvest_tool),"harvest mature crop")
	check(world.harvest.giant_group(Vector2i(193,341),world.get_crop_at(193,341)).is_empty(),"no repeated award from an overlapping square")
	var prizes:=0
	var normal:=0
	for drop in world.entity_root.get_children():
		if drop.get("item_id")==null or drop.is_queued_for_deletion():continue
		if drop.item_id=="radish":normal+=drop.count
		if drop.item_id=="giant_radish":
			prizes+=drop.count
			check(drop.quality==3,"giant has three stars")
			drop._process(.48)
	check(prizes==1 and normal>0 and gm.count_item("giant_radish")==1,"one giant in addition to the ordinary harvest")
	if use_renderer:await create_timer(1.45).timeout
	clear_popups()

func _house() -> void:
	print("Coast: house")
	world.outdoor_return_pos=hero.position
	world._set_interior_mode(true,true)
	warp(Vector2i(7,6))
	for a in [[1,6,"bookshelf"],[5,2,"aquarium"],[9,2,"coral_screen"],[10,5,"display_plinth"],[4,7,"tea_table"],[6,7,"wood_chair"],[7,8,"woven_rug"]]:
		check(build.place_structure(a[0],a[1],a[2]),"furniture "+str(a))
	check(not build.can_place_structure(6,10,"bookshelf"),"door protected")
	check(not build.can_place_structure(3,5,"wood_arch"),"outdoor only")
	var tank=world.get_structure_info_at(5,2).get("data",{})
	book.open_modal(world,"aquarium",Vector2i(5,2),tank)
	gm.add_item("moon_squid",1,{"quality":3})
	for id in ["moon_squid","brook_trout","stream_fish"]:
		for index in book._slots():
			if gm.inventory[index].id==id:
				book._activate("put/"+str(index))
				break
	check(tank.get("showcase",[]).size()==3 and not build.dismantle_structure(5,2),"filled tank protected")
	await capture("aquarium")
	var previous:Array=gm.inventory.duplicate(true)
	var n:int=gm.inventory.size()
	for i in n:
		gm.inventory[i]=gm.make_item_instance("stone",99)
	book._activate("take/0")
	check(tank.get("showcase",[]).size()==3,"no item loss when retrieving into a full bag")
	for i in n:
		gm.inventory[i]=previous[i]
	book._activate("take/0")
	check(tank.get("showcase",[]).size()==2,"fish returned")
	for i in book._slots():
		if gm.inventory[i].id=="moon_squid":
			check(gm.inventory[i].get("quality",0)==3,"tank preserves quality")
			book._activate("put/"+str(i))
			break
	book.close_modal()
	gm.ui_modal_open=false
	await settle()
	middle_drag(Vector2i(6,2),Vector2i(7,2))
	check(is_same(tank,build.get_structure_info_at(8,2).get("data")) and tank.showcase.size()==3,"move occupied aquarium by a single grid cell")
	middle_drag(Vector2i(7,2),Vector2i(6,2))
	var stand=world.get_structure_info_at(10,5).get("data",{})
	book.open_modal(world,"display_plinth",Vector2i(10,5),stand)
	for i in book._slots():
		if gm.inventory[i].id=="giant_radish" and gm.inventory[i].get("quality",0)==3:
			book._activate("put/"+str(i))
			break
	check(stand.has("showcase") and stand.showcase[0].quality==3,"preserve display quality")
	await capture("giants")
	book.close_modal()
	book.open_modal(world,"home_swatches",Vector2i.ZERO,{})
	book._activate("wall/2")
	book._activate("floor/1")
	await capture("swatches")
	book.close_modal()
	clear_popups()
	await capture("house")
	tm.time_of_day=.87
	await capture("house-night")
	var data:=payload()
	check(schema.accepts(data),"interior save accepted")
	check(data.world.house_style.wall==2,"wall saved")
	var invalid:=data.duplicate(true)
	if invalid.world.interior_structures.has("5,2"):
		invalid.world.interior_structures["5,2"].showcase=[{"id":"stone","count":1}]
		check(not schema.accepts(invalid),"reject non-fish tank contents")
	world.start_world(12345,JSON.parse_string(JSON.stringify(data)))
	hero=world.player
	await settle()
	check(world.interior_data.style.get("floor")==1 and world.interior_data.structures.get("5,2",{}).get("showcase",[]).size()==3,"reload indoor style and fish")
	check(world.fishery.lengths.get("brook_trout")==652,"reload length record")
	check(world.interior_data.structures.get("10,5",{}).get("showcase",[{}])[0].get("id")=="giant_radish","trophy persists")
	check(world.chunk_stream.at_tile(192,341).crops.get(world.chunk_stream.local_key(192,341),{}).get("prize_claimed",false),"claimed square survives cross-chunk reload")
	check(world.ranch.herd.values().any(func(a):return a.id=="cat" and a.bond==3),"reload companion bond")
	check(world.get_outdoor_tile_type(190,349)=="slate_path","reload path")
	check(world.construction.outdoor_structure(192,350).get("data",{}).get("job",{}).get("output")=="flour","relocated station survives save")
	if world.in_interior:
		world._set_interior_mode(false,true)
	tm.time_of_day=.28
	warp(Vector2i(192,348))
	check(build.dismantle_structure(190,349) and world.get_tile_type(190,349)==old_path_terrain,"path retains its original ground across saves")

func _workshops() -> void:
	print("Coast: clocks and workshops")
	var prefs=root.get_node("Preferences")
	var old:bool=prefs.soft_light
	prefs.soft_light=false
	world.island_light.refresh(world)
	check(not world.island_light.visible,"disable postprocessing entirely")
	prefs.soft_light=true
	world.island_light.refresh(world)
	check(world.island_light.visible,"restore postprocessing")
	prefs.soft_light=old
	var mill:Dictionary=build.get_structure_info_at(192,350).get("data",{})
	if mill.is_empty():
		check(false,"recover relocated grain mill")
		return
	check(kitchen.collect(mill),"collect earlier batch")
	var menu=game.container_shop_modal
	gm.add_item("wheat",3)
	gm.add_item("iron_ore",11)
	check(kitchen.fill(mill,db.preparations.grain_mill[0]),"fill from the bag")
	clear_popups()
	menu.open_cookpot(mill)
	await capture("mill")
	check(kitchen.start(mill) and kitchen.minutes_left(mill)==12,"twelve minute flour")
	game._close_all_modals()
	await settle()
	gm.ui_modal_open=false
	check(build.place_structure(193,350,"stone_furnace"),"furnace beside the mill")
	var furnace:Dictionary=build.get_structure_info_at(193,350).get("data",{})
	furnace.fuel=240
	check(gm.smelting.start(furnace,db.furnace_recipes[2],5) and kitchen.minutes_left(furnace)==60,"batch smelting 5 ingots = 15 seconds")
	tm._process(1.50)
	check(kitchen.minutes_left(mill)==6 and kitchen.minutes_left(furnace)==54,"same clock advances two tasks")
	menu.open_cookpot(mill)
	clear_popups()
	await capture("grinding")
	game._close_all_modals()
	await settle()
	gm.ui_modal_open=false
	tm._process(1.50)
	check(kitchen.collect(mill) and not kitchen.collect(furnace),"fast station finishes first")
	menu.open_furnace(furnace)
	clear_popups()
	await capture("furnace")
	game._close_all_modals()
	await settle()
	gm.ui_modal_open=false
	tm._process(12)
	var ingots:int=gm.count_item("iron_ingot")
	check(kitchen.collect(furnace) and gm.count_item("iron_ingot")==ingots+5,"collect five ingots once")

func _trail() -> void:
	print("Coast: mountain and caves")
	var m=world.mountain
	m.magic.rank=2
	for j in [1,2]:
		m.history[str(j)]={"hp":{},"spirits":[0,0],"drops":[],"animals":{}}
	m.enter(3)
	check(m.active and m.level==3,"summit loaded")
	warp(m.TOP)
	clear_popups()
	await capture("summit")
	if use_renderer:
		tm.time_of_day=.88
		await capture("moon-peak")
		tm.time_of_day=.28
	m.lookout.open()
	for i in 6:
		check(m.lookout.direction==i,"vista "+str(i))
		await capture("vista"+str(i))
		m.lookout._turn(1)
	m.lookout.close()
	m.leave()
	var cave=world.caves
	var pixels=load("res://assets/cavern_art.gd")
	for tile in pixels.GROUND_TILES:
		var texture:Texture2D=pixels.sprite(tile,0)
		check(texture.get_size()==Vector2(32,32) and texture==pixels.sprite(tile,0),"cached floor piece "+tile)
	for orientation in 2:
		var dim:=Vector2(80,32) if orientation==0 else Vector2(32,88)
		check(pixels.sprite("moor",orientation).get_size()==dim,"ferry bollards fit both axes")
	check(pixels.sprite("mouth",0,cave.Art.GEM[0]).get_size()==Vector2(96,80),"entrance arch framed")
	if use_renderer:
		var outside:Vector2i=world.world_to_tile(hero.global_position)
		for i in 3:
			warp(cave.entrances[i]+Vector2i.DOWN*3)
			world.chunk_stream.update_active_chunks(true)
			clear_popups()
			if i==0:
				await capture("mineshaft")
				continue
			cave.enter(i,1)
			var label:="ferry" if i==1 else "cart"
			check(cave.active and cave.layout.passage==label,"starter passage "+label)
			warp(cave.layout.gate-cave.layout.exit_dir*3)
			clear_popups()
			await capture(label)
			cave.leave()
		warp(outside)
		world.chunk_stream.update_active_chunks(true)
	cave.enter(0,10)
	check(cave.active and cave.depth==10,"deep altar loaded")
	warp(cave.layout.gate+Vector2i(0,2))
	clear_popups()
	await capture("altar")
	for mob in cave.monsters.duplicate():
		mob.take_damage(500,Vector2.ZERO)
	check(cave.state.open,"cleared the altar")
	if use_renderer:await create_timer(2.05).timeout
	clear_popups()
	await capture("treasure")
	var relics:int=gm.count_item("deep_relic")
	cave.interact()
	check(cave.state.claimed and gm.count_item("deep_relic")==relics+1,"first altar grants display relic")
	cave.leave()

func _atlas() -> void:
	var original:Dictionary=world.explored_chunks.duplicate()
	for land in world.generator.island.land_chunks:
		world.explored_chunks["%d,%d"%[land.x,land.y]]=true
	warp(Vector2i(192,346))
	clear_popups()
	await settle()
	var loaded:int=world.chunks.size()
	var timer:=Time.get_ticks_usec()
	game.map_pause_modal.open_map()
	var initial:=Time.get_ticks_usec()-timer
	check(world.chunks.size()==loaded,"atlas never loads unexplored chunk data")
	await capture("full-chart")
	game.map_pause_modal.close_modal()
	await settle()
	timer=Time.get_ticks_usec()
	game.map_pause_modal.open_map()
	var cached:=Time.get_ticks_usec()-timer
	print("Coast: atlas (all explored) ",initial/1000.0,"ms, reopen ",cached/1000.0,"ms")
	check(game.map_pause_modal._atlas._stamps.size()==world.explored_chunks.size(),"all explored areas appear on chart")
	game.map_pause_modal.close_modal()
	world.explored_chunks.assign(original)
	await settle()
	game.map_pause_modal.open_map()
	check(game.map_pause_modal._atlas._stamps.size()==original.size(),"restore earlier discoveries without leaking new ones")
	game.map_pause_modal.close_modal()
	await settle()

func _upgrade_station_save() -> void:
	# 模拟旧档中室内外各有一台石磨和一堆已烤好食物的篝火。
	var data:=payload()
	var now:float=tm.game_minutes()
	var task:={"output":"flour","count":1,"minutes":40,"finish":now+20,"ingredients":["wheat"]}
	data.world.interior_structures["1,9"]={"id":"grain_mill","job":task,"slots":[null,null,null,null]}
	for entry in [[192,350,"flour"],[191,350,"grilled_fish"]]:
		var sp=world.split_tile(entry[0],entry[1])
		var station:Dictionary=data.world.modified_chunks["%d,%d"%[sp[0],sp[1]]].structures["%d,%d"%[sp[2],sp[3]]]
		station.job=task.duplicate(true) if entry[2]=="flour" else {"output":entry[2],"finish":now-5,"count":1}
	for field in ["lengths","house_style","harbor"]:
		data.world.erase(field)
	check(schema.accepts(data),"accept pre-clock station data")
	world.start_world(12345,JSON.parse_string(JSON.stringify(data)))
	hero=world.player
	await settle()
	var inside:Dictionary=world.interior_data.structures.get("1,9",{})
	var outside:Dictionary=world.construction.outdoor_structure(192,350).get("data",{})
	var fire:Dictionary=world.construction.outdoor_structure(191,350).get("data",{})
	for station in [inside,outside]:
		check(kitchen.minutes_left(station)==6 and station.get("job",{}).get("pace")==2,"restore actual older half-done station")
	check(fire.has("job") and kitchen.minutes_left(fire)==0,"completed campfire on disk stays ready")
	var modern:=payload()
	check(schema.accepts(modern),"upgraded data can be saved")
	world.start_world(12345,JSON.parse_string(JSON.stringify(modern)))
	hero=world.player
	await settle()
	outside=world.construction.outdoor_structure(192,350).get("data",{})
	check(kitchen.minutes_left(outside)==6,"loading a second time keeps the new deadline")
