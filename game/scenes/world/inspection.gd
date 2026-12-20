extends RefCounted
## 按地块内容生成悬停信息。
var world: MainWorld

func _init(owner: MainWorld) -> void:
	world = owner

func inspect_tile(tx: int, ty: int) -> Dictionary:
	if world.mountain.active:
		return world.mountain.inspect(Vector2i(tx,ty))
	if world.in_interior and world.get_tile_type(tx, ty) == "indoor_mat":
		return {"title": "农舍木门", "detail": "按 右键 或 E 推门回到室外庄园", "hp_ratio": -1.0}

	var crop := world.get_crop_at(tx, ty)
	if not crop.is_empty():
		var cid := String(crop.get("id", "radish"))
		var cdef := ItemDB.get_crop(cid)
		var cname := String(cdef.get("name", cid))
		if cdef.is_empty():
			return {"title": cname, "detail": "未识别的旧作物", "hp_ratio": -1.0}
		var step := CropRules.stage_name(cdef, crop)
		var fertility := world.get_fertility(tx,ty)
		var heading := "%s · %s  |  %s" % [cname, step, SoilRules.label(fertility)]
		var delta := SoilRules.harvest_delta(cdef)
		if bool(crop.get("mature", false)):
			var detail := "%s · %s · 地力 %+d" % [SoilRules.harvest_tip(cdef), CropRules.repeat_text(cdef),delta]
			if crop.has("quality"):
				heading += "  " + SoilRules.quality_name(crop.quality)
			if int(crop.get("runner_picks",0)) == 1:
				detail += " · 分株 +1"
			if world.cultivation.flower_bonus(tx, ty, cdef):
				detail += " · 授粉 +1"
			elif cdef.growth == "flower" and ItemDB.is_crop_in_season(cid, TimeManager.get_season()):
				detail += "\n盛花引蜂 · 周围 2 格果菜 +1"
			return {"title": heading + "（成熟）", "detail": detail, "hp_ratio": 1.0}
		var ratio := float(SoilRules.progress(crop)) / (10.0*CropRules.cycle_length(cdef,crop))
		var status := "休眠中 · %s 恢复生长" % ItemDB.format_crop_seasons(cid)
		if ItemDB.is_crop_in_season(cid, TimeManager.get_season()):
			var water := "已浇水" if world.get_tile_type(tx, ty) == "tilled_wet" else "待浇水"
			if cdef.get("water_edge", false) and world.cultivation.near_water(tx, ty):
				water = "临水自灌"
			status = "%s · %s还需 %d 天" % [water, "复收" if crop.get("regrowing", false) else "首收", SoilRules.remaining(cdef, crop, fertility)]
			status += "\n地力需求 %s · 生长速度 %d%%" % [str(int(cdef.min_fertility)) if cdef.min_fertility>0 else "不限", SoilRules.rate(cdef,fertility)*10]
		if CropRules.needs_trellis(cdef):
			status += " · 已搭架"
		return {"title": heading, "detail": status, "hp_ratio": clampf(ratio, 0.04, 0.97)}

	var sinfo := world.get_structure_info_at(tx, ty)
	if not sinfo.is_empty():
		var sdata: Dictionary = sinfo["data"]
		var sid := String(sdata.get("id", ""))
		if ItemDB.preparations.has(sid):
			var text := KitchenRules.status(sdata)
			return {"title":ItemDB.get_item_name(sid), "detail":text+" · 右键 / E 使用 · K 食谱", "hp_ratio":-1.0}
		match sid:
			"campfire":
				var f := float(sdata.get("fuel", 0.0))
				return {
					"title": "篝火（燃烧中）" if f > 0.0 else "篝火（已熄灭）",
					"detail": "剩余燃料 %.0f / 180 秒 · 可添柴或烤食" % f,
					"hp_ratio": clampf(f / 180.0, 0.0, 1.0)
				}
			"stone_furnace":
				var ff := float(sdata.get("fuel", 0.0))
				return {
					"title": "石制熔炉（炉火充沛）" if ff > 0.0 else "石制熔炉（未添燃料）",
					"detail": "炉火热量 %.0f / 240 · 按 E 投入木头/木炭冶炼铜/铁/金锭与钻石" % ff,
					"hp_ratio": clampf(ff / 240.0, 0.0, 1.0)
				}
			"sprinkler_t1", "sprinkler_t2", "sprinkler_t3":
				var sp_sz := int(ItemDB.get_item(sid).get("sprinkler_size", 3))
				return {
					"title": ItemDB.get_item_name(sid),
					"detail": "每日清晨自动浇灌周围 %d×%d（%d格）耕地 · 按 E 可立即手动喷淋一次" % [sp_sz, sp_sz, sp_sz * sp_sz],
					"hp_ratio": -1.0
				}
			"farmhouse":
				return {"title": "温馨农舍木屋", "detail": "按 右键 或 E 推门进入 14×12 恒温室内小屋！", "hp_ratio": -1.0}
			"indoor_bed":
				return {"title": "农舍舒适大木床", "detail": "黄昏或夜晚按 E 睡觉至天亮（+70生命并自动存档）", "hp_ratio": -1.0}
			"ruin_chest":
				var opened := bool(sdata.get("opened", false))
				return {
					"title": "古老遗迹宝箱（已开启）" if opened else "古老遗迹宝箱（未开启！）",
					"detail": "已被搜刮一空" if opened else "靠近按 右键 或 E 开启战利品与稀有装备！",
					"hp_ratio": -1.0
				}
			"shop_stall":
				return {"title": "月影商店", "detail": "按 右键 或 E 购买四季种子与扩容包 / 出售物资", "hp_ratio": -1.0}
			"trap":
				var tkey := "%d,%d" % [tx, ty]
				var tyard: Dictionary = world.ranch.yards.get(tkey, {})
				if world.ranch.trap_has_bunny(tkey):
					return {"title": "捕兔笼（已捕获野兔！）", "detail": "靠近按 E 或右键即可收入【活体野兔】", "hp_ratio": 1.0}
				elif bool(tyard.get("bait", false)):
					var bname := ItemDB.get_item_name(String(tyard.get("bait_item", "carrot")))
					return {"title": "捕兔笼（诱饵：%s）" % bname, "detail": "请远离陷阱 6 格以上，等待野兔慢慢靠近落网", "hp_ratio": -1.0}
				return {"title": "捕兔笼（空置）", "detail": "手持萝卜/胡萝卜按 E 或点击管理放入诱饵", "hp_ratio": -1.0}
			_:
				return {"title": ItemDB.get_item_name(sid), "detail": "可用斧头/镐子拆除", "hp_ratio": -1.0}

	var prop := world.get_prop_at(tx, ty)
	if not prop.is_empty():
		var ptype := String(prop.get("type", ""))
		var pnames := {
			"tree": "大树（需斧头）",
			"stump": "老树桩（需斧头）",
			"dead_tree": "枯树（需斧头）",
			"tree_sapling": "小树苗（成长中）",
			"rock": "岩石（石镐及以上）",
			"copper_vein": "黄铜矿脉（石镐及以上）",
			"iron_vein": "富铁矿脉（石镐及以上）",
			"gold_vein": "闪金矿脉（需铜镐/铁镐及以上）",
			"diamond_vein": "璀璨原钻矿脉（需铁镐/金镐及以上）",
			"ruin_pillar": "古老遗迹石柱（需镐子）",
			"berry_bush": "野生浆果丛",
			"grass_tuft": "野草丛",
			"wild_flower": "野花",
			"mushroom_patch": "野生蘑菇",
			"wild_radish": "野生萝卜",
			"twig_pile": "散落树枝（空手可捡）",
			"pebble_pile": "散落碎石（空手可捡）",
			"wild_hive": "野生蜂巢",
			"rabbit_burrow": "野兔洞"
		}
		var hp := int(prop.get("hp", 1))
		var mhp := maxi(1, int(prop.get("max_hp", hp)))
		var title_s := String(pnames.get(ptype, ptype))
		if ptype == "wild_hive":
			return {"title": "野生蜂巢", "detail": "耐久：%d / %d · 打破掉落蜂蜜、蜂蜡与【蜂后】（激怒蜂群！）" % [hp, mhp], "hp_ratio": clampf(float(hp) / float(mhp), 0.0, 1.0)}
		if ptype == "rabbit_burrow":
			return {"title": "野兔洞", "detail": "野兔受惊会逃进洞里 · 在洞口 3.5 格内放捕兔笼并加萝卜诱捕", "hp_ratio": -1.0}
		if ptype == "tree":
			var species := world.generator.tree_species(Vector2i(tx, ty), world.get_biome_at(tx, ty))
			title_s = {"pine": "松树", "maple": "枫树", "apple": "苹果树", "oak": "橡树"}[species] + "（需斧头）"
			if world.has_ripe_apple(tx, ty, prop):
				return {"title": "苹果树 · 已结果", "detail": "按 E 采摘，夏秋每 3 天结果一次", "hp_ratio": float(hp) / mhp}
		if mhp > 1:
			return {"title": title_s, "detail": "耐久：%d / %d" % [hp, mhp], "hp_ratio": clampf(float(hp) / float(mhp), 0.0, 1.0)}
		var detail_s := "按左键或 E 直接采集"
		if ptype == "berry_bush" and not bool(prop.get("has_fruit", true)):
			detail_s = "浆果已被采摘，过几天会重新结果"
		return {"title": title_s, "detail": detail_s, "hp_ratio": -1.0}

	if world.get_tile_type(tx,ty) == "pier":
		return {"title":"月影栈桥", "detail":"商船每天 07:50 靠岸，08:20 送货，08:30 离港。", "hp_ratio":-1.0}
	if world.get_tile_type(tx,ty) == "sand":
		return {"title":"海滩", "detail":"可以建造，种植请到草地或林地开垦。", "hp_ratio":-1.0}
	if world.get_tile_type(tx,ty) == "mountain":
		return {"title":"山脊", "detail":"从中央云巅南麓的山门按 E 登山。", "hp_ratio":-1.0}
	if world.caves.active:
		return {}
	if world.get_tile_type(tx,ty)=="cave_mouth":
		var i := world.caves.entrances.find(Vector2i(tx,ty))
		return {"title":world.caves.Layout.NAMES[i],"detail":"靠近按 E 下矿 · 每三天重塑 · B3、B6、B9 接通升降机","hp_ratio":-1.0}
	if not world.in_interior and world.generator.in_fog(world.tile_to_world_center(Vector2i(tx,ty))):
		return {"title":"裂雾", "detail":"浓雾封锁了海路，只有月影商船能穿过。", "hp_ratio":-1.0}
	if world.get_tile_type(tx,ty) in ["tilled_wet","tilled_dry"]:
		var fertility := world.get_fertility(tx,ty)
		var wet := "已浇水" if world.get_tile_type(tx,ty)=="tilled_wet" else "未浇水"
		return {"title":"耕地 · %s / 100" % SoilRules.label(fertility),
			"detail":wet+" · 左键播种或施肥 · G 查看作物需求", "hp_ratio":fertility/100.0}
	return {}
