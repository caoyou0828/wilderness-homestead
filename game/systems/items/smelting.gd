extends RefCounted
## 只处理燃料和冶炼任务。配方来自 ItemDB.furnace_recipes，领取沿用 KitchenRules 的加工任务格式。
const Inventory := preload("res://systems/items/inventory.gd")
const MAX_FUEL := 240.0
const REFILL_LIMIT := 235.0
var bag: Inventory

func _init(inventory: Inventory) -> void:
	bag = inventory

func add_fuel(station: Dictionary, fuel_item_id: String) -> bool:
	var idef := ItemDB.get_item(fuel_item_id)
	if not idef.has("fuel_value"):
		return false
	var cur_f := float(station.get("fuel", 0.0))
	if cur_f >= REFILL_LIMIT:
		EventBus.toast_requested.emit("石制熔炉的炉火已经非常旺盛了！", Color("#ffcc80"))
		return false
	if not bag.remove_item(fuel_item_id, 1):
		return false
	station["fuel"] = minf(MAX_FUEL, cur_f + float(idef["fuel_value"]))
	SfxManager.play("craft")
	return true

func start(station: Dictionary, frec: Dictionary, times: int) -> bool:
	if station.has("job"):
		return false
	var out_id := String(frec["output"])
	var out_cnt := int(frec.get("count", 1))
	var fcost := float(frec.get("fuel_cost", 20.0))
	var unit_mins := int(frec.get("minutes", 24))
	var ings: Dictionary = frec.get("ingredients", {})
	var fuel := float(station.get("fuel", 0.0))
	var requested := mini(times, floori(fuel / fcost)) if fcost > 0.0 else times
	var done := bag.material_limit(ings, requested)

	if done <= 0:
		return false
	bag.consume_materials(ings, done)
	station["fuel"] = maxf(0.0, fuel - fcost * done)
	station["job"] = KitchenRules.job_for(out_id,done*out_cnt,KitchenRules.furnace_duration(unit_mins,done))
	EventBus.inventory_changed.emit()
	SfxManager.play("craft")
	EventBus.toast_requested.emit("已投入烧炼：%s ×%d（合上面板后自动冶炼，完成后按 E 领取）" % [ItemDB.get_item_name(out_id), done * out_cnt], Color("#ffe082"))
	return true
