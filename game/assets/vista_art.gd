extends "res://assets/horizon_art.gd"
const HIGH:=[Color("#4177a8"),Color("#266f83"),Color("#b25a5c"),Color("#312550"),Color("#542344"),Color("#467fcf")]
const LOW:=[Color("#ffe9da"),Color("#f0e6ac"),Color("#ffcf82"),Color("#d399cb"),Color("#ff9b5d"),Color("#ffedec")]
static var _scenes:={}
static var _edge:Texture2D

static func view(n:int) -> Texture2D:
	if not _scenes.has(n):
		var p=new(640,360)
		p._landscape(n)
		_scenes[n]=p.texture()
	return _scenes[n]

static func edge() -> Texture2D:
	if _edge==null:
		var p=new(640,100)
		p.dice.seed=268
		for x in 640:
			var y:=roundi(52.0+8.0*sin(x*.035)+sin(x*.23)*2-28*pow(absf((x-320.0)/320),3))
			p.box(x,y,1,100-y,Color("#242139"))
			p.box(x,y,1,3+x%3,Color("#564366"))
			if x%3==0:
				p.line(x,y+1,x+2,y-x%7,Color("#817081"))
			if x%23==0:
				p.dot(x,y-3,Color("#ffbc8e"))
		_edge=p.texture()
	return _edge

func _landscape(n:int) -> void:
	var high:Color=HIGH[n]
	var low:Color=LOW[n]
	sky(high,low,208,Vector2i(443,105),24,n==3)
	dice.seed=477+n
	for i in 12:
		var u:=dice.randi_range(48,165)
		var t:=high.lerp(low,u/208.0)
		cloud(dice.randi_range(-15,660),u,dice.randi_range(33,82),t.lightened(.15),t.lerp(LIGHT,.48))
	islands(207,14,high.lerp(low,.63))
	bands(206,360,high.lerp(low,.52),high.darkened(.13))
	for i in 470:
		var u:=dice.randi_range(0,640)
		box(u,dice.randi_range(207,302),dice.randi_range(4,23),1,low.lerp(LIGHT,.44) if absi(u-440)<29 else high.lerp(low,.67))
	var dark:=high.darkened(.42)
	match n:
		0:
			for i in 8:
				ridge(i*87,110,207,dice.randi_range(55,97),Color("#93aecf"),true)
			ridge(345,122,210,130,Color("#6685b3"),true)
			ridge(254,152,213,147,Color("#7892bd"),true)
			ridge(158,115,218,89,Color("#586c96"),true)
			ridge(418,110,220,81,Color("#5d7299"),true)
			for j in 99:
				var x:=dice.randi_range(54,548)
				pine(x,dice.randi_range(217,230),dice.randi_range(9,37),dark,Color("#a3b6cf"))
		1:_wreck(dark)
		2:_sand(dark)
		3:
			for i in 6:
				_isle(96+i*85,roundi(201+sin(i)*15),58,36,dark)
			for x in [254,279,302,328,355]:
				spire(x,201,111-absi(x-302),Color("#483558"),Color("#98ffd8"))
			for i in 32:
				var x:=dice.randi_range(90,530)
				panel(x-2,192+i%12,6,13,DEEP,ROCK)
				if i%3==0:
					sparkle(x+4,roundi(158+sin(i)*23),AQUA,1)
		4:_lava()
		5:
			for i in 4:
				var x:int=[150,302,468,392][i]
				var y:int=[158,131,165,206][i]
				var r:=92 if i==1 else 49
				_isle(x,y,r,roundi(r*.8),Color("#498b7f"))
				for j in 3:
					spire(x+j*18-18,y-5,41 if j==1 else 22,Color("#556593"),LIGHT)
				for j in range(10):
					var px:=x+dice.randi_range(-r+9,r-9)
					pine(px,y,dice.randi_range(8,26),Color("#38747a"),Color("#83bb7d"))
				for j in 105:
					var dx:=roundi(3*sin(j*.04))
					var tint:=Color("#83cedd").lerp(high.lerp(low,.63),j*.008)
					box(x-26+dx,y+j,5+dice.randi_range(0,2),1,tint)
					if j%24<17:
						dot(x-24+dx,y+j,Color("#d8fbef"))
					dot(x-24+j%9,y+j,tint.lightened(.45))

const AQUA:=Color("#8effee")

func _isle(x:int,y:int,r:int,depth:int,c:Color) -> void:
	for j in range(-r,r):
		var u:=1-absf(j/float(r))
		var v:=roundi(depth*u*(.75+.09*sin(j*.18)+.23*cos(j*.087)))
		var shade:=c.lerp(DEEP,.41+sin(j*.14)*.12)
		box(x+j,y,1,v,shade)
		box(x+j,y,1,roundi(v*.7),shade.lightened(.08))
		box(x+j,y-roundi(u*8),1,roundi(u*10)+2,c)
		box(x+j,y-roundi(u*8),1,1+j%2,c.lightened(.27))
		if j%9==0:
			line(x+j,y+1,x+j,y+v/2,c.darkened(.43))

func _wreck(dark:Color) -> void:
	for i in 39:
		var x:=dice.randi_range(47,591)
		if x>196 and x<399:
			continue
		var y:=dice.randi_range(143,188)
		line(x,y,x-3,218,dark,5)
		for j in 6:
			var u:=x+dice.randi_range(-20,20)
			var v:=y+dice.randi_range(-8,5)
			line(u,v,u,v+dice.randi_range(14,34),dark)
			oval(u,v,12,9,dark.lightened(.08))
			oval(u-1,v-4,10,6,dark.lightened(.18))
	poly([202,178,259,195,404,166,378,209,256,219,221,210],DEEP)
	for j in 5:
		line(257,197+j*4,395-j*4,172+j*6,ROCK,2)
		line(215+j*2,188+j*4,257,197+j*4,ROCK,2)
	for i in 9:
		oval(266+i*13,204-i*2,3,3,DEEP)
		dot(266+i*13,203-i*2,APRICOT)
	for i in 2:
		var x:=284+i*54
		var y:=124+i*14
		line(x,195,x-19,y-29,DEEP,5)
		line(x-44,y+4,x+21,y-6,DEEP,3)
		poly([x-43,y+5,x+18,y-5,x+11,y+22,x-2,y+18,x-21,y+32],Color("#dfc79b"))
		for k in 6:
			var a:=x-32+k*7
			line(a,y+33,a+2,y+22-k%3*4,dark.lightened(.28),2)
		line(x-19,y-29,x+70,y+57,DEEP)
		line(x-68,190,x-19,y-29,DEEP)
		poly([x-18,y-29,x-37,y-23,x-18,y-19],Color("#c75049"))

func _sand(dark:Color) -> void:
	for i in 4:
		ridge(136+i*118,152,209,52+i*3,Color("#c58357"))
	for i in 2:
		var x:=303 if i==0 else 181
		var base:=205+i*4
		var r:=104-i*42
		for j in r:
			var span:=j+j%4
			var y:=base-r+j
			box(x-span,y,span*2+1,1,Color("#ffbc6b") if j%6!=0 else Color("#ea995a"))
			box(x+roundi(j*.1),y,span-roundi(j*.1)+1,1,Color("#aa5144") if j%6!=0 else Color("#893f42"))
	for j in [0,1,3,4]:
		var u:int=388+j*16
		panel(u,164,9,43,dark,Color("#b05848"))
		box(u-2,161,13,6,dark)
		box(u+2,166,2,37,APRICOT)
	for x in [123,154,475,504]:
		line(x,219,x+6,171,dark,4)
		for j in 7:
			var d:=Vector2.RIGHT.rotated(j*TAU/7)
			var a:=Vector2i((d*14).round())
			var b:=Vector2i((d*23).round())
			line(x+6,171,x+6+a.x,165+a.y,dark,4)
			line(x+6+a.x,165+a.y,x+6+b.x,171+b.y,dark,3)

func _lava() -> void:
	for i in 18:
		var a:=308+i*7+roundi(9*sin(i*.74))
		var b:=95-i*5
		var r:=8+i
		for j in 6:
			var x:=a+dice.randi_range(-r,r)
			var y:=b+dice.randi_range(-r,r)
			var col:=Color("#60405b").lightened(j*.034)
			oval(x,y,r,r-1,col)
			oval(x,y+2,r-1,r-1,col.lerp(Color("#e45a49"),maxf(0,.48-i*.04)))
	# 裂开的火山岩表面，熔岩逐行追随坡向；多个支流在崎岖台地交叠。
	for y in range(100,224):
		var f:=(y-100)/124.0
		var r:=roundi(28+166*f*f+21*f+cos(y*.21)*3)
		for x in range(-r,r):
			var t:=x/float(r)
			var v:=sin(23*t+f*2)+sin(42*t+f*7)*.29+.33*cos(y*.16+t*8)
			var c:=Color("#9f3e4a") if v>.57 else (Color("#713047") if v>-.34 else Color("#472444"))
			dot(x+302,y,c.lerp(DEEP,.17+f*.36))
			if x%9==0 and y%3==0:
				dot(x+302,y,c.lightened(.1))
	for i in 5:
		var drift:=0.0
		var path:Array[Vector2i]=[]
		for y in range(100,219):
			var f:=(y-100)/119.0
			if y%4==0:
				drift=clampf(drift+dice.randf_range(-4,4),-10,10)
			var x:=roundi(302+(i-2)*(10+68*f*f)+drift+3*sin(f*17+i))
			path.append(Vector2i(x,y))
			if y>132 and dice.randf()<.036:
				var u:=x
				for j in range(19):
					u+=dice.randi_range(0,3)*(-1 if i<2 else 1)
					box(u,y+j,2,1,Color("#ff6537"))
					dot(u,y+j,Color("#ffad4b"))
		for layer in 3:
			var stroke:Color=[Color("#ae3040"),Color("#fa4d28"),Color("#ffbd51")][layer]
			for k in range(1,path.size()):
				var t:=path[k]
				var a:=path[k-1]
				var size:=maxi(1,7-3*layer-(k%15)/7)
				line(a.x-size/2,a.y,t.x-size/2,t.y,stroke,size)
				if layer==2 and k%7<3:
					dot(t.x,t.y,LIGHT)
	oval(302,100,32,6,Color("#e34a35"))
	oval(302,99,28,4,APRICOT)
	oval(302,98,25,2,LIGHT)
	for i in 104:
		var x:=dice.randi_range(236,365)
		var y:=dice.randi_range(48,107)
		dot(x,y,APRICOT)
		if i%8==0:
			line(x,y,x-2,y+4,LIGHT)
