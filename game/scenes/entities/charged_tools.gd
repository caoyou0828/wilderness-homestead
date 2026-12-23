extends RefCounted
## 范围农具与长弓的蓄力判定、网格计算和松手释放。
const READY_TIME := 0.30
const BOW_READY_TIME := 0.36
const Timing := preload("res://scenes/entities/farmer_motion.gd")
var actor: FarmPlayer
var charging := false
var mode := ""
var elapsed := 0.0
var _ready_pinged := false

func _init(owner: FarmPlayer) -> void:
	actor = owner

func ready_time() -> float:
	return BOW_READY_TIME if mode == "bow" else READY_TIME

func is_full() -> bool:
	return charging and elapsed >= ready_time()

func begin(charge_mode: String = "") -> void:
	if charge_mode.is_empty():
		charge_mode = "bow" if can_start_bow_charge() else "aoe"
	mode = charge_mode
	charging = true
	elapsed = 0.0
	_ready_pinged = false
	if mode == "bow":
		actor.facing = actor.combat.aim_from_bow(actor.mouse_in_world())

func cancel() -> void:
	charging = false
	mode = ""
	elapsed = 0.0
	_ready_pinged = false

func tick(delta: float) -> void:
	if not charging:
		return
	var world = GameManager.world_node
	var slot = GameManager.get_selected_item()
	if world == null or world.in_interior or world.ranch.flying or actor.movement.dash_remaining > 0.0 or slot == null or GameManager.is_tool_broken(slot):
		cancel()
		return
	var ttype := String(ItemDB.get_item(String(slot["id"])).get("tool_type", ""))
	if mode == "bow":
		if ttype != "bow" or world.ranch.ride_id() == "ox" or GameManager.count_item("arrow") <= 0:
			cancel()
			return
		elapsed += delta
		actor.facing = actor.combat.aim_from_bow(actor.mouse_in_world())
		if elapsed >= BOW_READY_TIME and not _ready_pinged:
			_ready_pinged = true
			actor.motion.impulse_squash(1.15)
			SfxManager.play("bow_full", 0.03, -3.5)
		return
	if world.on_expedition or ttype not in ["hoe", "watering_can"]:
		cancel()
		return
	elapsed += delta
	var mpos := actor.mouse_in_world()
	if mpos.distance_to(actor.global_position) > 2.0:
		actor.facing = (mpos - actor.global_position).normalized()
	if elapsed >= READY_TIME and not _ready_pinged:
		_ready_pinged = true
		actor.motion.impulse_squash(1.4)
		SfxManager.play("charge_ready", 0.04, -5.0)

func can_start_bow_charge() -> bool:
	var world = GameManager.world_node
	if world == null or world.in_interior or world.ranch.flying or actor.primary_action.cooldown > 0.0 or actor.movement.dash_remaining > 0.0:
		return false
	if world.ranch.ride_id() == "ox":
		return false
	var slot = GameManager.get_selected_item()
	if slot == null or GameManager.is_tool_broken(slot):
		return false
	var idef := ItemDB.get_item(String(slot["id"]))
	if String(idef.get("tool_type", "")) != "bow":
		return false
	return GameManager.count_item("arrow") > 0

func can_start_charge() -> bool:
	return can_start_bow_charge() or can_start_aoe_charge()

func can_start_aoe_charge() -> bool:
	if GameManager.world_node!=null and GameManager.world_node.ranch.flying:
		return false
	var world = GameManager.world_node
	if world == null or world.in_interior or world.on_expedition or actor.primary_action.cooldown > 0.0 or actor.movement.dash_remaining > 0.0:
		return false
	var slot = GameManager.get_selected_item()
	if slot == null or GameManager.is_tool_broken(slot):
		return false
	var idef := ItemDB.get_item(String(slot["id"]))
	var ttype := String(idef.get("tool_type", ""))
	if not (ttype in ["hoe", "watering_can"]):
		return false
	var area: Array = idef.get("charge_area", [1, 1])
	if int(area[0]) <= 1 and int(area[1]) <= 1:
		return false
	if ttype == "watering_can" and actor.primary_action.is_water_nearby(actor.get_target_tile()):
		return false
	return true

func get_charged_aoe_tiles() -> Array[Vector2i]:
	var res: Array[Vector2i] = []
	var tt := actor.get_target_tile()
	var slot = GameManager.get_selected_item()
	if slot == null:
		res.append(tt)
		return res
	var idef := ItemDB.get_item(String(slot["id"]))
	var area: Array = idef.get("charge_area", [1, 1])
	if elapsed < READY_TIME or (int(area[0]) <= 1 and int(area[1]) <= 1):
		res.append(tt)
		return res

	var forward_len := int(area[0])
	var side_w := int(area[1])

	# 3x3 或 5x5 对称方阵：以目标格为中心展开
	if forward_len == side_w and (forward_len == 3 or forward_len == 5):
		var half := forward_len / 2
		for dy in range(-half, half + 1):
			for dx in range(-half, half + 1):
				res.append(Vector2i(tt.x + dx, tt.y + dy))
		return res

	# 定向长方形（如 1x3 直线、2x3 矩形）：沿面朝主轴向前展开
	var dname := actor.facing_direction_name()
	var fwd := Vector2i(0, 1)
	var perp := Vector2i(1, 0)
	match dname:
		"up":
			fwd = Vector2i(0, -1)
			perp = Vector2i(1, 0)
		"down":
			fwd = Vector2i(0, 1)
			perp = Vector2i(1, 0)
		"left":
			fwd = Vector2i(-1, 0)
			perp = Vector2i(0, 1)
		"right":
			fwd = Vector2i(1, 0)
			perp = Vector2i(0, 1)

	var w_min := -(side_w / 2)
	var w_max := w_min + side_w - 1
	for f_i in range(forward_len):
		for s_i in range(w_min, w_max + 1):
			res.append(tt + fwd * f_i + perp * s_i)
	return res

func release_aoe_charge() -> void:
	var held_time := elapsed
	var released_mode := mode
	cancel()
	var world = GameManager.world_node
	if world == null or world.in_interior or actor.movement.dash_remaining > 0.0:
		return
	var slot = GameManager.get_selected_item()
	if slot == null or GameManager.is_tool_broken(slot):
		return
	var idef := ItemDB.get_item(String(slot["id"]))
	var ttype := String(idef.get("tool_type", ""))
	if released_mode == "bow":
		if ttype != "bow" or world.ranch.ride_id() == "ox":
			return
		actor.facing = actor.combat.aim_from_bow(actor.mouse_in_world())
		var full := held_time >= BOW_READY_TIME
		if actor.combat.shoot(idef, full):
			var rec_dur := 0.24 if full else 0.22
			actor.primary_action.cooldown = rec_dur
			actor.motion.play("bow", actor.facing, rec_dur / (1.0 - Timing.BOW_RELEASE), String(slot["id"]))
			actor.motion.progress = Timing.BOW_RELEASE
		return
	if world.on_expedition or ttype not in ["hoe","watering_can"]:
		return
	if held_time < READY_TIME:
		# 轻点保留已经做出的起手，锄头真正落下时才结算单格。
		var windup := 0.22*clampf(held_time/READY_TIME,0.0,1.0)
		actor.primary_action.perform_primary_action(actor.mouse_in_world(),windup)
		return
	elapsed = held_time
	var tiles := get_charged_aoe_tiles()
	elapsed = 0.0
	actor.primary_action.cooldown = 0.28
	actor.motion.play(ttype,actor.facing,0.28,String(slot.id))
	actor.motion.progress = Timing.contact_time(ttype)

	var affected := 0
	if ttype == "hoe":
		for t in tiles:
			if world.harvest_or_pick(t.x,t.y,"hoe") or world.till_tile(t.x, t.y, tiles.size() > 1):
				affected += 1
				world.overlay_root.pulse_tile(t, actor.global_position, false)
		if affected > 0:
			actor.on_action_impact(1.05)
			SfxManager.play("till")
			actor.survival.spend_hunger(float(idef.get("hunger_cost", 0.8)) * minf(2.0, 1.0 + affected * 0.10))
			GameManager.damage_tool_in_slot(GameManager.selected_slot, 1)
	elif ttype == "watering_can":
		var inf_water := DevMode.is_infinite_durability()
		var cur_w := int(slot.get("water", 0))
		if not inf_water and cur_w <= 0:
			SfxManager.play("error")
			EventBus.toast_requested.emit("水壶空了！靠近池塘或水边左键装水。", Color("#ffb74d"))
			return
		for t in tiles:
			if not inf_water and cur_w <= 0:
				break
			if world.water_tile(t.x, t.y, true):
				world.overlay_root.pulse_tile(t, actor.global_position, true)
				if not inf_water:
					cur_w -= 1
				affected += 1
		if affected > 0:
			if not inf_water:
				slot["water"] = cur_w
			SfxManager.play("water")
			actor.survival.spend_hunger(float(idef.get("hunger_cost", 0.5)) * minf(1.8, 1.0 + affected * 0.08))
			EventBus.inventory_changed.emit()
