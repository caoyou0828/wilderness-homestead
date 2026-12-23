extends RefCounted
## 群居、捕食与栖地偏好。感知错峰更新，同群只读自己的成员表。
const Painter := preload("res://scenes/entities/animal_motion_painter.gd")
const Attack := preload("res://scenes/entities/wild_attack.gd")

var scene := preload("res://scenes/entities/wild_scenes.gd").new()
var alarm_time := 0.0
var alarm_pos := Vector2.ZERO
var curl := 0.0
var in_water := false
var _water_clock := 0.0
var cub_pos := Vector2.ZERO
var _cub_moving := false
var _cub_mirror := false
var _sense := randf_range(0.0, 0.38)
var _sniff := randf_range(1.0, 4.0)
var _gather_at := Vector2.ZERO
var _chase_prey := Vector2.ZERO
var _group_force := Vector2.ZERO
var _away := Vector2.ZERO
var _last_step := Vector2.ZERO
var _step_side := -1.0
var _tracks: Array[Dictionary] = []
var _side := 1.0 if randf() < 0.5 else -1.0
var _turn := 0.0
var _turn_dir := Vector2.ZERO
var _probe_cd := 0.0
var _last_track := 1.0

func join_pack(member: int, anchor: Vector2) -> void:
	_last_step = anchor
	# 相邻成员分走两翼。绕障时仍可以换向。
	_side = -1.0 if member % 2 else 1.0

static func _present(other) -> bool:
	return is_instance_valid(other) and not other.is_queued_for_deletion() and other.visible

func group_size(pack: Array) -> int:
	var n := 0
	for other in pack:
		if _present(other):
			n += 1
	return n

func description(mob) -> String:
	if mob.state=="idle" and scene.meal!="":
		return "浅滩捕鱼" if scene.meal=="fry" else "拍巢偷蜜"
	if scene.stalking and mob.state=="wander":
		return "伏低潜行"
	if curl > 0.0:
		return "蜷成刺球"
	if in_water:
		return "划水觅鱼" if mob.creature_id == "otter" else "振翅过水"
	if mob.state == "flee":
		return "受惊逃离"
	if mob.state == "chase":
		return "寻找出手机会"
	if mob._nap_timer > 0.0:
		return "酣睡中"
	if mob.cub:
		return "带崽护幼"
	if mob._graze_timer > 0.0:
		return "低头觅食"
	if _chase_prey != Vector2.ZERO:
		return "追踪猎物"
	if mob.state == "return":
		return "返回领地"
	if _group_force.length() > 0.25:
		return "跟随同伴"
	return "巡视领地" if mob.hostile_now() else "林下漫步" if mob.cfg.zone == "deep_forest" else "自由活动"

func warn_others(mob, pos: Vector2) -> void:
	for other in mob.pack:
		if not _present(other) or other == mob or other.global_position.distance_to(mob.global_position) > 218.0:
			continue
		other.habits.alarm_pos = pos
		other.habits.alarm_time = randf_range(1.2, 1.9)
		other._nap_timer = 0.0

func _social(mob) -> void:
	var leader = null
	_group_force = Vector2.ZERO
	_away = Vector2.ZERO
	for other in mob.pack:
		if not _present(other):
			continue
		if leader == null:
			leader = other
		if other == mob:
			continue
		var offset: Vector2 = mob.global_position - other.global_position
		var dist := offset.length()
		var space := 24.0 if mob.creature_id in ["bee", "bat", "beetle", "wild_rabbit"] else 40.0
		if dist < space:
			_away += (offset.normalized() if dist > 0.1 else Vector2(_side, 0.5)) * (1.0 - dist / space)
	if leader != mob and leader != null:
		var lead: Vector2 = leader.global_position - mob.global_position
		if lead.length() > 84:
			_group_force += lead.normalized() * clampf((lead.length() - 84) / 140.0, 0, 0.72)
		if leader.state == "wander":
			_group_force += leader._wander_dir * 0.15
	_group_force += _away * 0.75

func _observe(mob, world, info: Dictionary) -> void:
	_chase_prey = Vector2.ZERO
	var hunts: Array = info.get("hunt", [])
	var nervous := bool(info.get("prey", false))
	if (hunts.is_empty() and not nervous) or mob._provoked or mob._nap_timer > 0:
		return
	# 不自动击杀环境动物，追逐只改变位置和警戒，避免挂机刷掉落或耗空种群。
	var radius := 142.0 if nervous else 186.0
	var nearest := radius * radius
	for other in world.creatures_near(mob.global_position, radius):
		if other == mob or not _present(other):
			continue
		var d2: float = mob.global_position.distance_squared_to(other.global_position)
		if d2 >= nearest:
			continue
		if nervous:
			var hunter: Dictionary = ItemDB.wildlife.get(other.creature_id, {})
			if other.creature_id in ["fox","wolf"] and d2>86.0*86.0 and other.habits.scene.stalking:
				continue
			if mob.creature_id not in hunter.get("hunt", []):
				continue
			alarm_pos = other.global_position
			alarm_time = 1.25
		else:
			if other.creature_id not in hunts:
				continue
			_chase_prey = other.global_position
		nearest = d2
	if nervous and nearest < radius * radius and mob.state != "flee":
		warn_others(mob, alarm_pos)

func _find_food(mob, world, info: Dictionary) -> void:
	_gather_at = Vector2.ZERO
	if mob.creature_id in ["bear","egret"]:
		scene.look(mob,world)
		return
	if mob.cfg.zone in ["beach", "waterside"]:
		_gather_at = mob.home_pos
		if mob.creature_id == "otter" and not in_water:
			var home: Vector2i = world.world_to_tile(mob.home_pos)
			for step in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var tile: Vector2i = home + step
				if world.get_tile_type(tile.x,tile.y) == "water" and world.get_biome_at(tile.x,tile.y) != "ocean":
					_gather_at = world.tile_to_world_center(tile)
					break
	elif info.has("near") and mob.creature_id != "bee":
		var found: Dictionary = world.find_nearest_prop_pos(mob.global_position, String(info.near), 145.0)
		if not found.is_empty() and mob.home_pos.distance_to(found.pos) < 185.0:
			_gather_at = found.pos

func _follow_parent(mob, world, dt: float) -> void:
	var parent: Vector2 = mob.global_position
	var distance := parent.distance_to(cub_pos)
	if cub_pos == Vector2.ZERO or distance > 190.0:
		cub_pos = parent
		_cub_moving = false
	var side := 1.0 if mob.mirror else -1.0
	var follow := parent + Vector2(side * 22, 8)
	if mob.attack.busy() or mob.state in ["chase", "stunned"]:
		follow = mob.home_pos
		if cub_pos.distance_to(follow) < 24.0:
			_cub_moving = false
			return
	if cub_pos.distance_to(follow) < 5.0:
		_cub_moving = false
		return
	var next := cub_pos.move_toward(follow, dt * clampf(45.0 + distance, 51, 135))
	if not world.is_circle_walkable(next, 4.0):
		next = cub_pos.move_toward(parent, dt * 74)
		if not world.is_circle_walkable(next, 4.0):
			_cub_moving = false
			return
	_cub_moving = true
	if absf(next.x - cub_pos.x) > 0.18:
		_cub_mirror = next.x < cub_pos.x
	cub_pos = next

func tick(mob, world, dt: float, player_dist: float) -> void:
	scene.update(mob,dt)
	alarm_time = maxf(0, alarm_time - dt)
	curl = maxf(0, curl - dt)
	_turn = maxf(0, _turn - dt)
	_probe_cd = maxf(0, _probe_cd - dt)
	if mob.cub:
		_follow_parent(mob, world, dt)
	if mob.creature_id in ["otter", "egret"]:
		in_water = world.rivers.contact(mob.global_position, 2.0) > 0.0
		_water_clock += dt
	if mob.creature_id in ["bison","deer","horse","wolf","lynx","bear","oak_boar","rock_boar","otter","egret","wild_goat","fox"]:
		_step_tracks(mob, dt)
	_sense -= dt
	if _sense > 0.0:
		return
	_sense = randf_range(0.29, 0.49)
	_social(mob)
	var info: Dictionary = ItemDB.wildlife.get(mob.creature_id, {})
	if not mob.attack.busy() and player_dist < 565:
		_observe(mob, world, info)
		_sniff -= _sense
		scene.check_hive(mob,world)
		if _sniff <= 0.0 and scene.meal=="" and mob.state in ["wander", "idle"]:
			_sniff = randf_range(4.6, 9.0)
			_find_food(mob, world, info)

func can_strike(mob) -> bool:
	if _probe_cd > 0.0:
		return false
	_probe_cd = 0.13
	# 同一群里只有前锋起手，其他成员在侧面游走，避免同帧叠加攻击。
	for mate in mob.pack:
		if mate != mob and _present(mate) and mate.attack.phase in ["windup", "strike"]:
			return false
	return true

func hunt(mob, world, aim: Vector2, distance: float, kind: String) -> Vector2:
	if not Attack.MOVES.has(kind):
		return Vector2.ZERO
	var pos: Vector2 = mob.global_position
	if aim.is_zero_approx():
		aim = Vector2(_side, 0)
	var reach := float(Attack.MOVES[kind].range)
	var step := aim
	if distance < 0.66 * reach:
		step = -aim * 0.63 + aim.orthogonal() * 0.36 * _side
	elif distance <= reach * 0.96:
		step = aim.orthogonal() * _side * 0.63
	elif mob.creature_id in ["lynx", "wolf"]:
		step = aim.rotated(_side * (0.61 if mob.creature_id == "lynx" else 0.41))
	elif mob.creature_id in ["bat", "bee"]:
		step = aim.rotated(sin(mob._hop_phase * 0.65) * 0.36)
	step = (step + _away * 0.8).limit_length()
	if mob.creature_id in ["bat", "bee"]:
		return step
	if _turn > 0:
		return _turn_dir
	if not mob._can_step(world, pos + step * 14.0):
		for rad: float in [0.75, 1.28, 1.86, 2.45]:
			for sign_y: float in [_side, -_side]:
				var trial := aim.rotated(rad * sign_y)
				if mob._can_step(world, pos + trial * 15.0):
					_side = sign_y
					_turn_dir = trial * 0.83
					_turn = 0.24
					return _turn_dir
	return step

func roam(mob, dist: float, origin: float) -> Vector2:
	var id: String = mob.creature_id
	var home: Vector2 = mob.home_pos - mob.global_position
	if in_water and (id == "egret" or origin > 66.0):
		mob.state = "wander"
		mob._wander_dir = home.normalized()
		return mob._wander_dir * (0.88 if id == "egret" else 0.5)
	if id in ["bee", "bat"]:
		mob.state = "wander"
		if mob._state_timer <= 0.0:
			mob._state_timer = randf_range(0.84, 1.84)
			mob._wander_dir = mob._wander_dir.rotated(randf_range(-1.3,1.3))
		if origin > (104 if id == "bee" else 144):
			mob._wander_dir = home.normalized().rotated(_side * 0.56)
		return (mob._wander_dir.rotated(sin(mob._hop_phase * 0.55)*0.31) * 0.57 + _away * 0.5).limit_length(0.83)
	scene.stalking=false
	if scene.rest<=0.0 and _chase_prey!=Vector2.ZERO and dist>130.0 and origin<185.0:
		return scene.trail(mob,_chase_prey)
	if scene.meal!="" or (scene.search>0.0 and dist>106 and origin<185.0):
		return scene.feed(mob)
	if mob._state_timer <= 0 or mob.state not in ["wander","idle"]:
		mob._graze_timer = 0
		mob._nap_timer = 0
		var bank: bool = mob.cfg.zone in ["waterside","beach"]
		var to_food: Vector2 = _gather_at - mob.global_position
		var near_food := _gather_at != Vector2.ZERO and to_food.length() < (12.0 if id == "otter" else 43.0)
		var rest: bool = not mob.hostile_now() and (TimeManager.is_night() or (TimeManager.is_raining() and not bank) or id in ["cat","dog","fox","wild_rabbit","oak_boar","bear","snapper"])
		if (id == "otter" and not near_food and _gather_at != Vector2.ZERO) or origin > (78 if bank else 170) or _group_force.length() > 0.36 or randf() < 0.48:
			mob.state = "wander"
			mob._state_timer = randf_range(1.0,2.15)
			mob._wander_dir = Vector2.RIGHT.rotated(randf()*TAU)
			if origin > (68 if bank else 155):
				mob._wander_dir = home.normalized()
			elif _gather_at != Vector2.ZERO and not near_food:
				mob._wander_dir = to_food.normalized()
		else:
			mob.state = "idle"
			mob._state_timer = randf_range(0.92,2.1)
			if rest and dist > 142.0 and randf() < (0.52 if TimeManager.is_night() else 0.25):
				mob._nap_timer = randf_range(3.8, 8.0)
				mob._state_timer = mob._nap_timer
			elif dist > 110 and not mob.hostile_now() and id not in ["crab","beetle"] and (near_food or randf() < 0.55):
				mob._graze_timer = randf_range(1.6,3.6)
				mob._state_timer = mob._graze_timer
	if mob.state == "wander":
		return (mob._wander_dir * 0.32 + _group_force).limit_length(0.64)
	return Vector2.ZERO

func _step_tracks(mob, dt: float) -> void:
	_last_track += dt
	for i in range(_tracks.size() - 1, -1, -1):
		_tracks[i].life -= dt
		if _tracks[i].life <= 0:
			_tracks.remove_at(i)
	if in_water or (mob.creature_id == "egret" and mob.state == "flee"):
		return
	if _last_track > 0.13 and _last_step.distance_to(mob.global_position) > 19:
		var point: Vector2 = mob.global_position
		var d := _last_step.direction_to(point)
		_last_step = point
		_last_track = 0
		if _tracks.size() >= 6:
			_tracks.pop_front()
		_tracks.append({"at":point + d.orthogonal() * 3.0 * _step_side, "life":1.18, "dir":d})
		_step_side = -_step_side

func draw_traces(mob) -> void:
	if in_water and mob.creature_id == "otter":
		mob.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.38))
		for i in 3:
			var u := fposmod(_water_clock * 0.91 + i / 3.0, 1.0)
			var p := Vector2((-1 if not mob.mirror else 1) * 15.0 * u * mob._move_blend,0)
			mob.draw_arc(p, 8.0 + 17.0 * u, 0, TAU, 24, Color(0.76,0.97,1.0,0.75 * (1.0-u)),1.4)
		mob.draw_set_transform(Vector2.ZERO)
	for mark in _tracks:
		var col := Color(0.24,0.16,0.12,0.35 * float(mark.life))
		var at: Vector2 = mark.at - mob.global_position
		var d: Vector2 = mark.dir
		var hoof: bool = mob.creature_id in ["bison","deer","horse","oak_boar","rock_boar","wild_goat"]
		if hoof:
			for sign_x: int in [-1,1]:
				var p := at + d.orthogonal() * sign_x * 1.6
				mob.draw_line(p, p + d * 3, col, 1.8)
		else:
			mob.draw_circle(at, 1.9, col)
			for i in [-1,0,1]:
				mob.draw_circle(at + d.rotated(0.65*i) * 3.2, 0.85, col)

func draw_cub(mob, tint: Color) -> void:
	if cub_pos == Vector2.ZERO:
		return
	var pos: Vector2 = cub_pos - mob.global_position
	mob.draw_set_transform(pos, 0, Vector2(1,0.32))
	mob.draw_circle(Vector2.ZERO, 7, Color("#3325395a"))
	mob.draw_set_transform(pos, 0, Vector2(-0.56 if _cub_mirror else 0.56,0.56))
	var moving := 1.0 if _cub_moving else 0.0
	Painter.draw_animal(mob, "oak_boar", mob._hop_phase*1.8, moving, moving, mob._nap_timer > 0, false, tint.lightened(0.15))
	mob.draw_set_transform(Vector2.ZERO)
