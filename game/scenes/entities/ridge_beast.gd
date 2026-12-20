extends Node2D
## 山道专属。循路接近，锁定方向后短扑或冲撞，碰到坡沿立即停下。
const AnimalPainter := preload("res://scenes/entities/animal_motion_painter.gd")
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
var windup:=0.0
var _windup_total:=0.74
var rush:=0.0
var warning:=Vector2.ZERO
var rest:=0.0
var flash:=0.0
var cycle:=0.0
var _move_blend:=0.0
var _facing_x:=1.0
var _squash:=0.0
var _squash_vel:=0.0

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

func take_damage(amount: int,_dir: Vector2,_tool: String="") -> void:
	if hp<=0:
		return
	hp=maxi(0,hp-amount)
	mountain.state.animals[slot]=hp
	chasing=true
	flash=.14
	_squash_vel = clampf(_squash_vel - 2.4, -4.5, 4.5)
	EventBus.floating_text_requested.emit(position-Vector2(0,34),"-%d"%amount,Color("#ffcf96"))
	if hp==0:
		mountain.state.animals[slot+"_day"]=TimeManager.day
		mountain.world.spawn_hit_particles(position,Color("#e28e59") if heavy else Color("#87deed"),14)
		mountain.world.spawn_dropped_item(position,"tusk" if heavy else "fang",1)
		mountain.world.spawn_dropped_item(position,"raw_meat",1)
		hide()
		queue_free()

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
	if not GameManager.in_game or GameManager.ui_modal_open or TimeManager.paused or hp<=0:
		return
	var fdt := minf(dt, 0.05)
	var hero=mountain.world.player
	var dist:=position.distance_to(hero.position)
	var leash:=position.distance_to(home)
	if dist>530 and leash<2:
		return
	flash=maxf(0.0, flash-dt)
	slow=maxf(0.0, slow-dt)
	timer-=dt
	rest-=dt
	_squash_vel += (-_squash * 230.0 - _squash_vel * 18.0) * fdt
	_squash = clampf(_squash + _squash_vel * fdt, -0.18, 0.18)
	var moving := false
	if windup>0:
		windup-=dt
		_move_blend = lerpf(_move_blend, 0.0, 1.0 - exp(-12.0 * fdt))
		if windup<=0:
			rush=.44 if heavy else .27
			_squash_vel = 2.8
		queue_redraw()
		return
	if rush>0:
		var step:=direction*minf(rush,dt)*(336.0 if heavy else 285.0)
		rush-=dt
		cycle+=dt*18.0
		moving = _advance(step)
		if not moving:
			rush=0
			_squash_vel = -2.8
		if position.distance_to(hero.position)<33:
			rush=0
			_squash_vel = -2.6
			hero.take_damage(attack,direction*(1.6 if heavy else .85))
		if rush<=0:
			rest=1.35 if heavy else 1.0
			timer=0
		_move_blend = lerpf(_move_blend, 1.0 if moving else 0.0, 1.0 - exp(-14.0 * fdt))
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
		var aim:=position.direction_to(goal)
		warning=_charge_line(aim)
		if warning.length()+15>=dist:
			direction=aim
			if absf(aim.x) > 0.08:
				_facing_x = signf(aim.x)
			_windup_total = .74 if heavy else .46
			windup=_windup_total
			_squash_vel = -1.8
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
	var windup_u := (1.0 - clampf(windup / maxf(_windup_total, 0.01), 0.0, 1.0)) if windup > 0.0 else 0.0
	var rush_u := clampf(rush * 4.0, 0.0, 1.0)
	if windup>0:
		var end:=warning
		draw_line(Vector2.ZERO,end,Color(1,.24,.1,.26 + windup_u * 0.16),22)
		draw_line(Vector2.ZERO,end,Color("#ffb067"),2)
		draw_arc(end,8 + (1.0 - windup_u) * 5.0,0,TAU,16,Color("#ff915b"),2)
	draw_set_transform(Vector2.ZERO,0,Vector2(1,.32))
	draw_circle(Vector2.ZERO,19,Color("#17203275"))
	var s:=1.25 if heavy else 1.13
	var face_s := -s if _facing_x < 0.0 else s
	var sq_x := face_s * (1.0 - _squash * 0.5)
	var sq_y := s * (1.0 + _squash * 0.6)
	var lean := 0.0
	draw_set_transform(Vector2.ZERO, lean, Vector2(sq_x, sq_y))
	var kind:="oak_boar" if heavy else "wolf"
	var color:=Color("#ff9975") if heavy else Color("#92c7ff")
	var rb := 1.0 if (rush > 0.0 or chasing) else 0.0
	AnimalPainter.draw_animal(
		self,
		kind,
		cycle,
		_move_blend,
		rb,
		false,
		false,
		Color("#ff6754") if flash > 0.0 else color,
		windup_u,
		rush_u
	)
	for i in 4:
		var spike_bob := sin(cycle - float(i) * 0.5) * 1.1 * _move_blend
		var a:=Vector2(i*5-13,-17 + spike_bob)
		draw_colored_polygon(PackedVector2Array([a,a+Vector2(-5,-9-i),a+Vector2(6,0)]),Color("#1b1329"))
		draw_colored_polygon(PackedVector2Array([a+Vector2(0.5,-0.5),a+Vector2(-4,-7.5-i),a+Vector2(4.5,-0.5)]),tint.darkened(.26))
		draw_line(a+Vector2(-4.5,-8.5-i),a+Vector2(4.5,-1),tint.lightened(0.2),1.5)
	draw_set_transform(Vector2.ZERO)
	if chasing or hp<max_hp:
		draw_rect(Rect2(-16,-43,32,5),Color("#2a192a"))
		draw_rect(Rect2(-15,-42,30.*hp/max_hp,3),tint)
