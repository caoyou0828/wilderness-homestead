extends "res://assets/pixel_brush.gd"
## 天穹、云海和海岛的通用画笔。仅用局部随机源，绝不消耗生成地图的随机序列。
var dice:=RandomNumberGenerator.new()
const LIGHT:=Color("#fff5cb")
const APRICOT:=Color("#ffbc7d")
const ROCK:=Color("#5c435f")
const DEEP:=Color("#382b4c")

func sky(top:Color,bottom:Color,sea:int,sun:Vector2i,r:int,moon:=false) -> void:
	dice.seed=3401+sun.x
	var middle:=top.lerp(bottom,0.46)
	var sunrise:=bottom.r>0.9 and bottom.g<0.82 and bottom.b<0.7
	if sunrise:
		middle=Color("#be7494")
	bands(0,sea/2,top,middle)
	bands(sea/2,sea+5,middle,bottom)
	# 太阳边缘保留阶梯像素，晕光分带落入云层。
	for j in range(12,2,-1):
		var rx:=roundi(r*j*0.62)
		var ry:=roundi(r*j*0.32)
		for dy in range(-ry,ry+1):
			var y:=sun.y+dy
			if y<0 or y>=sea:
				continue
			var l:=roundi(rx*sqrt(maxf(0,1.0-dy*dy/float(ry*ry))))
			var amt:=((13-j)/13.0)*0.73
			var base:=img.get_pixel(0,y)
			box(sun.x-l,y,l*2,1,base.lerp(bottom.lightened(.4) if moon else Color("#ffdf93"),amt))
	oval(sun.x,sun.y,r+3,r+3,bottom.lightened(.54))
	oval(sun.x,sun.y,r,r,LIGHT)
	if moon:
		oval(sun.x-6,sun.y-6,r-2,r-2,middle)
	for i in 120:
		var x:=dice.randi_range(0,w)
		var y:=dice.randi_range(1,sea-18)
		if Vector2(x,y).distance_squared_to(sun)<r*r:
			continue
		if y<sea*.35:
			dot(x,y,top.lerp(LIGHT,dice.randf_range(.16,.73)))
		elif y>sea*.66:
			box(x,y,dice.randi_range(2,27),1,bottom.lerp(LIGHT,dice.randf_range(.12,.42)))

func cloud(cx:int,y:int,r:int,hue:Color,rim:Color) -> void:
	for j in 6:
		var x:=cx-r/2+dice.randi_range(0,r)
		var a:=dice.randi_range(2,maxi(3,r/4))
		oval(x,y+dice.randi_range(-3,3),a,2,hue)
	var knots:Array[Vector3i]=[]
	for j in range(-5,6):
		var l:=r/8+dice.randi_range(0,maxi(1,r/9))
		var a:=roundi(l*(6-absi(j))*.13)
		knots.append(Vector3i(cx+j*r/8,y-dice.randi_range(0,maxi(1,a)),a))
	for p in knots:
		oval(p.x,p.y,2*p.z+1,p.z+1,rim)
	for p in knots:
		oval(p.x-1,p.y-2,2*p.z,p.z,hue)
		if p.z>2:
			box(p.x-2*p.z,p.y+p.z/2,2*p.z,1,hue.lerp(rim,.38))
	for j in 8:
		var start:=cx-r+dice.randi_range(0,r*2)
		box(start,y+dice.randi_range(1,9),dice.randi_range(6,r/2),1,hue if j%2 else rim)

func pine(x:int,y:int,height:int,c:Color,edge:Color) -> void:
	line(x,y,x,y-height,c,1+height/48)
	for i in 6:
		var v:=y-height+i*height/8
		var span:=maxi(1,roundi((i+2)*height*.033))
		var len:=maxi(2,height/5)
		poly([x,v,x-span,v+len,x-1,v+len-1,x+span,v+len],c)
		line(x-span,v+len,x-span/2,v+len/2,edge)
		dot(x-span+2,v+len,edge)

func ridge(origin:int,width:int,base:int,peak:int,c:Color,snow:=false) -> void:
	var phase:=dice.randf()*6.28
	var off:=dice.randi_range(0,8)
	for x in range(maxi(0,origin-width),mini(w,origin+width)):
		var k:=(x-origin)/float(width)
		var v:=1.0-absf(k)
		var broken:=sin(k*19+phase)*.04+sin(k*43)*.016+sin(k*178)*.007
		var y:=base-roundi(peak*(v+broken))
		var border:=base-roundi(peak*(0.54+0.13*sin(k*35+phase)+broken*2.0))
		var sunward:=c.lightened(.07) if x<origin else c.darkened(.14)
		box(x,y,1,base-y,sunward)
		if snow and y<border:
			box(x,y,1,border-y,Color("#fbebdd") if x<origin else Color("#b7cce7"))
		var dir:=-1 if x<origin else 1
		var depth:=dice.randi_range(2,8)
		if (x+off)%7==0:
			for i in range(depth):
				var a:=x+dir*i
				var top:=y+i*2
				var tail:=mini(base-top,int(peak*.17)+depth-i*2)
				if tail>0:
					box(a,top,1,tail,c.lerp(ROCK,.13))
		if (x+off)%3==0 and y<base-6:
			dot(x,y+1,sunward.lightened(.24))
	for j in range(width/4):
		var k:=dice.randf_range(-.77,.77)
		var x:=origin+roundi(k*width)
		var y:=base-roundi((1-absf(k))*peak*dice.randf_range(.18,.69))
		line(x,y,x+roundi(k*10),mini(y+dice.randi_range(3,14),base),c.darkened(.12),dice.randi_range(1,2))

func islands(base:int,strength:float,color:Color,trees:=false) -> void:
	var phase:=dice.randf()*TAU
	for x in w:
		var p:=sin(.029*x+phase)+sin(.064*x)*.43+cos(.15*x+phase)*.12
		var y:=base-roundi((p+.7)*strength)
		if y>=base:
			continue
		box(x,y,1,base-y,color)
		if trees and x%4==0 and base-y>4:
			pine(x,y+2,dice.randi_range(4,12),color,color.lightened(.05))
		if x%13==0:
			box(x,y,3,1,color.lightened(.12))

func spire(x:int,y:int,height:int,body:Color,light:Color) -> void:
	panel(x-7,y-height,15,height,body.darkened(.32),body,2)
	box(x-5,y-height+1,4,height-3,body.lightened(.12))
	box(x+2,y-height+1,4,height-3,body.darkened(.24))
	poly([x-11,y-height,x,y-height-25,x+10,y-height],body.darkened(.3))
	line(x-10,y-height-1,x,y-height-24,body.lightened(.32))
	for j in range(9,height-2,13):
		panel(x-5,y-j-3,4,8,body.darkened(.33),light)
		dot(x-4,y-j-2,LIGHT)
		if j%2==0:
			box(x+2,y-j,2,4,light.darkened(.35))
	box(x-8,y-height,16,2,body.darkened(.35))
	line(x,y-height-23,x,y-height-29,body)
	dot(x,y-height-29,light)
