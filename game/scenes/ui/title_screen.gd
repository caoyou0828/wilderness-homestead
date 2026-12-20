class_name TitleScreen
extends Control
## 标题与存档选择主菜单：支持自定义或随机世界种子、选择存档槽位新建世界、读取/删除已有存档

signal start_new_game_requested(seed_val: int, save_slot: int)
signal load_game_requested(save_slot: int, copy: int)
signal replay_intro_requested()

var dialog := preload("res://scenes/ui/slot_dialog.gd").new()

var _seed_input: LineEdit
var _slot_select: OptionButton
var _slots_box: VBoxContainer
var _web_status_label: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	add_child(dialog)
	EventBus.save_slots_changed.connect(_on_save_slots_changed)

func _build_ui() -> void:
	var bg := TextureRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.texture = ArtDB.meadow_background
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(780, 568) if SaveManager.is_web() else Vector2(680, 540)
	card.add_theme_stylebox_override("panel", UIHelper.make_panel_style(Color("#512c2afb"), Color("#ffbf62"), 5))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "裂 雾 群 岛 漂 流 录"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("#ffe082"))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "奇幻海岛漂流  ·  四季农牧  ·  灯火远航"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color("#a5d6a7"))
	vbox.add_child(sub)

	# 新建世界区块
	var new_panel := PanelContainer.new()
	new_panel.add_theme_stylebox_override("panel", UIHelper.make_panel_style(Color("#703927"), Color("#d7803b"), 6))
	vbox.add_child(new_panel)

	var new_vbox := VBoxContainer.new()
	new_vbox.add_theme_constant_override("separation", 8)
	new_panel.add_child(new_vbox)

	var nl := Label.new()
	nl.text = "开启新世界"
	nl.add_theme_font_size_override("font_size", 15)
	nl.add_theme_color_override("font_color", Color("#fff59d"))
	new_vbox.add_child(nl)

	var form_row := HBoxContainer.new()
	form_row.add_theme_constant_override("separation", 10)
	new_vbox.add_child(form_row)

	var seed_lbl := Label.new()
	seed_lbl.text = "地图种子："
	form_row.add_child(seed_lbl)

	_seed_input = LineEdit.new()
	_seed_input.placeholder_text = "留空则随机生成新种子"
	_seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form_row.add_child(_seed_input)

	_slot_select = OptionButton.new()
	form_row.add_child(_slot_select)

	var start_btn := Button.new()
	start_btn.text = "开始新游戏"
	start_btn.custom_minimum_size.x = 120
	UIHelper.style_button(start_btn, Color(0.22, 0.42, 0.24), Color(0.28, 0.54, 0.30))
	start_btn.pressed.connect(_on_start_new_pressed)
	form_row.add_child(start_btn)

	# 已有存档列表
	var load_title := Label.new()
	load_title.text = "读取本地存档（浏览器本地存储，支持 JSON 导入导出）" if SaveManager.is_web() else "读取本地存档"
	load_title.add_theme_font_size_override("font_size", 15)
	load_title.add_theme_color_override("font_color", Color("#fff59d"))
	vbox.add_child(load_title)

	_slots_box = VBoxContainer.new()
	_slots_box.add_theme_constant_override("separation", 8)
	vbox.add_child(_slots_box)

	if SaveManager.is_web():
		_web_status_label = Label.new()
		_web_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_web_status_label.add_theme_font_size_override("font_size", 12)
		_web_status_label.add_theme_color_override("font_color", Color("#ffe082"))
		_web_status_label.text = "网页版提示：存档保存在当前浏览器本地，清理缓存可能丢失；随时可点「导出」备份 JSON（与桌面版存档互通）。"
		vbox.add_child(_web_status_label)

	# 开局指南
	var guide := Label.new()
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide.add_theme_font_size_override("font_size", 12)
	guide.add_theme_color_override("font_color", Color("#b0bec5"))
	guide.text = "新手提示：开局先捡取身旁的【散落树枝】与【碎石】，按 Tab/B 手搓【石斧】【石锄】与【篝火】；从海滩向北可开垦草地，西边是淡水池塘，东边的月影商店每天清晨有商船送货；夜晚来临前记得点亮篝火或手举火把！" if SaveManager.is_web() else "新手提示：开局先捡取身旁的【散落树枝】与【碎石】，按 Tab 手搓【石斧】【石锄】与【篝火】；从海滩向北可开垦草地，西边是淡水池塘，东边的月影商店每天清晨有商船送货；夜晚来临前记得点亮篝火或手举火把！"
	vbox.add_child(guide)

	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 10)
	vbox.add_child(bottom_row)

	var intro_btn := Button.new()
	intro_btn.text = "序章预览"
	intro_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIHelper.style_button(intro_btn, Color("#3a4d5c"), Color("#4f687a"))
	intro_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		replay_intro_requested.emit()
	)
	bottom_row.add_child(intro_btn)

	if SaveManager.is_web():
		var fs_btn := Button.new()
		fs_btn.text = "切换全屏显示"
		fs_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIHelper.style_button(fs_btn, Color("#3a4d3b"), Color("#4b644d"))
		fs_btn.pressed.connect(func():
			SfxManager.play("ui_click")
			GameManager.toggle_web_fullscreen()
		)
		bottom_row.add_child(fs_btn)
	else:
		var quit_desktop := Button.new()
		quit_desktop.text = "退出游戏"
		quit_desktop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIHelper.style_button(quit_desktop)
		quit_desktop.pressed.connect(func(): get_tree().quit())
		bottom_row.add_child(quit_desktop)

	refresh_slots()

func refresh_slots() -> void:
	if _slots_box == null:
		return
	for c in _slots_box.get_children():
		_slots_box.remove_child(c)
		c.queue_free()
	_slot_select.clear()
	var first_empty := -1
	for s in range(1, SaveManager.MAX_SLOTS + 1):
		var sum := SaveManager.get_slot_summary(s)
		if not sum.occupied and first_empty < 0:
			first_empty = s - 1
		_slot_select.add_item("槽位 %d · %s" % [s, "已占用" if sum.occupied else "空"], s)
		var row_p := PanelContainer.new()
		var st := UIHelper.make_panel_style(Color("#40252a"), Color("#985338"), 6)
		st.set_content_margin_all(8)
		row_p.add_theme_stylebox_override("panel", st)
		_slots_box.add_child(row_p)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row_p.add_child(hb)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 13)
		var exists := bool(sum.get("exists", false))
		if exists:
			var recovery := " [备份 %d]" % sum.copy if sum.copy > 0 else ""
			lbl.text = "槽位 %d%s   第 %d 天 · %d 金   %s" % [s, recovery, sum.day, sum.gold, sum.saved_at]
			lbl.tooltip_text = "地图种子 %d" % sum.seed
			lbl.add_theme_color_override("font_color", Color("#ffe082") if sum.copy > 0 else Color("#e8f5e9"))
		else:
			lbl.text = "槽位 %d   %s" % [s, "文件损坏或无法读取" if sum.occupied else "空槽位"]
			lbl.add_theme_color_override("font_color", Color("#ff9985") if sum.occupied else Color("#d9b788"))
		hb.add_child(lbl)

		var slot_idx := s
		var load_btn := Button.new()
		load_btn.text = "读取备份" if sum.get("copy", 0) > 0 else "继续游玩"
		load_btn.disabled = not exists
		UIHelper.style_button(load_btn)
		load_btn.pressed.connect(func():
			SfxManager.play("ui_click")
			load_game_requested.emit(slot_idx, 0)
		)
		hb.add_child(load_btn)

		var backups := Button.new()
		backups.text = "历史"
		backups.tooltip_text = "查看最近三份备份"
		backups.disabled = not SaveManager.has_backups(slot_idx)
		UIHelper.style_button(backups)
		backups.pressed.connect(dialog.backups.bind(slot_idx, load_game_requested.emit))
		hb.add_child(backups)

		if SaveManager.is_web():
			var exp_btn := Button.new()
			exp_btn.text = "导出"
			exp_btn.tooltip_text = "导出 JSON 存档备份（与桌面版互通）"
			exp_btn.disabled = not exists
			UIHelper.style_button(exp_btn, Color("#355563"), Color("#456f80"))
			exp_btn.pressed.connect(func():
				SfxManager.play("ui_click")
				SaveManager.download_slot_on_web(slot_idx)
			)
			hb.add_child(exp_btn)

			var imp_btn := Button.new()
			imp_btn.text = "导入"
			imp_btn.tooltip_text = "从本地 JSON 文件导入到此槽位（旧进度会自动备份）"
			UIHelper.style_button(imp_btn, Color("#495836"), Color("#5d7145"))
			imp_btn.pressed.connect(func():
				SfxManager.play("ui_click")
				SaveManager.request_import_slot_on_web(slot_idx)
			)
			hb.add_child(imp_btn)

		var del_btn := Button.new()
		del_btn.text = "删除"
		del_btn.disabled = not sum.occupied
		UIHelper.style_button(del_btn, Color(0.35, 0.18, 0.18), Color(0.48, 0.24, 0.24))
		del_btn.pressed.connect(dialog.confirm.bind(
			"删除槽位 %d？" % slot_idx, "此槽位的进度和所有历史备份都会永久删除，无法撤销。",
			"永久删除", _delete_slot.bind(slot_idx)))
		hb.add_child(del_btn)
	_slot_select.select(maxi(0, first_empty))

func _delete_slot(slot: int) -> void:
	if not SaveManager.delete_save(slot):
		dialog.alert(SaveManager.last_error)
	refresh_slots()

func _on_save_slots_changed(_slot: int, message: String, ok: bool) -> void:
	refresh_slots()
	if _web_status_label != null and not message.is_empty():
		_web_status_label.text = message
		_web_status_label.add_theme_color_override("font_color", Color("#a5d6a7") if ok else Color("#ff9985"))
	if visible and not ok and not message.is_empty():
		dialog.alert(message)

func _on_start_new_pressed() -> void:
	SfxManager.play("ui_click")
	var raw_txt := _seed_input.text.strip_edges()
	var chosen_seed := 0
	if raw_txt.is_empty():
		randomize()
		chosen_seed = randi_range(100000, 999999)
	elif raw_txt.is_valid_int():
		chosen_seed = int(raw_txt)
	else:
		chosen_seed = absi(hash(raw_txt)) % 1000000
	var chosen_slot := _slot_select.get_selected_id()
	if SaveManager.has_save(chosen_slot):
		dialog.confirm("在槽位 %d 开始新游戏？" % chosen_slot,
			"该槽位已有文件，新世界会覆盖原进度。可正常读取的旧进度会保留在历史备份中。",
			"覆盖并开始", start_new_game_requested.emit.bind(chosen_seed, chosen_slot))
	else:
		start_new_game_requested.emit(chosen_seed, chosen_slot)
