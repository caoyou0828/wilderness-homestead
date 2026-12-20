extends CanvasLayer
## 只在岛上山门打开。直达路线由护符魔力和关口进度共同决定。
signal chosen(level: int)
var rows: Array[Button]=[]
var highest:=1
var selected:=1

func _ready() -> void:
	layer=80
	hide()
	var shade:=ColorRect.new()
	shade.color=Color("#12132388")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel:=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",UIHelper.make_panel_style(Color("#302237"),Color("#efc888")))
	center.add_child(panel)
	var list:=VBoxContainer.new()
	list.custom_minimum_size.x=354
	list.add_theme_constant_override("separation",9)
	panel.add_child(list)
	var title:=Label.new()
	title.text="中央云巅 · 选择落脚点"
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",21)
	title.add_theme_color_override("font_color",Color("#ffe5ad"))
	list.add_child(title)
	for i in 3:
		var row:=Button.new()
		row.custom_minimum_size.y=46
		row.focus_mode=Control.FOCUS_NONE
		row.pressed.connect(_choose.bind(i+1))
		row.mouse_entered.connect(_select.bind(i+1))
		list.add_child(row)
		rows.append(row)
	var cancel:=Button.new()
	cancel.text="留在山门   [Esc]"
	cancel.focus_mode=Control.FOCUS_NONE
	cancel.pressed.connect(close)
	UIHelper.style_button(cancel,Color("#483246"),Color("#67455b"))
	list.add_child(cancel)

func open(unlocked: int,names: Array) -> void:
	highest=unlocked
	GameManager.player_node.reset_motion()
	GameManager.ui_modal_open=true
	for i in rows.size():
		rows[i].disabled=i>=highest
		var label: String=["山脚","山腰","山顶"][i]
		rows[i].text="[%d]    %s   ·   %s"%[i+1,label,names[i]]
		if rows[i].disabled:
			rows[i].text=label+"   ·   吸收森紫树妖的魔力后解锁"
	_select(highest)
	show()

func _select(n: int) -> void:
	if n<1 or n>highest:
		return
	selected=n
	for i in rows.size():
		var active:=i+1==n
		var col:=Color("#745185") if active else Color("#47334f")
		UIHelper.style_button(rows[i],col,Color("#745185"))
		rows[i].add_theme_color_override("font_color",Color("#ffedb8") if active else Color("#e0d5ec"))

func close() -> void:
	if visible:
		hide()
		GameManager.ui_modal_open=false

func _choose(n: int) -> void:
	if not visible or n<1 or n>highest:
		return
	close()
	chosen.emit(n)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		close()
	if not event is InputEventKey:
		return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo:
		return
	if event.is_action_pressed("pause_menu"):
		close()
	elif event.is_action_pressed("move_up"):
		_select(wrapi(selected-1,1,highest+1))
	elif event.is_action_pressed("move_down"):
		_select(wrapi(selected+1,1,highest+1))
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		_choose(selected)
	elif event.keycode>=KEY_1 and event.keycode<=KEY_3:
		_choose(event.keycode-KEY_1+1)
