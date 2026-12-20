class_name DevHudStrip
extends Control
## 开发者模式轻量常驻徽标与实时遥测监控条（仅在启用开发者模式且进入世界后显示）

var _card: PanelContainer
var _badge_btn: Button
var _telemetry_lbl: Label
var _tags_lbl: Label
var _tick: float = 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	DevMode.state_changed.connect(refresh_visibility)
	EventBus.world_ready.connect(refresh_visibility)
	refresh_visibility()

func _build_ui() -> void:
	_card = PanelContainer.new()
	var st := UIHelper.make_panel_style(Color(0.08, 0.14, 0.18, 0.88), Color("#4dd0e1"), 5)
	st.set_content_margin_all(7)
	_card.add_theme_stylebox_override("panel", st)
	_card.position = Vector2(14, 194)
	_card.custom_minimum_size = Vector2(252, 0)
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	_card.add_child(vbox)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	vbox.add_child(top)

	_badge_btn = Button.new()
	_badge_btn.text = "[DEV] 开发者工具 [F1 / `]"
	_badge_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_badge_btn.focus_mode = Control.FOCUS_NONE
	_badge_btn.add_theme_font_size_override("font_size", 11)
	UIHelper.style_button(_badge_btn, Color("#1d5364"), Color("#29758c"))
	_badge_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		DevMode.request_toggle_panel()
	)
	top.add_child(_badge_btn)

	_telemetry_lbl = Label.new()
	_telemetry_lbl.add_theme_font_size_override("font_size", 11)
	_telemetry_lbl.add_theme_color_override("font_color", Color("#b2ebf2"))
	_telemetry_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_telemetry_lbl)

	_tags_lbl = Label.new()
	_tags_lbl.add_theme_font_size_override("font_size", 10)
	_tags_lbl.add_theme_color_override("font_color", Color("#ffe082"))
	_tags_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tags_lbl.visible = false
	vbox.add_child(_tags_lbl)

func refresh_visibility() -> void:
	var show_strip := DevMode.enabled and GameManager.in_game
	visible = show_strip
	if show_strip:
		_update_telemetry()

func _process(delta: float) -> void:
	if not visible:
		return
	if not DevMode.enabled or not GameManager.in_game:
		visible = false
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.25
		_update_telemetry()

func _update_telemetry() -> void:
	var fps := Engine.get_frames_per_second()
	var coord_text := "坐标 --"
	var extra_text := ""
	var world = GameManager.world_node
	if world != null and GameManager.player_node != null:
		var tile: Vector2i = world.world_to_tile(GameManager.player_node.global_position)
		if world.in_interior:
			coord_text = "室内 (%d,%d)" % [tile.x, tile.y]
		else:
			var sp: Array = world.split_tile(tile.x, tile.y)
			coord_text = "格 (%d,%d) · 块 (%d,%d)" % [tile.x, tile.y, int(sp[0]), int(sp[1])]
		extra_text = " · 活跃块 %d" % world.views.terrains.size()
	_telemetry_lbl.text = "FPS %d · %s%s" % [fps, coord_text, extra_text]

	var tags := DevMode.active_cheat_tags()
	if tags.is_empty():
		_tags_lbl.visible = false
	else:
		_tags_lbl.visible = true
		_tags_lbl.text = "生效中：" + " | ".join(tags)
