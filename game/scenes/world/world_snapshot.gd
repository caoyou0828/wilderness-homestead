extends RefCounted
## 保存和恢复已修改区块、地力、牧场与农舍。
var world: MainWorld

func _init(owner: MainWorld) -> void:
	world = owner

func serialize_world_deltas() -> Dictionary:
	var mod_chunks := {}
	for ckey in world.chunks.keys():
		var cdata: Dictionary = world.chunks[ckey]
		if not bool(cdata.get("dirty", false)):
			continue
		mod_chunks[ckey] = {
			"tiles": Array(cdata["tiles"]),
			"underlay": cdata.get("underlay",{}).duplicate(),
			"props": cdata["props"].duplicate(true),
			"crops": cdata["crops"].duplicate(true),
			"fertility": cdata.fertility.duplicate(),
			"structures": cdata["structures"].duplicate(true)
		}
		if not cdata.get("shore_returns",{}).is_empty():
			mod_chunks[ckey].shore_returns = cdata.shore_returns.duplicate(true)
	return {
		"shore_version": 2,
		"netted": world.fishery.netted.duplicate(),
		"landings": world.fishery.landings.duplicate(),
		"lengths": world.fishery.lengths.duplicate(),
		"voyage": world.voyage.snapshot(),
		"harbor": world.harbor.snapshot(),
		"wild_returns": world.chunk_stream.population.returns.duplicate(),
		"drops": DroppedItem.snapshot_all(world.ysort_root),
		"caves": world.caves.snapshot(),
		"mountain": world.mountain.snapshot(),
		"ranch": world.ranch.snapshot(),
		"landscape_version": world.generator.landscape_version,
		"explored_chunks": world.explored_chunks.keys(),
		"modified_chunks": mod_chunks,
		"in_interior": world.in_interior,
		"outdoor_return_pos": [world.outdoor_return_pos.x, world.outdoor_return_pos.y],
		"house_style": world.interior_data.get("style",{}).duplicate(),
		"interior_structures": world.interior_data.get("structures", {}).duplicate(true)
	}

# 中央河道改道后，旧洞口和建筑要保留通路，包括跨区块的占地。
func _protect_sites(wdict: Dictionary) -> void:
	var gen:=world.generator
	if gen.island==null:
		return
	var protected: Array[Rect2i]=[]
	for pair in wdict.get("caves",{}).get("entrances",[]):
		protected.append(Rect2i(Vector2i(pair[0],pair[1])-Vector2i(2,1),Vector2i(5,6)))
	var chunks: Dictionary=wdict.get("modified_chunks",{})
	for key in chunks:
		var coord:=Vector2i(int(key.get_slice(",",0)),int(key.get_slice(",",1)))
		var buildings: Dictionary=chunks[key].get("structures",{})
		for local in buildings:
			if buildings[local].id == "crab_pot":
				continue
			var tile:=coord*16+Vector2i(int(local.get_slice(",",0)),int(local.get_slice(",",1)))
			if tile.distance_to(Vector2i(192,192))<52:
				var size:=world.construction.get_structure_size(buildings[local].id)
				protected.append(Rect2i(tile,size).grow(1))
	for area in protected:
		for y in range(area.position.y,area.end.y):
			for x in range(area.position.x,area.end.x):
				var tile:=Vector2i(x,y)
				if x in range(155,211) and y in range(151,231) and gen._landforms.get(tile) in ["water","mountain"]:
					gen._landforms.erase(tile)

func apply_world_deltas(wdict: Dictionary) -> void:
	_protect_sites(wdict)
	world.explored_chunks.clear()
	for ekey in wdict.get("explored_chunks", []):
		world.explored_chunks[String(ekey)] = true

	world.interior_data.style = wdict.get("house_style",{}).duplicate()
	if wdict.has("interior_structures"):
		world.interior_data["structures"] = wdict["interior_structures"].duplicate(true)
		for station in world.interior_data.structures.values():
			KitchenRules.migrate_job(station)
		if not world.interior_data["structures"].has("2,1"):
			world.interior_data["structures"]["2,1"] = {"id": "indoor_bed", "indestructible": true}

	var mod_chunks: Dictionary = wdict.get("modified_chunks", {})
	var old_shore_ver := int(wdict.get("shore_version", 0))
	var old_coast := world.generator.island != null and old_shore_ver < 2
	for ckey in mod_chunks.keys():
		var parts := String(ckey).split(",")
		if parts.size() != 2:
			continue
		var cx := int(parts[0])
		var cy := int(parts[1])
		var base_c := world.chunk_stream.ensure_chunk(cx, cy)
		if base_c.is_empty():
			continue
		var saved_c: Dictionary = mod_chunks[ckey]
		var saved_tiles: Array = saved_c.get("tiles", [])
		if saved_tiles.size() == MainWorld.CHUNK_SIZE * MainWorld.CHUNK_SIZE:
			var psa := PackedStringArray()
			psa.resize(saved_tiles.size())
			for i in range(saved_tiles.size()):
				psa[i] = String(saved_tiles[i])
				# 旧档保留耕地、地板和建筑，更新旧山体、中央河道及拓宽后的沙滩带。
				var fresh: String = base_c.tiles[i]
				var central := world.generator.island!=null and cx>=9 and cx<=13 and cy>=9 and cy<=14
				var terrain := fresh in ["mountain","water","bridge"] or psa[i] in ["water","bridge"]
				if psa[i]=="mountain" or (central and terrain and psa[i] not in ["wood_floor","slate_path","pebble_path","tilled_wet","tilled_dry"]):
					psa[i]=fresh
				elif old_coast and fresh == "sand" and psa[i] in ["grass", "savanna_grass", "forest_floor", "rock_ground"]:
					var lkey_s := "%d,%d" % [i % MainWorld.CHUNK_SIZE, i / MainWorld.CHUNK_SIZE]
					if not saved_c.get("crops", {}).has(lkey_s) and not saved_c.get("structures", {}).has(lkey_s):
						psa[i] = "sand"
			base_c["tiles"] = psa
		var generated: Dictionary = base_c.props
		base_c["props"] = saved_c.get("props", {}).duplicate(true)
		if old_coast:
			if old_shore_ver == 1:
				for existing_k in base_c.props.keys():
					var et := String(base_c.props[existing_k].get("type", ""))
					if et in WorldGenerator.Shore.NAMES and et not in ["drift_bottle", "flotsam_chest"] and not generated.has(existing_k):
						base_c.props.erase(existing_k)
			for local in generated:
				if generated[local].type not in WorldGenerator.Shore.NAMES or base_c.props.has(local) or saved_c.get("crops",{}).has(local):
					continue
				var index := int(local.get_slice(",",1))*MainWorld.CHUNK_SIZE + int(local.get_slice(",",0))
				if base_c.tiles[index] == "sand":
					base_c.props[local] = generated[local]
		if not saved_c.get("shore_returns",{}).is_empty():
			base_c.shore_returns = saved_c.shore_returns.duplicate(true)
		for key in base_c.props.keys():
			var xy := String(key).split(",")
			if xy.size()!=2 or int(xy[0]) not in range(MainWorld.CHUNK_SIZE) or int(xy[1]) not in range(MainWorld.CHUNK_SIZE):
				continue
			var biome = base_c.biomes[int(xy[1])*MainWorld.CHUNK_SIZE+int(xy[0])]
			if base_c.tiles[int(xy[1])*16+int(xy[0])] in ["water","mountain","bridge"]:
				base_c.props.erase(key)
				continue
			var kind = base_c.props[key].get("type","")
			if kind in ["tree","tree_sapling"] and not base_c.props[key].has("species"):
				var p := Vector2i(cx,cy)*MainWorld.CHUNK_SIZE + Vector2i(int(xy[0]),int(xy[1]))
				base_c.props[key].species = world.generator.tree_species(p,biome,base_c.props[key])
				if kind == "tree_sapling":
					base_c.props[key].growth = 4
					base_c.props[key].planted = true
			if kind in ["iron_vein","gold_vein","diamond_vein"] or (kind=="copper_vein" and biome!="rocky_mine"):
				base_c.props[key] = WorldGenerator.make_prop_dict("rock")
		base_c["crops"] = saved_c.get("crops", {}).duplicate(true)
		for plant in base_c.crops.values():
			if not plant.has("trellis"):
				plant["trellis"] = CropRules.needs_trellis(ItemDB.get_crop(plant.id))
			if plant.get("mature",false) and not plant.has("quality"):
				plant["quality"] = 0
		base_c["fertility"] = {}
		for plot in saved_c.get("fertility", {}):
			base_c.fertility[plot] = clampi(int(saved_c.fertility[plot]),0,100)
		base_c["underlay"] = saved_c.get("underlay",{}).duplicate()
		base_c["structures"] = saved_c.get("structures", {}).duplicate(true)
		base_c["dirty"] = true
		for local: String in base_c.structures:
			var structure: Dictionary = base_c.structures[local]
			KitchenRules.migrate_job(structure)
			world.construction.index_structure(ckey, structure.id)
			if structure.id == "crab_pot":
				var at := Vector2i(cx,cy)*MainWorld.CHUNK_SIZE + Vector2i(int(local.get_slice(",",0)),int(local.get_slice(",",1)))
				world.fishery.pots[at] = structure
	if old_coast:
		_clear_building_footprints(mod_chunks)
		for key in world.ranch.nests:
			_clear_shore_tile(world.ranch.tile(key))

func _clear_shore_tile(tile: Vector2i) -> void:
	var sp := world.split_tile(tile.x,tile.y)
	var c := world.chunk_stream.ensure_chunk(sp[0],sp[1])
	var k := "%d,%d" % [sp[2],sp[3]]
	if not c.is_empty() and c.props.get(k,{}).get("type") in WorldGenerator.Shore.NAMES:
		c.props.erase(k)
		c.dirty = true

# 旧海岛只记录建筑锚点。补入海岸资源后要避开另一块地上的屋角。
func _clear_building_footprints(mod_chunks: Dictionary) -> void:
	for key in mod_chunks:
		if not world.chunks.has(key):
			continue
		var chunk: Dictionary = world.chunks[key]
		for local in chunk.structures:
			var start := Vector2i(chunk.cx,chunk.cy)*MainWorld.CHUNK_SIZE + Vector2i(int(local.get_slice(",",0)),int(local.get_slice(",",1)))
			var size := world.construction.get_structure_size(chunk.structures[local].id)
			for dy in size.y:
				for dx in size.x:
					_clear_shore_tile(start+Vector2i(dx,dy))
