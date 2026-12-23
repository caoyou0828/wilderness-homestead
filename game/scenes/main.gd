extends Node
## 根场景调度器：串联世界层、常驻 HUD、行囊纸娃娃制作、木箱/烹饪锅/商店、标点大地图、暂停菜单与标题界面

var world: MainWorld
var ui_layer := preload("res://scenes/ui/interface_layer.gd").new()
var hud: HUDOverlay
var inv_modal: InventoryCraftModal
var container_shop_modal: ContainerShopModals
var map_pause_modal: MapAndPauseModals
var title_screen: TitleScreen
var pasture := preload("res://scenes/ui/pasture.gd").new()
var cookbook := preload("res://scenes/ui/cookbook.gd").new()
var almanac := preload("res://scenes/ui/crop_almanac.gd").new()
var nature_guide := preload("res://scenes/ui/nature_guide.gd").new()
var home_book := preload("res://scenes/ui/home_book.gd").new()
var journal := preload("res://scenes/ui/drift_journal.gd").new()
var intro_cards := preload("res://scenes/ui/intro_cards.gd").new()
var transition := preload("res://scenes/ui/transition_overlay.gd").new()
var mount_picker := preload("res://scenes/ui/mount_picker.gd").new()
var dev_hud := preload("res://scenes/ui/dev_hud_strip.gd").new()
var dev_panel := preload("res://scenes/ui/dev_panel.gd").new()

const R_HOLD_THRESHOLD := 0.35
var _r_down := false
var _r_hold_time := 0.0
var _r_long_fired := false

func _ready() -> void:
	world = MainWorld.new()
	world.name = "MainWorld"
	world.visible = false
	add_child(world)

	add_child(ui_layer)

	hud = HUDOverlay.new()
	hud.visible = false
	ui_layer.attach(hud, Vector2(940, 520))

	inv_modal = InventoryCraftModal.new()
	ui_layer.attach(inv_modal, Vector2(1180, 653))

	container_shop_modal = ContainerShopModals.new()
	ui_layer.attach(container_shop_modal, Vector2(1080, 628))

	map_pause_modal = MapAndPauseModals.new()
	map_pause_modal.request_return_to_title.connect(_return_to_title)
	map_pause_modal.request_load_slot.connect(_on_load_game)
	map_pause_modal.request_replay_intro.connect(_on_replay_intro_in_game)
	ui_layer.attach(map_pause_modal, Vector2(856, 608))

	ui_layer.attach(almanac, Vector2(1140, 656))
	ui_layer.attach(nature_guide, Vector2(1140, 656))
	ui_layer.attach(journal, Vector2(1140, 656))
	ui_layer.attach(home_book, Vector2(1140, 656))
	EventBus.open_home_book.connect(func(id: String, at: Vector2i, data: Dictionary):
		if not GameManager.in_game or TimeManager.paused or transition.is_active():
			return
		_close_all_modals()
		home_book.open_modal(world,id,at,data)
	)
	journal.closed.connect(hud.refresh_journal)
	EventBus.open_journal_requested.connect(_toggle_journal)
	container_shop_modal.seed_info_requested.connect(almanac.open_modal)
	almanac.closed.connect(container_shop_modal.resume_shop)

	ui_layer.attach(pasture, Vector2(1140, 656))
	world.ranch.requested.connect(func(tab: String, key: String):
		_close_all_modals()
		pasture.open_modal(world.ranch,tab,key)
	)
	ui_layer.attach(cookbook, Vector2(1140, 656))
	cookbook.closed.connect(container_shop_modal.resume_kitchen)
	cookbook.fire_craft_requested.connect(func(dish: String):
		_close_all_modals()
		inv_modal.open_modal("roast")
		inv_modal.catalog.find_output(dish)
	)
	EventBus.open_recipe_requested.connect(_read_recipe)

	title_screen = TitleScreen.new()
	title_screen.start_new_game_requested.connect(_on_start_new_game)
	title_screen.load_game_requested.connect(_on_load_game)
	title_screen.replay_intro_requested.connect(_on_replay_intro_from_title)
	ui_layer.attach(title_screen, Vector2(820, 592))

	ui_layer.attach(intro_cards, Vector2(980, 688))
	ui_layer.attach(transition, Vector2(750, 440))
	ui_layer.attach(mount_picker, Vector2(560, 520))
	ui_layer.attach(dev_hud, Vector2(940, 520))
	ui_layer.attach(dev_panel, Vector2(780, 560))
	DevMode.panel_toggle_requested.connect(_toggle_dev_panel)

	EventBus.open_chest_requested.connect(func(cdata: Dictionary):
		_close_all_modals()
		container_shop_modal.open_chest(cdata)
	)
	EventBus.open_cookpot_requested.connect(func(pdata: Dictionary):
		_close_all_modals()
		container_shop_modal.open_cookpot(pdata)
	)
	EventBus.open_furnace_requested.connect(func(fdata: Dictionary):
		_close_all_modals()
		container_shop_modal.open_furnace(fdata)
	)
	EventBus.open_repair_requested.connect(func():
		_close_all_modals()
		container_shop_modal.open_repair()
	)
	EventBus.open_shipping_bin_requested.connect(func():
		_close_all_modals()
		container_shop_modal.open_shipping_bin()
	)
	EventBus.open_shop_requested.connect(func():
		_close_all_modals()
		container_shop_modal.open_shop()
	)
	EventBus.open_pause_requested.connect(func():
		if not GameManager.in_game or map_pause_modal.dialog.visible:
			return
		if transition != null and transition.is_active():
			return
		if intro_cards != null and intro_cards.is_active():
			return
		if map_pause_modal.visible and map_pause_modal.mode == "pause":
			map_pause_modal.close_modal()
		else:
			_close_all_modals()
			map_pause_modal.open_pause()
	)
	EventBus.close_all_modals_requested.connect(_close_all_modals)

func _read_recipe(station: String, target: Dictionary) -> void:
	var contents := []
	if container_shop_modal.visible and container_shop_modal.mode=="cookpot":
		contents = container_shop_modal.recipe_contents(station)
		container_shop_modal.hide()
	else:
		_close_all_modals()
	cookbook.open_modal(station,target,contents)

func _process(delta: float) -> void:
	if not _r_down:
		return
	if not GameManager.in_game or TimeManager.paused or GameManager.ui_modal_open or _is_any_modal_open():
		_reset_r_hold()
		return
	_r_hold_time += delta
	if world != null and world.player != null:
		world.player.r_hold_progress = clampf((_r_hold_time - 0.08) / (R_HOLD_THRESHOLD - 0.08), 0.0, 1.0)
	if not _r_long_fired and _r_hold_time >= R_HOLD_THRESHOLD:
		_r_long_fired = true
		if world != null and world.player != null:
			world.player.r_hold_progress = 0.0
		if world != null and world.player.can_change_mount():
			if world.in_interior:
				world.ranch.say("请在室外长按 R 选择并召唤坐骑。")
			else:
				SfxManager.play("ui_click")
				_close_all_modals()
				mount_picker.open_modal(world.ranch)

func _reset_r_hold() -> void:
	_r_down = false
	_r_hold_time = 0.0
	_r_long_fired = false
	if world != null and world.player != null:
		world.player.r_hold_progress = 0.0

func _toggle_journal(prefer_chart := false) -> void:
	if not GameManager.in_game or TimeManager.paused or transition.is_active() or intro_cards.is_active() or map_pause_modal.dialog.visible:
		return
	SfxManager.play("ui_click")
	if journal.visible:
		journal.close_modal()
	else:
		_close_all_modals()
		journal.open_modal(world,prefer_chart)

func _unhandled_input(event: InputEvent) -> void:
	if not GameManager.in_game or map_pause_modal.dialog.visible:
		return
	if event is InputEventKey and event.keycode == KEY_R and not event.pressed:
		if _r_down:
			var was_long := _r_long_fired
			_reset_r_hold()
			if not was_long and not GameManager.ui_modal_open and not TimeManager.paused:
				if world.player.can_change_mount():
					if world.ranch.riding != "":
						world.ranch.mount(world.ranch.riding)
					else:
						world.ranch.summon_mount(world.ranch.bound)
				get_viewport().set_input_as_handled()
		return
	if inv_modal.visible and inv_modal.catalog.editing() and event is InputEventKey:
		return
	if dev_panel.is_editing_search() and event is InputEventKey:
		if event.pressed and not event.echo and (event.keycode == KEY_F1 or event.keycode == KEY_ESCAPE):
			SfxManager.play("ui_click")
			dev_panel.close_modal()
			get_viewport().set_input_as_handled()
		return
	if transition != null and transition.is_active():
		return
	if intro_cards != null and intro_cards.is_active():
		return

	if event.is_action_pressed("toggle_dev_panel"):
		if DevMode.enabled:
			SfxManager.play("ui_click")
			_toggle_dev_panel()
			get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_N:
			_toggle_journal()
			get_viewport().set_input_as_handled()
			return
		if journal.visible and journal.steer(event.keycode):
			get_viewport().set_input_as_handled()
			return
		if event.keycode==KEY_L:
			SfxManager.play("ui_click")
			if nature_guide.visible:
				nature_guide.close_modal()
			else:
				var inspect := not GameManager.ui_modal_open
				var recent:=String(hud.fish_card.record.get("id","")) if inspect else ""
				_close_all_modals()
				nature_guide.open_modal(world,inspect,recent)
				if not recent.is_empty():
					hud.fish_card.record.clear()
					hud.fish_card.queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if event.keycode==KEY_V:
			if pasture.visible:
				pasture.close_modal()
			else:
				var shopping := container_shop_modal.visible and container_shop_modal.mode=="shop"
				var mob = world.player.interaction_hints.hovered_creature() if not GameManager.ui_modal_open and not world.in_interior else null
				if not shopping and mob != null and ItemDB.animals.has(mob.creature_id):
					world.ranch.requested.emit("guide", mob.creature_id)
				else:
					world.ranch.requested.emit("shop" if shopping else world.ranch.roster_page(),"")
			get_viewport().set_input_as_handled()
			return
		if not GameManager.ui_modal_open and not TimeManager.paused:
			if event.keycode==KEY_F:
				world.ranch.forage()
				return
			if event.keycode==KEY_R:
				_r_down = true
				_r_hold_time = 0.0
				_r_long_fired = false
				get_viewport().set_input_as_handled()
				return
			if event.keycode==KEY_Q:
				world.player.drop_selected_item(Input.is_key_pressed(KEY_SHIFT))
				get_viewport().set_input_as_handled()
				return
			if event.keycode==KEY_H:
				world.player.quick_heal()
				get_viewport().set_input_as_handled()
				return
			if event.keycode==KEY_J:
				world.player.quick_eat()
				get_viewport().set_input_as_handled()
				return
	if event.is_action_pressed("toggle_cookbook"):
		SfxManager.play("ui_click")
		if cookbook.visible:
			cookbook.close_modal()
		elif container_shop_modal.visible and container_shop_modal.mode=="cookpot":
			container_shop_modal.inspect_recipe()
		else:
			_read_recipe("cookpot",{})
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("toggle_almanac"):
		SfxManager.play("ui_click")
		if almanac.visible:
			almanac.close_modal()
		elif container_shop_modal.visible and container_shop_modal.mode == "shop":
			container_shop_modal.inspect_seed()
		else:
			var cid := ""
			var fertility := SoilRules.DEFAULT
			if not GameManager.ui_modal_open:
				var tile := world.world_to_tile(world.get_global_mouse_position())
				cid = String(world.get_crop_at(tile.x, tile.y).get("id", ""))
				if world.get_tile_type(tile.x,tile.y) in ["tilled_dry","tilled_wet"]:
					fertility = world.get_fertility(tile.x,tile.y)
			var held = GameManager.get_selected_item()
			if cid.is_empty() and held != null:
				cid = String(ItemDB.get_item(held.id).get("crop_id", ""))
			_close_all_modals()
			almanac.open_modal(cid,"",fertility)
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("debug_speed"):
		if not DevMode.enabled:
			return
		DevMode.cycle_time_speed()
		hud.refresh_all()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("debug_next_day"):
		if not DevMode.enabled:
			return
		if almanac.visible or nature_guide.visible or cookbook.visible or pasture.visible or journal.visible or home_book.visible:
			_close_all_modals()
		DevMode.skip_days(1)
		hud.refresh_all()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("toggle_inventory"):
		SfxManager.play("ui_click")
		if inv_modal.visible:
			inv_modal.close_modal()
		else:
			_close_all_modals()
			inv_modal.open_modal()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("toggle_map"):
		SfxManager.play("ui_click")
		if map_pause_modal.visible and map_pause_modal.mode == "map":
			map_pause_modal.close_modal()
		else:
			_close_all_modals()
			map_pause_modal.open_map()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("pause_menu"):
		SfxManager.play("ui_click")
		if dev_panel.visible:
			dev_panel.close_modal()
		elif almanac.visible:
			almanac.close_modal()
		elif cookbook.visible:
			cookbook.close_modal()
		elif _is_any_modal_open():
			_close_all_modals()
		else:
			map_pause_modal.open_pause()
		get_viewport().set_input_as_handled()
		return

func _toggle_dev_panel() -> void:
	if not DevMode.enabled or not GameManager.in_game:
		return
	if transition != null and transition.is_active():
		return
	if intro_cards != null and intro_cards.is_active():
		return
	if dev_panel.visible:
		dev_panel.close_modal()
	else:
		_close_all_modals()
		dev_panel.open_modal()

func _is_any_modal_open() -> bool:
	return dev_panel.visible or inv_modal.visible or container_shop_modal.visible or map_pause_modal.visible or almanac.visible or nature_guide.visible or cookbook.visible or pasture.visible or journal.visible or home_book.visible or mount_picker.visible or (transition != null and transition._dialog_open)

func _close_all_modals() -> void:
	_reset_r_hold()
	if transition != null:
		transition.cancel_dialog()
	dev_panel.close_modal()
	mount_picker.close_modal()
	pasture.close_modal()
	cookbook.close_modal()
	nature_guide.close_modal()
	journal.close_modal()
	home_book.close_modal()
	almanac.close_modal()
	inv_modal.close_modal()
	container_shop_modal.close_modal()
	map_pause_modal.close_modal()

func _on_start_new_game(seed_val: int, save_slot: int) -> void:
	_close_all_modals()
	GameManager.active_save_slot = save_slot
	GameManager.reset_player_state()
	GameManager.give_starter_items()
	TimeManager.reset_for_new_game()

	title_screen.visible = false
	world.visible = true
	hud.visible = false
	GameManager.in_game = true
	TimeManager.paused = true
	GameManager.ui_modal_open = true

	world.start_world(seed_val, {})
	hud.refresh_all()
	if not SaveManager.save_game(save_slot, true):
		hud.visible = true
		TimeManager.paused = false
		GameManager.ui_modal_open = false
		map_pause_modal.open_pause()
		map_pause_modal.dialog.alert(SaveManager.last_error + "新世界尚未保存，请重试或选择其他槽位。")
		return
	intro_cards.play(func():
		hud.visible = true
		TimeManager.paused = false
		GameManager.ui_modal_open = false
		hud.refresh_all()
		dev_hud.refresh_visibility()
		EventBus.toast_requested.emit("捡树枝和碎石，按 Tab 制作篝火。按 N 翻开漂流日志，寻找出海的线索。", Color("#ffe082"))
	, false)

func _on_replay_intro_from_title() -> void:
	title_screen.visible = false
	intro_cards.play(func():
		title_screen.visible = true
	, true)

func _on_replay_intro_in_game() -> void:
	_close_all_modals()
	hud.visible = false
	TimeManager.paused = true
	GameManager.ui_modal_open = true
	intro_cards.play(func():
		hud.visible = true
		TimeManager.paused = false
		GameManager.ui_modal_open = false
		hud.refresh_all()
	, true)

func _on_load_game(save_slot: int, copy: int = 0) -> void:
	var data := SaveManager.load_save_data(save_slot, copy)
	if data.is_empty():
		var dialog = title_screen.dialog if title_screen.visible else map_pause_modal.dialog
		dialog.alert("读取失败，请检查文件或从标题画面的历史备份中恢复。")
		return
	_close_all_modals()
	GameManager.active_save_slot = save_slot
	GameManager.reset_player_state()

	var meta: Dictionary = data.get("meta", {})
	var seed_val := int(meta.get("seed", 123456))
	TimeManager.load_state(data.get("time", {}))
	GameManager.load_player_dict(data.get("player", {}))

	title_screen.visible = false
	world.visible = true
	hud.visible = true
	GameManager.in_game = true
	TimeManager.paused = false

	world.start_world(seed_val, data)
	hud.refresh_all()
	dev_hud.refresh_visibility()
	var source := "槽位 %d" % save_slot
	if SaveManager.loaded_backup > 0:
		source += " 的备份 %d" % SaveManager.loaded_backup
	EventBus.toast_requested.emit("已读取%s（%s 第 %d 天）" % [source, TimeManager.get_season_cn(), TimeManager.get_season_day()], Color("#81c784"))

func _return_to_title() -> void:
	_close_all_modals()
	GameManager.in_game = false
	TimeManager.paused = true
	world.preparation.stop()
	world.visible = false
	hud.visible = false
	dev_hud.refresh_visibility()
	title_screen.refresh_slots()
	title_screen.visible = true
