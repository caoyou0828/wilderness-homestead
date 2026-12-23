extends "res://assets/pixel_brush.gd"
## 山道景物，绘制时取缓存。底图一格约 16×16 画素。
const INK:=Color("#3d283e")
const SHADE:=Color("#75404a")
const WOOD:=Color("#aa6046")
const SUN:=Color("#ffdf89")
const LIT:=Color("#f7ad61")
const SNOW:=Color("#fff5dc")
const JADE:=Color("#518a87")
const FORMATS:={"arch":Vector2i(74,56),"deck":Vector2i(140,58),"egg":Vector2i(56,52),"tree":Vector2i(76,90),"step":Vector2i(14,6),"seal":Vector2i(51,17),"sprig":Vector2i(6,5),"guide":Vector2i(13,8),"shade":Vector2i(38,12)}
static var _cache:={}

static func sprite(id:String,n:=0) -> Texture2D:
	var key:=id+str(n)
	if not _cache.has(key):
		var format:Vector2i=FORMATS[id]
		var p=new(format.x,format.y)
		match id:
			"arch": p._arch()
			"deck": p._deck()
			"egg": p._nest(n==1)
			"tree": p._tree(n)
			"step": p._step(n)
			"seal": p._seal()
			"shade":
				p.oval(19,6,18,5,Color("#18172d3f"))
				p.oval(19,6,14,4,Color("#211f354a"))
			"sprig":p._sprig(n)
			"guide":
				for x in 7:
					for side in [-1,1]:
						p.box(6+side*x,x if n==0 else 6-x,1,2,SUN)
		_cache[key]=p.texture(2)
	return _cache[key]

static func skyline(level:int,phase:String) -> Texture2D:
	var key:="sky/%d/%s"%[level,phase]
	if not _cache.has(key):
		var brush:=preload("res://assets/horizon_art.gd").new(640,360)
		var top:Color=[Color("#508cb0"),Color("#596294"),Color("#334f86")][level-1]
		var horizon:Color=[Color("#ffe8be"),Color("#ffcfda"),Color("#dcf9ff")][level-1]
		var moon:=phase=="night"
		if phase=="dusk":
			top=Color("#625586")
			horizon=Color("#ffb17c")
		elif moon:
			top=Color("#241f55")
			horizon=Color("#829ace")
		var sun:=Vector2i(423,71) if phase=="day" else (Vector2i(421,102) if not moon else Vector2i(210,52))
		brush.sky(top,horizon,243,sun,19 if moon else 23,moon)
		brush.box(0,244,640,116,horizon)
		for i in 8:
			var x:=84*i+14
			var v:=38+int(35*sin(i*3.17+level)+i*5)
			brush.cloud(x,v,30+i%3*12,top.lerp(horizon,.29+i%4*.084),top.lerp(horizon,.66))
		if moon:
			for pt in [Vector2i(81,37),Vector2i(250,12),Vector2i(349,70),Vector2i(566,25),Vector2i(512,58)]:
				brush.sparkle(pt.x,pt.y,Color("#d8ecff"),1)
		for layer in 3:
			var hue:=horizon.lerp(Color("#273965") if moon else Color("#425f88"),.24+layer*.22)
			for x in 640:
				var wave:=sin(x*.029+layer*2)+.46*sin(x*.066+layer)+.14*sin(x*.18)+.07*sin(x*.53)
				var y:=roundi(94+layer*48+level*24+wave*29)
				brush.box(x,y,1,360-y,hue)
				brush.box(x,y,1,2,hue.lightened(.08))
			for j in 4:
				var x:=j*170+(layer%2)*77+11
				brush.ridge(x,113+13*(j%3),202+layer*56+level*11,105+15*((j+level)%3),hue,level>1 and layer==1)
		_cache[key]=brush.texture()
	return _cache[key]

func _sprig(n:int) -> void:
	var leaf:Color=[Color("#9bab64"),Color("#84a789"),Color("#84a6b7")][n%3]
	line(2,4,0,1,leaf)
	line(2,4,4,2,leaf.darkened(.22))
	line(3,4,3,1,leaf.lightened(.14))
	if n>=3:
		var bloom:Color=[Color("#fce6a0"),Color("#ffb4eb"),Color("#d3f8ff")][n%3]
		box(1,1,3,1,bloom)
		box(2,0,1,3,bloom)
		dot(2,1,SUN)

func _lamp(x:int,y:int) -> void:
	oval(x,y,5,6,INK)
	oval(x,y,4,5,Color("#e25c40"))
	oval(x,y,3,4,LIT)
	oval(x,y-1,2,3,SUN)
	box(x-1,y-3,2,5,SNOW)
	for dy in [-6,5]:
		box(x-3,y+dy,7,2,INK)
		box(x-2,y+dy,5,1,LIT)
	box(x,y+7,1,3,Color("#cc4938"))
	dot(x,y+9,SUN)

func _arch() -> void:
	for side in [-1,1]:
		var x:int=37+side*20
		oval(x,50,10,3,Color("#37263e68"))
		panel(x-5,13,10,39,INK,SHADE)
		box(x-4,14,6,34,Color("#bc5036"))
		box(x-3,14,1,32,LIT)
		for y in [20,24,39]:
			panel(x-6,y,12,4,INK,SHADE)
			box(x-4,y+1,6,1,LIT)
			dot(x+3,y+1,SUN)
		panel(x-7,44,14,8,INK,Color("#706079"))
		box(x-5,45,10,2,Color("#c3aea0"))
		box(x-3,48,3,2,Color("#97859a"))
		line(x,31,37+side*7,18,INK,3)
		line(x+1,31,38+side*7,18,WOOD)
		line(x+side*8,11,x+side*8,24,INK)
		_lamp(x+side*8,26)
	panel(8,16,58,5,INK,WOOD)
	box(9,17,55,1,LIT)
	panel(4,11,66,5,INK,SHADE)
	box(5,11,64,2,WOOD)
	for x in range(2,72):
		var y:=7-roundi(pow((x-37)/35.0,2)*5.0)
		box(x,y,1,7,INK)
		box(x,y+1,1,3,JADE if x%4==0 else Color("#36556b"))
		dot(x,y+1,Color("#9bcbbd"))
		dot(x,y+5,LIT if x%4!=0 else SHADE)
	for x in [1,70]:
		box(x,1,3,4,INK)
		dot(x+1,1,SUN)
	panel(31,11,13,16,INK,SUN)
	box(33,13,9,12,Color("#423454"))
	line(37,15,37,21,SUN)
	line(34,18,34,22,SUN)
	line(40,18,40,22,SUN)
	line(34,22,40,22,SUN)
	dot(37,25,SNOW)

func _deck() -> void:
	oval(70,38,68,17,Color("#281d365c"))
	for i in 18:
		var x:=6+7*i
		var y:=21+(1 if i%5==0 else 0)
		panel(x,y,8,31,INK,SHADE)
		box(x+1,y+1,6,26,WOOD.lightened((i*19%9)*0.022))
		box(x+1,y+2,1,24,Color("#e29861"))
		box(x+1,y+27,6,1,LIT)
		for j in 5:
			var a:=x+2+posmod(i+j*7,5)
			var b:=y+4+posmod(i*3+j*17,17)
			box(a,b,1,2+(i+j)%4,Color("#95523f"))
		for b in [y+4,y+24]:
			dot(x+3,b,INK)
			dot(x+4,b,SUN)
	for x in range(12,130,29):
		panel(x-3,10,7,21,INK,SHADE)
		box(x-2,11,2,18,WOOD)
		panel(x-4,10,9,4,INK,Color("#c8e0eb"))
		box(x-3,10,6,1,SNOW)
		if x<126:
			for a in 29:
				var v:=roundi(6*sin(a*PI/29.0))
				box(x+a,16+v,1,2,INK)
				dot(x+a,16+v,SUN if a%3!=0 else LIT)
	panel(8,13,124,5,INK,WOOD)
	box(10,14,119,1,LIT)
	for x in [12,128]:
		_lamp(x,8)
		for a in 6:
			box(x-10+a*2,27+a%2,4,3,Color("#90afcc"))
			box(x-10+a*2,26+a%2,4,2,Color("#e2f4f5"))
	for side in [-1,1]:
		var x:int=70+side*61
		for b in [38,46]:
			panel(x-3,b-3,7,10,INK,SHADE)
			box(x-2,b-2,1,7,LIT)
			panel(x-4,b-4,9,4,INK,SNOW)
		box(x-1,28,3,14,SHADE)
		box(x,28,1,14,LIT)

func _step(n:int) -> void:
	var base:Color=[Color("#c6ab86"),Color("#b9ada1"),Color("#bbcedc")][n]
	poly([0,1,10,0,13,2,12,5,3,6,0,4],Color("#685163"))
	poly([1,1,10,0,12,2,11,4,2,4],base)
	line(1,2,8,1,base.lightened(0.44))
	dot(8,3,Color("#877484"))

func _seal() -> void:
	for i in 4:
		line(3,2+3*i,47,13-i*3,INK,2)
		line(3,2+3*i,47,13-i*3,Color("#c28bb9"))
	panel(20,2,11,14,INK,LIT)
	box(22,4,7,10,SHADE)
	sparkle(25,8,SUN)

func _nest(full:bool) -> void:
	oval(28,40,26,11,Color("#37243d5a"))
	oval(28,39,24,10,INK)
	oval(28,38,23,9,WOOD)
	oval(28,38,19,6,Color("#573443"))
	for j in 52:
		var dx:=posmod(13*j+7,45)-22
		var y:=36+(j*5%4)-roundi(sqrt(1-dx*dx/484.0)*9)
		var dy:=3 if dx>0 else -3
		line(24+dx,y-dy,31+dx,y+dy,INK,2)
		line(24+dx,y-dy,31+dx,y+dy,LIT if j%3 else WOOD)
	if full:
		for row in range(-16,17):
			var u:=row/16.5
			var r:=roundi(12.0*sqrt(1-u*u)*(1+u*0.2))
			var x:=28-r
			var y:=22+row
			box(x-1,y,2*r+3,1,INK)
			if abs(row)==16:
				continue
			box(x,y,2*r+1,1,Color("#8c80ab"))
			box(x,y,roundi(1.83*r),1,Color("#e4a879"))
			box(x+1,y,roundi(1.50*r),1,SUN)
			if row<11:
				box(x+1,y,roundi(r*(1.30-0.25*u)),1,SNOW)
		for p in [Vector2i(31,12),Vector2i(21,18),Vector2i(34,24),Vector2i(24,28),Vector2i(30,32)]:
			oval(p.x,p.y,2,2,Color("#c17853"))
			oval(p.x-1,p.y-1,1,1,LIT)
			dot(p.x-2,p.y-2,Color.WHITE)
		line(23,14,26,11,Color.WHITE,2)
		for at in [Vector2i(9,17),Vector2i(40,5),Vector2i(46,26)]:
			sparkle(at.x,at.y,SUN)
	for j in 32:
		var dx:=posmod(9*j+7,43)-21
		var y:=37+(j*5%5)+roundi(sqrt(1-dx*dx/484.0)*6)-j%4
		var dy:=-2 if dx>0 else 2
		line(23+dx,y-dy,31+dx,y+dy,INK,3)
		line(24+dx,y-dy,31+dx,y+dy,WOOD,2)
		line(24+dx,y-dy,31+dx,y+dy,LIT if j%3 else SUN)
	for x in [7,42]:
		poly([x,42,x+5,33,x+7,33,x+5,40],JADE)
		line(x,42,x+5,35,Color("#aed290"))

func _tree(n:int) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=817+n
	var level:=n/4
	var dark:Color=[Color("#59396b"),Color("#4c315e"),Color("#424275")][level]
	var mid:Color=[Color("#b46098"),Color("#83529e"),Color("#758ac1")][level]
	var tip:Color=[Color("#f8aeae"),Color("#f3a4da"),Color("#c8eef5")][level]
	# 脚根和两侧抬起的枝丫。
	for side in [-1,1]:
		for i in 4:
			var x:int=37+side*(i*6+4)
			line(33,58,x-3,77-i%2*3,INK,7)
			line(34,58,x-2,76-i%2*3,SHADE,5)
			line(36,60,x-1,78-i%2*3,WOOD,2)
			line(35,61,x,77-i%2*3,LIT)
		line(35,63,36+side*24,39,INK,6)
		line(36,63,36+side*24,39,WOOD,3)
		line(35+side*20,48,36+side*30,46,INK,4)
	poly([24,34,50,35,45,65,50,75,24,75,30,59],INK)
	poly([26,36,48,41,43,62,46,72,27,73,32,59],SHADE)
	for i in 6:
		line(30+i*3,49,33+i*2,70-i%3,WOOD)
	for side in [-1,1]:
		line(37+side,56,37+side*6,54,INK,3)
		box(37+side*4,56,2,2,SUN)
		dot(37+side*4,56,SNOW)
		for j in 4:
			var x:int=37+side*(10+j*6)
			var y:=rng.randi_range(48,60)
			line(x,32,x,y,dark,2)
			line(x,35,x,y,mid)
			oval(x,y,2,2,dark)
			oval(x,y,1,1,SUN)
			dot(x,y+3,LIT)
	poly([37,61,42,66,37,72,32,66],INK)
	poly([37,62,41,66,37,71,33,66],SUN)
	poly([37,63,40,66,37,70,34,66],mid)
	sparkle(37,66,SNOW,1)
	for j in 3:
		var cx:=37
		var cy:=34-j*10
		var span:=27-j*8
		oval(cx,cy,span+8,14,dark)
		for i in range(-span,span+1,5):
			var x:=cx+i
			var y:=cy+rng.randi_range(-3,2)+roundi(3*absf(i/float(span)))
			var r:=rng.randi_range(6,9)
			oval(x,y,r,r-1,INK)
			oval(x,y-1,r-1,r-1,dark)
			oval(x-1,y-3,r-2,r-2,mid)
			for k in 11:
				var px:=x+rng.randi_range(-r+2,r-3)
				var py:=y+rng.randi_range(-r+1,-2)
				var leaf:=mid.lerp(tip,rng.randf_range(0.18,0.83))
				box(px-1,py,3,2,leaf)
				box(px,py-1,2,1,leaf)
				if k%4==0:
					dot(px,py-1,tip)
	for i in 12:
		var x:=rng.randi_range(13,61)
		var y:=rng.randi_range(14,39)
		sparkle(x,y,SUN if i%2==0 else SNOW,1)
