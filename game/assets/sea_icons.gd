extends RefCounted
## 在启动时画一次船灯和篝火小菜。颜色随配方，造型对应做法。
const CREAM := Color("#fff2cd")
const INK := Color("#422a39")
const SEA := Color("#265666")
const GOLD := Color("#ffa848")
const LEAF := Color("#82b83f")

static func lantern(img: Image, standing: bool) -> void:
	var x := img.get_width()/2
	var y := 5 if standing else 6
	if standing:
		img.fill_rect(Rect2i(x-3,y+10,6,25),INK)
		img.fill_rect(Rect2i(x-2,y+12,2,23),Color("#a86040"))
		img.fill_rect(Rect2i(x-5,36,10,4),GOLD)
		img.fill_rect(Rect2i(x-8,39,16,3),SEA)
		img.fill_rect(Rect2i(x-10,41,20,2),Color("#905443"))
		img.fill_rect(Rect2i(x+6,y+13,2,8),GOLD)
		img.fill_rect(Rect2i(x+5,y+20,4,6),Color("#e6504f"))
	img.fill_rect(Rect2i(x-2,y-4,4,5),GOLD)
	img.fill_rect(Rect2i(x-7,y+1,14,12),INK)
	img.fill_rect(Rect2i(x-5,y+2,10,10),Color("#42bbae"))
	img.fill_rect(Rect2i(x-3,y+3,6,8),Color("#8ff6d3"))
	img.fill_rect(Rect2i(x-2,y+4,4,6),Color("#fff8ad"))
	img.fill_rect(Rect2i(x-8,y+12,16,2),GOLD)
	img.fill_rect(Rect2i(x-5,y+14,10,2),SEA)
	for i in 4:
		img.fill_rect(Rect2i(x-10+i*2,y+2-i,20-i*4,1),GOLD if i==0 else Color("#227b80"))
	img.fill_rect(Rect2i(x-6,y,7,1),Color("#75e7cc"))

static func dish(db, img: Image, shape: String, col: Color) -> void:
	var shadow := col.darkened(0.35)
	match shape:
		"soup":
			for i in 9:
				var k := maxi(0,i-3)
				db._fill_rect(img,2+k,12+i,20-2*k,1,SEA if i<6 else INK)
				db._fill_rect(img,3+k,12+i,8-k,1,Color("#53839a"))
			db._fill_rect(img,2,11,20,3,CREAM)
			db._fill_rect(img,4,9,16,4,shadow)
			db._fill_rect(img,4,10,14,2,col)
			db._fill_rect(img,7,10,4,2,LEAF)
			db._fill_rect(img,14,9,3,2,CREAM)
			db._fill_rect(img,6,15,3,2,CREAM)
			for i in 2:
				db._fill_rect(img,8+6*i,4-i,2,3,CREAM)
				db._fill_rect(img,9+6*i,6-i,2,2,Color("#ffda9b"))
		"roll":
			for start in [Vector2i(7,11),Vector2i(16,14)]:
				var x: int = start.x
				var y: int = start.y
				db._draw_circle(img,x,y+2,5,SEA)
				db._draw_circle(img,x,y,5,INK)
				db._draw_circle(img,x,y,4,CREAM)
				db._draw_circle(img,x,y,2,col)
				db._fill_rect(img,x+1,y-1,2,2,LEAF)
			db._fill_rect(img,14,4,6,2,LEAF)
			db._fill_rect(img,13,6,4,2,Color("#4d902e"))
		"skewer":
			for i in 18:
				db._fill_rect(img,3+i,19-i,2,2,GOLD)
			for i in 3:
				var x := 7+i*5
				var y := 16-i*5
				db._draw_circle(img,x,y,3.5,shadow)
				db._draw_circle(img,x-1,y-1,2.7,col)
				db._fill_rect(img,x-2,y-2,3,1,CREAM)
				db._fill_rect(img,x+1,y+1,2,2,LEAF)
		"steak":
			db._fill_rect(img,2,13,20,3,SEA)
			db._fill_rect(img,4,15,16,3,CREAM)
			db._fill_rect(img,7,18,10,2,SEA)
			db._fill_rect(img,4,9,15,6,shadow)
			db._fill_rect(img,6,7,13,6,col)
			for i in 3:
				db._fill_rect(img,7+i*4,8,2,3,CREAM)
				db._fill_rect(img,6+i*4,10,2,2,CREAM)
			db._draw_circle(img,18,12,3,GOLD)
			db._fill_rect(img,16,11,4,1,CREAM)
			db._fill_rect(img,3,7,3,3,LEAF)
