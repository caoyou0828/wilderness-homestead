extends "res://assets/pixel_brush.gd"
## 丰收奖。原图 28×28，用于农舍的双倍像素展品。背包里另加一枚金色绶带。
const INK:=Color("#402335")
const STEM:=Color("#345049")
const DARK:=Color("#35674b")
const LEAF:=Color("#73a938")
const PALE:=Color("#d5e767")
const GOLD:=Color("#ffcf5a")
const CREAM:=Color("#fff1b2")
const RED:=Color("#b83944")

static func install(db) -> void:
	for id:String in SoilRules.GIANTS.values():
		var b=new(28,28)
		match id:
			"giant_radish": b.radish()
			"giant_melon": b.melon()
			"giant_pumpkin": b.pumpkin()
			"giant_cabbage": b.cabbage()
		db._prop_textures[id]=b.texture()
		b.ribbon()
		db._item_textures[id]=b.icon()

func ribbon() -> void:
	poly([19,19,24,20,25,28,21,26,18,28],INK)
	box(20,22,4,4,RED)
	oval(21,20,5,5,INK)
	oval(21,20,4,4,GOLD)
	oval(21,20,3,3,Color("#d67831"))
	sparkle(21,20,CREAM,1)

func leaf(x:int,y:int,dx:int,dy:int) -> void:
	var side:=1 if dx>=0 else -1
	oval(x+dx,y+dy,4,3,STEM)
	oval(x+dx-side,y+dy+1,3,2,STEM)
	oval(x+dx,y+dy-1,3,2,LEAF)
	line(x+dx-2,y+dy-2,x+dx+1,y+dy-2,PALE)
	line(x,y,x+dx,y+dy,DARK,2)
	line(x+1,y-1,x+dx,y+dy-1,PALE)

func radish() -> void:
	for d in [Vector2i(-7,-5),Vector2i(7,-6),Vector2i(1,-8)]:
		leaf(13,11,d.x,d.y)
	oval(13,16,11,8,INK)
	oval(14,20,8,6,INK)
	line(14,25,17,26,INK,2)
	oval(13,16,10,7,Color("#a53154"))
	oval(12,15,9,6,Color("#e2445e"))
	oval(14,21,7,4,Color("#e2bea3"))
	oval(12,20,6,4,Color("#fff4c7"))
	oval(13,15,8,4,Color("#ed4c61"))
	box(6,14,3,2,Color("#ff937a"))
	box(8,12,4,2,Color("#ffb38b"))
	box(9,12,2,1,CREAM)
	line(8,21,11,21,Color("#edb590"))
	dot(19,15,Color("#902b5a"))
	dot(17,21,Color("#e1a88d"))
	line(13,8,15,8,DARK)

func melon() -> void:
	oval(13,15,13,11,INK)
	oval(13,15,12,10,STEM)
	oval(12,14,11,9,Color("#549454"))
	oval(11,13,9,7,Color("#8ec354"))
	for i in [-2,-1,0,1,2]:
		for y in 18:
			var t:=y/17.0
			var offset:=roundi(i*(1.3+3.2*sin(t*PI))-(2 if y<8 else 1))
			var x:=14+offset+(1 if y%5<2 else 0)
			box(x,y+6,1+int(y%7<4),1,DARK if i<2 else STEM)
	leaf(14,6,-6,-3)
	line(14,7,17,1,INK,2)
	line(14,6,17,2,LEAF)
	line(17,1,21,2,DARK)
	dot(21,3,LEAF)
	box(6,11,2,3,PALE)
	box(8,10,3,2,CREAM)
	dot(11,9,PALE)

func pumpkin() -> void:
	for i in [-2,2,-1,1,0]:
		var x:int=13+i*4
		var h_lobe:int=10-absi(i)
		oval(x,16,5,h_lobe,INK)
		oval(x,16,4,h_lobe-1,Color("#ad3e29"))
		oval(x,15,4,h_lobe-2,Color("#e16a26"))
		oval(x-1,14,3,h_lobe-3,Color("#ff9b2d"))
		line(x-2,14-h_lobe/3,x-2,15,GOLD)
		box(x-2,14-h_lobe/2,2,2,CREAM)
	box(10,6,7,2,STEM)
	line(12,6,14,1,INK,3)
	line(13,6,15,2,LEAF,2)
	leaf(14,7,7,-3)
	line(11,7,8,4,DARK)
	box(6,3,3,1,LEAF)
	dot(6,4,STEM)

func cabbage() -> void:
	oval(14,14,11,13,INK)
	oval(14,14,10,12,Color("#78b78a"))
	oval(13,13,8,10,Color("#b5d882"))
	oval(14,10,6,7,Color("#e3ed98"))
	oval(12,9,3,4,Color("#ffefac"))
	for s in [-1,1]:
		for i in 3:
			var x:int=14+s*(6+i*2)
			var y:=9+i*4
			oval(x,y,4,6,STEM)
			oval(x,y,3,5,Color("#4e9b7f"))
			oval(x-s,y-1,3,3,Color("#80c998"))
			line(x-s,y-2,14+s*2,23,Color("#eff8bd"),2)
			line(x-s,y-2,x-s*3,y-2,Color("#d1eea9"))
	oval(13,23,7,4,STEM)
	oval(13,22,6,4,Color("#9bcf8a"))
	box(10,22,8,4,Color("#edf2b9"))
	line(13,23,9,17,CREAM,2)
	line(14,23,18,14,CREAM,2)
	oval(14,16,3,4,Color("#bfdf83"))
	box(13,13,2,6,Color("#e3eea1"))
