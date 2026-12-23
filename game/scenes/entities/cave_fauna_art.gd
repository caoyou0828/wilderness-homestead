extends RefCounted
## 四种洞穴生物与祭坛首领。受击、蓄力与冲锋沿用战斗脚本的时钟。
const INK := Color("#1d172b")
const IVORY := Color("#fff2cc")
const PLATE := Color("#57516f")
const STONE := Color("#8d7993")

static func warning(mob, beast, burst: int, erupting: bool) -> void:
	var charging: bool = mob.charge > 0.0
	if not charging and not erupting and mob._attack_anim < 0.55:
		return
	var power := 1.0 - clampf(mob.charge / maxf(0.01,mob._charge_total), 0, 1)
	var color: Color = beast.tint
	var base: Vector2 = beast.origin - mob.position
	var r: float = beast.radius
	for i in range(burst, beast.targets.size()):
		var target: Vector2 = beast.targets[i] - mob.position
		if beast.pattern in ["beam","dash"]:
			var side := base.direction_to(target).orthogonal() * r
			mob.draw_line(base,target,Color(color,0.12 + power*0.13),r*2)
			for s in [-1,1]:
				mob.draw_line(base+side*s,target+side*s,Color(color,0.78),1.6)
			mob.draw_line(base,base.lerp(target,power),IVORY,1.6 if charging else 5.5)
			if beast.pattern == "dash":
				for j in range(1,4):
					var at := base.lerp(target,j*0.25)
					mob.draw_polyline(PackedVector2Array([at-side*0.45,at+base.direction_to(target)*6,at+side*0.45]),color,2)
		else:
			mob.draw_circle(target,r,Color(color,0.15+0.11*power))
			mob.draw_arc(target,r,0,TAU,32,color,1.8)
			mob.draw_arc(target,maxf(2.0,r*(1.0-power)),0,TAU,32,IVORY,1.4)
			if beast.pattern == "spore" and charging:
				var seed := base.lerp(target,power) - Vector2(0,14*(1.0-power)+sin(power*PI)*39)
				mob.draw_circle(seed,6,INK)
				mob.draw_circle(seed,4,color)
			if beast.pattern == "fire":
				for n in range(i+1):
					mob.draw_rect(Rect2(target+Vector2(n*6-3*i,-3),Vector2(3,6)),IVORY)

static func _gem(c: Node2D, p: Vector2, w: float, h: float, color: Color) -> void:
	var pts := PackedVector2Array([p+Vector2(0,-h),p+Vector2(w,0),p+Vector2(0,h),p-Vector2(w,0)])
	c.draw_polygon(pts,PackedColorArray([IVORY,color,color.darkened(0.52),color]))
	pts.append(pts[0])
	c.draw_polyline(pts,INK,1.7)
	c.draw_line(p+Vector2(0,-h*0.68),p-Vector2(w*0.42,0),Color.WHITE,1.3)

static func _orb(c: Node2D, p: Vector2, size: float, color: Color) -> void:
	c.draw_circle(p,size+1.6,INK)
	c.draw_circle(p,size,color.darkened(0.24))
	c.draw_circle(p-Vector2(0,size*0.22),size*0.79,color)
	c.draw_circle(p-Vector2(size*0.31,size*0.42),maxf(1.0,size*0.17),color.lightened(0.6))

static func _leg(c: Node2D, a: Vector2, b: Vector2, color: Color, thick: float) -> void:
	c.draw_line(a,b,INK,thick+3.0)
	c.draw_line(a,b,color,thick)

static func _cap(c: Node2D, pulse: float, step: float, tone: Color) -> void:
	for i in [-1,1]:
		var kick: float = sin(step) * i * 2.0
		_orb(c,Vector2(i*5,-2+kick),4,Color("#d2b1cf"))
		_leg(c,Vector2(i*6,-10),Vector2(i*12,-10+3*pulse),tone,3.2)
	_orb(c,Vector2(0,-11),9,Color("#dbd1b6"))
	var crown := Vector2(0,-16-2*pulse)
	_orb(c,crown-Vector2(0,1),13,tone.darkened(0.26))
	for i in range(-2,3):
		_orb(c,crown+Vector2(i*6,-2+absf(i)*1.5),5.3,tone)
	for i in [-1,1]:
		c.draw_rect(Rect2(i*3-1,-11,2.5,4.5),INK)
		c.draw_circle(crown+Vector2(i*6,-7),2.6,IVORY)
		c.draw_circle(crown+Vector2(i*12,-11-pulse*3),1.5,tone)
	c.draw_circle(crown-Vector2(0,10),3.5,IVORY)

static func _beetle(c: Node2D, phase: float, step: float, rolling: bool, tone: Color) -> void:
	if rolling:
		c.draw_set_transform(Vector2(0,-11),step*1.2)
		_orb(c,Vector2.ZERO,13,PLATE)
		for i in 5:
			var d := Vector2.from_angle(TAU*i/5)
			c.draw_line(d*3,d*12,tone,3)
			c.draw_circle(d*12,2,IVORY)
		return
	for i in range(3):
		var x := -10+i*8
		var lift := maxf(0.0,sin(step+i*PI))*4.0
		_leg(c,Vector2(x,-9),Vector2(x-3,-1-lift),STONE,3)
		_leg(c,Vector2(x-3,-1-lift),Vector2(x+1,-1-lift),PLATE,2)
	for i in range(3):
		var at := Vector2(-10+i*8,-10-3*sin(i*PI/2)+phase)
		_orb(c,at,8.0,PLATE.lightened(i*0.05))
		_gem(c,at-Vector2(0,6),4,6,tone)
	_orb(c,Vector2(12,-8),6,STONE)
	c.draw_rect(Rect2(12,-10,5,3),tone)
	_leg(c,Vector2(15,-6),Vector2(21,-14),IVORY,3.5)

static func _wisp(c: Node2D, time: float, tone: Color) -> void:
	var center := Vector2(0,-22+sin(time*3.5)*3)
	for i in range(4):
		var a := time*2.2+i*PI*0.5
		var p := center+Vector2(17*cos(a),9*sin(a))
		_gem(c,p,3.5,6,tone)
	c.draw_arc(center,14,0,TAU,16,Color(tone,0.5),1.5)
	_gem(c,center,10.5,17,tone)
	c.draw_circle(center,5,INK)
	c.draw_circle(center+Vector2.RIGHT,3,IVORY)
	c.draw_circle(center+Vector2(2,0),1.5,INK)
	for i in 3:
		var p := center + Vector2(4*sin(time*4+i),18+i*3)
		c.draw_rect(Rect2(p,Vector2(2,2)),tone)

static func _wyrm(c: Node2D, time: float, stride: float, tone: Color) -> void:
	for i in range(6,-1,-1):
		var wave := sin(time*3.8+stride*0.6+i*0.75)
		var p := Vector2(10-6*i,-8+wave*3.2-i*0.5)
		var size := 10.0-i*1.1
		if i in [1,3]:
			_leg(c,p,Vector2(p.x+wave*4,-1),STONE,5)
		_orb(c,p,size,Color("#754354"))
		_gem(c,p-Vector2(0,size),size*0.55,size*0.87,tone)
	var head := Vector2(11,-14+2*cos(time*3))
	_orb(c,head,10,PLATE)
	_leg(c,head-Vector2(2,6),head-Vector2(10,15),IVORY,3.5)
	_orb(c,head+Vector2(7,4),6,STONE)
	c.draw_line(head+Vector2(4,5),head+Vector2(14,5),INK,2)
	c.draw_rect(Rect2(head+Vector2(2,-2),Vector2(5,3)),tone)
	c.draw_rect(Rect2(head+Vector2(9,0),Vector2(2,2)),INK)

static func _warden(c: Node2D, time: float, step: float, charge: float, tone: Color) -> void:
	var waist := Vector2(0,-16+sin(time*2))
	for s in [-1,1]:
		var foot := Vector2(s*10,-4-3*maxf(0.0,sin(step)*s))
		_leg(c,waist,foot,PLATE,10)
		_orb(c,foot,5.5,STONE)
		var arm := waist+Vector2(s*22,-9-charge*17)
		_leg(c,waist-Vector2(0,9),arm,STONE,9)
		_orb(c,arm,10,PLATE)
		_gem(c,arm,6,9,tone)
		for j in 2:
			var orb := waist+Vector2(s*(16+j*8),-26-j*5+sin(time*2.8+j)*3)
			_gem(c,orb,4,8,tone)
	_orb(c,waist-Vector2(0,9),15,PLATE)
	_gem(c,waist-Vector2(0,8),7,11,tone)
	var head := waist-Vector2(0,26)
	_orb(c,head,11,STONE)
	for s in [-1,1]:
		_leg(c,head+Vector2(s*7,-5),head+Vector2(s*13,-17),tone,4.0)
	c.draw_rect(Rect2(head-Vector2(10,2),Vector2(20,6)),INK)
	for s in [-1,1]:
		c.draw_rect(Rect2(head+Vector2(s*5-2,-1),Vector2(4,3)),tone)
	_gem(c,head-Vector2(0,10),5,9,tone)

static func body(mob, beast, rolling: bool) -> void:
	var time: float = mob._idle_t
	var stride: float = mob.step
	var boss: bool = beast.id == "abyss_warden"
	var scale := 1.25 if boss else 1.0
	var facing := -1.0 if mob._facing_x < 0.0 else 1.0
	var charge: float = 1.0 - mob.charge/mob._charge_total if mob.charge > 0 else 0.0
	var tint: Color = Color("#ff654b") if boss and mob.hp*2 <= mob.max_hp else beast.tint
	if mob.flash > 0 or mob.highlight > 0:
		tint = Color.WHITE
	mob.draw_set_transform(Vector2.ZERO,0,Vector2(1,0.32))
	mob.draw_circle(Vector2.ZERO,16*scale,Color("#11091788"))
	var wobble: float = sin(time*61)*mob._jitter*12.0
	var squash: float = mob._squash + charge * 0.12
	mob.draw_set_transform(Vector2(wobble,0),0,Vector2(facing*(1+squash),1-squash))
	match beast.id:
		"flint_bug": _beetle(mob,sin(time*3),stride,rolling,tint)
		"capling": _cap(mob,sin(time*3),stride,tint)
		"prism_wisp": _wisp(mob,time,tint)
		"ember_wyrm": _wyrm(mob,time,stride,tint)
		"abyss_warden": _warden(mob,time,stride,charge,tint)
	mob.draw_set_transform(Vector2.ZERO)
	if mob.hp > 0 and (mob.hp < mob.max_hp or boss):
		var y := -65 if boss else -44
		var width := 54 if boss else 32
		mob.draw_rect(Rect2(-width*0.5,y,width,5),INK)
		mob.draw_rect(Rect2(1-width*0.5,y+1,float(width-2)*mob.hp/mob.max_hp,3),tint)
