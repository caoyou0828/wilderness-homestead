extends RefCounted
## 饥饿、气温、黑暗、受伤保护与重生。
var actor: FarmPlayer
var invulnerable_left := 0.0
var hurt_flash := 0.0
var dark_strike_flash := 0.0
var _hunger_warned: bool = false
var _darkness_timer: float = 0.0
var _darkness_tick: float = 0.0
var _dark_warned: bool = false
var _cold_timer: float = 0.0
var _cold_tick: float = 0.0
var _cold_warned: bool = false
var _heat_warned: bool = false
var _shelter_timer: float = 0.0

func _init(owner: FarmPlayer) -> void:
	actor = owner

func tick_cooldown(delta: float) -> void:
	_shelter_timer = maxf(0.0, _shelter_timer - delta)
	invulnerable_left = maxf(0.0, invulnerable_left - delta)
	dark_strike_flash = maxf(0.0, dark_strike_flash - delta)
	hurt_flash = maxf(0.0, hurt_flash - delta)

func is_sheltered() -> bool:
	return _shelter_timer > 0.0

func spend_hunger(base_cost: float) -> void:
	if base_cost <= 0.0 or DevMode.is_hunger_locked():
		return
	var save_ratio := clampf(float(GameManager.get_equip_totals().get("hunger_save", 0.0)), 0.0, 0.75)
	GameManager.modify_stats(0.0, -base_cost * (1.0 - save_ratio * 0.5))

func tick_survival(delta: float) -> void:
	var world = GameManager.world_node
	var inside_house: bool = (world != null and world.in_interior)

	var sim_dt := delta * TimeManager.speed_multiplier
	var eq_totals := GameManager.get_equip_totals()
	var hunger_save := clampf(float(eq_totals.get("hunger_save", 0.0)), 0.0, 0.75)

	var season := TimeManager.get_season()
	var heat_mult := 1.0
	if not inside_house and not world.caves.active and season == "summer" and TimeManager.get_phase() == "day" and not TimeManager.is_raining():
		if int(eq_totals.get("coolness", 0)) < 20:
			heat_mult = 1.20
			if not _heat_warned:
				_heat_warned = true
				EventBus.toast_requested.emit("夏日炎炎！穿戴草帽/亚麻衫、进木屋避暑或吃冰镇夏瓜可消暑。", Color("#ffb74d"))
		else:
			_heat_warned = false
	else:
		_heat_warned = false

	var drain_rate := (36.0 / TimeManager.DAY_DURATION) * (1.0 - hunger_save) * heat_mult
	if DevMode.is_hunger_locked():
		if GameManager.hunger < GameManager.max_hunger:
			GameManager.hunger = GameManager.max_hunger
			GameManager.modify_stats(0.0, 0.0)
	else:
		GameManager.modify_stats(0.0, -drain_rate * sim_dt)

	if GameManager.hunger <= 25.0:
		if not _hunger_warned:
			_hunger_warned = true
			EventBus.toast_requested.emit("体力/饱食偏低，记得吃点食物补充体力！", Color("#ffcc80"))
	elif GameManager.hunger >= 35.0:
		_hunger_warned = false

	if GameManager.hunger <= 0.0:
		take_damage(2.0 * delta, Vector2.ZERO, true)
		if GameManager.hp <= 0.0:
			return

	var holding_lit_torch := false
	var sel = GameManager.get_selected_item()
	if sel != null and sel.get("id", "") == "torch":
		if DevMode.is_infinite_durability():
			holding_lit_torch = true
		else:
			var left := float(sel.get("burn_left", 150.0)) - delta
			sel["burn_left"] = left
			if left <= 0.0:
				GameManager.inventory[GameManager.selected_slot] = null
				EventBus.inventory_changed.emit()
				EventBus.toast_requested.emit("手中的火把燃尽了！", Color("#ffb74d"))
			else:
				holding_lit_torch = true

	var equip_glow := float(eq_totals.get("glow_radius", 0.0))
	if GameManager.world_node.ranch.follower("owl"):
		equip_glow += 2.5
	if inside_house:
		actor.torch_light.enabled = false
		_cold_timer = 0.0
		_darkness_timer = 0.0
		return

	if holding_lit_torch or equip_glow > 0.0:
		var rad := maxf(4.5 if holding_lit_torch else 0.0, equip_glow)
		actor.torch_light.enabled = true
		actor.torch_light.color = Color(1.0, 0.80, 0.45, 1.0) if holding_lit_torch else Color(0.75, 0.96, 0.92, 1.0)
		actor.torch_light.texture_scale = (rad * FarmPlayer.TILE_SIZE * 2.0) / 128.0
		actor.torch_light.energy = lerpf(0.04, 0.87, TimeManager.night_weight()) * (1.0 + 0.05 * sin(Time.get_ticks_msec() * 0.015))
	elif _shelter_timer > 0.0:
		actor.torch_light.enabled = true
		actor.torch_light.color = Color(0.65, 0.88, 1.0, 1.0)
		actor.torch_light.texture_scale = (3.8 * FarmPlayer.TILE_SIZE * 2.0) / 128.0
		actor.torch_light.energy = 1.05
	else:
		actor.torch_light.enabled = false

	if world.caves.active:
		if actor.torch_light.enabled:
			actor.torch_light.energy=1.2
		_darkness_timer=0.0
		_cold_timer=0.0
		return
	if season == "winter" and not DevMode.is_god_mode():
		var near_heat := holding_lit_torch or (_shelter_timer > 0.0) or (int(eq_totals.get("warmth", 0)) >= 25)
		if not near_heat and world != null:
			near_heat = world.is_near_heat_source(actor.global_position)
		if not near_heat:
			_cold_timer += delta
			if _cold_timer >= 3.0 and not _cold_warned:
				_cold_warned = true
				EventBus.toast_requested.emit("冬季寒风刺骨！请穿戴御寒冬衣、靠近篝火/熔炉或进入温馨木屋！", Color("#81d4fa"))
			if _cold_timer >= 8.0:
				_cold_tick += delta
				if _cold_tick >= 3.0:
					_cold_tick -= 3.0
					EventBus.floating_text_requested.emit(actor.global_position + Vector2(0, -24), "严寒冻伤 -3", Color("#81d4fa"))
					take_damage(3.0, Vector2.ZERO, true)
		else:
			_cold_timer = 0.0
			_cold_tick = 0.0
			_cold_warned = false
	else:
		_cold_timer = 0.0
		_cold_tick = 0.0
		_cold_warned = false

	if TimeManager.is_night() and not DevMode.is_god_mode():
		var in_light := holding_lit_torch or (equip_glow > 0.0) or (_shelter_timer > 0.0)
		if not in_light and world != null:
			in_light = world.is_near_light_source(actor.global_position)
		if not in_light:
			_darkness_timer += delta
			if _darkness_timer >= 2.2 and not _dark_warned:
				_dark_warned = true
				EventBus.toast_requested.emit("四周一片漆黑！快靠近光源、佩戴发光饰品或回农舍木屋！", Color("#ef5350"))
			if _darkness_timer >= 5.0:
				_darkness_tick += delta
				if _darkness_tick >= 2.0:
					_darkness_tick -= 2.0
					dark_strike_flash = 0.65
					EventBus.floating_text_requested.emit(actor.global_position + Vector2(0, -24), "黑暗侵袭 -5", Color("#ce93d8"))
					take_damage(5.0, Vector2.ZERO, true)
		else:
			_darkness_timer = 0.0
			_darkness_tick = 0.0
			_dark_warned = false
	else:
		_darkness_timer = 0.0
		_darkness_tick = 0.0
		_dark_warned = false

func take_damage(amount: float, knockback: Vector2 = Vector2.ZERO, is_env_damage: bool = false) -> bool:
	if DevMode.is_god_mode():
		return false
	if not is_env_damage and (invulnerable_left > 0.0 or _shelter_timer > 0.0):
		if amount > 0.0 and _shelter_timer <= 0.0:
			actor.movement.on_evade()
		return false
	var final_dmg := amount
	if not is_env_damage:
		var def_val := int(GameManager.get_equip_totals().get("defense", 0))
		final_dmg = maxf(1.0, amount - float(def_val) * 0.75)

	GameManager.modify_stats(-final_dmg, 0.0)
	hurt_flash = 0.22
	if not is_env_damage:
		invulnerable_left = 0.8
		actor.on_action_impact(1.35, knockback)
		SfxManager.play("hurt")
		EventBus.floating_text_requested.emit(actor.global_position + Vector2(0, -22), "-%d" % int(round(final_dmg)), Color("#ff5252"))
		if knockback.length_squared() > 0.01:
			var k_scale := clampf(knockback.length(), 0.5, 1.8)
			actor.movement.knockback_velocity = knockback.normalized() * (120.0 * k_scale)

	if GameManager.hp <= 0.0:
		trigger_respawn()
	return true

func trigger_respawn() -> void:
	if GameManager.world_node != null:
		GameManager.world_node.ranch.web = 0.0
		GameManager.world_node.ranch.poison = 0.0
	if GameManager.world_node!=null and GameManager.world_node.mountain.active:
		GameManager.world_node.mountain.leave()
	if GameManager.world_node!=null and GameManager.world_node.caves.active:
		GameManager.world_node.caves.leave()
	if GameManager.world_node!=null and GameManager.world_node.ranch.riding!="":
		GameManager.world_node.ranch.stop_ride()
	actor.reset_motion()
	if GameManager.world_node != null and GameManager.world_node.in_interior:
		GameManager.world_node._set_interior_mode(false, false)
	actor.global_position = GameManager.world_node.safe_standing_position(actor.respawn_position) if GameManager.world_node!=null else actor.respawn_position
	GameManager.hp = 60.0
	GameManager.hunger = maxf(GameManager.hunger, 60.0)
	GameManager.modify_stats(0.0, 0.0)

	invulnerable_left = 10.0
	_shelter_timer = 15.0
	_darkness_timer = 0.0
	_darkness_tick = 0.0
	_dark_warned = false
	dark_strike_flash = 0.0
	_cold_timer = 0.0
	_cold_tick = 0.0

	SfxManager.play("sleep")
	EventBus.player_died.emit()
	EventBus.player_respawned.emit(actor.global_position)
	EventBus.transition_requested.emit("respawn", {
		"title": "力竭倒下…",
		"detail": "已在营地/农舍旁平安醒来（未丢失任何物品，时间不变）"
	})
	EventBus.toast_requested.emit("你力竭倒下了，已在营地/农舍旁醒来（未丢失任何物品，时间不变）。", Color("#80deea"))

func get_darkness_danger() -> float:
	if _darkness_timer <= 0.6:
		return 0.0
	return clampf((_darkness_timer - 0.6) / 4.4, 0.0, 1.0)
