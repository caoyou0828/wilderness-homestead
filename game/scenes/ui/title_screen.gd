class_name TitleScreen
extends Control
## 标题与存档选择主菜单：支持自定义或随机世界种子、选择存档槽位新建世界、读取/删除已有存档

signal start_new_game_requested(seed_val: int, save_slot: int)
signal load_game_requested(save_slot: int, copy: int)
signal replay_intro_requested()

var dialog := preload("res://scenes/ui/slot_dialog.gd").new()

var _seed_input: LineEdit
var _slot_select: OptionButton
var _slots_box: VBoxContainer
var _web_status_label: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	add_child(dialog)
	EventBus.save_slots_changed.connect(_on_save_slots_changed)

const Trim:=preload("res://assets/chart_trim.gd")
var _cover:=VBoxContainer.new()
var _deck:=PanelContainer.new()
var _form:=VBoxContainer.new()
var _file_box:=VBoxContainer.new()
var _continue:=Button.new()
var _new_button:=Button.new()
var _recent:=0
var _caption:=Label.new()
var _recent_label:=Label.new()

func _build_ui() -> void:
	var bg:=preload("res://scenes/ui/title_coast.gd").new()
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_cover)
	_cover.add_theme_constant_override("separation",10)
	_cover.add_child(preload("res://scenes/ui/title_crest.gd").new())
	_recent_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_recent_label.add_theme_color_override("font_color",Color("#fff3ce"))
	_recent_label.add_theme_color_override("font_outline_color",Color("#39243c"))
	_recent_label.add_theme_constant_override("outline_size",5)
	_recent_label.add_theme_font_size_override("font_size",16)
	_cover.add_child(_recent_label)
	var inset:=MarginContainer.new()
	for side in ["margin_left","margin_right"]:
		inset.add_theme_constant_override(side,42)
	_cover.add_child(inset)
	var actions:=VBoxContainer.new()
	actions.add_theme_constant_override("separation",9)
	inset.add_child(actions)
	_menu_action(actions,_continue,"继续漂流","ship",func():
		if _recent>0:
			load_game_requested.emit(_recent,0)
	,true)
	_menu_action(actions,_new_button,"开始新游戏","sun",_page.bind("new"))
	_menu_action(actions,Button.new(),"航海存档","book",_page.bind("files"))
	var secondary:=HBoxContainer.new()
	secondary.add_theme_constant_override("separation",8)
	actions.add_child(secondary)
	_menu_action(secondary,Button.new(),"重温序章","",replay_intro_requested.emit)
	if SaveManager.is_web():
		_menu_action(secondary,Button.new(),"切换全屏","",GameManager.toggle_web_fullscreen)
	else:
		_menu_action(secondary,Button.new(),"退出游戏","",func(): get_tree().quit())
	add_child(_deck)
	_deck.add_theme_stylebox_override("panel",Trim.panel_style("panel",24))
	var inside:=VBoxContainer.new()
	inside.add_theme_constant_override("separation",16)
	_deck.add_child(inside)
	_caption.add_theme_font_size_override("font_size",25)
	_caption.add_theme_color_override("font_color",Trim.LIT)
	_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	inside.add_child(_caption)
	inside.add_child(_form)
	_form.add_theme_constant_override("separation",13)
	_slot_select=OptionButton.new()
	_slot_select.custom_minimum_size.y=44
	Trim.button(_slot_select)
	_form.add_child(_slot_select)
	_seed_input=LineEdit.new()
	_seed_input.placeholder_text="地图种子   ·   留空随机生成"
	_seed_input.custom_minimum_size.y=46
	_seed_input.add_theme_stylebox_override("normal",Trim.panel_style("dim",12))
	_seed_input.text_submitted.connect(func(_txt:String): _on_start_new_pressed())
	_form.add_child(_seed_input)
	var guide:=Label.new()
	guide.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	guide.text="靠岸后先捡树枝和碎石，按 Tab 制作石斧、石锄和篝火。往西能找到淡水，向东是月影商店与栈桥。"
	guide.add_theme_color_override("font_color",Color("#c6ddd4"))
	guide.add_theme_font_size_override("font_size",15)
	_form.add_child(guide)
	_menu_action(_form,Button.new(),"启程","ship",_on_start_new_pressed,true)
	inside.add_child(_file_box)
	_slots_box=VBoxContainer.new()
	_slots_box.add_theme_constant_override("separation",10)
	_file_box.add_child(_slots_box)
	if SaveManager.is_web():
		_web_status_label=Label.new()
		_web_status_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		_web_status_label.add_theme_font_size_override("font_size",14)
		_web_status_label.add_theme_color_override("font_color",Trim.LIT)
		_web_status_label.text="进度保存在本浏览器，清理缓存前请先导出 JSON 备份。"
		_file_box.add_child(_web_status_label)
	_menu_action(inside,Button.new(),"返回标题","",_page.bind("title"))
	resized.connect(_layout)
	visibility_changed.connect(func():
		if is_visible_in_tree():
			_page("title")
	)
	refresh_slots()
	_page("title")

func _menu_action(parent:Container,b:Button,caption:String,icon:String,action:Callable,bright:=false) -> void:
	b.text=caption
	var small:=parent is HBoxContainer
	b.add_theme_font_size_override("font_size",17 if small else 21)
	b.custom_minimum_size.y=44 if small else 54
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if icon!="":
		b.icon=Trim.icon_for(icon)
		b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	Trim.button(b,bright)
	b.pressed.connect(func():
		SfxManager.play("ui_click")
		action.call()
	)
	parent.add_child(b)

func _page(page:String) -> void:
	_cover.visible=page=="title"
	_deck.visible=not _cover.visible
	_form.visible=page=="new"
	_file_box.visible=page=="files"
	_caption.text="开启新世界" if _form.visible else "航海存档"
	_layout()
	_layout.call_deferred()

func _layout() -> void:
	_cover.size=Vector2(390,0)
	_cover.position=Vector2(maxf(12,size.x*.055),maxf(4,(size.y-_cover.size.y)*.47)).round()
	_deck.custom_minimum_size.x=(770 if SaveManager.is_web() else 670) if _file_box.visible else 445
	_deck.size=Vector2(_deck.custom_minimum_size.x,0)
	_deck.position=Vector2(maxf(10,minf(size.x*.065,(size.x-_deck.size.x)*.5)),maxf(4,(size.y-_deck.size.y)*.5)).round()

func _unhandled_input(event:InputEvent) -> void:
	if is_visible_in_tree() and _deck.visible and not dialog.visible and event.is_action_pressed("pause_menu"):
		_page("title")
		get_viewport().set_input_as_handled()

func refresh_slots() -> void:
	if _slots_box == null:
		return
	for c in _slots_box.get_children():
		_slots_box.remove_child(c)
		c.queue_free()
	_slot_select.clear()
	_recent=0
	var newest:=""
	_recent_label.text="翠汐初岛   ·   南岸黄昏"
	var first_empty := -1
	for s in range(1, SaveManager.MAX_SLOTS + 1):
		var sum := SaveManager.get_slot_summary(s)
		if sum.exists and (_recent==0 or String(sum.saved_at)>newest):
			newest=sum.saved_at
			_recent=s
			_recent_label.text="槽位 %d   ·   第 %d 天   ·   %d 金%s"%[s,sum.day,sum.gold,"   ·   历史备份" if sum.copy>0 else ""]
		if not sum.occupied and first_empty < 0:
			first_empty = s - 1
		_slot_select.add_item("槽位 %d · %s" % [s, "已占用" if sum.occupied else "空"], s)
		var row_p := PanelContainer.new()
		var st := Trim.panel_style("button",10)
		row_p.add_theme_stylebox_override("panel", st)
		_slots_box.add_child(row_p)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row_p.add_child(hb)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.clip_text=true
		var exists := bool(sum.get("exists", false))
		if exists:
			var recovery := " [备份 %d]" % sum.copy if sum.copy > 0 else ""
			lbl.text = "槽位 %d%s   第 %d 天 · %d 金\n%s" % [s, recovery, sum.day, sum.gold, sum.saved_at]
			lbl.tooltip_text = "地图种子 %d" % sum.seed
			lbl.add_theme_color_override("font_color", Color("#ffe082") if sum.copy > 0 else Color("#e8f5e9"))
		else:
			lbl.text = "槽位 %d   %s" % [s, "文件损坏或无法读取" if sum.occupied else "空槽位"]
			lbl.add_theme_color_override("font_color", Color("#ff9985") if sum.occupied else Color("#d9b788"))
		hb.add_child(lbl)

		var slot_idx := s
		var load_btn := Button.new()
		load_btn.text = "读取备份" if sum.get("copy", 0) > 0 else "继续游玩"
		load_btn.disabled = not exists
		UIHelper.style_button(load_btn)
		load_btn.pressed.connect(func():
			SfxManager.play("ui_click")
			load_game_requested.emit(slot_idx, 0)
		)
		hb.add_child(load_btn)

		var backups := Button.new()
		backups.text = "历史"
		backups.tooltip_text = "查看最近三份备份"
		backups.disabled = not SaveManager.has_backups(slot_idx)
		UIHelper.style_button(backups)
		backups.pressed.connect(dialog.backups.bind(slot_idx, load_game_requested.emit))
		hb.add_child(backups)

		if SaveManager.is_web():
			var exp_btn := Button.new()
			exp_btn.text = "导出"
			exp_btn.tooltip_text = "导出 JSON 存档备份（与桌面版互通）"
			exp_btn.disabled = not exists
			UIHelper.style_button(exp_btn, Color("#355563"), Color("#456f80"))
			exp_btn.pressed.connect(func():
				SfxManager.play("ui_click")
				SaveManager.download_slot_on_web(slot_idx)
			)
			hb.add_child(exp_btn)

			var imp_btn := Button.new()
			imp_btn.text = "导入"
			imp_btn.tooltip_text = "从本地 JSON 文件导入到此槽位（旧进度会自动备份）"
			UIHelper.style_button(imp_btn, Color("#495836"), Color("#5d7145"))
			imp_btn.pressed.connect(func():
				SfxManager.play("ui_click")
				SaveManager.request_import_slot_on_web(slot_idx)
			)
			hb.add_child(imp_btn)

		var del_btn := Button.new()
		del_btn.text = "删除"
		del_btn.disabled = not sum.occupied
		UIHelper.style_button(del_btn, Color(0.35, 0.18, 0.18), Color(0.48, 0.24, 0.24))
		del_btn.pressed.connect(dialog.confirm.bind(
			"删除槽位 %d？" % slot_idx, "此槽位的进度和所有历史备份都会永久删除，无法撤销。",
			"永久删除", _delete_slot.bind(slot_idx)))
		hb.add_child(del_btn)
	_slot_select.select(maxi(0, first_empty))
	_continue.visible=_recent>0
	Trim.button(_new_button,_recent==0)
	_layout.call_deferred()

func _delete_slot(slot: int) -> void:
	if not SaveManager.delete_save(slot):
		dialog.alert(SaveManager.last_error)
	refresh_slots()

func _on_save_slots_changed(_slot: int, message: String, ok: bool) -> void:
	refresh_slots()
	if _web_status_label != null and not message.is_empty():
		_web_status_label.text = message
		_web_status_label.add_theme_color_override("font_color", Color("#a5d6a7") if ok else Color("#ff9985"))
	if visible and not ok and not message.is_empty():
		dialog.alert(message)

func _on_start_new_pressed() -> void:
	var raw_txt := _seed_input.text.strip_edges()
	var chosen_seed := 0
	if raw_txt.is_empty():
		randomize()
		chosen_seed = randi_range(100000, 999999)
	elif raw_txt.is_valid_int():
		chosen_seed = int(raw_txt)
	else:
		chosen_seed = absi(hash(raw_txt)) % 1000000
	var chosen_slot := _slot_select.get_selected_id()
	if SaveManager.has_save(chosen_slot):
		dialog.confirm("在槽位 %d 开始新游戏？" % chosen_slot,
			"该槽位已有文件，新世界会覆盖原进度。可正常读取的旧进度会保留在历史备份中。",
			"覆盖并开始", start_new_game_requested.emit.bind(chosen_seed, chosen_slot))
	else:
		start_new_game_requested.emit(chosen_seed, chosen_slot)
