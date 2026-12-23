extends "res://assets/pixel_brush.gd"
const INK:=Color("#342137")
const COAT:=Color("#265065")
const CUFF:=Color("#328485")
const SEA:=Color("#62b6a5")
const RED:=Color("#c24a43")
const HAIR:=Color("#ffedc4")
const GREY:=Color("#b39a91")
const GOLD:=Color("#ffc760")
const SKIN:=Color("#e69b68")

func draw_sailor(blink:bool,tea:bool) -> Texture2D:
	img.fill(Color.TRANSPARENT)
	oval(15,37,11,2,Color("#2b162c65"))
	for x in [8,17]:
		panel(x,28,7,10,INK,Color("#4a374d"))
		panel(x-1,34,9,4,INK,Color("#834639"))
		box(x+1,35,4,1,Color("#cd8954"))
	# 铜扣大衣与翻领
	poly([6,18,22,17,28,31,21,32,17,30,12,32,3,31],INK)
	poly([7,18,21,18,26,30,20,30,17,28,10,31,5,30],COAT)
	box(15,23,2,7,INK)
	line(7,22,13,27,CUFF,2)
	line(24,22,18,27,CUFF,2)
	for y in [25,28]:
		for x in [13,18]:
			dot(x,y,GOLD)
	panel(3,19,6,10,INK,CUFF)
	box(4,20,2,6,SEA)
	box(3,26,6,2,GOLD)
	panel(10,18,14,5,INK,RED)
	box(6,22,4,6,RED)
	box(7,23,2,2,Color("#ff9055"))
	# 蓬松络腮胡，旧日晒伤与鼻梁
	oval(15,13,11,10,INK)
	oval(15,14,10,8,GREY)
	panel(6,10,20,8,INK,SKIN)
	box(7,11,18,3,Color("#b9654e"))
	for x in [8,23]:
		oval(x,16,3,2,Color("#d87754"))
	for x in [6,9,13,17,21,24]:
		var y:=17+mini(x-6,24-x)/2
		oval(x,y,3,3,INK)
		oval(x,y,2,3,GREY)
		oval(x,y-1,2,2,HAIR)
	box(9,16,14,4,HAIR)
	oval(15,19,3,1,Color("#8d5953"))
	box(13,16,6,2,Color("#cf684c"))
	box(14,15,4,2,Color("#ffba79"))
	for x in [10,20]:
		box(x-2,11,5,2,HAIR)
		box(x,14,2,1 if blink else 2,INK)
		if not blink: dot(x,13,INK)
	# 旧海军帽，金色罗盘徽章
	panel(5,2,21,9,INK,COAT,2)
	box(8,1,14,3,INK)
	box(8,2,14,3,CUFF)
	box(6,4,5,2,SEA)
	panel(2,8,28,4,INK,Color("#4f3948"))
	box(5,8,21,1,GOLD)
	box(13,6,5,2,GOLD)
	box(15,4,1,6,HAIR)
	box(24,4,2,3,RED)
	# 双手捧茶
	var u:=18 if tea else 23
	line(25,22,23,u+3,INK,4)
	panel(21,u+2,7,5,INK,SKIN)
	panel(17,u,8,6,INK,SEA)
	box(18,u+1,6,1,HAIR)
	box(18,u+2,2,3,CUFF)
	return texture()
