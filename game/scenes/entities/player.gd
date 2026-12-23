class_name FarmPlayer
extends CharacterBody2D
## 玩家节点只调度输入、物理帧与绘制，动作逻辑由各组件处理。

const TILE_SIZE := WorldGenerator.TILE_SIZE
const INTERACT_TILES := 2.2

var respawn_position: Vector2 = Vector2.ZERO
var facing: Vector2 = Vector2.DOWN

var _camera := preload("res://scenes/entities/player_camera.gd").new()
var _torch_light: PointLight2D
var _rim_light: PointLight2D

var motion := preload("res://scenes/entities/farmer_motion.gd").new()
var fishing := preload("res://scenes/entities/fishing_action.gd").new()
const MountPainter := preload("res://scenes/entities/mount_painter.gd")
var _mount_phase: float = 0.0
var _ride_move_blend: float = 0.0
var _last_mount_beat: int = -1
var _last_ride_id: String = ""
var _nearby_stations := {"hand": true, "workbench": false, "campfire": false, "cookpot": false, "furnace": false}
var _station_poll: float = 0.0
var r_hold_progress: float = 0.0
var _pointer := Vector2.INF

var movement := preload("res://scenes/entities/movement.gd").new(self)
var survival := preload("res://scenes/entities/survival.gd").new(self)
var charged_tools := preload("res://scenes/entities/charged_tools.gd").new(self)
var combat := preload("res://scenes/entities/combat.gd").new(self)
var primary_action := preload("res://scenes/entities/primary_action.gd").new(self)
var supplies := preload("res://scenes/entities/supplies.gd").new(self)
var interaction := preload("res://scenes/entities/interaction.gd").new(self)
var interaction_hints := preload("res://scenes/entities/interaction_hints.gd").new(self)
var placement_preview := preload("res://scenes/entities/placement_preview.gd").new(self)

# 老调用方通过这些属性访问同一份动作状态。
var _pending: Dictionary:
	get: return primary_action.pending
var _action_cooldown: float:
	get: return primary_action.cooldown
	set(value): primary_action.cooldown = value
var _charge_timer: float:
	get: return charged_tools.elapsed
	set(value): charged_tools.elapsed = value
var is_sprinting: bool:
	get: return movement.is_sprinting
var dark_strike_flash: float:
	get: return survival.dark_strike_flash
var torch_light: PointLight2D:
	get: return _torch_light

func _ready() -> void:
	name = "Player"
	add_to_group("player")
	get_viewport().size_changed.connect(func(): _pointer=Vector2.INF)

	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 8.0
	col.shape = circle
	add_child(col)

	add_child(_camera)

	_rim_light = PointLight2D.new()
	_rim_light.texture = ArtDB.get_light_texture()
	_rim_light.texture_scale = 0.72
	_rim_light.energy = 0.05
	_rim_light.color = Color(0.75, 0.82, 1.0, 1.0)
	_rim_light.position = Vector2(0, -12)
	add_child(_rim_light)

	_torch_light = PointLight2D.new()
	_torch_light.texture = ArtDB.get_light_texture()
	_torch_light.energy = 1.3
	_torch_light.color = Color(1.0, 0.80, 0.45, 1.0)
	_torch_light.position = Vector2(0, -14)
	_torch_light.enabled = false
	add_child(_torch_light)

	EventBus.equipment_changed.connect(func(): queue_redraw())
	EventBus.interior_changed.connect(func(_indoors: bool): reset_motion())
	EventBus.hotbar_selection_changed.connect(func(idx: int):
		primary_action.clear_input()
		_cancel_move()
		if not primary_action.pending.is_empty() and primary_action.pending.index!=idx:
			primary_action.interrupt()
		charged_tools.cancel()
		if not fishing.state.is_empty():
			fishing.cancel()
	)

func reset_motion() -> void:
	_cancel_move()
	motion.reset()
	fishing.cancel()
	primary_action.reset()
	charged_tools.cancel()
	movement.reset()
	_camera.reset_feel()
	_ride_move_blend = 0.0
	queue_redraw()

func on_action_impact(strength: float = 1.0, dir: Vector2 = Vector2.ZERO) -> void:
	motion.trigger_hit_pulse(strength)
	var kick_dir := dir if dir.length_squared() > 0.001 else facing
	_camera.add_trauma(0.28 * clampf(strength, 0.4, 1.6), kick_dir)

func configure_camera_bounds(indoor: bool) -> void:
	_camera.configure(Vector2i(MainWorld.INTERIOR_W, MainWorld.INTERIOR_H) if indoor else Vector2i.ZERO)

func view_extent() -> Vector2:
	return get_viewport_rect().size / _camera.zoom

func set_flight_height(height: float) -> void:
	_camera.set_altitude(height)

func can_change_mount() -> bool:
	return not GameManager.world_node.on_expedition and primary_action.pending.is_empty() and not charged_tools.charging and fishing.state.is_empty() and movement.dash_remaining <= 0.0

func _clear_held_inputs() -> void:
	_cancel_move()
	primary_action.clear_input()
	movement.clear_input()
	charged_tools.cancel()

func _cancel_move() -> void:
	if is_instance_valid(GameManager.world_node) and not GameManager.world_node.construction.moving.is_empty():
		GameManager.world_node.construction.moving={}

func _move_input(event:InputEvent) -> bool:
	var world=GameManager.world_node
	if world==null:
		return false
	var build=world.construction
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_MIDDLE:
		var point:Vector2=get_canvas_transform().affine_inverse()*event.position
		var reason:=""
		if event.pressed:
			if not primary_action.pending.is_empty() or not fishing.state.is_empty() or charged_tools.charging or movement.dash_remaining>0.0:
				return false
			primary_action.clear_input()
			reason=build.begin_move(world.world_to_tile(point))
		else:
			reason=build.finish_move(point)
		if not reason.is_empty():
			EventBus.toast_requested.emit(reason,Color("#ffcc80"))
		return true
	if not build.moving.is_empty():
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			_cancel_move()
			return true
		if event.is_action_pressed("interact") or event.is_action_pressed("dodge"):
			_cancel_move()
			return true
	return false

# 记录最近一次输入的屏幕位置。每帧用当前镜头换算到世界，拖动中镜头跟随或缩放也能对准格子。
func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_pointer = event.position

func mouse_in_world() -> Vector2:
	if _pointer==Vector2.INF:
		return get_global_mouse_position()
	return get_canvas_transform().affine_inverse() * _pointer

func _unhandled_input(event: InputEvent) -> void:
	if not GameManager.in_game or TimeManager.paused or GameManager.ui_modal_open:
		_clear_held_inputs()
		return

	if _move_input(event):
		get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_8:
			charged_tools.cancel()
			GameManager.set_selected_slot(event.keycode - KEY_1)
			return

	if event is InputEventMouseButton and event.pressed and event.ctrl_pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var step := 0.05 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.05
			Preferences.set_camera_scale(snappedf(Preferences.camera_scale + step, 0.05))
			get_viewport().set_input_as_handled()
			return

	if GameManager.world_node!=null and GameManager.world_node.ranch.flying:
		_clear_held_inputs()
		return
	if event.is_action_pressed("mountain_return") and GameManager.world_node.mountain.level>=2:
		get_viewport().set_input_as_handled()
		GameManager.world_node.mountain.quick_return()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_SPACE and fishing.state=="tug":
		fishing.tap()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("dodge"):
		movement.try_start_dodge()
		return

	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		primary_action.drag(get_canvas_transform().affine_inverse()*event.position)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if charged_tools.can_start_charge():
					primary_action.clear_input()
					charged_tools.begin()
				else:
					primary_action.press(get_canvas_transform().affine_inverse() * event.position)
			else:
				if charged_tools.charging:
					_release_aoe_charge()
				primary_action.release(get_canvas_transform().affine_inverse() * event.position)
		elif event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				charged_tools.cancel()
				GameManager.set_selected_slot(GameManager.selected_slot - 1)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				charged_tools.cancel()
				GameManager.set_selected_slot(GameManager.selected_slot + 1)
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				if event.ctrl_pressed:
					interaction.request_clear_crop(get_canvas_transform().affine_inverse() * event.position)
				else:
					interaction.perform_context_interact(false,get_canvas_transform().affine_inverse() * event.position)

	if event.is_action_pressed("interact"):
		_perform_context_interact()

func _physics_process(delta: float) -> void:
	if not GameManager.in_game or TimeManager.paused or not is_instance_valid(GameManager.world_node):
		_clear_held_inputs()
		return

	_rim_light.energy = 0.38 if GameManager.world_node.caves.active else 0.02 if GameManager.world_node.in_interior else lerpf(0.02, 0.28, TimeManager.night_weight())
	if not GameManager.ui_modal_open:
		primary_action.tick_cooldown(delta)
		supplies.tick_cooldown(delta)
		movement.tick_cooldown(delta)
		survival.tick_cooldown(delta)
		motion.advance(delta)
	else:
		_clear_held_inputs()

	# 在面板上松开、切出窗口都只取消拖动。
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE) and not GameManager.world_node.construction.moving.is_empty():
		_cancel_move()

	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or GameManager.ui_modal_open:
		if charged_tools.charging and not GameManager.ui_modal_open:
			_release_aoe_charge()
		charged_tools.cancel()
		primary_action.holding = false

	charged_tools.tick(delta)

	if not GameManager.ui_modal_open:
		var last_pos := global_position
		var dashing := movement.dash_remaining > 0.0
		_handle_movement(delta)
		motion.sync_facing(facing if motion.action.is_empty() else motion.focus)
		var is_riding: bool = GameManager.world_node != null and GameManager.world_node.ranch.riding != ""
		motion.travel(GameManager.world_node, global_position, global_position - last_pos, movement.is_sprinting, dashing, is_riding, movement.is_sneaking)
		_tick_mount_motion_and_audio(delta, global_position - last_pos)
		_camera.update_feel(delta, movement.move_velocity, movement.is_sprinting)
		fishing.tick(delta, GameManager.world_node, self)
		_update_strike(delta)
		primary_action.repeat_or_flush()
		survival.tick_survival(delta)
		interaction_hints.update_interaction_hint()
		interaction_hints.update_hover_inspection()
	else:
		EventBus.interaction_prompt_changed.emit("")
		interaction_hints.emit_hover("", "", -1.0)

	_station_poll -= delta
	if _station_poll <= 0.0 and GameManager.world_node != null:
		_station_poll = 0.25
		var st: Dictionary = GameManager.world_node.get_nearby_stations(global_position)
		if st != _nearby_stations:
			_nearby_stations = st
			EventBus.nearby_stations_changed.emit(_nearby_stations)

	queue_redraw()

func get_nearby_stations() -> Dictionary:
	return _nearby_stations

func get_target_tile(mpos: Vector2 = mouse_in_world()) -> Vector2i:
	var world = GameManager.world_node
	if world == null:
		return Vector2i.ZERO
	var delta_v := mpos - global_position
	var max_px := INTERACT_TILES * TILE_SIZE
	if world.mountain.active:
		var tree: Vector2i=world.mountain.aim(mpos,max_px)
		if tree.x>=0:
			return tree
	if delta_v.length() > max_px:
		mpos = global_position + delta_v.normalized() * max_px
	return world.world_to_tile(mpos)

func facing_direction_name() -> String:
	if absf(facing.x) > absf(facing.y):
		return "right" if facing.x >= 0.0 else "left"
	return "down" if facing.y >= 0.0 else "up"

func _tick_mount_motion_and_audio(delta: float, move_delta: Vector2) -> void:
	var world = GameManager.world_node
	if world == null or world.ranch.riding == "":
		_last_ride_id = ""
		_last_mount_beat = -1
		_ride_move_blend = 0.0
		return
	var farm = world.ranch
	var rid: String = farm.ride_id()
	if rid != _last_ride_id:
		_last_ride_id = rid
		_mount_phase = 0.0
		_ride_move_blend = 0.0
		_last_mount_beat = -1
	var moving := move_delta.length() > 0.08
	_ride_move_blend = lerpf(_ride_move_blend, 1.0 if moving else 0.0, 1.0 - exp(-10.0 * minf(delta, 0.05)))
	if rid == "falcon":
		var flap_spd := (9.2 if movement.is_sprinting else 7.2) if moving else 4.4
		_mount_phase += delta * flap_spd
		var flap_beat := int((_mount_phase + 0.5) / TAU)
		if flap_beat != _last_mount_beat:
			_last_mount_beat = flap_beat
			var vol := -1.5 if moving else -6.5
			var pitch_base := 1.08 if movement.is_sprinting else 0.94
			SfxManager.play("wing_flap", 0.07, vol + (pitch_base - 1.0) * 6.0)
	elif moving:
		var spd := 0.0
		if rid == "ox":
			spd = 10.6 if movement.is_sprinting else 7.6
		else:
			spd = 16.0 if movement.is_sprinting else 11.2
		_mount_phase += delta * spd
		var beat := int(_mount_phase / PI)
		if beat != _last_mount_beat:
			_last_mount_beat = beat
			var t: Vector2i = world.world_to_tile(global_position)
			var surf: String = world.get_tile_type(t.x, t.y)
			var is_hard := surf in ["wood_floor", "slate_path","pebble_path","bridge", "rock_ground"]
			var vol_db := (0.5 if is_hard else -2.8) + (1.4 if movement.is_sprinting else 0.0)
			var pitch_var := 0.10 if rid == "horse" else 0.07
			SfxManager.play("hoof_ox" if rid == "ox" else "hoof_horse", pitch_var, vol_db)
	else:
		# 站立待机保持柔和呼吸节奏
		_mount_phase += delta * 2.1
		_last_mount_beat = -1

func _draw() -> void:
	var tint := Color(1.0,0.46,0.46) if survival.hurt_flash>0.0 else Color.WHITE
	if survival.invulnerable_left>0.0 and int(survival.invulnerable_left*10.0)%2==0 and survival.hurt_flash<=0.0:
		tint.a = 0.72
	var slot = GameManager.get_selected_item()
	var id := String(slot.id) if slot!=null else ""
	var pose := motion.pose(id,facing,charged_tools.elapsed if charged_tools.charging else -1.0,movement.dash_remaining,survival.hurt_flash>0)
	if not fishing.state.is_empty():
		fishing.update_pose(pose)
	var aim: Vector2 = pose.aim
	var dir := "right" if aim.x>=0.0 else "left"
	if absf(aim.y)>=absf(aim.x):
		dir = "down" if aim.y>=0.0 else "up"
	var outfit := GameManager.equipment.duplicate()
	for part in outfit:
		if outfit[part]!=null:
			var def := ItemDB.get_item(outfit[part].id)
			if def.has("visual_base"):
				outfit[part] = {"id":def.visual_base}
	motion.draw_trail(self, outfit)
	var origin := Vector2.ZERO
	var farm = GameManager.world_node.ranch
	var rid: String = farm.ride_id() if farm.riding != "" else ""
	if not farm.flying:
		movement.draw_recovery(self,Vector2(0,6 if not rid.is_empty() else 0))
	var ride_moving := false
	var ride_gear := ""
	var mount_bob := 0.0
	var mount_tilt := 0.0
	var mount_dir := dir
	if not rid.is_empty():
		ride_gear = String(farm.herd[farm.riding].get("gear", ""))
		var move_vec := Input.get_vector("move_left","move_right","move_up","move_down")
		ride_moving = move_vec.length_squared() > 0.01 or _ride_move_blend > 0.12
		# 坐骑本体朝向始终跟移动/面向方向一致，避免出现侧身马+正脸骑手的割裂感
		mount_dir = facing_direction_name()
		dir = mount_dir if motion.action.is_empty() else dir
		if farm.flying:
			mount_bob = sin(_mount_phase) * lerpf(2.2, 3.6, _ride_move_blend)
			mount_tilt = (0.065 if mount_dir == "right" else (-0.065 if mount_dir == "left" else 0.0)) * _ride_move_blend
		else:
			var amp := (3.0 if movement.is_sprinting else 2.0) if rid == "horse" else (2.0 if movement.is_sprinting else 1.2)
			var idle_bob := sin(_mount_phase) * 0.65
			var move_bob := -absf(sin(_mount_phase)) * amp
			mount_bob = lerpf(idle_bob, move_bob, _ride_move_blend)
			mount_tilt = cos(_mount_phase) * (0.048 if movement.is_sprinting else 0.028) * _ride_move_blend
		origin = MountPainter.get_rider_offset(rid, mount_dir, mount_bob, farm.height)
		pose["riding"] = rid
		pose["ride_moving"] = ride_moving or farm.flying
		pose["ride_move_blend"] = 1.0 if farm.flying else _ride_move_blend
		MountPainter.draw_shadow(self, rid, farm.height)
		var back_info: Dictionary = MountPainter.draw_mount_back_layer(self, rid, mount_dir, _mount_phase, ride_moving or farm.flying, movement.is_sprinting, ride_gear, farm.height, mount_bob, mount_tilt, tint, farm.horn_pose)
		var bridle_world: Vector2 = back_info["bridle"]
		var mirror_f := -1.0 if dir == "left" else 1.0
		pose["bridle_local"] = Vector2((bridle_world.x - origin.x) * mirror_f, bridle_world.y - origin.y)
	elif motion.sneak_blend > 0.05:
		draw_arc(Vector2(0, 0), 11.0, 0.0, TAU, 16, Color(0.62, 0.94, 0.72, 0.45 * motion.sneak_blend), 1.4)
	var tip: Vector2 = ArtDB.farmer.paint(self, origin, dir, outfit, GameManager.appearance, 1.0, tint, pose)
	if not rid.is_empty():
		MountPainter.draw_mount_front_layer(self, rid, mount_dir, _mount_phase, ride_moving or farm.flying, movement.is_sprinting, ride_gear, farm.height, mount_bob, mount_tilt, tint, farm.horn_pose)
		if rid == "ox":
			farm.draw_bash(self)
	if not fishing.state.is_empty():
		fishing.draw_line_and_float(self,tip)

	if charged_tools.charging:
		var rtime := charged_tools.ready_time()
		var prog := clampf(charged_tools.elapsed / rtime, 0.0, 1.0)
		var ring_col := Color(1.0, 0.88, 0.25, 0.85) if prog >= 1.0 else Color(0.75, 0.92, 1.0, 0.7)
		draw_arc(Vector2(0, -14), 16.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 20, ring_col, 2.2)
		if prog >= 1.0:
			var burst := clampf((charged_tools.elapsed - rtime) / 0.22, 0, 1)
			for k in 8:
				var spoke := Vector2.from_angle(k * PI / 4.0 + motion.elapsed * 1.5)
				var at := Vector2(0, -14) + spoke * (16 + burst * 8)
				draw_line(at, at + spoke * (7 - burst * 5), Color("#fff7c3"), 1.6)

	if r_hold_progress > 0.02:
		draw_arc(origin + Vector2(0, -44), 9.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(r_hold_progress, 0.0, 1.0), 18, Color(1.0, 0.90, 0.45, 0.9), 2.2)

	if motion.action == "whistle":
		var wu := motion.progress
		var mouth := origin + Vector2(facing.x * 5.0, -26.0)
		for k in range(2):
			var rp := fmod(wu * 2.2 + float(k) * 0.45, 1.0)
			var alpha := (1.0 - rp) * 0.85 * sin(minf(1.0, wu * 4.0) * PI * 0.5)
			var col := Color(1.0, 0.92, 0.52, alpha)
			var ang := facing.angle()
			draw_arc(mouth, 7.0 + rp * 24.0, ang - 0.75, ang + 0.75, 12, col, 1.8)
		var note_pos := mouth + facing * (10.0 + wu * 20.0) + Vector2(sin(wu * TAU * 2.0) * 3.0, -6.0 - wu * 14.0)
		draw_string(ThemeDB.fallback_font, note_pos, "♪", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.94, 0.55, 1.0 - wu * 0.7))

	if farm.web > 0 or farm.poison > 0:
		preload("res://scenes/entities/wild_attack_art.gd").ailments(self, farm.web, farm.poison)
	if survival.is_sheltered():
		draw_arc(Vector2(0, -12), 18.0, 0.0, TAU, 24, Color(0.5, 0.88, 1.0, 0.55), 1.6)

func draw_placement_preview(canvas: Node2D) -> void:
	placement_preview.draw(canvas)

# 行走、疾跑、骑乘、闪避与碰撞滑移。
func _handle_movement(delta: float) -> void:
	movement.handle_movement(delta)

# 饥饿、气温、黑暗、受伤保护与重生。
func take_damage(amount: float, knockback: Vector2 = Vector2.ZERO, is_env_damage: bool = false) -> bool:
	return survival.take_damage(amount, knockback, is_env_damage)

func _trigger_respawn() -> void:
	survival.trigger_respawn()

func get_darkness_danger() -> float:
	return survival.get_darkness_danger()

# 范围农具的蓄力判定、网格计算和释放。
func _get_charged_aoe_tiles() -> Array[Vector2i]:
	return charged_tools.get_charged_aoe_tiles()

func _release_aoe_charge() -> void:
	charged_tools.release_aoe_charge()

# 攻击、工具动作、采集与命中时机。
func _perform_primary_action(mpos: Vector2 = mouse_in_world()) -> void:
	primary_action.perform_primary_action(mpos)

func _update_strike(delta: float) -> void:
	primary_action.update_strike(delta)

# 丢弃、食用、治疗以及快捷补给选择。
func drop_selected_item(drop_all: bool = false) -> bool:
	return supplies.drop_selected_item(drop_all)

func quick_heal() -> bool:
	return supplies.quick_heal()

func quick_eat() -> bool:
	return supplies.quick_eat()

# 场景交互、设施操作与清株确认。
func _perform_context_interact() -> void:
	interaction.perform_context_interact()

func _interact_with_structure(anchor: Vector2i, sdata: Dictionary) -> void:
	interaction.interact_with_structure(anchor, sdata)
