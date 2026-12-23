extends Node2D
const HEALTH := [180,360]
const OUTLINE := Color("#1c0d26")
const DEATH_DUR := 0.38
var mount
var index: int
var hp: int
var max_hp: int
var display_name: String
var creature_id := "tree_spirit"
var behavior := "hostile"
var slow := 0.0
var elapsed := 0.0
var step := 0.0
var delay := 1.05
var windup := 0.0
var _windup_total := 0.96
var _cast_release := 0.0
var _move_blend := 0.0
var _facing_x := 1.0
var _squash := 0.0
var _squash_vel := 0.0
var _kb_vel := Vector2.ZERO
var _jitter := 0.0
var _dying := 0.0
var _hit_dir := Vector2.RIGHT
var target: Vector2
var next: Vector2
var route_timer := 0.0
var tint: Color
var flash := 0.0

static func _ease_out_cubic(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	var inv := 1.0 - c
	return 1.0 - inv * inv * inv

static func _ease_in_out_cubic(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	return 4.0 * c * c * c if c < 0.5 else 1.0 - pow(-2.0 * c + 2.0, 3.0) * 0.5

func _ready() -> void:
	add_to_group("creatures")
	add_to_group("expedition_creatures")
	max_hp=HEALTH[mount.level-1]
	hp=int(mount.state.spirits[index])
	display_name="浅紫树妖" if mount.level==1 else "森紫树妖"
	tint=Color("#dbabff") if mount.level==1 else Color("#9e4ad1")
	next=position

func take_damage(amount: int, direction: Vector2, tool: String = "") -> void:
	if hp<=0:
		return
	hp=maxi(0,hp-amount)
	mount.state.spirits[index]=hp
	flash=0.14
	_jitter=0.14
	_squash_vel = clampf(_squash_vel - 2.3, -4.5, 4.5)
	if direction.length_squared() > 0.001:
		_hit_dir = direction.normalized()
		_kb_vel = _hit_dir * (96.0 if tool in ["arrow_power", "spear"] else 74.0)
	SfxManager.play_hit(tool)
	EventBus.floating_text_requested.emit(position-Vector2(0,50),"-%d"%amount,Color("#ffcb97"))
	if hp==0:
		remove_from_group("creatures")
		windup = 0.0
		_dying = DEATH_DUR
		SfxManager.play("enemy_shatter", 0.06, -1.0)
		mount.world.spawn_hit_particles(position,tint,22)
		mount.world.spawn_dropped_item(position,"wood",5)
		if mount.cleared(mount.level):
			for p in mount.ground:
				if p.y<=mount.TOP.y:
					mount.paths.set_point_solid(p,false)
			mount.queue_redraw()
			mount.magic.reward(position)
	queue_redraw()

func _slide_knockback(fdt: float) -> void:
	if _kb_vel.length_squared() <= 1.0:
		return
	var step_v := _kb_vel * fdt
	for d in [Vector2(step_v.x, 0.0), Vector2(0.0, step_v.y)]:
		if mount.world.is_circle_walkable(position + d, 7.0):
			position += d
	_kb_vel = _kb_vel.move_toward(Vector2.ZERO, 500.0 * fdt)

func _physics_process(dt: float) -> void:
	if TimeManager.paused or GameManager.ui_modal_open or not GameManager.in_game:
		return
	var fdt := minf(dt, 0.05)
	if _dying > 0.0:
		_dying = maxf(0.0, _dying - dt)
		_jitter = maxf(0.0, _jitter - fdt)
		flash = maxf(0.0, flash - dt)
		elapsed += dt
		_slide_knockback(fdt)
		modulate.a = clampf(_dying / DEATH_DUR, 0.0, 1.0)
		queue_redraw()
		if _dying <= 0.0:
			hide()
			queue_free()
		return
	if hp<=0:
		return
	_jitter = maxf(0.0, _jitter - fdt)
	_slide_knockback(fdt)
	var hero=mount.world.player
	var dist:=position.distance_to(hero.position)
	delay-=dt
	slow-=dt
	flash=maxf(0.0, flash-dt)
	_cast_release = maxf(0.0, _cast_release - dt * 1.65)
	elapsed+=dt
	_squash_vel += (-_squash * 195.0 - _squash_vel * 16.0) * fdt
	_squash = clampf(_squash + _squash_vel * fdt, -0.18, 0.18)
	var moving := false
	if windup>0:
		windup-=dt
		if absf(target.x - position.x) > 2.0:
			_facing_x = lerpf(_facing_x, signf(target.x - position.x), 1.0 - exp(-8.0 * fdt))
		if windup<=0:
			_cast_release = 1.0
			_squash_vel = 2.6
			mount.world.spawn_hit_particles(target,tint,16)
			if hero.position.distance_to(target)<42+mount.level*6:
				hero.take_damage(9+mount.level*7,position.direction_to(hero.position))
			delay=1.85-mount.level*0.23
	elif delay<=0 and dist<175:
		target=hero.position
		_windup_total = maxf(0.45, 0.96 - mount.level * 0.12)
		windup = _windup_total
	elif dist>38:
		route_timer-=dt
		if route_timer<=0 or position.distance_to(next)<2:
			route_timer=0.22
			var path: Array=mount.paths.get_id_path(mount.world.world_to_tile(position),mount.world.world_to_tile(hero.position),true)
			next=mount.world.tile_to_world_center(path[1]) if path.size()>1 else hero.position
		var dir := position.direction_to(next)
		if absf(dir.x) > 0.12:
			_facing_x = lerpf(_facing_x, signf(dir.x), 1.0 - exp(-9.0 * fdt))
		var pos:=position.move_toward(next,(46+mount.level*13)*dt*(0.45 if slow>0 else 1.0))
		if mount.world.is_circle_walkable(pos,7):
			position=pos
			moving = true
			step += dt * (6.4 + mount.level * 1.1) * (0.45 if slow > 0 else 1.0)
	_move_blend = lerpf(_move_blend, 1.0 if moving else 0.0, 1.0 - exp(-9.0 * fdt))
	queue_redraw()

func _taper_branch(a: Vector2, b: Vector2, wa: float, wb: float, bark: Color, hi: Color, sh: Color) -> void:
	var d := b - a
	if d.length_squared() < 0.25:
		return
	var n := d.normalized().rotated(PI * 0.5)
	draw_colored_polygon(PackedVector2Array([
		a - n * (wa * 0.5 + 1.3), a + n * (wa * 0.5 + 1.3),
		b + n * (wb * 0.5 + 1.3), b - n * (wb * 0.5 + 1.3)
	]), OUTLINE)
	draw_colored_polygon(PackedVector2Array([
		a - n * (wa * 0.5), a + n * (wa * 0.5),
		b + n * (wb * 0.5), b - n * (wb * 0.5)
	]), Color.WHITE if flash > 0.0 else bark)
	if flash <= 0.0:
		draw_line(a - n * (wa * 0.28), b - n * (wb * 0.28), hi, 1.2)
		draw_line(a + n * (wa * 0.30), b + n * (wb * 0.30), sh, 1.0)

func _leaf_bough(center: Vector2, rad: float, ang: float, base_c: Color) -> void:
	# 有机尖叶簇（替代生硬圆球），由 3 枚叠层尖叶构成层次树冠
	var dark_c := base_c.darkened(0.45)
	var hi_c := base_c.lightened(0.42)
	for k: float in [-0.55, 0.0, 0.55]:
		var a: float = ang + k
		var dir := Vector2.from_angle(a)
		var perp := Vector2(-dir.y, dir.x)
		var lr := rad * (1.15 if k == 0.0 else 0.88)
		var tip := center + dir * lr
		var tail := center - dir * (lr * 0.32)
		var pts := PackedVector2Array([
			tail,
			center + perp * (lr * 0.44),
			tip,
			center - perp * (lr * 0.44)
		])
		draw_colored_polygon(pts, dark_c)
		var in_pts := PackedVector2Array([
			tail.lerp(center, 0.2),
			center + perp * (lr * 0.32) + Vector2(0.0, -1.2),
			tip.lerp(center, 0.14) + Vector2(0.0, -1.4),
			center - perp * (lr * 0.32) + Vector2(0.0, -1.2)
		])
		draw_colored_polygon(in_pts, base_c)
		draw_line(center + Vector2(-1.0, -2.0), tip.lerp(center, 0.35) + Vector2(-1.0, -2.0), hi_c, 1.5)

func _draw() -> void:
	var bark := Color("#45274f") if mount.level == 1 else Color("#30153c")
	var bark_mid := Color("#6b406e") if mount.level == 1 else Color("#522660")
	var bark_hi := Color("#9d729b") if mount.level == 1 else Color("#804e91")
	var glow := Color("#fff094") if mount.level == 1 else Color("#ff8cf7")
	var vine_c := Color("#65477d") if mount.level == 1 else Color("#472363")
	var moss_c := Color("#8869ad") if mount.level == 1 else Color("#6e3694")

	var cast_u := _ease_out_cubic(1.0 - clampf(windup / maxf(_windup_total, 0.01), 0.0, 1.0)) if windup > 0.0 else 0.0
	var rel_push := 0.0
	if _cast_release > 0.65:
		rel_push = _ease_out_cubic((1.0 - _cast_release) / 0.35)
	elif _cast_release > 0.0:
		rel_push = 1.0 - _ease_in_out_cubic((0.65 - _cast_release) / 0.65)

	var mb := _move_blend
	var walk_s := sin(step) * mb
	var walk_c := cos(step) * mb
	var sway := sin(elapsed * 2.2)
	var face_s := 1.0 if _facing_x >= 0.0 else -1.0

	# 双环施法预警法阵 + 释放灵能波纹
	if windup > 0.0:
		var p := target - position
		var r: float = 42 + mount.level * 6
		draw_circle(p, r, Color(tint.r, tint.g, tint.b, 0.20 + cast_u * 0.16))
		draw_arc(p, r, 0.0, TAU, 36, tint.lightened(0.35), 2.3)
		draw_arc(p, lerpf(r, 8.0, cast_u), 0.0, TAU, 26, glow, 1.6)
		for i in range(8):
			var ang := float(i) * TAU / 8.0 + elapsed * 1.5
			var v := Vector2.RIGHT.rotated(ang)
			draw_line(p + v * r, p + v * lerpf(r, 10.0, cast_u), Color(1.0, 0.88, 1.0, 0.8), 2.0)
	elif _cast_release > 0.25:
		var p := target - position
		var t_rel := clampf((1.0 - _cast_release) / 0.75, 0.0, 1.0)
		var r_burst := lerpf(10.0, float(42 + mount.level * 6), _ease_out_cubic(t_rel))
		draw_arc(p, r_burst, 0.0, TAU, 32, Color(glow.r, glow.g, glow.b, (1.0 - t_rel) * 0.85), 3.0 * (1.0 - t_rel))

	# 地面阴影
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.34))
	draw_circle(Vector2.ZERO, 21.0, Color(0.08, 0.02, 0.14, 0.44))
	draw_set_transform(Vector2.ZERO)

	var sx := 1.0 - _squash * 0.48
	var sy := 1.0 + _squash * 0.56
	var death_u := (1.0 - _dying / DEATH_DUR) if _dying > 0.0 else 0.0
	var jit_x := sin(_jitter * 92.0) * 2.8 * (_jitter / 0.14) if _jitter > 0.0 else 0.0
	var death_off := Vector2(jit_x + _hit_dir.x * 6.0 * death_u, death_u * death_u * 14.0)
	var bob := -absf(walk_s) * 2.1 + sway * 1.5 - cast_u * 3.8 + rel_push * 2.2
	draw_set_transform(death_off, (1.0 if _hit_dir.x >= 0.0 else -1.0) * 0.32 * death_u, Vector2(sx * (1.0 - death_u * 0.16), sy * (1.0 - death_u * 0.28)))

	# 1. 多关节古树根腿（远侧先绘，含膝弯苔藓与张开抓地爪根）
	for order: int in [0, 1]:
		var side: float = -face_s if order == 0 else face_s
		var is_far: bool = (order == 0)
		var lp := step + (0.0 if side > 0.0 else PI)
		var lift := maxf(0.0, cos(lp)) * 4.8 * mb
		var stride := sin(lp) * 6.8 * mb
		var hip := Vector2(side * 6.0, -15.5 + bob * 0.65)
		var foot := Vector2(side * 9.5 + stride * 0.68, -1.0 - lift)
		var knee := hip.lerp(foot, 0.48) + Vector2(face_s * (2.6 + lift * 0.35) + side * 1.4, -lift * 0.3)
		var lc := bark.darkened(0.2 if is_far else 0.0)
		var lm := bark_mid.darkened(0.2 if is_far else 0.0)
		_taper_branch(hip, knee, 6.8, 5.2, lc, bark_hi, OUTLINE)
		_taper_branch(knee, foot, 5.2, 3.8, lm, bark_hi, OUTLINE)
		# 分叉爪根
		for t_ang: float in [-0.35, 0.25]:
			var toe := foot + Vector2(side * 5.2 * cos(t_ang) + face_s * 1.5, 2.2 + sin(t_ang) * 2.0)
			draw_line(foot, toe, OUTLINE, 3.6)
			draw_line(foot, toe, lc, 1.7)

	var waist := death_off + Vector2(face_s * rel_push * 2.0, -17.5 + bob)
	var torso_tilt := sway * 0.035 + walk_s * 0.042 + face_s * (0.06 * mb - 0.14 * cast_u + 0.16 * rel_push) + (1.0 if _hit_dir.x >= 0.0 else -1.0) * 0.38 * death_u
	draw_set_transform(waist, torso_tilt, Vector2(sx * (1.0 - death_u * 0.18), sy * (1.0 - death_u * 0.28)))

	# 2. 多股滞后波浪藤蔓披风（末端垂挂发光灵蕾）
	for k in range(-2, 3):
		var vx := float(k) * 4.8
		var v_wave := sin(elapsed * 3.0 - float(k) * 0.75) * (2.6 + mb * 2.8 + cast_u * 2.2)
		var mid_v := Vector2(vx + v_wave * 0.45 - face_s * mb * 1.4, 2.0)
		var tip_v := Vector2(vx + v_wave * 1.15 - face_s * (mb * 3.8 + cast_u * 2.0), 13.5 - cast_u * 2.5)
		var v_pts := PackedVector2Array([Vector2(vx, -12.5), mid_v, tip_v])
		draw_polyline(v_pts, OUTLINE, 4.0)
		draw_polyline(v_pts, vine_c, 2.1)
		if k % 2 == 0:
			draw_circle(tip_v, 2.2, tint)
			draw_circle(tip_v, 1.1, glow)

	# 3. 拟人化收腰阔肩扭曲树干躯体 + 发光灵木脉络与树心
	var torso := PackedVector2Array([
		Vector2(-13.2, -19.2), Vector2(13.2, -19.2),
		Vector2(9.0, -5.0), Vector2(7.6, 3.8),
		Vector2(0.0, 6.0), Vector2(-7.6, 3.8), Vector2(-9.0, -5.0)
	])
	draw_colored_polygon(torso, OUTLINE)
	var torso_in := PackedVector2Array([
		Vector2(-11.2, -17.4), Vector2(11.2, -17.4),
		Vector2(7.2, -4.8), Vector2(5.8, 2.4),
		Vector2(0.0, 4.2), Vector2(-5.8, 2.4), Vector2(-7.2, -4.8)
	])
	draw_colored_polygon(torso_in, Color.WHITE if flash > 0.0 else bark_mid)
	if flash <= 0.0:
		# 弯曲木纹与发光灵脉
		for gx: float in [-4.8, 4.8]:
			draw_polyline(PackedVector2Array([Vector2(gx * 1.35, -16.0), Vector2(gx * 0.85, -7.0), Vector2(gx * 0.95, 1.8)]), bark, 1.5)
		var vein_a := 0.45 + 0.35 * sin(elapsed * 4.0) + cast_u * 0.45
		for s: float in [-1.0, 1.0]:
			draw_polyline(PackedVector2Array([Vector2(0.0, -9.0), Vector2(s * 5.0, -13.5), Vector2(s * 10.0, -16.2)]), Color(glow.r, glow.g, glow.b, minf(1.0, vein_a)), 1.2)
		# 树心灵腔
		var heart_p := 1.0 + sin(elapsed * (9.0 if windup > 0.0 else 3.4)) * 0.18 + cast_u * 0.40
		draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, -14.5), Vector2(4.4, -9.2), Vector2(0.0, -4.2), Vector2(-4.4, -9.2)
		]), OUTLINE)
		draw_circle(Vector2(0.0, -9.4), 4.6 * heart_p, Color(tint.r, tint.g, tint.b, 0.34))
		draw_circle(Vector2(0.0, -9.4), 2.7 * heart_p, tint.lightened(0.3))
		draw_circle(Vector2(0.0, -9.4), 1.4 * heart_p, glow)
		# 苔藓领饰
		draw_polyline(PackedVector2Array([Vector2(-10.0, -17.0), Vector2(-4.0, -15.0), Vector2(0.0, -16.2), Vector2(4.0, -15.0), Vector2(10.0, -17.0)]), moss_c, 3.0)

	# 4. 两节式修长枝干臂 + 曲爪（走路对侧轻摆，施法丝滑举臂聚灵 -> 前推释放）
	for side: float in [-1.0, 1.0]:
		var sh := Vector2(side * 12.6, -16.2)
		var contra: float = walk_c * 0.24 * side
		var rest_ang: float = 0.72 + sin(elapsed * 2.5 + side) * 0.10 + contra
		var arm_ang: float = rest_ang
		if windup > 0.0:
			arm_ang = lerpf(rest_ang, -1.18, cast_u)
		elif _cast_release > 0.0:
			arm_ang = lerpf(rest_ang, 0.15, rel_push)
		var el := sh + Vector2(side * cos(arm_ang) * 12.0, sin(arm_ang) * 12.0)
		var f_ang: float = arm_ang - 0.55 - cast_u * 0.35 + rel_push * 0.55
		var wrist := el + Vector2(side * cos(f_ang) * 10.5, sin(f_ang) * 10.5)
		_taper_branch(sh, el, 5.8, 4.4, bark, bark_hi, OUTLINE)
		_taper_branch(el, wrist, 4.4, 3.0, bark_mid, bark_hi, OUTLINE)
		# 肘部灵叶袖饰
		_leaf_bough(el + Vector2(0.0, -1.5), 5.2, (-0.6 if side > 0.0 else PI + 0.6), tint)
		# 三根弯曲木爪
		var base_claw := (wrist - el).angle()
		for f: float in [-0.46, 0.0, 0.46]:
			var fang: float = base_claw + f
			var mid_c := wrist + Vector2.from_angle(fang) * 4.5
			var tip_c := mid_c + Vector2.from_angle(fang + side * 0.28) * 4.2
			draw_polyline(PackedVector2Array([wrist, mid_c, tip_c]), OUTLINE, 3.0)
			draw_polyline(PackedVector2Array([wrist, mid_c, tip_c]), bark_hi if flash <= 0.0 else Color.WHITE, 1.3)
		# 施法蓄灵旋涡光球
		if windup > 0.0:
			var orb_p := wrist + Vector2(0.0, -5.0)
			var orb_r := 2.4 + cast_u * 3.0
			draw_circle(orb_p, orb_r * 1.6, Color(tint.r, tint.g, tint.b, 0.42))
			draw_circle(orb_p, orb_r, glow)

	# 5. 精雕树灵面具 + 分叉鹿角枝冠 + 有机叠层尖叶树冠
	var head := Vector2(face_s * (0.9 + rel_push * 1.4), -25.2 + sway * 0.75 - cast_u * 1.5)
	for side: float in [-1.0, 1.0]:
		var a0 := head + Vector2(side * 6.0, -4.5)
		var a1 := head + Vector2(side * 14.5, -13.5)
		var a2 := head + Vector2(side * 19.5, -23.5)
		_taper_branch(a0, a1, 4.2, 2.8, bark, bark_hi, OUTLINE)
		_taper_branch(a1, a2, 2.8, 1.6, bark_mid, bark_hi, OUTLINE)
		var fork_tip := a1 + Vector2(side * 7.2, -3.5)
		_taper_branch(a1, fork_tip, 2.4, 1.3, bark_mid, bark_hi, OUTLINE)
		draw_circle(fork_tip, 2.0, tint)
		draw_circle(fork_tip, 1.0, glow)

	# 雕琢灵木面容
	var mask := PackedVector2Array([
		head + Vector2(-9.2, -8.5), head + Vector2(9.2, -8.5),
		head + Vector2(10.0, 1.2), head + Vector2(5.4, 8.0),
		head + Vector2(0.0, 9.8), head + Vector2(-5.4, 8.0), head + Vector2(-10.0, 1.2)
	])
	draw_colored_polygon(mask, OUTLINE)
	var mask_in := PackedVector2Array([
		head + Vector2(-7.6, -7.0), head + Vector2(7.6, -7.0),
		head + Vector2(8.2, 1.0), head + Vector2(4.2, 6.4),
		head + Vector2(0.0, 8.0), head + Vector2(-4.2, 6.4), head + Vector2(-8.2, 1.0)
	])
	draw_colored_polygon(mask_in, Color.WHITE if flash > 0.0 else bark_mid)
	# 发光新月双眸 + 柔光晕
	for side: float in [-1.0, 1.0]:
		var ec := head + Vector2(side * 4.2, -0.8)
		draw_circle(ec, 3.6, Color(glow.r, glow.g, glow.b, 0.30))
		draw_colored_polygon(PackedVector2Array([
			head + Vector2(side * 6.8, -3.0), head + Vector2(side * 1.6, -0.5),
			head + Vector2(side * 3.0, 2.1), head + Vector2(side * 6.8, -0.5)
		]), glow)
	# 雕裂木口（施法张口发光）
	var mouth_open := 1.0 + cast_u * 2.5 + rel_push * 1.8
	draw_colored_polygon(PackedVector2Array([
		head + Vector2(-4.4, 3.8), head + Vector2(-1.6, 2.8), head + Vector2(0.0, 4.0),
		head + Vector2(1.6, 2.8), head + Vector2(4.4, 3.8),
		head + Vector2(2.2, 4.6 + mouth_open), head + Vector2(-2.2, 4.6 + mouth_open)
	]), glow if windup > 0.0 else OUTLINE)

	# 有机叠层尖叶冠（7 簇定向叶簇 + 垂坠灯笼花蕾）
	for i in range(7):
		var fi := float(i) - 3.0
		var leaf_sway := sin(elapsed * 2.6 + float(i) * 0.7) * 1.8
		var lp := head + Vector2(fi * 6.2 + leaf_sway, -12.5 + absf(fi) * 2.8)
		var l_ang := -PI * 0.5 + fi * 0.24 + sin(elapsed * 2.2 + float(i)) * 0.08
		_leaf_bough(lp, 10.5 - absf(fi) * 0.7, l_ang, tint)
	# 冠间环绕萤火孢子
	for f in range(4):
		var fa := elapsed * 1.7 + float(f) * TAU / 4.0
		var fp := head + Vector2(cos(fa) * 24.0, -7.5 + sin(fa * 1.4) * 8.0)
		draw_circle(fp, 2.5, Color(glow.r, glow.g, glow.b, 0.42))
		draw_circle(fp, 1.2, glow)

	draw_set_transform(Vector2.ZERO)
	if _dying > 0.0:
		var du := 1.0 - _dying / DEATH_DUR
		for k in range(8):
			var ka := elapsed * 4.2 + float(k) * TAU / 8.0
			var rad := 10.0 + du * (22.0 + float(k % 3) * 6.0)
			var lp := Vector2(cos(ka) * rad, -22.0 - du * 28.0 + sin(ka * 1.5) * 6.0)
			_leaf_bough(lp, (6.0 - float(k % 2) * 1.4) * (1.0 - du * 0.35), ka, tint)
	elif hp > 0:
		draw_rect(Rect2(-22,-70,44,5),Color("#241531"))
		draw_rect(Rect2(-21,-69,42.0*hp/max_hp,3),tint)
