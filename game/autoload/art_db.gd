extends Node
## 程序化像素美术库（支持四季树木/作物、遗迹宝箱、烹饪锅、弓箭、14件穿戴图标，以及四方向纸娃娃角色动态绘制）

var _tile_textures: Dictionary = {}
var _item_textures: Dictionary = {}
var _prop_textures: Dictionary = {}
var _crop_textures: Dictionary = {}
var _root_textures: Dictionary = {}
var _entity_textures: Dictionary = {}
var _light_texture: Texture2D = null
var _glow: Texture2D

var valley: Dictionary = {}
var coast: Dictionary = {}
var expedition: Dictionary = {}
var woodland: Dictionary = {}
var kitchen: Dictionary = {}
var homestead: Dictionary = {}
var animals := {}
var _overrides := {}

# 源码目录中可能只留下 .import 而没有对应的 .ctex。导出包仍走引擎的资源重映射。
func _sheet_ready(path: String) -> bool:
	if not ResourceLoader.exists(path):
		return false
	if FileAccess.file_exists(path) and FileAccess.file_exists(path + ".import"):
		var metadata := ConfigFile.new()
		if metadata.load(path + ".import") == OK:
			var remap := String(metadata.get_value("remap", "path", ""))
			if not remap.is_empty() and not FileAccess.file_exists(remap):
				return false
	return true

func _load_sheet(path: String) -> Texture2D:
	if _sheet_ready(path):
		var tex := load(path) as Texture2D
		if tex != null:
			return tex
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	return ImageTexture.create_from_image(img) if img != null else null

func _load_atlas(sheet: Texture2D, regions: Dictionary) -> Dictionary:
	var out := {}
	for key in regions:
		var texture := AtlasTexture.new()
		texture.atlas = sheet
		texture.region = regions[key]
		texture.filter_clip = true
		out[key] = texture
	return out

var _ground_sheet: Texture2D

# 将三张图集中的地表拷到等宽行，便于一次采样混合不同地貌。
func ground_sheet() -> Texture2D:
	if _ground_sheet != null or DisplayServer.get_name() == "headless":
		return _ground_sheet
	var pixels := Image.create(384,224,false,Image.FORMAT_RGBA8)
	var sources := {}
	var rows := ["grass","savanna_grass","forest_floor","shale","sand","fall","snow"]
	for y in rows.size():
		for x in 12:
			var tile: AtlasTexture
			match rows[y]:
				"shale": tile = valley["shale_%d" % (x%6)]
				"sand": tile = coast["sand_%d" % x]
				_: tile = get_tile_texture(rows[y],x)
			if not sources.has(tile.atlas):
				var source := tile.atlas.get_image()
				source.convert(Image.FORMAT_RGBA8)
				sources[tile.atlas] = source
			pixels.blit_rect(sources[tile.atlas],Rect2i(tile.region),Vector2i(x,y)*32)
	_ground_sheet = ImageTexture.create_from_image(pixels)
	return _ground_sheet

var farmer: RefCounted
var meadow_background: Texture2D

func _load_meadow() -> void:
	const ATLAS = preload("res://assets/meadow.png")
	const REGIONS = preload("res://assets/meadow.gd").REGIONS
	for key: String in REGIONS:
		var texture := AtlasTexture.new()
		texture.atlas = ATLAS
		texture.region = REGIONS[key]
		texture.filter_clip = true
		var id := key.get_file()
		match key.get_slice("/", 0):
			"menu": meadow_background = texture
			"tile": _tile_textures[id] = texture
			"prop": _prop_textures[id] = texture
			"item": _item_textures[id] = texture
			"crop": _crop_textures[id] = texture

func _ready() -> void:
	_generate_light_texture()
	_generate_tiles()
	_generate_props()
	_generate_entities()
	_generate_item_icons()
	_load_meadow()
	kitchen = _load_atlas(preload("res://assets/kitchen.png"),preload("res://assets/kitchen.gd").REGIONS)
	for key: String in kitchen:
		match key.get_slice("/",0):
			"prop": _prop_textures[key.get_file()] = kitchen[key]
			"item": _item_textures[key.get_file()] = kitchen[key]
	animals = _load_atlas(preload("res://assets/animals.png"),preload("res://assets/animals.gd").REGIONS)
	var fox_sheet := _load_sheet("res://assets/fox.png")
	if fox_sheet != null:
		animals.merge(_load_atlas(fox_sheet, preload("res://assets/fox.gd").REGIONS))
	var wildlife_sheet := _load_sheet("res://assets/wildlife.png")
	if wildlife_sheet != null:
		animals.merge(_load_atlas(wildlife_sheet, preload("res://assets/wildlife.gd").REGIONS))
	var turns := _load_sheet("res://assets/wildlife_turns.png")
	if turns != null:
		animals.merge(_load_atlas(turns, preload("res://assets/wildlife_turns.gd").REGIONS))
	# 出招动作也含分层路径，仅把道具和地物加入对应图标表。
	for key: String in animals:
		if key.begins_with("item/") or key.begins_with("prop/"):
			kitchen[key] = animals[key]
			if key.begins_with("prop/"):
				_prop_textures[key.get_file()] = animals[key]
			else:
				_item_textures[key.get_file()] = animals[key]
	var harvest := _load_atlas(preload("res://assets/harvest.png"), preload("res://assets/harvest.gd").REGIONS)
	for key: String in harvest:
		var id := key.get_file()
		match key.get_slice("/", 0):
			"item": _item_textures[id] = harvest[key]
			"crop": _crop_textures[id] = harvest[key]
			"root": _root_textures[id] = harvest[key]
	valley = _load_atlas(preload("res://assets/valley.png"), preload("res://assets/valley.gd").REGIONS)
	for key in ["dead_tree", "tree_sapling", "stump", "mushroom_patch", "campfire_out"]:
		_prop_textures[key] = valley[key]
	coast = _load_atlas(preload("res://assets/coast.png"),preload("res://assets/coast.gd").REGIONS)
	_prop_textures["shop_stall"] = coast.shop_stall
	_item_textures["apple"] = valley.item_apple
	expedition = _load_atlas(_load_sheet("res://assets/expedition.png"), preload("res://assets/expedition.gd").REGIONS)
	for key: String in expedition:
		match key.get_slice("/", 0):
			"prop": _prop_textures[key.get_file()] = expedition[key]
			"item": _item_textures[key.get_file()] = expedition[key]
	var sprites := _load_atlas(preload("res://assets/farmer.png"), preload("res://assets/farmer.gd").REGIONS)
	farmer = preload("res://scenes/entities/farmer_painter.gd").new(sprites)
	for key in ["fishing_rod","stream_fish"]:
		_item_textures[key] = sprites["icon_" + key]
	woodland = _load_atlas(_load_sheet("res://assets/woodland.png"),preload("res://assets/woodland.gd").REGIONS)
	for key: String in woodland:
		match key.get_slice("/",0):
			"prop": _prop_textures[key.get_file()] = woodland[key]
			"item": _item_textures[key.get_file()] = woodland[key]
	var h_sheet := _load_sheet("res://assets/homestead.png")
	if h_sheet != null:
		homestead = _load_atlas(h_sheet, preload("res://assets/homestead.gd").REGIONS)
		for key: String in homestead:
			match key.get_slice("/", 0):
				"prop":
					var pid := key.get_file()
					_prop_textures[pid] = homestead[key]
					if animals.has(key):
						animals[key] = homestead[key]
				"item":
					var iid := key.get_file()
					_item_textures[iid] = homestead[key]
					if animals.has(key):
						animals[key] = homestead[key]

	preload("res://assets/fauna_art.gd").install(self)
	preload("res://assets/decor_art.gd").install(self)
	preload("res://assets/prize_crop_art.gd").install(self)

func tree_texture(species: String, season: String) -> Texture2D:
	var key := species + "_" + season
	if species == "oak":
		return get_prop_texture("tree" if season == "spring" else "tree_" + season)
	if valley.has(key):
		return valley[key]
	return woodland["tree/" + key]

func tree_yield(species: String) -> Texture2D:
	return valley.apple_cluster if species == "apple" else woodland["yield/" + species]

func get_light_texture() -> Texture2D:
	if _light_texture == null:
		_generate_light_texture()
	return _light_texture

func get_tile_texture(tile_type: String, variant: int = 0) -> Texture2D:
	var count := 3
	if tile_type in ["grass", "savanna_grass", "forest_floor", "snow", "fall"]:
		count = 24
	elif tile_type == "water":
		count = 12
	var key := "%s_%d" % [tile_type, posmod(variant, count)]
	if _tile_textures.has(key):
		return _tile_textures[key]
	return _tile_textures.get("grass_0")

# 包括找不到替换图的情况也缓存，避免每棵树、每帧物品提示都重新查找文件。
func _override_texture(path: String) -> Texture2D:
	if not _overrides.has(path):
		_overrides[path] = _load_sheet(path) if ResourceLoader.exists(path) or FileAccess.file_exists(path) else null
	return _overrides[path]

func has_prop_override(id: String) -> bool:
	return _override_texture("res://assets/props/%s.png" % id) != null

func get_prop_texture(prop_id: String) -> Texture2D:
	var custom := _override_texture("res://assets/props/%s.png" % prop_id)
	if custom != null:
		return custom
	return _prop_textures.get(prop_id, _prop_textures.get("rock"))

func get_crop_texture(crop_id: String, stage_bucket: int) -> Texture2D:
	var key := "%s_%d" % [crop_id, clampi(stage_bucket, 0, CropRules.AFTER_PICK)]
	return _crop_textures.get(key, _crop_textures.get("radish_0"))

func get_root_texture(crop_id: String, bucket: int) -> Texture2D:
	return _root_textures.get("%s_%d" % [crop_id, bucket])

func get_entity_texture(entity_id: String) -> Texture2D:
	var custom := _override_texture("res://assets/entities/%s.png" % entity_id)
	if custom != null:
		return custom
	return _entity_textures.get(entity_id, _entity_textures.get("wild_rabbit"))

func get_item_icon(item_id: String) -> Texture2D:
	var custom := _override_texture("res://assets/items/%s.png" % item_id)
	if custom != null:
		return custom
	if not _item_textures.has(item_id):
		_item_textures[item_id] = _build_item_icon(item_id)
	return _item_textures[item_id]

func get_glow() -> Texture2D:
	return _glow

func _generate_light_texture() -> void:
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var glow := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center := Vector2(sz * 0.5, sz * 0.5)
	var max_r := sz * 0.5
	for y in range(sz):
		for x in range(sz):
			var d := center.distance_to(Vector2(x, y)) / max_r
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			img.set_pixel(x, y, Color(a, a * 0.97, a * 0.92, 1.0))
			glow.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	_glow = ImageTexture.create_from_image(glow)
	_light_texture = ImageTexture.create_from_image(img)

func _fill_rect(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	var max_x := mini(img.get_width(), x0 + w)
	var max_y := mini(img.get_height(), y0 + h)
	for y in range(maxi(0, y0), max_y):
		for x in range(maxi(0, x0), max_x):
			img.set_pixel(x, y, col)

func _draw_circle(img: Image, cx: float, cy: float, r: float, col: Color) -> void:
	var x0 := maxi(0, int(floor(cx - r)))
	var x1 := mini(img.get_width() - 1, int(ceil(cx + r)))
	var y0 := maxi(0, int(floor(cy - r)))
	var y1 := mini(img.get_height() - 1, int(ceil(cy + r)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if Vector2(x, y).distance_to(Vector2(cx, cy)) <= r:
				img.set_pixel(x, y, col)

func _generate_tiles() -> void:
	var defs := {
		"rock_ground": [Color("#727680"), Color("#7e838e"), Color("#636770")],
		"wood_floor": [Color("#b5804a"), Color("#9e6d3b"), Color("#c68f57")],
		"indoor_wall": [Color("#5d3a1a"), Color("#4a2e14"), Color("#754b23")],
		"indoor_mat": [Color("#c62828"), Color("#8e0000"), Color("#ffd54f")]
	}
	for tile_type in defs.keys():
		var pal: Array = defs[tile_type]
		for v in range(3):
			var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
			img.fill(pal[0])
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(tile_type) + v * 97
			if tile_type == "wood_floor":
				for plank_y in [0, 8, 16, 24]:
					_fill_rect(img, 0, plank_y + 7, 32, 1, pal[1])
					_fill_rect(img, 0, plank_y, 32, 1, pal[2])
				_fill_rect(img, 15, 0, 1, 8, pal[1])
				_fill_rect(img, 6, 8, 1, 8, pal[1])
				_fill_rect(img, 23, 16, 1, 8, pal[1])
				_fill_rect(img, 11, 24, 1, 8, pal[1])
			else:
				for i in range(22):
					var px := rng.randi_range(1, 30)
					var py := rng.randi_range(1, 30)
					var c: Color = pal[1] if i % 2 == 0 else pal[2]
					img.set_pixel(px, py, c)
					if i % 5 == 0 and py > 2:
						img.set_pixel(px, py - 1, pal[1])
			_tile_textures["%s_%d" % [tile_type, v]] = ImageTexture.create_from_image(img)

func _generate_props() -> void:
	var sapling := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	_fill_rect(sapling, 15, 18, 2, 10, Color("#6e4726"))
	_draw_circle(sapling, 16, 15, 6, Color("#49a34d"))
	_draw_circle(sapling, 14, 13, 3, Color("#6bc76e"))
	_prop_textures["tree_sapling"] = ImageTexture.create_from_image(sapling)

	var dead := Image.create(36, 48, false, Image.FORMAT_RGBA8)
	_fill_rect(dead, 16, 22, 5, 22, Color("#5c4332"))
	_fill_rect(dead, 10, 16, 7, 3, Color("#5c4332"))
	_fill_rect(dead, 20, 13, 8, 3, Color("#5c4332"))
	_fill_rect(dead, 8, 11, 3, 6, Color("#6e523e"))
	_prop_textures["dead_tree"] = ImageTexture.create_from_image(dead)

	var mush := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	_draw_circle(mush, 15, 17, 6, Color("#d84315"))
	_fill_rect(mush, 11, 19, 10, 5, Color(0, 0, 0, 0))
	_fill_rect(mush, 13, 19, 4, 6, Color("#f5ebd6"))
	mush.set_pixel(13, 15, Color("#fff8e1"))
	mush.set_pixel(17, 16, Color("#fff8e1"))
	_prop_textures["mushroom_patch"] = ImageTexture.create_from_image(mush)

	var wradish := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	_fill_rect(wradish, 13, 11, 2, 7, Color("#4caf50"))
	_fill_rect(wradish, 16, 10, 2, 8, Color("#66bb6a"))
	_draw_circle(wradish, 15, 21, 4, Color("#f5f5f5"))
	_fill_rect(wradish, 13, 18, 5, 2, Color("#ec407a"))
	_prop_textures["wild_radish"] = ImageTexture.create_from_image(wradish)

	# 野外遗迹石柱 & 遗迹宝箱 (32x32)
	var pillar := Image.create(32, 42, false, Image.FORMAT_RGBA8)
	_fill_rect(pillar, 9, 8, 14, 30, Color("#6e737b"))
	_fill_rect(pillar, 7, 34, 18, 5, Color("#585c63"))
	_fill_rect(pillar, 11, 10, 4, 24, Color("#89909a"))
	_fill_rect(pillar, 10, 18, 6, 4, Color("#4caf50")) # 青苔
	_prop_textures["ruin_pillar"] = ImageTexture.create_from_image(pillar)

	var rchest := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	_fill_rect(rchest, 3, 7, 26, 20, Color("#4a3b5c"))
	_fill_rect(rchest, 5, 9, 22, 16, Color("#67507d"))
	_fill_rect(rchest, 3, 14, 26, 3, Color("#ffd54f"))
	_fill_rect(rchest, 13, 12, 6, 6, Color("#ffecb3"))
	_prop_textures["ruin_chest"] = ImageTexture.create_from_image(rchest)

	# 野生蜂巢（林间枯枝托住的金色蜂脾巢，暗色洞口与滴落蜂蜜）
	var whive := Image.create(36, 40, false, Image.FORMAT_RGBA8)
	var bark_d := Color("#462c1c")
	var bark_m := Color("#6b442a")
	var bark_l := Color("#8a5d3b")
	var leaf_d := Color("#2f6f36")
	var leaf_l := Color("#539e4c")
	var wax_o := Color("#6e3e12")
	var wax_d := Color("#b86b18")
	var wax_m := Color("#e5a224")
	var wax_l := Color("#f9d24f")
	var wax_h := Color("#fff1a6")
	var hole := Color("#2a160c")
	_fill_rect(whive, 15, 31, 6, 8, bark_d)
	_fill_rect(whive, 16, 30, 4, 8, bark_m)
	_fill_rect(whive, 17, 30, 2, 6, bark_l)
	_fill_rect(whive, 8, 28, 20, 4, bark_d)
	_fill_rect(whive, 9, 29, 18, 2, bark_m)
	_fill_rect(whive, 6, 26, 5, 3, bark_d)
	_fill_rect(whive, 25, 25, 6, 3, bark_d)
	_draw_circle(whive, 7, 24, 3.0, leaf_d)
	_draw_circle(whive, 6, 23, 1.8, leaf_l)
	_draw_circle(whive, 29, 23, 3.0, leaf_d)
	_draw_circle(whive, 30, 22, 1.8, leaf_l)
	var hive_rows: Array = [
		[14, 5, 8], [11, 7, 14], [8, 10, 20],
		[6, 13, 24], [6, 17, 24], [7, 21, 22],
		[9, 24, 18], [12, 27, 12]
	]
	for r_any in hive_rows:
		var r: Array = r_any
		_fill_rect(whive, int(r[0]), int(r[1]), int(r[2]), 4, wax_o)
	_fill_rect(whive, 14, 6, 8, 3, wax_l)
	_fill_rect(whive, 11, 8, 14, 4, wax_m)
	_fill_rect(whive, 12, 8, 9, 2, wax_l)
	_fill_rect(whive, 9, 11, 18, 4, wax_m)
	_fill_rect(whive, 10, 11, 12, 2, wax_l)
	_fill_rect(whive, 7, 14, 22, 4, wax_m)
	_fill_rect(whive, 8, 14, 14, 2, wax_l)
	_fill_rect(whive, 7, 18, 22, 4, wax_d)
	_fill_rect(whive, 8, 18, 15, 2, wax_m)
	_fill_rect(whive, 8, 22, 20, 3, wax_d)
	_fill_rect(whive, 10, 25, 16, 3, wax_d)
	_fill_rect(whive, 13, 27, 10, 2, wax_o)
	_fill_rect(whive, 13, 6, 4, 1, wax_h)
	_fill_rect(whive, 10, 10, 16, 1, wax_d)
	_fill_rect(whive, 8, 14, 20, 1, wax_d)
	_fill_rect(whive, 7, 18, 22, 1, wax_o)
	_fill_rect(whive, 9, 22, 18, 1, wax_o)
	var cells: Array[Vector2i] = [Vector2i(13, 12), Vector2i(19, 12), Vector2i(10, 16), Vector2i(15, 16), Vector2i(21, 16), Vector2i(25, 16), Vector2i(11, 20), Vector2i(24, 20)]
	for cell: Vector2i in cells:
		whive.set_pixel(cell.x, cell.y, wax_o)
		whive.set_pixel(cell.x + 1, cell.y, wax_d)
	_fill_rect(whive, 15, 19, 6, 6, hole)
	_fill_rect(whive, 16, 18, 4, 1, hole)
	_fill_rect(whive, 14, 20, 8, 4, hole)
	_fill_rect(whive, 11, 24, 2, 4, wax_l)
	whive.set_pixel(11, 28, wax_h)
	_fill_rect(whive, 23, 23, 2, 3, wax_l)
	whive.set_pixel(24, 26, wax_m)
	_prop_textures["wild_hive"] = ImageTexture.create_from_image(whive)

	# 草原野兔洞（微隆起的沙土丘、深色洞口与草簇石子）
	var burrow := Image.create(36, 28, false, Image.FORMAT_RGBA8)
	var dirt_o := Color("#4f3523")
	var dirt_d := Color("#6e4c32")
	var dirt_m := Color("#966c49")
	var dirt_l := Color("#b88d65")
	var bhole_d := Color("#1c110c")
	var bhole_m := Color("#332016")
	var btuft_d := Color("#467532")
	var btuft_l := Color("#74ad4a")
	for by in range(6, 24):
		for bx in range(4, 32):
			var nx := (float(bx) - 18.0) / 13.0
			var ny := (float(by) - 15.0) / 8.5
			var bd := nx * nx + ny * ny
			if bd <= 1.0:
				var bc := dirt_m
				if bd > 0.80:
					bc = dirt_o
				elif by < 13:
					bc = dirt_l if (bx + by) % 3 != 0 else dirt_m
				elif by > 18:
					bc = dirt_d
				burrow.set_pixel(bx, by, bc)
	for hy_i in range(11, 22):
		for hx_i in range(10, 26):
			var hx := (float(hx_i) - 18.0) / 7.2
			var hy := (float(hy_i) - 16.8) / 4.6
			var hd := hx * hx + hy * hy
			if hd <= 1.0:
				burrow.set_pixel(hx_i, hy_i, bhole_d if hd < 0.58 else bhole_m)
	for sy_i in range(19, 25):
		for sx_i in range(9, 27):
			var sx := (float(sx_i) - 18.0) / 9.2
			var sy := (float(sy_i) - 21.5) / 3.2
			if sx * sx + sy * sy <= 1.0:
				burrow.set_pixel(sx_i, sy_i, dirt_l if (sx_i * 7 + sy_i) % 4 == 0 else dirt_m)
	_fill_rect(burrow, 7, 19, 2, 2, Color("#9a9e95"))
	_fill_rect(burrow, 27, 17, 2, 2, Color("#858980"))
	burrow.set_pixel(12, 23, Color("#a8a596"))
	_fill_rect(burrow, 8, 7, 2, 4, btuft_d)
	_fill_rect(burrow, 10, 6, 1, 5, btuft_l)
	_fill_rect(burrow, 25, 8, 2, 4, btuft_d)
	_fill_rect(burrow, 24, 7, 1, 4, btuft_l)
	_prop_textures["rabbit_burrow"] = ImageTexture.create_from_image(burrow)

	var rchest_open := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	_fill_rect(rchest_open, 3, 13, 26, 14, Color("#3e324d"))
	_fill_rect(rchest_open, 5, 4, 22, 8, Color("#564369"))
	_fill_rect(rchest_open, 5, 14, 22, 4, Color("#1b1521"))
	_prop_textures["ruin_chest_open"] = ImageTexture.create_from_image(rchest_open)

	# 篝火
	var camp_out := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for ang_pt in [Vector2(9, 22), Vector2(23, 22), Vector2(16, 25), Vector2(11, 18), Vector2(21, 18)]:
		_draw_circle(camp_out, ang_pt.x, ang_pt.y, 3.2, Color("#616161"))
	_fill_rect(camp_out, 10, 19, 12, 3, Color("#6d4c41"))
	_fill_rect(camp_out, 13, 16, 6, 8, Color("#5d4037"))
	_prop_textures["campfire_out"] = ImageTexture.create_from_image(camp_out)

	var camp_lit := camp_out.duplicate()
	_draw_circle(camp_lit, 16, 15, 6.5, Color("#ff6d00"))
	_draw_circle(camp_lit, 16, 16, 4.5, Color("#ffab00"))
	_draw_circle(camp_lit, 16, 17, 2.5, Color("#fff59d"))
	_prop_textures["campfire"] = ImageTexture.create_from_image(camp_lit)

	# 四格烹饪锅 (32x36)
	var pot := Image.create(32, 36, false, Image.FORMAT_RGBA8)
	_fill_rect(pot, 5, 25, 22, 8, Color("#616161")) # 石灶底座
	_fill_rect(pot, 11, 28, 10, 4, Color("#ff7043")) # 灶火红光
	_draw_circle(pot, 16, 18, 10.5, Color("#263238")) # 铁锅身
	_draw_circle(pot, 16, 17, 8.5, Color("#37474f"))
	_fill_rect(pot, 7, 10, 18, 3, Color("#455a64")) # 锅沿
	_draw_circle(pot, 16, 11, 6.5, Color("#ffb74d")) # 翻滚的高汤
	_prop_textures["cookpot"] = ImageTexture.create_from_image(pot)

	# 石制熔炉 (32x38 熄灭态与燃烧态)
	var fur := Image.create(32, 38, false, Image.FORMAT_RGBA8)
	_fill_rect(fur, 4, 14, 24, 20, Color("#545961"))
	_fill_rect(fur, 6, 8, 20, 8, Color("#686e78"))
	_fill_rect(fur, 10, 3, 12, 6, Color("#454950"))
	_fill_rect(fur, 9, 21, 14, 11, Color("#1f2124")) # 炉膛口
	_prop_textures["stone_furnace"] = ImageTexture.create_from_image(fur)

	var fur_lit := fur.duplicate()
	_fill_rect(fur_lit, 10, 23, 12, 8, Color("#ff6d00"))
	_fill_rect(fur_lit, 12, 25, 8, 5, Color("#ffd54f"))
	_prop_textures["stone_furnace_lit"] = ImageTexture.create_from_image(fur_lit)

	# 三级自动洒水器 (32x32: 铜 3x3 / 金 4x4 / 钻石 5x5)
	for sp_pair in [
		["sprinkler_t1", Color("#d87a38"), Color("#a1887f")],
		["sprinkler_t2", Color("#ffd54f"), Color("#cfd8dc")],
		["sprinkler_t3", Color("#00e5ff"), Color("#ffd54f")]
	]:
		var sp_img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		_draw_circle(sp_img, 16, 23, 8, Color(0, 0, 0, 0.22))
		_fill_rect(sp_img, 7, 17, 18, 4, sp_pair[2]) # 十字喷嘴管
		_fill_rect(sp_img, 14, 11, 4, 16, sp_pair[2])
		_draw_circle(sp_img, 16, 18, 5.2, sp_pair[1]) # 核心阀体
		_draw_circle(sp_img, 16, 17, 2.5, Color("#e1f5fe"))
		_prop_textures[sp_pair[0]] = ImageTexture.create_from_image(sp_img)

	# 室内床铺
	var bed := Image.create(64, 48, false, Image.FORMAT_RGBA8)
	_fill_rect(bed, 6, 6, 52, 38, Color("#6d421d"))
	_fill_rect(bed, 9, 10, 46, 30, Color("#efebe9")) # 床单
	_fill_rect(bed, 12, 11, 17, 9, Color("#ffffff")) # 双枕头
	_fill_rect(bed, 35, 11, 17, 9, Color("#ffffff"))
	_fill_rect(bed, 9, 22, 46, 18, Color("#c62828")) # 暖红棉被
	_fill_rect(bed, 9, 22, 46, 3, Color("#ffcc80"))
	_prop_textures["indoor_bed"] = ImageTexture.create_from_image(bed)

	# 工作台 (64x36)
	var wb := Image.create(64, 36, false, Image.FORMAT_RGBA8)
	_fill_rect(wb, 6, 22, 6, 12, Color("#5d3a1a"))
	_fill_rect(wb, 52, 22, 6, 12, Color("#5d3a1a"))
	_fill_rect(wb, 4, 10, 56, 14, Color("#8d5a2b"))
	_fill_rect(wb, 6, 12, 52, 10, Color("#a9713b"))
	_fill_rect(wb, 14, 14, 12, 6, Color("#cfd8dc"))
	_fill_rect(wb, 38, 13, 10, 7, Color("#6d4c41"))
	_prop_textures["workbench"] = ImageTexture.create_from_image(wb)

	# 铁砧修补台 (32x34)
	var rb := Image.create(32, 34, false, Image.FORMAT_RGBA8)
	_fill_rect(rb, 6, 20, 20, 12, Color("#6d421d"))
	_fill_rect(rb, 8, 22, 16, 8, Color("#8d5a2b"))
	_fill_rect(rb, 10, 15, 12, 7, Color("#37474f"))
	_fill_rect(rb, 4, 9, 24, 7, Color("#546e7a"))
	_fill_rect(rb, 6, 10, 20, 3, Color("#90a4ae"))
	_fill_rect(rb, 2, 11, 5, 3, Color("#78909c"))
	_fill_rect(rb, 25, 11, 4, 3, Color("#455a64"))
	_fill_rect(rb, 19, 6, 6, 3, Color("#cfd8dc"))
	_fill_rect(rb, 21, 9, 2, 4, Color("#a17954"))
	_prop_textures["repair_bench"] = ImageTexture.create_from_image(rb)

	var chest := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	_fill_rect(chest, 4, 8, 24, 19, Color("#6d421d"))
	_fill_rect(chest, 6, 10, 20, 15, Color("#9c6230"))
	_fill_rect(chest, 4, 15, 24, 2, Color("#3e250f"))
	_fill_rect(chest, 14, 14, 4, 5, Color("#ffd54f"))
	_prop_textures["chest"] = ImageTexture.create_from_image(chest)

	var sbin := chest.duplicate()
	_fill_rect(sbin, 6, 9, 20, 6, Color("#c62828"))
	_fill_rect(sbin, 13, 13, 6, 6, Color("#ffca28"))
	_prop_textures["shipping_bin"] = ImageTexture.create_from_image(sbin)

	var tent := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	_draw_circle(tent, 32, 54, 24, Color(0, 0, 0, 0.25))
	for y in range(14, 54):
		var half_w := int((y - 10) * 0.65)
		_fill_rect(tent, 32 - half_w, y, half_w * 2, 1, Color("#d7b98e") if y % 4 != 0 else Color("#c2a274"))
	for y in range(30, 54):
		var door_w := int((y - 28) * 0.35)
		_fill_rect(tent, 32 - door_w, y, door_w * 2, 1, Color("#3e2723"))
	_fill_rect(tent, 30, 10, 4, 6, Color("#6d4c41"))
	_prop_textures["tent"] = ImageTexture.create_from_image(tent)

	var fence := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	_fill_rect(fence, 5, 6, 5, 22, Color("#7b4f25"))
	_fill_rect(fence, 22, 6, 5, 22, Color("#7b4f25"))
	_fill_rect(fence, 2, 11, 28, 4, Color("#9c6836"))
	_fill_rect(fence, 2, 19, 28, 4, Color("#9c6836"))
	_prop_textures["wood_fence"] = ImageTexture.create_from_image(fence)

	var fence_open := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	_fill_rect(fence_open, 3, 6, 5, 22, Color("#7b4f25"))
	_fill_rect(fence_open, 24, 6, 5, 22, Color("#7b4f25"))
	_fill_rect(fence_open, 3, 4, 9, 4, Color("#b57d47"))
	_prop_textures["wood_fence_open"] = ImageTexture.create_from_image(fence_open)

	# 沉船漂流箱（带铜箍、海藻与藤壶的海水浸润木箱）
	var fchest := Image.create(32, 28, false, Image.FORMAT_RGBA8)
	_draw_circle(fchest, 16, 23, 11, Color(0.18, 0.14, 0.10, 0.30))
	_fill_rect(fchest, 4, 7, 24, 17, Color("#3b261c"))
	_fill_rect(fchest, 5, 8, 22, 15, Color("#6e4b34"))
	_fill_rect(fchest, 5, 8, 22, 5, Color("#875e42"))
	_fill_rect(fchest, 4, 13, 24, 2, Color("#2b1b13"))
	for bx in [6, 23]:
		_fill_rect(fchest, bx, 8, 3, 15, Color("#b89548"))
		_fill_rect(fchest, bx + 1, 8, 1, 15, Color("#ffe082"))
	_fill_rect(fchest, 14, 12, 4, 5, Color("#ffd54f"))
	_fill_rect(fchest, 15, 13, 2, 3, Color("#fff8e1"))
	# 缠绕海藻与藤壶细节
	_fill_rect(fchest, 7, 7, 5, 2, Color("#3d8c62"))
	_fill_rect(fchest, 9, 9, 3, 4, Color("#4ead78"))
	_fill_rect(fchest, 19, 20, 3, 2, Color("#d7e4e0"))
	_prop_textures["flotsam_chest"] = ImageTexture.create_from_image(fchest)

	# 海潮漂流瓶（斜卧沙中的青玻璃信瓶与软木塞羊皮卷）
	var dbottle := Image.create(28, 24, false, Image.FORMAT_RGBA8)
	_draw_circle(dbottle, 14, 18, 8.5, Color(0.20, 0.15, 0.10, 0.26))
	for step_i in range(11):
		var bx2 := 7 + step_i
		var by2 := 14 - step_i / 2
		_fill_rect(dbottle, bx2, by2 - 3, 5, 6, Color(0.20, 0.58, 0.62, 0.88))
		_fill_rect(dbottle, bx2 + 1, by2 - 2, 3, 4, Color(0.52, 0.92, 0.90, 0.82))
	# 瓶中羊皮纸卷
	_fill_rect(dbottle, 10, 11, 6, 3, Color("#f5e1a4"))
	_fill_rect(dbottle, 12, 11, 1, 3, Color("#c67c4e"))
	# 瓶颈与软木塞
	_fill_rect(dbottle, 18, 7, 4, 4, Color("#2b7a7e"))
	_fill_rect(dbottle, 21, 6, 3, 3, Color("#b87a44"))
	# 玻璃高光
	_fill_rect(dbottle, 9, 10, 6, 1, Color(0.92, 1.0, 1.0, 0.95))
	_prop_textures["drift_bottle"] = ImageTexture.create_from_image(dbottle)


func _generate_entities() -> void:
	var rab := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	_draw_circle(rab, 7, 16, 2.4, Color("#fffaf0"))
	_draw_circle(rab, 12, 16, 5.2, Color("#dfd0ba"))
	_draw_circle(rab, 12, 15, 4.4, Color("#fff8ec"))
	_draw_circle(rab, 16, 13, 3.8, Color("#fff8ec"))
	_draw_circle(rab, 15, 12, 2.2, Color("#ffffff"))
	_fill_rect(rab, 13, 4, 2, 7, Color("#fff8ec"))
	_fill_rect(rab, 16, 4, 2, 7, Color("#fff8ec"))
	_fill_rect(rab, 14, 6, 1, 4, Color("#f7b2b5"))
	_fill_rect(rab, 17, 6, 1, 4, Color("#f7b2b5"))
	_fill_rect(rab, 17, 12, 2, 2, Color("#261629"))
	rab.set_pixel(17, 12, Color("#fffef2"))
	rab.set_pixel(19, 13, Color("#f28588"))
	_outline_icon(rab)
	_entity_textures["wild_rabbit"] = ImageTexture.create_from_image(rab)

	# 林间史莱姆：晶莹果冻质感 + 头顶嫩芽小叶 + 内部气泡与高光 + 暖梅色描边
	var slm := Image.create(28, 26, false, Image.FORMAT_RGBA8)
	_draw_circle(slm, 14, 17, 8.8, Color("#1c783c"))
	_draw_circle(slm, 14, 16, 7.6, Color("#2eb857"))
	_draw_circle(slm, 13, 14.5, 5.8, Color("#57e073"))
	_fill_rect(slm, 6, 22, 16, 4, Color(0, 0, 0, 0))
	_fill_rect(slm, 7, 20, 14, 2, Color("#165e30"))
	# 内部凝核与小气泡
	_draw_circle(slm, 14, 17, 2.8, Color("#218c46"))
	_fill_rect(slm, 9, 11, 3, 2, Color("#d4ffdb"))
	slm.set_pixel(8, 13, Color("#ebffef"))
	slm.set_pixel(19, 15, Color("#a8f7b8"))
	# 头顶嫩绿小叶芽
	_fill_rect(slm, 13, 5, 2, 4, Color("#257a3e"))
	_fill_rect(slm, 10, 4, 3, 2, Color("#6ee667"))
	_fill_rect(slm, 15, 3, 4, 2, Color("#96f77e"))
	# 灵动双眼与腮红
	_fill_rect(slm, 10, 15, 2, 3, Color("#201824"))
	_fill_rect(slm, 16, 15, 2, 3, Color("#201824"))
	slm.set_pixel(10, 15, Color("#ffffff"))
	slm.set_pixel(16, 15, Color("#ffffff"))
	slm.set_pixel(8, 17, Color("#7ef7a8"))
	slm.set_pixel(19, 17, Color("#7ef7a8"))
	_outline_icon(slm)
	_entity_textures["forest_slime"] = ImageTexture.create_from_image(slm)

	# 矿区岩甲野猪：背覆碎岩与铜矿晶簇、深色刚毛、弯曲白獠牙与凶悍橙眸
	var boar := Image.create(38, 30, false, Image.FORMAT_RGBA8)
	_fill_rect(boar, 10, 22, 3, 5, Color("#3b231e"))
	_fill_rect(boar, 14, 23, 3, 5, Color("#52312a"))
	_fill_rect(boar, 22, 22, 3, 5, Color("#3b231e"))
	_fill_rect(boar, 25, 23, 3, 5, Color("#52312a"))
	_draw_circle(boar, 17, 16, 9.5, Color("#4a2e28"))
	_draw_circle(boar, 17, 15, 8.2, Color("#6b443b"))
	_draw_circle(boar, 24.5, 16.5, 6.6, Color("#5c3931"))
	_draw_circle(boar, 23.5, 15.2, 5.0, Color("#7a4e43"))
	# 背部岩石甲片与铜矿晶点
	_fill_rect(boar, 10, 7, 5, 4, Color("#6e737d"))
	_fill_rect(boar, 11, 7, 3, 2, Color("#a3aab5"))
	_fill_rect(boar, 15, 6, 6, 4, Color("#5d626b"))
	_fill_rect(boar, 16, 6, 4, 2, Color("#969da8"))
	_fill_rect(boar, 18, 8, 2, 2, Color("#e07c3e"))
	boar.set_pixel(18, 8, Color("#ffc478"))
	_fill_rect(boar, 21, 8, 4, 3, Color("#472924"))
	# 鼻盘、双獠牙与怒目
	_fill_rect(boar, 29, 16, 4, 4, Color("#9c6258"))
	boar.set_pixel(31, 17, Color("#361a17"))
	_fill_rect(boar, 29, 18, 3, 2, Color("#fff8e3"))
	_fill_rect(boar, 31, 15, 2, 3, Color("#fff8e3"))
	boar.set_pixel(32, 15, Color("#ffffff"))
	_fill_rect(boar, 26, 14, 2, 2, Color("#ff6e40"))
	boar.set_pixel(26, 14, Color("#fff5cc"))
	_fill_rect(boar, 6, 15, 3, 2, Color("#3b231e"))
	_outline_icon(boar)
	_entity_textures["rock_boar"] = ImageTexture.create_from_image(boar)

const SeaIcons := preload("res://assets/sea_icons.gd")

func _generate_item_icons() -> void:
	var lamp := Image.create(30,45,false,Image.FORMAT_RGBA8)
	SeaIcons.lantern(lamp,true)
	_outline_icon(lamp)
	_prop_textures["tide_lamp"] = ImageTexture.create_from_image(lamp)
	for id in ItemDB.items.keys():
		_item_textures[id] = _build_item_icon(String(id))

func _outline_icon(img: Image, out_col: Color = Color("#33202d")) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var todo: Array[Vector2i] = []
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.05:
				continue
			for off in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + off.x
				var ny: int = y + off.y
				if nx >= 0 and ny >= 0 and nx < w and ny < h and img.get_pixel(nx, ny).a > 0.85:
					todo.append(Vector2i(x, y))
					break
	for pt in todo:
		img.set_pixel(pt.x, pt.y, out_col)

func _build_item_icon(id: String) -> Texture2D:
	var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	var idef := ItemDB.get_item(id)
	var cat := String(idef.get("category", ""))

	if id == "tide_lamp" or idef.has("sea_dish"):
		if id == "tide_lamp":
			SeaIcons.lantern(img,false)
		else:
			SeaIcons.dish(self,img,idef.sea_dish,Color(idef.visual_color))
		_outline_icon(img)
		return ImageTexture.create_from_image(img)

	# 1. 穿戴防具与饰品（按 6 大部位生成对应像素造型）
	if cat == "equipment":
		var col := Color(String(idef.get("visual_color", "#90caf9")))
		var eslot := String(idef.get("equip_slot", "hat"))
		match eslot:
			"hat":
				_fill_rect(img, 3, 14, 18, 3, col.darkened(0.15))
				_fill_rect(img, 6, 7, 12, 8, col)
				if id == "miner_helmet":
					_draw_circle(img, 12, 11, 2.5, Color("#ffffff"))
			"shirt":
				_fill_rect(img, 4, 6, 16, 5, col)
				_fill_rect(img, 7, 6, 10, 14, col)
				_fill_rect(img, 10, 6, 4, 3, col.darkened(0.25))
			"pants":
				_fill_rect(img, 7, 5, 10, 5, col)
				_fill_rect(img, 7, 10, 4, 10, col)
				_fill_rect(img, 13, 10, 4, 10, col)
			"boots":
				_fill_rect(img, 5, 8, 5, 10, col)
				_fill_rect(img, 5, 15, 7, 4, col.darkened(0.15))
				_fill_rect(img, 13, 8, 5, 10, col)
				_fill_rect(img, 13, 15, 7, 4, col.darkened(0.15))
			"cloak":
				for y in range(5, 20):
					var hw := 3 + int((y - 5) * 0.45)
					_fill_rect(img, 12 - hw, y, hw * 2, 1, col)
				_fill_rect(img, 9, 5, 6, 2, Color("#ffd54f"))
			"ring":
				_draw_circle(img, 12, 13, 6.5, Color("#ffd54f"))
				_draw_circle(img, 12, 13, 3.8, Color(0, 0, 0, 0))
				_draw_circle(img, 12, 6, 3.0, col)
		return ImageTexture.create_from_image(img)

	match id:
		"wood":
			# 双层带树皮纹与年轮切面的圆木堆
			_fill_rect(img, 4, 11, 13, 8, Color("#7d4f28"))
			_fill_rect(img, 5, 11, 11, 3, Color("#a9713b"))
			_fill_rect(img, 6, 16, 8, 1, Color("#5c381a"))
			_fill_rect(img, 7, 13, 6, 1, Color("#6e4320"))
			_draw_circle(img, 17, 15, 3.8, Color("#e8c897"))
			_draw_circle(img, 17, 15, 2.0, Color("#c99d66"))
			_fill_rect(img, 17, 15, 1, 1, Color("#7d4f28"))
			_fill_rect(img, 6, 6, 11, 6, Color("#8d5a2b"))
			_fill_rect(img, 7, 7, 9, 2, Color("#c28952"))
			_draw_circle(img, 17, 9, 3.0, Color("#f0d4a8"))
			_draw_circle(img, 17, 9, 1.3, Color("#ba8c56"))
		"stone":
			# 带棱角的层叠灰白山石块
			_fill_rect(img, 6, 8, 11, 10, Color("#757d87"))
			_fill_rect(img, 4, 12, 16, 7, Color("#636a73"))
			_fill_rect(img, 7, 7, 9, 4, Color("#a9b2bd"))
			_fill_rect(img, 5, 11, 8, 4, Color("#949da8"))
			_fill_rect(img, 8, 8, 4, 2, Color("#d4dbe3"))
			_fill_rect(img, 13, 14, 5, 3, Color("#4c5259"))
		"copper_ore":
			# 橙褐色铜矿石带青绿铜锈结晶
			_fill_rect(img, 5, 9, 14, 10, Color("#705c52"))
			_fill_rect(img, 7, 6, 10, 5, Color("#877064"))
			_fill_rect(img, 6, 11, 5, 4, Color("#e07c3e"))
			_fill_rect(img, 7, 11, 2, 2, Color("#ffba80"))
			_fill_rect(img, 13, 8, 4, 4, Color("#3cb8a6"))
			_fill_rect(img, 14, 8, 2, 2, Color("#a6fff0"))
			_fill_rect(img, 12, 14, 5, 4, Color("#c96532"))
		"iron_ore":
			# 深青灰铁矿石嵌亮银金属脉纹
			_fill_rect(img, 5, 8, 14, 11, Color("#4e5663"))
			_fill_rect(img, 7, 6, 10, 3, Color("#6a7382"))
			_fill_rect(img, 7, 9, 3, 6, Color("#b8c7d9"))
			_fill_rect(img, 12, 11, 5, 3, Color("#d9e6f2"))
			_fill_rect(img, 13, 11, 2, 1, Color("#ffffff"))
			_fill_rect(img, 9, 14, 4, 3, Color("#8f6250"))
		"gold_ore":
			# 深黑玄武岩夹璀璨金矿块
			_fill_rect(img, 5, 9, 14, 10, Color("#4a4842"))
			_fill_rect(img, 8, 6, 9, 4, Color("#615e57"))
			_fill_rect(img, 7, 10, 4, 4, Color("#ffca28"))
			_fill_rect(img, 8, 10, 2, 2, Color("#fff59d"))
			_fill_rect(img, 13, 8, 3, 3, Color("#ffd54f"))
			_fill_rect(img, 12, 14, 5, 4, Color("#f5a623"))
			_fill_rect(img, 13, 14, 2, 1, Color("#fff9c4"))
		"raw_diamond":
			# 晶簇状天青色钻石原石
			_fill_rect(img, 6, 12, 12, 7, Color("#465066"))
			_fill_rect(img, 8, 14, 8, 4, Color("#2f3747"))
			_fill_rect(img, 10, 4, 4, 10, Color("#00e5ff"))
			_fill_rect(img, 11, 5, 2, 5, Color("#b8ffff"))
			_fill_rect(img, 6, 8, 4, 6, Color("#26c6da"))
			_fill_rect(img, 7, 9, 1, 3, Color("#e0f7fa"))
			_fill_rect(img, 14, 7, 4, 7, Color("#00b8d4"))
			_fill_rect(img, 15, 8, 1, 3, Color("#a7ffeb"))
		"charcoal":
			# 裂纹透着余烬暖光的木炭块
			_fill_rect(img, 5, 10, 14, 9, Color("#282c34"))
			_fill_rect(img, 7, 7, 10, 5, Color("#3a404a"))
			_fill_rect(img, 8, 8, 4, 2, Color("#565f6e"))
			_fill_rect(img, 9, 13, 6, 2, Color("#ff6d00"))
			_fill_rect(img, 11, 14, 2, 1, Color("#ffee58"))
			_fill_rect(img, 14, 11, 2, 2, Color("#e65100"))
		"copper_ingot", "iron_ingot", "gold_ingot":
			var icol := Color("#d87a38")
			if id == "iron_ingot": icol = Color("#cfd8dc")
			elif id == "gold_ingot": icol = Color("#ffd54f")
			_fill_rect(img, 3, 12, 18, 6, icol.darkened(0.28))
			_fill_rect(img, 4, 10, 16, 4, icol.darkened(0.10))
			_fill_rect(img, 6, 7, 12, 5, icol.lightened(0.08))
			_fill_rect(img, 7, 8, 10, 2, icol.lightened(0.36))
			_fill_rect(img, 9, 10, 6, 1, icol.darkened(0.35))
			_fill_rect(img, 5, 12, 2, 4, icol.lightened(0.18))
		"diamond":
			# 璀璨八面切工宝石
			for dy in range(5, 19):
				var hw := (dy - 3) * 2 if dy <= 9 else (18 - dy)
				hw = clampi(hw, 0, 8)
				if hw > 0:
					var dcol := Color("#00e5ff") if dy > 9 else Color("#84ffff")
					if dy >= 14: dcol = Color("#00b8d4")
					_fill_rect(img, 12 - hw, dy, hw * 2, 1, dcol)
			_fill_rect(img, 9, 7, 6, 3, Color("#e0ffff"))
			_fill_rect(img, 10, 8, 2, 2, Color("#ffffff"))
			_fill_rect(img, 17, 4, 1, 3, Color("#ffffff"))
			_fill_rect(img, 16, 5, 3, 1, Color("#ffffff"))
		"fiber":
			for x in [7, 10, 13, 16]:
				_fill_rect(img, x, 5, 2, 14, Color("#9ccc65"))
			_fill_rect(img, 6, 12, 12, 2, Color("#c5e1a5"))
		"wild_flower":
			_fill_rect(img, 11, 12, 2, 9, Color("#4caf50"))
			_draw_circle(img, 12, 9, 5, Color("#ff80ab"))
			_draw_circle(img, 12, 9, 2.2, Color("#ffee58"))
		"rope":
			# 双圈麻绳卷与绳尾
			_draw_circle(img, 12, 12, 7.2, Color("#b58948"))
			_draw_circle(img, 12, 12, 3.6, Color(0, 0, 0, 0))
			_fill_rect(img, 8, 6, 8, 2, Color("#e0bb79"))
			_fill_rect(img, 6, 10, 2, 5, Color("#966c32"))
			_fill_rect(img, 16, 10, 2, 5, Color("#d4ad6a"))
			_fill_rect(img, 15, 16, 5, 2, Color("#c89f5d"))
			_fill_rect(img, 18, 17, 2, 3, Color("#e0bb79"))
		"slime_gel":
			# 半透明水润史莱姆凝胶滴
			_draw_circle(img, 12, 14, 6.2, Color("#2eb85c"))
			_draw_circle(img, 12, 11, 4.2, Color("#43d169"))
			_fill_rect(img, 11, 6, 2, 4, Color("#5be07d"))
			_draw_circle(img, 9, 12, 2.0, Color("#ccffd9"))
			_fill_rect(img, 14, 15, 2, 2, Color("#a8f5bc"))
		"arrow":
			for i in range(13):
				_fill_rect(img, 5 + i, 18 - i, 2, 2, Color("#c7a373"))
			_fill_rect(img, 15, 5, 4, 4, Color("#b0bec5"))
			_fill_rect(img, 17, 4, 3, 3, Color("#eceff1"))
			_fill_rect(img, 4, 15, 3, 3, Color("#e53935"))
			_fill_rect(img, 6, 17, 3, 3, Color("#ef5350"))
		"wood_bow", "iron_bow":
			var bc := Color("#8d5a2b") if id == "wood_bow" else Color("#b0bec5")
			for i in range(14):
				_fill_rect(img, 6 + i, 5 + i, 1, 1, Color("#eeeeee")) # 弓弦
			_fill_rect(img, 6, 5, 7, 2, bc)
			_fill_rect(img, 12, 6, 5, 5, bc)
			_fill_rect(img, 17, 11, 2, 8, bc)
		"tree_seed":
			_draw_circle(img, 12, 14, 4.5, Color("#795548"))
			_fill_rect(img, 9, 8, 6, 3, Color("#5d4037"))
		"radish_seed", "berry_seed", "pumpkin_seed", "wheat_seed", "melon_seed", "cabbage_seed":
			var scol := Color("#f48fb1")
			match id:
				"berry_seed": scol = Color("#ef5350")
				"pumpkin_seed": scol = Color("#ffa726")
				"wheat_seed": scol = Color("#fdd835")
				"melon_seed": scol = Color("#43a047")
				"cabbage_seed": scol = Color("#4dd0e1")
			_fill_rect(img, 5, 4, 14, 16, Color("#d7ccc8"))
			_fill_rect(img, 7, 7, 10, 10, scol)
		"radish", "cooked_radish":
			_fill_rect(img, 10, 4, 4, 5, Color("#66bb6a"))
			_draw_circle(img, 12, 14, 5.5, Color("#f5f5f5") if id == "radish" else Color("#ffcc80"))
			_fill_rect(img, 9, 9, 6, 3, Color("#ec407a") if id == "radish" else Color("#bf360c"))
		"wheat", "toasted_wheat":
			if id == "wheat":
				for x in [8, 12, 15]:
					_fill_rect(img, x, 5, 2, 14, Color("#fdd835"))
			else:
				_draw_circle(img, 12, 13, 7, Color("#d49a45"))
				_draw_circle(img, 11, 12, 4.5, Color("#f0be6e"))
		"summer_melon":
			_draw_circle(img, 12, 13, 7.5, Color("#2e7d32"))
			_draw_circle(img, 12, 12, 5.5, Color("#ef5350"))
		"winter_cabbage", "cooked_cabbage":
			_draw_circle(img, 12, 13, 7, Color("#80cbc4") if id == "winter_cabbage" else Color("#a5d6a7"))
			_draw_circle(img, 12, 13, 4.5, Color("#e0f2f1") if id == "winter_cabbage" else Color("#ffe082"))
		"berry", "cooked_berry":
			var bc2 := Color("#e53935") if id == "berry" else Color("#ad1457")
			_draw_circle(img, 9, 14, 4, bc2)
			_draw_circle(img, 15, 14, 4, bc2)
			_draw_circle(img, 12, 10, 4, bc2)
			_fill_rect(img, 10, 4, 4, 3, Color("#43a047"))
		"mushroom", "cooked_mushroom":
			_fill_rect(img, 10, 12, 4, 8, Color("#efebe9"))
			_draw_circle(img, 12, 10, 6.5, Color("#e64a19") if id == "mushroom" else Color("#8d4925"))
		"pumpkin", "cooked_pumpkin":
			_draw_circle(img, 12, 13, 7.5, Color("#f57c00") if id == "pumpkin" else Color("#d84315"))
			_fill_rect(img, 11, 4, 3, 4, Color("#558b2f"))
		"raw_meat", "cooked_meat":
			_draw_circle(img, 12, 12, 6.8, Color("#e57373") if id == "raw_meat" else Color("#8d4024"))
			_draw_circle(img, 14, 11, 2.2, Color("#fff3e0"))
		"meatballs", "grain_porridge", "pumpkin_soup", "mushroom_stew", "berry_jam", "veggie_medley", "hunter_feast", "wet_goop":
			# 碗装烹饪锅料理
			_fill_rect(img, 4, 13, 16, 6, Color("#d7ccc8"))
			var dish_col := Color("#8d4024")
			match id:
				"grain_porridge": dish_col = Color("#ffe082")
				"pumpkin_soup": dish_col = Color("#fb8c00")
				"mushroom_stew": dish_col = Color("#a1887f")
				"berry_jam": dish_col = Color("#d81b60")
				"veggie_medley": dish_col = Color("#66bb6a")
				"hunter_feast": dish_col = Color("#ff7043")
				"wet_goop": dish_col = Color("#687058")
			_draw_circle(img, 12, 11, 6.2, dish_col)
			if id == "hunter_feast":
				_draw_circle(img, 12, 9, 3.0, Color("#ffd54f"))
		"herb_salve":
			# 软木塞翠绿草药膏玻璃瓶
			_fill_rect(img, 9, 4, 6, 3, Color("#a87448"))
			_fill_rect(img, 8, 7, 8, 2, Color("#d4ebe6"))
			_fill_rect(img, 6, 9, 12, 11, Color("#56b868"))
			_fill_rect(img, 7, 10, 3, 9, Color("#9ef0a6"))
			_fill_rect(img, 14, 10, 3, 9, Color("#378a47"))
			_fill_rect(img, 11, 11, 2, 6, Color("#ffffff"))
			_fill_rect(img, 9, 13, 6, 2, Color("#ffffff"))
		"stone_axe", "copper_axe", "iron_axe", "gold_axe", "diamond_axe":
			var head_c := _tool_tier_color(id)
			for i in range(13):
				_fill_rect(img, 5 + i, 17 - i, 2, 2, Color("#8d5a2b"))
			_fill_rect(img, 12, 4, 7, 6, head_c)
		"stone_pickaxe", "copper_pickaxe", "iron_pickaxe", "gold_pickaxe", "diamond_pickaxe":
			var pc := _tool_tier_color(id)
			for i in range(13):
				_fill_rect(img, 5 + i, 17 - i, 2, 2, Color("#8d5a2b"))
			_fill_rect(img, 9, 4, 11, 3, pc)
			_fill_rect(img, 17, 6, 3, 6, pc)
		"stone_hoe", "copper_hoe", "iron_hoe", "gold_hoe", "diamond_hoe":
			var hc := _tool_tier_color(id)
			for i in range(13):
				_fill_rect(img, 5 + i, 17 - i, 2, 2, Color("#8d5a2b"))
			_fill_rect(img, 11, 4, 8, 3, hc)
		"watering_can", "copper_watering_can", "gold_watering_can", "diamond_watering_can":
			var can_c := Color("#5c9ce6")
			if id.begins_with("copper"): can_c = Color("#d87a38")
			elif id.begins_with("gold"): can_c = Color("#ffd54f")
			elif id.begins_with("diamond"): can_c = Color("#00e5ff")
			_fill_rect(img, 6, 9, 11, 10, can_c)
			_fill_rect(img, 17, 11, 4, 3, can_c.lightened(0.25))
			_fill_rect(img, 8, 6, 7, 2, Color("#8d5a2b"))
		"wood_spear", "iron_sword", "gold_sword", "diamond_sword":
			var wc := _tool_tier_color(id)
			if id == "wood_spear": wc = Color("#bcaaa4")
			for i in range(15):
				_fill_rect(img, 4 + i, 18 - i, 2, 2, wc if i > 5 else Color("#795548"))
		"torch":
			_fill_rect(img, 10, 10, 4, 11, Color("#795548"))
			_draw_circle(img, 12, 8, 4.5, Color("#ff9100"))
			_draw_circle(img, 12, 8, 2.3, Color("#fff59d"))
		"campfire":
			_fill_rect(img, 5, 15, 14, 4, Color("#6d4c41"))
			_draw_circle(img, 12, 10, 5, Color("#ff6d00"))
			_draw_circle(img, 12, 11, 2.8, Color("#ffee58"))
		"cookpot":
			_draw_circle(img, 12, 13, 7.5, Color("#37474f"))
			_fill_rect(img, 5, 8, 14, 3, Color("#546e7a"))
			_draw_circle(img, 12, 9, 4.5, Color("#ffb74d"))
		"stone_furnace":
			_fill_rect(img, 5, 7, 14, 13, Color("#606670"))
			_fill_rect(img, 8, 4, 8, 4, Color("#787f8a"))
			_fill_rect(img, 8, 13, 8, 6, Color("#ff6d00"))
		"sprinkler_t1", "sprinkler_t2", "sprinkler_t3":
			var spc := Color("#d87a38")
			if id == "sprinkler_t2": spc = Color("#ffd54f")
			elif id == "sprinkler_t3": spc = Color("#00e5ff")
			_fill_rect(img, 4, 11, 16, 3, Color("#cfd8dc"))
			_fill_rect(img, 11, 5, 3, 15, Color("#cfd8dc"))
			_draw_circle(img, 12, 12, 4.2, spc)
		"farmhouse":
			_fill_rect(img, 5, 11, 14, 10, Color("#8d5a2b"))
			for ry in range(4, 12):
				var hw := 2 + (ry - 4)
				_fill_rect(img, 12 - hw, ry, hw * 2, 1, Color("#b71c1c"))
			_fill_rect(img, 10, 14, 4, 7, Color("#ffe082"))
		"workbench":
			_fill_rect(img, 3, 8, 18, 9, Color("#a9713b"))
			_fill_rect(img, 5, 17, 3, 5, Color("#5d3a1a"))
			_fill_rect(img, 16, 17, 3, 5, Color("#5d3a1a"))
		"repair_bench":
			_fill_rect(img, 5, 15, 14, 6, Color("#7b4f25"))
			_fill_rect(img, 7, 11, 10, 5, Color("#455a64"))
			_fill_rect(img, 3, 7, 18, 5, Color("#78909c"))
			_fill_rect(img, 5, 8, 14, 2, Color("#b0bec5"))
		"chest", "shipping_bin":
			_fill_rect(img, 4, 6, 16, 13, Color("#9c6230"))
			if id == "shipping_bin":
				_fill_rect(img, 4, 6, 16, 5, Color("#c62828"))
			_fill_rect(img, 10, 11, 4, 4, Color("#ffd54f"))
		"tent":
			for y in range(6, 20):
				var hw := int((y - 4) * 0.6)
				_fill_rect(img, 12 - hw, y, hw * 2, 1, Color("#d7b98e"))
		"wood_fence":
			_fill_rect(img, 5, 5, 3, 15, Color("#7b4f25"))
			_fill_rect(img, 16, 5, 3, 15, Color("#7b4f25"))
			_fill_rect(img, 3, 9, 18, 3, Color("#a9713b"))
			_fill_rect(img, 3, 15, 18, 3, Color("#a9713b"))
		"wood_floor":
			_fill_rect(img, 4, 4, 16, 16, Color("#b5804a"))
			_fill_rect(img, 4, 9, 16, 1, Color("#7b4f25"))
			_fill_rect(img, 4, 15, 16, 1, Color("#7b4f25"))
		_:
			_draw_circle(img, 12, 12, 7, Color("#ba68c8"))
	_outline_icon(img)
	return ImageTexture.create_from_image(img)

func _tool_tier_color(id: String) -> Color:
	if id.begins_with("copper"):
		return Color("#e08a48")
	elif id.begins_with("iron"):
		return Color("#e0f7fa")
	elif id.begins_with("gold"):
		return Color("#ffd54f")
	elif id.begins_with("diamond"):
		return Color("#00e5ff")
	return Color("#90a4ae")
