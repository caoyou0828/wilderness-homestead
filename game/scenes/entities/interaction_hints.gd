extends RefCounted
## 悬停详情与当前可执行操作提示。
var actor: FarmPlayer
var _last_hover_sig: String = ""

func _init(owner: FarmPlayer) -> void:
	actor = owner

func update_hover_inspection() -> void:
	var world = GameManager.world_node
	if world == null:
		return
	var mpos := actor.get_global_mouse_position()
	if mpos.distance_to(actor.global_position) > 7.5 * FarmPlayer.TILE_SIZE:
		emit_hover("", "", -1.0)
		return

	if not world.in_interior:
		for mob in actor.get_tree().get_nodes_in_group("creatures"):
			if is_instance_valid(mob) and mob.is_visible_in_tree() and mpos.distance_to(mob.global_position + Vector2(0, -10)) <= 18.0:
				var ratio := clampf(float(mob.hp) / float(maxi(1, mob.max_hp)), 0.0, 1.0)
				emit_hover(String(mob.display_name), "生命：%d / %d" % [int(mob.hp), int(mob.max_hp)], ratio)
				return

	var mt: Vector2i = world.world_to_tile(mpos)
	if world.mountain.active:
		var tree: Vector2i=world.mountain.aim(mpos,7.5*FarmPlayer.TILE_SIZE)
		if tree.x>=0:
			mt=tree
	var info: Dictionary = world.inspect_tile(mt.x, mt.y)
	if info.is_empty():
		emit_hover("", "", -1.0)
	else:
		emit_hover(String(info.get("title", "")), String(info.get("detail", "")), float(info.get("hp_ratio", -1.0)))

func emit_hover(title_s: String, detail_s: String, ratio: float) -> void:
	var sig := "%s|%s|%.2f" % [title_s, detail_s, ratio]
	if sig == _last_hover_sig:
		return
	_last_hover_sig = sig
	EventBus.hover_info_changed.emit(title_s, detail_s, ratio)

func update_interaction_hint() -> void:
	if GameManager.world_node!=null:
		var clue: String=GameManager.world_node.mountain.hint()
		if clue.is_empty() and not GameManager.world_node.mountain.active:
			clue=GameManager.world_node.caves.hint()
		if not clue.is_empty():
			EventBus.interaction_prompt_changed.emit(clue)
			return
	var current = GameManager.get_selected_item()
	if current != null and current.id == "fishing_rod" and not GameManager.world_node.in_interior:
		EventBus.interaction_prompt_changed.emit(actor.fishing.prompt())
		return
	var world = GameManager.world_node
	if world == null:
		return
	var tt := actor.get_target_tile()
	if world.ranch.flying:
		EventBus.interaction_prompt_changed.emit("巡风巨隼   耐力 %d%%    [R] 在空地降落"%world.ranch.herd[world.ranch.riding].energy)
		return
	if actor.interaction.is_near_indoor_exit(tt):
		EventBus.interaction_prompt_changed.emit("[右键 / E] 推门离开农舍回到室外")
		return

	var crop: Dictionary = world.get_crop_at(tt.x, tt.y)
	var held := ItemDB.get_item(current.id) if current!=null else {}
	var tilled: bool = not world.in_interior and world.get_tile_type(tt.x,tt.y) in ["tilled_dry","tilled_wet"]
	if held.has("fertility_bonus") and tilled:
		EventBus.interaction_prompt_changed.emit(SoilRules.fertilizer_preview(held,world.get_fertility(tt.x,tt.y),crop))
		return
	if not crop.is_empty():
		var c := ItemDB.get_crop(crop.id)
		var hint := "[G] 作物图鉴"
		if crop.get("mature", false):
			hint = "%s · %s" % [SoilRules.harvest_tip(c), c.name]
		elif not ItemDB.is_crop_in_season(crop.id, TimeManager.get_season()):
			hint = "休眠中 · 适种 " + ItemDB.format_crop_seasons(crop.id)
		EventBus.interaction_prompt_changed.emit(hint + "    [Ctrl + 右键] 清株" + ("并收回藤架" if crop.get("trellis", false) else ""))
		return
	if held.has("crop_id"):
		var c := ItemDB.get_crop(held.crop_id)
		var info := "%s · %s" % [c.name, CropRules.summary(c)]
		if tilled:
			var level: int = world.get_fertility(tt.x,tt.y)
			var speed := SoilRules.rate(c,level)
			info = "%s · %s · 地力 %d · 速度 %d%% · 预计 %d 天首收" % [
				c.name, SoilRules.TOOLS[c.harvest_tool], level, speed*10, ceili(c.grow_days*10.0/speed)]
			if not ItemDB.is_crop_in_season(c.id,TimeManager.get_season()):
				info = "%s · 适合%s播种" % [c.name,ItemDB.format_crop_seasons(c.id)]
		if CropRules.needs_trellis(c):
			info += "（藤架 %d）" % GameManager.count_item("trellis")
		EventBus.interaction_prompt_changed.emit(info + "    [G] 图鉴")
		return

	var direct_hint_s: Dictionary = world.get_structure_info_at(tt.x, tt.y)
	var direct_hint_id := String(direct_hint_s["data"].get("id", "")) if not direct_hint_s.is_empty() else ""
	if actor.supplies.is_held_consumable_or_equip() and (direct_hint_s.is_empty() or direct_hint_id == "workbench"):
		var hs = GameManager.get_selected_item()
		var hdef := ItemDB.get_item(String(hs["id"]))
		var hcat := String(hdef.get("category", ""))
		if hcat == "equipment":
			EventBus.interaction_prompt_changed.emit("[右键 / E] 穿戴 %s" % hdef.get("name", ""))
			return
		elif hcat == "food":
			EventBus.interaction_prompt_changed.emit("[右键 / E] 食用 %s   [J]一键干粮  [H]一键回血" % hdef.get("name", ""))
			return
		elif String(hs["id"]) == "herb_salve":
			EventBus.interaction_prompt_changed.emit("[右键 / E] 使用草药回血膏 (+35 HP)   [H]一键回血")
			return

	var sinfo := actor.interaction.find_interactable_structure(tt)
	if not sinfo.is_empty():
		var sid := String(sinfo["data"].get("id", ""))
		if ItemDB.get_item(sid).get("ranch",false):
			EventBus.interaction_prompt_changed.emit("[E] 管理"+ItemDB.get_item_name(sid)+"   [V] 牧场手册")
			return
		if ItemDB.preparations.has(sid):
			var sd: Dictionary = sinfo.data
			if sd.has("job") and KitchenRules.minutes_left(sd) == 0:
				EventBus.interaction_prompt_changed.emit("[右键 / E] 一键领取 %s ×%d   [K] 食谱" % [ItemDB.get_item_name(String(sd.job.output)), int(sd.job.count)])
			else:
				EventBus.interaction_prompt_changed.emit("[右键 / E] %s · %s   [K] 食谱" % [ItemDB.get_item_name(sid), KitchenRules.status(sd)])
			return
		match sid:
			"farmhouse":
				EventBus.interaction_prompt_changed.emit("[右键 / E] 推门进入温馨农舍木屋")
				return
			"indoor_bed":
				EventBus.interaction_prompt_changed.emit("[右键 / E] 在舒适大木床休息过夜 (+70 HP 并存档)" if TimeManager.can_sleep() else "[右键 / E] 农舍舒适大木床（黄昏/夜晚可睡）")
				return
			"stone_furnace":
				var fd: Dictionary = sinfo.data
				if fd.has("job") and KitchenRules.minutes_left(fd) == 0:
					EventBus.interaction_prompt_changed.emit("[右键 / E] 一键取出 %s ×%d" % [ItemDB.get_item_name(String(fd.job.output)), int(fd.job.count)])
				elif fd.has("job"):
					EventBus.interaction_prompt_changed.emit("[右键 / E] 石制熔炉 · %s" % KitchenRules.status(fd))
				else:
					EventBus.interaction_prompt_changed.emit("[右键 / E] 打开石制熔炉（冶炼铜/铁/金锭、木炭与精钻）")
				return
			"repair_bench":
				EventBus.interaction_prompt_changed.emit("[右键 / E] 打开铁砧修补台（用少量材料修补残血/破损工具）")
				return
			"sprinkler_t1", "sprinkler_t2", "sprinkler_t3":
				EventBus.interaction_prompt_changed.emit("[右键 / E] 手动触发洒水器喷淋")
				return
			"shop_stall":
				EventBus.interaction_prompt_changed.emit("[右键 / E] 打开月影商店")
				return
			"ruin_chest":
				if not bool(sinfo["data"].get("opened", false)):
					EventBus.interaction_prompt_changed.emit("[右键 / E] 开启古老遗迹宝箱！")
					return
			"chest":
				EventBus.interaction_prompt_changed.emit("[右键 / E] 打开储物木箱")
				return
			"shipping_bin":
				EventBus.interaction_prompt_changed.emit("[右键 / E] 打开出货箱")
				return
			"tent":
				EventBus.interaction_prompt_changed.emit("[右键 / E] 睡觉过夜并存档" if TimeManager.can_sleep() else "[右键 / E] 绑定帐篷复活点")
				return
			"campfire":
				var cd: Dictionary = sinfo.data
				if cd.has("job") and KitchenRules.minutes_left(cd) == 0:
					EventBus.interaction_prompt_changed.emit("[右键 / E] 取下烤好的 %s ×%d" % [ItemDB.get_item_name(String(cd.job.output)), int(cd.job.count)])
				elif cd.has("job"):
					EventBus.interaction_prompt_changed.emit("[右键 / E] 篝火烤制中 · %s" % KitchenRules.status(cd))
				else:
					EventBus.interaction_prompt_changed.emit("[右键 / E] 篝火（添柴 / 架烤手中生食，Shift+E 连烤 4 份）")
				return
			"wood_fence":
				EventBus.interaction_prompt_changed.emit("[右键 / E] 开关木栅栏门")
				return

	var r_hint: String = world.ranch.context_hint()
	if not r_hint.is_empty() and world.ranch.riding=="":
		EventBus.interaction_prompt_changed.emit(r_hint)
		return
	var slot = GameManager.get_selected_item()
	if slot != null:
		var idef := ItemDB.get_item(String(slot["id"]))
		var cat := String(idef.get("category", ""))
		if cat == "equipment":
			EventBus.interaction_prompt_changed.emit("[右键 / E] 穿戴 %s" % idef.get("name", ""))
			return
		elif cat == "food":
			EventBus.interaction_prompt_changed.emit("[右键 / E] 食用 %s" % idef.get("name", ""))
			return
		elif String(slot["id"]) == "herb_salve":
			EventBus.interaction_prompt_changed.emit("[右键 / E] 使用草药回血膏 (+35 HP)")
			return
	if not r_hint.is_empty():
		EventBus.interaction_prompt_changed.emit(r_hint)
		return
	if actor.movement.is_sneaking:
		EventBus.interaction_prompt_changed.emit("潜行慢走中（降低野生动物警戒范围）   靠近按 [F] 互动")
		return
	EventBus.interaction_prompt_changed.emit("")
