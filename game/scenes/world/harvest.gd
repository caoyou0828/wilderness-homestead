extends RefCounted
## 采集、采矿、伐木、作物收获与宝箱掉落。
var world: MainWorld
const Shore := preload("res://scripts/shore_rules.gd")
const Trees := preload("res://scripts/tree_rules.gd")

func _init(owner: MainWorld) -> void:
	world = owner

func hit_prop(tx: int, ty: int, tool_type: String, power: int, tool_tier: int = 1) -> bool:
	if world.in_interior:
		return false
	var prop := world.get_prop_at(tx,ty)
	if prop.is_empty():
		return false
	var ptype := String(prop.get("type", ""))
	var center_pos := world.tile_to_world_center(Vector2i(tx, ty))

	if ptype in Shore.NAMES and ptype != "coconut_palm":
		return false
	if ptype in ["tree", "stump", "dead_tree", "tree_sapling","coconut_palm"]:
		if tool_type != "axe":
			EventBus.toast_requested.emit("需要装备【斧头】才能砍伐树木。", Color("#ffb74d"))
			return false
		SfxManager.play("chop")
		var leaf_col := Color("#52ab56")
		if TimeManager.get_season() == "autumn":
			leaf_col = Color("#f28b30")
		elif TimeManager.get_season() == "winter":
			leaf_col = Color("#e0f2f1")
		world.spawn_hit_particles(center_pos, Color("#8d5a2b"), 5)
		if ptype in ["tree","coconut_palm"]:
			world.spawn_hit_particles(center_pos + Vector2(0, -18), leaf_col, 4)
	elif ptype in ["rock", "copper_vein", "iron_vein", "gold_vein", "diamond_vein", "ruin_pillar"]:
		if tool_type != "pickaxe":
			EventBus.toast_requested.emit("需要装备【镐子】才能开采岩石与矿脉。", Color("#ffb74d"))
			return false
		var req_tier := int(prop.get("min_tier", 1))
		if tool_tier < req_tier:
			var req_name := "铜镐/铁镐" if req_tier == 2 else "铁镐/金镐"
			SfxManager.play("error")
			EventBus.toast_requested.emit("当前镐子等级不足！开采该矿脉至少需要【%s】。" % req_name, Color("#ef5350"))
			return false
		SfxManager.play("mine")
		var pcol := Color("#9ba2ae")
		match ptype:
			"copper_vein": pcol = Color("#4db6ac")
			"iron_vein": pcol = Color("#d9824c")
			"gold_vein": pcol = Color("#ffd54f")
			"diamond_vein": pcol = Color("#00e5ff")
		world.spawn_hit_particles(center_pos, pcol, 7)
	elif ptype == "berry_bush":
		if tool_type != "axe":
			return harvest_or_pick(tx, ty)
		SfxManager.play("chop")
		world.spawn_hit_particles(center_pos, Color("#3a8c44"), 5)
	elif ptype == "wild_hive":
		SfxManager.play("chop")
		world.spawn_hit_particles(center_pos + Vector2(0, -10), Color("#ffb300"), 8)
		world.anger_bee_hive(Vector2i(tx, ty), center_pos)
	else:
		return harvest_or_pick(tx, ty)

	prop["hp"] = int(prop.get("hp", 25)) - power
	var cdata := {}
	var lkey := ""
	var break_tex: Texture2D
	if world.caves.active:
		break_tex = ArtDB.get_prop_texture(ptype)
		world.caves.rock_hit(Vector2i(tx,ty),prop)
	else:
		var sp := world.split_tile(tx,ty)
		cdata = world.chunk_stream.ensure_chunk(sp[0],sp[1])
		lkey = "%d,%d" % [sp[2],sp[3]]
		cdata["dirty"] = true
		break_tex = world.views.shake(tx, ty, "prop")

	EventBus.floating_text_requested.emit(center_pos + Vector2(0, -18), "-%d" % power, Color("#ffcc80"))

	if int(prop["hp"]) <= 0:
		var fall_dir := 1.0 if world.player == null or center_pos.x >= world.player.global_position.x else -1.0
		world.overlay_root.break_prop(Vector2i(tx, ty), ptype, break_tex, fall_dir)
		if not world.caves.active:
			world.chunk_stream.erase_prop(cdata, lkey)
			world.views.remove(Vector2i(tx, ty), "prop")
		match ptype:
			"coconut_palm":
				world.spawn_dropped_item(center_pos,"wood",3)
				world.spawn_dropped_item(center_pos,"fiber",2)
				if Shore.can_pick(ptype,prop,world.player):
					world.spawn_dropped_item(center_pos,"coconut",2)
			"tree":
				var species := _species(tx,ty,prop)
				var profile: Dictionary = ItemDB.trees[species]
				var loot: Dictionary = profile.timber.duplicate()
				loot.wood = randi_range(int(profile.wood[0]),int(profile.wood[1]))
				loot[profile.seed] = 1
				if Trees.ripe(species,prop):
					loot[profile.product] = int(loot.get(profile.product,0)) + int(profile.amount)
				for id: String in loot:
					world.spawn_dropped_item(center_pos,id,int(loot[id]))
			"dead_tree", "stump":
				world.spawn_dropped_item(center_pos, "wood", randi_range(1, 2))
			"tree_sapling":
				var seed := String(ItemDB.trees[_species(tx,ty,prop)].seed)
				world.spawn_dropped_item(center_pos,seed,1)
			"rock", "ruin_pillar":
				world.spawn_dropped_item(center_pos, "stone", randi_range(2, 4))
			"copper_vein":
				world.spawn_dropped_item(center_pos, "copper_ore", randi_range(2, 3))
				world.spawn_dropped_item(center_pos, "stone", 1)
			"iron_vein":
				world.spawn_dropped_item(center_pos, "iron_ore", randi_range(2, 3))
				world.spawn_dropped_item(center_pos, "stone", 1)
			"gold_vein":
				world.spawn_dropped_item(center_pos, "gold_ore", randi_range(2, 3))
				world.spawn_dropped_item(center_pos, "stone", 1)
			"diamond_vein":
				world.spawn_dropped_item(center_pos, "raw_diamond", randi_range(1, 2))
			"berry_bush":
				world.spawn_dropped_item(center_pos, "wood", 1)
				if randf() < 0.5:
					world.spawn_dropped_item(center_pos, "berry_seed", 1)
			"wild_hive":
				world.spawn_dropped_item(center_pos, "honey", randi_range(2, 3))
				world.spawn_dropped_item(center_pos, "wax", randi_range(2, 3))
				world.spawn_dropped_item(center_pos, "queen", 1)
				world.anger_bee_hive(Vector2i(tx, ty), center_pos)
				world.spawn_hit_particles(center_pos + Vector2(0, -10), Color("#ffd54f"), 12)
				EventBus.toast_requested.emit("打破了野生蜂巢！获得蜂蜜、蜂蜡与【蜂后】，快躲避狂怒的蜂群！按 Tab 可制作养蜂箱。", Color("#ffd54f"))
	return true

func _species(tx: int, ty: int, tree: Dictionary) -> String:
	return world.generator.tree_species(Vector2i(tx,ty),world.get_biome_at(tx,ty),tree)

func has_ripe_apple(tx: int, ty: int, tree: Dictionary) -> bool:
	return tree.get("type") == "tree" and _species(tx,ty,tree) == "apple" and Trees.ripe("apple",tree)

func can_hand_gather(tx: int, ty: int) -> float:
	if world.in_interior:
		return 0.0
	var sp := world.split_tile(tx, ty)
	var cdata := world.chunk_stream.ensure_chunk(sp[0], sp[1])
	if cdata.is_empty():
		return 0.0
	var lkey := "%d,%d" % [sp[2], sp[3]]
	if cdata["crops"].has(lkey):
		var crop: Dictionary = cdata["crops"][lkey]
		if bool(crop.get("mature", false)):
			var cdef := ItemDB.get_crop(String(crop.get("id", "")))
			if not cdef.is_empty() and String(cdef.get("harvest_tool", "")) == "hand":
				return 0.30
	if cdata["props"].has(lkey):
		var prop: Dictionary = cdata["props"][lkey]
		var ptype := String(prop.get("type", ""))
		if ptype in Shore.NAMES:
			return 0.32 if Shore.can_pick(ptype,prop,world.player) else 0.0
		match ptype:
			"tree":
				if Trees.ripe(_species(tx,ty,prop),prop):
					return 0.34
			"berry_bush":
				if bool(prop.get("has_fruit", true)):
					return 0.34
			"grass_tuft", "wild_flower", "mushroom_patch":
				return 0.30
			"twig_pile", "pebble_pile":
				return 0.36
			"wild_radish":
				return 0.38
	return 0.0

func shake_gather_target(tx: int, ty: int) -> void:
	world.views.shake(tx, ty, "crop")
	world.views.shake(tx, ty, "prop")
	var center_pos := world.tile_to_world_center(Vector2i(tx, ty))
	var prop := world.get_prop_at(tx, ty)
	var pcol := Color("#81c784")
	var ptype := String(prop.get("type", ""))
	if ptype in Shore.COLORS:
		pcol = Shore.COLORS[ptype]
	elif ptype == "pebble_pile":
		pcol = Color("#b0bec5")
	elif ptype in ["twig_pile", "wild_radish"]:
		pcol = Color("#a17954")
	elif ptype == "berry_bush":
		pcol = Color("#e57373")
	world.spawn_hit_particles(center_pos + Vector2(0, -6), pcol, 3)

# 从采收的任意一角向外找完整方阵。每株只参加一次，额外奖品不改变四株的正常收成。
func giant_group(at: Vector2i, plant: Dictionary) -> Array[Vector2i]:
	if not SoilRules.GIANTS.has(plant.id) or not SoilRules.giant_eligible(plant):
		return []
	for offset in [Vector2i.ZERO,Vector2i.LEFT,Vector2i.UP,-Vector2i.ONE]:
		var corner:Vector2i=at+offset
		var cells:Array[Vector2i]=[corner,corner+Vector2i.RIGHT,corner+Vector2i.DOWN,corner+Vector2i.ONE]
		var match_all:=true
		for cell in cells:
			var other:=world.get_crop_at(cell.x,cell.y)
			if other.get("id")!=plant.id or not SoilRules.giant_eligible(other):
				match_all=false
				break
		if match_all:
			return cells
	return []

func _collect_giant(at:Vector2i, plant:Dictionary) -> void:
	var cells:=giant_group(at,plant)
	if cells.is_empty():
		return
	for cell in cells:
		var crop:=world.get_crop_at(cell.x,cell.y)
		crop.prize_claimed=true
		world.chunk_stream.at_tile(cell.x,cell.y).dirty=true
	var id:String=SoilRules.GIANTS[plant.id]
	var center:=world.tile_to_world_center(at)
	world.spawn_dropped_item(center,id,1,true,3)
	world.spawn_hit_particles(center-Vector2(0,16),Color("#ffcc63"),16)
	EventBus.toast_requested.emit("丰收奖  ★★★  %s   ·   可放在农舍陈列台上"%ItemDB.get_item_name(id),Color("#ffe298"))
	SfxManager.play("intro_chime")

func harvest_or_pick(tx: int, ty: int, tool: String = "hand") -> bool:
	if world.in_interior:
		return false
	var sp := world.split_tile(tx, ty)
	var cdata := world.chunk_stream.ensure_chunk(sp[0], sp[1])
	if cdata.is_empty():
		return false
	var lkey := "%d,%d" % [sp[2], sp[3]]
	var center_pos := world.tile_to_world_center(Vector2i(tx, ty))
	var autumn_bonus := 1 if (TimeManager.get_season() == "autumn" and randf() < 0.30) else 0

	if cdata["crops"].has(lkey):
		var crop: Dictionary = cdata["crops"][lkey]
		if bool(crop.get("mature", false)):
			var cid := String(crop["id"])
			var cdef := ItemDB.get_crop(cid)
			if cdef.is_empty():
				return false
			if tool != cdef.harvest_tool:
				if tool == "hand":
					EventBus.toast_requested.emit(cdef.name + "需要" + SoilRules.harvest_tip(cdef) + "。", Color("#ffe0a3"))
				return false
			var soil_value := world.get_fertility(tx,ty)
			var grade := int(crop.get("quality",0))
			if not crop.has("quality"):
				grade = SoilRules.grade(soil_value,randi_range(0,99))
			var pollinated := world.cultivation.flower_bonus(tx, ty, cdef)
			var qty := randi_range(int(cdef.yield_min), int(cdef.yield_max)) + autumn_bonus + int(pollinated)
			world.spawn_dropped_item(center_pos, String(cdef.produce_id), qty, true, grade)
			if SoilRules.GIANTS.has(cid):
				_collect_giant(Vector2i(tx,ty),crop)
			world.voyage.remember("harvest")
			if cid=="wheat":
				world.spawn_dropped_item(center_pos,"fiber",2)
			var delta := SoilRules.harvest_delta(cdef)
			world.set_fertility(tx,ty,soil_value+delta)
			if delta > 0:
				EventBus.floating_text_requested.emit(center_pos - Vector2(0,24),"豆科养地 +%d" % (world.get_fertility(tx,ty)-soil_value),Color("#ccf392"))
			var runner: bool = cdef.growth == "runner"
			var new_plant := false
			if runner:
				# 走茎每两茬育出一株子苗。以同种种子入包，把种植位置留给玩家选择。
				var picks := int(crop.get("runner_picks", 0)) + 1
				crop["runner_picks"] = picks % 2
				new_plant = picks == 2
			if new_plant or (not runner and randf() < float(cdef.bonus_seed_chance)):
				world.spawn_dropped_item(center_pos, String(cdef.seed_id), 1)
				if new_plant:
					EventBus.floating_text_requested.emit(center_pos - Vector2(0,16), "走茎分株 +1", Color("#d4ffae"))
			if int(cdef.regrow_days) > 0:
				CropRules.start_regrowth(crop)
				world.views.refresh_at(tx, ty, "crop")
			else:
				world.cultivation.remove_crop(tx, ty, cdata, lkey)
			cdata["dirty"] = true
			var soil := CropRules.underground(cdef)
			world.spawn_hit_particles(center_pos, Color("#c9874a") if soil else Color("#81c784"), 9 if soil else 6)
			if pollinated:
				EventBus.floating_text_requested.emit(center_pos, "授粉 +1", Color("#ffe190"))
			SfxManager.play("till" if soil else "pickup")
			return true

	if tool != "hand":
		return false
	if cdata["props"].has(lkey):
		var prop: Dictionary = cdata["props"][lkey]
		var ptype := String(prop.get("type", ""))
		if ptype in Shore.NAMES:
			return tool == "hand" and Shore.gather(world,cdata,lkey,Vector2i(tx,ty))
		match ptype:
			"tree":
				var species := _species(tx,ty,prop)
				if Trees.ripe(species,prop):
					var profile: Dictionary = ItemDB.trees[species]
					prop.species = species
					prop["picked_day"] = TimeManager.day
					cdata["dirty"] = true
					world.views.refresh_at(tx, ty, "prop")
					var yields := {profile.product: int(profile.amount) + autumn_bonus}
					if profile.product != profile.seed and randf() < 0.22:
						yields[profile.seed] = 1
					world.collect_forage(center_pos + Vector2(0, -20), yields)
					world.spawn_hit_particles(center_pos + Vector2(0, -32), Color("#ffcb6f"), 5)
					SfxManager.play("pickup")
					return true
			"berry_bush":
				if bool(prop.get("has_fruit", true)):
					prop["has_fruit"] = false
					prop["regrow"] = 0
					cdata["dirty"] = true
					world.views.refresh_at(tx, ty, "prop")
					var bloot := {"berry": randi_range(2, 3) + autumn_bonus}
					if randf() < 0.22:
						bloot["berry_seed"] = 1
					world.collect_forage(center_pos, bloot)
					world.spawn_hit_particles(center_pos, Color("#e53935"), 5)
					SfxManager.play("pickup")
					return true
			"grass_tuft":
				world.chunk_stream.erase_prop(cdata, lkey)
				cdata["dirty"] = true
				world.views.remove(Vector2i(tx, ty), "prop")
				var gloot := {"fiber": randi_range(1, 2)}
				if randf() < 0.24:
					gloot[ItemDB.random_seasonal_seed(TimeManager.get_season())] = 1
				world.collect_forage(center_pos, gloot)
				world.spawn_hit_particles(center_pos, Color("#7cb342"), 5)
				SfxManager.play("pickup")
				return true
			"wild_flower":
				world.chunk_stream.erase_prop(cdata, lkey)
				cdata["dirty"] = true
				world.views.remove(Vector2i(tx, ty), "prop")
				world.collect_forage(center_pos, {"wild_flower": 1})
				SfxManager.play("pickup")
				return true
			"mushroom_patch":
				world.chunk_stream.erase_prop(cdata, lkey)
				cdata["dirty"] = true
				world.views.remove(Vector2i(tx, ty), "prop")
				world.collect_forage(center_pos, {"mushroom": randi_range(1, 2)})
				SfxManager.play("pickup")
				return true
			"wild_radish":
				world.chunk_stream.erase_prop(cdata, lkey)
				cdata["dirty"] = true
				world.views.remove(Vector2i(tx, ty), "prop")
				world.collect_forage(center_pos, {"radish": 1, "radish_seed": 1})
				SfxManager.play("pickup")
				return true
			"twig_pile":
				world.chunk_stream.erase_prop(cdata, lkey)
				cdata["dirty"] = true
				world.views.remove(Vector2i(tx, ty), "prop")
				world.collect_forage(center_pos, {"wood": randi_range(1, 2)})
				SfxManager.play("pickup")
				return true
			"pebble_pile":
				world.chunk_stream.erase_prop(cdata, lkey)
				cdata["dirty"] = true
				world.views.remove(Vector2i(tx, ty), "prop")
				world.collect_forage(center_pos, {"stone": randi_range(1, 2)})
				SfxManager.play("pickup")
				return true
	return false

func open_ruin_chest(anchor: Vector2i, sdata: Dictionary) -> void:
	if bool(sdata.get("opened", false)):
		EventBus.toast_requested.emit("这个古老遗迹宝箱已经开启过了。", Color("#b0bec5"))
		return
	sdata["opened"] = true
	world.voyage.remember("ruin")
	var sp := world.split_tile(anchor.x, anchor.y)
	var cdata := world.chunk_stream.ensure_chunk(sp[0], sp[1])
	if not cdata.is_empty():
		cdata["dirty"] = true
	world.views.refresh_at(anchor.x, anchor.y, "structure")

	var cpos := world.tile_to_world_center(anchor)
	SfxManager.play("chest_open")
	world.spawn_hit_particles(cpos, Color("#ffd54f"), 14)

	var bonus_gold := randi_range(45, 95)
	GameManager.add_gold(bonus_gold)
	world.spawn_dropped_item(cpos, "copper_ingot", randi_range(1, 2))
	world.spawn_dropped_item(cpos, "torch", 2)
	if randf() < 0.35:
		world.spawn_dropped_item(cpos, "herb_salve", 1)
	world.spawn_dropped_item(cpos, "arrow", randi_range(10, 16))
	world.spawn_dropped_item(cpos, ItemDB.random_seasonal_seed(TimeManager.get_season()), randi_range(2, 3))

	var rare_gears := ["miner_helmet", "glow_ring", "harvest_ring", "traveler_cloak", "ranger_leggings", "fur_mantle"]
	var prize_gear: String = rare_gears[randi() % rare_gears.size()]
	world.spawn_dropped_item(cpos, prize_gear, 1)

	EventBus.toast_requested.emit("开启遗迹宝箱！获得 +%d 金币、铜锭、火把与【%s】！" % [bonus_gold, ItemDB.get_item_name(prize_gear)], Color("#ffe082"))
