extends RefCounted
## 按地块内容生成悬停信息。
var world: MainWorld

func _init(owner: MainWorld) -> void:
	world = owner

func inspect_tile(tx: int, ty: int) -> Dictionary:
	if world.on_expedition:
		var forage := world.forage.inspect(Vector2i(tx,ty))
		if not forage.is_empty():
			return forage
	if world.mountain.active:
		return world.mountain.inspect(Vector2i(tx,ty))
	if world.caves.active:
		var cave = world.caves
		var tile := Vector2i(tx,ty)
		if tile == cave.layout.entry:
			return {"title":"青晶升梯","detail":"[E] 上行一层 · [Shift+E] 返回地面"}
		if tile == cave.layout.gate and (cave.state.open or "dig" not in cave.layout.quests):
			return {"title":cave.passage_name(), "detail":cave.gate_hint()}
		if cave.layout.bridges.has(tile):
			return {"title":"矿工栈桥", "detail":"可步行穿过，两岸相通"}
		if cave.layout.flooded.has(tile):
			return {"title":"沉没的栈桥", "detail":"扳下任一水闸，露出中央近道 · 仍可在这里垂钓"}
		if cave.layout.geodes.has(tile) and cave.layout.props.has(tile):
			var rock: Dictionary = cave.layout.props[tile]
			return {"title":"回声晶簇 · 石镐可采", "detail":"敲碎获得回声晶片 · 小地图显示矿脉 12 秒", "hp_ratio":float(rock.hp)/rock.max_hp}
		if cave.layout.tasks.has(tile) and not cave.state.done.has(str(tile)):
			var label: String = {"gear":"遗落的齿轮","rune":"沉睡的符文","shard":"封印紫晶","sluice":"暗河水闸","chime":"共鸣石钟","switch":"矿轨道岔"}[cave.layout.tasks[tile]]
			return {"title":label,"detail":cave.task_hint(tile)}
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
			if SoilRules.GIANTS.has(cid) and not world.harvest.giant_group(Vector2i(tx,ty),crop).is_empty():
				detail+="\n丰收奖  ★★★  "+ItemDB.get_item_name(SoilRules.GIANTS[cid])
			return {"title": heading + "（成熟）", "detail": detail, "hp_ratio": 1.0}
		var ratio := float(SoilRules.progress(crop)) / (10.0*CropRules.cycle_length(cdef,crop))
		var status := "休眠中 · %s 恢复生长" % ItemDB.format_crop_seasons(cid)
		if ItemDB.is_crop_in_season(cid, TimeManager.get_season()):
			var water := "已浇水" if world.get_tile_type(tx, ty) == "tilled_wet" else "待浇水"
			if cdef.get("water_edge", false) and world.cultivation.near_water(tx, ty):
				water = "临水自灌"
			status = "%s · %s还需 %d 天" % [water, "复收" if crop.get("regrowing", false) else "首收", SoilRules.remaining(cdef, crop, fertility)]
			status += "\n地力需求 %s · 生长速度 %d%%" % [str(int(cdef.min_fertility)) if cdef.min_fertility>0 else "不限", SoilRules.rate(cdef,fertility)*10]
		if SoilRules.GIANTS.has(cid) and int(crop.get("wet_days",0))>0:
			status+=" · 生长均值 %d/%d"%[SoilRules.average(crop),SoilRules.GIANT_MIN]
		if CropRules.needs_trellis(cdef):
			status += " · 已搭架"
		return {"title": heading, "detail": status, "hp_ratio": clampf(ratio, 0.04, 0.97)}

	var sinfo := world.get_structure_info_at(tx, ty)
	if not sinfo.is_empty():
		var sdata: Dictionary = sinfo["data"]
		var sid := String(sdata.get("id", ""))
		if sdata.has("job"):
			var left:=KitchenRules.minutes_left(sdata)
			var detail:="已完成 · 按 E 领取" if left==0 else "剩余 "+KitchenRules.estimate(left)
			var output:="%s ×%d"%[ItemDB.get_item_name(sdata.job.output),sdata.job.count]
			var progress:=1.0-float(left)/maxf(1.0,float(sdata.job.get("minutes",left)))
			return {"title":ItemDB.get_item_name(sid)+"  ·  "+output,"detail":detail,"hp_ratio":clampf(progress,0,1)}
		if ItemDB.get_item(sid).get("decor",false):
			var desc:=String(ItemDB.get_item(sid).desc)
			if sid=="farm_sign":
				desc="标记   "+ItemDB.get_item_name(sdata.get("sign","radish"))+" · 按 E 更换"
			elif not sdata.get("showcase",[]).is_empty():
				var labels:=PackedStringArray()
				for s in sdata.showcase:
					labels.append(ItemDB.get_item_name(s.id))
				desc="、".join(labels)+" · 按 E 管理"
			return {"title":ItemDB.get_item_name(sid),"detail":desc,"hp_ratio":-1.0}
		if ItemDB.preparations.has(sid):
			var text := KitchenRules.status(sdata)
			return {"title":ItemDB.get_item_name(sid), "detail":text+" · 右键 / E 使用 · K 食谱", "hp_ratio":-1.0}
		match sid:
			"crab_pot":
				var area := world.fishery.zone(sinfo.anchor)
				return {"title":"浮标蟹笼 · "+String(ItemDB.fisheries.zones[area].name),"detail":world.fishery.pot_hint(sdata)}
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
				return {"title": "月影商店", "detail": "右键或 E 买卖物资" + (" · N 寄信、修船和出航" if world.generator.island != null else ""), "hp_ratio": -1.0}
			"tide_lamp":
				return {"title":"雾铃航灯", "detail":"常亮 · 照亮周围 4.5 格，不消耗燃料。只照明，不取暖。", "hp_ratio":-1.0}
			"trap":
				var tkey := "%d,%d" % [sinfo.anchor.x, sinfo.anchor.y]
				var tyard: Dictionary = world.ranch.yards.get(tkey, {})
				if world.ranch.trap_has_bunny(tkey):
					return {"title": "捕兔笼（已捕获野兔！）", "detail": "靠近按 E 或右键即可收入【活体野兔】", "hp_ratio": 1.0}
				elif bool(tyard.get("bait", false)):
					var bname := ItemDB.get_item_name(String(tyard.get("bait_item", "carrot")))
					return {"title": "捕兔笼（诱饵：%s）" % bname, "detail": "请远离陷阱 6 格以上，等待野兔慢慢靠近落网", "hp_ratio": -1.0}
				return {"title": "捕兔笼（空置）", "detail": "手持萝卜/胡萝卜按 E 或点击管理放入诱饵", "hp_ratio": -1.0}
			"coop", "barn", "pigpen", "hutch", "kennel", "stable":
				var ykey := "%d,%d" % [sinfo.anchor.x, sinfo.anchor.y]
				var ydict: Dictionary = world.ranch.yards.get(ykey, {})
				var occ: int = world.ranch.occupancy(ykey)
				var cap: int = int(world.ranch.CAP.get(sid, 0))
				var feed_n: float = float(ydict.get("feed", 0.0))
				var f_used: int = world.ranch.feed_slot_used(ykey)
				var goods_n: int = ydict.get("goods", []).size()
				var pasture_s := "放牧开" if bool(ydict.get("pasture", true)) else "放牧关"
				var warn_s := " · ⚠ 缺草" if world.ranch.yard_needs_feed(ykey) else ""
				return {
					"title": "%s（%d / %d 只）" % [ItemDB.get_item_name(sid), occ, cap],
					"detail": "存草 %.1f · 饲料槽 %d/%d 格 · 待收 %d 组 · %s%s · E 管理 / Shift+E 开槽" % [feed_n, f_used, world.ranch.FEED_SLOTS_ENCLOSURE, goods_n, pasture_s, warn_s],
					"hp_ratio": -1.0
				}
			"silo":
				var skey := "%d,%d" % [sinfo.anchor.x, sinfo.anchor.y]
				var sdict: Dictionary = world.ranch.yards.get(skey, {})
				var t_cnt: int = world.ranch.nearby_all(skey, "trough").size()
				return {
					"title": "蓄料仓（存草 %.0f 份）" % float(sdict.get("feed", 0.0)),
					"detail": "已联动 %d 个 10 格内饲料槽 · 悬停可看范围连线 · 按 E 存取干草" % t_cnt,
					"hp_ratio": -1.0
				}
			"trough":
				var trkey := "%d,%d" % [sinfo.anchor.x, sinfo.anchor.y]
				var tr_used: int = world.ranch.feed_slot_used(trkey)
				var barns_n := 0
				for eid in world.ranch.ENCLOSURE_IDS:
					barns_n += world.ranch.nearby_all(trkey, eid).size()
				return {
					"title": "饲料槽（%d / %d 格）" % [tr_used, world.ranch.FEED_SLOTS_TROUGH],
					"detail": "覆盖周围 10 格内 %d 处畜舍 · 可放入任意食物，动物每天自动吃喜爱的食物 · 按 E 打开" % barns_n,
					"hp_ratio": -1.0
				}
			"collector":
				var ckey := "%d,%d" % [sinfo.anchor.x, sinfo.anchor.y]
				var cdict: Dictionary = world.ranch.yards.get(ckey, {})
				var cov: int = world.ranch.nearby_all(ckey, "hive").size()
				for eid in world.ranch.ENCLOSURE_IDS:
					cov += world.ranch.nearby_all(ckey, eid).size()
				return {
					"title": "自动收集箱（待收 %d 组）" % cdict.get("goods", []).size(),
					"detail": "自动收取周围 10 格内 %d 处畜舍与蜂箱产出 · 按 E 领取" % cov,
					"hp_ratio": -1.0
				}
			"hive":
				var hkey := "%d,%d" % [sinfo.anchor.x, sinfo.anchor.y]
				var hdict: Dictionary = world.ranch.yards.get(hkey, {})
				var h_state := "冬季休眠" if TimeManager.get_season() == "winter" else "采蜜中"
				return {
					"title": "养蜂箱（%s）" % h_state,
					"detail": "待收物资 %d 组 · 非冬季每 2 天产蜂蜜 · 按 E 查看与收取" % hdict.get("goods", []).size(),
					"hp_ratio": -1.0
				}
			"chest":
				var inv: Array = sdata.get("inventory", [])
				var used_c := 0
				var preview_names: Array[String] = []
				for sl in inv:
					if sl != null:
						used_c += 1
						if preview_names.size() < 3:
							preview_names.append("%s ×%d" % [ItemDB.get_item_name(String(sl.id)), int(sl.count)])
				var badge_s := String(sdata.get("badge", ""))
				var title_c := "储物木箱（%d/%d 格）" % [used_c, inv.size()]
				if not badge_s.is_empty():
					title_c = "储物木箱 · %s（%d/%d 格）" % [ItemDB.get_item_name(badge_s), used_c, inv.size()]
				var detail_c := ("内含：" + "、".join(preview_names) + (" …" if used_c > 3 else "") + " · 联动附近工坊/厨房") if used_c > 0 else "空箱 · 按 E 打开 · 支持设色标与图标徽章"
				return {"title": title_c, "detail": detail_c, "hp_ratio": -1.0}
			"shipping_bin":
				var scnt := 0
				var est := 0
				for sl in GameManager.shipping_bin:
					if sl != null:
						scnt += 1
						est += ItemDB.slot_price(sl) * int(sl.count)
				return {
					"title": "出货箱（%d 组待结算）" % scnt,
					"detail": "预计明日清晨自动结算 +%d 金币 · 按 E 放入可售物资" % est,
					"hp_ratio": -1.0
				}
			"workbench":
				return {"title": "木工工作台", "detail": "靠近按 Tab 打造金属工具、洒水器与建筑 · 自动联动周围 4 格木箱材料", "hp_ratio": -1.0}
			"repair_bench":
				return {"title": "铁砧修补台", "detail": "按 E 用少量材料将残血或破损工具武器修满耐久", "hp_ratio": -1.0}
			"tent":
				return {"title": "简易帐篷", "detail": "按 E 绑定复活点；黄昏或夜晚睡觉至天亮并自动存档", "hp_ratio": -1.0}
			"wood_fence":
				var open_f := bool(sdata.get("gate_open", false))
				return {"title": "木栅栏（临时开口）" if open_f else "木栅栏", "detail": "自动与相邻栅栏衔接 · Shift+E 切换开口 · 斧头敲两次无损收回", "hp_ratio": -1.0}
			"wood_gate":
				var open_g := bool(sdata.get("gate_open", false))
				return {"title": "木栅栏门（已打开）" if open_g else "木栅栏门（已关闭）", "detail": "按 E 开关通道门 · 斧头敲两次无损收回", "hp_ratio": -1.0}
			_:
				return {"title": ItemDB.get_item_name(sid), "detail": "斧头/镐子敲击两次无损收回", "hp_ratio": -1.0}

	var prop := world.get_prop_at(tx, ty)
	if not prop.is_empty():
		var ptype := String(prop.get("type", ""))
		if ptype in WorldGenerator.Shore.NAMES:
			return {"title":WorldGenerator.Shore.NAMES[ptype], "detail":WorldGenerator.Shore.hint(ptype,prop,world.player),
				"hp_ratio":float(prop.hp)/prop.max_hp if ptype=="coconut_palm" else -1.0}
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
		if ptype in ["tree","tree_sapling"]:
			var biome := world.get_biome_at(tx,ty)
			var tile := Vector2i(tx,ty)
			var species := world.generator.tree_species(tile,biome,prop)
			return WorldGenerator.Trees.inspect(species,prop,world.generator.grove_name(tile,biome))
		if mhp > 1:
			return {"title": title_s, "detail": "耐久：%d / %d" % [hp, mhp], "hp_ratio": clampf(float(hp) / float(mhp), 0.0, 1.0)}
		var detail_s := "按左键或 E 直接采集"
		if ptype == "berry_bush" and not bool(prop.get("has_fruit", true)):
			detail_s = "浆果已被采摘，过几天会重新结果"
		return {"title": title_s, "detail": detail_s, "hp_ratio": -1.0}

	if world.get_tile_type(tx,ty) == "pier":
		return {"title":"月影栈桥", "detail":"[N] 漂流日志 · 商船每天 07:50 靠岸，08:20 送货，08:30 离港。", "hp_ratio":-1.0}
	if world.get_tile_type(tx,ty) == "water":
		return world.fishery.inspect_water(Vector2i(tx,ty))
	if world.get_tile_type(tx,ty) == "sand":
		return {"title":"海滩 · "+WorldGenerator.Shore.tide_text(), "detail":"清晨、傍晚摸花蛤 · 按住 C 捉蟹 · 鱼影处更易上钩", "hp_ratio":-1.0}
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
