class_name DevHudStrip
extends Control
## 开发者模式轻量常驻徽标与实时遥测监控条（仅在启用开发者模式且进入世界后显示）

var _card: PanelContainer
var _badge_btn: Button
var _telemetry_lbl: Label
var _tags_lbl: Label
var _tick: float = 0.0
const SAMPLE_US := 2_000_000
var _samples := PackedInt64Array()
var _start_us := 0
var _last_us := 0
var _stream_peak := 0
var _terrain_peak := 0
var _slow_frames := 0
var _summary := "帧耗时采样中"

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	DevMode.state_changed.connect(refresh_visibility)
	EventBus.world_ready.connect(_new_session)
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

func _new_session() -> void:
	_reset_samples()
	refresh_visibility()

func _reset_samples() -> void:
	_samples.clear()
	_start_us = Time.get_ticks_usec()
	_last_us = _start_us
	_stream_peak = 0
	_terrain_peak = 0
	_slow_frames = 0
	_summary = "帧耗时采样中"

func refresh_visibility() -> void:
	var show_strip := DevMode.enabled and GameManager.in_game
	if show_strip and (not visible or _last_us == 0):
		_reset_samples()
	visible = show_strip
	if show_strip:
		_update_telemetry()

func _process(delta: float) -> void:
	if not visible:
		return
	if not DevMode.enabled or not GameManager.in_game:
		visible = false
		return
	_sample_frame()
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.25
		_update_telemetry()

# 采用真实帧间隔，避免引擎截断 delta 时漏掉长帧。每两秒结算一次，不持续写日志。
func _sample_frame() -> void:
	var now := Time.get_ticks_usec()
	var interval := now - _last_us
	_last_us = now
	_samples.append(interval)
	if interval > 33_333:
		_slow_frames += 1
	var world = GameManager.world_node
	if world != null:
		if not world.in_interior and not world.on_expedition:
			_stream_peak = maxi(_stream_peak, world.chunk_stream.last_us)
		_terrain_peak = maxi(_terrain_peak, world.chunk_stream.terrain_us)
		world.chunk_stream.terrain_us = 0
	if now - _start_us < SAMPLE_US:
		return
	_samples.sort()
	var p95 := _samples[ceili(_samples.size() * 0.95) - 1]
	_summary = "2秒 P95 %.1fms · 最慢 %.1fms · >33ms %d帧\n峰值  区块 %.1fms · 地表绘制 %.1fms" % [
		p95 / 1000.0, _samples[-1] / 1000.0, _slow_frames, _stream_peak / 1000.0, _terrain_peak / 1000.0]
	_start_us = now
	_samples.clear()
	_stream_peak = 0
	_terrain_peak = 0
	_slow_frames = 0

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
		var stream = world.chunk_stream
		extra_text = "\n%s\n活跃 %d · 待办 %d · 池中 %d\n预取 %d · 现场 %d · 复用 %d" % [
			_summary, world.views.terrains.size(), stream.backlog(), world.views.pool_count(),
			stream.prefetched, stream.sync_count, world.views.reused]
		if not world.preparation.last_transition.is_empty():
			extra_text += "\n上次切换 · " + world.preparation.last_transition
	_telemetry_lbl.text = "FPS %d · %s%s" % [fps, coord_text, extra_text]

	var tags := DevMode.active_cheat_tags()
	if tags.is_empty():
		_tags_lbl.visible = false
	else:
		_tags_lbl.visible = true
		_tags_lbl.text = "生效中：" + " | ".join(tags)
