extends RefCounted
## 加工与烹饪公用四格投料盘。右栏只根据当前材料及背包库存展示可行配方。
const GOLD := Color("#ffda83")
const PAPER := Color("#fff0d1")
const MINT := Color("#afe5b0")
const HINT := Color("#d7b89b")
var data: Dictionary
var station := ""
var only_available := false
var message := ""

func reset() -> void:
	only_available = false
	message = ""

func _text(parent: Control, content: String, px := 14, color := PAPER, wrap := false) -> Label:
	var t := Label.new()
	t.text = content
	t.add_theme_font_size_override("font_size",px)
	t.add_theme_color_override("font_color",color)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(t)
	return t

func _button(parent: Control, caption: String, handler: Callable, active := true, green := false) -> Button:
	var b := Button.new()
	b.text = caption
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not active
	b.add_theme_font_size_override("font_size",14)
	if green:
		UIHelper.style_button(b,Color("#32674e"),Color("#4d8762"))
	else:
		UIHelper.style_button(b)
	b.pressed.connect(handler)
	parent.add_child(b)
	return b

func _icon(parent: Control, item_id: String, width := 42) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = ArtDB.get_item_icon(item_id)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(width,width)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)
	return icon

func _row(parent: Control, gap := 8) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",gap)
	parent.add_child(row)
	return row

func _clicked(event: InputEvent, index: int, from_bag: bool) -> void:
	if not event is InputEventMouseButton or not event.pressed or event.button_index!=MOUSE_BUTTON_LEFT:
		return
	message = ""
	var ok := KitchenRules.put(data,index) if from_bag else KitchenRules.withdraw(data,index)
	if not ok:
		message = "槽位已满或材料不适用。" if from_bag else "背包已满，无法取回。"
	SfxManager.play("ui_click" if ok else "error")
	EventBus.inventory_changed.emit()

func _return_all() -> void:
	message = ""
	for k in 4:
		if data.slots[k]!=null and not KitchenRules.withdraw(data,k):
			message = "背包已满，余下材料仍在槽内。"
	SfxManager.play("ui_click")
	EventBus.inventory_changed.emit()

func _fill(recipe: Dictionary) -> void:
	var ok := KitchenRules.fill(data,recipe)
	message = "已按配方补齐，确认后再制作。" if ok else "材料有变化，请重新选择。"
	SfxManager.play("ui_click" if ok else "error")
	EventBus.inventory_changed.emit()

func _start() -> void:
	if KitchenRules.start(data):
		message = "已下锅炖煮！合上面板即可自由活动，做好后靠近按 E 直接端菜。" if station=="cookpot" else "已开始加工，合上面板后时间继续，完成后靠近按 E 直接领取。"
		SfxManager.play("craft")
		EventBus.inventory_changed.emit()

func _collect() -> void:
	message = "已领取成品。" if KitchenRules.collect(data) else "请先腾出背包空间。"
	EventBus.inventory_changed.emit()

func _toggle_filter() -> void:
	only_available = not only_available
	SfxManager.play("ui_click")
	EventBus.inventory_changed.emit()

func build(structure: Dictionary, title: Label, subtitle: Label, left: VBoxContainer, right: VBoxContainer) -> void:
	data = structure
	station = String(data.id)
	title.text = "%s   ·   %s" % [ItemDB.get_item_name(station), KitchenRules.status(data)]
	subtitle.text = "点左侧背包投料，点槽位取回。自动补料优先用低星材料。按 K 查食谱和原料来源。"
	if station=="compost_bin":
		subtitle.text = "有机料可混用干草、野花、蘑菇、苹果及作物。投入 3 份可发酵，加入动物粪便或怪物骨粉可提高产量。"
	else:
		subtitle.text += "   合上面板后后台加工，完成后按 E 一键领取。"
	_text(left,"背包  ·  领取成品后可再次投料" if data.has("job") else "背包  ·  亮色物品可以投入",15,GOLD)
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation",4)
	grid.add_theme_constant_override("v_separation",4)
	left.add_child(grid)
	var k_slot_px := 42 if GameManager.inventory.size() > 40 else (45 if GameManager.inventory.size() > 32 else 48)
	for idx in GameManager.inventory.size():
		var tile := PanelContainer.new()
		tile.custom_minimum_size = Vector2(k_slot_px,k_slot_px)
		var item = GameManager.inventory[idx]
		var ok: bool = item!=null and not data.has("job") and KitchenRules.accepts(station,item.id)
		UIHelper.populate_slot_visual(tile,item,str(idx+1) if idx<8 else "",false,not ok)
		if not ok and item!=null:
			tile.modulate = Color("#99949e")
		if ok:
			tile.gui_input.connect(_clicked.bind(idx,true))
			tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		grid.add_child(tile)
	var choices := KitchenRules.choices(station,data.slots)
	var current := KitchenRules.result(station,data.slots)
	_build_preview(left,choices,current)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(spacer)
	if data.has("job"):
		_build_progress(left)
	else:
		_build_slots(left)
	if not message.is_empty():
		_text(left,message,13,GOLD)
	_build_matches(right,choices,current)

func _build_preview(left: VBoxContainer, choices: Array, current: Dictionary) -> void:
	var target := current
	var hint := "点击右侧成品图标，查看做法与原料来源。"
	var tag := "本批成品"
	if data.has("job"):
		target = data.job
		hint = "每台设备同时处理一批，合上面板后继续计时。" if KitchenRules.minutes_left(data)>0 else "成品可以领取了，背包装不下的部分会留在这里。"
	elif target.is_empty() or target.output=="wet_goop":
		if choices.is_empty():
			target = {}
			tag = "试着换一种材料"
			hint = "点投料盘取回原料，背包物品保留原来的星级。"
		else:
			target = choices[0].recipe
			tag = "推荐搭配"
			hint = "再放入  "+KitchenRules.names(choices[0].missing)
	elif target.get("family",false):
		tag = "家常做法"
		hint = "继续加料可能改变成品，精确配方优先。"
	else:
		hint = "已配齐  "+KitchenRules.names(target.ingredients)
	var panel := PanelContainer.new()
	var style := UIHelper.make_panel_style(Color("#39262a"), Color("#855137"), 3)
	style.set_content_margin_all(7)
	panel.add_theme_stylebox_override("panel",style)
	left.add_child(panel)
	var row := _row(panel,10)
	var result_id := String(target.get("output",station))
	_icon(row,result_id,55)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(details)
	_text(details,tag+"  ·  "+ItemDB.get_item_name(result_id),15,GOLD)
	_text(details,hint,13,PAPER,true)
	_button(row,"食谱 K",func(): EventBus.open_recipe_requested.emit(station,target))

func _build_progress(left: VBoxContainer) -> void:
	var info := _row(left,14)
	var job: Dictionary = data.job
	var minutes := KitchenRules.minutes_left(data)
	_icon(info, job.output,64)
	var details := VBoxContainer.new()
	info.add_child(details)
	_text(details,"%s ×%d" % [ItemDB.get_item_name(job.output),job.count],19,GOLD)
	_text(details,"制作完成" if minutes==0 else "还需 "+KitchenRules.estimate(minutes),14,MINT)
	var bar := ProgressBar.new()
	bar.max_value = maxf(1,float(job.get("minutes",minutes)))
	bar.value = bar.max_value - minutes
	bar.custom_minimum_size.y = 22
	left.add_child(bar)
	var btn := _button(left,"领取成品" if minutes==0 else "加工中 · 关闭界面后继续计时",_collect,minutes==0,true)
	btn.custom_minimum_size.y = 42

func _build_slots(left: VBoxContainer) -> void:
	var present := KitchenRules.ids(data.slots)
	_text(left,"投料盘    %d / 4" % present.size(),15,GOLD)
	var row := _row(left,12)
	for i in 4:
		var tile := PanelContainer.new()
		tile.custom_minimum_size = Vector2(62,58)
		var slot = data.slots[i]
		UIHelper.populate_slot_visual(tile,slot,"" if slot!=null else str(i+1))
		if slot!=null:
			tile.gui_input.connect(_clicked.bind(i,false))
			tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.add_child(tile)
	_button(row,"全部取回",_return_all,not present.is_empty())
	var r := KitchenRules.result(station,data.slots)
	var ready: bool = not r.is_empty() and r.output!="wet_goop"
	var info := "选择一种材料，右侧会筛出能做的配方。"
	var action := "请先放入材料"
	if ready:
		var d := ItemDB.get_item(r.output)
		info = ItemDB.get_item_name(r.output) + "  ·  " + String(d.desc)
		action = "制作  %s ×%d" % [d.name,r.count]
		if int(r.minutes)>0:
			action += "  ·  "+KitchenRules.estimate(r.minutes)
	elif not present.is_empty():
		info = "目前还不能制作，按右侧提示补料或换回食材。"
		action = "等待配料"
	_text(left,info,13,MINT if ready else HINT,true).custom_minimum_size.y = 40
	_button(left,action,_start,ready,true).custom_minimum_size.y=40

func _build_matches(right: VBoxContainer, choices: Array, current: Dictionary) -> void:
	var head := _row(right)
	var ready: bool = not current.is_empty() and current.output!="wet_goop"
	var heading := _text(head,"匹配食谱" if station=="cookpot" else "加工配方",17,GOLD)
	if data.has("job"):
		heading.text = "下一批可选配方"
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(head, "显示全部" if only_available else "只看材料已齐", _toggle_filter, true, only_available)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",6)
	scroll.add_child(list)
	var shown := 0
	if ready and station=="cookpot" and current.get("family",false):
		_recipe_card(list,current,[],true,KitchenRules.ids(data.slots))
		shown += 1
	for p in choices:
		if only_available and not p.can_fill:
			continue
		_recipe_card(list,p.recipe,p.missing,p.can_fill,p.recipe.ingredients)
		shown += 1
	if ready and shown<=2:
		_build_sources(list,KitchenRules.ids(data.slots))
	if shown==0:
		var tip := "暂时没有合适的配方，试试取回部分材料。" if not only_available else "背包还缺材料，切回全部配方可查看缺少的食材。"
		_text(list,tip,15,HINT,true)
	if station=="cookpot":
		_text(right,"点击成品图标查做法。家常菜可替换同类食材，精确配方优先。",13,HINT)
	elif station=="compost_bin":
		_text(right,"堆肥 +25    动物粪便 +15    怪物骨粉 +35    ·    地力上限 100",13,HINT)
	else:
		_text(right,"加工好的食物可直接吃，半成品还能继续加工。",13,HINT)

func _build_sources(parent: Control, ingredients: Array) -> void:
	_text(parent,"本批用料  ·  再做一份时可从这里找材料",14,GOLD)
	var amounts := KitchenRules.amounts(ingredients)
	for id in amounts:
		var row := _row(parent,12)
		_icon(row,id,36)
		_text(row,"%s ×%d" % [ItemDB.get_item_name(id),amounts[id]],14,PAPER).custom_minimum_size.x = 126
		var origin := _text(row,KitchenRules.source(id),14,HINT)
		origin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if ItemDB.sources.has(id):
			var source: String = ItemDB.sources[id]
			_button(row,"查做法",func(): EventBus.open_recipe_requested.emit(source,{"output":id}))

func _recipe_card(parent: Control, recipe: Dictionary, missing: Array, fillable: bool, ingredients: Array) -> void:
	var ready := missing.is_empty()
	var card := PanelContainer.new()
	var style := UIHelper.make_panel_style(Color("#2c4839") if ready else Color("#382529"), Color("#99cc79") if ready else Color("#855137"),3)
	style.set_content_margin_all(7)
	card.add_theme_stylebox_override("panel",style)
	var item := ItemDB.get_item(recipe.output)
	card.tooltip_text = item.desc
	var sources: Array[String] = []
	for id in missing:
		var detail := KitchenRules.ingredient_name(id)+" · "+KitchenRules.source(id)
		if not sources.has(detail):
			sources.append(detail)
	if not sources.is_empty():
		card.tooltip_text += "\n" + "\n".join(sources)
	parent.add_child(card)
	var row := _row(card)
	var artwork := _icon(row,recipe.output,46)
	artwork.tooltip_text = "查看做法与材料来源"
	artwork.mouse_filter = Control.MOUSE_FILTER_STOP
	artwork.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	artwork.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
			EventBus.open_recipe_requested.emit(station,recipe)
	)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation",2)
	row.add_child(col)
	var title := ("家常 · " if recipe.get("family",false) else "")+String(item.name)+(" ×%d" % recipe.count if recipe.count>1 else "")
	if int(recipe.minutes)>0:
		title += "   ·   "+KitchenRules.duration(recipe.minutes)
	if item.has("hunger"):
		title += "    饱食 +%d   生命 +%d" % [item.hunger,item.hp]
	_text(col,title,14,GOLD,true)
	_text(col,KitchenRules.names(ingredients),13,PAPER,true)
	if ready:
		_text(col,"已配齐 · 在左侧确认制作",12,MINT)
	else:
		var note := "待放入 "+KitchenRules.names(missing) if fillable else "背包还缺 "+KitchenRules.names(KitchenRules.missing_from_bag(missing))
		_text(col,note,12,MINT if fillable else HINT,true)
	var can_fill := fillable and not ready and not data.has("job")
	var caption := "已配齐" if ready else ("补齐" if fillable else "缺材料")
	if data.has("job") and fillable:
		caption = "料已齐"
	_button(row,caption,_fill.bind(recipe),can_fill,true).custom_minimum_size.x=72
