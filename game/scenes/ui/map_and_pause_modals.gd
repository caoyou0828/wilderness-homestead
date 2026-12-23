class_name MapAndPauseModals
extends Control
## 世界探索大地图（M 键：支持左键插旗/切换标点类型、右键删除标点）与 暂停存读档菜单（Esc 键）

signal request_return_to_title()
signal request_load_slot(slot: int)
signal request_replay_intro()

var mode: String = "none" # "none" | "map" | "pause"
var _pause_tab: String = "save" # "save" | "settings" | "controls"
var _panel_holder: CenterContainer
var dialog := preload("res://scenes/ui/slot_dialog.gd").new()
var _just_saved_slot: int = -1
var _atlas
var _atlas_world:=0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	var dimmer := ColorRect.new()
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0, 0, 0, 0.58)
	add_child(dimmer)

	_panel_holder = CenterContainer.new()
	_panel_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_panel_holder)
	add_child(dialog)

	EventBus.save_slots_changed.connect(func(_slot: int, message: String, ok: bool):
		if visible and mode == "pause":
			_rebuild()
			if not ok and not message.is_empty():
				dialog.alert(message)
	)

func open_map() -> void:
	mode = "map"
	visible = true
	GameManager.ui_modal_open = true
	_rebuild()

func open_pause() -> void:
	mode = "pause"
	_pause_tab = "save"
	_just_saved_slot = -1
	visible = true
	GameManager.ui_modal_open = true
	TimeManager.paused = true
	_rebuild()

func close_modal() -> void:
	if not visible:
		return
	dialog.dismiss()
	visible = false
	if mode == "pause" and GameManager.in_game:
		TimeManager.paused = false
	mode = "none"
	GameManager.ui_modal_open = false

func _rebuild() -> void:
	for c in _panel_holder.get_children():
		c.queue_free()
	if mode == "map":
		_build_map_panel()
	elif mode == "pause":
		_build_pause_panel()

const Chart:=preload("res://scenes/ui/island_chart.gd")
const Nautical:=preload("res://assets/nautical_art.gd")
const Trim:=preload("res://assets/chart_trim.gd")

func _legend_text(parent:Container,txt:String,pt:=14,ink:=Color("#5b3633")) -> Label:
	var l:=Label.new()
	l.text=txt
	l.add_theme_font_size_override("font_size",pt)
	l.add_theme_color_override("font_color",ink)
	parent.add_child(l)
	return l

func _build_map_panel() -> void:
	var panel:=PanelContainer.new()
	panel.custom_minimum_size=Vector2(806,560)
	panel.add_theme_stylebox_override("panel",Trim.panel_style("paper",24))
	_panel_holder.add_child(panel)
	panel.draw.connect(func():
		var tex:=Nautical.shaft()
		for y in [-10,panel.size.y-19]:
			panel.draw_texture_rect(tex,Rect2(-9,y,panel.size.x+18,30),false)
	)
	var vbox:=VBoxContainer.new()
	vbox.add_theme_constant_override("separation",10)
	panel.add_child(vbox)
	var top:=HBoxContainer.new()
	top.add_theme_constant_override("separation",16)
	vbox.add_child(top)
	var world:MainWorld=GameManager.world_node
	var gen:=world.generator
	_legend_text(top,"翠汐初岛  ·  航海图" if gen.island!=null else "故乡河谷  ·  探索图",23)
	var seed_info:=_legend_text(top,"种子 %d"%GameManager.world_seed,13,Nautical.INK_BLUE)
	seed_info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var close_btn:=Button.new()
	close_btn.text="  收起  [M / Esc]  "
	Trim.button(close_btn)
	close_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		close_modal()
	)
	top.add_child(close_btn)
	var hbox:=HBoxContainer.new()
	hbox.add_theme_constant_override("separation",21)
	vbox.add_child(hbox)
	var map_canvas:=Chart.new()
	hbox.add_child(map_canvas)
	var legend:=VBoxContainer.new()
	legend.add_theme_constant_override("separation",5)
	legend.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	hbox.add_child(legend)
	var count:=world.explored_chunks.size()
	var total:=gen.chunk_count*gen.chunk_count
	if gen.island!=null:
		count=0
		total=gen.island.land_chunks.size()
		for cell in gen.island.land_chunks:
			if world.explored_chunks.has("%d,%d"%[cell.x,cell.y]):
				count+=1
	_legend_text(legend,"%s  %d 日  ·  已探索 %.0f%%"%[TimeManager.get_season_cn(),TimeManager.get_season_day(),100.0*count/maxi(1,total)],18)
	_legend_text(legend,"已踏足 %d / %d 个区块"%[count,total],14,Nautical.INK_BLUE)
	var entries:=[
		["land",Nautical.PALETTE.home_meadow,"家园"],["land",Nautical.PALETTE.grassland,"草原"],
		["land",Nautical.PALETTE.deep_forest,"密林"],["land",Nautical.PALETTE.rocky_mine,"矿区"],
		["land",Nautical.SEA,"水域"],["land",Nautical.TINTS.sand,"沙滩"],
		["peak",Color.WHITE,"云巅山门"],["cave",Color("#46d4bf"),"矿洞"],
		["pin",Color.WHITE,"当前位置"],["camp",Color.WHITE,"复活点"],
		["shop",Color.WHITE,"月影商店"],["home",Color.WHITE,"农舍"],
		["barn",Color.WHITE,"畜舍"],["flag",Color("#ba4a55"),"标记"]
	]
	var table:=GridContainer.new()
	table.columns=2
	table.add_theme_constant_override("h_separation",26)
	table.add_theme_constant_override("v_separation",4)
	legend.add_child(table)
	for entry in entries:
		var row:=HBoxContainer.new()
		row.custom_minimum_size=Vector2(106,21)
		table.add_child(row)
		var icon:=TextureRect.new()
		icon.texture=Nautical.mark(entry[0],entry[1])
		icon.stretch_mode=TextureRect.STRETCH_KEEP_CENTERED
		row.add_child(icon)
		_legend_text(row,entry[2])
	_legend_text(legend,"南岸虚线是商船航道" if gen.island!=null else "浅褐色为未探索区域",13,Nautical.INK_BLUE)
	var actions:=HBoxContainer.new()
	legend.add_child(actions)
	for action in ["定位自己","查看全图"]:
		var b:=Button.new()
		b.text=action
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		Trim.button(b,action=="定位自己")
		if action=="定位自己":
			b.pressed.connect(map_canvas.center_player)
		else:
			b.pressed.connect(map_canvas.focus_at.bind(1.0,Vector2.ZERO))
		actions.add_child(b)
	var coord:=_legend_text(legend,"滚轮缩放  ·  中键拖动",14,Nautical.INK_BLUE)
	if _atlas==null or _atlas_world!=gen.get_instance_id():
		_atlas_world=gen.get_instance_id()
		_atlas=Nautical.new(gen.size,gen.size)
	map_canvas.bind(world,coord,_atlas.base_map(world))
	_legend_text(legend,"左键插旗或换类别，右键移除。",14)
	var clear:=Button.new()
	Trim.button(clear)
	legend.add_child(clear)
	var refresh:=func():
		clear.text="清空标记    %d / 24"%GameManager.map_markers.size()
		clear.disabled=GameManager.map_markers.is_empty()
	refresh.call()
	EventBus.map_markers_changed.connect(refresh)
	clear.tree_exiting.connect(func():
		if EventBus.map_markers_changed.is_connected(refresh):
			EventBus.map_markers_changed.disconnect(refresh)
	)
	clear.pressed.connect(func():
		dialog.confirm("清空地图标记？","将移除你在地图上插下的全部旗帜。","全部移除",func():
			GameManager.map_markers.clear()
			EventBus.map_markers_changed.emit()
		)
	)

func _build_pause_panel() -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(700, 530) if SaveManager.is_web() else Vector2(640, 520)
	panel.add_theme_stylebox_override("panel", UIHelper.make_panel_style())
	_panel_holder.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	vbox.add_child(head)

	var title := Label.new()
	title.text = "游戏已暂停 — %s 第 %d/%d 天" % [TimeManager.get_season_cn(), TimeManager.get_season_day(), TimeManager.DAYS_PER_SEASON]
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color("#ffe082"))
	head.add_child(title)

	var resume_btn := Button.new()
	resume_btn.text = "继续游戏 [Esc / P]" if SaveManager.is_web() else "继续游戏 [Esc]"
	UIHelper.style_button(resume_btn, Color("#32674e"), Color("#4d8762"))
	resume_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		close_modal()
	)
	head.add_child(resume_btn)

	# 顶部三页签：存档与菜单 / 声音与画面 / 快捷键速查
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	vbox.add_child(tab_row)

	var tab_defs := [
		["save", "存档与菜单"],
		["settings", "声音与画面设置"],
		["controls", "快捷键速查"]
	]
	for pair in tab_defs:
		var tkey: String = pair[0]
		var tname: String = pair[1]
		var tb := Button.new()
		tb.text = tname
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.focus_mode = Control.FOCUS_NONE
		if _pause_tab == tkey:
			UIHelper.style_button(tb, Color("#3a6650"), Color("#4f8769"))
		else:
			UIHelper.style_button(tb, Color("#3a2e25"), Color("#524133"))
		tb.pressed.connect(func():
			SfxManager.play("ui_click")
			_pause_tab = tkey
			_rebuild()
		)
		tab_row.add_child(tb)

	var content := VBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 9)
	vbox.add_child(content)

	if _pause_tab == "save":
		_build_pause_save_tab(content)
	elif _pause_tab == "settings":
		var settings := preload("res://scenes/ui/settings_panel.gd").new()
		settings.rebuild_requested.connect(_rebuild)
		content.add_child(settings)
	else:
		_build_pause_controls_tab(content)

func _build_pause_save_tab(vbox: VBoxContainer) -> void:
	var slot_header := Label.new()
	slot_header.text = "浏览器本地存档槽位（可随时导出 JSON 备份，与桌面版互通）：" if SaveManager.is_web() else "本地存档槽位（睡觉/次日清晨也会自动保存）："
	slot_header.add_theme_font_size_override("font_size", 13)
	slot_header.add_theme_color_override("font_color", Color("#b0bec5"))
	vbox.add_child(slot_header)

	for s in range(1, SaveManager.MAX_SLOTS + 1):
		var sum := SaveManager.get_slot_summary(s)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		vbox.add_child(row)

		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_font_size_override("font_size", 12)
		if bool(sum.get("exists", false)):
			var cur_tag := " (当前)" if s == GameManager.active_save_slot else ""
			if sum.copy > 0:
				cur_tag += " [备份]"
			info.text = "槽位 %d%s：第 %d 天 | %d 金 | %s" % [s, cur_tag, int(sum["day"]), int(sum["gold"]), String(sum["saved_at"])]
		else:
			info.text = "槽位 %d：%s" % [s, "文件损坏或无法读取" if sum.occupied else "空存档槽"]
		row.add_child(info)

		var slot_idx := s
		var saved_here := (_just_saved_slot == slot_idx)
		var save_b := Button.new()
		save_b.text = "✓ 已保存" if saved_here else "保存至此"
		if saved_here:
			UIHelper.style_button(save_b, Color("#2e6b48"), Color("#3e885d"))
		else:
			UIHelper.style_button(save_b)
		save_b.pressed.connect(_request_save.bind(slot_idx))
		row.add_child(save_b)

		var load_b := Button.new()
		load_b.text = "读取"
		load_b.disabled = not bool(sum.get("exists", false))
		UIHelper.style_button(load_b)
		load_b.pressed.connect(dialog.confirm.bind(
			"读取槽位 %d？" % slot_idx, "当前尚未保存的进度将丢失。", "确认读取", request_load_slot.emit.bind(slot_idx)))
		row.add_child(load_b)

		if SaveManager.is_web():
			var exp_b := Button.new()
			exp_b.text = "导出"
			exp_b.disabled = not bool(sum.get("exists", false))
			UIHelper.style_button(exp_b, Color("#355563"), Color("#456f80"))
			exp_b.pressed.connect(func():
				SfxManager.play("ui_click")
				SaveManager.download_slot_on_web(slot_idx)
			)
			row.add_child(exp_b)

			var imp_b := Button.new()
			imp_b.text = "导入"
			UIHelper.style_button(imp_b, Color("#495836"), Color("#5d7145"))
			imp_b.pressed.connect(func():
				SfxManager.play("ui_click")
				SaveManager.request_import_slot_on_web(slot_idx)
			)
			row.add_child(imp_b)

	var opt_row := HBoxContainer.new()
	opt_row.add_theme_constant_override("separation", 6)
	vbox.add_child(opt_row)

	var mute_btn := Button.new()
	mute_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mute_btn.text = "声音总开关：静音" if SfxManager.muted else "声音总开关：开启"
	UIHelper.style_button(mute_btn)
	mute_btn.pressed.connect(func():
		SfxManager.set_muted(not SfxManager.muted)
		_rebuild()
	)
	opt_row.add_child(mute_btn)

	if DevMode.enabled:
		var dev_btn := Button.new()
		dev_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dev_btn.text = "打开开发者面板 [F1 / `]"
		UIHelper.style_button(dev_btn, Color("#1f5f70"), Color("#2c8096"))
		dev_btn.pressed.connect(func():
			SfxManager.play("ui_click")
			close_modal()
			DevMode.request_toggle_panel()
		)
		opt_row.add_child(dev_btn)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	var bgm_hint := Label.new()
	bgm_hint.add_theme_font_size_override("font_size", 12)
	bgm_hint.add_theme_color_override("font_color", Color("#b2dfdb"))
	bgm_hint.text = "当前轻音乐：%s（可在上方「声音与画面设置」单独调节音量或切换全屏）" % ("已静音" if SfxManager.muted else SfxManager.get_current_bgm_label())
	vbox.add_child(bgm_hint)

	var bottom_actions := HBoxContainer.new()
	bottom_actions.add_theme_constant_override("separation", 8)
	vbox.add_child(bottom_actions)

	var replay_btn := Button.new()
	replay_btn.text = "重温序章"
	replay_btn.custom_minimum_size = Vector2(126, 0)
	UIHelper.style_button(replay_btn, Color("#3a4d5c"), Color("#4f687a"))
	replay_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		close_modal()
		request_replay_intro.emit()
	)
	bottom_actions.add_child(replay_btn)

	var quit_btn := Button.new()
	quit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit_btn.text = "保存当前进度并返回标题界面"
	UIHelper.style_button(quit_btn, Color(0.36, 0.18, 0.16), Color(0.48, 0.24, 0.20))
	quit_btn.pressed.connect(_save_and_leave)
	bottom_actions.add_child(quit_btn)

	if DevMode.is_autosave_disabled():
		var skip_quit := Button.new()
		skip_quit.text = "不保存返回"
		UIHelper.style_button(skip_quit, Color("#40342d"), Color("#57463d"))
		skip_quit.pressed.connect(func():
			SfxManager.play("ui_click")
			close_modal()
			request_return_to_title.emit()
		)
		bottom_actions.add_child(skip_quit)

func _request_save(slot: int) -> void:
	if SaveManager.has_save(slot):
		dialog.confirm("覆盖槽位 %d？" % slot,
			"将写入当前进度，并把此槽位设为后续自动保存位置。可读取的旧进度会保留在历史备份中。",
			"确认保存", _save_to.bind(slot))
	else:
		_save_to(slot)

func _save_to(slot: int) -> void:
	if SaveManager.save_game(slot):
		_just_saved_slot = slot
		SfxManager.play("craft")
	else:
		_just_saved_slot = -1
		dialog.alert(SaveManager.last_error + "请重试或选择其他槽位。")
	_rebuild()

func _save_and_leave() -> void:
	var saved := SaveManager.save_game(GameManager.active_save_slot, false) if DevMode.is_autosave_disabled() else SaveManager.auto_save()
	if not saved:
		dialog.alert(SaveManager.last_error + "仍在当前游戏中，请重试或另存到其他槽位。")
		return
	SfxManager.play("ui_click")
	close_modal()
	request_return_to_title.emit()

func _build_pause_controls_tab(vbox: VBoxContainer) -> void:
	var tip := Label.new()
	tip.text = "常用键位分类速查（按 Esc 或 P 随时返回游戏）" if SaveManager.is_web() else "常用键位分类速查（按 Esc 随时返回游戏）"
	tip.add_theme_font_size_override("font_size", 13)
	tip.add_theme_color_override("font_color", Color("#fff59d"))
	vbox.add_child(tip)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	scroll.add_child(cols)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 8)
	cols.add_child(left_col)

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 8)
	cols.add_child(right_col)

	_add_shortcut_group(left_col, "移动、采集与战斗", [
		["WASD", "移动角色"],
		["Shift", "疾跑冲刺"],
		["Space (空格)", "闪避翻滚 / 钓大鱼时按节拍收线"],
		["鼠标左键", "挥砍、耕作、蓄力、放置或拖动连铺"],
		["右键 / E", "互动/采摘/吃喝/一键领取成品"],
		["C", "潜行慢走（悄悄接近野生动物）"]
	])
	_add_shortcut_group(left_col, "背包与快捷补给", [
		["1~8 / 滚轮", "切换底部快捷栏"],
		["Ctrl + 滚轮", "调整镜头远近"],
		["H", "一键吃药回血（优先草药膏）"],
		["J", "一键吃干粮回饱食"],
		["Q / Shift+Q", "丢弃 1 个 / 整组（防立刻重拾）"],
		["右键快捷栏", "一键整理并归并背包"],
		["右键面板空格", "自动整理背包或木箱"]
	])
	_add_shortcut_group(right_col, "制作、商店与加工", [
		["Tab / B", "打开背包、装备与制作工坊"],
		["Ctrl + F / ☆", "工坊搜索 / 收藏配方"],
		["Shift + 点制作", "批量制作 ×5（可堆叠物品）"],
		["Shift + 点商品", "货摊批量购买 ×5"],
		["Shift / 右键卖物", "货摊整组出售背包物品"],
		["Shift + 点熔炉", "熔炉一次连投最多 5 份烧炼"],
		["中键拖动", "挪动建筑或家具，右键取消"],
		["拖入垃圾桶", "直接销毁无用物品"]
	])
	var sys_entries := [
		["F", "抚摸/喂食/驯化野生动物或掏蛋"],
		["R / 长按 R", "短按上下坐骑 / 长按选坐骑并召唤"],
		["Shift / T", "坐骑疾驰撞击 / 铁犁驮牛翻耕3格"],
		["V", "动物牧场管理、驮包与商队面板"],
		["G / L", "四季作物图鉴 / 山海图鉴（水产与林木）"],
		["K / M", "美食手册 / 航海图（滚轮缩放）"],
		["N", "漂流日志、商团委托与启航"]
	]
	if DevMode.enabled:
		sys_entries.append(["F1 / ` / F6 / F7", "开发者面板 / 倍速 / 跳至次日"])
	_add_shortcut_group(right_col, "牧场、图鉴与系统", sys_entries)

func _add_shortcut_group(parent: VBoxContainer, group_title: String, entries: Array) -> void:
	var card := PanelContainer.new()
	var st := UIHelper.make_panel_style(Color(0.14, 0.12, 0.10, 0.88), Color(0.42, 0.35, 0.25), 6)
	st.set_content_margin_all(8)
	card.add_theme_stylebox_override("panel", st)
	parent.add_child(card)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 4)
	card.add_child(cv)

	var hdr := Label.new()
	hdr.text = group_title
	hdr.add_theme_font_size_override("font_size", 13)
	hdr.add_theme_color_override("font_color", Color("#ffe082"))
	cv.add_child(hdr)

	for pair in entries:
		var k_txt: String = pair[0]
		var d_txt: String = pair[1]
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 6)
		cv.add_child(r)

		var kl := Label.new()
		kl.text = k_txt
		kl.custom_minimum_size.x = 112
		kl.add_theme_font_size_override("font_size", 11)
		kl.add_theme_color_override("font_color", Color("#80deea"))
		r.add_child(kl)

		var dl := Label.new()
		dl.text = d_txt
		dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dl.add_theme_font_size_override("font_size", 11)
		dl.add_theme_color_override("font_color", Color("#eceff1"))
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r.add_child(dl)
