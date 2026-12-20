extends "res://tests/harvest_ui_check.gd"
var db
var farm
var ui
var preview := false

func setup() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	root.size = Vector2i(1280,720)
	root.get_node("SfxManager").muted = true
	gm = root.get_node("GameManager")
	db = root.get_node("ItemDB")
	tm = root.get_node("TimeManager")
	gm.reset_player_state()
	gm.in_game = true
	gm.gold = 20000
	tm.load_state({"day":34,"weather":"sunny","time_of_day":0.23})
	tm.paused = false
	game.title_screen.hide()
	game.hud.show()
	world = game.world
	world.show()
	world.start_world(12345,{"world":{"landscape_version":2}}) # 固定山谷坐标的场景
	world.player._camera.reset_smoothing()
	world.player._camera.force_update_scroll()
	farm = world.ranch
	ui = game.pasture
	for x in range(89,104):
		for y in range(92,101):
			var sp = world._split_tile(x,y)
			var ch = world._ensure_chunk(sp[0],sp[1])
			if ch.props.erase("%d,%d"%[sp[2],sp[3]]):
				world._remove_view(Vector2i(x,y),"prop")
			world.set_outdoor_tile_type(x,y,"grass")
	for x in range(90,93):
		for y in range(95,98):
			world.set_outdoor_tile_type(x,y,"water")
	for row in [["coop",93,95],["barn",96,93],["kennel",99,94],["stable",101,96],["pigpen",93,99],["hutch",98,99]]:
		check(world.place_structure(row[1],row[2],row[0]),"build "+row[0])
		farm.yards["%d,%d"%[row[1],row[2]]].auto = false

func hit(k: String) -> void:
	await settle()
	check(ui._regions.has(k),"UI target "+k)
	if ui._regions.has(k):
		click(ui._origin()+ui._regions[k].get_center())
	await settle()

func snap(k: String) -> void:
	if not preview:
		return
	var dir := "res://../docs/animal-preview/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for i in 8:
		await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(dir+k+".png")==OK,k)

func next_day(n:=1) -> void:
	for i in n:
		tm.day += 1
		world.on_new_day(tm.day,false,tm.get_season())

func run() -> void:
	setup()
	await settle()
	var art = root.get_node("ArtDB")
	check(db.animals.size()==28,"species count")
	for id in db.animals:
		var c: Dictionary = db.animals[id]
		check(art.animals.has(id+"0") and art.animals.has(id+"1"),"art "+id)
		for k in c.preferred+c.produce+c.drops:
			check(db.items.has(k.get_slice(":",0)),"linked item "+k)
		if c.zone!="":
			var mob = load("res://scenes/entities/creature.gd").new()
			world.ysort_root.add_child(mob)
			mob.setup(id,world.player.global_position+Vector2(40,0))
			tm.time_of_day = 0.8 if c.period=="night" else 0.23
			mob._physics_process(0.01)
			check(mob.visible and mob.hp==c.hp,"spawn "+id)
			mob.queue_free()
	tm.time_of_day=0.23
	game.container_shop_modal.open_shop()
	await settle()
	key(KEY_V)
	await hit("buy")
	check(farm.herd.size()==1 and gm.gold==19850,"buy hen")
	await snap("market")
	await hit("tab/guide")
	await snap("guide")
	key(KEY_ESCAPE)
	for id in ["duck","goose","cow","sheep","pig","dog","cat","horse"]:
		check(farm.buy(id),"buy "+id)
	check(not world.dismantle_structure(93,95),"occupied building protected")
	gm.add_item("wheat",2)
	check(farm.feed(farm.herd.a1,"wheat"),"feed favorite")
	check(not farm.feed(farm.herd.a1,"wheat") and gm.count_item("wheat")==1,"no double feed")
	next_day(4)
	check(farm.herd.a1.clock==4,"four days")
	farm.collect("93,95")
	farm.collect("96,93")
	check(gm.count_item("egg")==4 and gm.count_item("duck_egg")==2 and gm.count_item("goose_egg")==1,"egg cycles")
	check(gm.count_item("cow_dung")==8 and gm.count_item("milk")==4,"cow cycles")
	check(gm.count_item("manure")>=12,"consolidated manure output")
	check(gm.count_item("duck_down")==1 and gm.count_item("goose_down")==1,"down cycles")
	world.till_tile(97,96)
	check(world.fertilize(97,96,"wet_dung") and world.get_fertility(97,96)==62 and world.get_tile_type(97,96)=="tilled_wet","wet manure")
	game.hud._toast_box.hide()
	game.hud._hover_panel.modulate.a=0
	world._floating_texts.clear()
	farm._process(0.4)
	await settle()
	await snap("pasture")
	world.player._interact_with_structure(Vector2i(96,93),{"id":"barn"})
	await hit("graze")
	check(not farm.yards["96,93"].pasture,"barn toggle")
	key(KEY_ESCAPE)
	next_day()
	check(farm.herd.a4.clock==4,"missed feed pauses")
	check(world.place_structure(95,95,"silo") and world.place_structure(96,95,"trough") and world.place_structure(98,95,"collector"),"automation")
	gm.add_item("fiber",30)
	farm.deposit("95,95",30)
	next_day()
	check(farm.herd.a4.clock==5 and farm.yards["95,95"].feed==27,"automated feed")
	check(farm.yards["98,95"].goods.size()>0,"automated output")
	farm.requested.emit("home","98,95")
	await snap("collector")
	key(KEY_ESCAPE)
	gm.add_item("owl_egg")
	check(farm.hatch("99,94","owl_egg"),"owl hatch starts")
	var owl = farm.herd.a10
	next_day(3)
	check(owl.state=="DOMESTICATED","owl hatch complete")
	farm.command(owl,"follow")
	check(farm.follower("owl"),"follow")
	farm.injure(farm.herd.a7,100)
	check(farm.herd.a7.injury==2,"hurt dog")
	next_day(2)
	check(farm.herd.a7.hp==75 and farm.herd.a7.injury==0,"dog heals")
	var horse = farm.herd.a9
	gm.add_item("horse_saddle")
	farm.equip(horse,"horse_saddle")
	check(farm.mount(horse.uid) and farm.ride_id()=="horse" and horse.bag.size()==4,"saddle")
	await snap("ride")
	key(KEY_R)
	check(not farm.flying and farm.riding=="","dismount")
	check(horse.mode=="stay" and farm.views.has(horse.uid) and farm.views[horse.uid].global_position.distance_to(world.player.global_position)<40.0,"dismount stays in place")
	check(farm.summon_mount(horse.uid) and farm.summoning_uid==horse.uid and world.player.motion.action=="whistle","summon mount triggers whistle")
	for _s in 40:
		farm._process(0.05)
	check(farm.riding==horse.uid and farm.summoning_uid=="","whistle summon mounts player")
	farm.stop_ride()
	check(farm.riding=="" and horse.mode=="stay","stop_ride parks mount")
	gm.add_item("falcon_egg")
	check(farm.hatch("101,96","falcon_egg"),"falcon egg")
	next_day(4)
	var falcon = farm.herd.a11
	check(falcon.age==0 and falcon.state=="DOMESTICATED","juvenile")
	next_day()
	check(falcon.age==0,"no progress without food")
	gm.add_item("raw_meat",3)
	for i in 3:
		farm.feed(falcon,"raw_meat")
		next_day()
	gm.add_item("falcon_saddle")
	farm.equip(falcon,"falcon_saddle")
	check(farm.mount(falcon.uid) and farm.flying,"falcon flight")
	world.player.global_position = farm.pos("91,96")
	check(not farm.mount(falcon.uid) and farm.flying,"reject lake landing")
	world.player.global_position = farm.pos("96,96")
	check(farm.mount(falcon.uid) and not farm.flying,"safe landing")
	var before: Dictionary = JSON.parse_string(JSON.stringify(farm.snapshot()))
	var data = JSON.parse_string(JSON.stringify({"world":world.serialize_world_deltas(),"time":tm.serialize(),"player":gm.serialize_player()}))
	world.start_world(12345,data)
	var after: Dictionary = JSON.parse_string(JSON.stringify(farm.snapshot()))
	for k in before:
		check(after[k]==before[k],"save roundtrip "+k)
	key(KEY_V)
	await hit("pick/a9")
	await snap("command")
	key(KEY_ESCAPE)
	await settle()
	var goat = load("res://scenes/entities/creature.gd").new()
	world.ysort_root.add_child(goat)
	goat.setup("wild_goat",world.player.global_position+Vector2(24,0))
	gm.add_item("lead")
	gm.add_item("lettuce",4)
	key(KEY_F)
	check(farm.herd.has("a12") and farm.herd.a12.state=="TAMING","capture goat")
	# Day 1 already has initial treat; next day advances to 1/3
	next_day(1)
	check(farm.herd.a12.progress==1 and farm.herd.a12.state=="TAMING","taming day 1")
	# Without manual feeding, sunny pasture must NOT advance taming for free
	farm.yards["96,93"].pasture = true
	next_day(1)
	check(farm.herd.a12.progress==1,"missed taming feed pauses even on sunny pasture")
	# Feeding preferred food completes taming over remaining 2 days
	for i in 2:
		check(farm.feed(farm.herd.a12,"lettuce"),"taming feed %d"%i)
		next_day(1)
	check(farm.herd.has("a12") and farm.herd.a12.id=="goat","goat domesticated")
	# Test multi-silo fallback (nearest silo empty, second silo within 10 tiles has feed)
	check(world.place_structure(94,95,"silo"),"second silo")
	farm.yards["95,95"].feed = 0.0
	farm.yards["94,95"].feed = 20.0
	farm.yards["96,93"].pasture = false
	var cow_clock_before: int = farm.herd.a4.clock
	next_day(1)
	check(farm.herd.a4.clock==cow_clock_before+1 and farm.yards["94,95"].feed<20.0,"multi-silo fallback")
	# Test relocate & dismiss (with mount gear refund) and dismantle after emptying
	horse = farm.herd.a9
	falcon = farm.herd.a11
	check(world.place_structure(101,94,"stable"),"second stable")
	check(farm.relocate(horse.uid,"101,94") and horse.home=="101,94","relocate mount")
	check(farm.dismiss(horse.uid) and not farm.herd.has(horse.uid),"dismiss mount")
	check(farm.yards["101,94"].goods.any(func(s): return s.id=="horse_saddle"),"dismiss refunds saddle")
	farm.collect("101,94")
	check(world.dismantle_structure(101,94),"dismantle emptied stable")
	# Test mount injury cannot be bypassed by food, heals with bandage or 3 days rest
	farm.injure(falcon,100)
	check(falcon.injury==3,"mount injury 3 days")
	gm.add_item("raw_meat",1)
	check(not farm.feed(falcon,"raw_meat"),"injured mount rejects food bypass")
	next_day(3)
	check(falcon.injury==0 and falcon.hp==db.animals.falcon.hp,"mount recovers naturally")
	# Test freshness bands merge within same tier, separate far tiers, and spoil after 12 days
	var box = [{"id":"egg","count":2,"age":1.0},{"id":"honey","count":1}]
	check(gm.same_stack(box[0],{"id":"egg","age":2.0,"count":1}),"same freshness tier stacks")
	check(not gm.same_stack(box[0],{"id":"egg","age":11,"count":1}),"separate aged food")
	for i in 11:
		farm.age_food(box,1.0)
	check(box[0].id=="spoiled" and box[0].count==2 and box[1].id=="honey","preservation")
	# Test rare eggs/live animals protected from selling and truffle price raised
	check(not db.is_sellable("falcon_egg") and not db.is_sellable("live_bunny") and db.get_sell_price("truffle")==95,"economy & rare egg protection")
	# Test contextual wild animal hint and dog real fetch behavior
	var deer = load("res://scenes/entities/creature.gd").new()
	world.ysort_root.add_child(deer)
	deer.setup("oak_boar",world.player.global_position+Vector2(30,0))
	check(farm.context_hint().contains("[F]"),"contextual wild animal hint")
	deer.queue_free()
	farm.command(farm.herd.a7,"follow")
	farm._process(0.3)
	var dog_view = farm.views.get("a7")
	check(dog_view!=null,"dog follow view")
	if dog_view!=null:
		world.spawn_dropped_item(world.player.global_position+Vector2(90,0),"raw_meat",1,false)
		var meat_drop = world.ysort_root.get_child(-1)
		meat_drop._age = 0.5
		dog_view._process(0.05)
		check(dog_view.fetch_target==meat_drop and not dog_view.carrying,"dog runs to fetch instead of teleporting")
		meat_drop.queue_free()
	gm.in_game = false
	game.queue_free()
	await process_frame
	print("Animal checks finished. Failures: ",failures)
	quit(failures)
