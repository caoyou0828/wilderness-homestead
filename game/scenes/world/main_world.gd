class_name MainWorld
extends Node2D
## 世界状态、节点生命周期、空间查询与各子系统的统一入口。

const TILE_SIZE := WorldGenerator.TILE_SIZE
const CHUNK_SIZE := WorldGenerator.CHUNK_SIZE

const INTERIOR_W := 14
const INTERIOR_H := 12

const PlayerScript := preload("res://scenes/entities/player.gd")

var mountain := preload("res://scenes/world/mountain.gd").new()
var on_expedition: bool:
	get: return caves.active or mountain.active
var entity_root: Node2D:
	get: return mountain.actors if mountain.active else caves.actors if caves.active else ysort_root
var caves := preload("res://scenes/world/cave_manager.gd").new()
var forage := preload("res://scenes/world/expedition_forage.gd").new()
var ranch := preload("res://scenes/world/ranch.gd").new()
var generator: WorldGenerator
var preparation := preload("res://scenes/world/map_preparation.gd").new()
var chunks: Dictionary = {}
var animal_focus := Rect2()
var animals_grid := preload("res://scenes/world/spatial_grid.gd").new()
var canopy_grid := preload("res://scenes/world/spatial_grid.gd").new()
var rivers := preload("res://scenes/world/river_channel.gd").new(self)
var fishery := preload("res://scenes/world/fishery.gd").new(self)
var harbor := preload("res://scenes/world/harbor.gd").new()
var voyage := preload("res://scenes/world/voyage.gd").new(self)
var explored_chunks: Dictionary = {}

# 农舍木屋独立室内空间数据
var in_interior: bool = false
var outdoor_return_pos: Vector2 = Vector2.ZERO
var interior_data: Dictionary = {} # {tiles: PackedStringArray, structures: Dictionary}
var _interior_terrain: Node2D
var views := preload("res://scenes/world/world_views.gd").new(self)
# 已有的地形和场景观察者继续共用相同索引，节点增删统一交由 views 处理。
var _active_terrains: Dictionary:
	get: return views.terrains
var _active_views: Dictionary:
	get: return views.outdoor
var _interior_views: Dictionary:
	get: return views.indoor

var atmosphere := preload("res://scenes/world/valley_atmosphere.gd").new()

var terrain_root: Node2D
var ysort_root: Node2D
var overlay_root := preload("res://scenes/world/world_overlay.gd").new(self)
var _floating_texts: Array:
	get: return overlay_root.floating_texts
var ambient_modulate: CanvasModulate
var island_light:=preload("res://scenes/world/island_light.gd").new()

var player: CharacterBody2D

var farmhouse := preload("res://scenes/world/farmhouse.gd").new(self)
var chunk_stream := preload("res://scenes/world/chunk_stream.gd").new(self)
var cultivation := preload("res://scenes/world/cultivation.gd").new(self)
var construction := preload("res://scenes/world/construction.gd").new(self)
var harvest := preload("res://scenes/world/harvest.gd").new(self)
var world_snapshot := preload("res://scenes/world/world_snapshot.gd").new(self)
var inspection := preload("res://scenes/world/inspection.gd").new(self)

func _ready() -> void:
	GameManager.world_node = self
	add_child(ranch)
	harbor.world=self
	add_child(harbor)
	caves.world = self
	add_child(caves)
	mountain.world=self
	add_child(mountain)
	forage.world = self
	add_child(forage)
	add_child(mountain.magic)

	terrain_root = Node2D.new()
	terrain_root.name = "TerrainRoot"
	terrain_root.z_index = -10
	add_child(terrain_root)

	_interior_terrain = Node2D.new()
	_interior_terrain.name = "InteriorTerrain"
	_interior_terrain.z_index = -9
	_interior_terrain.visible = false
	_interior_terrain.draw.connect(farmhouse.draw_interior_terrain)
	add_child(_interior_terrain)

	ysort_root = Node2D.new()
	ysort_root.name = "YSortEntities"
	ysort_root.y_sort_enabled = true
	add_child(ysort_root)

	add_child(overlay_root)

	ambient_modulate = CanvasModulate.new()
	ambient_modulate.name = "DayNightModulate"
	add_child(ambient_modulate)
	add_child(island_light)

	add_child(atmosphere)
	atmosphere.setup(self)

	EventBus.season_changed.connect(func(_s: String): refresh_all_active_visuals())

func _exit_tree() -> void:
	preparation.stop()

func start_world(p_seed: int, save_payload: Dictionary = {}) -> void:
	preparation.stop()
	ranch.reset(self,save_payload.get("world",{}).get("ranch",{}))
	_clear_all_active()
	chunks.clear()
	rivers.sections.clear()
	explored_chunks.clear()
	construction.reset()
	fishery.reset(save_payload.get("world",{}))
	chunk_stream.population.reset(save_payload.get("world",{}))
	atmosphere.reset(p_seed)
	in_interior = false
	farmhouse.init_default_interior()

	GameManager.world_seed = p_seed
	var version := WorldGenerator.LANDSCAPE_VERSION
	if not save_payload.is_empty():
		version = int(save_payload.get("world", {}).get("landscape_version", 1))
	generator = WorldGenerator.new(p_seed, version)
	voyage.reset(save_payload.get("world",{}).get("voyage",{}))
	harbor.reset(save_payload.get("world",{}).get("harbor",{}))

	atmosphere.setup_coast(generator)

	if not save_payload.is_empty():
		apply_world_deltas(save_payload.get("world", {}))

	player = PlayerScript.new()
	ysort_root.add_child(player)
	GameManager.player_node = player

	var spawn_pos := tile_to_world_center(generator.spawn_tile)
	player.global_position = spawn_pos
	player.respawn_position = spawn_pos
	outdoor_return_pos = spawn_pos

	var mountain_save: Dictionary=save_payload.get("world",{}).get("mountain",{})
	var mine_save: Dictionary = save_payload.get("world",{}).get("caves",{})
	var saved_in_interior := false
	if not save_payload.is_empty():
		var pdict: Dictionary = save_payload.get("player", {})
		var p_arr: Array = pdict.get("pos", [spawn_pos.x, spawn_pos.y])
		var r_arr: Array = pdict.get("respawn_pos", [spawn_pos.x, spawn_pos.y])
		player.global_position = Vector2(float(p_arr[0]), float(p_arr[1]))
		player.respawn_position = Vector2(float(r_arr[0]), float(r_arr[1]))
		var wdict: Dictionary = save_payload.get("world", {})
		var ret_arr: Array = wdict.get("outdoor_return_pos", [spawn_pos.x, spawn_pos.y])
		outdoor_return_pos = Vector2(float(ret_arr[0]), float(ret_arr[1]))
		saved_in_interior = bool(wdict.get("in_interior", false))
		for saved_drop in wdict.get("drops", []):
			DroppedItem.restore(ysort_root, saved_drop)

	var saved_pos := player.global_position
	caves.setup(mine_save)
	mountain.setup(mountain_save)
	# 旧档保护区和入口已写回，之后生成器的基础地貌只读。
	var resume_key = null
	var mine_id := int(mine_save.get("active_id", -1))
	var floor_number := int(mine_save.get("depth", 0))
	var segment := int(mountain_save.get("level", 0))
	if not saved_in_interior:
		if mine_id >= 0 and mine_id < caves.entrances.size() and floor_number >= 1 and floor_number <= 10 and caves.cycle == int(mine_save.get("cycle", -1)):
			resume_key = caves.room_key(mine_id, floor_number)
		elif segment >= 1 and segment <= mountain.highest_unlocked():
			resume_key = segment
	preparation.start(generator, resume_key)
	if segment > 0:
		player.global_position = mountain.return_pos
	if mine_id >= 0:
		var outside: Array = mine_save.return_pos
		player.global_position = Vector2(outside[0],outside[1])
	if saved_in_interior:
		_set_interior_mode(true, false)
	else:
		# 旧档可能把角色保存在现在有碰撞的藤架上。
		player.global_position = safe_standing_position(player.global_position)
		_set_interior_mode(false, false)

	ambient_modulate.color = _get_effective_ambient()
	if resume_key is Vector4i:
		caves.enter(mine_id, floor_number, saved_pos)
	elif resume_key is int:
		if not mountain_save.has("route_version"):
			saved_pos=mountain._remap(saved_pos, segment)
		mountain.enter(segment, saved_pos)
	EventBus.world_ready.emit()

func _get_effective_ambient() -> Color:
	if mountain.active:
		return TimeManager.get_ambient_color().lerp(Color.WHITE,0.42)
	if caves.active:
		return caves.ambient()
	if in_interior:
		return Color(1.0, 0.96, 0.88, 1.0)
	return TimeManager.get_ambient_color()

func refresh_interior_visuals() -> void:
	views.refresh_indoor()

func refresh_all_active_visuals() -> void:
	views.refresh_outdoor()

func _clear_all_active() -> void:
	forage.reset()
	mountain.magic.reset()
	mountain.reset()
	caves.reset()
	# 先退出场景树，使旧世界的掉落物、箭、动物和玩家立即退出各组。
	# 仅 queue_free 会让它们在同帧读档后仍然能够与新角色交互。
	for root in [ysort_root, terrain_root]:
		for node in root.get_children():
			node.queue_free()
			root.remove_child(node)
	GameManager.player_node = null
	player = null
	animal_focus = Rect2()
	animals_grid.clear()
	canopy_grid.clear()
	views.reset()
	chunk_stream.reset()
	overlay_root.reset()

func _process(delta: float) -> void:
	island_light.refresh(self)
	if not GameManager.in_game or player == null:
		return
	ambient_modulate.color = _get_effective_ambient()
	if not in_interior and not on_expedition:
		chunk_stream.update_active_chunks(false)
		# 使用实际相机范围，拉远镜头或飞行时也不降低屏幕内动物更新频率。
		animal_focus = (get_canvas_transform().affine_inverse() * get_viewport_rect()).grow(144.0)
		views.update_animation_area(animal_focus, player.global_position)

	var advancing := not TimeManager.paused and not GameManager.ui_modal_open
	if advancing or (harbor.visible and not harbor.docked()):
		harbor.tick(delta if advancing else 0.0)
	if advancing:
		voyage.sync_mail()
		if in_interior:
			farmhouse.tick(delta)
		construction.tick_campfires_and_furnaces(delta)
		if not on_expedition:
			atmosphere.tick(delta)
	overlay_root.tick(delta, advancing)

func spawn_hit_particles(wpos: Vector2, col: Color, count: int = 8) -> void:
	overlay_root.spawn_hit_particles(wpos, col, count)

func spawn_arrow(start_pos: Vector2, dir: Vector2, dmg: int, powered: bool = false) -> void:
	if in_interior:
		return
	var arr := ArrowProjectile.new()
	entity_root.add_child(arr)
	arr.setup(start_pos, dir, dmg, powered)

func _spawn_view(kind: String, tile: Vector2i, data: Dictionary) -> void:
	views.spawn(kind, tile, data)

func _remove_view(tile: Vector2i, kind: String) -> void:
	views.remove(tile, kind)

func _refresh_view(tx: int, ty: int, kind: String) -> void:
	views.refresh_at(tx, ty, kind)

func world_to_tile(wpos: Vector2) -> Vector2i:
	return Vector2i(int(floor(wpos.x / TILE_SIZE)), int(floor(wpos.y / TILE_SIZE)))

func tile_to_world_center(tile: Vector2i) -> Vector2:
	return Vector2((tile.x + 0.5) * TILE_SIZE, (tile.y + 0.5) * TILE_SIZE)

func _split_tile(tx: int, ty: int) -> Array:
	return split_tile(tx, ty)

func split_tile(tx: int, ty: int) -> Array:
	return [
		int(floor(float(tx) / CHUNK_SIZE)),
		int(floor(float(ty) / CHUNK_SIZE)),
		posmod(tx, CHUNK_SIZE),
		posmod(ty, CHUNK_SIZE)
	]

func get_tile_type(tx: int, ty: int) -> String:
	if mountain.active:
		return "mountain_trail" if mountain.walkable(Vector2i(tx,ty)) else "cliff"
	if caves.active:
		match caves.layout.tiles.get(Vector2i(tx,ty)):
			"floor": return "cave_floor"
			"lake": return "water"
			_: return "cliff"
	if in_interior:
		if tx < 0 or ty < 0 or tx >= INTERIOR_W or ty >= INTERIOR_H:
			return "indoor_wall"
		return interior_data["tiles"][ty * INTERIOR_W + tx]
	if Vector2i(tx,ty) in caves.entrances:
		return "cave_mouth"
	return get_outdoor_tile_type(tx, ty)

func get_outdoor_tile_type(tx: int, ty: int) -> String:
	var cdata := chunk_stream.at_tile(tx, ty)
	if cdata.is_empty():
		return "water"
	return cdata["tiles"][chunk_stream.tile_offset(tx, ty)]

func get_biome_at(tx: int, ty: int) -> String:
	if mountain.active:
		return "deep_forest"
	if caves.active:
		return "rocky_mine"
	if in_interior:
		return "home_meadow"
	var cdata := chunk_stream.at_tile(tx, ty)
	if cdata.is_empty():
		return "ocean"
	return cdata["biomes"][chunk_stream.tile_offset(tx, ty)]

func set_tile_type(tx: int, ty: int, new_type: String) -> void:
	if on_expedition:
		return
	if in_interior:
		return
	set_outdoor_tile_type(tx, ty, new_type)

func set_outdoor_tile_type(tx: int, ty: int, new_type: String) -> void:
	var sp := split_tile(tx, ty)
	var cdata := _ensure_chunk(sp[0], sp[1])
	if cdata.is_empty():
		return
	var old_type: String = cdata["tiles"][sp[3] * CHUNK_SIZE + sp[2]]
	if old_type == new_type:
		return
	cdata.erase("_habitats")
	cdata.erase("_ground_runs")
	var channel_changed := old_type in Features.CHANNEL_TILES or new_type in Features.CHANNEL_TILES
	if channel_changed:
		cdata.erase("_channels")
	cdata["tiles"][sp[3] * CHUNK_SIZE + sp[2]] = new_type
	cdata["dirty"] = true
	# 水面遮罩跨两格，桥头还要向外检查一格。普通地表只影响相邻接缝。
	var margin := 3 if channel_changed else 1
	for dy in range(-1 if sp[3] < margin else 0, 2 if sp[3] >= CHUNK_SIZE - margin else 1):
		for dx in range(-1 if sp[2] < margin else 0, 2 if sp[2] >= CHUNK_SIZE - margin else 1):
			if channel_changed:
				rivers.sections.erase(Vector2i(sp[0] + dx, sp[1] + dy))
			var ckey := "%d,%d" % [sp[0] + dx, sp[1] + dy]
			views.redraw_terrain(ckey)

func get_prop_at(tx: int, ty: int) -> Dictionary:
	if mountain.active:
		return mountain.props.get(Vector2i(tx,ty),{})
	if caves.active:
		return caves.layout.props.get(Vector2i(tx,ty),{})
	if in_interior:
		return {}
	var cdata := chunk_stream.at_tile(tx, ty)
	if cdata.is_empty():
		return {}
	return cdata["props"].get(chunk_stream.local_key(tx, ty), {})

func get_crop_at(tx: int, ty: int) -> Dictionary:
	if on_expedition:
		return {}
	if in_interior:
		return {}
	var cdata := chunk_stream.at_tile(tx, ty)
	if cdata.is_empty():
		return {}
	return cdata["crops"].get(chunk_stream.local_key(tx, ty), {})

const SOLID_TERRAIN := ["cave_mouth", "water", "indoor_wall", "waterfall", "cliff", "mountain"]
const Features := preload("res://scripts/chunk_features.gd")
const TRUNKS := Features.TRUNKS
const BOULDERS := Features.BOULDERS
const SOLID_PROPS := Features.SOLID_PROPS

func is_tile_blocked(tx: int, ty: int, for_placement: bool = false) -> bool:
	var ttype := get_tile_type(tx, ty)
	if for_placement and not in_interior:
		var at := Vector2i(tx, ty)
		if mountain.trailhead.distance_squared_to(at) < 6.25:
			return true
		for entrance: Vector2i in caves.entrances:
			if entrance.distance_squared_to(at) < 6.25:
				return true
	if ttype in SOLID_TERRAIN or (for_placement and ttype in ["bridge", "pier"]):
		return true
	if in_interior and for_placement and ttype == "indoor_mat":
		return true
	var sinfo := get_structure_info_at(tx, ty)
	if not sinfo.is_empty():
		if for_placement:
			return true
		var sdata: Dictionary = sinfo["data"]
		var sid := String(sdata.get("id", ""))
		if sid in ["wood_fence", "wood_gate"] and bool(sdata.get("gate_open", false)):
			return false
		if not bool(ItemDB.get_item(sid).get("blocks", true)):
			return false
		return true
	var prop := get_prop_at(tx, ty)
	if not prop.is_empty():
		if for_placement:
			return true
		var ptype := String(prop.get("type", ""))
		if ptype in TRUNKS or ptype in BOULDERS or ptype in SOLID_PROPS:
			return true
	var crop := get_crop_at(tx, ty)
	return not crop.is_empty() and (for_placement or bool(crop.get("trellis", false)))

func safe_standing_position(wpos: Vector2) -> Vector2:
	if is_circle_walkable(wpos,8.5):
		return wpos
	var tile := world_to_tile(wpos)
	var limit := maxi(INTERIOR_W,INTERIOR_H) if in_interior else generator.size
	for radius in range(1,limit):
		var best := wpos
		var distance := INF
		# 逐圈只看边界，优先选离落点最近的可走格，不移动或销毁原有建筑。
		for offset in range(-radius,radius):
			for vector in [Vector2i(offset,-radius),Vector2i(radius,offset),Vector2i(-offset,radius),Vector2i(-radius,-offset)]:
				var candidate := tile_to_world_center(tile+vector)
				var d := wpos.distance_squared_to(candidate)
				if d<distance and is_circle_walkable(candidate,8.5):
					distance = d
					best = candidate
		if distance<INF:
			return best
	return wpos

# 建造与交互沿用完整占格。移动只测试圆形脚印与树根、石块、建筑基座的交集。
func is_circle_walkable(wpos: Vector2, radius: float) -> bool:
	if rivers.contact(wpos,radius) > 0.0:
		return false
	if mountain.active and not mountain.on_slope(wpos,radius):
		return false
	var outdoor := not in_interior and not on_expedition
	var lo := world_to_tile(wpos - Vector2.ONE * radius)
	var hi := world_to_tile(wpos + Vector2.ONE * radius)
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var corner := Vector2(x, y) * TILE_SIZE
			var end := corner + Vector2.ONE * TILE_SIZE
			if wpos.distance_squared_to(wpos.clamp(corner, end)) >= radius * radius:
				continue
			var obstacle := 0.0
			if outdoor:
				if Vector2i(x,y) in caves.entrances:
					return false
				var chunk := chunk_stream.at_tile(x, y)
				var offset := chunk_stream.tile_offset(x, y)
				if chunk.is_empty() or chunk.tiles[offset] == "water":
					continue # 室外水面已按连续岸线判定，不能再次按整格阻挡。
				if chunk.tiles[offset] in SOLID_TERRAIN:
					return false
				if not chunk.crops.is_empty() and chunk.crops.get(chunk_stream.local_key(x, y), {}).get("trellis", false):
					return false
				if not chunk.props.is_empty():
					obstacle = Features.props(chunk).radii[offset]
			else:
				if get_tile_type(x,y) in SOLID_TERRAIN:
					return false
				var prop := String(get_prop_at(x,y).get("type", ""))
				if prop in TRUNKS or prop in BOULDERS or prop in SOLID_PROPS:
					obstacle = Features.radius(prop)
			if obstacle > 0.0 and wpos.distance_squared_to(corner + Vector2(16,20)) < (radius + obstacle) ** 2:
				return false
			var info := get_structure_info_at(x,y)
			if info.is_empty():
				continue
			var sid := String(info.data.id)
			if not bool(ItemDB.get_item(sid).get("blocks", true)):
				continue
			if sid in ["wood_fence", "wood_gate"]:
				if not info.data.get("gate_open",false):
					return false
				continue
			if construction.ENCLOSURE_SPECS.has(sid):
				# 大型露天畜舍：后棚与四周围栏阻挡，院内草地与正南大门可自由步入与动物共处
				var spec: Dictionary = construction.ENCLOSURE_SPECS[sid]
				var esz := Vector2(construction.get_structure_size(sid)) * TILE_SIZE
				var ebase := Vector2(info.anchor) * TILE_SIZE
				var sh := float(spec.shelter_px)
				var gw := float(spec.gate_w)
				var gl := esz.x * 0.5 - gw * 0.5
				var gr := esz.x * 0.5 + gw * 0.5
				var walls: Array[Rect2] = [
					Rect2(ebase.x + 4.0, ebase.y + 8.0, esz.x - 8.0, sh - 10.0),
					Rect2(ebase.x + 2.0, ebase.y + sh - 8.0, 10.0, esz.y - sh + 4.0),
					Rect2(ebase.x + esz.x - 12.0, ebase.y + sh - 8.0, 10.0, esz.y - sh + 4.0),
					Rect2(ebase.x + 2.0, ebase.y + esz.y - 12.0, maxf(0.0, gl - 2.0), 10.0),
					Rect2(ebase.x + gr, ebase.y + esz.y - 12.0, maxf(0.0, esz.x - gr - 2.0), 10.0),
				]
				for wall in walls:
					if wall.size.x > 0.0 and wall.size.y > 0.0:
						var clamped := wpos.clamp(wall.position, wall.end)
						if wpos.distance_squared_to(clamped) < radius * radius:
							return false
				continue
			var nearest: Vector2
			if in_interior:
				var size := Vector2(construction.get_structure_size(sid)) * TILE_SIZE
				var base := Vector2(info.anchor) * TILE_SIZE
				nearest = wpos.clamp(base + Vector2(5, size.y * 0.28), base + size - Vector2(5,4))
			else:
				nearest = wpos.clamp(info.min_corner, info.max_corner)
			if wpos.distance_squared_to(nearest) < radius * radius:
				return false
	return true

func creatures_near(at: Vector2, radius: float) -> Array:
	if on_expedition:
		# 室外节点切场后仅隐藏；本层还包含独立的山兽、树灵与守卫。
		var active := []
		for mob in get_tree().get_nodes_in_group("expedition_creatures"):
			if mob.is_in_group("creatures") and mob.is_visible_in_tree() and not mob.is_queued_for_deletion() and at.distance_squared_to(mob.global_position) <= radius * radius:
				active.append(mob)
		return active
	return animals_grid.nearby(at, radius)

func find_nearest_prop_pos(wpos: Vector2, prop_type: String, max_dist_px: float) -> Dictionary:
	if in_interior or on_expedition:
		return {}
	var span := float(CHUNK_SIZE * TILE_SIZE)
	var range_px := Vector2.ONE * max_dist_px
	var lo := Vector2i(((wpos - range_px) / span).floor())
	var hi := Vector2i(((wpos + range_px) / span).floor())
	var best_d2 := max_dist_px * max_dist_px
	var best := {}
	for cy in range(lo.y, hi.y + 1):
		for cx in range(lo.x, hi.x + 1):
			var ckey := "%d,%d" % [cx, cy]
			if not chunks.has(ckey):
				continue
			var props: Dictionary = Features.props(chunks[ckey]).cells
			for ptile: Vector2i in props.get(prop_type, []):
				var ppos := tile_to_world_center(ptile)
				var d2 := wpos.distance_squared_to(ppos)
				if d2 <= best_d2:
					best_d2 = d2
					best = {"tile": ptile, "pos": ppos}
	return best

func has_nearby_prop(tx: int, ty: int, prop_type: String, max_dist_tiles: float) -> bool:
	if in_interior or on_expedition:
		return false
	return not find_nearest_prop_pos(tile_to_world_center(Vector2i(tx, ty)), prop_type, max_dist_tiles * TILE_SIZE).is_empty()

func anger_bee_hive(htile: Vector2i, fallback_pos: Vector2 = Vector2.ZERO) -> int:
	var count := 0
	var ref_pos := fallback_pos if fallback_pos != Vector2.ZERO else tile_to_world_center(htile)
	var candidates := creatures_near(ref_pos, 260.0)
	if htile.x >= 0:
		for bee in chunk_stream.population.hive_members(htile):
			if bee not in candidates:
				candidates.append(bee)
	for other in candidates:
		if not is_instance_valid(other) or other.is_queued_for_deletion():
			continue
		if String(other.creature_id) != "bee":
			continue
		var same_hive: bool = htile.x >= 0 and bool(other.has_hive) and other.hive_tile == htile
		var close_by: bool = other.global_position.distance_to(ref_pos) <= 260.0
		if same_hive or close_by:
			other._provoked = true
			other._nap_timer = 0.0
			other._graze_timer = 0.0
			other.visible = true
			other.modulate.a = 1.0
			other.state = "chase"
			count += 1
	return count

func is_near_heat_source(wpos: Vector2) -> bool:
	if on_expedition:
		return mountain.active and forage.lit_near(wpos)
	if in_interior:
		return true
	for v in views.nearby_structures(wpos, 6.2 * TILE_SIZE):
		if not is_instance_valid(v) or v.kind != "structure":
			continue
		var sid := String(v.data_ref.get("id", ""))
		if sid in ["campfire", "stone_furnace"] and (float(v.data_ref.get("fuel", 0.0)) > 0.0 or (v.data_ref.has("job") and KitchenRules.minutes_left(v.data_ref) > 0)):
			if wpos.distance_to(v.global_position) <= 6.2 * TILE_SIZE:
				return true
		elif sid == "farmhouse":
			if wpos.distance_to(v.global_position) <= 4.2 * TILE_SIZE:
				return true
		elif sid in ["cookpot", "bakery", "fryer"] and v.data_ref.has("job") and KitchenRules.minutes_left(v.data_ref) > 0:
			if wpos.distance_to(v.global_position) <= 4.2 * TILE_SIZE:
				return true
	return false

func is_near_light_source(wpos: Vector2) -> bool:
	if mountain.active:
		return mountain._near(mountain.TOP,140) or mountain._near(mountain.bottom,96) or forage.lit_near(wpos)
	if in_interior:
		return true
	if is_near_heat_source(wpos):
		return true
	for v in views.nearby_structures(wpos, 5.2 * TILE_SIZE):
		if not is_instance_valid(v) or v.kind != "structure":
			continue
		var sid := String(v.data_ref.get("id", ""))
		if sid=="wind_lantern" and wpos.distance_to(v.global_position)<=construction.WIND_LIGHT_RANGE*TILE_SIZE:
			return true
		if sid == "tide_lamp" and wpos.distance_to(v.global_position) <= 4.5 * TILE_SIZE:
			return true
		if sid == "shop_stall" and wpos.distance_to(v.global_position) <= 5.2 * TILE_SIZE:
			return true
		elif sid == "ruin_chest" and not bool(v.data_ref.get("opened", false)) and wpos.distance_to(v.global_position) <= 2.6 * TILE_SIZE:
			return true
	return false

func get_nearby_stations(wpos: Vector2) -> Dictionary:
	if on_expedition:
		return {}
	var res := {"hand": true, "workbench": false, "campfire": false, "cookpot": false, "furnace": false}
	var max_dist := 2.9 * TILE_SIZE
	for v: WorldPropView in views.nearby_structures(wpos, max_dist):
		if not is_instance_valid(v) or v.kind != "structure":
			continue
		if wpos.distance_to(v.global_position) <= max_dist:
			var sid := String(v.data_ref.get("id", ""))
			if sid == "workbench":
				res["workbench"] = true
			elif sid == "campfire" and float(v.data_ref.get("fuel", 0.0)) > 0.0:
				res["campfire"] = true
			elif sid == "cookpot":
				res["cookpot"] = true
			elif sid == "stone_furnace":
				res["furnace"] = true
	return res

func nearby_chest_inventories(wpos: Vector2, radius: float = 4.2 * TILE_SIZE) -> Array:
	var result := []
	if on_expedition:
		return result
	for v: WorldPropView in views.nearby_structures(wpos, radius):
		if not is_instance_valid(v) or v.kind != "structure":
			continue
		if String(v.data_ref.get("id", "")) == "chest" and v.data_ref.has("inventory"):
			if wpos.distance_to(v.global_position) <= radius:
				result.append(v.data_ref["inventory"])
	return result

# 手能触及的距离比地面物品的吸附范围大。先入包，再将装不下的部分留在采集点。
func collect_forage(at: Vector2, loot: Dictionary) -> void:
	var line := 0
	var overflow := false
	for id: String in loot:
		var count: int = loot[id]
		var remaining := GameManager.add_item(id, count)
		if count > remaining:
			overlay_root.pickup(at, id, count - remaining, line)
			line += 1
		if remaining > 0:
			overflow = true
			spawn_dropped_item(at, id, remaining, false)
	if overflow:
		EventBus.toast_requested.emit("行囊已满，装不下的物品留在采集点。", Color("#ffd79d"))

func spawn_dropped_item(wpos: Vector2, item_id: String, count: int, scatter: bool = true, quality: int = 0) -> void:
	if count <= 0:
		return
	var drop := DroppedItem.new()
	drop.indoor = in_interior
	entity_root.add_child(drop)
	drop.global_position = wpos
	drop.quality = clampi(quality,0,3)
	drop.setup(item_id, count, scatter)

func spawn_player_dropped_slot(wpos: Vector2, slot_data: Dictionary, qty: int, throw_dir: Vector2) -> void:
	if qty <= 0 or slot_data.is_empty():
		return
	var meta := {}
	for k in ["quality", "durability", "water", "burn_left", "age"]:
		if slot_data.has(k):
			meta[k] = slot_data[k]
	var drop := DroppedItem.new()
	drop.indoor = in_interior
	entity_root.add_child(drop)
	drop.global_position = wpos
	drop.setup_player_drop(String(slot_data["id"]), qty, throw_dir, meta)

# 室内地形、进出农舍和室内外视图切换。
func enter_farmhouse(house_anchor: Vector2i) -> void:
	farmhouse.enter_farmhouse(house_anchor)

func exit_farmhouse() -> void:
	farmhouse.exit_farmhouse()

func _set_interior_mode(enter: bool, relocate_player: bool) -> void:
	farmhouse.set_interior_mode(enter, relocate_player)

# 发现区块、维护活跃视图、生成与转移野生动物。
func _ensure_chunk(cx: int, cy: int) -> Dictionary:
	return chunk_stream.ensure_chunk(cx, cy)

# 耕地、肥力、灌溉、播种与清晨作物生长。
func trigger_sprinkler_at(tx: int, ty: int, sid: String, show_fx: bool = true) -> int:
	return cultivation.trigger_sprinkler_at(tx, ty, sid, show_fx)

func get_fertility(tx: int, ty: int) -> int:
	return cultivation.get_fertility(tx, ty)

func set_fertility(tx: int, ty: int, amount: int) -> void:
	cultivation.set_fertility(tx, ty, amount)

func fertilize(tx: int, ty: int, item_id: String) -> bool:
	if on_expedition:
		return false
	return cultivation.fertilize(tx, ty, item_id)

func till_tile(tx: int, ty: int, silent_fail: bool = false) -> bool:
	if on_expedition:
		return false
	return cultivation.till_tile(tx, ty, silent_fail)

func water_tile(tx: int, ty: int, silent_sfx: bool = false) -> bool:
	if on_expedition:
		return false
	return cultivation.water_tile(tx, ty, silent_sfx)

func _near_water(tx: int, ty: int) -> bool:
	return cultivation.near_water(tx, ty)

func _flower_bonus(tx: int, ty: int, cdef: Dictionary) -> bool:
	return cultivation.flower_bonus(tx, ty, cdef)

func clear_crop(tx: int, ty: int) -> bool:
	if on_expedition:
		return false
	return cultivation.clear_crop(tx, ty)

func sowing_error(tx: int, ty: int, cdef: Dictionary) -> String:
	return cultivation.sowing_error(tx, ty, cdef)

func plant_seed(tx: int, ty: int, seed_item_id: String) -> bool:
	if on_expedition:
		return false
	return cultivation.plant_seed(tx, ty, seed_item_id)

func on_new_day(new_day: int, wet_weather: bool, season: String) -> void:
	fishery.netted.clear()
	chunk_stream.new_day()
	mountain.new_day(new_day)
	caves.new_day(new_day)
	cultivation.on_new_day(new_day, wet_weather, season)

# 建筑占地、搭建、拆卸及燃料消耗。
func get_structure_info_at(tx: int, ty: int) -> Dictionary:
	if on_expedition:
		return {}
	return construction.get_structure_info_at(tx, ty)

func placement_error(tx: int, ty: int, item_id: String) -> String:
	if on_expedition:
		return "请回到地表再建造。"
	return construction.placement_error(tx, ty, item_id)

func can_place_structure(tx: int, ty: int, item_id: String) -> bool:
	if on_expedition:
		return false
	return construction.can_place_structure(tx, ty, item_id)

func place_structure(tx: int, ty: int, item_id: String) -> bool:
	if on_expedition:
		return false
	return construction.place_structure(tx, ty, item_id)

func dismantle_structure(tx: int, ty: int) -> bool:
	if on_expedition:
		return false
	return construction.dismantle_structure(tx, ty)

# 采集、采矿、伐木、作物收获与宝箱掉落。
func hit_prop(tx: int, ty: int, tool_type: String, power: int, tool_tier: int = 1) -> bool:
	if mountain.active:
		return mountain.chop(Vector2i(tx,ty),tool_type,power,tool_tier)
	return harvest.hit_prop(tx, ty, tool_type, power, tool_tier)

func has_ripe_apple(tx: int, ty: int, tree: Dictionary) -> bool:
	return harvest.has_ripe_apple(tx, ty, tree)

func can_hand_gather(tx: int, ty: int) -> float:
	if on_expedition:
		return 0.32 if forage.available(Vector2i(tx,ty)) else 0.0
	return harvest.can_hand_gather(tx, ty)

func shake_gather_target(tx: int, ty: int) -> void:
	if on_expedition:
		var tile := Vector2i(tx,ty)
		if forage.sites.has(tile):
			spawn_hit_particles(tile_to_world_center(tile)-Vector2(0,9),forage.TINT[forage.sites[tile]],3)
		return
	harvest.shake_gather_target(tx, ty)

func harvest_or_pick(tx: int, ty: int, tool: String = "hand") -> bool:
	if on_expedition:
		return tool == "hand" and forage.gather(Vector2i(tx,ty))
	return harvest.harvest_or_pick(tx, ty, tool)

func open_ruin_chest(anchor: Vector2i, sdata: Dictionary) -> void:
	harvest.open_ruin_chest(anchor, sdata)

# 保存和恢复已修改区块、地力、牧场与农舍。
func serialize_world_deltas() -> Dictionary:
	return world_snapshot.serialize_world_deltas()

func apply_world_deltas(wdict: Dictionary) -> void:
	world_snapshot.apply_world_deltas(wdict)

# 按地块内容生成悬停信息。
func inspect_tile(tx: int, ty: int) -> Dictionary:
	return inspection.inspect_tile(tx, ty)
