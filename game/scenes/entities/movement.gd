extends RefCounted
## 行走、疾跑、骑乘、闪避与碰撞滑移。
var actor: FarmPlayer
const BASE_SPEED := 4.5 * WorldGenerator.TILE_SIZE
const SPRINT_SPEED := 6.3 * WorldGenerator.TILE_SIZE
const DASH_SPEED := 12.2 * WorldGenerator.TILE_SIZE
var _dash_dir: Vector2 = Vector2.DOWN
var _dash_cooldown := 0.0
var dash_remaining := 0.0
var knockback_velocity := Vector2.ZERO
var is_sprinting := false
var is_sneaking := false

func _init(owner: FarmPlayer) -> void:
	actor = owner

func reset() -> void:
	dash_remaining = 0.0
	knockback_velocity = Vector2.ZERO

func tick_cooldown(delta: float) -> void:
	_dash_cooldown = maxf(0.0, _dash_cooldown - delta)

func try_start_dodge() -> void:
	if _dash_cooldown > 0.0 or dash_remaining > 0.0:
		return
	if not DevMode.is_hunger_locked() and GameManager.hunger < 4.0:
		EventBus.toast_requested.emit("太饿了，没有力气闪避！", Color("#ffb74d"))
		return
	actor.fishing.cancel()
	actor.primary_action.pending = {}
	actor.motion.cancel()
	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_dash_dir = input_dir.normalized() if input_dir.length_squared() > 0.01 else actor.facing.normalized()
	if _dash_dir.length_squared() < 0.01:
		_dash_dir = Vector2.DOWN
	actor.facing = _dash_dir
	dash_remaining = 0.18
	_dash_cooldown = 1.25
	actor.survival.invulnerable_left = maxf(actor.survival.invulnerable_left, 0.24)
	actor.survival.spend_hunger(1.0)
	SfxManager.play("dash")
	if GameManager.world_node != null:
		GameManager.world_node.spawn_hit_particles(actor.global_position, Color(0.92, 0.95, 1.0, 0.8), 6)

func handle_movement(delta: float) -> void:
	var world = GameManager.world_node
	if knockback_velocity.length_squared() > 4.0:
		apply_slide_step(knockback_velocity * delta, world)
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, 680.0 * delta)
	if dash_remaining > 0.0:
		dash_remaining = maxf(0.0, dash_remaining - delta)
		is_sprinting = true
		apply_slide_step(_dash_dir * DASH_SPEED * delta, world)
		return

	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var sprinting := Input.is_action_pressed("sprint") and dir.length_squared() > 0.01 and (DevMode.is_hunger_locked() or GameManager.hunger > 5.0)
	var speed := SPRINT_SPEED if sprinting else BASE_SPEED
	var sneaking := false
	if world!=null:
		var ranch = world.ranch
		speed *= ranch.mount_speed()
		if ranch.web>0:
			speed *= 0.6
		if Input.is_key_pressed(KEY_C) and ranch.riding=="":
			sneaking = true
			speed *= 0.42
	is_sneaking = sneaking
	if actor.charged_tools.charging:
		speed *= 0.45

	var eq_totals := GameManager.get_equip_totals()
	speed *= (1.0 + float(eq_totals.get("speed_bonus", 0.0)))

	if world != null:
		var cur_tile: Vector2i = world.world_to_tile(actor.global_position)
		if world.get_tile_type(cur_tile.x, cur_tile.y) in ["wood_floor", "bridge"]:
			speed *= 1.15
	speed *= DevMode.get_speed_scale()

	if dir.length_squared() > 0.001:
		is_sprinting = sprinting
		if not actor.charged_tools.charging:
			actor.facing = dir.normalized()
		if sprinting:
			actor.survival.spend_hunger((0.09 if world.ranch.ride_id()=="horse" and world.ranch.herd[world.ranch.riding].gear=="shoes" else 0.18) * delta)
		apply_slide_step(dir.normalized() * speed * delta, world)
	else:
		is_sprinting = false

func apply_slide_step(step: Vector2, world: Variant) -> void:
	if world != null:
		if world.ranch.flying:
			actor.global_position = (actor.global_position+step).clamp(Vector2.ONE*16,Vector2(WorldGenerator.WORLD_TILES_X,WorldGenerator.WORLD_TILES_Y)*FarmPlayer.TILE_SIZE-Vector2.ONE*16)
			return
		var try_x := actor.global_position + Vector2(step.x, 0.0)
		if world.is_circle_walkable(try_x, 8.5):
			actor.global_position.x = try_x.x
		var try_y := actor.global_position + Vector2(0.0, step.y)
		if world.is_circle_walkable(try_y, 8.5):
			actor.global_position.y = try_y.y

		if world.in_interior:
			actor.global_position.x = clampf(actor.global_position.x, 18.0, MainWorld.INTERIOR_W * FarmPlayer.TILE_SIZE - 18.0)
			actor.global_position.y = clampf(actor.global_position.y, 18.0, MainWorld.INTERIOR_H * FarmPlayer.TILE_SIZE - 14.0)
		else:
			actor.global_position.x = clampf(actor.global_position.x, 16.0, WorldGenerator.WORLD_TILES_X * FarmPlayer.TILE_SIZE - 16.0)
			actor.global_position.y = clampf(actor.global_position.y, 16.0, WorldGenerator.WORLD_TILES_Y * FarmPlayer.TILE_SIZE - 16.0)
	else:
		actor.global_position += step
