extends "res://assets/horizon_art.gd"
## 暮色中的翠汐初岛南岸。景深分层，天空、陆岬、栈桥独立缓存。
const FIR:=Color("#234156")
const NEEDLE:=Color("#468076")
const TIMBER:=Color("#9d5441")
const TAN:=Color("#eb9c5d")
const LAMP:=Color("#ffd783")

func sunset() -> Texture2D:
	sky(Color("#403063"),Color("#ffb56f"),170,Vector2i(372,112),29)
	for i in range(9):
		var c:=Color("#f8a080").lerp(LIGHT,i*.069)
		var y:=138+dice.randi_range(-10,20)
		box(372+dice.randi_range(-62,26),y,dice.randi_range(23,65),1,c)
	for k in 4:
		var x:=dice.randi_range(295,560)
		sparkle(x,dice.randi_range(7,56),Color("#fbcbcc"),1)
	return texture()

func clouds(n:int) -> Texture2D:
	dice.seed=303+n
	var c:Color=[Color("#825082"),Color("#b96589"),Color("#ef927a")][n]
	var edge:Color=[Color("#d88098"),Color("#fa9e7c"),Color("#ffd88d")][n]
	for i in 3:
		cloud(107+i*50,45-i*5,42+(2-i)*15,c,edge)
	return texture()

func headlands() -> Texture2D:
	dice.seed=611
	islands(170,5.0,Color("#d38088"))
	ridge(92,103,170,67,Color("#ae6792"))
	ridge(268,71,171,43,Color("#a96689"))
	ridge(442,52,170,21,Color("#d88688"))
	ridge(486,43,171,32,Color("#b76a86"))
	ridge(551,72,171,59,Color("#945a82"))
	for i in 20:
		box(dice.randi_range(196,530),dice.randi_range(163,169),dice.randi_range(9,41),1,Color("#efaa8f"))
	return texture()

func coast() -> Texture2D:
	dice.seed=78
	# 远岸的层岩、迎光松林和海角灯塔。
	for x in range(507,640):
		var u:=(x-507.0)/133.0
		var v:=roundi(176-56*u-5*sin(14*u)+2*sin(64*u))
		var bottom:=182+roundi(7*u)+dice.randi_range(0,2)
		var c:=Color("#55466d") if x%8<5 else Color("#463863")
		box(x,v,1,bottom-v,c)
		box(x,v,1,7,Color("#704461"))
		if x%5==0 and x>524:
			pine(x,v+3,dice.randi_range(7,23),Color("#694667"),Color("#c88174"))
		if x%8==0:
			line(x,v+6,x-4,bottom-1,Color("#342e53"),2)
	for i in 7:
		pine(593+i*8,147-i*3,30+dice.randi_range(0,24),FIR,NEEDLE)
	for j in range(70):
		var x:=dice.randi_range(485,637)
		var y:=183+(x-484)/16+dice.randi_range(0,10)
		box(x,y,dice.randi_range(2,15),1,Color("#8b689c" if j%4 else "#ffb29c"))
	var x:=562
	poly([x-10,153,x-5,102,x+6,102,x+12,153],DEEP)
	poly([x-8,151,x-4,104,x+4,104,x+10,151],Color("#a75e59"))
	poly([x-8,151,x-4,104,x+1,104,x+1,151],Color("#ffd9a3"))
	for j in range(2):
		var y:=116+j*19
		line(x-5,y+4,x+5,y,Color("#934357"),4)
		line(x-5,y+4,x-1,y+3,Color("#df6b4d"),4)
		box(x-2,y-4,3,4,DEEP)
	panel(x-10,101,21,5,DEEP,TIMBER)
	panel(x-7,89,15,13,DEEP,LAMP)
	box(x-4,91,4,9,LIGHT)
	box(x+1,90,2,11,TIMBER)
	poly([x-11,90,x,79,x+11,90],DEEP)
	poly([x-9,89,x,80,x+1,89],Color("#d4644d"))
	line(x,79,x,72,DEEP)
	dot(x,72,LIGHT)
	panel(x-20,145,24,11,DEEP,TIMBER)
	poly([x-23,146,x-15,137,x-1,137,x+6,146],DEEP)
	for i in 3:
		box(x-18+i*5,148,3,4,LAMP)
	for i in 20:
		var u:=524+i*5
		pine(u,168-i,10+dice.randi_range(0,16),FIR,NEEDLE)
	# 西侧深色剪影衬托菜单。
	for u in range(251):
		var y:=177-roundi((251-u)*.38+6*sin(u*.07))
		box(u,y,1,186-y,FIR)
		if u%6==0:
			pine(u,y+7,dice.randi_range(10,43),FIR,NEEDLE)
	return texture()

func foreground() -> Texture2D:
	dice.seed=781
	# 透视板缝向尽头收束。
	for j in range(14):
		var x:=440+roundi(7*j+.7*j*j)
		var y:=243+roundi(j*4+j*j*.27)
		var span:=77+j*6
		if j%3==0:
			_post(x+span-6,y,16+j,22+j*2,6+j/3)
		var d:=5+j/2
		poly([x,y,x+span,y,x+span+12+j,y+d,x+8+j,y+d],DEEP)
		poly([x+2,y,x+span-2,y,x+span+9+j,y+d-1,x+8+j,y+d-1],TIMBER.lightened(.034*(j%4)))
		line(x+3,y,x+span-3,y,TAN)
		line(x+3,y+1,x+9+j,y+d,ROCK)
		for i in 6:
			var sx:=x+dice.randi_range(12,span-20)
			var sy:=dice.randi_range(y+1,y+d-2)
			box(sx,sy,dice.randi_range(4,18),1,Color("#834849"))
			if i%2==0:
				dot(sx+2,sy-1,LAMP)
		box(x+12,y+1,2,1,DEEP)
		if j%3==0:
			_post(x+2,y+3,14+j*2,29+j*3,5+j/2)
	for j in range(4):
		var a:=j*3
		var b:=(j+1)*3
		var px:=440+roundi(7*a+.7*a*a)
		var qx:=440+roundi(7*b+.7*b*b)
		var py:=237+roundi(a*2+a*a*.27)
		var qy:=237+roundi(b*2+b*b*.27)
		for u in range(qx-px):
			var f:=u/float(qx-px)
			var y:=roundi(lerpf(py,qy,f)+sin(f*PI)*(7+j*2))
			box(px+u,y,1,3,DEEP)
			dot(px+u,y,APRICOT if u%3 else TIMBER)
	# 前景的吊灯支架。灯笼悬在木梁下，独立摇摆。
	_post(590,313,151,33,8)
	panel(531,160,79,10,DEEP,TIMBER)
	line(546,161,606,161,TAN)
	line(583,195,558,169,DEEP,7)
	line(583,195,558,169,TIMBER,4)
	for i in range(3):
		line(582+i*4,158,578+i*4,174,DEEP,4)
		line(582+i*4,158,578+i*4,174,LAMP,2)
	for x in [537,600]:
		box(x,163,3,3,DEEP)
		dot(x,163,LAMP)
	# 海滩碎贝、野花、深色灌木。
	for i in 91:
		var x:=dice.randi_range(290,509)
		var y:=dice.randi_range(335,359)
		oval(x,y,2+i%3,1,Color("#c77558"))
		box(x-2,y-2,3+i%3,2,LIGHT if i%3==0 else TAN)
		if i%7==0:
			dot(x-1,y-2,Color("#ee7962"))
	for side in [-1,1]:
		for i in 116:
			var dx:=dice.randi_range(0,298 if side<0 else 102)
			var x:int=dx if side<0 else 639-dx
			var y:=roundi(330+.15*dx+dice.randf_range(-17,32))
			var r:=dice.randi_range(9,22)
			oval(x,y,r,r,DEEP)
			oval(x,y-5,r-2,r-4,FIR)
			for k in 7:
				var a:=x+dice.randi_range(-r+3,r-3)
				var b:=y+dice.randi_range(-r-1,0)
				var c:=NEEDLE if k%3 else Color("#366071")
				line(a,b,a+3,b-3,c,3)
				line(a,b,a+1,b-3,c.lightened(.11))
				if k==0 and i%3==0:
					oval(a,b,2,1,Color("#ff8368"))
					dot(a,b-1,LAMP)
	return texture()

func _post(x:int,y:int,above:int,below:int,r:int) -> void:
	var top:=y-above
	oval(x,y+below,2*r,2,Color("#3f2e51aa"))
	box(x-r,top,2*r+1,above+below,DEEP)
	box(x-r+2,top,2*r-4,above,TIMBER)
	box(x-r+2,top+1,2,above-1,TAN)
	box(x-1,top+2,2,above-4,Color("#713b40"))
	box(x-r+2,y,2,below-2,ROCK)
	oval(x,top,r,3,DEEP)
	oval(x,top-1,r-1,2,TAN)
	oval(x,top-1,r-3,1,TIMBER)
	for dy in [5,8]:
		line(x-r-1,top+dy,x+r,top+dy+2,DEEP,3)
		line(x-r,top+dy,x+r,top+dy+2,LAMP)

func lantern() -> Texture2D:
	line(11,0,11,10,DEEP,2)
	panel(3,10,19,24,DEEP,TIMBER,3)
	panel(5,12,15,19,Color("#d96834"),LAMP,2)
	oval(12,21,4,8,LIGHT)
	for x in [7,16]:
		box(x,11,2,21,TIMBER)
		box(x,11,1,21,TAN)
	for y in [9,31]:
		panel(1,y,22,5,DEEP,ROCK)
		box(3,y+1,18,1,TAN)
	box(10,36,4,6,Color("#d54945"))
	box(11,36,2,6,LAMP)
	dot(11,42,DEEP)
	return texture()
