extends "res://assets/pixel_brush.gd"
## 月影货栈。绘制原木平台的收边和埋入沙地的踏步；保留地形中的桥板与通行格。
const INK:=Color("#4a2b39")
const STAIN:=Color("#764239")
const TIMBER:=Color("#b36b42")
const LIT:=Color("#ecab69")
const ROPE:=Color("#ffe1a0")
const MOSS:=Color("#718747")

func paint() -> Texture2D:
	# 内部 128px 方台从 (20,24) 开始，宽 64px 的栈桥接在南边。
	for i in 4:
		var d:=8-i*2
		var shade:=Color(0.26,0.12,0.22,0.05+i*0.055)
		box(20-d,30-d,128+d*2,6+d,shade)
		box(20-d,32,9+d,120,shade)
		box(139,32,9+d,120,shade)
		box(20-d,148,33+d,10+d,shade)
		box(115,148,33+d,10+d,shade)
	_plank(18,21,132,7)
	for x in [18,143]:
		panel(x,25,7,128,INK,STAIN)
		box(x+1,26,3,125,TIMBER)
		box(x+1,26,1,122,LIT)
		for i in 6:
			box(x+3,32+i*19,1,5+i%4,INK)
	for x in [18,114]:
		_plank(x,147,36,11)
		box(x+2,153,32,3,STAIN)
	for i in 3:
		_plank(56-i*2,144+6*i,56+i*4,7)
	for x in [23,145]:
		_rope(x,28,x,86)
		_rope(x,86,x,151)
		for y in [28,86,151]:
			_post(x,y)
		for sign_x in [-1,1]:
			var root:int=x+sign_x*5
			for i in 5:
				line(root,154,root+sign_x*(i*2),146+(i*3)%8,MOSS,2)
				dot(root+sign_x*(i*2),146+(i*3)%8,Color("#d2cc6c"))
	# 两侧旧踏板露出一角，缆桩绑麻绳，桥心始终敞开。
	for side in [-1,1]:
		var x:int=84+side*30
		for j in 3:
			var a:int=84+side*(40+j*5)-9
			var b:=163+j*7
			oval(a+8,b+3,11,4,Color("#83423749"))
			_plank(a,b,17+j,5)
			for k in 6:
				box(a+(k*7+j)%16,b+3+k%2,3,2,Color("#e5ba7d"))
		for y in [163,221,273]:
			if y>163:
				_rope(x,y-55,x,y)
			_post(x,y)
		for k in 20:
			dot(x+side*(6+k*13%30),161+k*7%25,Color("#f9df9f"))
	return texture()

func _plank(x:int,y:int,length:int,width:int) -> void:
	panel(x,y,length,width,INK,TIMBER)
	box(x+1,y+1,length-2,1,LIT)
	box(x+1,y+width-2,length-2,1,STAIN)
	for j in range(4,length-4,11):
		box(x+j,y+2+j%2,4,1,STAIN)
	for k in [x+2,x+length-3]:
		dot(k,y+2,INK)
		dot(k,y+1,ROPE)

func _post(x:int,y:int) -> void:
	oval(x,y+2,10,4,Color("#4b293c58"))
	panel(x-5,y-14,11,18,INK,STAIN)
	box(x-4,y-12,5,14,TIMBER)
	box(x-4,y-11,1,12,LIT)
	oval(x,y-13,6,4,INK)
	oval(x,y-13,5,3,LIT)
	oval(x,y-13,3,2,TIMBER)
	line(x-2,y-12,x+1,y-14,ROPE)
	for dy in [-9,-6]:
		line(x-5,y+dy,x+5,y+dy+1,INK,3)
		line(x-5,y+dy,x+5,y+dy+1,ROPE,1)
		for i in 4:
			dot(x-4+i*3,y+dy+1,STAIN)

func _rope(x:int,y:int,u:int,v:int) -> void:
	for n in range(v-y):
		var t:=float(n)/(v-y)
		var cx:=roundi(lerpf(x,u,t)+sin(t*PI)*(-4 if x<84 else 4))
		box(cx-1,y+n-7,4,2,INK)
		box(cx,y+n-7,2,1,LIT if n%4==0 else ROPE)
