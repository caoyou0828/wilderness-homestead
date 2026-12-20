extends "res://tests/harvest_ui_check.gd"
## Mouse and keyboard regression in the same isolated fixture as the crop almanac.
var shop
var guide
var book

func region(view, target: String) -> void:
	check(view._regions.has(target),"click target "+target)
	if view._regions.has(target):
		click(view._origin()+view._regions[target].get_center())
	await settle()

func press(label: String) -> void:
	for node in shop.find_children("*","Button",true,false):
		if node.is_visible_in_tree() and node.text.begins_with(label) and not node.disabled:
			click(node.get_global_rect().get_center())
			await settle()
			return
	check(false,"enabled button "+label)

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	root.size = Vector2i(1280,720)
	root.get_node("SfxManager").muted = true
	gm = root.get_node("GameManager")
	tm = root.get_node("TimeManager")
	gm.reset_player_state()
	gm.add_item("tomato_seed")
	gm.in_game = true
	tm.load_state({"day":34,"time_of_day":0.25})
	tm.paused = false
	world = game.world
	game.title_screen.hide()
	game.hud.show()
	world.show()
	world.start_world(12345,{"world":{"landscape_version":2}}) # 固定山谷坐标的场景
	shop = game.container_shop_modal
	guide = game.almanac
	book = game.cookbook
	await settle()
	key(KEY_G)
	await settle()
	check(guide.selected=="tomato" and guide._forecast.duration==10,"normal soil forecast")
	await region(guide,"less")
	await region(guide,"less")
	check(guide.fertility==30 and guide._forecast.duration==20,"low soil forecast")
	for i in 4:
		await region(guide,"more")
	check(guide.fertility==70 and guide._forecast.duration==9,"fertile forecast")
	key(KEY_K)
	await settle()
	check(not guide.visible and book.visible and gm.ui_modal_open,"switch G to K")
	var earlier: float = tm.time_of_day
	await region(book,"next")
	check(book.index==14,"cookbook second page")
	await region(book,"next")
	check(book.index==28,"cookbook third page")
	await region(book,"slot/39")
	check(book.index==39,"last recipe")
	await region(book,"prev")
	check(book.index==14,"page back")
	for tab in ["classic","grain_mill","compost_bin","pickle_crock","fryer","bakery","kneading_board","cookpot"]:
		await region(book,"tab/"+tab)
		check(book.station==tab and book.index==0,"select "+tab)
	await region(book,"link/noodles")
	check(book.rows[book.index].output=="noodles","open noodles")
	await region(book,"link/dough")
	check(book.rows[book.index].output=="dough","open dough")
	await region(book,"link/flour")
	check(book.station=="grain_mill" and book.rows[book.index].output=="flour","open flour")
	await region(book,"use/0")
	check(book.station=="kneading_board" and book.rows[book.index].output=="dough","follow ingredient into recipe")
	await region(book,"back")
	for i in 3:
		await region(book,"back")
	check(book.station=="cookpot" and book.index==0 and book.history.is_empty(),"back to dinner")
	check(is_equal_approx(tm.time_of_day,earlier),"lookup pauses clock")
	key(KEY_K)
	await settle()
	check(not book.visible and not gm.ui_modal_open,"K closes")
	gm.reset_player_state()
	gm.add_item("tomato",1,{"quality":2})
	gm.add_item("noodles")
	gm.add_item("scallion")
	var pot := {"id":"cookpot","slots":[null,null,null,null]}
	world.player._interact_with_structure(Vector2i(97,96),pot)
	await settle()
	check(shop.visible and shop.mode=="cookpot","interacting opens kitchen")
	var bag = shop._left_box.get_child(1)
	click(bag.get_child(0).get_global_rect().get_center())
	await settle()
	check(pot.slots[0]!=null and pot.slots[0].quality==2 and gm.count_item("tomato")==0,"click deposits starred tomato")
	await press("只看材料已齐")
	check(shop._kitchen.only_available,"filter on")
	var card = shop._right_box.get_child(1).get_child(0).get_child(0)
	click(card.get_child(0).get_child(0).get_global_rect().get_center())
	await settle()
	check(book.visible and book.rows[book.index].output=="tomato_noodles" and not shop.visible,"click recipe icon to inspect")
	key(KEY_ESCAPE)
	await settle()
	check(shop.visible and shop._kitchen.only_available and gm.ui_modal_open and pot.slots[0]!=null,"restore original session")
	await press("补齐")
	check(pot.slots.count(null)==1 and gm.count_item("noodles")==0,"button completes recipe")
	await press("查做法")
	check(book.visible and book.station=="kneading_board" and book.rows[book.index].output=="noodles","open source from plated dish")
	key(KEY_ESCAPE)
	await settle()
	key(KEY_K)
	await settle()
	check(book.visible and book.station=="cookpot" and book.index==0,"open current recipe")
	await region(book,"close")
	check(shop.visible and gm.ui_modal_open,"close returns to cooking")
	await press("制作")
	check(pot.has("job") and gm.count_item("tomato_noodles")==0 and pot.slots.count(null)==4,"click starts background cooking")
	key(KEY_ESCAPE)
	await settle()
	check(not gm.ui_modal_open and not shop.visible,"release movement while dish cooks")
	tm.time_of_day += 40.0 / 1440.0
	world.player._interact_with_structure(Vector2i(97,96),pot)
	await settle()
	check(gm.count_item("tomato_noodles")==1 and not pot.has("job") and not shop.visible,"one-press E claims finished dish directly")
	gm.set_selected_slot(0)
	gm.hunger = 5
	gm.hp = 30
	world.player._perform_context_interact()
	check(gm.count_item("tomato_noodles")==0 and gm.hunger==75 and gm.hp==52 and gm.active_buffs.has("warm"),"eat noodle dish and gain buff")
	gm.reset_player_state()
	gm.purchased_upgrades.append("backpack_1")
	gm.purchased_upgrades.append("backpack_2")
	gm.ensure_inventory_size()
	gm.add_item("fiber",3)
	var bin := {"id":"compost_bin"}
	world.player._interact_with_structure(Vector2i(97,96),bin)
	await settle()
	check(gm.inventory.size()==48 and shop._frame.size.y<=720 and shop._frame.size.x<=1280,"expanded bag fits screen")
	await press("补齐")
	check(bin.slots.count(null)==1 and gm.count_item("fiber")==0,"fill three units from stack")
	check(shop._frame.size.y<=720,"expanded bag and feedback fit screen")
	await press("制作")
	check(bin.has("job") and bin.slots.count(null)==4,"start fermentation")
	key(KEY_K)
	await settle()
	check(book.visible and book.station=="compost_bin","lookup processing station")
	key(KEY_ESCAPE)
	await settle()
	key(KEY_ESCAPE)
	tm.day += 1
	shop.open_cookpot(bin)
	await settle()
	await press("领取成品")
	check(gm.count_item("compost")==2 and not bin.has("job"),"claim finished compost from panel")
	key(KEY_ESCAPE)
	await settle()
	# Verify background furnace smelting + campfire roasting + sleep confirmation cancel
	var furnace := {"id":"stone_furnace","fuel":60.0}
	gm.add_item("copper_ore",2)
	shop.open_furnace(furnace)
	await settle()
	await press("投入烧炼")
	check(furnace.has("job") and gm.count_item("copper_ingot")==0,"furnace starts background smelting")
	key(KEY_ESCAPE)
	await settle()
	tm.time_of_day += 30.0 / 1440.0
	world.player._interact_with_structure(Vector2i(97,96),furnace)
	check(gm.count_item("copper_ingot")==1 and not furnace.has("job"),"one-press E claims smelted ingot")
	var fire := {"id":"campfire","fuel":90.0}
	gm.reset_player_state()
	gm.add_item("raw_meat",1)
	gm.set_selected_slot(0)
	world.player._interact_with_structure(Vector2i(97,96),fire)
	check(fire.has("job") and gm.count_item("raw_meat")==0 and gm.count_item("cooked_meat")==0,"campfire starts background roast")
	tm.time_of_day += 20.0 / 1440.0
	world.player._interact_with_structure(Vector2i(97,96),fire)
	check(gm.count_item("cooked_meat")==1 and not fire.has("job"),"one-press E claims roasted meat")
	tm.time_of_day = 0.80
	var day_before: int = tm.day
	world.player._interact_with_structure(Vector2i(97,96),{"id":"tent"})
	await settle()
	check(game.transition._dialog_open and gm.ui_modal_open,"sleep asks for confirmation first")
	key(KEY_ESCAPE)
	await settle()
	check(not game.transition._dialog_open and tm.day==day_before and not gm.ui_modal_open,"Esc cancels sleep safely")
	gm.in_game = false
	game.queue_free()
	await process_frame
	print("Kitchen UI checks finished. Failures: ",failures)
	quit(failures)
