extends RefCounted
const GEM := [Color("#7af6ec"),Color("#7ec9ff"),Color("#ff9869")]
const AQUA := Color("#7affee")
const GOLD := Color("#ffce61")
const INK := Color("#130f22")

static func _gem(c: Node2D,p: Vector2,tint: Color,s:=1.0) -> void:
	var points := PackedVector2Array()
	for off in [Vector2(0,-18),Vector2(6,-10),Vector2(4,0),Vector2(-4,0),Vector2(-6,-10)]:
		points.append(p+off*s)
	c.draw_polygon(points,PackedColorArray([Color.WHITE,tint,tint.darkened(0.4),tint.darkened(0.65),tint]))
	c.draw_line(points[0],p-Vector2(2,6)*s,tint.lightened(0.6),2)

static func mouth(c: Node2D,id: int) -> void:
	var tint: Color=GEM[id]
	for y in 3:
		for x in range(-1,2):
			if y==0 and x!=0:
				continue
			c.draw_texture(ArtDB.valley["crag_%d"%((x+y+3)%6)],Vector2(x*28-16,y*19-57),Color("#958aa9"))
	c.draw_rect(Rect2(-18,-28,36,38),INK)
	for x in [-24,16]:
		c.draw_rect(Rect2(x,-29,8,41),Color("#36212c"))
		c.draw_rect(Rect2(x+2,-26,4,36),Color("#a56240"))
		for y in [-21,1]:
			c.draw_rect(Rect2(x-1,y,10,5),Color("#625a6b"))
			c.draw_rect(Rect2(x,y,9,1),Color("#d3b497"))
		_gem(c,Vector2(x+4,-28),tint,0.7)
	c.draw_rect(Rect2(-30,-33,60,10),Color("#432639"))
	c.draw_rect(Rect2(-29,-32,58,5),Color("#bc8251"))
	_gem(c,Vector2(0,-23),tint)
	for y in range(-9,18,6):
		c.draw_rect(Rect2(-13,y,26,3),Color("#795142"))
	for x in [-8,8]:
		c.draw_line(Vector2(x,-11),Vector2(x*1.6,19),Color("#b1a09a"),2)
		_gem(c,Vector2(x*4,12),tint,0.85)

static func illuminate(c) -> void:
	var points := [c.layout.entry,c.layout.gate]
	points.append_array(c.layout.tasks.keys())
	for p in points:
		var lamp := PointLight2D.new()
		lamp.texture=ArtDB.get_light_texture()
		lamp.position=c.world.tile_to_world_center(p)
		lamp.texture_scale=1.8
		lamp.energy=0.55
		lamp.color=GOLD if p==c.layout.gate else AQUA if p==c.layout.entry else Color("#dc9bff")
		c.actors.add_child(lamp)

static func _ladder(c: Node2D,p: Vector2,up: bool) -> void:
	var tint := AQUA if up else GOLD
	c.draw_rect(Rect2(p-Vector2(16,14),Vector2(32,28)),INK)
	c.draw_rect(Rect2(p-Vector2(16,14),Vector2(32,28)),tint,false,2)
	for x in [-9,9]:
		c.draw_rect(Rect2(p+Vector2(x-2,-18),Vector2(4,31)),Color("#af7556"))
	for y in range(-15,13,6):
		c.draw_rect(Rect2(p+Vector2(-9,y),Vector2(18,3)),Color("#e3b27a"))
	var tip := p+Vector2(0,-35 if up else -22)
	for x in [-7,7]:
		c.draw_line(tip,tip+Vector2(x,7 if up else -7),tint,4)

static func terrain(c: Node2D,room,id: int) -> void:
	var tint: Color=GEM[id]
	c.draw_rect(Rect2(-3000,-3000,9000,9000),Color("#0d0a18"))
	for y in room.width:
		for x in room.width:
			var cell := Vector2i(x,y)
			var p := Vector2(cell)*32
			var h := posmod(hash(Vector3i(x,y,room.theme)),2400)
			var kind=room.tiles.get(cell)
			if kind==null:
				var foot: bool=room.tiles.has(cell+Vector2i.DOWN)
				if foot or room.tiles.has(cell+Vector2i.LEFT) or room.tiles.has(cell+Vector2i.RIGHT) or room.tiles.has(cell+Vector2i.UP):
					c.draw_texture(ArtDB.valley["shale_%d"%(h%6)],p,Color("#392e4d"))
				continue
			if kind=="rift":
				c.draw_rect(Rect2(p,Vector2.ONE*32),INK)
				if h%4==0:
					c.draw_circle(p+Vector2(h%30,h%21),1,tint)
				continue
			if kind=="lake":
				c.draw_texture(ArtDB.valley["stream_%d"%(h%8)],p,Color("#74acd4"))
				continue
			c.draw_texture(ArtDB.valley["shale_%d"%(h%6)],p,Color("#9589a3").lerp(tint,0.11))
			if room.tiles.get(cell+Vector2i.UP)!="floor":
				c.draw_rect(Rect2(p,Vector2(32,6)),Color(0.1,0.05,0.16,0.35))
			if room.theme==6 and x==room.width/2:
				for dy in [5,20]:
					c.draw_rect(Rect2(p+Vector2(1,dy),Vector2(30,6)),Color("#805343"))
				for dx in [6,23]:
					c.draw_rect(Rect2(p+Vector2(dx,0),Vector2(3,32)),Color("#bfa694"))
			if h%13==0:
				for i in 3:
					var at := p+Vector2((h*i+4)%27,(h+i*7)%26)
					c.draw_rect(Rect2(at,Vector2(3+i,2)),Color("#514760"))
					c.draw_rect(Rect2(at,Vector2(2+i,1)),Color("#9d91ac"))
			if room.theme in [8,9] and h%7==0:
				c.draw_rect(Rect2(p+Vector2.ONE*3,Vector2.ONE*26),Color("#665676"),false,2)
	# 按边缘方向叠加岩片，打散格子轮廓。暗沟和水面同样保留岸线。
	for cell in room.tiles:
		if room.tiles[cell]!="floor":
			continue
		for d in room.DIRS:
			var other: Vector2i=cell+d
			if room.tiles.get(other)=="floor":
				continue
			var n := Vector2(d)
			var tangent := n.orthogonal()
			var center := Vector2(cell)*32+Vector2.ONE*16+n*16
			var h := posmod(hash(Vector3i(cell.x,cell.y,room.theme+int(n.x+n.y*2))),7777)
			var wall: bool=not room.tiles.has(other)
			var rock := Color("#5b516d") if wall else Color("#817997")
			if n==Vector2.DOWN:
				rock=rock.darkened(0.4)
			for i in 5:
				var height := (13+(h%14) if wall else 3+h%5)
				var base := center+tangent*(i*7-14)-n*(h%5)
				var a := base-tangent*5
				var b := base+tangent*5
				var peak := base+n*height
				var points := PackedVector2Array([a,b,b+n*height*0.65,peak,a+n*height*0.85])
				c.draw_colored_polygon(points,rock.darkened((h%5)*0.07))
				c.draw_line(a,b,rock.lightened(0.18),2)
				c.draw_line(a+n*2,a+n*height*0.7,INK,1)
				h=(h*37+19)%7777
			if wall and n==Vector2.UP and h%5==0:
				_gem(c,center,tint,1.25)
				_gem(c,center+Vector2(-7,0),tint,0.72)

static func paint(c) -> void:
	var room=c.layout
	for cell in room.props:
		var pos: Vector2=c.world.tile_to_world_center(cell)
		var texture := ArtDB.get_prop_texture(room.props[cell].type)
		c.draw_texture(texture,pos-Vector2(texture.get_width()*0.5,texture.get_height()-12))
	for cell in room.tasks:
		var pos: Vector2=c.world.tile_to_world_center(cell)
		if c.state.done.has(str(cell)):
			c.draw_circle(pos,5,AQUA.darkened(0.5))
			continue
		match room.tasks[cell]:
			"shard":
				_gem(c,pos,Color("#ff88ff"),1.6)
			"rune":
				c.draw_rect(Rect2(pos-Vector2(11,21),Vector2(22,32)),INK)
				c.draw_rect(Rect2(pos-Vector2(9,19),Vector2(18,28)),Color("#755688"))
				_gem(c,pos+Vector2(0,4),Color("#ff96ff"))
			"gear":
				for i in 8:
					var d := Vector2.RIGHT.rotated(i*PI/4)
					c.draw_line(pos+d*6,pos+d*14,GOLD,5)
				c.draw_arc(pos,8,0,TAU,16,GOLD,5)
	_ladder(c,c.world.tile_to_world_center(room.entry),true)
	var gate: Vector2=c.world.tile_to_world_center(room.gate)
	if c.depth==10:
		var seal := AQUA if c.state.open else Color("#c598ff")
		c.draw_circle(gate,78,Color(0.12,0.08,0.19,0.45))
		for radius in [32,61,68,78]:
			c.draw_arc(gate,radius,0,TAU,12,seal.darkened(0.35),2)
		for i in 12:
			var d := Vector2.RIGHT.rotated(i*PI/6)
			var a := gate+d*51
			c.draw_line(a-d.orthogonal()*5,gate+d*38,seal,1.5)
			c.draw_line(a+d.orthogonal()*5,gate+d*38,seal,1.5)
			c.draw_circle(gate+d*65,3,seal)
			if i%3==0:
				var pillar := gate+d*77
				c.draw_circle(pillar,11,INK)
				c.draw_circle(pillar,8,seal.darkened(0.5))
				_gem(c,pillar,seal,1.5)
		c.draw_rect(Rect2(gate-Vector2(19,15),Vector2(38,30)),INK)
		c.draw_rect(Rect2(gate-Vector2(17,13),Vector2(34,26)),Color("#8f4957"))
		for y in [-12,-3,10]:
			c.draw_rect(Rect2(gate+Vector2(-17,y),Vector2(34,3)),GOLD)
		for x in [-16,12]:
			c.draw_rect(Rect2(gate+Vector2(x,-13),Vector2(4,26)),GOLD)
		if c.state.claimed:
			c.draw_rect(Rect2(gate-Vector2(15,11),Vector2(30,10)),INK)
		else:
			c.draw_rect(Rect2(gate-Vector2(6,6),Vector2(12,12)),INK)
			_gem(c,gate+Vector2(0,5),seal,0.6)
	elif c.state.open:
		_ladder(c,gate,false)
	elif "dig" not in room.quests:
		c.draw_arc(gate,17,0,TAU,8,Color("#ce749e"),3)
		_gem(c,gate+Vector2(0,6),Color("#ce749e"))

static func minimap(canvas: Control,c) -> void:
	var scale_px: Vector2 = canvas.size/c.layout.width
	for p in c.layout.tiles:
		var tint: Color={"floor":Color("#615777"),"lake":Color("#285685"),"rift":INK}[c.layout.tiles[p]]
		canvas.draw_rect(Rect2(Vector2(p)*scale_px,scale_px+Vector2.ONE*0.5),tint)
	for p in c.layout.tasks:
		if not c.state.done.has(str(p)):
			canvas.draw_circle((Vector2(p)+Vector2.ONE*0.5)*scale_px,3,Color("#fe8eff"))
	for mob in c.monsters:
		canvas.draw_circle(mob.position/32*scale_px,2,Color("#ff674f"))
	canvas.draw_circle((Vector2(c.layout.entry)+Vector2.ONE*0.5)*scale_px,4,AQUA)
	if c.state.open:
		canvas.draw_circle((Vector2(c.layout.gate)+Vector2.ONE*0.5)*scale_px,4,GOLD)
	canvas.draw_circle(c.world.player.position/32*scale_px,3,Color.WHITE)
