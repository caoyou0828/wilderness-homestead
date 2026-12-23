extends RefCounted
## 下行设施的像素构件由静态层绘制，灯火、流光和旋转部件另在效果层刷新。
const GOLD := Color("#ffd175")
const CYAN := Color("#71edfa")
const PURPLE := Color("#e89bfe")
const Pixels:=preload("res://assets/cavern_art.gd")

static func draw_task(c, cell: Vector2i, p: Vector2) -> void:
	var kind: String = c.layout.tasks[cell]
	var done: bool = c.state.done.has(str(cell))
	var lamp := CYAN if done else PURPLE
	var variant:=int(done)
	if kind=="chime":
		variant=c.layout.bells.find(cell)
		lamp=c.Layout.CHIMES[variant]
		if done:
			lamp=lamp.darkened(.45)
	elif kind=="sluice" and not done:
		lamp=Color("#f17b58")
	c.draw_texture(Pixels.sprite(kind,variant,lamp),p-Vector2(24,38))

static func draw_station(c, p: Vector2) -> void:
	var dir := Vector2(c.layout.exit_dir)
	var side := dir.orthogonal()
	var progress := 0
	for cell in c.layout.tasks:
		if c.state.done.has(str(cell)):
			progress += 1
	match c.layout.passage:
		"cart":
			c.draw_set_transform(p+dir*100,dir.angle()+PI/2.0)
			c.draw_texture(Pixels.sprite("buffer"),Vector2(-38,-10))
			c.draw_set_transform(Vector2.ZERO)
			for i in 3:
				var at := p - dir*(54+i*40) + side*27
				var lit: bool = c.state.open or (c.layout.tasks.size() > 0 and (i+1)*c.layout.tasks.size() <= progress*3)
				var lamp:=CYAN if lit else Color("#ef5350")
				c.draw_texture(Pixels.sprite("signal",0,lamp),(at-Vector2(12,24)).round())
		"ferry":
			var upright:=int(dir.x==0)
			var offset:=Vector2(14,48) if upright else Vector2(40,22)
			for s in [-1,1]:
				c.draw_texture(Pixels.sprite("moor",upright),p+side*38*s-offset)
		"portal":
			var glow := GOLD if c.state.open else PURPLE
			var lit:=12 if c.state.open else floori(progress*12.0/maxi(1,c.layout.tasks.size()))
			c.draw_texture(Pixels.sprite("portal_floor",lit,glow),p-Vector2(80,56))

static func draw_gate(c:Node2D,p:Vector2,kind:String,opened:bool) -> void:
	var lamp:=GOLD if opened else Color("#c478a9")
	var variant:=["shaft","cart","ferry","portal"].find(kind)
	c.draw_texture(Pixels.sprite("gate",variant+(4 if opened else 0),lamp),p-Vector2(38,48))

static func sparkle(c: Node2D, p: Vector2, kind: String, time: float) -> void:
	match kind:
		"portal":
			for i in 3:
				var phase := time * 1.9 + i * TAU / 3.0
				var center := p + Vector2(0,-16)
				c.draw_arc(center,9.0 + 2.0 * sin(time*3), phase, phase + 1.25, 9, GOLD, 1.6)
				c.draw_circle(center + Vector2.from_angle(phase) * 6, 1.6, CYAN)
		"ferry":
			for i in 4:
				var t := fposmod(time*0.8+i*0.25,1.0)
				var a := p + Vector2((27+4*t)*(-1 if i%2 else 1),-14+33*t)
				c.draw_line(a,a+Vector2(0,5),Color(CYAN,sin(PI*t)),1.6)
		"cart", "shaft":
			for i in 6:
				var t := fposmod(time+i/6.0,1.0)
				var spark := Vector2((15+5*t)*(-1 if i%2 else 1), 6-23*t)
				c.draw_rect(Rect2((p+spark).round(),Vector2(2,2)),Color(GOLD,1.0-t))
