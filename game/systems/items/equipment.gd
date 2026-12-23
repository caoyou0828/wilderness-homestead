extends RefCounted
## 装备、耐久、修补和料理增益。所需材料由共享背包扣除。
const Inventory := preload("res://systems/items/inventory.gd")
const EQUIP_SLOTS := ["hat", "shirt", "pants", "boots", "cloak", "ring"]
var equipment := {}
var active_buffs := {}
var bag: Inventory

func _init(inventory: Inventory) -> void:
	bag = inventory

func tick(delta: float) -> void:
	if active_buffs.is_empty():
		return
	var expired: Array[String] = []
	for bid in active_buffs.keys():
		var left := float(active_buffs[bid]) - delta
		if left <= 0.0:
			expired.append(String(bid))
		else:
			active_buffs[bid] = left
	for e in expired:
		active_buffs.erase(e)

func equip_from_inventory(inv_idx: int) -> bool:
	if inv_idx < 0 or inv_idx >= bag.inventory.size():
		return false
	var slot = bag.inventory[inv_idx]
	if slot == null:
		return false
	var idef := ItemDB.get_item(String(slot["id"]))
	if String(idef.get("category", "")) != "equipment":
		return false
	var eslot := String(idef.get("equip_slot", ""))
	if not EQUIP_SLOTS.has(eslot):
		return false

	var prev = equipment.get(eslot, null)
	equipment[eslot] = slot
	bag.inventory[inv_idx] = prev
	SfxManager.play("equip")
	EventBus.equipment_changed.emit()
	EventBus.inventory_changed.emit()
	return true

func unequip_to_inventory(eslot: String, target_inv_idx: int = -1) -> bool:
	var cur = equipment.get(eslot, null)
	if cur == null:
		return false
	if target_inv_idx >= 0 and target_inv_idx < bag.inventory.size():
		if bag.inventory[target_inv_idx] == null:
			bag.inventory[target_inv_idx] = cur
			equipment[eslot] = null
			SfxManager.play("equip")
			EventBus.equipment_changed.emit()
			EventBus.inventory_changed.emit()
			return true
		else:
			var other = bag.inventory[target_inv_idx]
			var odef := ItemDB.get_item(String(other["id"]))
			if String(odef.get("equip_slot", "")) == eslot:
				equipment[eslot] = other
				bag.inventory[target_inv_idx] = cur
				SfxManager.play("equip")
				EventBus.equipment_changed.emit()
				EventBus.inventory_changed.emit()
				return true

	for i in range(bag.inventory.size()):
		if bag.inventory[i] == null:
			bag.inventory[i] = cur
			equipment[eslot] = null
			SfxManager.play("equip")
			EventBus.equipment_changed.emit()
			EventBus.inventory_changed.emit()
			return true

	SfxManager.play("error")
	EventBus.toast_requested.emit("背包已满，无法卸下装备！", Color("#ef5350"))
	return false

func get_equip_totals() -> Dictionary:
	var totals := {
		"defense": 0,
		"speed_bonus": 0.0,
		"warmth": 0,
		"coolness": 0,
		"glow_radius": 0.0,
		"hunger_save": 0.0
	}
	for s in EQUIP_SLOTS:
		var item = equipment.get(s, null)
		if item == null:
			continue
		var def := ItemDB.get_item(String(item["id"]))
		totals["defense"] += int(def.get("defense", 0))
		totals["speed_bonus"] += float(def.get("speed_bonus", 0.0))
		totals["warmth"] += int(def.get("warmth", 0))
		totals["coolness"] += int(def.get("coolness", 0))
		totals["glow_radius"] = maxf(float(totals["glow_radius"]), float(def.get("glow_radius", 0.0)))
		totals["hunger_save"] += float(def.get("hunger_save", 0.0))

	# 叠加料理 Buff
	if active_buffs.has("speed"):
		totals["speed_bonus"] += 0.15
	if active_buffs.has("feast"):
		totals["speed_bonus"] += 0.15
	if active_buffs.has("cat_rest"):
		totals["hunger_save"] += 0.15
	if active_buffs.has("hunger_save"):
		totals["hunger_save"] = minf(0.75, float(totals["hunger_save"]) + 0.50)
		totals["warmth"] += 25
	if active_buffs.has("warm"):
		totals["warmth"] += 30
	if active_buffs.has("cool"):
		totals["coolness"] += 35
	if active_buffs.has("seaglow"):
		totals["glow_radius"] = maxf(4.5,float(totals["glow_radius"]))

	return totals

func get_damage_multiplier() -> float:
	return 1.25 if active_buffs.has("feast") else 1.0

func apply_food_buff(buff_id: String, duration: float) -> void:
	if buff_id.is_empty() or duration <= 0.0:
		return
	active_buffs[buff_id] = maxf(float(active_buffs.get(buff_id, 0.0)), duration)
	var bname := "增益"
	match buff_id:
		"speed": bname = "轻盈疾步 (+15%移速)"
		"hunger_save": bname = "饱腹暖胃 (饱食消耗减半)"
		"feast": bname = "猎人盛宴 (+25%伤害, +15%移速)"
		"warm": bname = "冬日暖身 (+30保暖)"
		"cool": bname = "清爽消暑 (+35消暑)"
		"seaglow": bname = "海萤微光（照亮 4.5 格）"
		"angler": bname = "钓手专注（等待缩短三成，收竿多 0.8 秒）"
	EventBus.toast_requested.emit("获得%s · 剩余 %.0f 秒" % [bname, active_buffs[buff_id]], Color("#80deea"))

func get_active_buffs_text() -> String:
	if active_buffs.is_empty():
		return ""
	var tags: Array[String] = []
	for bid in active_buffs.keys():
		var sec := int(ceil(float(active_buffs[bid])))
		match String(bid):
			"speed": tags.append("疾步 %ds" % sec)
			"hunger_save": tags.append("耐饿 %ds" % sec)
			"feast": tags.append("盛宴 %ds" % sec)
			"warm": tags.append("暖身 %ds" % sec)
			"cool": tags.append("消暑 %ds" % sec)
			"seaglow": tags.append("海萤 %ds" % sec)
			"angler": tags.append("垂钓 %ds" % sec)
	return " | ".join(tags)

func damage_tool_in_slot(slot_idx: int, amount: int = 1) -> void:
	if DevMode.is_infinite_durability():
		return
	if slot_idx < 0 or slot_idx >= bag.inventory.size():
		return
	var slot = bag.inventory[slot_idx]
	if slot == null or not slot.has("durability"):
		return
	var cur := int(slot["durability"])
	if cur <= 0:
		return
	slot["durability"] = maxi(0, cur - amount)
	if int(slot["durability"]) <= 0:
		var broken_name := ItemDB.get_item_name(String(slot["id"]))
		SfxManager.play("error")
		EventBus.toast_requested.emit("【%s】耐久耗尽已破损！可带到【铁砧修补台】修补恢复。" % broken_name, Color("#ef5350"))
	elif int(slot["durability"]) == 5:
		EventBus.toast_requested.emit("提示：【%s】耐久度仅剩 5 点，快要破损了！" % ItemDB.get_item_name(String(slot["id"])), Color("#ffcc80"))
	EventBus.inventory_changed.emit()

func is_tool_broken(slot: Variant) -> bool:
	return slot != null and typeof(slot) == TYPE_DICTIONARY and slot.has("durability") and int(slot["durability"]) <= 0

func get_repair_cost(slot: Dictionary) -> Dictionary:
	if slot.is_empty() or not slot.has("durability"):
		return {}
	var item_id := String(slot["id"])
	var def := ItemDB.get_item(item_id)
	var max_d := int(def.get("durability", 0))
	var cur_d := int(slot["durability"])
	if max_d <= 0 or cur_d >= max_d:
		return {}
	var cost := {}
	if item_id.begins_with("diamond_"):
		cost = {"gold_ingot": 1, "iron_ingot": 1}
	elif item_id.begins_with("gold_"):
		cost = {"gold_ingot": 1}
	elif item_id.begins_with("iron_"):
		cost = {"iron_ingot": 1}
	elif item_id.begins_with("copper_"):
		cost = {"copper_ingot": 1}
	elif item_id in ["fang_spear", "venom_spear"]:
		cost = {"iron_ingot": 1, "wood": 2}
	elif item_id == "cast_net":
		cost = {"rope": 1, "stone": 1}
	elif item_id == "hardwood_rod":
		cost = {"hardwood": 1, "rope": 1}
	elif item_id.begins_with("stone_") or item_id == "sickle":
		cost = {"stone": 2}
	else:
		cost = {"wood": 2, "rope": 1}
	var damaged_ratio := float(max_d - cur_d) / float(max_d)
	if damaged_ratio < 0.5:
		for k in cost.keys():
			cost[k] = maxi(1, int(cost[k]) / 2)
	return cost

func repair_many(indices: Array[int]) -> void:
	var fixed := 0
	for index in indices:
		if repair_inventory_slot(index, false):
			fixed += 1
	if fixed == 0:
		SfxManager.play("error")
		EventBus.toast_requested.emit("背包内修补材料不足。", Color("#ffb74d"))
		return
	SfxManager.play("craft")
	EventBus.inventory_changed.emit()
	EventBus.toast_requested.emit("已修补 %d / %d 件装备。" % [fixed, indices.size()], Color("#81c784"))

func repair_inventory_slot(slot_idx: int, notify: bool = true) -> bool:
	if slot_idx < 0 or slot_idx >= bag.inventory.size():
		return false
	var slot = bag.inventory[slot_idx]
	if slot == null or not slot.has("durability"):
		return false
	var def := ItemDB.get_item(String(slot["id"]))
	var max_d := int(def.get("durability", 0))
	if max_d <= 0 or int(slot["durability"]) >= max_d:
		return false
	var cost := get_repair_cost(slot)
	if not bag.has_ingredients(cost):
		if notify:
			SfxManager.play("error")
		return false
	bag.consume_materials(cost, 1)
	slot["durability"] = max_d
	if not notify:
		return true
	SfxManager.play("craft")
	EventBus.inventory_changed.emit()
	EventBus.toast_requested.emit("已修补【%s】，耐久已恢复至 %d/%d！" % [def.get("name", slot["id"]), max_d, max_d], Color("#81c784"))
	return true
