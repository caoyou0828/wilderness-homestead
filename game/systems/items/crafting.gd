extends RefCounted
## 制作只依赖配方表、背包和当前站点。一次点击先计算实际份数，再统一扣料和入包。
const Inventory := preload("res://systems/items/inventory.gd")
var bag: Inventory

func _init(inventory: Inventory) -> void:
	bag = inventory

func can_craft(recipe: Dictionary, nearby_stations: Dictionary) -> bool:
	return available_batches(recipe, nearby_stations, bag.counts(), 1) > 0

static func available_batches(recipe: Dictionary, stations: Dictionary, totals: Dictionary, requested: int) -> int:
	var output := String(recipe.get("output", ""))
	if ItemDB.get_item(output).is_empty() or int(recipe.get("count", 1)) <= 0:
		return 0
	var batches := maxi(0, requested)
	if ItemDB.get_max_stack(output) <= 1:
		batches = mini(1, batches)
	if DevMode.is_free_craft():
		return batches
	var station := String(recipe.get("station", "hand"))
	if station != "hand" and not stations.get(station, false):
		return 0
	return Inventory.batch_limit(recipe.get("ingredients", {}), totals, batches)

func craft_recipe(recipe: Dictionary, nearby_stations: Dictionary, times: int = 1) -> bool:
	var batches := available_batches(recipe, nearby_stations, bag.counts(), times)
	if batches <= 0:
		SfxManager.play("error")
		return false
	var output := String(recipe.output)
	var total := int(recipe.get("count", 1)) * batches
	var ingredients: Dictionary = recipe.get("ingredients", {})
	if not DevMode.is_free_craft():
		bag.consume_materials(ingredients, batches)
	var extra := bag.add_or_drop(output, total)
	var message := "制作成功：%s ×%d" % [ItemDB.get_item_name(output), total]
	if extra > 0:
		message += "（背包已满，%d 个放在脚边）" % extra
	EventBus.inventory_changed.emit()
	SfxManager.play("craft")
	EventBus.toast_requested.emit(message, Color("#81c784"))
	return true
