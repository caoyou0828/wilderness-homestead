class_name DroppedItem
extends Node2D
## 世界地面掉落物（随槽位保存所在空间、数量和物品属性）

var indoor := false
var item_id: String = "wood"
var count: int = 1
var quality: int = 0
var custom_meta: Dictionary = {}
var pickup_delay: float = 0.32
var _must_leave_first: bool = false
var _age: float = 0.0
var _vel: Vector2 = Vector2.ZERO
var _z: float = 0.0
var _vz: float = 0.0
var _magnet_t: float = 0.0
var _last_bob_px: int = -999

func setup(p_id: String, p_count: int, scatter: bool = true) -> void:
	add_to_group("pasture_pickups")
	item_id = p_id
	count = p_count
	if scatter:
		var ang := randf() * TAU
		_vel = Vector2.RIGHT.rotated(ang) * randf_range(42.0, 92.0)
		_z = 3.0
		_vz = randf_range(105.0, 155.0)

func setup_player_drop(p_id: String, p_count: int, throw_dir: Vector2, meta: Dictionary = {}) -> void:
	add_to_group("pasture_pickups")
	item_id = p_id
	count = p_count
	custom_meta = meta.duplicate(true)
	quality = int(custom_meta.get("quality", 0))
	pickup_delay = 2.2
	_must_leave_first = true
	var dir := throw_dir.normalized() if throw_dir.length_squared() > 0.01 else Vector2.DOWN
	_vel = dir * 98.0
	_z = 10.0
	_vz = 115.0

func set_location_active(inside: bool) -> void:
	visible = indoor == inside
	set_process(visible)

static func snapshot_all(root: Node2D) -> Array:
	var drops := []
	for drop in root.get_children():
		if drop is DroppedItem and not drop.is_queued_for_deletion():
			drops.append({
				"id": drop.item_id, "count": drop.count, "quality": drop.quality,
				"meta": drop.custom_meta.duplicate(true), "indoor": drop.indoor,
				"pos": [drop.position.x, drop.position.y],
				"delay": maxf(0.0, drop.pickup_delay - drop._age), "leave": drop._must_leave_first
			})
	return drops

static func restore(root: Node2D, entry: Dictionary) -> void:
	var drop := DroppedItem.new()
	root.add_child(drop)
	drop.setup(entry.id, int(entry.count), false)
	drop.position = Vector2(entry.pos[0], entry.pos[1])
	drop.indoor = bool(entry.get("indoor", false))
	drop.custom_meta = entry.get("meta", {}).duplicate(true)
	drop.quality = clampi(int(entry.get("quality", 0)), 0, 3)
	drop.pickup_delay = maxf(0.0, float(entry.get("delay", 0.0)))
	drop._must_leave_first = bool(entry.get("leave", false))

func _process(delta: float) -> void:
	if not GameManager.in_game or GameManager.ui_modal_open or TimeManager.paused or is_queued_for_deletion():
		return
	_age += delta
	var active_motion := false
	if _vel.length_squared() > 1.0:
		active_motion = true
		var next_pos := position + _vel * delta
		if GameManager.world_node == null or GameManager.world_node.is_circle_walkable(next_pos, 6.0):
			position = next_pos
		else:
			_vel = Vector2.ZERO
		_vel = _vel.move_toward(Vector2.ZERO, 240.0 * delta)

	if _z > 0.0 or _vz != 0.0:
		active_motion = true
		_vz -= 540.0 * delta
		_z += _vz * delta
		if _z <= 0.0:
			_z = 0.0
			if absf(_vz) > 42.0:
				_vz = absf(_vz) * 0.42
				_vel *= 0.78
			else:
				_vz = 0.0

	if GameManager.player_node != null:
		var p_pos := GameManager.player_node.global_position
		var d := global_position.distance_to(p_pos)
		if _must_leave_first and d > 54.0:
			_must_leave_first = false
		if _age >= pickup_delay and not _must_leave_first and d < 66.0:
			active_motion = true
			_magnet_t = minf(1.0, _magnet_t + delta * 4.6)
			var spd := lerpf(155.0, 470.0, _magnet_t * _magnet_t)
			var to_p := (p_pos - global_position)
			var dir := to_p.normalized() if to_p.length_squared() > 0.01 else Vector2.ZERO
			var arc := dir.orthogonal() * (sin(_magnet_t * PI) * 26.0 * (1.0 - _magnet_t))
			global_position = global_position.move_toward(p_pos, spd * delta) + arc * delta
			_z = move_toward(_z, 8.0 * _magnet_t, 55.0 * delta)
			if global_position.distance_to(p_pos) < 21.0:
				var meta := custom_meta.duplicate(true)
				if quality > 0:
					meta["quality"] = quality
				var rem := GameManager.add_item(item_id, count, meta)
				var picked := count - rem
				if picked > 0:
					SfxManager.play("pickup", 0.12)
					EventBus.floating_text_requested.emit(p_pos + Vector2(0, -38), "+%d %s%s" % [picked, ItemDB.get_item_name(item_id), SoilRules.quality_name(quality) if quality>0 else ""], Color("#fff59d"))
				if rem <= 0:
					queue_free()
					return
				else:
					count = rem
					_magnet_t = 0.0
					pickup_delay = _age + 1.0
		elif _magnet_t > 0.0:
			_magnet_t = maxf(0.0, _magnet_t - delta * 4.0)
			active_motion = true

	if active_motion:
		queue_redraw()
		return
	var view := (get_canvas_transform().affine_inverse() * get_viewport_rect()).grow(44.0)
	if not view.has_point(global_position):
		return
	var bob_px := roundi(sin(_age * 5.0) * 2.5)
	if bob_px != _last_bob_px:
		_last_bob_px = bob_px
		queue_redraw()

func _draw() -> void:
	var bob := roundf(sin(_age * 5.0) * 2.5) - _z
	var sh_scale := clampf(1.0 - _z / 38.0, 0.48, 1.0)
	draw_circle(Vector2(0, 5), 6.0 * sh_scale, Color(0, 0, 0, 0.25 * sh_scale))
	var tex := ArtDB.get_item_icon(item_id)
	if tex != null:
		draw_texture(tex, Vector2(-12, -14 + bob))
	if quality > 0:
		var mark := SoilRules.quality_name(quality)
		var at := Vector2(-12,-10+bob)
		draw_string_outline(ThemeDB.fallback_font,at,mark,HORIZONTAL_ALIGNMENT_CENTER,24,8,2,Color("#532636"))
		draw_string(ThemeDB.fallback_font,at,mark,HORIZONTAL_ALIGNMENT_CENTER,24,8,Color("#ffda48"))
	if count > 1:
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(3, 6 + bob), str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
