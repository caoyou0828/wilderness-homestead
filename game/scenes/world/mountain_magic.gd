extends Node2D
## 独立于山道和地表两个实体层，换场时保留法阵和雾气。
enum Phase { IDLE, CHARM, UPGRADE, WARP }
const SPEECH := "我感受到一股神奇的力量，现在可以快速上下山了"
const UPGRADED := "魔法升级了！现在可以直达山顶了。"
const LILAC := Color("#f1baff")
const GOLD := Color("#ffe9a9")
const IMPACT := 1.38
const TRANSFER := 1.06
const DURATION := 1.89
var mountain
var rank:=0
var drop:=Vector2.ZERO
var phase:=Phase.IDLE
var elapsed:=0.0
var origin:=Vector2.ZERO
var destination:=0
var ring:=Node2D.new()
var mist:=ColorRect.new()
var caption:=Label.new()
var words_left:=0.0

func _ready() -> void:
	z_index=24
	var ink:=CanvasItemMaterial.new()
	ink.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material=ink
	ring.material=ink
	ring.z_as_relative=false
	ring.z_index=-1
	ring.draw.connect(_circle)
	add_child(ring)
	mist.mouse_filter=Control.MOUSE_FILTER_IGNORE
	mist.size=Vector2.ONE*144
	mist.position=Vector2(-72,-115)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://scenes/world/warp_mist.gdshader")
	mist.material=mat
	mist.hide()
	add_child(mist)
	var overlay:=CanvasLayer.new()
	overlay.layer=12
	add_child(overlay)
	caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_color_override("font_color",Color("#fff1cf"))
	caption.add_theme_font_size_override("font_size",17)
	caption.add_theme_stylebox_override("normal",UIHelper.make_panel_style(Color("#301b42f5"),LILAC))
	caption.hide()
	overlay.add_child(caption)

func reset() -> void:
	_finish()
	words_left=0
	caption.hide()
	drop=Vector2.ZERO
	rank=0
	hide()

func restore(data: Dictionary) -> void:
	# 旧版没有护符字段，已通关的玩家保留原有传送能力。
	rank=int(data.get("magic_rank",2 if mountain.cleared(2) else 1 if mountain.cleared(1) else 0))
	var point: Array=data.get("charm",[0,0])
	drop=Vector2(point[0],point[1])

func pending() -> bool:
	return mountain.level==1 and rank==0 and drop!=Vector2.ZERO

func reward(at: Vector2) -> void:
	if mountain.level==1 and rank==0 and drop==Vector2.ZERO:
		drop=at
		elapsed=0
		SfxManager.play("chest_open")
		mountain._notice("浅紫树妖留下了一枚发光的护符。")
	elif mountain.level==2 and rank==1:
		_absorb(at,Phase.UPGRADE)

func collect() -> void:
	if pending() and phase==Phase.IDLE:
		_absorb(drop,Phase.CHARM)
		drop=Vector2.ZERO

func _absorb(at: Vector2,kind: Phase) -> void:
	origin=at
	rank=1 if kind==Phase.CHARM else 2
	_begin(kind)
	SfxManager.play("intro_chime")

func warp(to: int) -> void:
	if phase!=Phase.IDLE or GameManager.ui_modal_open or TimeManager.paused:
		return
	var area: int=mountain.level if to==0 else to
	if area<2 or area>mountain.highest_unlocked():
		return
	destination=to
	_begin(Phase.WARP)
	SfxManager.play("intro_dawn")

func _begin(kind: Phase) -> void:
	elapsed=0
	phase=kind
	caption.hide()
	words_left=0
	GameManager.ui_modal_open=true
	mountain.world.player.reset_motion()
	position=mountain.world.player.position
	show()
	queue_redraw()
	ring.queue_redraw()

func _finish() -> void:
	if phase!=Phase.IDLE:
		GameManager.ui_modal_open=false
	phase=Phase.IDLE
	elapsed=0
	mist.hide()
	ring.queue_redraw()
	queue_redraw()
	hide()

func _input(_event: InputEvent) -> void:
	if phase!=Phase.IDLE:
		get_viewport().set_input_as_handled()

func _say(message: String) -> void:
	caption.text=message
	caption.reset_size()
	caption.show()
	words_left=3.6
	_update_caption(0)

func _update_caption(dt: float) -> void:
	var hero=mountain.world.player
	words_left-=dt
	var screen: Vector2=hero.get_global_transform_with_canvas().origin
	var offset:=Vector2(caption.size.x*.5,caption.size.y+49*hero._camera.zoom.y)
	caption.position=(screen-offset).clamp(Vector2.ONE*8,get_viewport_rect().size-caption.size-Vector2.ONE*8)
	caption.modulate.a=clampf(words_left*3,0,1)
	caption.visible=words_left>0

func _process(dt: float) -> void:
	if not GameManager.in_game or not is_instance_valid(mountain.world.player) or TimeManager.paused:
		return
	var hero=mountain.world.player
	if words_left>0:
		_update_caption(dt)
	if phase==Phase.IDLE:
		visible=pending()
		if visible and not GameManager.ui_modal_open:
			elapsed+=dt
			position=drop
			queue_redraw()
			if elapsed>=.65 and drop.distance_to(hero.position)<=36:
				collect()
		return
	var before:=elapsed
	elapsed+=dt
	if phase==Phase.WARP:
		if before<TRANSFER and elapsed>=TRANSFER:
			mountain.complete_warp(destination)
			SfxManager.play("intro_chime")
		var veil:=smoothstep(.32,.94,elapsed)*(1.0-smoothstep(1.24,DURATION,elapsed))
		mist.visible=veil>0
		mist.material.set_shader_parameter("veil",veil)
		mist.material.set_shader_parameter("clock",elapsed)
		ring.queue_redraw()
		if elapsed>=DURATION:
			_finish()
	else:
		if before<IMPACT and elapsed>=IMPACT:
			SfxManager.play("intro_triumph")
			mountain.world.spawn_hit_particles(hero.position-Vector2(0,16),LILAC,18)
		if elapsed>=1.92:
			_say(SPEECH if phase==Phase.CHARM else UPGRADED)
			_finish()
			return
	position=hero.position
	queue_redraw()

func _circle() -> void:
	if phase!=Phase.WARP:
		return
	var k:=smoothstep(0,.39,elapsed)*(1.0-smoothstep(1.49,DURATION,elapsed))
	if k<.01:
		return
	ring.draw_set_transform(Vector2.ZERO,0,Vector2(k,k*.52))
	ring.draw_circle(Vector2.ZERO,56,Color(.29,.03,.58,.58))
	for r in [28,43,52]:
		ring.draw_arc(Vector2.ZERO,r,0,TAU,72,Color("#a449ff"),5)
		ring.draw_arc(Vector2.ZERO,r,0,TAU,72,LILAC,1.3)
	for i in 12:
		var v:=Vector2.RIGHT.rotated(i*TAU/12+elapsed*.7)
		ring.draw_line(v*44,v*51,GOLD,1.5)
		ring.draw_circle(v*52,2.3,Color.WHITE)
		if i%2==0:
			ring.draw_line(v*42,v.rotated(TAU/3)*42,LILAC,1.7)
			ring.draw_arc(v*36,4,elapsed,elapsed+TAU,4,GOLD,1.3)
		else:
			ring.draw_line(v*47,v*50+v.orthogonal()*4,GOLD,1.2)
	ring.draw_set_transform(Vector2.ZERO)

func _spark(at: Vector2,r: float,tint: Color) -> void:
	draw_circle(at,r*1.7,Color(tint,.17))
	draw_line(at-Vector2.UP*r,at+Vector2.UP*r,tint,1.4)
	draw_line(at-Vector2.RIGHT*r*.7,at+Vector2.RIGHT*r*.7,tint,1.4)

func _amulet(at: Vector2,s: float) -> void:
	if s<.01:
		return
	draw_set_transform(at,.14*sin(elapsed*5),Vector2.ONE*s)
	for r in [27,20,15]:
		draw_circle(Vector2.ZERO,r,Color(.65,.22,1,.16))
	draw_arc(Vector2(0,-10),4,0,TAU,12,GOLD,2)
	draw_colored_polygon(PackedVector2Array([Vector2(0,-10),Vector2(9,0),Vector2(0,12),Vector2(-9,0)]),Color("#501a85"))
	draw_polyline(PackedVector2Array([Vector2(0,-10),Vector2(9,0),Vector2(0,12),Vector2(-9,0),Vector2(0,-10)]),GOLD,2)
	draw_arc(Vector2.ZERO,6,0,TAU,4,LILAC,2)
	_spark(Vector2.ZERO,4,Color.WHITE)
	draw_set_transform(Vector2.ZERO)

func _flight(t: float) -> Vector2:
	var from:=origin-position-Vector2(0,13)
	var u:=smoothstep(.31,1.0,t)
	var peak:=from*.54+Vector2(19,-70)
	return from.lerp(peak,smoothstep(0,.54,t)).lerp(Vector2(0,-17),u)

func _draw() -> void:
	if phase==Phase.IDLE:
		if pending():
			var bounce:=sin(minf(elapsed/.46,1)*PI)*15
			_amulet(Vector2(0,-14-bounce+sin(elapsed*3)*2),1)
			for i in 5:
				_spark(Vector2.RIGHT.rotated(i*TAU/5+elapsed)*19-Vector2(0,14),2,GOLD)
		return
	if phase==Phase.WARP:
		var opacity:=smoothstep(0,.3,elapsed)*(1.-smoothstep(1.45,DURATION,elapsed))
		for i in 32:
			var f:=fposmod(elapsed*(.66+.04*(i%6))+i*.365,1.)
			var v:=Vector2.RIGHT.rotated(i*2.4+elapsed*.6)
			_spark(v*Vector2(48,22)-Vector2(0,75*f),2,Color(LILAC,opacity*sin(PI*f)))
		return
	var t:=elapsed/IMPACT
	if t<1.28:
		for i in range(29,-1,-1):
			var u:=t-i*.009
			if u<0 or u>1:
				continue
			var at:=_flight(u)
			var f:=1.-i/30.
			if phase==Phase.UPGRADE:
				at+=Vector2.from_angle(14*u)*sin(PI*u)*19
				draw_circle(at,10*f,Color(.44,.02,.92,.27))
				draw_circle(at,4*f,Color(.95,.63,1.,.9))
				if i%4==0:
					_spark(at+Vector2.from_angle(i*2.4+u*4)*(1.-f)*26,3*f,LILAC)
				if i==0:
					draw_circle(at,15,Color(.83,.44,1.,.35))
					draw_circle(at,6,Color.WHITE)
					_spark(at,12,Color("#fff1ff"))
			else:
				_spark(at+Vector2(8*sin(i*1.7),5*cos(i)),2*f,LILAC)
		if phase==Phase.CHARM:
			_amulet(_flight(t),(1.+.52*sin(PI*t))*(1.-smoothstep(.79,1.,t)))
	if elapsed>=IMPACT:
		var f:=clampf((elapsed-IMPACT)/.54,0,1)
		var chest:=Vector2(0,-17)
		draw_circle(chest,29*(1.-f),Color(.94,.76,1.,.8*(1.-f)))
		draw_arc(chest,48*sqrt(f),0,TAU,44,Color(LILAC,1.-f),2)
		for i in 14:
			_spark(chest+Vector2.from_angle(i*TAU/14)*f*58,4*(1.-f),GOLD)
