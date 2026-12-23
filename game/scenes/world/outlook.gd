extends CanvasLayer
const LABELS := ["北方 · 霜冠雪岭","东方 · 沉船泽国","南方 · 炽沙遗屿","西方 · 亡灵之园","远海 · 熔岩岛","天穹 · 天空浮岛"]
var direction:=0
var canvas:=Node2D.new()
var fog:=ColorRect.new()
var front:=Node2D.new()

func _ready() -> void:
	layer=80
	hide()
	add_child(canvas)
	canvas.draw.connect(_landscape)
	add_child(fog)
	fog.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://scenes/world/cloud_sea.gdshader")
	mat.set_shader_parameter("vista",true)
	fog.material=mat
	add_child(front)
	front.draw.connect(_foreground)

func open() -> void:
	GameManager.ui_modal_open=true
	GameManager.player_node.reset_motion()
	show()
	_turn(0)

func close() -> void:
	if visible:
		hide()
		GameManager.ui_modal_open=false

func _turn(step: int) -> void:
	direction=posmod(direction+step,LABELS.size())
	canvas.queue_redraw()
	front.queue_redraw()
	_process(0)

func _process(_dt: float) -> void:
	if visible:
		var size:=get_viewport().get_visible_rect().size
		canvas.scale=size/Vector2(640,360)
		front.scale=canvas.scale
		fog.size=size

func _input(event: InputEvent) -> void:
	if not visible:
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("move_left"):
		_turn(-1)
	elif event.is_action_pressed("move_right"):
		_turn(1)
	elif event.is_action_pressed("interact") or event.is_action_pressed("pause_menu"):
		close()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			close()
		elif event.button_index==MOUSE_BUTTON_LEFT:
			_turn(1 if event.position.x>fog.size.x/2 else -1)

const Vista:=preload("res://assets/vista_art.gd")

func _landscape() -> void:
	fog.material.set_shader_parameter("hue",Vista.LOW[direction].lightened(.35))
	canvas.draw_texture(Vista.view(direction),Vector2.ZERO)

func _foreground() -> void:
	for side in [-1,1]:
		var x: int=320+side*297
		front.draw_texture_rect(ArtDB.valley.pine_spring,Rect2(x-65,143,130,198),false,Color("#47607a"))
		front.draw_texture_rect(ArtDB.valley.pine_spring,Rect2(x-46-side*55,226,92,140),false,Color("#364560"))
	front.draw_texture(Vista.edge(),Vector2(0,260))
	front.draw_texture_rect(preload("res://assets/chart_trim.gd").plate(125,21),Rect2(195,11,250,42),false)
	front.draw_string(ThemeDB.fallback_font,Vector2(205,40),"‹    "+LABELS[direction]+"    ›",HORIZONTAL_ALIGNMENT_CENTER,230,17,Color("#fff2d3"))
	front.draw_string(ThemeDB.fallback_font,Vector2(0,345),"A / D   切换远景       E / Esc   离开望云台",HORIZONTAL_ALIGNMENT_CENTER,640,11,Color("#fff3dd"))
