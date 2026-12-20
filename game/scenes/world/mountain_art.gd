extends RefCounted
const INK := Color("#3e3143")
const SUN := Color("#ffe298")

static func arch(c: Node2D) -> void:
	for s in [-1,1]:
		var x: int=s*40
		c.draw_rect(Rect2(x-8,-68,16,76),INK)
		c.draw_rect(Rect2(x-6,-62,11,67),Color("#b6553c"))
		c.draw_rect(Rect2(x-5,-60,3,58),Color("#e1995f"))
		c.draw_rect(Rect2(x-11,-9,22,16),Color("#626477"))
		c.draw_rect(Rect2(x-10,-10,20,5),Color("#abbab8"))
		c.draw_line(Vector2(s*53,-63),Vector2(s*53,-40),INK,2)
		c.draw_circle(Vector2(s*53,-37),7,Color("#eb643a"))
		c.draw_circle(Vector2(s*53,-38),4,SUN)
	c.draw_rect(Rect2(-52,-58,104,7),INK)
	c.draw_rect(Rect2(-63,-72,126,9),Color("#783e39"))
	for i in range(-16,17):
		var y:=int(i*i/26.0)
		c.draw_rect(Rect2(i*4-2,-78-y,4,10),Color("#344151"))
		c.draw_rect(Rect2(i*4-2,-79-y,4,2),Color("#8bb6b2"))
	c.draw_rect(Rect2(-10,-71,20,26),SUN)
	c.draw_rect(Rect2(-8,-69,16,22),INK)
	c.draw_string(ThemeDB.fallback_font,Vector2(-7,-53),"山",HORIZONTAL_ALIGNMENT_CENTER,14,13,SUN)

static func skyline(c: Node2D,level: int) -> void:
	var sky:=Color("#548eba").lerp(Color("#40598e"),level*0.24)
	for i in 90:
		c.draw_rect(Rect2(0,i*4,640,4),sky.lerp(Color("#fff0d4"),minf(1,i/56.0)))
	c.draw_circle(Vector2(423,72),36,Color(1,0.92,0.73,0.18))
	c.draw_circle(Vector2(423,72),28,Color("#fff3cd"))
	for layer in 3:
		var hue:=Color("#b5cde1").lerp(Color("#405880"),layer*0.32)
		for x in range(0,640,2):
			var h:=sin(x*.029+layer*2)+0.46*sin(x*.066+layer)+0.14*sin(x*.18)+0.07*sin(x*.53)
			var y:=int(102+layer*48+level*24+h*29)
			c.draw_rect(Rect2(x,y,2,360-y),hue)
		for i in 5:
			var x:=i*175-90+(layer%2)*60
			var y: int=level*34+layer*59+int(33*sin(i*4.1+layer))
			c.draw_texture_rect(ArtDB.coast["peak_%d"%((i+layer)%6)],Rect2(x-50,y-50,250,245),false,Color(0.75,0.85,1,0.56))
	for i in 6:
		var k:=Vector2(120+i*17,62+sin(i)*9)
		c.draw_polyline(PackedVector2Array([k-Vector2(5,3),k,k+Vector2(4,-3)]),Color("#405680"),1.4)

static func tree(c: Node2D,p: Vector2i,level: int,index: int) -> void:
	var big:=index>=0
	var tex: Texture2D=ArtDB.valley[("maple_" if big else "pine_")+TimeManager.get_season()]
	var h:=posmod(hash(p),91)
	var size:=Vector2(116,158) if big else Vector2(68,103)*(0.7+h*0.005)
	c.draw_set_transform(Vector2.ZERO,0,Vector2(1,0.32))
	c.draw_circle(Vector2.ZERO,size.x*0.36,Color(0.06,0.09,0.17,0.32))
	c.draw_set_transform(Vector2.ZERO)
	if not big:
		c.draw_texture_rect(tex,Rect2(Vector2(-size.x*0.5,6-size.y),size),false,Color.WHITE.lerp(Color("#c9e1ff"),0.19*level))
		return
	var purple:=Color("#dca8f9") if level==1 else Color("#8141ab")
	for i in range(-2,3):
		c.draw_line(Vector2(0,-38),Vector2(i*12,3),Color("#492b48"),7)
		c.draw_line(Vector2(0,-38),Vector2(i*12,3),Color("#ac739a"),2)
	c.draw_texture_rect(tex,Rect2(-58,-151,116,158),false,Color("#9d689f"))
	var rng:=RandomNumberGenerator.new()
	rng.seed=h
	for i in 46:
		var pos:=Vector2(rng.randf_range(-43,43),rng.randf_range(-125,-78))
		pos.y+=absf(pos.x)*0.43
		var r:=rng.randi_range(9,19)
		c.draw_circle(pos,r,purple.darkened(0.35))
		c.draw_circle(pos-Vector2(2,5),r-1,purple.lightened(rng.randf_range(0,0.2)))
		c.draw_rect(Rect2(pos-Vector2(6,11),Vector2(6,3)),Color("#ffdefd"))
	for i in 7:
		var x:=i*14-42
		var end:=Vector2(x,-42-hash(x)%16)
		c.draw_line(Vector2(x,-83),end,purple,2)
		c.draw_circle(end,2,SUN)
	c.draw_arc(Vector2(0,-26),9,0,TAU,4,SUN,2)
	c.draw_circle(Vector2(0,-26),3,Color.WHITE)

static func egg(c: Node2D,full: bool) -> void:
	c.draw_set_transform(Vector2.ZERO,0,Vector2(1,0.45))
	c.draw_circle(Vector2.ZERO,44,INK)
	for i in 36:
		var a:=Vector2.RIGHT.rotated(i*PI/18)
		c.draw_line(a*34-a.orthogonal()*24,a*31+a.orthogonal()*15,Color("#9f6039") if i%2 else Color("#d89552"),5)
	c.draw_set_transform(Vector2.ZERO)
	if full:
		for i in range(-32,33):
			var u:=i/33.0
			var w:=floori(24*sqrt(1-u*u)*(1+u*0.21))
			c.draw_rect(Rect2(-w,i-31,w*2,1),Color("#859aba"))
			c.draw_rect(Rect2(-w,i-31,w*1.76,1),Color("#ffdf97"))
			c.draw_rect(Rect2(-w*.86,i-31,w*1.28,1),Color("#fff6d4"))
		for v in [Vector2(-8,-50),Vector2(11,-34),Vector2(-13,-19),Vector2(2,-24)]:
			c.draw_circle(v,4,Color("#bc8042"))
			c.draw_circle(v-Vector2.ONE,2,SUN)
		for v in [Vector2(-33,-44),Vector2(23,-62),Vector2(37,-20)]:
			c.draw_line(v-Vector2(0,6),v+Vector2(0,6),SUN,2)
			c.draw_line(v-Vector2(4,0),v+Vector2(4,0),SUN,2)

static func trail(c) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=c.level*41
	for y in range(12,c.bottom.y):
		var line: Vector4=c.section(y)
		var incline:=atan(line.w)
		if y%9 in [0,1] and absf(line.w)<1.1:
			for j in 3:
				var x: float=c.center(y+j*0.33-0.5)*32+16
				c.draw_set_transform(Vector2(x,y*32+j*10),-incline*.62)
				for offset in [-35,-9,16]:
					var stone:=Rect2(offset,rng.randi_range(-1,1),rng.randi_range(21,25),9)
					c.draw_rect(stone,Color("#7b7468"))
					c.draw_rect(Rect2(stone.position,stone.size-Vector2(0,3)),Color("#c1b7a1"))
				c.draw_set_transform(Vector2.ZERO)
		for side in [-1,1]:
			var x: float=line.x+18 if side<0 else line.y-18
			var at:=Vector2(x,y*32+16)
			if rng.randf()<.29:
				var w:=rng.randf_range(16,34)
				c.draw_texture_rect(ArtDB.get_prop_texture("rock"),Rect2(at-Vector2(w/2,w*.7),Vector2.ONE*w),false,Color("#dadfc9"))
			for i in 6:
				var v:=at+Vector2(-side*rng.randf_range(9,58),rng.randf_range(-14,14))
				if not c.on_slope(v,5):
					continue
				var blade:=Color("#9bab64") if c.level==1 else Color("#84a789")
				c.draw_line(v,v+Vector2(-2,-5),blade,2)
				c.draw_line(v,v+Vector2(3,-4),blade.darkened(.18),2)
				if rng.randf()<.16:
					c.draw_circle(v-Vector2(2,6),2,Color("#fce6a0"))
	var gate: Vector2=c.world.tile_to_world_center(c.TOP)
	if c.level<3:
		c.draw_set_transform(gate)
		arch(c)
		c.draw_set_transform(Vector2.ZERO)
		if not c.cleared(c.level):
			for i in 4:
				c.draw_line(gate+Vector2(-44,18+i*6),gate+Vector2(44,40-i*6),Color("#6a386b"),4)
	else:
		for x in range(-4,5):
			c.draw_rect(Rect2(gate+Vector2(x*29-14,-29),Vector2(28,57)),Color("#a58365"))
			c.draw_rect(Rect2(gate+Vector2(x*29-14,-29),Vector2(28,4)),SUN)
			for j in 5:
				c.draw_rect(Rect2(gate+Vector2(x*29-12+j*5,-21+j),Vector2(1,27+j*3)),Color("#946d50"))
			for dy in [-19,20]:
				c.draw_circle(gate+Vector2(x*29,dy),1.6,INK)
			if x%2==0:
				c.draw_rect(Rect2(gate+Vector2(x*29-4,-48),Vector2(8,30)),INK)
		c.draw_line(gate+Vector2(-116,-40),gate+Vector2(116,-40),Color("#92674e"),6)
		for x in [-116,116]:
			c.draw_circle(gate+Vector2(x,-50),9,INK)
			c.draw_circle(gate+Vector2(x,-51),7,SUN)
			c.draw_circle(gate+Vector2(x,-52),4,Color.WHITE)
	for p in [gate,c.world.tile_to_world_center(c.bottom)]:
		var dy:=1 if p==gate else -1
		for x in [-12,12]:
			c.draw_line(p+Vector2(x,dy*12),p,SUN,4)
