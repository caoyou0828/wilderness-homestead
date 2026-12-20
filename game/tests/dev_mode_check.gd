extends SceneTree
## Headless verification for Developer Mode Phase 1:
## - Gating: disabled by default, F6/F7 and pause-menu debug shortcuts are reclaimed.
## - Time & weather controls, freeze time, season jump, autosave guard.
## - Survival & player toggles: god mode, lock hunger, infinite durability, free craft, speed scale.
## - Item & kit spawning (all kit item IDs valid), inventory clear.
## - Farming & processing helpers: water all, grow/mature all, fertility, finish jobs, refill fuel.
## - Safe reset when disabling DevMode.

var failures := 0
var assertions := 0

func check(cond: bool, reason: String) -> void:
	assertions += 1
	if not cond:
		push_error("dev_mode_check FAILED: " + reason)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func _press_key(main_node: Node, keycode: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = true
	ev.echo = false
	main_node._unhandled_input(ev)

func run() -> void:
	var gm = root.get_node("GameManager")
	var tm = root.get_node("TimeManager")
	var dm = root.get_node("DevMode")
	var db = root.get_node("ItemDB")
	var sm = root.get_node("SaveManager")

	var main_scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame

	# Start an in-memory world without touching real save slots
	gm.reset_player_state()
	tm.reset_for_new_game()
	gm.in_game = true
	tm.paused = false
	gm.ui_modal_open = false
	main_scene.world.visible = true
	main_scene.title_screen.visible = false
	main_scene.world.start_world(54321, {})
	await process_frame

	# 1. Default disabled state: F6/F7/F1 must NOT work and DevPanel/DevHudStrip stay hidden
	dm.set_enabled(false, false)
	main_scene.dev_hud.refresh_visibility()
	check(not dm.enabled, "DevMode disabled when turned off")
	check(not main_scene.dev_hud.visible, "DevHudStrip hidden when DevMode disabled")
	check(not main_scene.dev_panel.visible, "DevPanel hidden when DevMode disabled")

	var start_day: int = tm.day
	var start_speed: float = tm.speed_multiplier
	_press_key(main_scene, KEY_F6)
	check(is_equal_approx(tm.speed_multiplier, start_speed), "F6 ignored when DevMode disabled")
	_press_key(main_scene, KEY_F7)
	check(tm.day == start_day, "F7 skip-day ignored when DevMode disabled")
	_press_key(main_scene, KEY_F1)
	check(not main_scene.dev_panel.visible, "F1 panel toggle ignored when DevMode disabled")

	# Pause menu must not expose F6/F7 skip-day buttons when DevMode is disabled
	main_scene.map_pause_modal.open_pause()
	await process_frame
	var pause_texts := _collect_button_texts(main_scene.map_pause_modal)
	check(not pause_texts.any(func(t: String): return t.contains("跳至次日") or t.contains("F7")), "Pause menu has no skip-day button in normal mode")
	check(not pause_texts.any(func(t: String): return t.contains("时间倍率") or t.contains("F6")), "Pause menu has no time-speed button in normal mode")
	main_scene.map_pause_modal.close_modal()
	await process_frame

	# 2. Enable DevMode: HUD strip appears, F1/F6/F7 work, pause menu shows DevPanel shortcut (still no raw skip-day button)
	dm.set_enabled(true, false)
	dm.toggle_flag("disable_autosave")
	check(dm.is_autosave_disabled(), "autosave guard enabled for tests")
	check(main_scene.dev_hud.visible, "DevHudStrip visible when DevMode enabled in game")

	_press_key(main_scene, KEY_F1)
	check(main_scene.dev_panel.visible, "F1 opens DevPanel when DevMode enabled")
	check(gm.ui_modal_open, "DevPanel sets ui_modal_open")
	_press_key(main_scene, KEY_F1)
	check(not main_scene.dev_panel.visible, "F1 closes DevPanel")
	check(not gm.ui_modal_open, "Closing DevPanel clears ui_modal_open")

	_press_key(main_scene, KEY_F6)
	check(tm.speed_multiplier > 1.0, "F6 cycles speed when DevMode enabled")
	_press_key(main_scene, KEY_F7)
	check(tm.day == start_day + 1, "F7 advances day when DevMode enabled")
	check(sm.result_text(true).contains("DEV"), "Autosave result text reflects skipped autosave")

	# Time freeze, time-of-day, season jump, weather
	dm.set_time_speed(0.0)
	check(dm.is_time_frozen(), "0x sets freeze_time")
	var t_before: float = tm.time_of_day
	tm._process(10.0)
	check(is_equal_approx(tm.time_of_day, t_before), "Frozen time does not advance")
	dm.set_time_of_day(0.82, "午夜")
	check(tm.is_night(), "set_time_of_day(0.82) enters night")
	dm.jump_to_season("winter")
	check(tm.get_season() == "winter" and tm.get_season_day() == 1, "jump_to_season('winter') lands on winter day 1")
	dm.set_weather("snowy")
	check(tm.weather == "snowy", "set_weather('snowy') updates weather")

	# 3. Survival, durability, crafting, and player controls
	dm.toggle_flag("god_mode")
	var hp_before: float = gm.hp
	check(not main_scene.world.player.survival.take_damage(50.0, Vector2.RIGHT, false), "God mode blocks combat damage")
	check(not main_scene.world.player.survival.take_damage(20.0, Vector2.ZERO, true), "God mode blocks env damage")
	check(is_equal_approx(gm.hp, hp_before), "HP unchanged under god mode")

	dm.toggle_flag("lock_hunger")
	gm.hunger = 150.0
	main_scene.world.player.survival.spend_hunger(25.0)
	check(is_equal_approx(gm.hunger, 150.0), "Lock hunger prevents stamina/hunger spend")

	dm.toggle_flag("infinite_durability")
	dm.clear_inventory()
	dm.give_item("stone_axe", 1)
	var axe_dur_before: int = int(gm.inventory[0]["durability"])
	gm.damage_tool_in_slot(0, 5)
	check(int(gm.inventory[0]["durability"]) == axe_dur_before, "Infinite durability protects tools")

	dm.toggle_flag("free_craft")
	dm.clear_inventory()
	var wb_recipe: Dictionary = {}
	for r in db.recipes:
		if String(r.get("station", "")) == "workbench":
			wb_recipe = r
			break
	check(not wb_recipe.is_empty(), "Found workbench recipe for free-craft test")
	if not wb_recipe.is_empty():
		var ok_craft: bool = gm.craft_recipe(wb_recipe, {"hand": true, "workbench": false}, 1)
		check(ok_craft, "Free craft succeeds without materials or nearby workbench")
		check(gm.count_item(String(wb_recipe["output"])) >= int(wb_recipe.get("count", 1)), "Free craft adds output item")

	dm.set_speed_scale(2.5)
	check(is_equal_approx(dm.get_speed_scale(), 2.5), "Speed scale updated")
	dm.add_gold(1000)
	check(gm.gold >= 1000, "add_gold increases gold")
	dm.unlock_all_backpack_upgrades()
	check(gm.get_inventory_capacity() == 48, "unlock_all_backpack_upgrades expands bag to 48")

	# 4. Kits & item quality validation
	for kit in dm.KITS:
		for pair in kit["items"]:
			check(not db.get_item(String(pair[0])).is_empty(), "Kit item exists in ItemDB: " + String(pair[0]))
	dm.clear_inventory()
	check(dm.give_kit("starter_tools") > 0, "give_kit('starter_tools') grants kit items")
	check(gm.count_item("diamond_axe") == 1, "starter_tools includes diamond_axe")
	dm.clear_inventory()
	dm.give_item("wheat", 5, 3)
	check(gm.inventory[0] != null and int(gm.inventory[0].get("quality", 0)) == 3, "give_item preserves 3-star quality on crops")

	# 5. Farming & processing helpers
	dm.jump_to_season("spring")
	var world = main_scene.world
	var test_tile := Vector2i(WorldGenerator.get_center_tile().x, WorldGenerator.get_center_tile().y)
	var sp = world.split_tile(test_tile.x, test_tile.y)
	var ch = world._ensure_chunk(sp[0], sp[1])
	var lkey := "%d,%d" % [sp[2], sp[3]]
	ch.props.erase(lkey)
	ch.structures.erase(lkey)
	ch.crops.erase(lkey)
	world.set_outdoor_tile_type(test_tile.x, test_tile.y, "tilled_dry")
	dm.water_all_crops(true)
	check(world.get_outdoor_tile_type(test_tile.x, test_tile.y) == "tilled_wet", "water_all_crops wets dry tilled soil")
	dm.set_all_fertility(100)
	check(world.get_fertility(test_tile.x, test_tile.y) == 100, "set_all_fertility sets tile fertility to 100")
	check(world.plant_seed(test_tile.x, test_tile.y, "radish_seed"), "Planted test radish_seed")
	dm.grow_all_crops(true)
	var plant: Dictionary = world.get_crop_at(test_tile.x, test_tile.y)
	check(bool(plant.get("mature", false)), "grow_all_crops(true) matures crops immediately")

	# Processing job instant finish
	ch.structures["0,0"] = {
		"id": "grain_mill",
		"slots": [null, null, null, null],
		"job": {"output": "flour", "count": 1, "finish": tm.game_minutes() + 300.0, "minutes": 300, "ingredients": ["wheat"]}
	}
	check(dm.finish_all_processing_jobs() >= 1, "finish_all_processing_jobs detects active job")
	check(KitchenRules.minutes_left(ch.structures["0,0"]) == 0, "Processing job is immediately collectible")

	# 6. Disabling DevMode resets all runtime cheats cleanly
	dm.set_enabled(false, false)
	check(not dm.is_god_mode() and not dm.is_hunger_locked() and not dm.is_infinite_durability() and not dm.is_free_craft(), "Disabling DevMode resets all cheat flags")
	check(is_equal_approx(dm.get_speed_scale(), 1.0), "Disabling DevMode resets speed_scale to 1.0")
	check(is_equal_approx(tm.speed_multiplier, 1.0), "Disabling DevMode resets time speed_multiplier to 1.0")
	check(not main_scene.dev_hud.visible and not main_scene.dev_panel.visible, "Disabling DevMode hides Dev UI")

	main_scene.queue_free()
	await process_frame

	if failures == 0:
		print("dev_mode_check: ALL %d ASSERTIONS PASSED" % assertions)
		quit(0)
	else:
		push_error("dev_mode_check: %d failure(s) out of %d" % [failures, assertions])
		quit(1)

func _collect_button_texts(node: Node) -> Array[String]:
	var res: Array[String] = []
	if node is Button:
		res.append(node.text)
	for child in node.get_children():
		res.append_array(_collect_button_texts(child))
	return res
