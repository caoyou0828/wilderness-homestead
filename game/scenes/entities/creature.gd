extends CharacterBody2D
## 生态生物 AI 状态机（草原野兔：受惊逃跑；林间史莱姆：日间被动/夜间主动；矿区野猪：领地冲撞预警）

const TILE_SIZE := WorldGenerator.TILE_SIZE
const AnimalPainter := preload("res://scenes/entities/animal_motion_painter.gd")

var _manure_time := 36.0
var creature_id: String = "forest_slime"
var display_name: String = "林间史莱姆"
var max_hp: int = 55
var hp: int = 55
var attack_damage: int = 10
var move_speed: float = 2.6 * TILE_SIZE
var behavior: String = "slime" # "passive" | "slime" | "boar"

var home_pos: Vector2 = Vector2.ZERO
var state: String = "idle" # "idle" | "wander" | "chase" | "windup" | "flee" | "return"
var _state_timer: float = 1.0
var _wander_dir: Vector2 = Vector2.ZERO
var _provoked: bool = false
var _attack_cd: float = 0.0
var _hurt_flash: float = 0.0
var _knockback_vel: Vector2 = Vector2.ZERO
var _hop_phase: float = 0.0

var cfg := {}
var cub := false
var looted := false
var hounded := 0.0
var highlight := 0.0
var burrow := -1.0
var strike := Vector2.ZERO
var slow := 0.0
var mirror := false
var reveal := false
var _graze_timer := 0.0
var _nap_timer := 0.0
var _walk_cycle := 0.0
var _flee_timer := 0.0
var _flee_dir := Vector2.ZERO
var _spook_icon := 0.0
var _move_blend := 0.0
var _run_blend := 0.0
var _turn_cd := 0.0
var _facing_x := 1.0
var _last_mirror := false
var _flip_squeeze := 1.0
var _squash := 0.0
var _squash_vel := 0.0
var _windup_total := 0.55
var _rush_left := 0.0
var _prev_state := "idle"
var has_hive := false
var hive_tile := Vector2i(-1, -1)
var hive_pos := Vector2.ZERO
var _burrow_target := Vector2.ZERO
var _has_burrow_target := false
var _hidden_in_burrow := false
var _burrow_hide_timer := 0.0
var _trap_target_key := ""
var _trap_sniff_phase := 0.0

func _motion_kind() -> String:
	if creature_id in ["bat", "bee", "owl", "falcon"]:
		return "fly"
	if creature_id in ["spider", "beetle", "crab"]:
		return "skitter"
	return "ground"

func _impulse_squash(v: float) -> void:
	_squash_vel = clampf(_squash_vel + v, -5.0, 5.0)

func anger() -> void:
	_provoked = true
	_nap_timer = 0.0
	_graze_timer = 0.0
	if creature_id == "bee":
		var world = GameManager.world_node
		if world != null and world.has_method("anger_bee_hive"):
			world.anger_bee_hive(hive_tile if has_hive else Vector2i(-1, -1), global_position)
		else:
			for other in get_tree().get_nodes_in_group("creatures"):
				if other.creature_id == "bee" and global_position.distance_to(other.global_position) < 260.0:
					other._provoked = true
					other._nap_timer = 0.0
					other._graze_timer = 0.0
	elif creature_id == "bison":
		for other in get_tree().get_nodes_in_group("creatures"):
			if other.creature_id == "bison" and global_position.distance_to(other.global_position) < 192.0:
				other._provoked = true
				other._nap_timer = 0.0
				other._graze_timer = 0.0

func _pick_burrow_target(world) -> void:
	if creature_id != "wild_rabbit" or world == null or not world.has_method("find_nearest_prop_pos"):
		_has_burrow_target = false
		return
	var found: Dictionary = world.find_nearest_prop_pos(global_position, "rabbit_burrow", 460.0)
	if found.is_empty():
		_has_burrow_target = false
	else:
		_burrow_target = found["pos"]
		_has_burrow_target = true

func spook_from_trap(threat_pos: Vector2) -> void:
	var world = GameManager.world_node
	_trap_target_key = ""
	state = "flee"
	_flee_timer = randf_range(2.4, 3.6)
	var away := (global_position - threat_pos).normalized()
	_flee_dir = away if away.length_squared() > 0.01 else Vector2.RIGHT.rotated(randf() * TAU)
	_spook_icon = 0.65
	_impulse_squash(1.8)
	_pick_burrow_target(world)

func active_now() -> bool:
	if cfg.is_empty():
		return true
	if creature_id=="bee" and TimeManager.get_season()=="winter":
		return false
	var night := TimeManager.get_phase()!="day"
	return cfg.period=="all" or (cfg.period=="night")==night

func wild_step(dt: float) -> void:
	var world = GameManager.world_node
	var farm = world.ranch
	var p: Vector2 = world.player.global_position
	var dist := global_position.distance_to(p)
	var origin := global_position.distance_to(home_pos)
	if _hidden_in_burrow:
		visible = false
		_burrow_hide_timer -= dt
		if _burrow_hide_timer <= 0.0:
			var has_bait_outside := false
			for y_any in farm.yards.values():
				var ydict: Dictionary = y_any
				if String(ydict.get("id", "")) == "trap" and bool(ydict.get("bait", false)) and not bool(ydict.get("caught", false)):
					has_bait_outside = true
					break
			var clear_dist: float = float(farm.TRAP_SAFE_PLAYER_DIST) if has_bait_outside else 140.0
			if dist >= clear_dist:
				_hidden_in_burrow = false
				visible = true
				modulate.a = 0.2
				state = "idle"
				_state_timer = randf_range(0.8, 1.8)
				_impulse_squash(1.4)
				world.spawn_hit_particles(global_position, Color("#9c7853"), 5)
		return
	var want_active := active_now()
	if not want_active:
		if not visible:
			return
		# 视野外直接隐藏；视野内若未交战则自然离去渐隐，避免在玩家面前凭空蒸发
		if dist >= 500.0:
			visible = false
			modulate.a = 1.0
			state = "idle"
			return
		if not _provoked and state not in ["chase", "windup", "rush"]:
			state = "retire"
			_hop_phase += dt * 7.5
			var away_dir: Vector2 = (global_position - p).normalized() if dist > 4.0 else Vector2.RIGHT
			var r_step := away_dir * (move_speed * 0.72 * dt)
			if absf(r_step.x) > 0.05:
				mirror = r_step.x < 0
			if not world.mountain.active and creature_id in ["bat", "bee"]:
				global_position += r_step
			else:
				_move_with_grid(r_step)
			modulate.a = maxf(0.0, modulate.a - dt * 0.48)
			queue_redraw()
			if modulate.a <= 0.02 or global_position.distance_to(p) >= 500.0:
				visible = false
				modulate.a = 1.0
				state = "idle"
			return
	else:
		if not visible:
			visible = true
			modulate.a = 0.05 if dist < 460.0 else 1.0
			if state == "retire":
				state = "wander"
		elif modulate.a < 1.0:
			modulate.a = minf(1.0, modulate.a + dt * 1.4)
		if state == "retire":
			state = "wander"
	if dist>750 and origin<64:
		return
	var fdt := minf(dt, 0.05)
	_hop_phase += dt*7
	hounded = maxf(0,hounded-dt)
	highlight = maxf(0,highlight-dt)
	slow = maxf(0,slow-dt)
	_state_timer -= dt
	_flee_timer = maxf(0.0, _flee_timer - dt)
	_spook_icon = maxf(0.0, _spook_icon - dt)
	_turn_cd = maxf(0.0, _turn_cd - dt)
	_graze_timer = maxf(0.0, _graze_timer - dt)
	_nap_timer = maxf(0.0, _nap_timer - dt)
	_attack_cd = maxf(0,_attack_cd-dt)
	_hurt_flash = maxf(0,_hurt_flash-dt)
	_squash_vel += (-_squash * 230.0 - _squash_vel * 18.0) * fdt
	_squash = clampf(_squash + _squash_vel * fdt, -0.20, 0.20)
	_flip_squeeze = lerpf(_flip_squeeze, 1.0, 1.0 - exp(-22.0 * fdt))
	queue_redraw()
	var is_sleeping := _nap_timer > 0.0 and not _provoked
	if creature_id=="wild_rabbit" and dist<288 and not is_sleeping:
		_manure_time -= dt*TimeManager.speed_multiplier
		if _manure_time<=0:
			world.spawn_dropped_item(global_position,"manure",1)
			_manure_time = 120
	if creature_id=="beetle":
		if not is_sleeping and dist<115 and world.player._torch_light.enabled:
			if burrow<0:
				burrow = 3
		if burrow>=0:
			burrow -= dt
			modulate.a = clampf(burrow / 1.2, 0.15, 1.0)
			if burrow<=0:
				world.spawn_hit_particles(global_position, Color("#8d6e63"), 6)
				EventBus.floating_text_requested.emit(global_position + Vector2(0, -14), "钻入地下", Color("#cfd8dc"))
				queue_free()
				return
	var prey := ""
	var timid: bool = behavior in ["timid","helper","mount"]
	if creature_id=="crab":
		reveal = (dist<64 and not is_sleeping) or _provoked or (farm.follower("badger") and dist<320)
		if not reveal:
			return
	if not timid and not farm.flying and not is_sleeping:
		for uid in farm.views:
			var helper = farm.views[uid]
			if helper.data.id not in ["dog","badger"] or helper.data.injury>0:
				continue
			var proximity := global_position.distance_to(helper.global_position)
			if proximity<minf(145,dist+18):
				dist = proximity
				prey = uid
				p = helper.global_position
	var aim := global_position.direction_to(p)
	var step := Vector2.ZERO
	var tile: Vector2i = world.world_to_tile(global_position)
	var safe: bool = world.get_biome_at(tile.x,tile.y)=="home_meadow"
	var sneak_mul := 0.42 if (Input.is_key_pressed(KEY_C) and farm.riding == "") else 1.0
	var alert_dist: float = float(cfg.alert) * 32.0 * sneak_mul
	if state=="stunned" and _state_timer>0:
		_move_blend = lerpf(_move_blend, 0.0, 1.0 - exp(-10.0 * fdt))
		return
	if creature_id=="spider" and not is_sleeping and dist<49 and not farm.flying:
		farm.web = 0.8
	var leash_px: float = maxf(float(cfg.leash), 8.0) * 32.0
	# 睡觉中的动物不会因玩家靠近警戒范围被惊醒，只有受到攻击(_provoked)才会醒来
	if is_sleeping:
		state = "idle"
		step = Vector2.ZERO
	elif state == "approach_trap" and _trap_target_key != "":
		var tyard: Dictionary = farm.yards.get(_trap_target_key, {})
		if tyard.is_empty() or not bool(tyard.get("bait", false)) or farm.trap_has_bunny(_trap_target_key):
			_trap_target_key = ""
			state = "idle"
			_state_timer = 1.0
		else:
			var trap_pos: Vector2 = farm.pos(_trap_target_key)
			if dist < alert_dist or trap_pos.distance_to(p) < farm.TRAP_SAFE_PLAYER_DIST:
				spook_from_trap(p)
			else:
				var to_trap := trap_pos - global_position
				var td := to_trap.length()
				if td <= 26.0:
					tyard["bait"] = false
					tyard["bait_item"] = ""
					tyard["caught"] = true
					farm.store_good(_trap_target_key, "live_bunny", 1)
					var tt: Vector2i = farm.tile(_trap_target_key)
					world.views.refresh_at(tt.x, tt.y, "structure")
					world.spawn_hit_particles(trap_pos, Color("#d7ccc8"), 8)
					if dist < 520.0:
						EventBus.floating_text_requested.emit(trap_pos + Vector2(0, -18), "咔嗒！捕获野兔", Color("#ffe082"))
					EventBus.toast_requested.emit("捕兔笼成功抓获了一只野兔！过去按 E 即可收取。", Color("#a5d6a7"))
					queue_free()
					return
				_trap_sniff_phase += dt * 2.4
				var sniff_wave := sin(_trap_sniff_phase)
				var slow_speed := 0.0 if sniff_wave < -0.55 else lerpf(0.20, 0.34, clampf((sniff_wave + 0.55) / 1.55, 0.0, 1.0))
				step = to_trap.normalized() * slow_speed
	elif (origin > leash_px * (1.18 if state == "flee" else 1.0) and not (state == "flee" and _has_burrow_target)) or (safe and not timid) or (state == "return" and origin > 36.0):
		state = "return"
		_provoked = false
		_flee_timer = 0.0
		_trap_target_key = ""
		if safe and origin <= 36.0:
			# 防止生成在安全区边缘时 home_pos 也在安全区内导致原地锁死
			var center_w: Vector2 = world.tile_to_world_center(world.generator.home)
			var out_dir: Vector2 = (global_position - center_w).normalized()
			if out_dir.length_squared() < 0.01:
				out_dir = Vector2.RIGHT
			step = out_dir
			home_pos = global_position + out_dir * 64.0
		else:
			step = global_position.direction_to(home_pos)
	elif state == "return" and origin <= 36.0:
		state = "idle"
		_state_timer = randf_range(1.4, 2.5)
		step = Vector2.ZERO
	elif timid:
		var triggered: bool = dist < alert_dist or _provoked or burrow >= 0.0
		var flee_safe_dist: float = maxf(float(cfg.alert) * 32.0 * 1.9, 175.0)
		if triggered and state != "flee":
			state = "flee"
			_trap_target_key = ""
			_flee_timer = randf_range(2.6, 3.8) if _provoked else randf_range(2.0, 3.1)
			_flee_dir = (-aim).rotated(randf_range(-0.32, 0.32)).normalized()
			if _flee_dir.length_squared() < 0.01:
				_flee_dir = Vector2.RIGHT.rotated(randf() * TAU)
			_spook_icon = 0.65
			_impulse_squash(1.9)
			_provoked = false
			_pick_burrow_target(world)
		elif _provoked and state == "flee":
			_trap_target_key = ""
			_flee_timer = maxf(_flee_timer, 2.8)
			_flee_dir = (-aim).rotated(randf_range(-0.25, 0.25)).normalized()
			_spook_icon = 0.55
			_provoked = false
			_pick_burrow_target(world)
		if state == "flee":
			if creature_id == "wild_rabbit" and _has_burrow_target:
				var to_b := _burrow_target - global_position
				if to_b.length() <= 18.0:
					_hidden_in_burrow = true
					_burrow_hide_timer = randf_range(12.0, 20.0)
					_flee_timer = 0.0
					_has_burrow_target = false
					_trap_target_key = ""
					state = "idle"
					visible = false
					world.spawn_hit_particles(_burrow_target, Color("#9c7853"), 7)
					if dist < 300.0:
						EventBus.floating_text_requested.emit(_burrow_target + Vector2(0, -14), "钻进兔洞", Color("#d7ccc8"))
					return
				var bdir := to_b.normalized()
				_flee_dir = _flee_dir.lerp(bdir, 1.0 - exp(-5.0 * fdt)).normalized()
				var bburst := 1.24 if _flee_timer > 1.2 else 1.05
				step = _flee_dir * bburst
			elif dist < flee_safe_dist or _flee_timer > 0.0 or burrow >= 0.0:
				# 一旦受惊便持续逃离到安全距离外，不再随玩家停下而立刻定住
				var away := (-aim).normalized() if aim.length_squared() > 0.01 else _flee_dir
				_flee_dir = _flee_dir.lerp(away, 1.0 - exp(-2.4 * fdt)).normalized()
				var burst := 1.18 if _flee_timer > 1.2 else 0.96
				step = _flee_dir * burst
			else:
				# 已逃至安全距离且冷却结束，缓步停下并短暂停顿观望
				state = "idle"
				_state_timer = randf_range(1.4, 2.4)
				_graze_timer = 0.0
				step = Vector2.ZERO
		else:
			if _state_timer<=0 or state not in ["wander","idle"]:
				if randf()<0.48:
					state = "wander"
					_state_timer = randf_range(1.1,2.5)
					_wander_dir = Vector2.RIGHT.rotated(randf()*TAU)
					_graze_timer = 0.0
					_nap_timer = 0.0
				else:
					state = "idle"
					var night_nap: bool = TimeManager.is_night() and String(cfg.get("period", "")) != "night"
					if (night_nap or (creature_id in ["cat","dog","wolf","fox","wild_rabbit","oak_boar"] and dist>140.0)) and randf()<(0.65 if night_nap else 0.22):
						_nap_timer = randf_range(6.0,11.0) if night_nap else randf_range(3.5,6.0)
						_state_timer = _nap_timer
						_graze_timer = 0.0
					elif creature_id not in ["spider","crab","beetle"] and dist>110.0 and randf()<0.68:
						_graze_timer = randf_range(2.0,3.8)
						_state_timer = _graze_timer
						_nap_timer = 0.0
					else:
						_state_timer = randf_range(0.9,2.0)
						_graze_timer = 0.0
						_nap_timer = 0.0
			if state=="wander":
				step = _wander_dir*0.34
	elif not timid and not farm.flying and (behavior=="hostile" and dist<=cfg.alert*32 or _provoked or cub and dist<68):
		if state=="windup" and _state_timer<=0:
			state = "rush"
			_state_timer = 0.36
			_rush_left = 0.36
			_impulse_squash(2.1)
		if state=="rush" and _state_timer>0:
			_rush_left = _state_timer
			step = strike*3.8
		elif state=="windup":
			_rush_left = 0.0
			if creature_id=="bat":
				step = -strike * 0.28
		else:
			_rush_left = 0.0
			state = "chase"
			step = aim
			if creature_id=="wolf" and dist>68:
				step = aim.rotated(0.45 if get_instance_id()%2 else -0.45)
			elif creature_id=="bat" and dist>48:
				step = aim.rotated(sin(_hop_phase * 0.65) * 0.24)
			if _attack_cd<=0 and dist<115 and creature_id in ["wild_goat","oak_boar","bison","bat"]:
				state = "windup"
				_windup_total = 0.8 if creature_id=="bison" else 0.55
				_state_timer = _windup_total
				strike = aim
				_impulse_squash(-1.4)
				step = -strike * 0.28 if creature_id=="bat" else Vector2.ZERO
			if creature_id=="spider" and dist>60 and dist<150 and _attack_cd<=0:
				farm.web = 1.5
				_attack_cd = 2.1
		if dist<=30 and _attack_cd<=0 and state!="windup":
			if prey!="":
				farm.injure(farm.herd[prey],attack_damage)
			elif farm.riding!="":
				farm.injure(farm.herd[farm.riding],attack_damage)
			else:
				var kb_mult := 1.8 if creature_id=="wild_goat" else 1.0
				if world.player.take_damage(attack_damage,aim*kb_mult):
					if creature_id in ["bee","spider"]:
						farm.poison = 3.0
					if creature_id=="bat":
						hp = mini(max_hp,hp+6)
			_attack_cd = cfg.interval
		if state=="rush" and _state_timer<dt:
			_attack_cd = cfg.interval
	else:
		_rush_left = 0.0
		if creature_id in ["bat", "bee"]:
			# 飞行生物（幽影蝠、巨型林蜂）保持持续盘旋巡飞，不再长时间悬停发呆
			state = "wander"
			var patrol_r: float = 3.2 * TILE_SIZE if (creature_id == "bee" and has_hive) else 4.5 * TILE_SIZE
			if _state_timer <= 0.0 or _wander_dir.length_squared() < 0.01:
				_state_timer = randf_range(0.9, 1.9)
				if origin > patrol_r:
					_wander_dir = global_position.direction_to(home_pos).rotated(randf_range(-0.6, 0.6))
				else:
					var base_dir := _wander_dir if _wander_dir.length_squared() > 0.01 else Vector2.RIGHT.rotated(randf() * TAU)
					_wander_dir = base_dir.rotated(randf_range(-1.35, 1.35)).normalized()
			var weave := _wander_dir.rotated(sin(_hop_phase * 0.55) * 0.35)
			step = weave * (0.72 if creature_id == "bat" else 0.55)
		else:
			if _state_timer<=0 or state not in ["wander","idle"]:
				if randf()<0.48:
					state = "wander"
					_state_timer = randf_range(1.1,2.5)
					_wander_dir = Vector2.RIGHT.rotated(randf()*TAU)
					_graze_timer = 0.0
					_nap_timer = 0.0
				else:
					state = "idle"
					var night_nap: bool = TimeManager.is_night() and String(cfg.get("period", "")) != "night"
					if (night_nap or (creature_id in ["cat","dog","wolf","fox","wild_rabbit","oak_boar"] and dist>140.0)) and randf()<(0.65 if night_nap else 0.22):
						_nap_timer = randf_range(6.0,11.0) if night_nap else randf_range(3.5,6.0)
						_state_timer = _nap_timer
						_graze_timer = 0.0
					elif creature_id not in ["spider","crab","beetle"] and dist>110.0 and randf()<0.68:
						_graze_timer = randf_range(2.0,3.8)
						_state_timer = _graze_timer
						_nap_timer = 0.0
					else:
						_state_timer = randf_range(0.9,2.0)
						_graze_timer = 0.0
						_nap_timer = 0.0
			if state=="wander":
				step = _wander_dir*0.34
	# 只有主动离开 idle 或被激怒才会打断睡眠；仅靠近不会惊醒
	if state != "idle" or _provoked:
		_graze_timer = 0.0
		_nap_timer = 0.0
	elif dist < 105.0 and not is_sleeping:
		_graze_timer = 0.0
	var moving_now := step.length_squared() > 0.001 or creature_id in ["bat", "bee"]
	var running_now := state in ["flee", "chase", "rush"]
	_move_blend = lerpf(_move_blend, 1.0 if moving_now else 0.0, 1.0 - exp(-(14.0 if moving_now else 9.0) * fdt))
	_run_blend = lerpf(_run_blend, 1.0 if (running_now and moving_now) else 0.0, 1.0 - exp(-(10.0 if running_now else 7.0) * fdt))
	if moving_now:
		_walk_cycle += dt * lerpf(6.8, 13.8, _run_blend)
	elif not is_sleeping:
		_walk_cycle += dt * 2.0
	if absf(step.x) > 0.16 and _turn_cd <= 0.0:
		var new_mirror := step.x < 0.0
		if new_mirror != _last_mirror:
			_flip_squeeze = 0.72
			_last_mirror = new_mirror
			_turn_cd = 0.14
		mirror = new_mirror
	_facing_x = lerpf(_facing_x, -1.0 if mirror else 1.0, 1.0 - exp(-14.0 * fdt))
	_prev_state = state
	step *= move_speed*dt*(0.36 if hounded>0 or slow>0 else 1.0)
	if _knockback_vel.length()>5:
		step = _knockback_vel*dt
		_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO,370*dt)
	if not world.mountain.active and (creature_id in ["bat","bee"] or (state=="flee" and creature_id in ["pheasant","deer"])):
		if not world.generator.in_fog(global_position + step):
			global_position += step
		global_position = global_position.clamp(Vector2.ONE*18,Vector2.ONE * world.generator.size * WorldGenerator.TILE_SIZE-Vector2.ONE*18)
	elif step.length()>0 and not _move_with_grid(step):
		if state=="rush" and creature_id=="oak_boar":
			state = "stunned"
			_state_timer = 1.5
			_impulse_squash(-2.6)
		elif state=="return" and dist>380:
			global_position = home_pos
		elif state=="flee":
			_flee_dir = _flee_dir.rotated(1.15 if get_instance_id() % 2 == 0 else -1.15)
		else:
			_wander_dir = _wander_dir.rotated(1.6)

func wild_draw() -> void:
	if _hidden_in_burrow:
		return
	if creature_id=="crab" and not reveal:
		draw_texture(ArtDB.get_prop_texture("rock"),Vector2(-16,-30))
		return
	if creature_id=="spider":
		for i in 6:
			draw_line(Vector2.ZERO,Vector2.RIGHT.rotated(i*TAU/6)*43,Color("#fff6e976"))
		for r in [13,25,37]:
			draw_arc(Vector2.ZERO,r,0,TAU,6,Color("#fff6e966"))
	if highlight>0 or creature_id=="beetle":
		draw_circle(Vector2(0,-12),20,Color("#ffbb654d") if highlight>0 else Color("#41fbd75c"))
	var is_napping: bool = state == "idle" and _nap_timer > 0.0
	var is_grazing: bool = state == "idle" and not is_napping and _graze_timer > 0.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.32))
	var shadow_r := 7.0 if creature_id == "bee" else (13.5 if is_napping else 12.0)
	draw_circle(Vector2.ZERO, shadow_r, Color("#24192954"))
	var base_y := -11.0 if creature_id == "bee" else (-9.0 if creature_id == "bat" else 0.0)
	var sx := (1.0 - _squash * 0.48) * _flip_squeeze
	var sy := 1.0 + _squash * 0.56
	var windup_u := (1.0 - clampf(_state_timer / maxf(_windup_total, 0.01), 0.0, 1.0)) if state == "windup" else 0.0
	var rush_u := clampf(_rush_left * 3.0, 0.0, 1.0) if state == "rush" else 0.0
	draw_set_transform(Vector2(0.0, base_y), 0.0, Vector2(-sx if mirror else sx, sy))
	var tint := Color("#ff9585") if _hurt_flash > 0.0 else Color.WHITE
	AnimalPainter.draw_animal(self, creature_id, _walk_cycle, _move_blend, _run_blend, is_napping, is_grazing, tint, windup_u, rush_u)
	if cub:
		draw_set_transform(Vector2(14.0 if not mirror else -14.0, 5.0), 0.0, Vector2((-0.55 if mirror else 0.55) * sx, 0.55 * sy))
		AnimalPainter.draw_animal(self, creature_id, _walk_cycle + 0.9, _move_blend, _run_blend, is_napping, is_grazing, tint, 0.0, 0.0)
	draw_set_transform(Vector2.ZERO)
	if is_napping:
		for i in range(2):
			var t_z := fmod(_hop_phase * 0.08 + float(i) * 0.5, 1.0)
			var zx := (5.0 if not mirror else -9.0) + sin(t_z * TAU) * 2.5 + float(i) * 2.5
			var zy := -18.0 - t_z * 16.0
			var za := clampf(sin(t_z * PI) * 1.15, 0.0, 0.9)
			draw_string(ThemeDB.fallback_font, Vector2(zx, zy), "z" if i == 0 else "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, 9 if i == 0 else 11, Color(1.0, 0.95, 0.7, za))
	if _spook_icon > 0.0:
		draw_string(ThemeDB.fallback_font, Vector2(-3, -32 - _spook_icon * 8.0), "!", HORIZONTAL_ALIGNMENT_CENTER, 10, 14, Color(1.0, 0.92, 0.35, clampf(_spook_icon * 2.2, 0.0, 1.0)))
	if state=="windup":
		draw_line(Vector2.ZERO,strike*100,Color("#ff6738b9"),2)
	if state=="stunned":
		draw_string(ThemeDB.fallback_font,Vector2(-9,-25),"★★",HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color.YELLOW)

func setup(p_id: String, spawn_pos: Vector2) -> void:
	creature_id = p_id
	global_position = spawn_pos
	home_pos = spawn_pos
	add_to_group("creatures")

	if ItemDB.animals.has(p_id):
		cfg = ItemDB.animals[p_id]
		display_name = cfg.name
		max_hp = cfg.hp
		hp = max_hp
		attack_damage = cfg.power
		move_speed = cfg.speed*TILE_SIZE
		behavior = cfg.category
		cub = p_id=="oak_boar" and randf()<0.5
		_wander_dir = Vector2.RIGHT.rotated(randf() * TAU)
		_state_timer = randf_range(0.4, 1.6)
		if p_id in ["bat", "bee"]:
			state = "wander"
		visible = active_now()
		return
	match creature_id:
		"wild_rabbit":
			display_name = "草原野兔"
			max_hp = 25
			hp = 25
			attack_damage = 0
			move_speed = 4.2 * TILE_SIZE
			behavior = "passive"
		"forest_slime":
			display_name = "林间史莱姆"
			max_hp = 55
			hp = 55
			attack_damage = 10
			move_speed = 2.6 * TILE_SIZE
			behavior = "slime"
		"rock_boar":
			display_name = "矿区野猪"
			max_hp = 115
			hp = 115
			attack_damage = 18
			move_speed = 3.3 * TILE_SIZE
			behavior = "boar"

	_state_timer = randf_range(0.5, 2.0)

func _physics_process(delta: float) -> void:
	if not GameManager.in_game or TimeManager.paused or GameManager.ui_modal_open:
		return

	if not cfg.is_empty():
		wild_step(delta)
		return
	if GameManager.world_node!=null and GameManager.world_node.ranch.flying:
		return
	_hurt_flash = maxf(0.0, _hurt_flash - delta)
	_attack_cd = maxf(0.0, _attack_cd - delta)

	if _knockback_vel.length_squared() > 4.0:
		_move_with_grid(_knockback_vel * delta)
		_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 520.0 * delta)
		queue_redraw()
		return

	var player: Node2D = GameManager.player_node
	var dist_player: float = global_position.distance_to(player.global_position) if player != null else 99999.0
	var dist_home := global_position.distance_to(home_pos)
	if behavior in ["passive","boar"] and dist_player < TILE_SIZE*9 and GameManager.world_node != null and not GameManager.world_node.in_interior:
		_manure_time -= delta * TimeManager.speed_multiplier
		if _manure_time <= 0:
			_manure_time = randf_range(90.0,140.0)
			GameManager.world_node.spawn_dropped_item(global_position,"manure",1)

	# 禁止怪物追入中心家园安全区，或超出 11 格自动脱战返回
	var in_safe_home := false
	if GameManager.world_node != null and player != null:
		var pt: Vector2i = GameManager.world_node.world_to_tile(global_position)
		if GameManager.world_node.get_biome_at(pt.x, pt.y) == "home_meadow":
			in_safe_home = true

	if behavior == "passive":
		if dist_player < 3.6 * TILE_SIZE:
			if state != "flee":
				_flee_dir = (global_position - player.global_position).normalized()
				_spook_icon = 0.65
			state = "flee"
			_state_timer = maxf(_state_timer, 2.2)
	elif state in ["chase", "windup"]:
		if dist_home > 11.0 * TILE_SIZE or in_safe_home or dist_player > 9.0 * TILE_SIZE:
			state = "return"
			_provoked = false
	elif state != "return":
		var should_aggro := false
		if behavior == "boar" and dist_player <= 4.5 * TILE_SIZE:
			should_aggro = true
		elif behavior == "slime":
			if _provoked and dist_player <= 7.0 * TILE_SIZE:
				should_aggro = true
			elif TimeManager.is_night() and dist_player <= 4.5 * TILE_SIZE:
				should_aggro = true
		if should_aggro and not in_safe_home:
			state = "chase"

	match state:
		"idle":
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = "wander"
				_wander_dir = Vector2.RIGHT.rotated(randf() * TAU)
				_state_timer = randf_range(0.9, 2.0)
		"wander":
			_state_timer -= delta
			_hop_phase += delta * 9.0
			if not _move_with_grid(_wander_dir * (move_speed * 0.55) * delta) or global_position.distance_to(home_pos) > 5.0 * TILE_SIZE:
				_wander_dir = (home_pos - global_position).normalized()
			if _state_timer <= 0.0:
				state = "idle"
				_state_timer = randf_range(1.0, 2.4)
		"flee":
			_state_timer -= delta
			_hop_phase += delta * 15.0
			if player != null:
				var away := (global_position - player.global_position).normalized()
				if away.length_squared() > 0.01:
					_flee_dir = _flee_dir.lerp(away, 1.0 - exp(-2.5 * delta)).normalized()
				if _flee_dir.length_squared() < 0.01:
					_flee_dir = away
				_move_with_grid(_flee_dir * (move_speed * 1.18) * delta)
			var far_enough := player == null or dist_player >= 6.8 * TILE_SIZE
			if _state_timer <= 0.0 and far_enough:
				state = "idle"
				_state_timer = randf_range(1.4, 2.2)
		"chase":
			if player != null:
				_hop_phase += delta * 12.0
				var to_p: Vector2 = (player.global_position - global_position).normalized()
				if dist_player > 26.0:
					_move_with_grid(to_p * move_speed * delta)
				elif _attack_cd <= 0.0:
					state = "windup"
					_state_timer = 0.38
					_wander_dir = to_p
		"windup":
			_state_timer -= delta
			if _state_timer <= 0.0:
				if player != null:
					var lunge_speed := 1.8 if behavior == "boar" else 1.2
					_move_with_grid(_wander_dir * move_speed * lunge_speed * 0.12)
					if global_position.distance_to(player.global_position) <= 38.0:
						player.take_damage(float(attack_damage), _wander_dir)
				_attack_cd = 1.15
				state = "chase"
		"return":
			_hop_phase += delta * 9.0
			var to_h := home_pos - global_position
			if to_h.length() < 16.0:
				state = "idle"
				_state_timer = 1.5
				hp = max_hp
			else:
				_move_with_grid(to_h.normalized() * move_speed * delta)

	queue_redraw()

func _move_with_grid(step: Vector2) -> bool:
	var world = GameManager.world_node
	if world == null:
		global_position += step
		return true
	if world.mountain.active:
		# 逃跑和击退也要逐步试探坡沿，不能一次跨过发卡弯。
		var parts:=maxi(1,ceili(step.length()/5.0))
		var stride:=step/parts
		var start:=global_position
		for i in parts:
			for d in [Vector2(stride.x,0),Vector2(0,stride.y)]:
				var next: Vector2=global_position+d
				if world.mountain.on_slope(next,17.0) and world.is_circle_walkable(next,7.5):
					global_position=next
		return start!=global_position
	var moved := false
	var try_x := global_position + Vector2(step.x, 0.0)
	if world.is_circle_walkable(try_x, 7.5):
		global_position.x = try_x.x
		moved = true
	var try_y := global_position + Vector2(0.0, step.y)
	if world.is_circle_walkable(try_y, 7.5):
		global_position.y = try_y.y
		moved = true
	return moved

func take_damage(amount: int, hit_dir: Vector2, tool := "") -> void:
	if hp<=0 or is_queued_for_deletion() or _hidden_in_burrow:
		return
	if creature_id=="crab":
		amount = amount*2 if tool=="pickaxe" else (ceili(amount*0.5) if (hit_dir.x>0)==mirror else amount)
	if creature_id=="bat" and (GameManager.player_node._torch_light.enabled or GameManager.active_buffs.has("garlic")):
		amount *= 2
	if creature_id=="beetle":
		burrow = 3.0
	if creature_id=="pheasant" and hp==max_hp:
		GameManager.world_node.spawn_dropped_item(global_position,"feather",1)
	if not cfg.is_empty():
		anger()
	hp -= amount
	_hurt_flash = 0.18
	_nap_timer = 0.0
	_graze_timer = 0.0
	_impulse_squash(-1.8)
	_knockback_vel = hit_dir.normalized() * 165.0
	SfxManager.play("hit")
	EventBus.floating_text_requested.emit(global_position + Vector2(0, -18), "-%d" % amount, Color("#ffab91"))

	if behavior == "passive":
		state = "flee"
		_state_timer = 3.0
		_flee_dir = hit_dir.normalized()
	elif behavior in ["timid", "helper", "mount"]:
		_trap_target_key = ""
		_flee_timer = randf_range(3.0, 4.2)
		_flee_dir = hit_dir.normalized() if hit_dir.length_squared() > 0.01 else Vector2.RIGHT
		_spook_icon = 0.8
		state = "flee"
		_provoked = false
		_pick_burrow_target(GameManager.world_node)
	else:
		_provoked = true
		if state != "windup":
			state = "chase"

	if hp <= 0:
		_die()

func _die() -> void:
	var world = GameManager.world_node
	if not cfg.is_empty():
		for entry in cfg.drops:
			var parts: PackedStringArray = entry.split(":")
			if parts.size()<3 or randf()<float(parts[2]):
				world.spawn_dropped_item(global_position,parts[0],int(parts[1]))
		queue_free()
		return
	if world != null:
		match creature_id:
			"wild_rabbit":
				world.spawn_dropped_item(global_position, "raw_meat", 1)
				if randf() < 0.5:
					world.spawn_dropped_item(global_position, "fiber", 1)
			"forest_slime":
				world.spawn_dropped_item(global_position,"bone_meal",1)
				world.spawn_dropped_item(global_position, "slime_gel", randi_range(1, 2))
				if randf() < 0.5:
					world.spawn_dropped_item(global_position, "raw_meat", 1)
			"rock_boar":
				world.spawn_dropped_item(global_position,"bone_meal",2)
				world.spawn_dropped_item(global_position, "raw_meat", 2)
				world.spawn_dropped_item(global_position, "stone", randi_range(1, 2))
				if randf() < 0.65:
					world.spawn_dropped_item(global_position, "copper_ore", randi_range(1, 2))
	queue_free()

func _draw() -> void:
	var tex: Texture2D
	if not cfg.is_empty():
		wild_draw()
	else:
		tex = ArtDB.get_entity_texture(creature_id)
	if tex != null:
		var moving := state in ["wander", "chase", "flee", "return"]
		var hop := absf(sin(_hop_phase)) * 3.5 if moving else 0.0
		var stretch := (sin(_hop_phase * 2.0) * 0.09) if moving else (sin(_hop_phase * 0.35) * 0.03)
		var col := Color(1.0, 0.35, 0.35, 1.0) if _hurt_flash > 0.0 else Color.WHITE
		if state == "windup":
			col = Color(1.0, 0.72, 0.45, 1.0)
			stretch = -0.14
		var sz := tex.get_size()
		draw_set_transform(Vector2(0.0, -hop), 0.0, Vector2(1.0 - stretch * 0.7, 1.0 + stretch))
		draw_texture(tex, Vector2(-sz.x * 0.5, -sz.y + 4.0), col)
		draw_set_transform(Vector2.ZERO)

	if hp < max_hp:
		var ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
		draw_rect(Rect2(-12, -26, 24, 3), Color(0, 0, 0, 0.65))
		draw_rect(Rect2(-12, -26, 24 * ratio, 3), Color("#ef5350"))

	if state == "windup":
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(-4, -30), "!", HORIZONTAL_ALIGNMENT_CENTER, 12, 14, Color("#ff5252"))
