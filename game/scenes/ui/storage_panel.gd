extends RefCounted
## 储物箱和出货箱的拖拽、整理与转移。
const View := preload("res://scenes/ui/facility_view.gd")
var view: View
var _target: Array = []
var _shipping := false
var _dragging: bool = false
var _drag_src_arr: Array = []
var _drag_src_idx: int = -1
var _drag_ghost: TextureRect
var _left_slot_panels: Array[PanelContainer] = []
var _right_slot_panels: Array[PanelContainer] = []
var _chest_trash_panel: PanelContainer = null
var _pending_trash_sig: String = ""

func _init(layout: View) -> void:
	view = layout

func setup_drag() -> void:
	_drag_ghost = TextureRect.new()
	_drag_ghost.custom_minimum_size = Vector2(36, 36)
	_drag_ghost.size = Vector2(36, 36)
	_drag_ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_drag_ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_drag_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_ghost.visible = false
	view.add_child(_drag_ghost)

func update_drag() -> void:
	if _dragging:
		_drag_ghost.position = view.get_local_mouse_position() - Vector2(18, 18)

func handle_input(event: InputEvent) -> void:
	if _dragging and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		finish_container_drag(event.position)

var _meta: Dictionary = {}

func close() -> void:
	cancel_drag()
	_pending_trash_sig = ""
	_target = []
	_meta = {}
	_shipping = false
	_left_slot_panels.clear()
	_right_slot_panels.clear()
	_chest_trash_panel = null

func build(target_arr: Array, is_ship: bool, mount_bag: bool = false, meta: Dictionary = {}) -> void:
	_target = target_arr
	_meta = meta
	_shipping = is_ship
	var is_trough := bool(meta.get("feed_trough", false))
	_left_slot_panels.clear()
	_right_slot_panels.clear()
	_chest_trash_panel = null
	view.title.text = "出货箱（放入可售物资，次日清晨自动汇总结算金币）" if is_ship else "储物木箱（支持拖拽换位、点击存取与一键存入同类物资）"

	if mount_bag:
		view.title.text = "坐骑驮包"
	elif is_trough:
		var yname := ItemDB.get_item_name(String(meta.get("yard_id", "trough")))
		view.title.text = "%s · 饲料槽（可放入任意物品，动物每天自动进食）" % yname
	if is_ship:
		var pending := 0
		for s in target_arr:
			if s != null:
				pending += ItemDB.slot_price(s) * int(s["count"])
		view.subtitle.text = "预计明日清晨结算收入：+%d 金币  |  工具、武器、防具、火把与建筑不可出售" % pending
	elif is_trough:
		view.subtitle.text = "可自由放入任意物品：周围 10 格内（或本舍）动物每天会自动吃掉偏好食物与干草，不吃的物品原样保留。"
	else:
		view.subtitle.text = "右键转移 1 个。室外木箱/驮包食物存 12 天，农舍室内/冰袋鞍存 24 天；附近木箱自动联动工坊与厨房。"

	var l_head := HBoxContainer.new()
	view.left.add_child(l_head)
	var l_lbl := Label.new()
	l_lbl.text = "我的背包（金币：%d）" % GameManager.gold
	l_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_head.add_child(l_lbl)

	var sort_bag_btn := Button.new()
	sort_bag_btn.text = "整理背包"
	UIHelper.style_button(sort_bag_btn)
	sort_bag_btn.pressed.connect(func(): GameManager.sort_and_merge_inventory())
	l_head.add_child(sort_bag_btn)

	var inv_grid := GridContainer.new()
	inv_grid.columns = 8
	inv_grid.add_theme_constant_override("h_separation", 4)
	inv_grid.add_theme_constant_override("v_separation", 4)
	view.left.add_child(inv_grid)

	GameManager.ensure_inventory_size()
	var slot_px := 44 if GameManager.inventory.size() > 32 else 48
	for i in range(GameManager.inventory.size()):
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(slot_px, slot_px)
		UIHelper.populate_slot_visual(p, GameManager.inventory[i], str(i + 1) if i < 8 else "", false, is_ship)
		var idx := i
		p.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed:
				if ev.button_index == MOUSE_BUTTON_LEFT:
					if GameManager.inventory[idx] != null:
						start_drag(GameManager.inventory, idx, String(GameManager.inventory[idx]["id"]))
				elif ev.button_index == MOUSE_BUTTON_RIGHT:
					if GameManager.inventory[idx] == null:
						GameManager.sort_and_merge_inventory()
					else:
						GameManager.bag.transfer_single(GameManager.inventory, idx, target_arr, is_ship)
		)
		inv_grid.add_child(p)
		_left_slot_panels.append(p)

	var r_head := HBoxContainer.new()
	r_head.add_theme_constant_override("separation", 6)
	view.right.add_child(r_head)

	var r_lbl := Label.new()
	var container_label := "出货箱" if is_ship else ("坐骑驮包" if mount_bag else ("饲料槽" if is_trough else "储物木箱"))
	r_lbl.text = "%s（%d 格）" % [container_label, target_arr.size()]
	r_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_head.add_child(r_lbl)

	if not is_ship:
		var qstack_btn := Button.new()
		qstack_btn.text = "一键存入同类物资"
		UIHelper.style_button(qstack_btn, Color(0.20, 0.36, 0.24), Color(0.28, 0.48, 0.32))
		qstack_btn.pressed.connect(func(): GameManager.quick_stack_to_container(target_arr))
		r_head.add_child(qstack_btn)

		var sort_box_btn := Button.new()
		sort_box_btn.text = "整理"
		UIHelper.style_button(sort_box_btn)
		sort_box_btn.pressed.connect(func(): GameManager.sort_container_array(target_arr))
		r_head.add_child(sort_box_btn)

		if is_trough and meta.has("yard_key") and GameManager.world_node != null:
			var yk := String(meta.yard_key)
			var mg_btn := Button.new()
			mg_btn.text = "管理畜舍"
			UIHelper.style_button(mg_btn, Color(0.24, 0.34, 0.44), Color(0.34, 0.48, 0.60))
			mg_btn.pressed.connect(func():
				SfxManager.play("ui_click")
				GameManager.world_node.ranch.requested.emit("home", yk)
			)
			r_head.add_child(mg_btn)

	# 普通储物木箱色标与徽章标识栏
	if not is_ship and not mount_bag and not is_trough and not meta.is_empty():
		var tag_row := HBoxContainer.new()
		tag_row.add_theme_constant_override("separation", 4)
		view.right.add_child(tag_row)
		var tag_lbl := Label.new()
		tag_lbl.text = "箱标："
		tag_lbl.add_theme_font_size_override("font_size", 12)
		tag_lbl.add_theme_color_override("font_color", Color("#ffe082"))
		tag_row.add_child(tag_lbl)
		var cur_tint := String(meta.get("tint", ""))
		for pair in [["", "原木", Color("#a55b33")], ["red", "红", Color("#d9483b")], ["blue", "蓝", Color("#3d8ed6")], ["green", "绿", Color("#52a84c")], ["gold", "金", Color("#e8b63a")], ["purple", "紫", Color("#9b5ec7")]]:
			var tkey: String = pair[0]
			var tbtn := Button.new()
			tbtn.text = pair[1]
			tbtn.add_theme_font_size_override("font_size", 11)
			tbtn.custom_minimum_size = Vector2(30, 24)
			var col: Color = pair[2]
			UIHelper.style_button(tbtn, col.darkened(0.15 if tkey == cur_tint else 0.45), col)
			tbtn.pressed.connect(func():
				if tkey.is_empty():
					meta.erase("tint")
				else:
					meta["tint"] = tkey
				SfxManager.play("ui_click")
				view.refresh_requested.emit()
			)
			tag_row.add_child(tbtn)
		var badge_btn := Button.new()
		var cur_badge := String(meta.get("badge", ""))
		badge_btn.text = "清徽章" if not cur_badge.is_empty() else "贴首格图"
		badge_btn.add_theme_font_size_override("font_size", 11)
		UIHelper.style_button(badge_btn)
		badge_btn.pressed.connect(func():
			if not String(meta.get("badge", "")).is_empty():
				meta.erase("badge")
			else:
				for sl in target_arr:
					if sl != null:
						meta["badge"] = String(sl["id"])
						break
			SfxManager.play("ui_click")
			view.refresh_requested.emit()
		)
		tag_row.add_child(badge_btn)

	var box_grid := GridContainer.new()
	box_grid.columns = 4
	box_grid.add_theme_constant_override("h_separation", 8)
	box_grid.add_theme_constant_override("v_separation", 8)
	view.right.add_child(box_grid)

	for j in range(target_arr.size()):
		var cp := PanelContainer.new()
		cp.custom_minimum_size = Vector2(54, 54)
		UIHelper.populate_slot_visual(cp, target_arr[j])
		var cidx := j
		cp.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed:
				if ev.button_index == MOUSE_BUTTON_LEFT:
					if target_arr[cidx] != null:
						start_drag(target_arr, cidx, String(target_arr[cidx]["id"]))
				elif ev.button_index == MOUSE_BUTTON_RIGHT:
					if target_arr[cidx] == null and not is_ship:
						GameManager.sort_container_array(target_arr)
					else:
						GameManager.bag.transfer_single(target_arr, cidx, GameManager.inventory, false)
		)
		box_grid.add_child(cp)
		_right_slot_panels.append(cp)

	if not is_ship:
		_chest_trash_panel = PanelContainer.new()
		_chest_trash_panel.custom_minimum_size = Vector2(240, 38)
		var tst := UIHelper.make_panel_style(Color(0.28, 0.11, 0.12, 0.92), Color("#ef5350"), 5)
		tst.set_content_margin_all(6)
		_chest_trash_panel.add_theme_stylebox_override("panel", tst)
		var tlbl := Label.new()
		tlbl.text = "垃圾桶：拖拽杂物至此销毁（特殊物品需拖两次确认）"
		tlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tlbl.add_theme_font_size_override("font_size", 12)
		tlbl.add_theme_color_override("font_color", Color("#ffcdd2"))
		tlbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_chest_trash_panel.add_child(tlbl)
		view.right.add_child(_chest_trash_panel)

func start_drag(arr: Array, idx: int, item_id: String) -> void:
	_dragging = true
	_drag_src_arr = arr
	_drag_src_idx = idx
	_drag_ghost.texture = ArtDB.get_item_icon(item_id)
	_drag_ghost.position = view.get_local_mouse_position() - Vector2(18, 18)
	_drag_ghost.visible = true

func cancel_drag() -> void:
	_dragging = false
	_drag_src_arr = []
	_drag_src_idx = -1
	if _drag_ghost != null:
		_drag_ghost.visible = false

func finish_container_drag(release_pos: Vector2) -> void:
	var src_arr := _drag_src_arr
	var src_idx := _drag_src_idx
	cancel_drag()
	if src_idx < 0 or src_idx >= src_arr.size() or _target.is_empty():
		return
	var target_arr := _target
	var is_ship := _shipping

	if _chest_trash_panel != null and is_instance_valid(_chest_trash_panel) and _chest_trash_panel.get_global_rect().has_point(release_pos):
		var tslot = src_arr[src_idx]
		if tslot != null:
			var tid := String(tslot["id"])
			var sig := "%s:%d:%s" % [str(src_arr.hash()), src_idx, tid]
			if not ItemDB.is_sellable(tid) and _pending_trash_sig != sig:
				_pending_trash_sig = sig
				SfxManager.play("error")
				EventBus.toast_requested.emit("【%s】属于特殊装备/工具，再拖一次到垃圾桶确认销毁！" % ItemDB.get_item_name(tid), Color("#ffb74d"))
				return
			_pending_trash_sig = ""
			var tname := ItemDB.get_item_name(tid)
			var tcnt := int(tslot.get("count", 1))
			src_arr[src_idx] = null
			SfxManager.play("ui_click")
			EventBus.inventory_changed.emit()
			EventBus.toast_requested.emit("已销毁 %s ×%d" % [tname, tcnt], Color("#ef9a9a"))
		return

	for i in range(_left_slot_panels.size()):
		if _left_slot_panels[i].get_global_rect().has_point(release_pos):
			if is_same(src_arr, GameManager.inventory) and src_idx == i:
				# 原地轻点 = 快速转入右侧容器
				if GameManager.transfer_slot_to_array(GameManager.inventory, src_idx, target_arr, is_ship):
					SfxManager.play("ui_click")
			else:
				GameManager.swap_slots(src_arr, src_idx, GameManager.inventory, i)
				SfxManager.play("ui_click")
			return

	for j in range(_right_slot_panels.size()):
		if _right_slot_panels[j].get_global_rect().has_point(release_pos):
			if is_same(src_arr, target_arr) and src_idx == j:
				# 原地轻点 = 快速取回背包
				if GameManager.transfer_slot_to_array(target_arr, src_idx, GameManager.inventory, false):
					SfxManager.play("ui_click")
			else:
				var slot = src_arr[src_idx]
				if is_ship and slot != null and not ItemDB.is_sellable(String(slot["id"])):
					SfxManager.play("error")
					EventBus.toast_requested.emit("【%s】不可出售！" % ItemDB.get_item_name(String(slot["id"])), Color("#ef5350"))
					return
				GameManager.swap_slots(src_arr, src_idx, target_arr, j)
				SfxManager.play("ui_click")
			return
