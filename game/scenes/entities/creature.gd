extends CharacterBody2D
## 生态生物 AI 状态机（草原野兔：受惊逃跑；林间史莱姆：日间被动/夜间主动；矿区野猪：领地冲撞预警）

const TILE_SIZE := WorldGenerator.TILE_SIZE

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

func anger() -> void:
	_provoked = true
	if creature_id in ["bee","bison"]:
		for other in get_tree().get_nodes_in_group("creatures"):
			if other.creature_id==creature_id and global_position.distance_to(other.global_position)<192:
				other._provoked = true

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
			if creature_id in ["bat", "bee"]:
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
	_hop_phase += dt*7
	hounded = maxf(0,hounded-dt)
	highlight = maxf(0,highlight-dt)
	slow = maxf(0,slow-dt)
	_state_timer -= dt
	_graze_timer = maxf(0.0, _graze_timer - dt)
	_nap_timer = maxf(0.0, _nap_timer - dt)
	_attack_cd = maxf(0,_attack_cd-dt)
	_hurt_flash = maxf(0,_hurt_flash-dt)
	queue_redraw()
	if creature_id=="wild_rabbit" and dist<288:
		_manure_time -= dt*TimeManager.speed_multiplier
		if _manure_time<=0:
			world.spawn_dropped_item(global_position,"manure",1)
			_manure_time = 120
	if creature_id=="beetle":
		if dist<115 and world.player._torch_light.enabled:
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
		reveal = dist<64 or _provoked or (farm.follower("badger") and dist<320)
		if not reveal:
			return
	if not timid and not farm.flying:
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
	if state=="stunned" and _state_timer>0:
		return
	if creature_id=="spider" and dist<49 and not farm.flying:
		farm.web = 0.8
	if origin>cfg.leash*32 or safe or (state=="return" and origin>28):
		state = "return"
		_provoked = false
		if safe and origin <= 28.0:
			# 防止生成在安全区边缘时 home_pos 也在安全区内导致原地锁死
			var center_w: Vector2 = world.tile_to_world_center(WorldGenerator.get_center_tile())
			var out_dir: Vector2 = (global_position - center_w).normalized()
			if out_dir.length_squared() < 0.01:
				out_dir = Vector2.RIGHT
			step = out_dir
			home_pos = global_position + out_dir * 64.0
		else:
			step = global_position.direction_to(home_pos)
	elif timid and (dist<cfg.alert*32*(0.42 if (Input.is_key_pressed(KEY_C) and farm.riding=="") else 1.0) or _provoked or burrow>=0):
		state = "flee"
		step = -aim
		_provoked = false
	elif not timid and not farm.flying and (behavior=="hostile" and dist<=cfg.alert*32 or _provoked or cub and dist<68):
		if state=="windup" and _state_timer<=0:
			state = "rush"
			_state_timer = 0.36
		if state=="rush" and _state_timer>0:
			step = strike*3.8
		elif state=="windup":
			if creature_id=="bat":
				step = -strike * 0.28
		else:
			state = "chase"
			step = aim
			if creature_id=="wolf" and dist>68:
				step = aim.rotated(0.45 if get_instance_id()%2 else -0.45)
			elif creature_id=="bat" and dist>48:
				step = aim.rotated(sin(_hop_phase * 0.65) * 0.24)
			if _attack_cd<=0 and dist<115 and creature_id in ["wild_goat","oak_boar","bison","bat"]:
				state = "windup"
				_state_timer = 0.8 if creature_id=="bison" else 0.55
				strike = aim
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
		if creature_id in ["bat", "bee"]:
			# 飞行生物（幽影蝠、巨型林蜂）保持持续盘旋巡飞，不再长时间悬停发呆
			state = "wander"
			if _state_timer <= 0.0 or _wander_dir.length_squared() < 0.01:
				_state_timer = randf_range(0.9, 1.9)
				if origin > 4.5 * TILE_SIZE:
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
					if creature_id in ["cat","dog","wolf","fox","wild_rabbit","oak_boar"] and dist>140.0 and randf()<0.22:
						_nap_timer = randf_range(3.5,6.0)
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
	if state != "idle" or dist < 105.0 or _provoked:
		_graze_timer = 0.0
		_nap_timer = 0.0
	if state != "idle" or creature_id in ["bat", "bee"]:
		_walk_cycle += dt * (10.0 if state in ["flee", "chase", "rush"] else 6.8)
	if absf(step.x)>0.05:
		mirror = step.x<0
	step *= move_speed*dt*(0.36 if hounded>0 or slow>0 else 1.0)
	if _knockback_vel.length()>5:
		step = _knockback_vel*dt
		_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO,370*dt)
	if creature_id in ["bat","bee"] or (state=="flee" and creature_id in ["pheasant","deer"]):
		global_position += step
		global_position = global_position.clamp(Vector2.ONE*18,Vector2(WorldGenerator.WORLD_TILES_X,WorldGenerator.WORLD_TILES_Y)*32-Vector2.ONE*18)
	elif step.length()>0 and not _move_with_grid(step):
		if state=="rush" and creature_id=="oak_boar":
			state = "stunned"
			_state_timer = 1.5
		elif state=="return" and dist>380:
			global_position = home_pos
		else:
			_wander_dir = _wander_dir.rotated(1.6)

func wild_draw() -> void:
	if creature_id=="crab" and not reveal:
		draw_texture(ArtDB.get_prop_texture("iron_vein"),Vector2(-16,-30))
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
	var is_moving: bool = state != "idle" or creature_id in ["bat", "bee"]
	var frame := 3 if is_napping else (2 if is_grazing else (int(_walk_cycle) % 2 if is_moving else 0))
	var tex: Texture2D = ArtDB.animals.get(creature_id + str(frame), ArtDB.animals[creature_id + "0"])
	draw_set_transform(Vector2.ZERO,0,Vector2(1,0.32))
	draw_circle(Vector2.ZERO,13.5 if is_napping else 12.0,Color("#24192954"))
	var base_y := -9.0 if creature_id in ["bee","bat"] else 0.0
	var anim_y := 0.0
	var tilt := 0.0
	var sx := 1.0
	var sy := 1.0
	var dir_sign := -1.0 if mirror else 1.0
	if is_napping:
		var breath := sin(_hop_phase * 0.3)
		sx = 1.0 + breath * 0.032
		sy = 1.0 - breath * 0.032
		anim_y = 2.0
	elif is_grazing:
		var chew := sin(_hop_phase * 1.15)
		anim_y = chew * 0.65
		tilt = (0.025 + chew * 0.025) * dir_sign
	elif is_moving:
		if creature_id in ["bee","bat"]:
			anim_y = sin(_walk_cycle * PI) * 2.2
		else:
			anim_y = -absf(sin(_walk_cycle * PI)) * 1.8
			tilt = sin(_walk_cycle * PI) * 0.042 * dir_sign
	draw_set_transform(Vector2(0,base_y + anim_y),tilt,Vector2(-sx if mirror else sx,sy))
	draw_texture(tex,Vector2(-24,-36),Color("#ff9585") if _hurt_flash>0 else Color.WHITE)
	if cub:
		draw_texture_rect(tex,Rect2(10,-17,24,20),false)
	draw_set_transform(Vector2.ZERO)
	if is_napping:
		for i in range(2):
			var t_z := fmod(_hop_phase * 0.08 + float(i) * 0.5, 1.0)
			var zx := (5.0 if not mirror else -9.0) + sin(t_z * TAU) * 2.5 + float(i) * 2.5
			var zy := -18.0 - t_z * 16.0
			var za := clampf(sin(t_z * PI) * 1.15, 0.0, 0.9)
			draw_string(ThemeDB.fallback_font, Vector2(zx, zy), "z" if i == 0 else "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, 9 if i == 0 else 11, Color(1.0, 0.95, 0.7, za))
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
			state = "flee"
			_state_timer = 1.6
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
				_move_with_grid(away * (move_speed * 1.18) * delta)
			if _state_timer <= 0.0:
				state = "idle"
				_state_timer = 1.2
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
	if hp<=0 or is_queued_for_deletion():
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
	_knockback_vel = hit_dir.normalized() * 165.0
	SfxManager.play("hit")
	EventBus.floating_text_requested.emit(global_position + Vector2(0, -18), "-%d" % amount, Color("#ffab91"))

	if behavior == "passive":
		state = "flee"
		_state_timer = 2.4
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
					world.spawn_dropped_item(global_position, "iron_ore", randi_range(1, 2))
	queue_free()

func _draw() -> void:
	var tex: Texture2D
	if not cfg.is_empty():
		wild_draw()
	else:
		tex = ArtDB.get_entity_texture(creature_id)
	if tex != null:
		var hop := absf(sin(_hop_phase)) * 3.0 if state in ["wander", "chase", "flee", "return"] else 0.0
		var col := Color(1.0, 0.35, 0.35, 1.0) if _hurt_flash > 0.0 else Color.WHITE
		if state == "windup":
			col = Color(1.0, 0.72, 0.45, 1.0)
		var sz := tex.get_size()
		draw_texture(tex, Vector2(-sz.x * 0.5, -sz.y + 4.0 - hop), col)

	if hp < max_hp:
		var ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
		draw_rect(Rect2(-12, -26, 24, 3), Color(0, 0, 0, 0.65))
		draw_rect(Rect2(-12, -26, 24 * ratio, 3), Color("#ef5350"))

	if state == "windup":
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(-4, -30), "!", HORIZONTAL_ALIGNMENT_CENTER, 12, 14, Color("#ff5252"))
