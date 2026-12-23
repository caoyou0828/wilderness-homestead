extends "res://assets/pixel_brush.gd"
## 岩层、晶簇、机关、星环祭坛按主题和启用状态分别缓存。
const INK:=Color("#23192f")
const IRON:=Color("#727597")
const GOLD:=Color("#ffce72")
const BRASS:=Color("#ac623c")
const WOOD:=Color("#734047")
const SHINE:=Color("#fff2d0")
const AQUA:=Color("#75ffea")
const VIOLET:=Color("#dfa1ff")
const GROUND_TILES:=["rail","span","moss","basalt","quartz","slab","fracture","gravel","ripple","rift","resolved","damage"]
const SIZES:={
	"rock":Vector2i(20,18),"seal":Vector2i(96,104),"portal_floor":Vector2i(80,56),
	"gem":Vector2i(9,13),"gate":Vector2i(38,38),"mouth":Vector2i(48,40),
	"buffer":Vector2i(38,10),"signal":Vector2i(12,16),"moor":Vector2i(40,16),
	"lock":Vector2i(22,22)
}
static var _cache:={}

static func sprite(id:String,n:=0,tint:=Color.WHITE) -> Texture2D:
	var key:=id+"/"+str(n)+"/"+tint.to_html()
	if not _cache.has(key):
		var dims:Vector2i=Vector2i(16,16) if id in GROUND_TILES else SIZES.get(id,Vector2i(24,28))
		if id=="moor" and n==1:
			dims=Vector2i(16,44)
		var p=new(dims.x,dims.y)
		match id:
			"rock":p._wall(n,tint)
			"gem":p._crystal(4,11,tint)
			"seal":p._altar(n,tint)
			"portal_floor":p._circle(40,28,35,23,tint,n)
			"gate":p._gate(n,tint)
			"mouth":p._mouth(tint)
			"buffer","signal","moor","lock":p._station(id,n,tint)
			_:
				if id in GROUND_TILES:
					p._terrain(id,n,tint)
				else:
					p._device(id,n,tint)
		_cache[key]=p.texture(2)
	return _cache[key]

func _wall(n:int,c:Color) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=1007+n
	# 顶部向外，底部与下一块地砖相接。短石岸用于水边和暗沟。
	var left:=0
	while left<18:
		var right:=mini(19,left+rng.randi_range(4,9))
		var y:=rng.randi_range(1,8) if n<8 else rng.randi_range(10,13)
		var low:=rng.randi_range(14,16)
		var cut:=(left+right)/2
		var shade:=c.darkened(rng.randf_range(0.06,0.32))
		poly([left,low+2,left,y+2,cut,y-1,right,y+2,right,low],INK)
		poly([left+1,low+1,left+1,y+3,cut,y,right-1,y+2,right,low],shade)
		poly([left+1,y+3,cut,y,right-1,y+2,cut,y+5,left+1,y+6],c.lightened(.13))
		poly([right-1,y+2,right-1,low,cut,low,cut+1,y+6],c.darkened(.4))
		line(left+1,low,cut,low-1,c.lightened(.26))
		line(cut,low-1,right-1,low,c)
		if n<8:
			line(left+1,y+3,cut,y,c.lightened(.27))
			dot(cut+1,y+2,c.lightened(.38))
			box(cut,low-4,2,1,shade.lightened(.19))
		left=right

func _crystal(x:int,y:int,c:Color) -> void:
	poly([x,y-11,x+4,y-6,x+3,y+1,x-3,y+1,x-4,y-6],INK)
	poly([x,y-10,x+3,y-6,x+2,y,x-2,y,x-3,y-6],c.darkened(0.39))
	poly([x,y-10,x+3,y-6,x,y-4,x-3,y-6],c)
	line(x-2,y-6,x-1,y-1,c.lightened(.41))
	line(x,y-5,x,y-2,c)
	line(x,y-9,x-2,y-6,SHINE)
	dot(x+1,y-7,Color.WHITE)

func _circle(x:int,y:int,rx:int,ry:int,tint:Color,count:int) -> void:
	oval(x,y,rx+3,ry+3,Color("#211733b8"))
	for i in [0,2,9]:
		ring(x,y,rx-i,ry-i,INK,2)
		ring(x,y,rx-i,ry-i,tint.darkened(.32))
	for i in 12:
		var a:=TAU*i/12.0
		var u:=x+roundi(cos(a)*(rx-5))
		var v:=y+roundi(sin(a)*(ry-5))
		var col:=tint if i<count else IRON.darkened(.35)
		poly([u-3,v,u,v-3,u+3,v,u,v+4],INK)
		poly([u-2,v,u,v-2,u+2,v,u,v+3],col)
		dot(u,v,SHINE if i<count else INK)
		for sign_x in [-1,1]:
			line(x+roundi(cos(a+sign_x*.16)*(rx-10)),y+roundi(sin(a+sign_x*.16)*(ry-10)),x+roundi(cos(a)*(rx-16)),y+roundi(sin(a)*(ry-16)),col.darkened(.17))

func _altar(state:int,tint:Color) -> void:
	_circle(48,58,40,38,tint,12 if state else 4)
	var base:=Color("#645276")
	for k in 3:
		var y:=63-k*4
		var r:=20-k*3
		panel(48-r,y,r*2+1,6,INK,base,2)
		box(50-r,y+1,r*2-3,1,base.lightened(.22))
		for x in range(50-r,45+r,6):
			box(x,y+3,3,1,tint.darkened(.16))
	for n in 4:
		var p:=Vector2i((Vector2.RIGHT.rotated(n*PI/2)*37).round())+Vector2i(48,58)
		oval(p.x,p.y+2,7,4,INK)
		oval(p.x,p.y+1,6,3,base)
		panel(p.x-4,p.y-5,9,8,INK,IRON)
		box(p.x-3,p.y-3,6,1,GOLD)
		_crystal(p.x,p.y-5,tint)
		if state!=0:
			sparkle(p.x-3,p.y-14,SHINE,1)
	# 宝箱上盖、黄铜箍、开启后的空内衬。
	panel(37,48,23,15,INK,WOOD,2)
	for row in [50,54,58]:
		box(39,row,19,2,Color("#bf6145"))
		line(39,row,57,row,BRASS)
	for x in [39,54]:
		panel(x,49,4,14,INK,BRASS)
		box(x+1,50,1,11,GOLD)
		dot(x+2,59,SHINE)
	if state==2:
		panel(37,42,23,10,INK,BRASS,2)
		panel(39,43,19,7,INK,WOOD)
		panel(37,51,23,6,GOLD,INK)
		box(39,54,19,1,WOOD)
	else:
		panel(37,52,23,4,INK,GOLD)
		panel(45,50,7,10,INK,BRASS)
		_crystal(48,58,tint)

func _wheel(x:int,y:int,r:int,c:Color,phase:float) -> void:
	oval(x,y,r+1,r+1,INK)
	ring(x,y,r,r,c)
	ring(x,y,r-1,r-1,c.darkened(.25))
	for i in 6:
		var a:=TAU*i/6+phase
		line(x,y,x+roundi(r*cos(a)),y+roundi(r*sin(a)),c)
	oval(x,y,2,2,BRASS)
	oval(x,y,1,1,GOLD)
	dot(x,y,SHINE)

func _device(id:String,n:int,tint:Color) -> void:
	oval(12,22,11,4,Color("#190d2e65"))
	if id=="ladder":
		panel(3,12,19,16,tint,INK)
		for x in [6,16]:
			panel(x,9,3,17,BRASS,WOOD)
		for i in 5:
			box(7,11+i*3,11,2,BRASS)
			box(7,11+i*3,11,1,GOLD)
		for x in [-4,4]:
			line(12,2 if n else 7,12+x,6 if n else 3,tint,2)
		return
	panel(4,20,17,5,INK,IRON)
	box(6,21,13,1,Color("#bbafbd"))
	box(5,23,15,1,IRON.darkened(.35))
	match id:
		"switch":
			var x:=17 if n else 7
			line(11,19,x-1,8,INK,4)
			line(12,19,x,8,Color("#b0b9d1"),2)
			panel(x-3,5,8,6,INK,tint)
			box(x-2,6,5,1,SHINE)
			_wheel(12,19,3,GOLD,0)
		"sluice":
			panel(7,9,11,14,INK,WOOD)
			_wheel(12,13,7,tint,n*0.5)
			for i in 3:
				box(7+i*5,21,2,2,tint)
		"chime":
			for x in [4,18]:
				panel(x,8,3,15,INK,WOOD)
			panel(2,7,21,4,INK,BRASS)
			box(3,8,18,1,GOLD)
			oval(12,19,2,2,GOLD)
			oval(12,14,5,5,INK)
			oval(12,14,4,4,tint.darkened(.25))
			box(8,14,9,5,tint.darkened(.24))
			panel(6,17,13,3,INK,tint)
			box(9,12,1,5,tint.lightened(.66))
			for i in n+1:
				box(11-n*2+i*4,2,2,4,tint)
		"gear":
			for i in 8:
				var p:=Vector2i((Vector2.RIGHT.rotated(TAU*i/8)*7).round())
				panel(10+p.x,11+p.y,5,5,INK,BRASS)
			_wheel(12,13,6,GOLD,0)
		"rune":
			panel(6,4,13,18,INK,Color("#664875"),2)
			box(7,6,2,14,IRON)
			box(9,5,8,1,Color("#bf91ba"))
			_crystal(12,18,tint)
			box(17,8,1,9,Color("#443555"))

func _gate(index:int,lamp:Color) -> void:
	oval(19,26,17,7,Color("#130d24a0"))
	ring(19,26,15,6,lamp.darkened(.4))
	match index%4:
		0:
			panel(10,21,18,12,INK,WOOD)
			for i in 4:
				box(12,22+i*3,14,2,INK)
			for x in [8,27]:
				panel(x,7,4,23,INK,BRASS)
				box(x+1,8,1,18,GOLD)
				for y in [10,26]:
					panel(x-1,y,6,3,INK,IRON)
				line(19,7,x,25,SHINE)
			panel(6,5,27,5,INK,BRASS)
			_wheel(19,7,5,lamp,0)
			panel(11,22,17,5,INK,IRON)
		1:
			for x in [13,25]:
				_wheel(x,28,3,IRON,0)
			poly([6,14,32,14,28,27,10,27],INK)
			poly([7,15,31,15,27,26,11,26],IRON.darkened(.18))
			for i in 3:
				box(11+i,19+i*2,16-i*2,1,Color("#545073"))
			panel(6,14,27,5,INK,IRON)
			box(7,15,25,1,SHINE)
			panel(15,17,9,9,INK,BRASS)
			oval(19,21,2,2,lamp)
			dot(18,20,SHINE)
		2:
			oval(19,26,16,10,Color("#20547a"))
			for i in 5:
				panel(7+i*5,17+i%2,6,15,INK,BRASS)
				box(8+i*5,19,1,12,GOLD)
			for y in [20,28]:
				line(7,y,31,y,SHINE)
			panel(10,5,4,21,INK,WOOD)
			panel(9,5,14,4,INK,BRASS)
			panel(17,9,6,8,INK,lamp)
			box(19,10,2,5,SHINE)
			line(31,17,24,33,INK,3)
			line(32,17,25,33,GOLD)
		3:
			oval(19,15,13,13,INK)
			oval(19,15,8,8,lamp.darkened(.68))
			for i in 12:
				var p:=Vector2i((Vector2.RIGHT.rotated(TAU*i/12)*11).round())
				panel(16+p.x,12+p.y,7,7,INK,IRON)
				box(17+p.x,13+p.y,4,1,Color("#c6aebe"))
				if i%3==0:
					oval(19+p.x,15+p.y,2,2,lamp)
			for i in 3:
				panel(12-i*2,24+3*i,15+i*4,4,INK,IRON.darkened(i*.15))
			ring(19,15,8,8,lamp)
			sparkle(19,15,lamp)
	if index<4:
		for side in [-1,1]:
			line(18+9*side,13,18-9*side,29,INK,3)
			line(19+9*side,14,19-9*side,30,lamp)
		panel(15,19,9,7,INK,BRASS)
		box(16,20,7,1,GOLD)
		box(18,21,2,3,INK)

# 门洞以 (24,29) 为交互锚点。轨距向暗处收窄，保留两侧原有的岩壁。
func _mouth(gem:Color) -> void:
	var timber:=Color("#b7754c")
	var bark:=Color("#603849")
	var moss:=Color("#628866")
	oval(24,33,23,5,Color("#2c162b6c"))
	panel(10,10,29,24,INK,Color("#130f20"),5)
	for i in range(3):
		var x:=13+2*i
		var y:=15+2*i
		var col:=Color("#473046").darkened(i*.22)
		line(x,30,x,y+3,col,2)
		line(x,y+3,x+3,y,col,2)
		box(x+3,y,38-2*x,2,col)
		line(44-x,y,47-x,y+3,col,2)
		line(47-x,y+3,47-x,30,col,2)
	for i in 5:
		var y:=24+i*(i+3)/2
		box(19-i,y,11+i*2,2,INK)
		box(20-i,y,9+i*2,1,bark if i<2 else timber)
	for s in [-1,1]:
		line(24+s*2,23,24+s*7,39,INK,2)
		line(24+s*2,23,24+s*7,39,IRON)
		line(24+s*5,32,24+s*7,39,Color("#c6b3a9"))
		var x:int=24+12*s
		line(x-1,20,x-1-6*s,13,INK,4)
		line(x,20,x-6*s,13,timber,2)
		panel(x-3,12,7,23,INK,bark)
		box(x-2,15,3,17,timber)
		box(x-2,17,1,10,Color("#e8a566"))
		box(x,22,1,4,WOOD)
		for y in [16,28]:
			panel(x-4,y,9,4,INK,IRON)
			box(x-3,y+1,6,1,Color("#c9ad99"))
			dot(x+2,y+2,SHINE)
		panel(x-4,32,9,3,INK,IRON)
		_crystal(x+s*6,33,gem.darkened(.24))
		sparkle(x+s*6-2,27,SHINE,1)
	panel(6,10,37,7,INK,bark,2)
	box(7,11,35,3,timber)
	box(8,11,32,1,Color("#f4b975"))
	for x in [10,34]:
		panel(x,10,4,7,INK,IRON)
		dot(x+1,12,SHINE)
		dot(x+2,14,INK)
	for x in [7,10,15,30,35,39]:
		var y:int=10-x%3
		oval(x,y,3,2,Color("#385054"))
		oval(x,y-1,2,1,moss)
		box(x+1,y-2,2,1,Color("#abc17e"))
		if x%2:
			line(x,y+1,x,y+5,moss)
			dot(x-1,y+4,Color("#91af6d"))
	_crystal(24,13,gem)
	sparkle(21,7,SHINE,1)

func _station(id:String,n:int,lamp:Color) -> void:
	match id:
		"buffer":
			panel(1,1,36,8,INK,WOOD,2)
			box(2,2,34,4,BRASS)
			for i in 5:
				var x:=3+6*i
				line(x,5,x+3,2,INK,2)
				line(x+2,5,x+5,2,GOLD)
			for x in [1,33]:
				panel(x,0,4,10,INK,IRON)
				dot(x+1,2,SHINE)
				dot(x+2,6,INK)
		"signal":
			oval(6,13,5,2,Color("#26152980"))
			panel(4,6,5,9,INK,BRASS)
			box(5,10,1,4,GOLD)
			panel(2,2,9,9,INK,WOOD,2)
			panel(1,1,11,4,INK,BRASS)
			box(3,2,6,1,GOLD)
			oval(6,6,3,3,INK)
			oval(6,6,2,2,lamp)
			dot(5,5,SHINE)
			dot(6,7,lamp.darkened(.35))
		"moor":
			# 竖向绳索在两个锚桩间向侧面微微弯折。
			for i in 28:
				var sag:=roundi(sin(i*PI/28.0)*3)
				var x:=6+i if n==0 else 7+sag
				var y:=5+sag if n==0 else i+4
				box(x,y,2,2,INK)
				dot(x,y,GOLD if i%3 else BRASS)
			for s in [-1,1]:
				var x:int=20+14*s if n==0 else 7
				var y:int=5 if n==0 else 18+14*s
				oval(x,y+8,5,2,Color("#16142c80"))
				panel(x-3,y,7,10,INK,WOOD)
				box(x-2,y,2,9,BRASS)
				box(x-3,y+4,7,1,GOLD)
				oval(x,y,4,3,INK)
				oval(x,y,3,2,Color("#edb275"))
				box(x-1,y,3,1,BRASS)
		"lock":
			oval(11,11,10,10,Color("#32203caa"))
			ring(11,11,9,9,lamp)
			for i in 4:
				var offset:=Vector2i(Vector2.RIGHT.rotated(i*PI/2.0).round())
				panel(9+offset.x*8,9+offset.y*8,5,5,INK,BRASS)
			_crystal(11,16,lamp)

# 地表局部图案用小范围变体。所有坐标相关的随机数先折叠为变体号，再进入缓存。
func _terrain(id:String,n:int,tint:Color) -> void:
	match id:
		"rail":
			for y in [2,10]:
				panel(0,y,16,5,INK,Color("#98604a"))
				box(2,y+1,11,1,Color("#c99770"))
				box(5+n,y+2,4,1,WOOD)
			for x in [3,11]:
				box(x-1,0,4,16,INK)
				box(x,0,2,16,Color("#827986"))
				box(x,0,1,16,Color("#cabdb9"))
				for y in [4,12]:
					dot(x+1,y,INK)
					dot(x-1,y,IRON)
				if n==1:
					box(x,8,2,1,Color("#795956"))
		"span":
			box(0,0,16,16,INK)
			for i in 4:
				var y:=4*i
				var timber:=Color("#9f5f47").lightened(posmod(n/4+i*7,5)*.05)
				box(0,y,16,3,timber)
				box(1,y,14,1,timber.lightened(.3))
				box(3+i*2,y+2,4,1,WOOD)
				for x in [2,13]:
					dot(x,y+1,INK)
			for i in 2:
				if (n & (1<<i))==0:
					continue
				var x:=1+i*13
				box(x-1,0,3,16,WOOD)
				box(x,0,1,16,GOLD)
				panel(x-1,6,3,4,INK,Color("#efb379"))
		"moss","basalt","quartz":
			var tint_bed:Color={"moss":Color("#3b795d70"),"basalt":Color("#48283a66"),"quartz":Color("#986fc24d")}[id]
			for i in 5:
				var x:=2+(n*5+i*7)%12
				var y:=4+(n*7+i*5)%10
				oval(x,y,3+i%2,1+(i+n)%2,tint_bed)
			for i in 5:
				var x:=2+(n*5+i*7)%12
				var y:=4+(n*7+i*5)%10
				match id:
					"moss":
						oval(x,y,2,1,Color("#386553"))
						line(x-1,y-2,x,y,Color("#7bbd69"))
						line(x,y,x+1,y-1,Color("#a4d37d"))
						if i==1 and n%3==0:
							dot(x,y-3,AQUA)
					"basalt":
						oval(x,y,2,1,Color("#382d45"))
						box(x-1,y-1,3,1,Color("#9c6063"))
						if n%4==0:
							dot(x+1,y,Color("#ed9256"))
					"quartz":
						line(x-1,y+1,x+2,y-1,Color("#8065a3"))
						line(x-1,y,x+1,y-2,Color("#c0b2df"))
						dot(x+1,y,Color("#9f8aca"))
		"slab":
			for i in 2:
				var col:=Color("#32223b70") if i==0 else Color("#c3a2bd57")
				var a:=i*2
				var b:=15-a
				box(a+2,a,b-a-3,1,col)
				box(a,a+2,1,b-a-3,col)
				box(a+2,b,b-a-3,1,col)
				box(b,a+2,1,b-a-3,col)
				for x in [a+1,b-1]:
					dot(x,a+1,col)
					dot(x,b-1,col)
			if n==0:
				for s in [-1,1]:
					line(4,8,8,8+s*4,Color("#dd9a7785"))
					line(8,8+s*4,12,8,Color("#dd9a7785"))
				dot(8,8,Color("#dda79088"))
		"fracture","damage":
			var crack:=Color("#33273c99") if id=="fracture" else INK
			if id=="damage":
				line(6,1,9,4,crack)
				line(9,4,7,6,crack)
				line(7,6,9,9,crack)
				return
			line(0,4,6,5,crack)
			line(6,5,6,8,crack)
			line(6,8,11,10,crack)
			line(6,9,11,11,Color(tint,.32))
			line(11,10,15,13,crack)
			line(11,10,14,8,crack)
		"gravel":
			for i in 4:
				var x:=1+(n*7+i*5)%12
				var y:=1+(n*3+i*7)%13
				box(x,y,2+i%2,2,Color("#514760"))
				box(x,y,1+i%2,1,Color("#9d91ac"))
		"ripple":
			# 浅水从岸边逐步变透明。两端落在同一行，能和相邻的水纹接起来。
			for x in 16:
				var offset:=roundi(sin(PI*x/15.0)*sin((x+n*2)*.5)*2.0)
				var limit:=11+offset
				for i in limit:
					dot(x,15-i,Color(tint,.22*pow(1.0-float(i)/limit,1.5)))
				if (x+n*3)%12<4:
					dot(x,10-offset,Color(tint.lightened(.28),.27))
		"rift":
			if n%4==0:
				var x:=4+n*2
				oval(x,5+n,3,2,tint.lerp(INK,.92))
				dot(x,5+n,tint)
		"resolved":
			oval(8,8,5,3,INK)
			ring(8,8,4,2,IRON)
			line(6,7,8,9,AQUA)
			line(8,9,11,5,AQUA)
