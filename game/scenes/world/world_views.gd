extends RefCounted
## 区块地表与地物视图的创建、更新和释放。室内建筑与室外地物使用不同索引。
var world: MainWorld
var terrains := {}
var outdoor := {}
var indoor := {}
const PROP_LIMIT := 384
const TERRAIN_LIMIT := 12
var _by_chunk := {}
var _structures := preload("res://scenes/world/spatial_grid.gd").new()
var _animation_area := Rect2i()
const CHUNK_PX := float(WorldGenerator.TILE_SIZE * WorldGenerator.CHUNK_SIZE)
var _pool: Array[WorldPropView] = []
var _recent := {}
var reused := 0

class Build:
	var key: String
	var origin: Vector2i
	var data: Dictionary
	var stage := 0
	var cursor := 0
	var entries: Array = []
	var keys: Array = []
	const KINDS := ["prop", "crop", "structure"]

	func _init(coord: Vector2i, source: Dictionary) -> void:
		origin = coord * MainWorld.CHUNK_SIZE
		key = "%d,%d" % [coord.x, coord.y]
		data = source
		for kind in KINDS:
			var table: Dictionary = source[kind + "s"]
			entries.append(table)
			keys.append(table.keys())

	func complete() -> bool:
		return stage >= KINDS.size()

	func step(views, limit: int) -> bool:
		while stage < KINDS.size():
			var list: Array = keys[stage]
			var table: Dictionary = entries[stage]
			while cursor < list.size():
				var id: String = list[cursor]
				cursor += 1
				# 施工跨帧时玩家可能已采集或放置，使用实时表，避免复活已移除物品。
				if table.has(id):
					var tile: Vector2i = origin + views._tile(id)
					var kind: String = KINDS[stage]
					if not views.outdoor.has("%d,%d:%s" % [tile.x,tile.y,kind]):
						views.spawn(kind, tile, table[id])
				limit -= 1
				if limit <= 0:
					return false
			stage += 1
			cursor = 0
		return true

func _init(scene: MainWorld) -> void:
	world = scene

# 仅在 MainWorld 已移除所有世界节点后清空索引。
func reset() -> void:
	terrains.clear()
	outdoor.clear()
	indoor.clear()
	_by_chunk.clear()
	_structures.clear()
	_animation_area = Rect2i()
	_recent.clear()
	_pool.clear()
	reused = 0

# 摄像机预留范围覆盖原有地物动画距离。只有跨过边界时处理变化的块，
# 避免每棵远处的树每帧进入脚本，再分别计算一次距离。
func update_animation_area(camera: Rect2, player_pos: Vector2) -> void:
	var area := camera.merge(Rect2(player_pos - Vector2(604,434), Vector2(1208,868)))
	var lo := Vector2i((area.position / CHUNK_PX).floor())
	var hi := Vector2i((area.end / CHUNK_PX).floor())
	var next := Rect2i(lo, hi - lo + Vector2i.ONE)
	if next == _animation_area:
		return
	for key in terrains:
		var coord: Vector2i = terrains[key].chunk_coord
		var near_camera := next.has_point(coord)
		if near_camera == (not _animation_area.has_area() or _animation_area.has_point(coord)):
			continue
		for id in _by_chunk.get(key, {}):
			outdoor[id].set_near_camera(near_camera)
	_animation_area = next

func begin_chunk(coord: Vector2i, data: Dictionary) -> Build:
	var job := Build.new(coord, data)
	var terrain: ChunkTerrain = _recent.get(job.key)
	if is_instance_valid(terrain):
		_recent.erase(job.key)
		terrain.show()
	else:
		terrain = ChunkTerrain.new()
		world.terrain_root.add_child(terrain)
		terrain.setup(coord, data)
	terrains[job.key] = terrain
	return job

func attach_chunk(coord: Vector2i, data: Dictionary) -> void:
	var job := begin_chunk(coord, data)
	job.step(self, MainWorld.CHUNK_SIZE * MainWorld.CHUNK_SIZE * 3 + 1)

func detach_chunk(key: String) -> void:
	# 地表命令保留一个小的回头路缓存，折返时无需重新画地面、河岸和山峰。
	var terrain: ChunkTerrain = terrains.get(key)
	if is_instance_valid(terrain):
		terrains.erase(key)
		terrain.hide()
		_recent[key] = terrain
		if _recent.size() > TERRAIN_LIMIT:
			_free_view(_recent, _recent.keys()[0])
	var ids: Dictionary = _by_chunk.get(key, {})
	_by_chunk.erase(key)
	for id in ids:
		_retire(id)

func _bucket(tile: Vector2i) -> String:
	return "%d,%d" % [tile.x / MainWorld.CHUNK_SIZE, tile.y / MainWorld.CHUNK_SIZE]

func _retire(id: String) -> void:
	var view: WorldPropView = outdoor.get(id)
	outdoor.erase(id)
	if not is_instance_valid(view):
		return
	world.canopy_grid.erase(view)
	if view.kind == "structure":
		_structures.erase(view)
	if view.kind == "prop" and _pool.size() < PROP_LIMIT and not view.is_queued_for_deletion():
		view.recycle()
		_pool.append(view)
	else:
		view.queue_free()

func pool_count() -> int:
	return _pool.size()

func switch_room(enter: bool, structures: Dictionary) -> void:
	for view in outdoor.values():
		if is_instance_valid(view):
			view.visible = not enter
	for key in indoor.keys():
		_free_view(indoor, key)
	if enter:
		for key in structures:
			spawn("structure", _tile(key), structures[key])

func _tile(key: String) -> Vector2i:
	return Vector2i(int(key.get_slice(",", 0)), int(key.get_slice(",", 1)))

func _index(kind: String) -> Dictionary:
	return indoor if world.in_interior and kind == "structure" else outdoor

func _free_view(index: Dictionary, key: String) -> void:
	var view = index.get(key)
	if is_instance_valid(view):
		view.queue_free()
	index.erase(key)

func spawn(kind: String, tile: Vector2i, data: Dictionary) -> void:
	var index := _index(kind)
	var key := "%d,%d:%s" % [tile.x, tile.y, kind]
	if index.has(key):
		world.canopy_grid.erase(index[key])
		_structures.erase(index[key])
		_free_view(index, key)
	if not (world.in_interior and kind == "structure"):
		var bucket := _bucket(tile)
		if not _by_chunk.has(bucket):
			_by_chunk[bucket] = {}
		_by_chunk[bucket][key] = true
	var view: WorldPropView
	if kind == "prop" and not _pool.is_empty():
		view = _pool.pop_back()
		reused += 1
	else:
		view = WorldPropView.new()
		world.ysort_root.add_child(view)
	var awake := kind != "prop" or not _animation_area.has_area() or _animation_area.has_point(tile / MainWorld.CHUNK_SIZE)
	view.setup(kind, tile, data, awake)
	view.visible = not world.in_interior or kind == "structure"
	index[key] = view
	if kind == "structure" and not world.in_interior:
		_structures.put(view, view.global_position)
	if view._tall and not (world.in_interior and kind == "structure"):
		world.canopy_grid.put(view, view.position)

func nearby_structures(at: Vector2, radius: float) -> Array:
	return indoor.values() if world.in_interior else _structures.nearby(at, radius)

func remove(tile: Vector2i, kind: String) -> void:
	var key := "%d,%d:%s" % [tile.x, tile.y, kind]
	if world.in_interior and kind == "structure":
		_free_view(indoor, key)
		return
	var ids: Dictionary = _by_chunk.get(_bucket(tile), {})
	ids.erase(key)
	_retire(key)

func refresh_at(tx: int, ty: int, kind: String) -> void:
	var view = _index(kind).get("%d,%d:%s" % [tx, ty, kind])
	if is_instance_valid(view):
		view.refresh()

func refresh_indoor_structure(key: String) -> void:
	var view = indoor.get(key + ":structure")
	if is_instance_valid(view):
		view.refresh()

func shake(tx: int, ty: int, kind: String) -> Texture2D:
	var view = outdoor.get("%d,%d:%s" % [tx, ty, kind])
	if not is_instance_valid(view):
		return null
	view.trigger_hit_shake()
	return view.sprite

func redraw_terrain(key: String) -> void:
	if _recent.has(key):
		_free_view(_recent, key)
	var terrain = terrains.get(key)
	if is_instance_valid(terrain):
		terrain.queue_redraw()

func refresh_indoor() -> void:
	for view in indoor.values():
		if is_instance_valid(view):
			view.refresh()

func refresh_outdoor() -> void:
	for key in _recent.keys():
		_free_view(_recent, key)
	for key in terrains:
		redraw_terrain(key)
	for view in outdoor.values():
		if is_instance_valid(view):
			view.refresh()
