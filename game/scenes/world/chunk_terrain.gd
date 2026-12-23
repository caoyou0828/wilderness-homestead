class_name ChunkTerrain
extends Node2D
## 底图仅在区块载入、耕地变化和换季时重画。流水和水生植物由环境层采样。

const TILE_SIZE := WorldGenerator.TILE_SIZE
const CHUNK_SIZE := WorldGenerator.CHUNK_SIZE
const RiverChannel := preload("res://scenes/world/river_channel.gd")
const MARGIN := RiverChannel.MARGIN
const DIRS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const TURF := ["grass", "savanna_grass", "forest_floor"]
const Features := preload("res://scripts/chunk_features.gd")
const RANK := Features.RANK
const STREAM := ["water", "bridge", "waterfall"]
var chunk_coord: Vector2i
var chunk_data: Dictionary
var waters: Array[Dictionary] = []
var shoals: Array[Vector2] = []
var puddles: Array[Vector2] = []
var gull_perches: Array[Vector2] = []
var _border := {}
var _variants := PackedInt64Array()
var ground: Node2D
var river := Node2D.new()
var channel: ImageTexture
var water_area: Rect2i
var has_surf := false

func _channel_mask() -> Image:
	var data = GameManager.world_node.rivers.section(chunk_coord)
	water_area = data.area
	return data.mask

# 绘图在区块接入之后的 CanvasItem 回调才发生，和准备节点的脚本时间分开计。
func _end_draw(start_us: int) -> void:
	if start_us > 0 and GameManager.world_node != null:
		GameManager.world_node.chunk_stream.terrain_us += Time.get_ticks_usec() - start_us

func _draw_river() -> void:
	var start_us := Time.get_ticks_usec() if DevMode.enabled else 0
	_paint_river()
	_end_draw(start_us)

func _paint_river() -> void:
	var data = GameManager.world_node.rivers.section(chunk_coord)
	water_area = data.area
	if not water_area.has_area():
		channel = null
		return
	var mat := river.material as ShaderMaterial
	var texture: ImageTexture = data.channel_texture()
	if channel != texture:
		channel = texture
		mat.set_shader_parameter("channel",channel)
	mat.set_shader_parameter("first_tile",Vector2(chunk_coord * CHUNK_SIZE - Vector2i.ONE * MARGIN))
	mat.set_shader_parameter("winter",TimeManager.get_season()=="winter")
	mat.set_shader_parameter("pool_center",GameManager.world_node.rivers.pool_center())
	mat.set_shader_parameter("tide",WorldGenerator.Shore.tide_height())
	for y in range(water_area.position.y,water_area.end.y):
		for x in range(water_area.position.x,water_area.end.x):
			var local := Vector2i(x,y)
			var tile := _tile(local)
			if tile not in RiverChannel.SURFACE_TILES:
				continue
			var variant := _variants[y * CHUNK_SIZE + x]
			river.draw_texture(ArtDB.valley["stream_%d" % (variant%8)],Vector2(local*TILE_SIZE))


func _draw_ground() -> void:
	var start_us := Time.get_ticks_usec() if DevMode.enabled else 0
	_paint_ground()
	_end_draw(start_us)

func _paint_ground() -> void:
	var mat := ground.material as ShaderMaterial
	var season := TimeManager.get_season()
	var tiles: PackedStringArray = chunk_data.tiles
	if mat != null:
		mat.set_shader_parameter("season",TimeManager.SEASONS.find(season))
		for area in Features.ground_runs(chunk_data):
			ground.draw_rect(area, Color.WHITE)
		return
	# 旧地图无生态区混合材质，仍需在弧形河岸下逐格铺好地表。
	for i in tiles.size():
		var tile := tiles[i]
		if tile not in RANK and tile not in ["sand","water"]:
			continue
		var pos := Vector2i(i%CHUNK_SIZE,i/CHUNK_SIZE)*TILE_SIZE
		var variant := _variants[i]
		var base := "grass" if tile=="water" else tile
		var tex: Texture2D
		match base:
			"rock_ground": tex = ArtDB.valley["shale_%d" % (variant%6)]
			"sand": tex = ArtDB.coast["sand_%d" % (variant%12)]
			_: tex = ArtDB.get_tile_texture(_surface(base,season),variant)
		ground.draw_texture(tex,Vector2(pos),_tint(base,season))

func setup(coord: Vector2i, data: Dictionary) -> void:
	chunk_coord = coord
	chunk_data = data
	_variants = Features.variants(data, GameManager.world_seed)
	position = Vector2(coord * CHUNK_SIZE * TILE_SIZE)
	ground = Node2D.new()
	ground.material = GameManager.world_node.generator.ground_material
	ground.show_behind_parent = true
	ground.draw.connect(_draw_ground)
	add_child(ground)
	river.material = ShaderMaterial.new()
	river.material.shader = preload("res://scenes/world/river_bank.gdshader")
	river.show_behind_parent = true
	river.draw.connect(_draw_river)
	add_child(river)
	# 山峰单独叠在相邻区块的地表上方，避免分块边缘截断山脊。
	for i in data.tiles.size():
		if data.tiles[i] != "mountain":
			continue
		var local := Vector2i(i%CHUNK_SIZE, i/CHUNK_SIZE)
		var t := coord*CHUNK_SIZE + local
		if t.y%4 != 0 or (t.x + t.y/4*3)%5 != 0:
			continue
		var variant := _variants[i]
		var edge := _tile(local+Vector2i(2,0)) != "mountain" or _tile(local-Vector2i(2,0)) != "mountain"
		var peak := Sprite2D.new()
		peak.texture = ArtDB.coast["peak_%d" % (variant%6)]
		peak.position = Vector2(local*TILE_SIZE) + Vector2(12 + variant%10, 28)
		peak.centered = false
		peak.offset = Vector2(-120,-193)
		peak.scale = Vector2.ONE * (0.61 if edge else 0.90 + (variant%5)*0.06)
		peak.z_index = 1
		add_child(peak)
	queue_redraw()

func _tile(local: Vector2i) -> String:
	if local.x >= 0 and local.y >= 0 and local.x < CHUNK_SIZE and local.y < CHUNK_SIZE:
		return chunk_data.tiles[local.y * CHUNK_SIZE + local.x]
	# 进屋期间仍可能更新室外地表。不能通过室内查询接口取相邻区块。
	if not _border.has(local):
		var t := chunk_coord * CHUNK_SIZE + local
		_border[local] = GameManager.world_node.get_outdoor_tile_type(t.x, t.y)
	return _border[local]

func _surface(tile: String, season: String) -> String:
	if tile in TURF:
		if season == "winter":
			return "snow"
		if season == "autumn":
			return "fall"
	return tile

func _tint(tile: String, season: String) -> Color:
	if tile not in TURF:
		return Color.WHITE
	if season == "summer":
		return Color(0.91, 1.0, 0.9)
	if season in ["autumn", "winter"]:
		if tile == "forest_floor":
			return Color(0.87, 0.9, 0.96)
		if tile == "savanna_grass":
			return Color(1.04, 1.02, 0.9)
	return Color.WHITE

func _draw() -> void:
	if chunk_data.is_empty():
		return
	var start_us := Time.get_ticks_usec() if DevMode.enabled else 0
	ground.queue_redraw()
	river.queue_redraw()
	waters.clear()
	shoals.clear()
	has_surf = false
	puddles.clear()
	gull_perches.clear()
	_border.clear()
	var season := TimeManager.get_season()
	var center: Vector2i = GameManager.world_node.generator.home
	var raised: Array = []
	var tiles: PackedStringArray = chunk_data.tiles
	for idx in range(tiles.size()):
		var local := Vector2i(idx % CHUNK_SIZE, idx / CHUNK_SIZE)
		var t := chunk_coord * CHUNK_SIZE + local
		var pos := Vector2(local * TILE_SIZE)
		var tile := tiles[idx]
		var variant := _variants[idx]
		var tex: Texture2D
		match tile:
			"tilled_dry","tilled_wet":
				var fertility := int(chunk_data.fertility.get("%d,%d" % [local.x,local.y],SoilRules.DEFAULT))
				var key := "soil/%s_%d_%d" % [tile.get_slice("_",1),SoilRules.band(fertility),posmod(variant,5)]
				tex = ArtDB.kitchen[key]
			"waterfall": tex = ArtDB.valley["fall_0"]
			"pier": tex = ArtDB.coast["pier_%d" % (t.x%2)]
			"mountain": tex = ArtDB.coast["scree_%d" % (variant % 6)]
			"cliff": tex = ArtDB.valley["crag_%d" % (variant % 6)]
			"bridge": tex = ArtDB.valley["bridge_%d" % (variant % 4)]
			_:
				if tile not in RANK and tile not in ["sand","water"]:
					tex = ArtDB.get_tile_texture(tile,variant)
		if tex != null:
			draw_texture(tex, pos, _tint(tile, season))

		if tile == "bridge":
			if _tile(local + Vector2i.UP) != "bridge":
				raised.append(pos + Vector2(0, -12))
			if _tile(local + Vector2i.DOWN) != "bridge":
				raised.append(pos + Vector2(0, 14))
			continue
		if tile == "mountain":
			continue
		if tile == "sand":
			if ((posmod(variant, 137) == 0 and (chunk_coord.x + chunk_coord.y) % 2 == 0) or t==center+Vector2i(2,7)) and not chunk_data.props.has("%d,%d"%[local.x,local.y]) and gull_perches.size()<1:
				gull_perches.append(position+pos+Vector2(16,16))
			if ground.material != null:
				continue
			for side in 4:
				var next := _tile(local + DIRS[side])
				if next in TURF:
					draw_set_transform(pos+Vector2(16,16),side*PI*0.5)
					draw_texture(ArtDB.valley["edge_%s_%d" % [_surface(next,season),variant%3]],Vector2(-16,-16))
					draw_set_transform(Vector2.ZERO)
			continue
		if tile == "cliff":
			draw_texture(ArtDB.valley["ledge_" + season], pos)
			continue
		if tile in ["water", "waterfall"]:
			_water(local, pos, tile, variant, season)
			continue

		if tile in TURF:
			var relative := t - center
			var track: Texture2D = null
			if absi(relative.x) <= 17 and absi(relative.y) <= 7:
				track = ArtDB.valley.get("trail_%d_%d" % [relative.x, relative.y])
			if track != null:
				var road_color := Color(0.9, 0.88, 0.96, 0.53) if season == "winter" else Color.WHITE
				draw_texture(track, pos, road_color)
			elif variant % 9 < 2:
				var key := "patch_%s_%d" % [season, (variant / 9) % 4]
				if tile == "forest_floor" and season != "winter" and variant % 3 == 0:
					key = "fern_%d" % (variant % 4)
				draw_texture(ArtDB.valley[key], pos)
			if _tile(local+Vector2i.LEFT) == "bridge" or _tile(local+Vector2i.RIGHT) == "bridge":
				draw_texture(ArtDB.valley.bridge_entry, pos)
			if variant % 15 == 0 and not chunk_data.props.has("%d,%d" % [local.x, local.y]):
				puddles.append(position + pos + Vector2(16, 16))
		if ground.material == null or tile not in RANK:
			_edges(local, pos, tile, variant, season)
	for p in raised:
		draw_texture(ArtDB.valley.rail, p)
	_end_draw(start_us)

func _water(local: Vector2i, pos: Vector2, tile: String, variant: int, season: String) -> void:
	var banks := 0
	var inward := Vector2.ZERO
	var ocean: bool = chunk_data.biomes[local.y*CHUNK_SIZE+local.x] == "ocean"
	has_surf = has_surf or ocean
	for side in range(4):
		if _tile(local + DIRS[side]) not in STREAM:
			banks |= 1 << side
			inward -= Vector2(DIRS[side])
	var plant := ""
	if not ocean and tile == "water" and banks != 0 and _tile(local + Vector2i.UP) != "waterfall":
		if variant % 4 == 0:
			plant = "shore_rock"
		elif variant % 3 == 0:
			plant = "reeds"
		elif variant % 3 == 1 and season != "winter":
			plant = "lily"
	# 斜岸的水线向格子中心收拢，睡莲和芦苇根部也跟着往水里移。
	if tile == "water" and GameManager.world_node.fishery.school_site(chunk_coord*CHUNK_SIZE+local):
		shoals.append(position + pos + Vector2(16,16))
	waters.append({"pos": position + pos, "v": variant, "banks": banks, "inward":inward, "plant": plant, "fall": tile == "waterfall"})

func _edges(local: Vector2i, pos: Vector2, tile: String, variant: int, season: String) -> void:
	var rank: int = RANK.get(tile, -1)
	var plowed := tile.begins_with("tilled")
	for side in range(4):
		var next := _tile(local + DIRS[side])
		if next == tile:
			continue
		if tile in ["slate_path","pebble_path"] and (next in TURF or next=="sand"):
			# 只在小径外沿撒砂、压草，连续铺装的内部保持干净。
			draw_set_transform(pos+Vector2(16,16),side*PI*.5)
			draw_rect(Rect2(-16,-16,32,2),Color("#58343661"))
			var sand:=next=="sand"
			var root:=Color("#be8056") if sand else Color("#54713b")
			var tip:=Color("#ffd791") if sand else Color("#bdd863")
			if season=="winter" and not sand:
				root=Color("#869bb0")
				tip=Color("#d2f0ff")
			for j in 3:
				var u:=-14+(variant+side*17+j*9)%27
				draw_rect(Rect2(u,-17,5,2),root)
				draw_rect(Rect2(u+1,-17,2,2+(0 if sand else j)),tip)
				draw_rect(Rect2(u+3,-14+j,1,1),tip)
			draw_set_transform(Vector2.ZERO)
			continue
		var edge := ""
		if rank >= 0 and int(RANK.get(next, -1)) > rank:
			edge = _surface(next, season)
		elif plowed and not next.begins_with("tilled"):
			edge = tile
		elif tile != "wood_floor":
			continue
		draw_set_transform(pos + Vector2(16, 16), side * PI * 0.5)
		if edge.is_empty():
			draw_rect(Rect2(-16, -16, 32, 2), Color("#602f2777"))
		else:
			draw_texture(ArtDB.valley["edge_%s_%d" % [edge, (variant + side) % 3]], Vector2(-16,-16), _tint(next, season))
		draw_set_transform(Vector2.ZERO)
