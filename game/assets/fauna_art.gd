extends "res://assets/pixel_brush.gd"
## 原画以 48×40 脚点 (24,36) 为基准。足底通行半径和躯干、毛发宽度分开。
const SIZE := {
	"hen":0.74,"duck":0.82,"goose":1.00,"cow":1.36,"sheep":1.02,"pig":1.04,
	"goat":1.03,"bunny":0.66,"silkie":0.75,"quail":0.60,"yak":1.37,
	"dog":0.99,"cat":0.75,"badger":0.80,"owl":0.78,"ox":1.32,"horse":1.25,"falcon":1.12,
	"wild_rabbit":0.68,"pheasant":0.84,"bison":1.41,"wolf":1.07,"deer":1.17,
	"oak_boar":1.08,"bee":0.88,"spider":0.82,"beetle":0.74,"wild_goat":1.04,
	"crab":0.90,"bat":0.84,"fox":0.86,"squirrel":0.62,"hedgehog":0.70,"egret":1.02,
	"otter":0.81,"bear":1.34,"lynx":0.99,"scorpion":0.84,"snapper":0.97,
	"forest_slime":0.88,"rock_boar":1.14,
}
const INK := Color("#392538")
const SNOW := Color("#fffce6")
const BLUE := Color("#b3c6d7")
const GOLD := Color("#ffa039")

static func size_of(id: String) -> float:
	return float(SIZE.get(id,1.0))

static func radius(id: String,age:=3) -> float:
	var base:=6.6*size_of(id)*growth(age)
	if id in ["egret","pheasant","goose","owl","bat"]:
		base*=0.76
	return clampf(base,3.5,9.5)

static func growth(age: int) -> float:
	return 0.55+0.15*clampi(age,0,3)

static func install(db) -> void:
	for frame in 10:
		var bird = new(48,40)
		if frame>=6:
			bird._flight(frame-6)
		else:
			bird._egret(frame)
		db.animals["egret"+str(frame)]=bird.texture()
		if frame<6:
			var brown = new(48,40)
			brown._brown_bear(frame)
			db.animals["bear"+str(frame)]=brown.texture()
	for level in 3:
		var charm = new(11,11)
		charm._charm(level)
		db.animals["bond/"+str(level)]=charm.texture()
	for n in 2:
		var fry = new(12,8)
		fry.line(1,n*3+1,3,3,INK,2)
		fry.line(1,6-n*3,3,4,INK,2)
		fry.oval(7,4,4,3,INK)
		fry.oval(7,4,3,2,Color("#49c6cb"))
		fry.box(5,4,5,2,SNOW)
		fry.dot(8,3,INK)
		db.animals["fry/"+str(n)]=fry.texture()

func _charm(level: int) -> void:
	var base:Color=[Color("#cb8560"),Color("#6fcecb"),Color("#ffba46")][level]
	line(1,3,5,7,INK,2)
	line(8,3,5,7,INK,2)
	line(1,3,5,7,base)
	line(9,3,5,7,base)
	oval(5,7,3,3,INK)
	oval(5,7,2,2,base)
	box(4,6,2,1,SNOW)
	if level==2:
		line(5,0,5,4,SNOW)
		line(3,2,7,2,SNOW)

func _flight(frame:int) -> void:
	# 白鹭飞行时缩起颈部，双腿平伸在尾羽之后。远翼与近翼错开一拍。
	for i in 2:
		var y:=22+i*2
		line(2,y,21,21,INK,2)
		line(0,y-1,3,y,GOLD)
	_wing((frame+3)%4,true)
	oval(23,21,12,5,INK)
	oval(23,21,11,4,BLUE)
	oval(24,20,10,3,SNOW)
	line(30,19,29,16,INK,5)
	oval(34,16,5,4,INK)
	oval(34,16,4,3,SNOW)
	line(31,22,30,16,SNOW,3)
	box(35,15,2,2,INK)
	poly([38,15,47,16,38,18],INK)
	box(38,16,8,1,GOLD)
	_wing(frame,false)

func _wing(frame:int,far:bool) -> void:
	var tip:int=[1,11,18,2][frame]
	var height:int=[2,15,36,23][frame]
	var wrist:int=[23,28,30,23][frame]
	var row:int=[8,14,29,21][frame]
	var base:=BLUE.darkened(.2) if far else SNOW
	poly([14,20,tip,height,wrist,row,30,20,25,24,18,24],INK)
	poly([16,20,tip+3,height+1,wrist-1,row+1,29,20,24,23,19,23],base)
	for i in 5:
		var x:=roundi(lerpf(tip,14,i*.16))
		var y:=roundi(lerpf(height,23,i*.17))
		line(x,y,19+i,21,INK,2)
		line(x+2,y,19+i,20,BLUE if i%2==0 else base,2)

func _egret(frame: int) -> void:
	var step:=3 if frame==1 else (-3 if frame==4 else 0)
	var dip:=frame==2
	var y:=22 if not dip else 24
	for side in [-1,1]:
		var x:int=21+side*3
		var foot:int=x+side*step
		var v:int=35-(2 if step*side>0 else 0)
		line(x,y+3,x-2,y+7,INK,2)
		line(x-2,y+7,foot,v,INK,2)
		line(x-1,y+8,foot+1,v,Color("#9e8857"))
		box(foot-1,v,6,2,INK)
		box(foot+1,v,4,1,GOLD)
	poly([4,y+3,10,y-3,25,y-6,33,y-4,30,y+3,22,y+7,14,y+6],INK)
	oval(21,y,10,5,BLUE)
	oval(22,y-1,9,4,SNOW)
	line(7,y+2,17,y-3,SNOW,2)
	for i in 4:
		line(11+i*3,y+3,16+i*3,y,BLUE)
		line(9+i*3,y+3,13+i*3,y-1,SNOW)
	if frame==3:
		oval(28,19,6,6,INK)
		oval(28,19,5,5,SNOW)
		poly([17,20,25,17,26,20],GOLD)
		box(26,18,3,1,INK)
		line(30,15,34,17,BLUE)
		return
	# 站立时长颈呈 S 形。啄水时将颈根压低，喙尖落到脚前水面。
	var head:=Vector2i(36,29) if dip else Vector2i(33,8+(1 if step!=0 else 0))
	var joint:=Vector2i(34,21) if dip else Vector2i(28,13)
	for rim in [true,false]:
		var r:=2 if rim else 1
		var c:=INK if rim else SNOW
		line(28-r,y-r,joint.x-r,joint.y-r,c,r*2+1)
		line(joint.x-r,joint.y-r,head.x-r,head.y-r,c,r*2+1)
		oval(head.x,head.y,r+2,r+1,c)
	oval(27,y,3,3,SNOW)
	line(25,head.y,head.x,head.y-2,INK)
	line(26,head.y+1,head.x,head.y-1,SNOW)
	var end:=Vector2i(44,36) if dip else Vector2i(46,head.y+1)
	line(head.x+2,head.y-1,end.x,end.y,INK,3)
	line(head.x+3,head.y,end.x,end.y+1,GOLD,1)
	box(head.x,head.y-1,2,2,INK)
	dot(head.x+2,head.y-1,GOLD)

func _brown_bear(frame: int) -> void:
	var step:=3 if frame==1 else (-3 if frame==4 else 0)
	var fur:=Color("#925136")
	var chest:=Color("#bf7644")
	var shade:=Color("#613341")
	if frame==3:
		# 收起四肢，口鼻枕在前爪上。
		oval(21,25,17,10,INK)
		oval(21,25,16,9,fur)
		oval(19,27,13,7,shade)
		oval(15,26,10,7,fur)
		line(10,19,21,16,chest,2)
		for x in [14,27]:
			oval(x,32,7,3,INK)
			oval(x,32,6,2,chest)
		oval(32,26,9,7,INK)
		oval(32,26,8,6,fur)
		for x in [27,36]:
			oval(x,21,3,3,INK)
			oval(x,21,2,2,chest)
			dot(x,21,shade)
		box(30,26,3,1,INK)
		box(37,26,2,1,INK)
		oval(35,30,5,3,Color("#dc9966"))
		box(35,28,3,2,INK)
		dot(25,32,SNOW)
		return
	var dip:=6 if frame==2 else (1 if frame==5 else 0)
	for i in 4:
		var x:int=[14,27,10,29][i]
		var dx:=step if i in [0,3] else -step
		var y:=32 if dx<0 else 34
		line(x-3,23,x+dx-3,y-4,INK,7)
		line(x-2,23,x+dx-2,y-4,shade if i<2 else fur,5)
		box(x+dx-3,y-1,9,3,INK)
		box(x+dx-2,y-1,7,1,shade)
		if i>1:
			dot(x+dx+4,y,Color("#e1af78"))
	oval(5,21,3,3,INK)
	oval(5,21,2,2,fur)
	for rim in [true,false]:
		var k:=1 if rim else 0
		var c:=INK if rim else fur
		oval(15,22,11+k,9+k,c)
		oval(25,19,10+k,10+k,c)
		oval(34,19+dip,8+k,8+k,c)
	oval(20,24,8,5,shade)
	oval(18,20,11,6,fur)
	oval(24,15,8,5,chest)
	oval(21,18,9,5,fur)
	line(10,16,15,14,chest)
	for i in 4:
		line(10+i*5,22+i%2,12+i*5,20+i%2,chest)
	for x in [29,38]:
		oval(x,12+dip,3,3,INK)
		oval(x,12+dip,2,2,chest)
		dot(x,12+dip,shade)
	oval(34,19+dip,7,6,fur)
	line(32,14+dip,37,15+dip,chest,2)
	oval(39,22+dip,6,4,INK)
	oval(39,22+dip,5,3,Color("#e4a96d"))
	box(42,19+dip,4,3,INK)
	box(36,17+dip,2,2,INK)
	dot(36,17+dip,SNOW)
	line(39,24+dip,42,24+dip,shade)
