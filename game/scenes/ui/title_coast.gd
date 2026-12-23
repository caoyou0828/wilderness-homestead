extends Control
## 标题实时海景与世界相互独立。离开标题页时停止更新。
const Art:=preload("res://assets/title_art.gd")
const BASE:=Vector2(640,360)
var stage:=Node2D.new()
var sea:=ColorRect.new()
var sky:=Node2D.new()
var front:=Node2D.new()
var clouds:Array[Texture2D]=[]
var sunset:Texture2D
var islands:Texture2D
var point:Texture2D
var bridge:Texture2D
var lantern:Texture2D
var clock:=0.0
var ship:=Vector2(466,231)

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(stage)
	stage.add_child(sky)
	stage.add_child(sea)
	stage.add_child(front)
	sea.mouse_filter=Control.MOUSE_FILTER_IGNORE
	sea.position=Vector2(0,170)
	sea.size=Vector2(640,190)
	sea.material=ShaderMaterial.new()
	sea.material.shader=preload("res://scenes/ui/harbor_water.gdshader")
	resized.connect(_layout)
	visibility_changed.connect(_active)
	sky.draw.connect(_sky)
	front.draw.connect(_front)
	_layout()
	_active()

func _active() -> void:
	set_process(is_visible_in_tree())
	if is_visible_in_tree() and sunset==null:
		sunset=Art.new(640,171).sunset()
		islands=Art.new(640,180).headlands()
		point=Art.new(640,199).coast()
		bridge=Art.new(640,360).foreground()
		lantern=Art.new(24,44).lantern()
		for i in 3:
			clouds.append(Art.new(300,74).clouds(i))

func _layout() -> void:
	var zoom:=maxf(size.x/BASE.x,size.y/BASE.y)
	stage.scale=Vector2.ONE*maxf(zoom,.01)
	stage.position=((size-BASE*zoom)*.5).round()

func _process(dt:float) -> void:
	clock+=dt
	ship=Vector2(455+sin(clock*.31)*3.5,232+sin(clock*1.7)*1.75)
	sea.material.set_shader_parameter("boat",ship-Vector2(0,170))
	sea.material.set_shader_parameter("tide_time",clock)
	front.queue_redraw()
	sky.queue_redraw()

func _sky() -> void:
	if sunset==null:
		return
	sky.draw_texture(sunset,Vector2.ZERO)
	for i in 6:
		var a:=i%3
		var x:=fposmod(205+i*159+clock*(1.5+.83*a),940.0)-300
		var y:=float([4,53,81,28,41,100][i])
		sky.draw_texture(clouds[a],Vector2(x,y),Color(1,1,1,.71))
	sky.draw_texture(islands,Vector2.ZERO)
	for j in 6:
		var x:=fposmod(100+j*156-clock*(2.1+j*.16),940.0)-300
		var y:=143+sin(clock*.53+j)*3
		sky.draw_texture_rect(clouds[0],Rect2(x,y,312,38),false,Color(1.17,.89,1.55,.46))

func _front() -> void:
	if point==null:
		return
	front.draw_texture(point,Vector2.ZERO)
	var t:=clock
	for j in 3:
		var x:=fposmod(267+j*353-4*t,942.0)-300
		front.draw_texture_rect(clouds[1],Rect2(x,145+5*sin(t*.45+j),341,52),false,Color(1.1,1,1.55,.31))
	_glow(Vector2(562,96),56+4*sin(t*2.0),Color(1,.67,.29,.68))
	front.draw_set_transform(ship,0.016*sin(t*1.33))
	front.draw_texture(ArtDB.coast.ship,Vector2(-70,-102))
	front.draw_set_transform(Vector2.ZERO)
	for x in [-57,55]:
		_glow(ship+Vector2(x,-46),34,Color(.20,.95,1,.72))
		for i in 6:
			var p:=ship+Vector2(x+sin(t*3+i*2)*3,i*2+5)
			front.draw_rect(Rect2(p,Vector2(3+i%4,1)),Color(.54,.95,1,.55-.08*i))
	# 掠过云缝的鸥群，翼帧与位移分开。
	for i in 6:
		var a:=fposmod(145+t*11-i*12,748.0)-54
		var y:=79+sin(t*.67+i*.4)*7+i%3*7+8*sin(a*.049)
		var flap:=roundi(2.5*sin(t*5.1+i*.89))
		for side in [-1,1]:
			for j in 5:
				var b:=roundi((j*flap)/4.0-sin(j*.68)*1.4)
				front.draw_rect(Rect2(roundf(a)+side*j,y+b,1,2),Color("#503659"))
	front.draw_texture(bridge,Vector2.ZERO)
	var sway:=.077*sin(1.51*t)+.026*cos(2.79*t)
	front.draw_set_transform(Vector2(541,168),sway)
	front.draw_texture(lantern,Vector2(-12,0))
	front.draw_set_transform(Vector2.ZERO)
	_glow(Vector2(541,168)+Vector2(0,22).rotated(sway),64+3*sin(t*2.1),Color(1,.62,.15,.64))
	for i in 24:
		var p:=Vector2(416+fposmod(19*i+t*4,238),276+sin(i*2.3+t*.8)*33+i%5*9)
		front.draw_rect(Rect2(p,Vector2.ONE*(1+i%2)),Color(1,.84,.39,.48+.42*sin(t*2+i)))

func _glow(at:Vector2,width:float,c:Color) -> void:
	front.draw_texture_rect(ArtDB.get_glow(),Rect2(at-Vector2.ONE*width*.5,Vector2.ONE*width),false,c)
