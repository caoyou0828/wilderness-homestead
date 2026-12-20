extends Camera2D
## 用户倍率与飞行拉远叠加。所有取景变化都经过同一处，保持室内边界对称。
const GROUND := 1.75
const AIR := 1.24
const TILE := WorldGenerator.TILE_SIZE
var _room := Vector2i.ZERO
var _altitude := 0.0
var _look_ahead := Vector2.ZERO
var _trauma := 0.0
var _shake_time := 0.0

func _ready() -> void:
	position_smoothing_enabled = true
	position_smoothing_speed = 9.0
	Preferences.camera_scale_changed.connect(_apply_zoom)
	get_viewport().size_changed.connect(_update_limits)
	_apply_zoom()

func configure(room: Vector2i) -> void:
	_room = room
	if _room != Vector2i.ZERO:
		_look_ahead = Vector2.ZERO
	_update_limits()

func reset_feel() -> void:
	_look_ahead = Vector2.ZERO
	_trauma = 0.0
	offset = Vector2.ZERO

func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)

func update_feel(delta: float, move_vel: Vector2, sprinting: bool) -> void:
	var dt := minf(delta, 0.05)
	var target_ahead := Vector2.ZERO
	if _room == Vector2i.ZERO and move_vel.length_squared() > 25.0:
		target_ahead = move_vel.limit_length(240.0) * (0.085 if sprinting else 0.06)
	_look_ahead = _look_ahead.lerp(target_ahead, 1.0 - exp(-4.8 * dt))
	if _look_ahead.length_squared() < 0.04 and target_ahead == Vector2.ZERO:
		_look_ahead = Vector2.ZERO

	var shake := Vector2.ZERO
	if _trauma > 0.001:
		_shake_time += dt
		var mag := _trauma * _trauma * 3.6
		shake = Vector2(sin(_shake_time * 49.0), cos(_shake_time * 57.0)) * mag
		_trauma = maxf(0.0, _trauma - dt * 3.8)
	offset = _look_ahead + shake

func set_altitude(height: float) -> void:
	if is_equal_approx(_altitude, height):
		return
	_altitude = height
	_apply_zoom()

func _apply_zoom() -> void:
	var base := lerpf(GROUND, AIR, clampf(_altitude / 48.0, 0.0, 1.0))
	zoom = Vector2.ONE * base * Preferences.camera_scale
	_update_limits()
	force_update_scroll()

func _update_limits() -> void:
	if _room == Vector2i.ZERO:
		limit_left = 0
		limit_top = 0
		limit_right = int(GameManager.world_node.generator.size) * TILE
		limit_bottom = int(GameManager.world_node.generator.size) * TILE
		return
	var room_size := _room * TILE
	var view_size := get_viewport_rect().size / zoom
	var margin := Vector2i(((view_size - Vector2(room_size)) / 2.0).ceil()).max(Vector2i(280, 180))
	limit_left = -margin.x
	limit_top = -margin.y
	limit_right = room_size.x + margin.x
	limit_bottom = room_size.y + margin.y
