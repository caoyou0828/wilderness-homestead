extends VBoxContainer
## 暂停菜单的声音与画面选项。
signal rebuild_requested

var _dragging_scale := false
var _ver_taps := 0

func _ready() -> void:
	add_theme_constant_override("separation", 7)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var audio_title := Label.new()
	audio_title.text = "声音  ·  拖动滑块可试听"
	audio_title.add_theme_font_size_override("font_size", 14)
	audio_title.add_theme_color_override("font_color", Color("#fff59d"))
	add_child(audio_title)

	var top_audio := HBoxContainer.new()
	top_audio.add_theme_constant_override("separation", 10)
	add_child(top_audio)

	var mute_btn := Button.new()
	mute_btn.text = "当前状态：已静音（点击取消静音）" if SfxManager.muted else "当前状态：声音开启（点击一键静音）"
	mute_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIHelper.style_button(mute_btn, Color(0.42, 0.20, 0.18) if SfxManager.muted else Color("#2e6b48"), Color(0.54, 0.26, 0.22) if SfxManager.muted else Color("#3e885d"))
	mute_btn.pressed.connect(func():
		SfxManager.set_muted(not SfxManager.muted)
		if not SfxManager.muted:
			SfxManager.play("ui_click")
		rebuild_requested.emit()
	)
	top_audio.add_child(mute_btn)

	var now_bgm := Label.new()
	now_bgm.text = "正在播放：%s" % ("静音" if SfxManager.muted else SfxManager.get_current_bgm_label())
	now_bgm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	now_bgm.add_theme_font_size_override("font_size", 12)
	now_bgm.add_theme_color_override("font_color", Color("#b2dfdb"))
	top_audio.add_child(now_bgm)

	var sliders := [
		["master", "总音量 (Master)", SfxManager.master_volume],
		["bgm", "四季轻音乐 (BGM)", SfxManager.bgm_volume],
		["sfx", "操作音效 (SFX)", SfxManager.sfx_volume],
		["ambient", "自然环境音 (风/雨/虫鸣/篝火)", SfxManager.ambient_volume]
	]
	for item in sliders:
		var channel: String = item[0]
		var volume := _slider(item[1], item[2], 0.0, 1.0, 1)
		volume.value_changed.connect(func(v: float): SfxManager.set_volume(channel, v / 100.0, false))
		volume.drag_ended.connect(func(_changed: bool):
			SfxManager.save_settings()
			if channel == "sfx" or channel == "master":
				SfxManager.play("ui_click")
		)

	var sep := HSeparator.new()
	add_child(sep)

	var disp_title := Label.new()
	disp_title.text = "显示模式"
	disp_title.add_theme_font_size_override("font_size", 14)
	disp_title.add_theme_color_override("font_color", Color("#fff59d"))
	var display_header:=HBoxContainer.new()
	add_child(display_header)
	disp_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	display_header.add_child(disp_title)
	var light:=CheckBox.new()
	light.text="柔光与场景调色"
	light.tooltip_text="关闭可减少全屏渲染开销，灯火和夜间保护保持有效。"
	light.button_pressed=Preferences.soft_light
	light.toggled.connect(func(on:bool):
		Preferences.soft_light=on
		Preferences.queue_save()
	)
	display_header.add_child(light)

	var disp_row := HBoxContainer.new()
	disp_row.add_theme_constant_override("separation", 8)
	add_child(disp_row)

	var modes := [
		["windowed", "网页窗口"],
		["fullscreen", "浏览器全屏"]
	] if GameManager.is_web() else [
		["windowed", "窗口模式 (1280×720)"],
		["borderless", "无边框全屏"],
		["fullscreen", "独占全屏"]
	]
	var active_mode := ("fullscreen" if GameManager.is_web_fullscreen() else "windowed") if GameManager.is_web() else Preferences.display_mode
	for mpair in modes:
		var mkey: String = mpair[0]
		var mname: String = mpair[1]
		var mb := Button.new()
		mb.text = ("✓ " + mname) if active_mode == mkey else mname
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if active_mode == mkey:
			UIHelper.style_button(mb, Color("#32674e"), Color("#4d8762"))
		else:
			UIHelper.style_button(mb)
		mb.pressed.connect(func():
			Preferences.apply_display_mode(mkey, true)
			SfxManager.play("ui_click")
			rebuild_requested.emit()
		)
		disp_row.add_child(mb)

	var section := Label.new()
	section.text = "缩放  ·  大面板自动适应屏幕，游戏中按 Ctrl + 滚轮也可调镜头"
	section.add_theme_color_override("font_color", Color("#fff59d"))
	section.add_theme_font_size_override("font_size", 13)
	add_child(section)
	var interface := _slider("界面大小", Preferences.ui_scale, Preferences.UI_MIN, Preferences.UI_MAX, 5)
	# 松手后再改变面板尺寸，避免拖动过程中滑轨也跟着移动。
	interface.drag_started.connect(func(): _dragging_scale = true)
	interface.value_changed.connect(func(value: float):
		if not _dragging_scale:
			Preferences.set_ui_scale(value / 100.0)
	)
	interface.drag_ended.connect(func(_moved: bool):
		_dragging_scale = false
		Preferences.set_ui_scale(interface.value / 100.0)
	)
	var camera := _slider("镜头远近", Preferences.camera_scale, Preferences.CAMERA_MIN, Preferences.CAMERA_MAX, 5)
	camera.value_changed.connect(func(value: float): Preferences.set_camera_scale(value / 100.0))

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(spacer)

	if DevMode.is_entry_visible():
		var dev_row := HBoxContainer.new()
		dev_row.add_theme_constant_override("separation", 8)
		add_child(dev_row)

		var dev_btn := Button.new()
		dev_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dev_btn.text = "开发者模式：已开启（按 F1 / ` 打开面板，点击关闭）" if DevMode.enabled else "开发者模式：已关闭（点击开启调试工具与 F6/F7 热键）"
		if DevMode.enabled:
			UIHelper.style_button(dev_btn, Color("#1f5f70"), Color("#2c8096"))
		else:
			UIHelper.style_button(dev_btn, Color("#3a2e25"), Color("#524133"))
		dev_btn.pressed.connect(func():
			var next_state := not DevMode.enabled
			DevMode.set_enabled(next_state, true)
			SfxManager.play("ui_click")
			EventBus.toast_requested.emit("开发者模式已开启（游戏中按 F1 / ` 打开面板）" if next_state else "开发者模式已关闭，全部调试开关已复位。", Color("#80deea"))
			rebuild_requested.emit()
		)
		dev_row.add_child(dev_btn)

	var foot_row := HBoxContainer.new()
	foot_row.add_theme_constant_override("separation", 8)
	add_child(foot_row)

	var reset_btn := Button.new()
	reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_btn.text = "重置音量、缩放和窗口模式"
	UIHelper.style_button(reset_btn)
	reset_btn.pressed.connect(func():
		SfxManager.set_muted(false, false)
		SfxManager.set_volume("master", 0.85, false)
		SfxManager.set_volume("bgm", 0.65, false)
		SfxManager.set_volume("sfx", 0.85, false)
		SfxManager.set_volume("ambient", 0.70, false)
		Preferences.set_ui_scale(1.0)
		Preferences.set_camera_scale(1.0)
		Preferences.apply_display_mode("windowed", true)
		SfxManager.play("ui_click")
		rebuild_requested.emit()
	)
	foot_row.add_child(reset_btn)

	var ver_btn := Button.new()
	ver_btn.text = "v%s" % String(ProjectSettings.get_setting("application/config/version", "0.6.1"))
	ver_btn.focus_mode = Control.FOCUS_NONE
	ver_btn.add_theme_font_size_override("font_size", 11)
	ver_btn.custom_minimum_size.x = 68
	UIHelper.style_button(ver_btn, Color("#2a221d"), Color("#3c3028"))
	ver_btn.pressed.connect(func():
		if DevMode.is_entry_visible():
			return
		_ver_taps += 1
		if _ver_taps >= 5:
			_ver_taps = 0
			DevMode.unlock()
			rebuild_requested.emit()
		elif _ver_taps >= 2:
			EventBus.toast_requested.emit("再点击版本号 %d 次解锁开发者模式" % (5 - _ver_taps), Color("#90a4ae"))
	)
	foot_row.add_child(ver_btn)

func _slider(lbl_text: String, init_v: float, low: float, high: float, tick: int) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)

	var name_l := Label.new()
	name_l.text = lbl_text
	name_l.custom_minimum_size.x = 205
	name_l.add_theme_font_size_override("font_size", 13)
	row.add_child(name_l)

	var slider := HSlider.new()
	slider.min_value = roundf(low * 100.0)
	slider.max_value = roundf(high * 100.0)
	slider.step = tick
	slider.value = roundf(init_v * 100.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)

	var val_l := Label.new()
	val_l.text = "%d%%" % int(roundf(init_v * 100.0))
	val_l.custom_minimum_size.x = 44
	val_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_l.add_theme_font_size_override("font_size", 12)
	val_l.add_theme_color_override("font_color", Color("#ffe082"))
	row.add_child(val_l)

	slider.value_changed.connect(func(v: float):
		val_l.text = "%d%%" % int(roundf(v))
	)
	return slider
