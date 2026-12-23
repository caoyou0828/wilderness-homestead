class_name WorldGenerator
extends RefCounted
## 可扩展分块随机世界生成器
## 第三版为裂雾海岛，前两版保留旧尺寸、生成顺序和家园坐标。

const Island := preload("res://scripts/island_landscape.gd")
const Shore := preload("res://scripts/shore_rules.gd")
const Trees := preload("res://scripts/tree_rules.gd")
const TILE_SIZE := 32
const CHUNK_SIZE := 16
const LEGACY_SIZE := 192
const HOME_RADIUS := 22.0

var island: Island
var size: int
var chunk_count: int
var home: Vector2i
var shop_anchor: Vector2i
var spawn_tile: Vector2i
var seed_value: int
var _elev_noise: FastNoiseLite
var _moist_noise: FastNoiseLite
var _coast_noise: FastNoiseLite
var _angle_offset: float

## 地貌先按世界坐标一次性生成，跨区块河流不会因为加载顺序而断裂。
## 石壁、水道和桥面占格，乡间小径只影响外观，犁地、铺地板可覆盖。
const LANDSCAPE_VERSION := 4
const MIN_REGION := CHUNK_SIZE * CHUNK_SIZE
const ZONES := ["ocean", "home_meadow", "grassland", "deep_forest", "rocky_mine"]
const WEIGHTS := [Color(0,0,0,0), Color(1,0,0,0), Color(0,1,0,0), Color(0,0,1,0), Color(0,0,0,1)]
var zones := PackedByteArray()
var shores := PackedByteArray()
var boundary := PackedByteArray()
var ground_material: ShaderMaterial
var minimap: Texture2D
const BRIDGE_ROWS := [15, 40, 64, 94]
const HOME_GROVE := {
	Vector2i(-5, -3): "pine", Vector2i(-3, 2): "maple",
	Vector2i(4, 2): "apple", Vector2i(2, -4): "oak",
	Vector2i(-11, 0): "pine", Vector2i(-10, 6): "maple",
	Vector2i(9, 4): "pine", Vector2i(10, 3): "oak"
}
var landscape_version: int
var _landforms: Dictionary = {}
var _bridge_approach: Dictionary = {}
## 后台生成只读世界建立时的配置和地形，不访问场景树、自动加载节点或实时存档。
var _biomes: Dictionary
var _biome_list: Array
var _sand_depth := {}

func _build_landforms() -> void:
	var c := home
	var river_x := c.x - 9
	# 上游随种子摆动，临近桥面收束为两格宽。
	for y in range(c.y + 2, 5, -1):
		var span := clampf((c.y - 9.0 - y) / 20.0, 0.0, 1.0)
		var target := c.x - 9 + roundi(span * (8.0 * sin(y * 0.108 + _angle_offset) + 6.0 * _coast_noise.get_noise_2d(40, y)))
		var crossing := false
		var approach := false
		for row in BRIDGE_ROWS:
			crossing = crossing or y == row or y == row + 1
			approach = approach or absi(y - row) <= 2
		if not approach:
			river_x += clampi(target - river_x, -1, 1)
		if crossing:
			for dx in range(-1, 3):
				_landforms[Vector2i(river_x + dx, y)] = "bridge"
			for dx in [-3, -2, 3, 4]:
				_bridge_approach[Vector2i(river_x + dx, y)] = true
		else:
			var wide := not approach and y < c.y - 12 and _moist_noise.get_noise_2d(river_x, y) > 0.08
			for dx in range(3 if wide else 2):
				_landforms[Vector2i(river_x + dx, y)] = "water"
		if y in [27, 56, c.y + 1]:
			for dx in range(-3, 5):
				_landforms[Vector2i(river_x + dx, y)] = "waterfall" if dx in [0, 1] else "cliff"
			for dx in [0, 1]:
				_landforms[Vector2i(river_x + dx, y + 1)] = "water"
	# 采石区的短崖有两端可绕行，避开水系、桥头和出生地。
	for y in range(12, size - 9, 13):
		for x in range(12, size - 10, 17):
			var p := Vector2i(x, y + posmod(hash(Vector3i(seed_value, x, y)), 6))
			if get_biome_at_tile(p.x, p.y) != "rocky_mine" or absi(p.x - c.x) < 24:
				continue
			var length := 3 + posmod(hash(p), 5)
			for dx in range(length):
				_landforms[p + Vector2i(dx - 2, 0)] = "cliff"

func tree_species(tile: Vector2i, biome: String, tree: Dictionary = {}) -> String:
	if tree.has("species") and ItemDB.trees.has(tree.species):
		return tree.species
	# 老存档的树只有苹果树会记录采收日期。
	if tree.get("type") == "tree" and tree.has("picked_day"):
		return "apple"
	return _seed_species(tile, biome)

func _seed_species(tile: Vector2i, biome: String) -> String:
	var off := tile - home
	if HOME_GROVE.has(off):
		return HOME_GROVE[off]
	return Trees.wild_species(tile,biome,seed_value)

func grove_name(tile: Vector2i, biome: String) -> String:
	if HOME_GROVE.has(tile - home):
		return "家园小林"
	return Trees.grove(tile,biome,seed_value)[0]

func _dress_valley(chunk: Dictionary) -> void:
	var origin := Vector2i(chunk.cx, chunk.cy) * CHUNK_SIZE
	var c := home
	var props: Dictionary = chunk.props
	for i in range(CHUNK_SIZE * CHUNK_SIZE):
		var local := Vector2i(i % CHUNK_SIZE, i / CHUNK_SIZE)
		var p := origin + local
		var offset := p - c
		var id := "%d,%d" % [local.x, local.y]
		if island != null:
			if p.y >= Island.DOCK.y - 2 and p.y <= Island.DOCK.y + 1 and p.x in [Island.DOCK.x - 1, Island.DOCK.x]:
				chunk.tiles[i] = "pier"
				props.erase(id)
				continue
			if chunk.biomes[i] == "ocean":
				continue
			if offset in [Vector2i(-3,6), Vector2i(3,5)]:
				props[id] = make_prop_dict("twig_pile")
				continue
			if offset in [Vector2i(-2,5), Vector2i(2,7)]:
				props[id] = make_prop_dict("pebble_pile")
				continue
			if chunk.tiles[i] == "sand" and not _landforms.has(p) and not _bridge_approach.has(p) and not HOME_GROVE.has(offset):
				if p.distance_to(spawn_tile)>20 and posmod(hash(Vector3i(p.x,p.y,seed_value)),115)==0:
					props[id] = make_prop_dict("rock")
				else:
					var roll := posmod(hash(Vector3i(p.x,p.y,seed_value ^ 0x6715)),1000)
					var kind := Shore.resource(p-spawn_tile,_sand_depth[p.y * size + p.x],roll)
					if not kind.is_empty():
						props[id] = make_prop_dict(kind)
				continue
		if _landforms.has(p):
			chunk.tiles[i] = _landforms[p]
			props.erase(id)
			continue
		if _bridge_approach.has(p):
			props.erase(id)
			continue
		if chunk.tiles[i] == "water" or chunk.tiles[i] == "wood_floor":
			continue
		if HOME_GROVE.has(offset):
			props[id] = make_prop_dict("tree")
		elif offset == Vector2i(-5, 5):
			props[id] = make_prop_dict("stump")
		elif offset in [Vector2i(-4, -3), Vector2i(5, 3)]:
			props[id] = make_prop_dict("mushroom_patch")
		elif offset in [Vector2i(-4, 0), Vector2i(4, 0), Vector2i(0, 4), Vector2i(0, -4)]:
			continue # 保留四份开局材料
		elif offset.x >= -6 and offset.x <= 5 and offset.y in [-2, -1, 0]:
			props.erase(id)
		elif absi(offset.x) <= 10 and absi(offset.y) <= 5 and props.has(id) and props[id].type == "tree":
			# 开局视野保留树间空地，减少树冠相互遮挡。
			props[id] = make_prop_dict("wild_flower" if i % 2 == 0 else "grass_tuft")
		elif props.has(id) and props[id].type in ["dead_tree", "tree"] and posmod(hash(Vector3i(p.x, p.y, seed_value ^ 61)), 15) == 0:
			props[id] = make_prop_dict("stump")


func _init(p_seed: int, version: int = LANDSCAPE_VERSION) -> void:
	_biomes = ItemDB.biomes.duplicate(true)
	_biome_list = ItemDB.biome_list.duplicate(true)
	landscape_version = version
	seed_value = p_seed
	_elev_noise = FastNoiseLite.new()
	_elev_noise.seed = p_seed
	_elev_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_elev_noise.frequency = 0.022

	_moist_noise = FastNoiseLite.new()
	_moist_noise.seed = p_seed ^ 0x5A5A5A
	_moist_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_moist_noise.frequency = 0.024

	_coast_noise = FastNoiseLite.new()
	_coast_noise.seed = p_seed ^ 0x1F2E3D
	_coast_noise.frequency = 0.05

	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	_angle_offset = rng.randf_range(0.0, TAU)
	size = Island.SIZE if version >= 3 else LEGACY_SIZE
	chunk_count = size / CHUNK_SIZE
	home = Island.HOME if version >= 3 else Vector2i.ONE * (LEGACY_SIZE / 2)
	shop_anchor = Island.SHOP if version >= 3 else home + Vector2i(6, -4)
	spawn_tile = Island.SPAWN if version >= 3 else home
	if version >= 3:
		island = Island.new(_coast_noise, _angle_offset, _landforms, _bridge_approach, CHUNK_SIZE)
		if version >= 4:
			_elev_noise.frequency = 0.016
			_moist_noise.frequency = 0.017
			_elev_noise.fractal_octaves = 2
			_moist_noise.fractal_octaves = 2
		_build_regions()
	elif version == 2:
		_build_landforms()

func _build_regions() -> void:
	zones.resize(size * size)
	shores.resize(size * size)
	boundary.resize(size * size)
	for y in size:
		for x in size:
			var i := y*size+x
			var d := island.inland(Vector2(x+0.5,y+0.5))
			if d < 0:
				continue
			zones[i] = ZONES.find(_biome(x,y,d))
			if d < island.beach_width_at(Vector2(x+0.5,y+0.5)) + _moist_noise.get_noise_2d(x*3,y*3)*1.5:
				shores[i] = 1
				_sand_depth[i] = d
	if landscape_version >= 4:
		_merge_regions()
	var mask := Image.create(size,size,false,Image.FORMAT_RGBA8)
	var chart := Image.create(size,size,false,Image.FORMAT_RGB8)
	var colors := [Color("#235a94")]
	for name in ZONES.slice(1):
		colors.append(Color(ItemDB.get_biome(name).map_color))
	for i in zones.size():
		var zone := zones[i]
		chart.set_pixel(i%size,i/size,Color("#f4d493") if shores[i] else colors[zone])
		if zone == 0 or shores[i]:
			continue
		mask.set_pixel(i%size,i/size,WEIGHTS[zone])
		# 林缘和矿区边缘减少大树与巨石，逐渐过渡到低矮植被。
		if zone in [3,4]:
			for step in [1,-1,size,-size]:
				if zones[i+step] != zone or zones[i+step*2] != zone or shores[i+step]:
					boundary[i] = 1
					break
	for p in _landforms:
		if zones[p.y*size+p.x] == 0:
			continue
		match _landforms[p]:
			"water", "waterfall": chart.set_pixelv(p,colors[0])
			"mountain": chart.set_pixelv(p,Color("#b0a4be"))
			"bridge": chart.set_pixelv(p,Color("#ffd680"))
	chart.resize(size/2,size/2,Image.INTERPOLATE_BILINEAR)
	minimap = ImageTexture.create_from_image(chart)
	ground_material = ShaderMaterial.new()
	ground_material.shader = preload("res://scenes/world/biome_ground.gdshader")
	ground_material.set_shader_parameter("zones", ImageTexture.create_from_image(mask))
	ground_material.set_shader_parameter("sheet", ArtDB.ground_sheet())
	ground_material.set_shader_parameter("world_size",float(size))

# 整岛四邻域搜索，跨区块计算面积。先标出足够大的区域，再从它们的
# 边界同时向外生长，碎片归最近的大区。海洋和家园安全区不参与扩张。
func _merge_regions() -> void:
	var kept := PackedByteArray()
	kept.resize(zones.size())
	# 只计算露出的自然地面，隔着湖面、沙滩、山脊相望的林地各自计数。
	var hidden := shores.duplicate()
	for p in _landforms:
		hidden[p.y*size+p.x] = 1
	var seen := hidden.duplicate()
	var steps := PackedInt32Array([1,-1,size,-size])
	var cells := PackedInt32Array()
	for start in zones.size():
		if seen[start] or zones[start] < 2:
			continue
		var zone := zones[start]
		cells.clear()
		cells.append(start)
		seen[start] = 1
		var head := 0
		while head < cells.size():
			var i := cells[head]
			head += 1
			for step in steps:
				var j := i+step
				if not seen[j] and zones[j] == zone:
					cells.append(j)
					seen[j] = 1
		if cells.size() >= MIN_REGION:
			for i in cells:
				kept[i] = 1
	_expand_regions(kept,hidden,steps)
	# 再填充水下、山下的生态信息，供区块生物和地图查询。
	hidden.fill(0)
	_expand_regions(kept,hidden,steps)
	# 岬角可能被家园安全区与海面完全封住。并入家园，其余离岸碎礁归海。
	for i in zones.size():
		if zones[i] >= 2 and not kept[i]:
			if Vector2i(i%size,i/size).distance_to(home) <= HOME_RADIUS+12:
				zones[i] = 1
			else:
				zones[i] = 0
				shores[i] = 0

func _expand_regions(kept: PackedByteArray, hidden: PackedByteArray, steps: PackedInt32Array) -> void:
	var cells := PackedInt32Array()
	for i in zones.size():
		if not kept[i]:
			continue
		for step in steps:
			if not kept[i+step] and not hidden[i+step] and zones[i+step] >= 2:
				cells.append(i)
				break
	var head := 0
	while head < cells.size():
		var i := cells[head]
		head += 1
		for step in steps:
			var j := i+step
			if not kept[j] and not hidden[j] and zones[j] >= 2:
				kept[j] = 1
				zones[j] = zones[i]
				cells.append(j)

func in_fog(world_pos: Vector2) -> bool:
	return island != null and island.in_fog(world_pos / TILE_SIZE)

func get_biome_at_tile(tx: int, ty: int) -> String:
	if not zones.is_empty():
		if tx < 0 or ty < 0 or tx >= size or ty >= size:
			return "ocean"
		return ZONES[zones[ty*size+tx]]
	return _biome(tx,ty,0.0)

func _biome(tx: int, ty: int, inland: float) -> String:
	if inland < 0.0 or (island == null and _is_ocean_border(tx, ty)):
		return "ocean"
	var center := Vector2(home)
	var pos := Vector2(tx, ty)
	var dist := pos.distance_to(center)
	if dist <= HOME_RADIUS:
		return "home_meadow"

	if island != null:
		center = Island.CENTER
	var angle := atan2(pos.y - center.y, pos.x - center.x) + _angle_offset
	var elev := _elev_noise.get_noise_2d(tx, ty) * 0.72 + cos(angle) * 0.34
	var moist := _moist_noise.get_noise_2d(tx, ty) * 0.72 + sin(angle) * 0.36

	for b in _biome_list:
		var bid := String(b["id"])
		if bid == "home_meadow":
			continue
		var er: Array = b.get("elevation_range", [-1.0, 1.0])
		var mr: Array = b.get("moisture_range", [-1.0, 1.0])
		if elev >= float(er[0]) and elev <= float(er[1]) and moist >= float(mr[0]) and moist <= float(mr[1]):
			return bid

	if elev > 0.30:
		return "rocky_mine"
	elif moist > 0.08:
		return "deep_forest"
	return "grassland"

func _is_ocean_border(tx: int, ty: int) -> bool:
	if tx < 4 or ty < 4 or tx >= size - 4 or ty >= size - 4:
		return true
	var edge_dist := mini(mini(tx, size - 1 - tx), mini(ty, size - 1 - ty))
	if edge_dist < 8:
		var n := _coast_noise.get_noise_2d(tx, ty)
		return float(edge_dist) + n * 2.2 < 6.0
	return false

func _is_home_pond(tx: int, ty: int) -> bool:
	var c := home
	var pond_center := Vector2(c.x - 8, c.y + 4)
	var dx := (float(tx) - pond_center.x) / 3.2
	var dy := (float(ty) - pond_center.y) / 2.4
	return (dx * dx + dy * dy) <= 1.0

# 开地图时只读预生成的水系、海岸和岩壁。未加载区块的地物和生物留到踏入时生成。
func map_surface(at: Vector2i) -> String:
	if _landforms.has(at):
		return _landforms[at]
	if _is_home_pond(at.x,at.y):
		return "water"
	if Rect2i(shop_anchor-Vector2i.ONE,Vector2i(4,4)).has_point(at):
		return "wood_floor"
	if island!=null and shores[at.y*size+at.x]:
		return "sand"
	return ""

func generate_chunk(cx: int, cy: int) -> Dictionary:
	var tiles := PackedStringArray()
	tiles.resize(CHUNK_SIZE * CHUNK_SIZE)
	var biomes_grid := PackedStringArray()
	biomes_grid.resize(CHUNK_SIZE * CHUNK_SIZE)
	var props := {}
	var structures := {}
	var crops := {}

	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(seed_value, cx, cy))
	var center := home

	for ly in range(CHUNK_SIZE):
		for lx in range(CHUNK_SIZE):
			var tx := cx * CHUNK_SIZE + lx
			var ty := cy * CHUNK_SIZE + ly
			var idx := ly * CHUNK_SIZE + lx
			var biome_id := get_biome_at_tile(tx,ty)
			biomes_grid[idx] = biome_id

			if biome_id == "ocean" or _is_home_pond(tx, ty):
				tiles[idx] = "water"
				continue

			if tx >= shop_anchor.x - 1 and tx <= shop_anchor.x + 2 and ty >= shop_anchor.y - 1 and ty <= shop_anchor.y + 2:
				tiles[idx] = "wood_floor"
			elif island != null and shores[ty*size+tx]:
				tiles[idx] = "sand"
				continue
			else:
				var bdef: Dictionary = _biomes.get(biome_id, {})
				tiles[idx] = String(bdef.get("ground_tile", "grass"))

			if tx == shop_anchor.x and ty == shop_anchor.y:
				structures["%d,%d" % [lx, ly]] = {
					"id": "shop_stall",
					"indestructible": true
				}
				continue

			if tx >= shop_anchor.x - 1 and tx <= shop_anchor.x + 2 and ty >= shop_anchor.y - 1 and ty <= shop_anchor.y + 2:
				continue
			var dist_center := Vector2(tx, ty).distance_to(Vector2(center))
			if dist_center < 3.5:
				continue

			if int(tx - center.x) in [-4, 4] and int(ty - center.y) == 0:
				props["%d,%d" % [lx, ly]] = make_prop_dict("twig_pile")
				continue
			if int(ty - center.y) in [-4, 4] and int(tx - center.x) == 0:
				props["%d,%d" % [lx, ly]] = make_prop_dict("pebble_pile")
				continue

			var bdef2: Dictionary = _biomes.get(biome_id, {})
			var weights: Dictionary = bdef2.get("prop_weights", {})
			var roll := rng.randf()
			var acc := 0.0
			for prop_type in weights:
				acc += float(weights[prop_type])
				if roll < acc:
					var kind := String(prop_type)
					if landscape_version >= 4 and boundary[ty*size+tx] and hash(Vector3i(tx,ty,seed_value))%3 != 0:
						if kind == "tree":
							kind = "grass_tuft"
						elif kind == "rock":
							kind = "pebble_pile"
					props["%d,%d" % [lx, ly]] = make_prop_dict(kind)
					break

	# 外围生态随机生成古老遗迹与野外宝箱奇遇（约 16% 外围陆地区块生成 1 处）
	var chunk_center_tile := Vector2(cx * CHUNK_SIZE + 8, cy * CHUNK_SIZE + 8)
	var c_biome := biomes_grid[8 * CHUNK_SIZE + 8]
	var reserved := false
	if landscape_version >= 2:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var t := Vector2i(chunk_center_tile) + Vector2i(dx, dy)
				if island != null and tiles[(8+dy)*CHUNK_SIZE+8+dx] in ["sand","water"]:
					reserved = true
				reserved = reserved or _landforms.has(t) or _bridge_approach.has(t)
	if not reserved and c_biome != "ocean" and c_biome != "home_meadow" and chunk_center_tile.distance_to(Vector2(center)) > 28.0:
		if rng.randf() < 0.16 and tiles[8 * CHUNK_SIZE + 8] != "water":
			for ry in range(7, 10):
				for rx in range(7, 10):
					var ridx := ry * CHUNK_SIZE + rx
					if tiles[ridx] != "water":
						props.erase("%d,%d" % [rx, ry])
						if (rx + ry) % 2 == 0:
							tiles[ridx] = "wood_floor"
			structures["8,8"] = {
				"id": "ruin_chest",
				"opened": false,
				"indestructible": true
			}
			if tiles[7 * CHUNK_SIZE + 7] != "water":
				props["7,7"] = make_prop_dict("ruin_pillar")
			if tiles[7 * CHUNK_SIZE + 9] != "water":
				props["9,7"] = make_prop_dict("ruin_pillar")

	# 密林野生蜂巢 & 草原野兔洞（确定性生成，避开水体、沙滩、遗迹与家园安全区）
	if chunk_center_tile.distance_to(Vector2(center)) > 24.0:
		if c_biome == "deep_forest" and rng.randf() < 0.50:
			for _hattempt in range(18):
				var hlx := rng.randi_range(2, CHUNK_SIZE - 3)
				var hly := rng.randi_range(2, CHUNK_SIZE - 3)
				var hidx := hly * CHUNK_SIZE + hlx
				var ht := Vector2i(cx * CHUNK_SIZE + hlx, cy * CHUNK_SIZE + hly)
				var hkey := "%d,%d" % [hlx, hly]
				if biomes_grid[hidx] != "deep_forest" or tiles[hidx] in ["water", "sand", "wood_floor", "bridge", "pier", "cliff", "mountain"]:
					continue
				if _landforms.has(ht) or _bridge_approach.has(ht) or structures.has(hkey):
					continue
				if hlx >= 6 and hlx <= 10 and hly >= 6 and hly <= 10 and structures.has("8,8"):
					continue
				props[hkey] = make_prop_dict("wild_hive")
				break
		elif c_biome == "grassland" and rng.randf() < 0.65:
			var want_burrows := 2 if rng.randf() < 0.28 else 1
			var placed_burrows: Array[Vector2i] = []
			for _battempt in range(28):
				if placed_burrows.size() >= want_burrows:
					break
				var blx := rng.randi_range(2, CHUNK_SIZE - 3)
				var bly := rng.randi_range(2, CHUNK_SIZE - 3)
				var bidx := bly * CHUNK_SIZE + blx
				var bt := Vector2i(cx * CHUNK_SIZE + blx, cy * CHUNK_SIZE + bly)
				var bkey := "%d,%d" % [blx, bly]
				if biomes_grid[bidx] != "grassland" or tiles[bidx] in ["water", "sand", "wood_floor", "bridge", "pier", "cliff", "mountain"]:
					continue
				if _landforms.has(bt) or _bridge_approach.has(bt) or structures.has(bkey):
					continue
				if blx >= 6 and blx <= 10 and bly >= 6 and bly <= 10 and structures.has("8,8"):
					continue
				var too_close := false
				for prev_b: Vector2i in placed_burrows:
					if prev_b.distance_to(Vector2i(blx, bly)) < 6.0:
						too_close = true
						break
				if too_close:
					continue
				props[bkey] = make_prop_dict("rabbit_burrow")
				placed_burrows.append(Vector2i(blx, bly))

	var chunk := {
		"cx": cx,
		"cy": cy,
		"tiles": tiles,
		"biomes": biomes_grid,
		"props": props,
		"structures": structures,
		"crops": crops,
		"fertility": {},
		"dirty": false
	}

	if landscape_version >= 2:
		_dress_valley(chunk)
	for key: String in props:
		if props[key].type == "tree":
			var cell := Vector2i(int(key.get_slice(",",0)),int(key.get_slice(",",1)))
			var tile := Vector2i(cx,cy) * CHUNK_SIZE + cell
			props[key].species = _seed_species(tile,biomes_grid[cell.y*CHUNK_SIZE+cell.x])
	return chunk

static func make_prop_dict(prop_type: String) -> Dictionary:
	match prop_type:
		"coconut_palm":
			return {"type":prop_type,"hp":80,"max_hp":80}
		"tree":
			return {"type": "tree", "hp": 100, "max_hp": 100}
		"stump":
			return {"type": "stump", "hp": 35, "max_hp": 35}
		"dead_tree":
			return {"type": "dead_tree", "hp": 50, "max_hp": 50}
		"tree_sapling":
			return {"type": "tree_sapling", "hp": 25, "max_hp": 25, "grow_days": 0}
		"rock":
			return {"type": "rock", "hp": 100, "max_hp": 100, "min_tier": 1}
		"copper_vein":
			return {"type": "copper_vein", "hp": 95, "max_hp": 95, "min_tier": 1}
		"iron_vein":
			return {"type": "iron_vein", "hp": 145, "max_hp": 145, "min_tier": 1}
		"gold_vein":
			return {"type": "gold_vein", "hp": 200, "max_hp": 200, "min_tier": 2}
		"diamond_vein":
			return {"type": "diamond_vein", "hp": 260, "max_hp": 260, "min_tier": 3}
		"ruin_pillar":
			return {"type": "ruin_pillar", "hp": 120, "max_hp": 120, "min_tier": 1}
		"berry_bush":
			return {"type": "berry_bush", "hp": 40, "max_hp": 40, "has_fruit": true, "regrow": 0}
		"wild_hive":
			return {"type": "wild_hive", "hp": 60, "max_hp": 60, "bee_cap": 8}
		"rabbit_burrow":
			return {"type": "rabbit_burrow", "hp": 1, "max_hp": 1}
		_:
			return {"type": prop_type, "hp": 1, "max_hp": 1}
