extends RefCounted
## 分派主操作并管理动作开始到命中的时序。近战与射击由 combat 结算。
var actor: FarmPlayer
var pending := {}
var cooldown := 0.0
var holding := false

func _init(owner: FarmPlayer) -> void:
	actor = owner

func reset() -> void:
	pending = {}
	holding = false

func tick_cooldown(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)

func perform_primary_action(mpos: Vector2) -> void:
	if GameManager.world_node!=null and GameManager.world_node.ranch.flying:
		return
	if cooldown > 0.0 or actor.movement.dash_remaining > 0.0 or GameManager.world_node == null:
		return
	var world = GameManager.world_node
	if mpos.distance_to(actor.global_position) > 2.0:
		actor.facing = (mpos - actor.global_position).normalized()

	var slot = GameManager.get_selected_item()
	var item_id := String(slot["id"]) if slot != null else ""
	var idef := ItemDB.get_item(item_id) if not item_id.is_empty() else {}
	var cat := String(idef.get("category", ""))
	var tool_type := String(idef.get("tool_type", ""))
	var target_tile := actor.get_target_tile(mpos)

	if world.on_expedition and (cat in ["structure","seed"] or idef.has("fertility_bonus") or tool_type in ["watering_can","hoe"]):
		holding=false
		EventBus.toast_requested.emit("请回到地表再耕种或建造。",Color("#ffcc80"))
		return

	if cat == "structure":
		if world.place_structure(target_tile.x, target_tile.y, item_id):
			actor.motion.play("place",actor.facing,0.25)
			GameManager.consume_slot(GameManager.selected_slot, 1)
			cooldown = 0.18
		else:
			if world.in_interior and item_id in ["farmhouse", "campfire", "sprinkler_t1", "sprinkler_t2", "sprinkler_t3", "tent"]:
				EventBus.toast_requested.emit("该设施只能放置在室外区域！", Color("#ffb74d"))
				holding = false
			elif item_id == "trap" and (world.in_interior or not world.has_nearby_prop(target_tile.x, target_tile.y, "rabbit_burrow", 3.5)):
				EventBus.toast_requested.emit("捕兔笼必须放在野外草原的野兔洞附近（3.5 格内）！", Color("#ffb74d"))
				holding = false
			cooldown = 0.25
		return

	if idef.has("fertility_bonus"):
		holding = false
		if world.fertilize(target_tile.x,target_tile.y,item_id):
			GameManager.consume_slot(GameManager.selected_slot,1)
			actor.motion.play("plant",actor.facing,0.25)
		cooldown = 0.22
		return

	if cat == "seed":
		if world.plant_seed(target_tile.x, target_tile.y, item_id):
			actor.motion.play("plant",actor.facing,0.26)
			GameManager.consume_slot(GameManager.selected_slot, 1)
		else:
			holding = false
		cooldown = 0.16
		return

	# 命中时按动作开始时的格子与物品实例结算一次。
	if GameManager.is_tool_broken(slot):
		SfxManager.play("error")
		EventBus.toast_requested.emit("【%s】已破损（0 耐久），请先到【铁砧修补台】修补恢复！" % idef.get("name", item_id), Color("#ef5350"))
		holding = false
		cooldown = 0.25
		return
	if tool_type == "fishing_rod":
		holding = false
		var cast_tile: Vector2i = world.world_to_tile(mpos)
		actor.fishing.press(world,actor,cast_tile)
		return
	if tool_type=="bow" and world.ranch.ride_id()=="ox":
		world.ranch.say("驮牛上不能骑射，请下骑或换马。")
		return
	if tool_type in ["axe","pickaxe","hoe","sickle","weapon","watering_can","bow"]:
		if tool_type == "bow" and world.in_interior:
			return
		var duration := 0.48 if tool_type == "bow" else 0.38
		var action := tool_type
		if tool_type == "watering_can":
			if is_water_nearby(target_tile):
				action = "refill"
			elif int(slot.get("water",0)) <= 0:
				SfxManager.play("error")
				EventBus.toast_requested.emit("水壶空了！靠近池塘或水边左键装水。",Color("#ffb74d"))
				holding = false
				cooldown = 0.25
				return
		cooldown = duration
		actor.motion.play(action,actor.facing,duration,item_id)
		pending = {"slot":slot, "index":GameManager.selected_slot, "tile":target_tile,
			"aim":actor.facing, "mouse":mpos, "remaining":duration*0.35,
			"interior":world.in_interior, "origin":actor.global_position}
		return
	if start_hand_gather(target_tile):
		return
	cooldown = 0.38
	actor.combat.punch()

func start_hand_gather(target_tile: Vector2i) -> bool:
	var world = GameManager.world_node
	if world == null or world.in_interior:
		return false
	var dur: float = world.can_hand_gather(target_tile.x, target_tile.y)
	if dur <= 0.0:
		return false
	cooldown = dur + 0.05
	actor.motion.play("pick", actor.facing, dur)
	world.shake_gather_target(target_tile.x, target_tile.y)
	SfxManager.play("swing", 0.14, -7.0)
	pending = {
		"action": "gather",
		"slot": GameManager.get_selected_item(),
		"index": GameManager.selected_slot,
		"tile": target_tile,
		"aim": actor.facing,
		"remaining": dur,
		"duration": dur,
		"mid_shook": false,
		"interior": world.in_interior,
		"origin": actor.global_position
	}
	return true

func update_strike(delta: float) -> void:
	if pending.is_empty():
		return
	var world = GameManager.world_node
	var slot = GameManager.get_selected_item()
	if GameManager.selected_slot != pending.index or not is_same(slot,pending.slot) or world.in_interior != pending.interior or actor.global_position.distance_to(pending.origin)>36.0:
		pending = {}
		actor.motion.cancel()
		return
	pending.remaining -= delta
	if pending.get("action", "") == "gather" and not bool(pending.get("mid_shook", true)) and pending.remaining <= float(pending.duration) * 0.5:
		pending["mid_shook"] = true
		world.shake_gather_target(pending.tile.x, pending.tile.y)
	if pending.remaining > 0:
		return
	var target_tile: Vector2i = pending.tile
	if pending.get("action", "") == "gather":
		actor.facing = pending.aim
		pending = {}
		world.harvest_or_pick(target_tile.x, target_tile.y)
		return
	var mpos: Vector2 = pending.mouse
	actor.facing = pending.aim
	pending = {}
	var idef := ItemDB.get_item(slot.id)
	var tool_type := String(idef.get("tool_type",""))
	var cat := String(idef.get("category",""))
	if tool_type == "bow":
		if not world.in_interior and not actor.combat.shoot(idef, mpos):
			holding = false
		return
	if tool_type == "weapon":
		SfxManager.play("swing")
		var swung := actor.combat.strike_with_item(idef, 20)
		if not world.in_interior and String(world.get_prop_at(target_tile.x, target_tile.y).get("type", "")) == "wild_hive":
			if world.hit_prop(target_tile.x, target_tile.y, "weapon", int(round(float(idef.get("combat_damage", 20)) * GameManager.get_damage_multiplier())), 1):
				actor.on_action_impact(0.95)
				if not swung:
					actor.survival.spend_hunger(float(idef.get("hunger_cost", 0.9)))
					GameManager.damage_tool_in_slot(GameManager.selected_slot, 1)
		return

	if cat == "tool":
		var hcost := float(idef.get("hunger_cost", 0.9))
		match tool_type:
			"axe", "pickaxe":
				var prop: Dictionary = world.get_prop_at(target_tile.x, target_tile.y)
				if not prop.is_empty():
					var t_tier := int(idef.get("tool_tier", 1))
					if world.hit_prop(target_tile.x, target_tile.y, tool_type, int(idef.get("power", 25)), t_tier):
						actor.on_action_impact(0.95)
						actor.survival.spend_hunger(hcost)
						GameManager.damage_tool_in_slot(GameManager.selected_slot, 1)
					else:
						holding = false
					return
				if actor.combat.strike_with_item(idef, 10):
					return
				if world.dismantle_structure(target_tile.x, target_tile.y):
					actor.survival.spend_hunger(hcost * 0.5)
					GameManager.damage_tool_in_slot(GameManager.selected_slot, 1)
					holding = false
					return
			"hoe", "sickle":
				var acted: bool = world.harvest_or_pick(target_tile.x,target_tile.y,tool_type)
				if not acted and tool_type == "hoe":
					acted = world.till_tile(target_tile.x, target_tile.y)
				if acted:
					actor.survival.spend_hunger(hcost)
					GameManager.damage_tool_in_slot(GameManager.selected_slot, 1)
				return
			"watering_can":
				var max_w := int(idef.get("max_water", 12))
				if is_water_nearby(target_tile):
					slot["water"] = max_w
					SfxManager.play("water")
					EventBus.inventory_changed.emit()
					EventBus.toast_requested.emit("%s已装满清水（%d/%d）" % [idef.get("name", "水壶"), max_w, max_w], Color("#81d4fa"))
					holding = false
					return
				var cur_w := int(slot.get("water", 0))
				if not DevMode.is_infinite_durability() and cur_w <= 0:
					SfxManager.play("error")
					EventBus.toast_requested.emit("水壶空了！靠近池塘或水边左键装水。", Color("#ffb74d"))
					holding = false
					return
				if world.water_tile(target_tile.x, target_tile.y):
					if not DevMode.is_infinite_durability():
						slot["water"] = cur_w - 1
					actor.survival.spend_hunger(hcost)
					EventBus.inventory_changed.emit()
				return

func is_water_nearby(target_tile: Vector2i) -> bool:
	var world = GameManager.world_node
	if world.in_interior:
		return false
	if world.get_tile_type(target_tile.x, target_tile.y) == "water":
		return true
	var pt: Vector2i = world.world_to_tile(actor.global_position)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if world.get_tile_type(pt.x + dx, pt.y + dy) == "water":
				if world.get_tile_type(target_tile.x, target_tile.y) != "tilled_dry":
					return true
	return false
