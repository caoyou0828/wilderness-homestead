extends Node2D
## 山道专属。循路接近，锁定方向后短扑或冲撞，碰到坡沿立即停下。
const AnimalPainter := preload("res://scenes/entities/animal_motion_painter.gd")
const DEATH_DUR := 0.32
var mountain
var slot: String
var creature_id: String
var display_name: String
var behavior:="hostile"
var slow:=0.0
var hp: int
var max_hp: int
var attack: int
var speed: float
var heavy: bool
var home: Vector2
var target: Vector2
var direction:=Vector2.RIGHT
var chasing:=false
var timer:=0.0
var move_action := preload("res://scenes/entities/wild_attack.gd").new()
const AttackArt := preload("res://scenes/entities/wild_attack_art.gd")
var mirror := false
var windup: float:
	get: return maxf(0.0, float(move_action.move.wind) - move_action.elapsed) if move_action.phase == "windup" else 0.0
var combat_tip: String:
	get:
		if stun > 0.0:
			return "眩晕中，反击有额外伤害"
		return "横移避开冲锋，诱它撞树" if heavy else "向侧后方躲开落地扑咬"
var rest:=0.0
var flash:=0.0
var cycle:=0.0
var _move_blend:=0.0
var _facing_x:=1.0
var _squash:=0.0
var _squash_vel:=0.0
var stun:=0.0
var _kb_vel:=Vector2.ZERO
var _jitter:=0.0
var _dying:=0.0
var _hit_dir:=Vector2.RIGHT

func setup(m,key: String,spawn: Vector2,rank: int) -> void:
	mountain=m
	slot=key
	home=spawn
	position=home
	target=home
	heavy=m.level==2 and rank%2==0
	creature_id="crag_tusk" if heavy else "mist_wolf"
	display_name="赤脊岩獠" if heavy else "岚影狼"
	max_hp=42+rank*11+(8 if heavy else 0)
	hp=int(m.state.animals.get(key,max_hp))
	attack=7+rank*2+(1 if heavy else 0)
	speed=71.0+rank*4.0-(18 if heavy else 0)
	add_to_group("creatures")
	add_to_group("expedition_creatures")

func take_damage(amount: int, dir: Vector2, tool: String = "") -> void:
	if hp<=0:
		return
	var crit := stun > 0.0
	if crit:
		amount = maxi(1, roundi(float(amount) * 1.35))
	hp=maxi(0,hp-amount)
	mountain.state.animals[slot]=hp
	chasing=true
	flash=.14
	_jitter=.14
	_squash_vel = clampf(_squash_vel - 2.4, -4.5, 4.5)
	if dir.length_squared() > 0.001:
		_hit_dir = dir.normalized()
		_kb_vel = _hit_dir * (128.0 if (crit or tool in ["arrow_power", "spear"]) else 98.0)
	if move_action.busy():
		if move_action.phase == "windup" or tool == "arrow_power":
			move_action.cancel()
			rest = 0.95
		else:
			_kb_vel = Vector2.ZERO
	SfxManager.play_hit(tool)
	var msg := ("破绽 -%d" % amount) if crit else ("-%d" % amount)
	EventBus.floating_text_requested.emit(position-Vector2(0,34), msg, Color("#ffe066") if crit else Color("#ffcf96"))
	if hp==0:
		remove_from_group("creatures")
		mountain.patrols.erase(self)
		move_action.cancel()
		stun = 0.0
		_dying = DEATH_DUR
		SfxManager.play("enemy_shatter", 0.08, -2.0)
		mountain.state.animals[slot+"_day"]=TimeManager.day
		mountain.world.spawn_hit_particles(position,Color("#e28e59") if heavy else Color("#87deed"),16)
		mountain.world.spawn_dropped_item(position,"tusk" if heavy else "fang",1)
		mountain.world.spawn_dropped_item(position,"raw_meat",1)
	queue_redraw()

func _advance(step: Vector2) -> bool:
	var parts:=maxi(1,ceili(step.length()/5.0))
	for i in parts:
		var point:=position+step/parts
		if not mountain.world.is_circle_walkable(point,8.0):
			return false
		position=point
	return true

# 预警沿实际冲撞路线取样，遇到松树、封印或坡沿即截断。
func _charge_line(aim: Vector2) -> Vector2:
	var length:=148 if heavy else 77
	for i in range(4,length+1,4):
		if not mountain.world.is_circle_walkable(position+aim*i,8):
			return aim*(i-4)
	return aim*length

func _physics_process(dt: float) -> void:
	if not GameManager.in_game or GameManager.ui_modal_open or TimeManager.paused:
		return
	var fdt := minf(dt, 0.05)
	if _dying > 0.0:
		_dying = maxf(0.0, _dying - dt)
		_jitter = maxf(0.0, _jitter - fdt)
		flash = maxf(0.0, flash - dt)
		if _kb_vel.length_squared() > 1.0:
			_advance(_kb_vel * fdt)
			_kb_vel = _kb_vel.move_toward(Vector2.ZERO, 560.0 * fdt)
		modulate.a = clampf(_dying / DEATH_DUR, 0.0, 1.0)
		queue_redraw()
		if _dying <= 0.0:
			hide()
			queue_free()
		return
	if hp<=0:
		return
	_jitter = maxf(0.0, _jitter - fdt)
	if _kb_vel.length_squared() > 1.0:
		_advance(_kb_vel * fdt)
		_kb_vel = _kb_vel.move_toward(Vector2.ZERO, 560.0 * fdt)
	var hero=mountain.world.player
	var dist:=position.distance_to(hero.position)
	var leash:=position.distance_to(home)
	if dist>530 and leash<2 and stun<=0.0:
		return
	flash=maxf(0.0, flash-dt)
	slow=maxf(0.0, slow-dt)
	timer-=dt
	rest-=dt
	_squash_vel += (-_squash * 230.0 - _squash_vel * 18.0) * fdt
	_squash = clampf(_squash + _squash_vel * fdt, -0.18, 0.18)
	if stun > 0.0:
		stun = maxf(0.0, stun - dt)
		_move_blend = lerpf(_move_blend, 0.0, 1.0 - exp(-12.0 * fdt))
		cycle += dt * 3.0
		queue_redraw()
		return
	var moving := false
	if move_action.busy():
		var was_striking := move_action.phase == "strike"
		move_action.advance(self, mountain.world, dt)
		_move_blend = 0.0
		if was_striking and move_action.phase == "recover" and move_action.crashed:
			if mountain.crash_tree_near(position + direction * 17.0, direction):
				SfxManager.play("chop", 0.08, -2.5)
			move_action.cancel()
			stun = 1.2
			rest = 0.65
			_kb_vel = -direction * 118.0
			_squash_vel = -3.4
			EventBus.floating_text_requested.emit(position - Vector2(0, 42), "撞击眩晕!", Color("#ffe066"))
		elif not move_action.busy():
			rest = 0.45
			timer = 0
		queue_redraw()
		return
	if dist<232 and leash<320:
		chasing=true
	if dist>420 or leash>380:
		chasing=false
	if not chasing and leash<2:
		_move_blend = lerpf(_move_blend, 0.0, 1.0 - exp(-9.0 * fdt))
		cycle += dt * 2.2
		queue_redraw()
		return
	if rest>0.55:
		_move_blend = lerpf(_move_blend, 0.0, 1.0 - exp(-9.0 * fdt))
		queue_redraw()
		return
	var goal: Vector2=hero.position if chasing else home
	if chasing and dist<(125 if heavy else 70) and rest<=0:
		var aim := position.direction_to(goal) if dist > 0.1 else Vector2.RIGHT
		var route := _charge_line(aim)
		var kind := "rock_boar" if heavy else "wolf"
		if route.length() + 15.0 >= dist and _kb_vel.length() < 4.0 and move_action.begin(self, mountain.world, kind, hero, attack):
			direction = move_action.direction
			_facing_x = -1.0 if mirror else 1.0
			if heavy:
				move_action.destination = global_position + route
				move_action.clipped = route.length() < 147.5
			queue_redraw()
			return
	if timer<=0 or position.distance_to(target)<2:
		var w=mountain.world
		var path: Array=mountain.paths.get_id_path(w.world_to_tile(position),w.world_to_tile(goal),true)
		target=w.tile_to_world_center(path[1]) if path.size()>1 else goal
		timer=.28
	direction=position.direction_to(target)
	if absf(direction.x) > 0.08:
		_facing_x = lerpf(_facing_x, signf(direction.x), 1.0 - exp(-10.0 * fdt))
	moving = _advance(direction*minf(position.distance_to(target),speed*dt*(.45 if slow>0 else 1.0)))
	if moving:
		cycle+=dt*(11.5 if not heavy else 9.0)*(0.45 if slow>0 else 1.0)
	_move_blend = lerpf(_move_blend, 1.0 if moving else 0.0, 1.0 - exp(-11.0 * fdt))
	queue_redraw()

func _draw() -> void:
	var tint:=Color("#ff8659") if heavy else Color("#85ecff")
	if move_action.busy():
		var tone := Color("#ff9975") if heavy else Color("#92c7ff")
		AttackArt.draw(self, move_action, Vector2.ZERO, Color("#ff6754") if flash > 0.0 else tone, tint)
		if hp > 0:
			draw_rect(Rect2(-16,-55,32,5),Color("#2a192a"))
			draw_rect(Rect2(-15,-54,30.*hp/max_hp,3),tint)
		return
	draw_set_transform(Vector2.ZERO,0,Vector2(1,.32))
	draw_circle(Vector2.ZERO,19,Color("#17203275"))
	var s:=1.25 if heavy else 1.13
	var death_u := (1.0 - _dying / DEATH_DUR) if _dying > 0.0 else 0.0
	var jit_x := sin(_jitter * 94.0) * 2.6 * (_jitter / 0.14) if _jitter > 0.0 else 0.0
	var stun_sway := sin(cycle * 3.4) * 0.09 if stun > 0.0 else 0.0
	var face_s := -s if _facing_x < 0.0 else s
	var sq_x := face_s * (1.0 - _squash * 0.5) * (1.0 - death_u * 0.18)
	var sq_y := s * (1.0 + _squash * 0.6) * (1.0 - death_u * 0.25)
	var lean := stun_sway + (1.0 if _hit_dir.x >= 0.0 else -1.0) * 0.48 * death_u
	var body_off := Vector2(jit_x + _hit_dir.x * 9.0 * death_u, death_u * death_u * 10.0)
	draw_set_transform(body_off, lean, Vector2(sq_x, sq_y))
	var kind:="oak_boar" if heavy else "wolf"
	var color:=Color("#ff9975") if heavy else Color("#92c7ff")
	var rb := 1.0 if chasing else 0.0
	AnimalPainter.draw_animal(self, kind, cycle, _move_blend, rb, false, false, Color("#ff6754") if flash > 0.0 else color)
	for i in 4:
		var spike_bob := sin(cycle - float(i) * 0.5) * 1.1 * _move_blend
		var a:=Vector2(i*5-13,-17 + spike_bob)
		draw_colored_polygon(PackedVector2Array([a,a+Vector2(-5,-9-i),a+Vector2(6,0)]),Color("#1b1329"))
		draw_colored_polygon(PackedVector2Array([a+Vector2(0.5,-0.5),a+Vector2(-4,-7.5-i),a+Vector2(4.5,-0.5)]),tint.darkened(.26))
		draw_line(a+Vector2(-4.5,-8.5-i),a+Vector2(4.5,-1),tint.lightened(0.2),1.5)
	draw_set_transform(Vector2.ZERO)
	if stun > 0.0 and _dying <= 0.0:
		var halo := Vector2(0.0, -34.0)
		draw_set_transform(halo, 0.0, Vector2(1.0, 0.42))
		draw_arc(Vector2.ZERO, 11.5, 0.0, TAU, 18, Color(1.0, 0.90, 0.42, 0.55), 1.3)
		draw_set_transform(Vector2.ZERO)
		for k in range(3):
			var sa := cycle * 3.2 + float(k) * TAU / 3.0
			var sp := halo + Vector2(cos(sa) * 11.5, sin(sa) * 4.8)
			draw_line(sp - Vector2(2.6, 0), sp + Vector2(2.6, 0), Color("#fff59d"), 1.6)
			draw_line(sp - Vector2(0, 2.6), sp + Vector2(0, 2.6), Color("#ffd54f"), 1.6)
	if (chasing or hp<max_hp) and hp>0:
		draw_rect(Rect2(-16,-43,32,5),Color("#2a192a"))
		draw_rect(Rect2(-15,-42,30.*hp/max_hp,3),tint)
