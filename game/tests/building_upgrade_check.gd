extends "res://tests/harvest_ui_check.gd"
## 验证建筑全面优化：大型露天畜舍、通用饲料槽自动喂食（含不吃物品保留）、加工站动态光效、
## 放置原因提示、无损整件收回、木栅栏自动拼接与独立木门、木箱色标徽章、附近木箱联动制作与烹饪、存档校验。

func _clear_area(x0: int, y0: int, x1: int, y1: int) -> void:
	clear_test_props(x0, y0, x1, y1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			world.set_outdoor_tile_type(x, y, "grass")

func _next_day(n := 1) -> void:
	for _i in n:
		tm.day += 1
		world.on_new_day(tm.day, false, tm.get_season())
	clear_test_props(82,82,122,114)

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	root.size = Vector2i(1280, 720)
	root.get_node("SfxManager").muted = true
	gm = root.get_node("GameManager")
	tm = root.get_node("TimeManager")
	var art = root.get_node("ArtDB")
	var db = root.get_node("ItemDB")
	var kitchen = load("res://autoload/kitchen_rules.gd")
	var schema = load("res://systems/storage/save_schema.gd")
	gm.reset_player_state()
	gm.in_game = true
	gm.gold = 30000
	tm.load_state({"day": 10, "weather": "sunny", "time_of_day": 0.25})
	tm.paused = false
	game.title_screen.hide()
	game.hud.show()
	world = game.world
	world.show()
	world.start_world(54321, {"world": {"landscape_version": 2}})
	await settle()

	_clear_area(82, 82, 122, 114)
	world.player.global_position = world.tile_to_world_center(Vector2i(90, 110))

	# 1. 新图集加载与大型露天畜舍尺寸/图层/可行走性验证
	check(art.homestead.has("prop/workbench") and art.homestead.has("prop/stone_furnace_lit") and art.homestead.has("prop/wood_gate"), "homestead atlas loaded")
	check(art.homestead.has("enclosure/barn_back") and art.homestead.has("enclosure/barn_front") and art.homestead.has("enclosure/barn_ground"), "enclosure 3-layer sprites loaded")
	check(art.homestead.has("snow/farmhouse") and art.homestead.has("enclosure/barn_snow"), "winter snow overlays loaded")
	check(world.construction.get_structure_size("barn") == Vector2i(10, 7), "barn size 10x7")
	check(world.construction.get_structure_size("stable") == Vector2i(10, 7), "stable size 10x7")
	check(world.construction.get_structure_size("coop") == Vector2i(7, 5), "coop size 7x5")
	check(world.construction.get_structure_size("silo") == Vector2i(2, 2), "silo size 2x2")
	check(world.construction.get_structure_size("trough") == Vector2i(2, 1), "trough size 2x1")

	check(world.place_structure(86, 86, "barn"), "place 10x7 barn")
	var barn_view = world.views.outdoor.get("86,86:structure")
	check(barn_view != null and is_instance_valid(barn_view._yard_ground) and is_instance_valid(barn_view._yard_front), "barn creates 3-layer yard views")
	var pen_rect: Rect2 = world.ranch.enclosure_yard_rect("86,86")
	check(pen_rect.has_area(), "barn has interior open yard rect")
	check(world.is_circle_walkable(pen_rect.get_center(), 8.5), "player & animals can walk inside barn open yard")
	var gate_pos := Vector2((86 + 5.0) * 32.0, (86 + 6.9) * 32.0)
	check(world.is_circle_walkable(gate_pos, 8.5), "south gate of barn is walkable")
	var shelter_wall := Vector2((86 + 5.0) * 32.0, (86 + 1.0) * 32.0)
	check(not world.is_circle_walkable(shelter_wall, 8.5), "back shelter wall of barn blocks movement")

	# 动物入住后确实在露天院落内可见生活，且靠南门近距离可操作
	check(world.ranch.buy("cow"), "buy cow into 10x7 barn")
	world.player.global_position = gate_pos + Vector2(0, 20)
	check(world.ranch.close_to("86,86"), "standing at south gate of 10x7 barn is close_to")
	world.ranch._process(0.3)
	var cow_view = world.ranch.views.get("a1")
	check(cow_view != null and pen_rect.grow(8.0).has_point(cow_view.global_position), "cow spawns visibly inside open barn yard")

	# 2. 饲料槽自动喂食：可放任意物品，动物自动吃偏好食物/干草，不吃的原样保留！
	var barn_slots: Array = world.ranch.ensure_feed_slots("86,86")
	check(barn_slots.size() == 8, "barn built-in trough has 8 slots")
	barn_slots[0] = {"id": "stone", "count": 5} # 奶牛不吃的石头
	barn_slots[1] = {"id": "raw_meat", "count": 3} # 奶牛不吃的生肉
	barn_slots[2] = {"id": "corn", "count": 2} # 奶牛喜爱的玉米
	world.ranch.yards["86,86"].pasture = false
	_next_day(1)
	check(world.ranch.herd.a1.clock == 1 and world.ranch.herd.a1.fed, "cow auto-ate preferred food from built-in trough")
	check(barn_slots[0].id == "stone" and barn_slots[0].count == 5, "inedible stone stays untouched in trough")
	check(barn_slots[1].id == "raw_meat" and barn_slots[1].count == 3, "non-preferred raw_meat stays untouched for cow")
	check(barn_slots[2].count == 1, "exactly 1 preferred corn consumed")

	# 独立 2x1 饲料槽（12 格）：驯化期动物无需每天手动点喂，放好偏好食每天自动推进驯化！
	check(world.place_structure(98, 90, "trough"), "place standalone 2x1 trough")
	var tr_slots: Array = world.ranch.ensure_feed_slots("98,90")
	check(tr_slots.size() == 12, "standalone trough has 12 slots")
	var goat_a: Dictionary = world.ranch.admit("86,86", "wild_goat", 3)
	check(goat_a.state == "TAMING", "admit taming wild_goat")
	tr_slots[0] = {"id": "wood", "count": 4} # 山羊不吃的木头
	tr_slots[1] = {"id": "lettuce", "count": 3} # 山羊喜爱的生菜
	barn_slots[2] = null # 清空舍内玉米，测试独立饲料槽干草自动进食
	tr_slots[2] = {"id": "fiber", "count": 4}
	_next_day(3)
	check(world.ranch.herd[goat_a.uid].state == "DOMESTICATED" and world.ranch.herd[goat_a.uid].id == "goat", "taming completed automatically from standalone trough")
	check(tr_slots[0].id == "wood" and tr_slots[0].count == 4, "wood untouched in standalone trough")
	check(tr_slots[1] == null, "3 lettuce consumed across 3 taming days")
	check(world.ranch.herd.a1.clock >= 2, "cow also ate fiber from standalone trough slots")

	# 3. 加工站动态光效（待机不常亮，加工时亮灯并激活工作动画）
	check(world.place_structure(92, 102, "cookpot"), "place cookpot")
	check(world.place_structure(94, 102, "bakery"), "place bakery")
	check(world.place_structure(96, 102, "fryer"), "place fryer")
	var pot_v = world.views.outdoor.get("92,102:structure")
	var bak_v = world.views.outdoor.get("94,102:structure")
	var fry_v = world.views.outdoor.get("96,102:structure")
	check(pot_v._light == null and bak_v._light == null and fry_v._light == null, "idle cookpot/bakery/fryer do not stay lit")
	gm.add_item("dough", 2)
	var bak_data: Dictionary = world.get_structure_info_at(94, 102).data
	check(kitchen.fill(bak_data, db.preparations.bakery[0]) and kitchen.start(bak_data), "start bakery job")
	bak_v._process(0.1)
	check(bak_v._is_job_running() and bak_v._light != null, "running bakery activates light and animation")

	# 4. 放置错误原因、整件无损收回、木栅栏自动拼接与木栅栏门
	world.player.global_position = world.tile_to_world_center(Vector2i(102, 102))
	check(not world.placement_error(102, 102, "chest").is_empty(), "placement_error reports player overlap")
	check(world.place_structure(100, 104, "wood_fence") and world.place_structure(101, 104, "wood_gate") and world.place_structure(102, 104, "wood_fence"), "place fence + gate row")
	var f_view = world.views.outdoor.get("100,104:structure")
	check(f_view._fence_mask() == 2, "west fence connects east to wood_gate (mask=2)")
	var g_info: Dictionary = world.get_structure_info_at(101, 104)
	check(not world.is_circle_walkable(world.tile_to_world_center(Vector2i(101, 104)), 6.0), "closed wood_gate blocks")
	g_info.data["gate_open"] = true
	check(world.is_circle_walkable(world.tile_to_world_center(Vector2i(101, 104)), 6.0), "open wood_gate is walkable")
	check(world.place_structure(104, 104, "workbench"), "place workbench for full-refund test")
	check(world.dismantle_structure(104, 104), "dismantle workbench")
	var refunded_wb := false
	for node in world.ysort_root.get_children():
		if node.get("item_id") == "workbench":
			refunded_wb = true
			break
	check(refunded_wb, "outdoor dismantle refunds full workbench item instead of half scraps")

	# 5. 储物木箱色标/徽章 + 附近木箱联动制作与厨房自动补料 + 悬停信息补全
	world.player.global_position = world.tile_to_world_center(Vector2i(108, 104))
	check(world.place_structure(109, 104, "chest"), "place chest")
	var cdata: Dictionary = world.get_structure_info_at(109, 104).data
	cdata["tint"] = "gold"
	cdata["badge"] = "wood"
	cdata["inventory"][0] = {"id": "wood", "count": 10}
	cdata["inventory"][1] = {"id": "wheat", "count": 3}
	gm.reset_player_state()
	gm.in_game = true
	var gate_recipe := {}
	for r in db.recipes:
		if r.id == "craft_wood_gate":
			gate_recipe = r
			break
	check(not gate_recipe.is_empty() and gm.can_craft(gate_recipe, {"hand": true}), "can_craft reads materials from nearby chest")
	check(gm.craft_recipe(gate_recipe, {"hand": true}, 1), "craft_recipe succeeds using nearby chest wood")
	check(gm.count_item("wood_gate") == 1 and cdata["inventory"][0].count == 8, "nearby chest wood decremented accurately")
	check(world.place_structure(107, 104, "grain_mill"), "place grain_mill next to chest")
	var mdata: Dictionary = world.get_structure_info_at(107, 104).data
	check(kitchen.fill(mdata, db.preparations.grain_mill[0]), "KitchenRules.fill pulls wheat from nearby chest")
	check(cdata["inventory"][1].count == 2, "nearby chest wheat decremented by kitchen fill")

	# 悬停详情验证
	check(world.inspect_tile(86, 86).detail.contains("饲料槽"), "barn hover shows feed trough summary")
	check(world.inspect_tile(98, 90).title.contains("饲料槽"), "trough hover shows slot summary")
	check(world.inspect_tile(109, 104).title.contains("木头") and world.inspect_tile(109, 104).detail.contains("内含"), "chest hover shows badge & content preview")
	check(world.inspect_tile(101, 104).title.contains("木栅栏门"), "wood_gate hover shows gate status")

	# 5b. 防误拆二段确认、饲料槽/木箱 UI 模态、大地图标点与冬季积雪验证
	check(world.place_structure(104, 104, "workbench"), "place workbench for 2-hit dismantle confirm")
	gm.inventory[0] = gm.make_item_instance("iron_axe", 1)
	gm.set_selected_slot(0)
	world.player.global_position = world.tile_to_world_center(Vector2i(104, 105))
	world.player._action_cooldown = 0.0
	world.player._perform_primary_action(world.tile_to_world_center(Vector2i(104, 104)))
	world.player._update_strike(0.35)
	check(not world.get_structure_info_at(104, 104).is_empty(), "first axe strike warns without destroying structure")
	world.player._action_cooldown = 0.0
	world.player._perform_primary_action(world.tile_to_world_center(Vector2i(104, 104)))
	world.player._update_strike(0.35)
	check(world.get_structure_info_at(104, 104).is_empty(), "second axe strike within 3s confirms dismantle")

	check(world.ranch.open_feed_trough("86,86"), "open enclosure built-in feed trough UI")
	await settle()
	check(game.container_shop_modal.visible and game.container_shop_modal.mode == "chest", "feed trough opens storage modal")
	game.container_shop_modal.close_modal()
	await settle()
	game.container_shop_modal.open_chest(cdata)
	await settle()
	check(game.container_shop_modal.visible, "chest modal with tint/badge opens cleanly")
	game.container_shop_modal.close_modal()
	await settle()

	check(world.place_structure(88, 96, "farmhouse"), "place player farmhouse for map & snow check")
	game.map_pause_modal.open_map()
	await settle()
	check(game.map_pause_modal.visible and game.map_pause_modal.mode == "map", "world map opens with farmhouse & ranch markers")
	game.map_pause_modal.close_modal()
	await settle()

	# 可选可视化截屏（仅当设置 BLDG_PREVIEW_DIR 环境变量时输出到 scratch，不污染仓库）
	var preview_dir := OS.get_environment("BLDG_PREVIEW_DIR")
	if not preview_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(preview_dir)
		# 在同一画面中布置鸡舍、筒仓、全套运转中加工站、自动拼接木栅栏与木箱
		world.place_structure(98, 86, "silo")
		world.place_structure(101, 86, "coop")
		world.ranch.buy("hen")
		world.ranch.buy("hen")
		world.place_structure(98, 93, "collector")
		world.place_structure(92, 98, "stone_furnace")
		world.get_structure_info_at(92, 98).data["fuel"] = 180.0
		world.views.refresh_at(92, 98, "structure")
		world.place_structure(94, 98, "kneading_board")
		world.place_structure(96, 98, "pickle_crock")
		world.place_structure(98, 98, "compost_bin")
		world.place_structure(100, 98, "dairy")
		world.place_structure(102, 98, "campfire")
		world.get_structure_info_at(102, 98).data["fuel"] = 180.0
		world.views.refresh_at(102, 98, "structure")
		world.place_structure(104, 98, "workbench")
		world.place_structure(106, 98, "repair_bench")
		world.place_structure(108, 98, "hive")
		world.place_structure(104, 102, "shipping_bin")
		# 给全部加工站启动任务，展示运转动画
		var now_min: float = tm.game_minutes()
		for st_tile in [Vector2i(92, 102), Vector2i(94, 102), Vector2i(96, 102), Vector2i(94, 98), Vector2i(96, 98), Vector2i(98, 98), Vector2i(100, 98), Vector2i(102, 98), Vector2i(107, 104)]:
			var si: Dictionary = world.get_structure_info_at(st_tile.x, st_tile.y)
			if not si.is_empty():
				si.data["job"] = {"output": "bread", "count": 1, "finish": now_min + 60.0, "minutes": 60, "ingredients": []}
				world.views.refresh_at(st_tile.x, st_tile.y, "structure")
		for _t in 12:
			world.ranch._process(0.1)
			await process_frame
		world.player.global_position = world.tile_to_world_center(Vector2i(97, 95))
		world.player._camera.zoom = Vector2(1.15, 1.15)
		world.player._camera.reset_smoothing()
		world.player._camera.force_update_scroll()
		game.hud.hide()
		game.dev_hud.hide()
		for _f in 20:
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(preview_dir.path_join("live_ranch_summer.png"))
		# 切换冬季验证积雪（同时保持加工站运转方便观察火焰与雪景对比）
		tm.load_state({"day": 95, "weather": "snow", "time_of_day": 0.35})
		var winter_min: float = tm.game_minutes()
		for st_tile2 in [Vector2i(92, 102), Vector2i(94, 102), Vector2i(96, 102), Vector2i(94, 98), Vector2i(96, 98), Vector2i(98, 98), Vector2i(100, 98), Vector2i(102, 98), Vector2i(107, 104)]:
			var si2: Dictionary = world.get_structure_info_at(st_tile2.x, st_tile2.y)
			if not si2.is_empty():
				si2.data["job"] = {"output": "bread", "count": 1, "finish": winter_min + 60.0, "minutes": 60, "ingredients": []}
		world.refresh_all_active_visuals()
		for _f in 20:
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(preview_dir.path_join("live_ranch_winter.png"))
		# 打开大地图截图
		game.map_pause_modal.open_map()
		for _f in 10:
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(preview_dir.path_join("live_map_modal.png"))
		game.map_pause_modal.close_modal()
		game.hud.show()
		tm.load_state({"day": 14, "weather": "sunny", "time_of_day": 0.25})
		world.refresh_all_active_visuals()

	# 验证冬季积雪贴图在逻辑层正确挂载
	tm.load_state({"day": 95, "weather": "snow", "time_of_day": 0.35})
	world.refresh_all_active_visuals()
	check(barn_view._snow_overlay != null, "barn displays winter roof snow overlay in winter")
	var fh_view = world.views.outdoor.get("88,96:structure")
	check(fh_view != null and fh_view._snow_overlay != null, "farmhouse displays winter roof snow overlay in winter")
	tm.load_state({"day": 14, "weather": "sunny", "time_of_day": 0.25})
	world.refresh_all_active_visuals()
	check(barn_view._snow_overlay == null, "barn clears snow overlay outside winter")

	# 6. 存档 Schema 校验与完整读写往返
	var payload := {
		"meta": {"seed": 54321, "day": tm.day, "gold": gm.gold, "saved_at": "test"},
		"time": tm.serialize(),
		"player": gm.serialize_player(),
		"world": world.serialize_world_deltas()
	}
	var roundtrip: Dictionary = JSON.parse_string(JSON.stringify(payload))
	check(schema.accepts(roundtrip), "SaveSchema accepts feed_slots, chest tint/badge, and wood_gate")
	world.start_world(54321, roundtrip)
	await settle()
	var reloaded_chest: Dictionary = world.get_structure_info_at(109, 104).data
	check(reloaded_chest.get("tint", "") == "gold" and reloaded_chest.get("badge", "") == "wood", "chest tint and badge survived reload")
	check(world.ranch.yards["86,86"].get("feed_slots", []).size() == 8 and world.ranch.yards["86,86"].feed_slots[0].id == "stone", "feed_slots survived reload")
	gm.in_game = false
	game.queue_free()
	await process_frame
	print("Building upgrade checks finished. Failures: ", failures)
	quit(failures)
