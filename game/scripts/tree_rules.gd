extends RefCounted
## 林分按世界坐标确定。同一片林子可以跨过区块边界，栽培树则优先沿用自己的种类。
const GROVE_SIZE := 16
const FOREST := [
	["青松林","pine"], ["糖枫林","maple"], ["橡树林","oak"], ["白桦林","birch"],
	["板栗林","chestnut"], ["樱桃林","cherry"], ["秋梨林","pear"],
	["松桦混交林","pine","birch","pine","birch","maple"],
	["橡栗混交林","oak","chestnut","oak","chestnut","apple"],
	["落叶混交林","maple","birch","oak","chestnut"],
	["野果混交林","apple","pear","cherry","oak","peach"],
	["暖地果林","mandarin","peach","mandarin","apple"]
]
const EDGE := [
	["苹果林","apple"], ["秋梨林","pear"], ["青松林","pine"], ["樱桃林","cherry"],
	["暖地果林","mandarin","peach","apple"], ["野果混交林","cherry","pear","peach","apple"],
	["林缘疏林","oak","maple","birch","pine","mandarin"]
]

static func grove(tile: Vector2i, biome: String, world_seed: int) -> Array:
	var choices := FOREST if biome == "deep_forest" else EDGE
	var grid := Vector2i(floori(float(tile.x)/GROVE_SIZE),floori(float(tile.y)/GROVE_SIZE))
	var nearest := INF
	var tag := 0
	# 抖动林心并弯曲边缘，纯林核心只选一个树种，混交林按各自的配比逐株分配。
	var point := Vector2(tile) + Vector2(sin(tile.y*0.31),cos(tile.x*0.26))*1.6
	for y in range(grid.y-1,grid.y+2):
		for x in range(grid.x-1,grid.x+2):
			var h := hash(Vector3i(x,y,world_seed ^ 0x6d41))
			var center := Vector2(x,y)*GROVE_SIZE + Vector2(3+posmod(h,11),3+posmod(h>>8,11))
			var distance := point.distance_squared_to(center)
			if distance < nearest:
				tag = posmod(h>>16,choices.size())
				nearest = distance
	return choices[tag]

static func wild_species(tile: Vector2i, biome: String, world_seed: int) -> String:
	var stand := grove(tile,biome,world_seed)
	var roll := hash(Vector3i(tile.x,tile.y,world_seed ^ 0x7b19))
	return stand[1 + posmod(roll,stand.size()-1)]

static func ripe(species: String, tree: Dictionary) -> bool:
	if tree.get("type") != "tree":
		return false
	var profile: Dictionary = ItemDB.trees[species]
	return TimeManager.get_season() in profile.seasons and remaining(profile,tree) == 0

static func remaining(profile: Dictionary, tree: Dictionary) -> int:
	return maxi(0,int(tree.get("picked_day",-100)) + int(profile.interval) - TimeManager.day)

static func seasons(profile: Dictionary) -> String:
	if profile.seasons.size() == 4:
		return "四季"
	var names := ""
	for season in profile.seasons:
		names += String(ItemDB.SEASON_NAMES[season]).left(1)
	return names

static func status(species: String, tree: Dictionary) -> String:
	var profile: Dictionary = ItemDB.trees[species]
	if tree.type == "tree_sapling":
		var days := maxi(0,int(tree.get("growth", profile.growth)) - int(tree.get("grow_days",0)))
		return ("冬季休眠 · " if TimeManager.get_season()=="winter" else "") + "还需 %d 个生长日" % days
	var product := ItemDB.get_item_name(profile.product)
	if ripe(species,tree):
		return "[E] 采收%s ×%d" % [product,int(profile.amount)]
	if TimeManager.get_season() in profile.seasons:
		return "还需 %d 天可采%s" % [remaining(profile,tree),product]
	return "%s产%s" % [seasons(profile),product]

static func inspect(species: String, tree: Dictionary, stand: String) -> Dictionary:
	var profile: Dictionary = ItemDB.trees[species]
	var sapling: bool = tree.type == "tree_sapling"
	var name := String(profile.name) + ("苗" if sapling else "")
	var source := "自栽" if tree.get("planted",false) else stand
	var tip := status(species,tree)
	if not sapling:
		tip += " · %s每 %d 天一收" % [seasons(profile),int(profile.interval)]
		var drops := "木头 ×%d～%d" % [int(profile.wood[0]),int(profile.wood[1])]
		for id in profile.timber:
			drops += "、" + ItemDB.get_item_name(id)
		tip += "\n斧伐 · " + drops + "和树种"
	return {"title":name+" · "+source, "detail":tip, "hp_ratio":float(tree.hp)/maxi(1,tree.max_hp)}
