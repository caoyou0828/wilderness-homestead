extends SceneTree
## Exercise inputs and modal transitions without creating a save file.
var failures := 0
var game
var gm
var tm
var world

func check(value: bool, reason: String) -> void:
	if not value:
		push_error(reason)
		failures += 1

func key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.pressed = down
		event.keycode = code
		root.push_input(event, true)

func click(at: Vector2, button := MOUSE_BUTTON_LEFT, ctrl := false) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = button
		event.pressed = down
		event.ctrl_pressed = ctrl
		root.push_input(event, true)

func settle() -> void:
	for i in 4:
		await process_frame

# 跨天时自然资源会随机再生。仅清掉预留地块内的地物，保留地形、建筑和作物。
func clear_test_props(x0: int, y0: int, x1: int, y1: int) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var sp = world._split_tile(x, y)
			var ch = world._ensure_chunk(sp[0], sp[1])
			var k := "%d,%d" % [sp[2], sp[3]]
			if ch.props.has(k):
				world.chunk_stream.erase_prop(ch, k)
				ch.dirty = true
				world._remove_view(Vector2i(x,y), "prop")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	root.size = Vector2i(1280,720)
	root.get_node("SfxManager").muted = true
	gm = root.get_node("GameManager")
	tm = root.get_node("TimeManager")
	gm.reset_player_state()
	gm.add_item("tomato_seed",2)
	gm.add_gold(1000)
	gm.in_game = true
	tm.load_state({"day":34, "time_of_day":0.25})
	tm.paused = false
	world = game.world
	game.title_screen.hide()
	game.hud.show()
	world.show()
	world.start_world(12345,{"world":{"landscape_version":2}}) # 固定山谷坐标的场景
	await settle()
	key(KEY_G)
	await settle()
	var guide = game.almanac
	check(guide.visible and gm.ui_modal_open and guide.selected=="tomato","G opens equipped seed")
	var at_time: float = tm.time_of_day
	var origin: Vector2=guide._origin()
	click(origin+Vector2(52,102))
	await settle()
	check(guide.season=="spring" and guide.plants.size()==18,"change to spring")
	click(origin+Vector2(210,194))
	await settle()
	check(guide.selected=="potato","choose potato")
	click(origin+Vector2(1069,500))
	await settle()
	check(guide.sow_day==30 and guide._forecast.first==68 and guide._forecast.picks.is_empty(),"forward projection across summer")
	check(is_equal_approx(tm.time_of_day,at_time) and gm.count_item("tomato_seed")==2,"calendar simulation is read only")
	key(KEY_ESCAPE)
	check(not guide.visible and not gm.ui_modal_open,"Escape releases input")
	key(KEY_G)
	await settle()
	click(origin+Vector2(1044,39))
	check(not guide.visible and not gm.ui_modal_open,"close button")
	var shop = game.container_shop_modal
	shop.open_shop()
	await settle()
	check(shop._shop_tab=="summer","shop opens on current season")
	var initial_gold: int = gm.gold
	var buy = shop._shop_scroll.get_child(0).get_child(0).get_child(0).get_child(2)
	click(buy.get_global_rect().get_center())
	await settle()
	check(gm.count_item("trellis")==1 and gm.gold==initial_gold-12,"buy one trellis")
	var tabs = shop._left_box.get_child(0)
	click(tabs.get_child(0).get_global_rect().get_center())
	await settle()
	check(shop._shop_tab=="spring" and shop._shop_scroll.get_child(0).get_child_count()==19,"18 spring seeds plus rack")
	shop._shop_scroll.scroll_vertical=400
	await settle()
	var card = shop._shop_scroll.get_child(0).get_child(8)
	var info = card.get_child(0).get_child(2)
	click(info.get_global_rect().get_center())
	await settle()
	check(guide.visible and not shop.visible and guide.season=="spring" and guide.selected=="spinach","inspect a specific seed from the spring stall")
	key(KEY_ESCAPE)
	await settle()
	check(not guide.visible and shop.visible and gm.ui_modal_open and shop._shop_scroll.scroll_vertical==400, "return to same page of stall")
	buy = card.get_child(0).get_child(3)
	var seed_label = card.get_child(0).get_child(1).get_child(0).text
	var cost := int(buy.text.split(" ")[0])
	initial_gold=gm.gold
	click(buy.get_global_rect().get_center())
	await settle()
	check(gm.gold==initial_gold-cost,"purchase "+seed_label)
	check(shop._shop_scroll.scroll_vertical==400,"preserve scroll when buying")
	tabs = shop._left_box.get_child(0)
	click(tabs.get_child(4).get_global_rect().get_center())
	await settle()
	check(shop._shop_tab=="supplies" and shop._shop_scroll.get_child(0).get_child_count()>=6,"other goods accessible")
	key(KEY_G)
	check(guide.visible and not shop.visible and gm.ui_modal_open,"switch shop to almanac")
	key(KEY_G)
	check(not guide.visible and shop.visible and gm.ui_modal_open,"G returns to stall")
	key(KEY_ESCAPE)
	check(not shop.visible and not gm.ui_modal_open,"Escape closes stall")
	var t := Vector2i(97,96)
	world.till_tile(t.x,t.y)
	world.player._perform_primary_action(world.tile_to_world_center(t))
	await settle()
	var point: Vector2 = world.get_canvas_transform()*world.tile_to_world_center(t)
	click(point,MOUSE_BUTTON_RIGHT,true)
	check(not world.get_crop_at(t.x,t.y).is_empty() and gm.count_item("trellis")==0,"no accidental clearing")
	click(point,MOUSE_BUTTON_RIGHT,true)
	check(world.get_crop_at(t.x,t.y).is_empty() and gm.count_item("trellis")==1,"confirmed clearing returns rack")
	gm.in_game=false
	game.queue_free()
	await process_frame
	print("Harvest UI checks finished. Failures: ",failures)
	quit(failures)
