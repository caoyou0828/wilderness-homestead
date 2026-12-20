extends RefCounted
## 发现区块、维护活跃视图、生成与转移野生动物。
var world: MainWorld
const ACTIVE_RADIUS := 2
const CreatureScript := preload("res://scenes/entities/creature.gd")
var _current_player_chunk := Vector2i(-999, -999)
var _chunk_creatures: Dictionary = {}
var _radius := Vector2i(ACTIVE_RADIUS, ACTIVE_RADIUS)

func _init(owner: MainWorld) -> void:
	world = owner

func reset() -> void:
	_chunk_creatures.clear()
	_current_player_chunk = Vector2i(-999, -999)

func set_creatures_indoors(enter: bool) -> void:
	for ck in _chunk_creatures.keys():
		for mob in _chunk_creatures[ck]:
			if is_instance_valid(mob):
				mob.visible = (not enter) and (mob.active_now() if mob.has_method("active_now") else true)
				if mob.visible:
					mob.modulate.a = 1.0
				mob.set_physics_process(not enter)

func ensure_chunk(cx: int, cy: int) -> Dictionary:
	if cx < 0 or cy < 0 or cx >= world.generator.chunk_count or cy >= world.generator.chunk_count:
		return {}
	var key := "%d,%d" % [cx, cy]
	if not world.chunks.has(key):
		world.chunks[key] = world.generator.generate_chunk(cx, cy)
	return world.chunks[key]

func update_active_chunks(force: bool) -> void:
	if world.in_interior:
		return
	var ptile := world.world_to_tile(world.player.global_position)
	var pchunk := Vector2i(int(floor(float(ptile.x) / MainWorld.CHUNK_SIZE)), int(floor(float(ptile.y) / MainWorld.CHUNK_SIZE)))
	# 超宽窗口和飞行拉远镜头时保证视口没有空白边缘，探索记录仍只覆盖近邻。
	var view: Vector2 = world.player.view_extent()
	var half_extent := view * 0.5 + Vector2.ONE * MainWorld.TILE_SIZE
	var required := Vector2i((half_extent / (MainWorld.TILE_SIZE * MainWorld.CHUNK_SIZE)).ceil())
	var radius := required.max(Vector2i(ACTIVE_RADIUS, ACTIVE_RADIUS))
	if not force and pchunk == _current_player_chunk and radius == _radius:
		return
	_radius = radius
	_current_player_chunk = pchunk

	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var ecx := pchunk.x + dx
			var ecy := pchunk.y + dy
			if ecx >= 0 and ecy >= 0 and ecx < world.generator.chunk_count and ecy < world.generator.chunk_count:
				var ekey := "%d,%d" % [ecx, ecy]
				if not world.explored_chunks.has(ekey):
					world.explored_chunks[ekey] = true
					ensure_chunk(ecx, ecy)
					EventBus.chunk_explored.emit(Vector2i(ecx, ecy))

	var needed := {}
	for dy in range(-_radius.y, _radius.y + 1):
		for dx in range(-_radius.x, _radius.x + 1):
			var cx := pchunk.x + dx
			var cy := pchunk.y + dy
			if cx >= 0 and cy >= 0 and cx < world.generator.chunk_count and cy < world.generator.chunk_count:
				needed["%d,%d" % [cx, cy]] = Vector2i(cx, cy)

	for existing_key in world.views.terrains.keys():
		if not needed.has(existing_key):
			unload_chunk_visuals(existing_key)

	for nkey in needed.keys():
		if not world.views.terrains.has(nkey):
			load_chunk_visuals(needed[nkey])

func load_chunk_visuals(coord: Vector2i) -> void:
	var cdata := ensure_chunk(coord.x, coord.y)
	if cdata.is_empty():
		return

	world.views.attach_chunk(coord, cdata)
	spawn_chunk_creatures(coord, cdata)

func unload_chunk_visuals(key: String) -> void:
	world.views.detach_chunk(key)
	if _chunk_creatures.has(key):
		var old_list: Array = _chunk_creatures[key]
		_chunk_creatures.erase(key)
		for c in old_list:
			if not is_instance_valid(c) or c.is_queued_for_deletion():
				continue
			var ct: Vector2i = world.world_to_tile(c.global_position)
			var c_chunk := Vector2i(ct.x / MainWorld.CHUNK_SIZE, ct.y / MainWorld.CHUNK_SIZE)
			var c_key := "%d,%d" % [c_chunk.x, c_chunk.y]
			var near_player: bool = world.player != null and c.global_position.distance_to(world.player.global_position) < 760.0
			if c_key != key and (world.views.terrains.has(c_key) or near_player):
				if not _chunk_creatures.has(c_key):
					_chunk_creatures[c_key] = []
				_chunk_creatures[c_key].append(c)
			elif near_player:
				# 仍在玩家视野附近时不强行销毁，挂回玩家当前区块避免原地消失
				var p_key := "%d,%d" % [_current_player_chunk.x, _current_player_chunk.y]
				if not _chunk_creatures.has(p_key):
					_chunk_creatures[p_key] = []
				_chunk_creatures[p_key].append(c)
			else:
				c.queue_free()

func count_hive_bees(htile: Vector2i) -> int:
	var n := 0
	for mob in world.get_tree().get_nodes_in_group("creatures"):
		if not is_instance_valid(mob) or mob.is_queued_for_deletion():
			continue
		if String(mob.creature_id) == "bee" and bool(mob.has_hive) and mob.hive_tile == htile:
			n += 1
	return n

func _spawn_hive_bees(coord: Vector2i, cdata: Dictionary, rng: RandomNumberGenerator, spawned: Array) -> void:
	var props: Dictionary = cdata.get("props", {})
	for lkey_any in props.keys():
		var prop: Dictionary = props[lkey_any]
		if String(prop.get("type", "")) != "wild_hive":
			continue
		var lkey := String(lkey_any)
		var lx := int(lkey.get_slice(",", 0))
		var ly := int(lkey.get_slice(",", 1))
		var htile := coord * MainWorld.CHUNK_SIZE + Vector2i(lx, ly)
		var hpos := world.tile_to_world_center(htile)
		var cap := mini(8, int(prop.get("bee_cap", 8)))
		var existing := count_hive_bees(htile)
		if existing >= cap or int(prop.get("bee_day", -1)) == TimeManager.day:
			continue
		var want := mini(cap - existing, rng.randi_range(4, 8))
		prop["bee_day"] = TimeManager.day
		for bi in range(want):
			var ang := (float(bi) / maxf(1.0, float(want))) * TAU + rng.randf_range(-0.35, 0.35)
			var rad := rng.randf_range(26.0, 74.0)
			var bpos := hpos + Vector2.RIGHT.rotated(ang) * rad
			var mob := CharacterBody2D.new()
			mob.set_script(CreatureScript)
			world.ysort_root.add_child(mob)
			mob.setup("bee", bpos)
			mob.has_hive = true
			mob.hive_tile = htile
			mob.hive_pos = hpos
			mob.home_pos = hpos
			spawned.append(mob)

func spawn_chunk_creatures(coord: Vector2i, cdata: Dictionary) -> void:
	var key := "%d,%d" % [coord.x, coord.y]
	var center_biome := String(cdata["biomes"][8 * MainWorld.CHUNK_SIZE + 8])
	var bdef := ItemDB.get_biome(center_biome)
	if bdef.is_empty() or bool(bdef.get("safe_zone", false)):
		return
	var creature_defs: Array = bdef.get("creatures", [])
	creature_defs = creature_defs.duplicate()
	creature_defs = creature_defs.filter(func(row): return not row.id in ["wild_rabbit","rock_boar","bee"])
	for c in ItemDB.animals.values():
		# 巨型林蜂仅在野生蜂巢附近刷新，不再随机刷在空林地上
		if c.zone==center_biome and c.weight>0 and c.animal_id!="bee":
			creature_defs.append({"id":c.animal_id,"chance_per_chunk":c.weight,"max_per_chunk":2 if c.animal_id in ["wolf","wild_rabbit"] else 1})

	var spawned: Array = _chunk_creatures.get(key, [])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(GameManager.world_seed, coord.x * 13 + TimeManager.day, coord.y * 29))

	_spawn_hive_bees(coord, cdata, rng, spawned)

	var burrows: Array[Vector2i] = []
	for lkey_any in cdata.get("props", {}).keys():
		var pdict: Dictionary = cdata["props"][lkey_any]
		if String(pdict.get("type", "")) == "rabbit_burrow":
			var lkey_s := String(lkey_any)
			burrows.append(coord * MainWorld.CHUNK_SIZE + Vector2i(int(lkey_s.get_slice(",", 0)), int(lkey_s.get_slice(",", 1))))

	var nest_rng := RandomNumberGenerator.new()
	nest_rng.seed = hash(Vector3i(GameManager.world_seed,coord.x,coord.y))
	if center_biome!="rocky_mine" and nest_rng.randf()<0.35:
		# 先在区块内找岸边空地，避免只有随机落点恰好临水才有水禽蛋。
		var offset := nest_rng.randi_range(0,195)
		for n in 196:
			var index := (n+offset)%196
			var shore := coord*MainWorld.CHUNK_SIZE+Vector2i(1+index%14,1+floori(index/14.0))
			if world.cultivation.near_water(shore.x,shore.y) and not world.is_tile_blocked(shore.x,shore.y,true):
				world.ranch.place_nest(center_biome,shore)
				break
	if nest_rng.randf()<0.46:
		for step in 12:
			var nt := coord*MainWorld.CHUNK_SIZE+Vector2i(nest_rng.randi_range(1,14),nest_rng.randi_range(1,14))
			if not world.is_tile_blocked(nt.x,nt.y,true):
				world.ranch.place_nest(center_biome,nt)
				break
	for cdef in creature_defs:
		if rng.randf() <= float(cdef.get("chance_per_chunk", 0.5)):
			var count := rng.randi_range(1, int(cdef.get("max_per_chunk", 1)))
			if cdef.id=="bison":
				count = rng.randi_range(3,5)
			for _i in range(count):
				for _attempt in range(8):
					var tx := coord.x * MainWorld.CHUNK_SIZE + rng.randi_range(2, MainWorld.CHUNK_SIZE - 3)
					var ty := coord.y * MainWorld.CHUNK_SIZE + rng.randi_range(2, MainWorld.CHUNK_SIZE - 3)
					if String(cdef["id"]) == "wild_rabbit" and not burrows.is_empty():
						var btile: Vector2i = burrows[rng.randi() % burrows.size()]
						var b_off := Vector2i(rng.randi_range(-3, 3), rng.randi_range(-3, 3))
						if b_off == Vector2i.ZERO:
							b_off = Vector2i(2, 0)
						tx = clampi(btile.x + b_off.x, 1, world.generator.size - 2)
						ty = clampi(btile.y + b_off.y, 1, world.generator.size - 2)
					if not world.is_tile_blocked(tx, ty, false) and world.get_biome_at(tx, ty) != "home_meadow":
						var wpos := world.tile_to_world_center(Vector2i(tx, ty))
						if world.player != null and wpos.distance_to(world.player.global_position) < 180.0:
							continue
						var mob := CharacterBody2D.new()
						mob.set_script(CreatureScript)
						world.ysort_root.add_child(mob)
						mob.setup(String(cdef["id"]), wpos)
						spawned.append(mob)
						break
	_chunk_creatures[key] = spawned

func is_chunk_active(cx: int, cy: int) -> bool:
	return (not world.in_interior) and world.views.terrains.has("%d,%d" % [cx, cy])
