extends RefCounted
## 行走、疾跑、骑乘、闪避与碰撞滑移。
var actor: FarmPlayer
const BASE_SPEED := 4.5 * WorldGenerator.TILE_SIZE
const SPRINT_SPEED := 6.3 * WorldGenerator.TILE_SIZE
const DASH_SPEED := 12.2 * WorldGenerator.TILE_SIZE
const DASH_DURATION := 0.20
const ACCEL_RATE := 31.0
const DECEL_RATE := 32.0
const TURN_RATE := 54.0
const DODGE_BUFFER := 0.10
const DODGE_COOLDOWN := 1.25
var _dash_dir: Vector2 = Vector2.DOWN
var _dash_cooldown := 0.0
var _queued_dodge := Vector2.ZERO
var _evaded := false
var _fog_warning := 0.0
var dash_remaining := 0.0
var dash_progress := 0.0
var knockback_velocity := Vector2.ZERO
var move_velocity := Vector2.ZERO
var speed_ratio := 0.0
var is_sprinting := false
var is_sneaking := false

func _init(owner: FarmPlayer) -> void:
	actor = owner

func reset() -> void:
	clear_input()
	_dash_cooldown = 0.0
	_fog_warning = 0.0
	_evaded = false
	dash_remaining = 0.0
	dash_progress = 0.0
	knockback_velocity = Vector2.ZERO
	move_velocity = Vector2.ZERO
	speed_ratio = 0.0
	is_sprinting = false
	is_sneaking = false

func clear_input() -> void:
	_queued_dodge = Vector2.ZERO

func draw_recovery(canvas: Node2D, at: Vector2) -> void:
	if _dash_cooldown<=0 or dash_remaining>0 or GameManager.ui_modal_open:
		return
	var u := clampf(1.0-_dash_cooldown/(DODGE_COOLDOWN-DASH_DURATION),0,1)
	var tint := Color("#fff8bb") if not _queued_dodge.is_zero_approx() else Color("#91f9fb")
	var midpoint := at+Vector2(0,4)
	canvas.draw_arc(midpoint,12,PI*.22,PI*.78,16,Color("#24233698"),2.6)
	if u>0.0:
		canvas.draw_arc(midpoint,12,PI*.22,PI*(.22+.56*u),16,tint,1.4)
	if _dash_cooldown<=DODGE_BUFFER:
		canvas.draw_circle(midpoint+Vector2.from_angle(PI*.78)*12,1.9,Color("#fffbc9"))

func tick_cooldown(delta: float) -> void:
	_dash_cooldown = maxf(0.0, _dash_cooldown - delta)
	_fog_warning = maxf(0.0, _fog_warning - delta)
	if _dash_cooldown <= 0.0 and not _queued_dodge.is_zero_approx():
		var dir := _queued_dodge
		clear_input()
		try_start_dodge(dir)

func try_start_dodge(direction := Vector2.ZERO) -> void:
	if dash_remaining > 0.0 or _dash_cooldown > DODGE_BUFFER or (GameManager.world_node != null and GameManager.world_node.ranch.flying):
		return
	if direction.is_zero_approx():
		direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if direction.is_zero_approx():
			direction = actor.facing
	if _dash_cooldown > 0.0:
		_queued_dodge = direction
		return
	if not DevMode.is_hunger_locked() and GameManager.hunger < 4.0:
		EventBus.toast_requested.emit("太饿了，没有力气闪避！", Color("#ffb74d"))
		return
	actor.fishing.cancel()
	actor.charged_tools.cancel()
	actor.primary_action.interrupt()
	_dash_dir = direction.normalized()
	if _dash_dir.length_squared() < 0.01:
		_dash_dir = Vector2.DOWN
	actor.facing = _dash_dir
	dash_remaining = DASH_DURATION
	dash_progress = 0.0
	_evaded = false
	_dash_cooldown = DODGE_COOLDOWN
	move_velocity = _dash_dir * BASE_SPEED
	actor.survival.invulnerable_left = maxf(actor.survival.invulnerable_left, 0.24)
	actor.survival.spend_hunger(1.0)
	actor.motion.on_dash_start()
	SfxManager.play("dash")
	if GameManager.world_node != null:
		GameManager.world_node.spawn_hit_particles(actor.global_position, Color(0.92, 0.95, 1.0, 0.8), 6)

func on_evade() -> void:
	if _evaded or dash_remaining <= 0.0:
		return
	_evaded = true
	var pos := actor.global_position - Vector2(0, 13)
	GameManager.world_node.overlay_root.impact(pos, _dash_dir, "evade", true)
	SfxManager.play("evade", 0.04, -4.0)

# 对速度曲线积分，最后一帧只走剩下的距离。不同物理帧长下均约两格。
func _dash_distance(u: float) -> float:
	return DASH_DURATION * DASH_SPEED * (0.36*u + 1.18*(1.0-pow(1.0-u, 2.45))/2.45)

func handle_movement(delta: float) -> void:
	var world = GameManager.world_node
	if knockback_velocity.length_squared() > 4.0:
		apply_slide_step(knockback_velocity * delta, world)
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, 680.0 * delta)
	if dash_remaining > 0.0:
		var start := dash_progress
		dash_remaining = maxf(0.0, dash_remaining - delta)
		if dash_remaining < 0.00001:
			dash_remaining = 0.0
		dash_progress = 1.0 - dash_remaining / DASH_DURATION
		is_sprinting = true
		is_sneaking = false
		var before := actor.global_position
		apply_slide_step(_dash_dir * (_dash_distance(dash_progress) - _dash_distance(start)), world)
		move_velocity = (actor.global_position - before) / maxf(0.001, delta)
		speed_ratio = move_velocity.length() / BASE_SPEED
		if dash_remaining <= 0.0:
			var hold_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
			move_velocity = hold_dir * (BASE_SPEED * 0.90)
			actor.motion.on_dash_end()
		return
	dash_progress = 0.0

	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var has_input := dir.length_squared() > 0.001
	var sprinting := Input.is_action_pressed("sprint") and has_input and (DevMode.is_hunger_locked() or GameManager.hunger > 5.0)
	var speed := SPRINT_SPEED if sprinting else BASE_SPEED
	var sneaking := false
	var mounted := false
	if world != null:
		var ranch = world.ranch
		mounted = ranch.riding != ""
		speed *= ranch.mount_speed()
		if ranch.web > 0:
			speed *= 0.6
		if Input.is_key_pressed(KEY_C) and not mounted:
			sneaking = true
			speed *= 0.42
	is_sneaking = sneaking
	if actor.charged_tools.charging:
		speed *= 0.45

	var eq_totals := GameManager.get_equip_totals()
	speed *= (1.0 + float(eq_totals.get("speed_bonus", 0.0)))

	if world != null:
		var cur_tile: Vector2i = world.world_to_tile(actor.global_position)
		if world.get_tile_type(cur_tile.x, cur_tile.y) in ["wood_floor", "slate_path", "pebble_path", "bridge", "pier"]:
			speed *= 1.15
	speed *= DevMode.get_speed_scale()

	var target_vel := dir.normalized() * speed if has_input else Vector2.ZERO
	var rate := ACCEL_RATE if has_input else DECEL_RATE
	if has_input and move_velocity.length_squared() > 16.0 and move_velocity.dot(target_vel) < 0.0:
		rate = TURN_RATE
	if mounted:
		rate *= 0.52
	elif move_velocity.length_squared() > BASE_SPEED * BASE_SPEED * 0.82 and (not has_input or rate == TURN_RATE):
		actor.motion.brake(world,actor.global_position,move_velocity)
	var blend := 1.0 - exp(-rate * delta)
	move_velocity = move_velocity.lerp(target_vel, blend)
	if not has_input and move_velocity.length_squared() < 16.0:
		move_velocity = Vector2.ZERO

	if has_input:
		is_sprinting = sprinting
		if not actor.charged_tools.charging:
			actor.facing = dir.normalized()
		if sprinting:
			actor.survival.spend_hunger((0.09 if world != null and world.ranch.ride_id() == "horse" and world.ranch.herd[world.ranch.riding].gear == "shoes" else 0.18) * delta)
	else:
		is_sprinting = false

	if move_velocity.length_squared() > 1.0:
		var before := actor.global_position
		apply_slide_step(move_velocity * delta, world)
		if delta > 0.0001:
			var actual_vel := (actor.global_position - before) / delta
			if absf(actual_vel.x) < absf(move_velocity.x) * 0.25 and absf(move_velocity.x) > 10.0:
				move_velocity.x = lerpf(move_velocity.x, actual_vel.x, 0.65)
			if absf(actual_vel.y) < absf(move_velocity.y) * 0.25 and absf(move_velocity.y) > 10.0:
				move_velocity.y = lerpf(move_velocity.y, actual_vel.y, 0.65)
	speed_ratio = move_velocity.length() / BASE_SPEED

func apply_slide_step(step: Vector2, world: Variant) -> void:
	if world == null:
		actor.global_position += step
		return
	# 闪避和击退也按小步前进，低帧率下不能跳过细树干或雾墙。
	var parts := maxi(1, ceili(step.length() / 6.0))
	var stride := step / parts
	for i in parts:
		if not world.ranch.flying and _follow_bank(stride,world):
			continue
		if stride.x != 0:
			_try_axis(Vector2(stride.x,0),world)
		if stride.y != 0:
			_try_axis(Vector2(0,stride.y),world)
	if world.in_interior:
		actor.global_position = actor.global_position.clamp(Vector2(18,18), Vector2(MainWorld.INTERIOR_W, MainWorld.INTERIOR_H) * FarmPlayer.TILE_SIZE - Vector2(18,14))
	else:
		actor.global_position = actor.global_position.clamp(Vector2.ONE*16, Vector2.ONE*world.generator.size*FarmPlayer.TILE_SIZE - Vector2.ONE*16)

# 斜岸不能先拆成横、纵两步，否则沿水线走时第一个分量会反复撞岸。
func _follow_bank(step: Vector2, world: MainWorld) -> bool:
	var next := actor.global_position + step
	var overlap := world.rivers.contact(next,8.5)
	if overlap < -6.0:
		return false
	if overlap <= 0.0:
		if step.x != 0 and step.y != 0 and world.is_circle_walkable(next,8.5):
			actor.global_position = next
			return true
		return false
	# 水深的梯度指向河内。只扣掉越界的那部分位移，保留沿岸分量。
	var dx := Vector2(2,0)
	var dy := Vector2(0,2)
	var slope := Vector2(world.rivers.depth(next+dx)-world.rivers.depth(next-dx),
		world.rivers.depth(next+dy)-world.rivers.depth(next-dy)) * .25
	var steepness := slope.length()
	if steepness < .1 or steepness > 3.0:
		return false # 桥面和栈桥边缘是截断的，交给分轴移动。
	var normal := slope / steepness
	var into := step.dot(normal)
	if into <= 0.0:
		return false
	var slide := step - normal * minf(into, (overlap+.15)/steepness)
	# 弯道内侧的切线可能还落在水里，再按落脚点的实际水深修正一次。
	var residual := world.rivers.contact(actor.global_position+slide,8.5)
	if residual > 0.0:
		slide -= normal * ((residual+.1)/steepness)
	if slide.dot(step) <= 0.0 or slide.length_squared() > step.length_squared():
		return false
	if not world.is_circle_walkable(actor.global_position+slide,8.5):
		return false
	actor.global_position += slide
	return true

func _try_axis(step: Vector2, world: MainWorld) -> void:
	var next := actor.global_position + step
	if world.ranch.flying:
		if not world.generator.in_fog(next):
			actor.global_position = next
		elif _fog_warning <= 0.0:
			_fog_warning = 5.0
			EventBus.toast_requested.emit("裂雾挡住了去路。只有月影商船知道穿雾的航线。", Color("#dcc4ff"))
		return
	if world.is_circle_walkable(next, 8.5):
		actor.global_position = next
		return
	# 两棵相邻树之间只有几像素容差，沿缝走时允许脚步向中线微调。
	var across := Vector2i.DOWN if step.x != 0 else Vector2i.RIGHT
	var root_offset := Vector2(0,4)
	var tile := world.world_to_tile(next - root_offset)
	var center := world.tile_to_world_center(tile) + root_offset
	var side := (next - center).dot(Vector2(across))
	if absf(side) < 9.0:
		return
	var neighbor := tile + across * signi(int(side))
	if world.get_prop_at(tile.x, tile.y).get("type") not in MainWorld.TRUNKS or world.get_prop_at(neighbor.x, neighbor.y).get("type") not in MainWorld.TRUNKS:
		return
	var gap := center + Vector2(across) * signf(side) * 16.0
	var correction := Vector2(across) * (gap - next).dot(Vector2(across))
	var adjusted := actor.global_position + correction.limit_length(step.length())
	if world.is_circle_walkable(adjusted, 8.5):
		actor.global_position = adjusted
		if world.is_circle_walkable(adjusted + step, 8.5):
			actor.global_position += step
