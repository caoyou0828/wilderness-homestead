extends SceneTree
## Soil, harvesting, quality and production regression. Runs entirely in memory.
var checks := 0
var failures := 0
var game
var gm
var tm
var world
var db
var art
var soil
var kitchen
var crops

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures<35:
			push_error(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	gm = root.get_node("GameManager")
	tm = root.get_node("TimeManager")
	db = root.get_node("ItemDB")
	art = root.get_node("ArtDB")
	kitchen = load("res://autoload/kitchen_rules.gd")
	soil = load("res://autoload/soil_rules.gd")
	crops = load("res://autoload/crop_rules.gd")
	root.get_node("SfxManager").muted = true
	game.title_screen.hide()
	gm.in_game = true
	tm.paused = false
	world = game.world
	world.show()
	fresh(1)
	soil_math()
	fields()
	harvest_tools()
	legacy_plots()
	inventory()
	all_recipes()
	matching()
	machines()
	gm.in_game = false
	game.queue_free()
	await process_frame
	print("Farm & kitchen checks: ",checks," | failures: ",failures)
	quit(failures)

func fresh(day: int) -> void:
	gm.reset_player_state()
	tm.load_state({"day":day,"weather":"sunny","time_of_day":0.25})
	world.start_world(12345,{"world":{"landscape_version":2}}) # 固定山谷坐标的场景

func clear_tile(x: int, y: int, till := false) -> void:
	var sp = world._split_tile(x,y)
	var chunk = world._ensure_chunk(sp[0],sp[1])
	if chunk.props.erase("%d,%d" % [sp[2],sp[3]]):
		world._remove_view(Vector2i(x,y),"prop")
	world.set_outdoor_tile_type(x,y,"grass")
	if till:
		check(world.till_tile(x,y,true),"till %d,%d" % [x,y])

func morning(rain := true) -> void:
	tm.day += 1
	tm.weather = "rainy" if rain else "sunny"
	world.on_new_day(tm.day,rain,tm.get_season())

func reload_memory() -> void:
	var save: Dictionary = JSON.parse_string(JSON.stringify({"world":world.serialize_world_deltas(),"player":gm.serialize_player(),"time":tm.serialize()}))
	tm.load_state(save.time)
	gm.load_player_dict(save.player)
	world.start_world(12345,save)

func use(index: int, x: int, y: int) -> void:
	gm.set_selected_slot(index)
	world.player._action_cooldown = 0.0
	world.player._perform_primary_action(world.tile_to_world_center(Vector2i(x,y)))
	world.player._update_strike(0.19)

func soil_math() -> void:
	var levels := [0,29,30,69,70,100]
	for i in levels.size():
		var f: int = levels[i]
		var band: int = i/2
		check(soil.band(f)==band,"band %d" % f)
		var buckets := [0,0,0,0]
		for roll in 100:
			buckets[soil.grade(f,roll)] += 1
		check(buckets==soil.ODDS[band],"quality thresholds %d" % f)
		for moisture in ["dry","wet"]:
			for v in 5:
				check(art.kitchen.has("soil/%s_%d_%d" % [moisture,band,v]),"soil texture")
	var unrestricted := 0
	var helped := 0
	for definition in db.crops.values():
		var id: String = definition.id
		check(definition.min_fertility>=0 and definition.min_fertility<=70 and definition.soil_cost>0,id+" parameters")
		var tool := "hand"
		if definition.growth in ["tuber","root","bulb"]:
			tool = "hoe"
		if definition.growth in ["cut","paddy","grain"]:
			tool = "sickle"
		check(tool==definition.harvest_tool,id+" harvest type")
		if definition.min_fertility==0:
			unrestricted += 1
			check(soil.rate(definition,0)==10,id+" zero fertility")
		else:
			check(soil.rate(definition,definition.min_fertility-1)==5,id+" below min")
		check(soil.rate(definition,definition.min_fertility)==10,id+" at minimum")
		if soil.harvest_delta(definition)>0:
			helped += 1
		for level in [0,29,50,69,70,100]:
			var p := {"id":id,"mature":false,"days_grown":0}
			var expected := ceili(definition.grow_days*10.0/soil.rate(definition,level))
			var n := 0
			while n<100 and not p.mature:
				check(soil.remaining(definition,p,level)==expected-n,id+" days remaining")
				soil.grow(definition,p,level)
				n += 1
			check(n==expected and p.mature and p.quality in [0,1,2,3],id+" exact harvest day")
			var before := p.duplicate(true)
			soil.grow(definition,p,100)
			check(p==before,id+" no reroll")
			if definition.regrow_days>0:
				crops.start_regrowth(p)
				check(not p.has("quality") and not p.has("soil_sum") and soil.progress(p)==0,id+" resets")
				check(soil.remaining(definition,p,level)==ceili(definition.regrow_days*10.0/soil.rate(definition,level)),id+" regrowth")
	check(unrestricted>0 and helped==4,"unrestricted crops and four nitrogen fixers")
	print("Soil simulation: ",db.crops.size()," varieties, ",unrestricted," no minimum, ",helped," legumes")

func fields() -> void:
	fresh(31)
	var x := 97
	var y := 96
	clear_tile(x,y,true)
	check(world.get_fertility(x,y)==50,"default fertility")
	var item: Dictionary = db.get_item("compost")
	check(soil.fertilizer_preview(item,50,{"id":"tomato"}).contains("100% → 120%"),"preview faster crop")
	check(soil.fertilizer_preview(item,20,{"id":"tomato"}).contains("50% → 100%"),"preview recover minimum")
	check(soil.fertilizer_preview(item,90,{}).contains("90 → 100"),"preview cap")
	check(soil.fertilizer_preview(item,99,{"id":"tomato","mature":true}).contains("星级已定"),"preview harvest lock")
	gm.add_item("manure",2)
	gm.add_item("compost",2)
	gm.add_item("bone_meal",2)
	use(0,x,y)
	check(world.get_fertility(x,y)==65 and gm.count_item("manure")==1,"manure +15")
	use(1,x,y)
	check(world.get_fertility(x,y)==90 and gm.count_item("compost")==1,"compost +25")
	use(2,x,y)
	check(world.get_fertility(x,y)==100 and gm.count_item("bone_meal")==1,"clamp 100")
	use(2,x,y)
	use(2,96,96)
	check(gm.count_item("bone_meal")==1,"full or untilled soil saves item")
	world.set_fertility(x,y,-30)
	check(world.get_fertility(x,y)==0,"clamp 0")
	use(2,x,y)
	check(world.get_fertility(x,y)==35,"bone meal +35")
	check(not world.plant_seed(x,y,"tomato_seed"),"no support")
	gm.add_item("trellis",4)
	clear_tile(96,96,true)
	check(not world.plant_seed(96,96,"tomato_seed") and gm.count_item("trellis")==4,"do not trap farmer")
	var levels := [39,40,70]
	for i in 3:
		if i>0:
			clear_tile(x+i,y,true)
		world.set_fertility(x+i,y,levels[i])
		check(world.plant_seed(x+i,y,"tomato_seed"),"plant trellised crop")
		check(not world.is_circle_walkable(world.tile_to_world_center(Vector2i(x+i,y)),7.0),"physical trellis")
	morning(true)
	check(soil.progress(world.get_crop_at(x,y))==0,"dry day")
	for i in 5:
		morning()
	check(soil.progress(world.get_crop_at(x,y))==25 and soil.progress(world.get_crop_at(x+1,y))==50 and soil.progress(world.get_crop_at(x+2,y))==60,"half normal fast after five wet days")
	reload_memory()
	check(world.get_fertility(x,y)==39 and world.get_crop_at(x,y).tenths==5 and world.get_crop_at(x,y).soil_sum==195,"retains half day and history")
	check(not world.is_circle_walkable(world.tile_to_world_center(Vector2i(x,y)),7.0),"trellis blocks after load")
	for day in range(6,21):
		morning()
		for i in 3:
			check(world.get_crop_at(x+i,y).mature==(day>=[20,10,9][i]),"tomato duration %d / %d" % [levels[i],day])
	var grade: int = world.get_crop_at(x,y).quality
	check(world.fertilize(x,y,"bone_meal") and world.get_crop_at(x,y).quality==grade,"fertilizer cannot reroll mature produce")
	check(world.harvest_or_pick(x+2,y) and world.get_fertility(x+2,y)==63,"charge soil per harvest")
	for i in 3:
		morning()
	check(world.harvest_or_pick(x+2,y) and world.get_fertility(x+2,y)==56,"charge on regrowth")
	check(world.clear_crop(x+2,y) and gm.count_item("trellis")==2,"refund one trellis")
	check(world.is_circle_walkable(world.tile_to_world_center(Vector2i(x+2,y)),7.0),"clear unblocks")
	fresh(1)
	clear_tile(x,y,true)
	gm.add_item("trellis",1)
	check(world.plant_seed(x,y,"pea_seed"),"plant peas")
	var pea: Dictionary = world.get_crop_at(x,y)
	pea.mature = true
	check(world.harvest_or_pick(x,y) and world.get_fertility(x,y)==60,"legume returns net 10")
	world.set_fertility(x,y,99)
	pea.mature = true
	check(world.harvest_or_pick(x,y) and world.get_fertility(x,y)==100,"legume clamps")

func drop_total(id: String, q := -1) -> int:
	var total := 0
	for node in world.ysort_root.get_children():
		if node.get("item_id")==id and not node.is_queued_for_deletion() and (q<0 or node.quality==q):
			total += node.count
	return total

func harvest_tools() -> void:
	fresh(1)
	gm.add_item("stone_hoe")
	gm.add_item("sickle")
	for i in 2:
		var id: String = ["potato","wheat"][i]
		var target := Vector2i(97,96+i)
		clear_tile(target.x,target.y,true)
		check(world.plant_seed(target.x,target.y,id+"_seed"),"plant "+id)
		var c: Dictionary = world.get_crop_at(target.x,target.y)
		var expected: int = gm.inventory[i].durability
		use(i,target.x,target.y)
		check(gm.inventory[i].durability==expected and not c.mature,"young plant safe")
		c.mature = true
		c.quality = 3
		check(not world.harvest_or_pick(target.x,target.y) and not world.clear_crop(target.x,target.y),"hand/clear cannot bypass "+id)
		use(1-i,target.x,target.y)
		check(not world.get_crop_at(target.x,target.y).is_empty() and world.get_fertility(target.x,target.y)==50,"wrong tool "+id)
		use(i,target.x,target.y)
		check(gm.inventory[i].durability==expected-1 and world.get_crop_at(target.x,target.y).is_empty(),"tool contact "+id)
		check(world.get_fertility(target.x,target.y)==50-db.get_crop(id).soil_cost,"soil charged "+id)
		check(drop_total(id,3)>=1,"grade on ground "+id)
	gm.add_item("gold_hoe")
	gm.set_selected_slot(2)
	world.player._charge_timer = 1.1
	var area: Array = world.player._get_charged_aoe_tiles()
	check(area.size()>1,"multi tile hoe")
	for t in area:
		clear_tile(t.x,t.y,true)
		check(world.plant_seed(t.x,t.y,"potato_seed"),"aoe planting")
		world.get_crop_at(t.x,t.y).mature = true
	world.player._release_aoe_charge()
	for t in area:
		check(world.get_crop_at(t.x,t.y).is_empty() and world.get_fertility(t.x,t.y)==36,"multi tile harvest")
	for species in ["wild_rabbit","forest_slime","rock_boar"]:
		var animal = load("res://scenes/entities/creature.gd").new()
		world.ysort_root.add_child(animal)
		animal.setup(species,world.player.global_position+Vector2(40,0))
		animal._manure_time = 0
		animal._physics_process(0.01)
		animal._die()
	check(drop_total("manure")==2 and drop_total("bone_meal")==3,"animal manure & monster bone meal")

func legacy_plots() -> void:
	fresh(31)
	gm.add_item("trellis",1)
	clear_tile(97,96,true)
	check(world.plant_seed(97,96,"tomato_seed"),"legacy tomato")
	var c: Dictionary = world.get_crop_at(97,96)
	c.mature = true
	c.erase("trellis")
	var old_pos: Vector2 = world.tile_to_world_center(Vector2i(97,96))
	world.player.global_position = old_pos
	var save: Dictionary = JSON.parse_string(JSON.stringify({"world":world.serialize_world_deltas(),"player":gm.serialize_player()}))
	for ch in save.world.modified_chunks.values():
		ch.erase("fertility")
	world.start_world(12345,save)
	var restored: Dictionary = world.get_crop_at(97,96)
	check(restored.trellis and restored.mature and restored.quality==0,"legacy mature crop gains a standing rack, no reroll")
	check(world.get_fertility(97,96)==50,"legacy plot defaults to 50")
	check(world.is_circle_walkable(world.player.global_position,8.5) and world.player.global_position.distance_to(old_pos)<=46,"move one tile from rack")
	world.player.respawn_position = old_pos
	world.player._trigger_respawn()
	check(world.is_circle_walkable(world.player.global_position,8.5),"respawn clear of rack")
	var grape: Dictionary = crops.forecast(db.get_crop("grape"),"autumn",30,0)
	check(grape.duration==30 and grape.picks.is_empty() and grape.first==210,"slow grape crosses winter and ripens next fall")
	check(not game.almanac._sowing_tip(0).contains("0 日播"),"no invalid deadline")

func inventory() -> void:
	fresh(1)
	for q in 4:
		world.spawn_dropped_item(world.player.global_position,"tomato",4,false,q)
		var drop = world.ysort_root.get_child(-1)
		drop._process(0.4)
		check(gm.inventory[q]!=null and int(gm.inventory[q].get("quality",0))==q,"pickup grade %d"%q)
		check(db.slot_price(gm.inventory[q])==roundi(23.0*[1,1.25,1.6,2][q]),"sale multiplier")
	gm.swap_slots(gm.inventory,0,gm.inventory,3)
	check(gm.inventory[0].quality==3 and gm.inventory[0].count==4,"swap unmatched grades")
	gm.split_slot_half(gm.inventory,0)
	check(gm.inventory[4].quality==3 and gm.inventory[4].count==2,"split keeps grade")
	gm.sort_and_merge_inventory()
	check(gm.inventory[0].count==4 and gm.inventory[4]==null,"only merge matching grades")
	var box := [null,null,null,null,null,null]
	game.container_shop_modal._transfer_single(gm.inventory,0,box,false)
	check(box[0].quality==3 and box[0].count==1,"single transfer")
	check(gm.quick_stack_to_container(box)==4 and gm.count_item("tomato")==0,"quick stack")
	gm.sort_container_array(box)
	var grades := {}
	for i in 4:
		grades[int(box[i].get("quality",0))]=int(box[i].count)
		gm.transfer_slot_to_array(box,i,gm.inventory)
	check(grades=={0:4,1:4,2:4,3:4},"chest grade counts")
	for i in 4:
		if gm.inventory[i].get("quality",0)==3:
			var before: int = gm.gold
			gm.economy.sell(i,false)
			check(gm.gold-before==46,"stall premium")
			gm.transfer_slot_to_array(gm.inventory,i,gm.shipping_bin,true)
	reload_memory()
	check(gm.shipping_bin[0].quality==3 and gm.shipping_bin[0].count==3 and db.slot_price(gm.shipping_bin[0])==46,"shipping inventory save")
	check(gm.count_item("tomato")==12,"quality group count after load")
	var choices: Array = kitchen.find_in_bag(["tomato","tomato","tomato","tomato","tomato"])
	check(choices.size()==5 and gm.inventory[choices[-1]].quality==1,"auto use low grades first")

func station(id: String, contents := []) -> Dictionary:
	var slots := []
	for ingredient in contents:
		slots.append({"id":ingredient,"count":1})
	slots.resize(4)
	return {"id":id,"slots":slots}

func elapse(minutes: int) -> void:
	var time: float = tm.game_minutes()+minutes
	tm.day = floori(time/1440.0)+1
	tm.time_of_day = fposmod(time,1440.0)/1440.0

func all_recipes() -> void:
	tm.load_state({"day":1,"time_of_day":0.25})
	var tested := 0
	var used := {}
	var outputs := {}
	var formulas := {}
	for machine in db.preparations:
		gm.reset_player_state()
		var craft: Dictionary = db.get_recipe_for_structure(machine)
		check(not craft.is_empty() and art.kitchen.has("prop/"+machine) and art.kitchen.has("item/"+machine),"craft & sprites "+machine)
		for id in craft.ingredients:
			gm.add_item(id,craft.ingredients[id])
		if craft.station=="workbench":
			check(not gm.can_craft(craft,{}),"requires workbench "+machine)
		check(gm.craft_recipe(craft,{"workbench":true}) and gm.count_item(machine)==1,"craft "+machine)
		for recipe in db.preparations[machine]:
			tested += 1
			gm.reset_player_state()
			var who: String = recipe.output
			outputs[who] = true
			check(art.kitchen.has("item/"+who) and not db.get_item(who).is_empty(),"product "+who)
			check(recipe.ingredients.size() in [1,2,3,4] and recipe.count>0 and recipe.minutes>=0,"batch parameters "+who)
			var sorted: Array = recipe.ingredients.duplicate()
			sorted.sort()
			var signature: String = machine+"|"+"|".join(sorted)
			check(not formulas.has(signature),"unique recipe "+signature)
			formulas[signature] = true
			var structure := station(machine)
			for id in recipe.ingredients:
				var input: String = "fiber" if id=="@organic" else id
				used[input] = true
				check(kitchen.accepts(machine,input) and gm.add_item(input)==0,"valid input "+input)
			check(kitchen.fill(structure,recipe),"fill "+who)
			check(gm.inventory.count(null)==gm.inventory.size(),"consume once "+who)
			check(not kitchen.fill(structure,recipe),"cannot overfill "+who)
			structure.slots.reverse()
			var chosen: Dictionary = kitchen.result(machine,structure.slots)
			check(chosen.get("output","")==who and int(chosen.count)==int(recipe.count),"order independent "+who)
			if machine=="cookpot":
				check(db.evaluate_cookpot(kitchen.ids(structure.slots))==who,"exact recipe precedence "+who)
				for p in kitchen.choices(machine,structure.slots):
					check(not p.recipe.get("family",false),"exact dish hides unrelated substitutions")
			check(kitchen.start(structure) and structure.slots.count(null)==4,"start "+who)
			if recipe.minutes>0:
				check(kitchen.minutes_left(structure)==recipe.minutes,"start timer "+who)
				check(not kitchen.start(structure) and not kitchen.collect(structure),"no double batch "+who)
				elapse(int(recipe.minutes)-1)
				check(kitchen.minutes_left(structure)==1 and not kitchen.collect(structure),"not early "+who)
				elapse(1)
				check(kitchen.minutes_left(structure)==0 and kitchen.collect(structure),"finish "+who)
			check(gm.count_item(who)==recipe.count and not structure.has("job"),"output "+who)
			check(not kitchen.collect(structure),"cannot collect twice "+who)
	for c in db.crops.values():
		check(kitchen.is_organic(c.produce_id),c.name+" compostable")
		check(used.has(c.produce_id) or c.growth=="flower",c.name+" used in cooking")
	var available := {}
	for id in used:
		if not outputs.has(id):
			available[id] = true
	for _iteration in 8:
		for machine in db.preparations:
			for r in db.preparations[machine]:
				if r.ingredients.all(func(y): return y=="@organic" or available.has(y)):
					available[r.output] = true
	for id in outputs:
		check(available.has(id),"reachable production chain "+id)
	for r in db.cookpot_recipes:
		gm.reset_player_state()
		var pot := station("cookpot",r.example)
		check(db.evaluate_cookpot(r.example)==r.output,"classic example "+r.output)
		check(kitchen.start(pot) and pot.has("job"),"classic dish starts simmering "+r.output)
		elapse(16)
		check(kitchen.collect(pot) and gm.count_item(r.output)==1,"classic dish "+r.output)
	check(tested==108 and outputs.has("honey_eggs") and db.cookpot_recipes.size()==7,"recipes covered")
	print("Tested batches: ",tested," exact, ",db.cookpot_recipes.size()," family dishes")

func matching() -> void:
	gm.reset_player_state()
	var pot := station("cookpot")
	gm.add_item("tomato",1,{"quality":3})
	gm.add_item("scallion")
	gm.add_item("noodles")
	gm.add_item("wheat",2)
	gm.add_item("onion",3)
	gm.add_item("raw_meat",2)
	gm.add_item("wood")
	check(not kitchen.put(pot,6) and not kitchen.put(pot,-1),"non-food stays in bag")
	check(kitchen.put(pot,0) and pot.slots[0].quality==3,"insert starred tomato")
	var choices: Array = kitchen.choices("cookpot",pot.slots)
	var exact := 0
	var family := 0
	for p in choices:
		if p.recipe.get("family",false):
			family += 1
		else:
			exact += 1
		var next: Array = kitchen.ids(pot.slots)+p.missing
		check(db.evaluate_cookpot(next)==p.recipe.output,"recommendations agree with outcome")
	check(exact==6 and family>0 and choices[0].recipe.output=="tomato_noodles" and choices[0].can_fill,"partial tomato suggestions")
	check(kitchen.withdraw(pot,0) and gm.inventory[0].quality==3,"withdraw preserves quality")
	check(kitchen.fill(pot,choices[0].recipe) and kitchen.start(pot) and pot.has("job"),"cook from inventory starts background simmer")
	check(gm.count_item("tomato_noodles")==0 and gm.count_item("tomato")==0,"noodle ingredients consumed while simmering")
	elapse(32)
	check(kitchen.collect(pot) and gm.count_item("tomato_noodles")==1,"collect cooked noodles")
	var bin := station("compost_bin")
	var compost: Dictionary = db.preparations.compost_bin[0]
	gm.reset_player_state()
	gm.add_item("fiber",2)
	check(not kitchen.fill(bin,compost) and gm.count_item("fiber")==2 and bin.slots.count(null)==4,"failed batch is atomic")
	gm.add_item("potato",1,{"quality":2})
	gm.add_item("wild_flower")
	check(kitchen.fill(bin,compost) and gm.count_item("potato")==1,"mixed organic favors low grade")
	check(kitchen.start(bin) and kitchen.minutes_left(bin)==180,"ferment 3 organics")
	elapse(180)
	gm.inventory.fill({"id":"wood","count":99})
	gm.inventory[0] = {"id":"compost","count":db.get_max_stack("compost")-1}
	check(not kitchen.collect(bin) and bin.job.count==1,"partial output stays")
	gm.inventory[1] = null
	check(kitchen.collect(bin) and gm.inventory[1].id=="compost" and gm.inventory[1].count==1,"collect last item")
	pot = station("cookpot",["tomato","noodles","scallion"])
	check(kitchen.start(pot) and pot.job.output=="tomato_noodles","cookpot queues background job")
	elapse(32)
	check(not kitchen.collect(pot) and pot.has("job"),"full bag keeps finished dish in pot")
	gm.inventory[1] = null
	check(kitchen.collect(pot) and gm.count_item("tomato_noodles")==1,"no finished dish lost")
	pot = station("cookpot",["wood","tomato"])
	check(not kitchen.start(pot) and kitchen.ids(pot.slots).size()==2,"unsupported old slots recoverable")
	gm.inventory[2] = null
	check(kitchen.withdraw(pot,0) and kitchen.ids(pot.slots).size()==1,"legacy withdrawal")
	var all_ingredients := []
	gm.reset_player_state()
	for id in db.items:
		if kitchen.accepts("cookpot",id):
			all_ingredients.append(id)
			gm.add_item(id,2)
	for id in all_ingredients:
		pot = station("cookpot",[id])
		var offers: Array = kitchen.choices("cookpot",pot.slots)
		check(offers.size()>0,"ingredient has recipe "+id)
		for p in offers:
			check(db.evaluate_cookpot([id]+p.missing)==p.recipe.output,"accurate suggestions for "+id)
			check(p.can_fill==kitchen.missing_from_bag(p.missing).is_empty(),"accurate stock "+id)
	print("Checked recommendations for ",all_ingredients.size()," ingredients")

func machines() -> void:
	fresh(30)
	tm.time_of_day = 0.95
	var x := 92
	var y := 97
	for id in db.preparations:
		clear_tile(x,y)
		check(world.place_structure(x,y,id),"deploy "+id)
		var unit: Dictionary = world.get_structure_info_at(x,y).data
		check(unit.slots.size()==4 and unit.slots.count(null)==4,"capacity "+id)
		x += 1
		if x==96:
			x += 1
	var bin: Dictionary = world.get_structure_info_at(92,y).data
	check(bin.id=="compost_bin","compost bin on map")
	gm.add_item("fiber",2)
	gm.add_item("manure")
	check(kitchen.fill(bin,db.preparations.compost_bin[1]) and kitchen.start(bin),"start timed batch in world")
	check(not world.dismantle_structure(92,y),"cannot destroy running batch")
	var mill: Dictionary = world.get_structure_info_at(93,y).data
	gm.add_item("wheat",1,{"quality":2})
	check(kitchen.put(mill,0),"load stone mill")
	reload_memory()
	bin = world.get_structure_info_at(92,y).data
	mill = world.get_structure_info_at(93,y).data
	check(kitchen.minutes_left(bin)==120 and mill.slots[0].quality==2,"save active and unstarted jobs")
	check(world.dismantle_structure(93,y) and drop_total("wheat",2)==1,"dismantle refunds graded ingredient")
	elapse(80)
	check(tm.day==31 and kitchen.minutes_left(bin)==40,"job crosses season")
	reload_memory()
	bin = world.get_structure_info_at(92,y).data
	check(kitchen.minutes_left(bin)==40,"cross-season save")
	elapse(40)
	check(not world.dismantle_structure(92,y) and kitchen.collect(bin),"ready product stays until collected")
	check(world.dismantle_structure(92,y) and gm.count_item("compost")==3,"dismantle idle station")
	world._set_interior_mode(true,false)
	var inside := Vector2i(-1,-1)
	for row in range(2,12):
		for col in range(2,12):
			if world.can_place_structure(col,row,"kneading_board"):
				inside = Vector2i(col,row)
				break
		if inside.x>=0:
			break
	check(inside.x>=0 and world.place_structure(inside.x,inside.y,"kneading_board"),"indoor food processing")
	if inside.x>=0:
		var board: Dictionary = world.get_structure_info_at(inside.x,inside.y).data
		gm.add_item("flour")
		check(kitchen.fill(board,db.preparations.kneading_board[0]) and kitchen.start(board),"indoor dough")
		reload_memory()
		board = world.get_structure_info_at(inside.x,inside.y).data
		elapse(1440)
		check(kitchen.collect(board) and gm.count_item("dough")==1,"saved indoor job across day")
