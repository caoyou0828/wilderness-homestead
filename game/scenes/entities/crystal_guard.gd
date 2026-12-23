extends Node2D
signal changed(value: int)
const Layout := preload("res://scripts/cave_generator.gd")
const Fauna := preload("res://scenes/entities/cave_fauna.gd")
const OUTLINE := Color("#150f22")
const DEATH_DUR := 0.34
var display_name := "晶岩守卫"
var behavior := "hostile"
var creature_id := "crystal_guard"
var species: Fauna
var combat_tip := "红圈缩拢时离开锤击范围"
var level := 0
var _grid
var hp: int
var max_hp: int
var slow := 0.0
var highlight := 0.0
var hounded := 0.0
var _provoked := false
var cooldown := 0.0
var charge := 0.0
var _charge_total := 0.76
var _attack_anim := 0.0
var flash := 0.0
var step := 0.0
var _idle_t := 0.0
var _move_blend := 0.0
var _facing_x := 1.0
var _squash := 0.0
var _squash_vel := 0.0
var _kb_vel := Vector2.ZERO
var _jitter := 0.0
var _dying := 0.0
var _hit_dir := Vector2.RIGHT
var path_timer := 0.0
var waypoint := Vector2.ZERO
var origin: Vector2
var reach: float:
	get: return 58.0 if level>=7 else 40.0

func configure_species(id: String) -> void:
	if id == "crystal_guard":
		return
	species = Fauna.new()
	species.configure(self,id)

func _ready() -> void:
	origin=position
	add_to_group("creatures")
	if level > 0:
		add_to_group("expedition_creatures")
	elif GameManager.world_node != null:
		_grid = GameManager.world_node.animals_grid
		_grid.put(self, global_position)
		set_notify_local_transform(true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED and _grid != null:
		_grid.put(self, global_position)

func _unregister() -> void:
	if _grid != null:
		_grid.erase(self)
		_grid = null

func _exit_tree() -> void:
	_unregister()

static func _ease_out_cubic(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	var inv := 1.0 - c
	return 1.0 - inv * inv * inv

static func _ease_in_out_cubic(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	return 4.0 * c * c * c if c < 0.5 else 1.0 - pow(-2.0 * c + 2.0, 3.0) * 0.5

func take_damage(amount: int, dir: Vector2, tool: String = "") -> void:
	if hp<=0:
		return
	_provoked=true
	hp=maxi(0,hp-amount)
	flash=0.14
	_jitter=0.14
	_squash_vel = clampf(_squash_vel - 2.3, -4.5, 4.5)
	if dir.length_squared() > 0.001:
		_hit_dir = dir.normalized()
		_kb_vel = _hit_dir * (116.0 if tool in ["arrow_power", "spear"] else 90.0)
	SfxManager.play_hit(tool, true)
	changed.emit(hp)
	EventBus.floating_text_requested.emit(global_position-Vector2(0,42),"-%d"%amount,Color("#ffdf93"))
	if hp==0:
		remove_from_group("creatures")
		_unregister()
		charge = 0.0
		_dying = DEATH_DUR
		SfxManager.play("enemy_shatter", 0.07, -1.5)
		var w = GameManager.world_node
		if species != null:
			species.drop_loot(w,global_position)
		else:
			w.spawn_dropped_item(global_position,"stone",randi_range(1,3))
		var shard_c := Color("#78ffe8") if level<4 else (Color("#d894ff") if level<8 else Color("#ff824f"))
		w.spawn_hit_particles(global_position - Vector2(0, 16), species.tint if species != null else shard_c, 16)
	queue_redraw()

func _slide_knockback(w: MainWorld, dt: float) -> void:
	if _kb_vel.length_squared() <= 1.0:
		return
	var step_v := _kb_vel * dt
	for d in [Vector2(step_v.x, 0.0), Vector2(0.0, step_v.y)]:
		if w.is_circle_walkable(position + d, 8.0):
			position += d
	_kb_vel = _kb_vel.move_toward(Vector2.ZERO, 540.0 * dt)

func _physics_process(delta: float) -> void:
	if not is_visible_in_tree() or not GameManager.in_game or GameManager.ui_modal_open or TimeManager.paused:
		return
	var dt := minf(delta, 0.05)
	var w: MainWorld=GameManager.world_node
	if _dying > 0.0:
		_dying = maxf(0.0, _dying - delta)
		_jitter = maxf(0.0, _jitter - dt)
		flash = maxf(0.0, flash - dt)
		_slide_knockback(w, dt)
		modulate.a = clampf(_dying / DEATH_DUR, 0.0, 1.0)
		queue_redraw()
		if _dying <= 0.0:
			hide()
			queue_free()
		return
	_jitter = maxf(0.0, _jitter - dt)
	_slide_knockback(w, dt)
	var hero := w.player.global_position
	var dist := position.distance_to(hero)
	if dist>500 and not _provoked:
		return
	_idle_t += dt
	_squash_vel += (-_squash * 210.0 - _squash_vel * 17.5) * dt
	_squash = clampf(_squash + _squash_vel * dt, -0.18, 0.18)
	if flash>0:
		flash = maxf(0.0, flash - dt)
	if highlight>0:
		highlight = maxf(0.0, highlight - dt)
	if _attack_anim>0:
		_attack_anim = maxf(0.0, _attack_anim - dt * 1.75)
	cooldown-=delta
	slow-=delta
	if species != null and species.advance(self,w,dt):
		queue_redraw()
		return
	var moving := false
	if charge>0:
		charge-=delta
		_move_blend = lerpf(_move_blend, 0.0, 1.0 - exp(-10.0 * dt))
		if absf(hero.x - position.x) > 2.0:
			_facing_x = lerpf(_facing_x, signf(hero.x - position.x), 1.0 - exp(-8.0 * dt))
		if charge<=0:
			cooldown=1.65-level*0.06
			_attack_anim = 1.0
			_squash_vel = -3.4
			if species != null:
				species.strike(self,w,Layout.DAMAGE[level])
			else:
				w.spawn_hit_particles(position,Color("#ffc09c"),14)
				if dist<=reach and not w.ranch.flying and w.get_tile_type(floori((hero.x+position.x)/64),floori((hero.y+position.y)/64)) not in MainWorld.SOLID_TERRAIN:
					w.player.take_damage(Layout.DAMAGE[level],position.direction_to(hero))
		queue_redraw()
		return
	if dist<130+level*8:
		_provoked=true
	if dist>340 or w.ranch.flying or (level==0 and position.distance_to(origin)>220):
		_provoked=false
	if not _provoked:
		if level==0 and position.distance_to(origin)>4:
			moving = _move(w,origin,delta)
		_move_blend = lerpf(_move_blend, 1.0 if moving else 0.0, 1.0 - exp(-9.0 * dt))
		queue_redraw()
		return
	if species != null and cooldown<=0 and species.wind_up(self,w,hero):
		_move_blend = 0.0
		queue_redraw()
		return
	if dist<reach-7 and (species == null or cooldown>0):
		if cooldown<=0:
			_charge_total = maxf(0.35, 0.76 - level * 0.023)
			charge = _charge_total
		_move_blend = lerpf(_move_blend, 0.0, 1.0 - exp(-10.0 * dt))
		queue_redraw()
		return
	var target := hero
	if level>0:
		path_timer-=delta
		if path_timer<=0 or position.distance_to(waypoint)<3:
			path_timer=0.35
			var path := w.caves.paths.get_id_path(w.world_to_tile(position),w.world_to_tile(hero),true)
			waypoint=w.tile_to_world_center(path[1]) if path.size()>1 else hero
		target=waypoint
	moving = _move(w,target,delta)
	_move_blend = lerpf(_move_blend, 1.0 if moving else 0.0, 1.0 - exp(-11.0 * dt))
	queue_redraw()

func _move(w: MainWorld,target: Vector2,delta: float) -> bool:
	var dir := position.direction_to(target)
	if absf(dir.x) > 0.14:
		_facing_x = lerpf(_facing_x, signf(dir.x), 1.0 - exp(-9.0 * minf(delta, 0.05)))
	var velocity := dir*(33+level*3.5)*delta*(0.45 if slow>0 else 1.0)
	if species != null:
		velocity *= species.speed
	var moved := false
	for d in [Vector2(velocity.x,0),Vector2(0,velocity.y)]:
		if w.is_circle_walkable(position+d,8):
			position+=d
			moved = true
	if moved:
		step += delta * (7.4 + level * 0.25) * (0.45 if slow > 0 else 1.0)
	return moved

func _bevel_plate(pts: PackedVector2Array, base_c: Color, hi_c: Color, sh_c: Color) -> void:
	draw_colored_polygon(pts, OUTLINE)
	var c := Vector2.ZERO
	for p in pts:
		c += p
	c /= float(pts.size())
	var inner := PackedVector2Array()
	for p in pts:
		inner.append(c + (p - c) * 0.84)
	draw_colored_polygon(inner, Color.WHITE if flash > 0.0 else base_c)
	if flash <= 0.0 and inner.size() >= 4:
		draw_line(inner[0], inner[1], hi_c, 1.5)
		draw_line(inner[inner.size() - 1], inner[0], hi_c.darkened(0.15), 1.1)
		draw_line(inner[1], inner[2], sh_c, 1.3)
		draw_line(inner[2], inner[3], sh_c, 1.3)

func _taper_limb(a: Vector2, b: Vector2, wa: float, wb: float, base_c: Color, hi_c: Color, sh_c: Color) -> void:
	var d := b - a
	if d.length_squared() < 0.25:
		return
	var n := d.normalized().rotated(PI * 0.5)
	var out_pts := PackedVector2Array([
		a - n * (wa * 0.5 + 1.4),
		a + n * (wa * 0.5 + 1.4),
		b + n * (wb * 0.5 + 1.4),
		b - n * (wb * 0.5 + 1.4)
	])
	var in_pts := PackedVector2Array([
		a - n * (wa * 0.5),
		a + n * (wa * 0.5),
		b + n * (wb * 0.5),
		b - n * (wb * 0.5)
	])
	draw_colored_polygon(out_pts, OUTLINE)
	draw_colored_polygon(in_pts, Color.WHITE if flash > 0.0 else base_c)
	if flash <= 0.0:
		draw_line(a - n * (wa * 0.3), b - n * (wb * 0.3), hi_c, 1.3)
		draw_line(a + n * (wa * 0.32), b + n * (wb * 0.32), sh_c, 1.1)

func _draw() -> void:
	if species != null:
		species.paint(self)
		return
	var crystal := Color("#78ffe8") if level<4 else (Color("#d894ff") if level<8 else Color("#ff824f"))
	var crystal_hi := Color.WHITE if (flash > 0.0 or highlight > 0.0) else crystal.lightened(0.45)
	var stone := Color("#5b5378") if level < 4 else (Color("#4a3b69") if level < 8 else Color("#573a44"))
	var stone_hi := stone.lightened(0.34)
	var stone_dark := stone.darkened(0.38)
	var trim := Color("#d4ad6e") if level < 8 else Color("#ffb266")
	var cape_c := Color("#2a2645") if level < 4 else (Color("#381f4d") if level < 8 else Color("#4a2028"))

	var charge_u := _ease_out_cubic(1.0 - clampf(charge / maxf(_charge_total, 0.01), 0.0, 1.0)) if charge > 0.0 else 0.0
	# 三段平滑攻击状态：蓄力高举 -> 爆发下砸 (slam_impact 1->0) -> 稳重收锤回防 (recover 0->1)，完全无突变跳帧
	var slam_down := 0.0
	var slam_hold := 0.0
	if _attack_anim > 0.72:
		slam_down = _ease_out_cubic((1.0 - _attack_anim) / 0.28)
		slam_hold = slam_down
	elif _attack_anim > 0.0:
		slam_hold = 1.0 - _ease_in_out_cubic((0.72 - _attack_anim) / 0.72)

	var mb := _move_blend
	var walk_s := sin(step) * mb
	var walk_c := cos(step) * mb
	var breath := sin(_idle_t * 2.6) * (1.0 - mb * 0.55)
	var face_s := 1.0 if _facing_x >= 0.0 else -1.0

	# 地面预警阵 / 砸地冲击波与裂纹
	if charge > 0.0:
		draw_circle(Vector2.ZERO, reach, Color(crystal.r, crystal.g, crystal.b, 0.13 + charge_u * 0.14))
		draw_arc(Vector2.ZERO, reach, 0.0, TAU, 40, Color("#ff7651"), 2.2)
		draw_arc(Vector2.ZERO, lerpf(reach, 8.0, charge_u), 0.0, TAU, 32, crystal_hi, 1.6)
		for k in range(6):
			var a := float(k) * TAU / 6.0 + _idle_t * 1.1
			var p1 := Vector2.from_angle(a) * reach
			var p2 := Vector2.from_angle(a) * lerpf(reach, 12.0, charge_u)
			draw_line(p1, p2, Color(crystal_hi.r, crystal_hi.g, crystal_hi.b, 0.55), 1.4)
	elif _attack_anim > 0.35:
		var wave_t := clampf((1.0 - _attack_anim) / 0.65, 0.0, 1.0)
		var sr := lerpf(10.0, reach * 1.05, _ease_out_cubic(wave_t))
		var alpha := (1.0 - wave_t) * 0.85
		draw_arc(Vector2.ZERO, sr, 0.0, TAU, 36, Color(crystal.r, crystal.g, crystal.b, alpha), 3.2 * (1.0 - wave_t))
		for k in range(5):
			var a := float(k) * TAU / 5.0 + 0.3
			draw_line(Vector2.from_angle(a) * 8.0, Vector2.from_angle(a) * (sr * 0.8), Color(crystal_hi.r, crystal_hi.g, crystal_hi.b, alpha * 0.7), 1.6)

	# 接地椭圆阴影
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.34))
	draw_circle(Vector2.ZERO, 18.5 + slam_hold * 3.0, Color(0.05, 0.02, 0.10, 0.46))
	draw_set_transform(Vector2.ZERO)

	var sx := 1.0 - _squash * 0.5
	var sy := 1.0 + _squash * 0.6
	var death_u := (1.0 - _dying / DEATH_DUR) if _dying > 0.0 else 0.0
	var jit_x := sin(_jitter * 92.0) * 2.8 * (_jitter / 0.14) if _jitter > 0.0 else 0.0
	var death_off := Vector2(jit_x + _hit_dir.x * 8.0 * death_u, death_u * death_u * 13.0)
	var death_rot := (1.0 if _hit_dir.x >= 0.0 else -1.0) * 0.44 * death_u
	var body_bob := -absf(walk_s) * 2.1 + breath * 0.9 - charge_u * 2.0 + slam_hold * 3.8
	var brace_x := (charge_u * 2.5 + slam_hold * 2.0)
	draw_set_transform(death_off, death_rot, Vector2(sx * (1.0 - death_u * 0.18), sy * (1.0 - death_u * 0.24)))

	# 1. 破旧古符文披风（4段布料波浪，固定于肩背，行走与挥锤时自然扬起）
	var waist := Vector2(face_s * (slam_hold * 2.5 - charge_u * 1.5), -16.5 + body_bob)
	var cape_top := waist + Vector2(-face_s * 3.5, -14.5)
	var cape_prev_l := cape_top + Vector2(-7.5, 0.0)
	var cape_prev_r := cape_top + Vector2(7.5, 0.0)
	for i in range(1, 5):
		var t := float(i) / 4.0
		var flex := t * t
		var sway := (-face_s * (mb * 7.5 + charge_u * 5.0 - slam_hold * 6.5) + sin(_idle_t * 3.6 - t * 3.8) * (1.8 + mb * 2.6)) * flex
		var lift := (-mb * 2.5 - charge_u * 2.0 + cos(_idle_t * 3.6 - t * 3.8) * 1.1) * flex
		var hw := lerpf(7.5, 11.2, t)
		var cy := cape_top.y + t * 24.5 + lift
		var cx := cape_top.x + sway
		var cl := Vector2(cx - hw, cy)
		var cr := Vector2(cx + hw, cy)
		var seg_c := cape_c.darkened(t * 0.22) if flash <= 0.0 else Color.WHITE
		draw_colored_polygon(PackedVector2Array([cape_prev_l, cape_prev_r, cr, cl]), seg_c)
		draw_line(cape_prev_l, cl, OUTLINE, 1.5)
		draw_line(cape_prev_r, cr, OUTLINE, 1.5)
		if i == 4:
			draw_line(cl, cr, trim, 1.6)
		cape_prev_l = cl
		cape_prev_r = cr

	# 2. 双腿关节（远侧腿暗一档，前弯膝盖 + 晶石膝扣 + 重装胫甲 + 落地石靴）
	for order: int in [0, 1]:
		var side: float = -face_s if order == 0 else face_s
		var is_far: bool = (order == 0)
		var leg_p := step + (0.0 if side > 0.0 else PI)
		var lift := maxf(0.0, cos(leg_p)) * 4.5 * mb
		var swing := sin(leg_p) * 6.2 * mb
		var hip := Vector2(side * 5.8 + (waist.x * 0.5), -14.5 + body_bob * 0.6)
		var foot := Vector2(side * (6.8 + brace_x) + swing * 0.65, -1.5 - lift)
		var knee := hip.lerp(foot, 0.48) + Vector2(face_s * (2.0 + lift * 0.4), -lift * 0.25)
		var lc := stone.darkened(0.22 if is_far else 0.0)
		var lhi := stone_hi.darkened(0.22 if is_far else 0.0)
		_taper_limb(hip, knee, 7.2, 5.8, lc, lhi, stone_dark)
		_taper_limb(knee, foot, 6.0, 5.2, lc.lightened(0.05), lhi, stone_dark)
		# 发光晶石膝甲
		draw_colored_polygon(PackedVector2Array([
			knee + Vector2(0.0, -3.0), knee + Vector2(2.6, 0.0), knee + Vector2(0.0, 3.0), knee + Vector2(-2.6, 0.0)
		]), OUTLINE)
		draw_circle(knee, 1.5, crystal.darkened(0.2 if is_far else 0.0))
		# 重装石靴（带前伸护趾）
		_bevel_plate(PackedVector2Array([
			foot + Vector2(-4.4, -2.0),
			foot + Vector2(4.4, -2.0),
			foot + Vector2(4.6 + face_s * 2.2, 2.8),
			foot + Vector2(-4.8, 2.8)
		]), stone_dark.lightened(0.14 if not is_far else 0.04), lhi, stone_dark)

	# 3. 上半身以骨盆为轴自然俯仰旋转（对侧步态微扭 + 蓄力后仰 + 砸地前扑）
	var torso_tilt := walk_s * 0.042 + face_s * (0.065 * mb - 0.19 * charge_u + 0.22 * slam_hold)
	draw_set_transform(waist, torso_tilt, Vector2(sx, sy))

	# 分节腰裙护甲片（随步态滞后轻摆）
	var tasset_sway := -walk_s * 1.9 - face_s * slam_hold * 2.2
	for side: float in [-1.0, 1.0]:
		_bevel_plate(PackedVector2Array([
			Vector2(side * 2.5, -1.5),
			Vector2(side * 9.8, -1.5),
			Vector2(side * 10.6 + tasset_sway, 8.2),
			Vector2(side * 2.2 + tasset_sway, 7.0)
		]), stone.darkened(0.08), trim, stone_dark)
	# 腰带与符文带扣
	_bevel_plate(PackedVector2Array([
		Vector2(-10.0, -4.0), Vector2(10.0, -4.0), Vector2(9.0, 1.5), Vector2(-9.0, 1.5)
	]), stone_dark, trim, OUTLINE)
	draw_rect(Rect2(-2.8, -2.8, 5.6, 3.2), crystal)

	# 4. 副手重盾臂（与右腿对侧协同前探，蓄力时举盾护胸）
	var sh_l := Vector2(-12.5 * face_s + walk_s * 1.4, -12.5)
	var shield_push := charge_u * 3.5 - slam_hold * 2.0
	var el_l := sh_l + Vector2((-4.0 + shield_push * 0.4) * face_s, 6.2 - walk_c * 2.4 - charge_u * 2.5)
	var ha_l := el_l + Vector2((3.2 + shield_push) * face_s, 5.5 - walk_c * 2.0 + slam_hold * 2.0)
	_taper_limb(sh_l, el_l, 5.8, 5.0, stone.darkened(0.16), stone, stone_dark)
	draw_circle(el_l, 2.3, crystal.darkened(0.25))
	_taper_limb(el_l, ha_l, 5.6, 6.2, stone, stone_hi, stone_dark)
	# 雕琢古符文鸢形重盾
	var sc := ha_l + Vector2(-1.0 * face_s, 0.5)
	_bevel_plate(PackedVector2Array([
		sc + Vector2(0.0, -9.2),
		sc + Vector2(6.0, -5.2),
		sc + Vector2(4.8, 5.0),
		sc + Vector2(0.0, 10.2),
		sc + Vector2(-4.8, 5.0),
		sc + Vector2(-6.0, -5.2)
	]), stone, trim, stone_dark)
	draw_polyline(PackedVector2Array([sc + Vector2(-4.2, -3.5), sc + Vector2(0.0, 7.5), sc + Vector2(4.2, -3.5)]), trim, 1.2)
	draw_colored_polygon(PackedVector2Array([
		sc + Vector2(0.0, -4.6), sc + Vector2(2.6, 0.0), sc + Vector2(0.0, 4.6), sc + Vector2(-2.6, 0.0)
	]), crystal)

	# 5. 宽阔重装胸甲 + 符文刻槽 + 脉冲棱晶核心 + 领甲
	_bevel_plate(PackedVector2Array([
		Vector2(-13.2, -16.8),
		Vector2(13.2, -16.8),
		Vector2(9.6, -2.5),
		Vector2(-9.6, -2.5)
	]), stone, stone_hi, stone_dark)
	# 金边胸甲轮廓与刻纹
	draw_polyline(PackedVector2Array([Vector2(-9.2, -14.2), Vector2(0.0, -4.8), Vector2(9.2, -14.2)]), OUTLINE, 2.5)
	draw_polyline(PackedVector2Array([Vector2(-8.6, -13.8), Vector2(0.0, -5.4), Vector2(8.6, -13.8)]), trim, 1.1)
	var core_pulse := 1.0 + sin(_idle_t * (10.0 if charge > 0.0 else 3.8)) * 0.14 + charge_u * 0.36
	var core := Vector2(0.0, -10.2)
	draw_circle(core, 6.2 * core_pulse, Color(crystal.r, crystal.g, crystal.b, 0.24 + charge_u * 0.25))
	draw_colored_polygon(PackedVector2Array([
		core + Vector2(0.0, -5.2 * core_pulse), core + Vector2(4.2 * core_pulse, 0.0),
		core + Vector2(0.0, 5.2 * core_pulse), core + Vector2(-4.2 * core_pulse, 0.0)
	]), OUTLINE)
	draw_colored_polygon(PackedVector2Array([
		core + Vector2(0.0, -3.6 * core_pulse), core + Vector2(2.8 * core_pulse, 0.0),
		core + Vector2(0.0, 3.6 * core_pulse), core + Vector2(-2.8 * core_pulse, 0.0)
	]), crystal_hi if charge > 0.0 else crystal)
	draw_circle(core + Vector2(-0.8, -1.0), 1.1, Color.WHITE)

	# 6. 层叠浮空重肩甲 + 镶嵌棱晶刺
	for side: float in [-1.0, 1.0]:
		var is_main: bool = (side * face_s > 0.0)
		var lift_sh := (-5.5 * charge_u + 3.2 * slam_hold) if is_main else (charge_u * 1.2)
		var sp := Vector2(side * 13.6, -15.2 + lift_sh + breath * 0.65)
		_bevel_plate(PackedVector2Array([
			sp + Vector2(-side * 3.5, -4.2),
			sp + Vector2(side * 5.8, -5.6),
			sp + Vector2(side * 7.2, 4.2),
			sp + Vector2(-side * 3.8, 4.6)
		]), stone, stone_hi, stone_dark)
		draw_line(sp + Vector2(-side * 2.5, 3.2), sp + Vector2(side * 5.8, 2.8), trim, 1.3)
		var spike := PackedVector2Array([
			sp + Vector2(side * 1.0, -4.0),
			sp + Vector2(side * 5.4, -12.0 - lift_sh * 0.2),
			sp + Vector2(side * 5.2, -1.8)
		])
		draw_colored_polygon(spike, OUTLINE)
		draw_colored_polygon(PackedVector2Array([
			sp + Vector2(side * 1.8, -3.6),
			sp + Vector2(side * 4.6, -9.8 - lift_sh * 0.2),
			sp + Vector2(side * 4.4, -2.4)
		]), crystal)

	# 7. 精雕古骑士角盔 + 深凹面甲 + 发光双眸
	var head := Vector2(face_s * (0.8 + slam_hold * 1.2), -22.8 + breath * 0.7)
	# 双侧弯曲石角
	for side: float in [-1.0, 1.0]:
		var horn := PackedVector2Array([
			head + Vector2(side * 6.0, -4.0),
			head + Vector2(side * 10.8, -8.5),
			head + Vector2(side * 9.5, -13.0)
		])
		draw_polyline(horn, OUTLINE, 4.2)
		draw_polyline(horn, trim, 1.9)
	_bevel_plate(PackedVector2Array([
		head + Vector2(-7.2, -7.0),
		head + Vector2(7.2, -7.0),
		head + Vector2(8.6, 2.2),
		head + Vector2(5.0, 6.8),
		head + Vector2(-5.0, 6.8),
		head + Vector2(-8.6, 2.2)
	]), stone, stone_hi, stone_dark)
	# 冠顶晶棱
	draw_colored_polygon(PackedVector2Array([
		head + Vector2(-2.5, -6.0), head + Vector2(0.0, -14.2), head + Vector2(2.5, -6.0)
	]), OUTLINE)
	draw_colored_polygon(PackedVector2Array([
		head + Vector2(-1.4, -6.4), head + Vector2(0.0, -12.0), head + Vector2(1.4, -6.4)
	]), crystal_hi)
	# 面甲缝隙与发光双眼（带柔光晕）
	draw_rect(Rect2(head + Vector2(-6.2, -2.2), Vector2(12.4, 4.6)), Color("#120b1f"))
	for side: float in [-1.0, 1.0]:
		var ep := head + Vector2(side * 2.8, 0.1)
		draw_circle(ep, 3.0, Color(crystal.r, crystal.g, crystal.b, 0.35))
		draw_rect(Rect2(ep + Vector2(-1.6, -1.0), Vector2(3.2, 2.0)), crystal_hi)
	draw_line(head + Vector2(0.0, -6.0), head + Vector2(0.0, 5.2), trim, 1.4)

	# 8. 主手重锤臂（平滑三段挥舞：守备 -> 高举蓄力 -> 爆发砸地 -> 稳重抬锤回防）
	var sh_r := Vector2(12.6 * face_s - walk_s * 1.4, -12.5)
	var rest_ang := 0.58 + walk_c * 0.16
	var arm_ang := rest_ang
	if charge > 0.0:
		arm_ang = lerpf(rest_ang, -2.28, charge_u)
	elif _attack_anim > 0.72:
		arm_ang = lerpf(-2.28, 1.18, slam_down)
	elif _attack_anim > 0.0:
		arm_ang = lerpf(rest_ang, 1.18, slam_hold)
	var u_dir := Vector2(cos(arm_ang) * face_s, sin(arm_ang))
	var f_dir := Vector2(cos(arm_ang + 0.35) * face_s, sin(arm_ang + 0.35))
	var el_r := sh_r + u_dir * 8.6
	var ha_r := el_r + f_dir * 8.2
	_taper_limb(sh_r, el_r, 6.2, 5.4, stone, stone_hi, stone_dark)
	draw_circle(el_r, 2.5, crystal)
	_taper_limb(el_r, ha_r, 6.0, 6.6, stone, stone_hi, stone_dark)

	# 长柄符文晶岩巨锤
	var w_ang := (arm_ang + 0.52) if face_s > 0.0 else (PI - (arm_ang + 0.52))
	var w_dir := Vector2.from_angle(w_ang)
	var w_perp := Vector2(-w_dir.y, w_dir.x)
	var pommel := ha_r - w_dir * 5.0
	var h_tip := ha_r + w_dir * 16.5
	draw_line(pommel, h_tip, OUTLINE, 4.8)
	draw_line(pommel, h_tip, trim, 2.2)
	draw_circle(pommel, 2.2, crystal)
	_bevel_plate(PackedVector2Array([
		h_tip - w_perp * 7.8 - w_dir * 3.5,
		h_tip + w_perp * 7.8 - w_dir * 3.5,
		h_tip + w_perp * 6.2 + w_dir * 6.2,
		h_tip - w_perp * 6.2 + w_dir * 6.2
	]), stone_dark.lightened(0.22), crystal_hi, stone_dark)
	# 锤首棱晶刃线
	draw_line(h_tip - w_perp * 5.8 + w_dir * 1.2, h_tip + w_perp * 5.8 + w_dir * 1.2, crystal_hi, 2.4)
	draw_colored_polygon(PackedVector2Array([
		h_tip - w_perp * 3.0 + w_dir * 5.5,
		h_tip + w_dir * 10.5,
		h_tip + w_perp * 3.0 + w_dir * 5.5
	]), crystal)

	# 高阶守卫环绕浮空晶屑
	if level >= 4:
		var n_motes := 3 if level >= 8 else 2
		for m in range(n_motes):
			var ma := _idle_t * 2.2 + float(m) * TAU / float(n_motes)
			var mp := Vector2(cos(ma) * 21.0, -18.0 + sin(ma * 1.6) * 5.5)
			draw_colored_polygon(PackedVector2Array([
				mp + Vector2(0.0, -3.2), mp + Vector2(2.0, 0.0), mp + Vector2(0.0, 3.2), mp + Vector2(-2.0, 0.0)
			]), crystal_hi)

	draw_set_transform(Vector2.ZERO)
	if _dying > 0.0:
		var du := 1.0 - _dying / DEATH_DUR
		for k in range(7):
			var ang := -PI * 0.85 + float(k) * 0.45 + _hit_dir.x * 0.25
			var spd := 18.0 + float(k % 3) * 11.0
			var sp := Vector2(0.0, -18.0) + Vector2.from_angle(ang) * (spd * du) + Vector2(0.0, 26.0 * du * du)
			var sr := (3.8 - float(k % 2) * 1.1) * (1.0 - du * 0.45)
			draw_colored_polygon(PackedVector2Array([
				sp + Vector2(0.0, -sr), sp + Vector2(sr * 0.7, 0.0), sp + Vector2(0.0, sr), sp + Vector2(-sr * 0.7, 0.0)
			]), crystal_hi)
	elif hp<max_hp and hp>0:
		draw_rect(Rect2(-16,-50,32,4),Color("#201727"))
		draw_rect(Rect2(-15,-49,30.0*hp/max_hp,2),crystal)
