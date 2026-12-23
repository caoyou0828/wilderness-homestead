extends RefCounted
## 显示熔炉状态和可选配方。投料和冶炼规则由 Smelting 负责。
const Smelting := preload("res://systems/items/smelting.gd")
const View := preload("res://scenes/ui/facility_view.gd")
var view: View
var _furnace := {}

func _init(layout: View) -> void:
	view = layout

func close() -> void:
	_furnace = {}

func build(furnace_data: Dictionary) -> void:
	_furnace = furnace_data
	var cur_fuel := float(_furnace.get("fuel", 0.0))
	view.title.text = "石制熔炉   ·   炉火 %.0f / %.0f   ·   %s" % [cur_fuel, Smelting.MAX_FUEL, KitchenRules.status(_furnace)]
	view.subtitle.text = "合上面板后随游戏时间烧炼。按住 Shift 点击可连投 5 份，成品图标出现后按 E 领取。"

	# 左栏：炉火进度条 + 快捷添柴/添炭按钮 + 背包物资总览
	var fuel_bar := ProgressBar.new()
	fuel_bar.max_value = Smelting.MAX_FUEL
	fuel_bar.value = cur_fuel
	fuel_bar.custom_minimum_size.y = 20
	var f_fg := StyleBoxFlat.new()
	f_fg.bg_color = Color("#ff7043")
	f_fg.set_corner_radius_all(4)
	fuel_bar.add_theme_stylebox_override("fill", f_fg)
	view.left.add_child(fuel_bar)

	var fuel_btns := HBoxContainer.new()
	fuel_btns.add_theme_constant_override("separation", 6)
	view.left.add_child(fuel_btns)

	for f_pair in [
		["wood", "添木头 (+45热)"],
		["charcoal", "添木炭 (+115热)"],
		["slime_gel", "添凝胶 (+60热)"]
	]:
		var fid: String = f_pair[0]
		var have_f := GameManager.count_item(fid)
		var fb := Button.new()
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.text = "%s [%d]" % [f_pair[1], have_f]
		fb.disabled = (have_f <= 0 or cur_fuel >= Smelting.REFILL_LIMIT)
		UIHelper.style_button(fb, Color(0.36, 0.20, 0.12), Color(0.48, 0.28, 0.16))
		fb.pressed.connect(func(): add_furnace_fuel(fid))
		fuel_btns.add_child(fb)

	var bag_lbl := Label.new()
	bag_lbl.text = "背包矿石与燃料（点击燃料物品也可直接投入炉膛）："
	bag_lbl.add_theme_font_size_override("font_size", 12)
	bag_lbl.add_theme_color_override("font_color", Color("#b0bec5"))
	view.left.add_child(bag_lbl)

	var inv_grid := GridContainer.new()
	inv_grid.columns = 8
	inv_grid.add_theme_constant_override("h_separation", 4)
	inv_grid.add_theme_constant_override("v_separation", 4)
	view.left.add_child(inv_grid)

	GameManager.ensure_inventory_size()
	var f_slot_px := 44 if GameManager.inventory.size() > 32 else 48
	for i in range(GameManager.inventory.size()):
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(f_slot_px, f_slot_px)
		var slot = GameManager.inventory[i]
		UIHelper.populate_slot_visual(p, slot, str(i + 1) if i < 8 else "")
		var idx := i
		p.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				if GameManager.inventory[idx] != null:
					var iid := String(GameManager.inventory[idx]["id"])
					if ItemDB.get_item(iid).has("fuel_value"):
						add_furnace_fuel(iid)
		)
		inv_grid.add_child(p)

	# 右栏：当前烧炼进度卡片（若有） + 可拓展冶炼配方列表（来自 data/furnace_recipes.json）
	var has_job := _furnace.has("job")
	if has_job:
		var job: Dictionary = _furnace["job"]
		var left_m := KitchenRules.minutes_left(_furnace)
		var jcard := PanelContainer.new()
		var jst := UIHelper.make_panel_style(Color(0.22, 0.16, 0.12, 0.95), Color("#ffb74d") if left_m > 0 else Color("#81c784"), 6)
		jst.set_content_margin_all(8)
		jcard.add_theme_stylebox_override("panel", jst)
		view.right.add_child(jcard)

		var jv := VBoxContainer.new()
		jv.add_theme_constant_override("separation", 6)
		jcard.add_child(jv)

		var jh := HBoxContainer.new()
		jh.add_theme_constant_override("separation", 10)
		jv.add_child(jh)

		var jicon := TextureRect.new()
		jicon.texture = ArtDB.get_item_icon(String(job.output))
		jicon.custom_minimum_size = Vector2(36, 36)
		jicon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		jicon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		jh.add_child(jicon)

		var jlbl := Label.new()
		jlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		jlbl.text = "%s ×%d  ·  %s" % [ItemDB.get_item_name(String(job.output)), int(job.count), "烧炼完成！" if left_m == 0 else KitchenRules.estimate(left_m)]
		jlbl.add_theme_color_override("font_color", Color("#a5d6a7") if left_m == 0 else Color("#ffe082"))
		jh.add_child(jlbl)

		var claim_b := Button.new()
		claim_b.text = "领取成品" if left_m == 0 else "烧炼中..."
		claim_b.disabled = left_m > 0
		UIHelper.style_button(claim_b, Color("#32674e"), Color("#4d8762"))
		claim_b.pressed.connect(func():
			if KitchenRules.collect(_furnace):
				_refresh_station()
		)
		jh.add_child(claim_b)

		var jbar := ProgressBar.new()
		jbar.max_value = maxf(1.0, float(job.get("minutes", 20)))
		jbar.value = jbar.max_value - float(left_m)
		jbar.custom_minimum_size.y = 14
		jv.add_child(jbar)

	var r_lbl := Label.new()
	r_lbl.text = "选择要烧炼的金属锭或木炭："
	r_lbl.add_theme_color_override("font_color", Color("#fff59d"))
	view.right.add_child(r_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.right.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	for frec in ItemDB.furnace_recipes:
		var out_id := String(frec["output"])
		var out_cnt := int(frec.get("count", 1))
		var fcost := float(frec.get("fuel_cost", 20.0))
		var umins := int(frec.get("minutes", 24))
		var ings: Dictionary = frec.get("ingredients", {})
		var mat_ok := GameManager.has_ingredients(ings)
		var fuel_ok := cur_fuel >= fcost
		var can_smelt := mat_ok and fuel_ok and not has_job

		var parts: Array[String] = []
		for ing_id in ings.keys():
			parts.append("%s %d/%d" % [ItemDB.get_item_name(String(ing_id)), GameManager.count_item(String(ing_id)), int(ings[ing_id])])
		var req_line := "%s  ·  炉火 %.0f  ·  %s" % [" + ".join(parts), fcost, KitchenRules.estimate(umins)]
		var desc_line := "%s\n%s" % [req_line, String(frec.get("desc", ""))]

		var btn_txt := "投入烧炼"
		if has_job:
			btn_txt = "炉膛占用"
		elif not fuel_ok:
			btn_txt = "需添炉火"
		elif not mat_ok:
			btn_txt = "矿石不足"

		var card := view.make_action_row(
			ArtDB.get_item_icon(out_id),
			"%s ×%d" % [ItemDB.get_item_name(out_id), out_cnt],
			desc_line,
			btn_txt,
			can_smelt,
			func(): smelt_furnace_recipe(frec, 5 if Input.is_key_pressed(KEY_SHIFT) else 1)
		)
		list.add_child(card)

func add_furnace_fuel(fuel_item_id: String) -> void:
	if GameManager.smelting.add_fuel(_furnace, fuel_item_id):
		_refresh_station()

func smelt_furnace_recipe(frec: Dictionary, times: int) -> void:
	if GameManager.smelting.start(_furnace, frec, times):
		_refresh_station()

func _refresh_station() -> void:
	if GameManager.world_node != null:
		GameManager.world_node.refresh_all_active_visuals()
		GameManager.world_node.refresh_interior_visuals()
	view.refresh_requested.emit()
