extends RefCounted
## 发现区块、维护活跃视图、生成与转移野生动物。
var world: MainWorld
const ACTIVE_RADIUS := 2
const PIXELS := float(WorldGenerator.TILE_SIZE * WorldGenerator.CHUNK_SIZE)
const BUDGET_US := 1800
const BATCH := 6
const MAX_VIEWS := 36
# 最高的山峰与营火光照可伸出本块约 200 像素。再留余量让前一块提前接入。
const OVERHANG := 224.0
const LOOKAHEAD := 240.0

var _grid := {}
var _tile_keys := PackedStringArray()
var _wanted := {}
var _jobs := {}
var _loads: Array[String] = []
var _retires: Array[String] = []
var _batches := {}
var _deferred := {}
var last_us := 0
var terrain_us := 0
var sync_count := 0
var prefetched := 0
var population := preload("res://scenes/world/wild_population.gd").new()
var _revisit: Array[String] = []
var _current_player_chunk := Vector2i(-999, -999)
var _chunk_creatures: Dictionary = {}
var _radius := Vector2i(ACTIVE_RADIUS, ACTIVE_RADIUS)

func _init(owner: MainWorld) -> void:
	world = owner
	for y in MainWorld.CHUNK_SIZE:
		for x in MainWorld.CHUNK_SIZE:
			_tile_keys.append("%d,%d" % [x, y])

func reset() -> void:
	_grid.clear()
	_wanted.clear()
	_jobs.clear()
	_loads.clear()
	_retires.clear()
	_deferred.clear()
	_batches.clear()
	last_us = 0
	terrain_us = 0
	sync_count = 0
	prefetched = 0
	population.reset()
	_revisit.clear()
	_chunk_creatures.clear()
	_current_player_chunk = Vector2i(-999, -999)

func suspend_attacks() -> void:
	for members: Array in _chunk_creatures.values():
		for mob in members:
			if is_instance_valid(mob) and not mob.is_queued_for_deletion() and (mob._provoked or mob.attack.busy()):
				mob.attack.cancel()
				mob.state = "return"
				mob._provoked = false
				mob._attack_cd = 0.75

func set_creatures_indoors(enter: bool) -> void:
	if enter:
		suspend_attacks()
	for ck in _chunk_creatures.keys():
		for mob in _chunk_creatures[ck]:
			if is_instance_valid(mob):
				mob.visible = not enter and mob.active_now() and not mob._hidden_in_burrow
				if mob.visible:
					mob.modulate.a = 1.0
				mob.set_physics_process(not enter)

# 读格热路径直接取同一份可变区块；字符串键仍供存档和已有模块使用。
func at_tile(tx: int, ty: int) -> Dictionary:
	return ensure_chunk(floori(float(tx) / MainWorld.CHUNK_SIZE), floori(float(ty) / MainWorld.CHUNK_SIZE))

func tile_offset(tx: int, ty: int) -> int:
	return posmod(ty, MainWorld.CHUNK_SIZE) * MainWorld.CHUNK_SIZE + posmod(tx, MainWorld.CHUNK_SIZE)

func local_key(tx: int, ty: int) -> String:
	return _tile_keys[tile_offset(tx, ty)]

func ensure_chunk(cx: int, cy: int) -> Dictionary:
	var coord := Vector2i(cx, cy)
	if _grid.has(coord):
		return _grid[coord]
	if cx < 0 or cy < 0 or cx >= world.generator.chunk_count or cy >= world.generator.chunk_count:
		return {}
	var key := "%d,%d" % [cx, cy]
	if not world.chunks.has(key):
		var data = world.preparation.take(coord)
		if data == null:
			data = world.generator.generate_chunk(cx, cy)
			sync_count += 1
		else:
			prefetched += 1
		world.chunks[key] = data
	_grid[coord] = world.chunks[key]
	return _grid[coord]

# 改动地物时统一让类型索引和碰撞半径失效；耐久、结果状态等原字典字段仍然就地更新。
func set_prop(data: Dictionary, key: String, prop: Dictionary) -> void:
	data.props[key] = prop
	data.erase("_prop_index")

func erase_prop(data: Dictionary, key: String) -> void:
	if data.props.erase(key):
		data.erase("_prop_index")

func backlog() -> int:
	return _loads.size() + _retires.size() + _revisit.size()

func update_active_chunks(force: bool) -> void:
	if world.in_interior or world.on_expedition:
		return
	var start := Time.get_ticks_usec()
	var pos := world.player.global_position
	var pchunk := Vector2i((pos / PIXELS).floor())
	var view: Vector2 = world.player.view_extent()
	var side := Vector2.ONE * (world.generator.size * MainWorld.TILE_SIZE)
	var extent := view.min(side)
	var origin := (pos - extent * 0.5).clamp(Vector2.ZERO, side - extent)
	var target := Rect2(origin, extent).grow(OVERHANG)
	var half := extent * 0.5 + Vector2.ONE * LOOKAHEAD
	var radius := Vector2i((half / PIXELS).ceil()).max(Vector2i(ACTIVE_RADIUS, ACTIVE_RADIUS))
	# 靠近地图边界时相机被限位，玩家并不在画面正中。
	var first := Vector2i((target.position / PIXELS).floor()).max(Vector2i.ZERO)
	var last := Vector2i((target.end / PIXELS).floor()).min(Vector2i.ONE * (world.generator.chunk_count - 1))
	radius = radius.max(pchunk - first).max(last - pchunk)
	if force or pchunk != _current_player_chunk or radius != _radius:
		_plan(pchunk, radius, pos)
	if not _loads.is_empty() or not _retires.is_empty():
		# 分开判定目标位置和实际镜头，跳转时不把两者之间的整条路径都当作可见区域。
		var actual := target
		if not force:
			actual = (world.get_canvas_transform().affine_inverse() * world.get_viewport_rect()).grow(OVERHANG)
		_drain(target, actual, start + BUDGET_US)
	if not _revisit.is_empty() and _loads.is_empty() and Time.get_ticks_usec() < start + BUDGET_US and not GameManager.ui_modal_open and not TimeManager.paused:
		_refill_next(start + BUDGET_US)
	if Time.get_ticks_usec() < start + BUDGET_US / 2:
		world.preparation.advance_serial()
	last_us = Time.get_ticks_usec() - start

func _plan(center: Vector2i, radius: Vector2i, pos: Vector2) -> void:
	if _current_player_chunk.x >= 0 and center != _current_player_chunk:
		for key: String in _deferred:
			if key not in _revisit:
				_revisit.append(key)
	_radius = radius
	_current_player_chunk = center
	_wanted.clear()
	_loads.clear()
	_retires.clear()
	var limit := world.generator.chunk_count
	var forecast: Array[Vector2i] = []
	# 多准备两圈纯数据，一圈留给前进方向，一圈供河岸与跨区块建筑取样。
	for dy in range(-radius.y - 2, radius.y + 3):
		for dx in range(-radius.x - 2, radius.x + 3):
			var c := center + Vector2i(dx, dy)
			if c.x < 0 or c.y < 0 or c.x >= limit or c.y >= limit:
				continue
			var key := "%d,%d" % [c.x, c.y]
			if not world.chunks.has(key):
				forecast.append(c)
			if absi(dx) > radius.x or absi(dy) > radius.y:
				continue
			_wanted[key] = c
			if not world.views.terrains.has(key) or _jobs.has(key):
				_loads.append(key)
			if absi(dx) <= 1 and absi(dy) <= 1 and not world.explored_chunks.has(key):
				world.explored_chunks[key] = true
				EventBus.chunk_explored.emit(c)
	var focus := pos / PIXELS - Vector2(0.5, 0.5)
	forecast.sort_custom(func(a: Vector2i, b: Vector2i): return Vector2(a).distance_squared_to(focus) < Vector2(b).distance_squared_to(focus))
	world.preparation.request(TYPE_VECTOR2I, forecast)
	world.caves.prepare_nearby(center)
	world.mountain.prepare_nearby(center)
	_loads.sort_custom(func(a: String, b: String): return Vector2(_wanted[a]).distance_squared_to(focus) < Vector2(_wanted[b]).distance_squared_to(focus))
	for key: String in world.views.terrains:
		if not _wanted.has(key):
			_retires.append(key)

func _bounds(coord: Vector2i) -> Rect2:
	return Rect2(Vector2(coord) * PIXELS, Vector2.ONE * PIXELS)

func _drain(target: Rect2, actual: Rect2, deadline: int) -> void:
	# 跳转、读档、大步移动先保住整张可见区域。未完成的任务可直接续做。
	var urgent: Array[String] = []
	for key in _loads:
		var bounds := _bounds(_wanted[key])
		if target.intersects(bounds) or actual.intersects(bounds):
			urgent.append(key)
	for key in urgent:
		var coord: Vector2i = _wanted[key]
		var data := ensure_chunk(coord.x, coord.y)
		if _jobs.has(key):
			_jobs[key].step(world.views, 3 * MainWorld.CHUNK_SIZE * MainWorld.CHUNK_SIZE + 1)
			_jobs.erase(key)
		else:
			world.views.attach_chunk(coord, data)
		_advance_population(key, coord, data, false, 0)
		_loads.erase(key)
	# 每帧至多退掉一个旧块，留在镜头里的旧块等镜头跟上再退。
	if not _retires.is_empty() and Time.get_ticks_usec() < deadline:
		for key in _retires:
			var terrain: ChunkTerrain = world.views.terrains[key]
			var bounds := _bounds(terrain.chunk_coord)
			if not target.intersects(bounds) and not actual.intersects(bounds):
				unload_chunk_visuals(key)
				_retires.erase(key)
				break
	if _loads.is_empty() or Time.get_ticks_usec() >= deadline:
		return
	# 最近的块还在等待边缘采样时，可以推进其他已经准备好的块。
	var head := ""
	for candidate in _loads:
		if _jobs.has(candidate) or not world.preparation.preparing_border(_wanted[candidate]):
			head = candidate
			break
	if head.is_empty() or Time.get_ticks_usec() >= deadline:
		return
	var cell: Vector2i = _wanted[head]
	if not _jobs.has(head):
		var data := ensure_chunk(cell.x, cell.y)
		_jobs[head] = world.views.begin_chunk(cell, data)
		# 地表绘制在本帧末尾发生，不与下一块或动物生成挤在一起。
		return
	var job = _jobs[head]
	if not job.complete():
		var left := MAX_VIEWS
		while left > 0 and Time.get_ticks_usec() < deadline:
			if job.step(world.views, BATCH):
				break
			left -= BATCH
		return
	if _advance_population(head, cell, job.data, false, deadline):
		_jobs.erase(head)
		_loads.erase(head)

func unload_chunk_visuals(key: String) -> void:
	_jobs.erase(key)
	_batches.erase(key)
	_deferred.erase(key)
	_revisit.erase(key)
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
			if c_key != key and _wanted.has(c_key) and world.views.terrains.has(c_key):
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
				population.forget(c)
				c.queue_free()

func count_hive_bees(htile: Vector2i) -> int:
	var n := 0
	for mob in population.hive_members(htile):
		if not is_instance_valid(mob) or mob.is_queued_for_deletion():
			continue
		if String(mob.creature_id) == "bee" and bool(mob.has_hive) and mob.hive_tile == htile:
			n += 1
	return n

func new_day() -> void:
	population.prune()
	_batches.clear()
	_revisit.clear()
	_revisit.assign(world.views.terrains.keys())

func lure_rabbit(burrow: Vector2):
	var cell := world.world_to_tile(burrow)
	var coord := Vector2i(cell.x / MainWorld.CHUNK_SIZE, cell.y / MainWorld.CHUNK_SIZE)
	var key := "%d,%d" % [coord.x, coord.y]
	if not _chunk_creatures.has(key) or not world.views.terrains.has(key):
		return null
	return population.lure_rabbit(world, coord, burrow, _chunk_creatures[key])

func _refill_next(deadline: int) -> void:
	var key: String = _revisit.back()
	if not _wanted.has(key) or not world.views.terrains.has(key) or _jobs.has(key):
		_revisit.pop_back()
		return
	if _advance_population(key, _wanted[key], world.chunks[key], true, deadline):
		_revisit.pop_back()

func _advance_population(key: String, coord: Vector2i, data: Dictionary, refreshing: bool, deadline: int) -> bool:
	var spawned: Array = _chunk_creatures.get(key, [])
	if not _batches.has(key):
		if refreshing:
			spawned = spawned.filter(func(c): return is_instance_valid(c) and not c.is_queued_for_deletion())
		_chunk_creatures[key] = spawned
		_batches[key] = population.begin(coord, data, refreshing)
	var batch = _batches[key]
	if not population.advance(world, data, spawned, batch, deadline):
		return false
	if batch.waiting:
		_deferred[key] = true
	else:
		_deferred.erase(key)
	_batches.erase(key)
	if not refreshing:
		_place_nests(coord, data)
	return true

func _place_nests(coord: Vector2i, cdata: Dictionary) -> void:
	var center_biome := String(cdata["biomes"][8 * MainWorld.CHUNK_SIZE + 8])
	var bdef := ItemDB.get_biome(center_biome)
	if bdef.is_empty() or bool(bdef.get("safe_zone", false)):
		return

	var nest_rng := RandomNumberGenerator.new()
	nest_rng.seed = hash(Vector3i(GameManager.world_seed,coord.x,coord.y))
	if center_biome!="rocky_mine" and nest_rng.randf()<0.35:
		# 先在区块内找岸边空地，避免只有随机落点恰好临水才有水禽蛋。
		var offset := nest_rng.randi_range(0,195)
		for n in 196:
			var index := (n+offset)%196
			var local := Vector2i(1+index%14,1+floori(index/14.0))
			# 采样点限定在 1..14，周围八格必在本区块，避免 196×8 次全局查表。
			var at := local.y * MainWorld.CHUNK_SIZE + local.x
			if not _water_neighbour(cdata.tiles, at):
				continue
			var shore := coord * MainWorld.CHUNK_SIZE + local
			if not world.is_tile_blocked(shore.x,shore.y,true):
				world.ranch.place_nest(center_biome,shore)
				break
	if nest_rng.randf()<0.46:
		for step in 12:
			var nt := coord*MainWorld.CHUNK_SIZE+Vector2i(nest_rng.randi_range(1,14),nest_rng.randi_range(1,14))
			if not world.is_tile_blocked(nt.x,nt.y,true):
				world.ranch.place_nest(center_biome,nt)
				break

func _water_neighbour(tiles: PackedStringArray, at: int) -> bool:
	for d: int in [-17,-16,-15,-1,1,15,16,17]:
		if tiles[at+d] == "water" or tiles[at+d] == "waterfall":
			return true
	return false

func is_chunk_active(cx: int, cy: int) -> bool:
	return (not world.in_interior) and world.views.terrains.has("%d,%d" % [cx, cy])
