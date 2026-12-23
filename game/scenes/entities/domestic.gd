extends Node2D

const MountPainter := preload("res://scenes/entities/mount_painter.gd")
const Fauna := preload("res://assets/fauna_art.gd")
const AnimalPainter := preload("res://scenes/entities/animal_motion_painter.gd")
const AttackArt := preload("res://scenes/entities/wild_attack_art.gd")
var bite := preload("res://scenes/entities/wild_attack.gd").new()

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
var _move_blend := 0.0
var _run_blend := 0.0
var _turn_cd := 0.0
var _last_mirror := false
var _flip_squeeze := 1.0
var graze_timer := 0.0
var nap_timer := 0.0
var _crumb_cd := 0.0
var _family_tick := 0.0
var _swimming := false
var _affection := 0.0

func enjoy_food() -> void:
	_affection = 1.9
	graze_timer = 1.7
	nap_timer = 0.0
	rethink = 2.0
	queue_redraw()

func _stay_with_family() -> void:
	# 自动添崽保留出生时的亲本编号，迁舍或亲本离开后就近跟随同舍的同种成畜。
	var parent = farm.views.get(data.get("parent", ""))
	if not is_instance_valid(parent) or parent.is_queued_for_deletion() or parent.data.home != data.home or parent.data.id != data.id:
		parent = null
		var best := INF
		for adult in farm.views.values():
			if not is_instance_valid(adult) or adult.is_queued_for_deletion() or adult.data.home != data.home or adult.data.id != data.id or adult.data.age < 3:
				continue
			var d := global_position.distance_squared_to(adult.global_position)
			if d < best:
				best = d
				parent = adult
	if parent == null:
		return
	var lead: Vector2 = parent.global_position
	if global_position.distance_to(lead) > 46.0:
		var slot := int(data.uid.substr(1)) * 2.39996
		var way := lead + Vector2.RIGHT.rotated(slot) * 20.0
		aim = way if _is_point_walkable(way) else lead
		graze_timer = 0.0
		nap_timer = 0.0
		rethink = 1.3
	elif parent.graze_timer > 0.0 and not walking:
		graze_timer = minf(1.8, parent.graze_timer)

func _enclosure_rect() -> Rect2:
	if farm == null or data.mode != "home":
		return Rect2()
	return farm.enclosure_yard_rect(String(data.get("home", "")))

func _pick_inside_pen(pen: Rect2, attempts: int = 8) -> Vector2:
	for _i in range(attempts):
		var cand := Vector2(randf_range(pen.position.x, pen.end.x), randf_range(pen.position.y, pen.end.y))
		if _is_point_walkable(cand):
			return cand
	return farm.w.safe_standing_position(pen.get_center())

func _choose_activity(outside: bool, helper: bool) -> void:
	if not walking and graze_timer <= 0.0 and nap_timer <= 0.0 and data.id != "owl":
		var roll := randf()
		if data.id in ["cat", "dog", "pig", "bunny"] and roll < 0.16:
			nap_timer = randf_range(3.8, 6.4)
			rethink = nap_timer + randf_range(0.6, 1.4)
			aim = global_position
			return
		if roll < 0.62:
			graze_timer = randf_range(2.2, 4.2)
			rethink = graze_timer + randf_range(0.5, 1.4)
			aim = global_position
			return
	rethink = randf_range(1.6, 3.8)
	var pen := _enclosure_rect()
	if data.id == "duck" and outside and (not _swimming or randf() < 0.46):
		var r: Rect2i = farm.yard_rect_tiles(data.home)
		for i in 12:
			var p := Vector2i(randi_range(r.position.x - 3, r.end.x + 2), randi_range(r.position.y - 3, r.end.y + 2))
			if farm.w.get_tile_type(p.x,p.y) == "water":
				aim = farm.w.tile_to_world_center(p)
				return
	# 大型露天畜舍内的动物主要在围栏院落内生活、逛草坪、走到舍内饲料槽啃食，外面清晰可见！
	if pen.has_area() and not (data.id == "dog" and helper and data.mode == "home"):
		var home_key := String(data.home)
		var has_trough_food: bool = farm.has_feed_slot_items(home_key) or float(farm.yards[home_key].get("feed", 0.0)) >= 1.0
		if has_trough_food and randf() < 0.28:
			var tpos: Vector2 = farm.enclosure_trough_pos(home_key) + Vector2(randf_range(-16.0, 16.0), randf_range(-2.0, 8.0))
			if _is_point_walkable(tpos):
				aim = tpos
				return
		var best := -1.0
		for i in 5:
			var candidate := _pick_inside_pen(pen, 6)
			var room := 44.0
			for mate in farm.views.values():
				if mate == self or not is_instance_valid(mate) or mate.is_queued_for_deletion() or mate.data.home != data.home:
					continue
				room = minf(room, candidate.distance_to(mate.global_position))
				room = minf(room, candidate.distance_to(mate.aim))
			if room > best:
				aim = candidate
				best = room
			if best >= 34.0:
				break
		return
	var radius := 94.0 if outside else 56.0
	if data.id == "dog" and helper and data.mode == "home":
		radius = 220.0
	elif data.id == "cat":
		radius = 110.0 if outside else 62.0
	elif data.id == "quail":
		radius *= 0.74
		rethink *= 0.55
	# 在候选草地中挑离同伴稍远的一处，减少成群挤在畜舍门口的重叠。
	var min_r := 32.0 if data.id == "cat" else 18.0
	var best := -1.0
	for i in 4:
		var candidate := _pick_walkable_around(target,min_r,radius,6)
		var room := 43.0
		for mate in farm.views.values():
			if mate == self or not is_instance_valid(mate) or mate.is_queued_for_deletion() or mate.data.home != data.home:
				continue
			room = minf(room, candidate.distance_to(mate.global_position))
			room = minf(room, candidate.distance_to(mate.aim))
		if room > best:
			aim = candidate
			best = room
		if best >= 36.0:
			break

func setup(owner_farm, pet: Dictionary, start: Vector2) -> void:
	farm = owner_farm
	data = pet
	global_position = start
	target = start
	aim = start
	_rest_spot = start
	_rest_home = start

func _is_point_walkable(pos: Vector2) -> bool:
	if not farm.w.in_interior and farm.w.generator.in_fog(pos):
		return false
	if data.id == "owl":
		return true
	var t: Vector2i = farm.w.world_to_tile(pos)
	if data.id == "duck" and farm.w.get_tile_type(t.x, t.y) == "water":
		return true
	return farm.w.is_circle_walkable(pos, Fauna.radius(data.id,int(data.age)))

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
		var pen := _enclosure_rect()
		if pen.has_area():
			# 夜间在畜舍棚檐下的院落上半区整齐卧息，从外面清晰可见
			var idx := int(data.uid.substr(1))
			var fx := fposmod(float(idx) * 0.381966, 0.76) + 0.12
			var fy := 0.14 + fposmod(float(idx) * 0.27, 0.28)
			var spot := pen.position + Vector2(pen.size.x * fx, pen.size.y * fy)
			_rest_spot = spot if _is_point_walkable(spot) else _pick_inside_pen(pen, 8)
		else:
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
		bite.cancel()
		hide()
		return
	if not visible:
		show()
	if bite.busy():
		if data.injury > 0 or farm.summoning_uid == data.uid or farm.w.on_expedition or global_position.distance_to(target) > 390.0:
			bite.cancel()
		else:
			bite.advance(self, farm.w, delta)
			queue_redraw()
			return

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
	_family_tick -= delta
	_affection = maxf(0.0, _affection - delta)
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
		_choose_activity(outside, helper)
	if can_roam and data.age < 3 and c.category == "stock" and _family_tick <= 0.0:
		_family_tick = 0.43
		_stay_with_family()
	if data.id == "duck":
		_swimming = farm.w.rivers.contact(global_position, 2.0) > 0
	if _affection > 0 and data.mode == "home" and state != "SLEEP":
		aim = global_position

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
				farm.w.spawn_hit_particles(global_position + Vector2(-22.0 if mirror else 22.0, -3.0), Color("#7cb342"), 2)
		queue_redraw()
		return

	if owl_follow and fetch_target == null and dist < 72.0:
		walking = true
		if absf(step.x) > 1.5:
			mirror = step.x < 0
		global_position = global_position.lerp(aim, minf(1.0, delta * 6.5))
		_stuck_time = 0.0
	elif dist > 5.0:
		if absf(step.x) > 1.5 and _turn_cd <= 0.0:
			mirror = step.x < 0
			_turn_cd = 0.14
		var speed := 27.0 * (float(c.speed) if c.category == "stock" else 1.0)
		if data.age < 3:
			speed *= 1.36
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

	var fdt := minf(delta, 0.05)
	_turn_cd = maxf(0.0, _turn_cd - fdt)
	var is_running: bool = walking and (state == "SUMMON_RUN" or fetch_target != null or (helper and data.mode == "follow" and dist > 72.0))
	_run_blend = lerpf(_run_blend, 1.0 if is_running else 0.0, 1.0 - exp(-(10.0 if is_running else 7.0) * fdt))
	if walking:
		graze_timer = 0.0
		nap_timer = 0.0
		_walk_cycle += delta * lerpf(6.8, 13.5, _run_blend)
	elif state != "SLEEP":
		_walk_cycle += delta * 2.0
	_move_blend = lerpf(_move_blend, 1.0 if walking else 0.0, 1.0 - exp(-(12.0 if walking else 9.0) * fdt))
	if mirror != _last_mirror:
		_flip_squeeze = 0.74
		_last_mirror = mirror
	_flip_squeeze = lerpf(_flip_squeeze, 1.0, 1.0 - exp(-22.0 * fdt))
	if not walking and graze_timer > 0.0 and state != "SLEEP" and _crumb_cd <= 0.0 and data.id not in ["cat", "dog", "owl", "falcon"]:
		if farm.w.player != null and global_position.distance_to(farm.w.player.global_position) < 260.0:
			_crumb_cd = randf_range(0.95, 1.65)
			var crumb_col := Color("#f4d06f") if data.id in ["hen", "silkie", "duck", "goose", "quail"] else Color("#7cb342")
			farm.w.spawn_hit_particles(global_position + Vector2(-10.0 if mirror else 10.0, -3.0), crumb_col, 2)

	if carrying and is_instance_valid(fetch_target) and not fetch_target.is_queued_for_deletion():
		fetch_target.global_position = global_position + Vector2(0, -4 if data.id == "dog" else 10)
	queue_redraw()

func _can_fetch_drop(drop: Node2D, owl: bool) -> bool:
	if not is_instance_valid(drop) or not drop.visible or drop.is_queued_for_deletion() or drop._age < 0.35 or drop._must_leave_first or drop._age < drop.pickup_delay:
		return false
	if not owl and not (drop.item_id.ends_with("hide") or drop.item_id.ends_with("meat") or drop.item_id in ["pork", "beef", "venison", "mutton", "poultry", "fur", "soft_pelt"]):
		return false
	var d_player := drop.global_position.distance_to(target)
	return d_player < 192.0+farm.bond_tier(data)*26.0 and d_player > 22.0

func assist() -> void:
	if data.id in ["cat", "badger"] or farm.w.on_expedition:
		return
	var owl: bool = data.id == "owl"
	var busy_combat := false
	var enemy = null
	var best_rank := INF
	for mob in farm.w.creatures_near(target, 340.0):
		if not mob.is_visible_in_tree() or mob.is_queued_for_deletion() or not mob.has_method("hostile_now") or mob.global_position.distance_to(target) > 340:
			continue
		var hostile: bool = mob.hostile_now() and (mob.creature_id != "crab" or mob.reveal)
		if owl and hostile and (TimeManager.is_night() or data.mode == "follow"):
			mob.highlight = 0.5
		if data.id == "goose" and hostile and TimeManager.is_night() and cooldown <= 0:
			farm.say("鹅群警报！有野兽靠近禽舍。")
			SfxManager.play("error")
			cooldown = 16
		if data.id == "dog":
			var hunt: bool = data.mode == "follow" and mob.creature_id in ["deer", "wild_rabbit"]
			if hostile or hunt:
				var rank := global_position.distance_to(mob.global_position) + (0.0 if hostile else 450.0)
				if rank < best_rank:
					enemy = mob
					best_rank = rank
	if enemy != null:
		busy_combat = true
		fetch_target = null
		carrying = false
		nap_timer = 0.0
		graze_timer = 0.0
		aim = enemy.global_position
		var d := global_position.distance_to(aim)
		if enemy.hostile_now():
			if d <= 62 and cooldown <= 0 and bite.begin(self, farm.w, "dog", enemy, int(ItemDB.animals.dog.power)):
				cooldown = 0.45
				walking = false
				aim = global_position
				return
			if d < 38:
				aim = enemy.global_position + (global_position - aim).normalized() * 42.0
		elif d < 85:
			enemy.hounded = 1.5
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
	if bite.busy():
		AttackArt.draw(self, bite)
		return
	var scale_by := Fauna.growth(int(data.age))*Fauna.size_of(data.id)
	var is_sleeping: bool = (state == "SLEEP" and not walking) or (nap_timer > 0.0 and not walking)
	var is_grazing: bool = (not is_sleeping) and (not walking) and graze_timer > 0.0
	var is_adult_mount: bool = data.id in ["horse", "ox", "falcon"] and int(data.get("age", 3)) >= 3
	if is_adult_mount:
		var summon_run: bool = (state == "SUMMON_RUN")
		var mount_alt: float = (18.0 + sin(_walk_cycle * PI) * 4.0) if (summon_run and data.id == "falcon") else 0.0
		var mount_phase: float = _walk_cycle * PI if walking else phase * 2.2
		MountPainter.draw_world_mount(
			self,
			String(data.id),
			mirror,
			mount_phase,
			walking,
			summon_run,
			is_grazing,
			is_sleeping,
			bool(data.get("saddle", false)),
			String(data.get("gear", "")),
			mount_alt,
			Color.WHITE
		)
	elif _swimming:
		draw_set_transform(Vector2.ZERO,0.0,Vector2(scale_by,scale_by * 0.37))
		for i in 2:
			var t := fposmod(phase * (1.1 if walking else 0.6) + i * 0.5, 1.0)
			draw_arc(Vector2.ZERO, 8 + t * 15, 0, TAU, 25, Color(0.68,0.95,1.0,(1.0-t)*0.82),1.6)
		draw_set_transform(Vector2(0, 4.0 + sin(phase * 4.0)), 0.0, Vector2(-scale_by if mirror else scale_by,scale_by))
		draw_texture(ArtDB.animals.get("duck_body",ArtDB.animals.duck0),Vector2(-24,-36))
		draw_set_transform(Vector2.ZERO)
	else:
		if data.id != "owl" or data.mode != "follow":
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.35))
			draw_circle(Vector2.ZERO, (11.5 if is_sleeping else 10.0) * scale_by, Color("#311e3544"))
		var base_y := -12.0 if (state == "SUMMON_RUN" and data.id == "falcon") else 0.0
		var sx := scale_by * _flip_squeeze
		var sy := scale_by
		draw_set_transform(Vector2(0.0, base_y), 0.0, Vector2(-sx if mirror else sx, sy))
		var anim_phase := phase * 2.2 if (is_sleeping or is_grazing) else _walk_cycle
		AnimalPainter.draw_animal(self, String(data.id), anim_phase, _move_blend, _run_blend, is_sleeping, is_grazing, Color.WHITE)
		draw_set_transform(Vector2.ZERO)
	var symbol := ""
	if data.state == "TAMING":
		symbol = "%d%%" % int(100 * data.progress / data.days)
	if data.injury > 0:
		symbol = "+"
	if state == "SUMMON_RUN":
		symbol = "!"
	var label_y := -46.0 if is_adult_mount else minf(-24.0,-33.0*scale_by)
	if _affection>0.0 and int(data.get("bond",0))>0:
		draw_texture(ArtDB.animals["bond/"+str(farm.bond_tier(data))], Vector2(-17,label_y-6))
	if _affection > 0:
		var pos := Vector2(12.0 + sin(_affection * 5.0) * 2.0, label_y - 12.0 + _affection * 5.0)
		var pink := Color(1.0,0.35,0.42,minf(1.0, _affection * 2.5))
		draw_circle(pos+Vector2(-2,0),2.6,pink)
		draw_circle(pos+Vector2(2,0),2.6,pink)
		draw_colored_polygon(PackedVector2Array([pos-Vector2(4,0),pos+Vector2(4,0),pos+Vector2(0,6)]),pink)
		draw_circle(pos + Vector2(-2,-1),0.8,Color.WHITE)
	if symbol != "":
		draw_string(ThemeDB.fallback_font, Vector2(-5, label_y), symbol, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#fff1b1"))
	elif is_sleeping:
		for i in range(2):
			var t_z := fmod(phase * 0.55 + float(i) * 0.5, 1.0)
			var zx := (5.0 if not mirror else -9.0) + sin(t_z * TAU) * 2.5 + float(i) * 2.5
			var zy := (-24.0 if is_adult_mount else -18.0) - t_z * 16.0
			var za := clampf(sin(t_z * PI) * 1.15, 0.0, 0.92)
			var z_glyph := "z" if i == 0 else "Z"
			var z_size := 9 if i == 0 else 11
			draw_string(ThemeDB.fallback_font, Vector2(zx, zy), z_glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, z_size, Color(1.0, 0.95, 0.7, za))
