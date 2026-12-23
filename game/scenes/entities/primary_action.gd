extends RefCounted
## 分派主操作并管理动作开始到命中的时序。近战与射击由 combat 结算。
const Timing := preload("res://scenes/entities/farmer_motion.gd")
const BUFFER_TIME := 0.12
var actor: FarmPlayer
var pending := {}
var cooldown := 0.0
var holding := false
var buffered := {}
var _stroke_slot: Variant = null
var _stroke_tail: Vector2i
var _dismantle_anchor := Vector2i(-99999, -99999)
var _dismantle_until := 0

func _init(owner: FarmPlayer) -> void:
	actor = owner

func reset() -> void:
	pending = {}
	cooldown = 0.0
	clear_input()

func clear_input() -> void:
	buffered = {}
	holding = false
	_stroke_slot = null

func interrupt() -> void:
	pending = {}
	buffered = {}
	actor.motion.cancel()

func tick_cooldown(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)

# 只记最后一次明确的按下。长按每帧轮询不能产生松手后的额外一击。
func press(mouse: Vector2) -> void:
	if _stroke_slot != null and is_same(_stroke_slot, GameManager.get_selected_item()) and cooldown <= 0.1:
		cooldown = 0.0
	_stroke_slot = null
	holding = true
	buffered = {}
	var wait := maxf(cooldown, actor.movement.dash_remaining)
	if wait <= 0.0:
		perform_primary_action(mouse)
	elif wait <= BUFFER_TIME:
		var slot = GameManager.get_selected_item()
		if slot == null or ItemDB.get_item(slot.id).get("category") in ["weapon", "tool"]:
			buffered = {"mouse": mouse, "index": GameManager.selected_slot, "slot": slot}

func drag(mouse: Vector2) -> void:
	if holding and _stroke_slot != null:
		_extend_stroke(mouse)

func release(mouse: Vector2) -> void:
	drag(mouse)
	holding = false

# 即使上一格还在播放搭建动作，也要采集鼠标轨迹。障碍、换栏、用完材料都立即收笔。
func _extend_stroke(mouse: Vector2) -> void:
	var world = GameManager.world_node
	if world == null or world.on_expedition or world.ranch.flying or actor.movement.dash_remaining > 0.0 or not is_same(_stroke_slot, GameManager.get_selected_item()):
		clear_input()
		return
	var item: String = _stroke_slot.id
	var end: Vector2i = world.world_to_tile(mouse)
	if end == _stroke_tail:
		return
	if not world.construction.in_reach(end, item) or not world.construction.in_reach(_stroke_tail, item):
		clear_input()
		return
	var laid := 0
	for at in world.construction.stroke_cells(_stroke_tail, end):
		if not world.construction.in_reach(at, item):
			clear_input()
			break
		if not _already_placed(world,at,item):
			if not world.construction.place_structure(at.x, at.y, item, false):
				_placement_failed(world, at, item)
				break
			laid += 1
			GameManager.consume_slot(GameManager.selected_slot, 1)
			if not holding or not is_same(_stroke_slot, GameManager.get_selected_item()) or _stroke_slot == null:
				clear_input()
				break
		_stroke_tail = at
	if laid > 0 and cooldown <= 0.0:
		actor.motion.play("place",actor.facing,0.25)
		SfxManager.play("chop")
		cooldown = 0.10

func _already_placed(world: MainWorld, at: Vector2i, item: String) -> bool:
	if item == "wood_fence":
		return world.get_structure_info_at(at.x,at.y).get("data",{}).get("id") in ["wood_fence","wood_gate"]
	return world.get_tile_type(at.x,at.y) == item

func _placement_failed(world: MainWorld, at: Vector2i, item: String) -> void:
	var err := world.placement_error(at.x,at.y,item)
	if not err.is_empty():
		EventBus.toast_requested.emit(err, Color("#ffb74d"))
		SfxManager.play("error")
	clear_input()
	cooldown = 0.25

func repeat_or_flush() -> void:
	if holding and _stroke_slot != null:
		_extend_stroke(actor.mouse_in_world())
		return
	if cooldown > 0.0 or actor.movement.dash_remaining > 0.0 or not pending.is_empty():
		return
	if not buffered.is_empty():
		var request := buffered
		buffered = {}
		if request.index != GameManager.selected_slot or not is_same(request.slot, GameManager.get_selected_item()):
			holding = false
			return
		if holding and actor.charged_tools.can_start_charge():
			actor.charged_tools.begin()
			holding = false
		else:
			perform_primary_action(request.mouse)
	elif holding:
		if actor.charged_tools.can_start_charge():
			actor.charged_tools.begin()
			holding = false
		else:
			perform_primary_action(actor.mouse_in_world())

func perform_primary_action(mpos: Vector2, windup := 0.0) -> void:
	if GameManager.world_node!=null and GameManager.world_node.ranch.flying:
		return
	if cooldown > 0.0 or not pending.is_empty() or actor.movement.dash_remaining > 0.0 or GameManager.world_node == null:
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

	if item_id=="home_swatches":
		holding=false
		if world.in_interior:
			EventBus.open_home_book.emit(item_id,Vector2i.ZERO,{})
		else:
			EventBus.toast_requested.emit("进入农舍后再使用样册。",Color("#ffdc8a"))
		return

	if cat == "structure":
		target_tile = world.construction.aim(mpos,item_id)
		holding = holding and (idef.get("is_floor_tile",false) or item_id=="wood_fence")
		if not world.construction.in_reach(target_tile,item_id):
			EventBus.toast_requested.emit("离这里太远，请靠近后再建造。",Color("#ffcc80"))
			holding = false
			return
		if holding:
			_stroke_tail = target_tile
			_stroke_slot = slot
			if _already_placed(world,target_tile,item_id):
				return
		if world.place_structure(target_tile.x, target_tile.y, item_id):
			actor.motion.play("place",actor.facing,0.25)
			GameManager.consume_slot(GameManager.selected_slot, 1)
			if not is_same(slot, GameManager.get_selected_item()):
				clear_input()
			cooldown = 0.10 if holding else 0.18
		else:
			_placement_failed(world,target_tile,item_id)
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
	if tool_type in ["fishing_rod", "cast_net"]:
		holding = false
		var cast_tile: Vector2i = world.world_to_tile(mpos)
		actor.fishing.press(world,actor,cast_tile)
		return
	if tool_type=="bow" and world.ranch.ride_id()=="ox":
		holding = false
		world.ranch.say("驮牛上不能骑射，请下骑或换马。")
		return
	if tool_type in ["axe","pickaxe","hoe","sickle","weapon","watering_can","bow"]:
		if tool_type == "bow" and world.in_interior:
			holding = false
			return
		if tool_type == "bow":
			actor.facing = actor.combat.aim_from_bow(mpos)
		var duration := 0.46 if tool_type == "bow" else 0.38
		var action := tool_type
		if tool_type == "watering_can":
			if is_water_nearby(target_tile):
				action = "refill"
			elif int(slot.get("water",0)) <= 0 and not DevMode.is_infinite_durability():
				SfxManager.play("error")
				EventBus.toast_requested.emit("水壶空了！靠近池塘或水边左键装水。",Color("#ffb74d"))
				holding = false
				cooldown = 0.25
				return
		cooldown = duration * (1.0-windup)
		actor.motion.play(action,actor.facing,duration,item_id)
		actor.motion.progress = windup
		pending = {"slot":slot, "index":GameManager.selected_slot, "tile":target_tile, "action":action,
			"aim":actor.facing, "mouse":mpos, "remaining":duration*(Timing.contact_time(action)-windup),
			"interior":world.in_interior, "origin":actor.global_position}
		return
	if start_hand_gather(target_tile):
		return
	cooldown = 0.30
	actor.motion.play("punch", actor.facing, cooldown)
	pending = {"slot":slot, "index":GameManager.selected_slot, "tile":target_tile, "action":"punch",
		"aim":actor.facing, "remaining":cooldown*Timing.contact_time("punch"),
		"interior":world.in_interior, "origin":actor.global_position}

func start_hand_gather(target_tile: Vector2i) -> bool:
	var world = GameManager.world_node
	if world == null or world.in_interior or not pending.is_empty() or actor.movement.dash_remaining > 0.0 or actor.charged_tools.charging:
		return false
	var dur: float = world.can_hand_gather(target_tile.x, target_tile.y)
	if dur <= 0.0:
		return false
	buffered = {}
	actor.facing = actor.global_position.direction_to(world.tile_to_world_center(target_tile))
	if actor.facing.is_zero_approx():
		actor.facing = Vector2.DOWN
	# 手伸到目标时取走物品，剩余时间只收手，移动不再取消已经成功的采集。
	var contact := dur * Timing.PICK_CONTACT
	cooldown = maxf(cooldown, dur + 0.05)
	actor.motion.play("pick", actor.facing, dur)
	world.shake_gather_target(target_tile.x, target_tile.y)
	SfxManager.play("swing", 0.14, -7.0)
	pending = {
		"action": "gather",
		"slot": GameManager.get_selected_item(),
		"index": GameManager.selected_slot,
		"tile": target_tile,
		"aim": actor.facing,
		"remaining": contact,
		"duration": contact,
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
	var action: String = pending.action
	var travel_limit := 96.0 if action in ["bow", "weapon", "punch"] else 36.0
	if GameManager.selected_slot != pending.index or not is_same(slot,pending.slot) or world.in_interior != pending.interior or actor.global_position.distance_to(pending.origin)>travel_limit:
		interrupt()
		return
	if action == "bow":
		pending.aim = actor.combat.aim_from_bow(pending.mouse)
		actor.motion.focus = pending.aim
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
	actor.facing = pending.aim
	pending = {}
	if action == "punch":
		actor.combat.punch(target_tile)
		return
	var idef := ItemDB.get_item(slot.id)
	var tool_type := String(idef.get("tool_type",""))
	var cat := String(idef.get("category",""))
	if tool_type == "bow":
		if not world.in_interior and not actor.combat.shoot(idef):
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
						var broken := int(prop.get("hp", 0)) <= 0
						actor.on_action_impact(1.24 if broken else 0.95)
						world.overlay_root.impact(world.tile_to_world_center(target_tile) - Vector2(0, 9), actor.facing, tool_type, broken)
						actor.survival.spend_hunger(hcost)
						GameManager.damage_tool_in_slot(GameManager.selected_slot, 1)
					else:
						holding = false
					return
				if actor.combat.strike_with_item(idef, 10):
					return
				var sinfo: Dictionary = world.get_structure_info_at(target_tile.x, target_tile.y)
				if not sinfo.is_empty() and not bool(sinfo.data.get("indestructible", false)):
					var now_ms := Time.get_ticks_msec()
					if now_ms >= _dismantle_until or _dismantle_anchor != sinfo.anchor:
						_dismantle_anchor = sinfo.anchor
						_dismantle_until = now_ms + 3000
						world.views.shake(sinfo.anchor.x, sinfo.anchor.y, "structure")
						SfxManager.play("chop", 0.08, -4.0)
						var s_center: Vector2 = world.tile_to_world_center(sinfo.anchor)
						world.spawn_hit_particles(s_center, Color("#ffe082"), 5)
						EventBus.floating_text_requested.emit(s_center + Vector2(0, -24), "再敲 1 下收回 %s" % ItemDB.get_item_name(String(sinfo.data.get("id", ""))), Color("#ffcf82"))
						holding = false
						return
					_dismantle_until = 0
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
					actor.on_action_impact(0.62)
					world.overlay_root.impact(world.tile_to_world_center(target_tile), actor.facing, tool_type)
					actor.survival.spend_hunger(hcost)
					GameManager.damage_tool_in_slot(GameManager.selected_slot, 1)
				return
			"watering_can":
				var max_w := int(idef.get("max_water", 12))
				if is_water_nearby(target_tile):
					slot["water"] = max_w
					world.overlay_root.pulse_tile(target_tile, actor.global_position, true)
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
					world.overlay_root.pulse_tile(target_tile, actor.global_position, true)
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
