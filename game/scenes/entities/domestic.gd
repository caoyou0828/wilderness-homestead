extends Node2D

var farm
var data: Dictionary
var target := Vector2.ZERO
var aim := Vector2.ZERO
var cooldown := 0.0
var rethink := 0.0
var walking := false
var mirror := false
var state := "ROAM_GRAZE"
var phase := 0.0
var fetch_target: Node2D = null
var carrying := false
var _stuck_time := 0.0
var _rest_spot := Vector2.ZERO
var _rest_home := Vector2(-99999.0, -99999.0)
var _walk_cycle := 0.0
var graze_timer := 0.0
var nap_timer := 0.0
var _crumb_cd := 0.0

func setup(owner_farm, pet: Dictionary, start: Vector2) -> void:
	farm = owner_farm
	data = pet
	global_position = start
	target = start
	aim = start
	_rest_spot = start
	_rest_home = start

func _is_point_walkable(pos: Vector2) -> bool:
	if data.id == "owl":
		return true
	var t: Vector2i = farm.w.world_to_tile(pos)
	if data.id == "duck" and farm.w.get_tile_type(t.x, t.y) == "water":
		return true
	return farm.w.is_circle_walkable(pos, 5.0)

func _pick_walkable_around(center: Vector2, min_r: float, max_r: float, attempts: int = 10) -> Vector2:
	for _i in range(attempts):
		var cand := center + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(min_r, max_r)
		if _is_point_walkable(cand):
			return cand
	var safe: Vector2 = farm.w.safe_standing_position(center)
	return safe

func _get_rest_spot() -> Vector2:
	if _rest_home.distance_to(target) > 12.0 or not _is_point_walkable(_rest_spot):
		_rest_home = target
		var angle := float(int(data.uid.substr(1))) * 2.39996
		var base := target + Vector2.RIGHT.rotated(angle) * 44.0
		if _is_point_walkable(base):
			_rest_spot = base
		else:
			_rest_spot = _pick_walkable_around(target, 32.0, 58.0, 12)
	return _rest_spot

func _move_slide(dest_goal: Vector2, speed: float, delta: float) -> bool:
	var step := (dest_goal - global_position)
	var dist := step.length()
	if dist <= 0.01:
		return false
	var move_vec := step.normalized() * minf(dist, speed * delta)
	if data.id == "owl":
		global_position += move_vec
		return true
	var moved := false
	var try_x := global_position + Vector2(move_vec.x, 0.0)
	if absf(move_vec.x) > 0.001 and _is_point_walkable(try_x):
		global_position.x = try_x.x
		moved = true
	var try_y := global_position + Vector2(0.0, move_vec.y)
	if absf(move_vec.y) > 0.001 and _is_point_walkable(try_y):
		global_position.y = try_y.y
		moved = true
	return moved

func _process(delta: float) -> void:
	if GameManager.ui_modal_open or TimeManager.paused or not GameManager.in_game or is_queued_for_deletion():
		return
	if farm.w.in_interior:
		hide()
		return
	if not visible:
		show()

	# 若因建造或其他原因导致动物自身落在不可走格上，轻推至最近安全空地，避免永久卡死
	if not _is_point_walkable(global_position):
		global_position = farm.w.safe_standing_position(global_position)

	# 正在回应玩家长吹口哨召唤跑过来时，优先疾奔/飞向玩家
	if farm.summoning_uid == data.uid:
		phase += delta
		_walk_cycle += delta * (12.0 if data.id == "falcon" else 10.5)
		graze_timer = 0.0
		nap_timer = 0.0
		var ppos: Vector2 = farm.w.player.global_position
		var to_p := ppos - global_position
		if absf(to_p.x) > 1.5:
			mirror = to_p.x < 0
		walking = true
		state = "SUMMON_RUN"
		var run_spd := 250.0 if data.id == "falcon" else 225.0
		if data.id == "falcon":
			global_position = global_position.move_toward(ppos, run_spd * delta)
		elif not _move_slide(ppos, run_spd, delta):
			# 若路径被栅栏/建筑卡住，平滑跳过障碍朝玩家推进
			global_position = global_position.move_toward(ppos, run_spd * 0.85 * delta)
		queue_redraw()
		return

	var c: Dictionary = ItemDB.animals[data.id]
	var wild_night := TimeManager.is_night()
	var helper: bool = c.category == "helper"
	var outside: bool = not wild_night and farm.yards[data.home].pasture and TimeManager.weather == "sunny" and TimeManager.get_season() != "winter"
	var is_mount_parked: bool = c.category == "mount" and data.mode == "stay"
	if is_mount_parked:
		state = "SLEEP" if wild_night else "PARKED"
	else:
		state = "ROAM_GRAZE" if outside else ("SLEEP" if wild_night else "SEEK_TROUGH")
	if helper:
		if data.mode == "follow":
			state = "FOLLOW_ASSIST"
		elif wild_night and data.id == "cat":
			state = "SLEEP"
		else:
			state = "GUARD_PATROL"
	if data.injury > 0:
		state = "SLEEP"

	phase += delta
	rethink -= delta
	cooldown -= delta
	graze_timer = maxf(0.0, graze_timer - delta)
	nap_timer = maxf(0.0, nap_timer - delta)
	_crumb_cd = maxf(0.0, _crumb_cd - delta)

	if state == "SLEEP" or data.mode == "follow" or fetch_target != null or data.injury > 0:
		graze_timer = 0.0
		nap_timer = 0.0

	var can_roam: bool = (not is_mount_parked) and (data.mode != "stay") and (data.mode != "follow") and (state != "SLEEP") and (data.injury <= 0)
	if rethink <= 0.0 and can_roam:
		if not walking and graze_timer <= 0.0 and nap_timer <= 0.0 and data.id != "owl":
			var idle_roll := randf()
			if data.id in ["cat", "dog", "pig", "bunny"] and idle_roll < 0.16:
				nap_timer = randf_range(3.8, 6.4)
				rethink = nap_timer + randf_range(0.6, 1.4)
				aim = global_position
			elif idle_roll < 0.62:
				graze_timer = randf_range(2.2, 4.2)
				rethink = graze_timer + randf_range(0.5, 1.4)
				aim = global_position
			else:
				rethink = randf_range(1.6, 3.8)
				var radius := 94.0 if outside else 56.0
				if data.id == "dog" and helper and data.mode == "home":
					radius = 240.0
				elif data.id == "cat":
					radius = 110.0 if outside else 62.0
				var min_r := 32.0 if data.id == "cat" else 18.0
				aim = _pick_walkable_around(target, min_r, radius, 10)
				if data.id == "duck" and outside:
					var t: Vector2i = farm.tile(data.home)
					for _j in 12:
						var p := t + Vector2i(randi_range(-3, 3), randi_range(-3, 3))
						if farm.w.get_tile_type(p.x, p.y) == "water":
							aim = farm.w.tile_to_world_center(p)
							break
		else:
			rethink = randf_range(1.6, 3.8)
			var radius := 94.0 if outside else 56.0
			if data.id == "dog" and helper and data.mode == "home":
				radius = 240.0
			elif data.id == "cat":
				radius = 110.0 if outside else 62.0
			var min_r := 32.0 if data.id == "cat" else 18.0
			aim = _pick_walkable_around(target, min_r, radius, 10)
			if data.id == "duck" and outside:
				var t: Vector2i = farm.tile(data.home)
				for _j in 12:
					var p := t + Vector2i(randi_range(-3, 3), randi_range(-3, 3))
					if farm.w.get_tile_type(p.x, p.y) == "water":
						aim = farm.w.tile_to_world_center(p)
						break

	if data.mode != "follow" or data.injury > 0:
		fetch_target = null
		carrying = false
	if data.mode == "stay":
		aim = target
	if data.mode == "follow":
		aim = target + Vector2(-24, 15)
		if global_position.distance_to(target) > 320:
			global_position = target + Vector2(-18, -28 if data.id == "owl" else 12)
			fetch_target = null
			carrying = false
	if state == "SLEEP" and data.mode != "stay":
		# 夜间/休养回到畜舍旁的可站立空地，避免一直撞向建筑中心原地踏步
		aim = _get_rest_spot()
	var owl_follow: bool = data.id == "owl" and data.mode == "follow"
	if owl_follow:
		aim = target + Vector2(-18.0 + cos(phase * 1.5) * 7.0, -32.0 + sin(phase * 2.4) * 4.5)
	elif data.id == "owl" and data.mode == "home" and data.injury <= 0:
		var orbit_r := 52.0 if wild_night else 34.0
		aim = target + Vector2(cos(phase * 0.95) * orbit_r, sin(phase * 0.95) * orbit_r * 0.65 - 16.0)
	if data.state == "DOMESTICATED" and data.injury == 0 and (helper or data.id == "goose"):
		assist()

	var step := aim - global_position
	var dist := step.length()
	if is_mount_parked and dist <= 12.0:
		walking = false
		_stuck_time = 0.0
		if state == "PARKED" and rethink <= 0.0:
			rethink = randf_range(3.0, 6.2)
			if randf() < (0.45 if data.id == "falcon" else 0.62):
				graze_timer = randf_range(2.2, 4.0)
		if state == "PARKED" and graze_timer > 0.0 and _crumb_cd <= 0.0 and data.id != "falcon":
			if farm.w.player != null and global_position.distance_to(farm.w.player.global_position) < 260.0:
				_crumb_cd = randf_range(1.0, 1.7)
				farm.w.spawn_hit_particles(global_position + Vector2(-11.0 if mirror else 11.0, -3.0), Color("#7cb342"), 2)
		queue_redraw()
		return

	if owl_follow and fetch_target == null and dist < 72.0:
		walking = true
		if absf(step.x) > 1.5:
			mirror = step.x < 0
		global_position = global_position.lerp(aim, minf(1.0, delta * 6.5))
		_stuck_time = 0.0
	elif dist > 5.0:
		mirror = step.x < 0
		var speed := 27.0
		if helper:
			if data.id == "cat":
				speed = 58.0
			else:
				speed = 215.0 if (fetch_target != null or owl_follow) else 158.0
		var moved := _move_slide(aim, speed, delta)
		walking = moved
		if moved:
			_stuck_time = 0.0
		else:
			_stuck_time += delta
			if _stuck_time > 0.35:
				_stuck_time = 0.0
				if fetch_target != null and not carrying:
					fetch_target = null
				if can_roam:
					aim = _pick_walkable_around(global_position, 28.0, 96.0, 10)
					rethink = randf_range(1.4, 2.8)
				elif state == "SLEEP":
					_rest_spot = global_position
					aim = global_position
				else:
					aim = global_position
	else:
		walking = owl_follow
		_stuck_time = 0.0

	if walking:
		graze_timer = 0.0
		nap_timer = 0.0
		_walk_cycle += delta * (9.5 if (helper and data.id != "cat") else 6.8)
	elif graze_timer > 0.0 and state != "SLEEP" and _crumb_cd <= 0.0 and data.id not in ["cat", "dog", "owl", "falcon"]:
		if farm.w.player != null and global_position.distance_to(farm.w.player.global_position) < 260.0:
			_crumb_cd = randf_range(0.95, 1.65)
			var crumb_col := Color("#f4d06f") if data.id in ["hen", "silkie", "duck", "goose"] else Color("#7cb342")
			farm.w.spawn_hit_particles(global_position + Vector2(-10.0 if mirror else 10.0, -3.0), crumb_col, 2)

	if carrying and is_instance_valid(fetch_target) and not fetch_target.is_queued_for_deletion():
		fetch_target.global_position = global_position + Vector2(0, -4 if data.id == "dog" else 10)
	queue_redraw()

func _can_fetch_drop(drop: Node2D, owl: bool) -> bool:
	if not is_instance_valid(drop) or not drop.visible or drop.is_queued_for_deletion() or drop._age < 0.35 or drop._must_leave_first or drop._age < drop.pickup_delay:
		return false
	if not owl and not (drop.item_id.ends_with("hide") or drop.item_id.ends_with("meat") or drop.item_id in ["pork", "beef", "venison", "mutton", "poultry", "fur"]):
		return false
	var d_player := drop.global_position.distance_to(target)
	return d_player < 192.0 and d_player > 22.0

func assist() -> void:
	if data.id in ["cat", "badger"]:
		return
	var owl: bool = data.id == "owl"
	var busy_combat := false
	for mob in get_tree().get_nodes_in_group("creatures"):
		if not mob.visible or mob.is_queued_for_deletion() or mob.global_position.distance_to(target) > 340:
			continue
		var hostile: bool = mob.behavior in ["hostile", "boar", "slime"] or mob._provoked
		if owl and hostile and (TimeManager.is_night() or data.mode == "follow"):
			mob.highlight = 0.5
		if data.id == "goose" and hostile and TimeManager.is_night() and cooldown <= 0:
			farm.say("鹅群警报！有野兽靠近禽舍。")
			SfxManager.play("error")
			cooldown = 16
		if data.id == "dog":
			var hunt: bool = data.mode == "follow" and mob.creature_id in ["deer", "wild_rabbit"]
			if hostile or hunt:
				busy_combat = true
				fetch_target = null
				carrying = false
				aim = mob.global_position
				var d := global_position.distance_to(aim)
				if hunt and d < 85:
					mob.hounded = 1.5
				if d < 36 and cooldown <= 0 and hostile:
					mob.take_damage(12, global_position.direction_to(aim))
					cooldown = 1.1
				break
	if (data.id == "dog" or owl) and data.mode == "follow" and not busy_combat:
		if fetch_target != null and (not is_instance_valid(fetch_target) or fetch_target.is_queued_for_deletion() or fetch_target.global_position.distance_to(target) > 260.0):
			fetch_target = null
			carrying = false
		if fetch_target == null and cooldown <= 0:
			var best: Node2D = null
			var best_d := 9999.0
			for drop in get_tree().get_nodes_in_group("pasture_pickups"):
				if _can_fetch_drop(drop, owl):
					var d := global_position.distance_to(drop.global_position)
					if d < best_d:
						best_d = d
						best = drop
			fetch_target = best
			carrying = false
		if fetch_target != null:
			if not carrying:
				aim = fetch_target.global_position
				if global_position.distance_to(fetch_target.global_position) <= 20.0:
					carrying = true
			if carrying:
				aim = target
				if global_position.distance_to(target) <= 28.0:
					fetch_target.global_position = target
					fetch_target = null
					carrying = false
					cooldown = 0.35

func _draw() -> void:
	var scale_by := 0.6 if data.age < 3 else 1.0
	var is_sleeping: bool = (state == "SLEEP" and not walking) or (nap_timer > 0.0 and not walking)
	var is_grazing: bool = (not is_sleeping) and (not walking) and graze_timer > 0.0
	var frame := 0
	if is_sleeping:
		frame = 3
	elif is_grazing:
		frame = 2
	elif walking:
		frame = int(_walk_cycle) % 2
	var tex: Texture2D = ArtDB.animals.get(data.id + str(frame), ArtDB.animals[data.id + "0"])
	if data.id != "owl" or data.mode != "follow":
		draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.35))
		draw_circle(Vector2.ZERO, (11.5 if is_sleeping else 10.0) * scale_by, Color("#311e3544"))
	var draw_y := -36.0
	if state == "SUMMON_RUN" and data.id == "falcon":
		draw_y = -48.0
	var offset_y := 0.0
	var tilt := 0.0
	var sx := scale_by
	var sy := scale_by
	var dir_sign := -1.0 if mirror else 1.0
	if is_sleeping:
		var breath := sin(phase * 2.1)
		sx = scale_by * (1.0 + breath * 0.032)
		sy = scale_by * (1.0 - breath * 0.032)
		offset_y = 2.0 * scale_by
	elif is_grazing:
		var chew := sin(phase * 8.0)
		offset_y = chew * 0.65
		tilt = (0.025 + chew * 0.025) * dir_sign
	elif walking:
		if data.id in ["owl", "falcon"]:
			offset_y = sin(_walk_cycle * PI) * 2.2
		else:
			offset_y = -absf(sin(_walk_cycle * PI)) * 1.9
			tilt = sin(_walk_cycle * PI) * 0.045 * dir_sign
	else:
		var idle_b := sin(phase * 2.5)
		sy = scale_by * (1.0 + idle_b * 0.014)
	draw_set_transform(Vector2(0.0, offset_y), tilt, Vector2(-sx if mirror else sx, sy))
	draw_texture(tex, Vector2(-24, draw_y))
	draw_set_transform(Vector2.ZERO)
	var symbol := ""
	if data.state == "TAMING":
		symbol = "%d%%" % int(100 * data.progress / data.days)
	if data.injury > 0:
		symbol = "+"
	if state == "SUMMON_RUN":
		symbol = "!"
	if symbol != "":
		draw_string(ThemeDB.fallback_font, Vector2(-5, -30), symbol, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#fff1b1"))
	elif is_sleeping:
		for i in range(2):
			var t_z := fmod(phase * 0.55 + float(i) * 0.5, 1.0)
			var zx := (5.0 if not mirror else -9.0) + sin(t_z * TAU) * 2.5 + float(i) * 2.5
			var zy := -18.0 - t_z * 16.0
			var za := clampf(sin(t_z * PI) * 1.15, 0.0, 0.92)
			var z_glyph := "z" if i == 0 else "Z"
			var z_size := 9 if i == 0 else 11
			draw_string(ThemeDB.fallback_font, Vector2(zx, zy), z_glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, z_size, Color(1.0, 0.95, 0.7, za))
