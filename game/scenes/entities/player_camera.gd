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
var _kick := Vector2.ZERO
var _kick_vel := Vector2.ZERO

func _ready() -> void:
	position_smoothing_enabled = true
	position_smoothing_speed = 9.0
	Preferences.camera_scale_changed.connect(_apply_zoom)
	get_viewport().size_changed.connect(_apply_zoom)
	Preferences.ui_scale_changed.connect(_apply_zoom)
	_apply_zoom()

func configure(room: Vector2i) -> void:
	_room = room
	if _room != Vector2i.ZERO:
		_look_ahead = Vector2.ZERO
	_apply_zoom()

func reset_feel() -> void:
	_look_ahead = Vector2.ZERO
	_trauma = 0.0
	_kick = Vector2.ZERO
	_kick_vel = Vector2.ZERO
	offset = Vector2.ZERO

func add_trauma(amount: float, dir: Vector2 = Vector2.ZERO) -> void:
	var s := clampf(amount, 0.0, 1.4)
	if dir.length_squared() > 0.001:
		var n := dir.normalized()
		_kick_vel = (_kick_vel + n * (115.0 * s)).limit_length(210.0)
		_trauma = clampf(_trauma + s * 0.42, 0.0, 0.72)
	else:
		_trauma = clampf(_trauma + s * 0.85, 0.0, 1.0)

func update_feel(delta: float, move_vel: Vector2, sprinting: bool) -> void:
	var dt := minf(delta, 0.05)
	var target_ahead := Vector2.ZERO
	if _room == Vector2i.ZERO and move_vel.length_squared() > 25.0:
		target_ahead = move_vel.limit_length(240.0) * (0.085 if sprinting else 0.06)
	_look_ahead = _look_ahead.lerp(target_ahead, 1.0 - exp(-4.8 * dt))
	if _look_ahead.length_squared() < 0.04 and target_ahead == Vector2.ZERO:
		_look_ahead = Vector2.ZERO

	# 定向短促推镜弹簧回弹：顺发力方向干脆前推后迅速归位，减少无方向眩晕感
	_kick_vel += (-_kick * 340.0 - _kick_vel * 24.0) * dt
	_kick = (_kick + _kick_vel * dt).limit_length(7.5)
	if _kick.length_squared() < 0.01 and _kick_vel.length_squared() < 0.2:
		_kick = Vector2.ZERO
		_kick_vel = Vector2.ZERO

	var shake := Vector2.ZERO
	if _trauma > 0.001:
		_shake_time += dt
		var mag := _trauma * _trauma * 2.4
		shake = Vector2(sin(_shake_time * 54.0), cos(_shake_time * 63.0)) * mag
		_trauma = maxf(0.0, _trauma - dt * 5.2)
	offset = _look_ahead + _kick + shake

func set_altitude(height: float) -> void:
	if is_equal_approx(_altitude, height):
		return
	_altitude = height
	_apply_zoom()

func _apply_zoom() -> void:
	var base := lerpf(GROUND, AIR, clampf(_altitude / 48.0, 0.0, 1.0))
	if _room!=Vector2i.ZERO:
		# 默认镜头看得到窗楣和门槛，底部给手持提示及物品栏留出空间。
		var size:=get_viewport_rect().size
		base=minf(1.68,(size.y-140*Preferences.ui_scale)/452.0)
		base=maxf(0.85,minf(base,(size.x-456*Preferences.ui_scale)/float(_room.x*TILE)))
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
	var horizontal:=maxi(24,ceili((view_size.x-room_size.x)*.5))
	var bottom:=ceili(138*Preferences.ui_scale/zoom.y)
	var extra:=maxi(0,ceili((view_size.y-55-room_size.y-bottom)*.5))
	limit_left=-horizontal
	limit_top=-55-extra
	limit_right=room_size.x+horizontal
	limit_bottom=room_size.y+bottom+extra
