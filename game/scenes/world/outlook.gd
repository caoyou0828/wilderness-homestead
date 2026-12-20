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

func _poly(points: Array,col: Color) -> void:
	var shape:=PackedVector2Array()
	for i in range(0,points.size(),2):
		shape.append(Vector2(points[i],points[i+1]))
	canvas.draw_colored_polygon(shape,col)

func _range(x: float,y: float,w: float,h: float,color: Color,snow:=false) -> void:
	_poly([x-w,y,x-w*.5,y-h*.46,x-w*.4,y-h*.51,x,y-h,x+w*.25,y-h*.68,x+w*.42,y-h*.58,x+w,y],color)
	_poly([x,y-h,x+w*.25,y-h*.68,x+w*.42,y-h*.58,x+w,y,x+w*.09,y,x-w*.07,y-h*.41,x+w*.06,y-h*.63],color.darkened(.26))
	if snow:
		_poly([x-w*.45,y-h*.48,x,y-h,x+w*.25,y-h*.68,x+w*.42,y-h*.58,x+w*.56,y-h*.44,x+w*.18,y-h*.59,x+w*.15,y-h*.46,x-w*.04,y-h*.71,x-w*.21,y-h*.47,x-w*.18,y-h*.63],Color("#e2efff"))
		_poly([x,y-h,x+w*.25,y-h*.68,x+w*.42,y-h*.58,x+w*.56,y-h*.44,x+w*.18,y-h*.59,x+w*.15,y-h*.46,x-w*.04,y-h*.71],Color("#a9bee0"))

func _isle(x: float,y: float,w: float,h: float,color: Color) -> void:
	_poly([x-w,y,x+w,y,x+w*.69,y+h*.41,x+w*.32,y+h*.48,x+w*.11,y+h,x-w*.25,y+h*.67,x-w*.55,y+h*.55],color.darkened(.34))
	_poly([x-w,y,x-w*.21,y+h*.08,x+w*.11,y+h,x-w*.25,y+h*.67,x-w*.55,y+h*.55],color.darkened(.15))
	_poly([x-w,y,x-w*.5,y-h*.13,x+w*.68,y-h*.09,x+w,y,x+.05*w,y+h*.14],color)

func _spire(x: int,y: int,h: int,col: Color) -> void:
	canvas.draw_rect(Rect2(x-8,y-h,16,h),col)
	canvas.draw_rect(Rect2(x,y-h,8,h),col.darkened(.2))
	_poly([x-11,y-h,x,y-h-23,x+11,y-h],col.darkened(.35))
	for i in range(10,h,14):
		canvas.draw_rect(Rect2(x-5,y-i,3,6),Color("#ffdb8e"))

func _landscape() -> void:
	var high: Color=[Color("#4779ae"),Color("#368892"),Color("#b25a5c"),Color("#312550"),Color("#632948"),Color("#467fcf")][direction]
	var low: Color=[Color("#ffe9da"),Color("#f0e6ac"),Color("#ffda89"),Color("#d399cb"),Color("#ff9b5d"),Color("#ffedec")][direction]
	fog.material.set_shader_parameter("hue",low.lightened(.35))
	var rng:=RandomNumberGenerator.new()
	rng.seed=477+direction
	for i in 111:
		canvas.draw_rect(Rect2(0,i*2,640,2),high.lerp(low,i/110.0))
	for i in 24:
		var p:=Vector2(rng.randf()*640,rng.randf_range(28,165))
		canvas.draw_rect(Rect2(p,Vector2(rng.randf_range(15,93),rng.randi_range(1,3))),Color(1,1,1,.12))
	var sun:=Vector2(442,108)
	for r in [71,51,38,30]:
		canvas.draw_circle(sun,r,Color(1,.94,.8,.13))
	canvas.draw_circle(sun,25,low.lightened(.6))
	if direction==3:
		canvas.draw_circle(sun-Vector2(8,6),23,high.lerp(low,.43))
	for x in range(0,640,2):
		var y:=183+sin(x*.031)*10+sin(x*.082)*4+sin(x*.195)*2
		canvas.draw_rect(Rect2(x,y,2,220-y),high.lerp(low,.63))
	canvas.draw_rect(Rect2(0,205,640,155),high.lerp(low,.52))
	for i in 190:
		canvas.draw_rect(Rect2(rng.randi_range(0,640),rng.randi_range(206,300),rng.randi_range(4,32),1),Color(1,1,.9,.25))
	var dark:=high.darkened(.32)
	match direction:
		0:
			for i in 8:
				_range(i*83,209,129,rng.randi_range(53,103),Color("#93aed4"),true)
			_range(345,215,152,130,Color("#6787b2"),true)
			_range(254,215,155,157,Color("#7897c0"),true)
			_range(173,216,124,89,Color("#5c78a4"),true)
			_range(410,218,130,76,Color("#688db6"),true)
			for i in 80:
				var x:=rng.randi_range(90,535)
				_poly([x-5,222,x,220-rng.randi_range(7,26),x+5,222],dark)
		1:
			for i in 29:
				var x:=rng.randi_range(65,555)
				if x in range(228,390):
					continue
				var y:=rng.randi_range(155,196)
				canvas.draw_line(Vector2(x,215),Vector2(x,y),dark,5)
				for j in 6:
					var p:=Vector2(x+rng.randi_range(-21,21),y+rng.randi_range(-7,6))
					canvas.draw_line(p,p+Vector2.DOWN*rng.randi_range(15,35),dark,2)
					canvas.draw_circle(p,12,dark.lightened(.09))
			_poly([202,179,259,195,404,166,378,208,256,218,221,210],Color("#4a4950"))
			for i in 2:
				var x:=284+i*54
				canvas.draw_line(Vector2(x,203),Vector2(x-19,95+i*14),dark,5)
				canvas.draw_line(Vector2(x-44,128+i*13),Vector2(x+21,118+i*13),dark,3)
				_poly([x-43,129+i*13,x+18,119+i*13,x+11,146+i*13,x-2,142+i*13,x-21,156+i*13],Color("#dfc79b"))
			canvas.draw_line(Vector2(265,95),Vector2(405,171),dark,1)
			canvas.draw_line(Vector2(217,190),Vector2(265,95),dark,1)
		2:
			for i in 4:
				_range(136+i*118,209,152,52+i*3,Color("#de935d"))
			_range(312,207,112,114,Color("#ffbf6c"))
			_range(191,212,68,68,Color("#ffc67a"))
			for i in [0,1,3,4]:
				var x: int=388+i*16
				canvas.draw_rect(Rect2(x,164,8,43),dark)
				canvas.draw_rect(Rect2(x-2,161,12,5),dark)
			for x in [123,154,475,504]:
				canvas.draw_line(Vector2(x,220),Vector2(x+6,171),dark,4)
				for j in 7:
					var d:=Vector2.RIGHT.rotated(j*TAU/7)
					var p:=Vector2(x+6,171)
					canvas.draw_polyline(PackedVector2Array([p,p+d*14-Vector2(0,6),p+d*23]),dark,4)
		3:
			for i in 6:
				_isle(96+i*85,201+sin(i)*15,58,36,dark)
			for x in [255,280,302,328,355]:
				_spire(x,201,113-abs(x-302),dark)
			for i in 20:
				var x:=rng.randi_range(90,530)
				canvas.draw_rect(Rect2(x,186,3,20),dark)
				canvas.draw_rect(Rect2(x-4,190,11,3),dark)
				canvas.draw_circle(Vector2(x+8,168+sin(i)*24),2,Color("#8effee"))
		4:
			for i in 14:
				canvas.draw_circle(Vector2(304+i*7,103-i*6),7+i*1.35,Color("#6c4b60"))
			_poly([96,220,238,155,279,100,329,100,370,153,526,220],dark)
			for i in 6:
				var x:=288+i*7
				canvas.draw_polyline(PackedVector2Array([Vector2(x,100),Vector2(x+i*14-36,145),Vector2(x+i*17-42,156),Vector2(106+i*70,218)]),Color("#ff7743"),3)
			canvas.draw_rect(Rect2(276,99,55,5),Color("#ffec93"))
		5:
			for i in 4:
				var x: int=[150,302,468,392][i]
				var y: int=[158,121,165,206][i]
				var w:=92 if i==1 else 49
				_isle(x,y,w,w*.84,Color("#54977f"))
				for j in 3:
					_spire(x+j*18-18,y-5,38 if j==1 else 21,dark)
				canvas.draw_line(Vector2(x-24,y),Vector2(x-24,y+100),Color(.8,1,1,.6),5)
				canvas.draw_line(Vector2(x-24,y),Vector2(x-24,y+110),Color.WHITE,1)
	canvas.draw_rect(Rect2(0,0,640,360),Color(low,.10))

func _foreground() -> void:
	var ink:=Color("#243049")
	for side in [-1,1]:
		var x: int=320+side*297
		front.draw_texture_rect(ArtDB.valley.pine_spring,Rect2(x-65,143,130,198),false,Color("#47607a"))
		front.draw_texture_rect(ArtDB.valley.pine_spring,Rect2(x-46-side*55,226,92,140),false,Color("#364560"))
	front.draw_colored_polygon(PackedVector2Array([Vector2(0,304),Vector2(120,323),Vector2(228,313),Vector2(305,301),Vector2(379,312),Vector2(499,329),Vector2(640,282),Vector2(640,360),Vector2(0,360)]),ink)
	front.draw_rect(Rect2(205,17,230,33),Color(ink,.68))
	front.draw_string(ThemeDB.fallback_font,Vector2(205,40),"‹    "+LABELS[direction]+"    ›",HORIZONTAL_ALIGNMENT_CENTER,230,17,Color("#fff2d3"))
	front.draw_string(ThemeDB.fallback_font,Vector2(0,345),"A / D   切换远景       E / Esc   离开望云台",HORIZONTAL_ALIGNMENT_CENTER,640,11,Color("#fff3dd"))
