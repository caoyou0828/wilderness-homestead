extends RefCounted
## 场景交互、设施操作与清株确认。
var actor: FarmPlayer
var _clear_target: Dictionary = {}
var _clear_until := 0

func _init(owner: FarmPlayer) -> void:
	actor = owner

func request_clear_crop(click: Vector2) -> void:
	var world = GameManager.world_node
	if world == null or world.in_interior or not actor.primary_action.pending.is_empty() or not actor.fishing.state.is_empty():
		return
	var t := actor.get_target_tile(click)
	var crop: Dictionary = world.get_crop_at(t.x, t.y)
	if crop.is_empty() or t != world.world_to_tile(click):
		return
	var now := Time.get_ticks_msec()
	if now < _clear_until and is_same(_clear_target, crop):
		_clear_target = {}
		_clear_until = 0
		if world.clear_crop(t.x, t.y):
			actor.motion.play("pick", actor.facing, 0.3)
		return
	_clear_target = crop
	_clear_until = now + 3000
	var result := "，并收回藤架" if crop.get("trellis", false) else ""
	EventBus.toast_requested.emit("再按一次 Ctrl + 右键清除%s%s。未成熟的作物不会返还种子。" % [ItemDB.get_crop(crop.id).name, result], Color("#ffcf82"))

func is_near_indoor_exit(target_tile: Vector2i) -> bool:
	var world = GameManager.world_node
	if world == null or not world.in_interior:
		return false
	if world.get_tile_type(target_tile.x, target_tile.y) == "indoor_mat":
		return true
	var pt: Vector2i = world.world_to_tile(actor.global_position)
	return pt.y >= MainWorld.INTERIOR_H - 3 and pt.x >= 5 and pt.x <= 8

func find_interactable_structure(target_tile: Vector2i) -> Dictionary:
	var world = GameManager.world_node
	var direct: Dictionary = world.get_structure_info_at(target_tile.x, target_tile.y)
	if not direct.is_empty():
		return direct
	var pt: Vector2i = world.world_to_tile(actor.global_position)
	var best := {}
	var best_d := 99999.0
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var info: Dictionary = world.get_structure_info_at(pt.x + dx, pt.y + dy)
			if not info.is_empty():
				var cpos: Vector2 = world.tile_to_world_center(Vector2i(pt.x + dx, pt.y + dy))
				var d := actor.global_position.distance_to(cpos)
				if d <= (FarmPlayer.INTERACT_TILES + 0.5) * FarmPlayer.TILE_SIZE and d < best_d:
					best_d = d
					best = info
	return best

# 鼠标明确指向的格子优先。站在沙地上按 E 可以就近拾取，右键保持精确选格。
func shore_target(target: Vector2i, nearby: bool) -> Vector2i:
	var world: MainWorld = GameManager.world_node
	if world == null or world.in_interior or world.on_expedition or world.ranch.flying:
		return target
	var prop := world.get_prop_at(target.x,target.y)
	if not prop.is_empty() or not nearby or actor.supplies.is_held_consumable_or_equip():
		return target
	var tile := world.world_to_tile(actor.global_position)
	if world.get_tile_type(tile.x,tile.y)!="sand" or not world.get_crop_at(target.x,target.y).is_empty() or not world.get_structure_info_at(target.x,target.y).is_empty():
		return target
	var nearest := target
	var best := INF
	for y in range(tile.y-1,tile.y+2):
		for x in range(tile.x-1,tile.x+2):
			var p := Vector2i(x,y)
			var candidate := world.get_prop_at(x,y)
			if candidate.get("type") not in WorldGenerator.Shore.NAMES:
				continue
			var d := actor.global_position.distance_to(world.tile_to_world_center(p))
			if d > 49.0:
				continue
			# 能直接捡起的资源优先。附近只有空椰树或淹没的潮池时仍保留提示。
			var score := d if WorldGenerator.Shore.can_pick(candidate.type,candidate,actor) else d + 50.0
			if score < best:
				best = score
				nearest = p
	return nearest

func perform_context_interact(nearby := true, point: Vector2 = actor.mouse_in_world()) -> void:
	if GameManager.world_node!=null and GameManager.world_node.ranch.flying:
		var fslot = GameManager.get_selected_item()
		if fslot != null and GameManager.world_node.ranch.is_mount_gear_item(String(fslot.get("id", ""))) != "":
			GameManager.world_node.ranch.try_equip_held_gear(String(fslot.get("id", "")))
		return
	if not actor.fishing.state.is_empty():
		actor.fishing.cancel()
		return
	if actor.charged_tools.charging and actor.charged_tools.mode == "bow":
		actor.charged_tools.cancel()
		return
	if not actor.primary_action.pending.is_empty() or actor.charged_tools.charging or actor.movement.dash_remaining>0:
		return
	if actor.motion.action == "pick" and actor.primary_action.cooldown > 0.0:
		return
	if GameManager.world_node == null:
		return
	var world = GameManager.world_node
	if world.mountain.interact() or (not world.mountain.active and world.caves.interact()):
		return
	if world.voyage.on_skiff(point):
		EventBus.open_journal_requested.emit(true)
		return
	if world.harbor.can_greet(point,nearby):
		world.harbor.greet()
		return
	var target_tile := shore_target(actor.get_target_tile(point),nearby)

	# 室内推门外出检查
	if world.in_interior and world.get_tile_type(target_tile.x, target_tile.y) == "indoor_mat":
		world.exit_farmhouse()
		return

	var crop_here: Dictionary = world.get_crop_at(target_tile.x, target_tile.y)
	if not crop_here.is_empty():
		if crop_here.get("mature",false) and ItemDB.get_crop(crop_here.id).harvest_tool != "hand":
			EventBus.toast_requested.emit(SoilRules.harvest_tip(ItemDB.get_crop(crop_here.id)), Color("#ffe09d"))
			return
		if actor.primary_action.start_hand_gather(target_tile):
			return
		EventBus.toast_requested.emit(world.inspect_tile(target_tile.x, target_tile.y).detail, Color("#c1e493"))
		return
	var prop_here: Dictionary = world.get_prop_at(target_tile.x, target_tile.y)
	if not prop_here.is_empty():
		if actor.primary_action.start_hand_gather(target_tile):
			return
		if prop_here.type in WorldGenerator.Shore.NAMES:
			EventBus.toast_requested.emit(WorldGenerator.Shore.hint(prop_here.type,prop_here,actor), Color("#92e6f4"))
			return

	# 手持坐骑鞍具或配件（如舒风飞翼束带）时，右键 / E 直接为附近或当前骑乘的对应坐骑装配
	var held_slot = GameManager.get_selected_item()
	if held_slot != null and not world.in_interior and not world.on_expedition:
		var hid := String(held_slot.get("id", ""))
		if world.ranch.is_mount_gear_item(hid) != "":
			if world.ranch.try_equip_held_gear(hid):
				return

	# 手持食物/药膏/装备时：只要鼠标未直接指向建筑（或指向工作台），优先进食/吃药/穿戴，不再被附近商店或工作台抢占！
	var direct_sinfo: Dictionary = world.get_structure_info_at(target_tile.x, target_tile.y)
	var direct_sid := String(direct_sinfo["data"].get("id", "")) if not direct_sinfo.is_empty() else ""
	if actor.supplies.is_held_consumable_or_equip() and (direct_sinfo.is_empty() or direct_sid == "workbench"):
		if actor.supplies.use_held_context_item():
			return

	if nearby and direct_sinfo.is_empty() and world.harbor.nearby():
		world.harbor.greet()
		return
	var sinfo := find_interactable_structure(target_tile)
	if not sinfo.is_empty():
		interact_with_structure(sinfo["anchor"], sinfo["data"])
		return

	if is_near_indoor_exit(target_tile):
		world.exit_farmhouse()
		return

	actor.supplies.use_held_context_item()

func refresh_structure_view(anchor: Vector2i) -> void:
	var world = GameManager.world_node
	if world == null:
		return
	world.views.refresh_at(anchor.x, anchor.y, "structure")

func interact_with_structure(anchor: Vector2i, sdata: Dictionary) -> void:
	var sid := String(sdata.get("id", ""))
	if sid in ["farm_sign","display_plinth","aquarium"]:
		EventBus.open_home_book.emit(sid,anchor,sdata)
		return
	if sid == "crab_pot":
		GameManager.world_node.fishery.tend(anchor,sdata)
		return
	if ItemDB.get_item(sid).get("ranch",false):
		var ranch = GameManager.world_node.ranch
		var ykey: String = ranch.key_at(anchor)
		if sid == "trough":
			SfxManager.play("ui_click")
			ranch.open_feed_trough(ykey)
			return
		if sid in ranch.ENCLOSURE_IDS and ranch.yards.has(ykey):
			var near_trough: bool = actor != null and actor.global_position.distance_to(ranch.enclosure_trough_pos(ykey)) <= 36.0
			if Input.is_key_pressed(KEY_SHIFT) or near_trough:
				SfxManager.play("ui_click")
				ranch.open_feed_trough(ykey)
				return
		if sid == "trap" and ranch.yards.has(ykey):
			var tyard: Dictionary = ranch.yards[ykey]
			if ranch.trap_has_bunny(ykey):
				ranch.collect(ykey)
				if not ranch.trap_has_bunny(ykey):
					SfxManager.play("pickup")
					EventBus.toast_requested.emit("成功抓获【活体野兔】！可安置到兔笼饲养。", Color("#a5d6a7"))
				return
			var tslot = GameManager.get_selected_item()
			var tid := String(tslot["id"]) if tslot != null else ""
			if not bool(tyard.get("bait", false)) and tid in ranch.TRAP_BAITS:
				ranch.bait_trap(ykey, tid)
				return
		ranch.requested.emit("home",ykey)
		return
	if ItemDB.preparations.has(sid):
		if sdata.has("job") and KitchenRules.minutes_left(sdata) == 0:
			if KitchenRules.collect(sdata):
				refresh_structure_view(anchor)
			return
		SfxManager.play("ui_click")
		EventBus.open_cookpot_requested.emit(sdata)
		return
	var slot = GameManager.get_selected_item()
	var held_id := String(slot["id"]) if slot != null else ""
	var held_def := ItemDB.get_item(held_id) if not held_id.is_empty() else {}

	match sid:
		"farmhouse":
			GameManager.world_node.enter_farmhouse(anchor)
		"indoor_bed":
			if TimeManager.can_sleep():
				if EventBus.sleep_prompt_requested.get_connections().is_empty():
					SfxManager.play("sleep")
					GameManager.modify_stats(20.0, 0.0)
					TimeManager.advance_to_next_morning(true)
				else:
					EventBus.sleep_prompt_requested.emit(true)
			else:
				EventBus.toast_requested.emit("农舍温暖舒适！黄昏或夜晚可在大木床上睡觉至天亮（+70 HP 并存档）。", Color("#ffe082"))
		"stone_furnace":
			if sdata.has("job") and KitchenRules.minutes_left(sdata) == 0:
				if KitchenRules.collect(sdata):
					refresh_structure_view(anchor)
				return
			SfxManager.play("ui_click")
			EventBus.open_furnace_requested.emit(sdata)
		"repair_bench":
			SfxManager.play("ui_click")
			EventBus.open_repair_requested.emit()
		"sprinkler_t1", "sprinkler_t2", "sprinkler_t3":
			var cnt: int = GameManager.world_node.trigger_sprinkler_at(anchor.x, anchor.y, sid, true)
			var sz := int(ItemDB.get_item(sid).get("sprinkler_size", 3))
			EventBus.toast_requested.emit("%s 已喷淋周围 %d×%d 范围（新浇湿 %d 块耕地）！" % [ItemDB.get_item_name(sid), sz, sz, cnt], Color("#81d4fa"))
		"shop_stall":
			SfxManager.play("ui_click")
			EventBus.open_shop_requested.emit()
		"chest":
			SfxManager.play("ui_click")
			EventBus.open_chest_requested.emit(sdata)
		"shipping_bin":
			SfxManager.play("ui_click")
			EventBus.open_shipping_bin_requested.emit()
		"ruin_chest":
			GameManager.world_node.open_ruin_chest(anchor, sdata)
		"wood_gate":
			sdata["gate_open"] = not bool(sdata.get("gate_open", false))
			GameManager.world_node._refresh_view(anchor.x, anchor.y, "structure")
			SfxManager.play("ui_click")
		"wood_fence":
			if Input.is_key_pressed(KEY_SHIFT):
				sdata["gate_open"] = not bool(sdata.get("gate_open", false))
				GameManager.world_node._refresh_view(anchor.x, anchor.y, "structure")
				SfxManager.play("ui_click")
			else:
				EventBus.toast_requested.emit("木栅栏自动围合 · 按 Shift+E 可临时开口，或制作「木栅栏门」按 E 轻松开关。", Color("#ffe082"))
		"tent":
			actor.respawn_position = GameManager.world_node.tile_to_world_center(Vector2i(anchor.x, anchor.y + 2))
			if TimeManager.can_sleep():
				if EventBus.sleep_prompt_requested.get_connections().is_empty():
					SfxManager.play("sleep")
					TimeManager.advance_to_next_morning(true)
				else:
					EventBus.sleep_prompt_requested.emit(false)
			else:
				EventBus.toast_requested.emit("复活点已绑定！黄昏或夜晚可在帐篷睡觉至天亮。", Color("#81d4fa"))
		"campfire":
			if sdata.has("job") and KitchenRules.minutes_left(sdata) == 0:
				if KitchenRules.collect(sdata):
					refresh_structure_view(anchor)
				return
			if held_def.has("fuel_value"):
				var cur_f := float(sdata.get("fuel", 0.0))
				if cur_f >= 175.0:
					EventBus.toast_requested.emit("篝火柴火已经很旺了！", Color("#ffcc80"))
					return
				sdata["fuel"] = minf(180.0, cur_f + float(held_def["fuel_value"]))
				GameManager.consume_slot(GameManager.selected_slot, 1)
				refresh_structure_view(anchor)
				SfxManager.play("craft")
				EventBus.toast_requested.emit("已向篝火添柴！", Color("#ffb74d"))
				return
			if sdata.has("job"):
				var r_left := KitchenRules.minutes_left(sdata)
				EventBus.toast_requested.emit("篝火正在烤制 %s（还需 %s），烤熟后按 E 直接取下。" % [ItemDB.get_item_name(String(sdata.job.output)), KitchenRules.estimate(r_left)], Color("#ffcc80"))
				return
			if held_def.has("roast_to"):
				if float(sdata.get("fuel", 0.0)) <= 0.0:
					EventBus.toast_requested.emit("篝火已熄灭，请先添柴点火！", Color("#ef5350"))
					return
				var qty := mini(int(slot["count"]), 4 if Input.is_key_pressed(KEY_SHIFT) else 1)
				var cooked_id := String(held_def["roast_to"])
				var r_mins := KitchenRules.ROAST_MINUTES * qty
				GameManager.consume_slot(GameManager.selected_slot, qty)
				sdata["job"] = KitchenRules.job_for(cooked_id,qty,r_mins)
				refresh_structure_view(anchor)
				SfxManager.play("craft")
				EventBus.floating_text_requested.emit(GameManager.world_node.tile_to_world_center(anchor) + Vector2(0, -24), "架火烤制 ×%d" % qty, Color("#ffcc80"))
				return
			if float(sdata.get("fuel", 0.0)) <= 0.0:
				if GameManager.remove_item("wood", 1):
					sdata["fuel"] = 90.0
					refresh_structure_view(anchor)
					SfxManager.play("craft")
					EventBus.toast_requested.emit("消耗 1 个木头重新点燃了篝火！", Color("#ffb74d"))
				else:
					EventBus.toast_requested.emit("篝火已熄灭，需要木头、木炭、干草或凝胶点燃。", Color("#ffb74d"))
			else:
				EventBus.toast_requested.emit("篝火燃烧中（剩余 %.0f 秒）— 手持生食按 E 架火烘烤（Shift+E 连烤 4 份）。" % float(sdata["fuel"]), Color("#ffcc80"))
		"workbench":
			EventBus.toast_requested.emit("已靠近工作台，按 Tab 即可打造金属工具、三级自动洒水器与农舍木屋。", Color("#81c784"))
