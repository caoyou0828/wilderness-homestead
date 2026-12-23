class_name WorldPropView
extends Node2D
## Y-Sort 渲染节点：负责自然资源（含四季树木变色）、作物、建筑（含多层大型露天畜舍、加工工作动画、冬季屋顶积雪、木栅栏自动拼接与储物箱色标徽章）

const ConstructionScript := preload("res://scenes/world/construction.gd")
const ROOF_PAD := 32.0
const CHEST_TINTS := {
	"red": Color("#d9483b"),
	"blue": Color("#3d8ed6"),
	"green": Color("#52a84c"),
	"gold": Color("#e8b63a"),
	"purple": Color("#9b5ec7"),
}

var kind: String = "prop" # "prop" | "crop" | "structure"
var tile_coord: Vector2i
var data_ref: Dictionary
var shake_timer: float = 0.0
var _light: PointLight2D = null
var _flicker_time: float = 0.0
var _sparks: Array = []

var sprite: Texture2D
var _fruit: Texture2D
var _snow_overlay: Texture2D
var _yard_ground_tex: Texture2D
var _yard_front_tex: Texture2D
var _yard_ground: Node2D = null
var _yard_front: Node2D = null
var _decor_clock := 0.0
var _animated_decor := false
var _enclosure_spec: Dictionary = {}
var _enclosure_size: Vector2 = Vector2.ZERO

var _plant := false
var _tall := false
var _breeze := 0
var _bloom := false
var _crop_fx := -1
var _workstation := false
var _job_step := -1
var _was_working := false
var _glow: Node2D
var _fire_frame := -1
var _variation := 0
var _wind_phase := 0.0
var _rng := RandomNumberGenerator.new()
var _tide_life := false
var _is_hive := false
var _is_ranch_hive := false
var _is_ranch_yard := false
var _is_trap := false
var _is_pot := false
var _glinting := false
var _crab_visible := 1.0
var _shore_frame := -1
var _anim_accum := 0.0
var _near_camera := true

func _ready() -> void:
	visibility_changed.connect(_sync_extra_visibility)

func _exit_tree() -> void:
	_clear_enclosure_nodes()

func _sync_extra_visibility() -> void:
	if is_instance_valid(_yard_ground):
		_yard_ground.visible = visible
	if is_instance_valid(_yard_front):
		_yard_front.visible = visible

func _clear_enclosure_nodes() -> void:
	if is_instance_valid(_yard_ground):
		_yard_ground.queue_free()
	_yard_ground = null
	if is_instance_valid(_yard_front):
		_yard_front.queue_free()
	_yard_front = null

# 只复用无子灯光的自然地物，继续留在 YSort 里，停掉处理和阴影提交。
func recycle() -> void:
	hide()
	set_process(false)
	if is_in_group("casting_shadow"):
		remove_from_group("casting_shadow")
	_clear_enclosure_nodes()
	data_ref = {}
	sprite = null
	_fruit = null
	_snow_overlay = null
	_yard_ground_tex = null
	_yard_front_tex = null
	_enclosure_spec = {}
	_enclosure_size = Vector2.ZERO
	shake_timer = 0.0
	self_modulate = Color.WHITE
	modulate = Color.WHITE
	_breeze = 0
	_crop_fx = -1
	_bloom = false
	_job_step = -1
	_was_working = false
	_fire_frame = -1
	_workstation = false
	_is_ranch_hive = false
	_is_ranch_yard = false
	_sparks.clear()

func setup(p_kind: String, p_tile: Vector2i, p_data: Dictionary, near_camera := true) -> void:
	kind = p_kind
	_near_camera = near_camera
	tile_coord = p_tile
	data_ref = p_data
	_variation = hash(Vector3i(p_tile.x, p_tile.y, GameManager.world_seed))
	_rng.seed = _variation
	_wind_phase = p_tile.x*0.72 + p_tile.y*0.23 + (_variation%13)*0.08
	_flicker_time = _rng.randf()*10.0
	_enclosure_spec = {}
	_enclosure_size = Vector2.ZERO
	if kind == "structure":
		var sid0 := String(data_ref.get("id", ""))
		if ConstructionScript.ENCLOSURE_SPECS.has(sid0):
			_enclosure_spec = ConstructionScript.ENCLOSURE_SPECS[sid0]
			_enclosure_size = Vector2(ConstructionScript.structure_size(sid0)) * float(WorldGenerator.TILE_SIZE)
	_update_world_position()
	_animated_decor = kind=="structure" and data_ref.id in ["aquarium","wind_lantern"]
	if kind=="structure" and data_ref.id=="woven_rug":
		z_index=-1
	_tall = (kind == "prop" and data_ref.type in ["tree", "dead_tree","coconut_palm"]) or (kind == "structure" and data_ref.id in ["farmhouse","shop_stall","tent","barn","stable","coop","pigpen","hutch","kennel","silo","bakery","stone_furnace"])
	_plant = kind == "crop" or (kind == "prop" and data_ref.type in ["tree","tree_sapling","berry_bush","wild_flower","grass_tuft","sea_wrack","coconut_palm"])
	_tide_life = kind=="prop" and data_ref.type in ["sand_crab","clam_pool","shell_fan","drift_bottle","flotsam_chest"]
	_is_hive = kind == "prop" and String(data_ref.get("type", "")) == "wild_hive"
	_is_ranch_hive = kind == "structure" and String(data_ref.get("id", "")) == "hive"
	_is_ranch_yard = kind == "structure" and bool(ItemDB.get_item(String(data_ref.get("id", ""))).get("ranch", false))
	_is_trap = kind == "structure" and String(data_ref.get("id", "")) == "trap"
	_glinting = false
	_crab_visible = 1.0
	_shore_frame = -1
	_anim_accum = 0.0
	if _tall:
		add_to_group("casting_shadow")
	_setup_enclosure_nodes()
	refresh()

func _setup_enclosure_nodes() -> void:
	_clear_enclosure_nodes()
	if _enclosure_spec.is_empty():
		return
	var sid := String(data_ref.get("id", ""))
	_yard_ground_tex = ArtDB.homestead.get("enclosure/%s_ground" % sid)
	_yard_front_tex = ArtDB.homestead.get("enclosure/%s_front" % sid)
	var ts := float(WorldGenerator.TILE_SIZE)
	var origin := Vector2(tile_coord) * ts
	if _yard_ground_tex != null:
		_yard_ground = Node2D.new()
		_yard_ground.z_as_relative = false
		_yard_ground.z_index = -9
		_yard_ground.position = Vector2(-_enclosure_size.x * 0.5, -(float(_enclosure_spec.shelter_px) - 4.0))
		_yard_ground.draw.connect(_draw_yard_ground)
		add_child(_yard_ground)
	if _yard_front_tex != null and get_parent() != null:
		_yard_front = Node2D.new()
		_yard_front.position = Vector2(origin.x + _enclosure_size.x * 0.5, origin.y + _enclosure_size.y - 2.0)
		_yard_front.draw.connect(_draw_yard_front)
		get_parent().add_child(_yard_front)
	_sync_extra_visibility()

func _draw_yard_ground() -> void:
	if _yard_ground == null or _yard_ground_tex == null:
		return
	var season := TimeManager.get_season()
	var tint := Color(0.92, 0.95, 1.0, 0.78) if season == "winter" else (Color(1.0, 0.94, 0.85, 0.94) if season == "autumn" else Color.WHITE)
	_yard_ground.draw_texture(_yard_ground_tex, Vector2.ZERO, tint)

func _draw_yard_front() -> void:
	if _yard_front == null or _yard_front_tex == null:
		return
	var w := _yard_front_tex.get_width()
	var h := _yard_front_tex.get_height()
	_yard_front.draw_texture(_yard_front_tex, Vector2(-w * 0.5, -h + 2.0))
	if TimeManager.get_season() == "winter":
		# 冬季在南侧前围栏柱顶盖上一层薄雪
		var gw := float(_enclosure_spec.get("gate_w", 58))
		var left_end := int(w * 0.5 - gw * 0.5)
		var right_start := int(w * 0.5 + gw * 0.5)
		for px_x in range(4, left_end - 8, 32):
			_yard_front.draw_rect(Rect2(-w * 0.5 + px_x, -h + 7.0, 8, 2), Color("#edf7ff"))
		for px_x in range(right_start + 14, w - 4, 32):
			_yard_front.draw_rect(Rect2(-w * 0.5 + mini(w - 12, px_x), -h + 7.0, 8, 2), Color("#edf7ff"))
		_yard_front.draw_rect(Rect2(-gw * 0.5 - 9.0, -h + 2.0, 10, 2), Color("#ffffff"))
		_yard_front.draw_rect(Rect2(gw * 0.5 - 1.0, -h + 2.0, 10, 2), Color("#ffffff"))

func _fence_mask() -> int:
	var world = GameManager.world_node
	if world == null:
		return 10
	var mask := 0
	var dirs := [
		[Vector2i(0, -1), 1],
		[Vector2i(1, 0), 2],
		[Vector2i(0, 1), 4],
		[Vector2i(-1, 0), 8],
	]
	for pair in dirs:
		var npos: Vector2i = tile_coord + pair[0]
		var info: Dictionary = world.get_structure_info_at(npos.x, npos.y)
		if not info.is_empty():
			var nid := String(info.data.get("id", ""))
			if nid in ["wood_fence", "wood_gate"]:
				mask |= int(pair[1])
	return mask

func _cache_sprite() -> void:
	var season := TimeManager.get_season()
	_fruit = null
	_snow_overlay = null
	if kind == "prop":
		var id := String(data_ref.type)
		var custom := ArtDB.has_prop_override(id)
		if id == "tree":
			var seasonal := "tree_" + season
			if ArtDB.has_prop_override(seasonal):
				sprite = ArtDB.get_prop_texture(seasonal)
				return
			var world = GameManager.world_node
			var biome: String = world.get_biome_at(tile_coord.x,tile_coord.y)
			var species: String = world.generator.tree_species(tile_coord,biome,data_ref)
			sprite = ArtDB.get_prop_texture("tree") if custom else ArtDB.tree_texture(species,season)
			if not custom and WorldGenerator.Trees.ripe(species,data_ref):
				_fruit = ArtDB.tree_yield(species)
		elif id == "tree_sapling" and not custom:
			var half_grown := int(data_ref.get("grow_days",0))*2 >= int(data_ref.get("growth",4))
			sprite = ArtDB.woodland["young/"+data_ref.species] if half_grown and data_ref.has("species") else ArtDB.get_prop_texture(id)
		elif id == "coconut_palm" and not WorldGenerator.Shore.can_pick(id,data_ref,null):
			sprite = ArtDB.get_prop_texture("palm_bare")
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
		if not _enclosure_spec.is_empty():
			sprite = ArtDB.homestead.get("enclosure/%s_back" % sid, ArtDB.get_prop_texture(sid))
			if season == "winter":
				_snow_overlay = ArtDB.homestead.get("enclosure/%s_snow" % sid)
		else:
			match sid:
				"campfire":
					sprite = ArtDB.get_prop_texture("campfire" if _burning() and ArtDB.has_prop_override("campfire") else "campfire_out")
				"stone_furnace":
					sprite = ArtDB.get_prop_texture("stone_furnace_lit" if (_burning() or _is_job_running()) else "stone_furnace")
				"wood_fence":
					if data_ref.get("gate_open", false):
						sprite = ArtDB.get_prop_texture("wood_fence_open")
					else:
						sprite = ArtDB.homestead.get("fence_%d" % _fence_mask(), ArtDB.get_prop_texture("wood_fence"))
				"wood_gate":
					sprite = ArtDB.get_prop_texture("wood_gate_open" if data_ref.get("gate_open", false) else "wood_gate")
				"ruin_chest":
					sprite = ArtDB.get_prop_texture("ruin_chest_open" if data_ref.get("opened",false) else "ruin_chest")
				_:
					sprite = ArtDB.get_prop_texture(sid)
			if season == "winter" and (GameManager.world_node == null or not GameManager.world_node.in_interior):
				_snow_overlay = ArtDB.homestead.get("snow/" + sid)

func _burning() -> bool:
	return float(data_ref.get("fuel",0.0)) > 0.0

func _is_job_running() -> bool:
	return data_ref.has("job") and KitchenRules.minutes_left(data_ref) > 0

func _update_world_position() -> void:
	var ts := float(WorldGenerator.TILE_SIZE)
	if kind == "structure":
		var sid := String(data_ref.get("id", ""))
		var sz := ConstructionScript.structure_size(sid)
		if not _enclosure_spec.is_empty():
			position = Vector2((tile_coord.x + sz.x * 0.5) * ts, tile_coord.y * ts + float(_enclosure_spec.shelter_px) - 4.0)
		else:
			position = Vector2((tile_coord.x + sz.x * 0.5) * ts, (tile_coord.y + sz.y) * ts - 4.0)
	else:
		position = Vector2((tile_coord.x + 0.5) * ts, (tile_coord.y + 0.85) * ts)

# 仅自然地物使用分区休眠。建筑的火光、加工进度、作物成熟等始终由原逻辑处理。
func set_near_camera(near_camera: bool) -> void:
	if _near_camera == near_camera or kind != "prop":
		return
	_near_camera = near_camera
	if not near_camera:
		self_modulate = Color.WHITE
		if shake_timer > 0.0:
			shake_timer = 0.0
			queue_redraw()
	_sync_processing()

func _sync_processing() -> void:
	set_process(_near_camera and (_animated_decor or _tall or _workstation or _plant or _tide_life or _is_hive or _is_ranch_hive or _is_ranch_yard or _is_trap or _is_pot or kind == "crop" or _light != null or shake_timer > 0.0))

func trigger_hit_shake() -> void:
	if not _near_camera:
		return
	shake_timer = 0.16
	set_process(true)
	queue_redraw()

func refresh() -> void:
	_cache_sprite()
	_sync_light()
	_is_hive = kind == "prop" and String(data_ref.get("type", "")) == "wild_hive"
	_is_ranch_hive = kind == "structure" and String(data_ref.get("id", "")) == "hive"
	_is_ranch_yard = kind == "structure" and bool(ItemDB.get_item(String(data_ref.get("id", ""))).get("ranch", false))
	_is_trap = kind == "structure" and String(data_ref.get("id", "")) == "trap"
	_is_pot = kind == "structure" and data_ref.id == "crab_pot"
	_was_working = _is_job_running()
	_sync_processing()
	if is_instance_valid(_yard_ground):
		_yard_ground.queue_redraw()
	if is_instance_valid(_yard_front):
		_yard_front.queue_redraw()
	queue_redraw()

func _sync_light() -> void:
	var want_light := false
	var radius_tiles := 0.0
	var col := Color(1.0, 0.68, 0.39, 1.0)
	if kind == "structure":
		var sid := String(data_ref.get("id", ""))
		var running := _is_job_running()
		if sid == "campfire" and _burning():
			want_light = true
			radius_tiles = 6.5
		elif sid == "stone_furnace" and (_burning() or running):
			want_light = true
			radius_tiles = 5.0
			col = Color(1.0, 0.62, 0.28, 1.0)
		elif sid == "farmhouse":
			want_light = true
			radius_tiles = 5.5
			col = Color(1.0, 0.79, 0.56, 1.0)
		elif sid == "cookpot" and running:
			want_light = true
			radius_tiles = 4.0
			col = Color(1.0, 0.72, 0.40, 1.0)
		elif sid == "bakery" and running:
			want_light = true
			radius_tiles = 4.4
			col = Color(1.0, 0.66, 0.34, 1.0)
		elif sid == "fryer" and running:
			want_light = true
			radius_tiles = 3.6
			col = Color(1.0, 0.76, 0.36, 1.0)
		elif sid == "shop_stall":
			want_light = true
			radius_tiles = 5.0
			col = Color(0.70, 0.38, 1.0, 1.0)
		elif sid == "wind_lantern":
			want_light = true
			radius_tiles = 4.0
			col = Color("#ffba64")
		elif sid == "tide_lamp":
			want_light = true
			radius_tiles = 4.5
			col = Color("#74efdb")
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
	var player := GameManager.player_node
	var has_player := is_instance_valid(player)
	var relative := (player.global_position - global_position) if has_player else Vector2(9999.0, 9999.0)
	var ax := absf(relative.x)
	var ay := absf(relative.y)
	var margin_x := 540.0 + _enclosure_size.x * 0.5
	var margin_y := 370.0 + _enclosure_size.y * 0.5
	var in_view := ax < margin_x and ay < margin_y

	if shake_timer > 0.0:
		shake_timer = maxf(0.0, shake_timer - delta)
		if in_view:
			queue_redraw()
		if shake_timer == 0.0 and not _tall and not _animated_decor and not _plant and not _tide_life and not _is_hive and not _is_ranch_hive and not _is_ranch_yard and not _is_trap and not _is_pot and not _workstation and kind != "crop" and _light == null:
			set_process(false)

	var anim_tick := false
	if in_view:
		_anim_accum += delta
		if _anim_accum >= 0.05:
			_anim_accum = fmod(_anim_accum, 0.05)
			anim_tick = true

	if _animated_decor and in_view:
		_decor_clock += delta
		if anim_tick:
			queue_redraw()
	if _is_pot:
		if anim_tick:
			queue_redraw()
		return
	if _workstation:
		var running_now := _is_job_running()
		if running_now != _was_working:
			_was_working = running_now
			_cache_sprite()
			_sync_light()
			if in_view:
				queue_redraw()
		var step := -1
		if data_ref.has("job"):
			var left := KitchenRules.minutes_left(data_ref)
			step = 24 if left==0 else clampi(floori(24.0*(1.0-left/maxf(1.0,float(data_ref.job.minutes)))),0,23)
		if step != _job_step:
			if _job_step >= 0 and _job_step < 24 and step == 24:
				SfxManager.play("cook_done", 0.04, -5.0)
			_job_step = step
			if in_view:
				queue_redraw()
		elif (step == 24 or running_now) and anim_tick:
			queue_redraw()

	if not in_view:
		if self_modulate.a < 0.999:
			self_modulate.a = 1.0
		if not _sparks.is_empty():
			_sparks.clear()
		if _light != null and ax < 900.0 and ay < 680.0:
			var w_far := 0.08 if GameManager.world_node.in_interior else TimeManager.night_weight()
			_light.energy = lerpf(0.015, 0.69 if data_ref.get("id", "") == "campfire" else 0.59, w_far)
		return

	if _tide_life and has_player:
		var distance := relative.length()
		var ptype_t := String(data_ref.type)
		if ptype_t == "sand_crab":
			var startled: bool = distance < 84.0 and not player.movement.is_sneaking
			_crab_visible = move_toward(_crab_visible,0.0 if startled else 1.0,delta * (6.0 if startled else 3.2))
			var frame_c := int(GameManager.world_node.atmosphere.elapsed*12.0)
			if frame_c != _shore_frame:
				_shore_frame = frame_c
				queue_redraw()
		elif ptype_t == "clam_pool" and not WorldGenerator.Shore.low_tide():
			var frame_p := int(GameManager.world_node.atmosphere.elapsed*8.0)
			if frame_p != _shore_frame:
				_shore_frame = frame_p
				queue_redraw()
		else:
			# 静态贝壳、低潮潮池与漂流宝物仅在闪光窗口（0.48s / 3.1s）内刷新，其余时间零重绘
			var k := fposmod(GameManager.world_node.atmosphere.elapsed + _wind_phase, 3.1)
			var active_glint := k < 0.50
			if active_glint:
				if anim_tick or not _glinting:
					_glinting = true
					queue_redraw()
			elif _glinting:
				_glinting = false
				queue_redraw()

	if (_tall or _plant or kind == "crop") and has_player:
		var occ_w := (_enclosure_size.x * 0.5 + 4.0) if not _enclosure_spec.is_empty() else (sprite.get_width() * 0.5 + 3.0 if sprite != null else 32.0)
		var occ_h := (float(_enclosure_spec.shelter_px) + ROOF_PAD) if not _enclosure_spec.is_empty() else (float(sprite.get_height()) if sprite != null else 48.0)
		if (_tall or kind == "crop") and (ax < occ_w + 48.0 and ay < occ_h + 64.0 or self_modulate.a < 0.999):
			var behind := ax < occ_w and relative.y < 0 and relative.y > -occ_h
			if kind == "crop":
				behind = behind and (data_ref.mature or data_ref.get("trellis", false) or data_ref.get("regrowing", false) or int(data_ref.days_grown) >= 3)
			self_modulate.a = move_toward(self_modulate.a, 0.46 if behind else 1.0, delta * 5.0)
		if kind == "crop" and data_ref.mature:
			var step := -1
			if ax < 420.0 and ay < 270.0:
				var tick := int(GameManager.world_node.atmosphere.elapsed * 10.0) + posmod(_variation, 121)
				if _bloom and not TimeManager.is_wet_weather() and TimeManager.get_phase() == "day" and TimeManager.get_season() != "winter":
					if tick%72 < 40:
						step = 10 + tick%72
				elif relative.length_squared() < 170.0*170.0 and tick%55 < 5:
					step = tick%55
			if step != _crop_fx:
				_crop_fx = step
				queue_redraw()
		if _plant:
			var now: float = GameManager.world_node.atmosphere.elapsed
			var wind := sin(now * 1.7 + _wind_phase) + 0.42*sin(now * 3.2 + _wind_phase*0.6)
			var strength := 1.4 if _tall else 0.8
			if TimeManager.is_wet_weather():
				strength *= 1.5
			if ax < 14.0 and ay < 16.0 and not _tall:
				wind += 3.0 * signf(-relative.x)
			var shift := roundi(wind * strength)
			if shift != _breeze:
				_breeze = shift
				queue_redraw()

	if _light != null:
		_flicker_time += delta * 6.5
		var weight := TimeManager.night_weight()
		if GameManager.world_node.in_interior:
			weight = 0.08
		var flicker := 0.08 * sin(_flicker_time) if data_ref.id in ["campfire","stone_furnace","cookpot","bakery","fryer"] else 0.0
		_light.energy = lerpf(0.015, 0.69 if data_ref.id == "campfire" else 0.59, weight)*(1.0+flicker)
		var frame := floori(_flicker_time*2.1) % 8
		if frame != _fire_frame and _glow != null:
			_fire_frame = frame
			_glow.queue_redraw()

	if (_is_hive or _is_ranch_hive) and anim_tick:
		if TimeManager.get_season() != "winter" and TimeManager.get_phase() == "day":
			queue_redraw()
	if _is_ranch_yard and anim_tick and GameManager.world_node != null:
		var yk := "%d,%d" % [tile_coord.x, tile_coord.y]
		var ydict: Dictionary = GameManager.world_node.ranch.yards.get(yk, {})
		if not ydict.is_empty():
			if not ydict.get("goods", []).is_empty() or GameManager.world_node.ranch.yard_needs_feed(yk):
				queue_redraw()
	if _is_trap and anim_tick and GameManager.world_node != null:
		var tkey_tr := "%d,%d" % [tile_coord.x, tile_coord.y]
		var ydict_tr: Dictionary = GameManager.world_node.ranch.yards.get(tkey_tr, {})
		if GameManager.world_node.ranch.trap_has_bunny(tkey_tr) or bool(ydict_tr.get("bait", false)):
			queue_redraw()

	if kind == "structure":
		var sid := String(data_ref.id)
		var running := _is_job_running()
		var emit := false
		var spark_mode := "ember" # "ember" | "steam" | "oil" | "flour" | "bubble" | "spore" | "milk" | "bake"
		var emit_rate := 6.0
		var spawn_x := 0.0
		var spawn_y := -18.0
		match sid:
			"campfire":
				emit = _burning()
				spark_mode = "ember"
				emit_rate = 9.0 if running else 6.0
				spawn_y = -18.0
			"stone_furnace":
				emit = _burning() or running
				spark_mode = "ember"
				emit_rate = 16.0 if running else 11.0
				spawn_y = -40.0
			"cookpot":
				emit = running
				spark_mode = "steam"
				emit_rate = 12.0
				spawn_y = -24.0
			"bakery":
				emit = running
				spark_mode = "bake"
				emit_rate = 10.0
				spawn_x = 9.0
				spawn_y = -36.0
			"fryer":
				emit = running
				spark_mode = "oil"
				emit_rate = 13.0
				spawn_y = -22.0
			"grain_mill":
				emit = running
				spark_mode = "flour"
				emit_rate = 11.0
				spawn_y = -8.0
			"kneading_board":
				emit = running
				spark_mode = "flour"
				emit_rate = 8.0
				spawn_y = -18.0
			"pickle_crock":
				emit = running
				spark_mode = "bubble"
				emit_rate = 6.0
				spawn_y = -26.0
			"compost_bin":
				emit = running
				spark_mode = "spore"
				emit_rate = 7.0
				spawn_y = -24.0
			"dairy":
				emit = running
				spark_mode = "milk"
				emit_rate = 9.0
				spawn_y = -26.0
			"farmhouse":
				emit = true
				spark_mode = "steam"
				emit_rate = 4.5
				spawn_x = 26.0
				spawn_y = -100.0
		if emit or not _sparks.is_empty():
			if emit and _rng.randf() < delta * emit_rate and _sparks.size() < 18:
				var vx := _rng.randf_range(-5.0, 5.0)
				var vy := _rng.randf_range(-28.0, -14.0)
				var sx := spawn_x + _rng.randf_range(-5.0, 5.0)
				var sy := spawn_y
				if spark_mode == "flour" and sid == "grain_mill":
					vx = _rng.randf_range(-3.0, 3.0)
					vy = _rng.randf_range(8.0, 18.0)
					sx = _rng.randf_range(-3.0, 3.0)
				elif spark_mode == "oil" or spark_mode == "milk":
					vx = _rng.randf_range(-16.0, 16.0)
					vy = _rng.randf_range(-36.0, -18.0)
				elif spark_mode == "ember" and sid == "stone_furnace":
					vx = _rng.randf_range(-11.0, 11.0)
					vy = _rng.randf_range(-38.0, -20.0)
				_sparks.append({"pos": Vector2(sx, sy), "vel": Vector2(vx, vy), "age": 0.0, "mode": spark_mode, "grav": 65.0 if spark_mode in ["oil", "milk"] else 0.0})
			for i in range(_sparks.size() - 1, -1, -1):
				var sp: Dictionary = _sparks[i]
				sp.age += delta
				sp.vel.y += float(sp.grav) * delta
				sp.pos += sp.vel * delta
				if sp.mode in ["steam", "bake", "spore", "ember"]:
					sp.pos.x += (sin(_flicker_time * 0.4 + sp.age * 3.0) + 0.8) * delta * 5.0
				var max_age := 0.55 if sp.mode in ["oil", "milk"] else 1.2
				if sp.age > max_age:
					_sparks.remove_at(i)
			if anim_tick:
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
	if data_ref.id == "wind_lantern":
		_glow.draw_texture_rect(ArtDB.get_glow(),Rect2(-30,-78,76,76),false,Color(1.0,0.73,0.28,0.47+0.07*sin(_flicker_time*2.6)))
		_glow.draw_rect(Rect2(5,-45,6,8),Color("#fff5a7"))
	elif data_ref.id == "tide_lamp":
		var glint := 0.5 + 0.08 * sin(_flicker_time * 2.5)
		_glow.draw_texture_rect(ArtDB.get_glow(),Rect2(-50,-78,100,100),false,Color(.32,.76,1.0,glint*.32))
		_glow.draw_texture_rect(ArtDB.get_glow(), Rect2(-26,-54,52,52), false, Color(0.4,1.0,0.94,glint))
		_glow.draw_rect(Rect2(-3,-31,6,7),Color("#fff9bb"))
	elif data_ref.id == "campfire" and _burning():
		var warmth:=sin(_flicker_time*1.4)*.045
		_glow.draw_texture_rect(ArtDB.get_glow(),Rect2(-54,-72,108,108),false,Color(1.0,.44,.12,.18+warmth))
		_glow.draw_texture_rect(ArtDB.get_glow(),Rect2(-24,-43,48,48),false,Color(1.0,0.5,0.07,.36+warmth))
		_glow.draw_texture(ArtDB.valley["fire_%d" % _fire_frame],Vector2(-11,-32))
	elif data_ref.id == "stone_furnace" and (_burning() or _is_job_running()):
		var pulse := 0.34 + 0.14 * sin(_flicker_time * 1.4)
		_glow.draw_texture_rect(ArtDB.get_glow(), Rect2(-18, -24, 36, 32), false, Color(1.0, 0.48, 0.10, pulse))
		_glow.draw_rect(Rect2(-4, -9, 8, 4), Color(1.0, 0.86, 0.45, 0.85))
	elif data_ref.id == "bakery" and _is_job_running():
		var pulse_b := 0.30 + 0.12 * sin(_flicker_time * 1.6)
		_glow.draw_texture_rect(ArtDB.get_glow(), Rect2(-16, -24, 32, 28), false, Color(1.0, 0.55, 0.16, pulse_b))
	elif data_ref.id == "fryer" and _is_job_running():
		var pulse_f := 0.28 + 0.10 * sin(_flicker_time * 1.9)
		_glow.draw_texture_rect(ArtDB.get_glow(), Rect2(-14, -20, 28, 22), false, Color(1.0, 0.68, 0.22, pulse_f))
	elif data_ref.id == "cookpot" and _is_job_running():
		var pulse_c := 0.26 + 0.10 * sin(_flicker_time * 1.5)
		_glow.draw_texture_rect(ArtDB.get_glow(), Rect2(-16, -22, 32, 26), false, Color(1.0, 0.58, 0.18, pulse_c))
	elif data_ref.id == "farmhouse" and not ArtDB.has_prop_override("farmhouse"):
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

func _draw_tide_life() -> void:
	var t: float = GameManager.world_node.atmosphere.elapsed
	if data_ref.type == "sand_crab":
		var phase := t*1.7 + _wind_phase
		var at := Vector2(11.0*sin(phase),-9.0+2.5*cos(phase*2.0))*_crab_visible
		if _crab_visible > 0.03:
			draw_set_transform(Vector2(0,-7)+at.round(),0,Vector2(1,0.42+0.58*_crab_visible))
			draw_texture(ArtDB.expedition["crab_%d" % (int(t*7)%2)],Vector2(-10,-10),Color(1,1,1,_crab_visible))
			draw_set_transform(Vector2.ZERO)
		elif fposmod(t+_wind_phase,1.8) < 0.45:
			draw_circle(Vector2(2,-11),1.3,Color("#fff2cb"))
	elif data_ref.type == "clam_pool" and not WorldGenerator.Shore.low_tide():
		draw_texture(ArtDB.get_prop_texture("pool_full"),Vector2(-16,-23))
		draw_texture(ArtDB.valley["ripple_%d" % (int(t*8)%8)],Vector2(-14,-16))
	else:
		var k := fposmod(t+_wind_phase,3.1)
		if k < 0.48:
			var r := sin(k/0.48*PI)*4.0
			draw_line(Vector2(3,-18-r),Vector2(3,-18+r),Color("#fffbd2"),1.6)
			draw_line(Vector2(3-r,-18),Vector2(3+r,-18),Color.WHITE,1.4)

func _draw_pot() -> void:
	var phase: float = GameManager.world_node.atmosphere.elapsed * 2.5 + _wind_phase
	var full: bool = GameManager.world_node.fishery.ready(data_ref)
	var bob := roundf(sin(phase) * 1.5 + (sin(phase*4.0) if full else 0.0))
	draw_texture(ArtDB.valley["ripple_%d" % (floori(phase*3.0)%8)],Vector2(-14,-9))
	draw_texture(sprite,Vector2(-sprite.get_width()*0.5,-sprite.get_height()+3+bob))
	if data_ref.has("catch"):
		var tint := Color("#ffd854") if full else Color("#9affdb")
		draw_circle(Vector2(8,-25+bob),3.0,tint)
		if full:
			draw_rect(Rect2(-10,-48+bob,20,20),Color("#502839"))
			draw_rect(Rect2(-9,-47+bob,18,18),Color("#fff1ac"))
			draw_texture_rect(ArtDB.get_item_icon(data_ref["catch"]),Rect2(-8,-46+bob,16,16),false)
		else:
			var minutes: float = GameManager.world_node.fishery.POT_BAITS[data_ref.bait]
			var progress := clampf(1.0-(float(data_ref.finish)-TimeManager.game_minutes())/minutes,0.0,1.0)
			draw_rect(Rect2(-12,3,24,4),Color("#271b33"))
			draw_rect(Rect2(-11,4,22*progress,2),tint)

func _draw_workstation_anim(sid: String, draw_pos: Vector2) -> void:
	var t := float(Time.get_ticks_msec()) * 0.001 + _wind_phase
	match sid:
		"cookpot":
			# 锅内沸腾气泡与翻滚汤花
			for bi in 4:
				var bt := fposmod(t * 2.2 + bi * 0.27, 1.0)
				var bx := -7.0 + float(bi) * 4.6 + sin(t * 3.0 + bi) * 1.2
				var by := -25.0 - bt * 5.0
				var r := 2.4 * sin(bt * PI) + 0.8
				var col := Color("#ffe082") if bi % 2 == 0 else Color("#ffab6b")
				draw_circle(Vector2(bx, by).round(), r, col)
				if bt < 0.7:
					draw_rect(Rect2(Vector2(bx - 1, by - 1).round(), Vector2(1, 1)), Color.WHITE)
			# 灶底火焰闪烁
			var fh := 2.0 + sin(t * 15.0) * 1.5
			draw_rect(Rect2(-6, -9 - fh, 12, 3 + fh), Color("#ff6f1f", 0.85))
			draw_rect(Rect2(-3, -8, 6, 3), Color("#fff176", 0.9))
		"stone_furnace":
			# 炉膛呼吸火苗与鼓风红光
			var fh2 := roundf(2.0 + sin(t * 16.0) * 1.5)
			draw_rect(Rect2(-5, -9 - fh2, 10, 4 + fh2), Color("#ff6d00", 0.9))
			draw_rect(Rect2(-3, -8 - fh2 * 0.5, 6, 3 + fh2 * 0.5), Color("#fff176", 0.95))
		"bakery":
			# 砖砌烤炉内跃动火舌
			for fi in 3:
				var fx := -5.0 + float(fi) * 5.0
				var fh3 := 3.0 + sin(t * 14.0 + fi * 2.1) * 1.8
				draw_rect(Rect2(fx - 1.5, -9.0 - fh3, 3.0, fh3 + 2.0), Color("#ff7024"))
				draw_rect(Rect2(fx - 0.5, -8.0 - fh3 * 0.5, 2.0, fh3 * 0.6), Color("#fff08a"))
		"fryer":
			# 油炸锅沸油气泡与底部灶火
			for oi in 5:
				var ot := fposmod(t * 3.1 + oi * 0.21, 1.0)
				var ox := -8.0 + float(oi) * 4.0 + sin(t * 5.0 + oi) * 1.0
				var oy := -22.0 - ot * 3.0
				draw_circle(Vector2(ox, oy).round(), 1.2 + 1.4 * sin(ot * PI), Color("#ffea75"))
			var ffl := 2.0 + sin(t * 17.0) * 1.2
			draw_rect(Rect2(-5, -7 - ffl, 10, 3 + ffl), Color("#ff6d1f", 0.88))
		"grain_mill":
			# 手摇石磨木柄环绕转动 + 磨粉流
			var ang := t * 4.8
			var knob := Vector2(cos(ang) * 9.0, -25.0 + sin(ang) * 3.2)
			draw_line(Vector2(0, -25), knob, Color("#5c3324"), 2.2)
			draw_rect(Rect2(knob + Vector2(-2, -7), Vector2(4, 8)), Color("#8f5330"))
			draw_rect(Rect2(knob + Vector2(-1, -6), Vector2(2, 6)), Color("#e5a55d"))
			# 磨嘴洒出的面粉流
			var stream_a := 0.65 + 0.35 * sin(t * 18.0)
			draw_rect(Rect2(-1, -11, 3, 6), Color(1.0, 0.98, 0.90, stream_a))
		"kneading_board":
			# 擀面杖在面团上来回滚动
			var slide := sin(t * 6.5) * 5.0
			var squish := 1.0 + sin(t * 13.0) * 0.14
			draw_set_transform(Vector2(2, -17), 0.0, Vector2(squish, 1.0 / squish))
			draw_circle(Vector2.ZERO, 4.5, Color("#fff3d6"))
			draw_set_transform(Vector2.ZERO)
			var p0 := Vector2(-7 + slide, -15)
			var p1 := Vector2(10 + slide, -21)
			draw_line(p0, p1, Color("#4e282a"), 5.0)
			draw_line(p0, p1, Color("#d88841"), 3.0)
			draw_line(p0 + Vector2(0, -1), p1 + Vector2(0, -1), Color("#fdc96c"), 1.2)
		"pickle_crock":
			# 腌菜缸发酵吐泡与缸盖微颤
			var bob_lid := roundf(sin(t * 9.0) * 1.0)
			draw_rect(Rect2(-6, -32 + bob_lid, 12, 2), Color("#ffdf8c", 0.7))
			for pi in 3:
				var pt := fposmod(t * 1.8 + pi * 0.34, 1.0)
				var px_b := -5.0 + float(pi) * 5.0 + sin(t * 3.0 + pi) * 1.5
				var py_b := -28.0 - pt * 10.0
				draw_arc(Vector2(px_b, py_b), 2.0 * sin(pt * PI) + 0.7, 0, TAU, 8, Color(0.75, 0.98, 0.88, 1.0 - pt), 1.2)
		"compost_bin":
			# 堆肥箱温热发酵波纹与环绕孢子小飞虫
			for si in 2:
				var sa := t * 2.8 + si * PI
				var sp_p := Vector2(cos(sa) * 11.0, -28.0 + sin(sa * 2.0) * 3.5).round()
				draw_rect(Rect2(sp_p, Vector2(2, 2)), Color("#3e2824"))
				draw_rect(Rect2(sp_p + Vector2(0, -1), Vector2(2, 1)), Color("#d9f79c"))
		"dairy":
			# 乳品桶木制搅拌杆上下捣动！
			var pump := roundf(sin(t * 8.5) * 4.0)
			draw_rect(Rect2(-3, -40 + pump, 6, 13), Color("#4e282a"))
			draw_rect(Rect2(-2, -39 + pump, 4, 11), Color("#d68b48"))
			draw_rect(Rect2(-7, -42 + pump, 14, 4), Color("#4e282a"))
			draw_rect(Rect2(-6, -41 + pump, 12, 2), Color("#a55b33"))
		"campfire":
			# 篝火架烤食物可视化
			if data_ref.has("job"):
				var r_bob := roundf(sin(t * 5.0) * 1.5)
				draw_line(Vector2(-12, -8), Vector2(-12, -24), Color("#5c3324"), 2.0)
				draw_line(Vector2(12, -8), Vector2(12, -24), Color("#5c3324"), 2.0)
				draw_line(Vector2(-13, -23), Vector2(13, -23), Color("#a55b33"), 2.0)
				var ftex := ArtDB.get_item_icon(String(data_ref.job.output))
				if ftex != null:
					draw_texture_rect(ftex, Rect2(-8, -31 + r_bob, 16, 16), false)

func _draw_ranch_indicators() -> void:
	if GameManager.world_node == null:
		return
	var ykey := "%d,%d" % [tile_coord.x, tile_coord.y]
	var ranch = GameManager.world_node.ranch
	var ydict: Dictionary = ranch.yards.get(ykey, {})
	if ydict.is_empty():
		return
	var sid := String(data_ref.get("id", ""))
	# 1. 大型露天畜舍内置饲料槽填充可视化
	if not _enclosure_spec.is_empty():
		var has_food: bool = float(ydict.get("feed", 0.0)) >= 1.0 or bool(ranch.has_feed_slot_items(ykey))
		if has_food:
			var fill_tex: Texture2D = ArtDB.homestead.get("enclosure/trough_fill")
			if fill_tex != null:
				var top_left := Vector2(-_enclosure_size.x * 0.5, -(float(_enclosure_spec.shelter_px) - 4.0))
				var toff: Vector2 = _enclosure_spec.trough_off
				var tw: float = float(_enclosure_spec.get("trough_w", 48.0))
				draw_texture_rect(fill_tex, Rect2(top_left + toff + Vector2(2, -3), Vector2(tw - 4, 11)), false)
	# 2. 独立饲料槽槽内食物图标小提示
	if sid == "trough":
		var fslots: Array = ydict.get("feed_slots", [])
		var shown := 0
		for fs in fslots:
			if fs != null:
				var itex := ArtDB.get_item_icon(String(fs.id))
				if itex != null:
					draw_texture_rect(itex, Rect2(-22 + shown * 15, -36, 14, 14), false)
				shown += 1
				if shown >= 3:
					break
	# 3. 养蜂箱环绕蜜蜂动画
	if sid == "hive" and TimeManager.get_season() != "winter" and TimeManager.get_phase() == "day":
		var now_h: float = float(Time.get_ticks_msec()) * 0.0028 + _wind_phase
		for bi in range(3):
			var ba: float = now_h * (1.25 + float(bi) * 0.3) + float(bi) * TAU / 3.0
			var bp := Vector2(roundf(cos(ba) * (14.0 + float(bi) * 2.2)), roundf(-24.0 + sin(ba * 1.8) * 6.0))
			draw_rect(Rect2(bp + Vector2(-1, -1), Vector2(3, 2)), Color("#3e2723"))
			draw_rect(Rect2(bp, Vector2(2, 1)), Color("#ffca28"))
	# 4. 待收取产物气泡 & 缺草预警标识
	var top_y := -(float(_enclosure_spec.shelter_px) + ROOF_PAD + 8.0) if not _enclosure_spec.is_empty() else (-(float(sprite.get_height()) + 8.0) if sprite != null else -44.0)
	var bob := roundf(sin(float(Time.get_ticks_msec()) * 0.006 + _wind_phase) * 2.0)
	var goods: Array = ydict.get("goods", [])
	if not goods.is_empty() and sid != "trap":
		var bx := -10.0
		draw_rect(Rect2(bx, top_y - 16 + bob, 20, 20), Color("#4e2a1e"))
		draw_rect(Rect2(bx + 1, top_y - 15 + bob, 18, 18), Color("#ffefa7"))
		draw_texture_rect(ArtDB.get_item_icon(String(goods[0].id)), Rect2(bx + 2, top_y - 14 + bob, 16, 16), false)
		draw_rect(Rect2(-2, top_y + 4 + bob, 4, 3), Color("#ffdf79"))
	if ranch.yard_needs_feed(ykey):
		var wx := 14.0 if not goods.is_empty() else -9.0
		draw_rect(Rect2(wx, top_y - 14 + bob, 18, 18), Color("#4a1818"))
		draw_rect(Rect2(wx + 1, top_y - 13 + bob, 16, 16), Color("#e53935"))
		draw_string(ThemeDB.fallback_font, Vector2(wx + 1, top_y - 1 + bob), "!", HORIZONTAL_ALIGNMENT_CENTER, 16, 12, Color("#fff59d"))

func _draw() -> void:
	if data_ref.is_empty():
		return
	if sprite == null:
		return
	if _is_pot:
		_draw_pot()
		return
	var season := TimeManager.get_season()
	var sz := sprite.get_size()
	var draw_pos := Vector2(-sz.x * 0.5, -sz.y + 4)
	if not _enclosure_spec.is_empty():
		draw_pos = Vector2(-_enclosure_size.x * 0.5, -(float(_enclosure_spec.shelter_px) - 4.0) - ROOF_PAD)
	if shake_timer > 0:
		draw_pos.x += roundf(sin(shake_timer * 75.0)*3)
	var sid_cur := String(data_ref.get("id", "")) if kind == "structure" else ""
	var running_job := kind == "structure" and _is_job_running()
	if running_job and sid_cur in ["cookpot", "pickle_crock", "grain_mill"]:
		draw_pos.y += roundf(sin(float(Time.get_ticks_msec()) * 0.015 + _wind_phase) * 0.7)
	var tint := Color.WHITE
	if kind == "crop" and not data_ref.get("mature",false) and not ItemDB.is_crop_in_season(data_ref.id, season):
		tint = Color(0.72, 0.76, 0.84, 0.92)
	elif kind == "prop" and data_ref.type == "berry_bush" and season == "winter":
		tint = Color(0.88,0.9,1.55)
	_draw_sway(sprite,draw_pos,tint)
	if _snow_overlay != null:
		draw_texture(_snow_overlay, draw_pos)
	# 储物木箱色标与徽章图标
	if sid_cur in ["aquarium","display_plinth","farm_sign","wind_lantern"]:
		preload("res://assets/decor_art.gd").overlay(self,data_ref,_decor_clock)
	if kind == "structure" and sid_cur == "chest":
		var tint_key := String(data_ref.get("tint", ""))
		if CHEST_TINTS.has(tint_key):
			var c_col: Color = CHEST_TINTS[tint_key]
			draw_rect(Rect2(draw_pos + Vector2(6, 9), Vector2(24, 5)), c_col * Color(1, 1, 1, 0.82))
			draw_rect(Rect2(draw_pos + Vector2(6, 9), Vector2(24, 1)), c_col.lightened(0.35))
		var badge_id := String(data_ref.get("badge", ""))
		if not badge_id.is_empty():
			var btex := ArtDB.get_item_icon(badge_id)
			if btex != null:
				draw_rect(Rect2(-8, -16, 16, 15), Color("#3a2232d8"))
				draw_rect(Rect2(-7, -15, 14, 13), Color("#f5e3be"))
				draw_texture_rect(btex, Rect2(-6, -14, 12, 12), false)
	if _tide_life:
		_draw_tide_life()
	if running_job or (sid_cur == "stone_furnace" and _burning()):
		_draw_workstation_anim(sid_cur, draw_pos)
	if _job_step>=0 and data_ref.has("job"):
		if _job_step==24:
			var bob := roundf(sin(float(Time.get_ticks_msec()) * 0.006) * 2.0)
			draw_rect(Rect2(-10,-56+bob,20,20),Color("#532c26"))
			draw_rect(Rect2(-9,-55+bob,18,18),Color("#ffefa7"))
			draw_texture_rect(ArtDB.get_item_icon(data_ref.job.output),Rect2(-8,-54+bob,16,16),false)
			draw_rect(Rect2(-2,-36+bob,4,3),Color("#ffdf79"))
		else:
			var pulse := 0.85 + 0.15 * sin(float(Time.get_ticks_msec()) * 0.01)
			draw_rect(Rect2(-13,-47,26,5),Color("#301d29"))
			draw_rect(Rect2(-12,-46,24,3),Color("#77442e"))
			draw_rect(Rect2(-12,-46,maxi(1,_job_step),3),Color("#ffca6a") * Color(1, 1, 1, pulse))
	if _crop_fx >= 0:
		_draw_crop_fx()
	if _fruit != null:
		_draw_sway(_fruit,draw_pos,tint)
	for sp in _sparks:
		var max_a := 0.55 if sp.mode in ["oil", "milk"] else 1.2
		var u := clampf(float(sp.age) / max_a, 0.0, 1.0)
		match String(sp.mode):
			"steam", "bake":
				var r := roundf(2.2 + 4.2 * u)
				draw_texture_rect(ArtDB.get_glow(), Rect2(sp.pos - Vector2.ONE * r, Vector2.ONE * 2 * r), false, Color(0.98, 0.94, 0.91, 0.72 * (1.0 - u)))
				if sp.mode == "bake" and u < 0.45:
					draw_rect(Rect2((sp.pos as Vector2).round(), Vector2(1, 2)), Color(1.0, 0.78, 0.25, 1.0 - u * 2.0))
			"oil":
				draw_rect(Rect2((sp.pos as Vector2).round(), Vector2(2, 2)), Color(1.0, 0.88, 0.35, 1.0 - u))
			"milk":
				draw_rect(Rect2((sp.pos as Vector2).round(), Vector2(2, 2)), Color(1.0, 0.99, 0.94, 1.0 - u))
			"flour":
				draw_rect(Rect2((sp.pos as Vector2).round(), Vector2(2, 2)), Color(0.98, 0.96, 0.88, 0.85 * (1.0 - u)))
			"bubble":
				draw_arc((sp.pos as Vector2).round(), 1.6 + u * 1.4, 0, TAU, 8, Color(0.75, 0.98, 0.88, 1.0 - u), 1.0)
			"spore":
				var r2 := roundf(2.0 + 3.0 * u)
				draw_texture_rect(ArtDB.get_glow(), Rect2(sp.pos - Vector2.ONE * r2, Vector2.ONE * 2 * r2), false, Color(0.76, 0.94, 0.58, 0.65 * (1.0 - u)))
			_:
				var p_em := (sp.pos as Vector2).round()
				draw_rect(Rect2(p_em, Vector2(3, 3)), Color(1.0, 0.45, 0.12, 0.92 * (1.0 - u)))
				draw_rect(Rect2(p_em + Vector2(1, 1), Vector2(1, 1)), Color(1.0, 0.94, 0.55, 1.0 - u))

	if kind == "prop" and String(data_ref.get("type", "")) == "wild_hive":
		if TimeManager.get_season() != "winter" and TimeManager.get_phase() == "day":
			var now_h: float = float(Time.get_ticks_msec()) * 0.0028 + _wind_phase
			for bi in range(3):
				var ba: float = now_h * (1.2 + float(bi) * 0.35) + float(bi) * TAU / 3.0
				var bp := Vector2(roundf(cos(ba) * (13.0 + float(bi) * 2.5)), roundf(-18.0 + sin(ba * 1.9) * 6.0))
				draw_rect(Rect2(bp + Vector2(-1, -1), Vector2(3, 2)), Color("#3e2723"))
				draw_rect(Rect2(bp, Vector2(2, 1)), Color("#ffca28"))
	if kind == "structure":
		if _is_ranch_yard:
			_draw_ranch_indicators()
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
