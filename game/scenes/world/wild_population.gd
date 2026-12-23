extends RefCounted
## 每个栖息地用世界种子和坐标确定族群。区块只持有临时视图，离开区块不会刷新猎物或蜂蜜。
const Features := preload("res://scripts/chunk_features.gd")
const Creature := preload("res://scenes/entities/creature.gd")
const SIZE := WorldGenerator.CHUNK_SIZE
const GROUP_LIMIT := 13
const COATS := [Color.WHITE, Color("#fff4da"), Color("#e8eeff"), Color("#f4d4bd")]
var returns := {}
var _live := {}
var _packs := {}
# 可在一个蜂巢或一个族群完成后暂停。索引游标与占用格属于单个区块，互不干扰。
class Batch:
	var coord: Vector2i
	var hives: Array
	var ids: Array
	var first := 0
	var hive_index := 0
	var species_index := 0
	var used := {}
	var waiting := false
	var refreshing: bool

	func _init(at: Vector2i, cells: Array, refill: bool) -> void:
		coord = at
		hives = cells
		refreshing = refill
		ids = ItemDB.wildlife.keys()
		# 循环偏移防止配置文件靠后的物种总被区块上限挤掉。
		if not ids.is_empty():
			first = posmod(hash(Vector3i(at.x, at.y, GameManager.world_seed)), ids.size())

func reset(data: Dictionary = {}) -> void:
	_live.clear()
	_packs.clear()
	returns = data.get("wild_returns", {}).duplicate()
	prune()

func prune() -> void:
	for slot in returns.keys():
		if int(returns[slot]) <= TimeManager.day:
			returns.erase(slot)
	for mob in _live.values():
		if not is_instance_valid(mob) or mob.is_queued_for_deletion():
			continue
		if mob.creature_id == "bee" and not returns.has(mob.slot_id + ":loot"):
			mob.looted = false
		if mob.creature_id == "oak_boar":
			mob.cub = _has_cub(mob.slot_id)

func _has_cub(slot: String) -> bool:
	return not returns.has(slot + ":loot") and posmod(hash(slot + str(GameManager.world_seed)), 2) == 0

func harvest(mob) -> void:
	if not mob.slot_id.is_empty():
		returns[mob.slot_id + ":loot"] = TimeManager.day + (1 if mob.creature_id == "bee" else 5)

func forget(mob) -> void:
	var slot: String = mob.slot_id
	if slot.is_empty() or _live.get(slot) != mob:
		return
	var group_key := slot.get_slice(":", 0) + ":" + slot.get_slice(":", 1)
	_live.erase(slot)
	mob.pack.erase(mob)
	if mob.pack.is_empty():
		_packs.erase(group_key)

func deplete(slot: String, id: String) -> void:
	var days := int(ItemDB.wildlife.get(id, {}).get("days", 2))
	# 同群个体分日补回，给空出来的栖息地留出恢复时间。
	var extra := posmod(hash(slot), 2) if days > 1 else 0
	returns[slot] = TimeManager.day + days + extra
	if _live.has(slot):
		forget(_live[slot])

func _occupied(slot: String) -> bool:
	if int(returns.get(slot, 0)) > TimeManager.day:
		return true
	var existing = _live.get(slot)
	return is_instance_valid(existing) and not existing.is_queued_for_deletion()

func lure_rabbit(world, coord: Vector2i, burrow: Vector2, spawned: Array):
	# 无常驻兔群的洞口可引出一只。重复布笼共用同一名额和补充日期。
	var key := "%d,%d:wild_rabbit" % [coord.x, coord.y]
	if _packs.has(key) or _occupied(key + ":0") or TimeManager.get_phase() != "day":
		return null
	var point: Vector2 = world.safe_standing_position(burrow)
	if point.distance_to(burrow) > 64 or not world.is_circle_walkable(point, 7.5):
		return null
	return _spawn(world, "wild_rabbit", key, 0, point, spawned)

func _spawn(world, id: String, group_key: String, member: int, at: Vector2, spawned: Array):
	var slot := group_key + ":" + str(member)
	if _occupied(slot):
		return null
	if not _packs.has(group_key):
		_packs[group_key] = []
	var mob := Creature.new()
	world.ysort_root.add_child(mob)
	mob.setup(id, at)
	mob.slot_id = slot
	mob.habits.join_pack(member + posmod(hash(group_key), 2), at)
	mob.pack = _packs[group_key]
	mob.pack.append(mob)
	_live[slot] = mob
	if id == "oak_boar":
		mob.cub = _has_cub(slot)
	if id == "bee":
		mob.looted = returns.has(slot + ":loot")
	var variant := posmod(hash(slot + str(GameManager.world_seed)), 7)
	if variant < COATS.size():
		mob.coat = COATS[variant]
	mob._walk_cycle = float(posmod(hash(slot), 100)) * 0.0628
	spawned.append(mob)
	return mob

func hive_members(tile: Vector2i) -> Array:
	return _packs.get("%d,%d:bee" % [tile.x, tile.y], [])

func _hive(world, tile: Vector2i, prop: Dictionary, spawned: Array, batch: Batch) -> void:
	if TimeManager.get_season() == "winter":
		return
	var key := "%d,%d:bee" % [tile.x, tile.y]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(GameManager.world_seed, tile.x, tile.y))
	var at: Vector2 = world.tile_to_world_center(tile)
	var count := mini(int(prop.get("bee_cap",8)), rng.randi_range(4,8))
	for i in count:
		var angle := i * TAU / count + rng.randf_range(-0.28, 0.28)
		var point := at + Vector2.RIGHT.rotated(angle) * rng.randf_range(28, 74)
		if _occupied(key + ":" + str(i)):
			continue
		if not _offscreen(world, point, batch.refreshing):
			batch.waiting = true
			continue
		var cell: Vector2i = world.world_to_tile(point)
		if world.get_biome_at(cell.x, cell.y) == "home_meadow":
			point = at
		var bee = _spawn(world, "bee", key, i, point, spawned)
		if bee != null:
			bee.home_pos = at
			bee.has_hive = true
			bee.hive_pos = at
			bee.hive_tile = tile

func _offscreen(world, point: Vector2, refreshing: bool) -> bool:
	if world.player == null:
		return true
	var delta: Vector2 = (point - world.player.global_position).abs()
	if not refreshing:
		return delta.length() > 180.0
	var margin: Vector2 = world.player.view_extent() * 0.5 + Vector2.ONE * 72
	return delta.x > margin.x or delta.y > margin.y

func _anchor(rng: RandomNumberGenerator, pool: Array, cover: Array) -> Vector2i:
	var anchor: Vector2i = pool[rng.randi_range(0, pool.size() - 1)]
	if cover.is_empty():
		return anchor
	var site: Vector2i = cover[rng.randi_range(0, cover.size() - 1)]
	var score := INF
	for cell: Vector2i in pool:
		var d := cell.distance_squared_to(site)
		if d > 0 and d < score:
			anchor = cell
			score = d
	return anchor

func _family(world, id: String, pool: Array, cover: Array, spawned: Array, batch: Batch) -> void:
	var coord := batch.coord
	var used := batch.used
	var cfg: Dictionary = ItemDB.animals[id]
	var info: Dictionary = ItemDB.wildlife[id]
	var group_key := "%d,%d:%s" % [coord.x, coord.y, id]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(group_key + "/" + str(GameManager.world_seed))
	var area := minf(1.0, float(pool.size()) / (6.0 if cfg.zone in ["beach","waterside"] else 144.0))
	var density := float(info.get(TimeManager.get_season(),1.0))
	if not cover.is_empty() and id in ["wild_rabbit","bear"]:
		density *= 1.35
	if rng.randf() >= float(cfg.weight) * density * area:
		return
	var n := rng.randi_range(int(info.min), int(info.max))
	var center := _anchor(rng, pool, cover)
	var candidates: Array[Vector2i] = []
	for tile: Vector2i in pool:
		if tile.distance_squared_to(center) <= 18:
			candidates.append(tile)
	for i in n:
		if used.size() >= GROUP_LIMIT:
			break
		var slot := group_key + ":" + str(i)
		# 每个成员独立抽取，前一个位置暂缺不改变后面个体的落点。
		rng.seed = hash(slot + "/" + str(GameManager.world_seed))
		var first := rng.randi_range(0, candidates.size() - 1)
		for j in mini(candidates.size(), 16):
			var tile := candidates[(first + j) % candidates.size()]
			if used.has(tile) or world.is_tile_blocked(tile.x, tile.y, true):
				continue
			var point: Vector2 = world.tile_to_world_center(tile)
			if not world.is_circle_walkable(point, 8.0):
				continue
			used[tile] = true
			if not _occupied(slot):
				if _offscreen(world, point, batch.refreshing):
					_spawn(world, id, group_key, i, point, spawned)
				else:
					batch.waiting = true
			break

func begin(coord: Vector2i, data: Dictionary, refreshing: bool) -> Batch:
	return Batch.new(coord, Features.props(data).cells.get("wild_hive", []), refreshing)

# 屏外每次至多安排一批个体，完整保留群落顺序，入镜时 deadline 为 0，立即补齐。
func advance(world, data: Dictionary, spawned: Array, batch: Batch, deadline: int) -> bool:
	var start_count := spawned.size()
	var sites := Features.habitats(data)
	var props: Dictionary = Features.props(data).cells
	while batch.hive_index < batch.hives.size():
		var cell: Vector2i = batch.hives[batch.hive_index]
		batch.hive_index += 1
		var prop: Dictionary = data.props.get(world.chunk_stream.local_key(cell.x, cell.y), {})
		if prop.get("type") == "wild_hive" and world.get_biome_at(cell.x, cell.y) != "home_meadow":
			_hive(world, cell, prop, spawned, batch)
		if deadline > 0 and (spawned.size() - start_count >= 6 or Time.get_ticks_usec() >= deadline):
			return false
	while batch.species_index < batch.ids.size() and batch.used.size() < GROUP_LIMIT:
		if deadline > 0 and (spawned.size() - start_count >= 6 or Time.get_ticks_usec() >= deadline):
			return false
		var id: String = batch.ids[(batch.species_index + batch.first) % batch.ids.size()]
		batch.species_index += 1
		if id == "bee" or not ItemDB.animals.has(id):
			continue
		var cfg: Dictionary = ItemDB.animals[id]
		var pool: Array = sites.get(cfg.zone, [])
		if pool.is_empty() or cfg.weight <= 0:
			continue
		var preferred := String(ItemDB.wildlife[id].get("near",""))
		_family(world, id, pool, props.get(preferred, []), spawned, batch)
	return true
