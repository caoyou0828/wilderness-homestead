extends RefCounted
## 悬停详情与当前可执行操作提示。
var actor: FarmPlayer
var _last_hover_sig: String = ""

func _init(owner: FarmPlayer) -> void:
	actor = owner

func hovered_creature():
	var point := actor.mouse_in_world()
	if point.distance_to(actor.global_position) > 7.5 * FarmPlayer.TILE_SIZE:
		return null
	var nearest = null
	var reach := 20.0
	for mob in GameManager.world_node.creatures_near(point + Vector2(0,11), reach):
		if not is_instance_valid(mob) or mob.is_queued_for_deletion() or not mob.is_visible_in_tree():
			continue
		if mob.creature_id == "crab" and not mob.reveal:
			continue
		var distance := point.distance_to(mob.global_position + Vector2(0,-11))
		if distance <= reach:
			reach = distance
			nearest = mob
	return nearest

func update_hover_inspection() -> void:
	var world = GameManager.world_node
	if world == null:
		return
	var selected = GameManager.get_selected_item()
	if not world.construction.moving.is_empty() or (selected != null and ItemDB.get_item(selected.id).get("category") == "structure" and not world.on_expedition):
		emit_hover("", "", -1.0)
		return
	var mpos := actor.mouse_in_world()
	if mpos.distance_to(actor.global_position) > 7.5 * FarmPlayer.TILE_SIZE:
		emit_hover("", "", -1.0)
		return
	if world.harbor.aimed(mpos):
		emit_hover("老潮 · 潮汐商团","[E] 聊天、交付本周委托。08:30 离开。",-1)
		return
	if world.voyage.on_skiff(mpos):
		emit_hover("朝阳金帆" if world.voyage.golden_sail() else "南岸帆船",world.voyage.objective(),-1.0)
		return

	if not world.in_interior:
		var mob = hovered_creature()
		if mob != null:
			var ratio := clampf(float(mob.hp) / float(maxi(1, mob.max_hp)), 0.0, 1.0)
			var detail := "生命：%d / %d" % [int(mob.hp), int(mob.max_hp)]
			var note = mob.get("combat_tip")
			if note != null:
				detail += " · " + String(note)
			emit_hover(String(mob.display_name), detail, ratio)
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
		var detail:=String(info.get("detail",""))
		var building:Dictionary=world.get_structure_info_at(mt.x,mt.y)
		var sid:=String(building.get("data",{}).get("id",""))
		if not building.is_empty() and not building.data.get("indestructible",false) and sid not in ["trap","crab_pot"] and ItemDB.get_item(sid).get("category")=="structure":
			detail+="\n按住鼠标中键拖动 · 保留内容"
		emit_hover(String(info.get("title", "")),detail,float(info.get("hp_ratio",-1.0)))

func emit_hover(title_s: String, detail_s: String, ratio: float) -> void:
	var sig := "%s|%s|%.2f" % [title_s, detail_s, ratio]
	if sig == _last_hover_sig:
		return
	_last_hover_sig = sig
	EventBus.hover_info_changed.emit(title_s, detail_s, ratio)

func update_interaction_hint() -> void:
	if GameManager.world_node!=null and not GameManager.world_node.construction.moving.is_empty():
		EventBus.interaction_prompt_changed.emit("搬动中 · 保留原有物品与加工进度")
		return
	if not actor.fishing.state.is_empty():
		EventBus.interaction_prompt_changed.emit(actor.fishing.prompt())
		return
	if GameManager.world_node!=null:
		if GameManager.world_node.voyage.on_skiff(actor.mouse_in_world()):
			EventBus.interaction_prompt_changed.emit("[右键 / E] 展开航海图" if GameManager.world_node.voyage.can_plan() else "[右键 / E] 查看归港记录")
			return
		if GameManager.world_node.harbor.can_greet(actor.mouse_in_world(),true):
			EventBus.interaction_prompt_changed.emit("[E] 与老潮聊聊 · 查看每周委托")
			return
		var target := actor.interaction.shore_target(actor.get_target_tile(),true)
		var fishery = GameManager.world_node.fishery
		if not GameManager.world_node.on_expedition and not GameManager.world_node.in_interior and not GameManager.world_node.ranch.flying and fishery.pots.has(target):
			EventBus.interaction_prompt_changed.emit(fishery.pot_hint(fishery.pots[target]))
			return
		var prop: Dictionary = GameManager.world_node.get_prop_at(target.x,target.y)
		if prop.get("type") in ["tree","tree_sapling"] and not GameManager.world_node.on_expedition and not GameManager.world_node.ranch.flying:
			var biome: String = GameManager.world_node.get_biome_at(target.x,target.y)
			var species: String = GameManager.world_node.generator.tree_species(target,biome,prop)
			var status := WorldGenerator.Trees.status(species,prop)
			EventBus.interaction_prompt_changed.emit("%s · %s   [L] 山海图鉴" % [ItemDB.trees[species].name,status])
			return
		if prop.get("type") in WorldGenerator.Shore.NAMES and not GameManager.world_node.ranch.flying and actor.fishing.state.is_empty():
			EventBus.interaction_prompt_changed.emit(WorldGenerator.Shore.hint(prop.type,prop,actor))
			return
		var clue: String=GameManager.world_node.mountain.hint()
		if clue.is_empty() and not GameManager.world_node.mountain.active:
			clue=GameManager.world_node.caves.hint()
		if not clue.is_empty():
			EventBus.interaction_prompt_changed.emit(clue)
			return
	var current = GameManager.get_selected_item()
	if current!=null and current.id=="home_swatches":
		EventBus.interaction_prompt_changed.emit("[左键] 在农舍内更换墙纸和地板")
		return
	if current != null and ItemDB.get_item(current.id).get("tool_type") == "fishing_rod" and not GameManager.world_node.in_interior:
		EventBus.interaction_prompt_changed.emit(actor.fishing.prompt())
		return
	if current != null and current.id == "cast_net":
		EventBus.interaction_prompt_changed.emit("[左键] 对准 4 格内的鱼群撒网 · 鱼群次日回来")
		return
	if current != null and current.id == "crab_pot":
		EventBus.interaction_prompt_changed.emit("[左键] 在紧挨河岸、海滩或桥面的水格下笼")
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
	if held.get("plant_tree",false):
		var species := String(held.get("tree_species",""))
		if species.is_empty():
			species = world.generator.tree_species(tt,world.get_biome_at(tt.x,tt.y))
		EventBus.interaction_prompt_changed.emit("[左键] 在草地或林地种下%s · 冬季休眠   [L] 山海图鉴"%ItemDB.trees[species].name)
		return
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
		if sid in ["farm_sign","display_plinth","aquarium"]:
			EventBus.interaction_prompt_changed.emit("[右键 / E] 布置"+ItemDB.get_item_name(sid))
			return
		if ItemDB.get_item(sid).get("ranch",false):
			if sid == "trough":
				EventBus.interaction_prompt_changed.emit("[右键 / E] 打开饲料槽（放任意食物，动物每天自动吃）   [V] 牧场手册")
			elif sid in world.ranch.ENCLOSURE_IDS:
				var yk_h: String = world.ranch.key_at(sinfo["anchor"])
				var near_tr: bool = actor.global_position.distance_to(world.ranch.enclosure_trough_pos(yk_h)) <= 36.0
				if near_tr:
					EventBus.interaction_prompt_changed.emit("[右键 / E] 打开%s舍内饲料槽   [V] 牧场手册" % ItemDB.get_item_name(sid))
				else:
					EventBus.interaction_prompt_changed.emit("[E] 管理%s   [Shift+E] 舍内饲料槽   [V] 牧场手册" % ItemDB.get_item_name(sid))
			else:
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
			"crab_pot":
				EventBus.interaction_prompt_changed.emit(world.fishery.pot_hint(sinfo.data))
				return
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
			"wood_gate":
				EventBus.interaction_prompt_changed.emit("[右键 / E] 开关木栅栏门")
				return
			"wood_fence":
				EventBus.interaction_prompt_changed.emit("[Shift + E] 切换木栅栏临时开口")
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
