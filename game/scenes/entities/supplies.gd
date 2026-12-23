extends RefCounted
## 丢弃、食用、治疗以及快捷补给选择。
var actor: FarmPlayer
var _salve_cooldown: float = 0.0

func _init(owner: FarmPlayer) -> void:
	actor = owner

func tick_cooldown(delta: float) -> void:
	_salve_cooldown = maxf(0.0, _salve_cooldown - delta)

func drop_selected_item(drop_all: bool = false) -> bool:
	var world = GameManager.world_node
	if world == null or world.ranch.flying or not actor.fishing.state.is_empty():
		return false
	var idx := GameManager.selected_slot
	var slot = GameManager.get_selected_item()
	if slot == null:
		return false
	actor.charged_tools.cancel()
	actor.primary_action.clear_input()
	if not actor.primary_action.pending.is_empty():
		actor.primary_action.interrupt()
	var qty := int(slot.get("count", 1)) if drop_all else 1
	var iid := String(slot["id"])
	var throw_dir := actor.facing.normalized() if actor.facing.length_squared() > 0.01 else Vector2.DOWN
	var drop_pos := actor.global_position + throw_dir * 22.0
	world.spawn_player_dropped_slot(drop_pos, slot, qty, throw_dir)
	GameManager.consume_slot(idx, qty)
	SfxManager.play("ui_click")
	EventBus.floating_text_requested.emit(actor.global_position + Vector2(0, -24), "丢弃 %s ×%d" % [ItemDB.get_item_name(iid), qty], Color("#cfd8dc"))
	return true

func consume_food_at_slot(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= GameManager.inventory.size():
		return false
	var slot = GameManager.inventory[slot_idx]
	if slot == null:
		return false
	var item_id := String(slot["id"])
	var idef := ItemDB.get_item(item_id)
	if String(idef.get("category", "")) != "food":
		return false
	if GameManager.hunger >= GameManager.max_hunger - 0.5 and float(idef.get("hp", 0)) <= 0.0 and not idef.has("buff"):
		EventBus.toast_requested.emit("现在已经很饱了。", Color("#fff59d"))
		return false
	actor.motion.play("eat", actor.facing, 0.4, item_id)
	var dh := float(idef.get("hunger", 0))
	var dhp := float(idef.get("hp", 0))
	var buff_id := String(idef.get("buff", ""))
	var buff_dur := float(idef.get("buff_duration", 0.0))
	GameManager.consume_slot(slot_idx, 1)
	if item_id == "garlic_roast":
		GameManager.active_buffs["garlic"] = 150
	GameManager.modify_stats(dhp, dh)
	if not buff_id.is_empty():
		GameManager.apply_food_buff(buff_id, buff_dur)
	SfxManager.play("eat")
	var label := "饱食%+d" % int(dh) if dhp <= 0.0 else ("+%d HP  饱食%+d" % [int(dhp), int(dh)])
	EventBus.floating_text_requested.emit(actor.global_position + Vector2(0, -24), label, Color("#aed581"))
	return true

func use_salve_at_slot(slot_idx: int) -> bool:
	if _salve_cooldown > 0.0:
		EventBus.toast_requested.emit("药膏冷却中（%.1f秒）" % _salve_cooldown, Color("#ffb74d"))
		return false
	if GameManager.hp >= GameManager.max_hp - 0.5:
		EventBus.toast_requested.emit("当前生命值已满。", Color("#81c784"))
		return false
	var slot = GameManager.inventory[slot_idx]
	if slot == null:
		return false
	var idef := ItemDB.get_item(String(slot["id"]))
	_salve_cooldown = float(idef.get("cooldown", 3.0))
	var heal := float(idef.get("hp", 35))
	GameManager.consume_slot(slot_idx, 1)
	GameManager.modify_stats(heal, 0.0)
	SfxManager.play("eat")
	EventBus.floating_text_requested.emit(actor.global_position + Vector2(0, -24), "+%d HP" % int(heal), Color("#69f0ae"))
	return true

func quick_heal() -> bool:
	if GameManager.world_node != null and GameManager.world_node.ranch.flying:
		return false
	if GameManager.hp >= GameManager.max_hp - 0.5:
		EventBus.toast_requested.emit("当前生命值已满。", Color("#81c784"))
		return false
	var salve_idx := -1
	var best_food_idx := -1
	var best_hp := 0.0
	for i in range(GameManager.inventory.size()):
		var s = GameManager.inventory[i]
		if s == null:
			continue
		var iid := String(s["id"])
		if iid == "herb_salve" and salve_idx < 0:
			salve_idx = i
		else:
			var def := ItemDB.get_item(iid)
			if String(def.get("category", "")) == "food":
				var hval := float(def.get("hp", 0))
				if hval > best_hp:
					best_hp = hval
					best_food_idx = i
	if salve_idx >= 0 and _salve_cooldown <= 0.0:
		return use_salve_at_slot(salve_idx)
	if best_food_idx >= 0:
		return consume_food_at_slot(best_food_idx)
	if salve_idx >= 0:
		return use_salve_at_slot(salve_idx)
	EventBus.toast_requested.emit("背包里没有草药回血膏或可回血食物。", Color("#ffb74d"))
	return false

func quick_eat() -> bool:
	if GameManager.world_node != null and GameManager.world_node.ranch.flying:
		return false
	if GameManager.hunger >= GameManager.max_hunger - 1.0:
		EventBus.toast_requested.emit("现在已经很饱了。", Color("#fff59d"))
		return false
	var deficit := GameManager.max_hunger - GameManager.hunger
	var best_idx := -1
	var best_score := -99999.0
	for i in range(GameManager.inventory.size()):
		var s = GameManager.inventory[i]
		if s == null:
			continue
		var def := ItemDB.get_item(String(s["id"]))
		if String(def.get("category", "")) != "food":
			continue
		var hval := float(def.get("hunger", 0))
		if hval <= 0.0:
			continue
		var has_buff := not String(def.get("buff", "")).is_empty()
		var wasted := maxf(0.0, hval - deficit)
		var score := minf(hval, deficit) - wasted * 0.45
		if has_buff and deficit < 55.0:
			score -= 22.0
		if float(s.get("age", 0.0)) >= 4.0:
			score += 10.0
		if score > best_score:
			best_score = score
			best_idx = i
	if best_idx >= 0:
		return consume_food_at_slot(best_idx)
	EventBus.toast_requested.emit("背包里没有可食用的干粮或料理。", Color("#ffb74d"))
	return false

func is_held_consumable_or_equip() -> bool:
	var slot = GameManager.get_selected_item()
	if slot == null:
		return false
	var iid := String(slot["id"])
	var cat := String(ItemDB.get_item(iid).get("category", ""))
	return cat in ["food", "equipment"] or iid == "herb_salve"

func use_held_context_item() -> bool:
	var slot = GameManager.get_selected_item()
	if slot == null:
		return false
	var item_id := String(slot["id"])
	var idef := ItemDB.get_item(item_id)
	var cat := String(idef.get("category", ""))
	if cat == "equipment":
		if GameManager.equip_from_inventory(GameManager.selected_slot):
			EventBus.toast_requested.emit("已穿戴：%s" % idef.get("name", item_id), Color("#81c784"))
		return true
	elif cat == "food":
		consume_food_at_slot(GameManager.selected_slot)
		return true
	elif item_id == "herb_salve":
		use_salve_at_slot(GameManager.selected_slot)
		return true
	return false
