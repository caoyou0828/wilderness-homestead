extends RefCounted
## 室内地形、进出农舍和室内外视图切换。
var world: MainWorld

func _init(owner: MainWorld) -> void:
	world = owner

func init_default_interior() -> void:
	var tiles := PackedStringArray()
	tiles.resize(MainWorld.INTERIOR_W * MainWorld.INTERIOR_H)
	for y in range(MainWorld.INTERIOR_H):
		for x in range(MainWorld.INTERIOR_W):
			var idx := y * MainWorld.INTERIOR_W + x
			if (x == 6 or x == 7) and y == MainWorld.INTERIOR_H - 1:
				tiles[idx] = "indoor_mat" # 底部双格出门红地毯
			elif x == 0 or y == 0 or x == MainWorld.INTERIOR_W - 1 or y == MainWorld.INTERIOR_H - 1:
				tiles[idx] = "indoor_wall"
			else:
				tiles[idx] = "wood_floor"
	var structs := {
		"2,1": {"id": "indoor_bed", "indestructible": true}
	}
	world.interior_data = {
		"tiles": tiles,
		"structures": structs,
		"style": {}
	}

func enter_farmhouse(house_anchor: Vector2i) -> void:
	if world.in_interior or world.player == null:
		return
	world.outdoor_return_pos = world.tile_to_world_center(Vector2i(house_anchor.x + 1, house_anchor.y + 3))
	SfxManager.play("ui_click")
	var do_enter := func():
		set_interior_mode(true, true)
		EventBus.toast_requested.emit("推门进入了温馨农舍（室内恒温明亮，可在屋内自由布置工作台/熔炉/烹饪锅/储物箱）。", Color("#ffe082"))
	if EventBus.transition_requested.get_connections().is_empty():
		do_enter.call()
	else:
		EventBus.transition_requested.emit("door", {"action": do_enter})

func exit_farmhouse() -> void:
	if not world.in_interior or world.player == null:
		return
	SfxManager.play("ui_click")
	var do_exit := func():
		set_interior_mode(false, true)
		EventBus.toast_requested.emit("走出了农舍木屋。", Color("#b2dfdb"))
	if EventBus.transition_requested.get_connections().is_empty():
		do_exit.call()
	else:
		EventBus.transition_requested.emit("door", {"action": do_exit})

func set_interior_mode(enter: bool, relocate_player: bool) -> void:
	world.in_interior = enter
	world.atmosphere.visible = not enter
	world.terrain_root.visible = not enter
	world._interior_terrain.visible = enter
	for entity in world.ysort_root.get_children():
		if entity is DroppedItem:
			entity.set_location_active(enter)
		elif entity is ArrowProjectile:
			entity.queue_free()

	world.views.switch_room(enter, world.interior_data.get("structures", {}))
	world.chunk_stream.set_creatures_indoors(enter)

	if enter:
		world._interior_terrain.queue_redraw()
		if relocate_player and world.player != null:
			world.player.global_position = world.safe_standing_position(Vector2(7.0 * MainWorld.TILE_SIZE, (MainWorld.INTERIOR_H - 2.0) * MainWorld.TILE_SIZE))
		if world.player != null and world.player.has_method("configure_camera_bounds"):
			world.player.configure_camera_bounds(true)
	else:
		if relocate_player and world.player != null:
			world.player.global_position = world.safe_standing_position(world.outdoor_return_pos)
		if world.player != null and world.player.has_method("configure_camera_bounds"):
			world.player.configure_camera_bounds(false)
		world.chunk_stream.update_active_chunks(true)

	EventBus.interior_changed.emit(world.in_interior)

const Room:=preload("res://assets/room_art.gd")
var _style_key:=""
var _room:Texture2D
var _daylight:=0.0
var _sun:=Node2D.new()

func room_tex() -> Texture2D:
	var style:Dictionary=world.interior_data.get("style",{})
	var key:="%d/%d/%s/%s"%[style.get("wall",0),style.get("floor",0),TimeManager.get_phase(),TimeManager.weather]
	if _room==null or key!=_style_key:
		_style_key=key
		_room=Room.new(Room.WIDTH,Room.HEIGHT).make(style,TimeManager.get_phase(),TimeManager.weather)
	return _room

func tick(dt:float) -> void:
	if not _sun.is_inside_tree():
		world._interior_terrain.add_child(_sun)
		_sun.draw.connect(_draw_glow)
	_daylight+=dt
	var last:=_style_key
	room_tex()
	if last!=_style_key:
		world._interior_terrain.queue_redraw()
	_sun.queue_redraw()

func draw_interior_terrain() -> void:
	if world.interior_data.is_empty():
		return
	var c:=world._interior_terrain
	c.draw_rect(Rect2(-4096,-4096,8192,8192), Color("#1c1426"))
	c.draw_texture_rect(ArtDB.get_glow(),Rect2(-290,-215,1030,860),false,Color("#9a4057a0"))
	for i in 5:
		c.draw_rect(Rect2(-14+i*3,-45+i*3,476-i*6,460-i*6),Color("#100d212e"))
	c.draw_texture(room_tex(),Vector2(0,-40))
	c.draw_string(ThemeDB.fallback_font,Vector2(134,400),"▼  E  推门外出",HORIZONTAL_ALIGNMENT_CENTER,180,12,Color("#ffdc85"))

func _draw_glow() -> void:
	var night:=TimeManager.night_weight()
	var sunny:=not TimeManager.is_wet_weather() and TimeManager.get_phase()=="day"
	if night>0:
		_sun.draw_rect(Rect2(2,-38,444,420),Color(.145,.082,.219,night*.26))
	for x in [72,224,376]:
		var light:=0.45+night*0.28+sin(_daylight*2.4+x)*0.05
		_sun.draw_texture_rect(ArtDB.get_glow(),Rect2(x-85,-80,170,167),false,Color(1,0.71,0.28,light))
		if night>0:
			_sun.draw_texture_rect(ArtDB.get_glow(),Rect2(x-88,-12,176,250),false,Color(1,.61,.19,night*light*.51))
	for x in [150,298]:
		var strength:=0.29 if sunny else 0.17
		var col:=Color("#ffe09a") if night<0.45 else Color("#94caff")
		_sun.draw_texture_rect(ArtDB.get_glow(),Rect2(x-98,-71,203,230),false,Color(col,strength))
		for j in 39:
			var off:=roundf((TimeManager.time_of_day-0.33)*j*3)
			for side in [-1,1]:
				var alpha:=strength*(1-j/39.0)
				if j in [13,14]:
					alpha*=0.27
				_sun.draw_rect(Rect2(roundf(x+off+side*(12+j*0.22)-11-j*0.14),30+j*4,roundf(21+j*0.28),4),Color(col,alpha))
		for i in 14:
			var y:=fposmod(i*37-_daylight*6.0,95.0)
			var px:float=x+roundf(21*sin(i*5+_daylight*0.6))
			_sun.draw_rect(Rect2(px,31+roundf(y),2,2),Color(col,0.54*sin(y*PI/95.0)))
