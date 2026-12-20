class_name DevPanel
extends Control
## 开发者模式一期悬浮工具面板：时间天气、角色生存、物品套装与农田加工

const TAB_DEFS := [
	["time", "时间与天气"],
	["player", "角色与生存"],
	["items", "物品与套装"],
	["farm", "农田与加工"]
]

const ITEM_CATS := [
	["all", "全部"],
	["tool", "工具"],
	["weapon", "武器"],
	["equipment", "装备"],
	["seed", "种子"],
	["food", "食物"],
	["material", "材料"],
	["structure", "建筑"]
]

var _tab: String = "time"
var _panel_holder: CenterContainer
var _dimmer: ColorRect

# 物品浏览器筛选状态
var _item_cat: String = "all"
var _item_query: String = ""
var _item_qty_mode: int = 1 # 1 | 10 | -1(满组)
var _item_quality: int = 0  # 0..3
var _search_input: LineEdit = null
var _item_list_box: VBoxContainer = null
var _item_count_lbl: Label = null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP

	_dimmer = ColorRect.new()
	_dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dimmer.color = Color(0.02, 0.05, 0.08, 0.42)
	add_child(_dimmer)

	_panel_holder = CenterContainer.new()
	_panel_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_panel_holder)

	DevMode.state_changed.connect(_on_dev_state_changed)
	EventBus.time_updated.connect(_on_clock_updated)
	EventBus.weather_changed.connect(func(_w: String):
		if visible and _tab == "time":
			_rebuild()
	)
	EventBus.season_changed.connect(func(_s: String):
		if visible and _tab == "time":
			_rebuild()
	)
	EventBus.equipment_changed.connect(func():
		if visible and _tab == "player":
			_rebuild()
	)

func is_editing_search() -> bool:
	return visible and _search_input != null and is_instance_valid(_search_input) and _search_input.has_focus()

func open_modal() -> void:
	if not DevMode.enabled or not GameManager.in_game:
		return
	visible = true
	GameManager.ui_modal_open = true
	_rebuild()

func close_modal() -> void:
	if not visible:
		return
	visible = false
	_search_input = null
	_item_list_box = null
	_item_count_lbl = null
	GameManager.ui_modal_open = false

func toggle_modal() -> void:
	if visible:
		close_modal()
	else:
		open_modal()

func _on_dev_state_changed() -> void:
	if not DevMode.enabled and visible:
		close_modal()
		return
	if visible:
		if _tab != "items" or not is_editing_search():
			_rebuild()

var _last_clock_day: int = -1
var _last_clock_phase: String = ""

func _on_clock_updated(day: int, _t: float, phase: String) -> void:
	if not visible or _tab != "time":
		return
	if day != _last_clock_day or phase != _last_clock_phase:
		_last_clock_day = day
		_last_clock_phase = phase
		_rebuild()

func _rebuild() -> void:
	_search_input = null
	_item_list_box = null
	_item_count_lbl = null
	for c in _panel_holder.get_children():
		c.queue_free()

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 540)
	panel.add_theme_stylebox_override("panel", UIHelper.make_panel_style(Color(0.09, 0.13, 0.17, 0.96), Color("#4dd0e1"), 6))
	_panel_holder.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	# 顶栏
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	vbox.add_child(head)

	var title := Label.new()
	title.text = "[DEV] 开发者模式面板"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color("#80deea"))
	head.add_child(title)

	var autosave_chk := CheckBox.new()
	autosave_chk.text = "停用自动存档"
	autosave_chk.button_pressed = DevMode.disable_autosave
	autosave_chk.focus_mode = Control.FOCUS_NONE
	autosave_chk.add_theme_font_size_override("font_size", 12)
	autosave_chk.tooltip_text = "开启后清晨/睡觉跳过自动写入，防止测试污染正式存档；手动保存依然有效"
	autosave_chk.toggled.connect(func(pressed: bool):
		DevMode.disable_autosave = pressed
		DevMode.state_changed.emit()
		SfxManager.play("ui_click")
	)
	head.add_child(autosave_chk)

	var close_btn := Button.new()
	close_btn.text = "关闭 [F1 / `]"
	close_btn.focus_mode = Control.FOCUS_NONE
	UIHelper.style_button(close_btn, Color("#244c5a"), Color("#32697c"))
	close_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		close_modal()
	)
	head.add_child(close_btn)

	# 顶部页签栏
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	vbox.add_child(tab_row)
	for pair in TAB_DEFS:
		var tkey: String = pair[0]
		var tname: String = pair[1]
		var tb := Button.new()
		tb.text = tname
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.focus_mode = Control.FOCUS_NONE
		if _tab == tkey:
			UIHelper.style_button(tb, Color("#206374"), Color("#2c8096"))
		else:
			UIHelper.style_button(tb, Color("#1a2933"), Color("#273e4d"))
		tb.pressed.connect(func():
			SfxManager.play("ui_click")
			_tab = tkey
			_rebuild()
		)
		tab_row.add_child(tb)

	# 内容区
	var body := VBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	vbox.add_child(body)

	match _tab:
		"time":
			_build_time_tab(body)
		"player":
			_build_player_tab(body)
		"items":
			_build_items_tab(body)
		"farm":
			_build_farm_tab(body)

	# 底栏状态与重置
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	vbox.add_child(foot)

	var hint := Label.new()
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color("#90a4ae"))
	hint.text = "热键：F1 / ` 开关面板 · F6 切换时间倍速 · F7 跳至次日清晨（仅开发者模式生效）"
	foot.add_child(hint)

	var reset_btn := Button.new()
	reset_btn.text = "重置全部开关"
	reset_btn.focus_mode = Control.FOCUS_NONE
	reset_btn.add_theme_font_size_override("font_size", 11)
	UIHelper.style_button(reset_btn, Color("#4a2d28"), Color("#693f37"))
	reset_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		DevMode.reset_runtime_cheats()
		EventBus.toast_requested.emit("[DEV] 已重置全部运行时调试开关", Color("#b0bec5"))
	)
	foot.add_child(reset_btn)

func _section(parent: VBoxContainer, label_text: String) -> VBoxContainer:
	var card := PanelContainer.new()
	var st := UIHelper.make_panel_style(Color(0.12, 0.17, 0.22, 0.92), Color(0.28, 0.45, 0.54, 0.85), 5)
	st.set_content_margin_all(8)
	card.add_theme_stylebox_override("panel", st)
	parent.add_child(card)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	card.add_child(cv)

	var hdr := Label.new()
	hdr.text = label_text
	hdr.add_theme_font_size_override("font_size", 13)
	hdr.add_theme_color_override("font_color", Color("#ffe082"))
	cv.add_child(hdr)
	return cv

func _action_btn(text: String, cb: Callable, active: bool = false, tint: Color = Color("#233a47")) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 12)
	if active:
		UIHelper.style_button(b, Color("#2a6f56"), Color("#389171"))
	else:
		UIHelper.style_button(b, tint, tint.lightened(0.18))
	b.pressed.connect(func():
		SfxManager.play("ui_click")
		cb.call()
	)
	return b

# --- 页签 1：时间与天气 ---

func _build_time_tab(parent: VBoxContainer) -> void:
	_last_clock_day = TimeManager.day
	_last_clock_phase = TimeManager.get_phase()

	var status := Label.new()
	status.text = "当前：第 %d 年 · %s 第 %d/%d 天（总第 %d 天） · %s（%s） · 天气：%s · 倍速：%s" % [
		TimeManager.get_year(),
		TimeManager.get_season_cn(),
		TimeManager.get_season_day(),
		TimeManager.DAYS_PER_SEASON,
		TimeManager.day,
		TimeManager.get_clock_string(),
		TimeManager.get_phase_cn(),
		TimeManager.get_weather_cn(),
		"冻结" if DevMode.freeze_time else ("%.0fx" % TimeManager.speed_multiplier)
	]
	status.add_theme_font_size_override("font_size", 13)
	status.add_theme_color_override("font_color", Color("#b2ebf2"))
	parent.add_child(status)

	var speed_sec := _section(parent, "时间流速与冻结")
	var spd_row := HBoxContainer.new()
	spd_row.add_theme_constant_override("separation", 6)
	speed_sec.add_child(spd_row)
	spd_row.add_child(_action_btn("冻结 (0x)", func(): DevMode.set_time_speed(0.0), DevMode.freeze_time))
	for mult in DevMode.TIME_SPEED_PRESETS:
		var m: float = mult
		var is_cur := (not DevMode.freeze_time) and absf(TimeManager.speed_multiplier - m) < 0.1
		spd_row.add_child(_action_btn("%.0fx" % m, func(): DevMode.set_time_speed(m), is_cur))

	var phase_sec := _section(parent, "时段直达与跳天")
	var phase_row := HBoxContainer.new()
	phase_row.add_theme_constant_override("separation", 6)
	phase_sec.add_child(phase_row)
	for entry in [["清晨 07:10", 0.05], ["正午 13:40", 0.32], ["黄昏 20:50", 0.62], ["午夜 01:40", 0.82]]:
		var lbl: String = entry[0]
		var val: float = entry[1]
		phase_row.add_child(_action_btn(lbl, func(): DevMode.set_time_of_day(val, lbl)))

	var day_row := HBoxContainer.new()
	day_row.add_theme_constant_override("separation", 6)
	phase_sec.add_child(day_row)
	day_row.add_child(_action_btn("跳至次日清晨 (+1 天) [F7]", func(): DevMode.skip_days(1), false, Color("#2c5145")))
	day_row.add_child(_action_btn("快进一周 (+7 天)", func(): DevMode.skip_days(7), false, Color("#2c5145")))

	var season_sec := _section(parent, "季节跳转（切至该季第 1 天）")
	var season_row := HBoxContainer.new()
	season_row.add_theme_constant_override("separation", 6)
	season_sec.add_child(season_row)
	for s_key in TimeManager.SEASONS:
		var s: String = s_key
		var cur := (TimeManager.get_season() == s)
		season_row.add_child(_action_btn(String(ItemDB.SEASON_NAMES.get(s, s)), func(): DevMode.jump_to_season(s), cur))

	var weather_sec := _section(parent, "天气切换（雨雪同时自动湿润农田）")
	var w_row := HBoxContainer.new()
	w_row.add_theme_constant_override("separation", 6)
	weather_sec.add_child(w_row)
	for wp in [["sunny", "晴天"], ["rainy", "雨天"], ["snowy", "大雪"]]:
		var wk: String = wp[0]
		var wn: String = wp[1]
		w_row.add_child(_action_btn(wn, func(): DevMode.set_weather(wk), TimeManager.weather == wk))

# --- 页签 2：角色与生存 ---

func _build_player_tab(parent: VBoxContainer) -> void:
	var toggle_sec := _section(parent, "生存与规则开关")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	toggle_sec.add_child(grid)

	var toggles := [
		["god_mode", "无敌模式（免伤/严寒/黑暗）", DevMode.god_mode],
		["lock_hunger", "锁定满饱食（不耗体力）", DevMode.lock_hunger],
		["infinite_durability", "无限耐久 / 无限水量 / 火把不灭", DevMode.infinite_durability],
		["free_craft", "免材料自由制作（无视工作台）", DevMode.free_craft]
	]
	for item in toggles:
		var key: String = item[0]
		var label: String = item[1]
		var active: bool = item[2]
		grid.add_child(_action_btn(("✓ " if active else "○ ") + label, func(): DevMode.toggle_flag(key), active))

	var speed_sec := _section(parent, "角色移速倍率")
	var spd_row := HBoxContainer.new()
	spd_row.add_theme_constant_override("separation", 6)
	speed_sec.add_child(spd_row)
	for mult in DevMode.SPEED_PRESETS:
		var m: float = mult
		spd_row.add_child(_action_btn("%.1fx" % m, func(): DevMode.set_speed_scale(m), absf(DevMode.speed_scale - m) < 0.05))

	var quick_sec := _section(parent, "状态、金币与扩展")
	var q1 := HBoxContainer.new()
	q1.add_theme_constant_override("separation", 6)
	quick_sec.add_child(q1)
	q1.add_child(_action_btn("恢复满血/满饱食/解异常", func(): DevMode.refill_vitals(), false, Color("#2c5145")))
	q1.add_child(_action_btn("解锁全部背包 (48格)", func(): DevMode.unlock_all_backpack_upgrades(), false, Color("#2c5145")))
	q1.add_child(_action_btn("重置今日货摊限购", func(): DevMode.reset_daily_shop_limits(), false, Color("#2c5145")))

	var q2 := HBoxContainer.new()
	q2.add_theme_constant_override("separation", 6)
	quick_sec.add_child(q2)
	q2.add_child(_action_btn("金币 +1,000", func(): DevMode.add_gold(1000), false, Color("#5c4a21")))
	q2.add_child(_action_btn("金币 +10,000", func(): DevMode.add_gold(10000), false, Color("#5c4a21")))
	q2.add_child(_action_btn("金币归零", func(): DevMode.set_gold(0), false, Color("#4a2d28")))

	var buff_sec := _section(parent, "料理增益快捷施加 (300秒)")
	var b_row := HBoxContainer.new()
	b_row.add_theme_constant_override("separation", 6)
	buff_sec.add_child(b_row)
	for bp in [["speed", "疾步"], ["hunger_save", "耐饿"], ["feast", "盛宴"], ["warm", "暖身"], ["cool", "消暑"]]:
		var bk: String = bp[0]
		var bn: String = bp[1]
		b_row.add_child(_action_btn(bn, func(): DevMode.apply_buff(bk, 300.0), GameManager.active_buffs.has(bk)))
	b_row.add_child(_action_btn("清空增益", func(): DevMode.clear_buffs(), false, Color("#4a2d28")))

# --- 页签 3：物品与套装 ---

func _build_items_tab(parent: VBoxContainer) -> void:
	var kit_sec := _section(parent, "一键预设测试套装与清理")
	var kit_grid := GridContainer.new()
	kit_grid.columns = 3
	kit_grid.add_theme_constant_override("h_separation", 6)
	kit_grid.add_theme_constant_override("v_separation", 5)
	kit_sec.add_child(kit_grid)
	for kit in DevMode.KITS:
		var kid: String = String(kit["id"])
		var btn := _action_btn(String(kit["name"]), func(): DevMode.give_kit(kid), false, Color("#2e4f3f"))
		btn.tooltip_text = String(kit["desc"])
		kit_grid.add_child(btn)
	var clean_row := HBoxContainer.new()
	clean_row.add_theme_constant_override("separation", 6)
	kit_grid.add_child(clean_row)
	clean_row.add_child(_action_btn("清背包", func(): DevMode.clear_inventory(), false, Color("#562d28")))
	clean_row.add_child(_action_btn("清掉落物", func(): DevMode.clear_dropped_items(), false, Color("#4a3a2a")))

	# 筛选栏
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	parent.add_child(bar)

	_search_input = LineEdit.new()
	_search_input.placeholder_text = "搜索物品名称或 ID（如：钻石 / wheat / sprinkler）"
	_search_input.text = _item_query
	_search_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_input.text_changed.connect(func(txt: String):
		_item_query = txt
		_refresh_item_list()
	)
	bar.add_child(_search_input)

	for qpair in [[1, "×1"], [10, "×10"], [-1, "满组"]]:
		var qv: int = qpair[0]
		var ql: String = qpair[1]
		var qb := _action_btn(ql, func():
			_item_qty_mode = qv
			_rebuild()
		, _item_qty_mode == qv)
		qb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		qb.custom_minimum_size.x = 46
		bar.add_child(qb)

	for star in range(4):
		var st_v: int = star
		var st_lbl := "无星" if st_v == 0 else SoilRules.quality_name(st_v)
		var sb := _action_btn(st_lbl, func():
			_item_quality = st_v
			_rebuild()
		, _item_quality == st_v, Color("#4c3c1e"))
		sb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		sb.custom_minimum_size.x = 44
		bar.add_child(sb)

	# 分类栏
	var cat_row := HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 4)
	parent.add_child(cat_row)
	for cpair in ITEM_CATS:
		var ck: String = cpair[0]
		var cn: String = cpair[1]
		var cb := _action_btn(cn, func():
			_item_cat = ck
			_rebuild()
		, _item_cat == ck)
		cb.add_theme_font_size_override("font_size", 11)
		cat_row.add_child(cb)

	_item_count_lbl = Label.new()
	_item_count_lbl.add_theme_font_size_override("font_size", 11)
	_item_count_lbl.add_theme_color_override("font_color", Color("#90a4ae"))
	parent.add_child(_item_count_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)

	_item_list_box = VBoxContainer.new()
	_item_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_item_list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_item_list_box)

	_refresh_item_list()

func _refresh_item_list() -> void:
	if _item_list_box == null:
		return
	for c in _item_list_box.get_children():
		c.queue_free()

	var q := _item_query.strip_edges().to_lower()
	var matched: Array[Dictionary] = []
	for iid in ItemDB.items.keys():
		var def: Dictionary = ItemDB.items[iid]
		var cat := String(def.get("category", ""))
		if _item_cat != "all" and cat != _item_cat:
			continue
		var iname := String(def.get("name", iid))
		if not q.is_empty():
			if not iname.to_lower().contains(q) and not String(iid).to_lower().contains(q):
				continue
		matched.append({"id": String(iid), "name": iname, "cat": cat, "def": def})

	matched.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a["id"]) < String(b["id"])
	)

	var total := matched.size()
	var shown := mini(total, 60)
	if _item_count_lbl != null:
		_item_count_lbl.text = "共匹配 %d 件物品%s（点击右侧发放，星级仅对农作物/牧场产出生效）" % [
			total,
			"（仅显示前 60 条，可输入关键词缩小范围）" if total > 60 else ""
		]

	for i in range(shown):
		var entry := matched[i]
		var iid: String = entry["id"]
		var def: Dictionary = entry["def"]
		var max_s := ItemDB.get_max_stack(iid)
		var qty := max_s if _item_qty_mode < 0 else mini(_item_qty_mode, maxi(1, max_s * 3))
		if max_s <= 1:
			qty = 1

		var row_panel := PanelContainer.new()
		var rst := UIHelper.make_panel_style(Color(0.13, 0.19, 0.24, 0.85), Color(0.24, 0.36, 0.44, 0.8), 4)
		rst.set_content_margin_all(4)
		row_panel.add_theme_stylebox_override("panel", rst)
		_item_list_box.add_child(row_panel)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row_panel.add_child(row)

		var icon := TextureRect.new()
		icon.texture = ArtDB.get_item_icon(iid)
		icon.custom_minimum_size = Vector2(24, 24)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "%s   [%s]" % [entry["name"], iid]
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color("#eceff1"))
		row.add_child(lbl)

		var give_btn := Button.new()
		give_btn.text = "发放 ×%d" % qty
		give_btn.focus_mode = Control.FOCUS_NONE
		give_btn.custom_minimum_size.x = 84
		give_btn.add_theme_font_size_override("font_size", 11)
		UIHelper.style_button(give_btn, Color("#29634c"), Color("#368265"))
		var target_id := iid
		var target_qty := qty
		var target_q := _item_quality
		give_btn.pressed.connect(func():
			DevMode.give_item(target_id, target_qty, target_q)
		)
		row.add_child(give_btn)

# --- 页签 4：农田与加工 ---

func _build_farm_tab(parent: VBoxContainer) -> void:
	var crop_sec := _section(parent, "农田与作物快捷操作（作用于全部已加载/已修改区块）")
	var c_row1 := HBoxContainer.new()
	c_row1.add_theme_constant_override("separation", 8)
	crop_sec.add_child(c_row1)
	c_row1.add_child(_action_btn("一键浇湿全部农田", func(): DevMode.water_all_crops(), false, Color("#1f536e")))
	c_row1.add_child(_action_btn("作物推进 +1 天生长", func(): DevMode.grow_all_crops(false), false, Color("#2d5e43")))
	c_row1.add_child(_action_btn("一键催熟全部作物", func(): DevMode.grow_all_crops(true), false, Color("#3a6e38")))

	var c_row2 := HBoxContainer.new()
	c_row2.add_theme_constant_override("separation", 8)
	crop_sec.add_child(c_row2)
	c_row2.add_child(_action_btn("全田地力设为 100（肥沃）", func(): DevMode.set_all_fertility(100), false, Color("#495e2d")))
	c_row2.add_child(_action_btn("全田地力设为 50（普通）", func(): DevMode.set_all_fertility(50), false, Color("#454b38")))
	c_row2.add_child(_action_btn("全田地力设为 15（贫瘠测试）", func(): DevMode.set_all_fertility(15), false, Color("#563b2d")))

	var proc_sec := _section(parent, "加工站、熔炉与燃料（含室外与农舍室内）")
	var p_row := HBoxContainer.new()
	p_row.add_theme_constant_override("separation", 8)
	proc_sec.add_child(p_row)
	p_row.add_child(_action_btn("一键完成全部加工队列（立即可领）", func(): DevMode.finish_all_processing_jobs(), false, Color("#634b22")))
	p_row.add_child(_action_btn("一键填满全部篝火/熔炉燃料", func(): DevMode.refill_all_fuels(), false, Color("#6e3d21")))

	var tip := Label.new()
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_font_size_override("font_size", 12)
	tip.add_theme_color_override("font_color", Color("#b0bec5"))
	tip.text = "提示：一键催熟会按当前耕地地力自动结算星级品质；一键完成加工队列覆盖石磨、堆肥箱、腌菜缸、揉面案板、油炸锅、砖砌烤炉与烹饪锅。"
	parent.add_child(tip)
