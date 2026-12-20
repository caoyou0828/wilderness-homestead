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

	EventBus.map_markers_changed.connect(func():
		if visible and mode == "map":
			_rebuild()
	)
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

func _build_map_panel() -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(700, 500)
	panel.add_theme_stylebox_override("panel", UIHelper.make_panel_style())
	_panel_holder.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var top := HBoxContainer.new()
	vbox.add_child(top)
	var title := Label.new()
	title.text = "世界探索大地图 (种子：%d) — 左键点击地图插旗/切换类别，右键删除旗帜" % GameManager.world_seed
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color("#ffe082"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "关闭 [M/Esc]"
	UIHelper.style_button(close_btn)
	close_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		close_modal()
	)
	top.add_child(close_btn)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(hbox)

	var world: MainWorld = GameManager.world_node
	var gen := world.generator
	var map_canvas := Control.new()
	map_canvas.custom_minimum_size = Vector2(384, 384)
	map_canvas.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	map_canvas.draw.connect(func(): _draw_full_map(map_canvas))
	map_canvas.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			var tx := clampi(int(ev.position.x * gen.size / map_canvas.size.x), 0, gen.size-1)
			var ty := clampi(int(ev.position.y * gen.size / map_canvas.size.y), 0, gen.size-1)
			if ev.button_index == MOUSE_BUTTON_LEFT:
				GameManager.add_or_cycle_map_marker(tx, ty)
			elif ev.button_index == MOUSE_BUTTON_RIGHT:
				GameManager.remove_map_marker_near(tx, ty)
	)
	hbox.add_child(map_canvas)

	var legend := VBoxContainer.new()
	legend.add_theme_constant_override("separation", 7)
	legend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(legend)

	var lg_title := Label.new()
	lg_title.text = "图例与自定义标点 (%d/24)" % GameManager.map_markers.size()
	lg_title.add_theme_font_size_override("font_size", 14)
	lg_title.add_theme_color_override("font_color", Color("#fff59d"))
	legend.add_child(lg_title)

	var items := [
		[Color("#6dbf4b"), "平地家园（安全区）"],
		[Color("#a8c94a"), "开阔草原（野兔/麦草/遗迹）"],
		[Color("#2f7a43"), "密林区（蘑菇/史莱姆/遗迹）"],
		[Color("#7c7f87"), "采石矿区（铜矿/矿洞/遗迹）"],
		[Color("#2868a8"), "河湖与海洋"],
		[Color("#f4d493"), "沙滩"],
		[Color("#b0a4be"), "中央云巅（南麓登山）"],
		[Color("#ff5252"), "● 你的当前位置"],
		[Color("#4dd0e1"), "● 营地 / 帐篷复活点"],
		[Color("#ffd54f"), "● 月影商店"],
		[Color("#ce93d8"), "⚑ 自定义插旗标点（点击地图添加）"]
	]
	for entry in items:
		var row := HBoxContainer.new()
		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(15, 15)
		swatch.color = entry[0]
		row.add_child(swatch)
		var l := Label.new()
		l.text = " " + String(entry[1])
		l.add_theme_font_size_override("font_size", 12)
		row.add_child(l)
		legend.add_child(row)

	var clear_m_btn := Button.new()
	clear_m_btn.text = "清空所有自定义标点"
	clear_m_btn.disabled = GameManager.map_markers.is_empty()
	UIHelper.style_button(clear_m_btn)
	clear_m_btn.pressed.connect(func():
		GameManager.map_markers.clear()
		SfxManager.play("ui_click")
		EventBus.map_markers_changed.emit()
	)
	legend.add_child(clear_m_btn)

	var explored_cnt := world.explored_chunks.size()
	var total_chunks := gen.chunk_count * gen.chunk_count
	# 外海的纯水区块不能抵达，不计入岛屿进度。
	if gen.island != null:
		total_chunks = gen.island.land_chunks.size()
		explored_cnt = 0
		for c in gen.island.land_chunks:
			if world.explored_chunks.has("%d,%d" % [c.x,c.y]):
				explored_cnt += 1
	var prog_lbl := Label.new()
	prog_lbl.text = "当前季节：%s 第 %d/%d 天\n已探索区块：%d / %d (%.0f%%)" % [
		TimeManager.get_season_cn(),
		TimeManager.get_season_day(),
		TimeManager.DAYS_PER_SEASON,
		explored_cnt,
		total_chunks,
		float(explored_cnt) * 100.0 / float(total_chunks)
	]
	prog_lbl.add_theme_font_size_override("font_size", 12)
	prog_lbl.add_theme_color_override("font_color", Color("#80cbc4"))
	legend.add_child(prog_lbl)

func _draw_full_map(canvas: Control) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), Color(0.08, 0.09, 0.11))
	var world: MainWorld = GameManager.world_node
	if world == null:
		return

	var gen := world.generator
	var scale_px := canvas.size.x / gen.size
	for cy in range(gen.chunk_count):
		for cx in range(gen.chunk_count):
			var ckey := "%d,%d" % [cx, cy]
			if not world.explored_chunks.has(ckey):
				continue
			var cdata: Dictionary = world._ensure_chunk(cx, cy)
			if cdata.is_empty():
				continue
			var tiles: PackedStringArray = cdata["tiles"]
			var biomes: PackedStringArray = cdata["biomes"]
			for ly in range(WorldGenerator.CHUNK_SIZE):
				for lx in range(WorldGenerator.CHUNK_SIZE):
					var idx := ly * WorldGenerator.CHUNK_SIZE + lx
					var t := tiles[idx]
					var col := Color("#2868a8")
					if t != "water":
						var bid := biomes[idx]
						col = Color(String(ItemDB.get_biome(bid).get("map_color", "#6dbf4b")))
						if t in ["tilled_dry", "tilled_wet"]:
							col = Color("#8d5a2b")
						elif t == "sand":
							col = Color("#f4d493")
						elif t == "mountain":
							col = Color("#b0a4be")
						elif t in ["bridge","pier"]:
							col = Color("#ffd680")
						elif t == "cliff":
							col = Color("#805241")
						elif t == "waterfall":
							col = Color("#96e8f8")
						elif t == "wood_floor":
							col = Color("#d7a167")
					var px := (cx * WorldGenerator.CHUNK_SIZE + lx) * scale_px
					var py := (cy * WorldGenerator.CHUNK_SIZE + ly) * scale_px
					if gen.island != null and t == "water" and biomes[idx] == "ocean":
						var fog := gen.island.fog.get_pixel(cx*WorldGenerator.CHUNK_SIZE+lx,cy*WorldGenerator.CHUNK_SIZE+ly).r
						col = col.lerp(Color("#918bbd"), smoothstep(0.25,0.85,fog))
					canvas.draw_rect(Rect2(Vector2(px, py), Vector2(scale_px, scale_px)), col)

	# 绘制玩家自定义旗帜标点
	var font := ThemeDB.fallback_font
	for m in GameManager.map_markers:
		var mp := Vector2(float(m["tx"]) * scale_px, float(m["ty"]) * scale_px)
		var mcol := Color(String(m.get("color", "#ffb74d")))
		canvas.draw_line(mp, mp + Vector2(0, -11), Color.WHITE, 1.5)
		canvas.draw_polygon(
			PackedVector2Array([mp + Vector2(0, -11), mp + Vector2(8, -8), mp + Vector2(0, -5)]),
			PackedColorArray([mcol, mcol, mcol])
		)
		canvas.draw_string(font, mp + Vector2(-18, 9), String(m.get("label", "")), HORIZONTAL_ALIGNMENT_CENTER, 36, 9, mcol)

	var total_px := Vector2.ONE * gen.size * WorldGenerator.TILE_SIZE
	var shop_tile := gen.shop_anchor + Vector2i.ONE
	canvas.draw_circle(Vector2(shop_tile) * scale_px, 4.5, Color("#ffd54f"))

	var peak := Vector2(world.mountain.trailhead)*scale_px
	canvas.draw_colored_polygon(PackedVector2Array([peak+Vector2(-8,0),peak+Vector2(0,-14),peak+Vector2(8,0)]),Color("#b5efff"))
	canvas.draw_string(font,peak+Vector2(-44,13),"中央云巅 · 山门",HORIZONTAL_ALIGNMENT_CENTER,88,11,Color("#dcffff"))
	for i in world.caves.entrances.size():
		var door := Vector2(world.caves.entrances[i])*scale_px
		canvas.draw_circle(door,6,Color("#22172e"))
		canvas.draw_arc(door,5,PI,TAU,10,Color("#ebbbff"),2)
		canvas.draw_string(font,door+Vector2(-34,15),world.caves.Layout.NAMES[i],HORIZONTAL_ALIGNMENT_CENTER,68,10,Color("#fff0bf"))
	if GameManager.player_node != null:
		var h_uv: Vector2 = GameManager.player_node.respawn_position / total_px
		var p_uv: Vector2 = (world.mountain.return_pos if world.mountain.active else world.caves.return_pos if world.caves.active else world.outdoor_return_pos if world.in_interior else GameManager.player_node.global_position) / total_px
		canvas.draw_circle(h_uv * canvas.size, 4.8, Color("#4dd0e1"))
		canvas.draw_circle(p_uv * canvas.size, 5.2, Color.WHITE)
		canvas.draw_circle(p_uv * canvas.size, 3.4, Color("#ff5252"))

	canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), Color(0.58, 0.45, 0.28), false, 2.0)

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
		["Space (空格)", "闪避翻滚（短暂无敌）"],
		["鼠标左键", "挥砍/挖矿/耕作/拉弓/蓄力农具"],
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
		["拖入垃圾桶", "直接销毁无用物品"]
	])
	var sys_entries := [
		["F", "抚摸/喂食/驯化野生动物或掏蛋"],
		["R / 长按 R", "短按上下坐骑 / 长按选坐骑并召唤"],
		["Shift / T", "坐骑疾驰撞击 / 铁犁驮牛翻耕3格"],
		["V", "动物牧场管理、驮包与商队面板"],
		["G", "打开四季作物图鉴"],
		["K / M", "打开美食食谱 / 世界探索大地图"]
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
