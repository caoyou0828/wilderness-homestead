extends RefCounted
## 制作只依赖配方表、背包（及附近联动木箱）和当前站点。一次点击先计算实际份数，再统一扣料和入包。
const Inventory := preload("res://systems/items/inventory.gd")
var bag: Inventory

func _init(inventory: Inventory) -> void:
	bag = inventory

static func combined_counts(bag_counts: Dictionary, extra_containers: Array = []) -> Dictionary:
	var totals := bag_counts.duplicate()
	for arr in extra_containers:
		for item in arr:
			if item != null:
				totals[item.id] = int(totals.get(item.id, 0)) + int(item.count)
	return totals

func can_craft(recipe: Dictionary, nearby_stations: Dictionary, extra_containers: Array = []) -> bool:
	return available_batches(recipe, nearby_stations, combined_counts(bag.counts(), extra_containers), 1) > 0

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

func _consume_from_extra(extra_containers: Array, item_id: String, need: int) -> void:
	var rem := need
	for arr in extra_containers:
		if rem <= 0:
			break
		for i in range(arr.size() - 1, -1, -1):
			var slot = arr[i]
			if slot != null and String(slot["id"]) == item_id:
				var take := mini(int(slot["count"]), rem)
				slot["count"] = int(slot["count"]) - take
				rem -= take
				if int(slot["count"]) <= 0:
					arr[i] = null
				if rem <= 0:
					break

func craft_recipe(recipe: Dictionary, nearby_stations: Dictionary, times: int = 1, extra_containers: Array = []) -> bool:
	var totals := combined_counts(bag.counts(), extra_containers)
	var batches := available_batches(recipe, nearby_stations, totals, times)
	if batches <= 0:
		SfxManager.play("error")
		return false
	var output := String(recipe.output)
	var total := int(recipe.get("count", 1)) * batches
	var ingredients: Dictionary = recipe.get("ingredients", {})
	if not DevMode.is_free_craft():
		for id in ingredients:
			var need := int(ingredients[id]) * batches
			var in_bag := bag.count_item(String(id))
			var from_bag := mini(in_bag, need)
			if from_bag > 0:
				bag.remove_item(String(id), from_bag, false)
			var rem := need - from_bag
			if rem > 0:
				_consume_from_extra(extra_containers, String(id), rem)
	var extra := bag.add_or_drop(output, total)
	var message := "制作成功：%s ×%d" % [ItemDB.get_item_name(output), total]
	if extra > 0:
		message += "（背包已满，%d 个放在脚边）" % extra
	EventBus.inventory_changed.emit()
	SfxManager.play("craft")
	EventBus.toast_requested.emit(message, Color("#81c784"))
	return true
