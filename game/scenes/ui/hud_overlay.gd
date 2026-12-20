class_name HUDOverlay
extends Control
## 常驻 HUD v0.3：左上生命/饱食/金币/装备属性与料理 Buff，右上季节/天数/天气/标点小地图，鼠标悬停详情浮窗，底部 8 格快捷栏

var _hp_bar: ProgressBar
var _hp_label: Label
var _hunger_tag: Label
var _hunger_bar: ProgressBar
var _hunger_fg: StyleBoxFlat
var _hunger_label: Label
var _gold_label: Label
var _equip_summary_label: Label
var _buff_label: Label
var _biome_label: Label

var _status_vignette: Control
var _alert_banner: Label
var _alert_pulse: float = 0.0

var _season_label: Label
var _time_label: Label
var _weather_label: Label
var _minimap_ctrl: Control

var _hover_panel: PanelContainer
var _hover_title: Label
var _hover_detail: Label
var _hover_bar: ProgressBar

var _hotbar_panels: Array[PanelContainer] = []
var _held_name_label: Label
var _prompt_label: Label
var _toast_box: VBoxContainer
var _save_badge: PanelContainer
var _save_badge_label: Label
var _save_badge_timer: float = 0.0

var _minimap_timer: float = 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_ui()

	EventBus.player_stats_changed.connect(_on_stats_changed)
	EventBus.inventory_changed.connect(_refresh_hotbar)
	EventBus.equipment_changed.connect(_refresh_equip_summary)
	EventBus.hotbar_selection_changed.connect(func(_idx: int): _refresh_hotbar())
	EventBus.time_updated.connect(_on_time_updated)
	EventBus.weather_changed.connect(func(_w: String): _update_time_header())
	EventBus.season_changed.connect(func(_s: String): _update_time_header())
	EventBus.interaction_prompt_changed.connect(_on_prompt_changed)
	EventBus.hover_info_changed.connect(_on_hover_info_changed)
	EventBus.toast_requested.connect(_on_toast)
	EventBus.chunk_explored.connect(func(_c: Vector2i): _minimap_ctrl.queue_redraw())
	EventBus.map_markers_changed.connect(func(): _minimap_ctrl.queue_redraw())
	EventBus.game_saved.connect(_on_game_saved)

func _process(delta: float) -> void:
	if not visible or not GameManager.in_game:
		return

	if _hover_panel.visible:
		var mp := get_local_mouse_position()
		var vp := size
		var pos := mp + Vector2(18, 16)
		if pos.x + _hover_panel.size.x > vp.x - 12:
			pos.x = mp.x - _hover_panel.size.x - 14
		if pos.y + _hover_panel.size.y > vp.y - 12:
			pos.y = mp.y - _hover_panel.size.y - 14
		_hover_panel.position = pos.max(Vector2(4, 4))

	_alert_pulse += delta
	_update_status_alerts()

	if _save_badge != null and _save_badge.visible:
		_save_badge_timer -= delta
		if _save_badge_timer <= 0.0:
			_save_badge.visible = false
		else:
			_save_badge.modulate.a = clampf(_save_badge_timer / 0.55, 0.0, 1.0)

	_minimap_timer -= delta
	if _minimap_timer <= 0.0:
		_minimap_timer = 0.25
		_minimap_ctrl.queue_redraw()
		_refresh_equip_summary()
		if GameManager.world_node != null and GameManager.player_node != null:
			if GameManager.world_node.mountain.active:
				_biome_label.text=GameManager.world_node.mountain.title()
				if GameManager.world_node.mountain.level>=2:
					_biome_label.text+="    [X] 快速下山"
			elif GameManager.world_node.caves.active:
				_biome_label.text=GameManager.world_node.caves.title()
			elif GameManager.world_node.in_interior:
				_biome_label.text = "区域：温馨农舍（室内恒温明亮）"
			else:
				var pt: Vector2i = GameManager.world_node.world_to_tile(GameManager.player_node.global_position)
				var bid: String = GameManager.world_node.get_biome_at(pt.x, pt.y)
				var bname := String(ItemDB.get_biome(bid).get("name", "海洋边界"))
				if GameManager.world_node.get_tile_type(pt.x, pt.y) == "sand":
					bname = "海滩"
				_biome_label.text = "区域：%s (%d, %d)" % [bname, pt.x, pt.y]

func _build_ui() -> void:
	# 0. 全屏低饱食与黑暗逼近边缘视觉预警层（完全不拦截鼠标）
	_status_vignette = Control.new()
	_status_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_status_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_vignette.draw.connect(_draw_status_vignette)
	add_child(_status_vignette)

	_alert_banner = Label.new()
	_alert_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_alert_banner.offset_left = -240
	_alert_banner.offset_right = 240
	_alert_banner.offset_top = 18
	_alert_banner.offset_bottom = 46
	_alert_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_alert_banner.add_theme_font_size_override("font_size", 15)
	_alert_banner.add_theme_color_override("font_outline_color", Color.BLACK)
	_alert_banner.add_theme_constant_override("outline_size", 4)
	_alert_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_banner.visible = false
	add_child(_alert_banner)

	# 1. 左上角角色状态面板
	var tl_panel := PanelContainer.new()
	tl_panel.add_theme_stylebox_override("panel", UIHelper.make_panel_style())
	tl_panel.position = Vector2(14, 14)
	tl_panel.custom_minimum_size = Vector2(252, 142)
	add_child(tl_panel)

	var tl_vbox := VBoxContainer.new()
	tl_vbox.add_theme_constant_override("separation", 5)
	tl_panel.add_child(tl_vbox)

	var hp_row := HBoxContainer.new()
	tl_vbox.add_child(hp_row)
	var hp_tag := Label.new()
	hp_tag.text = "生命"
	hp_tag.custom_minimum_size.x = 38
	hp_tag.add_theme_font_size_override("font_size", 13)
	hp_row.add_child(hp_tag)

	_hp_bar = ProgressBar.new()
	_hp_bar.max_value = 100
	_hp_bar.value = 100
	_hp_bar.show_percentage = false
	_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_bar.custom_minimum_size.y = 17
	var hp_fg := StyleBoxFlat.new()
	hp_fg.bg_color = Color("#e53935")
	hp_fg.set_corner_radius_all(4)
	_hp_bar.add_theme_stylebox_override("fill", hp_fg)
	hp_row.add_child(_hp_bar)

	_hp_label = Label.new()
	_hp_label.text = "100/100"
	_hp_label.custom_minimum_size.x = 58
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hp_label.add_theme_font_size_override("font_size", 12)
	hp_row.add_child(_hp_label)

	var hg_row := HBoxContainer.new()
	tl_vbox.add_child(hg_row)
	_hunger_tag = Label.new()
	_hunger_tag.text = "饱食"
	_hunger_tag.custom_minimum_size.x = 38
	_hunger_tag.add_theme_font_size_override("font_size", 13)
	hg_row.add_child(_hunger_tag)

	_hunger_bar = ProgressBar.new()
	_hunger_bar.max_value = 150
	_hunger_bar.value = 150
	_hunger_bar.show_percentage = false
	_hunger_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hunger_bar.custom_minimum_size.y = 17
	_hunger_fg = StyleBoxFlat.new()
	_hunger_fg.bg_color = Color("#fb8c00")
	_hunger_fg.set_corner_radius_all(4)
	_hunger_bar.add_theme_stylebox_override("fill", _hunger_fg)
	hg_row.add_child(_hunger_bar)

	_hunger_label = Label.new()
	_hunger_label.text = "150/150"
	_hunger_label.custom_minimum_size.x = 58
	_hunger_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hunger_label.add_theme_font_size_override("font_size", 12)
	hg_row.add_child(_hunger_label)

	var info_row := HBoxContainer.new()
	tl_vbox.add_child(info_row)
	_gold_label = Label.new()
	_gold_label.text = "金币：50"
	_gold_label.add_theme_color_override("font_color", Color("#ffd54f"))
	_gold_label.add_theme_font_size_override("font_size", 13)
	_gold_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_row.add_child(_gold_label)

	var arrow_hint := Label.new()
	arrow_hint.name = "ArrowCount"
	arrow_hint.add_theme_font_size_override("font_size", 12)
	arrow_hint.add_theme_color_override("font_color", Color("#cfd8dc"))
	info_row.add_child(arrow_hint)

	_equip_summary_label = Label.new()
	_equip_summary_label.add_theme_font_size_override("font_size", 11)
	_equip_summary_label.add_theme_color_override("font_color", Color("#ffe0b2"))
	tl_vbox.add_child(_equip_summary_label)

	_buff_label = Label.new()
	_buff_label.add_theme_font_size_override("font_size", 11)
	_buff_label.add_theme_color_override("font_color", Color("#80deea"))
	_buff_label.visible = false
	tl_vbox.add_child(_buff_label)

	_biome_label = Label.new()
	_biome_label.text = "区域：平地家园"
	_biome_label.add_theme_color_override("font_color", Color("#b2dfdb"))
	_biome_label.add_theme_font_size_override("font_size", 12)
	tl_vbox.add_child(_biome_label)

	# 2. 右上角季节、时间、天气与小地图面板
	var tr_panel := PanelContainer.new()
	tr_panel.add_theme_stylebox_override("panel", UIHelper.make_panel_style())
	tr_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_panel.offset_left = -208
	tr_panel.offset_top = 14
	tr_panel.offset_right = -14
	tr_panel.offset_bottom = 290 if GameManager.is_web() else 258
	add_child(tr_panel)

	var tr_vbox := VBoxContainer.new()
	tr_vbox.add_theme_constant_override("separation", 3)
	tr_panel.add_child(tr_vbox)

	_season_label = Label.new()
	_season_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_season_label.add_theme_font_size_override("font_size", 14)
	tr_vbox.add_child(_season_label)

	_time_label = Label.new()
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time_label.add_theme_font_size_override("font_size", 13)
	_time_label.add_theme_color_override("font_color", Color("#fff59d"))
	tr_vbox.add_child(_time_label)

	_weather_label = Label.new()
	_weather_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_weather_label.add_theme_font_size_override("font_size", 12)
	tr_vbox.add_child(_weather_label)

	var map_center := CenterContainer.new()
	tr_vbox.add_child(map_center)
	_minimap_ctrl = Control.new()
	_minimap_ctrl.custom_minimum_size = Vector2(124, 124)
	_minimap_ctrl.draw.connect(_draw_minimap)
	map_center.add_child(_minimap_ctrl)

	var shortcut_lbl := Label.new()
	shortcut_lbl.text = "[Tab/B]包 [M]图 [G]作物 [K]食谱 [V]牧场\n[H]吃药 [J]干粮 [Q]丢弃 [右键栏]整理" if GameManager.is_web() else "[Tab]包 [M]图 [G]作物 [K]食谱 [V]牧场\n[H]吃药 [J]干粮 [Q]丢弃 [右键栏]整理"
	shortcut_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shortcut_lbl.add_theme_font_size_override("font_size", 10)
	shortcut_lbl.add_theme_color_override("font_color", Color(0.8, 0.76, 0.68))
	tr_vbox.add_child(shortcut_lbl)

	if GameManager.is_web():
		var web_bar := HBoxContainer.new()
		web_bar.add_theme_constant_override("separation", 6)
		tr_vbox.add_child(web_bar)

		var pause_btn := Button.new()
		pause_btn.text = "菜单 [P]"
		pause_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pause_btn.focus_mode = Control.FOCUS_NONE
		pause_btn.add_theme_font_size_override("font_size", 11)
		UIHelper.style_button(pause_btn)
		pause_btn.pressed.connect(func():
			SfxManager.play("ui_click")
			EventBus.open_pause_requested.emit()
		)
		web_bar.add_child(pause_btn)

		var fs_btn := Button.new()
		fs_btn.text = "全屏"
		fs_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fs_btn.focus_mode = Control.FOCUS_NONE
		fs_btn.add_theme_font_size_override("font_size", 11)
		UIHelper.style_button(fs_btn, Color("#3a4d3b"), Color("#4b644d"))
		fs_btn.pressed.connect(func():
			SfxManager.play("ui_click")
			GameManager.toggle_web_fullscreen()
		)
		web_bar.add_child(fs_btn)

	# 3. 鼠标悬停目标详情浮窗（QoL 2）
	_hover_panel = PanelContainer.new()
	var hstyle := UIHelper.make_panel_style(Color(0.09, 0.09, 0.10, 0.92), Color(0.75, 0.62, 0.38), 6)
	hstyle.set_content_margin_all(7)
	_hover_panel.add_theme_stylebox_override("panel", hstyle)
	_hover_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_panel.visible = false
	add_child(_hover_panel)

	var hvbox := VBoxContainer.new()
	hvbox.add_theme_constant_override("separation", 3)
	hvbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_panel.add_child(hvbox)

	_hover_title = Label.new()
	_hover_title.add_theme_font_size_override("font_size", 13)
	_hover_title.add_theme_color_override("font_color", Color("#ffe082"))
	_hover_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hvbox.add_child(_hover_title)

	_hover_detail = Label.new()
	_hover_detail.add_theme_font_size_override("font_size", 11)
	_hover_detail.add_theme_color_override("font_color", Color("#e0e0e0"))
	_hover_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hvbox.add_child(_hover_detail)

	_hover_bar = ProgressBar.new()
	_hover_bar.max_value = 1.0
	_hover_bar.show_percentage = false
	_hover_bar.custom_minimum_size = Vector2(160, 7)
	_hover_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hbfg := StyleBoxFlat.new()
	hbfg.bg_color = Color("#66bb6a")
	hbfg.set_corner_radius_all(3)
	_hover_bar.add_theme_stylebox_override("fill", hbfg)
	hvbox.add_child(_hover_bar)

	# 4. 底部快捷栏 + 提示 + 吐司
	var bottom_vbox := VBoxContainer.new()
	bottom_vbox.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_vbox.offset_top = -155
	bottom_vbox.offset_bottom = -12
	bottom_vbox.alignment = BoxContainer.ALIGNMENT_END
	bottom_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(bottom_vbox)

	_toast_box = VBoxContainer.new()
	_toast_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_vbox.add_child(_toast_box)

	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 14)
	_prompt_label.add_theme_color_override("font_color", Color("#fff59d"))
	_prompt_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_prompt_label.add_theme_constant_override("outline_size", 4)
	bottom_vbox.add_child(_prompt_label)

	_held_name_label = Label.new()
	_held_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_held_name_label.add_theme_font_size_override("font_size", 13)
	_held_name_label.add_theme_color_override("font_color", Color("#e0e0e0"))
	_held_name_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_held_name_label.add_theme_constant_override("outline_size", 3)
	bottom_vbox.add_child(_held_name_label)

	var hb_center := CenterContainer.new()
	bottom_vbox.add_child(hb_center)

	var hb_panel := PanelContainer.new()
	hb_panel.add_theme_stylebox_override("panel", UIHelper.make_panel_style())
	hb_center.add_child(hb_panel)

	var hb_row := HBoxContainer.new()
	hb_row.add_theme_constant_override("separation", 6)
	hb_panel.add_child(hb_row)

	_hotbar_panels.clear()
	for i in range(GameManager.HOTBAR_SLOTS):
		var slot_p := PanelContainer.new()
		slot_p.custom_minimum_size = Vector2(52, 52)
		var idx := i
		slot_p.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed:
				if ev.button_index == MOUSE_BUTTON_LEFT:
					GameManager.set_selected_slot(idx)
				elif ev.button_index == MOUSE_BUTTON_RIGHT:
					GameManager.sort_and_merge_inventory()
					EventBus.toast_requested.emit("已快速整理并合并背包与快捷栏。", Color("#a5d6a7"))
		)
		hb_row.add_child(slot_p)
		_hotbar_panels.append(slot_p)

	_save_badge = PanelContainer.new()
	var sbst := UIHelper.make_panel_style(Color(0.11, 0.24, 0.16, 0.92), Color("#81c784"), 5)
	sbst.set_content_margin_all(7)
	_save_badge.add_theme_stylebox_override("panel", sbst)
	_save_badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_save_badge.offset_left = -212
	_save_badge.offset_right = -16
	_save_badge.offset_top = -48
	_save_badge.offset_bottom = -16
	_save_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_save_badge.visible = false
	add_child(_save_badge)

	_save_badge_label = Label.new()
	_save_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_save_badge_label.add_theme_font_size_override("font_size", 12)
	_save_badge_label.add_theme_color_override("font_color", Color("#c8e6c9"))
	_save_badge.add_child(_save_badge_label)

	refresh_all()

func _on_game_saved(slot: int) -> void:
	if _save_badge == null:
		return
	_save_badge_label.text = "✓ 存档槽 %d 已保存" % slot
	_save_badge_timer = 2.8
	_save_badge.modulate.a = 1.0
	_save_badge.visible = true

func _update_status_alerts() -> void:
	var h := GameManager.hunger
	var pulse := 0.5 + 0.5 * sin(_alert_pulse * 5.2)
	var fast_pulse := 0.5 + 0.5 * sin(_alert_pulse * 9.5)
	if _hunger_fg != null:
		if h <= 20.0:
			_hunger_fg.bg_color = Color("#e53935").lerp(Color("#ff8a65"), fast_pulse * 0.45)
			_hunger_tag.text = "饥饿"
			_hunger_tag.add_theme_color_override("font_color", Color("#ff8a80"))
			_hunger_label.add_theme_color_override("font_color", Color("#ff8a80"))
		elif h <= 45.0:
			_hunger_fg.bg_color = Color("#ff7043").lerp(Color("#ffb74d"), pulse)
			_hunger_tag.text = "偏饿"
			_hunger_tag.add_theme_color_override("font_color", Color("#ffcc80"))
			_hunger_label.add_theme_color_override("font_color", Color("#ffe082"))
		else:
			_hunger_fg.bg_color = Color("#fb8c00")
			_hunger_tag.text = "饱食"
			_hunger_tag.remove_theme_color_override("font_color")
			_hunger_label.remove_theme_color_override("font_color")

	var dark_danger := 0.0
	var dark_flash := 0.0
	if GameManager.player_node != null and GameManager.player_node.has_method("get_darkness_danger"):
		dark_danger = GameManager.player_node.get_darkness_danger()
		dark_flash = float(GameManager.player_node.dark_strike_flash)

	if dark_danger > 0.05 or dark_flash > 0.0:
		_alert_banner.visible = true
		_alert_banner.text = "⚠ 黑暗侵袭！快点亮火把或靠近光源！" if (dark_danger > 0.72 or dark_flash > 0.0) else "⚠ 黑暗正在逼近，请尽快寻找光源…"
		_alert_banner.add_theme_color_override("font_color", Color("#ea80fc").lerp(Color("#ff5252"), fast_pulse))
	elif h <= 20.0:
		_alert_banner.visible = true
		_alert_banner.text = "⚠ 体力严重不足！按 [J] 快速吃干粮补充"
		_alert_banner.add_theme_color_override("font_color", Color("#ff8a80").lerp(Color("#ffe082"), fast_pulse))
	elif h <= 45.0:
		_alert_banner.visible = true
		_alert_banner.text = "体力偏低，按 [J] 可随时吃干粮"
		_alert_banner.add_theme_color_override("font_color", Color("#ffcc80"))
		_alert_banner.modulate.a = 0.65 + 0.35 * pulse
	else:
		_alert_banner.visible = false
		_alert_banner.modulate.a = 1.0

	if dark_danger > 0.0 or dark_flash > 0.0 or h <= 45.0:
		_status_vignette.queue_redraw()
	elif _status_vignette != null:
		_status_vignette.queue_redraw()

func _draw_status_vignette() -> void:
	var vp := size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	var h := GameManager.hunger
	var pulse := 0.5 + 0.5 * sin(_alert_pulse * 5.2)
	var fast_pulse := 0.5 + 0.5 * sin(_alert_pulse * 9.5)

	# 1. 低饱食度柔和暖橙/红边缘呼吸光晕（<= 45 开始显现，<= 20 加强）
	if h <= 45.0:
		var sev := clampf((45.0 - h) / 45.0, 0.0, 1.0)
		var base_col := Color(0.95, 0.45, 0.12) if h > 20.0 else Color(0.90, 0.16, 0.14)
		var max_a := (0.14 + 0.18 * sev) * (0.65 + 0.35 * (fast_pulse if h <= 20.0 else pulse))
		var bands := 4
		for i in range(bands):
			var frac := 1.0 - float(i) / float(bands)
			var thick := (18.0 + 28.0 * sev) * (float(i + 1) / float(bands))
			var col := Color(base_col.r, base_col.g, base_col.b, max_a * frac * 0.45)
			_status_vignette.draw_rect(Rect2(0, 0, vp.x, thick), col)
			_status_vignette.draw_rect(Rect2(0, vp.y - thick, vp.x, thick), col)
			_status_vignette.draw_rect(Rect2(0, thick, thick, vp.y - thick * 2.0), col)
			_status_vignette.draw_rect(Rect2(vp.x - thick, thick, thick, vp.y - thick * 2.0), col)

	# 2. 黑暗侵袭逼近暗紫阴影收缩 + 受击紫红闪屏
	var dark_danger := 0.0
	var dark_flash := 0.0
	if GameManager.player_node != null and GameManager.player_node.has_method("get_darkness_danger"):
		dark_danger = GameManager.player_node.get_darkness_danger()
		dark_flash = float(GameManager.player_node.dark_strike_flash)
	if dark_danger > 0.01 or dark_flash > 0.0:
		var creep := clampf(dark_danger * 0.85 + dark_flash * 0.45, 0.0, 1.0)
		var bands2 := 5
		var max_thick := 42.0 + 92.0 * creep
		var d_col := Color(0.18, 0.03, 0.28).lerp(Color(0.55, 0.06, 0.35), clampf(dark_flash * 1.4, 0.0, 1.0))
		for i in range(bands2):
			var frac := 1.0 - float(i) / float(bands2)
			var t := max_thick * (float(i + 1) / float(bands2))
			var a := (0.28 + 0.42 * creep) * (0.78 + 0.22 * fast_pulse) * frac * 0.48
			var col2 := Color(d_col.r, d_col.g, d_col.b, a)
			_status_vignette.draw_rect(Rect2(0, 0, vp.x, t), col2)
			_status_vignette.draw_rect(Rect2(0, vp.y - t, vp.x, t), col2)
			_status_vignette.draw_rect(Rect2(0, t, t, vp.y - t * 2.0), col2)
			_status_vignette.draw_rect(Rect2(vp.x - t, t, t, vp.y - t * 2.0), col2)

func refresh_all() -> void:
	_refresh_hotbar()
	_refresh_equip_summary()
	_on_stats_changed(GameManager.hp, GameManager.max_hp, GameManager.hunger, GameManager.max_hunger, GameManager.gold)
	_update_time_header()
	_minimap_ctrl.queue_redraw()

func _refresh_equip_summary() -> void:
	var eq := GameManager.get_equip_totals()
	_equip_summary_label.text = "防御:%d  移速:+%d%%  保暖:%d  消暑:%d" % [
		int(eq["defense"]),
		int(round(float(eq["speed_bonus"]) * 100.0)),
		int(eq["warmth"]),
		int(eq["coolness"])
	]
	var btxt := GameManager.get_active_buffs_text()
	_buff_label.visible = not btxt.is_empty()
	_buff_label.text = "料理增益：" + btxt

func _on_hover_info_changed(title_s: String, detail_s: String, ratio: float) -> void:
	if title_s.is_empty():
		_hover_panel.visible = false
		return
	_hover_title.text = title_s
	_hover_detail.text = detail_s
	_hover_bar.visible = ratio >= 0.0
	if ratio >= 0.0:
		_hover_bar.value = ratio
	_hover_panel.reset_size()
	_hover_panel.visible = true

func _on_stats_changed(hp: float, max_hp: float, hunger: float, max_hunger: float, gold: int) -> void:
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_hp_label.text = "%d/%d" % [int(ceil(hp)), int(max_hp)]
	_hunger_bar.max_value = max_hunger
	_hunger_bar.value = hunger
	_hunger_label.text = "%d/%d" % [int(ceil(hunger)), int(max_hunger)]
	_gold_label.text = "金币：%d  (箭:%d)" % [gold, GameManager.count_item("arrow")]

func _on_time_updated(_day: int, _tod: float, _phase: String) -> void:
	_update_time_header()

func _update_time_header() -> void:
	var season := TimeManager.get_season()
	var scol := Color("#81c784")
	match season:
		"summer": scol = Color("#ffd54f")
		"autumn": scol = Color("#ffb74d")
		"winter": scol = Color("#81d4fa")
	_season_label.text = "第%d年 · %s %d/%d" % [TimeManager.get_year(), TimeManager.get_season_cn(), TimeManager.get_season_day(), TimeManager.DAYS_PER_SEASON]
	_season_label.add_theme_color_override("font_color", scol)

	var spd := "" if TimeManager.speed_multiplier <= 1.05 else " (%.0fx)" % TimeManager.speed_multiplier
	_time_label.text = "总第 %d 天  %s%s" % [TimeManager.day, TimeManager.get_clock_string(), spd]
	_weather_label.text = "%s · %s" % [TimeManager.get_phase_cn(), "地下" if GameManager.world_node!=null and GameManager.world_node.caves.active else TimeManager.get_weather_cn()]

func _refresh_hotbar() -> void:
	for i in range(_hotbar_panels.size()):
		var sdata = GameManager.inventory[i] if i < GameManager.inventory.size() else null
		UIHelper.populate_slot_visual(_hotbar_panels[i], sdata, str(i + 1), i == GameManager.selected_slot)

	_gold_label.text = "金币：%d  (箭:%d)" % [GameManager.gold, GameManager.count_item("arrow")]
	var sel = GameManager.get_selected_item()
	if sel == null:
		_held_name_label.text = "手持：空手（按住左键可连续采集树枝、碎石、野果）"
	else:
		var def := ItemDB.get_item(String(sel["id"]))
		var extra := ""
		if sel.has("water"):
			extra = " [水量 %d/%d]" % [int(sel["water"]), int(def.get("max_water", 12))]
		elif sel.has("durability"):
			extra = " [耐久 %d]" % int(sel["durability"])
		elif sel.has("burn_left"):
			extra = " [燃烧 %.0fs]" % float(sel["burn_left"])
		_held_name_label.text = "手持：%s%s" % [def.get("name", sel["id"]), extra]

func _on_prompt_changed(txt: String) -> void:
	_prompt_label.text = txt

func _on_toast(txt: String, col: Color) -> void:
	if _toast_box.get_child_count() >= 4:
		_toast_box.get_child(0).queue_free()
	var lbl := Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 4)
	_toast_box.add_child(lbl)
	var tw := create_tween()
	tw.tween_interval(2.8)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.6)
	tw.tween_callback(lbl.queue_free)

func _draw_minimap() -> void:
	var sz := _minimap_ctrl.size
	_minimap_ctrl.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.07, 0.08, 0.10, 1.0))
	var world = GameManager.world_node
	var player = GameManager.player_node
	if world == null or player == null:
		return

	if world.mountain.active:
		world.mountain.minimap(_minimap_ctrl)
		return
	if world.caves.active:
		world.caves.Art.minimap(_minimap_ctrl,world.caves)
		return
	var gen: WorldGenerator = world.generator
	var cell_w := sz.x / gen.chunk_count
	var cell_h := sz.y / gen.chunk_count

	for cy in range(gen.chunk_count):
		for cx in range(gen.chunk_count):
			var ckey := "%d,%d" % [cx, cy]
			var rect := Rect2(Vector2(cx * cell_w, cy * cell_h), Vector2(cell_w + 0.5, cell_h + 0.5))
			if not world.explored_chunks.has(ckey):
				_minimap_ctrl.draw_rect(rect, Color(0.12, 0.12, 0.14))
				continue
			if gen.minimap != null:
				var span := Vector2.ONE * (WorldGenerator.CHUNK_SIZE / 2)
				var src := Rect2(Vector2(cx,cy)*span,span)
				_minimap_ctrl.draw_texture_rect_region(gen.minimap,rect,src)
				continue
			var bid: String = world.get_biome_at(cx * WorldGenerator.CHUNK_SIZE + 8, cy * WorldGenerator.CHUNK_SIZE + 8)
			var col := Color("#235a94")
			if bid != "ocean":
				col = Color(String(ItemDB.get_biome(bid).get("map_color", "#5ca846")))
			_minimap_ctrl.draw_rect(rect, col)

	var total_tiles := Vector2.ONE * gen.size
	for m in GameManager.map_markers:
		var m_uv := Vector2(float(m["tx"]), float(m["ty"])) / total_tiles
		_minimap_ctrl.draw_circle(m_uv * sz, 2.5, Color(String(m.get("color", "#ffb74d"))))

	var total_px := total_tiles * WorldGenerator.TILE_SIZE
	var home_uv: Vector2 = player.respawn_position / total_px
	var shop_tile := gen.shop_anchor + Vector2i.ONE
	var shop_uv := Vector2(shop_tile) / total_tiles
	var eff_player_pos: Vector2 = world.outdoor_return_pos if world.in_interior else player.global_position
	var p_uv: Vector2 = eff_player_pos / total_px

	_minimap_ctrl.draw_circle(shop_uv * sz, 3.0, Color("#ffd54f"))
	_minimap_ctrl.draw_circle(home_uv * sz, 3.2, Color("#4dd0e1"))
	_minimap_ctrl.draw_circle(p_uv * sz, 3.2, Color("#ffffff"))
	_minimap_ctrl.draw_circle(p_uv * sz, 2.0, Color("#ff5252"))

	if player.global_position.distance_to(player.respawn_position) > 22.0 * WorldGenerator.TILE_SIZE:
		var dir_home: Vector2 = (home_uv * sz - p_uv * sz).normalized()
		_minimap_ctrl.draw_line(p_uv * sz, p_uv * sz + dir_home * 12.0, Color("#80deea"), 1.6)

	_minimap_ctrl.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.55, 0.42, 0.26), false, 1.5)
