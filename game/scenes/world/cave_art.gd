extends RefCounted
const Passages := preload("res://scenes/world/cave_passages.gd")
const GEM := [Color("#7af6ec"),Color("#7ec9ff"),Color("#ff9869")]
const AQUA := Color("#7affee")
const GOLD := Color("#ffce61")
const INK := Color("#130f22")
const ORE_TINT := {"copper_vein":Color("#7af1c6"),"iron_vein":Color("#ffab76"),"gold_vein":GOLD,"diamond_vein":Color("#84e9ff")}
const FLOOR := [Color("#a29a9e"),Color("#819abb"),Color("#b58185")]
const FACE := [Color("#63576d"),Color("#48597b"),Color("#81505a")]
const POOL := [Color("#76bfb0"),Color("#69b8e5"),Color("#998ad3")]

const Pixels:=preload("res://assets/cavern_art.gd")

static func _gem(c:Node2D,p:Vector2,tint:Color,s:=1.0) -> void:
	var tex:=Pixels.sprite("gem",0,tint)
	c.draw_texture_rect(tex,Rect2((p-Vector2(8,22)*s).round(),(Vector2(18,26)*s).round()),false)

static func mouth(c: Node2D,id: int) -> void:
	var tint: Color=GEM[id]
	for y in 3:
		for x in range(-1,2):
			if y==0 and x!=0:
				continue
			c.draw_texture(ArtDB.valley["crag_%d"%((x+y+3)%6)],Vector2(x*28-16,y*19-57),Color("#958aa9"))
	c.draw_texture(Pixels.sprite("mouth",0,tint),Vector2(-48,-58))

static func illuminate(c) -> void:
	var points := [c.layout.entry,c.layout.gate]
	points.append_array(c.layout.tasks.keys())
	for p in points:
		if c.layout.tasks.has(p) and c.state.done.has(str(p)):
			continue
		var lamp := PointLight2D.new()
		lamp.texture=ArtDB.get_light_texture()
		lamp.position=c.world.tile_to_world_center(p)
		lamp.texture_scale=1.8
		lamp.energy=0.55
		lamp.color=GOLD if p==c.layout.gate else AQUA if p==c.layout.entry else Color("#dc9bff")
		if p == c.layout.gate:
			c.gate_lamp = lamp
			lamp.enabled = c.state.open or "dig" not in c.layout.quests
		elif c.layout.tasks.has(p):
			c.task_lamps[p] = lamp
		c.actors.add_child(lamp)

static func _ladder(c: Node2D,p: Vector2,up: bool) -> void:
	c.draw_texture(Pixels.sprite("ladder",int(up),AQUA if up else GOLD),p-Vector2(24,40))

# 墙面装饰仅占岩壁。细窄隔墙不放大件，给下面的机关、蘑菇和矿石留空。
static func wall_detail(room, cell: Vector2i, id: int) -> String:
	if room.tiles.has(cell+Vector2i.UP) or room.tiles.get(cell)!="floor":
		return ""
	var roll := posmod(hash(Vector3i(cell.x,cell.y,room.theme+89)),100)
	if room.tiles.has(cell+Vector2i.UP*2):
		return "basalt" if roll<27 else ""
	if room.theme in [8,9] and roll<48:
		return "ruin_pillar"
	if cell.x%3==1 and (room.theme==6 or roll<23):
		return "mine_support"
	if room.theme==6 and cell.x%3==0 and roll<42:
		return "mine_cart"
	if (id==1 or room.theme in [3,4,7]) and roll<50:
		return "cave_fern"
	if roll<(66 if id==2 else 36):
		return "basalt"
	return ""

static func _track(c:Node2D,p:Vector2,across:bool,texture:Texture2D) -> void:
	c.draw_set_transform(p+Vector2.ONE*16,PI/2.0 if across else 0.0)
	c.draw_texture(texture,Vector2(-16,-16))
	c.draw_set_transform(Vector2.ZERO)

static func _span(c:Node2D,room,cell:Vector2i,p:Vector2,h:int) -> void:
	var across:bool=room.bridges[cell]
	var side:=Vector2i.DOWN if across else Vector2i.RIGHT
	var variant:=(h%4)*4
	if room.tiles.get(cell-side)!="floor":
		variant+=1
	if room.tiles.get(cell+side)!="floor":
		variant+=2
	_track(c,p,across,Pixels.sprite("span",variant))

static func _floor_detail(c:Node2D,p:Vector2,h:int,tint:Color,theme:int) -> void:
	if theme in [8,9] and h%5<2:
		c.draw_texture(Pixels.sprite("slab",int(h%3!=0)),p)
	elif h%9==0:
		c.draw_texture(Pixels.sprite("fracture",0,tint),p)
	elif h%7==0:
		c.draw_texture(Pixels.sprite("gravel",h%8),p)

static func terrain(c: Node2D,room,id: int) -> void:
	var tint: Color=GEM[id]
	var stone: Color=FLOOR[id]
	var across: bool=room.entry.y==room.width/2
	var strata:=FastNoiseLite.new()
	strata.seed=room.theme+id*101
	strata.frequency=.077
	c.draw_rect(Rect2(-3000,-3000,9000,9000),Color("#0d0a18"))
	for y in room.width:
		for x in room.width:
			var cell := Vector2i(x,y)
			var p := Vector2(cell)*32
			var h := posmod(hash(Vector3i(x,y,room.theme)),2400)
			var kind=room.tiles.get(cell)
			if kind==null:
				continue
			if kind=="rift":
				c.draw_texture(Pixels.sprite("rift",h%8,tint),p)
				continue
			if kind=="lake":
				var water:Color=POOL[id].darkened(.15)
				c.draw_texture(ArtDB.valley["stream_%d"%(h%8)],p,water)
				continue
			var band:=strata.get_noise_2d(x,y)
			var ground:=stone.lerp(tint,clampf(.075+band*.28,0,.29))
			c.draw_texture(ArtDB.valley["shale_%d"%(h%6)],p,ground.darkened(maxf(0,-band)*.25))
			if room.tiles.get(cell+Vector2i.UP)!="floor":
				c.draw_rect(Rect2(p,Vector2(32,6)),Color(0.1,0.05,0.16,0.35))
			if room.bridges.has(cell):
				_span(c,room,cell,p,h)
			elif room.passage == "cart" and room.apron.has(cell) and (cell.x == room.gate.x if room.exit_dir.x == 0 else cell.y == room.gate.y):
				_track(c,p,room.exit_dir.x!=0,Pixels.sprite("rail",h%4))
			elif room.theme==6 and room.passage != "cart" and (y if across else x)==room.width/2:
				_track(c,p,across,Pixels.sprite("rail",h%4))
			elif room.habitats.has(cell):
				c.draw_texture(Pixels.sprite(room.habitats[cell],h%8),p)
			else:
				_floor_detail(c,p,h,tint,room.theme)
	# 按边缘方向叠加岩片，打散格子轮廓。暗沟和水面同样保留岸线。
	for cell in room.tiles:
		var floor_tile:bool=room.tiles[cell]=="floor"
		if not floor_tile and room.tiles[cell]!="lake":
			continue
		for d in room.DIRS:
			var other: Vector2i=cell+d
			var wall:bool=not room.tiles.has(other)
			if room.tiles.get(other)=="floor" or (not floor_tile and not wall):
				continue
			var n := Vector2(d)
			var center := Vector2(cell)*32+Vector2.ONE*16+n*16
			var h := posmod(hash(Vector3i(cell.x,cell.y,room.theme+int(n.x+n.y*2))),7777)
			if room.tiles.get(other)=="lake":
				c.draw_set_transform(center,n.angle()+PI/2)
				c.draw_texture(Pixels.sprite("ripple",h%8,POOL[id]),Vector2(-16,-32))
				c.draw_set_transform(Vector2.ZERO)
			# 岸边的栈桥自带木梁和铜钉，避免让岩片盖住护栏。
			if not wall and room.bridges.has(cell):
				continue
			var rock: Color = FACE[id] if wall else Color("#817997").lerp(tint,0.21)
			if not floor_tile:
				rock=rock.lerp(POOL[id],.18).darkened(.27)
			if n==Vector2.DOWN:
				rock=rock.darkened(0.4)
			c.draw_set_transform(center,n.angle()+PI/2)
			c.draw_texture(Pixels.sprite("rock",h%8+(0 if wall else 8),rock),Vector2(-20,-30))
			c.draw_set_transform(Vector2.ZERO)
			if floor_tile and wall and n==Vector2.UP:
				var key:=wall_detail(room,cell,id)
				if not key.is_empty():
					var tex: Texture2D=ArtDB.expedition[key]
					var offset:=10 if key=="cave_fern" else 2
					c.draw_texture(tex,center-Vector2(tex.get_width()*.5,tex.get_height()-offset))
				elif h%5==0 or room.theme==7:
					_gem(c,center,tint.darkened(.23),1.25)
					_gem(c,center+Vector2(-7,0),tint.darkened(.23),0.72)

static func paint(c) -> void:
	var room=c.layout
	for cell in room.props:
		var pos: Vector2=c.world.tile_to_world_center(cell)
		var texture := ArtDB.get_prop_texture(room.props[cell].type)
		c.draw_texture(texture,pos-Vector2(texture.get_width()*0.5,texture.get_height()-12))
		if room.geodes.has(cell):
			c.draw_texture(ArtDB.expedition.echo_cluster,pos-Vector2(16,26))
		var health: float = float(room.props[cell].hp) / room.props[cell].max_hp
		if health < 1.0:
			c.draw_texture(Pixels.sprite("damage"),pos-Vector2(16,16))
			c.draw_rect(Rect2(pos-Vector2(11,24),Vector2(22,4)),INK)
			c.draw_rect(Rect2(pos-Vector2(10,23),Vector2(20*health,2)),GOLD)
	for cell in room.tasks:
		var pos: Vector2=c.world.tile_to_world_center(cell)
		if room.tasks[cell] in ["chime","switch","sluice"]:
			Passages.draw_task(c,cell,pos)
			continue
		if c.state.done.has(str(cell)):
			c.draw_texture(Pixels.sprite("resolved"),pos-Vector2(16,16))
			continue
		match room.tasks[cell]:
			"shard":
				_gem(c,pos,Color("#ff88ff"),1.6)
			"rune","gear":
				c.draw_texture(Pixels.sprite(room.tasks[cell],0,Color("#ff96ff")),pos-Vector2(24,36))
	_ladder(c,c.world.tile_to_world_center(room.entry),true)
	var gate: Vector2=c.world.tile_to_world_center(room.gate)
	if c.depth==10:
		var seal := AQUA if c.state.open else Color("#c598ff")
		var phase:=2 if c.state.claimed else int(c.state.open)
		c.draw_texture(Pixels.sprite("seal",phase,seal),gate-Vector2(96,116))
	elif room.modern and (c.state.open or "dig" not in room.quests):
		Passages.draw_station(c,gate)
		Passages.draw_gate(c,gate,room.passage,c.state.open)
	elif c.state.open:
		_ladder(c,gate,false)
	elif "dig" not in room.quests:
		c.draw_texture(Pixels.sprite("lock",0,Color("#ce749e")),gate-Vector2(22,22))

static func minimap_terrain(canvas: Control,c) -> void:
	var scale_px: Vector2 = canvas.size/c.layout.width
	for p in c.layout.tiles:
		var tint: Color={"floor":Color("#615777"),"lake":Color("#285685"),"rift":INK}[c.layout.tiles[p]]
		if c.layout.bridges.has(p):
			tint = Color("#b48154")
		elif c.layout.habitats.get(p)=="moss":
			tint = Color("#406866")
		canvas.draw_rect(Rect2(Vector2(p)*scale_px,scale_px+Vector2.ONE*0.5),tint)

static func minimap_markers(canvas: Control,c) -> void:
	var scale_px: Vector2 = canvas.size/c.layout.width
	c.world.forage.minimap(canvas,scale_px)
	for p in c.layout.geodes:
		if c.layout.props.has(p):
			canvas.draw_arc((Vector2(p)+Vector2.ONE*0.5)*scale_px,2.8,0.0,TAU,4,AQUA,1.3)
	if c.effects.echo_left > 0:
		for p in c.layout.props:
			var ore: String=c.layout.props[p].type
			if ore in ORE_TINT:
				var point := (Vector2(p)+Vector2.ONE*0.5)*scale_px
				canvas.draw_circle(point,2.75,INK)
				canvas.draw_circle(point,1.95,ORE_TINT[ore])
	for p in c.layout.tasks:
		if not c.state.done.has(str(p)):
			var center := (Vector2(p)+Vector2.ONE*0.5)*scale_px
			var index: int = c.layout.bells.find(p)
			var tint: Color = c.Layout.CHIMES[index] if index>=0 else Color("#fe8eff")
			canvas.draw_circle(center,3.8,INK)
			canvas.draw_circle(center,2.8,tint)
			if index>=0 and index==c.next_bell():
				canvas.draw_arc(center,5.0,0,TAU,16,Color.WHITE,1.3)
	for mob in c.monsters:
		var boss: bool = mob.creature_id=="abyss_warden"
		var loc: Vector2 = mob.position/32*scale_px
		if boss:
			canvas.draw_arc(loc,5,0,TAU,4,GOLD,1.6)
		canvas.draw_circle(loc,3 if boss else 2,Color("#ff674f"))
	canvas.draw_circle((Vector2(c.layout.entry)+Vector2.ONE*0.5)*scale_px,4,AQUA)
	if c.state.open:
		var goal := (Vector2(c.layout.gate)+Vector2.ONE*0.5)*scale_px
		canvas.draw_circle(goal,5,INK)
		canvas.draw_circle(goal,4,GOLD)
	elif c.layout.modern and "dig" not in c.layout.quests:
		canvas.draw_arc((Vector2(c.layout.gate)+Vector2.ONE*0.5)*scale_px,4,0,TAU,4,Color("#e4ae75"),1.5)
	canvas.draw_circle(c.world.player.position/32*scale_px,3,Color.WHITE)
