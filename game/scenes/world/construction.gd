extends RefCounted
## 建筑占地、搭建、拆卸及燃料消耗。
var world: MainWorld
var _campfire_chunks: Dictionary = {}
var _sprinkler_chunks: Dictionary = {}

func _init(owner: MainWorld) -> void:
	world = owner

func reset() -> void:
	_campfire_chunks.clear()
	_sprinkler_chunks.clear()

func sprinkler_chunks() -> Array:
	return _sprinkler_chunks.keys()

func index_structure(chunk: String, id: String) -> void:
	if id in ["campfire", "stone_furnace"]:
		_campfire_chunks[chunk] = true
	elif int(ItemDB.get_item(id).get("sprinkler_size", 0)) > 0:
		_sprinkler_chunks[chunk] = true

func _reindex_chunk(chunk: String, structures: Dictionary) -> void:
	_campfire_chunks.erase(chunk)
	_sprinkler_chunks.erase(chunk)
	for structure in structures.values():
		index_structure(chunk, structure.id)

func tick_campfires_and_furnaces(delta: float) -> void:
	var camp_rate := (1.35 if TimeManager.is_wet_weather() else 1.0) * TimeManager.speed_multiplier
	var furnace_idle_rate := 0.15 * TimeManager.speed_multiplier
	for ckey in _campfire_chunks.keys():
		var cdata: Dictionary = world.chunks.get(ckey, {})
		if cdata.is_empty():
			continue
		var structs: Dictionary = cdata["structures"]
		var parts := String(ckey).split(",")
		var cx := int(parts[0])
		var cy := int(parts[1])
		for skey in structs.keys():
			var s: Dictionary = structs[skey]
			var sid := String(s.get("id", ""))
			if sid in ["campfire", "stone_furnace"]:
				var old_fuel := float(s.get("fuel", 0.0))
				if old_fuel > 0.0:
					var rate := camp_rate if sid == "campfire" else furnace_idle_rate
					var new_fuel := maxf(0.0, old_fuel - rate * delta)
					s["fuel"] = new_fuel
					if old_fuel > 0.0 and new_fuel <= 0.0:
						var sp := String(skey).split(",")
						world.views.refresh_at(cx * MainWorld.CHUNK_SIZE + int(sp[0]), cy * MainWorld.CHUNK_SIZE + int(sp[1]), "structure")

	# 室内熔炉余火缓慢衰减
	for skey2 in world.interior_data.get("structures", {}).keys():
		var s2: Dictionary = world.interior_data["structures"][skey2]
		if s2.get("id", "") == "stone_furnace":
			var of2 := float(s2.get("fuel", 0.0))
			if of2 > 0.0:
				var nf2 := maxf(0.0, of2 - furnace_idle_rate * delta)
				s2["fuel"] = nf2
				if nf2 <= 0.0:
					world.views.refresh_indoor_structure(skey2)

func get_structure_info_at(tx: int, ty: int) -> Dictionary:
	if world.in_interior:
		var istructs: Dictionary = world.interior_data.get("structures", {})
		for oy in range(0, -3, -1):
			for ox in range(0, -3, -1):
				var ax := tx + ox
				var ay := ty + oy
				var ikey := "%d,%d" % [ax, ay]
				if istructs.has(ikey):
					var s: Dictionary = istructs[ikey]
					var sz := get_structure_size(String(s.get("id", "")))
					if tx >= ax and tx < ax + sz.x and ty >= ay and ty < ay + sz.y:
						return {"anchor": Vector2i(ax, ay), "data": s}
		return {}

	for oy in range(0, -4, -1):
		for ox in range(0, -4, -1):
			var ax2 := tx + ox
			var ay2 := ty + oy
			var sp := world.split_tile(ax2, ay2)
			var cdata := world.chunk_stream.ensure_chunk(sp[0], sp[1])
			if cdata.is_empty():
				continue
			var lkey := "%d,%d" % [sp[2], sp[3]]
			if cdata["structures"].has(lkey):
				var s2: Dictionary = cdata["structures"][lkey]
				var sz2 := get_structure_size(String(s2.get("id", "")))
				if tx >= ax2 and tx < ax2 + sz2.x and ty >= ay2 and ty < ay2 + sz2.y:
					return {"anchor": Vector2i(ax2, ay2), "data": s2}
	return {}

func get_structure_size(sid: String) -> Vector2i:
	if sid == "shop_stall" or sid == "indoor_bed":
		return Vector2i(2, 2)
	if sid == "farmhouse":
		return Vector2i(3, 3)
	if sid == "ruin_chest":
		return Vector2i(1, 1)
	var def := ItemDB.get_item(sid)
	var arr: Array = def.get("size", [1, 1])
	return Vector2i(int(arr[0]), int(arr[1]))

func can_place_structure(tx: int, ty: int, item_id: String) -> bool:
	var idef := ItemDB.get_item(item_id)
	if idef.is_empty() or idef.get("category", "") != "structure":
		return false
	if world.in_interior and idef.get("ranch",false):
		return false
	if world.in_interior:
		# 室内禁止再套娃放置木屋、露天篝火、洒水器或地板
		if item_id in ["farmhouse", "campfire", "sprinkler_t1", "sprinkler_t2", "sprinkler_t3", "wood_floor", "tent"]:
			return false
	if item_id == "trap":
		if world.in_interior or not world.has_nearby_prop(tx, ty, "rabbit_burrow", 3.5):
			return false
	if bool(idef.get("is_floor_tile", false)):
		var ttype := world.get_tile_type(tx, ty)
		return world.get_crop_at(tx, ty).is_empty() and ttype not in MainWorld.SOLID_TERRAIN and ttype not in ["bridge", "pier", "wood_floor"]
	var sz := get_structure_size(item_id)
	for dy in range(sz.y):
		for dx in range(sz.x):
			var cx_t := tx + dx
			var cy_t := ty + dy
			if world.is_tile_blocked(cx_t, cy_t, true):
				return false
			if world.player != null and bool(idef.get("blocks", true)):
				var tile_rect := Rect2(Vector2(cx_t * MainWorld.TILE_SIZE, cy_t * MainWorld.TILE_SIZE), Vector2(MainWorld.TILE_SIZE, MainWorld.TILE_SIZE))
				var p_rect := Rect2(world.player.global_position - Vector2(8, 8), Vector2(16, 16))
				if tile_rect.intersects(p_rect):
					return false
	return true

func place_structure(tx: int, ty: int, item_id: String) -> bool:
	if not can_place_structure(tx, ty, item_id):
		return false
	var idef := ItemDB.get_item(item_id)
	if bool(idef.get("is_floor_tile", false)):
		world.set_tile_type(tx, ty, "wood_floor")
		SfxManager.play("chop")
		return true

	var sdict := {"id": item_id}
	if item_id == "campfire":
		sdict["fuel"] = 120.0
	elif item_id == "stone_furnace":
		sdict["fuel"] = 0.0
	elif item_id == "chest":
		var inv := []
		inv.resize(16)
		sdict["inventory"] = inv
	elif ItemDB.preparations.has(item_id):
		sdict["slots"] = [null, null, null, null]
	elif item_id == "wood_fence":
		sdict["gate_open"] = false

	# 室内放置家具设施
	if world.in_interior:
		world.interior_data["structures"]["%d,%d" % [tx, ty]] = sdict
		world.views.spawn("structure", Vector2i(tx, ty), sdict)
		SfxManager.play("chop")
		return true

	var sp := world.split_tile(tx, ty)
	var cdata := world.chunk_stream.ensure_chunk(sp[0], sp[1])
	var lkey := "%d,%d" % [sp[2], sp[3]]
	var ckey := "%d,%d" % [sp[0], sp[1]]

	index_structure(ckey, item_id)
	if item_id == "tent" and world.player != null:
		world.player.respawn_position = world.tile_to_world_center(Vector2i(tx, ty + 2))
		EventBus.toast_requested.emit("帐篷已搭建，复活点已更新至此！", Color("#81c784"))
	elif item_id == "farmhouse" and world.player != null:
		world.player.respawn_position = world.tile_to_world_center(Vector2i(tx + 1, ty + 3))
		EventBus.toast_requested.emit("温馨农舍木屋已落成！靠近按 E 即可推门进屋，复活点已绑定至门前。", Color("#ffe082"))

	if idef.get("ranch",false):
		world.ranch.build(item_id,Vector2i(tx,ty))
	cdata["structures"][lkey] = sdict
	cdata["dirty"] = true
	if world.chunk_stream.is_chunk_active(sp[0], sp[1]):
		world.views.spawn("structure", Vector2i(tx, ty), sdict)

	# 洒水器放置当天立即自动喷淋一次周围农田
	if int(idef.get("sprinkler_size", 0)) > 0:
		world.trigger_sprinkler_at(tx, ty, item_id, true)
	else:
		SfxManager.play("chop")
	return true

func dismantle_structure(tx: int, ty: int) -> bool:
	var sinfo := get_structure_info_at(tx, ty)
	if sinfo.is_empty():
		if not world.in_interior and world.get_tile_type(tx, ty) == "wood_floor":
			var b := world.get_biome_at(tx, ty)
			var g := String(ItemDB.get_biome(b).get("ground_tile", "grass"))
			world.set_tile_type(tx, ty, g)
			world.spawn_dropped_item(world.tile_to_world_center(Vector2i(tx, ty)), "wood_floor", 1)
			SfxManager.play("chop")
			return true
		return false
	var sdata: Dictionary = sinfo["data"]
	if bool(sdata.get("indestructible", false)):
		EventBus.toast_requested.emit("固定设施无法拆除。", Color("#ffb74d"))
		return false

	var anchor: Vector2i = sinfo["anchor"]
	var sid := String(sdata.get("id", ""))

	if not world.in_interior and not world.ranch.can_remove(world.ranch.key_at(anchor)):
		return false
	if sdata.has("job"):
		EventBus.toast_requested.emit("请先等加工完成并领取成品，再拆除设备。", Color("#ffb74d"))
		return false
	if sid == "farmhouse" and world.interior_data.get("structures", {}).size() > 1:
		EventBus.toast_requested.emit("请先取走农舍木屋内部摆放的家具与木箱后再拆除木屋！", Color("#ef5350"))
		return false

	var center_pos := world.tile_to_world_center(anchor)
	if sdata.has("inventory"):
		for slot in sdata["inventory"]:
			if slot != null:
				world.spawn_dropped_item(center_pos, String(slot["id"]), int(slot["count"]), true, int(slot.get("quality",0)))
	if sdata.has("slots"):
		for slot in sdata["slots"]:
			if slot != null:
				world.spawn_dropped_item(center_pos, String(slot["id"]), int(slot["count"]), true, int(slot.get("quality",0)))

	if world.in_interior:
		world.interior_data["structures"].erase("%d,%d" % [anchor.x, anchor.y])
		world.views.remove(anchor, "structure")
		# 室内拆除整件返还建筑道具，方便自由挪位置摆家具！
		world.spawn_dropped_item(center_pos, sid, 1)
		SfxManager.play("chop")
		EventBus.toast_requested.emit("已收回室内设施：%s" % ItemDB.get_item_name(sid), Color("#81c784"))
		return true

	var sp := world.split_tile(anchor.x, anchor.y)
	var cdata := world.chunk_stream.ensure_chunk(sp[0], sp[1])
	var lkey := "%d,%d" % [sp[2], sp[3]]
	cdata["structures"].erase(lkey)
	_reindex_chunk("%d,%d" % [sp[0], sp[1]], cdata.structures)
	cdata["dirty"] = true
	world.views.remove(anchor, "structure")

	# 洒水器整件收回方便调整田地布局；普通室外建筑返还部分材料
	if sid in ["sprinkler_t1", "sprinkler_t2", "sprinkler_t3"]:
		world.spawn_dropped_item(center_pos, sid, 1)
		SfxManager.play("chop")
		EventBus.toast_requested.emit("已收回 %s" % ItemDB.get_item_name(sid), Color("#81d4fa"))
		return true

	var recipe := ItemDB.get_recipe_for_structure(sid)
	if not recipe.is_empty():
		var ings: Dictionary = recipe.get("ingredients", {})
		var count_out := maxi(1, int(recipe.get("count", 1)))
		for mat_id in ings.keys():
			var ret := maxi(1, int(ings[mat_id]) / (2 * count_out))
			world.spawn_dropped_item(center_pos, String(mat_id), ret)
	else:
		world.spawn_dropped_item(center_pos, "wood", 2)

	SfxManager.play("chop")
	EventBus.toast_requested.emit("已拆除 %s（返还部分材料）" % ItemDB.get_item_name(sid), Color("#ffcc80"))
	return true
