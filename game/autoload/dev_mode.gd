extends Node
## 开发者模式统一控制层：负责门控开关、运行时调试标志、安全归位以及全部一期调试能力。

signal state_changed()
signal panel_toggle_requested()

const SPEED_PRESETS := [1.0, 1.5, 2.0, 3.0]
const TIME_SPEED_PRESETS := [1.0, 5.0, 15.0, 30.0]

const KITS := [
	{
		"id": "starter_tools",
		"name": "全套钻石工具",
		"desc": "钻石斧/镐/锄/水壶、镰刀、鱼竿、钻石剑与火把",
		"items": [
			["diamond_axe", 1],
			["diamond_pickaxe", 1],
			["diamond_hoe", 1],
			["diamond_watering_can", 1],
			["sickle", 1],
			["fishing_rod", 1],
			["diamond_sword", 1],
			["torch", 1]
		]
	},
	{
		"id": "farming_pack",
		"name": "四季农耕灌溉包",
		"desc": "三级洒水器、藤架、高效复合肥与四季代表种子",
		"items": [
			["sprinkler_t1", 2],
			["sprinkler_t2", 2],
			["sprinkler_t3", 2],
			["trellis", 10],
			["rich_fertilizer", 20],
			["radish_seed", 10],
			["wheat_seed", 10],
			["potato_seed", 10],
			["tomato_seed", 10],
			["corn_seed", 10],
			["snow_lotus_seed", 10]
		]
	},
	{
		"id": "smelting_pack",
		"name": "矿冶建设包",
		"desc": "工作台、熔炉、修补台、农舍、木箱与四阶矿石燃料",
		"items": [
			["workbench", 1],
			["stone_furnace", 2],
			["repair_bench", 1],
			["farmhouse", 1],
			["chest", 4],
			["wood", 50],
			["stone", 50],
			["charcoal", 30],
			["copper_ore", 20],
			["iron_ore", 20],
			["gold_ore", 20],
			["raw_diamond", 10]
		]
	},
	{
		"id": "cooking_pack",
		"name": "烹饪加工礼包",
		"desc": "全套厨房加工站与常用调味/食材",
		"items": [
			["cookpot", 1],
			["grain_mill", 1],
			["compost_bin", 1],
			["pickle_crock", 1],
			["kneading_board", 1],
			["fryer", 1],
			["bakery", 1],
			["salt", 20],
			["cooking_oil", 20],
			["stream_fish", 10],
			["apple", 10],
			["potato", 10],
			["tomato", 10]
		]
	},
	{
		"id": "gear_pack",
		"name": "顶级防具补给包",
		"desc": "6部位顶级穿戴、草药膏与丰收蔬菜炖",
		"items": [
			["gold_crown", 1],
			["diamond_armor", 1],
			["ranger_leggings", 1],
			["iron_boots", 1],
			["fur_mantle", 1],
			["glow_ring", 1],
			["herb_salve", 10],
			["harvest_bowl", 10]
		]
	}
]

var enabled: bool = false
var god_mode: bool = false
var lock_hunger: bool = false
var infinite_durability: bool = false
var free_craft: bool = false
var freeze_time: bool = false
var disable_autosave: bool = false
var speed_scale: float = 1.0

var _session_forced: bool = false

func _ready() -> void:
	_session_forced = _has_launch_dev_flag()
	enabled = Preferences.dev_mode_enabled or _session_forced

func _has_launch_dev_flag() -> bool:
	for arg in OS.get_cmdline_args():
		if arg == "--dev" or arg == "--dev-mode":
			return true
	for arg in OS.get_cmdline_user_args():
		if arg == "--dev" or arg == "--dev-mode":
			return true
	if OS.has_feature("web") and DisplayServer.get_name() != "headless":
		var query := String(JavaScriptBridge.eval("window.location ? String(window.location.search || '') : ''"))
		if query.contains("dev=1") or query.contains("dev=true"):
			return true
	return false

func is_entry_visible() -> bool:
	return OS.is_debug_build() or Preferences.dev_mode_unlocked or enabled

func unlock() -> void:
	Preferences.set_dev_mode_unlocked(true)
	set_enabled(true, true)
	EventBus.toast_requested.emit("已解锁并开启开发者模式！游戏中按 F1 或 ` 打开工具面板。", Color("#80deea"))

func set_enabled(value: bool, persist: bool = true) -> void:
	var changed := (enabled != value)
	enabled = value
	if persist:
		Preferences.set_dev_mode_enabled(value)
	if not enabled:
		reset_runtime_cheats(false)
	if changed:
		state_changed.emit()

func reset_runtime_cheats(emit_signal: bool = true) -> void:
	god_mode = false
	lock_hunger = false
	infinite_durability = false
	free_craft = false
	freeze_time = false
	disable_autosave = false
	speed_scale = 1.0
	if TimeManager != null:
		TimeManager.speed_multiplier = 1.0
	if emit_signal:
		state_changed.emit()

func is_god_mode() -> bool:
	return enabled and god_mode

func is_hunger_locked() -> bool:
	return enabled and lock_hunger

func is_infinite_durability() -> bool:
	return enabled and infinite_durability

func is_free_craft() -> bool:
	return enabled and free_craft

func is_time_frozen() -> bool:
	return enabled and freeze_time

func is_autosave_disabled() -> bool:
	return enabled and disable_autosave

func get_speed_scale() -> float:
	return speed_scale if enabled else 1.0

func toggle_flag(flag_name: String) -> bool:
	if not enabled:
		return false
	var new_val := false
	match flag_name:
		"god_mode":
			god_mode = not god_mode
			new_val = god_mode
		"lock_hunger":
			lock_hunger = not lock_hunger
			new_val = lock_hunger
			if lock_hunger and GameManager != null:
				GameManager.hunger = GameManager.max_hunger
				GameManager.modify_stats(0.0, 0.0)
		"infinite_durability":
			infinite_durability = not infinite_durability
			new_val = infinite_durability
		"free_craft":
			free_craft = not free_craft
			new_val = free_craft
			EventBus.inventory_changed.emit()
		"freeze_time":
			freeze_time = not freeze_time
			new_val = freeze_time
		"disable_autosave":
			disable_autosave = not disable_autosave
			new_val = disable_autosave
		_:
			return false
	state_changed.emit()
	return new_val

func set_speed_scale(mult: float) -> void:
	if not enabled:
		return
	speed_scale = clampf(mult, 0.5, 5.0)
	state_changed.emit()
	EventBus.toast_requested.emit("[DEV] 角色移动倍率已设为 %.1fx" % speed_scale, Color("#80deea"))

func active_cheat_tags() -> Array[String]:
	var tags: Array[String] = []
	if not enabled:
		return tags
	if god_mode:
		tags.append("无敌")
	if lock_hunger:
		tags.append("锁饱食")
	if infinite_durability:
		tags.append("无限耐久")
	if free_craft:
		tags.append("免料制作")
	if freeze_time:
		tags.append("冻结时间")
	elif TimeManager != null and TimeManager.speed_multiplier > 1.01:
		tags.append("%.0fx时间" % TimeManager.speed_multiplier)
	if absf(speed_scale - 1.0) > 0.05:
		tags.append("%.1fx移速" % speed_scale)
	if disable_autosave:
		tags.append("停自动档")
	return tags

func request_toggle_panel() -> void:
	if not enabled:
		return
	panel_toggle_requested.emit()

# --- 1. 时间与天气 ---

func cycle_time_speed() -> float:
	if not enabled:
		return TimeManager.speed_multiplier
	freeze_time = false
	var cur := TimeManager.speed_multiplier
	var next_val := 1.0
	for preset in TIME_SPEED_PRESETS:
		if preset > cur + 0.1:
			next_val = preset
			break
	TimeManager.speed_multiplier = next_val
	state_changed.emit()
	EventBus.toast_requested.emit("[DEV] 时间流逝速度已切换为 %.0fx" % next_val, Color("#80deea"))
	return next_val

func set_time_speed(mult: float) -> void:
	if not enabled:
		return
	if mult <= 0.0:
		freeze_time = true
		TimeManager.speed_multiplier = 1.0
		EventBus.toast_requested.emit("[DEV] 时间流逝已冻结", Color("#80deea"))
	else:
		freeze_time = false
		TimeManager.speed_multiplier = clampf(mult, 0.25, 60.0)
		EventBus.toast_requested.emit("[DEV] 时间流逝速度：%.0fx" % TimeManager.speed_multiplier, Color("#80deea"))
	state_changed.emit()

func set_time_of_day(t: float, label: String = "") -> void:
	if not enabled or not GameManager.in_game:
		return
	TimeManager.set_time_of_day_dev(t)
	state_changed.emit()
	var desc := label if not label.is_empty() else TimeManager.get_clock_string()
	EventBus.toast_requested.emit("[DEV] 当前时段已切换为 %s（%s）" % [desc, TimeManager.get_clock_string()], Color("#80deea"))

func skip_days(count: int = 1) -> void:
	if not enabled or not GameManager.in_game:
		return
	var steps := clampi(count, 1, 30)
	for _i in range(steps):
		TimeManager.advance_to_next_morning(false)
	state_changed.emit()

func jump_to_season(season: String) -> void:
	if not enabled or not GameManager.in_game:
		return
	var idx := TimeManager.SEASONS.find(season)
	if idx < 0:
		return
	var year_base := (TimeManager.get_year() - 1) * TimeManager.DAYS_PER_SEASON * TimeManager.SEASONS.size()
	var target_day := year_base + idx * TimeManager.DAYS_PER_SEASON + 1
	if target_day <= TimeManager.day and TimeManager.get_season() != season:
		target_day += TimeManager.DAYS_PER_SEASON * TimeManager.SEASONS.size()
	elif TimeManager.get_season() == season and TimeManager.get_season_day() != 1:
		target_day = year_base + idx * TimeManager.DAYS_PER_SEASON + 1
	TimeManager.jump_to_day_dev(target_day)
	state_changed.emit()
	EventBus.toast_requested.emit("[DEV] 已跳转至 %s 第 %d 天（总第 %d 天）" % [TimeManager.get_season_cn(), TimeManager.get_season_day(), TimeManager.day], Color("#80deea"))

func set_weather(weather_name: String) -> void:
	if not enabled or not GameManager.in_game:
		return
	if not (weather_name in ["sunny", "rainy", "snowy"]):
		return
	TimeManager.set_weather_dev(weather_name)
	if TimeManager.is_wet_weather():
		water_all_crops(true)
	state_changed.emit()
	EventBus.toast_requested.emit("[DEV] 天气已切换为：%s" % TimeManager.get_weather_cn(), Color("#80deea"))

# --- 2. 角色与生存 ---

func refill_vitals() -> void:
	if not enabled or not GameManager.in_game:
		return
	GameManager.hp = GameManager.max_hp
	GameManager.hunger = GameManager.max_hunger
	GameManager.modify_stats(0.0, 0.0)
	if GameManager.world_node != null and GameManager.world_node.ranch != null:
		GameManager.world_node.ranch.poison = 0.0
		GameManager.world_node.ranch.web = 0.0
	SfxManager.play("eat")
	EventBus.toast_requested.emit("[DEV] 已恢复满生命、满饱食并清除负面状态", Color("#81c784"))

func add_gold(amount: int) -> void:
	if not enabled or not GameManager.in_game:
		return
	GameManager.add_gold(amount)
	SfxManager.play("coin")
	EventBus.toast_requested.emit("[DEV] 金币 %+d（当前：%d）" % [amount, GameManager.gold], Color("#ffd54f"))

func set_gold(amount: int) -> void:
	if not enabled or not GameManager.in_game:
		return
	var delta := maxi(0, amount) - GameManager.gold
	GameManager.add_gold(delta)
	EventBus.toast_requested.emit("[DEV] 金币已设为 %d" % GameManager.gold, Color("#ffd54f"))

func unlock_all_backpack_upgrades() -> int:
	if not enabled or not GameManager.in_game:
		return 0
	var added := 0
	for upg in ["backpack_1", "backpack_2"]:
		if not GameManager.purchased_upgrades.has(upg):
			GameManager.purchased_upgrades.append(upg)
			added += 1
	GameManager.ensure_inventory_size()
	EventBus.inventory_changed.emit()
	if added > 0:
		SfxManager.play("coin")
		EventBus.toast_requested.emit("[DEV] 已解锁全部背包扩容（当前容量：%d 格）" % GameManager.get_inventory_capacity(), Color("#81c784"))
	else:
		EventBus.toast_requested.emit("[DEV] 背包已为最大容量（%d 格）" % GameManager.get_inventory_capacity(), Color("#b0bec5"))
	return added

func reset_daily_shop_limits() -> void:
	if not enabled or not GameManager.in_game:
		return
	GameManager.daily_shop_counts.clear()
	EventBus.toast_requested.emit("[DEV] 已重置今日货摊全部限购次数", Color("#80deea"))

func apply_buff(buff_id: String, duration: float = 300.0) -> void:
	if not enabled or not GameManager.in_game:
		return
	GameManager.apply_food_buff(buff_id, duration)
	EventBus.equipment_changed.emit()

func clear_buffs() -> void:
	if not enabled or not GameManager.in_game:
		return
	GameManager.active_buffs.clear()
	EventBus.equipment_changed.emit()
	EventBus.toast_requested.emit("[DEV] 已清除全部料理增益", Color("#b0bec5"))

# --- 3. 物品与套装 ---

func give_item(item_id: String, count: int = 1, quality: int = 0) -> int:
	if not enabled or not GameManager.in_game:
		return 0
	var def := ItemDB.get_item(item_id)
	if def.is_empty():
		return 0
	var qty := maxi(1, count)
	var meta := {}
	if quality > 0 and (def.has("harvest") or def.has("animal_product")):
		meta["quality"] = clampi(quality, 0, 3)
	var rem := GameManager.add_item(item_id, qty, meta)
	if rem > 0 and GameManager.world_node != null and GameManager.player_node != null:
		GameManager.world_node.spawn_dropped_item(GameManager.player_node.global_position, item_id, rem, true, int(meta.get("quality", 0)))
	SfxManager.play("pickup")
	var q_text := (" " + SoilRules.quality_name(int(meta["quality"]))) if meta.has("quality") else ""
	var msg := "[DEV] 已发放 %s%s ×%d" % [ItemDB.get_item_name(item_id), q_text, qty]
	if rem > 0:
		msg += "（%d 个放在脚边）" % rem
	EventBus.toast_requested.emit(msg, Color("#81c784"))
	return qty

func give_kit(kit_id: String) -> int:
	if not enabled or not GameManager.in_game:
		return 0
	for kit in KITS:
		if String(kit["id"]) != kit_id:
			continue
		var total_kinds := 0
		var dropped := 0
		for pair in kit["items"]:
			var iid := String(pair[0])
			var qty := int(pair[1])
			if ItemDB.get_item(iid).is_empty():
				continue
			var rem := GameManager.add_item(iid, qty, {})
			if rem > 0 and GameManager.world_node != null and GameManager.player_node != null:
				GameManager.world_node.spawn_dropped_item(GameManager.player_node.global_position, iid, rem, true, 0)
				dropped += rem
			total_kinds += 1
		SfxManager.play("pickup")
		var msg := "[DEV] 已发放预设包「%s」（%d 种物品）" % [kit["name"], total_kinds]
		if dropped > 0:
			msg += "，溢出 %d 件已放脚边" % dropped
		EventBus.toast_requested.emit(msg, Color("#ffe082"))
		return total_kinds
	return 0

func clear_inventory() -> void:
	if not enabled or not GameManager.in_game:
		return
	for i in range(GameManager.inventory.size()):
		GameManager.inventory[i] = null
	EventBus.inventory_changed.emit()
	SfxManager.play("ui_click")
	EventBus.toast_requested.emit("[DEV] 已清空全部背包物品", Color("#ef9a9a"))

func clear_dropped_items() -> int:
	if not enabled or not GameManager.in_game or GameManager.world_node == null:
		return 0
	var removed := 0
	for node in GameManager.world_node.ysort_root.get_children():
		if node is DroppedItem:
			node.queue_free()
			removed += 1
	EventBus.toast_requested.emit("[DEV] 已清理地面掉落物 %d 处" % removed, Color("#b0bec5"))
	return removed

# --- 4. 农田与加工 ---

func water_all_crops(silent: bool = false) -> int:
	if not enabled or not GameManager.in_game or GameManager.world_node == null:
		return 0
	var world = GameManager.world_node
	var count := 0
	for ckey in world.chunks.keys():
		var cdata: Dictionary = world.chunks[ckey]
		var tiles: PackedStringArray = cdata["tiles"]
		var changed := false
		for i in range(tiles.size()):
			if tiles[i] == "tilled_dry":
				tiles[i] = "tilled_wet"
				count += 1
				changed = true
		if changed:
			cdata["dirty"] = true
			world.views.redraw_terrain(String(ckey))
	if not silent:
		SfxManager.play("water")
		EventBus.toast_requested.emit("[DEV] 已浇湿全部农田（%d 格）" % count, Color("#4fc3f7"))
	return count

func grow_all_crops(instant_mature: bool = true) -> int:
	if not enabled or not GameManager.in_game or GameManager.world_node == null:
		return 0
	var world = GameManager.world_node
	var affected := 0
	for ckey in world.chunks.keys():
		var cdata: Dictionary = world.chunks[ckey]
		var crops: Dictionary = cdata.get("crops", {})
		if crops.is_empty():
			continue
		var parts := String(ckey).split(",")
		var cx := int(parts[0])
		var cy := int(parts[1])
		for lkey in crops.keys():
			var plant: Dictionary = crops[lkey]
			if bool(plant.get("mature", false)):
				continue
			var cdef := ItemDB.get_crop(String(plant.get("id", "")))
			if cdef.is_empty():
				continue
			var fert := int(cdata.get("fertility", {}).get(lkey, SoilRules.DEFAULT))
			if instant_mature:
				var goal := int(cdef.regrow_days if plant.get("regrowing", false) else cdef.grow_days)
				plant["days_grown"] = goal
				plant["tenths"] = 0
				plant["mature"] = true
				var wet_days := maxi(1, int(plant.get("wet_days", 0)))
				var avg := int(plant.get("soil_sum", fert)) / wet_days if plant.has("soil_sum") else fert
				plant["quality"] = SoilRules.grade(avg, randi_range(0, 99))
			else:
				SoilRules.grow(cdef, plant, fert, false)
			cdata["dirty"] = true
			affected += 1
			var lp := String(lkey).split(",")
			var tx := cx * MainWorld.CHUNK_SIZE + int(lp[0])
			var ty := cy * MainWorld.CHUNK_SIZE + int(lp[1])
			if world.views.terrains.has(ckey):
				world.views.refresh_at(tx, ty, "crop")
	SfxManager.play("pickup")
	var action_name := "一键催熟" if instant_mature else "推进 1 天生长"
	EventBus.toast_requested.emit("[DEV] 已对 %d 株作物执行「%s」" % [affected, action_name], Color("#81c784"))
	return affected

func set_all_fertility(amount: int = 100) -> int:
	if not enabled or not GameManager.in_game or GameManager.world_node == null:
		return 0
	var world = GameManager.world_node
	var target := clampi(amount, 0, 100)
	var updated := 0
	for ckey in world.chunks.keys():
		var cdata: Dictionary = world.chunks[ckey]
		var tiles: PackedStringArray = cdata["tiles"]
		var changed := false
		for ly in range(MainWorld.CHUNK_SIZE):
			for lx in range(MainWorld.CHUNK_SIZE):
				var t := tiles[ly * MainWorld.CHUNK_SIZE + lx]
				if t == "tilled_dry" or t == "tilled_wet":
					if not cdata.has("fertility"):
						cdata["fertility"] = {}
					cdata["fertility"]["%d,%d" % [lx, ly]] = target
					updated += 1
					changed = true
		if changed:
			cdata["dirty"] = true
			world.views.redraw_terrain(String(ckey))
	SfxManager.play("till")
	EventBus.toast_requested.emit("[DEV] 已将 %d 格耕地地力设为 %d（%s）" % [updated, target, SoilRules.label(target)], Color("#b8ff90"))
	return updated

func finish_all_processing_jobs() -> int:
	if not enabled or not GameManager.in_game or GameManager.world_node == null:
		return 0
	var world = GameManager.world_node
	var now_min := TimeManager.game_minutes()
	var finished := 0
	for ckey in world.chunks.keys():
		var cdata: Dictionary = world.chunks[ckey]
		var structs: Dictionary = cdata.get("structures", {})
		var parts := String(ckey).split(",")
		var cx := int(parts[0])
		var cy := int(parts[1])
		for skey in structs.keys():
			var s: Dictionary = structs[skey]
			if s.has("job") and s.job is Dictionary:
				s.job["finish"] = now_min
				cdata["dirty"] = true
				finished += 1
				var lp := String(skey).split(",")
				world.views.refresh_at(cx * MainWorld.CHUNK_SIZE + int(lp[0]), cy * MainWorld.CHUNK_SIZE + int(lp[1]), "structure")
	for skey2 in world.interior_data.get("structures", {}).keys():
		var s2: Dictionary = world.interior_data["structures"][skey2]
		if s2.has("job") and s2.job is Dictionary:
			s2.job["finish"] = now_min
			finished += 1
			world.views.refresh_indoor_structure(String(skey2))
	SfxManager.play("cook_done")
	EventBus.toast_requested.emit("[DEV] 已立即完成 %d 台加工设备的当前队列" % finished, Color("#ffe082"))
	return finished

func refill_all_fuels() -> int:
	if not enabled or not GameManager.in_game or GameManager.world_node == null:
		return 0
	var world = GameManager.world_node
	var filled := 0
	for ckey in world.chunks.keys():
		var cdata: Dictionary = world.chunks[ckey]
		var structs: Dictionary = cdata.get("structures", {})
		var parts := String(ckey).split(",")
		var cx := int(parts[0])
		var cy := int(parts[1])
		for skey in structs.keys():
			var s: Dictionary = structs[skey]
			var sid := String(s.get("id", ""))
			if sid == "campfire" or sid == "stone_furnace":
				s["fuel"] = 300.0
				cdata["dirty"] = true
				filled += 1
				var lp := String(skey).split(",")
				world.views.refresh_at(cx * MainWorld.CHUNK_SIZE + int(lp[0]), cy * MainWorld.CHUNK_SIZE + int(lp[1]), "structure")
	for skey2 in world.interior_data.get("structures", {}).keys():
		var s2: Dictionary = world.interior_data["structures"][skey2]
		if String(s2.get("id", "")) == "stone_furnace":
			s2["fuel"] = 300.0
			filled += 1
			world.views.refresh_indoor_structure(String(skey2))
	SfxManager.play("craft")
	EventBus.toast_requested.emit("[DEV] 已为 %d 座篝火/熔炉填满燃料" % filled, Color("#ffb74d"))
	return filled
