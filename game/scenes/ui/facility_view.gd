extends Control
## 设施面板共享的两栏布局。面板只接收这组控件和自己的业务数据。
signal close_requested
signal refresh_requested

var is_shop := false
var frame: PanelContainer
var title: Label
var subtitle: Label
var left: VBoxContainer
var right: VBoxContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dimmer := ColorRect.new()
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0, 0, 0, 0.56)
	add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	frame = PanelContainer.new()
	frame.custom_minimum_size = Vector2(960, 560)
	frame.add_theme_stylebox_override("panel", UIHelper.make_panel_style())
	center.add_child(frame)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	frame.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)

	title = Label.new()
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color("#ffe082"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "关闭 [Esc]"
	UIHelper.style_button(close_btn)
	close_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		close_requested.emit()
	)
	header.add_child(close_btn)

	subtitle = Label.new()
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.add_theme_color_override("font_color", Color("#b2dfdb"))
	vbox.add_child(subtitle)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(cols)

	left = VBoxContainer.new()
	left.custom_minimum_size.x = 452
	left.add_theme_constant_override("separation", 6)
	cols.add_child(left)

	right = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	cols.add_child(right)

func clear_columns(cooking: bool, shopping: bool = false) -> void:
	is_shop = shopping
	frame.add_theme_stylebox_override("panel", UIHelper.make_panel_style(Color("#211830fa"), Color("#cd9c65")) if is_shop else UIHelper.make_panel_style())
	subtitle.add_theme_color_override("font_color", Color("#d6bafa") if is_shop else Color("#b2dfdb"))
	frame.custom_minimum_size = Vector2(1050, 602) if cooking else Vector2(960, 560)
	for column in [left, right]:
		for c in column.get_children():
			column.remove_child(c)
			c.queue_free()

# 商店、熔炉与修补台共用的商品行。
func make_action_row(tex: Texture2D, title_t: String, desc_t: String, btn_t: String, enabled: bool, on_press: Callable) -> PanelContainer:
	var card := PanelContainer.new()
	var st := UIHelper.make_panel_style(Color(0.17, 0.15, 0.12, 0.92), Color(0.45, 0.36, 0.24), 6)
	if is_shop:
		st.bg_color = Color("#36244c")
		st.border_color = Color("#785696")
	st.set_content_margin_all(7)
	card.add_theme_stylebox_override("panel", st)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	card.add_child(hb)

	var icon := TextureRect.new()
	icon.texture = tex
	icon.custom_minimum_size = Vector2(32, 32)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hb.add_child(icon)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)

	var nl := Label.new()
	nl.text = title_t
	nl.add_theme_font_size_override("font_size", 13)
	nl.add_theme_color_override("font_color", Color("#fff8e1"))
	vb.add_child(nl)

	var dl := Label.new()
	dl.text = desc_t
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dl.add_theme_font_size_override("font_size", 12)
	dl.add_theme_color_override("font_color", Color("#b0bec5"))
	vb.add_child(dl)

	var btn := Button.new()
	btn.text = btn_t
	btn.disabled = not enabled
	btn.custom_minimum_size.x = 82
	if is_shop:
		UIHelper.style_button(btn,Color("#65418b"),Color("#9762af"))
	else:
		UIHelper.style_button(btn)
	btn.pressed.connect(on_press)
	hb.add_child(btn)
	return card
