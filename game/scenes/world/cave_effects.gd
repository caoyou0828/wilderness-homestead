extends Node2D
## 只刷新视野内的地下湖、晶簇与浮尘。地形和矿脉仍由静态层绘制。
const ECHO_TIME := 12.0
const Art := preload("res://scenes/world/cave_art.gd")
var cave
var echo_left := 0.0
var _echo_total := ECHO_TIME
var _unlock_left := 0.0
var _origin := Vector2.ZERO
var _clock := 0.0
var _next_frame := 0.0
var _pools: Array[Vector2] = []
var _vents: Array[Vector2] = []
var _lamps: Array[Vector2] = []

func _ready() -> void:
	z_index = 1
	var ink := CanvasItemMaterial.new()
	ink.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = ink
	reset()

func reset() -> void:
	_clock = 0
	_next_frame = 0
	echo_left = 0
	_unlock_left = 0
	_pools.clear()
	_vents.clear()
	_lamps.clear()
	hide()
	set_process(false)

func enter() -> void:
	reset()
	for p: Vector2i in cave.layout.tiles:
		var h := posmod(hash(Vector3i(p.x,p.y,cave.depth)), 101)
		match cave.layout.tiles[p]:
			"lake":
				if h%4==0:
					_pools.append(cave.world.tile_to_world_center(p))
			"rift":
				if h%7==0:
					_vents.append(cave.world.tile_to_world_center(p))
			"floor":
				if Art.wall_detail(cave.layout,p,cave.active_id)=="mine_support":
					_lamps.append(cave.world.tile_to_world_center(p)-Vector2(0,35))
				if h%21==0 and not cave.layout.props.has(p):
					_vents.append(cave.world.tile_to_world_center(p))
	show()
	set_process(true)
	queue_redraw()

func refresh_water() -> void:
	_pools = _pools.filter(func(pos): return cave.layout.tiles.get(cave.world.world_to_tile(pos)) == "lake")
	queue_redraw()

func open_passage() -> void:
	_unlock_left = 1.2
	queue_redraw()

func resonate(at: Vector2, duration := ECHO_TIME) -> void:
	_origin = at
	_echo_total = maxf(echo_left, duration)
	echo_left = _echo_total
	queue_redraw()

func _process(dt: float) -> void:
	if not GameManager.in_game or GameManager.ui_modal_open or TimeManager.paused:
		return
	echo_left = maxf(0.0,echo_left-dt)
	_unlock_left = maxf(0.0,_unlock_left-dt)
	_clock += dt
	if _clock >= _next_frame:
		_next_frame = _clock+0.05
		queue_redraw()

func _glow(pos: Vector2, r: float, tint: Color) -> void:
	draw_texture_rect(ArtDB.get_glow(),Rect2(pos-Vector2.ONE*r, Vector2.ONE*r*2),false,tint)

func _twinkle(pos: Vector2, color: Color, phase: float) -> void:
	var r := 1.0 + 3.0*maxf(0.0,sin(phase))
	_glow(pos,10+r,color*Color(1,1,1,0.43))
	draw_line(pos-Vector2(r,0),pos+Vector2(r,0),Color(color,0.85),1)
	draw_line(pos-Vector2(0,r+1),pos+Vector2(0,r+1),Color(1,1,1,0.9),1)

func _draw() -> void:
	if not cave.active:
		return
	var view := (get_canvas_transform().affine_inverse() * get_viewport_rect()).grow(52)
	var tone: Color = Art.GEM[cave.active_id]
	var room = cave.layout
	for pos in _lamps:
		if view.has_point(pos):
			var r := 45.0+3.0*sin(_clock*7+pos.x*.21)
			_glow(pos,r,Color(1,.55,.19,.23))
			_glow(pos,14,Color(1,.88,.5,.54))
	for pos in _vents:
		if not view.has_point(pos):
			continue
		var phase := pos.x*0.017 + pos.y*0.13
		var u := fposmod(phase+_clock*(0.32 if cave.active_id==2 else 0.19),1.0)
		var at := pos+Vector2(7.0*sin(phase+_clock*1.7), 9.0-u*34)
		var alpha := sin(PI*u)
		_glow(at,8.0,Color(tone,0.22*alpha))
		draw_rect(Rect2(at.round(),Vector2.ONE*1.7), Color(tone,alpha*0.78))
	for pos in _pools:
		if not view.has_point(pos):
			continue
		var phase := _clock*0.72+pos.x*0.062+pos.y*0.023
		var u := fposmod(phase,1.0)
		var at := pos+Vector2(6*sin(phase),2*cos(phase*2))
		draw_set_transform(at,0,Vector2(1,0.42))
		draw_arc(Vector2.ZERO,1+12*u,0,TAU,18,Color(0.56,0.88,1,0.50*(1-u)),1.4)
		draw_set_transform(Vector2.ZERO)
		if sin(phase*0.5)>0.56:
			_twinkle(pos-Vector2(2,5),Color("#98eaff"),phase*4)
		elif int(pos.x+pos.y)%3==0:
			var fish := pos+Vector2(9*cos(phase),5*sin(phase))
			var dir := Vector2(-9*sin(phase),5*cos(phase)).normalized()
			var alpha := 0.29+0.15*sin(phase)
			draw_set_transform(fish,dir.angle())
			draw_line(Vector2(-3,0),Vector2(4,0),Color(.69,.96,1,alpha),2.6)
			draw_line(Vector2(-3,0),Vector2(-7,1.6*cos(phase*9)),Color(.78,.65,1,alpha),2)
			draw_set_transform(Vector2.ZERO)
	for p in room.fungi:
		if not cave.world.forage.available(p):
			continue
		var pos: Vector2 = cave.world.tile_to_world_center(p)
		if not view.has_point(pos):
			continue
		var phase := _clock*1.6 + pos.x*0.23
		_glow(pos,42+5*sin(phase),Color(.19,.96,.82,.21+.04*sin(phase)))
		var hero: Vector2 = cave.world.player.position
		var lured := 1.0-smoothstep(40,154,hero.distance_to(pos))
		var moth := pos.lerp(hero,0.55*lured)+Vector2(17*cos(phase),-24+9*sin(phase*1.3))
		var width := 1+2*absf(sin(phase*8.0))
		_glow(moth,7,Color("#7dfff685"))
		for s in [-1,1]:
			draw_line(moth,moth+Vector2(s*width,-2),Color("#bbfff5"),1.8)
	for p in room.geodes:
		if not room.props.has(p):
			continue
		var pos: Vector2 = cave.world.tile_to_world_center(p)-Vector2(0,14)
		if view.has_point(pos):
			var phase := _clock*3.3 + pos.x*0.07
			_glow(pos,56+sin(phase*.5)*5,Color(.28,.47,1,.12))
			_glow(pos,29+sin(phase)*4,Color(0.17,0.90,0.92,0.22))
			_twinkle(pos-Vector2(1,8),Art.AQUA,phase)
	for p in room.tasks:
		if not cave.state.done.has(str(p)):
			var pos: Vector2 = cave.world.tile_to_world_center(p)
			var color := Art.GOLD if room.tasks[p]=="gear" else Color("#ffb1f9")
			if room.tasks[p] == "chime":
				var index: int = room.bells.find(p)
				color = cave.Layout.CHIMES[index]
				if index == cave.next_bell():
					_glow(pos-Vector2(0,14),38,Color(color,0.44))
					_twinkle(pos-Vector2(0,41),color,_clock*5.0)
			draw_set_transform(pos+Vector2(0,6),0,Vector2(1,0.4))
			draw_arc(Vector2.ZERO,14+sin(_clock*3),0,TAU,18,Color(color,0.80),1.5)
			draw_set_transform(Vector2.ZERO)
	for p in [room.entry,room.gate]:
		if p == room.gate and not cave.state.open:
			continue
		var pos: Vector2 = cave.world.tile_to_world_center(p)
		var tint := Art.GOLD if p==room.gate else Art.AQUA
		if p == room.gate and room.modern and cave.depth < 10:
			Art.Passages.sparkle(self,pos,room.passage,_clock)
		if p == room.gate and _unlock_left > 0:
			var u := 1.0 - _unlock_left / 1.2
			for i in 12:
				var dir := Vector2.from_angle(TAU*i/12 + u*0.5)
				draw_line(pos+dir*(14+45*u),pos+dir*(24+50*u),Color(Art.GOLD,1.0-u),2.3)
			draw_arc(pos,14+80*u,0,TAU,40,Color(Art.GOLD,1.0-u),3.0)
		_glow(pos,38+5*sin(_clock*4),Color(tint,0.16))
		if p==room.gate and not cave.state.claimed:
			var tip := pos-Vector2(0,50+sin(_clock*4.0)*3)
			draw_polyline(PackedVector2Array([tip-Vector2(6,5),tip,tip+Vector2(6,-5)]),tint,2.4)
	if echo_left>0.0:
		_echo(view)

func _echo(view: Rect2) -> void:
	for i in 3:
		var u := (_echo_total-echo_left)*1.25-i*0.16
		if u>0 and u<1:
			draw_arc(_origin,u*380.0,0,TAU,72,Color(Art.AQUA,(1-u)*0.75),1+3*(1-u))
	for p in cave.layout.props:
		var id: String = cave.layout.props[p].type
		if not Art.ORE_TINT.has(id):
			continue
		var pos: Vector2 = cave.world.tile_to_world_center(p)
		if not view.has_point(pos):
			continue
		var ore: Color = Art.ORE_TINT[id]
		var fade := minf(echo_left,1.0)
		_glow(pos,30,Color(ore,0.24*fade))
		draw_set_transform(pos+Vector2(0,5),0,Vector2(1,0.48))
		draw_arc(Vector2.ZERO,16,0,TAU,18,Color(ore,0.9*fade),2.0)
		draw_set_transform(Vector2.ZERO)
		_twinkle(pos-Vector2(4,15),ore,_clock*5+pos.x)
