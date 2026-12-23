extends Control
## 游戏手册共用书框、文字和鼠标区域。
signal closed

const BOOK := Vector2(1120, 636)
const INK := Color("#482c31")
const FADED := Color("#805540")
const PAPER := Color("#fff0c9")
const LEAF := Color("#35654e")
const HONEY := Color("#ffc86f")
const DARK := Color("#3c242b")
const EDGE := Color("#8a492f")

var _hover := ""
var _regions: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hide()

func close_modal() -> void:
	if visible:
		hide()
		_hover = ""
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		GameManager.ui_modal_open = false
		closed.emit()

func _origin() -> Vector2:
	return ((size - BOOK) * 0.5).round()

func _target(point: Vector2) -> String:
	for key in _regions:
		if _regions[key].has_point(point):
			return key
	return ""

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var key := _target(event.position - _origin())
		if key != _hover:
			_hover = key
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not _hover.is_empty() else Control.CURSOR_ARROW
			queue_redraw()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and _regions.has("next"):
			accept_event()
			SfxManager.play("ui_click")
			_activate("next")
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and _regions.has("prev"):
			accept_event()
			SfxManager.play("ui_click")
			_activate("prev")
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			var key := _target(event.position - _origin())
			if key.is_empty():
				return
			accept_event()
			SfxManager.play("ui_click")
			if key == "close":
				close_modal()
			else:
				_activate(key)

func _activate(_key: String) -> void:
	pass

func _panel(r: Rect2, fill: Color, edge: Color, border := 2) -> void:
	draw_rect(r, edge)
	draw_rect(r.grow(-border), fill)

func _label(x: float, y: float, w: float, content: String, px: int, color: Color, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := get_theme_default_font()
	var baseline := y + (font.get_ascent(px) - font.get_descent(px)) * 0.5
	draw_string(font, Vector2(x, roundf(baseline)), content, alignment, w, px, color)

func _center(x: float, y: float, w: float, content: String, px: int, color: Color) -> void:
	_label(x, y, w, content, px, color, HORIZONTAL_ALIGNMENT_CENTER)

func _sprite(tex: Texture2D, x: int, y: int, scale_by: int) -> void:
	if tex == null:
		return
	var extent := tex.get_size() * scale_by
	draw_texture_rect(tex, Rect2(Vector2(x,y) - extent * 0.5, extent), false)

func _book_frame() -> void:
	draw_rect(Rect2(Vector2.ZERO,size), Color("#231928a8"))
	draw_set_transform(_origin())
	_regions.clear()
	draw_rect(Rect2(4,7,1120,636), Color("#28152996"))
	_panel(Rect2(Vector2.ZERO, BOOK), Color("#974826"), Color("#341c26"), 4)
	_panel(Rect2(6,6,1108,624), Color("#5c302c"), HONEY, 3)
	_panel(Rect2(15,15,1090,48), DARK, Color("#8d4c32"))
	_regions["close"] = Rect2(990,22,100,33)
	_panel(_regions.close, Color("#ba5935") if _hover=="close" else EDGE, HONEY)
	_center(990,38,100,"关闭",16,PAPER)
