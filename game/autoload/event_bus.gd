extends Node
## 全局事件信号总线（解耦世界、玩家、时间、季节、背包装备、烹饪与 UI）

signal inventory_changed()
signal equipment_changed()
signal hotbar_selection_changed(slot_index: int)
signal player_stats_changed(hp: float, max_hp: float, hunger: float, max_hunger: float, gold: int)
signal player_died()
signal player_respawned(pos: Vector2)

signal time_updated(day: int, time_of_day: float, phase: String)
signal day_settled(new_day: int, weather: String, shipping_income: int)
signal weather_changed(weather: String)
signal season_changed(new_season: String)

signal toast_requested(text: String, color: Color)
signal floating_text_requested(world_pos: Vector2, text: String, color: Color)
signal interaction_prompt_changed(text: String)
signal hover_info_changed(title: String, detail: String, hp_ratio: float)

signal open_chest_requested(structure_data: Dictionary)
signal open_cookpot_requested(structure_data: Dictionary)
signal open_recipe_requested(station: String, recipe: Dictionary)
signal open_furnace_requested(structure_data: Dictionary)
signal open_repair_requested()
signal open_shipping_bin_requested()
signal open_shop_requested()
signal open_pause_requested()
signal close_all_modals_requested()

signal nearby_stations_changed(stations: Dictionary)
signal interior_changed(in_interior: bool)
signal chunk_explored(chunk_coord: Vector2i)
signal map_markers_changed()
signal world_ready()
signal game_saved(slot: int)
signal save_slots_changed(slot: int, message: String, ok: bool)
signal sleep_prompt_requested(is_indoor_bed: bool)
signal transition_requested(kind: String, payload: Dictionary)
