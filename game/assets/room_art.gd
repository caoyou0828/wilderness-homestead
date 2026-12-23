extends "res://assets/pixel_brush.gd"
## 14×12 的实木农舍。墙面向上加高，窗户与室内物件不占用额外地块。
const WALLS:=["蜂蜜杉木","鼠尾草绿","晚霞蔷薇","靛蓝星夜"]
const FLOORS:=["金栗木","白橡木","烟熏胡桃","青石拼砖"]
const PAINT:=[Color("#d49158"),Color("#6c9f7b"),Color("#cd7978"),Color("#6367a1")]
const BOARDS:=[Color("#bd794d"),Color("#dcab78"),Color("#895343"),Color("#858498")]
const INK:=Color("#341f33")
const WOOD:=Color("#7e4236")
const EDGE:=Color("#b36445")
const HI:=Color("#ffbe72")
const LIGHT:=Color("#ffeb99")
const WIDTH:=224
const HEIGHT:=212
var day:=true
var dusk:=false
var wet:=false
var snow:=false

func frame(x:int,y:int,sx:int,sy:int) -> void:
	panel(x,y,sx,sy,INK,WOOD)
	box(x+1,y+1,sx-2,1,EDGE)
	box(x+2,y+1,3,1,HI)
	if sx<10:
		box(x+1,y+2,1,sy-3,EDGE)
		for i in range(7,sy-3,12):
			dot(x+2,y+i,INK)
	else:
		for j in range(x+8,x+sx-1,13):
			dot(j,y+2,INK)

func pane(x:int,cloth:Color) -> void:
	panel(x-2,4,32,25,INK,WOOD,2)
	var sky:=Color("#9edfee") if day else Color("#383469")
	if dusk: sky=Color("#eb9370")
	if wet: sky=Color("#869aaa") if day else Color("#43436f")
	var water:=Color("#72bbc3") if day else Color("#403770")
	for y in 18:
		box(x,7+y,28,1,sky.lerp(Color("#ffe2a0") if day or dusk else Color("#a17298"),float(y)/22))
	# 两扇窗共享同一片海。太阳、月亮只出现在其中一扇，另一边是灯塔。
	if not wet and not snow:
		if not day and not dusk:
			for i in 6:
				dot(x+4+(x+i*7)%19,8+(i*13+x)%6,Color("#ffe9bd"))
		if (x==61)==day:
			oval(x+18,13,3,3,LIGHT)
			if not day and not dusk:
				oval(x+19,12,2,2,Color("#504275"))
	for i in 28:
		var ridge:=roundi(17+sin((x+i)*0.35)*2)
		box(x+i,ridge,1,22-ridge,Color("#578890") if day else Color("#2f314e"))
	if (x==61)!=day:
		box(x+8,13,3,7,Color("#b95948"))
		box(x+8,16,3,2,Color("#f1d699"))
		box(x+7,12,5,1,INK)
		box(x+8,11,3,1,INK)
		box(x+8,13,3,2,LIGHT)
		box(x+7,15,5,1,INK)
	box(x,21,28,5,water)
	for i in 10:
		box(x+i*7%25,21+i*3%5,2,1,sky)
	if wet or snow:
		for i in 19:
			line(x+i*11%26,8+i*13%16,x+i*11%26+int(wet),9+i*13%16,Color("#d4ecff"))
	box(x+13,6,2,21,WOOD)
	box(x,16,28,2,WOOD)
	box(x,16,28,1,EDGE)
	box(x+14,7,1,18,EDGE)
	for side in [0,1]:
		for y in 21:
			var width:=8-mini(6,int(y*0.52)) if y<15 else 3+(y-15)/2
			var left:=x-2 if side==0 else x+30-width
			box(left,6+y,width,1,cloth.darkened(0.22))
			box(left+1,6+y,width-2,1,cloth.lightened(0.13))
			if y==18:
				box(left,6+y,width,1,HI)
	frame(x-3,26,34,4)
	box(x+1,26,16,1,HI)
	# 窗台陶盆
	panel(x+19,22,6,5,INK,Color("#c65541"))
	box(x+20,22,4,1,LIGHT)
	for off in [0,3,5]:
		oval(x+19+off,21-off%3,2,2,Color("#42644a"))
		box(x+18+off,19-off%3,2,1,Color("#abd562"))

func make(style:Dictionary,phase:String,weather:String) -> Texture2D:
	day=phase=="day"
	dusk=phase=="dusk"
	wet=weather=="rainy"
	snow=weather=="snowy"
	var wall:=int(style.get("wall",0))
	var floor_id:=int(style.get("floor",0))
	var base:Color=PAINT[wall]
	var board:Color=BOARDS[floor_id]
	var cloth:Color=[Color("#ad4850"),Color("#336568"),Color("#954967"),Color("#493b70")][wall]
	panel(1,1,222,210,INK,Color("#4c2530"),3)
	# 交错拼缝、木节和踏板亮边
	for y in range(36,196,8):
		var p:=(y-36)/8
		var width:=16 if floor_id==3 else 32
		for i in range(-1,14 if width==16 else 8):
			var x:=16+i*width-(p%2)*width/2
			var seed_bits:=hash(Vector2i(x,y))
			var shade:=board.lightened(posmod(seed_bits,8)*0.012)
			box(x,y,width,8,shade.darkened(0.32))
			box(x+1,y+1,width-1,7,shade)
			box(x+1,y+1,width-1,1,shade.lightened(0.13))
			box(x+3,y+2+(seed_bits%4),4+seed_bits%8,1,shade.darkened(0.07))
			dot(x+2,y+5,shade.darkened(0.23))
	for y in 8:
		box(16+y,36+y,192-y*2,1,board.darkened(0.37-y*0.04))
		for side in [16+y,207-y]:
			box(side,36+y,1,160-y,board.darkened(0.36-y*0.04))
	# 墙纸、壁裙、踢脚线
	box(7,3,209,31,base)
	for i in 25:
		var x:=11+i*8
		box(x,3,1,28,base.darkened(0.11))
		box(x+1,4,1,25,base.lightened(0.12))
		for y in [10,19]:
			if wall>0:
				box(x+4,y,1,3,base.lightened(0.3))
				box(x+3,y+1,3,1,base.lightened(0.3))
	frame(6,0,212,5)
	frame(6,25,212,11)
	frame(8,25,208,4)
	for x in range(12,213,9):
		box(x,29,1,5,INK)
		box(x+1,29,1,5,EDGE)
	for x in [1,208]:
		frame(x,1,15,208)
		frame(x+2,3,9,201)
		for y in range(6,193,16):
			frame(x+1,y,13,6)
			box(x+3,y+2,4,1,EDGE)
	for x in [13,94,177]:
		frame(x,1,6,34)
	for x in [61,135]:
		pane(x,cloth)
	for x in [36,112,188]:
		panel(x-5,11,11,11,INK,WOOD)
		box(x-2,9,5,16,INK)
		panel(x-4,12,9,10,INK,HI)
		box(x-2,13,5,7,LIGHT)
		box(x-1,14,2,5,Color("#ffffd6"))
		box(x-4,16,9,1,EDGE)
	for side in [1,128]:
		frame(side,196,95,13)
		frame(side,196,95,5)
		for j in 5:
			box(side+9+j*16,201,1,6,INK)
	panel(94,191,36,19,INK,cloth)
	for y in [193,195,205,207]:
		box(96,y,32,1,HI)
	for x in range(99,128,5):
		box(x,199,3,1,LIGHT)
		box(x+1,198,1,3,LIGHT)
	return texture(2)
