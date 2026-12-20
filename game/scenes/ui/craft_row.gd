extends PanelContainer
## 配方行反复绑定不同数据，按钮只连接一次。
signal favorite_pressed(id: String)
signal craft_pressed(recipe: Dictionary, amount: int)

const STATIONS := {"hand": "手搓", "workbench": "工作台", "campfire": "篝火"}
const Crafting := preload("res://systems/items/crafting.gd")

var recipe: Dictionary
var _pressed_id := ""
var _icon := TextureRect.new()
var _name := Label.new()
var _cost := Label.new()
var _star := Button.new()
var _make := Button.new()
var _available := UIHelper.make_panel_style(Color("#303c29"), Color("#7fb969"))
var _unavailable := UIHelper.make_panel_style(Color("#2d2321"), Color("#71503a"))

func _ready() -> void:
	_available.set_content_margin_all(6)
	_unavailable.set_content_margin_all(6)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	_icon.custom_minimum_size = Vector2(32, 32)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(_icon)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 1)
	row.add_child(info)
	_name.add_theme_font_size_override("font_size", 13)
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info.add_child(_name)
	_cost.add_theme_font_size_override("font_size", 11)
	_cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cost.max_lines_visible = 2
	_cost.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info.add_child(_cost)
	for button in [_star, _make]:
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(31 if button == _star else 72, 34)
		button.add_theme_font_size_override("font_size", 16 if button == _star else 13)
		# 滚动时同一控件会绑定其他配方，松开鼠标时只允许执行按下时的那一项。
		button.button_down.connect(func(): _pressed_id = recipe.id)
		row.add_child(button)
	UIHelper.style_button(_star, Color("#493328"), Color("#805333"))
	UIHelper.style_button(_make, Color("#367453"), Color("#458865"))
	_star.pressed.connect(func():
		if _pressed_id == recipe.id:
			favorite_pressed.emit(recipe.id)
	)
	_make.pressed.connect(func():
		if _pressed_id == recipe.id:
			craft_pressed.emit(recipe, 5 if Input.is_key_pressed(KEY_SHIFT) else 1)
	)

func display(data: Dictionary, stations: Dictionary, totals: Dictionary) -> void:
	recipe = data
	var output := String(recipe.output)
	var amount := int(recipe.get("count", 1))
	var station := String(recipe.get("station", "hand"))
	var station_name := String(STATIONS.get(station, station))
	var free_dev := DevMode.is_free_craft()
	var nearby := free_dev or station == "hand" or bool(stations.get(station, false))
	var batches := Crafting.available_batches(recipe, stations, totals, 5)
	var liked := Preferences.favorites.has(recipe.id)
	_star.text = "★" if liked else "☆"
	_star.tooltip_text = "取消收藏" if liked else "收藏这张配方"
	_star.add_theme_color_override("font_color", Color("#ffce60") if liked else Color("#ddbfa3"))
	_icon.texture = ArtDB.get_item_icon(output)
	_name.text = "%s%s · %s" % [ItemDB.get_item_name(output), " ×%d" % amount if amount > 1 else "", station_name]
	_name.add_theme_color_override("font_color", Color("#fff0ce") if nearby else Color("#c4aea6"))
	var ingredients: Array[String] = []
	var enough := true
	for key in recipe.ingredients:
		var have := int(totals.get(key, 0))
		var need := int(recipe.ingredients[key])
		enough = enough and have >= need
		ingredients.append("%s %d/%d" % [ItemDB.get_item_name(key), have, need])
	_cost.text = "  ·  ".join(ingredients)
	_cost.add_theme_color_override("font_color", Color("#afe6ad") if enough else Color("#ffc1a3"))
	tooltip_text = "%s\n%s\n%s" % [_name.text, _cost.text, ItemDB.get_item(output).get("desc", "")]
	_make.disabled = batches == 0
	_make.text = ("免料做" if free_dev else "制作") if nearby else "需" + station_name
	var hint := "材料不足" if nearby else "请靠近" + station_name
	if batches > 0:
		hint = "免材料制作 1 份（开发者模式）" if free_dev else "点按制作 1 份"
		if ItemDB.get_max_stack(output) > 1:
			hint += "，Shift + 点击可制作 %d 份" % batches
	_make.tooltip_text = hint
	add_theme_stylebox_override("panel", _available if batches > 0 else _unavailable)
