extends Node2D
## Camera-local presentation only. No physics bodies, global random rolls, or save data.
## The ground layer sits under the Y-sorted world. Mist, rain and fireflies sit above it.
const TILE := WorldGenerator.TILE_SIZE
const CHUNK_PX := WorldGenerator.CHUNK_SIZE * TILE
const WATER_FPS := 16.0
const WIND_RATE := 1.7
var world
var sky := Node2D.new()
var gulls := Node2D.new()
var landing := Sprite2D.new()
var _perches:Array[Vector2]=[]
var _jellies := Node2D.new()
var reflections := Node2D.new()
var mist := ColorRect.new()
var ship := preload("res://scenes/world/merchant_ship.gd").new()
const VoyageArt := preload("res://scenes/ui/voyage_art.gd")
var skiff := Node2D.new()
var elapsed := 0.0
var _frame := -1
var _view: Rect2
var _tracks: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _drift: Array[Vector4] = []
var _critters: Array[Vector3] = []

func setup(owner_world: Node2D) -> void:
	world = owner_world
	z_index = -8
	reflections.name = "Reflections"
	reflections.z_as_relative = false
	reflections.z_index = 2
	var water_mat := ShaderMaterial.new()
	water_mat.shader = preload("res://scenes/world/water_surface.gdshader")
	reflections.material = water_mat
	reflections.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(reflections)
	reflections.draw.connect(_draw_reflections)
	landing.name="MoonLanding"
	landing.centered=false
	add_child(landing)
	gulls.name="Gulls"
	gulls.draw.connect(_draw_gulls)
	add_child(gulls)
	sky.name = "Sky"
	sky.z_as_relative = false
	sky.z_index = 9
	add_child(sky)
	sky.draw.connect(_draw_sky)
	var unlit := CanvasItemMaterial.new()
	unlit.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	sky.material = unlit
	# 水母自发光，仍在钓线、鱼漂和角色的下面。
	_jellies.material = unlit
	_jellies.z_index = 1
	_jellies.draw.connect(_draw_jellies)
	add_child(_jellies)
	mist.name = "LightAndMist"
	mist.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mist.z_as_relative = false
	mist.z_index = 7
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scenes/world/sunlight.gdshader")
	mist.material = mat
	add_child(mist)
	ship.z_as_relative = false
	ship.z_index = 3
	add_child(ship)
	skiff.name = "HarborSkiff"
	skiff.z_as_relative = false
	skiff.z_index = 2
	skiff.position = (Vector2(WorldGenerator.Island.DOCK) + Vector2(1.95,1.3)) * TILE
	skiff.draw.connect(func():
		VoyageArt.boat(skiff,Vector2.ZERO,elapsed,world.voyage.trips > 0,world.voyage.golden_sail())
	)
	add_child(skiff)

func setup_coast(generator: WorldGenerator) -> void:
	reflections.material.set_shader_parameter("pool_center",world.rivers.pool_center())
	landing.visible=generator.island!=null
	if landing.visible:
		if landing.texture==null:
			landing.texture=preload("res://assets/landing_art.gd").new(168,296).paint()
		landing.position=Vector2(generator.shop_anchor-Vector2i.ONE)*TILE-Vector2(20,24)
	ship.hide()
	skiff.hide()
	var mat := mist.material as ShaderMaterial
	mat.set_shader_parameter("island", generator.island != null)
	if generator.island != null:
		mat.set_shader_parameter("coast_map", ImageTexture.create_from_image(generator.island.fog))
		mat.set_shader_parameter("world_width", float(generator.size*TILE))

func reset(seed_value: int) -> void:
	elapsed = 0.0
	_frame = -1
	_rng.seed = seed_value ^ 7247
	_drift.clear()
	_tracks.clear()
	_critters.clear()
	for i in 240:
		_drift.append(Vector4(_rng.randf(), _rng.randf(), _rng.randf_range(0.65,1.25), _rng.randf() * TAU))
	for i in 26:
		_critters.append(Vector3(_rng.randf(), _rng.randf(), _rng.randf() * TAU))

func tick(delta: float) -> void:
	visible = not world.in_interior
	if not visible:
		return
	for i in range(_tracks.size()-1, -1, -1):
		var sandy: bool = _tracks[i].sand
		if elapsed - float(_tracks[i].time) > (5.0 if sandy else 10.0) or (not sandy and TimeManager.get_season() != "winter"):
			_tracks.remove_at(i)
	elapsed += delta
	# 位移按显示帧更新；翅膀和水面像素序列仍跟随低帧节拍。
	var canvas := get_canvas_transform().affine_inverse()
	_view = (canvas * get_viewport_rect()).grow(60.0)
	mist.position = _view.position
	mist.size = _view.size
	sky.queue_redraw()
	gulls.queue_redraw()
	if _jellies.visible:
		_jellies.queue_redraw()
	if world.generator.island!=null:
		ship.update_voyage(_view,elapsed)
	var frame := floori(elapsed * WATER_FPS)
	if frame == _frame:
		return
	_frame = frame
	_perches.clear()
	if world.generator.island != null:
		skiff.visible = world.voyage.entries.has("hull") and _view.grow(50).has_point(skiff.position)
		if skiff.visible:
			skiff.queue_redraw()
		var tide := WorldGenerator.Shore.tide_height()
		for chunk: ChunkTerrain in world._active_terrains.values():
			if chunk.has_surf and _view.intersects(Rect2(chunk.position,Vector2.ONE*CHUNK_PX)):
				chunk.river.material.set_shader_parameter("tide",tide)
			if not TimeManager.is_night():
				for perch in chunk.gull_perches:
					if _view.has_point(perch):
						_perches.append(perch)
	var mat := mist.material as ShaderMaterial
	var t := TimeManager.time_of_day
	var wet := TimeManager.is_wet_weather()
	var darkness := TimeManager.night_weight()
	var fog := maxf(1.0 - smoothstep(0.035, 0.145, t), smoothstep(0.96, 1.0, t))
	var gold := maxf(1.0 - smoothstep(0.015, 0.10, t), smoothstep(0.48, 0.60, t) * (1.0 - darkness))
	var water_mat := reflections.material as ShaderMaterial
	water_mat.set_shader_parameter("moment", elapsed)
	water_mat.set_shader_parameter("zoom", get_canvas_transform().get_scale().x)
	water_mat.set_shader_parameter("daylight", 1.0-darkness)
	water_mat.set_shader_parameter("storm", 1.0 if wet else 0.0)
	water_mat.set_shader_parameter("dusk", gold)
	reflections.queue_redraw()
	mat.set_shader_parameter("moment", elapsed)
	mat.set_shader_parameter("mist_strength", (0.14 if wet else 0.0) + fog * 0.36)
	mat.set_shader_parameter("sun_strength", 0.0 if wet else (0.07 * (1.0 - darkness) + gold * 0.21))
	mat.set_shader_parameter("warmth", gold)
	mat.set_shader_parameter("darkness", darkness)
	mat.set_shader_parameter("sun_side", clampf(1.0 - 3.2*t,-1.0,1.0))
	queue_redraw()
	_jellies.visible = TimeManager.is_night() and world.generator.island != null

func add_track(pos: Vector2, direction: Vector2, foot: int) -> void:
	if not visible:
		return
	var tile: Vector2i = world.world_to_tile(pos)
	var ground: String = world.get_tile_type(tile.x,tile.y)
	if ground != "sand" and (TimeManager.get_season() != "winter" or ground not in ["grass","forest_floor","savanna_grass"]):
		return
	if _tracks.size() == 56:
		_tracks.pop_front()
	_tracks.append({"pos":pos+direction.orthogonal()*foot*2.5, "time":elapsed, "angle":direction.angle()+PI*0.5,
		"sand":ground=="sand", "wet":ground=="sand" and world.rivers.depth(pos)>-16.0})

func _draw() -> void:
	if _frame < 0 or not visible or world == null:
		return
	var season := TimeManager.get_season()
	for chunk: ChunkTerrain in world._active_terrains.values():
		if not _view.intersects(Rect2(chunk.position, Vector2.ONE * CHUNK_PX)):
			continue
		for water in chunk.waters:
			if _view.has_point(water.pos):
				_draw_water(water, season)
		for center in chunk.shoals:
			if _view.has_point(center) and world.fishery.visible_school(world.world_to_tile(center)):
				_draw_shoal(center)
		if TimeManager.is_raining():
			for p in chunk.puddles:
				draw_texture(ArtDB.valley.puddle, p-Vector2(19,7))
				var ripple := posmod(_frame/2 + hash(p), 24)
				if ripple < 8:
					draw_texture(ArtDB.valley["ripple_%d" % ripple], p-Vector2(14,6))
	for mark in _tracks:
		var age := elapsed - float(mark.time)
		draw_set_transform(mark.pos, mark.angle)
		if mark.sand:
			var fade := 1.0 - smoothstep(0.40,1.6 if mark.wet else 5.0,age)
			draw_rect(Rect2(-2,-3,4,4),Color(0.58,0.34,0.16,0.43*fade))
			draw_rect(Rect2(-1,2,3,2),Color(0.69,0.40,0.2,0.46*fade))
			draw_rect(Rect2(-2,-4,4,1),Color(1,0.95,0.77,0.58*fade))
			if mark.wet and age<0.42:
				var u := age/0.42
				var foam := Color("#59fcf5") if TimeManager.is_night() else Color("#effffc")
				draw_arc(Vector2.ZERO,2+10*u,0.1,PI-.1,10,Color(foam,(1-u)*.85),1.4)
				if TimeManager.is_night():
					draw_texture_rect(ArtDB.get_glow(),Rect2(-13,-13,26,26),false,Color(foam,(1-u)*.57))
		else:
			draw_texture(ArtDB.valley.track, Vector2(-3,-4), Color(1,1,1,1.0-smoothstep(2.0,10.0,age)))
	draw_set_transform(Vector2.ZERO)
	_draw_shadows()

func _draw_reflections() -> void:
	if _frame<0 or world==null:
		return
	for chunk: ChunkTerrain in world._active_terrains.values():
		if not chunk.water_area.has_area():
			continue
		var samples := Rect2(chunk.water_area)
		var area := Rect2(chunk.position + samples.position*TILE, samples.size*TILE)
		if _view.intersects(area):
			samples.position += Vector2.ONE*ChunkTerrain.MARGIN
			reflections.draw_texture_rect_region(chunk.channel,area,samples,Color.WHITE,false,false)

func _draw_water(water: Dictionary, season: String) -> void:
	var p: Vector2 = water.pos
	var v: int = water.v
	var mask: int = water.banks
	if water.fall:
		draw_texture(ArtDB.valley["fall_%d" % (_frame%8)], p)
		if mask & 8:
			draw_texture(ArtDB.valley.fall_edge, p)
		if mask & 2:
			draw_texture_rect(ArtDB.valley.fall_edge, Rect2(p+Vector2(26,0),Vector2(-6,35)), false)
		for i in 5:
			var k := fmod(elapsed * 1.9 + float((v+i*7)%19)/19.0,1.0)
			var drop := p + Vector2(3 + (v+i*13)%26 + 3*sin(k*TAU), 35.0-32*k*(1.0-k))
			draw_rect(Rect2(drop.round(), Vector2(1,2)), Color(0.93,1,1,1.0-k))
		return

	var inward: Vector2 = water.inward
	p += inward * 4.0
	var phase := (_frame/2 + v) % 8
	if v%3 != 0:
		var drift := Vector2(roundf(sin(elapsed + v%13)*3.0), 9 + v%15)
		draw_texture(ArtDB.valley["wave_%d" % phase], p + drift)
	var sparkle := (_frame + v) % 47
	if TimeManager.is_raining():
		if phase < 5:
			draw_texture(ArtDB.valley["ripple_%d" % (phase+2)], p+Vector2(2+v%8,6+v%16))
	elif sparkle < 8 and not TimeManager.is_night():
		draw_texture(ArtDB.valley["flash_%d" % sparkle], p + Vector2(5+v%14, 5+(v/2)%16))
	if not water.plant.is_empty():
		var at := p + inward * 2.0
		var tint := Color.WHITE
		match String(water.plant):
			"lily":
				at += Vector2(roundf(sin(elapsed+v%19)*2), roundf(cos(elapsed*1.6+v%7)))
			"reeds":
				at.x += roundf(sin(elapsed*WIND_RATE+v%7)) - inward.x * 4.0
				at.y -= 8.0
				if season == "winter":
					tint = Color(1.25,0.94,1.35,0.9)
				elif season == "autumn":
					tint = Color(1.4,0.87,0.6)
		draw_texture(ArtDB.valley["%s_%d" % [water.plant,(v/4)%4]],at,tint)

func _draw_jellies() -> void:
	for chunk: ChunkTerrain in world._active_terrains.values():
		for center in chunk.shoals:
			if not _view.has_point(center):
				continue
			var tile: Vector2i = world.world_to_tile(center)
			if not world.fishery.visible_school(tile) or world.get_biome_at(tile.x,tile.y) != "ocean":
				continue
			var phase := elapsed*2.4 + center.x*0.12 + center.y*0.05
			var jelly := center+Vector2(7*cos(phase*.41),4*sin(phase))
			var glow := 19.0+4.0*cos(phase)
			var aura := Rect2(jelly-Vector2.ONE*glow,Vector2.ONE*glow*2)
			_jellies.draw_texture_rect(ArtDB.get_glow(),aura,false,Color("#76eafa94"))
			_jellies.draw_texture(ArtDB.expedition["jelly_%d"%int(sin(phase)>0.0)],jelly-Vector2(8,10))

func _draw_shoal(center: Vector2) -> void:
	var night := TimeManager.is_night()
	var color := Color("#9ceff7bc") if night else Color("#133f668f")
	var phase := elapsed*1.65 + center.x*0.13 + center.y*0.07
	for i in range(3 if WorldGenerator.Shore.low_tide() else 5):
		var a := phase + i*2.4
		var at := center + Vector2(11*cos(a),6*sin(a)+2*sin(a*3.0))
		var dir := Vector2(-sin(a),0.55*cos(a)).normalized()
		draw_set_transform(at.round(),dir.angle())
		draw_colored_polygon(PackedVector2Array([Vector2(5,0),Vector2(1,-2),Vector2(-4,0),Vector2(1,2)]),color)
		draw_line(Vector2(-2,0),Vector2(-6,sin(a*8.0)*1.8),color,1.8)
		draw_rect(Rect2(1,-1,2,1),Color("#bffff9"))
	draw_set_transform(Vector2.ZERO)
	draw_texture(ArtDB.valley["ripple_%d" % ((_frame/2)%8)],center-Vector2(14,4))

func _draw_gulls() -> void:
	for perch in _perches:
		_draw_gull(perch)

func _draw_gull(perch: Vector2) -> void:
	var tile: Vector2i = world.world_to_tile(perch)
	if not world.get_prop_at(tile.x,tile.y).is_empty() or world.ranch.nests.has(world.ranch.key_at(tile)) or not world.get_structure_info_at(tile.x,tile.y).is_empty():
		return
	var away: Vector2 = perch-world.player.global_position
	var alarm := 1.0-smoothstep(38.0,122.0,away.length())
	var phase := elapsed+perch.x*0.13
	var flight := maxf(alarm, smoothstep(0.62,0.98,sin(phase*0.64)))
	var side := -1.0 if sin(perch.x*0.23)<0.0 else 1.0
	var p := perch+Vector2(4*sin(phase),0)+Vector2(side*28.0,8*sin(phase*3.0))*flight
	gulls.draw_set_transform(p,0,Vector2(1,0.27))
	gulls.draw_circle(Vector2.ZERO,8.0,Color(0.15,0.14,0.28,0.21-0.10*flight))
	gulls.draw_set_transform(p-Vector2(0,flight*48),0,Vector2(side,1))
	var frame := 1+int(elapsed*7)%2 if flight>0.06 else 0
	gulls.draw_texture(ArtDB.expedition["gull_%d"%frame],Vector2(-14,-19))
	gulls.draw_set_transform(Vector2.ZERO)

func _draw_shadows() -> void:
	var strength := (1.0-TimeManager.night_weight()) * (0.06 if TimeManager.is_wet_weather() else 0.19)
	if strength < 0.01:
		return
	var tilt := clampf((0.30-TimeManager.time_of_day)*2.3,-0.76,0.76)
	var shade := Color(0.10,0.16,0.24,strength)
	var shadow_view := _view.grow(160.0)
	for tree in world.canopy_grid.within(shadow_view):
		if not tree.is_visible_in_tree() or not shadow_view.has_point(tree.position) or tree.sprite == null:
			continue
		var size: Vector2 = tree.sprite.get_size()
		var skew := Transform2D(Vector2(0.87,0.0),Vector2(-tilt, -0.24-absf(tilt)*0.24),tree.position)
		draw_set_transform_matrix(skew)
		if not tree._enclosure_spec.is_empty():
			var sh_h := float(tree._enclosure_spec.shelter_px) + WorldPropView.ROOF_PAD
			var region := Rect2(0.0, 0.0, size.x, minf(size.y, sh_h))
			draw_texture_rect_region(tree.sprite, Rect2(Vector2(-size.x * 0.5, 4.0 - sh_h), region.size), region, shade)
		else:
			draw_texture(tree.sprite, Vector2(-size.x*0.5,4.0-size.y),shade)
	draw_set_transform(Vector2.ZERO)

func _draw_sky() -> void:
	if _frame < 0:
		return
	var season := TimeManager.get_season()
	var wet := TimeManager.is_wet_weather()
	var night := TimeManager.night_weight()
	var count := 0
	if wet:
		count = 200 if TimeManager.is_raining() else 155
	elif season == "autumn":
		count = 34
	elif season == "spring":
		count = 22
	for i in count:
		var wind := _drift[i]
		var p := Vector2(wind.x,wind.y) * _view.size + _view.position * 0.64
		var life := elapsed * wind.z
		if TimeManager.is_raining():
			# Every streak hits its own landing point, then expands into a splash.
			var cycle := fmod(life*0.85+wind.w,1.0)
			var depth := 1.0 if i%3==0 else 0.65
			if cycle < 0.82:
				var offset := Vector2(65,-248) * (0.82-cycle) * depth
				var start := _wrap(p+offset)
				sky.draw_line(start,start+Vector2(-3,12)*depth,Color(0.73,0.9,1.0,0.45*depth*(1.0-0.45*night)),1.0)
			else:
				var u := (cycle-0.82)/0.18
				var where := _wrap(p)
				var c := Color(0.78,0.95,1,0.54*(1.0-u))
				sky.draw_rect(Rect2(where - Vector2(4,0)*u,Vector2(1+8*u,1)),c)
				for sign_x in [-1,1]:
					sky.draw_rect(Rect2(where+Vector2(sign_x*u*4,-10*u*(1-u)),Vector2(1,2)),c)
		elif TimeManager.is_snowing():
			p += Vector2(-life*15 + sin(life*2.4+wind.w)*12,life*54)
			var w := 1.0 + i%3
			var at := _wrap(p)
			var opacity := (0.73+0.20*sin(wind.w))*(1.0-0.32*night)
			if i%4 == 0:
				sky.draw_rect(Rect2(at+Vector2(0,1),Vector2(w+1,w+1)),Color(0.25,0.42,0.66,0.22))
				sky.draw_rect(Rect2(at+Vector2(-1,1),Vector2(w+2,1)),Color(1,1,1,opacity))
			sky.draw_rect(Rect2(at,Vector2(w,w)),Color(1.0,1.0,1.0,opacity))
		else:
			p += Vector2(life*19 + 10*sin(life*2.1+wind.w), life*24+4*cos(life*2.0))
			var leaf := Color("#ff9340") if i%2==0 else Color("#ffd364")
			if season=="spring":
				leaf = Color("#ffdccd")
			leaf.a = 0.84*(1.0-0.75*night)
			sky.draw_set_transform(_wrap(p),sin(life*2.0+wind.w)*1.4)
			var width := 1.0+absf(sin(life*4))*3
			sky.draw_rect(Rect2(-width*0.5,0,width,2.0),leaf)
			sky.draw_rect(Rect2(0,-1,1,1),leaf.lightened(0.3))
	sky.draw_set_transform(Vector2.ZERO)
	if wet or season == "winter":
		return
	var t := TimeManager.time_of_day
	var fireflies := smoothstep(0.57,0.71,t)*(1.0-smoothstep(0.96,1.0,t))
	for i in _critters.size():
		var a := _critters[i]
		var p := Vector2(a.x,a.y)*_view.size
		if fireflies > 0.01:
			p += Vector2(25*sin(elapsed*0.67+a.z),16*cos(elapsed*0.95+a.z))
			var u := (0.52+0.48*sin(elapsed*3.0+a.z))*fireflies
			var at := _wrap(p)
			sky.draw_texture_rect(ArtDB.get_glow(),Rect2(at-Vector2(9,9),Vector2(18,18)),false,Color(0.79,1,0.16,0.42*u))
			sky.draw_rect(Rect2(at-Vector2.ONE,Vector2(2,2)),Color(0.99,1,0.61,u))
		elif season != "autumn" and i<7 and t<0.57:
			p += Vector2(33.0*sin(elapsed*0.88+a.z)+elapsed*7,12*cos(elapsed*1.68+a.z)+6*sin(elapsed*3.0))
			var wing := (_frame + i*3) % 8
			var col: Color = [Color.WHITE, Color(1.0,0.88,1.1), Color(1.0,1.18,1.5)][i%3]
			sky.draw_texture(ArtDB.valley["butterfly_%d" % wing],_wrap(p),col)

func _wrap(p: Vector2) -> Vector2:
	return _view.position + (p-_view.position).posmodv(_view.size)
