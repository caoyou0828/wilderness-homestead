extends RefCounted
## 商店分页、滚动位置以及购买和出售入口。
signal inspect_requested(crop_id: String)
signal tab_changed

const View := preload("res://scenes/ui/facility_view.gd")
var view: View
var current_tab := ""
var current_scroll: ScrollContainer

func _init(layout: View) -> void:
	view = layout

func restore_shop_scroll(list: ScrollContainer, offset: int) -> void:
	await view.get_tree().process_frame
	if is_instance_valid(list) and list == current_scroll:
		list.scroll_vertical = offset

func reset() -> void:
	current_tab = TimeManager.get_season()
	current_scroll = null

func seed_season() -> String:
	return current_tab if current_tab != "supplies" else TimeManager.get_season()

func select_shop_tab(tab: String) -> void:
	current_tab = tab
	current_scroll = null
	SfxManager.play("ui_click")
	tab_changed.emit()

func build() -> void:
	view.title.text = "月影商店   ·   %s %d 日   ·   持有 %d 金" % [TimeManager.get_season_cn(), TimeManager.get_season_day(), GameManager.gold]
	view.subtitle.text = "按 V 进入动物商队，按 G 查看作物图鉴。按住 Shift 点击商品可批量购买 ×5，Shift / 右键背包物品整组出售。"
	var island: bool = GameManager.world_node.generator.island != null
	if island:
		view.title.text += "   ·   " + ("海盐包已到店 · 物资" if GameManager.economy.ship_delivered() else "商船将于 08:20 送达海盐包")
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 5)
	view.left.add_child(tabs)
	for key in TimeManager.SEASONS + ["supplies"]:
		var tab := Button.new()
		tab.text = ItemDB.SEASON_NAMES.get(key, "物资")
		tab.add_theme_font_size_override("font_size", 14)
		if key == TimeManager.get_season():
			tab.text += " · 当前"
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.focus_mode = Control.FOCUS_NONE
		UIHelper.style_button(tab, Color("#8852ac") if key == current_tab else Color("#412d59"), Color("#9867bc"))
		tab.pressed.connect(select_shop_tab.bind(key))
		tabs.add_child(tab)
	var previous_y := current_scroll.scroll_vertical if is_instance_valid(current_scroll) else 0
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.left.add_child(scroll)
	current_scroll = scroll
	if previous_y > 0:
		restore_shop_scroll(scroll, previous_y)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)

	for sitem in ItemDB.shop_items:
		if sitem.get("delivery",false) and (not island or not GameManager.economy.ship_delivered()):
			continue
		var item_key := String(sitem.get("item_id", ""))
		var cid := String(ItemDB.get_item(item_key).get("crop_id", ""))
		if not cid.is_empty():
			if not ItemDB.is_crop_in_season(cid, current_tab):
				continue
		elif item_key != "trellis" and current_tab != "supplies":
			continue
		var stype := String(sitem.get("type", "item"))
		var sid := String(sitem["id"])
		var price := int(sitem["price"])

		if stype == "upgrade":
			var up_id := String(sitem["upgrade_id"])
			var owned := GameManager.purchased_upgrades.has(up_id)
			var req := String(sitem.get("requires_upgrade", ""))
			if not req.is_empty() and not GameManager.purchased_upgrades.has(req) and not owned:
				continue
			var card := view.make_action_row(
				ArtDB.get_item_icon("chest"),
				String(sitem["name"]),
				String(sitem.get("desc", "")),
				"已拥有" if owned else "%d 金" % price,
				(not owned) and GameManager.gold >= price,
				GameManager.economy.buy_upgrade.bind(sitem)
			)
			list.add_child(card)
		else:
			var item_id := String(sitem["item_id"])
			var unit_cnt := int(sitem.get("count", 1))
			var limit := int(sitem.get("daily_limit", 0))
			var bought_today := int(GameManager.daily_shop_counts.get(sid, 0))
			var sold_out := (limit > 0 and bought_today >= limit)
			var title_t := "%s%s" % [ItemDB.get_item_name(item_id), (" ×%d" % unit_cnt) if unit_cnt > 1 else ""]
			if limit > 0:
				title_t += " [今日剩余 %d/%d]" % [maxi(0, limit - bought_today), limit]
			var card2 := view.make_action_row(
				ArtDB.get_item_icon(item_id),
				title_t,
				String(sitem.get("desc", "")),
				"今日售罄" if sold_out else "%d 金" % price,
				(not sold_out) and GameManager.gold >= price,
				func(): GameManager.economy.buy(sitem, 5 if Input.is_key_pressed(KEY_SHIFT) else 1)
			)
			if not cid.is_empty():
				var c := ItemDB.get_crop(cid)
				var info := Button.new()
				info.text = "图鉴"
				info.focus_mode = Control.FOCUS_NONE
				info.add_theme_font_size_override("font_size", 13)
				UIHelper.style_button(info, Color("#433863"), Color("#69528e"))
				info.pressed.connect(inspect_requested.emit.bind(cid))
				var row := card2.get_child(0)
				row.add_child(info)
				row.move_child(info, 2)
				card2.tooltip_text = "%s · 每次 %s 个 · 无星单价 %d 金\n%s\n%s" % [CropRules.KINDS[c.growth], CropRules.yield_text(c), ItemDB.get_sell_price(c.produce_id), SoilRules.crop_requirements(c), c.tip]
			list.add_child(card2)

	var shortcuts := HBoxContainer.new()
	view.right.add_child(shortcuts)
	var animals := Button.new()
	animals.text = "动物商队  [V]"
	animals.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIHelper.style_button(animals,Color("#543677"),Color("#79529a"))
	animals.pressed.connect(func(): GameManager.world_node.ranch.requested.emit("shop",""))
	shortcuts.add_child(animals)
	if island:
		var mail := Button.new()
		mail.text = "雾海回信  [N]"
		mail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mail.focus_mode = Control.FOCUS_NONE
		UIHelper.style_button(mail,Color("#235953"),Color("#33726a"))
		mail.pressed.connect(func(): EventBus.open_journal_requested.emit(false))
		shortcuts.add_child(mail)
	var sell_lbl := Label.new()
	sell_lbl.text = "点击背包物品即时出售（置灰项为不可出售特殊物品）"
	view.right.add_child(sell_lbl)

	var sell_grid := GridContainer.new()
	sell_grid.columns = 8
	sell_grid.add_theme_constant_override("h_separation", 4)
	sell_grid.add_theme_constant_override("v_separation", 4)
	view.right.add_child(sell_grid)

	GameManager.ensure_inventory_size()
	var s_slot_px := 44 if GameManager.inventory.size() > 32 else 48
	for i in range(GameManager.inventory.size()):
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(s_slot_px, s_slot_px)
		var slot = GameManager.inventory[i]
		UIHelper.populate_slot_visual(p, slot, "", false, true)
		var style := UIHelper.make_slot_style()
		style.bg_color = Color("#332544")
		style.border_color = Color("#87629e")
		p.add_theme_stylebox_override("panel",style)
		var idx := i
		p.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and (ev.button_index == MOUSE_BUTTON_LEFT or ev.button_index == MOUSE_BUTTON_RIGHT):
				GameManager.economy.sell(idx, Input.is_key_pressed(KEY_SHIFT) or ev.button_index == MOUSE_BUTTON_RIGHT)
		)
		sell_grid.add_child(p)
