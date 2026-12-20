extends RefCounted
## 货摊交易与隔夜出货结算。价格、每包数量、每日上限和升级前置来自 shop.json。
signal gold_changed

const Inventory := preload("res://systems/items/inventory.gd")
const SHIPPING_SLOTS := 16
var bag: Inventory
var gold := 50
var shipping_bin := []
var purchased_upgrades: Array
var daily_shop_counts := {}

func _init(inventory: Inventory, upgrades: Array) -> void:
	bag = inventory
	purchased_upgrades = upgrades

func add_gold(amount: int) -> void:
	gold = maxi(0, gold + amount)
	gold_changed.emit()

func settle_shipping() -> int:
	daily_shop_counts.clear()
	var income := 0
	for index in shipping_bin.size():
		var slot = shipping_bin[index]
		if slot != null:
			income += ItemDB.slot_price(slot) * int(slot.count)
			shipping_bin[index] = null
	if income > 0:
		add_gold(income)
		SfxManager.play("coin")
	return income

func buy_upgrade(entry: Dictionary) -> void:
	var upgrade := String(entry.upgrade_id)
	var required := String(entry.get("requires_upgrade", ""))
	var price := int(entry.price)
	if not required.is_empty() and not purchased_upgrades.has(required):
		return
	if price < 0 or gold < price or purchased_upgrades.has(upgrade):
		return
	purchased_upgrades.append(upgrade)
	bag.ensure_inventory_size()
	add_gold(-price)
	SfxManager.play("coin")
	EventBus.inventory_changed.emit()
	EventBus.toast_requested.emit("购买成功：%s！" % entry.name, Color("#ffd54f"))

func ship_delivered() -> bool:
	return TimeManager.time_of_day * 1440.0 >= TimeManager.DELIVERY_MINUTE

func buy(entry: Dictionary, requested: int) -> bool:
	if entry.get("delivery",false) and (not ship_delivered() or GameManager.world_node.generator.island == null):
		return false
	var offer := String(entry.id)
	var item := String(entry.item_id)
	var price := int(entry.price)
	var per_pack := int(entry.get("count", 1))
	if price < 0 or per_pack <= 0 or ItemDB.get_item(item).is_empty():
		return false
	var limit := int(entry.get("daily_limit", 0))
	var bought := int(daily_shop_counts.get(offer, 0))
	var packs := mini(requested, gold / price) if price > 0 else requested
	if limit > 0:
		packs = mini(packs, limit - bought)
	if packs <= 0:
		return false
	var amount := packs * per_pack
	var rem := bag.add_or_drop(item, amount)
	if limit > 0:
		daily_shop_counts[offer] = bought + packs
	add_gold(-price * packs)
	EventBus.inventory_changed.emit()
	SfxManager.play("coin")
	if packs > 1 or rem > 0:
		var message := "购入：%s ×%d（-%d 金）" % [ItemDB.get_item_name(item), amount, packs * price]
		if rem > 0:
			message += " · %d 个放在脚边" % rem
		EventBus.toast_requested.emit(message, Color("#ffd54f"))
	return true

func sell(idx: int, sell_all: bool) -> void:
	var slot = bag.inventory[idx]
	if slot == null:
		return
	var item_id := String(slot["id"])
	if not ItemDB.is_sellable(item_id):
		SfxManager.play("error")
		EventBus.toast_requested.emit("【%s】属于工具/防具/建筑等特殊物品，不可出售！" % ItemDB.get_item_name(item_id), Color("#ef5350"))
		return
	var unit_price := ItemDB.slot_price(slot)
	var qty := int(slot["count"]) if sell_all else 1
	var earned := unit_price * qty
	slot["count"] -= qty
	if int(slot["count"]) <= 0:
		bag.inventory[idx] = null
	add_gold(earned)
	SfxManager.play("coin")
	EventBus.inventory_changed.emit()
	EventBus.toast_requested.emit("售出 %s ×%d，获得 +%d 金币" % [ItemDB.get_item_name(item_id), qty, earned], Color("#ffd54f"))
