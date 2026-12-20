class_name WorldPropView
extends Node2D
## Y-Sort 渲染节点：负责自然资源（含四季树木变色）、作物、建筑（含篝火/烹饪锅火星轻烟与遗迹宝箱微光）

var kind: String = "prop" # "prop" | "crop" | "structure"
var tile_coord: Vector2i
var data_ref: Dictionary
var shake_timer: float = 0.0
var _light: PointLight2D = null
var _flicker_time: float = 0.0
var _sparks: Array = []

var sprite: Texture2D
var _fruit := false
var _plant := false
var _tall := false
var _breeze := 0
var _bloom := false
var _crop_fx := -1
var _workstation := false
var _job_step := -1
var _glow: Node2D
var _fire_frame := -1
var _variation := 0
var _wind_phase := 0.0
var _rng := RandomNumberGenerator.new()

func setup(p_kind: String, p_tile: Vector2i, p_data: Dictionary) -> void:
	kind = p_kind
	tile_coord = p_tile
	data_ref = p_data
	_variation = hash(Vector3i(p_tile.x, p_tile.y, GameManager.world_seed))
	_rng.seed = _variation
	_wind_phase = p_tile.x*0.72 + p_tile.y*0.23 + (_variation%13)*0.08
	_flicker_time = _rng.randf()*10.0
	_update_world_position()
	_tall = (kind == "prop" and data_ref.type in ["tree", "dead_tree"]) or (kind == "structure" and data_ref.id in ["farmhouse","shop_stall","tent"])
	_plant = kind == "crop" or (kind == "prop" and data_ref.type in ["tree","tree_sapling","berry_bush","wild_flower","grass_tuft"])
	if _tall:
		add_to_group("casting_shadow")
	refresh()

func _cache_sprite() -> void:
	var season := TimeManager.get_season()
	_fruit = false
	if kind == "prop":
		var id := String(data_ref.type)
		var custom := ResourceLoader.exists("res://assets/props/%s.png" % id)
		if id == "tree":
			var seasonal := "tree_" + season
			if ResourceLoader.exists("res://assets/props/%s.png" % seasonal):
				sprite = ArtDB.get_prop_texture(seasonal)
				return
			var world = GameManager.world_node
			var biome: String = world.get_biome_at(tile_coord.x,tile_coord.y)
			var species: String = world.generator.tree_species(tile_coord,biome)
			if custom or species == "oak":
				sprite = ArtDB.get_prop_texture("tree" if custom or season == "spring" else seasonal)
			else:
				sprite = ArtDB.valley[species + "_" + season]
				_fruit = species == "apple" and world.has_ripe_apple(tile_coord.x, tile_coord.y, data_ref)
		elif id == "berry_bush" and not data_ref.get("has_fruit",true):
			sprite = ArtDB.get_prop_texture("berry_bush_empty")
		elif id == "grass_tuft" and not custom:
			sprite = ArtDB.valley["tuft_%s_%d" % [season,_variation%4]]
		elif id == "wild_flower" and not custom:
			sprite = ArtDB.valley["flowers_%s_%d" % [season,_variation%3]]
		else:
			sprite = ArtDB.get_prop_texture(id)
	elif kind == "crop":
		var cid := String(data_ref.id)
		var cdef := ItemDB.get_crop(cid)
		var bucket := CropRules.stage(cdef, data_ref) if not cdef.is_empty() else 0
		# 避免木架和土垄随风弯曲，植株出芽后再轻摆。
		_plant = bucket > 0 and not CropRules.needs_trellis(cdef)
		_bloom = bucket == CropRules.MATURE and cdef.get("growth") == "flower" and cdef.seasons.has(season)
		_crop_fx = -1
		if not _plant:
			_breeze = 0
		sprite = ArtDB.get_crop_texture(cid,bucket)
	else:
		var sid := String(data_ref.id)
		_workstation = ItemDB.preparations.has(sid) or sid in ["stone_furnace", "campfire"]
		match sid:
			"campfire":
				sprite = ArtDB.get_prop_texture("campfire" if _burning() and ResourceLoader.exists("res://assets/props/campfire.png") else "campfire_out")
			"stone_furnace": sprite = ArtDB.get_prop_texture("stone_furnace_lit" if _burning() else "stone_furnace")
			"wood_fence": sprite = ArtDB.get_prop_texture("wood_fence_open" if data_ref.get("gate_open",false) else "wood_fence")
			"ruin_chest": sprite = ArtDB.get_prop_texture("ruin_chest_open" if data_ref.get("opened",false) else "ruin_chest")
			_: sprite = ArtDB.get_prop_texture(sid)

func _burning() -> bool:
	return float(data_ref.get("fuel",0.0)) > 0.0

func _update_world_position() -> void:
	var ts := float(WorldGenerator.TILE_SIZE)
	if kind == "structure":
		var sid := String(data_ref.get("id", ""))
		var sz := _get_structure_size(sid)
		position = Vector2((tile_coord.x + sz.x * 0.5) * ts, (tile_coord.y + sz.y) * ts - 4.0)
	else:
		position = Vector2((tile_coord.x + 0.5) * ts, (tile_coord.y + 0.85) * ts)

func _get_structure_size(sid: String) -> Vector2i:
	if sid == "shop_stall" or sid == "indoor_bed":
		return Vector2i(2, 2)
	if sid == "farmhouse":
		return Vector2i(3, 3)
	var def := ItemDB.get_item(sid)
	var arr: Array = def.get("size", [1, 1])
	return Vector2i(int(arr[0]), int(arr[1]))

func trigger_hit_shake() -> void:
	shake_timer = 0.16
	set_process(true)
	queue_redraw()

func refresh() -> void:
	_cache_sprite()
	_sync_light()
	var is_hive: bool = kind == "prop" and String(data_ref.get("type", "")) == "wild_hive"
	var is_trap: bool = kind == "structure" and String(data_ref.get("id", "")) == "trap"
	set_process(_tall or _workstation or _plant or is_hive or is_trap or kind == "crop" or _light != null or shake_timer > 0.0)
	queue_redraw()

func _sync_light() -> void:
	var want_light := false
	var radius_tiles := 0.0
	var col := Color(1.0, 0.68, 0.39, 1.0)
	if kind == "structure":
		var sid := String(data_ref.get("id", ""))
		if sid == "campfire" and float(data_ref.get("fuel", 0.0)) > 0.0:
			want_light = true
			radius_tiles = 6.5
		elif sid == "stone_furnace" and float(data_ref.get("fuel", 0.0)) > 0.0:
			want_light = true
			radius_tiles = 4.8
			col = Color(1.0, 0.65, 0.30, 1.0)
		elif sid == "farmhouse":
			want_light = true
			radius_tiles = 5.5
			col = Color(1.0, 0.79, 0.56, 1.0)
		elif sid == "cookpot":
			want_light = true
			radius_tiles = 3.8
			col = Color(1.0, 0.72, 0.40, 1.0)
		elif sid == "shop_stall":
			want_light = true
			radius_tiles = 5.0
			col = Color(0.70, 0.38, 1.0, 1.0)
		elif sid == "ruin_chest" and not bool(data_ref.get("opened", false)):
			want_light = true
			radius_tiles = 2.6
			col = Color(0.82, 0.72, 1.0, 1.0)

	if want_light:
		if _glow == null:
			_glow = Node2D.new()
			var mat := CanvasItemMaterial.new()
			mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
			_glow.material = mat
			_glow.draw.connect(_draw_luminous)
			add_child(_glow)
		_glow.queue_redraw()
		if _light == null:
			_light = PointLight2D.new()
			_light.texture = ArtDB.get_light_texture()
			_light.blend_mode = Light2D.BLEND_MODE_ADD
			add_child(_light)
		_light.color = col
		_light.energy = lerpf(0.015,0.68,TimeManager.night_weight())
		var target_px := radius_tiles * WorldGenerator.TILE_SIZE * 2.0
		_light.texture_scale = target_px / 128.0
		_light.position = Vector2(0, -12)
	else:
		if _light != null:
			_light.queue_free()
			_light = null
		if _glow != null:
			_glow.queue_free()
			_glow = null

func _process(delta: float) -> void:
	if not GameManager.in_game or TimeManager.paused or GameManager.ui_modal_open or not is_visible_in_tree():
		return
	if _workstation:
		var step := -1
		if data_ref.has("job"):
			var left := KitchenRules.minutes_left(data_ref)
			step = 24 if left==0 else clampi(floori(24.0*(1.0-left/maxf(1.0,float(data_ref.job.minutes)))),0,23)
		if step != _job_step:
			if _job_step >= 0 and _job_step < 24 and step == 24:
				SfxManager.play("cook_done", 0.04, -5.0)
			_job_step = step
			queue_redraw()
		elif step == 24:
			queue_redraw()
	if _tall or _plant or kind == "crop":
		var player := GameManager.player_node
		if not is_instance_valid(player):
			return
		var relative := player.global_position - global_position
		if _tall or kind == "crop":
			var behind := absf(relative.x) < sprite.get_width()*0.5 + 3 and relative.y < 0 and relative.y > -sprite.get_height()
			if kind == "crop":
				behind = behind and (data_ref.mature or data_ref.get("trellis", false) or data_ref.get("regrowing", false) or int(data_ref.days_grown) >= 3)
			self_modulate.a = move_toward(self_modulate.a, 0.46 if behind else 1.0, delta * 5.0)
		if kind == "crop" and data_ref.mature:
			# 分散各株的闪光时间。近处的熟果偶尔闪光，盛花在晴日引来蜜蜂。
			var step := -1
			if absf(relative.x)<420 and absf(relative.y)<270:
				var tick := int(GameManager.world_node.atmosphere.elapsed * 10.0) + posmod(_variation, 121)
				if _bloom and not TimeManager.is_wet_weather() and TimeManager.get_phase() == "day" and TimeManager.get_season() != "winter":
					if tick%72 < 40:
						step = 10 + tick%72
				elif relative.length_squared() < 170.0*170.0 and tick%55 < 5:
					step = tick%55
			if step != _crop_fx:
				_crop_fx = step
				queue_redraw()
		if _plant and absf(relative.x) < 650 and absf(relative.y) < 460:
			var now: float = GameManager.world_node.atmosphere.elapsed
			var wind := sin(now * 1.7 + _wind_phase) + 0.42*sin(now * 3.2 + _wind_phase*0.6)
			var strength := 1.4 if _tall else 0.8
			if TimeManager.is_wet_weather():
				strength *= 1.5
			if absf(relative.x) < 14 and absf(relative.y) < 16 and not _tall:
				wind += 3.0 * signf(-relative.x)
			var shift := roundi(wind * strength)
			if shift != _breeze:
				_breeze = shift
				queue_redraw()
	if shake_timer > 0.0:
		shake_timer = maxf(0.0, shake_timer - delta)
		queue_redraw()
		if shake_timer == 0.0 and not _tall and not _plant and not _workstation and kind != "crop" and _light == null:
			set_process(false)

	if _light != null:
		_flicker_time += delta * 6.5
		var weight := TimeManager.night_weight()
		if GameManager.world_node.in_interior:
			weight = 0.08
		var flicker := 0.07 * sin(_flicker_time) if data_ref.id in ["campfire","stone_furnace","cookpot"] else 0.0
		_light.energy = lerpf(0.015, 0.69 if data_ref.id == "campfire" else 0.59, weight)*(1.0+flicker)
		var frame := floori(_flicker_time*2.1) % 8
		if frame != _fire_frame and _glow != null:
			_fire_frame = frame
			_glow.queue_redraw()

	if kind == "prop" and String(data_ref.get("type", "")) == "wild_hive":
		if TimeManager.get_season() != "winter" and TimeManager.get_phase() == "day":
			queue_redraw()
	if kind == "structure" and String(data_ref.get("id", "")) == "trap":
		queue_redraw()
	if kind == "structure":
		var sid := String(data_ref.id)
		var cooking_pot := sid == "cookpot" and data_ref.has("job") and KitchenRules.minutes_left(data_ref) > 0
		var emit := (sid in ["campfire","stone_furnace"] and (_burning() or data_ref.has("job"))) or sid in ["cookpot","farmhouse"]
		var rate := 12.0 if cooking_pot else (3.0 if sid == "cookpot" else 6.0)
		if emit and _rng.randf() < delta*rate and _sparks.size()<14:
			var smoke := sid in ["cookpot","farmhouse"]
			var y := -20.0 if sid=="cookpot" else (-100.0 if sid=="farmhouse" else -18.0)
			var x := 26.0 if sid=="farmhouse" else _rng.randf_range(-4,4)
			_sparks.append({"pos":Vector2(x,y),"vel":Vector2(_rng.randf_range(-4,4),_rng.randf_range(-26,-14)),"age":0.0,"steam":smoke})
		for i in range(_sparks.size()-1,-1,-1):
			var sp: Dictionary = _sparks[i]
			sp.age += delta
			sp.pos += sp.vel*delta
			sp.pos.x += (sin(_flicker_time*0.4+sp.age)+1.2)*delta*4
			if sp.age > 1.2:
				_sparks.remove_at(i)
		if emit or not _sparks.is_empty():
			queue_redraw()

func _draw_luminous() -> void:
	if _light == null or _fire_frame < 0:
		return
	var weight := TimeManager.night_weight()
	if data_ref.id in ["farmhouse","shop_stall","ruin_chest"]:
		var label := {"farmhouse":"温馨农舍 [E进屋]","shop_stall":"月影商店","ruin_chest":"遗迹宝箱"}
		var w := 96 if data_ref.id == "farmhouse" else 56
		var y := -sprite.get_height()
		_glow.draw_rect(Rect2(-w*0.5,y-14,w,15),Color("#371e30df"))
		_glow.draw_string(ThemeDB.fallback_font,Vector2(-w*0.5,y-2),label[data_ref.id],HORIZONTAL_ALIGNMENT_CENTER,w,10,Color("#ffe09c"))
	if data_ref.id == "campfire" and _burning():
		_glow.draw_texture_rect(ArtDB.get_glow(),Rect2(-24,-43,48,48),false,Color(1.0,0.5,0.07,0.36))
		_glow.draw_texture(ArtDB.valley["fire_%d" % _fire_frame],Vector2(-11,-32))
	elif data_ref.id == "farmhouse" and not ResourceLoader.exists("res://assets/props/farmhouse.png"):
		_glow.draw_texture(ArtDB.valley.windows,Vector2(-52,-102),Color(1,1,1,weight))
		for x in [-26,26]:
			_glow.draw_texture_rect(ArtDB.get_glow(),Rect2(x-24,-52,48,48),false,Color(1,0.65,0.15,0.32*weight))
	elif data_ref.id == "shop_stall":
		for x in [-35,35]:
			_glow.draw_texture_rect(ArtDB.get_glow(),Rect2(x-19,-53,38,38),false,Color(0.22,0.93,1,0.32+0.56*weight))
			_glow.draw_rect(Rect2(x-1,-36,3,5),Color("#d5ffff"))
		for i in 6:
			var a := i*TAU/6.0 + _flicker_time*0.09
			var p := Vector2(39*cos(a),-70+12*sin(a)).round()
			_glow.draw_rect(Rect2(p,Vector2(2,2)),Color("#ffdc8f"))

func _draw_sway(tex: Texture2D, at: Vector2, tint: Color) -> void:
	if _breeze == 0:
		draw_texture(tex,at,tint)
		return
	# Three pixel-aligned bands keep the roots anchored and avoid filtering neighbouring sprites.
	var sz := tex.get_size()
	var top := floorf(sz.y*0.44)
	var mid := floorf(sz.y*0.74)
	draw_texture_rect_region(tex,Rect2(at+Vector2(_breeze,0),Vector2(sz.x,top)),Rect2(0,0,sz.x,top),tint)
	draw_texture_rect_region(tex,Rect2(at+Vector2(roundf(_breeze*0.5),top),Vector2(sz.x,mid-top)),Rect2(0,top,sz.x,mid-top),tint)
	draw_texture_rect_region(tex,Rect2(at+Vector2(0,mid),Vector2(sz.x,sz.y-mid)),Rect2(0,mid,sz.x,sz.y-mid),tint)

func _draw_crop_fx() -> void:
	if _crop_fx >= 10:
		var t := float(_crop_fx - 10) * TAU / 40.0
		var p := Vector2(roundf(sin(t)*11.0),roundf(-24 + 5*sin(t*2.0)))
		draw_rect(Rect2(p + Vector2(-2,-1), Vector2(5,3)),Color("#582a25"))
		draw_rect(Rect2(p + Vector2(-1,-1), Vector2(3,2)),Color("#ffca36"))
		draw_rect(Rect2(p,Vector2(1,1)),Color("#774831"))
		draw_rect(Rect2(p + Vector2(-1,-2-(_crop_fx%2)),Vector2(2,2)),Color("#fffccc"))
	else:
		var p := Vector2(8 if _variation%2 else -8,-23)
		var r := 2 - absi(_crop_fx-2)
		var color := Color("#fff3aa")
		draw_rect(Rect2(p-Vector2(r,0),Vector2(r*2+1,1)),color)
		draw_rect(Rect2(p-Vector2(0,r),Vector2(1,r*2+1)),color)

func _draw() -> void:
	if sprite == null:
		return
	var season := TimeManager.get_season()
	var sz := sprite.get_size()
	var draw_pos := Vector2(-sz.x*0.5, -sz.y+4)
	if shake_timer > 0:
		draw_pos.x += roundf(sin(shake_timer * 75.0)*3)
	var tint := Color.WHITE
	if kind == "crop" and not data_ref.get("mature",false) and not ItemDB.is_crop_in_season(data_ref.id, season):
		tint = Color(0.72, 0.76, 0.84, 0.92)
	elif kind == "prop" and data_ref.type == "berry_bush" and season == "winter":
		tint = Color(0.88,0.9,1.55)
	_draw_sway(sprite,draw_pos,tint)
	if _job_step>=0 and data_ref.has("job"):
		if _job_step==24:
			var bob := roundf(sin(float(Time.get_ticks_msec()) * 0.006) * 2.0)
			draw_rect(Rect2(-10,-56+bob,20,20),Color("#532c26"))
			draw_rect(Rect2(-9,-55+bob,18,18),Color("#ffefa7"))
			draw_texture_rect(ArtDB.get_item_icon(data_ref.job.output),Rect2(-8,-54+bob,16,16),false)
			draw_rect(Rect2(-2,-36+bob,4,3),Color("#ffdf79"))
		else:
			var pulse := 0.85 + 0.15 * sin(float(Time.get_ticks_msec()) * 0.01)
			draw_rect(Rect2(-13,-43,26,5),Color("#301d29"))
			draw_rect(Rect2(-12,-42,24,3),Color("#77442e"))
			draw_rect(Rect2(-12,-42,maxi(1,_job_step),3),Color("#ffca6a") * Color(1, 1, 1, pulse))
	if _crop_fx >= 0:
		_draw_crop_fx()
	if _fruit:
		_draw_sway(ArtDB.valley.apple_cluster,draw_pos,tint)
	for sp in _sparks:
		var u := float(sp.age)/1.2
		if sp.steam:
			var r := roundf(2.0 + 4*u)
			draw_texture_rect(ArtDB.get_glow(),Rect2(sp.pos-Vector2.ONE*r,Vector2.ONE*2*r),false,Color(0.98,0.94,0.91,0.7*(1-u)))
		else:
			draw_rect(Rect2((sp.pos as Vector2).round(),Vector2(1,2)),Color(1.0,0.72,0.2,1-u))

	if kind == "prop" and String(data_ref.get("type", "")) == "wild_hive":
		if TimeManager.get_season() != "winter" and TimeManager.get_phase() == "day":
			var now_h: float = float(Time.get_ticks_msec()) * 0.0028 + _wind_phase
			for bi in range(3):
				var ba: float = now_h * (1.2 + float(bi) * 0.35) + float(bi) * TAU / 3.0
				var bp := Vector2(roundf(cos(ba) * (13.0 + float(bi) * 2.5)), roundf(-18.0 + sin(ba * 1.9) * 6.0))
				draw_rect(Rect2(bp + Vector2(-1, -1), Vector2(3, 2)), Color("#3e2723"))
				draw_rect(Rect2(bp, Vector2(2, 1)), Color("#ffca28"))
	if kind == "structure":
		var sid2 := String(data_ref.get("id", ""))
		if sid2 == "trap" and GameManager.world_node != null:
			var tkey := "%d,%d" % [tile_coord.x, tile_coord.y]
			var ydict: Dictionary = GameManager.world_node.ranch.yards.get(tkey, {})
			if GameManager.world_node.ranch.trap_has_bunny(tkey):
				var wob := roundf(sin(float(Time.get_ticks_msec()) * 0.009) * 1.4)
				var rtex: Texture2D = ArtDB.animals.get("wild_rabbit0", null)
				if rtex != null:
					draw_texture_rect(rtex, Rect2(-12 + wob, -24, 24, 24), false)
				var bob_b := roundf(sin(float(Time.get_ticks_msec()) * 0.007) * 2.0)
				draw_rect(Rect2(-9, -46 + bob_b, 18, 16), Color("#4e2a1e"))
				draw_rect(Rect2(-8, -45 + bob_b, 16, 14), Color("#ffe99a"))
				draw_string(ThemeDB.fallback_font, Vector2(-8, -33 + bob_b), "兔!", HORIZONTAL_ALIGNMENT_CENTER, 16, 10, Color("#5d311a"))
			elif bool(ydict.get("bait", false)):
				var b_id := String(ydict.get("bait_item", "carrot"))
				var b_tex: Texture2D = ArtDB.get_item_icon(b_id)
				if b_tex != null:
					draw_texture_rect(b_tex, Rect2(-7, -15, 14, 14), false)
				draw_circle(Vector2(0, -29), 3.0, Color("#ffca28", 0.72 + 0.28 * sin(float(Time.get_ticks_msec()) * 0.005)))
		if sid2 in ["campfire", "stone_furnace"] and float(data_ref.get("fuel", 0.0)) > 0.0:
			var max_f := 180.0 if sid2 == "campfire" else 240.0
			var ratio := clampf(float(data_ref.get("fuel", 0.0)) / max_f, 0.0, 1.0)
			draw_rect(Rect2(-12, 5, 24, 3), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(-12, 5, 24 * ratio, 3), Color("#ff9800"))
