class_name ContainerShopModals
extends Control
## 各种设施共用的弹窗外壳。内容和操作交给对应的面板。

var mode: String = "none" # "none" | "chest" | "shipping" | "shop" | "cookpot" | "furnace" | "repair"
signal seed_info_requested(crop_id: String, season: String)

var _active_struct_data: Dictionary = {}

var _kitchen := preload("res://scenes/ui/kitchen_panel.gd").new()
var _refresh_pending := false
var _view := preload("res://scenes/ui/facility_view.gd").new()
var storage_panel := preload("res://scenes/ui/storage_panel.gd").new(_view)
var furnace_panel := preload("res://scenes/ui/furnace_panel.gd").new(_view)
var repair_panel := preload("res://scenes/ui/repair_panel.gd").new(_view)
var shop_panel := preload("res://scenes/ui/shop_panel.gd").new(_view)

# 对原有窗口观察者保持只读兼容。面板分别持有自身的状态。
var _frame: PanelContainer:
	get: return _view.frame
var _left_box: VBoxContainer:
	get: return _view.left
var _right_box: VBoxContainer:
	get: return _view.right
var _shop_tab: String:
	get: return shop_panel.current_tab
var _shop_scroll: ScrollContainer:
	get: return shop_panel.current_scroll

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	add_child(_view)
	_view.close_requested.connect(close_modal)
	_view.refresh_requested.connect(queue_refresh)
	shop_panel.inspect_requested.connect(inspect_seed)
	shop_panel.tab_changed.connect(refresh)
	storage_panel.setup_drag()
	EventBus.inventory_changed.connect(queue_refresh)
	EventBus.day_settled.connect(queue_refresh.unbind(3))

func queue_refresh() -> void:
	if visible and not _refresh_pending:
		_refresh_pending = true
		_flush.call_deferred()

func _flush() -> void:
	if _refresh_pending and visible:
		refresh()
	_refresh_pending = false

func _process(_delta: float) -> void:
	if visible:
		storage_panel.update_drag()

func _input(event: InputEvent) -> void:
	if visible:
		storage_panel.handle_input(event)

func _open(next_mode: String, data: Dictionary = {}) -> void:
	mode = next_mode
	_active_struct_data = data
	visible = true
	GameManager.ui_modal_open = true
	refresh()

func open_chest(chest_data: Dictionary) -> void:
	if not chest_data.has("inventory"):
		var slots := []
		slots.resize(16)
		chest_data["inventory"] = slots
	_open("chest", chest_data)

func open_cookpot(cookpot_data: Dictionary) -> void:
	_kitchen.reset()
	if not cookpot_data.has("id"):
		cookpot_data["id"] = "cookpot"
	if not cookpot_data.has("slots"):
		cookpot_data["slots"] = [null, null, null, null]
	_open("cookpot", cookpot_data)

func recipe_contents(station: String) -> Array:
	if mode == "cookpot" and _active_struct_data.id == station:
		return KitchenRules.ids(_active_struct_data.slots)
	return []

func inspect_recipe() -> void:
	var station := String(_active_struct_data.id)
	var target: Dictionary = _active_struct_data.get("job",{})
	if target.is_empty():
		target = KitchenRules.result(station, _active_struct_data.slots)
	if target.is_empty() or target.output=="wet_goop":
		var matches := KitchenRules.choices(station, _active_struct_data.slots)
		target = {} if matches.is_empty() else matches[0].recipe
	EventBus.open_recipe_requested.emit(station,target)

func resume_kitchen() -> void:
	if mode=="cookpot":
		show()
		GameManager.ui_modal_open = true

func open_furnace(furnace_data: Dictionary) -> void:
	if not furnace_data.has("fuel"):
		furnace_data["fuel"] = 0.0
	_open("furnace", furnace_data)

func open_repair() -> void:
	_open("repair")

func open_shipping_bin() -> void:
	_open("shipping")

func open_shop() -> void:
	shop_panel.reset()
	_open("shop")

func close_modal() -> void:
	if not visible:
		return
	var refresh_yard := String(_active_struct_data.get("yard_key", ""))
	var is_chest_struct: bool = mode == "chest" and not bool(_active_struct_data.get("mount_bag", false)) and not bool(_active_struct_data.get("feed_trough", false))
	storage_panel.close()
	furnace_panel.close()
	visible = false
	mode = "none"
	_active_struct_data = {}
	GameManager.ui_modal_open = false
	if GameManager.world_node != null:
		if not refresh_yard.is_empty():
			var yt: Vector2i = GameManager.world_node.ranch.tile(refresh_yard)
			GameManager.world_node.views.refresh_at(yt.x, yt.y, "structure")
		elif is_chest_struct:
			GameManager.world_node.refresh_interior_visuals() if GameManager.world_node.in_interior else GameManager.world_node.refresh_all_active_visuals()

func refresh() -> void:
	_refresh_pending = false
	_view.clear_columns(mode == "cookpot", mode == "shop")
	match mode:
		"chest":
			storage_panel.build(_active_struct_data.inventory, false, _active_struct_data.get("mount_bag", false), _active_struct_data)
		"shipping":
			storage_panel.build(GameManager.shipping_bin, true)
		"cookpot":
			_kitchen.build(_active_struct_data, _view.title, _view.subtitle, _view.left, _view.right)
		"furnace":
			furnace_panel.build(_active_struct_data)
		"repair":
			repair_panel.build()
		"shop":
			shop_panel.build()

func _transfer_single(from_arr: Array, idx: int, to_arr: Array, require_sellable: bool) -> void:
	GameManager.bag.transfer_single(from_arr, idx, to_arr, require_sellable)

func inspect_seed(cid: String = "") -> void:
	if visible and mode == "shop":
		hide()
		seed_info_requested.emit(cid, shop_panel.seed_season())

func resume_shop() -> void:
	if mode == "shop" and not visible:
		show()
		GameManager.ui_modal_open = true
