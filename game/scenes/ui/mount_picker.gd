extends Control
## 长按 R 弹出的坐骑选择面板：切换绑定并吹长哨召唤坐骑骑乘

var _farm
var _list_box: VBoxContainer
var _items: Array[Dictionary] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	var dimmer := ColorRect.new()
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0, 0, 0, 0.45)
	dimmer.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			close_modal()
	)
	add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 0)
	panel.add_theme_stylebox_override("panel", UIHelper.make_panel_style())
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var head := HBoxContainer.new()
	vbox.add_child(head)

	var title := Label.new()
	title.text = "吹哨召唤 · 选择坐骑"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color("#ffe082"))
	head.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "关闭 [Esc]"
	UIHelper.style_button(close_btn)
	close_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		close_modal()
	)
	head.add_child(close_btn)

	var hint := Label.new()
	hint.text = "点击或按数字键 1~9 切换并长吹口哨召唤（短按 R 快速上下当前坐骑）"
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color("#b0bec5"))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(hint)

	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 6)
	vbox.add_child(_list_box)

func open_modal(farm) -> void:
	_farm = farm
	_rebuild()
	visible = true
	GameManager.ui_modal_open = true

func close_modal() -> void:
	if not visible:
		return
	visible = false
	GameManager.ui_modal_open = false

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			var idx: int = int(event.keycode) - int(KEY_1)
			if idx < _items.size():
				_pick_mount(String(_items[idx].uid))
				get_viewport().set_input_as_handled()

func _pick_mount(uid: String) -> void:
	if _farm == null:
		return
	close_modal()
	_farm.summon_mount(uid)

func _rebuild() -> void:
	for c in _list_box.get_children():
		c.queue_free()
	_items.clear()
	if _farm == null:
		return
	_items = _farm.available_mounts()
	if _items.is_empty():
		var empty := Label.new()
		empty.text = "尚未拥有坐骑。可在草原驯养野牛/骏马、在中央云巅山顶拾取巨隼蛋，或按 V 在动物商队购买骏马。"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_color_override("font_color", Color("#ffcc80"))
		empty.add_theme_font_size_override("font_size", 13)
		_list_box.add_child(empty)
		return

	for i in range(_items.size()):
		var a: Dictionary = _items[i]
		var c: Dictionary = ItemDB.animals[a.id]
		var ready: bool = _farm._can_ride_mount(a, false)
		var is_cur: bool = (a.uid == _farm.riding)
		var is_bound: bool = (a.uid == _farm.bound)

		var status_parts: Array[String] = []
		if is_cur:
			status_parts.append("骑乘中")
		elif a.injury > 0:
			status_parts.append("力竭休养 %d 天" % int(a.injury))
		elif a.state != "DOMESTICATED":
			status_parts.append("驯化中 %d/%d" % [int(a.progress), int(a.days)])
		elif a.age < 3:
			status_parts.append("成长 %d/3" % int(a.age))
		elif not a.saddle:
			status_parts.append("未装鞍具")
		elif a.id == "falcon" and float(a.energy) < 15.0:
			status_parts.append("耐力不足 (%d%%)" % int(a.energy))
		else:
			status_parts.append("停靠原地" if a.mode == "stay" else "在兽厩")
			if is_bound:
				status_parts.append("默认绑定")
		if a.id == "falcon":
			status_parts.append("耐力 %d%%" % int(a.energy))
		status_parts.append("生命 %d/%d" % [int(a.hp), int(c.hp)])

		var card := PanelContainer.new()
		var bg := Color(0.18, 0.25, 0.19, 0.94) if is_cur else (Color(0.20, 0.18, 0.14, 0.94) if ready else Color(0.15, 0.14, 0.14, 0.85))
		var bd := Color("#81c784") if is_cur else (Color("#ffe082") if (is_bound and ready) else Color(0.42, 0.34, 0.25))
		var st := UIHelper.make_panel_style(bg, bd, 6)
		st.set_content_margin_all(8)
		card.add_theme_stylebox_override("panel", st)
		_list_box.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var key_lbl := Label.new()
		key_lbl.text = "[%d]" % (i + 1) if i < 9 else "   "
		key_lbl.add_theme_color_override("font_color", Color("#80deea"))
		key_lbl.add_theme_font_size_override("font_size", 13)
		key_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(key_lbl)

		var icon := TextureRect.new()
		icon.texture = ArtDB.animals[a.id + "0"]
		icon.custom_minimum_size = Vector2(36, 36)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)

		var name_l := Label.new()
		name_l.text = "%s  #%s" % [c.name, a.uid.substr(1)]
		name_l.add_theme_font_size_override("font_size", 14)
		name_l.add_theme_color_override("font_color", Color("#fff8e1") if ready or is_cur else Color("#9e9e9e"))
		info.add_child(name_l)

		var sub_l := Label.new()
		sub_l.text = " · ".join(status_parts)
		sub_l.add_theme_font_size_override("font_size", 11)
		sub_l.add_theme_color_override("font_color", Color("#c8e6c9") if is_cur else Color("#cfd8dc"))
		info.add_child(sub_l)

		var btn := Button.new()
		btn.text = "下骑留原地" if is_cur else ("召唤骑乘" if ready else "不可骑")
		btn.disabled = (not ready and not is_cur)
		UIHelper.style_button(btn, Color("#32674e") if ready or is_cur else Color("#4a3a30"), Color("#4d8762"))
		var uid := String(a.uid)
		btn.pressed.connect(func(): _pick_mount(uid))
		row.add_child(btn)
