extends RefCounted
## Presentation state follows real displacement with continuous gait, spring squash-and-stretch, and combo rhythm.
const STEP_PIXELS := 23.0
const BOW_RELEASE := 0.46
const SLASH_CONTACT := 0.32
const PICK_CONTACT := 0.56

static func contact_time(name: String) -> float:
	match name:
		"bow": return BOW_RELEASE
		"pick": return PICK_CONTACT
		"weapon", "sickle": return SLASH_CONTACT
		"punch": return 0.27
		"watering_can", "refill": return 0.30
		_: return 0.36

var elapsed := 0.0
var distance := 0.0
var stride := -1
var sprinting := false
var action := ""
var progress := 0.0
var focus := Vector2.DOWN
var held_id := ""
var duration := 0.0

# 连续步态与二次运动状态
var gait_phase := 0.0
var move_blend := 0.0
var sprint_blend := 0.0
var sneak_blend := 0.0
var dash_blend := 0.0
var tilt := 0.0
var squash := 0.0
var flip_squeeze := 1.0
var combo := 1

var _squash_vel := 0.0
var _vel_smooth := Vector2.ZERO
var _vel_lag := Vector2.ZERO
var _last_delta := 1.0 / 60.0
var _last_lr := 0.0
var _combo_timer := 0.0
var _hitstop := 0.0
var _last_foot := 0
var _last_brake := -1.0
var _dash_echoes: Array[Dictionary] = []
var _foot_fx: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

func play(name: String, aim: Vector2, length: float, item := "") -> void:
	_hitstop = 0.0
	if name in ["weapon", "sickle", "punch"]:
		combo = -combo if _combo_timer > 0.0 else 1
		_combo_timer = 0.95
	else:
		combo = 1
	action = name
	focus = aim.normalized() if aim.length_squared() > 0.01 else Vector2.DOWN
	progress = 0.0
	duration = maxf(length, 0.01)
	held_id = item
	if name in ["axe", "pickaxe", "hoe", "sickle", "weapon", "punch"]:
		impulse_squash(-1.45)
	elif name in ["plant", "pick", "place", "refill"]:
		impulse_squash(-1.1)
	elif name == "whistle":
		impulse_squash(1.2)

func cancel() -> void:
	action = ""
	held_id = ""
	progress = 0.0
	_hitstop = 0.0

func reset() -> void:
	cancel()
	_foot_fx.clear()
	_dash_echoes.clear()
	stride = -1
	distance = 0.0
	gait_phase = 0.0
	move_blend = 0.0
	sprint_blend = 0.0
	sneak_blend = 0.0
	dash_blend = 0.0
	tilt = 0.0
	squash = 0.0
	_squash_vel = 0.0
	flip_squeeze = 1.0
	_vel_smooth = Vector2.ZERO
	_vel_lag = Vector2.ZERO
	_last_lr = 0.0
	combo = 1
	_combo_timer = 0.0
	_last_foot = 0
	_last_brake = -1.0

func impulse_squash(vel_delta: float) -> void:
	_squash_vel = clampf(_squash_vel + vel_delta, -5.5, 5.5)

func on_dash_start() -> void:
	dash_blend = 1.0
	impulse_squash(-2.6)

func on_dash_end() -> void:
	impulse_squash(1.65)

func trigger_hit_pulse(strength: float = 1.0) -> void:
	# 仅顿住已落下的工具，挨打时不能让起手动画落后于伤害判定。
	if not action.is_empty() and progress >= contact_time(action) - 0.001:
		_hitstop = maxf(_hitstop, 0.038 * clampf(strength, 0.5, 1.5))
	impulse_squash(-1.55 * clampf(strength, 0.5, 1.5))

func brake(world, position: Vector2, velocity: Vector2) -> void:
	if elapsed - _last_brake < 0.18:
		return
	_last_brake = elapsed
	impulse_squash(-1.35)
	if world==null or world.in_interior:
		return
	var tile: Vector2i = world.world_to_tile(position)
	var surface: String = world.get_tile_type(tile.x,tile.y)
	if surface in ["wood_floor","slate_path","pebble_path","bridge","pier"]:
		return
	var tint := _dust_color(world,surface,false)
	var dir := velocity.normalized()
	for i in 4:
		var v := dir.rotated(_rng.randf_range(-0.7, 0.7)) * _rng.randf_range(16, 52)
		_foot_fx.append({"time":elapsed, "life":0.19, "pos":position + dir.orthogonal() * (i - 1.5) * 2.0,
			"v":v - Vector2(0, 17), "col":tint})

func _snowy(world, surface: String) -> bool:
	return world.mountain.level==3 or (TimeManager.get_season()=="winter" and surface in ["grass","savanna_grass","forest_floor","mountain_trail"])

func _dust_color(world, surface: String, riding: bool) -> Color:
	if _snowy(world,surface):
		return Color("#fafcff")
	if TimeManager.is_raining() and not world.caves.active:
		return Color("#aeebff")
	if world.caves.active or surface=="rock_ground":
		return Color("#adadca")
	if surface=="sand":
		return Color("#ffe4b2")
	return Color("#e0c188") if riding else Color("#f3d287")

func sync_facing(facing_vec: Vector2) -> void:
	if absf(facing_vec.x) > absf(facing_vec.y) * 1.05:
		var lr := 1.0 if facing_vec.x >= 0.0 else -1.0
		if _last_lr != 0.0 and lr != _last_lr:
			flip_squeeze = 0.64
		_last_lr = lr

func advance(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_last_delta = maxf(dt, 0.001)
	elapsed += delta
	_combo_timer = maxf(0.0, _combo_timer - delta)
	if not action.is_empty():
		var held := minf(_hitstop, delta)
		_hitstop -= held
		progress += (delta - held * 0.92) / duration
		if progress >= 1.0:
			cancel()

	# 挤压拉伸弹簧（欠阻尼，轻微自然回弹）
	_squash_vel += (-squash * 260.0 - _squash_vel * 19.0) * dt
	squash = clampf(squash + _squash_vel * dt, -0.22, 0.22)
	if absf(squash) < 0.001 and absf(_squash_vel) < 0.01:
		squash = 0.0
		_squash_vel = 0.0

	# 左右转身平滑缩放恢复
	flip_squeeze = lerpf(flip_squeeze, 1.0, 1.0 - exp(-26.0 * dt))

	for fx in [_foot_fx, _dash_echoes]:
		for i in range(fx.size() - 1, -1, -1):
			if elapsed - float(fx[i].time) > float(fx[i].life):
				fx.remove_at(i)

func travel(world, position: Vector2, move: Vector2, sprint: bool, dash: bool, riding: bool = false, sneaking: bool = false) -> void:
	var dt := _last_delta
	var d := move.length()
	var teleported := d > 42.0
	var moving := d >= 0.04 and not teleported
	var inst_vel := (move / dt) if moving else Vector2.ZERO

	_vel_smooth = _vel_smooth.lerp(inst_vel, 1.0 - exp(-18.0 * dt))
	_vel_lag = _vel_lag.lerp(_vel_smooth, 1.0 - exp(-7.5 * dt))

	var target_move := clampf(_vel_smooth.length() / 110.0, 0.0, 1.0) if (moving and not riding) else 0.0
	var move_rate := 18.0 if target_move > move_blend else 12.5
	move_blend = lerpf(move_blend, target_move, 1.0 - exp(-move_rate * dt))
	if move_blend < 0.008 and target_move <= 0.0:
		move_blend = 0.0

	sprint_blend = lerpf(sprint_blend, 1.0 if (sprint and moving) else 0.0, 1.0 - exp(-11.0 * dt))
	sneak_blend = lerpf(sneak_blend, 1.0 if (sneaking and not riding) else 0.0, 1.0 - exp(-14.0 * dt))
	dash_blend = lerpf(dash_blend, 1.0 if dash else 0.0, 1.0 - exp(-(22.0 if dash else 11.0) * dt))

	# 惯性前倾/急停微后仰
	var accel_x := (_vel_smooth.x - _vel_lag.x) / 260.0
	var target_tilt := clampf(_vel_smooth.x / 1800.0 + accel_x * 0.14, -0.16, 0.16)
	tilt = lerpf(tilt, target_tilt, 1.0 - exp(-14.0 * dt))

	sprinting = sprint and moving
	if not moving:
		stride = -1 if move_blend < 0.05 else stride
		if move_blend < 0.05:
			sprinting = false
		return

	var dir := move / d
	distance += d
	gait_phase += (d / STEP_PIXELS) * PI
	stride = -1 if riding else floori(fposmod(gait_phase, TAU) / TAU * 8.0) % 8
	if dash and (_dash_echoes.is_empty() or position.distance_squared_to(_dash_echoes.back().pos) >= 13*13):
		_dash_echoes.append({"time":elapsed, "life":0.155, "pos":position, "dir":dir,
			"pose":{} if riding else pose("",dir,-1.0,0.12,false)})
	var step_dist := STEP_PIXELS * (1.25 if riding else 1.0)
	var foot := floori(distance / step_dist)
	if _last_foot == foot:
		return
	_last_foot = foot
	if world == null or (riding and world.ranch.flying):
		return
	var side := 1 if foot % 2 == 0 else -1
	var at := position - dir * (6.0 if riding else 3.0)
	var tile: Vector2i = world.world_to_tile(at)
	var surface: String = world.get_tile_type(tile.x, tile.y)
	var snowy := _snowy(world,surface)
	if not riding and not dash and not sneaking:
		var sound := "step_grass"
		if snowy:
			sound = "step_snow"
		elif surface == "sand":
			sound = "step_sand"
		elif surface in ["rock_ground", "mountain_trail", "cave_floor"]:
			sound = "step_stone"
		elif world.in_interior or surface in ["wood_floor","slate_path","pebble_path","bridge","pier"]:
			sound = "step_wood"
		SfxManager.play(sound, 0.12, -9.0 if sprint else -14.0)
	if world.in_interior or surface in ["wood_floor","slate_path","pebble_path","bridge","pier"]:
		return
	if snowy and world.mountain.active:
		world.mountain.weather.add_track(at,dir,side)
	elif (snowy or surface == "sand") and not riding:
		world.atmosphere.add_track(at, dir, side)
	var rain: bool = TimeManager.is_raining() and not world.caves.active
	if not sprint and not dash and not rain and not snowy and not riding:
		return
	var tint := _dust_color(world,surface,riding)
	var puffs := 5 if dash else (4 if riding and sprint else (2 if riding else 3))
	for i in puffs:
		var speed := _rng.randf_range(12, 32) if riding else _rng.randf_range(10, 28)
		var spread := Vector2(_rng.randf_range(-8, 8), _rng.randf_range(-2, 2)) if riding else Vector2(_rng.randf_range(-4, 4), 0)
		var velocity := -dir.rotated(_rng.randf_range(-1.1, 1.1)) * speed + Vector2(0, -_rng.randf_range(10, 30))
		_foot_fx.append({"time": elapsed, "life": _rng.randf_range(0.18, 0.36), "pos": at + spread, "v": velocity, "col": tint})

func draw_trail(canvas: Node2D, outfit: Dictionary) -> void:
	for echo in _dash_echoes:
		var fade := 1.0 - (elapsed - float(echo.time)) / float(echo.life)
		var offset: Vector2 = echo.pos - canvas.global_position
		if not echo.pose.is_empty() and offset.length_squared() > 7*7:
			var dir: Vector2 = echo.dir
			var face := "right" if dir.x >= 0 else "left"
			if absf(dir.y) >= absf(dir.x):
				face = "down" if dir.y >= 0 else "up"
			ArtDB.farmer.paint(canvas, offset, face, outfit, GameManager.appearance, 1.0, Color(0.47,0.89,1.0,0.38*fade), echo.pose)
		for i in [-1, 0, 1]:
			var p: Vector2 = offset + Vector2(0, -14) + Vector2(echo.dir).orthogonal() * (i * 7.0)
			canvas.draw_line(p - echo.dir * (7 + i * 3), p + echo.dir * 6, Color(0.86, 0.98, 1, 0.65 * fade * fade), 1.6)
	for fx in _foot_fx:
		var t := elapsed - float(fx.time)
		var alpha := 1.0 - t / float(fx.life)
		var p: Vector2 = fx.pos - canvas.global_position + fx.v * t + Vector2(0, 70 * t * t)
		var col: Color = fx.col
		col.a = 0.78 * alpha
		canvas.draw_rect(Rect2(p.round(), Vector2.ONE * ceilf(3 * alpha)), col)

func pose(item: String, facing: Vector2, charge: float, dash: float, hurt: bool) -> Dictionary:
	var name := action
	var u := progress
	var dir := focus
	if charge >= 0:
		var is_bow := not item.is_empty() and String(ItemDB.get_item(item).get("tool_type", "")) == "bow"
		name = "bow_charge" if is_bow else "charge"
		u = minf(1.0, charge / (0.36 if is_bow else 0.30))
		dir = facing
	elif name.is_empty():
		dir = facing
	elif not held_id.is_empty():
		item = held_id
	return {
		"id": item,
		"time": elapsed,
		"step": stride,
		"gait_phase": gait_phase,
		"move_blend": move_blend,
		"sprint": sprinting,
		"sprint_blend": sprint_blend,
		"sneak_blend": sneak_blend,
		"dash": dash,
		"dash_blend": dash_blend,
		"tilt": tilt,
		"squash": squash,
		"flip_squeeze": flip_squeeze,
		"combo": combo,
		"hurt": hurt,
		"action": name,
		"progress": u,
		"aim": dir
	}
