extends RefCounted
## 区块内的只读查询表。只读取区块自身，后台准备和主线程失效后重建使用同一套规则。
const SIZE := WorldGenerator.CHUNK_SIZE
const TILE := WorldGenerator.TILE_SIZE
const RANK := {"rock_ground": 0, "savanna_grass": 1, "grass": 2, "forest_floor": 3}
const TRUNKS := ["tree", "stump", "dead_tree", "coconut_palm"]
const BOULDERS := ["rock", "copper_vein", "iron_vein", "gold_vein", "diamond_vein", "ruin_pillar"]
static func radius(kind: String) -> int:
	if kind in TRUNKS:
		return 5
	if kind=="rock":
		return 8
	if kind in BOULDERS or kind in SOLID_PROPS:
		return 10
	return 0

const SOLID_PROPS := ["wild_hive"]
const CHANNEL_TILES := ["water","waterfall","pier","bridge"]
const RIVER := 1
const SEA := 2
const OPEN_WATER := 4
const SPAN := 8

static func prepare(data: Dictionary, seed_value: int) -> void:
	variants(data, seed_value)
	ground_runs(data)
	channels(data)
	habitats(data)
	props(data)

# 纹理变体在地面、装饰、山峰与水面之间共享，沿用绝对坐标散列。
static func variants(data: Dictionary, seed_value: int) -> PackedInt64Array:
	if data.has("_variants"):
		return data._variants
	var origin := Vector2i(data.cx, data.cy) * SIZE
	var result := PackedInt64Array()
	result.resize(SIZE * SIZE)
	for i in result.size():
		result[i] = hash(Vector3i(origin.x + i % SIZE, origin.y + i / SIZE, seed_value))
	data._variants = result
	return result

# 着色器按世界像素采样，横向拼接成段，连续的完整行再合并为一个矩形。
static func ground_runs(data: Dictionary) -> Array[Rect2]:
	if data.has("_ground_runs"):
		return data._ground_runs
	var tiles: PackedStringArray = data.tiles
	var runs: Array[Rect2] = []
	var row := -1
	for y in SIZE:
		var first := -1
		for x in SIZE:
			var tile := tiles[y * SIZE + x]
			if tile in RANK or tile == "sand" or tile == "water":
				if first < 0:
					first = x
			elif first >= 0:
				runs.append(Rect2(first * TILE, y * TILE, (x - first) * TILE, TILE))
				first = -1
		if first == 0:
			if row < 0:
				row = y
			continue
		if row >= 0:
			runs.append(Rect2(0, row * TILE, SIZE * TILE, (y - row) * TILE))
			row = -1
		if first > 0:
			runs.append(Rect2(first * TILE, y * TILE, (SIZE - first) * TILE, TILE))
	if row >= 0:
		runs.append(Rect2(0, row * TILE, SIZE * TILE, (SIZE - row) * TILE))
	data._ground_runs = runs
	return runs

# 按类型保留世界格坐标供动物寻找食物、巢穴。每格一个字节记录树根或石块碰撞半径。
static func props(data: Dictionary) -> Dictionary:
	var table: Dictionary = data.props
	if data.has("_prop_index") and data._prop_index.count == table.size():
		return data._prop_index
	var origin := Vector2i(data.cx, data.cy) * SIZE
	var cells := {}
	var radii := PackedByteArray()
	radii.resize(SIZE * SIZE)
	radii.fill(0)
	for key: String in table:
		var kind := String(table[key].get("type", ""))
		var local := Vector2i(int(key.get_slice(",", 0)), int(key.get_slice(",", 1)))
		if not cells.has(kind):
			cells[kind] = []
		cells[kind].append(origin + local)
		radii[local.y * SIZE + local.x] = radius(kind)
	var result := {"count":table.size(), "cells":cells, "radii":radii}
	data._prop_index = result
	return result

# 低两位为水域，第三位表示普通水面，第四位表示需要跨块判定桥台。
# 不含水体的区块保留空表，拼接相邻河岸时可以直接跳过。
static func channels(data: Dictionary) -> PackedByteArray:
	if data.has("_channels"):
		return data._channels
	var result := PackedByteArray()
	var tiles: PackedStringArray = data.tiles
	for i in tiles.size():
		var tile := tiles[i]
		if tile not in CHANNEL_TILES:
			continue
		var ocean: bool = data.biomes[i] == "ocean"
		if tile == "pier" and not ocean:
			continue
		if result.is_empty():
			result.resize(tiles.size())
			result.fill(0)
		var value := SEA if ocean else RIVER
		if tile == "water":
			value |= OPEN_WATER
		elif tile == "bridge":
			value |= SPAN
		result[i] = value
	data._channels = result
	return result

static func _shore(data: Dictionary, index: int) -> bool:
	var col := index % SIZE
	for offset in [-SIZE, -1, 1, SIZE]:
		if (offset == -1 and col == 0) or (offset == 1 and col == SIZE - 1):
			continue
		var other := index + int(offset)
		if other >= 0 and other < SIZE * SIZE and data.tiles[other] in ["water","waterfall"] and data.biomes[other] != "ocean":
			return true
	return false

# 栖地按每一个格子的地貌划分，混合区块可以同时有林地、草原和淡水岸。
static func habitats(data: Dictionary) -> Dictionary:
	if data.has("_habitats"):
		return data._habitats
	var coord := Vector2i(data.cx, data.cy)
	var wet := not channels(data).is_empty()
	var sites := {"waterside":[], "beach":[], "deep_forest":[], "grassland":[], "rocky_mine":[]}
	for i in SIZE * SIZE:
		var zone: String = data.biomes[i]
		if zone in ["ocean","home_meadow"] or not sites.has(zone):
			continue
		var terrain: String = data.tiles[i]
		if terrain in ["bridge","pier","water","waterfall","cliff","mountain","wood_floor"]:
			continue
		var rel := Vector2i(i % SIZE, floori(float(i) / SIZE))
		var key := "%d,%d" % [rel.x, rel.y]
		if data.structures.has(key) or data.crops.has(key):
			continue
		var tile := coord * SIZE + rel
		if terrain == "sand":
			sites.beach.append(tile)
		else:
			sites[zone].append(tile)
			if wet and _shore(data, i):
				sites.waterside.append(tile)
	data._habitats = sites
	return sites
