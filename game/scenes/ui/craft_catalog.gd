extends VBoxContainer
## 对 ItemDB 合并后的普通与牧场配方建立索引。只创建视口内的行，刷新数量时保留滚动位置。
const Row := preload("res://scenes/ui/craft_row.gd")
const STRIDE := 76
const CATEGORIES := {"all": "全部", "tool": "工具", "equip": "装备", "structure": "建筑", "decor":"家园装扮", "material": "材料", "supply": "补给", "roast": "篝火"}

var _search := LineEdit.new()
var _favorites := Button.new()
var _status := Label.new()
var _empty := Label.new()
var _scroll := ScrollContainer.new()
var _surface := Control.new()
var _buttons := {}
var _keywords := {}
var _results: Array[Dictionary] = []
var _pool: Array[Row] = []
var _category := "all"
var _stations := {}
var _totals := {}
var _chest_count := 0
var _first := -1
var _layout_pending := false

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	var top := HBoxContainer.new()
	add_child(top)
	_search.placeholder_text = "搜成品、原料或制作站  Ctrl+F"
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.add_theme_font_size_override("font_size", 14)
	_search.clear_button_enabled = true
	_search.max_length = 64
	_search.text_changed.connect(func(_value: String): _filter())
	_search.text_submitted.connect(func(_value: String): _search.release_focus())
	top.add_child(_search)
	_favorites.text = "★ 收藏"
	_favorites.toggle_mode = true
	_favorites.add_theme_font_size_override("font_size", 13)
	UIHelper.style_button(_favorites, Color("#67432b"), Color("#956135"))
	_favorites.focus_mode = Control.FOCUS_NONE
	_favorites.toggled.connect(func(_on: bool): _filter())
	top.add_child(_favorites)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 3)
	add_child(tabs)
	for key in CATEGORIES:
		var tab := Button.new()
		tab.text = CATEGORIES[key]
		tab.add_theme_font_size_override("font_size", 12)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.focus_mode = Control.FOCUS_NONE
		UIHelper.style_button(tab)
		tab.pressed.connect(_select.bind(key))
		tabs.add_child(tab)
		_buttons[key] = tab
	_status.add_theme_font_size_override("font_size", 12)
	_status.add_theme_color_override("font_color", Color("#f5d6a6"))
	add_child(_status)
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.add_theme_color_override("font_color", Color("#f5d6a6"))
	_empty.add_theme_font_size_override("font_size", 14)
	add_child(_empty)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_surface.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_surface.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_surface)
	_scroll.get_v_scroll_bar().value_changed.connect(func(_v: float): _render())
	_scroll.resized.connect(_resized)
	_surface.resized.connect(_resized)
	for recipe in ItemDB.recipes:
		var station := String(recipe.get("station", "hand"))
		var words := PackedStringArray([recipe.id, recipe.output, ItemDB.get_item_name(recipe.output), station, Row.STATIONS.get(station, station)])
		for key in recipe.ingredients:
			words.append(key)
			words.append(ItemDB.get_item_name(key))
		_keywords[recipe.id] = " ".join(words).to_lower()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.ctrl_pressed and event.keycode == KEY_F:
		_search.grab_focus()
		_search.select_all()
		get_viewport().set_input_as_handled()
	elif _search.has_focus() and event.keycode == KEY_ESCAPE:
		_search.release_focus()
		if not _search.text.is_empty():
			_search.clear()
			_filter()
		get_viewport().set_input_as_handled()

func editing() -> bool:
	return _search.has_focus()

func open(category: String) -> void:
	_search.clear()
	_favorites.set_pressed_no_signal(false)
	_category = category if CATEGORIES.has(category) else "all"
	_filter()

func find_output(id: String) -> void:
	_search.text = ItemDB.get_item_name(id)
	_filter()

func _select(key: String) -> void:
	_category = key
	_search.release_focus()
	SfxManager.play("ui_click")
	_filter()

func _filter(reset: bool = true) -> void:
	_results.clear()
	var terms := _search.text.to_lower().replace("　", " ").split(" ", false)
	for recipe in ItemDB.recipes:
		if _category != "all" and recipe.get("category", "material") != _category:
			continue
		if _favorites.button_pressed and not Preferences.favorites.has(recipe.id):
			continue
		var match_all := true
		for term in terms:
			if not _keywords[recipe.id].contains(term):
				match_all = false
				break
		if match_all:
			_results.append(recipe)
	for key in _buttons:
		_buttons[key].modulate = Color("#ffea99") if key == _category else Color("#d3d5db")
	_favorites.modulate = Color("#ffdc70") if _favorites.button_pressed else Color.WHITE
	_favorites.text = "★ 仅收藏" if _favorites.button_pressed else "☆ 收藏"
	_empty.visible = _results.is_empty()
	_empty.text = "没有符合条件的配方，试试更换分类或清空搜索。"
	if _favorites.button_pressed and Preferences.favorites.is_empty():
		_empty.text = "还没有收藏。关闭「仅收藏」，点击配方旁的 ☆ 即可收藏。"
	_surface.custom_minimum_size.y = _results.size() * STRIDE
	if reset:
		_scroll.scroll_vertical = 0
	_update_status()
	_render(true)

func refresh(stations: Dictionary) -> void:
	_stations = stations
	var chests := GameManager.nearby_chests()
	_chest_count = chests.size()
	_totals = GameManager.combined_item_counts()
	_update_status()
	_render(true)

func _update_status() -> void:
	var chest_tip := ("    联动 %d 木箱" % _chest_count) if _chest_count > 0 else ""
	_status.text = "%d 项    %s 工作台    %s 篝火%s     Shift + 制作 ×5" % [
		_results.size(), "✓" if _stations.get("workbench", false) else "×",
		"✓" if _stations.get("campfire", false) else "×", chest_tip]

func _toggle(key: String) -> void:
	Preferences.toggle_favorite(key)
	SfxManager.play("ui_click")
	_filter(false)

func _craft(recipe: Dictionary, amount: int) -> void:
	GameManager.craft_recipe(recipe, _stations, amount)

func _resized() -> void:
	if not _layout_pending:
		_layout_pending = true
		# 首次展开时容器会经历多次排版，按最终可视高度分配行。
		get_tree().process_frame.connect(_after_layout, CONNECT_ONE_SHOT)

func _after_layout() -> void:
	_layout_pending = false
	_render(true)

func _render(force: bool = false) -> void:
	if _layout_pending or not is_visible_in_tree() or _scroll.size.y <= 0:
		return
	var first := _scroll.scroll_vertical / STRIDE
	if first == _first and not force:
		return
	_first = first
	var needed := mini(_results.size(), ceili(_scroll.size.y / STRIDE) + 1)
	while _pool.size() < needed:
		var row := Row.new()
		row.favorite_pressed.connect(_toggle)
		row.craft_pressed.connect(_craft)
		_surface.add_child(row)
		_pool.append(row)
	for i in _pool.size():
		var row := _pool[i]
		var index := first + i
		row.visible = i < needed and index < _results.size()
		if row.visible:
			row.display(_results[index], _stations, _totals)
			row.position = Vector2(0, index * STRIDE)
			row.size = Vector2(_surface.size.x, STRIDE - 6)
