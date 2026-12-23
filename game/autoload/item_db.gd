extends Node
## 数据驱动配置库（加载物品、配方、四季作物、生态、商店与四格烹饪锅食谱判定）

const SEASON_NAMES := {
	"spring": "春季",
	"summer": "夏季",
	"autumn": "秋季",
	"winter": "冬季"
}

const EQUIP_SLOT_NAMES := {
	"hat": "帽子",
	"shirt": "上衣",
	"pants": "裤子",
	"boots": "鞋子",
	"cloak": "披风",
	"ring": "戒指"
}

var animals := {}
var wildlife := {}
var fisheries := {}
var trees := {}
var items: Dictionary = {}
var recipes: Array = []
var crops: Dictionary = {}
var biomes: Dictionary = {}
var biome_list: Array = []
var shop_items: Array = []
var cookpot_recipes: Array = []
var fire_recipes: Array[Dictionary] = []
var fish_dishes := {}
var preparations: Dictionary = {}
var _pot_formulas: Dictionary = {}
var sources: Dictionary = {}
var uses: Dictionary = {}
var furnace_recipes: Array = []

func _ready() -> void:
	_load_all_data()

func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("ItemDB: 找不到数据文件 " + path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("ItemDB: 无法打开文件 " + path)
		return {}
	var content := file.get_as_text()
	file.close()
	var parsed = JSON.parse_string(content)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	push_error("ItemDB: JSON 解析失败 " + path)
	return {}

func _load_all_data() -> void:
	items.clear()
	recipes.clear()
	crops.clear()
	biomes.clear()
	biome_list.clear()
	shop_items.clear()
	cookpot_recipes.clear()
	fire_recipes.clear()
	fish_dishes.clear()
	preparations.clear()
	_pot_formulas.clear()
	sources.clear()
	uses.clear()
	furnace_recipes.clear()

	animals.clear()
	wildlife = _load_json("res://data/wildlife.json")
	fisheries = _load_json("res://data/fisheries.json")
	trees = _load_json("res://data/trees.json")
	var csv := FileAccess.open("res://data/animals_core.csv",FileAccess.READ)
	var fields := csv.get_csv_line()
	while not csv.eof_reached():
		var values := csv.get_csv_line()
		if values.size()!=fields.size():
			continue
		var a := {}
		for j in fields.size():
			var field := fields[j]
			a[field] = values[j]
			if field in ["hp","power","days","price","alert","leash"]:
				a[field] = int(values[j])
			if field in ["feed","interval","speed","weight"]:
				a[field] = float(values[j])
			if field in ["produce","preferred","drops"]:
				a[field] = Array(values[j].split("|",false))
		animals[a.animal_id] = a
	var pasture := _load_json("res://data/pasture.json")
	var decor := _load_json("res://data/homestead.json")
	var items_data := _load_json("res://data/items.json")
	items_data["items"].append_array(pasture["items"])
	items_data.items.append_array(decor.items)
	for entry in items_data.get("items", []):
		items[entry["id"]] = entry

	var recipes_data := _load_json("res://data/recipes.json")
	recipes_data["recipes"].append_array(pasture["recipes"])
	recipes_data.recipes.append_array(decor.recipes)
	for entry in recipes_data.get("recipes", []):
		recipes.append(entry)
		# 手册统一用逐份的原料列表，实际扣料仍由工坊按原配方执行。
		if entry.station == "campfire":
			var fire: Dictionary = entry.duplicate()
			var parts: Array[String] = []
			for material: String in entry.ingredients:
				for unit in int(entry.ingredients[material]):
					parts.append(material)
			fire.ingredients = parts
			fire_recipes.append(fire)

	var crops_data := _load_json("res://data/crops.json")
	for entry in crops_data.get("crops", []):
		crops[entry["id"]] = entry
		items[entry.produce_id]["harvest"] = entry.id
		items[entry.seed_id]["desc"] = CropRules.summary(entry) + "\n" + SoilRules.crop_requirements(entry) + "\n" + entry.tip

	var biomes_data := _load_json("res://data/biomes.json")
	for entry in biomes_data.get("biomes", []):
		biomes[entry["id"]] = entry
		biome_list.append(entry)

	var shop_data := _load_json("res://data/shop.json")
	for entry in shop_data.get("shop_items", []):
		var id := String(get_item(String(entry.get("item_id", ""))).get("crop_id", ""))
		if crops.has(id):
			entry["desc"] = CropRules.summary(crops[id])
			crops[id]["seed_price"] = int(entry.price)
		shop_items.append(entry)

	var culinary := _load_json("res://data/preparations.json")
	culinary["preparations"].append_array(pasture["preparations"])
	for recipe in culinary.get("preparations",[]):
		var id := String(recipe.station)
		if not preparations.has(id):
			preparations[id] = []
		preparations[id].append(recipe)
		if not sources.has(recipe.output):
			sources[recipe.output] = id
		for material in recipe.ingredients:
			if not uses.has(material):
				uses[material] = []
			if not uses[material].has(recipe):
				uses[material].append(recipe)
		if id=="cookpot":
			_pot_formulas[_ingredients_key(recipe.ingredients)] = recipe.output

	for zone: Dictionary in fisheries.zones.values():
		for gear in ["rod","net","pot"]:
			for fish: String in zone.get(gear,{}):
				if fish_dishes.has(fish):
					continue
				for recipe in fire_recipes:
					if fish in recipe.ingredients:
						fish_dishes[fish] = recipe
						break
				if not fish_dishes.has(fish) and uses.has(fish):
					fish_dishes[fish] = uses[fish].front()

	var cook_data := _load_json("res://data/cookpot_recipes.json")
	for entry in cook_data.get("cookpot_recipes", []):
		cookpot_recipes.append(entry)
	cookpot_recipes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("priority", 0)) > int(b.get("priority", 0))
	)

	var furnace_data := _load_json("res://data/furnace_recipes.json")
	for entry in furnace_data.get("furnace_recipes", []):
		furnace_recipes.append(entry)

func get_item(item_id: String) -> Dictionary:
	return items.get(item_id, {})

func get_item_name(item_id: String) -> String:
	var d := get_item(item_id)
	return String(d.get("name", item_id))

func is_sellable(item_id: String) -> bool:
	return bool(get_item(item_id).get("sellable", false))

func get_sell_price(item_id: String, quality: int = 0) -> int:
	if not is_sellable(item_id):
		return 0
	var base := int(get_item(item_id).get("sell_price", 0))
	return roundi(base * SoilRules.PRICES[clampi(quality,0,3)] / 100.0)

func slot_price(slot: Dictionary) -> int:
	return get_sell_price(slot.id, int(slot.get("quality",0)))

func get_max_stack(item_id: String) -> int:
	return int(get_item(item_id).get("max_stack", 99))

func get_crop(crop_id: String) -> Dictionary:
	return crops.get(crop_id, {})

func is_crop_in_season(crop_id: String, season: String) -> bool:
	var cdef := get_crop(crop_id)
	if cdef.is_empty():
		return true
	var seasons: Array = cdef.get("seasons", [])
	return seasons.is_empty() or seasons.has(season)

func format_crop_seasons(crop_id: String) -> String:
	var cdef := get_crop(crop_id)
	var seasons: Array = cdef.get("seasons", [])
	var names: Array[String] = []
	for s in seasons:
		names.append(String(SEASON_NAMES.get(String(s), String(s))))
	return "/".join(names)

func seasonal_crops(season: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for c in crops.values():
		if c.seasons.has(season):
			result.append(c)
	return result

func random_seasonal_seed(season: String) -> String:
	var choices := seasonal_crops(season)
	return String(choices.pick_random().seed_id) if not choices.is_empty() else "wheat_seed"

func get_biome(biome_id: String) -> Dictionary:
	return biomes.get(biome_id, {})

func get_recipe_for_structure(structure_id: String) -> Dictionary:
	for r in recipes:
		if r.get("output", "") == structure_id:
			return r
	return {}

## 统一计算三级自动洒水器覆盖坐标偏移（3×3 / 4×4 / 5×5），供浇灌结算与网格预览共用
func get_sprinkler_offsets(item_id: String) -> Array[Vector2i]:
	var res: Array[Vector2i] = []
	var def := get_item(item_id)
	var sz := int(def.get("sprinkler_size", 0))
	if sz <= 0:
		return res
	var min_o := -1
	var max_o := 1
	if sz == 3:
		min_o = -1
		max_o = 1 # 3x3 = 9 格
	elif sz == 4:
		min_o = -1
		max_o = 2 # 4x4 = 16 格
	elif sz == 5:
		min_o = -2
		max_o = 2 # 5x5 = 25 格
	for dy in range(min_o, max_o + 1):
		for dx in range(min_o, max_o + 1):
			res.append(Vector2i(dx, dy))
	return res

func can_put_in_cookpot(item_id: String) -> bool:
	var d := get_item(item_id)
	return bool(d.get("can_cookpot", false)) and not d.get("cook_tags",{}).has("inedible")

func _ingredients_key(ingredient_ids: Array) -> String:
	var sorted := PackedStringArray(ingredient_ids)
	sorted.sort()
	return "|".join(sorted)

## 四格烹饪锅判定：支持 2、3 或 4 格食材；符合食谱返回对应料理 ID，否则返回失败料理 wet_goop（奇怪的糊糊）
func evaluate_cookpot(ingredient_ids: Array) -> String:
	var count := ingredient_ids.size()
	if count < 2:
		return ""

	if count>4:
		return ""
	var key := _ingredients_key(ingredient_ids)
	if _pot_formulas.has(key):
		return _pot_formulas[key]
	var tag_sums := {}
	var distinct := {}
	for raw_id in ingredient_ids:
		var iid := String(raw_id)
		distinct[iid] = true
		var idef := get_item(iid)
		var tags: Dictionary = idef.get("cook_tags", {})
		for tk in tags.keys():
			tag_sums[tk] = float(tag_sums.get(tk, 0.0)) + float(tags[tk])

	for recipe in cookpot_recipes:
		if count < int(recipe.get("min_slots", 2)):
			continue
		if bool(recipe.get("forbid_inedible", true)) and float(tag_sums.get("inedible", 0.0)) > 0.0:
			continue
		if bool(recipe.get("forbid_meat", false)) and float(tag_sums.get("meat", 0.0)) > 0.0:
			continue
		if bool(recipe.get("require_second_distinct", false)) and distinct.size() < 2:
			continue

		var min_tags: Dictionary = recipe.get("min_tags", {})
		var all_min_met := true
		for req_tag in min_tags.keys():
			if float(tag_sums.get(req_tag, 0.0)) < float(min_tags[req_tag]) - 0.001:
				all_min_met = false
				break
		if not all_min_met:
			continue

		var any_tags: Array = recipe.get("any_tags", [])
		if not any_tags.is_empty():
			var any_ok := false
			# 确保配菜标签不是仅由单一主料自身兼任（例如纯生肉×2没有果蔬时不能算肉丸）
			for at in any_tags:
				if float(tag_sums.get(String(at), 0.0)) > 0.0:
					any_ok = true
					break
			if not any_ok:
				continue

		return String(recipe["output"])

	return "wet_goop"
