class_name HUDOverlay
extends Control
## 常驻 HUD v0.3：左上生命/饱食/金币/装备属性与料理 Buff，右上季节/天数/天气/标点小地图，鼠标悬停详情浮窗，底部 8 格快捷栏

const Trim:=preload("res://assets/chart_trim.gd")
const Meter:=preload("res://scenes/ui/vital_meter.gd")
var _hp_bar: Meter
var _hp_label: Label
var _hunger_tag: Label
var _hunger_bar: Meter
var _hunger_label: Label
var _gold_label: Label
var _equip_summary_label: Label
var _buff_label: Label
var _biome_label: Label
var _journal_link := Button.new()
var _region_help: Label
var _default_help := ""

var _status_vignette: Control
var _alert_banner: Label
var _alert_pulse: float = 0.0

var _season_label: Label
var _time_label: Label
var _weather_label: Label
var _tide_ctrl: Control
var fish_card:=preload("res://scenes/ui/fish_card.gd").new()
var _pocket:=preload("res://scenes/ui/pocket_chart.gd").new()
var _minimap_base: Control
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
	add_child(fish_card)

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
	EventBus.chunk_explored.connect(func(_c: Vector2i): _refresh_minimap())
	EventBus.world_ready.connect(_refresh_minimap)
	EventBus.interior_changed.connect(func(_enter: bool): _refresh_minimap())
	EventBus.minimap_terrain_changed.connect(_refresh_minimap)
	EventBus.map_markers_changed.connect(func(): _minimap_ctrl.queue_redraw())
	EventBus.game_saved.connect(_on_game_saved)
	EventBus.world_ready.connect(refresh_journal)

func refresh_journal() -> void:
	if GameManager.world_node != null and GameManager.world_node.generator != null:
		_journal_link.text = "[N] " + GameManager.world_node.voyage.objective()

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
		var world=GameManager.world_node
		if world!=null and world.generator!=null and world.player!=null:
			var surface:bool=not world.in_interior and not world.on_expedition
			_minimap_base.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if surface else Control.CURSOR_ARROW
			_minimap_base.tooltip_text=("单击查看全岛 · M 打开航海图" if _pocket.local_view else "单击切回附近 · M 打开航海图") if surface else ""
			if surface and _pocket.area!=_pocket.bounds(world):
				_minimap_base.queue_redraw()
		_minimap_ctrl.queue_redraw()
		if _tide_ctrl != null:
			var show_tide: bool = GameManager.world_node != null and GameManager.world_node.generator != null and GameManager.world_node.generator.island != null and not GameManager.world_node.on_expedition
			_tide_ctrl.visible = show_tide
			if show_tide:
				_tide_ctrl.queue_redraw()
		_refresh_equip_summary()
		if GameManager.world_node != null and GameManager.player_node != null:
			refresh_journal()
			var guide := _default_help
			if GameManager.world_node.mountain.active:
				_biome_label.text=GameManager.world_node.mountain.title()
				guide = "金点听风灯  ·  紫点云岚草\n[E] 点灯或采集  [Tab] 制茶"
				if GameManager.world_node.mountain.level>=2:
					_biome_label.text+="    [X] 快速下山"
				if GameManager.world_node.mountain.level==3:
					guide = "青点雪莲  ·  金点听风灯与巨巢\n[E] 采集或远眺  [X] 下山"
			elif GameManager.world_node.caves.active:
				_biome_label.text=GameManager.world_node.caves.title()
				var cave = GameManager.world_node.caves
				guide = "青晶探矿 · 彩色标记是机关\n青梯上行 · 金标" + cave.passage_name()
				if cave.next_bell() >= 0:
					guide = "石钟依次敲响 · 蓝、绿、金\n下一座「%s」" % cave.Layout.BELLS[cave.next_bell()]
				if GameManager.world_node.caves.depth==10:
					guide = "青晶探矿 · 红点是魔物\n清场后去中央祭坛领宝藏"
				var seconds := ceili(GameManager.world_node.caves.effects.echo_left)
				if seconds>0:
					_biome_label.text+="  ·  探矿 %d秒"%seconds
					guide = "矿脉  ·  绿铜  橙铁  黄金  蓝钻\n[左键] 用镐开采  [E] 采菇"
			elif GameManager.world_node.in_interior:
				_biome_label.text = "温馨农舍 · 室内恒温"
				guide = "[Tab] 家园装扮  [E] 互动\n金色设备可收取 · 南侧出门"
			else:
				var pt: Vector2i = GameManager.world_node.world_to_tile(GameManager.player_node.global_position)
				var bid: String = GameManager.world_node.get_biome_at(pt.x, pt.y)
				var bname := String(ItemDB.get_biome(bid).get("name", "海洋边界"))
				if GameManager.world_node.get_tile_type(pt.x, pt.y) in ["sand","pier"]:
					bname = "海滩 · " + WorldGenerator.Shore.tide_text()
					var tip := "低潮摸花蛤  ·  按住 C 靠近招潮蟹" if WorldGenerator.Shore.low_tide() else "涨潮对准鱼影抛竿  ·  一竿两条"
					guide = "[E] 赶海  [Tab] 制作  [M] 地图\n"+tip
				if GameManager.world_node.harbor.docked():
					guide = "老潮在南岸栈桥 · 08:30 离港\n[E] 聊天与交付本周委托"
				_biome_label.text = "区域：%s (%d, %d)" % [bname, pt.x, pt.y]
			_region_help.text = guide

func _badge(id:String,parent:Container) -> void:
	var icon:=TextureRect.new()
	icon.texture=Trim.icon_for(id)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size=Vector2(22,22)
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)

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
	tl_panel.add_theme_stylebox_override("panel", Trim.panel_style())
	tl_panel.position = Vector2(14, 14)
	tl_panel.custom_minimum_size = Vector2(276, 142)
	add_child(tl_panel)

	var tl_vbox := VBoxContainer.new()
	tl_vbox.add_theme_constant_override("separation", 5)
	tl_panel.add_child(tl_vbox)

	var hp_row := HBoxContainer.new()
	tl_vbox.add_child(hp_row)
	_badge("heart",hp_row)
	var hp_tag := Label.new()
	hp_tag.text = "生命"
	hp_tag.custom_minimum_size.x = 38
	hp_tag.add_theme_font_size_override("font_size", 13)
	hp_row.add_child(hp_tag)

	_hp_bar = Meter.new()
	_hp_bar.max_value = 100
	_hp_bar.value = 100
	_hp_bar.show_percentage = false
	_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_bar.custom_minimum_size.y = 17
	hp_row.add_child(_hp_bar)

	_hp_label = Label.new()
	_hp_label.text = "100/100"
	_hp_label.custom_minimum_size.x = 58
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hp_label.add_theme_font_size_override("font_size", 12)
	hp_row.add_child(_hp_label)

	var hg_row := HBoxContainer.new()
	tl_vbox.add_child(hg_row)
	_badge("wheat",hg_row)
	_hunger_tag = Label.new()
	_hunger_tag.text = "饱食"
	_hunger_tag.custom_minimum_size.x = 38
	_hunger_tag.add_theme_font_size_override("font_size", 13)
	hg_row.add_child(_hunger_tag)

	_hunger_bar = Meter.new()
	_hunger_bar.max_value = 150
	_hunger_bar.value = 150
	_hunger_bar.show_percentage = false
	_hunger_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hunger_bar.custom_minimum_size.y = 17
	_hunger_bar.tint=Color("#fb9821")
	hg_row.add_child(_hunger_bar)

	_hunger_label = Label.new()
	_hunger_label.text = "150/150"
	_hunger_label.custom_minimum_size.x = 58
	_hunger_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hunger_label.add_theme_font_size_override("font_size", 12)
	hg_row.add_child(_hunger_label)

	var info_row := HBoxContainer.new()
	tl_vbox.add_child(info_row)
	_badge("coin",info_row)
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
	_journal_link.text = "[N] 漂流日志"
	_journal_link.tooltip_text = "漂流日志 · 雾海回信、航海图与岛上手记"
	_journal_link.focus_mode = Control.FOCUS_NONE
	_journal_link.add_theme_font_size_override("font_size",12)
	Trim.button(_journal_link,true)
	_journal_link.pressed.connect(func(): EventBus.open_journal_requested.emit(false))
	tl_vbox.add_child(_journal_link)

	# 2. 右上角季节、时间、天气与小地图面板
	var tr_panel := PanelContainer.new()
	tr_panel.add_theme_stylebox_override("panel", Trim.panel_style())
	tr_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_panel.offset_left = -212
	tr_panel.offset_top = 14
	tr_panel.offset_right = -14
	tr_panel.offset_bottom = 312 if GameManager.is_web() else 280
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

	_tide_ctrl = Control.new()
	_tide_ctrl.custom_minimum_size = Vector2(174, 18)
	_tide_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tide_ctrl.draw.connect(_draw_tide_indicator)
	tr_vbox.add_child(_tide_ctrl)

	var map_center := CenterContainer.new()
	tr_vbox.add_child(map_center)
	_minimap_base = Control.new()
	_minimap_base.custom_minimum_size = Vector2(124, 124)
	_minimap_base.draw.connect(_draw_minimap_terrain)
	_minimap_base.clip_contents=true
	_minimap_base.gui_input.connect(_minimap_input)
	map_center.add_child(_minimap_base)
	_minimap_ctrl = Control.new()
	_minimap_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap_ctrl.draw.connect(_draw_minimap)
	_minimap_base.add_child(_minimap_ctrl)
	_minimap_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_region_help = Label.new()
	_default_help = ("[Tab/B]" if GameManager.is_web() else "[Tab]")+"包 [M]图 [G]作物 [L]山海 [K]食谱\n[V]牧场 [H]药 [J]粮 [Q]丢 [右键栏]整理"
	_region_help.text = _default_help
	_region_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_region_help.add_theme_font_size_override("font_size", 10)
	_region_help.add_theme_color_override("font_color", Color(0.8, 0.76, 0.68))
	tr_vbox.add_child(_region_help)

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
	bottom_vbox.grow_vertical=Control.GROW_DIRECTION_BEGIN
	bottom_vbox.offset_top = -155
	bottom_vbox.offset_bottom = -12
	bottom_vbox.alignment = BoxContainer.ALIGNMENT_END
	bottom_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	hb_panel.add_theme_stylebox_override("panel", Trim.panel_style())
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
	if _hunger_bar != null:
		if h <= 20.0:
			_hunger_bar.tint = Color("#e53935").lerp(Color("#ff8a65"), fast_pulse * 0.45)
			_hunger_tag.text = "饥饿"
			_hunger_tag.add_theme_color_override("font_color", Color("#ff8a80"))
			_hunger_label.add_theme_color_override("font_color", Color("#ff8a80"))
		elif h <= 45.0:
			_hunger_bar.tint = Color("#ff7043").lerp(Color("#ffb74d"), pulse)
			_hunger_tag.text = "偏饿"
			_hunger_tag.add_theme_color_override("font_color", Color("#ffcc80"))
			_hunger_label.add_theme_color_override("font_color", Color("#ffe082"))
		else:
			_hunger_bar.tint = Color("#fb8c00")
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
	_refresh_minimap()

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
	_gold_label.text = "%d 金    ·    箭 %d" % [gold, GameManager.count_item("arrow")]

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
	if _tide_ctrl != null and _tide_ctrl.visible:
		_tide_ctrl.queue_redraw()

func _draw_tide_indicator() -> void:
	var sz := _tide_ctrl.size
	if sz.x < 10.0:
		return
	var st := WorldGenerator.Shore.tide_status()
	var is_low := bool(st["low"])
	var prog := float(st["progress"])
	var bg := Color(0.08, 0.14, 0.20, 0.86)
	var fill_c := Color(0.24, 0.78, 0.72, 0.55) if is_low else Color(0.20, 0.56, 0.88, 0.58)
	var border_c := Color("#80cbc4") if is_low else Color("#64b5f6")
	_tide_ctrl.draw_rect(Rect2(Vector2.ZERO, sz), bg, true)
	var fill_w := clampf((sz.x - 2.0) * prog, 2.0, sz.x - 2.0)
	_tide_ctrl.draw_rect(Rect2(Vector2(1.0, 1.0), Vector2(fill_w, sz.y - 2.0)), fill_c, true)
	# 小潮头高亮线
	_tide_ctrl.draw_line(Vector2(1.0 + fill_w, 2.0), Vector2(1.0 + fill_w, sz.y - 2.0), Color(1.0, 1.0, 1.0, 0.75), 1.4)
	_tide_ctrl.draw_rect(Rect2(Vector2.ZERO, sz), Color(border_c, 0.75), false, 1.1)
	var font := ThemeDB.fallback_font
	var txt := "≈ " + String(st["label"])
	var text_col := Color("#e0f7fa") if is_low else Color("#e3f2fd")
	_tide_ctrl.draw_string(font, Vector2(0.0, 13.0), txt, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 10, text_col)

func _refresh_hotbar() -> void:
	for i in range(_hotbar_panels.size()):
		var sdata = GameManager.inventory[i] if i < GameManager.inventory.size() else null
		UIHelper.populate_slot_visual(_hotbar_panels[i], sdata, str(i + 1), i == GameManager.selected_slot)

	_gold_label.text = "%d 金    ·    箭 %d" % [GameManager.gold, GameManager.count_item("arrow")]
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
		var oldest:=_toast_box.get_child(0)
		_toast_box.remove_child(oldest)
		oldest.queue_free()
	var lbl := Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_toast_box.add_child(lbl)
	var tw := lbl.create_tween()
	tw.tween_interval(2.8)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.6)
	tw.tween_callback(lbl.queue_free)

func _minimap_input(ev:InputEvent) -> void:
	var world=GameManager.world_node
	if world==null or world.in_interior or world.on_expedition or GameManager.ui_modal_open:
		return
	if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT and ev.pressed:
		_pocket.local_view=not _pocket.local_view
		_refresh_minimap()
		_minimap_base.accept_event()

func _refresh_minimap() -> void:
	_minimap_base.queue_redraw()
	_minimap_ctrl.queue_redraw()

# 地形保留在父控件，定时器只更新玩家、动物、任务和捕捞设备等动态图标。
func _draw_minimap_terrain() -> void:
	var sz := _minimap_base.size
	_minimap_base.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.07, 0.08, 0.10, 1.0))
	var world = GameManager.world_node
	var player = GameManager.player_node
	if world == null or player == null:
		return

	if world.mountain.active:
		world.mountain.minimap_terrain(_minimap_base)
		return
	if world.caves.active:
		world.caves.Art.minimap_terrain(_minimap_base,world.caves)
		return
	if world.in_interior or world.generator==null:
		return
	_pocket.terrain(_minimap_base,world)

func _draw_minimap() -> void:
	var world=GameManager.world_node
	if world==null or world.player==null:
		return
	if world.mountain.active:
		world.mountain.minimap_markers(_minimap_ctrl)
	elif world.caves.active:
		world.caves.Art.minimap_markers(_minimap_ctrl,world.caves)
	elif world.in_interior:
		_pocket.room(_minimap_ctrl,world)
	elif world.generator!=null:
		_pocket.markers(_minimap_ctrl,world)
