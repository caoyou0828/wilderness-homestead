extends RefCounted
## 耕地、肥力、灌溉、播种与清晨作物生长。
var world: MainWorld

func _init(owner: MainWorld) -> void:
	world = owner

## 三级自动洒水器执行喷灌（严格对应 3×3 / 4×4 / 5×5）
func trigger_sprinkler_at(tx: int, ty: int, sid: String, show_fx: bool = true) -> int:
	var offsets := ItemDB.get_sprinkler_offsets(sid)
	var watered_cnt := 0
	for off in offsets:
		var ntx := tx + off.x
		var nty := ty + off.y
		if world.get_outdoor_tile_type(ntx, nty) == "tilled_dry":
			world.set_outdoor_tile_type(ntx, nty, "tilled_wet")
			watered_cnt += 1
		if show_fx and not world.in_interior:
			var sp := world.split_tile(ntx, nty)
			if world.chunk_stream.is_chunk_active(sp[0], sp[1]) and randf() < 0.55:
				world.spawn_hit_particles(world.tile_to_world_center(Vector2i(ntx, nty)), Color("#4fc3f7"), 2)
	if show_fx and not world.in_interior:
		SfxManager.play("water")
	return watered_cnt

# 未单独记录的耕格一律按 50 处理，这样旧地图也不需要重建或翻耕。
func get_fertility(tx: int, ty: int) -> int:
	var sp := world.split_tile(tx,ty)
	var chunk := world.chunk_stream.ensure_chunk(sp[0],sp[1])
	var key := "%d,%d" % [sp[2],sp[3]]
	return clampi(int(chunk.get("fertility",{}).get(key,SoilRules.DEFAULT)),0,100)

func set_fertility(tx: int, ty: int, amount: int) -> void:
	if world.in_interior or world.get_outdoor_tile_type(tx,ty) not in ["tilled_dry","tilled_wet"]:
		return
	var sp := world.split_tile(tx,ty)
	var chunk := world.chunk_stream.ensure_chunk(sp[0],sp[1])
	var key := "%d,%d" % [sp[2],sp[3]]
	var before := int(chunk.fertility.get(key,SoilRules.DEFAULT))
	var value := clampi(amount,0,100)
	chunk.fertility[key] = value
	chunk.dirty = true
	if SoilRules.band(before) != SoilRules.band(value):
		world.views.redraw_terrain("%d,%d" % [sp[0],sp[1]])

func fertilize(tx: int, ty: int, item_id: String) -> bool:
	var amount := int(ItemDB.get_item(item_id).get("fertility_bonus",0))
	if amount <= 0 or world.in_interior or world.get_tile_type(tx,ty) not in ["tilled_dry","tilled_wet"]:
		EventBus.toast_requested.emit("只能在室外耕地上施肥。",Color("#ffb74d"))
		return false
	var previous := get_fertility(tx,ty)
	if previous >= 100:
		EventBus.toast_requested.emit("地力已满，肥料已保留。",Color("#ffeaad"))
		return false
	set_fertility(tx,ty,previous+amount)
	if item_id=="wet_dung":
		water_tile(tx,ty,true)
	var here := world.tile_to_world_center(Vector2i(tx,ty))
	var now := get_fertility(tx,ty)
	EventBus.floating_text_requested.emit(here,"地力 +%d · %s" % [now-previous,SoilRules.label(now)],Color("#b8ff90"))
	world.spawn_hit_particles(here,Color("#d6b165"),7)
	SfxManager.play("till")
	return true

func till_tile(tx: int, ty: int, silent_fail: bool = false) -> bool:
	if world.in_interior:
		return false
	var ttype := world.get_tile_type(tx, ty)
	if not (ttype in ["grass", "savanna_grass", "forest_floor"]):
		return false
	if not world.get_prop_at(tx, ty).is_empty() or not world.get_structure_info_at(tx, ty).is_empty():
		if not silent_fail:
			EventBus.toast_requested.emit("请先清理该地块上的杂物再开垦。", Color("#ffb74d"))
		return false
	world.set_tile_type(tx, ty, "tilled_wet" if TimeManager.is_wet_weather() else "tilled_dry")
	world.spawn_hit_particles(world.tile_to_world_center(Vector2i(tx, ty)), Color("#8b5d36"), 5)
	if not silent_fail:
		SfxManager.play("till")
	return true

func water_tile(tx: int, ty: int, silent_sfx: bool = false) -> bool:
	if world.in_interior:
		return false
	var ttype := world.get_tile_type(tx, ty)
	if ttype == "tilled_dry":
		world.set_tile_type(tx, ty, "tilled_wet")
		world.spawn_hit_particles(world.tile_to_world_center(Vector2i(tx, ty)), Color("#4fc3f7"), 5)
		if not silent_sfx:
			SfxManager.play("water")
		return true
	return false

func near_water(tx: int, ty: int) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if (dx != 0 or dy != 0) and tx + dx >= 0 and ty + dy >= 0 and tx + dx < world.generator.size and ty + dy < world.generator.size:
				if world.get_outdoor_tile_type(tx + dx, ty + dy) in ["water", "waterfall"]:
					return true
	return false

# 按采摘时周围盛开的应季花卉判定。多株不叠加，跨区块也生效。
func flower_bonus(tx: int, ty: int, cdef: Dictionary) -> bool:
	if not CropRules.benefits_from_flowers(cdef):
		return false
	var r := CropRules.FLOWER_RANGE
	for y in range(ty - r, ty + r + 1):
		for x in range(tx - r, tx + r + 1):
			var neighbor := world.get_crop_at(x, y)
			if not neighbor.get("mature", false):
				continue
			var flower := ItemDB.get_crop(neighbor.id)
			if flower.get("growth") == "flower" and flower.seasons.has(TimeManager.get_season()):
				return true
	return false

func remove_crop(tx: int, ty: int, cdata: Dictionary, key: String) -> void:
	var plant: Dictionary = cdata.crops[key]
	cdata.crops.erase(key)
	cdata.erase("_habitats")
	cdata["dirty"] = true
	world.views.remove(Vector2i(tx, ty), "crop")
	if plant.get("trellis", false) and GameManager.add_item("trellis", 1) > 0:
		world.spawn_dropped_item(world.tile_to_world_center(Vector2i(tx, ty)), "trellis", 1)

func clear_crop(tx: int, ty: int) -> bool:
	var plant := world.get_crop_at(tx, ty)
	if plant.is_empty():
		return false
	# 成熟植株先结算本次收成，单收品种此时已经移除。
	if plant.get("mature", false):
		if not world.harvest_or_pick(tx, ty):
			return false
		if world.get_crop_at(tx, ty).is_empty():
			return true
	var sp := world.split_tile(tx, ty)
	var cdata := world.chunk_stream.ensure_chunk(sp[0], sp[1])
	remove_crop(tx, ty, cdata, "%d,%d" % [sp[2], sp[3]])
	world.spawn_hit_particles(world.tile_to_world_center(Vector2i(tx, ty)), Color("#be824d"), 7)
	SfxManager.play("till")
	if plant.get("trellis", false):
		EventBus.toast_requested.emit("已清株，收回藤架 ×1。", Color("#c5e18c"))
	return true

func sowing_error(tx: int, ty: int, cdef: Dictionary) -> String:
	if world.in_interior or world.get_tile_type(tx, ty) not in ["tilled_dry", "tilled_wet"]:
		return "请先用锄头开垦室外土地。"
	if not world.get_crop_at(tx, ty).is_empty() or not world.get_prop_at(tx, ty).is_empty() or not world.get_structure_info_at(tx, ty).is_empty():
		return "这块耕地已被占用。"
	if not cdef.seasons.has(TimeManager.get_season()):
		return "%s 适合在%s播种，种子已保留。" % [cdef.name, ItemDB.format_crop_seasons(cdef.id)]
	if CropRules.needs_trellis(cdef) and world.player != null:
		var rack_rect := Rect2(Vector2(tx,ty)*MainWorld.TILE_SIZE,Vector2.ONE*MainWorld.TILE_SIZE)
		if rack_rect.grow(8.5).has_point(world.player.global_position):
			return "藤架会挡路，请先离开这块地再播种。"
	if CropRules.needs_trellis(cdef) and GameManager.count_item("trellis") < 1:
		return "需要 1 座藤架。按 Tab 用木头 ×2 和干草 ×1 制作，或去货摊购买。"
	return ""

func can_plant_tree(tx: int, ty: int) -> bool:
	if world.in_interior or world.on_expedition or world.get_tile_type(tx,ty) not in ["grass","savanna_grass","forest_floor"]:
		return false
	return not world.is_tile_blocked(tx,ty,true)

func plant_seed(tx: int, ty: int, seed_item_id: String) -> bool:
	if world.in_interior:
		EventBus.toast_requested.emit("农舍室内地板上无法播种，请前往室外农田。", Color("#ffb74d"))
		return false
	var idef := ItemDB.get_item(seed_item_id)
	var sp := world.split_tile(tx, ty)
	var cdata := world.chunk_stream.ensure_chunk(sp[0], sp[1])
	if cdata.is_empty():
		return false
	var lkey := "%d,%d" % [sp[2], sp[3]]

	if bool(idef.get("plant_tree", false)):
		if not can_plant_tree(tx,ty):
			EventBus.toast_requested.emit("树种需要种在空旷的草地或林地上。", Color("#ffb74d"))
			return false
		var sapling := WorldGenerator.make_prop_dict("tree_sapling")
		var species := String(idef.get("tree_species",""))
		if species.is_empty():
			species = world.generator.tree_species(Vector2i(tx,ty),world.get_biome_at(tx,ty))
		sapling.species = species
		sapling.planted = true
		sapling.growth = 4 if seed_item_id == "tree_seed" else int(ItemDB.trees[species].growth)
		world.chunk_stream.set_prop(cdata, lkey, sapling)
		cdata["dirty"] = true
		if world.chunk_stream.is_chunk_active(sp[0], sp[1]):
			world.views.spawn("prop", Vector2i(tx, ty), sapling)
		SfxManager.play("till")
		return true

	var crop_id := String(idef.get("crop_id", ""))
	if crop_id.is_empty():
		return false
	var cdef := ItemDB.get_crop(crop_id)
	if cdef.is_empty():
		return false
	var reason := sowing_error(tx, ty, cdef)
	if not reason.is_empty():
		EventBus.toast_requested.emit(reason, Color("#ffb74d"))
		return false
	var rack := CropRules.needs_trellis(cdef)
	if rack and not GameManager.remove_item("trellis", 1):
		return false
	var crop_dict := {"id": crop_id, "days_grown": 0, "mature": false, "trellis": rack}
	if cdef.get("water_edge", false) and near_water(tx, ty):
		world.set_outdoor_tile_type(tx, ty, "tilled_wet")
	cdata["crops"][lkey] = crop_dict
	cdata.erase("_habitats")
	cdata["dirty"] = true
	if world.chunk_stream.is_chunk_active(sp[0], sp[1]):
		world.views.spawn("crop", Vector2i(tx, ty), crop_dict)
	SfxManager.play("pickup")
	return true

# 被占用的滩涂保留再生记录，移走地板、建筑或巢穴后才随下一次晨潮恢复。
func _replenish_shore(chunk: Dictionary, day: int, active: bool) -> void:
	var due: Dictionary = chunk.shore_returns
	for key in due.keys():
		var entry: Dictionary = due[key]
		if int(entry.day) > day or chunk.props.has(key) or chunk.crops.has(key):
			continue
		var local := Vector2i(int(key.get_slice(",",0)),int(key.get_slice(",",1)))
		var tile := Vector2i(chunk.cx,chunk.cy) * MainWorld.CHUNK_SIZE + local
		if chunk.tiles[local.y * MainWorld.CHUNK_SIZE + local.x] != "sand" or world.ranch.nests.has(world.ranch.key_at(tile)):
			continue
		if not world.construction.outdoor_structure(tile.x,tile.y).is_empty():
			continue
		var prop := WorldGenerator.make_prop_dict(entry.type)
		world.chunk_stream.set_prop(chunk, key, prop)
		due.erase(key)
		chunk.dirty = true
		if active:
			world.views.spawn("prop",tile,prop)

func _storm_wash_shore(new_day: int) -> void:
	# 雨雪次日潮水冲刷海湾：额外冲上漂流木与彩扇贝壳，并低概率带来漂流瓶或沉船漂流箱。
	var gen := world.generator
	if gen == null or gen.island == null:
		return
	var spawn := gen.spawn_tile
	var candidates: Array[Vector2i] = []
	for dy in range(-5, 6):
		for dx in range(-26, 27):
			var t := spawn + Vector2i(dx, dy)
			if absi(dx) <= 4 and absi(dy) <= 1:
				continue
			if t.x < 4 or t.y < 4 or t.x >= gen.size - 4 or t.y >= gen.size - 4:
				continue
			var d: float = gen.island.inland(Vector2(t) + Vector2.ONE * 0.5)
			if d < 0.4 or d > 4.6:
				continue
			var sp := world.split_tile(t.x, t.y)
			var cdata := world.chunk_stream.ensure_chunk(sp[0], sp[1])
			if cdata.is_empty():
				continue
			var lkey := "%d,%d" % [sp[2], sp[3]]
			if cdata.tiles[sp[3] * MainWorld.CHUNK_SIZE + sp[2]] != "sand":
				continue
			if cdata.props.has(lkey) or cdata.crops.has(lkey) or world.ranch.nests.has(world.ranch.key_at(t)):
				continue
			if not world.construction.outdoor_structure(t.x, t.y).is_empty():
				continue
			candidates.append(t)
	if candidates.is_empty():
		return
	candidates.shuffle()
	var placed := 0
	var special_kind := ""
	var roll_sp := randf()
	if roll_sp < 0.24:
		special_kind = "flotsam_chest"
	elif roll_sp < 0.66:
		special_kind = "drift_bottle"
	var want_extra := mini(candidates.size(), randi_range(4, 6))
	for i in range(want_extra):
		var tile := candidates[i]
		var kind := special_kind if (i == 0 and not special_kind.is_empty()) else ("drift_log" if i % 2 == 0 else "shell_fan")
		var sp2 := world.split_tile(tile.x, tile.y)
		var chunk2 := world.chunk_stream.ensure_chunk(sp2[0], sp2[1])
		var lkey2 := "%d,%d" % [sp2[2], sp2[3]]
		var prop := WorldGenerator.make_prop_dict(kind)
		world.chunk_stream.set_prop(chunk2, lkey2, prop)
		chunk2.dirty = true
		if world.chunk_stream.is_chunk_active(sp2[0], sp2[1]):
			world.views.spawn("prop", tile, prop)
		placed += 1
	if placed > 0:
		var bonus_tip := "好像还有罕见的漂流物！" if not special_kind.is_empty() else "去沙滩巡逻看看吧。"
		EventBus.toast_requested.emit("昨夜风雨退潮，海浪往沙滩冲上了新的漂流木与贝壳，" + bonus_tip, Color("#80deea"))

func on_new_day(new_day: int, wet_weather: bool, season: String) -> void:
	# 第 N 天的浇水在 N+1 日清晨结算，跨季也按浇水当天判断。
	world.ranch.daily(new_day)
	_tend_guarded_fields()
	var storm_wash := world.generator != null and world.generator.island != null and TimeManager.was_wet_yesterday()
	var yesterday := TimeManager.season_on(new_day - 1)
	for ckey in world.chunks.keys():
		var cdata: Dictionary = world.chunks[ckey]
		if not bool(cdata.get("dirty", false)) and not world.views.terrains.has(ckey):
			continue
		var parts := String(ckey).split(",")
		var cx := int(parts[0])
		var cy := int(parts[1])
		var active := world.chunk_stream.is_chunk_active(cx, cy)
		if cdata.has("shore_returns"):
			if storm_wash:
				for sr_entry in cdata.shore_returns.values():
					if sr_entry.get("type") in ["drift_log", "shell_fan"]:
						sr_entry["day"] = mini(int(sr_entry["day"]), new_day)
			_replenish_shore(cdata, new_day, active)
		var tiles: PackedStringArray = cdata["tiles"]
		var terrain_changed := false

		# 1. 先结算昨日湿耕地成长，并重置干湿状态
		for ly in range(MainWorld.CHUNK_SIZE):
			for lx in range(MainWorld.CHUNK_SIZE):
				var idx := ly * MainWorld.CHUNK_SIZE + lx
				var t := tiles[idx]
				if t != "tilled_wet" and t != "tilled_dry":
					continue
				var lkey := "%d,%d" % [lx, ly]
				var tx := cx * MainWorld.CHUNK_SIZE + lx
				var ty := cy * MainWorld.CHUNK_SIZE + ly
				var irrigated := false
				if cdata["crops"].has(lkey):
					var crop: Dictionary = cdata["crops"][lkey]
					var cdef := ItemDB.get_crop(crop.id)
					irrigated = cdef.get("water_edge", false) and near_water(tx, ty)
					if t == "tilled_wet" and not crop.mature and cdef.get("seasons", []).has(yesterday):
						SoilRules.grow(cdef,crop,int(cdata.fertility.get(lkey,SoilRules.DEFAULT)),crop.id=="rice" and world.ranch.paddy_bonus(Vector2i(tx,ty)))
						cdata["dirty"] = true
						# 室内过夜也要刷新仍驻留在内存中的室外作物。
						if world.views.terrains.has(ckey):
							world.views.refresh_at(tx, ty, "crop")
				var target := "tilled_wet" if wet_weather or irrigated else "tilled_dry"
				if t != target:
					tiles[idx] = target
					terrain_changed = true
					cdata["dirty"] = true

		# 2. 树苗与浆果丛自然生长
		for pkey in cdata["props"].keys():
			var prop: Dictionary = cdata["props"][pkey]
			var ptype := String(prop.get("type", ""))
			var pp := String(pkey).split(",")
			var tx2 := cx * MainWorld.CHUNK_SIZE + int(pp[0])
			var ty2 := cy * MainWorld.CHUNK_SIZE + int(pp[1])
			if ptype in ["tree","coconut_palm"] and prop.has("picked_day"):
				var interval := int(WorldGenerator.Shore.REGEN_DAYS.coconut_palm)
				if ptype == "tree":
					var species := world.generator.tree_species(Vector2i(tx2,ty2),world.generator.get_biome_at_tile(tx2,ty2),prop)
					interval = int(ItemDB.trees[species].interval)
				if new_day - int(prop.picked_day) == interval:
					world.views.refresh_at(tx2, ty2, "prop")
			if ptype == "tree_sapling" and season != "winter":
				prop["grow_days"] = int(prop.get("grow_days", 0)) + 1
				cdata.dirty = true
				if int(prop.grow_days) >= int(prop.get("growth",4)):
					var tree := WorldGenerator.make_prop_dict("tree")
					tree.species = world.generator.tree_species(Vector2i(tx2,ty2),world.generator.get_biome_at_tile(tx2,ty2),prop)
					tree.planted = true
					world.chunk_stream.set_prop(cdata, pkey, tree)
					if world.views.terrains.has(ckey):
						world.views.spawn("prop", Vector2i(tx2, ty2), tree)
				elif active:
					world.views.refresh_at(tx2,ty2,"prop")
			elif ptype == "berry_bush" and not bool(prop.get("has_fruit", true)) and season != "winter":
				prop["regrow"] = int(prop.get("regrow", 0)) + 1
				if int(prop["regrow"]) >= 3:
					prop["has_fruit"] = true
					prop["regrow"] = 0
					if active:
						world.views.refresh_at(tx2, ty2, "prop")

		# 3. 生态自然资源再生
		var center_b := String(cdata["biomes"][8 * MainWorld.CHUNK_SIZE + 8])
		var bdef := ItemDB.get_biome(center_b)
		var regen_days := int(bdef.get("regen_days", 3))
		if season == "spring":
			regen_days = maxi(1, regen_days - 1)
		if regen_days > 0 and (new_day % regen_days == 0) and cdata["props"].size() < 26:
			var lx2 := randi_range(1, MainWorld.CHUNK_SIZE - 2)
			var ly2 := randi_range(1, MainWorld.CHUNK_SIZE - 2)
			var lkey2 := "%d,%d" % [lx2, ly2]
			var tx3 := cx * MainWorld.CHUNK_SIZE + lx2
			var ty3 := cy * MainWorld.CHUNK_SIZE + ly2
			var t3 := tiles[ly2 * MainWorld.CHUNK_SIZE + lx2]
			if not cdata["props"].has(lkey2) and not cdata["crops"].has(lkey2) and not cdata["structures"].has(lkey2) and world.construction.outdoor_structure(tx3,ty3).is_empty():
				if world.mountain.trailhead.distance_to(Vector2i(tx3,ty3))>2.5 and not world.caves.entrances.any(func(p): return p.distance_to(Vector2i(tx3,ty3))<=2.5) and t3 in ["grass", "savanna_grass", "forest_floor", "rock_ground"]:
					var weights: Dictionary = ItemDB.get_biome(cdata.biomes[ly2 * MainWorld.CHUNK_SIZE + lx2]).get("prop_weights", {})
					var wkeys := weights.keys()
					if not wkeys.is_empty():
						var cand := String(wkeys[randi() % wkeys.size()])
						if cand != "tree":
							var new_prop := WorldGenerator.make_prop_dict(cand)
							world.chunk_stream.set_prop(cdata, lkey2, new_prop)
							if active:
								world.views.spawn("prop", Vector2i(tx3, ty3), new_prop)

		if terrain_changed:
			world.views.redraw_terrain(ckey)

	# 4. 执行全图三级自动洒水器清晨喷灌（3×3 / 4×4 / 5×5）
	var total_sprinkled := 0
	for sckey in world.construction.sprinkler_chunks():
		var scdata: Dictionary = world.chunks.get(sckey, {})
		if scdata.is_empty():
			continue
		var sparts := String(sckey).split(",")
		var scx := int(sparts[0])
		var scy := int(sparts[1])
		for skey in scdata["structures"].keys():
			var sdict: Dictionary = scdata["structures"][skey]
			var sid := String(sdict.get("id", ""))
			if int(ItemDB.get_item(sid).get("sprinkler_size", 0)) > 0:
				var lp := String(skey).split(",")
				total_sprinkled += trigger_sprinkler_at(scx * MainWorld.CHUNK_SIZE + int(lp[0]), scy * MainWorld.CHUNK_SIZE + int(lp[1]), sid, false)

	if total_sprinkled > 0:
		EventBus.toast_requested.emit("自动洒水器已为你清晨浇灌 %d 块农田！" % total_sprinkled, Color("#81d4fa"))
	if storm_wash:
		_storm_wash_shore(new_day)

# 按稻草人的覆盖范围汇总，只给已有作物的格子加一次地力。
func _tend_guarded_fields() -> void:
	var field := {}
	for chunk:Dictionary in world.chunks.values():
		for key:String in chunk.structures:
			if chunk.structures[key].id!="straw_guard":
				continue
			var anchor:=Vector2i(chunk.cx,chunk.cy)*MainWorld.CHUNK_SIZE+Vector2i(int(key.get_slice(",",0)),int(key.get_slice(",",1)))
			for offset in world.construction.guard_offsets():
				field[anchor+offset] = true
	for at:Vector2i in field:
		var chunk := world.chunk_stream.at_tile(at.x,at.y)
		if chunk.is_empty():
			continue
		var k:=world.chunk_stream.local_key(at.x,at.y)
		if chunk.crops.has(k):
			chunk.fertility[k]=mini(100,int(chunk.fertility.get(k,SoilRules.DEFAULT))+1)
			chunk.dirty=true
