extends RefCounted
## 像素画共用笔刷。只在制作缓存纹理时运行，所有边缘都落在整像素上。
var img: Image
var w: int
var h: int

func _init(width: int, height: int, fill := Color.TRANSPARENT) -> void:
	w=width
	h=height
	img=Image.create(w,h,false,Image.FORMAT_RGBA8)
	img.fill(fill)

func dot(x: int,y: int,c: Color) -> void:
	if x>=0 and y>=0 and x<w and y<h:
		img.set_pixel(x,y,c)

func box(x: int,y: int,sx: int,sy: int,c: Color) -> void:
	var a:=maxi(0,x)
	var b:=maxi(0,y)
	var cols:=mini(x+sx,w)-a
	var rows:=mini(y+sy,h)-b
	if cols>0 and rows>0:
		img.fill_rect(Rect2i(a,b,cols,rows),c)

func line(x: int,y: int,u: int,v: int,c: Color,size:=1) -> void:
	var steps:=maxi(1,maxi(absi(u-x),absi(v-y)))
	for i in steps+1:
		var k:=float(i)/steps
		box(roundi(lerpf(x,u,k)),roundi(lerpf(y,v,k)),size,size,c)

func oval(x: int,y: int,rx: int,ry: int,c: Color) -> void:
	for dy in range(-ry,ry+1):
		var a:=roundi(rx*sqrt(maxf(0,1.0-float(dy*dy)/maxi(1,ry*ry))))
		box(x-a,y+dy,2*a+1,1,c)

func panel(x: int,y: int,sx: int,sy: int,edge: Color,base: Color,cut:=1) -> void:
	box(x+cut,y,sx-2*cut,sy,edge)
	box(x,y+cut,sx,sy-2*cut,edge)
	box(x+1,y+1,sx-2,sy-2,base)

func poly(points: Array,c: Color) -> void:
	var top:=h
	var bottom:=0
	for i in range(1,points.size(),2):
		top=mini(top,points[i])
		bottom=maxi(bottom,points[i])
	for row in range(maxi(0,top),mini(h,bottom+1)):
		var hits:Array[int]=[]
		for i in range(0,points.size(),2):
			var j:=(i+2)%points.size()
			var y0:=int(points[i+1])
			var y1:=int(points[j+1])
			if (y0<=row and y1>row) or (y1<=row and y0>row):
				hits.append(roundi(lerpf(points[i],points[j],float(row-y0)/(y1-y0))))
		hits.sort()
		for n in range(1,hits.size(),2):
			box(hits[n-1],row,hits[n]-hits[n-1]+1,1,c)

func texture(scale:=1) -> Texture2D:
	if scale==1:
		return ImageTexture.create_from_image(img)
	var out:=img.duplicate() as Image
	out.resize(w*scale,h*scale,Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(out)

func icon() -> Texture2D:
	var out:=img.duplicate() as Image
	var k:=22.0/maxi(w,h)
	out.resize(maxi(1,roundi(w*k)),maxi(1,roundi(h*k)),Image.INTERPOLATE_NEAREST)
	var canvas:=Image.create(24,24,false,Image.FORMAT_RGBA8)
	canvas.blit_rect(out,Rect2i(Vector2i.ZERO,out.get_size()),(Vector2i(24,24)-out.get_size())/2)
	return ImageTexture.create_from_image(canvas)

func ring(x:int,y:int,rx:int,ry:int,c:Color,width:=1) -> void:
	var samples:=maxi(16,maxi(rx,ry)*7)
	for i in samples:
		var a:=TAU*i/samples
		box(x+roundi(cos(a)*rx),y+roundi(sin(a)*ry),width,width,c)

func sparkle(x:int,y:int,c:Color,reach:=2) -> void:
	line(x-reach,y,x+reach,y,c)
	line(x,y-reach-1,x,y+reach+1,c)
	dot(x,y,Color("#fffdf2"))

func bands(y0:int,y1:int,top:Color,bottom:Color,step:=1) -> void:
	for y in range(y0,y1,step):
		box(0,y,w,step,top.lerp(bottom,float(y-y0)/maxi(1,y1-y0-step)))
