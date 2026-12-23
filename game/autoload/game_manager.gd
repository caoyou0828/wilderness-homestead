extends Node
## 游戏会话和跨系统事件。背包、穿戴、交易与制作由独立模块管理。
const PlayerState := preload("res://systems/player/player_state.gd")
const Crafting := preload("res://systems/items/crafting.gd")
const HOTBAR_SLOTS := PlayerState.HOTBAR_SLOTS
const BASE_INVENTORY_SLOTS := PlayerState.BASE_INVENTORY_SLOTS
const SHIPPING_SLOTS := PlayerState.SHIPPING_SLOTS
const EQUIP_SLOTS := PlayerState.EQUIP_SLOTS
const LOOK_OPTIONS := PlayerState.LOOK_OPTIONS
const WEB_FONT_PATHS := [
	"res://assets/fonts/web_cjk.otf",
	"res://assets/fonts/web_cjk.ttf",
]
var _web_cjk_font: Font = null
var _web_composite_font: Font = null
var character := PlayerState.new()
var bag := character.bag
var loadout := character.loadout
var economy := character.economy
var crafting := Crafting.new(bag)
var smelting := preload("res://systems/items/smelting.gd").new(bag)

var world_seed: int = 123456
var active_save_slot: int = 1
var last_shipping_income: int = 0
var ui_modal_open: bool = false
var in_game: bool = false

# 游戏内共用的状态入口。数组、字典由各模块原地维护。
var max_hp: float:
	get: return character.max_hp
	set(value): character.max_hp = value
var hp: float:
	get: return character.hp
	set(value): character.hp = value
var max_hunger: float:
	get: return character.max_hunger
	set(value): character.max_hunger = value
var hunger: float:
	get: return character.hunger
	set(value): character.hunger = value
var gold: int:
	get: return character.gold
	set(value): character.gold = value
var selected_slot: int:
	get: return character.selected_slot
	set(value): character.selected_slot = value
var inventory: Array:
	get: return character.inventory
var appearance: Dictionary:
	get: return character.appearance
var equipment: Dictionary:
	get: return character.equipment
var active_buffs: Dictionary:
	get: return character.active_buffs
var map_markers: Array:
	get: return character.map_markers
var shipping_bin: Array:
	get: return character.shipping_bin
var purchased_upgrades: Array:
	get: return character.purchased_upgrades
var daily_shop_counts: Dictionary:
	get: return character.daily_shop_counts

# 运行期引用
var world_node: Node = null
var player_node: Node2D = null

func _ready() -> void:
	install_web_font()
	bag.overflowed.connect(_drop_overflow)
	_setup_input_map()
	reset_player_state()

func is_web() -> bool:
	return OS.has_feature("web")

func install_web_font(force: bool = false) -> bool:
	if not force and not is_web():
		return false
	var cjk: Font = null
	for path in WEB_FONT_PATHS:
		if ResourceLoader.exists(path):
			var loaded := load(path)
			if loaded is Font:
				cjk = loaded
				break
		if FileAccess.file_exists(path):
			var ff := FontFile.new()
			if ff.load_dynamic_font(path) == OK:
				cjk = ff
				break
	if cjk == null:
		return false
	_web_cjk_font = cjk
	var base_font: Font = ThemeDB.fallback_font
	var target_font: Font = cjk
	if base_font != null and base_font != cjk:
		var fv := FontVariation.new()
		fv.base_font = base_font
		var fallbacks: Array[Font] = []
		for existing in base_font.fallbacks:
			if existing != null and existing != cjk:
				fallbacks.append(existing)
		fallbacks.append(cjk)
		fv.fallbacks = fallbacks
		target_font = fv
	_web_composite_font = target_font
	ThemeDB.fallback_font = target_font
	var default_theme := ThemeDB.get_default_theme()
	if default_theme != null:
		default_theme.default_font = target_font
	var project_theme := ThemeDB.get_project_theme()
	if project_theme != null:
		project_theme.default_font = target_font
	return true

func is_web_fullscreen() -> bool:
	if is_web():
		return bool(JavaScriptBridge.eval("!!document.fullscreenElement"))
	return DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED

func set_web_fullscreen(enabled: bool) -> void:
	if is_web():
		var expr := "window.HomesteadWeb && typeof window.HomesteadWeb.setFullscreen === 'function' ? (window.HomesteadWeb.setFullscreen(%s), true) : false" % ("true" if enabled else "false")
		if bool(JavaScriptBridge.eval(expr)):
			return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED)

func toggle_web_fullscreen() -> void:
	set_web_fullscreen(not is_web_fullscreen())

func _drop_overflow(item_id: String, count: int) -> void:
	if world_node != null and player_node != null:
		world_node.spawn_dropped_item(player_node.global_position, item_id, count)

func _process(delta: float) -> void:
	if not in_game or TimeManager.paused or ui_modal_open:
		return
	loadout.tick(delta)

func _setup_input_map() -> void:
	_bind_keys("move_up", [KEY_W, KEY_UP])
	_bind_keys("move_down", [KEY_S, KEY_DOWN])
	_bind_keys("move_left", [KEY_A, KEY_LEFT])
	_bind_keys("move_right", [KEY_D, KEY_RIGHT])
	_bind_keys("sprint", [KEY_SHIFT])
	_bind_keys("dodge", [KEY_SPACE])
	_bind_keys("interact", [KEY_E])
	_bind_keys("mountain_return", [KEY_X])
	_bind_keys("toggle_inventory", [KEY_TAB, KEY_B])
	_bind_keys("toggle_map", [KEY_M])
	_bind_keys("toggle_almanac", [KEY_G])
	_bind_keys("toggle_cookbook", [KEY_K])
	_bind_keys("pause_menu", [KEY_ESCAPE, KEY_P] if is_web() else [KEY_ESCAPE])
	_bind_keys("toggle_dev_panel", [KEY_F1, KEY_QUOTELEFT])
	_bind_keys("debug_speed", [KEY_F6])
	_bind_keys("debug_next_day", [KEY_F7])

func _bind_keys(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	else:
		InputMap.action_erase_events(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.keycode = k
		InputMap.action_add_event(action, ev)

func reset_player_state() -> void:
	last_shipping_income = 0
	character.reset_player_state()

func give_starter_items() -> void:
	add_item("radish_seed", 2)
	add_item("wheat_seed", 2)
	add_item("berry", 2)
	add_item("potato_seed", 2)
	add_item("cucumber_seed", 1)
	add_item("trellis", 1)

func get_selected_item() -> Variant:
	return character.get_selected_item()

func set_selected_slot(idx: int) -> void:
	character.set_selected_slot(idx)

# 保留实体和界面共用的入口，模块间通过明确的背包实例传递状态。

func equip_from_inventory(inv_idx: int) -> bool:
	return loadout.equip_from_inventory(inv_idx)

func unequip_to_inventory(eslot: String, target_inv_idx: int = -1) -> bool:
	return loadout.unequip_to_inventory(eslot, target_inv_idx)

func get_equip_totals() -> Dictionary:
	return loadout.get_equip_totals()

func get_damage_multiplier() -> float:
	return loadout.get_damage_multiplier()

func apply_food_buff(buff_id: String, duration: float) -> void:
	loadout.apply_food_buff(buff_id, duration)

func get_active_buffs_text() -> String:
	return loadout.get_active_buffs_text()

func damage_tool_in_slot(slot_idx: int, amount: int = 1) -> void:
	loadout.damage_tool_in_slot(slot_idx, amount)

func is_tool_broken(slot: Variant) -> bool:
	return loadout.is_tool_broken(slot)

func get_repair_cost(slot: Dictionary) -> Dictionary:
	return loadout.get_repair_cost(slot)

func repair_inventory_slot(slot_idx: int) -> bool:
	return loadout.repair_inventory_slot(slot_idx)

func get_inventory_capacity() -> int:
	return bag.get_inventory_capacity()

func ensure_inventory_size() -> void:
	bag.ensure_inventory_size()

func make_item_instance(item_id: String, count: int = 1) -> Dictionary:
	return bag.make_item_instance(item_id, count)

func fresh_band(age: float) -> int:
	return bag.fresh_band(age)

func same_stack(a: Dictionary, b: Dictionary) -> bool:
	return bag.same_stack(a, b)

func merge_stack_age(dst: Dictionary, add_count: int, src_age: float) -> void:
	bag.merge_stack_age(dst, add_count, src_age)

func add_item(item_id: String, count: int = 1, custom_meta: Dictionary = {}) -> int:
	return bag.add_item(item_id, count, custom_meta)

func count_item(item_id: String) -> int:
	return bag.count_item(item_id)

func remove_item(item_id: String, count: int = 1) -> bool:
	return bag.remove_item(item_id, count)

func consume_slot(slot_idx: int, amount: int = 1) -> void:
	bag.consume_slot(slot_idx, amount)

func destroy_inventory_slot(slot_idx: int) -> bool:
	return bag.destroy_inventory_slot(slot_idx)

func sort_and_merge_inventory() -> void:
	bag.sort_and_merge_inventory()

func sort_container_array(arr: Array) -> void:
	bag.sort_container_array(arr)

func quick_stack_to_container(container_arr: Array) -> int:
	return bag.quick_stack_to_container(container_arr)

func has_ingredients(ingredients: Dictionary) -> bool:
	return bag.has_ingredients(ingredients)

func swap_slots(arr_a: Array, idx_a: int, arr_b: Array, idx_b: int) -> void:
	bag.swap_slots(arr_a, idx_a, arr_b, idx_b)

func split_slot_half(arr: Array, idx: int) -> void:
	bag.split_slot_half(arr, idx)

func transfer_slot_to_array(from_arr: Array, idx: int, to_arr: Array, require_sellable: bool = false) -> bool:
	return bag.transfer_slot_to_array(from_arr, idx, to_arr, require_sellable)

func nearby_chests() -> Array:
	if world_node != null and player_node != null and world_node.has_method("nearby_chest_inventories"):
		return world_node.nearby_chest_inventories(player_node.global_position)
	return []

func combined_item_counts() -> Dictionary:
	return Crafting.combined_counts(bag.counts(), nearby_chests())

func can_craft(recipe: Dictionary, nearby_stations: Dictionary) -> bool:
	return crafting.can_craft(recipe, nearby_stations, nearby_chests())

func craft_recipe(recipe: Dictionary, nearby_stations: Dictionary, times: int = 1) -> bool:
	return crafting.craft_recipe(recipe, nearby_stations, times, nearby_chests())

func add_or_cycle_map_marker(tx: int, ty: int) -> void:
	character.add_or_cycle_map_marker(tx, ty)

func remove_map_marker_near(tx: int, ty: int) -> void:
	character.remove_map_marker_near(tx, ty)

func modify_stats(d_hp: float, d_hunger: float) -> void:
	character.modify_stats(d_hp, d_hunger)

func add_gold(amount: int) -> void:
	economy.add_gold(amount)

func settle_new_day(slept_in_tent: bool, season_switched: bool = false) -> bool:
	var shipping_income := economy.settle_shipping()
	last_shipping_income = shipping_income

	if slept_in_tent:
		if hunger < 70.0:
			hunger = 70.0
		modify_stats(50.0, 0.0)

	if world_node != null:
		if season_switched:
			world_node.voyage.remember("season")
		if shipping_income > 0:
			world_node.voyage.remember("ship")
		if slept_in_tent and world_node.in_interior:
			world_node.voyage.remember("home")
		world_node.on_new_day(TimeManager.day, TimeManager.is_wet_weather(), TimeManager.get_season())

	var msg := "【%s 第 %d 天】（%s）" % [TimeManager.get_season_cn(), TimeManager.get_season_day(), TimeManager.get_weather_cn()]
	if season_switched:
		msg = "季节更替！欢迎进入" + msg
	if TimeManager.is_wet_weather():
		msg += " — 雨雪已自动滋润农田！"
	if shipping_income > 0:
		msg += " 出货收入 +%d 金！" % shipping_income
	EventBus.toast_requested.emit(msg, Color("#ffd54f"))
	EventBus.day_settled.emit(TimeManager.day, TimeManager.weather, shipping_income)

	return SaveManager.auto_save()

func serialize_player() -> Dictionary:
	return character.serialize_player(player_node)

func load_player_dict(d: Dictionary) -> void:
	character.load_player_dict(d)
